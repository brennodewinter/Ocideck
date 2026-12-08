# OciDeck — Benutzerhandbuch

> **Stichting LibreKAT** · 2026-11-30

Mit OciDeck erstellen Sie Präsentationen und Dokumente. Starten Sie im Browser oder installieren Sie die Desktop-App für lokale Projektordner.

## OciDeck öffnen oder installieren

### Browser

[OciDeck im Browser öffnen](https://ocideck.librekat.nl/). Eine Installation ist nicht nötig. Laden Sie Ihre Arbeit vor dem Schließen des Tabs herunter. Eine im Browser gespeicherte Präsentationskopie ist optional und kann beim Löschen der Websitedaten verloren gehen.

### Windows

1. Laden Sie das Windows-x64-Installationsprogramm `ocideck-windows-x64-setup-<version>.exe` von den [OciDeck-Veröffentlichungen](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) herunter.
2. Führen Sie es aus und öffnen Sie OciDeck im Startmenü. Wählen Sie ohne Administratorrechte die Installation für Ihr Benutzerkonto. Warnt SmartScreen vor der fehlenden Signatur, prüfen Sie den Download nach den Versionshinweisen. Bei einer Richtliniensperre wenden Sie sich an Ihre Administration.
3. Beenden Sie OciDeck vor einem Update und starten Sie das neue Installationsprogramm. Alternativ entpacken Sie die portable ZIP-Datei und öffnen `OciDeck/ocideck.exe`.

### macOS

1. Laden Sie die macOS-ZIP-Datei von den [OciDeck-Veröffentlichungen](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) herunter. Die signierte und notarisierte App benötigt macOS 12 oder neuer und unterstützt Apple Silicon und Intel.
2. Entpacken Sie die ZIP-Datei, verschieben Sie `OciDeck.app` nach Programme und öffnen Sie die App. Beenden und ersetzen Sie die App für ein Update.
3. Auf Apple Silicon können Sie auch [das Homebrew-Tap für OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck) verwenden.

### Linux

Wählen Sie ein x86-64-Paket von den [OciDeck-Veröffentlichungen](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu oder Linux Mint.** Installieren Sie `.deb` mit der Paketverwaltung. Für Debian 13 gibt es ein eigenes Archiv.
- **Fedora oder openSUSE.** Installieren Sie `.rpm` mit der Paketverwaltung.
- **Andere Distributionen.** Machen Sie das AppImage ausführbar und öffnen Sie es. Schritte für Flatpak und das portable Archiv stehen in den Versionshinweisen.
- Installieren Sie für ein Update das neue Paket oder ersetzen Sie den portablen Download. Speichern Sie Ihre Arbeit außerhalb des Programmordners.

## Präsentation oder Dokument erstellen oder öffnen

1. Wählen Sie auf der Startseite **Neue Präsentation** oder **Neues Dokument**. Mit **Öffnen...** wählen Sie eine Markdown-Datei (`.md`) oder ein OciDeck-Paket (`.ocideck`).
2. Fügen Sie eine Folie hinzu und wählen Sie einen Typ wie Titel, Liste oder Bild. Schreiben Sie ein Dokument im visuellen Editor oder bearbeiten Sie den Markdown-Quelltext.
3. Speichern Sie unter Windows und Linux mit `Ctrl+S`, auf dem Mac mit `Cmd+S`. Behalten Sie im Browser die heruntergeladene Datei. Halten Sie auf dem Desktop den ganzen Projektordner mit seinen Medien zusammen.

## Präsentieren, exportieren oder teilen

- Wählen Sie **Präsentieren**, blättern Sie mit den Pfeiltasten und beenden Sie mit `Esc`. Unter Linux mit Wayland präsentieren Sie im aktuellen Fenster. Für einen separaten Bildschirm öffnen Sie dort den Offline-HTML-Export im Browser.
- Wählen Sie **Exportieren**. Nutzen Sie PDF für ein festes Layout, HTML für einen Browser oder `.ocideck` für bearbeitbare Inhalte mit Medien.
- Lesen Sie die Datenschutzbefunde und prüfen Sie genau die Kopie, die Sie teilen möchten. Beim bereinigten Export bleiben die Originaldaten in der Quelle. Die Browserprüfung durchsucht Text, prüfen Sie Personenfotos selbst.
- Falls Ihre Organisation OciServe nutzt, öffnen Sie ihre Dateien über die Startseite. Folgen Sie bei Einladungen und Freigabelinks den mitgelieferten Anweisungen.

## OciDeck besser nutzen

- Unter **Einstellungen**, **Allgemein** wählen Sie die Sprache und vergrößern die Oberflächenschrift auf bis zu 200 %.
- Suchen Sie im Handbuch über die Suchschaltfläche und passen Sie die Schriftgröße über die Textgrößentasten an.
- Schreiben Sie aussagekräftige Alternativtexte für Bilder. Wählen Sie für Hilfstechnologien beim HTML-Export eine Textalternative und prüfen Sie die Datei.

## Weitere Hilfe

- [Tastenkürzel](SHORTCUTS.md)
- [Barrierefreiheit und ihre Grenzen](ACCESSIBILITY.md)
- [Häufige Probleme lösen](TROUBLESHOOTING_GUIDE.md)
- [Aufnahme und Transkription einrichten](TRANSCRIPTION_SETUP.md)
- [Ausführliche Referenz auf Englisch und Niederländisch](USER_GUIDE.md)
