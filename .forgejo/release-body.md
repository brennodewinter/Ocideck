OciDeck @VERSIE@ — a presentation tool where the content, not the canvas, is
the document. Decks are Marp Markdown: plain text you can read, diff and keep.

**Try it without installing:** <https://ocideck.librekat.nl/> runs this same
version in your browser. Editing runs in your tab. Download your work before closing it.

## Downloads

| Platform | File |
| --- | --- |
| macOS 12+ (Apple Silicon and Intel) | `ocideck-macos-@VERSIE@.zip` |
| Windows — installer | `ocideck-windows-x64-setup-@VERSIE@.exe` |
| Windows — portable zip | `ocideck-windows-x64-@VERSIE@.zip` |
| Linux — AppImage (most distributions) | `ocideck-linux-x86_64-@VERSIE@.AppImage` |
| Linux — Debian / Ubuntu / Mint | `ocideck-linux-amd64-@VERSIE@.deb` |
| Linux — Fedora / openSUSE | `ocideck-linux-x86_64-@VERSIE@.rpm` |
| Linux — Flatpak (x86-64) | `ocideck-linux-x86_64-@VERSIE@.flatpak` |
| Linux — Flatpak component inventory (CycloneDX) | `ocideck-linux-x86_64-@VERSIE@.flatpak.cdx.json` |
| Linux — portable tarball | `ocideck-linux-x64-@VERSIE@.tar.gz` |
| Linux — Debian 12 compatible, x86-64 | `ocideck-linux-debian12-x86_64-@VERSIE@.tar.gz` |
| Linux — accompanying project/package sources | `ocideck-linux-sources-@VERSIE@.tar.gz` |
| Web bundle (self-hosting) | `ocideck-web-@VERSIE@.tar.gz` |

Also attached: the Software Bill of Materials in CycloneDX
(`ocideck-@VERSIE@.cdx.json`) and SPDX (`ocideck-@VERSIE@.spdx.json`),
`SHA256SUMS` over every file above, and `SHA256SUMS.minisig` — a minisign
signature over that list.

## Opening the download on each platform

The macOS build is signed and notarised; the Windows and Linux builds are not
code-signed. Only Windows warns on first launch — a Linux tarball does not.
Verify the download below, then:

**macOS.** Signed with a Developer ID and notarised by Apple — it opens with a
normal double-click, no workaround needed. (Check with `spctl -a -t exec
OciDeck.app`: it reports `source=Notarized Developer ID`.)

**Windows.** Use the installer for installation and upgrades. The zip is an optional portable build.

- **Installer** (`ocideck-windows-x64-setup-@VERSIE@.exe`) — installs to Program
  Files with a Start menu shortcut, registers `.ocideck` (and adds OciDeck to
  *Open with…* for `.md`), and uninstalls through *Apps & features*. Without
  administrator rights, choose the per-user install when it asks. To upgrade,
  close OciDeck and run the new installer: it reuses the existing installation
  folder and replaces the app while keeping your settings and presentations.
- **Portable zip** (`ocideck-windows-x64-@VERSIE@.zip`) — unpack and run
  `OciDeck/ocideck.exe`. Extract future versions into the same parent folder
  and confirm replacement of existing files. Older downloads used a versioned
  `ocideck-<version>/` folder: remove that old app folder manually after moving
  any presentations you saved there. The zip does not remove old app folders.

For optional desktop update checks, open **Settings → About OciDeck →
New versions**. Download and install the update using the same method as before.

Both are unsigned, so SmartScreen shows "Windows protected your PC": choose
**More info**, then **Run anyway**. The installer additionally asks for
elevation as *Unknown publisher*. Check the download against `SHA256SUMS` (and
`SHA256SUMS.minisig`) before you run either — that signature, not a certificate,
is what attests where these files came from.

**Linux.** Pick the package that fits your distribution. Flatpak runs in a
sandbox; the other packages run as normal desktop applications.

- **AppImage** — `chmod +x ocideck-linux-x86_64-@VERSIE@.AppImage`, then run it. One
  file, no installation, works on most distributions.
