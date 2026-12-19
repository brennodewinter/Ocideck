# Modifications to `desktop_multi_window`

This directory is a **modified copy** of the `desktop_multi_window` package by
Mixin, licensed under the **Apache License, Version 2.0** (see [`LICENSE`](LICENSE),
© 2021 Mixin). Apache-2.0 §4(b) requires modified files to carry a prominent
notice; this file records what was changed, and each changed file carries a
notice of its own at the top.

**Upstream:** <https://github.com/MixinNetwork/flutter-plugins>
**Rebased onto commit:** `0c9aa50455106503cacfdb54ef1acfd217af2614`
(2026-08-26, tag `desktop_multi_window-v0.3.1`,
`packages/desktop_multi_window`), package version 0.3.1.
**Modified by:** the OciDeck project (Brenno de Winter), from 2026-06-06.

Every file in this directory is byte-identical to that upstream commit except
the files and grouped changes listed below. That was verified by hashing the
upstream package subtree at the commit and comparing it with this copy.

## Why the fork exists

The published 0.3.1 lacks the native window-geometry calls the dual-screen
presenter needs: placing the audience window on a chosen screen, filling that
screen borderlessly, and closing it again. Without them the beamer window cannot
be positioned, and the presenter's keyboard focus cannot be kept on the laptop.

## What was changed

