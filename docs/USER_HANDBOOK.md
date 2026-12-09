# OciDeck — User guide

> **Status:** current user guide · **Status last reviewed:** 2026-11-30 · **Published by:** Stichting LibreKAT

Use OciDeck to make presentations and documents. Start in your browser or install the desktop app to work with local project folders.

## Open or install OciDeck

### Browser

[Open OciDeck in your browser](https://ocideck.librekat.nl/). There is nothing to install. Save a download before you close the tab. A browser copy of a presentation is optional and can disappear if you clear site data.

### Windows

1. From the [OciDeck releases](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest), download the Windows x64 setup file, `ocideck-windows-x64-setup-<version>.exe`.
2. Run the installer and open OciDeck from the Start menu. Choose the per-user installation if you lack administrator rights. If SmartScreen warns that the installer is unsigned, follow the download verification steps in the release notes. On a managed computer, ask your administrator if policy blocks installation.
3. To update, close OciDeck and run the new installer. The portable ZIP is an alternative. Extract it and open `OciDeck/ocideck.exe`.

### macOS

1. Download the macOS ZIP from the [OciDeck releases](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). The app requires macOS 12 or later and supports Apple Silicon and Intel. The release is signed and notarised.
2. Extract the ZIP, move `OciDeck.app` to Applications and open it. To update, quit OciDeck and replace the app with the new copy.
3. On Apple Silicon, you can also use [the OciDeck Homebrew tap](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Choose a 64-bit x86 package from the [OciDeck releases](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu or Linux Mint.** Install the `.deb` with your package manager. For Debian 13, use the separate Debian 13 archive.
- **Fedora or openSUSE.** Install the `.rpm` with your package manager.
- **Other distributions.** Mark the AppImage executable and open it. The release notes give the steps for Flatpak and the portable archive.
- To update, install the new package or replace the portable download. Keep your work outside the application folder.

## Create or open your work

1. On the welcome screen, choose **New presentation** or **New document**. Use **Open...** to open an existing Markdown file (`.md`) or OciDeck package (`.ocideck`).
2. For a presentation, add a slide and choose its type, such as a title, a list or an image. For a document, start writing in the visual editor. You can also edit the Markdown source.
3. Save with `Ctrl+S` on Windows and Linux or `Cmd+S` on a Mac. In the browser, keep the downloaded file. On desktop, keep the whole project folder together so images and other media stay available.

## Present, export or share

- Choose **Presenting**, use the arrow keys to move and press `Esc` to exit. On Linux with Wayland, use the current app window. To show the presentation on a separate screen, open the offline HTML export in a browser on that screen.
- Choose **Export** for a copy to give to someone else. Use PDF for a fixed layout, HTML for a browser or `.ocideck` to pass on editable work with its media.
- Review the privacy check and preview the exact copy you plan to share. When you choose a redacted export, the editable source keeps the original data. In the browser, review photos of people yourself. The browser privacy check scans text for personal data.
- If your organisation uses OciServe, open its files through the OciServe option on the welcome screen. For an invitation or share link, follow the instructions supplied with the link.

## Make OciDeck easier to use

- Open **Settings**, then **General**, to choose the interface language and enlarge the interface text up to 200%.
- In this guide, use the search button to find a word and the text-size buttons to change the reading size.
- Add meaningful alternative text to images. For a presentation that people can read with assistive technology, choose the HTML export option for a text alternative and check the exported file.

## Find more help

- [Keyboard shortcuts](SHORTCUTS.md)
- [Accessibility features and limits](ACCESSIBILITY.md)
- [Troubleshooting common problems](TROUBLESHOOTING_GUIDE.md)
- [Set up recording and transcription](TRANSCRIPTION_SETUP.md)
- [Detailed feature reference in English and Dutch](USER_GUIDE.md)
