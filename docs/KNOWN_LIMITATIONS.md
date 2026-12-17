# OciDeck — Known limitations

> **Status:** current-state list of what is not there yet · **Status last reviewed:** 2026-11-08 · **Published by:** Stichting LibreKAT

This page exists so you do not have to assemble it yourself. Every item below
was already written down somewhere in this repository; they were spread across
five documents, which meant a reader met them one surprise at a time. Nothing
here is new — the pointers say where the full account lives.

For an alpha, this list is a feature. Read it before you decide whether OciDeck
fits what you are doing.

An explicit browser copy can retain a presentation package with media, but is
unencrypted and bound to the browser profile and site origin. Site-data deletion
or storage pressure can remove it; all encoded copies share a 5 MiB budget.
Later edits have no automatic crash recovery. A local file with a backup is
safer. See [USER_GUIDE.md](USER_GUIDE.md). *(Updated 2026-11-08.)*

## Releases are alpha and unsigned

Releases are tagged (see the [release feed](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases)) and every release carries the
app for all four platforms — macOS, Windows, Linux and web — plus both SBOM
formats and a `SHA256SUMS` list. That list is itself signed with minisign
(`SHA256SUMS.minisig`, public key `minisign.pub` in the repository root), so the
checksum chain has a verifiable anchor — one signature over the list covers every
artifact it names (#1014). The macOS build is signed with a Developer ID
and notarised by Apple, so it opens normally; the **Windows and Linux builds are
unsigned**, so Windows warns on first launch. Windows ships two ways in — a
portable zip and an installer (#1208/#1583) — and *both* are unsigned, so the
installer additionally asks for elevation as "Unknown publisher"; neither
contacts a server or updates itself. The release notes explain how to open each
one. Building from source remains the route where you do not have
to trust our build machine — the toolchain is pinned, and `make check-web`
asserts on your bundle what we assert on ours. → [BUILD.md](BUILD.md),
[FAQ.md](FAQ.md#is-ocideck-free-to-use)

**Windows staying unsigned is a weighed decision, not an oversight** (#1013,
closed 2026-07-31). Authenticode signing was assessed and declined. Since March
2024 no certificate type — neither OV nor EV — grants instant SmartScreen trust:
reputation is earned only through download volume, so signing would not remove
the warning up front. And every paid route costs either a hardware token the
maintainer must hold or a signing secret living in the release runner, which the
project's least-privilege stance rules out. The minisign-signed `SHA256SUMS`
plus building from source stay the provenance guarantee — and that covers the
installer as much as the zip: it is fetched into the release before the manifest
is computed, so it is one of the files that signature names. If download volume ever turns the
SmartScreen warning into a real barrier, the fallback is an OV certificate signed
by hand on a local machine — the same manual model as the macOS notarisation —
never a secret in CI. Linux artifact signing is handled a level up — by the
minisign signature over `SHA256SUMS` (#1014) — so a per-binary certificate is not
needed there either. →
[BUILD.md](BUILD.md#signing-status-of-the-published-artifacts),
[SECURITY.md](../SECURITY.md#release-artifact-integrity-and-signing)

*(Corrected 2026-07-28: this section said "Nothing is released" and described a
scope decision where only a web bundle would ship. Releases have included all
four platforms since `0.1.0` on 2026-07-25. The signing and notarisation points
remain true — the Windows and Linux binaries are unsigned, macOS is notarised —
but the claim that no binary exists is stale.)*

## A presentation's exports are pictures, not documents

A **deck's** PDF and PPTX are one bitmap per slide: no text layer, no alt-text,
no reading order, no selectable text. Hand over the Markdown or the HTML export
when the recipient needs to *read* rather than *look*. No WCAG conformance is
claimed, and nothing has been tested with a real screen reader. →
[ACCESSIBILITY.md](ACCESSIBILITY.md)

*(Narrowed 2026-08-20: this holds for a presentation. A **document** exports to a
PDF that is typeset rather than photographed — real text, selectable, searchable
and readable aloud, with the headings as a bookmark tree. Its own limits are
below.)*

## A document's PDF falls back to source when a drawing cannot be made

Formulas, Mermaid diagrams and charts are **drawn** into the PDF as vector art.
Where that fails, the PDF prints the block's **source** in a monospaced box with
a line above saying what it is — rather than leave an empty space, whoever needs
the diagram at least sees what should be there. It happens in three cases: a
chart whose numbers live in an external `data/*.json` that did not travel; a
diagram or formula the renderer could not produce; a drawing the PDF's own SVG
reader cannot parse. Windows and Linux now have an offline native renderer
for both Mermaid and formulas. Linux's WebKitGTK backend has produced actual
flowchart, Gantt and formula SVGs; Windows release verification remains pending. Charts are drawn in Dart and do
travel on every platform. Export to HTML for all three rendered in a browser, or
to LaTeX for typeset maths. *(Added 2026-08-20; narrowed the same day from
"always shows source" once the drawings landed, and corrected again once the
platform limits were actually measured.)*

## Charts in the visual document editor

A valid `chart` block renders in the visual document editor too. Double-click
to edit the chart, or edit its Markdown in Source. Malformed or unreadable
source remains editable; this does not imply support for every external chart
syntax. *(Corrected 2026-11-08: the earlier missing-chart-embed limitation no
longer applies.)*

## Exporting a document on the web build arrives as a download, not a saved file

Every format exports in the browser, but you cannot point it at a folder: the
browser file dialog wants the bytes up front rather than a save location, so the
finished bytes are handed to the browser as an ordinary download and land wherever
your browser puts downloads. A `.md` or `.tex` export keeps references to images
and chart data instead of embedding them — those files do not travel in a lone
download, so the export asks before shipping one; HTML, PDF and DOCX embed
everything in the single file. The PDF is the one to watch — on the web build there
is no hidden renderer for Mermaid diagrams and formulas, so those print their
source instead of being drawn (the row below).

*(Added 2026-08-20 as "exporting a document does not work on the web build" —
then the export reported failure and left the document untouched. Corrected
2026-08-30: #1720 made it work through a browser download on 2026-08-22, and this
page had gone on saying it did not.)*

## A document's PDF is set in a standard face, not in your document's font

The PDF picks a serif or a sans depending on which one the style profile uses,
but not the exact typeface — the same line the LaTeX export draws, which leaves
the font to the compiler. What travels is the structure and the page setup, not
the typography of the screen. Characters outside Latin-1 fall back to a bundled
font that covers Latin Extended, Greek and Cyrillic. On desktop the PDF export
dialog can load an extra font for missing glyphs, provided its license permits
embedding. This does not replace the standard base face or establish correct
layout for every script. The export reports remaining missing characters;
HTML or LaTeX may be more suitable. *(Corrected 2026-11-08: the previous absolute
claim about unavailable CJK, Arabic and Hebrew glyphs omitted the user-font
fallback.)*
*(Added 2026-08-20.)*

## A raster logo can print grainy, and the PDF says so rather than fixing it

The style profile's logo goes into the PDF at the size the profile asks for. A
small PNG blown up to that size shows its own pixels on paper, and no export can
repair that — the file does not hold more image. What the export does instead is
say so after writing, naming the file's pixel size, the resolution it works out
to, and the width that would suffice (150 dpi where the logo lands). A vector
logo would sidestep this entirely, but only the HTML export renders one: the
document view on screen and the PDF both read raster images only, and an SVG
logo is left out of the PDF rather than breaking the export. *(Added 2026-08-21.)*

## Footnotes in the HTML export sit at the back, never at the foot of a page

A document can ask for its footnotes at the foot of the page the reference falls
on, and the **Pagina's** view and the **LaTeX** export do exactly that. The
single-file **HTML** export cannot: an HTML page is one continuous flow with no
pages in it, and the only standard that could place a note on a printed sheet —
`float: footnote` from CSS Paged Media — is implemented by no browser. The HTML
export therefore always puts the notes at the end of the document, numbered, with
a link to each note and back again. The numbers are the same ones as on screen,
so nothing is lost or renumbered; only the position differs. Printing that HTML
to PDF keeps them at the back, and so does the built-in **PDF** export: which
note lands on which sheet only becomes clear after the layout, and by then the
sheet is set. If you need notes truly at the foot of the sheet, use the LaTeX
(`.tex`) export. *(Added 2026-08-18; the built-in PDF export added 2026-08-20.)*

## A printed HTML document has no page numbers

Print the document-mode HTML export — or choose *Save as PDF* — and the style's
header and footer band repeat on every sheet, with the text below them, not
underneath them. The **page number** in that footer is the one part that stays
behind. A browser will not tell the page it is printing to the content on it:
`counter(page)` only resolves inside an `@page` margin box, which no browser
implements, and used to print a literal `0` on every sheet. Rather than print a
wrong number, the export prints none. On screen the document is one continuous
page and the number reads 1, which is true there. When the recipient needs
numbered pages, use the **LaTeX (`.tex`)** export, whose engine counts pages
itself. *(Added 2026-08-20.)*

## The web (HTML) export leaves off the on-slide overlays

The app draws a layer of chrome *over* each slide: the footer (its text,
position and the `N / total` page number), the logo, the diagonal
classification watermark, the per-slide TLP badge and the personal-data
(PrivacyKat) badge. The editor preview, the presenter and the **PDF/PPTX**
exports all draw that layer, because they render through OciDeck's own slide
renderer. The single-file **HTML** export reproduces only the logo among these:
it is laid on each slide that shows it as an embedded image, in the same corner
and size as in the app. The rest it leaves off — it embeds each slide's Markdown
for an in-browser renderer together with the theme's colours and font, and
carries the deck's classification as its own banner across the top of the
document instead of the per-slide badge. So a footer such as
`www.chateau-it.nl`, the page number, the watermark and the TLP/PrivacyKat
badges are simply absent from the `.html` — that overlay layer is a property of
OciDeck's rendering, not of the deck Markdown, and there is nothing in the
exported file to reproduce it from. When the recipient needs the footer or page
numbers in a shared file, hand over the **PDF** (or **PPTX**) export, which
keeps them. *(Added 2026-08-07 — the classification banner travels as a top
banner; the logo now travels on each slide too, since 2026-08-13; #1330.)*

## Importing a presentation is a conversion, not a copy

A PowerPoint, Keynote or Impress file can be imported, but OciDeck's slide model
is deliberately simpler than the sources': fixed layouts, one chart or one table
per slide, no free positioning. Animations, transitions, merged table cells,
audio and the source's own colours and fonts do not come across, and free-placed
text boxes are merged into reading order. What was dropped is written onto a
note slide beside the slide it came from rather than left for you to discover,
and no data is ever thinned out to make a slide fit — but you do have to check
the result. Keynote is the weakest of the three: its content is a binary format
whose meaning lives in Apple's application, so a `.key` that cannot be
reconstructed falls back to its preview image plus salvaged text.

Importing one file lets you decide per losing slide between carrying it over as
completely as possible, keeping only the pictures it already contained, and
skipping it with the note that says why; the queue for several files at once
does not ask and always carries everything over. Note what "keeping only the
pictures" is not: OciDeck cannot render a source slide to an image. That would
mean driving an external office suite, which the import deliberately does not
do, so a slide whose meaning lived in its layout cannot be preserved as a
picture of itself. *(Added 2026-07-24.)*

The "not converted" note slides and the import's error messages are written in
the user's own language and stored that way, since the note is content that
lives in the file (#806). One thing stays untranslated on purpose: the per-slide
progress line "Slide 3/10" shown while a file is being read. It is transient and
almost entirely a number, and localising it would need a separate progress seam;
the note content and the failure messages, which the user actually keeps or acts
on, are localised like the rest of the interface. *(Added 2026-07-24.)*

Separately: the importers have only ever been run against archives the test
suite builds itself. No file written by PowerPoint, Impress or Keynote has been
through them. → [USER_GUIDE.md](USER_GUIDE.md#importing-presentations-powerpoint-keynote-impress),
[design/VERIFICATION.md](design/VERIFICATION.md) item 11 *(added 2026-07-24)*

## Importing a document takes its style, but a profile has one heading colour

A `.docx` or `.odt` import reads the house style and offers it as a style
profile (fonts, colours, the logo on every page, header and footer — see the
[User Guide](USER_GUIDE.md#importing-a-word-or-libreoffice-document)). One
thing stays behind: a style profile has **one heading colour**, so a document
whose Heading 2 has a colour of its own keeps that only for Heading 1; the
dialog lists the other colours under *Niet overgenomen*. The font the document
asks for is kept by name even when OciDeck cannot show it; the screen uses a
stand-in and the exports name the real one, except the PDF and LaTeX, which
only take its serif/sans class (see above). *(Added 2026-09-19, #2119.)*

## A spreadsheet import keeps values, not the sheet

An `.xlsx`/`.ods`/`.csv` import produces one GFM table per worksheet: the
*values* a reader would see — formulas land as the value the sheet last
computed, dates as `yyyy-mm-dd`. What has no table shape stays behind:
formatting, merged cells (flattened), column widths, charts, images and pivot
tables, and any rows or columns past the import budget (65 536 × 1024, the
same ceiling Excel draws). Cells lost that way are counted under *niet
overgenomen* rather than silently dropped. `.xls` (the binary OLE2 format) is
not recognised at all — the bytes carry no readable structure for a zip+XML
parser. *(Added 2026-10-02, #2225.)*

## Left-to-right only

The interface and the slide canvas are left-to-right. None of the 32 interface
languages is right-to-left, and no direction-sensitive layout primitives are in
use. This also governs your *content*: an Arabic or Hebrew paragraph on a slide
gets the wrong base direction. → [ACCESSIBILITY.md](ACCESSIBILITY.md)

## The translations have not been reviewed

Roughly 107,800 translated strings across 32 interface languages (counted
2026-08-30; Dutch is the source the other thirty-one are translated from),
produced during AI-assisted development and never reviewed word by word by a
native speaker. A build gate catches a *missing* string, not a wrong one. →
[README.md](../README.md#contributing)

*(Corrected 2026-08-30 on two counts. The figure said 71,500 and had grown by
half since it was written — it is a count of table entries and moves with every
string added, so treat the date as part of the number. And this said "about fifty
field labels in the slide editors and a handful of blocking messages still show
their Dutch source text whatever your language setting": that is no longer true.
An editor field label reaches the screen through `l10n.d(widget.label)` like any
other string, and `test/app_localizations_test.dart` fails the build when such a
source key is missing from any language it has to cover.)*

## The web build does less than the desktop build

The browser cannot work with local project folders or browse WebDAV. A URL import that
the browser blocks on CORS grounds is retried through a proxy on the host that
served the app — so that host sees the address you typed. The first visit
downloads a large bundle. → [HOSTING.md](HOSTING.md), section *Web build
limitations to communicate*

## Video calls are proven on macOS and web — not yet on Windows or Linux

A real two-person Jitsi call was proven on the released macOS build and on the
released web bundle (preflight, join, two-way audio/video, mute, camera, screen
share, leave and rejoin — full matrix in
[design/NATIVE_CALLS.md](design/NATIVE_CALLS.md)). The Windows and Linux builds
share the same code path but were **not** proven on hardware, so they are not
claimed; treat a call there as untested until a real call says otherwise.
Browser-specific boundaries: the page cannot pin the server certificate, plain
`http` meeting links work only to a literal loopback address (`127.0.0.1`, not
the name `localhost`), and the browser asks its own per-site permissions for
camera, microphone and screen share. A whole-call audio source for
transcription is implemented on macOS, Windows, Linux and web. The vendored
Windows/Linux binding now attaches a native sink to each decoded audio track;
its PCM ownership, separate sources, mute, stop and queue bounds are tested in
C++. A real two-person call remains proven only on macOS and web: Windows/Linux
release and device verification is still pending. iOS and Android have no
per-source tap available in OciDeck. The recording,
the live-server opt-in and the transcript then follow the same contract as
a microphone take — per-session consent, no silent upload, and a dropped
live link never stops the take. What a call adds is provenance:
`sources.json` records track ids, roles, frame counts and silence ticks
per source, so a transcript can name missing source audio in an
*Ontbrekend* line — but it never labels speakers from the participant
roster, and a missing or malformed manifest claims nothing. *(Added
2026-10-26, issues #2538 and #2527; recording contract #2528–#2530.)*

## Local transcription is measured on macOS and web only

The local whisper.cpp engine was measured on the released macOS build and
on the shipped web bundle (Chrome, Firefox and WebKit; `small` and `base`
models — `large-v3-turbo` does not fit the 2 GB WASM memory). Windows and
Linux run the same pinned source but have **no real-hardware proof on
file**: the module is offered there, it is just not claimed as measured.
The per-platform matrix — which sources exist, which routes were proven
where, and what each claim's evidence is — lives in
[TRANSCRIPTION_SETUP.md](TRANSCRIPTION_SETUP.md). *(Added 2026-10-26,
#2523.)*

## The Windows single-instance and runtime packaging are not hardware-proven

Two #2627/#2630 changes reach Windows code that the development machines
cannot exercise: the named-mutex single-instance check with `WM_COPYDATA`
argument forwarding (a second `ocideck.exe report.md` hands the file to the
running window instead of opening a second app), and the app-local Microsoft
Visual C++ runtime DLLs (`msvcp140.dll`, `vcruntime140.dll`,
`vcruntime140_1.dll`) that CMake now installs beside the executable for both
the ZIP and the Inno installer. Both were written against the documented
Win32 contracts and reviewed statically; the release smoke test verifies the
runtime files land in the installed payload. What no machine here could do is
prove the runtime behaviour on real Windows hardware — treat both as untested
until a Windows run says otherwise, in line with the call and transcription
entries above. The time-to-first-frame ceiling for Windows is likewise open
(#2657): no milestone logging or baseline figure exists yet. *(Added
2026-10-29.)*

## Linux dual-screen presenting rests on an upstream workaround

On Linux the presenter opens a second Flutter engine on the beamer. Under
X11/XWayland two upstream engine defects stack up: GTK keeps its GLX context
current after painting, so the audience window's compositor never gets an EGL
context and renders solid black while staying interactive
(flutter/flutter#196708), and destroying that secondary view can end the
process with a GLX BadAccess (flutter/flutter#196709). The vendored window
plugin therefore clears GDK's current GL context before creating the view,
and the presenter hides and reuses the audience window instead of destroying
it. The repair is reviewed against the upstream reports and the park/reuse
path is covered by an XWayland test with two virtual outputs. It checks the
slide pixels and verifies that the audience window survives a native close
request and is reused. Under Sway, automatic repositioning needs access to
`SWAYSOCK` and an XWayland connector name that Sway recognises. If the
audience window stays on the wrong display, OciDeck hides it and continues
on one screen. The [user guide](USER_GUIDE.md) describes how to assign
the audience output for one Sway session. Native Wayland uses the
single-screen or offline HTML routes (#3323).
*(Updated 2026-12-17.)*

## Browse… shows what the system file dialog shows

Open → Browse… hands the choice to the operating system's own file dialog.
OciDeck suggests the library folder and sets no file filter; how the dialog sorts
and groups that folder is up to the system. On two systems, a file another
program has just written can seem to be missing:

- **macOS.** The open and save dialogs of every app share one view setting. When
  the dialog groups by *Date Last Opened*, a new file you have never opened can
  land at the bottom in *Earlier*, even if Finder shows it at the top. Go to the
  same folder in the dialog as in Finder. For *Downloads*, click it in the
  sidebar or use **Shift-Command-G** and enter `~/Downloads`. Under *Group By*
  (the grid button with the arrow), choose *None* to turn grouping off or
  *Date Added* to see new downloads together. The setting also applies to
  other apps. You can also drag a `.md` or `.ocideck` file from Finder onto
  the main OciDeck window to open it directly. OciDeck Web on a Mac can show
  the same grouping when the browser uses the macOS Open dialog.
- **Linux.** The dialog comes from the desktop portal. Up to xdg-desktop-portal
  1.16 (Debian 12, Ubuntu 22.04), the portal drops the suggested folder when
  opening a file, so a GTK dialog can start in *Recent*. That list holds only
  files the desktop has recorded as used. Go to the folder containing the file
  in the dialog. Version 1.18 and later forward the suggested folder. Your
  desktop's file chooser decides whether to open it.
  [XDG Desktop Portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.FileChooser.html#org-freedesktop-portal-filechooser-openfile)

For files in the OciDeck library, you can also use the list in OciDeck's own Open
dialog. See [#2561](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/2561)
and [#3498](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3498).

## Marp CLI: the theme loads, with one documented caveat

The saved `.md` is designed to be processed by the Marp CLI and the VS Code Marp
extension. *(Corrected 2026-08-27: this section said compatibility was
"unverified". It is now verified against the real Marp CLI — see below.)*

A saved project writes a `.marprc.yml` next to the `.md` that registers the
generated `themes/<theme>.css` via Marp's `themeSet` option. A plain invocation
run **from the project folder** loads the theme with no extra flags:

```sh
marp deck.md -o out.html
```

This is verified by a pinned, repository-native real-Marp check
(`tool/marp-check`, run via `make check-marp` / `make check-full`) that renders a
minimal split fixture and asserts the `section.split` two-column layout survives
in both the DOM/CSS and a screenshot — including after moving the folder and on
paths containing spaces.

**The one caveat:** Marp CLI does not auto-discover a stylesheet placed beside
the deck. The `.marprc.yml` is what makes the plain invocation work, so **run
Marp from the project folder** (where `.marprc.yml` lives). If you run it from
elsewhere, or pass `--no-config-file`, Marp falls back to its default theme and
the `section.split` layout is lost — that is the documented limitation, not a
bug. The portable `.ocideck` package carries the same `.marprc.yml` at its root,
so extracting it and running `marp <name>.md` from the extracted folder works the
same way. → [FILE_FORMAT.md](FILE_FORMAT.md)

## Co-authoring: table cell edits do not sync

When two or more people work on a deck together, every field on a slide
synchronises on edit — except the **table cells** themselves. A new slide
arrives complete (the whole table travels on insert), but editing a cell on an
existing slide does not reach the other participants. The title, notes, and all
other fields of the same slide do sync; only the cell content is left out.

This is a deliberate v1 boundary: cell-level sync would need a finer operation
than "replace the whole table" to avoid two people in different cells
overwriting each other, and that is design work for a later phase. The editor
shows a warning when a table slide is open in an active collaboration session.
→ [USER_GUIDE.md](USER_GUIDE.md#working-on-a-deck-together)

## Much of it has never met a real server

A worklist of what is built, passes its own tests, and has never been exercised
against a real forge, a second operating system or a real report is kept
deliberately. It is in Dutch. →
[design/VERIFICATION.md](design/VERIFICATION.md)

## AI assistance brings its own model, and does not speak MCP

Nothing is bundled: AI features stay dark until you point the app at an
OpenAI-compatible endpoint you run or pay for yourself. Two shapes of that are
worth knowing in advance. **One model name serves every feature** — text drafting
and image alt-text alike — so a text-only model leaves the image features failing
rather than degrading. And OciDeck **is not an MCP client or server**; exposing it
as one, so an external agent could drive it, is designed but unbuilt, and would
not be a way to attach a model in any case. →
[USER_GUIDE.md](USER_GUIDE.md#ai-assistance-optional),
[design/AI_ASSIST.md](design/AI_ASSIST.md)

## The privacy check is an aid, not a guarantee

It reduces the chance that personal data leaks out unintentionally. It does not
promise that everything is found, and image scanning cannot see what a
photograph is *of*. → [PRIVACY.md](PRIVACY.md),
[USER_GUIDE.md](USER_GUIDE.md#privacy-check)

## Screenshots are in the root README

*(Corrected 2026-07-28: this said "There are no screenshots" — the root
[`README.md`](../README.md) now carries screenshots of the editor, presenter,
charts, cockpit, timeline, quiz, TLP marking, dark mode, the privacy panel and
the export dialog, and `docs/images/` holds twelve images.)*

---

*This page replaces the roadmap section that used to sit in
[FAQ.md](FAQ.md) — a roadmap nobody maintains is worse than none. What is
planned is decided in the issue tracker, in the open.*

## Desktop video requirements

Windows MP4 playback uses Media Foundation and the codecs installed in Windows.
YouTube/Vimeo requires the Microsoft Edge WebView2 Runtime and online media
permission in OciDeck. Linux uses libmpv for files and WebKitGTK 4.1 plus
GStreamer codecs for embeds. Linux defaults to software video decoding, which
can increase CPU usage for large videos. Debian/RPM/AUR packages declare runtime dependencies;
AppImage and tarball users must install them themselves. On Debian/Ubuntu:
`sudo apt install libmpv2 libwebkit2gtk-4.1-0 gstreamer1.0-plugins-good gstreamer1.0-libav`.
Flatpak includes libmpv and uses WebKitGTK from the GNOME runtime.

The Windows/Linux embed backend uses a native child view. Flutter overlays
(including slide titles) and clipping have limitations. The native player is
temporarily hidden while a dialog or another route covers the slide. Native video
playback has an integration test in `integration_test/desktop_media_test.dart`;
live YouTube playback still needs a manual check with an embeddable video.
