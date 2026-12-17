# OciDeck — Build & Release

> **Status:** procedure, current — and the authority on the toolchain pin · **Status last reviewed:** 2026-11-08 · **Published by:** Stichting LibreKAT

How to build OciDeck from source and produce distributable apps.

On Apple Silicon use the pinned **native ARM64 Flutter SDK**, ahead of other
SDKs in `PATH`. A matching version number alone does not establish matching
architecture: an x64 SDK under Rosetta can hang subprocess-based checks. Inspect
`bin/cache/dart-sdk/bin/dart` with `file` and rerun with the native SDK if needed.
*(Documented 2026-11-08.)*

## Prerequisites

> **This section is the authority on toolchain versions.** `CONTRIBUTING.md`,
> [`CONTRIBUTING_GUIDELINES.md`](CONTRIBUTING_GUIDELINES.md) and
> [`DEVELOPMENT_SETUP_GUIDE.md`](DEVELOPMENT_SETUP_GUIDE.md) point here rather
> than repeating a number; when one of them disagrees with this section, this
> section wins, and when this section disagrees with `.tool-versions`, that file
> wins. *(Noted 2026-07-22: those documents had drifted into two different
> answers — "3.44+ / 3.12+" in one place and "3.44.6 / 3.12.2" in two others —
> without either saying which one mattered and why.)*

- **Flutter 3.50.3** (stable), recorded in `.tool-versions` and the CI
  workflows. It includes Dart 3.14.3. Use the Dart bundled with Flutter for
  `make format-check` so its output matches CI. Check the installed version
  with `flutter --version`.
- A desktop toolchain for your target:
  - **macOS**: Xcode.
  - **Windows**: Visual Studio with the "Desktop development with C++" workload.
  - **Linux**: see Flutter's Linux desktop prerequisites (GTK, clang, ninja, etc.).
- Enable the desktop target once if needed, e.g. `flutter config --enable-macos-desktop`.

## Get dependencies

```sh
make setup        # flutter pub get
```