- **Debian / Ubuntu / Mint** — `sudo apt install ./ocideck-linux-amd64-@VERSIE@.deb`.
- **Fedora / openSUSE** — `sudo dnf install ./ocideck-linux-x86_64-@VERSIE@.rpm`
  (or `sudo zypper install ./ocideck-linux-x86_64-@VERSIE@.rpm`).
- **Flatpak** — install Flatpak through your distribution, then add a remote
  that provides GNOME 50 (for example,
  `flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`).
  Run `flatpak install flathub org.gnome.Platform//50`,
  `flatpak install ./ocideck-linux-x86_64-@VERSIE@.flatpak` and
  `flatpak run com.dewinter.ocideck`. This direct bundle does not include its
  runtime and is not a Flathub app listing. It grants access to your home files,
  network, audio, display and Secret Service so OciDeck can work there.
- **Any distribution** — unpack `ocideck-linux-x64-@VERSIE@.tar.gz` and run
  `./ocideck`.

If an older distribution rejects that bundle because of glibc or libstdc++, use
`ocideck-linux-debian12-x86_64-@VERSIE@.tar.gz` instead. It is the same source
commit compiled inside Debian 12 using the pinned Flutter SDK, and runs as a
normal Linux desktop app after extraction. It is x86-64 only. You can also
[build it yourself with Docker](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/tag/@TAG@/scripts/debian12_builder/README.md).

The non-Flatpak builds need GTK 3, `libsecret-1` and `liblzma5`; the `.deb` and `.rpm` pull
them in, and any GTK desktop already has them. For the AppImage or tarball on a
minimal system: `sudo apt install libgtk-3-0 libsecret-1-0` (Debian/Ubuntu).

### Presenting on Linux Wayland

On Wayland, opening a second OciDeck window for the audience can leave the
editor unresponsive after the presentation. When you start a two-screen
presentation, choose **Continue** to present in the current OciDeck window.
For a second screen, choose **HTML file (works offline)** when available for
your deck or document. For a document, the export dialog opens with HTML
selected.
Save the `.html` file and open it in a browser. Move the browser to the second
screen, switch it to fullscreen and scroll through the slides or document.
On X11, choose the audience display in OciDeck.
[Wayland workaround #3323](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3323)

## Verifying what you downloaded

First check that the checksum list vouches for your files:

```
sha256sum --ignore-missing -c SHA256SUMS
```

(macOS: `shasum -a 256 -c SHA256SUMS --ignore-missing`.)

`SHA256SUMS` on its own tells you only that you have the bytes it lists — not who
published them. The list itself is therefore signed. Verify that signature with
[minisign](https://jedisct1.github.io/minisign/) and the project's public key
([`minisign.pub`](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/tag/@TAG@/minisign.pub)):

```
minisign -Vm SHA256SUMS -p minisign.pub
```

The key's ID is `CF0BCBD82CFD5B85`. Since the key and the signature come from the
same host as this download, cross-check that ID against an independent copy — the
[source repository](https://pawprint.vigilis.online/LibreKAT/Ocideck) or the
[GitHub mirror](https://github.com/brennodewinter/Ocideck) — before you trust it.

Because `SHA256SUMS` covers every file above, one verified signature over the
list anchors the whole release: tampering with any *listed* artifact breaks its
checksum, and the signed list is what vouches for those checksums. The macOS build
additionally carries an Apple notarisation attesting its publisher; for the
strongest guarantee on any platform, build from source — every artifact above
comes from a workflow in this repository that you can read, and `make
check-toolchain` pins the exact Flutter release used.

## What is in it

See [CHANGELOG.md](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/tag/@TAG@/CHANGELOG.md)
for the full list, and
the [user guide in your language](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/tag/@TAG@/docs/README.md#user-guide-languages)
to get started. Both links describe the version you just downloaded.

Our own code is licensed under EUPL-1.2. The Linux combination with GPL libmpv
is distributed under GPL-3.0-or-later through EUPL article 5; third-party
components retain their own terms. Every Linux bundle includes source and
notices in `share/doc/ocideck`; Flatpak also includes matching distro sources
in `/app/share/doc/ocideck-flatpak`. Pass these on when redistributing.
Published by Stichting LibreKAT. Security
findings: <security@librekat.nl> — see
[SECURITY.md](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/tag/@TAG@/SECURITY.md).