| File | Change |
| --- | --- |
| `lib/src/window_controller.dart` | Added `close()`, `setFrame(Rect)` and `coverScreen({external, presenterScreen})` to the Dart API. `presenterScreen` targets the screen the presenter is *not* on, overriding the `external` heuristic (#1913). |
| `macos/desktop_multi_window/Sources/desktop_multi_window/FlutterWindow.swift` | Implemented `window_close`, `window_setFrame` and `window_coverScreen`. The cover window is borderless, sits at `.statusBar` level so it hides the menu bar/notch on the beamer, joins all Spaces, and is ordered front *without* becoming key so keyboard focus stays with the presenter. `window_coverScreen` honours an optional `presenterScreen` index to cover the screen the presenter is not on (#1913), refuses when the caller asked for a different screen but only one display remains (#3162), and refuses when the resolved screen went offline between enumeration and use (#3161). It delegates style selection so an unexpected native `.fullScreen` bit is preserved; AppKit aborts when that bit is cleared outside a fullscreen transition. |
| `macos/desktop_multi_window/Sources/DesktopMultiWindowSupport/CoverScreenStyle.swift` | Added the independently testable style-mask choice used by `window_coverScreen`: ordinary windows become borderless, while native fullscreen state is preserved. |
| `macos/desktop_multi_window/Package.swift`, `macos/desktop_multi_window/Tests/DesktopMultiWindowSupportTests/CoverScreenStyleTests.swift`, `macos/desktop_multi_window.podspec` | Added an AppKit-only Swift regression-test target and included its helper in the CocoaPods source set. Set `OCIDECK_STYLE_TESTS=1` for standalone `swift test`, because Flutter injects `FlutterMacOS` only during an app build. |
| `macos/desktop_multi_window/Sources/desktop_multi_window/FlutterMultiWindowPlugin.swift` | Set `mouseTrackingMode = .inActiveApp` on the sub-window's `FlutterViewController`, so hover events reach a window that is never key (chart hover on the beamer). Also skip the window being registered or created when broadcasting `onWindowsChanged` (in both `AttachWindow` and `CreateWindow`): its Flutter engine's platform-message handler is not installed yet, so sending to it made `FlutterEngineSendPlatformMessage` fail with `kInvalidArguments` — as the first log line on startup (main window) and again when the audience window opens. |
| `windows/flutter_window_wrapper.h` | Implemented `window_close`, `window_setFrame` and `window_coverScreen` on Win32, including monitor enumeration to pick the external display. `window_coverScreen` honours an optional `presenterScreen` index (#1913) and refuses when the caller asked for a different screen but only one monitor remains (#3162); a stale `HMONITOR` is already refused via the `GetMonitorInfo` return check. |
| `linux/flutter_window.cc` | Implemented `window_close` (destroying the GTK window on idle), `window_setFrame` and `window_coverScreen` with GDK monitor selection. `window_coverScreen` honours an optional `presenterScreen` index (#1913), refuses the call when the target monitor disappeared between enumeration and use (#3150), and refuses when the caller asked for a different screen but only one monitor remains (#3162). |
| `linux/multi_window_manager.cc` | Stopped removing the `FlView` from its container on window destroy; letting GTK tear the view down with the window avoids `FlutterEngineRemoveView` errors. Also calls `gdk_gl_context_clear_current()` before `fl_view_new`: on X11 GTK's GLX context stays current on the platform thread, so a second view's compositor never gets an EGL context and renders solid black (#3540, upstream flutter/flutter#196708). |
| `linux/desktop_multi_window_plugin.cc`, `lib/src/window_controller.dart` | Added Linux-specific audience methods that query the actual GTK backend and require X11 before creating an audience engine. On Wayland, disposing such an engine can invalidate the editor’s EGL display (#3323). |
| `linux/flutter_window.cc`, `linux/multi_window_manager.cc` and their headers | Accept finite fractional frame coordinates, use Skia in secondary engines, and consume `GDK_DELETE` for the audience before nativeapi's global `delete-event` hook runs. |
| `linux/desktop_multi_window_plugin.cc`, `linux/window_channel_plugin.cc` | Validate platform call arguments, require GTK X11 for each secondary window entry point and release channel registrations when the messenger closes. |

## Display snapshot identity (#3216)

`window_controller.dart` now also accepts `presenterDisplay` and `targetDisplay`.
OciDeck sends both opaque native identities from the same immutable snapshot,
rather than passing an index into a separately enumerated native list. The
macOS, Windows and Linux cover handlers resolve both identities in their live
list and refuse missing/equal identities; they never guess another screen.
Bounds are read at use and invalid/empty bounds are refused. The new
`window_moveToDisplay` uses the same identity validation for the main presenter
on the native UI thread. macOS waits for its native fullscreen-exit event and
revalidates the already selected Core Graphics display IDs before moving and
re-entering fullscreen; a three-second deadline bounds that transition.
`window_cancelDisplayMove` cancels pending Mac transitions on presentation exit
or window close, removes their observer, and prevents late placement. GTK
cancels pending Sway moves. Other GTK and Win32 moves are synchronous.
Windows uses the
`HMONITOR` value, GTK the `GdkMonitor` object, and AppKit the `NSScreen` object
address already exposed by nativeapi. These identities are scoped to one
configuration/action, never saved or used as persistent hardware identifiers.
AppKit replacing its screen objects invalidates the old snapshot safely.

`display_selection.h` is an added, portable identity resolver shared by Windows
and Linux. `CoverScreenStyle.swift` contains the equivalent AppKit resolver;
its existing Swift test file now exercises empty, removed and reordered lists, plus single completion and observer cleanup for the native fullscreen transition.
`test/native_display_selection_test.dart` compiles and runs the actual shared
C++ helper on macOS/Linux. Legacy `presenterScreen` remains for compatibility;
OciDeck's callers no longer use it.

## Linux audience placement (#3666, #3667)

The hidden X11 audience realizes its Flutter view before another GTK draw
can bind the main window's GLX context. After showing the window, the GTK
handler verifies fullscreen state on the chosen monitor. It retries missed
requests during mapping and fails within two seconds. Hiding or replacing
the window cancels an outstanding check.

In `linux/flutter_window.cc` the X11 audience republishes its window role
before mapping. If the compositor makes it fullscreen on the wrong monitor,
`linux/fullscreen_placement.h` permits one unmap and remap of the same window
within that deadline (#3675). The original monitor identity must still match.

If the remapped audience is still fullscreen on the wrong output under
Sway, `linux/sway_window_move.h` builds one IPC request scoped to the X11
window ID and process ID (#3687). The GTK handler uses the selected RandR
connector and a nonblocking connection to `SWAYSOCK`. It changes no rules.
Two consecutive GTK samples on the requested monitor are still required.
Missing IPC or a refused move leaves the original deadline and single-screen
fallback in force.

On a live swap with Sway (#3689), the presenter moves to its selected
output before requesting fullscreen there. GTK verifies placement within
two seconds. A failed or cancelled move keeps the main window mapped so
the presenter can recover.

The placement watch tolerates monitor-list churn (#3730). A target
monitor that is briefly absent from the enumerated list — for example
while the compositor renumbers outputs after a move — no longer fails
immediately; the watch keeps sampling until its deadline. Monitor
identity resolves by the stable RandR output name when the remembered
`GdkMonitor*` was replaced, and the deadline moved to four seconds so it
stays inside the five-second timeout Dart applies and still yields two
consecutive good samples when the GTK main loop starves timeout sources
under load.

## Windows audience process (#3667)

`windows/flutter_window_wrapper.h` requires a top-level window for display
placement. It preserves the current visibility bit while changing styles,
then shows the window at its destination with `SetWindowPos`. Both moves and
audience placement verify that the window is visible on the requested
monitor. Moves use the full monitor bounds, including the taskbar area, so
the presenter stays fullscreen after a swap. A failed audience placement
hides the window before returning an error so the presenter can recover.
Audience popups use `WS_EX_NOACTIVATE` and retain that behaviour when shown
again. The presenter's keyboard focus stays in the main window.

## Keeping it honest

`tool/sbom_build.dart` records the upstream URL, this commit and a SHA-256 tree
hash of this directory in the SBOM; `make sbom-verify` recomputes the hash, so
an edit here that is not committed alongside a regenerated SBOM fails the gate.

If you bump upstream, re-apply these changes, re-test the dual-screen
presenter on all three desktop platforms, and update the commit above.

The local delta is intended to disappear once equivalent window placement,
fullscreen, close and non-key hover behaviour has been accepted and released
upstream. Until then, the vendored copy keeps OciDeck reproducible without a
runtime or build-time dependency on an unpublished branch.

## Linux native video container

Primary and audience windows install a GtkOverlay with a GtkFixed sibling for
native webviews before adding the Flutter view to the window. This preserves
the FlView's parent and graphics surface when a video embed is opened. The
`webview_win_floating` fork reuses that sibling via window object data.

## macOS display transitions

The presenter waits for AppKit's fullscreen transition before moving the
window. Completion, cancellation and AppKit failures resolve the method call
once. Audience windows decline key and main status.