OciDeck uses two **vendored plugin forks** under `third_party/`, wired as path
dependencies in `pubspec.yaml`: `desktop_multi_window` and `markdown_quill`.
The separate `dependency_overrides` section keeps `cnativeapi` on the same
pinned `nativeapi` fork. `flutter pub get` resolves these automatically — no
extra steps. See [`ARCHITECTURE.md`](ARCHITECTURE.md#vendored-forks).

## Run

```sh
flutter run -d macos     # or -d windows / -d linux / -d chrome
```

On macOS, debug and profile launches and the desktop lifecycle smoke test use
in-memory secret storage. Credentials entered in these sessions disappear when
the process exits. To test the actual login keychain, launch with
`--dart-define=OCIDECK_USE_NATIVE_KEYCHAIN=true`. Release builds use the login
keychain.

The pinned Flutter SDK includes the [framework semantics fix](https://github.com/flutter/flutter/pull/198077)
for orphaned accessibility nodes. `make build-macos` uses that SDK directly.

`tool/upstream_workarounds.json` records the active Flutter workarounds and the
checks required before removal. `make check-toolchain` requires a review for each
new Flutter pin. The macOS Impeller fix (#192522) still needs a stable backport
and native verification.

### Physical-display audit (#3216)

`captureDisplaySnapshot()` is the application entry point for display access.
It copies one enumeration and the current window center into an immutable
snapshot. Empty/failed detection, invalid bounds, duplicate identities and an
unknown or geometrically ambiguous presenter fail closed. Placement sends
opaque identities, never indices, to the native cover bridge. The bridge's live
lookup only validates those same identities and obtains current bounds; it
cannot reinterpret an old index as a different monitor. After an asynchronous
audience move, the presenter revalidates both identities and uses fresh bounds.
The main-window move also carries both identities into a native UI-thread
operation, so queued platform calls cannot apply unvalidated Dart geometry.
macOS waits for its fullscreen-exit event, then revalidates the same selected
Core Graphics IDs and uses current bounds; the transition has a deadline. Leaving presentation mode cancels a pending native move before restoring the window, so a late fullscreen-exit event cannot move it after cancellation.
Native identity values are temporary and never persisted.

The original search included data-view limits as well as physical displays.
The complete call-site sweep is recorded below; each row covers empty lists,
disappearance between read/use, and changed enumeration order.

| Location / operation | Guard or reason it cannot access a physical screen |
| --- | --- |
| `display_info.dart`: enumeration and window center | Shared capture; empty lists skip window-geometry access; failures/invalid identities or bounds become an empty snapshot. |
| `display_info.dart`: containment, presenter and next-screen selection | Pure operations on one immutable snapshot; no indexing without a match; unknown/overlapping geometry cannot select a presenter. Next-screen choice uses the current window position, never a saved index. |
| `display_info.dart`: audience placement and presenter movement | Both audience/presenter identities come from that snapshot. After an await, resolve the same identities again or refuse; use the new geometry without changing target. |
| `presenter_displays.dart`: initial loading and cycling | Refresh once per action; clear the cached button state on empty detection. The cache only drives button visibility. Busy moves cannot overlap. |
| `presenter_displays.dart`: move and rollback | Audience placement must succeed before moving the main window. Revalidate after the await. Restoration resolves the original presenter identity and the last confirmed audience identity in a fresh snapshot; neither may be replaced by another index or a new first-other-screen guess. Failure is logged and shown. |
| `fullscreen_presenter.dart`: eligibility | A snapshot is only an initial eligibility hint; it does not authorize later placement. Failed/unknown detection selects single-screen mode. |
| `fullscreen_presenter.dart`: audience creation | Capture at use, after asynchronous creation. Native refusal closes the hidden audience window and starts the existing single-screen fallback. |
| `display_info_io.dart`: enumeration, center and move | This is the sole nativeapi display adapter. It exposes native object identity; movement sends identities to the native UI-thread operation, without queued Dart geometry, index clamping or a vanished display's saved bounds. Window absence throws into the existing recovery path. |
| `document_editor_presenter.dart`: eligibility | Same snapshot-based eligibility; no stored display index or geometry is passed into the document route. |
| `presenter_document.dart`: audience creation | Same identity-based native placement; closes the newly created hidden window on failure and returns single-screen mode. |
| `platform/presenter_fullscreen_io.dart`: native move and exit | Tracks the native window for each move; exit cancels it before restoring fullscreen, with a bounded wait. A cancelled window-definition lookup cannot start a new move later. Cancellation and window close complete the Mac transition once and remove its observer, preventing a late geometry write. This path does not enumerate or choose a screen. |
| `display_info_web.dart` | Returns no physical displays; browser presentation remains single-window and move is a no-op. |
| `display_window_service.dart`, `editor_panel_view_limit.dart`, `display_window_spec.dart` | False positives: limit data rows/bullets/chart categories. They never enumerate or position physical monitors, so hot-plug and display-index drift cannot occur here. |
| Vendored `window_coverScreen` on macOS, Windows and GTK | Resolve both requested identities in the current native list; reject missing/equal identities or invalid bounds. macOS additionally checks the display is online; Windows checks `GetMonitorInfo`; GTK verifies the selected monitor object still matches at use. |

Regressions cover empty lists, removal while at least two other screens remain,
reordering, changed geometry after an await, failure cleanup and native identity
resolution. Run `flutter test test/display_info_test.dart
 test/fullscreen_presenter_test.dart test/native_display_selection_test.dart`
and, on macOS, `OCIDECK_STYLE_TESTS=1 swift test --package-path
third_party/desktop_multi_window/macos/desktop_multi_window`. These tests are a
code sweep; a physical two-monitor hot-plug trial is a separate acceptance task.
OS reconfiguration is not an atomic transaction across two windows.

## Web

OciDeck also builds for the browser. Use the hardened target:

```sh
make build-web        # WASM + JavaScript fallback, content hashes, strict CSP
```

Note this target has prerequisites: it first runs `deps-verify-offline` (bundled-JS
integrity against the manifest) and `sbom-verify` (SBOM drift), either of which can
fail the build *before* Flutter is invoked. Afterwards it runs
`tool/pack_web_release.dart` (see [What travels with the bundle](#what-travels-with-the-bundle))
and normalises file permissions.

The release uses `--wasm --web-content-hash --no-deprecated-js-interop` alongside
`--no-web-resources-cdn --csp`. WASM uses skwasm in Chrome/Edge 137+, Safari
26.2+ and Firefox 147+; the loader checks capabilities and retains the JavaScript
+ CanvasKit fallback for older browsers. The default WASM optimization level O2
keeps runtime type and bounds checks. Browser platform choices use
`dart.library.js_interop`, which is true for both web compilers.

Content-addressed entrypoints and assets prevent mixed cached releases. The
packer refreshes the precache manifest after adding the licence/SBOM/build
metadata; `SHA256SUMS` is excluded from that manifest to avoid a hash cycle. Stable
URLs (including the self-hosted engines) revalidate; hashed files may be cached
for a year. The shipped Apache configuration supplies MIME types, gzip when
mod_deflate is enabled, and these cache rules. See [HOSTING.md](HOSTING.md) for
other hosts and the previous-release retention used by the deploy script.

The following flags keep the bundle **self-contained and CSP-safe**:

- `--no-web-resources-cdn` self-hosts CanvasKit instead of fetching it from the
  gstatic CDN, so the renderer is served from the app's own origin.
- `--csp` emits a loader with no `eval()`/inline scripts, so it runs under the
  strict Content-Security-Policy declared in `web/index.html` (`script-src 'self'
  'wasm-unsafe-eval'`, no `unsafe-inline`/`unsafe-eval`).

The UI font (Roboto) and interface-flag emoji slice are bundled. The browser
probes verify no external requests at startup. Text outside the bundled fonts
can still trigger Flutter's dynamic font fallback; air-gapped installations
need local fonts covering the scripts used by their decks. Remote deck media is blocked on web by that CSP by design;
to allow it, add `https:` to `img-src`/`media-src` in `web/index.html`.

Serve `build/web/` from any static host. The web build supports editing, preview,
HTML export, and presenting in a single window. Dual-screen presenter mode and
direct filesystem project folders are desktop-only; use **Open** / **Save** via
the browser file picker on web.

**Loading splash.** Engine loading and application initialization take time; without something on screen in the meantime, that reads as a
plain white page — "it's broken", not "please wait" (#589). `web/index.html`
ships a static `#splash` layer under the app surface (`z-index: -1`) that
Flutter's own painting covers once it starts, so nothing needs to remove it. It
carries no `<script>` — the CSP's `script-src` has no `'unsafe-inline'`, so an
inline script would silently fail to run. `test/web_index_splash_test.dart` guards
both the layer's presence and its script-free body without needing a full web
build.

### What travels with the bundle

A bundle you hand to someone else is not just the app. `make build-web` finishes
by running `tool/pack_web_release.dart`, which puts four things in `build/web/`:

| Artefact | Why it must travel |
| --- | --- |
| `LICENSE.md` | Without its licence terms the bundle is not redistributable. This is the condition under which the dependencies themselves travel, not a courtesy. |
| `SOURCE.md` | `main.dart.js` is compiled; this says where the source is. EUPL-1.2 article 5 asks for the source or an indication of it when the Work is distributed **or communicated**, and article 1 counts hosting as communicating. Without it the licence grants a right to study and adapt that the recipient cannot exercise. |
| `THIRD_PARTY_NOTICES.md` | The attribution those dependencies require. See [LICENSE_COMPLIANCE.md](LICENSE_COMPLIANCE.md). |
| `sbom/` (CycloneDX, SPDX, Markdown) | The CRA inventory belongs to the exact build you hand out, not to the repository it came from. Served under `/sbom/`. See [SBOM.md](SBOM.md). |

It also **removes** `.last_build_id`, which Flutter leaves behind. That file is
an md5 over, among other things, the absolute path of the output directory on
the machine that built it, so two people building identical source get different
values. Sealed into `SHA256SUMS` it would guarantee that anyone who builds their
own copy can never reproduce a published digest — for a reason that has nothing
to do with the code.

The step ends by writing `SHA256SUMS` over the finished bundle, so it must stay
the last thing that touches file contents. It prints the sha256 of `SHA256SUMS`
itself — put that one value in the release announcement.

### Verifying a bundle you downloaded

`SHA256SUMS` is in the ordinary `sha256sum` format, so no OciDeck-specific tool
is needed:

```sh
cd ocideck-web && shasum -a 256 -c SHA256SUMS    # macOS/BSD
cd ocideck-web && sha256sum -c SHA256SUMS        # GNU coreutils
```

Every line must say `OK`. A `FAILED` line names the file that differs; a
`No such file` line names one that is missing.

That catches files that changed or went missing, but not a file that was
*added* — `SHA256SUMS` says nothing about a path it never mentions. Comparing
the path column against what is actually on disk closes that, again with
ordinary tools:

```sh
diff <(cut -c 67- SHA256SUMS | sort) \
     <(find . -type f | sed 's|^\./||' | grep -v '^SHA256SUMS$' | sort)
```

From a checkout, with the bundle in `build/web`, one command does both that and
the presence of the licence, source indication and SBOM:

```sh
dart --disable-dart-dev tool/pack_web_release.dart --check
```

The direct Dart invocation avoids starting unrelated native-asset build hooks.

**What this proves, and what it does not.** It lets you check that your copy is
complete and undamaged. On its own the list proves nothing — it only says
something once you set it against a value from another channel. It is **not a
signature**: whoever can replace the bundle can replace `SHA256SUMS` with it.

So compare the sha256 of `SHA256SUMS` itself against the value published in the
release announcement — one 64-character value, read over a channel other than
the one you downloaded from:

```sh
shasum -a 256 SHA256SUMS
```

That catches a damaged download, a modified mirror, and a third party rehosting
a changed bundle. It does **not** catch a compromise of our own publishing
chain: whoever can change both the download and the announcement changes both,
and you would see them agree. Only a signature or a reproducible build helps
there, and OciDeck now has both: every release manifest carries a minisign
signature (`SHA256SUMS.minisig`, #1014 — see [Signing the release
manifest](#signing-the-release-manifest-minisign)), and the web bundle is
content-reproducible within a fixed build environment (next section).

### Reproducible builds (web)

A signature says *who* stands behind the bytes. A reproducible build says
something stronger: rebuild from the same source and you get the same bytes, so
you need not trust our build machine at all. Building from source is already the
route KNOWN_LIMITATIONS points to; this makes it *verifiably identical*.

The hardened web bundle is content-reproducible **within a fixed build
environment**: two clean builds of the same source produce byte-identical files —
`main.dart.js`, CanvasKit, the service worker, the tree-shaken fonts and every
asset. One value used to differ every build: `serviceWorkerVersion` in
`flutter_bootstrap.js`, a random cache-buster for Flutter's (deprecated) service
worker. `tool/pack_web_release.dart` now normalises it to a value derived from
the service worker's own content — deterministic, and still a correct cache-buster
(it changes exactly when the service worker changes). This sits beside the
existing `.last_build_id` removal, which strips another build-machine-specific
value for the same reason.

**Verify it yourself.** Rebuild with the pinned toolchain and compare the
bundle-internal `SHA256SUMS` (which hashes each file's content) against the one in
the release you downloaded:

```sh
make build-web
shasum -a 256 build/web/SHA256SUMS      # compare this against the downloaded bundle's
```

If they match, the published bundle's contents came from this source, without
trusting our build machine. Verify the release-level `SHA256SUMS.minisig` on top
(above) to confirm the archive you downloaded is the one we published.

Set your expectations honestly: this is conclusive when you build with the pinned
toolchain from the same source. `main.dart.js` is deterministic — clean rebuilds
produce the same bytes, and the host OpenCV native-assets build does not enter the
web output (see *Scope, honestly* below). What this project has **not**
cross-checked is a build in a *different environment* — chiefly a different OS,
but also any machine not yet compared (the largest machine-specific input, the
absolute build path, was empirically found not to leak into the output, #1027;
dart2js is expected to be platform-independent, but that has been measured on one
machine only). So treat a **match** as the strong signal, and a **mismatch** as
"confirm you matched the build environment — toolchain, OS, and try another clean
checkout — then compare again", not as immediate proof of tampering.

**Scope, honestly.** Reproducibility is always relative to a build environment,
never "any machine, any tools". The Flutter toolchain is pinned
(`make check-toolchain`), dependencies are locked
(`flutter pub get --enforce-lockfile` on the release lane), and the source is
committed — so a same-machine rebuild from the same source is byte-identical
(verified). The native-assets layer (the `dartcv4` OpenCV build via CMake) builds
a *host* FFI library; web has no `dart:ffi`, so it is **not** part of the web
output and does not affect web reproducibility. (An earlier suspicion that it did
was traced to a contaminated experiment — a concurrent edit to a `lib/` source
file between builds — not the native-assets layer; #1033.) The edge that remains
is a build in a *different environment* (a different OS, or a machine not yet
cross-checked), so a mismatch in the recipe above points first at a
build-environment difference, not tampering. The reproducibility that *is* achieved
covers the bundle
**contents**, not the `.tar.gz` wrapper the release workflow adds (its mtimes and
gzip header are not normalised — and need not be, since verification compares
extracted contents). The full investigation and the per-platform weighing (why
macOS and Windows are deliberately out of scope) live in the repository at
`assurance/reproduceerbare-builds.md`.

### Response headers the host must add

The CSP in `web/index.html` is delivered via a `<meta>` tag, which covers most
directives — but browsers **ignore `frame-ancestors` (and `sandbox`/`report-*`)
when they arrive via `<meta>`**. To actually prevent clickjacking, the static
host must send these as HTTP **response headers** for the app's HTML:

```
Content-Security-Policy: frame-ancestors 'none'
X-Frame-Options: DENY
Strict-Transport-Security: max-age=63072000; includeSubDomains
```

`Strict-Transport-Security` has no `<meta>` equivalent at all — a browser only
honours it as a response header — so without the host sending it, the first
plaintext request stays available to whoever is on the path. `Referrer-Policy`
is the exception in this list: the bundle already ships it as a meta tag.

(When embedding the bundle inside Nextcloud, replace `'none'` with the host
origin instead of dropping the header.) Ideally serve the **entire** CSP as a
response header rather than relying on the meta tag. Example snippets:

- **nginx**: `add_header Content-Security-Policy "frame-ancestors 'none'" always; add_header X-Frame-Options "DENY" always; add_header Strict-Transport-Security "max-age=63072000; includeSubDomains" always;`
- **Caddy**: `header Content-Security-Policy "frame-ancestors 'none'"`, `header X-Frame-Options "DENY"` and `header Strict-Transport-Security "max-age=63072000; includeSubDomains"`
- **Apache**: the bundle already **ships these** — see below.

**Apache: shipped in the bundle.** `web/.htaccess` carries the full set (the
entire CSP as a header, `X-Frame-Options: DENY`, `X-Content-Type-Options:
nosniff`, `Referrer-Policy: no-referrer`, a `Permissions-Policy`, and HSTS).
`flutter build web` copies it to `build/web/.htaccess`, so on an Apache host it
takes effect with no extra step — **provided** `mod_headers` is enabled and
`AllowOverride` for the web root permits `FileInfo` (or `All`). Where
`AllowOverride` is `Off` (the hardened default), `.htaccess` is ignored; copy the
same directives into the vhost/server config. `check_web_hardening.dart` fails
the build if the shipped `.htaccess` loses a header or its CSP drifts from the
`<meta>` one.

See [`HOSTING.md`](HOSTING.md) §3 for what `preload` would additionally commit
you to, and why it is not the default recommendation. Cross-Origin-Embedder-Policy
(`require-corp`) is deliberately **not** shipped — it can break cross-origin
resources and needs testing first.

> A plain `flutter build web` still works, but it falls back to the gstatic CDN
> and an `unsafe-*` loader — use `make build-web` so the hardening stays pinned.

### Deep link: app plus presentation in one URL

`https://<host>/?deck=<url>` opens OciDeck *and* fetches the presentation at the
address you pass (URL-encode it — see [USER_GUIDE.md](USER_GUIDE.md) for the
user-facing explanation, including how to encode a source URL that carries its
own query or fragment). The same import gate applies as for *Open via URL*: the
safety scan, the Marp check, and the CORS rules below. After a successful open
the parameter is removed from the address bar, so a reload does not fetch the
file again as an extra tab. Example:

```
https://ocideck.librekat.nl/?deck=https%3A%2F%2Fexample.org%2Fdeck.ocideck
```

### Fetch-proxy for URL import (optional, recommended)

In the browser, *Import from URL* works directly only for sources that allow
CORS. To be able to open a deck from **any** URL, deploy the SSRF-guarded
fetch-proxy alongside the static bundle — see
[`server/fetch-proxy/README.md`](../server/fetch-proxy/README.md). The web app
falls back automatically to the same-origin path `/fetch-proxy?url=…`. Without
the proxy everything still works, and the error message explains the CORS
restriction.

*(Translated 2026-07-22: these two sections were the only Dutch inside an
otherwise English document.)*

## Quality gate

```sh
make check        # format-check + analyze + conventions + method-length + dead-code + coverage
```

## Building release apps

Each platform has a `make` target. Native desktop bundles normally build on
their own OS; the Debian 13 Docker builder provides a Linux environment on a
host with Docker:

```sh
make build-release  # verified web bundle + macOS .app
make build-macos     # flutter build macos --release    → build/macos/Build/Products/Release/*.app
make build-windows   # flutter build windows --release  → build/windows/x64/runner/Release
make build-linux     # flutter build linux --release    → build/linux/x64/release/bundle
make build-linux-debian13  # native Linux app built inside Debian 13 → outputs/ocideck-local-builds/
make package-linux VERSION=<v>   # AppImage + .deb + .rpm from that bundle → dist/
make build-web       # hardened web bundle              → build/web
make build-all       # web + this machine's native desktop target
```

macOS releases retain both Intel (`x86_64`) and Apple Silicon (`arm64`).
The Flutter project configuration pins `enable-macos-arm64-only: false`, which
takes precedence over host preferences and environment variables. The
Release/Profile Xcode configuration selects both CPUs.
The release gate requires both architectures in the main executable, startup
frameworks, and the bundled helpers. It also checks that both slices of each helper target
the app's minimum macOS version or earlier. CI checks the packaged app again
before upload. When changing the Whisper build, run local transcription of a
short WAV file from the packaged app on the minimum supported macOS version.
Debug builds keep their normal host-only setting.

`make package-linux` needs a bundle from `make build-linux` first (it is not a
prerequisite, so the release job does not build twice) and the packaging tools
on the machine — see [Linux packaging](#linux-packaging).

`make build-linux-debian13` uses the current checkout and the builder from
[`scripts/debian13_builder/`](../scripts/debian13_builder/README.md). It writes
an ordinary Linux app bundle and tarball. The dedicated release archive is built
on Debian 13 (Trixie) and checked in a separate Debian 13 environment. The
output is x86-64, including when
Docker runs on an ARM host through emulation; it does not run on ARM Linux.

Debian 12 no longer has a dedicated release archive. The generic Linux archive
requires glibc 2.38 or newer. Debian 12 supplies glibc 2.36.

Use `make build-release` for the normal manual release path on macOS. It runs
`make check-web` first, so the browser bundle is built with
`--no-web-resources-cdn --csp` and then verified for the strict CSP,
self-hosted CanvasKit, and bundled UI font before the macOS app is built.

`make build-all` builds the web bundle plus whichever desktop target matches the
host OS (web + macOS on a Mac, web + Linux on Linux). A desktop bundle cannot be
cross-compiled, so a bundle for another OS must be built on that OS — which is
what the release workflow does across runners (see [Cutting a
release](#cutting-a-release)). Artifacts land under `build/<platform>/`.

### macOS notes

- **Swift Package Manager is the only plugin integration** for this project
  (SPM since #1733); it is Flutter's default and `pubspec.yaml` no longer turns
  it off. The vendored `desktop_multi_window` fork is based on upstream 0.3.1
  and includes its SwiftPM layout, so every current macOS plugin resolves as a
  Swift package. There is no CocoaPods integration: `macos/Podfile`, the `Pods`
  project and the `post_install` corrections it carried (the `DartCvMacOS`
  linker silencing and the Metal-toolchain search-path strip) are gone —
  `pod install` is no longer part of a macOS build.
- **Distribution**: a `.app` that opens on *other* Macs without a Gatekeeper
  warning must be Developer-ID-signed and notarised. That whole chain is
  automated — run `make notarize-macos`. See [Signing and notarising the macOS
  app](#signing-and-notarising-the-macos-app) below for the one-time setup.

The pinned AppFoundation settings plugin checks the running app's signing team
and application group before opening the shared settings container through
`FileManager`. The Developer ID release gate checks both Mach-O signatures for
team `AMT83P4B3L` and the LibreKAT settings group. Development and ad-hoc builds
use OciDeck's own settings file. Apple documents group sharing between sandboxed
and unsandboxed macOS apps. [Apple App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)

### Signing and notarising the macOS app

`make build-macos` signs the app **ad-hoc** (`CODE_SIGN_IDENTITY = "-"`), which
runs only on the machine that built it. To hand the app to anyone else it must be
signed with a **Developer ID Application** certificate, built with the **hardened
runtime**, and **notarised** by Apple with the ticket stapled into the bundle —
otherwise Gatekeeper reports it as "damaged". `make notarize-macos` does the whole
chain (`scripts/notarize_macos.sh`): clean build → normalise the bundled PDFium
framework to lower case → check every bundle link → inside-out sign of every
embedded framework and then the bundle → local signature check → notarise →
staple → verify the way Gatekeeper does → launch probe.

Three of those steps exist because of v0.6.4, which was signed, notarised and
stapled — and did not start on macOS 27 (#2115). `pdfium_flutter` links its Swift
plugin against `-framework PDFium` while Flutter's native-assets step writes the
same framework as `pdfium.framework`; on a case-insensitive build volume the two
land in one directory and the bundle ships `PDFium.framework/Versions/A/pdfium`.
macOS 26 loads that anyway; macOS 27's dyld requires the leaf name of a hardened,
notarised binary to match exactly and aborts with `Library not loaded:
@rpath/PDFium.framework/PDFium`.

- **Normalise.** Before signing (renaming breaks the seal), the script renames
  directory, binary and symlink to `pdfium`, sets `CFBundleExecutable` and the
  install name to match, and rewrites the load command in the main binary with
  `install_name_tool -change`. Lower case is the spelling the framework already
  carries everywhere except that one load command.
- **Check every bundle link** (`check_bundle_links`). Every `@rpath`,
  `@executable_path` and `@loader_path` reference in every Mach-O file of the
  bundle must resolve to a file that exists **with exactly that spelling, per path
  component**. `test -e` is satisfied by the wrong case on APFS; `find -name`
  compares against the directory entries themselves and is not, so the check
  walks component by component. It guards the whole class, not just PDFium: a
  future plugin that links under one spelling and ships under another fails the
  release on the build machine, not on a user's Mac.
  `test/notarize_bundle_links_test.dart` runs the real bash functions against a
  fixture bundle with a fake `otool`.
- **Launch probe.** After stapling, the main binary is started directly (not via
  `open`, so its own exit status is visible), given six seconds, and terminated.
  A dyld refusal exits non-zero within a second with `Library not loaded` on
  stderr, which fails the release. Only in a graphical session (`launchctl
  managername` = `Aqua`; the Mac runner is a LaunchAgent in the user session, so
  a release build briefly shows a window there); `OCIDECK_SKIP_LAUNCH_PROBE=1`
  skips it. Be honest about what it proves: on this build machine (macOS 26.6)
  dyld still loads the faulty v0.6.4 layout, so the probe would not have caught
  #2115 here — the link check does. The probe stays because a valid signature
  says nothing about loading.

**One-time setup.**

1. **Certificate.** In Xcode → *Settings → Accounts*, add the Apple ID of the
   Developer Program membership, then *Manage Certificates… → + → Developer ID
   Application*. Confirm it landed:

   ```sh
   security find-identity -v -p codesigning
   # → Developer ID Application: <name> (<TEAMID>)
   ```

2. **Notary credentials.** `notarytool` must authenticate to Apple. The simplest
   is an app-specific password (create one at <https://account.apple.com> →
   *Sign-In and Security → App-Specific Passwords*), stored once in the
   **file-based login keychain** under a profile name:

   ```sh
   xcrun notarytool store-credentials \
     --keychain "$HOME/Library/Keychains/login.keychain-db" ocideck-notary \
     --apple-id "<apple-id-email>" --team-id <TEAMID>
   # paste the app-specific password when prompted
   ```

   The `--keychain` flag is not optional: without it `notarytool` saves into the
   session-bound data-protection ("Local Items") keychain, which disappears
   after a session or runner restart. The script reads the profile back from the
   default file keychain.

**Then, per release:**

```sh
make notarize-macos            # clean build + sign + notarise + staple + verify
# → build/macos/Build/Products/Release/OciDeck.app   (stapled, distributable)
# → build/macos/dist/OciDeck.zip                      (zipped for hand-off)
```

A successful run ends with `source=Notarized Developer ID`. The script defaults
to the identity `Developer ID Application: Brenno de Winter (AMT83P4B3L)` and the
profile `ocideck-notary`; override with `OCIDECK_SIGN_IDENTITY` /
`OCIDECK_NOTARY_PROFILE` for another signer or CI.
`scripts/notarize_macos.sh --skip-build` signs and notarises whatever is already
in `build/` without rebuilding.

Signing and publication check the microphone and camera entitlements in both
signed architectures and the usage descriptions in the app. For capture
changes, open the notarised ZIP's app in a clean macOS user profile. Verify
that explicitly starting microphone recording or enabling the camera in a
test call prompts for permission. Check that granting it produces audio or
video frames and that denying it produces a clear message. Record the
artifact version, macOS version and results in the release evidence.

After an interrupted submission, keep the same worktree, commit, `build/`
contents, signing identity and keychain profile, then run
`scripts/notarize_macos.sh --resume-notary` (add `--no-package` when CI packages
the app). The saved submission ID and archive hash live under
`git rev-parse --git-path ocideck-notary`; resuming neither rebuilds nor submits
again. A new clean build is blocked while an unfinished transaction exists.
Stapling and packaging interruptions also resume from the preserved bytes.
Do not remove this metadata or the original submission archive to bypass a
failure. If submission returned no trustworthy ID, reconcile Apple's history
manually before any new submission. A leftover `script.lock` requires checking
that the previous process has stopped before removing that lock directory.

The recovery tests use simulated Apple commands. An actual resumed Apple
submission on a separate Mac remains required before claiming this route is
operational; the user's laptop is not a fallback runner.

When the preflight (`--preflight`, also run by `release_auto.sh`) reports a
`notarytool` failure it shows Apple's real output and routes the fix to the
cause (#2296): a **403 about a required agreement** means the Account Holder
must accept the current agreements in App Store Connect — re-saving
credentials cannot fix that; a **missing or invalid profile** is repaired
with `store-credentials` as above; a **401/credentials** failure means the
Apple-ID, app-specific password or team-id is wrong; a **network** error is
retried later. Anything unrecognised is shown raw, without a guessed cause.

### Windows / Linux notes

- Windows: distribute the contents of `build/windows/x64/runner/Release/`, or
  wrap that same bundle in the installer — see [Building the Windows
  installer](#building-the-windows-installer) below.
- **Windows-bestandsassociaties**: importeer
  [`windows/file-associations.reg`](../windows/file-associations.reg) (paden
  aanpassen) of neem de sleutels op in de installer. `.ocideck` opent dan
  direct met OciDeck; `.md` krijgt OciDeck als "Openen met…"-optie zonder de
  standaard over te nemen. De app opent het meegegeven pad bij het starten.
  macOS regelt hetzelfde via `CFBundleDocumentTypes` in `Info.plist`
  (`.ocideck` = Owner, `.md` = Alternate) — dat zit al in de app-bundel.
- Linux: distribute `build/linux/x64/release/bundle/` (shipped as a tarball), or
  build an AppImage, a `.deb`, an `.rpm` and a Flatpak bundle from it with
  `make package-linux` — see [Linux packaging](#linux-packaging).

### Building the Windows installer

Unpacking a folder and making your own shortcut is a poor way to install
anything, so the Windows bundle can be wrapped in an ordinary installer (#1208):
Start menu shortcut, the file associations, and a clean uninstall through
*Programs and Features*. Needs [Inno Setup 6.3 or
newer](https://jrsoftware.org/isdl.php) on the machine — the release job pins
7.1.0, and the packager finds either major under either Program Files root — and
runs **on Windows only**, in the same bash `make build-windows` runs in (Git Bash
or MSYS2).

```sh
make build-windows            # -> build/windows/x64/runner/Release/
make build-windows-installer  # -> dist/ocideck-windows-x64-setup-<version>.exe
```

The second target deliberately does **not** depend on the first, for the same
reason `package-linux` does not depend on `build-linux`: it should package
exactly the bundle you just built and looked at, never quietly make a new one.
The version comes from `pubspec.yaml`, so the installer is not a second place to
bump a version number.

The script is `scripts/build_windows_installer.sh`; the installer itself is
declared in [`packaging/windows/ocideck.iss`](../packaging/windows/ocideck.iss).
It installs machine-wide by default (Program Files, associations for every user)
and offers a per-user install to anyone without admin rights — the registry keys
use Inno's `HKA` root, so one key list serves both. Those keys are the same set as
[`windows/file-associations.reg`](../windows/file-associations.reg), which stays
the hand-import route for people running the raw bundle.

**It is a dumb, offline installer, and that is a boundary rather than a gap.** No
auto-update, no version check, no release feed, no network access at all — see
[SECURITY.md](../SECURITY.md#how-a-fix-reaches-you).
`test/windows_packaging_test.dart` holds every property in this section: the two
association routes agreeing, the installer sourcing the build output whole rather
than a hand-picked file list, and the absence of any downloader or `[Code]`
section. Whether the installer *actually installs* is still a manual check on a
Windows machine — nothing verifies that automatically.

**The release candidate builds it too.** The forge has no Windows runner, so
`.github/workflows/release.yml` builds the Windows zip and installer on the
GitHub mirror for the exact merged commit and stores them as Actions artifacts.
The forge fetches and verifies those bytes before a version tag exists. The
explicitly dispatched publication reuses the verified candidate; it does not build a
second Windows binary.

**Why the installer is built before the zip.** The packager signs `ocideck.exe`
and the DLLs *in place* when a certificate is configured. Zip first and you ship a
zip of unsigned binaries next to a signed installer — two downloads that are not
the same build. `test/windows_packaging_test.dart` pins that order.

**Provenance, with no certificate.** An installer asks for elevation, and an
unsigned one that asks for elevation teaches a worse habit than an unsigned app
you unzip yourself — people are trained to click through installer prompts. The
answer is not to withhold the installer but to anchor it: it lands in `dist/`
before the `Checksums` step, so it is listed in `SHA256SUMS` and therefore covered
by the minisign signature over that manifest, and the release notes carry the same
"verify your download" instruction the zip has. That signature is what stands in
for the Authenticode certificate this project has weighed and declined. A
published installer that was neither signed nor in the manifest would have no
provenance at all — a step backwards from the zip rather than a convenience, which
is why the fetch job refuses to finish unless *both* Windows files are there.

#### Signing it (optional)

Signing is off by default and the script says so loudly when it produced an
unsigned installer, so nobody ships one believing otherwise. Windows signing
remains the weighed decision recorded under [Signing status of the published
artifacts](#signing-status-of-the-published-artifacts) — the hook exists so that
a certificate is the only thing still missing, not a rewrite.

With a certificate present, set its thumbprint from the Windows certificate store
and the script signs `ocideck.exe`, the DLLs beside it, and the finished
installer, in that order:

```sh
OCIDECK_WIN_SIGN_SHA1=<certificate-thumbprint> make build-windows-installer
```

| Variable | Meaning |
| --- | --- |
| `OCIDECK_WIN_SIGN_SHA1` | Certificate thumbprint in the Windows certificate store. Unset = unsigned build with a warning. |
| `OCIDECK_WIN_SIGN_TIMESTAMP_URL` | RFC 3161 timestamp server. Defaults to DigiCert's. |
| `OCIDECK_SIGNTOOL` / `OCIDECK_ISCC` | Paths to `signtool.exe` / `ISCC.exe`, if they are not found automatically. |

There is deliberately **no** way to hand the script a `.pfx` and a password.
Since June 2023 every publicly trusted code-signing key must live on a hardware
token or an HSM, which prompts for its own PIN, so the signing material never
becomes an environment variable, a file in the tree, or a runner secret — the
same line `scripts/notarize_macos.sh` holds on macOS. Timestamping is not
optional either: without it a signature dies with the certificate, and since
March 2026 a code-signing certificate lasts at most 460 days.

Signing is all-or-nothing. Once a thumbprint is configured, a file that fails to
sign fails the build, because a half-signed installer looks trustworthy in
exactly the places people check.

### App icons

Six icon sets — macOS, Windows, Linux, web, iOS and Android — are cut from a
single master by one script. Run it after any change to the mark:

```bash
./scripts/regenerate_icons.sh
```

Then commit whatever it changed. It needs ImageMagick (`brew install
imagemagick`) and nothing else, and it is safe to run at any time: re-running it
without changing the master reproduces the committed macOS set byte for byte.

**The master is `macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png`**,
not `assets/images/ocideck-logo.png`. The latter is the black-and-white logo
shown *inside* the app. The 1024 px master is the platform icon: the unchanged
KAT drawing in EU yellow (`#FFCC00`) on an opaque EU-blue (`#003399`) plate.
Every platform size is a reduction of that master, never an enlargement. If you
replace it, keep the drawing at **87.7%** of the canvas height and centred.
Opaque is required: it keeps the mark stable on light and dark system surfaces,
and iOS rejects an icon with an alpha channel outright.

`test/platform_icon_branding_test.dart` holds every target against the mark
afterwards. It compares the drawing itself — trimmed, flattened to a greyscale
fingerprint — so a target left behind at the next rebrand fails instead of
shipping, which is exactly what happened to Linux and Windows in June: the
rebrand regenerated only macOS and web, and those two carried the previous logo
for a month with nothing turning red.

`ios/` and `android/` are not supported build targets — the Makefile has no
target for them and the README does not list them. Their icon sets are kept in
step anyway: a set nobody watches is how this went wrong the first time.

## CI

Before a merge, run `make check-full` locally on the exact pull-request head.
The Forgejo Linux gate runs nightly and on demand; the release script requires
its success on the exact `main` commit. The Mac golden gate still runs after
merges to `main`. The standalone Forgejo `ci.yml` and GitHub `ci.yml` are
available for manual diagnosis and do not automatically run on a release tag.

The release candidate is the final, blocking gate: `release_auto.sh` dispatches
`.forgejo/workflows/release.yml` on the exact merged commit before tagging. Its
Mac gate runs `make check-no-coverage` and `make test-golden`; the remaining jobs
build and check every supported distribution. The GitHub mirror supplies the
Windows candidate artifact. See [CHECKS.md](CHECKS.md#continuous-integration).

## Cutting a release

Release time limits must retain generous margins: native builds have four
hours, package installation probes also have four hours, complete Linux and
Windows test jobs have five hours, and the Windows
artifact collector allows another 90 minutes for queuing and transfer. The
local orchestrator allows 12 hours for prerequisite gates and 16 hours for the
complete candidate chain. These are safety ceilings, not expected durations.
Keep at least twice the observed cold-run duration available, including
packaging, artifact uploads and cache writes. An outer watcher must also cover
its inner jobs and runner queues; never shorten it to the expected build time.

### `make release TAG=vX.Y.Z` — the orchestrator (#1161)

`make release TAG=vX.Y.Z` (a thin wrapper over `scripts/release.sh`) runs the
front of this chain so it happens the same way every time:

1. **Tag-guard** — refuses anything that is not a clean, strictly-higher release
   tag, without changing a thing: the tag must be `vX.Y.Z` (no pre-release/build
   suffix), must equal `v` + the version in `pubspec.yaml`, must not already
   exist, and must be a legal one-axis bump from the last release — the last
   check delegated to `make check-version-bump` (`tool/check_version_bump.dart`),
   so the semver rules live in exactly one, tested, place.
2. **Phase 1 (local, non-destructive)** — `make catalogs-outdated` (advisory),
   `make check-release`, `make build-release`, `make notarize-macos`.

The **irreversible, outward** steps are printed as ordered next steps rather than
fired automatically — pushing the tag, replacing the app in `/Applications`, and
the public distribution below. This is the **guided** variant: it removes the
repeatable toil (guard + validate + build) and keeps the irreversible acts
deliberate. Run the numbered steps it prints, then the sections below.

### `scripts/release_auto.sh` — the unattended variant (#1161)

When you want the *whole* chain to run hands-off, `scripts/release_auto.sh` is
the automated counterpart. It fronts **all** the interaction — a menu picks the
next SemVer level (patch/minor/major; there is no fourth digit, the project
promises strict three-part SemVer) and one prompt takes the minisign key
password — and then runs everything without another question, through the public
tag push, the signing and the web deploy. The password is held only in memory
and fed to `minisign` on standard input; the macOS notarisation leans on this
Mac's keychain items and asks for nothing.

If a version bump reached `main` but its tag was never created, the next release
normally stops. When later product changes make resuming that untagged release
unsafe, use `--supersede-untagged patch` for a new patch release. The script
checks that the old version is untagged on both Forgejo and the GitHub mirror;
it never moves an existing tag.

*Before* the password it refuses to start while another Flutter or Dart process is
working in this same worktree. Phase 1 builds clean, and a clean build begins with
`flutter clean`; a `flutter run` you left open keeps refilling `.dart_tool`, which
`flutter clean` reports but survives with exit 0, so the next `dart run` dies on a
half-deleted `hooks_runner` cache ten minutes later — as the v0.4.4 run did. Close
the other process and start again. `scripts/notarize_macos.sh` checks the same
invariant directly (is `.dart_tool` actually gone?) so it also holds when you run
that script by hand.

Automatic releases run `make check-release` and then the clean notarization
build. They do not run `make build-release` in between: notarization would
immediately discard that build. The manual target remains available.

Phase 3 deploys the exact web archive from the validated release. It checks the
complete release manifest, the archive's SHA256, safe archive paths and file
types, and the embedded version before using `deploy_web.sh --bundle-dir`.
No local web rebuild or checkout is needed. A matching live version alone does
not skip deployment: the live bundle manifest must also match exactly. The
existing atomic server swap, rollback and live-content checks still apply.

The download-page update commits to the website repository; its separate deploy
workflow runs asynchronously. Release automation waits for the actual public download links within the
configured `WEBSITE_WAIT_SECONDS` deadline, without starting a second
publication or treating the repository update as proof that the site is live.

`--status` runs its probes in parallel under one fixed total deadline
(`STATUS_TOTAL_SECONDS`, default 60 s). Every probe reports independently —
proven, demonstrably absent, or `[?]` unknown with its reason — so a hung
Forgejo endpoint (in v0.6.14 `/actions/tasks` stalled while the rest of the
API kept answering) can never hold the whole status report hostage, and an
unreadable probe is never mistaken for "absent".

At the start of pre-flight, before the password, the script clears a **native-assets CMake cache
left by a previous package version**. `hooks_runner` keys its shared build
directories on a hash of the build configuration, not on the package version,
and each configuration has its own hash: after a bump of a package with a CMake
build hook (`dartcv4`), `dart run` and `flutter test` rebuild their hash and go
green while `flutter build macos` still meets the old cache and cmake refuses
(*"The source … does not match the source … used to generate cache"*). The
0.6.6 run died on exactly that in `make build-release`, after ninety green
minutes of `make check-release`. `scripts/prune_stale_hook_cache.sh` compares
each cache's source with what `.dart_tool/package_config.json` resolves and
removes only `CMakeCache.txt` and `CMakeFiles/` of a mismatching one, so `_deps`
and the OpenCV archive stay and the next build reconfigures instead of
redownloading. The same script runs from the gate lock (`make check`) and from
`make sbom`, `sbom-verify` and the desktop `build-*` targets; `--check` only
reports. A tree without `package_config.json` is left alone.

Before the password, the chain refuses to start past **known, unmerged fix
work**: open issues or pull requests carrying the `release-blocker` label, and
`fix/*` branches on origin whose head is not in `origin/main`. v0.6.5 was cut
while `fix/pdfium-framework-casing` — the repair for the v0.6.4 launch failure —
already sat on origin, and nothing in the chain looked (#2115). The tooling
pre-flight below checks tools, not whether the release is complete; this check
does. `--ondanks-fixes` lets a run proceed anyway and records that choice in the
release log; `--resume` skips the check because the content of a running release
is already fixed. `test/release_auto_pending_fixes_test.dart` pins the behaviour.

The **pre-flight** checks everything the later, irreversible steps will need —
the forge token, the `mirror` remote, the deploy host over ssh, a throwaway
`minisign` signature, and the macOS signing identity plus notary profile. On
macOS, run `scripts/setup_release_signing_keychain.sh` once in Terminal to put
the minisign password in the login Keychain. The script checks it with a local
test signature and removes a new item if verification fails. Release-auto reads
that item without displaying the value; if it is absent, it still prompts in
Terminal. A locked or unreadable Keychain fails early. This means processes
running as the unlocked macOS user can potentially use the signing credential;
keep the Mac account protected and do not copy the private key to CI. The
password is verified before waiting for the Linux gate, so a wrong password
fails promptly and the release can run unattended after retrieval.

The repository must have two Forgejo Actions secrets before a fresh release:
`GH_DISPATCH_TOKEN` (GitHub Actions: read and write on the mirror) to start the
Windows build and download its build artifact, and `RELEASE_TOKEN` (a dedicated
Forgejo token with `write:repository`) to upload and read back draft release
assets. Configure them once as repo-scoped credentials, not copies of a broad
personal token. Pre-flight checks their names only and never prints values.
An already completed tag CI can be resumed without reintroducing secrets that
its jobs no longer need.

Before any release mutation, the chain requires a green `linux-gate` on the
exact `origin/main` tip. It reuses and follows an existing run, or dispatches
one on `main` when the nightly schedule has not seen that commit yet. A red or
persistently unreadable run remains a hard stop. Phase 1 repeats the check after
its final fetch, so it never branches from a newer, untested tip.

After the release PR merges, the script creates a candidate branch named
`codex/release-candidate-<tag>-<full commit SHA>` on both remotes. Creation is
conditional on absence; an existing branch must already contain that exact SHA.
The Windows checks and Forgejo candidate build use this fixed ref, so later
changes to `main` do not invalidate their evidence. Before tagging, the script
checks both refs again, waits for all required results and verifies the 13 assets,
`SHA256SUMS` and manifest. Any failure leaves the release untagged; retry with
`--resume vX.Y.Z`. Only then does it create an annotated tag recording the
candidate run. The explicitly dispatched workflow validates that record and publishes
the candidate's unchanged bytes as a draft release. The local script signs
the manifest, makes the release public and updates the downstream sites and tap.
The script's wait exceeds the Windows job limit, so the job can report its
terminal result before the release gives up.

`scripts/release_auto.sh --preflight` runs that rehearsal on its own: the
staleness gate, a clean and idle worktree, the token, the mirror, the deploy
host, the signing key and the notary profile — then stops without mutating
anything or writing a release log. Run it before you set an evening aside for a
release; the expensive failures in this chain have all been knowable up front.

The order is the three phases in one go: **Phase 1 (local)** an *outdatedness
gate* over the bundled reference data, which now splits by *what* moved. If
upstream moved but the generated catalogue comes out word-for-word identical, the
drift is bookkeeping — a version or snapshot marker in a constant and a row in
`LICENSE_COMPLIANCE.md` — and Phase 1 refreshes it itself, as its own commit on
the release branch, exactly like the scanner pins. If the refresh touches a
*generated* part (`*_data.dart`, `*_android.dart`, `*_ios.dart`) the chain stops:
that changes what a report cites, can touch translated text, and pulls the pinned
counts out from under the catalogue tests. Sources without a generator (CWE,
MIAUW) stop it right away, with the route that belongs to that source rather than
a generic "run refresh-catalogs" that would do nothing there. Either way
`make refresh-catalogs` is the one command that fetches and records the new
version. The refresh resolves every release tag to an exact commit before it
downloads anything, so a moved tag cannot combine the label from one source
state with the contents of another.

Before the expensive release checks, `make check-owasp-catalog-sources`
validates both channels of WSTG, MASTG and MASWE: the official release and the
moving development branch. Each ref is resolved to an exact commit SHA; the
gate then checks the expected directories, WSTG JSON shape, recognisable source
records and CC-BY-SA-4.0 licence. Development is therefore visible and
machine-checked without silently becoming the stable bundle. A moved path or
schema stops the release; a normal new development commit does not.

Then it runs `make bump-scanner-pins` (idempotent), commits any pin changes
on the release branch, bumps the version, generates the SBOM, runs
`make check-release`, builds and notarises locally, and verifies the seal.
Phase 2 opens the release PR, waits for all required checks on its exact head
and merges only if `main` still matches the checked base. It fixes the merge SHA on candidate branches on both remotes, checks the Windows
suite and native build, and runs the full Forgejo candidate on that exact SHA. The candidate archive must contain all 13
expected assets, `SHA256SUMS` and its manifest, with matching digests. Only
then does the script annotate and push the tag to origin and mirror. The
subsequent workflow checks the annotation and publishes those same bytes as
a draft release. Phase 3 signs `SHA256SUMS`, verifies the public files, makes
the release public, deploys the web demo, updates the download page and
Homebrew tap, and checks the served results. If the publication stops after
a tag push, `--resume vX.Y.Z` continues the same tag and candidate; it never
moves a pushed tag.

When a real product correction is required before an untagged release can
pass, use a newly reviewed release PR for that same version. After its exact
head passes the full local gate, all CI terminates, and its normal merge is
verified, select it explicitly with `--resume vX.Y.Z --release-pr <number>`.
The title must match that version and the PR must be merged into `main`.
Automatic selection still refuses multiple matching release PRs. This option
cannot change an already published tag and does not bypass candidate checks.

A fresh release freezes `origin/main` into a version-specific
`codex/release-base-vX.Y.Z` branch before expensive checks. The release PR targets
that base; advancing main does not widen the release. A conflicting existing base
is an error, never a reason to replace it.

For an existing untagged maintenance release, select its separate base explicitly:
`--resume vX.Y.Z --release-base codex/release-base-vX.Y.Z --release-pr <number>`.
The exact release PR may be open or merged into that base. The base must remain
frozen before merge and point exactly to the approved merge afterward. This
keeps newer main changes out without moving main or a published tag. Never
change the selected base to make a failed proof pass. After a public tag, resume
that tag without the selection flags.

`tool/release_channel.py create` and `verify` provide local per-channel byte
manifests for macOS, Windows, web and the Linux formats. They accept a fixed tag,
full source SHA, channel and exact asset set. Existing evidence cannot be
replaced with different bytes. These manifests do not by themselves attest build
provenance or publish a channel; the workflow and signing integration must also
verify the originating run before publication. `make check-release-channels`
checks tampering and invalid inputs without building the application.

The manual `release-channel.yml` workflow builds one selected channel from an
exact frozen candidate ref: web, macOS, Windows or one of six Linux profiles
(tar, Debian 13, deb, rpm, AppImage and Flatpak). The original dispatch runs from
trusted main; authenticated continuations use the retained controller claim ref.
Source identity is checked before candidate code executes. Only a successful
selected consumer probe can produce its candidate manifest. Artifacts are
retained for 90 days; retention is not durable archival.

Tar, deb, RPM and AppImage share the staged Ubuntu bundle and its source kit.
The cache key includes the frozen source SHA, build configuration and installed
build-package versions. An exact hit skips Flutter compilation. Packaging checks
the bundle's source revision, version and file hashes before using it. Each
format still has its own consumer test and candidate manifest. The build log
reports the bundle manifest hash and whether the cache was hit, so timings and
payload identity can be compared between channel runs. Cold builds share a
queue. Cache-only builds can overlap once tar has filled the cache. Debian 13 and
Flatpak use separate build queues and their own dependency sets. Flatpak checks
its direct source package versions in the signed APT index before compiling.

The shared Ubuntu queue uses a pinned digest prepared outside the release. To
refresh it, dispatch `ci-image.yml` with `release_builder: true` and verify the
published digest against the run on the reviewed image definition. Update both
the builder and the runner CPU guard to that digest. The image definition must
use the project's pinned Flutter version. The old digest remains usable for
reproducing the corresponding release build.

`tool/release_journal.py --journal <durable-path> init` binds a journal to the
version, source, channel and workflow hash. Explicit `record` events preserve
phase starts, outcomes and evidence hashes. `verify-evidence` checks stored bytes
before reuse. Its lock serializes journal writes; the release controller must
hold a separate lease across external side effects. Keep journals and referenced
evidence on durable storage, not in `/tmp`. A stopped or failed phase is never
retried automatically. Use `tool/release_channel_control.py` for publication with a durable state directory:
pass `--tag`, `--sha`, `--controller-sha`, `--channel`, `--run-id`, `--dist`,
`--evidence`, `--state-dir` and `--release-id`. Initial publication additionally
requires explicit `--create-release --release-id auto`. After inspecting an
interrupted **draft**, use those same two flags again with all original tag,
source, controller, channel, run and candidate arguments. `auto` looks up the
release by the unchanged tag; an existing draft is reused, not recreated.
Without `--create-release`, a numeric release ID is accepted only for an already
public release. A draft returning nonzero from `--status` therefore means it is
not yet publicly verified, not that another release should be created. Never
resume while an earlier publisher or orphan remote lease still owns the work.
Sign both the channel
manifest and its checksum file with minisign first. The controller holds a
version-wide lease across the publisher and records the returned proof. A killed
publisher is stopped before the local lease is released; an interrupted started
phase requires inspection and an explicit cancellation record before resumption.
A local receipt never replaces fresh public readback.

Before publication, every channel needs successful `static-gate.yml` and
`scans.yml` runs on the exact source SHA. Linux channels also require
`linux-gate.yml`, and macOS requires `macos-gate.yml`. Web requires the
candidate's `make check-web` and Windows requires its verified native cohort.
Dispatch Linux verification on the frozen candidate ref to use four CPU cores.
The default `release_runner: split` puts one suite on `linux-serial` and the
other on `docker`. Choose `docker` or `linux-serial` if only that runner is
available. Both suites keep the same checks and CPU limits. The benchmark and
package job waits for both suites and the static gate. The nightly suite runs
on `linux-serial`.

The channel controller assigns the AppImage consumer check and evidence to
`linux-serial` when it is online, even if the first Linux suite is still
running. Other package checks and evidence stay on `docker` so simultaneous
dispatches cannot put all three cached packages on the same serial runner.
macOS evidence and Windows continuations can use `linux-serial` when idle.
The first Windows dispatch, web evidence and the fallback use `docker`.
The dispatch inputs record the selected label. Both labels use the same
pinned containers and verification steps. Windows compilation and tests
always run on GitHub's native runners.

Every job in each required source-gate run must be successful. The publisher
selects the latest matching run, including through paginated history. Missing,
unreadable, pending or failed required evidence blocks publication.
Publish as soon as the required evidence is green and record the actual
elapsed time against the four-hour target. On the frozen candidate ref, the
Linux gate preserves the results of its static checks, two test shards and
benchmark/package checks separately. Retry an interrupted job in the same run
to retain the successful results from the other jobs.

A tag push no longer starts the legacy all-platform publisher. The existing
controller dispatches its publication explicitly after candidate checks. Initial
channel publication also requires the source to carry the same safe publication
workflow as the trusted controller; old sources with tag-triggered publication
are refused. This prevents two different publication paths from writing together.
The independent workflow has candidate paths for web, macOS, Windows and six
Linux profiles. Windows delegates to GitHub native builds and consumer tests;
macOS uses the dedicated Apple runner and retained notarisation submission.

#### Recovery state while the independent route awaits operational proof (2026-11-03)

The independent channel route is **not yet an operationally proven release cycle**. The
implemented pieces are: exact source and channel manifests
(`tool/release_channel.py`), candidate workflows for all listed channels,
bounded Windows/macOS continuation, a fail-closed operation CLI, an append-only
evidence journal, a local version-wide controller lock,
a remote lock branch in `publish_release_channel.sh`, public asset readback,
and a public baseline check (`tool/release_baseline.py`). The baseline reads the
highest non-abandoned tag from both remotes and requires a public release with a
valid signed channel manifest and matching source version before allowing the
next version. It does not repair a failed release. Independent build and
consumer adapters now exist for macOS and Debian 13 as well. Their presence
does not supply independent per-channel availability proof for a new release.
Native CI, the full repository gate and an end-to-end release for the new route
are still pending.
Do not infer readiness or an ETA from the existence of these files.

The current publisher is a child process of the local controller. It validates
the successful exact controller run and its build/evidence jobs, the selected
consumer job, signed manifest and checksum file. Before any tag or release
write, it streams the candidate into a private durable
`<state-dir>/<tag>/<channel>-candidate/{dist,evidence}` directory using
atomic writes and filesystem sync. A failed or interrupted publish retains
those verified bytes; the controller can reuse them if the original download
is gone. It then creates the fixed tag and a **draft** release, uploads only
the selected channel's signed files, and reads every upload back through the
forge. Only after all selected files match does it change the draft to public
and read the public release and assets back. Its local receipt records that
verified outcome, but is not a substitute for a fresh public readback.

The remote lock is `codex/release-publish-lock-<tag>` at the controller SHA. Only a successful
branch-create response proves ownership. An uncertain create, upload or delete
response requires remote inspection. The controller stops its own child process
group on interruption before releasing its local lock; **do not kill unrelated
release, runner or upload processes**. The remote lock has no automatic expiry
or takeover. An orphan is an operator incident: read its branch, commit, run,
release and journal state before any deletion. The publisher requires configured `origin` and `mirror` remotes and checks
their exact tag targets. If the mirror tag is absent, publication fetches the
annotated tag from origin into `FETCH_HEAD` and pushes it to the mirror without
force; an uncertain push is followed by a read-only remote check. A differing
existing tag stops publication. The receipt records the mirror source SHA.
`--status` verifies both remote tags without changing Git refs, journal or
lease state. The tag can already exist while its release is still **draft**
and its asset set is incomplete. A failure before the public flip leaves that draft and the
remote lease for inspection; it must resume the same version and source. This
removes the deliberate public-empty-release interval for the selected channel,
but it does **not** prove every platform is available. The public flip and
recovery behavior still need native CI and end-to-end evidence before this can
be called an approved stable-release route. A durable detached publisher worker
with an independent lease and explicit hand-off remains a pending contract;
the current local process/branch pair does not prove survivability across host
loss.

**Stop and inspect:** keep the release monitor paused and do not restart live
`v0.7.7`. First read `scripts/release_auto.sh --status v0.7.7`, the
publication controller's read-only `--status` flag (with its original tag, source, run,
channel, state directory and release arguments), the exact Forgejo candidate
and publisher jobs, both remote tag refs, the public release and asset list, the remote lock branch, and the durable state directory. Use
`tool/release_journal.py --journal <path> status` and `verify-evidence` on each
relevant journal; compare its tag, source, channel and workflow digest with the
candidate run and signed files. An event left at `started` is *unknown*, not a
failed phase to rerun: inspect whether its child/remote write completed, and
record an explicit `cancelled` transition only after that investigation. Keep
any verified public asset and its receipt. Resume only the same version from
verified source and persisted candidate evidence; never move a pushed tag,
silently replace a named asset, launch a second publisher, or delete an
apparent orphan lock before reading its owner and remote effects. A tag
annotated `Release-Mode: channels` belongs to this controller: the legacy
`release_auto.sh --resume` refuses it. A public release of one channel proves
only that channel's signed metadata and bytes; it is not a complete multi-OS
release. If the evidence is missing or the public
bytes conflict, stop and repair the specific defect before any further write.

Track the remaining failure classes in issues
[#2773–#2787](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues):
credential availability and least-privilege phase boundaries; candidate artifact
expiry versus durable storage; queued or unavailable runners and capacity;
cache state and execution context; toolchain pins; clocks, network failures and
uncertain API writes; Apple signing/notarisation; Windows native builds; and
web demo, download page and package-channel convergence. Each gate needs an
exact-commit terminal result and public readback where applicable. None of these
is evidence of success merely because a dispatch was accepted.

For a reviewed repair to release tooling or packaging after the release PR has
merged, an operator can explicitly select the merged repair commit with
`--resume vX.Y.Z --candidate-sha <full commit SHA>`. This is an untagged-only
route: the original release must be its ancestor, the pubspec must be byte-equal,
product files must remain unchanged, and the repair merge must match its merged
PR head. Only the named release workflows and existing non-runtime repair paths
are eligible. Workflow changes still require review and the full local gate;
unchanged product files alone do not prove unchanged validation. All Windows,
platform, consumer and artifact checks run against the selected fixed candidate
before any public tag is created.

The standalone `make bump-scanner-pins` does the same edit outside a release
(manifest + every workflow's `*_VERSION` env + the pre-baked scans image tag, in
sync); `DRY_RUN=1` shows what it would change. It does **not** publish the image
or commit — dispatch `ci-image-scans` (or `make ci-image-scans-publish`) and open
a PR yourself, exactly as `release_auto.sh` does inside a release. A newer scanner
can surface new findings, so the scan gate may still turn red and need addressing.

Restartable: if the chain breaks — a gate time-out, a network blip, a failed
upstream CI job — rerun `scripts/release_auto.sh --resume vX.Y.Z` and it picks up
where it left off. It reads what already exists on the forge — tag pushed? the
release PR merged, open, or only a branch? — and does *only* what remains,
idempotently; the expensive Phase 1 (build/notarize) is never redone. So a pre-tag
stall (the usual case — the gate simply took longer than the wait) resumes at the
gate/merge; a post-tag stall (Phase 3 signing/deploy, or an upstream job) resumes
at Phase 3. The PR is found by title, so it is still located after the branch is
deleted on merge, and the tag is placed on the PR's exact merge commit. The two
manual fallback routes are equally ref-bound (#2295): if the `ci-image-scans`
dispatch is impossible, `scripts/release_scans_image.sh vX.Y.Z` publishes the
image from a temporary worktree on the release ref — never from wherever `HEAD`
happens to sit after the chain cleaned up — and reads that exact registry tag
back; no failure message ever advises a bare `make` that silently reads the
current checkout.

Fail-safe: `set -Eeuo pipefail` plus an `ERR` trap name *which* step failed on
*which* line, and whether the tag was already pushed — before the push nothing
went out and the local release branch is cleaned up (rerun fresh, or `--resume`
if the PR was already open). SIGINT and SIGTERM take that exact same path: an
interruption is not a command error, so the `ERR` trap never saw it and the
branch once stayed behind — now the signal runs the same tiered recovery report
and exits with the matching 128+n status (#2298). That clean-up reports what it
actually did: if the
working tree blocks the checkout back to the branch you started from, the release
branch — carrying the version bump — is still there, and the script says so and
hands you the two commands to remove it. It used to swallow both failures and
claim success, which is how a version bump once ended up inherited by an unrelated
branch. After the push the tag stays put: finish the **same**
tag with `--resume vX.Y.Z`; only when a released artifact is itself wrong do you
cut the next patch tag — never a re-tag (that degrades the mirror Windows release
to a draft and leaves `windows-ophalen` waiting forever). `--dry-run` shows the
plan and the outdatedness gate without mutating anything; `--print-version LEVEL`
prints just the computed tag (the hermetic guard-arithmetic that
`test/release_auto_version_test.dart` pins against the canonical rule). A fresh run
bases the next version on `origin/main`, so re-running from a leftover release
branch cannot miscompute the bump; `--preflight` rehearses every precondition.
This is the fully-unattended increment the
guided `make release` deliberately left to a proven follow-up.

### Candidate build, then tag and publication

Run `scripts/release_auto.sh` for the full sequence. It builds and verifies
the complete candidate on a fixed branch containing the exact merged commit
before reserving a version tag. Later `main` commits do not move this candidate. The annotated tag records the successful candidate run. The tag
starts publication of those already checked assets as a draft release; the
local script signs the manifest and completes the public release, web demo,
download page and Homebrew tap. If anything stops after the tag, resume that
same version with `scripts/release_auto.sh --resume vX.Y.Z`.

### What runs where, and why

| Artifact | Built on | Why there |
| --- | --- | --- |
| Web bundle | forge `docker` runner, prebaked `ocideck-ci` image | `make check-web`: hardened build **and** its verification |
| Linux x64 — tarball, AppImage, `.deb`, `.rpm` | forge `docker` runner, prebaked `ocideck-ci` image | native desktop build on the baked toolchain, then `make package-linux` |
| Linux x64 — Debian 13 tarball | forge `docker` runner, Debian 13 builder | same source commit compiled against Debian 13, then archived |
| macOS | forge, `macos` runner | Apple licenses macOS for Apple hardware only |
| Windows x64 | GitHub mirror | no Windows machine on the forge |
| SBOM | forge, from the repo | committed and kept current by `make sbom-verify` |

The `website-downloads.yml` source updater is dispatched on trusted `main`,
with explicit `tag` and `channel` inputs. Use `all` only for the legacy complete
release; a selected channel calls the website's existing selected-row updater.
The old complete-release caller now dispatches this main workflow with
`channel=all` and reconciles runs using their recorded inputs. Historical tag
runs remain readable during resume.

This job runs on the Linux worker. It needs `WEBSITE_REPO_KEY_V1` (a separate
write key limited to `LibreKAT/website`) and `WEBSITE_REPO_KNOWN_HOSTS_V1` for
`pawprint.vigilis.online:2222`. Provision these explicitly; do not copy the Mac's
personal key or the website deployment key. Credentials live in a private
short-lived SSH directory with strict host verification. Before pushing only
`hugo.toml`, the job runs pinned Hugo 0.168.0, output improvements, language
parity and the website channel tests. Concurrent website-main changes stop the
update; no force push or automatic merge is attempted.

The website's own Linux deploy workflow publishes that source commit. A green
source-update job therefore does not yet prove the download page is live. The
channel controller must separately follow deployment and check the selected
public rows. Web-demo and Homebrew publication are separate follow-up phases;
this updater does not implement them.
Linux format selection includes `linux-debian13`, which invokes the existing
Debian 13 builder and retains its own Debian 13 extract/link/first-frame
consumer. It does not use Ubuntu native-hook caches. The Linux worker needs
access to the same Docker builder daemon used by the existing complete-release
Debian 13 job. Missing daemon access stops that selected channel.

Consumer image recipes live in `scripts/release_consumers/`. Run the image builder from a clean Git checkout at the requested full revision;
a bare source archive cannot establish the revision label. Existing published
digests remain usable without rebuilding when this admission check changes. Refresh them only
on the infrastructure builder with `scripts/build_release_consumer_images.sh
REGISTRY FULL_SOURCE_SHA NEW_RECEIPT.json`. That explicit command builds and
pushes five amd64 images, checks tools and reads registry digests back. It is
never invoked by a release. Record actual image digests in the channel workflow
before adopting a refresh; a locally successful image build is insufficient.
Each image preserves installed package versions; Flatpak also records the exact
GNOME 50 runtime commit. Keep normal Flatpak signature verification enabled.

The deb/rpm profiles deliberately contain test tools but no OciDeck runtime
libraries: the package manager must resolve the artifact's declared runtime
dependencies. Preinstalling those libraries could hide a broken Depends or
Requires declaration. The tar profiles explicitly supply their desktop runtime.
The AppImage starts from the same pinned Ubuntu tools image as the deb
profile and installs the external runtime documented in
`scripts/release_consumers/appimage-runtime.txt`. Its probe rejects a host
that supplies the bundled Ayatana or dbusmenu libraries. The ELF check also
enforces `scripts/release_consumers/appimage-host-sonames.txt` for direct
links from the package to host libraries, even when the host finds them. Prepared images do not replace the artifact's installation,
link, start or Flatpak content checks. Cold/warm timings and actual refreshed
image/install results must still be recorded on the Linux worker; no speedup is
claimed from recipes alone.

The independent `release-channel.yml` route accepts `windows` and builds only
Windows. It reuses the GitHub candidate build (including installer install,
launch and uninstall checks) and the complete Windows test suite. Linux builds
and Linux quality jobs do not block this channel; exact-source static and scan
checks remain mandatory. `GH_DISPATCH_TOKEN` must be available to the Forge
worker and publishing host. Signing keys stay on the publishing host.

Before dispatch or acceptance, the frozen source's two GitHub workflow files
must match the trusted controller definitions byte for byte. Older frozen
sources with different definitions are refused. ZIP, installer, source SBOMs and
the cohort record are verified together; the cohort is part of the signed
Windows channel manifest. This route does not establish Windows execution proof
until the real GitHub jobs have completed successfully.

Each new operation supplies a unique `operation_id`. The worker records dispatch
intent before sending it and uploads `windows-operation-<operation_id>` even on
failure when cleanup can execute. `tool/release_windows_candidate.py status`
and `cancel --wait-terminal` reconcile only runs with that marker and the exact
source, ref and workflow. An empty list or missing final journal is an unknown
outcome, not proof that cancellation finished. Stop the Forge worker before
using its closed journal as evidence that it cannot dispatch more runs. Host
loss or SIGKILL may require explicit reconciliation; no automatic redispatch is
performed after a lost response. Previously running work owned by another
operation is never cancelled by this operation.

Run `tool/release_schedule.py windows-step` periodically from the trusted
release controller with the original operation parameters and
`GH_DISPATCH_TOKEN`. Use a credential that can read check annotations and
rerun jobs. The first worker frees its slot after saving both native run IDs.
The controller waits for both successes before continuing collection. If the
only failed suite job lost its runner, the active controller checks the stalled
step and exact hosted-runner annotation on attempt 1. It records
`windows-rerun-<run-id>.json` before one targeted rerun. An uncertain response,
a changed run or any other failure requires inspection. Keep the saved intent
and check the original GitHub job before taking further action. The read-only
`status` command cannot trigger a rerun.

The Windows cohort travels back as an authenticated **GitHub Actions build
artifact** from the exact successful Windows run. The mirror also keeps a draft
GitHub release, but only the complete, canonical Forge release is published.
The `windows-ophalen` job uses `GH_DISPATCH_TOKEN` with Actions: read and write
on `brennodewinter/Ocideck`, then verifies the run ID, tag commit and hashes.
GitHub does not show draft releases to a Contents:read-only token, so the
separate `GH_RELEASE_READ_TOKEN` is no longer used.

*Starting* the build, however, is no longer left to chance. It used to rely on the
tag push to the mirror triggering `.github/workflows/release.yml` there — but when
the tag already exists on the mirror (an earlier attempt, or Forgejo's own push
mirror) that push is a no-op and GitHub fires **no** `push` event, so the Windows
build never starts and `windows-ophalen` waited out its then 45-minute timeout (this
stranded `v0.3.6`). The job now **actively dispatches** the mirror workflow via
`workflow_dispatch` using the `GH_DISPATCH_TOKEN` secret (a fine-grained GitHub PAT
with *Actions: read and write* on `brennodewinter/Ocideck`),
regardless of whether the push event fired. It is idempotent — if the asset or a
running build already exists it does not dispatch again — and it polls the run
status so a failed build stops the job promptly (with the run URL) instead of
after 45 empty minutes. Without the secret the job fails closed: a private draft
must never be replaced by an early public mirror release.

The **web and Linux jobs run on the prebaked `ocideck-ci:flutter-<pin>` image** —
the same image the gates use (see the `ci-image.yml` section of
[CHECKS.md](CHECKS.md)) — so the build-toolchain and the pinned, sha256-verified
Flutter are baked in rather than installed on every tag. The Linux job additionally `apt-get install`s
`liblzma-dev`, `libsecret-1-dev` and `libayatana-appindicator3-dev`, which only
the desktop build links (via `flutter_secure_storage`, lzma and — since the
nativeapi migration, #1741 — `cnativeapi`'s tray) and the test-oriented image
does not carry, plus `rpm` for the packaging step's `rpmbuild`. The appindicator
module is the one of `cnativeapi`'s four pkg-config requirements that
`libgtk-3-dev` does not pull in, which is why its absence only surfaced at
`v0.4.9` — as a CMake error before a single file was compiled.
Both jobs share the gates' `pub`/`dartcv` `actions/cache` keys: `linux-gate`
populates them on every push to `main` — a scope the candidate build can read —
so the expensive dartcv OpenCV compile is restored *warm* in the candidate instead of rebuilt
from scratch. A cache miss is fail-open (it just rebuilds, as before). Together
this cut the Linux build from about seventy minutes at `v0.2.0` to under twenty at
the `v0.2.1-rc1` rehearsal (#1170, #1172).

### Homebrew cask (macOS)

Each non-prerelease tag also updates a Homebrew **cask**, so macOS users can
`brew install --cask librekat/ocideck/ocideck` after tapping our forge. The cask
is only a pointer: it
carries the release's download URL and the SHA-256 read straight from the
published `SHA256SUMS`, so `brew` fetches our own artifact and verifies it. The
updater first downloads `SHA256SUMS.minisig` and verifies the list against the
repository's `minisign.pub`; a missing or invalid signature stops the update
before a hash is read or a cask is written. It is
**macOS-only** — Homebrew Cask has no Linux equivalent; a Linux install path is
tracked separately (#1227).

- **Where it runs: in the tap.** `update-cask.yml` in
  `LibreKAT/homebrew-ocideck` accepts an explicit `tag`, `operation_id` and
  `pin`. The channel controller reconciles that exact run and its receipt, then
  verifies the public cask's URL and SHA-256 against the signed macOS manifest.
  The half-hourly schedule selects the newest stable release with complete
  macOS evidence; a Windows-only release cannot advance the cask.
- **Trusted updater, fixed signing key.** The tap reads one current OciDeck
  `main` SHA and fetches the generator, verifier, template and abandoned-tag
  policy at that exact commit. It never executes scripts from a release tag.
  The tap's committed `minisign.pub` must match the OciDeck signing key.
  Legacy complete releases use signed `SHA256SUMS`; independent macOS releases
  require the signed channel manifest and channel checksum list.
- **Rollback stays selected.** An explicit rollback sets the tap's persistent
  macOS hold (`pin=true`). Scheduled runs preserve that target. An explicit
  normal publication clears the hold (`pin=false`). Only the cask and policy
  may change; a concurrent tap-main change stops the push. No tag or release
  asset is overwritten. A receipt records the exact committed cask hash even
  when no source change was necessary.

- **Tap topology: the forge is the source, GitHub is the backup.** The tap lives
  on our own forge as the canonical repo, **mirrored to GitHub** (a Forgejo
  push-mirror on the tap repo). Homebrew's one-argument shorthand
  (`brew tap brennodewinter/ocideck`) resolves to `github.com/...` *by
  definition*, so that form always installs from the mirror. The two-argument
  form taps any git URL, and that is the documented route in the README and the
  FAQ:

  ```sh
  brew tap librekat/ocideck https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck.git
  brew install --cask librekat/ocideck/ocideck
  ```

  The GitHub shorthand stays documented as the fallback for when the forge is
  unreachable — a backup, not the source. (Both routes download the *app* from
  the forge either way; what differs is where the cask recipe comes from.)
- **One-time setup.** Create the tap repo `homebrew-ocideck` on the forge with a
  top-level `Casks/` directory, enable Actions on it, add `update-cask.yml`, and
  add a GitHub push-mirror to `brennodewinter/homebrew-ocideck`. **No secrets** —
  not on the tap and not on this repo. The old `HOMEBREW_TAP_REPOSITORY` and
  `HOMEBREW_TAP_TOKEN` secrets are unused; delete them and revoke the token.
- **The tap is read back, not assumed.** A workflow that runs green still says
  nothing about what is actually in the tap, so `scripts/verify_homebrew_cask.sh`
  re-reads `Casks/ocideck.rb` over the same public URL Homebrew itself uses and
  compares its `version` to the release. Channel publication also supplies
  `--expected-url` and `--expected-sha256`, including mirror identity when
  requested. The version-only daily check is below; run it
  by hand at any time, and without a tag it checks the newest release:

  ```bash
  scripts/verify_homebrew_cask.sh          # or: scripts/verify_homebrew_cask.sh v<version>
  ```
- **The mirror is checked daily, not at release time.** A stalled push-mirror is
  the same failure class one hop down: the forge tap is current, but everyone on
  the GitHub shorthand gets a stale cask. Push-mirroring is asynchronous, so
  checking it during the release run would go red on lag that is perfectly
  normal. `.forgejo/workflows/tap-mirror-check.yml` therefore runs
  `scripts/verify_homebrew_cask.sh --mirror` on a daily cron (and on
  `workflow_dispatch`), which tolerates a lag of `MIRROR_GRACE_HOURS` (24) after
  the release before it turns red. It re-checks the forge tap too, so a tap that
  somehow went stale is caught the next day rather than at the next release.
- **Caveat.** The cask is only a *smooth* install once the macOS release is
  notarised. An unsigned release (see the signing section above) installs fine
  via `brew` but Gatekeeper still blocks it on first launch — the cask eases
  distribution, not signing.

### WinGet (Windows)

The WinGet Community Repository is an optional index over the existing Inno
Setup installer. It does not host a different build: the manifest points to the
versioned asset on the canonical Forgejo release and pins its SHA-256 from that
release's own `SHA256SUMS`. The generator accepts that hash only after the
matching `SHA256SUMS.minisig` verifies against the repository's `minisign.pub`.
Direct download remains available if Microsoft is
unreachable or its review is delayed.

Only generate a manifest after the stable release is final:

```bash
make winget-manifest TAG=v<version>
```

This writes the three-file manifest below
`dist/winget/manifests/l/LibreKAT/OciDeck/<version>/`. Prereleases are skipped.
On Windows, run `winget validate --manifest <directory>` and test install,
upgrade from the previous version, file associations and uninstall before
submitting that directory to `microsoft/winget-pkgs`. WinGet knows the standard
Inno silent switches; the manifest declares the current x64 machine-wide scope
and elevation explicitly. Microsoft catalog acceptance must never gate or roll
back the already-published Forgejo release.

### Linux packaging

Homebrew Cask is macOS-only, so Linux has its own route (#1227). Phase 1 hangs
three portable formats — AppImage, `.deb` and `.rpm` — off every release, next
to the tarball — all wrapping the same bundle, none a store or a sandbox. Phase
2 also publishes the `.deb` to the signed Debian registry of the same Forgejo,
so an apt installation receives later versions through `apt upgrade`. The
design and the remaining phases (an rpm repo; Snap) are in
[`design/LINUX_PACKAGING.md`](design/LINUX_PACKAGING.md); the layout is in
[`../packaging/README.md`](../packaging/README.md).

- **Where it runs.** The `linux` job in `.forgejo/workflows/release.yml`, after
  `make build-linux`, runs `make package-linux` (→ `scripts/package_linux.sh`)
  and uploads all five assets in one artifact. `publiceren` then folds them into
  `SHA256SUMS` like every other file.
- **What it produces**, into `dist/`:
  `ocideck-linux-x86_64-<v>.AppImage`, `ocideck-linux-amd64-<v>.deb`,
  `ocideck-linux-x86_64-<v>.rpm`,
  `ocideck-linux-x86_64-<v>.flatpak` and its
  `ocideck-linux-x86_64-<v>.flatpak.cdx.json` component inventory
  (each format's own arch label). The Flatpak embeds copyright notices for its
  bundled Git, HTTPS and tray libraries under `/app/share/doc/ocideck-flatpak`.
- **Tools.** `dpkg-deb` (base system), `rpmbuild` (the `rpm` package, added by
  the job) and `appimagetool`. The `.rpm` lets rpmbuild derive soname `Requires`
  and needs RPM Fusion Free on Fedora for libmpv. The Debian package declares
  a glibc 2.39 floor and dependencies including
  `libgtk-3-0t64 | libgtk-3-0, libsecret-1-0, liblzma5, libpulse0`.
- **System video libraries on openSUSE.** RPM and tar use the host's libmpv.
  If video fails with `ass_configure_prune`, use `rpm -q libmpv2 libass9` and
  `ldd -r /lib64/libmpv.so.2` to check the installed pair. Install compatible
  packages for your Leap release. The editor can start while those libraries
  are being repaired. A video that needs them shows a load error with the
  loader details in the OciDeck log.
- **appimagetool is sha256-pinned** (`APPIMAGETOOL_SHA256` in the job), because it
  only ships a rolling `continuous` tag — there is no version to monitor, so the
  hash is the pin. A drift fails the build loudly; to re-pin, fetch the new digest
  (see [`../packaging/README.md`](../packaging/README.md)) and update the job.
- **APT publication.** The independent `linux-deb` publisher verifies
  the public release assets and their minisign signatures before updating
  [LibreKAT's APT repository](https://pawprint.vigilis.online/api/packages/LibreKAT/debian/dists/stable/InRelease).
  Install GnuPG (`gpg` and `gpgv`) on the controller. Even `--assets-only`
  requires the signed `stable/main` index and a download of the same
  `ocideck` version for `amd64`, with exactly the sealed size and SHA-256.
  The combined `website-release` and individual public checks repeat this
  readback. The Debian 13 tar archive has its own channel.
- **Package-only credential.** When the version is absent, the controller
  dispatches [publish-apt.yml](../.forgejo/workflows/publish-apt.yml) on
  a reviewed commit of `main`. Only the upload step receives the existing
  `CI_IMAGE_TOKEN` as `PACKAGE_TOKEN` with `write:package`. The job checks
  the frozen tag, signed manifest, signed checksums, package identity and
  bytes before calling `scripts/publish_debian_package.sh`. Keep that
  credential on Pawprint. A missing signature, conflicting version or
  unavailable public package blocks completion. For recovery see
  [the APT procedure](RELEASE_OPERATIONS.md#apt-publicatie-3680).
- **Consumer-verified before publication.** The `.deb`, `.rpm`, and AppImage
  jobs install the packages in pinned, bare distro images, link-check the binary
  with `ldd`, and start it under Xvfb. The Flatpak job installs the GNOME runtime
  and bundle, checks its metadata and installed files, verifies every bundled
  Git/library file against its SHA-256 inventory, and compares the embedded and
  external SBOM. Forgejo's Docker runner cannot start Flatpak's nested sandbox;
  a native Linux desktop launch remains a manual release check. The installed
  sandbox probe runs the packaged WebKitGTK helper against a local fixture
  before checking the first Flutter frame. The runtime uses the built-in
  [Flatpak subprocess portal](https://github.com/flatpak/flatpak/blob/main/data/org.freedesktop.portal.Flatpak.xml).
  The available Linux screen sharing path uses GTK X11. Native Git uses
  HTTPS through OciDeck's validated Git transport. `publiceren`
  needs all four jobs. `test/linux_packaging_test.dart` pins the wiring.

The Linux file picker uses the [FileChooser portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.FileChooser.html).
A document path returned by this portal keeps its access grant across sessions.
Keep the returned path in Flatpak project settings. If access is revoked or the
folder moves, reopen the folder through the picker.

### AUR package

`packaging/aur/PKGBUILD` is `ocideck-bin`: it installs the release tarball on
Arch/Manjaro, verified against the published `SHA256SUMS`. The updater verifies
the release's `SHA256SUMS.minisig` against `minisign.pub` before it reads that
list; missing tooling, key, signature, or a failed verification leaves the
PKGBUILD unchanged. Publishing is a
maintainer step — it needs an AUR account and a registered SSH key, like the
Homebrew tap, so it is **not** wired into the release chain. Per release:

```bash
scripts/update_aur_pkgbuild.sh v<version>   # fills pkgver + sha256 from SHA256SUMS
# then on an Arch machine:
makepkg --printsrcinfo > .SRCINFO
git commit -am "ocideck-bin <version>" && git push aur master
```

### Package installation and first launch

| Package route | Automated evidence | Check on a fresh consumer system |
| --- | --- | --- |
| Debian, Debian 13, RPM, AppImage and Linux tar | The consumer installs or extracts the artifact, checks native links and waits for the desktop first frame. | — |
| Windows setup | The Windows release build installs, upgrades, observes a first frame, opens a presentation through the native picker, and uninstalls. It requires the three app-local VC++ runtime DLLs because the build image has Visual Studio. | On a Windows image without Visual Studio or the VC++ redistributable, run setup, launch from Start, and open a sample deck. This is the direct check for #2630. |
| macOS ZIP / app | Notarization checks the signature, stapled ticket, Gatekeeper and launch of the app on the signing host. | On a fresh Mac, download the ZIP with a browser, expand it, move the app to Applications, and open it in Finder. Confirm Gatekeeper permits it and the app window appears. The direct binary probe on the signing host cannot exercise Finder's quarantine path. |
| Flatpak | The consumer installs the bundle and checks its runtime, bundled binaries and file hashes. It runs inside a build container without a consumer desktop session. | Install the GNOME runtime and the `.flatpak` bundle in a clean desktop user account, run `scripts/linux_start_probe.sh probe-evidence --flatpak` against the system installation. Open a deck with an embedded web page in a desktop session to verify WebKitGTK starts inside the sandbox. |
| AUR | The PKGBUILD is updated from the verified release manifest. The packaged Linux tar is covered above. | On a fresh Arch environment, run `makepkg -si` as a normal user in the updated package directory and launch `ocideck`. |
| Homebrew | The cask is checked against the release archive and its hash. | On a Mac with Homebrew, run `brew install --cask librekat/ocideck/ocideck` and open the installed app in Finder. |
| WinGet | The manifest describes the same installer exercised by the Windows release build. | Run the local manifest check and install above, then launch the installed app from Start. After publication, `winget install --exact --id LibreKAT.OciDeck` also exercises the registry route. |

Record the package version, environment and whether the window appeared. An
installation or checksum result alone does not establish first launch.

### Before you tag

Use `scripts/release_auto.sh` for a release. It runs `make check-release`,
checks bundled reference data, updates the changelog and version on a release
branch, validates the pull request, and builds the full candidate on the exact
merged commit. The script will not create a version tag until the candidate's
platform artifacts, consumer checks, manifest and checksums are verified.
`scripts/release_auto.sh --preflight` checks the available tooling and signing
setup without changing the release. If a candidate fails, fix the cause and
resume the same untagged version; do not create a rehearsal tag or delete and
reuse a pushed tag.

### The website downloads update themselves

The OciDeck page on **librekat.nl** carries a per-platform download panel
(version, date, size, and the Linux verification hash) pointing at this release's
assets. The `website-downloads.yml` source updater runs on a Linux Docker runner from
trusted `main`. The legacy `release_auto.sh` dispatches it after verified
publication; an independent channel uses the explicit `public` action. It clones
the website repository and runs `scripts/bump-ocideck.sh <version> [channel]`
there, checks the generated pages, then commits and pushes the source change.
That push starts the website repository's own Linux deploy workflow. A green
source update is therefore separate from live publication: the channel controller
checks the selected primary download rows in all nine public languages, while
the legacy script checks its complete-release tag links. Prereleases are skipped.
A website failure leaves the published release assets intact and blocks claiming
that public publication is complete. The manual fallback runs the same updater
in the authoritative website repository, commits and pushes, and follows that
repository's deployment to terminal success and public readback.

The README download line and the librekat.nl download panel themselves were added
when the first release (`0.1.0`) existed; nothing one-time is left here.

### The two secrets it needs

Release publication itself needs nothing: Forgejo injects a per-run token that
may create releases (verified — `POST /releases` returns 201). Should a future
Forgejo version narrow that, set a repository secret `RELEASE_TOKEN` and the
workflow prefers it.

Putting the web build live **does** need credentials, and they are repository
secrets on the forge — see
[HOSTING.md](HOSTING.md#automatic-deployment-on-a-tag) for how to create them:

- `DEPLOY_SSH_KEY` — private half of a deploy key for the static host;
- `DEPLOY_KNOWN_HOSTS` — that host's public key, pinned in advance. The workflow
  refuses to run `ssh-keyscan`: trusting whatever key answers is the assumption
  a man-in-the-middle needs.

Without them the `deploy-web` job **skips** the live step — it does not fail, so
a tag produces no red job and no failure mail. The skip now writes a visible
`⏭️ Web NIET live gezet` note to the run summary, so a green `deploy-web` job is
not mistaken for "the web is live" (#1169). The release still publishes, because
the desktop downloads do not depend on the web host; put the web version live by
hand with `make deploy-web` (which now builds the bundle first, so it no longer
fails on a missing `build/web/` after a `flutter clean`). Set both secrets to
have a tag deploy the web automatically again.

### Signing the macOS release on the runner (one-time)

Both macOS release routes (`release.yml` and `release-channel.yml`) select
`ocideck-macos-release-local`, the dedicated runner on the local release Mac
(#3096). They no longer depend on the other laptop, `mac-brenno`. The preceding
full release gate selects that same dedicated runner, so the other laptop can
remain off throughout the macOS release. General checks can still use the
shared `macos` label. Signing uses this Mac's
**file-based login keychain**; no private key or notary credential is exported
into repository secrets.

After validating the exact release ref, the full release workflow starts the
web and Linux builds and the Windows artifact collection alongside the full
macOS test gate. The macOS build and final candidate archive still require
that gate and the archive also requires all package consumer probes.

The full release path builds each Linux package once on the frozen candidate
commit. The package installation probes and publisher use those same bytes.
The release operator runs the static, scan and Linux source gates before
building the candidate. The separate `linux-build.yml` workflow remains
available for native build verification on main and for manual diagnosis.

The full release gate and macOS candidate each copy the pinned SDK into their
own temporary directory before resolving dependencies. They reuse the SDK
isolation helper from the native app journey: known backport files are restored
inside the copy, and the build wrapper applies its patch there. The shared SDK
and any existing backport lock remain untouched. An `always()` cleanup removes
only the job's own SDK copy, including after a failed build.

The Linux and macOS app-journey controller invokes its pure Dart lifecycle
orchestrator directly with `dart --disable-dart-dev`. This avoids a separate
native-hook build for the controller; Flutter still builds the actual app and
runs every lifecycle assertion. Linux desktop probes install `procps` (or
`procps-ng` on Fedora) for process-session inspection. On these hosts each command
owns a separate process session. Xcode can create additional process groups
inside that session.
A failed command, timeout or handled interruption terminates every group in
the owned session, including compiler descendants, while preserving its log. The
existing one-hour command budget and scenario checks remain in force.

The local LaunchAgent uses the exact official Flutter SDK pinned by
`.tool-versions`, ahead of other SDKs in `PATH`. Its runner configuration has
`ocideck-macos-release-local:host` in `runner.labels`, with capacity 1 to avoid
concurrent builds competing for the same machine. Restart the runner only while
idle after changing its labels, and verify that Pawprint lists the local runner
as online with that label. Do not add this dedicated label to the other laptop.

Run the manual `macos-signing-preflight.yml` workflow on the intended source
branch to check the pin, the Apple notary connection and an actual timestamped
Developer ID signature **inside the runner process**, without publishing or
submitting an app. The release itself still checks the complete signed app,
Apple notarization, the stapled ticket and Gatekeeper before upload. Locally,
`scripts/notarize_macos.sh --preflight` checks the identity and Apple connection;
`make notarize-macos` performs the full chain without the other computer.

One-time setup on this runner:

1. **Developer ID certificate** — Xcode → *Settings → Accounts → Manage
   Certificates → + → Developer ID Application*. Confirm with
   `security find-identity -v -p codesigning`.
2. **notarytool profile** `ocideck-notary`, stored in the **file-based login
   keychain** — the `--keychain` flag is mandatory. Without it `notarytool` saves
   into the session-bound data-protection keychain, which vanishes after a runner
   restart; that is exactly what failed the first rehearsal (`v0.1.3-rc1`).

   ```sh
   xcrun notarytool store-credentials \
     --keychain "$HOME/Library/Keychains/login.keychain-db" ocideck-notary \
     --apple-id "<apple-id>" --team-id <TEAMID>
   ```

3. **Release the signing key for non-interactive use.** The runner is a
   LaunchAgent with no terminal, so without this codesign blocks on a keychain
   dialog no one is there to answer:

   ```sh
   security set-key-partition-list -S apple-tool:,apple:,codesign: -s \
     ~/Library/Keychains/login.keychain-db
   # enter the login password when prompted — do not put it on the command line
   ```

Rehearse the candidate route before trusting it: start the release candidate
on the exact `main` commit and inspect the Mac signing and notarisation job.
Do not push a rehearsal tag merely to discover a build failure; every pushed
tag is permanent release history.

### Signing status of the published artifacts

The macOS `.app` is signed and notarised **by the release workflow itself**: the
`macos` job runs `scripts/notarize_macos.sh` when a Developer ID identity is
present on the runner, and falls back to an ad-hoc build with a loud warning when
it is not — so a misconfigured runner can never quietly ship something everyone
assumes is signed. See the one-time setup above.

Windows and Linux are **not** signed, so Windows shows a SmartScreen warning.
`.forgejo/release-body.md` carries the per-platform open instructions; trim a
platform's note only once its published artifact is actually signed (macOS once a
tag has been seen producing a notarised `.app`). `SHA256SUMS` itself proves only
that you have the bytes that were published; *who* published them is attested
separately, by a minisign signature over that list — see *Signing the release
manifest* below.

**Windows signing was assessed and deliberately declined** (#1013, closed
2026-07-31), so "not signed" here is a decision, not a to-do. Two facts drove it.
Since March 2024 neither an OV nor an EV certificate grants instant SmartScreen
trust — reputation accrues only with download volume — so signing would not
silence the warning up front. And every publicly-trusted signing key must now
live on a hardware token or a cloud-HSM, which for CI means a signing secret in
the release runner, against this project's least-privilege line. The chosen
posture is `SHA256SUMS` plus the source route as the provenance guarantee. The
re-open trigger is recorded with the decision: if the warning ever becomes a real
barrier, sign with an OV certificate by hand on a local machine (the
macOS-notarisation model), not from CI. Linux artifact signing (#1014) is
handled a level up — by a detached signature over the whole `SHA256SUMS` manifest
rather than a per-binary certificate; see *Signing the release manifest* below.
The full reasoning lives in
[KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md#releases-are-alpha-and-unsigned) and
[SECURITY.md](../SECURITY.md#release-artifact-integrity-and-signing).

#### Signing the release manifest (minisign)

The release manifest `SHA256SUMS` carries a minisign detached signature
`SHA256SUMS.minisig`. Because the manifest lists every artifact's checksum, one
signature over it anchors the whole release — Windows, Linux and the SBOMs
included — without a per-binary certificate. This is the answer to #1014, and it
is done **by hand, locally**, so the signing key never becomes a runner secret.
minisign is chosen over GPG for the same reason SSH is chosen over GPG for commit
signing ([GIT_STORAGE.md](design/GIT_STORAGE.md)): it signs one small Ed25519 file
with no keyring and no web-of-trust, and it has several compatible
implementations.

One-time setup:

```sh
brew install minisign            # macOS; Debian/Ubuntu: sudo apt install minisign
minisign -G -p minisign.pub -s ~/.minisign/ocideck-release.key
```

Commit the public half (`minisign.pub`) to the repository root; keep the private
half (`~/.minisign/ocideck-release.key`) local and never commit it — `.gitignore`
guards the filename as a backstop. A password on the private key is **strongly
recommended** — this key is a release root of trust, so one that can be read
straight off disk lets anything that reads `~/.minisign/` forge signatures until
the key is rotated. Add one with
`minisign -C -s ~/.minisign/ocideck-release.key`; `make sign-release` then prompts
for it at signing time.

Per release, after the candidate has been tagged and its draft release is complete:

1. Wait until **every** Forgejo Actions job for that tag is terminal. Do not use
   the mere presence of `SHA256SUMS` as proof: a publishing job may still replace
   it. `scripts/release_auto.sh --status vX.Y.Z` verifies the public signature,
   but an active job must be checked in Actions before a manual repair.
2. Download the then-current `SHA256SUMS` into a working directory.
3. `make sign-release SHA256SUMS=path/to/SHA256SUMS` (or run it where
   `dist/SHA256SUMS` sits). The script signs and immediately verifies against
   `minisign.pub`, refusing to leave a signature it cannot verify.
4. Upload under a temporary name first, remove the old canonical signature only
   after that upload succeeds, and rename the new asset to
   `SHA256SUMS.minisig`. If the rename fails, leave the temporary asset in place,
   report the release as incomplete and repair the name on the release page.
5. Download **both public files again**, confirm that the public `SHA256SUMS` is
   byte-for-byte the one just signed, and run the recipient command below. Do not
   call the release signed until this public verification succeeds.

A recipient verifies with `minisign -Vm SHA256SUMS -x SHA256SUMS.minisig -p minisign.pub`.
`OCIDECK_RELEASE_KEY` overrides the key path for a different signer.

The Homebrew, AUR and WinGet metadata generators apply this same check before
copying a checksum into downstream package metadata. For an offline/local run,
set `SHA256SUMS_FILE` to the manifest; its signature is expected next to it as
`<path>.minisig`, or can be named explicitly with
`SHA256SUMS_SIGNATURE_FILE`. There is no unsigned mode.

##### Backing up and escrowing the key

The private key is a single point of failure, and losing it is not hypothetical:
`v0.2.0` nearly shipped unsigned because the passphrase had been forgotten (it was
recovered). Two things keep that from becoming a real loss, and both are manual —
they are deliberately **not** automated, because the whole point is that the key
and its passphrase never touch a runner or the repository:

- **Passphrase in a password manager**, not only in someone's memory. It is the
  key to a release root of trust; treat it like one.
- **An offline backup of the private key file** (`~/.minisign/ocideck-release.key`)
  on a second secure medium — an encrypted volume or another machine's protected
  keystore. Never in the repository (`.gitignore` guards the filename as a
  backstop, and `release_signing_test.dart` fails the build if `minisign.key` or
  `ocideck-release.key` ever appears in the tree) and never as a runner secret.

The public half is safe to copy anywhere; it is already in the repository and on
the mirror.

##### Rotating the key

Rotate when the private key or its passphrase is lost, when the key may have been
exposed, or on a planned schedule. Because releases from `v0.2.0` onward are
signed, a rotation is a **published event**, not a silent swap: a receiver
cross-checks the key ID out of band, so a quiet replacement is indistinguishable
from an attacker swapping the key. Steps:

1. **Generate a fresh keypair** (new passphrase, stored in the manager). `-f`
   overwrites the retired files and writes the new public key straight into the
   repository root:

   ```sh
   minisign -G -f -p minisign.pub -s ~/.minisign/ocideck-release.key
   ```

2. **Update every pinned copy of the public key / key ID.** The build fails until
   they all agree — that is `test/release_signing_test.dart` doing its job, not a
   nuisance. Read the new key ID from line 1 of the fresh `minisign.pub`
   (`untrusted comment: minisign public key <ID>`) and the new base64 from line 2,
   then fix the four places:

   | File | What to change |
   | --- | --- |
   | `minisign.pub` (repo root) | already written by step 1 |
   | `test/release_signing_test.dart` | `verwachteSleutel` (the base64 line) **and** `verwachteSleutelId` |
   | `SECURITY.md` | the key ID in *Release artifact integrity and signing* |
   | `.forgejo/release-body.md` | the key ID in the verify blurb shipped in every release body |

3. **Prove they agree:** `flutter test test/release_signing_test.dart` must pass
   (it checks the pin, that the private key did not leak into the tree, and that
   the four references line up).

4. **Land it via PR before the next tag**, and **announce it in `SECURITY.md`**
   with a dated note: the old key ID is retired, the new one is `<ID>`, effective
   from release `vN`. That note is the out-of-band signal that makes the new key
   trustworthy — put it where receivers already look (the repo, the mirror,
   `SECURITY.md`). Releases signed with the old key stay verifiable against the
   `minisign.pub` committed *at their own tag*; new releases verify against the new
   key.

##### A reserve key turns a forced rotation into a planned one (recommended)

Generate a second keypair offline once, and decide up front how it backs up the
primary — so a lost or exposed key points at something already trusted instead of
introducing a brand-new key under pressure:

- **Document-only (cheap, covers "key lost").** List the reserve public key and
  its ID in `SECURITY.md` as *the key we will rotate to*. Receivers can trust it
  in advance, so a rotation is only steps 2–4 above with values that were already
  published.
- **Co-sign (covers "primary key compromised", but doubles the signing step).**
  Attach a second detached signature from the reserve key
  (`SHA256SUMS.reserve.minisig`) to each release, so forging a release means
  forging *both*. Keep the reserve private key on different media than the primary.

Either way the reserve private key lives offline and never on a runner, same as
the primary.

### Independent release operation CLI (experimental)

The experimental operation CLI is `tool/release_channel_controller.py`. Use
`plan`, then `start` with `--state-dir`, `--tag`, `--sha`, `--controller-sha` and
`--channel`. `start` saves a random operation ID and immutable source,
controller, channel and frozen-ref identity before its single workflow dispatch.
The supported CLI route first creates a unique remote build-claim branch for
that version and channel. An existing claim, a lost create response or a changed
`main` blocks the original dispatch. Pending work retains its claim. After
a continuation the create-only claim ref remains as durable controller proof,
including after DONE: publication and later public readback verify that exact
ref still points at the original controller SHA. It locks only the same version
and channel. Do not clean it as an ordinary merged branch. Explicit `stop` may
release the claim after terminal worker/Windows-child proof; that blocks further
continuation/publication and retains the local journal and CI evidence. An
uncertain one-shot claim DELETE is never repeated.
Direct manual workflow dispatch does not carry this ownership guarantee.
`status` reads the saved operation and remote jobs without changing state;
`hervat` records the observed run. If a read failed after local reservation,
`hervat` can dispatch the saved operation once Pawprint confirms there is no
matching run and the saved reservation precedes any remote claim attempt.
For Windows/macOS with an authenticated
`pending` receipt and a terminal worker it explicitly starts one continuation,
using the original create-only claim branch and controller SHA even when main
has advanced. Each continuation has its own saved attempt nonce and exact
predecessor; a lost response is reconciled by readback, never another POST.
Windows waits up to 20 minutes for the two IDs and collects for up to 30 minutes within
a 90-minute Forgejo job. Other Docker channels use 175 minutes, below the
measured three-hour runner limit; an earlier complete Linux build/consumer
cycle took 124m48s, which is context for the margin rather than a proven cold
build maximum. It retains the exact GitHub run IDs; collect performs
no GitHub dispatch or cancellation. macOS resumes only the existing saved
submission and bytes, then finishes consumer checks and upload. A successful
short worker with `outcome=pending` is never build/publication success and keeps
the original claim. If the original dispatch response is lost and no exact
operation ID appears in Forgejo, the state stays unknown. `stop` cancels only runs with that exact workflow input and waits for
terminal readback; Windows also needs terminal proof from its own GitHub helper.
For Windows, the CLI reads the operation journal from the exact Forgejo
run artifact and binds its run ID, controller SHA, source and operation ID before
accepting a reused green GitHub run or a no-dispatch stop. A missing or unsafe
artifact leaves the state unknown.
The `publish` action delegates to the existing channel publisher and requires
already signed manifest and checksum evidence. Build success is metadata only:
neither asset bytes nor a public release are proved by a green build run.
The CLI does not make signing keys available on a runner, so publication still
requires a separate trusted signing step. Keep `--state-dir` on durable storage.

The dedicated Mac cache serializes admission and execution for all candidates.
It admits at most two candidate trees, reserves 16 GiB of additional free space
per invocation and refuses admission when current cache bytes plus that reserve
exceed the 32 GiB cache budget. These are conservative operator policy budgets,
not a measured maximum build footprint; calibrate them on the designated Mac
before increasing capacity. Refusal preserves every pending submission/archive
and asks for evidence archiving and a capacity review; it never deletes them.


### Publieke vervolgstappen per kanaal

Start `linux-tar` als eerste voor de gedeelde Ubuntu-bundel. Zodra de
`build`-job van tar groen is, start je `linux-deb`, `linux-rpm` en
`linux-appimage` met `start --reuse-linux-bundle` in dezelfde release-state.
Hun installatieproeven en kandidaatbewijzen kunnen elkaar overlappen. Bij een
ontbrekende exacte cache stopt de bouwjob. Herstel zo nodig de tar-bouwjob op
dezelfde bron en hervat alleen de getroffen jobs. Een normale `start` houdt
de seriële bouwroute beschikbaar.

Bij een volledige release publiceer je de negen getekende kanalen met
`publish --assets-only` zodra alle verplichte controles groen zijn. Voer
daarna één keer `website-release --state-dir PAD --tag vX.Y.Z --sha SHA` uit.
Deze opdracht laat de website alle acht desktopmanifesten controleren, de
verwijzingen samen uitrollen en alle primaire downloadlinks in negen talen
teruglezen. Hervat dezelfde opdracht bij een onderbreking. Gebruik daarna de
bestaande `public`-opdrachten voor de webdemo en Homebrew en de openbare
totaalcontrole `overview`.

`release_channel_controller.py publish` werkt de downloadpagina direct bij
zodra het gekozen kanaal groen is en de getekende bestanden op Pawprint zijn
teruggelezen. Start en publiceer elk kanaal met dezelfde vastgelegde bron-SHA
en met zijn eigen operatie-ID, run-ID en bestanden. Andere kanalen kunnen
intussen bouwen of testen. De opdracht wacht per desktopkanaal maximaal een
uur op de exacte website-deployment en controleert de live downloadlinks.
Het webkanaal plaatst en verifieert de webdemo.

Gebruik na een onderbreking `public --website` met dezelfde run-ID, `--dist`
en `--evidence` om de websitecontrole te hervatten. Op macOS voert
`public` daarnaast de afzonderlijke Homebrew-publicatie uit.
Website-updates hebben een eigen eenmalige operation-ID; een verloren antwoord
leidt tot inspectie van die ID, nooit een tweede dispatch. Hervat `public` om de
terminale bronupdate en exacte website-deploycommit te controleren. Historische
paginahashes blijven bewijs van die bouw; de actuele controle vergelijkt in alle
negen talen uitsluitend de primaire rijen van het gekozen kanaal met zijn
getekende manifest. Een legitieme update van een ander OS blokkeert dit niet. Een opgeslagen voltooiing in `status` heet uitdrukkelijk
`recorded_completed_live_unverified`; alleen een nieuwe readback is live bewijs.

Voor web wordt uitsluitend het getekende kanaalarchief gebruikt, begrensd en
zonder links uitgepakt, intern gecontroleerd en met `deploy_web.sh --bundle-dir`
geplaatst. Ieder publiek manifestbestand wordt via HTTP nagehasht (maximaal acht
gelijktijdige verzoeken). De rootconfiguratie `.htaccess` blijft in de getekende
bundel en het manifest; `deploy_web.sh --verify-server-config-only --bundle-dir PAD`
leest haar via dezelfde strikt gecontroleerde SSH-host en webroot terug. Deze
modus voert geen upload, wissel of opruiming uit en bindt de reguliere
configuratiebytes aan hetzelfde live manifest. `.well-known/security.txt` blijft
via HTTP gecontroleerd. `deploy_web.sh --preflight-only` controleert bundel, tools en de
alleen-lezen SSH-vereisten vóór het duurzame deploy-intent, zonder opnieuw in te
pakken of te uploaden. Na herstel van zo'n preflightfout kunnen dezelfde bytes
regulier worden geplaatst. Na een werkelijk gestarte of onzekere deploy wordt
uitsluitend live gereconcilieerd. Een
ontbrekende of afwijkende livefile blokkeert hervatten zonder blinde herdeploy.
Voor macOS moet ook de publieke Homebrew-verwijzing exact URL en SHA256 dragen.
De tap-update moet eerst terminaal klaar zijn; een groene forge-upload alleen
betekent geen volledige macOS-publicatie. `rollback --rollback-from vMAJOR.MINOR.PATCH` is de expliciete verwijzingsrollback:
`--tag` en de kandidaatargumenten benoemen de reeds gepubliceerde, strikt oudere,
getekende doelversie. Eerst worden die publieke releasebytes opnieuw gelezen en
geverifieerd; geen artefact of tag wordt gewijzigd. De geselecteerde live
verwijzingen moeten nog de opgegeven oorspronkelijke versie bevatten, of het
oudere doel wanneer een eigen duurzaam rollback-intent al bestaat. Andere
OS-verwijzingen blijven staan. Rollbackfasen krijgen afzonderlijke journaalnamen
`rollback-from-<versie>-<fase>`. MacOS-rollback zet bovendien een blijvende
Homebrew-policy-pin; de volgende reguliere kanaalpublicatie wist die pin.

Homebrew wordt met één duurzame nonce op de vertrouwde tap-main aangeroepen;
verloren dispatchantwoorden worden uitsluitend op die nonce gereconcilieerd.
De exacte terminale taprun, caskhash en publieke URL/SHA256 worden nagelezen.
De websitebronworkflow mag op een latere main staan, mits zijn definitie exact
bytegelijk is aan de lokaal beoordeelde workflow; die nieuwe controller-SHA wordt
vóór dispatch opgeslagen. Een nieuwere andere updater wordt geweigerd.

Runtime budgets, measured preparation costs and unresolved infrastructure causes
are recorded in [RELEASE_OPERATIONS.md](RELEASE_OPERATIONS.md). Historical
Windows communication loss and crawler involvement have not been established
as causes by the available evidence.

### Noodzakelijke controles en hergebruik per kanaal

| Poort | Plaats en afhankelijkheid | Bewijsidentiteit / wanneer opnieuw |
| --- | --- | --- |
| Bronkwaliteit: static, scans en gekozen platformpoort | Vóór publicatie; macOS ook vóór toegang tot ondertekening | Alle vereiste taken terminaal groen op dezelfde bron-SHA; bronwijziging vereist nieuw bewijs |
| Actuele SDK | Vóór iedere nieuwe Linux/web-bouw: `make check-toolchain`; Debian 13 controleert de SDK in zijn eigen bouwcontainer; macOS vóór een nieuwe bouw | De werkelijk gebruikte Flutter-installatie moet overeenkomen met de bronpin en officiële stable-toolchain; geen vervanging door een cache-hit of eerdere CI |
| Gekozen kanaal bouwen | Alleen na bron-/ref-/versiecontrole en SDK-poort; Windows gebruikt de bestaande eigen native route | Vaste kandidaatref, bron-SHA, controller-SHA en operatie; een andere bron/controller geeft nieuw bewijs |
| Native consument | Na de bouw, uitsluitend het gekozen pakketprofiel; macOS en Windows via hun eigen adapter | Exact gebouwde archiefbytes; een ander archief vereist een nieuwe consumentenproef |
| Kanaalbewijs en ondertekening | Na succesvolle bouw en alle toepasselijke consumenten | Manifest, SHA256SUMS en handtekening binden bron, controller, kanaal en bestanden |
| Publieke bestanden | Na verificatie van alle voorgaande poorten | Lees dezelfde bytes terug; geen herbouw bij promotie |
| Website, webdemo en Homebrew | Na geauthenticeerde publieke bestanden, alleen toepasselijke oppervlakken | Duurzaam fasejournaal en daadwerkelijke URL-/hashcontrole; andere OS-rijen veranderen dit bewijs niet |

Een voortzetting van een bekende macOS-notarisatie gebruikt de bewaarde indiening en
archiefbytes. Daarvoor is geen nieuwe SDK-poort nodig: er wordt niets opnieuw
gebouwd. Onbekende schrijfacties vereisen eerst reconciliatie; opnieuw starten is
geen vervanging voor bewijs.

De onafhankelijke Linux/web-workflows delen één wachtrij zonder annulering. Elke
bouwcontainer krijgt 2 CPU en 8 GiB; de Windows-orchestrator krijgt 2 CPU en 4 GiB.
Consumenten en bewijsjobs krijgen 2 CPU en 4 GiB. De afzonderlijke Debian 13-daemon
krijgt dezelfde 2 CPU/8 GiB bij zowel imagebouw als containeruitvoering; CMake krijgt
twee parallelle compilatietaken. Omdat Flutter Ninja rechtstreeks aanroept,
begrenzen beide Linux-bouwroutes bovendien de echte Ninja-opdracht met `-j2`
via een tijdelijke PATH-wrapper, uitsluitend tijdens de bouw. Dit is toelatingsbeleid met bestaande bouwmarge,
geen gemeten maximum of garantie voor de gehele server: andere CI deelt capaciteit.
Mac- en Windows-runners behouden hun eigen kanaalwachtrij en native begrenzingen.

### Versieoverzicht vóór de volgende OS-stap

Gebruik het alleen-lezen versieoverzicht met het expliciet beoogde bereik:

```sh
python3 tool/release_channel_controller.py overview \
  --state-dir /duurzame/opslag/release \
  --tag vX.Y.Z --sha VOLLEDIGE_BRON_SHA \
  --expected-channels macos windows linux-deb web
```

Het overzicht toont alle negen kanalen en controleert per opgeslagen operatie
opnieuw dezelfde versie, bron en remote toestand. Ontbrekende lokale gegevens
betekenen `unknown`, niet dat een kanaal publiek ontbreekt. `partial` en
`complete` gelden voor het expliciet gekozen bereik; een nog lopende bouw of
alleen geüploade assets telt niet als volledig publiek gecontroleerd. De verse
controle verifieert ondertekende releasebytes en toepasselijke website-, web- en
Homebrew-verwijzingen. Zij kan daarom bestanden downloaden en netwerkverkeer
veroorzaken. Het commando start geen bouw, plaatsing of publicatie.

### Desktop video dependency updates

Windows video uses `video_player_win` (Media Foundation); YouTube/Vimeo uses
`webview_win_floating` (WebView2 Runtime). Linux uses libmpv, WebKitGTK 4.1 and
GStreamer codecs. The Linux module manifest and build jobs list the development
packages. `integration_test/desktop_media_test.dart` exercises native playback
and the native JavaScript bridge in the same engine, without external network
requests. `integration_test/windows_video_navigation_test.dart` adds physical
WebView2 child-frame key injection and a separate live YouTube probe through
`test_driver/windows_video_driver.dart`; `video_only` on the Windows workflow
retains evidence even on failure. This external-network test must distinguish
an actual PLAYING event from readiness and record browser policy failures.
Multi-display hardware remains a separate manual scenario.

The vendored Windows plugin pins WebView2 SDK 1.0.1661.34 for
`PermissionRequestedEventArgs3`: autoplay decisions opt out of profile storage.
Old runtimes lacking this interface deny rather than persist the grant.
Navigation interception is per controller and enabled only by the current
presentation canvas. Editors and upcoming-slide previews do not opt in.
Primary and audience Linux runners prepare a GTK overlay before realizing the
Flutter view. The webview backend reuses that overlay; reparenting an active
Flutter view stalls its renderer. Preparing the overlay creates no webview and
loads no network content.

Flatpak packaging needs an installed `org.gnome.Platform/x86_64/50` runtime, or
`FLATPAK_RUNTIME_DIR` pointing to its `files` directory. `flatpak_media.py` copies
libmpv and only dependencies absent from that runtime, recording package
versions, licence texts and hashes in the existing component inventory.

After changing a consumer Dockerfile, rebuild the consumer
images with `scripts/build_release_consumer_images.sh` and update their immutable
references in `scripts/release_consumers/images.json` before a release. Existing
published images do not acquire the new video libraries automatically.

Linux source compliance: after the final application/helper build, before making
a tarball or any package, run:

```sh
python3 scripts/linux_source_bundle.py stage "$PWD" build/linux/x64/release/bundle dist "$VERSION"
python3 scripts/linux_source_bundle.py verify build/linux/x64/release/bundle
```

This requires a clean committed source tree and resolved packages. It embeds the
exact project/package sources, licences, replacement/rebuild instructions and
binary hashes, and writes `dist/ocideck-linux-sources-$VERSION.tar.gz`. The
release workflows run this automatically and publish that archive. Debian 13
embeds its own source kit. Native `.deb`/`.rpm` also expose the notices under
`/usr/share/doc/ocideck`. Packaging rejects missing or stale source kits.

Flatpak source collection is automatic: `scripts/flatpak_sources.py` derives
exact source versions from every copied distro package, obtains them using
APT's authenticated Sources indexes, checks the complete `.dsc` archive envelope,
and embeds source, distro patches/recipes, copyrights and full GNU texts.
The builder needs `apt-get`, `dpkg`, Python 3, network access and permission to
update APT's indexes (the CI builder runs as root). Configured repository
`Signed-By` settings are retained; no authentication bypass is permitted.
`FLATPAK_SOURCE_DIR` is no longer an input or an approval mechanism. If the exact
source version has disappeared, rebuild against an available distro version;
never bypass source delivery. Allow additional time/disk space for these archives.

Our own source remains EUPL-1.2. The GPL media combination is distributed under
GPL-3.0-or-later via EUPL article 5; see `packaging/linux/DISTRIBUTION-LICENSES.md`
and the scoped review in `docs/LICENSE_COMPLIANCE.md`. A release still has to
pass actual packaging/consumer checks; `make licenses` alone is insufficient.

Independent release channels embed their build-specific source archive in each
artifact. The full release candidate also publishes the standalone Ubuntu
source archive; independent channels keep disjoint asset ownership.

For Windows runtimes such as Edge/WebView2 131 that do not emit an autoplay
permission request, video opt-in creates an isolated WebView2 environment with
`--autoplay-policy=no-user-gesture-required`. Its user-data folder is separate
from ordinary video previews and offline renderers. No environment variable or
global browser option is changed. Turning the slide's autoplay option off
recreates the controller with the default policy. Browser flags are a runtime
compatibility mechanism; the player-level waiting/recovery action remains the
fallback when the runtime or remote player still refuses playback. The Windows
probe compares ordinary-before/video-opt-in/ordinary-after with a real local
cross-origin audio frame, then the actual nocookie player without an earlier
physical interaction, and finally real child-window keys with confirmed focus.
