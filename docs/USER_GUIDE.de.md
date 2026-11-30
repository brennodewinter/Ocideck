# OciDeck — Funktionsübersicht

> Maschinelle Übersetzung. Technische Details stehen in der [englischen Originalfassung](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/commit/3af77d4e2b1c92fdec4bfa4b42fbcbe69294627b/docs/USER_GUIDE.md).

> **Status:** Aktuelle Funktionsreferenz · **Letzte Überprüfung:** 30.11.2026 · **Veröffentlicht von:** Stichting LibreKAT

Verwenden Sie die [Bedienungsanleitung](USER_HANDBOOK.md) zur Installation. OciDeck Oder erstellen Sie Ihre erste Präsentation oder Ihr erstes Dokument. Nutzen Sie diese Referenz, um eine Funktion nachzuschlagen. In der App durchsucht die Suchschaltfläche oben dieses Dokument.

<a id="contents"></a>

## Inhalt

- [Öffnen oder installieren OciDeck](#open-or-install-ocideck)
  - [Browser](#browser)
  - [Windows](#windows)
  - [macOS](#macos)
  - [Installation auf Linux](#installing-on-linux)
- [Präsentationen erstellen und öffnen](#creating-and-opening-decks)
- [Befehlspalette](#command-palette)
- [Die Menüleiste (macOS)](#the-menu-bar-macos)
- [Dateien speichern](#storage)
  - [OciServe Dateien und Freigabelinks](#ociserve-files-and-share-links)
- [S3-Bucket](#s3-bucket)
- [Git-Repository](#git-repository)
- [Bildrechte prüfen](#image-rights-check)
- [WebDAV](#webdav)
- [Gemeinsam an einer Präsentation arbeiten](#working-on-a-deck-together)
- [Folientypen](#slide-types)
- [Organisation der Folienliste](#organising-the-slide-list)
- [Bilder und Medien begleiten die Präsentation](#images-and-media-travel-with-the-presentation)
- [Bildbibliothek](#image-library)
- [Optionen pro Folie](#per-slide-options)
- [Importieren OpenKAT Berichte](#importing-openkat-reports-desktop)
- [Präsentationen importieren](#importing-presentations-powerpoint-keynote-impress)
- [Ampelprotokoll (TLP)](#traffic-light-protocol-tlp)
- [Datenschutzprüfung](#privacy-check)
- [Was tun mit einem Fund?](#what-to-do-with-a-finding)
- [Tiefe – eine Management-Version und eine technische Version](#depth-a-management-version-and-a-technical-one)
- [Quizfragen abgesehen von der Präsentation](#quiz-questions-apart-from-the-presentation)
- [Zwei Versionen aus einer Quelle](#two-versions-from-one-source)
- [Schwärzen vertraulicher Daten](#redaction-leaving-data-out)
- [Präsentieren](#presenting)
- [Export](#exporting)
- [Zugänglichkeit](#accessibility)
- [KI-Unterstützung (optional)](#ai-assistance-optional)
- [Informationssicherheitsmodul (Penetrationstestberichte)](#information-security-module-pentest-reports)
- [Managementsystemmodul (ISO-Fortschrittsberichterstattung)](#management-system-module-iso-progress-reporting)
- [E-Learning-Modul (Kursmaterial)](#elearning-module-course-material)
- [LibrePlan Anschluss (optional)](#libreplan-connector-optional)
- [Unterlagen](#documents)
- [Markdown Modus](#markdown-mode)
- [Transkription und Aufnahme](#transcription-and-recording)
- [Videokonferenzen (Jitsi)](#video-meetings-jitsi)
- [Was die Browserversion nicht kann](#what-the-browser-version-cannot-do)
- [Thematisierung und Sprache](#theming-and-language)
  - [Rijkshuisstijl](#rijkshuisstijl)

OciDeck erstellt [Marp](https://marp.app/)-Präsentationen in einem strukturierten Folieneditor. Sie wählen Folientypen, prüfen die Live-Vorschau und präsentieren auf einem oder zwei Bildschirmen. Der Export unterstützt Markdown, PDF, PPTX, OpenDocument (ODP), LaTeX/Beamer, eine einzelne Offline-HTML-Datei mit Bildern und das portable `.ocideck`-Paket. Siehe [Exportieren](#exporting).

Präsentationsdateien bleiben im Marp-Markdown-Format und lassen sich mit anderen Marp-Werkzeugen verwenden. Beim Speichern eines Projekts legt OciDeck neben der `.md`-Datei die Datei `.marprc.yml` ab. Sie registriert das erzeugte Design. Führen Sie diesen Befehl im Projektordner aus:

```sh
marp deck.md -o out.html
```

Starten Sie Marp außerhalb des Projektordners oder mit `--no-config-file`, nutzt es das Standarddesign. Dabei entfällt das zweispaltige Layout `section.split`. Siehe [Dateiformat §1.1](FILE_FORMAT.md#11-marp-cli-config-marprcyml). *(Am 27.08.2026 mit der Marp-CLI über `make check-marp` überprüft, #1804.)*

Eine Präsentation durchläuft in OciDeck diese Schritte.

```mermaid
flowchart LR
    New["Präsentation erstellen oder öffnen"] --> Edit["Folientypen wählen und Inhalte bearbeiten"]
    Edit --> Preview["Live-Vorschau"]
    Preview --> Edit
    Edit --> Present["Auf einem oder zwei Bildschirmen präsentieren"]
    Edit --> Export["Markdown, PDF, PPTX, ODP, Beamer, Offline-HTML oder Paket exportieren"]
    Export --> Reuse["In OciDeck oder einem anderen Marp-Werkzeug öffnen"]
```

<a id="open-or-install-ocideck"></a>

## OciDeck öffnen oder installieren

Die [Bedienungsanleitung](USER_HANDBOOK.md) beschreibt die Schritte für Browser, Windows, macOS und Linux. Im Browser können Sie sofort anfangen. Die Desktop-App unterstützt lokale Projektordner und ein separates Publikumsfenster unter macOS, Windows und Linux mit X11.

Suchen Sie in der Desktop-App unter **Einstellungen → Über OciDeck → Neue Versionen** nach Updates. OciDeck kann Pawprint auf Wunsch höchstens einmal täglich nach einer neuen Version fragen. Installieren Sie Updates auf demselben Weg wie die ursprüngliche App.

### Browser

[Öffnen Sie OciDeck im Browser](https://ocideck.librekat.nl/). Laden Sie Ihre Arbeit herunter, bevor Sie den Tab schließen. Wie Sie eine Präsentation zusätzlich im Browser ablegen, steht unter [Optionale Browserkopien](#optional-browser-copies).

### Windows

Wählen Sie das x64-Installationsprogramm auf der [Release-Seite](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Schließen Sie OciDeck vor einem Update. Wenn Sie das portable ZIP verwenden, entpacken Sie die neue Version im selben übergeordneten Ordner und ersetzen Sie die App-Dateien. Verschieben Sie eigene Arbeiten aus älteren App-Ordnern, bevor Sie diese Ordner löschen.

### macOS

Entpacken Sie das signierte ZIP von der [Release-Seite](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) und verschieben Sie `OciDeck.app` nach „Programme“. Das ZIP unterstützt Apple Silicon und Intel. Auf Apple Silicon können Sie OciDeck auch mit Homebrew installieren.

```sh
brew tap librekat/ocideck https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck.git
brew install --cask librekat/ocideck/ocideck
```

Aktualisieren Sie die Homebrew-Installation mit `brew upgrade --cask ocideck`.

<a id="installing-on-linux"></a>

### Installation unter Linux

Für x86-64-Linux gibt es auf der Release-Seite einen direkten Flatpak-Download. Installieren Sie Flatpak über Ihre Distribution und fügen Sie eine Quelle mit der GNOME-50-Laufzeit hinzu, etwa mit `flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`. Installieren Sie die Laufzeit mit `flatpak install flathub org.gnome.Platform//50` und das Paket mit `flatpak install ./ocideck-linux-x86_64-<version>.flatpak`. Starten Sie die App mit `flatpak run com.dewinter.ocideck`. Flathub stellt die Laufzeit bereit. Das App-Paket kommt von der Release-Seite. Die Flatpak-App kann auf Ihren persönlichen Ordner, das Netzwerk, den Bildschirm, Audio und den Secret Service zugreifen. Weitere Linux-Pakete finden Sie bei den [Release-Downloads](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases).

<a id="creating-and-opening-decks"></a>

## Präsentationen erstellen und öffnen

- **Neu / Öffnen**: Verwenden Sie den Begrüßungsbildschirm oder `Ctrl/Cmd + O`. Mehrere Präsentationen werden in **Tabs** geöffnet. Wenn Sie eine bereits geöffnete Präsentation öffnen, wird einfach zum aktuellen Tab gewechselt – dieselbe Datei wird nie gleichzeitig in zwei Tabs geladen, sodass Sie nicht versehentlich zwei nicht synchronisierte Kopien bearbeiten können. **„Öffnen“** akzeptiert sowohl ein flaches Marp-Format `.md` als auch ein portables `.ocideck` Paket (eine ZIP-Datei mit der Präsentation und ihren Assets): Wählen Sie eines der beiden Formate aus. OciDeck Das Paket wird automatisch entpackt – das Ziehen der Datei in das Fenster bewirkt dasselbe. **Mehrere Dateien gleichzeitig**: Halten Sie die Taste gedrückt `Ctrl/Cmd` (oder `Shift` klicken Sie kurz darauf), während Sie im Öffnen-Dialog auf die gewünschten Zeilen klicken, und drücken Sie dann *„Öffnen“ (n)*. Jede Datei wird in einem eigenen Tab geöffnet, wobei der letzte Tab aktiv wird. Ein einfacher Klick öffnet weiterhin die jeweilige Datei direkt, wie gewohnt. Hinter *„Durchsuchen…“* befindet sich die Systemdateiauswahl, die ebenfalls die Mehrfachauswahl unterstützt. *(Hinzugefügt am 02.09.2026, #1928: Das Ablegen mehrerer Dateien in das Fenster funktionierte bereits, aber im Öffnen-Dialog musste man jede Datei einzeln auswählen.)*
- **Der Begrüßungsbildschirm** beantwortet Ihre erste Frage, bevor Sie sich mit den anderen auseinandersetzen müssen. Unter dem Logo steht in einer Zeile, was … OciDeck macht (Präsentationen, die gewöhnlich bleiben) Markdown Unter *„Neu“* befinden sich die beiden Startoptionen nebeneinander und in derselben Akzentfarbe: **„Neue Präsentation“** und **„Neues Dokument“**. Jede Schaltfläche beschreibt ihre Funktion, sodass keine der beiden als weniger wichtig wahrgenommen wird. *(Korrigiert am 19.08.2026: Unter der Schaltfläche „Präsentation“ wurde die Anzahl der verfügbaren Vorlagen angezeigt. Eine Zählung ist an dieser Stelle, an der es nur eine einzige Aktion gibt, nicht hilfreich – die verfügbaren Vorlagen werden im Auswahlmenü mit einem Klick angezeigt.)* Eine Schaltfläche **„Benutzerhandbuch“** neben *„Einstellungen“* öffnet dieses Dokument im integrierten Reader. Zuvor befand sie sich drei Klicks tief unter *„Einstellungen“ → „Dokumentation“*, also genau dort, wo Anfänger normalerweise nicht suchen.
- **Beginnen Sie mit einer Vorlage**: Der Dialog „Neue Präsentation“ bietet einen durchsuchbaren Katalog mit Startpunkten. Die Standardeinstellung ist eine *leere Präsentation* – genau das: eine einzelne leere Folie. Der eingegebene Titel bleibt der Präsentationstitel (Vorspann, Registerkartenbezeichnung, Dateiname) und wird nicht auf einer Folie angezeigt. Es ist also nichts auf dem Bildschirm zu sehen, bis Sie ihn selbst eingeben. Die übrigen Vorlagen umfassen Schichtbesprechungen, Präsentationen zu Sicherheit und Datenschutz, Krisen- und Flugvorbereitungssitzungen, **Entscheidungs- und Budgetpräsentationen**, **rollenspezifische Übergabe- und Sicherheitsvorlagen**, **Branchenvorlagen** für den öffentlichen Sektor, Bildungseinrichtungen und Verbände sowie Vorlagen **zur Gesprächsvorbereitung**. Die Vorlagen für Entscheidungs- und Budgetfragen beinhalten Besprechungen, in denen es um Geld und die Durchführung/den Abbruch eines Projekts geht: Business Case/Investitionsvorschlag, Budgetpräsentation, Entscheidungssitzung mit Entscheidungsliste und Verantwortlichkeiten, Sprint-Review/Demo und Bedrohungsmodellierung (Umfang, Datenflüsse, Vertrauensgrenzen und Bedrohungen pro STRIDE-Kategorie). Das rollenspezifische Set folgt anerkannten Methoden aus sicherheitskritischen Arbeitsbereichen: Gespräche im medizinischen, pflegerischen und sozialen Bereich (SBAR, (A)MIST-Trauma, WHO-Check für chirurgische Sicherheit, Schichtübergabe im Pflegebereich, multidisziplinäre Teambesprechung, Familiengespräch über Pflege und Betreuung sowie anonymisierte Fallanalyse im sozialen Bereich), Einarbeitung und HR-Lebenszyklus (30-60-90-Einarbeitungsplan, Einführung am ersten Tag, Buddy-/Mentorenplan, Austritt und Anfrage bei der Betriebsrätin), Luftfahrt (IMSAFE-Fitness-Check, Crew-/Abflugbesprechung, Passagierbesprechung für Kleinflugzeuge, Flugnachbesprechung mit TEM-Rückblick und Bericht über Vorkommnisse im Zusammenhang mit einer gerechten Kultur), physische Sicherheit und Arbeitssicherheit (Toolbox-/LMRA-Check, Einweisung in die Veranstaltungs- und Massensicherheit, Evakuierungsübung und Arbeitserlaubnis), Rettungsdienste (METHANE-Bericht über größere Zwischenfälle, GRIP-Eskalation, Feuerwehrbesprechung für Einsätze und Übungen sowie Nachbesprechung) und die Einweisung in die Passage von Seebrücken. Die Branchenvorlagen umfassen einen Vorschlag für den Gemeinderat/die Gemeindeverwaltung und eine Bürgerbeteiligungsveranstaltung für den öffentlichen Sektor, einen Elterninformationsabend und eine Praktikumspräsentation für den Bildungsbereich sowie eine Mitgliederversammlung für Verbände. Die **Gesprächsvorbereitungsreihe** beginnt mit zwei allgemeinen Ausgangspunkten: der Vorbereitung eines jeden Gesprächs, das gelingen soll, und der Vorbereitung eines *entscheidenden* Gesprächs (hohe Einsätze, starke Emotionen, gemäß den Richtlinien für *entscheidende Gespräche).* Die Methode bietet neben den szenariospezifischen Vorlagen (Vorstellungsgespräch, Leistungsbeurteilung, Gehaltsverhandlung, Bitte um mehr Verantwortung, Ansprechen eines Problems am Arbeitsplatz, Konfliktlösung, Kritik geben und annehmen, Überbringen schlechter Nachrichten, Grenzen setzen, angespannte Beziehung, Kunden- und Verkaufsgespräche, Lieferantenverhandlungen, Präsentation oder Zustimmung in einem Meeting gewinnen) auch die Möglichkeit, emotionale und brisante Szenarien zu entwickeln. *Jedes* Szenario enthält vorbereitende Tabellen zum Ausfüllen und eine Checkliste für den Fortschritt. Alle Texte sind Platzhalter, die Sie durch Ihre eigenen Inhalte ersetzen.

  **Die Beispielfolien einer Vorlage liegen in Niederländisch und Englisch vor.** Der Inhalt einer Vorlage ist ein gebündeltes Paket. Markdown Dokumente werden pro Sprache erstellt und vom selben Parser gelesen, der auch Präsentationen öffnet: Bei einer niederländischen Benutzeroberfläche erhalten Sie das niederländische Dokument, bei jeder anderen Benutzeroberfläche das englische. Wenn Ihre Benutzeroberfläche weder Niederländisch noch Englisch ist, wird dies in der Sprachauswahl über der Liste angezeigt – und auch der Tooltip „ *Neue Präsentation“* auf dem Begrüßungsbildschirm gibt dies an: Die Beispielfolien sind auf Englisch, während Name und Beschreibung der Vorlage weiterhin Ihrer Sprache entsprechen. Dass der Folieninhalt auf zwei Sprachen beschränkt ist, ist beabsichtigt und kein Versehen: Der Vorlageninhalt wird mit der Erstellung der Präsentation zu *Ihrem* Inhalt und existiert daher entweder als Dokument pro Sprache oder gar nicht. Würde die Übersetzung über die Benutzeroberfläche erfolgen, hinge der Inhalt eines Dokuments von der Menüsprache ab, in der es erstellt wurde. *(Korrigiert am 23.07.2026: Bis einschließlich #622 existierten die Beispielfolien nur auf Niederländisch, und zwar als Code und nicht als Dokumente.)*
- **Beginnen Sie mit einer Präsentation, die Sie bereits haben**: eine PowerPoint, Keynote oder Impress Die Datei kann in eine bearbeitbare Datei konvertiert werden. OciDeck Präsentation – Informationen  darüber, was bei der Konvertierung erhalten bleibt und was nicht, finden Sie unter [„Präsentationen importieren“. Diese Funktion ist Teil des optionalen](#importing-presentations-powerpoint-keynote-impress) *Importeren-* Moduls und wird erst nach dessen Aktivierung angezeigt.
- **Öffnen per URL**: Wählen Sie **„Öffnen per URL…“** – auf dem Begrüßungsbildschirm, hinter *„Importieren…“* im `…` Menü oder über die Befehlspalette – und fügen Sie den Link zu einer `.md` Datei (wird als Präsentation oder Dokument geöffnet) oder einem `.ocideck` Paket ein. Der Browser kann die Datei nur lesen, wenn der Server dies zulässt (CORS); wenn er dies ablehnt, OciDeck Die Website bietet an, die Adresse an ihren eigenen Abruf-Helper weiterzugeben – jedoch nur nach Ihrer ausdrücklichen Zustimmung, da diese Website dann die vollständige Adresse sieht. Eine von einer Webadresse abgerufene Präsentation (z. B. durch URL-Import oder Freigabelink `?deck=…` in der Webversion) zeigt in der Statusleiste ein **„Extern“** -Sicherheitssymbol an; bewegen Sie den Mauszeiger über das Symbol, um den Quellhost anzuzeigen. Präsentationen, die Sie von Ihrer Festplatte öffnen, werden nicht mit diesem Symbol gekennzeichnet.
- **Link teilen ( `?deck=…`)**: In der Webversion können Sie einen Link erstellen, der sich öffnet OciDeck *und* gleichzeitig eine Präsentation: `https://<host>/?deck=<url>` Die Quell-URL muss **URL-codiert** werden, insbesondere wenn sie eine eigene Abfrage ( `?a=1&b=2`) oder ein `#` Fragment enthält – andernfalls wird der Freigabelink durch diese Zeichen gekürzt. Codieren Sie sie mit `encodeURIComponent()` JavaScript oder einem Online-Encoder:

  ```
  https://ocideck.librekat.nl/?deck=https%3A%2F%2Fexample.org%2Fnotes.md
  https://ocideck.librekat.nl/?deck=https%3A%2F%2Fexample.org%2Fsearch%3Fq%3Dcat%26n%3D5%23section
  ```

  Nach erfolgreichem Öffnen einer URL, OciDeck Die Funktion bietet die Möglichkeit, den **Link zum Teilen zu kopieren**. Dadurch wird der korrekt kodierte Link in die Zwischenablage kopiert. Sobald die Präsentation geöffnet ist, `?deck=` verschwindet der Link aus der Adressleiste – andernfalls würde ein Neuladen die Datei als zusätzlichen Tab erneut öffnen. *(Hinzugefügt am 08.11.2026, #2826.)*
- **Markdown Angeboten von einer Website**: Bei einer Bereitstellung, die dies ausdrücklich zulässt, kann Ihnen eine externe Website Folgendes anbieten: Markdown Text (z. B. aus einem Aufnahmeformular). OciDeck Es erscheint eine Zustimmungsabfrage, in der die Quelle genannt wird; erst nach *dem Öffnen* durchläuft der Text dieselbe Prüfung wie eingefügter Text – siehe oben. *(Hinzugefügt am 08.11.2026, #2827.)*
- **Paste Markdown** Wenn sich Ihr Text in einer anderen Anwendung befindet (z. B. einem Wiki, Chat oder KI-Assistenten), müssen Sie ihn nicht `.md` zuerst als Datei speichern. Wählen Sie **„Einfügen“. Markdown …** – auf dem Begrüßungsbildschirm, hinter *„Importieren…“* im `…` Menü oder über die Befehlspalette – fügen Sie den Text ein und klicken Sie auf **„Öffnen in“. OciDeck** Mit `marp: true` dem Eintrag im Frontmatter öffnet sich die Präsentation als solche, ohne den Eintrag als Dokument, in einem neuen Tab ohne Dateipfad. Der Text wird nicht übertragen: Es gelten dieselben Sicherheitsprüfungen und Größenbeschränkungen wie für eine geöffnete Datei, aber es wird keine Anfrage an die Anwendung gesendet – nicht einmal an einen Server. *(Hinzugefügt am 08.11.2026, #2825.)*
- **Speichern**: `Ctrl/Cmd + S` Beim Speichern wird ein übersichtlicher Projektordner neben Ihrem Projektverzeichnis `.md` ( `images/`, `data/`, `logos/`, `themes/`) erstellt und die Assets werden hineinkopiert. Siehe [`FILE_FORMAT.md`](FILE_FORMAT.md). Spätere Speichervorgänge berücksichtigen nur neu hinzugefügte Bilder im Arbeitsspeicher; Änderungen an Text führen nicht zu einem erneuten Einlesen und Hashen des vorhandenen Bildarchivs. Unveränderte generierte Theme-, Konfigurations- und Sidecar-Dateien bleiben unberührt.
- **Während ein Speichervorgang läuft,** verwandelt sich das Speichersymbol links in der Statusleiste in einen Ladekreis, der das Ziel anzeigt – *Speichern…*, *Hochladen nach WebDAV …*, *Hochladen auf S3…*, *Commit zu Git…* – und die Speichern-Schaltfläche in der Symbolleiste ist deaktiviert, bis der Vorgang abgeschlossen ist. Das Speichern auf einem Server entspricht einem Upload pro Mediendatei, und ein Git-Commit erfordert mehrere Roundtrips; auf einer langsamen Verbindung, die früher kaum von einer hängenden Anwendung zu unterscheiden war, sodass die Benutzer immer wieder klickten. Das Ziel wird benannt, weil es Aufschluss darüber gibt, ob das Problem an der Festplatte oder der Verbindung liegt.
- **Wiederherstellung nach Absturz**: Nicht gespeicherte Änderungen werden automatisch gesichert und nach einem unerwarteten Beenden wiederhergestellt. Die Sicherung enthält den Präsentationstext, Ihre Notizen und die Zeichenebene. So wird eine Präsentation, in der Sie nur gezeichnet haben, mit den Zeichnungen wiederhergestellt. **Im Browser gibt es keine Wiederherstellung nach Absturz** – es gibt keinen Ordner, in dem eine Sicherung gespeichert werden könnte – und die App weist Sie einmalig darauf hin, sobald Sie Ihre erste Bearbeitung vornehmen. Solange nicht gespeicherte Änderungen geöffnet sind, fragt der Browser vor dem Schließen des Tabs um eine Bestätigung. Der Wortlaut dieser Frage ist browserseitig festgelegt und kann von der App nicht beeinflusst werden. Auf dem Desktop fragt das Fenster selbst dasselbe.
- **Spuren auf diesem Gerät**: *Einstellungen → Beveiliging → Sporen op dit apparaat* zeigt was OciDeck Die Git-Verbindung speichert lokal die Liste der zuletzt geöffneten Präsentationen (mit vollständigem Pfad und TLP-Klassifizierung), die Wiederherstellungs-Snapshots und eine vollständige Zurücksetzung, die auch die Git-Arbeitskopien und die Passwörter im Schlüsselbund löscht. Ihre Präsentationen bleiben dabei unberührt. Beim Entfernen einer Git-Verbindung wird nun auch die zugehörige Arbeitskopie gelöscht – es sei denn, es warten noch Commits auf das Pushen. OciDeck nennt sie und fragt vorher.

<a id="optional-browser-copies"></a>

### Optionale Browserkopien

In der Webversion bietet **„Speichern“ die Optionen** **„Als Datei herunterladen“** oder **„Im Browser speichern“**. Bei Auswahl des Browserspeichers wird zunächst eine Warnung angezeigt; diese kann durch Abbrechen oder Schließen der Warnung gelöscht werden. Bestätigen Sie die Speicherung erst, nachdem Sie überlegt haben, wer auf dieses Browserprofil zugreifen kann und wie Sie eine Sicherungskopie erstellen. Das Speichern einer Datei auf der lokalen Festplatte ist sicherer: Sie haben die Kontrolle über den Zugriff und den Speicherort der Sicherungskopie.

Eine Browserkopie ist ein unverschlüsseltes, in sich abgeschlossenes `.ocideck` Paket mit den darin enthaltenen Mediendateien. Andere Nutzer desselben Profils und Skripte auf derselben Website können sie lesen. Das Löschen von Websitedaten, privates Surfen oder Speichermangel können sie entfernen. Die App beschränkt die Größe verschlüsselter Browserkopien auf **insgesamt 5 MiB**. Bei einem fehlgeschlagenen Speichervorgang bleiben ungespeicherte Änderungen entsprechend markiert; dies ist ein expliziter Speichervorgang, kein automatisches Speichern oder eine Wiederherstellung nach einem Absturz. Normale Dokumente nutzen diese Option zur Präsentationsspeicherung nicht.

Öffnen Sie **Einstellungen → Speicher → Im Browser gespeicherte Präsentationen,** um eine Kopie erneut zu öffnen oder zu löschen. Beim erneuten Öffnen werden die üblichen Sicherheitsprüfungen für den Paketimport durchgeführt. Beim Löschen ist eine Bestätigung erforderlich; durch das Zurücksetzen der App-Einstellungen bleiben diese Präsentationen erhalten. Laden Sie eine lokale Datei herunter oder exportieren Sie sie, bevor Sie eine Kopie löschen, die Sie noch benötigen.

*(Hinzugefügt am 08.11.2026: Präsentationen sind nicht mehr auf den Tab-Speicher und Downloads beschränkt.)*

<a id="command-palette"></a>

## Befehlspalette

Drücken Sie die Taste, `Ctrl/Cmd + K` um eine durchsuchbare Liste der häufigsten Aktionen anzuzeigen: Präsentieren, Exportieren, Speichern, **Rückgängig** und **Wiederherstellen**, **Suchen**, Diagramm hinzufügen, Suchen und Ersetzen, Bildbibliothek, Markdown-/Visueller Modus umschalten, Präsentationsvorschau, Neuer Tab, Öffnen, Paket-/URL-Import, **Präsentationseigenschaften**, Einstellungen, **diese Bedienungsanleitung**, **die Tastenkombinationsübersicht** und die Einstellung der einzelnen TLP-Stufen. Beginnen Sie mit der Eingabe, um zu filtern (Groß- und Kleinschreibung wird nicht beachtet). Verwenden Sie `↑`/ `↓` zum Verschieben, `Enter` Ausführen und `Esc` Schließen. Aktionen, die noch nicht verfügbar sind (z. B. Exportieren vor dem Speichern oder Rückgängigmachen ohne Aktion), bleiben sichtbar, sind aber ausgegraut. Die Palette befindet sich ebenfalls im `⋮` Menü.

Die Funktionen „Rückgängig“ und „Wiederherstellen“ fehlten auffällig: Sie existierten lediglich als zwei kleine Symbole in der Symbolleiste und sonst nirgends, während die Palette der Ort ist, an dem in dieser App eine Funktion zu finden ist.

<a id="the-menu-bar-macos"></a>

## Die Menüleiste (macOS)

An macOS Die App hat eine echte Menüleiste —**OciDeck Datei, Bearbeiten, Präsentation, Fenster, Hilfe** – mit denselben Aktionen wie die Symbolleiste und die Palette, plus Ausschneiden/Kopieren/Einfügen/Alles auswählen und den Standard-Fensterelementen. Es existiert, weil auf macOS In der Menüleiste erfahren Sie, was ein Programm kann, ohne vorher wissen zu müssen, wo Sie suchen müssen. Elemente, die eine geöffnete Präsentation benötigen, bleiben sichtbar und werden ausgegraut, anstatt auszublenden.

Windows Und Linux Sie übernehmen ihr Fenstermenü aus der Desktop-Umgebung, und die Browserversion hat keines, daher ist diese Leiste macOS Nur diese Liste. Die vollständige Liste der Menüs und ihrer Tasten befindet sich in [SHORTCUTS.md](SHORTCUTS.md).

<a id="storage"></a>

## Dateien speichern

Alle Informationen darüber, *wo Ihre Präsentationen gespeichert werden,* finden Sie unter *Einstellungen → Speicher*, als eine Liste: **Dateiverbindungen**.

Eine Verbindung ist der Ort, von dem Ihre Präsentationen kommen und an den sie gesendet werden. Ordner auf diesem Computer, WebDAV Server, S3-Buckets und Git-Repositories befinden sich alle in dieser einen Liste, vermischt – denn die eigentliche Frage lautet: „Wo befindet sich die Arbeit dieses Kunden?“, nicht: „Welches Protokoll wird verwendet?“. Geben Sie jedem einen Namen ( *Client A – …). Nextcloud*, *Privat* ) sodass man sie auf einen Blick unterscheiden kann.

**Die Online-Arten sind ein Modul** (#570). WebDAV S3 und Git befinden sich hinter der **Online-Erweiterungskarte** unter *Einstellungen → Erweiterungen.* Diese ist standardmäßig deaktiviert, sodass Nutzern, die Präsentationen erstellen möchten, nicht gleich drei Servertypen angezeigt werden, bevor die erste Folie erscheint. Da ein Teil dieser Pfade bisher hauptsächlich in Testumgebungen erprobt wurde, sollte die Auswahl bewusst und nicht zufällig erfolgen; die Karte weist darauf hin. Ist das Modul deaktiviert, bietet *„Verbindung hinzufügen“* nur lokale Ordner an; alle lokalen Daten – Dateien, Ordner, Pakete – funktionieren unverändert. Wenn bereits eine Online-Verbindung konfiguriert ist, startet das Modul **automatisch** (die Standardeinstellung „deaktiviert“ gilt für Neuinstallationen, nicht für bestehende Systeme). Das Deaktivieren des Moduls blendet weder bestehende Verbindungen noch das Git-Menü oder in der Warteschlange befindliche Offline-Aufgaben aus; es verhindert lediglich das Hinzufügen *neuer Online-Verbindungen.*

Das `…` Menü folgt demselben Prinzip: **eine Option**  *„Öffnen von…“* und **eine Option**  *„Speichern unter…“*, nicht zwei Optionen pro Protokoll. Beide beginnen mit der gleichen Frage – welche Verbindung? – und diese Frage wird komplett übersprungen, wenn nur eine Verbindung besteht. Daher wird bei einer Einzelserverkonfiguration nie eine Auswahlmöglichkeit angezeigt.

**Die Speicherung erfolgt zurück zum Ursprung der Präsentation.** Öffnen Sie eine Präsentation von einem WebDAV Der normale Speicherbutton `Ctrl/Cmd+S` speichert die Datei auf dem Server unter demselben Pfad und im selben Format. Dasselbe gilt für S3 und Git. Sie müssen sich nie merken, welcher der verschiedenen Speicherbefehle zum Speicherort der geöffneten Datei passt – ein Fehler würde dazu führen, dass die bearbeitete Version auf Ihrem Laptop verbleibt, während die alte Version auf dem Server gespeichert bleibt, ohne dass Sie es bemerken.

*Die Option „Speichern unter…“* bildet die Ausnahme: Sie speichert die Präsentation absichtlich an einem **anderen** Ort. Verwenden Sie sie, um eine Präsentation zwischen Verbindungen zu verschieben oder zu kopieren.

- **Fügen Sie** eine Verbindung über *„Verbindung hinzufügen“* hinzu und wählen Sie den Typ aus. Ein Ordner wird erstellt, sobald Sie ihn auswählen; ein WebDAV Server, S3-Bucket oder Git-Repository öffnen ihre Einstellungen sofort, sodass Sie diese ausfüllen können.
- **Die Reihenfolge ist wichtig.** Ziehen Sie Verbindungen mithilfe des Griffs links. Die oberste nutzbare Verbindung *jedes Typs* ist die Standardverbindung für diesen Typ: Sie ist die Bibliothek, von der aus das Öffnen und Speichern beginnt, und der Server, den die Anwendung verwendet, wenn sie nicht explizit danach fragt. Durch das Hochstufen einer Verbindung geben Sie also an: „An diesem Client arbeite ich gerade“ – ohne etwas zu löschen.
- **Jede Zeile zeigt ihren Status an**: Ordnername, Server-Host, Bucket-Name oder ein `owner/repo` Symbol, grün dargestellt, sobald die Verbindung nutzbar ist, und grau, solange sie noch unvollständig ist. Eine nur teilweise gefüllte Verbindung bleibt in der Liste; sie zählt lediglich nicht als nutzbare Quelle.
- **Der Exportordner** ist der Ort, an dem die exportierten Dateien landen. Wenn Sie ihn leer lassen, werden die Dateien neben der Präsentationsdatei gespeichert.

Wenn eine Aktion einen Server benötigt und Sie mehr als einen solchen Server haben, OciDeck fragt, welche. Bei genau einer Verbindung fragt es gar nicht, und eine Präsentation, die Sie über eine Verbindung geöffnet haben, wird ohne Nachfrage wieder in derselben Verbindung gespeichert – das gilt für Git genauso wie für … WebDAV Aktionen, die zu einer offenen Präsentation gehören (ihre Historie, ihre Versionen, Überprüfung, Zusammenführung, Verschlagwortung), fragen nie nach: Sie folgen dem Repository, aus dem die Präsentation stammt. Wenn Sie diese Verbindung gelöscht haben, OciDeck er sagt es, anstatt eine andere Zahl zu erraten.

Ein Upgrade von einer älteren Version erfordert keinen Aufwand: Ihre Bibliotheken, Ihre WebDAV Server und Ihr Git-Repository werden in dieser Reihenfolge verbunden, sodass die Standardverbindungen auch weiterhin Standard bleiben.

Die verschiedenen Netzwerktypen werden im Folgenden ausführlich beschrieben.

<a id="ociserve-files-and-share-links"></a>

### OciServe-Dateien und Freigabelinks

Wählen Sie auf der Startseite **OciServe-Dateien** oder verwenden Sie **Ablage → OciServe**. Melden Sie sich im Systembrowser an, wählen Sie Ihre Organisation und öffnen Sie eine Markdown-Datei oder ein `.ocideck`-Paket. Wenn Ihr Server Passkeys unterstützt, können Sie einen Passkey zur Anmeldung verwenden. OciDeck öffnet eine lokale Kopie. Das Speichern im Editor schreibt Änderungen nicht in Ihre Organisation zurück. Für die Anmeldung mit einem Organisationskonto in der Web-App muss die verwendete OciDeck-Website OciServe unterstützen.

Mit entsprechender Berechtigung können Sie bei einer veröffentlichten Datei oder einem veröffentlichten Ordner **Teilen** wählen. Der Link verweist auf die Version, die zu diesem Zeitpunkt auf dem Server liegt. Wählen Sie ein Ablaufdatum und vergeben Sie bei Bedarf ein Passwort. Einen erhaltenen Link öffnen Sie mit **Über URL öffnen…**. Geben Sie das Passwort ein, falls die App danach fragt. Erstellen Sie einen neuen Link, wenn die empfangende Person eine neuere Version benötigt.

## S3-Bucket

Sie können Präsentationen in einem S3-Bucket speichern: AWS S3 oder ein beliebiger S3-kompatibler Dienst – MinIO auf Ihrem eigenen Server, Ceph, Wasabi, Scaleway, Hetzner.

- **Richten Sie** die S3-Verbindung unter *Einstellungen → Speicher* ein: Geben Sie den **Endpunkt** ( `https://s3.eu-central-1.amazonaws.com` oder Ihren eigenen `https://minio.example.org`), den **Bucket**, die **Region** und eine **Zugriffsschlüssel-ID** mit dem zugehörigen **geheimen Zugriffsschlüssel** an. Der geheime Schlüssel wird verschlüsselt im Schlüsselbund Ihres Betriebssystems gespeichert, niemals in der Einstellungsdatei.
- **Die Adressierung** legt fest, wo der Bucket-Name in der URL steht. AWS benötigt ihn im Hostnamen; die meisten selbstgehosteten Endpunkte benötigen ihn im Pfad. Wenn ein definitiv existierender Bucket als „nicht gefunden“ zurückgegeben wird, muss fast immer diese Einstellung geändert werden.
- **Die Region** ist wichtig, auch wenn es nicht so scheint: Eine falsche Region wird mit demselben Fehler abgelehnt wie ein falscher Schlüssel. Dienste ohne eigene Region akzeptieren `us-east-1`.
- **Das Präfix** ist optional und funktioniert wie ein Ordner: Man füllt es aus `presentations`, und dort beginnt das Durchsuchen, und dort landen die Präsentationen.
- **Ein vertrauenswürdiger interner Endpunkt** ist erforderlich, wenn der Endpunkt in einem privaten Netzwerk oder Heimnetzwerk betrieben wird, was bei Ihrem eigenen MinIO üblicherweise der Fall ist. Ohne ihn verweigert der SSRF-Schutz die Verbindung.

**Öffnen und Speichern** erfolgen über *„Öffnen von…“* und *„Speichern unter…“* im Menü „Datei“ – dieselben beiden Optionen, die für alle Speichertypen verwendet werden. Eine Präsentation, die Sie aus einem Speicherort geöffnet haben, wird ohne Nachfrage wieder in diesem Speicherort gespeichert, genau wie andere Präsentationen. WebDAV und Git. Sie wählen zwischen einem `.ocideck` Paket und einer flachen Struktur `.md` mit ihren Asset-Ordnern, genau wie bei WebDAV Die

Ein Unterschied zu anderen Speichertypen ist wichtig zu wissen. S3 ist ein Objektspeicher, kein Dateisystem, und der Schutz vor gegenseitigem Überschreiben hängt davon ab, ob der Endpunkt *bedingte Schreibvorgänge* unterstützt. AWS bietet dies seit 2024; andere Implementierungen variieren. Wenn ein Endpunkt dies nicht unterstützt, OciDeck sagt es so, anstatt es stillschweigend zu überschreiben – die gleichzeitige Bearbeitung ist dort weniger gut geschützt als auf WebDAV Die

<a id="git-repository"></a>

## Git-Repository

Sie können Präsentationen aus einem Git-Repository öffnen – vorerst aus Ihrem eigenen Forgejo. Jede gespeicherte Version bleibt wiederherstellbar, was mit einem einfachen Ordner nicht möglich ist.

- **Richten Sie** die Git-Verbindung unter *Einstellungen → Speicher* ein: Server-URL ( `https://git.example.org`), Eigentümer (Benutzer oder Organisation), Repository-Name und ein **persönliches Zugriffstoken**. Beschränken Sie den Token auf das Repository, das von Ihrer Forge unterstützt wird. Im Panel werden die benötigten Berechtigungen für jede Forge einzeln angezeigt – Lese- und Schreibzugriff auf das Repository sowie `read_api` zusätzliche Berechtigungen für GitLab, falls Sie die serverseitige Suche nutzen möchten. Der Token wird verschlüsselt im Schlüsselbund Ihres Betriebssystems gespeichert, nicht in der unverschlüsselten Einstellungsdatei. Für ein öffentliches Repository wird kein Token benötigt.
- **Selbstgehostet auf einer privaten Adresse**: Aktivieren Sie **„Vertrauenswürdiger interner Server“**, dieselbe Sicherheitsvorkehrung wie für Nextcloud Die
- **Die Statusleiste jeder Verbindung** zeigt drei Zustände an, nicht zwei: *Nicht eingerichtet* (grau), *Eingerichtet, aber nie getestet* (gelb – das Ausfüllen der Felder bedeutet nicht, dass die Verbindung funktioniert) und *Erfolgreich* (mit Datum und Uhrzeit im Tooltip). Ein erfolgreicher Verbindungstest bleibt auch nach einem Neustart erhalten. Ein Serverwechsel löscht den Status, da das vorherige Ergebnis eine andere Ursache hatte; ein *fehlgeschlagener* Test hat keine Auswirkungen, da er lediglich beweist, dass die Verbindung aktuell nicht besteht.
- **Branch**: Lassen Sie das Feld leer, und der Verbindungstest verwendet den von Forge gemeldeten Standardwert – das ist der Normalfall und die einzige Möglichkeit, wie ein Repository `master` funktioniert, ohne dass Sie etwas angeben müssen. Tragen Sie einen Wert ein, weist der Test auf eine Diskrepanz hin, Ihre Auswahl bleibt aber unverändert.
- **Testen Sie die Verbindung** vor dem Speichern. Ein Anruf beantwortet vier Fragen gleichzeitig, und jede Antwort verhindert einen Fehler, der sonst nur beim ersten Speichern auftreten würde:
  - ob das Repository mit diesem Token überhaupt erreichbar ist;
  - **Wie der Standardzweig heißt**. Dafür gibt es kein Feld, daher würde er ansonsten unverändert bleiben `main`– ein Repository auf diesem Zweig `master` würde einfach nicht funktionieren. Der Test übernimmt die von Forge gemeldeten Werte und gibt diese entsprechend an.
  - ob das Repository noch leer ist (in Ordnung – beim ersten Speichern wird es gefüllt);
  - Ob das Token Schreibzugriff hat. Ein schreibgeschütztes Token wird als Warnung und nicht als Fehler angezeigt: Die Verbindung funktioniert, aber das Speichern würde später fehlschlagen.
- Die folgenden Git-Einträge erscheinen erst im `…` Menü **, nachdem ein Repository konfiguriert wurde**. Bis dahin sind sie ausgeblendet und nicht zwar angezeigt, aber nicht funktionsfähig, sodass das Menü niemals eine Aktion anbietet, die nicht erfolgreich sein kann.
- **Wartende Arbeit auf eine Verbindung** wird in der Statusleiste gelb angezeigt, inklusive der Anzahl der Verbindungen über alle Ihre Git-Verbindungen hinweg. Wenn Sie speichern, während Forge nicht erreichbar ist, bleibt die Präsentation auf diesem Computer gespeichert, bis wieder eine Verbindung besteht. Die Statusleiste zeigt an, dass die Arbeit noch vorhanden ist. Sie bleibt stumm, wenn keine Arbeit wartet, und ist nicht anklickbar. Verwenden Sie *„Warteschlange leeren“* im `…` Menü, um die Arbeit jetzt zu senden.
- **Ältere Git-Entwürfe wiederherstellen.** Der lokale Speicher von Git trennt Verbindungen nun nach vollständiger Server-URL (einschließlich Port und Pfad), Besitzer, Repository, Forge-Typ und Branch. OciDeck Ältere Arbeitskopien und Warteschlangen bleiben unberührt, da ihr alter Schlüssel nicht mehr belegt, welches Repository sie besitzt. Sie werden nicht automatisch synchronisiert. Auch das spätere Bearbeiten einer Verbindung oder eines Branches hinterlässt die Arbeit im vorherigen Speicherbereich. Die Statusleiste und die Git-Einstellungen warnen, wenn Daten keiner aktuellen Verbindung zugeordnet sind. Löschen Sie in diesem Fall keine Anwendungs- oder Browserdaten. Erstellen Sie vorher ein Backup. OciDeck Die Anwendungsdaten befinden sich auf dem Desktop oder im Speicher der Website im Browser. Eine ältere Desktop-Kopie befindet sich unter `/usr/local/bin` `git_clone/<old key>`, eine Offline-Arbeitskopie unter `/usr/local/bin`. `git_mirror/<old key>` Gespeicherte Arbeiten und Browserentwürfe finden Sie in den Anwendungseinstellungen unter `git_outbox::` den `git_draft::` Schlüsseln `/usr/local/bin` und `/usr/local/bin`. Für eine Kopie müssen Sie alle noch nicht übertragenen Commits einchecken `origin`. `.git/config` Eine Warteschlange oder ein Entwurf ohne Kopie hat keinen solchen Ursprung: Lassen Sie einen Administrator die Präsentationsdateien aus dem Backup wiederherstellen, deren Inhalt prüfen und dann explizit das richtige Repository mit ` *Speichern unter…`* auswählen. Synchronisieren Sie eine alte Warteschlange nicht direkt mit einer neuen Verbindung. Öffnen Sie eine Präsentation erneut, nachdem Sie die Git-Verbindung geändert haben; ` *Speichern unter…`* bleibt verfügbar, wenn Sie absichtlich ein anderes Ziel auswählen.
- **Öffnen Sie die** Präsentation über das `…` Menü ( *Öffnen von…*, dann das Repository auswählen): Die Präsentation wird abgerufen, wie jede andere Präsentation auch auf ihre Sicherheit geprüft und anschließend geöffnet. Ein Repository gilt als nicht vertrauenswürdige Eingabe – selbst wenn es aus Ihrer eigenen Forge stammt, ist es nicht automatisch vertrauenswürdig. Die lokale Git-Arbeitskopie lehnt symbolische Links in einer Präsentation und in Pfaden ab, in denen… OciDeck Schreibt oder löscht Dateien. Ersetzen Sie einen Link durch eine normale Datei innerhalb des Repositorys, bevor Sie fortfahren; Links zu anderen Speicherorten innerhalb desselben Repositorys werden ebenfalls abgelehnt.
- **Bilder in einer Git-Präsentation:** Bereits als Repository-Assets gespeicherte Bilder werden in die Präsentation übernommen. Neue Bilder, die Sie auswählen oder einfügen, werden ebenfalls in die Präsentation übernommen. OciDeck werden von der App bereitgestellt und können beim Speichern hinzugefügt werden. Ein in eine Git-Präsentation geschriebener lokaler Dateipfad wird nicht gelesen oder hochgeladen; wählen Sie dieses Bild aus in OciDeck Falls Sie es hinzufügen möchten.
- **Speichern Sie** mit der normalen Speichern-Schaltfläche oder *wählen Sie „Speichern unter…“*, um die Präsentation an einem anderen Ort zu veröffentlichen: Die Präsentation wird als ein einziger Commit gespeichert – das Markdown, die Bilder und Mediendateien, die exakt so im gemeinsamen Speicher landen, wie sie beim Öffnen gelesen werden, die verknüpften Diagrammdateien und Ihre Notizen. Eine aus Git geöffnete Präsentation erhält automatisch einen Namen und wird direkt aktualisiert; eine neue Präsentation wird veröffentlicht, indem Sie einen Namen vergeben (sie wird dann zu „\<name\>.gitignore“. `decks/<name>`). Falls jemand den Branch seit Ihrer Öffnung verschoben hat, wird das Speichern verweigert, damit Sie die Arbeit dieser Person nicht überschreiben – laden Sie die Präsentation neu und speichern Sie sie erneut.
- **Jede Ebene einer herkömmlichen Präsentation wird in Git übertragen.** Ein Commit enthält `deck.md` die Bilder **,** Video- und Audiodateien im gemeinsamen Pool, die verknüpften Diagrammdateien, Ihre Notizen, die Zeichnungen auf Ihren Folien ( `deck.ink.json` #541 ), die zurückgestellten Datenschutzbefunde ( `deck.dismissals.json` #651 ) und – bei einem Penetrationstestbericht – die MIAUW-Disposition ( `deck.miauw.json` #756 ). Eine Zurückstellung ist eine Entscheidung der Prüfer bezüglich des Berichts. Wenn ein zweiter Prüfer die Präsentation aus dem Repository öffnet, wird die Beurteilung eines Kollegen nicht erneut geprüft; die Beurteilungen zweier Prüfer werden zusammengeführt, wobei die letzte Änderung pro Befund Vorrang hat. Die Disposition folgt demselben Prinzip: Verzichtserklärungen und Bestätigungen werden gemäß Anforderung zusammengeführt, die zuletzt getroffene Entscheidung hat Vorrang, und der Widerruf einer solchen Erklärung ist selbst eine Entscheidung, die den Zusammenführungsprozess überdauert – eine Verzichtserklärung, die ein Prüfer gerade widerrufen hat, wird nicht einfach von der anderen Seite wiederhergestellt. Auch das Siegel und die Signatur werden übertragen ( `deck.seal.json` #541 ): Ein versiegelter Bericht, der aus einem Repository zurückkommt, bleibt versiegelt. Git speichert das Siegel. Was das Siegel *bedeutet* – der Bericht ist abgeschlossen und schreibgeschützt – schützt die App selbst. Ein wichtiger Hinweis: Der Hash des Siegels überschreibt die Originaldatei `.md`. Daher wird bei einer aus Git geöffneten Präsentation das Siegel als „hier nicht verifizierbar“ angezeigt, anstatt fälschlicherweise als intakt. Überprüfen Sie die Datei anhand der Originaldatei, genau wie bei einem `.ocideck` Paket. *(Korrigiert am 23.07.2026: Früher wurde eine versiegelte Präsentation in einem Arbeitszweig komplett abgelehnt – dadurch war der Zugriff auf ein Repository unmöglich. Diese Ablehnung wurde entfernt.)*  *(Früher gab es hier einen blockierenden Dialog mit der Meldung „Nicht alles wird übertragen“, der zählte, was zurückblieb. Dieser Dialog wurde mit jeder Ebene, die übertragen wurde – Medien, Diagrammdaten, Notizen – verkleinert. Mit den Zeichnungen an Bord gab es keine Grenze mehr für eine normale Präsentation, daher wurde er entfernt: Eine Warnung, die mehr Fehler auflistet, als tatsächlich passieren, wird oft einfach ignoriert.)*
- **Ihre Notizen werden übertragen und die Notizen Ihrer Mitautoren zusammengeführt.** Die Notizen befinden sich im Repository neben der Präsentation `deck.user-notes.json`, sodass zwei Personen, die Notizen auf verschiedenen Folien erstellen, ihre jeweiligen Notizen behalten, wenn ihre Arbeit zusammengeführt wird. Wenn zwei Personen *dieselbe* Notiz überschreiben, handelt es sich um eine echte Meinungsverschiedenheit, die von Git erkannt wird. Wenn Sie Ihre letzte Notiz löschen, wird die Datei entfernt. Eine gelöschte Notiz ist also nicht wieder sichtbar, wenn Sie die Präsentation das nächste Mal öffnen.
- **Ihre Zeichnungen werden übertragen und durch Zusammenführen miteinander verschmolzen.** Die Anmerkungsebene befindet sich neben der Präsentation `deck.ink.json`. Zwei Personen, die an derselben Präsentation gezeichnet haben, waren sich einig – sie haben beide gezeichnet –, daher bleiben beim Zusammenführen ihrer Arbeiten die Striche beider Seiten erhalten. Eine Ausnahme bildet das Radieren: Ein radierter Strich bleibt als gelöscht gespeichert und ist somit auch nach dem Zusammenführen mit einer anderen Person, die ihn noch hatte, verschwunden. Ein wiederhergestelltes Löschergebnis ist ärgerlicher als ein erfolgloses, da man das Verschwinden des Strichs ja gesehen hat.
- **Wenn die Verbindung beim Speichern abbricht**, wird der Text der Präsentation lokal gespeichert und in eine Warteschlange gestellt, anstatt dass der Vorgang abgebrochen wird. Sie sehen dann die Meldung „Gespeichert, wird synchronisiert, sobald Sie wieder online sind“. Die Warteschlange bleibt auch nach dem Schließen der App erhalten; sie wird beim nächsten erfolgreichen Speichern und über die Option „ *Jetzt synchronisieren“* im `…` Menü geleert. Ein Bild, das Sie offline hinzufügen, wird zwischengespeichert und beim Synchronisieren der Warteschlange gespeichert. So wird nach einer erneuten Verbindung die gesamte Präsentation wiederhergestellt – es sei denn, Sie schließen die App vorher (ein nicht gespeichertes Bild im Speicher übersteht einen Neustart nicht, dieselbe Einschränkung, die auch für einfach gespeicherte Präsentationen gilt). Ihr Text ist immer sicher.
- **Welche Forge**: Wählen Sie den **Forge-Typ** für die Git-Verbindung unter *Einstellungen → Speicher* – Forgejo/Gitea, GitHub oder GitLab – neben Server-URL, Besitzer und Repository. Alle nachfolgenden Funktionen sind unabhängig von Ihrer Wahl identisch; lediglich das Token unterscheidet sich (in allen drei Fällen ein persönliches Zugriffstoken, das jedoch jeweils etwas anders bezeichnet wird). Bei GitLab werden Dateigrößen im Präsentationsbrowser nicht angezeigt: Sie sind in der Liste nicht enthalten.
- **Layout**: Ein Repository enthält viele Präsentationen unter `decks/<name>/deck.md`, wobei die Bilder in einem `assets/` Pool geteilt werden, sodass dasselbe Bild nur einmal gespeichert wird.
- **Die Bearbeitung erfolgt in einem Konzept-Branch – „ *Zur Überprüfung hochladen…“*.** Wenn Sie eine aus Git geöffnete Präsentation bearbeiten, werden Ihre Änderungen nicht direkt im Haupt-Branch gespeichert. Die erste Speicherung eines Bearbeitungsdurchgangs erstellt einen datierten *Konzept-* Branch ( `decks/<name>/<date>`), in dem alle weiteren Speicherungen erfolgen. Sie müssen den Branch weder benennen noch auswählen. Dies funktioniert sowohl über REST als auch über natives Git und ist offline-sicher – ein Bearbeitungsdurchgang kann in einem Konzept-Branch beginnen, und der Branch wird bei der Wiederherstellung der Verbindung automatisch erstellt. Sobald der Branch fertig ist, öffnet *„Zur Überprüfung hochladen…“* im `…` Menü einen Pull Request von Ihrem Konzept-Branch zum Haupt-Branch, damit dieser vor der Veröffentlichung geprüft werden kann. Sie erhalten den Link zurück. Falls Ihre Organisation ein Release-Limit für TLP festgelegt hat, wird das Release anhand der **strengsten** Klassifizierung in der gesamten Präsentation (auch einzelne `TLP:RED` Folien zählen) geprüft. Präsentationen, die dieses Limit überschreiten, werden abgelehnt, bevor Änderungen übertragen werden.
- **Führe das Konzept zusammen und speichere die Version – ` *Concept mergen…`* und *`Versie vastleggen…`*.** Sobald die Überprüfung abgeschlossen ist, führt *`Concept mergen…`* den Pull Request in den Hauptzweig zusammen (der Konzeptzweig kann dabei bereinigt werden) und platziert deinen Tab wieder im Hauptzweig, sodass deine nächste Bearbeitung einen neuen Durchgang startet. *`Versie vastleggen…`* speichert dann die von dir präsentierte Version als Release-Tag ( `decks/<name>/vX`) im Hauptzweig – dieselben Versionen, *die `Versies…`* auflistet und schreibgeschützt öffnet. Das Speichern einer Version durchläuft dieselbe Klassifizierungsprüfung wie die Veröffentlichung zur Überprüfung, sodass eine Version niemals über ihre maximale Größe hinaus getaggt werden kann.
- **Wenn jemand anderes gleichzeitig Änderungen vorgenommen hat, werden diese zusammengeführt.** Beim Speichern muss man nicht mehr neu laden. OciDeck Das Tool vergleicht Ihre Ausgangsversion, Ihre Bearbeitung und die der anderen Person und führt beide zusammen. Änderungen an verschiedenen Folien, identische Änderungen und Neuanordnungen werden automatisch verarbeitet, und Ihre Speicherung wird einfach durchgeführt. Nur Folien, die Sie beide unterschiedlich bearbeitet haben – oder bei denen einer von Ihnen die Bearbeitung des anderen gelöscht hat – werden Ihnen pro Folie zur Auswahl angeboten. Ihre eigene Version bleibt erhalten, bis Sie sich entscheiden. Die Arbeit beider Seiten wird nicht verworfen. Bei unterschiedlichen Kategorisierungen der Präsentation gilt die strengere. Dies funktioniert sowohl im Browser als auch auf Desktop-Geräten mit nativer Unterstützung `git`. Auf Desktop-Geräten wird ein echter Merge-Commit erstellt, sodass `git log` die beiden Bearbeitungsstände zusammengeführt werden.
- **Natives Git (Desktop):** Wenn Sie `git` Git (Version 2.37 oder neuer) installiert haben, wird die Git-Verbindung unter *Einstellungen → Speicher* angezeigt. OciDeck Es wird eine echte Kopie des Repositorys gespeichert. **Jeder Speichervorgang ist somit ein lokaler Commit** – dauerhaft und offline: Sie können offline arbeiten, beliebig oft speichern, und jeder Commit wartet darauf, beim nächsten Verbindungsaufbau übertragen zu werden ( *jetzt synchronisieren* oder automatisch beim nächsten erfolgreichen Speichern). Falls jemand den Branch verschoben hat, während Sie offline waren, bleibt Ihr Commit sicher auf Ihrem Rechner erhalten, und die Synchronisierung wird fortgesetzt, anstatt die Änderungen des anderen zu überschreiben. Im Web oder auf einem Desktop ohne Repository `git` wird der oben genannte REST-Pfad verwendet, und es ändert sich nichts. macOS Die Prüfung sucht zuerst nach den Xcode-Befehlszeilentools, sodass Sie nie zur Installation aufgefordert werden. Sobald eine Präsentation auf diese Weise aus Git geöffnet ist, zeigt *„Git-Verlauf…“* im `…` Menü die Commit-Zeitleiste an, wobei jedes Commit mit einem Symbol gekennzeichnet ist, das anzeigt, ob es bereits im Forge-Repository ist oder noch auf den Push wartet.
- **Eine frühere Version öffnen — *Verse…*Die** Wenn eine Präsentation als Version veröffentlicht wurde, *Verse…* im `…` Im Menü sind die Versionen aufgelistet, die neueste zuerst. Wählen Sie eine aus, um sie zu öffnen. **Nur lesbar**Eine Momentaufnahme der Präsentation zum Zeitpunkt der Veröffentlichung – nicht überschreibbar, sodass die Überprüfung einer älteren Version Ihre aktuelle Arbeit niemals überschreibt. Dies funktioniert auch im Browser.
- **Vergleichen Sie zwei Versionen – *Vergelijken…*.** In derselben Liste können Sie *mit Vergelijken…* zwei Versionen auswählen und die Unterschiede zwischen ihnen anzeigen lassen: hinzugefügte, entfernte, geänderte oder verschobene Folien. Da eine Präsentation keine Folien-IDs besitzt, werden Folien anhand ihres Inhalts abgeglichen – eine identische Folie wird auch dann erkannt, wenn sie verschoben wurde, und eine umformulierte Folie wird als ein *geänderter* Eintrag anstatt als Hinzufügung und Löschung angezeigt. Bei einer geänderten Folie zeigt *Vergelijken* die beiden Versionen nebeneinander mit den jeweils unterschiedlichen Feldern an.
- **Alle Präsentationen durchsuchen – *Zoeken in alle presentations…*.** Die Funktion „Suchen & Ersetzen“ funktioniert innerhalb der aktuell geöffneten Präsentation; sie durchsucht alle Präsentationen im Repository. Jeder Treffer nennt die Präsentation, die Folie, auf der er gefunden wurde, und die Zeile, in der er gefunden wurde. So können Sie eine kurze Erwähnung von der gewünschten Folie unterscheiden. Wählen Sie einen Treffer aus, um die entsprechende Präsentation zu öffnen. Zwei Dinge werden Ihnen angezeigt, anstatt sie auszublenden: Wenn eine Präsentation nicht gelesen werden konnte, wird sie als übersprungen gekennzeichnet (die angezeigten Treffer sind weiterhin gültig). Und wenn es mehr Treffer gibt, als in die Liste passen, wird dies angezeigt, anstatt die Liste stillschweigend zu kürzen. Auf dem Desktop, wenn das Repository lokal geklont ist, werden `git grep` nur die Präsentationen gelesen, die den Suchbegriff tatsächlich enthalten – viel schneller als das Lesen aller. Ohne lokales Klonen (im Browser) fragt GitLab die Code-Suche von GitLab ab, welche Präsentationen übereinstimmen, und liest nur diese. Dieser Pfad ist indexbasiert, daher ist eine Präsentation, die vor kurzem geändert wurde, möglicherweise noch nicht enthalten – in diesem Fall wird ein Hinweis angezeigt. Wenn keine der beiden Optionen verfügbar ist, wird fälschlicherweise jede Präsentation durchsucht. Deshalb wird die Suche erst beim Klicken auf *„Zoeken“* ausgeführt – nicht während der Eingabe. (Gitea/Forgejo verfügt über keine Code-Such-API, und die von GitHub findet nur ganze Wörter. Daher würde eine Präsentation, nach der Sie anhand eines Wortfragments suchen, unbemerkt übersehen werden – beide sind daher auf `git grep` die vollständige Suche angewiesen.)
- **Welche Präsentationen verwenden ein Bild? – *Bilder im Repository…*.** Bilder werden einmalig gespeichert und von allen Präsentationen, die sie verwenden, gemeinsam genutzt. Bevor Sie ein Bild bearbeiten, ist es daher hilfreich zu wissen, wer sonst noch davon abhängt. Diese Übersicht listet alle Bilder im Repository mit den Präsentationen auf, die darauf verweisen. Es gibt drei mögliche Antworten, und der Unterschied ist wichtig: Eine Präsentation verwendet das Bild; keine Präsentation verwendet es mehr, aber eine *veröffentlichte Version* verwendet es noch (das Entfernen würde eine bereits präsentierte Version beschädigen); oder es wird überhaupt nicht darauf verwiesen. Diese letzte Gruppe wird unten als Vorschlag aufgeführt – sie ist für diesen Branch sichtbar, und ein anderer Branch verwendet sie möglicherweise noch. Wenn eine Präsentation oder eine veröffentlichte Version nicht gelesen werden konnte, wird die Vorschlagsliste vollständig ausgeblendet, und die Übersicht zeigt an, welche nicht lesbar war, da dies der einzige Benutzer eines Bildes sein könnte und ein Löschen nicht rückgängig gemacht werden kann. Das Entfernen eines Bildes muss manuell erfolgen; dieser Bildschirm zeigt Ihnen lediglich an, was Sie entfernen würden.
- **Ein Repository bildet eine Vertrauensgrenze.** Jeder, der darauf zugreifen kann, liest auch *alle* darin enthaltenen Präsentationen. Verwenden Sie daher ein Repository pro Kunde, Projekt oder Klassifizierungsstufe – die Berechtigungen der Plattform trennen sie, nicht die einzelnen Elemente. OciDeck Die

Im Gegensatz zu WebDAV Dies funktioniert auch in der Browserversion.

<a id="image-rights-check"></a>

## Bildrechte prüfen

Die optionale Erweiterung **„Afbeeldingsrechten“** hilft Repository-Administratoren, Bilder zu finden, deren Rechte möglicherweise geprüft werden müssen. Sie kann unter *Einstellungen → Erweiterungen → Afbeeldingsrechten* aktiviert werden. Standardmäßig ist sie deaktiviert.

Dies ist ein Warnsystem, keine Urheberrechtsprüfung. Die Prüfung läuft lokal, lädt keine Bilddaten hoch und führt keine umgekehrte Bildersuche durch. Sie erkennt fehlende oder abgelaufene Lizenznachweise, eingebettete Metadaten zu Urheber/Urheberrecht/Lizenz sowie gängige Kennzeichnungen von Bilddatenbanken in Dateinamen. Sie kann weder die Urheberschaft noch den territorialen Geltungsbereich einer Lizenz, Zitatrechte, Einwilligungen oder die zulässige Nutzung feststellen. Ein positives Ergebnis bedeutet daher lediglich, dass die lokalen Regeln keinen Anlass für eine Warnung sahen.

Es gibt zwei Möglichkeiten, eine Bewertung zu erstellen:

- **Zusätzlich gilt:** Solange die Erweiterung aktiviert ist, wird ein Image, das während eines Git-Speichervorgangs neu zum Shared Pool hinzugefügt wurde, im selben Commit ausgewertet.
- **Quer durch das Repository.** Wählen Sie *Afbeeldingsrechten controleren…* im `…` Menü, wählen Sie ein konfiguriertes Git-Repository aus und OciDeck Überprüft jedes unterstützte Image `assets/` im Standardzweig. Fehlende oder veraltete Bewertungen werden als *„Scan afbeeldingsrechten“* gespeichert; die aktuellen Ergebnisse werden wiederverwendet.

Der Überprüfungsdialog ist eine Warteschlange, kein modales Fenster. Für jedes Signal kann ein Administrator „ **Gültige Berechtigungen nachgewiesen“**, **„Falsch positiv“** oder **„Nicht verwenden“** protokollieren und gegebenenfalls eine Notiz hinzufügen. Die ersten beiden Entscheidungen entfernen die Warnung; „ Absichtlich *nicht verwenden“* lässt sie sichtbar. OciDeck Die Entscheidung wird der Bewertung hinzugefügt und als *„Beoordeel afbeeldingsrechten“ (Bewertungsbescheinigungsrecht)* gespeichert, sodass ein anderer Administrator dasselbe Ergebnis sieht und die Prüfhistorie verfügbar bleibt. Sollte eine spätere Überprüfung ein wesentlich anderes Signal ergeben, wird dieses neue Signal durch die vorherige Annahme nicht unterdrückt.

Durch Deaktivieren der Erweiterung wird die Menüfunktion ausgeblendet und die Bewertung neu hinzugefügter Bilder gestoppt. Bestehende Bewertungen und Administratorentscheidungen bleiben im Repository erhalten; das Deaktivieren einer Benutzeroberflächenerweiterung löscht niemals Prüfdaten. Die Datensätze werden `.ocideck/asset-assessments/<sha256>.json` separat von einer Präsentation gespeichert, da ein Bildpool von mehreren Präsentationen verwendet werden kann.

Führen Sie für Wartungsarbeiten oder CI den Befehl aus `dart run tool/scan_asset_rights.dart [repository]`. Fügen Sie `--json` (oder `--format=json`) für maschinenlesbare Ausgabe hinzu. Offene Fehler führen nicht zum Fehlschlagen des Befehls; sie erfordern eine menschliche Beurteilung. Der Exit-Status 2 bedeutet, dass eine oder mehrere Bilddateien nicht gelesen werden konnten, daher wurde der Durchgang nicht abgeschlossen.

<a id="webdav"></a>

## WebDAV

Sie können einen Ordner auf einem WebDAV Server als Quelle für Präsentationen und Assets. Nextcloud ist die gebräuchlichste, aber jede WebDAV Der Server funktioniert.

- **Wählen Sie den Servertyp** auf der WebDAV Die Verbindung finden Sie unter *Einstellungen → Speicher*. Dies ist der einzige Unterschied zwischen den Servern – das zugrundeliegende Protokoll ist einfach. WebDAV So oder so:
  - **Nextcloud oder ownCloud** – geben Sie einfach die Server-URL ein ( `https://cloud.example.com`). Der DAV-Pfad ( `/remote.php/dav/files/<username>`) wird automatisch abgeleitet.
  - **Andere WebDAV Server** – es gibt keinen Pfad zu erraten, daher *ist* der Pfad, den Sie in die Server-URL eingeben, der WebDAV Wurzel ( `https://dav.example.com/dav/files`).
- **URL einfügen Nextcloud zeigt dir,** dass es in Ordnung ist. Nextcloud zeigt die vollständige DAV-URL ( `https://cloud.example.com/remote.php/dav/files/jan/Presentaties`) in einem eigenen Einstellungsbildschirm an, und diese wird von den meisten Benutzern hier eingefügt. *Nextcloud* Der Servertyp würde andernfalls stillschweigend verworfen – einschließlich eines Unterordners, den Sie eigentlich behalten wollten. OciDeck Das Programm erkennt die Struktur und bietet an, sie aufzuteilen: Server, Benutzername und Unterordner jeweils in ein eigenes Feld. Es handelt sich um eine Schaltfläche, nicht um eine automatische Umschreibung, und bereits manuell ausgefüllte Felder bleiben unverändert.
- **Ergänzen Sie die restlichen Felder**: Ihren Benutzernamen, Ihr Passwort und optional einen Unterordner. Nextcloud Verwenden Sie ein **App-Passwort** (erstellen Sie eines unter *Einstellungen → Sicherheit* ) anstelle Ihres Anmeldepassworts. **Testen Sie die Verbindung** vor dem Speichern. Das Passwort wird verschlüsselt im Schlüsselbund Ihres Betriebssystems gespeichert, nicht in der unverschlüsselten Einstellungsdatei.
- **Selbstgehosteter / Heimserver**: Wenn der Server auf einer privaten Adresse oder einer LAN-Adresse läuft, aktivieren Sie **"Vertrauenswürdiger interner Server"** – andernfalls wird die Verbindung verweigert (die gleiche Sicherheitsmaßnahme, die verhindert, dass eine Präsentation interne Hosts erreicht).
- **Ein selbstunterschriebenes Zertifikat** ist auf einem selbstgehosteten Server üblich. Wenn der Verbindungstest aufgrund des Zertifikats fehlschlägt, verwenden Sie **Zertifikat ansehen**OciDeck zeigt Ihnen den Aussteller, die Gültigkeitsdauer und den zugehörigen SHA-256-Fingerabdruck an. Vergleichen Sie diesen Fingerabdruck mit dem Ihres Servers. Stimmen sie überein, kommunizieren Sie mit dem richtigen Rechner. Wählen Sie dann die entsprechende Option aus. **Vertrauen**Die

  Nur diesem einen Zertifikat wird vertraut, nicht „irgendein selbstsigniertes“: Auch das Zertifikat eines Abhörers ist selbstsigniert. Wenn der Server sein Zertifikat später ersetzt, OciDeck fragt erneut, denn aus Sicht der App sehen eine Erneuerung und ein Angreifer identisch aus.

  Gleiches gilt für einen selbstgehosteten S3-Endpunkt und eine selbstgehostete Forge: Jede Verbindung hat ihr eigenes, fest zugeordnetes Zertifikat.
- **Öffnen Sie die Datei** über den Begrüßungsbildschirm oder das `…` Menü ( *Öffnen von…*, dann Server auswählen): Durchsuchen Sie den Ordner und wählen Sie ein `.ocideck` Paket oder eine Marp-Datei aus `.md`. Die Datei wird heruntergeladen, wie jede andere Präsentation einer Sicherheitsprüfung unterzogen und in einem neuen Tab geöffnet.
- **Mit der normalen Speichern-Schaltfläche wieder speichern** – eine Präsentation von WebDAV geht zurück zu WebDAV Verwenden Sie *„Speichern unter…“* ( `…` Menü), um die Datei an einem anderen Ort zu speichern. Wählen Sie einen Zielpfad und ein Format: ein einzelnes **`.ocideck` Paket** (eine Datei, inklusive Assets) oder eine **flache Datei `.md` plus die zugehörigen Asset-Ordner** ( `images/`, `themes/`, …), die in denselben Ordner gespiegelt werden. Eine Präsentation, die von geöffnet wurde WebDAV Es erinnert sich daran, woher es stammt, daher deutet das Speichern auf den ursprünglichen Standort hin.
- **Wenn jemand anderes die Datei zuerst geöffnet hat**: Das Speichern unter der geöffneten Datei funktioniert nur, wenn sich diese Datei auf dem Server seither nicht geändert hat. Andernfalls haben Sie die Wahl: „ *Speichern unter“* (beide Versionen beibehalten) oder „ *Überschreiben* “ (die ursprüngliche Version verwerfen). Es werden keine Dateien im Hintergrund überschrieben. Server, die keine Versionsangabe senden `ETag`, können nicht überprüft werden; hier gilt das bisherige Verhalten eines einfachen Schreibvorgangs.

<a id="working-on-a-deck-together"></a>

## Gemeinsam an einer Präsentation arbeiten

Zwei oder mehr Personen können dieselbe Präsentation gleichzeitig bearbeiten, solange sie sich auf einem gemeinsamen Speicherort befindet. **WebDAV** Quelle (Nextcloud oder jede andere WebDAV Server). Die Befehlspalette ( `Ctrl/Cmd + K`) bietet dann **„Samenwerking starten“** (eine Sitzung starten, der andere beitreten können) und **„Teilnehmen an** einer bereits laufenden Sitzung für diese Präsentation“. Wenn Sie „ *Teilnehmen* “ auswählen, obwohl noch niemand eine Sitzung gestartet hat, wird Ihnen dies lediglich angezeigt. Während eine Sitzung läuft, bietet die Palette stattdessen nur **„Samenwerking verlaten“** zum Verlassen an. Diese Einträge werden nur für Präsentationen angezeigt, die von einem Server aus geöffnet wurden. WebDAV Eine Präsentation auf der eigenen Festplatte, in einem S3-Bucket oder einem Git-Repository bietet keinen gemeinsamen Ort für die Zusammenarbeit.

Die Bearbeitungen durchlaufen einen kleinen Arbeitsbereich neben der Präsentation auf demselben Bildschirm. WebDAV Der Server greift nicht `.md` direkt auf die Datei zu, sodass die gespeicherte Datei während einer Sitzung unverändert bleibt. Da der Arbeitsbereich per Polling aktualisiert wird, werden Änderungen von Mitautoren erst nach kurzer Verzögerung und nicht sofort nach Eingabe angezeigt. *(Hinzugefügt am 31.07.2026: asynchron) WebDAV Die heute existierende Form der gemeinsamen Autorenschaft basiert auf dieser Form.)*

**Nur die Person, die die Sitzung gestartet hat, speichert die freigegebene Datei.** Die Änderungen aller anderen sind zwar in der Sitzung live, werden aber erst dann in die freigegebene Präsentation übernommen, wenn der Ersteller – also der *Eigentümer* – speichert. Wenn Sie der Sitzung beigetreten sind und auf „Speichern“ klicken, OciDeck teilt Ihnen dies mit und behält Ihre Arbeit in der Sitzung bei, bis der Besitzer sie speichert.

**Wenn der Sitzungsinhaber aussteigt** – die App schließt oder die Verbindung verliert – übernimmt einer der verbleibenden Teilnehmer die Sitzung, sodass die Gruppe die Bearbeitung fortsetzen kann. Eine kurze Nachricht informiert diese Person darüber, dass sie nun die Sitzung leitet und ihre Änderungen erst gespeichert werden, wenn der Sitzungsinhaber zurückkehrt; in der Zwischenzeit wird nichts in die gemeinsame Datei geschrieben. **Sobald der Sitzungsinhaber zurückkehrt**, übernimmt er die Sitzung wieder (eine Nachricht kündigt dies an) und kann die Änderungen wieder speichern. Ein zurückkehrender Sitzungsinhaber muss die Sitzung nicht neu starten und verliert auch nicht die während seiner Abwesenheit geleistete Arbeit.

Diese Platzhalterfunktion ist nach bestem Wissen und Gewissen eingerichtet, jedoch keine Garantie. Sollten zwei Personen gleichzeitig die Sitzung übernehmen, kann es vorkommen, dass die Ansicht einer Person sich unbemerkt von der der anderen unterscheidet, bis sie die Präsentation erneut öffnet. Falls die Übergabe also unübersichtlich war, laden Sie die Seite neu, um sicherzustellen, dass Sie den gemeinsamen Status sehen. Sie sind aber nie aufgeschmissen: Ein Mitautor, der seine eigene Kopie behalten möchte, kann **die Sitzung verlassen** – die Speicherung steht ihm sofort wieder zur Verfügung – oder **ein Paket exportieren** ( `.ocideck`), das die vollständige, bearbeitbare Präsentation inklusive aller Bilder enthält, unabhängig davon, wem die Sitzung gehört.

*(Entfernt am 03.11.2026: Zwei Absätze beschrieben die Teilnehmerverifizierung per Fingerabdruck und Identitätswiederherstellungsschlüssel unter *Einstellungen → Echtzeit-Zusammenarbeit* und erwähnten das Entfernen eines Matrix-Kontos. Dieser Weg ist zwar vorgesehen, `design/SELF_ENCRYPTED_RELAY.md` aber nicht implementiert – keine dieser Befehle oder Einstellungen existiert in der App. Die oben genannte Sitzung, über die WebDAV Der Ordner neben der Präsentation ist das OciDeck Das tut es heute, und es trägt keine OciDeck (Verschlüsselung auf -Niveau.)*

**Änderungen an Tabellenzellen werden nicht synchronisiert.** Wenn Sie während einer Sitzung eine Zelle in einer Tabellenfolie bearbeiten, wird diese Änderung nicht an die anderen Teilnehmer übertragen – der Titel und alle anderen Felder derselben Folie werden zwar synchronisiert, der Zelleninhalt selbst jedoch nicht. Eine neu eingefügte Folie wird vollständig angezeigt; nur *Änderungen* an bestehenden Zellen bleiben lokal. Der Editor zeigt in diesem Fall eine Warnung an. Dies ist eine bekannte Einschränkung: Die Synchronisierung auf Zellenebene erfordert feinere Operationen als das aktuelle Modell bietet und ist für eine spätere Phase geplant. *(Hinzugefügt am 27.08.2026.)*

<a id="slide-types"></a>

## Folientypen

Füge eine Folie hinzu und wähle einen Typ aus: **Titel**, **Abschnitt** Trennlinie **Kugeln**, **zwei Spalten mit Aufzählungspunkten**, **Stichpunkte + Bild**, **zwei Bilder**, **Bildgruppe**, **großes Bild**, **Video**, **Zitat**, **Tisch**, **Quellcode**, **Diagramm** (Balkendiagramm, horizontales Balkendiagramm, gestapeltes Balkendiagramm, horizontal gestapeltes Balkendiagramm, Kombinationsdiagramm, Liniendiagramm, Flächendiagramm, Tortendiagramm, Donutdiagramm, Spinnen-/Radardiagramm, Streudiagramm, Wasserfalldiagramm, Heatmap/Risikomatrix oder Soll-Ist-Diagramm — plus acht statistische Typen, wenn das Modul "Procesverbetering" aktiviert ist; *korrigiert am 30.08.2026, hier hieß es sechs während `chartTypeRequiresProcesverbetering` Es wird als acht bezeichnet, und im entsprechenden Abschnitt des Moduls weiter unten steht ebenfalls acht.*), **Cockpit** (ein Armaturenbrett mit Instrumentenanzeigen im Flugzeugstil), **Frage** (eine Quizfolie, in neun Varianten – sechs davon sind während der Präsentation interaktiv; *Korrigiert am 06.09.2026, hier hieß es sechs Arten, bevor das E-Learning-Modul hinzugefügt wurde. `matching`, `hotspot` Und `fillIn`*), **Zeitleiste** (eine animierte Zeitleiste datierter Ereignisse), **Spielbericht** (einige Schlagzeilen, jeweils neben der Zahl aus dem vorherigen Bericht), **Auswahlmenü** (Blöcke, die jeweils zu einer anderen Folie springen, als Raster, Liste oder Ring, #1162), und **kostenloser Markdown**Jede Karte im Auswahlmenü zeigt ein Miniatur-Drahtgittermodell des Layouts, und **Unterhalb des Rasters befindet sich die Erklärung dessen, worauf der Maus- oder Tastaturfokus gerichtet ist.** Sie wählen also einen Satz anstatt eines Drahtgittermodells und eines einzelnen Wortes aus. Derselbe Satz wird dann auch vom Screenreader auf der Karte selbst vorgelesen. Der Dialog funktioniert ausschließlich über die Tastatur (`Tab`/`Enter` zur Auswahl, `Esc` (zum Abbrechen). Jeder Folientyp verfügt über einen eigenen Editor auf der linken Seite und eine Live-Vorschau auf der rechten Seite. Sie können den Folientyp einer bestehenden Folie jederzeit ändern. **TYP** Steuerung in der Editorkopfzeile: Dadurch wird immer der gleiche Auswahldialog geöffnet, sodass beim Hinzufügen und erneuten Eingeben einer Folie immer genau die gleichen Typen zur Verfügung stehen. **Prozessverbesserung**, **Managementsysteme** Und **E-Learning** Folientypen werden angezeigt, sobald Sie die entsprechende Erweiterung aktivieren. Sie können weiterhin Folien öffnen und bearbeiten. [bestehende Folien zur Informationssicherheit](#information-security-module-pentest-reports)Die

Sie sind sich nicht sicher, wofür ein Folientyp gedacht ist? Die Auswahlhilfe gibt Ihnen bereits vor der Auswahl (siehe oben) Auskunft. Anschließend wiederholt die kleine Schaltfläche **„Was kann ich hier tun?“** oben im Editor den Hinweis zum ausgewählten Typ (z. B. wie man CSV-Daten in ein Diagramm importiert, ein Video schneidet oder eine Tabelle aus einer Tabellenkalkulation einfügt). Das Infosymbol neben der **TLP-** Auswahl einer Folie erklärt, dass Folien, die über der Präsentationsebene klassifiziert sind, beim Präsentieren oder Exportieren ausgelassen werden. Die Editor-Kopfzeile hält alles auf einer Leiste übersichtlich zusammen: die Typ- und Stilauswahl, den Hinweis, eine kompakte **Qualitätsanzeige** (deren Farbe den Status anzeigt; beim Überfahren mit der Maus oder Öffnen werden die Werte angezeigt) und ein Zahnradsymbol für die **Folieneinstellungen** – die weniger häufig verwendeten Optionen pro Folie (Audio, Logo, Fußzeile, Timing, [Sprung zu einer anderen Folie](#non-linear-order-jump-to-another-slide-1162), TLP). Jede Option wird direkt unter der Leiste eingeblendet; eine festgelegte TLP-Einstellung pro Folie wird als kleines Symbol auf dem Zahnradsymbol angezeigt, sodass die Klassifizierung auf einen Blick sichtbar bleibt.

Textfelder unterstützen Inline-Texte Markdown ( `**bold**`, `*italic*`, `` `code` ``, `[links](…)`). Frei-Markdown Die Folien zeigen außerdem umrandeten Code mit Syntaxhervorhebung, `$…$` LaTeX `$$…$$`-Mathematik und ```` ```mermaid ```` Diagramme (dargestellt in der Vorschau, im Referenten, im PDF/PPTX-Format und im HTML-Export).

Für eine Folie **mit Stichpunkten und Bild** verwenden Sie im Editor **die Option „Bild links“**, um das Bild links und die Stichpunkte (oder den formatierten Text) rechts anzuordnen. Lassen Sie die Option deaktiviert, um das gewohnte Layout mit Text links und Bild rechts beizubehalten. Die Breitensteuerung des Bildbereichs wirkt sich in beiden Layouts auf die Bildseite aus. Die Auswahl wird in der Präsentation als optionaler `<!-- ocideck_split_image_side: left -->` Kommentar gespeichert; Präsentationen ohne diesen Kommentar behalten das Bild rechts. Bei einer Folie **mit zwei Bildern** **tauscht „Bilder tauschen“** das linke und rechte Bild inklusive Bildunterschriften, Alternativtexten und Fokuspunkten. Eine **Bildgruppenfolie** enthält beliebig viele Bilder auf einer Folie (#2838): Im Editor wählen Sie das Layout – „ **Raster“** zeigt alle Bilder nebeneinander an, „ **Stapel** “ ordnet sie mit kleinen Versätzen an, und während der Präsentation fügt jeder Klick ein Bild zum Stapel hinzu (ähnlich wie bei Zeitungsschlagzeilen, wobei das erste Bild bereits vorhanden ist). Fügen Sie Bilder aus der Bibliothek hinzu, geben Sie jedem Bild einen eigenen Alternativtext und ordnen Sie die Bilder pro Zeile neu an oder entfernen Sie sie. Statische Exporte zeigen immer alle Bilder an. Der Stapel fällt nur im Live-Präsentator- und Beamer-Bildschirm, und Benutzer mit reduzierter Bewegung sehen die Bilder ohne den Fall und die Panelbreiten. Die gespeicherten Markdown Es werden weiterhin die normalen Elemente `![bg left:…]` und `![bg right:…]` Bilder verwendet, daher gibt es für diese Aktion keine zusätzliche Layoutmarkierung.

<a id="bullets-and-lists"></a>

### Stichpunkte und Listen

Eine Folie mit Stichpunkten bietet optional einen Titel und eine Unterüberschrift sowie eine Liste, die Sie zeilenweise bearbeiten: **Mit der Eingabetaste** fügen Sie einen Stichpunkt hinzu, **mit Tab** / **Umschalt+Tab** rücken Sie die Zeilen ein, und durch Ziehen am Griff können Sie die Reihenfolge ändern. Über die Listenstilauswahl können Sie die gesamte Liste zwischen einfachen **Stichpunkten**, **nummerierten Listen**, einer **Checkliste** (Kontrollkästchen mit optionalem Fortschrittsbalken) und **Rich-Text** (frei formatierter Text) umschalten. Markdown Für einfache Kugeln kann ein Punkt oder ein Katzenpfotenmarker verwendet werden.

Für **Aufzählungspunkte** und **Aufzählungspunkte mit Bild** aktivieren Sie im Folieneditor die Option „ **Schritt** für Schritt“, um mit jedem Klick oder Tastendruck einen Hauptpunkt einzublenden. Die Folie beginnt mit dem Titel und einem gegebenenfalls fixierten Bild; Unterpunkte erscheinen zusammen mit ihrem Hauptpunkt. Mit „Zurück“ wird der zuletzt eingeblendete Punkt ausgeblendet, und mit „Vorwärts“ verlässt man die Folie erst, wenn alle Punkte sichtbar sind. Ausgeblendete Punkte behalten ihren Platz, sodass das Layout erhalten bleibt. Das Publikumsfenster verhält sich genauso. Im Editor und bei statischen Exporten werden alle Punkte angezeigt; Rich-Text-Folien behalten ihre bestehende Seitennavigation. Die Einstellung wird mit der Folie gespeichert. Ältere Präsentationen zeigen weiterhin alles gleichzeitig an.

**Ein Rich-Text-Fließtext, der nicht auf die Folie passt, wird auf eine nächste Seite umgebrochen.** Der Text wird zunächst so skaliert, dass er die Folie ausfüllt. Erst wenn er unter den lesbaren Rand hinausragen würde, wird er auf mehrere Seiten aufgeteilt. Alle Seiten verwenden dieselbe Schriftgröße – die Größe der längsten Seite –, sodass beim Blättern keine Buchstaben springen und Titel und Unterüberschrift nur auf der ersten Seite erscheinen. Die Aufteilung erfolgt während des Renderns anhand des Designs (Schriftart und Platzbedarf von Logo oder Fußzeile) im festen Folienformat 16:9. Daher werden keine Informationen darüber gespeichert `.md`: Je nachdem, welches Design verwendet wird, benötigt derselbe Text möglicherweise eine Seite mehr oder weniger.

Die aktuell angezeigte Seite wird im Programmfenster angezeigt, nicht auf der Folie selbst: Die Vorschau-Überschrift zeigt die aktuelle Seite an `7 / 24 · Pagina 2 / 3`, die Steuerleiste des Präsentators zeigt dieselbe Information neben der Foliennummer an, und sowohl die Pfeiltasten der Vorschau als auch die Schaltflächen zum Blättern vor der nächsten Folie werden angezeigt. *Bis zum 22.07.2026 `1 / 3` wurde in der oberen rechten Ecke der Folie ein Symbol angezeigt. Dieses Symbol zählte bei jeder Folie von vorne, während sich das Publikum beispielsweise Folie 7 von 24 ansah. Dieses Symbol wurde entfernt.*

Beim **PDF- und PPTX** -Export wird jede Seite als eigene Folie in voller Größe gespeichert. Daher zählt eine Fußzeile mit Seitenzahlen die Folgeseiten mit. *Korrektur vom 22.07.2026: Zuvor wurde beim Export nur die erste Seite einer solchen Folie gerendert, der Rest jedoch ohne Angabe des Inhalts ausgelassen.* Die Präsentation ist davon nicht betroffen – dort bleiben die Seiten eine einzige Folie. Der **HTML-** Export speichert eine solche Folie **einmalig** mit dem gesamten Inhalt: Die Seitenaufteilung ist eine Eigenschaft von HTML. OciDeck Es handelt sich um eine eigene Darstellung, und darin findet sich nichts darüber. Markdown zur Reproduktion.

**Ein Bild im Text.** Platzieren Sie ein Bild in einer eigenen Zeile innerhalb eines Rich-Text-Bereichs, und es wird dort, im Textfluss, angezeigt:

```markdown
What we found on the third day:

![The login screen, with the error message in red](images/login.png)

The message names a user account that does not exist.
```

Die Größe wird wie bei Marp angepasst, mit den Werten `w:` in `h:` den eckigen Klammern – `![Login screen w:600 h:400](images/login.png)`. Diese Werte beziehen sich auf Marps eigene Messung, bei der eine Folie 1280 Pixel breit ist. Daher `w:600` haben die Werte in der App und beim HTML-Export dieselbe Bedeutung. Lässt man die Werte `w:` weg, nutzt das Bild die volle Breite der Textspalte; lässt man `h:` sie weg, wird ein fester Rahmen mit einer Höhe von einem Viertel der Folienbreite erstellt. Dieser Rahmen wird bewusst anhand der Breite der Folie berechnet. Markdown Und zwar nicht aufgrund des Bildes: Die Seitenaufteilung muss wissen, wie viel Speicherplatz das Bild benötigt, bevor überhaupt eine Datei eingelesen wurde. Ein Rahmen, der sich nach dem Einlesen des Bildes ändert, würde den Text springen lassen. Innerhalb des Rahmens wird das Bild skaliert – niemals beschnitten oder gestreckt –, und so `h:` wird es auch höher oder niedriger gemacht. Alles andere zwischen den Klammern ist normaler Alternativtext, der auch von anderen Seiten verwendet wird. Markdown Leser machen sich das aus dem `w:`/ `h:` Teil.

Nur Bilder, die allein auf ihrer Zeile stehen, werden so dargestellt; Bilder mitten im Satz bleiben Text, sodass ein Satz niemals durch ein Bild unterbrochen wird. Das Bild wird wie alle anderen Medien mit der Präsentation übertragen (siehe „ *Bilder und Medien werden mit der Präsentation übertragen* “), und auf Folien, die zum **Schwärzen** ausgewählt sind, wird es zusammen mit den anderen Medien der Folie entfernt.

**Aufteilen eines eingefügten Dokuments in Kapitel.** Fügt man ein langes Dokument in einen Rich-Text-Bereich ein, `#` landen dessen Überschriften mitten auf einer Folie. In Marp `#` *ist* „a “ der Folientitel, daher sieht eine solche Überschrift zwar wie ein Titel aus, ist aber keiner. Man kann dieses Kapitel weder verschieben, überspringen noch separat präsentieren.

Eine Zeile über dem Textfeld zeigt an, wie viele Folien durch das Aufteilen entstehen würden, und enthält einen Button „ **Aufteilen** nach Kapiteln“. Jedes Kapitel wird zu einer eigenen Folie mit der Überschrift als Titel; eine `##` Unterüberschrift direkt unter der Überschrift wird zur Unterüberschrift der Folie. Der Inhalt vor dem ersten Kapitel bleibt auf der aktuellen Folie mit seinem bestehenden Titel. Es handelt sich um eine einzige Bearbeitung, daher stellt ein einziges „Rückgängig“ alles wieder her.

Das passiert nur, wenn Sie es anfordern. Eine Präsentation, die heute Überschriften im Textkörper enthält, bleibt morgen unverändert – eine Umstrukturierung beim Lesen der Datei würde den Inhalt unbemerkt verändern. Ein `##` \<span\>-Tag bleibt *innerhalb* der Folie eine Überschrift, und ein `#` \<span\>-Tag innerhalb eines Codeblocks ist Quellcode und wird nicht aufgeteilt. Die Schaltfläche wird auf Folien mit Aufzählungspunkten und Bildern nicht angeboten: Wo das Bild platziert werden soll, entscheiden nur Sie.

**Gruppenüberschriften („Tussenkoppen“).** Um die Stichpunkte einer Folie in visuell getrennte Gruppen aufzuteilen – z. B. *Vormittag* und *Nachmittag* einer Agenda oder Pro und Contra –, klicken Sie auf **„Tussenkoppen** “ (Gruppenüberschrift hinzufügen) oder wandeln Sie eine beliebige Zeile mithilfe des Trennzeichens links daneben in eine Gruppe um. Eine Gruppenüberschrift wird als fettgedruckte Beschriftung über einer dünnen Linie dargestellt. Lassen Sie den Text leer, um **eine** einfache Trennlinie zwischen zwei Gruppen zu erhalten. Überschriften enthalten keine Stichpunkte, Kontrollkästchen oder Nummern und werden nicht in die Liste einbezogen. Sie funktionieren in einfachen, nummerierten und Checklistenlisten sowie in zweispaltigen und mit Stichpunkten und Bildern versehenen Layouts gleich und werden in der Präsentation mitgeführt `.md` (siehe DATEIFORMAT § Stichpunkte).

**Bildbeschriftungen.** Auf einer Folie mit Stichpunkten und Bildern können Sie jeden Stichpunkt mit einer Markierung im Bild verknüpfen – einer Stecknadel (nummerierter Punkt) oder einem Bereich (umrandetes Rechteck). Öffnen Sie den **Beschriftungseditor** im Editor für Stichpunkte mit Bildern, klicken Sie auf einen Stichpunkt und anschließend auf das Bild, um das Ziel festzulegen. Jede Beschriftung erhält einen Referenzbuchstaben (A–Z), der am Ende des Stichpunkts als › erscheint `(A)`; die Markierung im Bild trägt denselben Buchstaben.

Das **Beschreibungsfeld** wird von einem Screenreader vorgelesen. Es wird nicht auf der Folie angezeigt, ist aber auch keine private Notiz, sondern normaler Text. OciWacht liest es wie jeden Stichpunkt und schwärzt es, wenn die Folie auf „ *redigeren“ (* überarbeiten) eingestellt ist. Der Text wird in den HTML-Export, die LaTeX-Notizen und – neu – in den Alt-Text-Bereich von PPTX- und ODP-Dateien übernommen, sodass die Bedeutung auch für Empfänger ohne Sichtkontakt erhalten bleibt. Schreiben Sie den Text so, wie Sie ihn gerne versenden würden.

Es stehen drei Darstellungsmodi zur Verfügung: **Pins** (nummerierte Punkte), **Gebieden** (Bereiche – umrandete Rechtecke mit abgedunkelten Rändern) und **Pijlen** (Pfeile – Pfeile von einer festen Linie am linken Bildrand zu jedem Ziel). Im Pfeilmodus wird ein Punktziel mit einem Pfeil markiert; ein Bereichsziel wird mit einem umrandeten Rechteck markiert, dessen Pfeil am linken Rand endet. Beim LaTeX/Beamer-Export werden die Pfeile zu Pins mit dem Textverweis reduziert.

Standardmäßig sind alle Aufzählungspunkte und ihre Markierungen ab dem Erscheinen der Folie sichtbar. Wechseln Sie in den Modus „ **Schritt** für Schritt“, um sie während einer Präsentation per Klick einzublenden: Die Folie öffnet sich zunächst nur mit Titel und Bild. Mit jedem Klick nach vorne wird ein Aufzählungspunkt samt aller zugehörigen Markierungen gleichzeitig angezeigt. Ein Klick nach hinten blendet sie in umgekehrter Reihenfolge wieder aus. Statische Exporte (PDF, PPTX, HTML, LaTeX) zeigen immer alles an – der schrittweise Status ist sitzungsspezifisch.

<a id="large-image"></a>

### Großes Bild

Ein einzelnes Bild füllt die Folie als Hintergrund. Aktivieren Sie „ **Folienfüllend** “, damit das Bild die gesamte Folie **ausfüllt** und alles außerhalb des Rahmens abgeschnitten wird – praktisch für randlose Fotos. Deaktivieren Sie die Option, um das **vollständige** Bild anzuzeigen (ggf. mit schwarzen Balken an den Seitenrändern). Mit dem **Zoom-** Regler können Sie das Bild dann von randlos bis klein oder über den Rahmen hinaus vergrößern. Optional kann ein Titel eingeblendet werden.

**Bild anpassen.** Wenn ein Bild zugeschnitten (folienfüllend oder vergrößert) wurde und der falsche Teil angezeigt wird, klicken Sie auf **„Bild** anpassen“. Ein Live-Editor öffnet sich mit dem Bild im vorgesehenen Bereich: **Ziehen Sie** das Bild, um den sichtbaren Bereich auszuwählen, **zoomen Sie** mit dem Schieberegler zwischen den beiden Lupensymbolen und drehen Sie das Bild jeweils um ein Viertel mit **Linksom** / **Rechtsom** (gegen den Uhrzeigersinn/im Uhrzeigersinn). Dieselbe Schaltfläche befindet sich im Titelhintergrund, im Bereich „Aufzählungspunkte und Bilder“ und bei jedem Bild einer Folie mit zwei Bildern (externe Bilder/URL-Bilder können auf diese Weise nicht angepasst werden).

**Keine der drei Funktionen verändert Ihr Bild.** Zuschneiden und Zoomen speichern Fokuspunkt und Skalierung in der Präsentation `.md`. **Drehen erstellt eine gedrehte Kopie** neben dem Original – `foto.jpg` wird zu `foto.r90.jpg` „“ – und richtet die Folie darauf aus. Die importierte Datei bleibt also erhalten, und alle anderen Folien oder Präsentationen, die sie verwenden, sind davon nicht betroffen. Die Kopie wird erstellt, wenn Sie auf „Fertig“ klicken **;** „ **Abbrechen** “ bewirkt nichts.

Dreht man dasselbe Bild erneut, addiert sich der Winkel in einer Kopie, anstatt sich zu stapeln: Ein weiteres Viertel `foto.r90.jpg` ergibt `foto.r180.jpg`, niemals `foto.r90.r90.jpg`. Dreht man es ganz zurück, zeigt der Schieber einfach wieder auf das Original. Die Drehung wird nur für ein Bild angeboten OciDeck kann daneben geschrieben werden: nicht für ein mitgeliefertes Beispielbild und nicht für eines, das von einer URL geladen wird, wo die Schaltflächen fehlen, anstatt dass ein Fehler auftritt.

*(Bis zum 30.08.2026 wurde Ihre Datei durch Drehen überschrieben – kein Rückgängigmachen, kein Kopieren, und ein Bild, das von mehreren Präsentationen verwendet wurde, wurde in allen eingereicht. Das hat sich geändert; die Begründung finden Sie in [design/IMAGE_ROTATION.md](design/IMAGE_ROTATION.md) .)*

**Eine Sache bleibt bei der Drehung unberücksichtigt: Bildbeschriftungen.** Die Position einer Beschriftung bleibt unverändert im Bild gespeichert, sodass ihre Markierungen nach einer Drehung auf die falschen Stellen zeigen. Platzieren Sie die Beschriftungen erst, nachdem Sie die Ausrichtung festgelegt haben, oder verschieben Sie sie anschließend.

*(Korrigiert 2026-08-30: In diesem Absatz wurde Sie aufgefordert, auf **„Bijsnijden“** zu klicken, eine Schaltfläche, die in keinem der fünf Editoren diese Bezeichnung trägt, und es wurde behauptet, der Dialog „überschreibt niemals die Bilddatei“, während die Drehen-Schaltflächen im selben Dialog genau das tun.)*

<a id="choice-menu-slides-1162"></a>

### Auswahlmenü-Folien (#1162)

Ein **Auswahlmenü** verwandelt eine Folie in eine Reihe von *Blöcken*, die jeweils zu einer anderen Folie führen – das interaktive Pendant zum [Jump-Out](#non-linear-order-jump-to-another-slide-1162). Im Editor erstellen Sie die Blöcke einzeln: Geben Sie eine **Bezeichnung** ein, fügen Sie bei Bedarf eine einzeilige **Beschreibung** hinzu, wählen Sie die Zielfolie unter „ **Springt** zu“ aus einer Liste der Präsentationsfolien nach Überschrift aus und fügen Sie optional ein Bild hinzu. Ein Block ohne Ziel ist lediglich ein Textblock. Sie müssen keinen Anker eingeben oder sehen – Sie wählen eine Folie aus, und die App behält den Link bei, selbst wenn Sie die Überschrift der Folie ändern oder die Präsentation neu anordnen.

**Das Layout.** Oben im Editor bietet **die Menüleiste** („Layout“) drei Darstellungsformen für dieselben Blöcke: **Raster** („Grid“ – Karten in einem Raster, Standardeinstellung und diejenige, die die meisten Blöcke auf einer Folie anzeigt), Liste („ **Onder elkaar** “ – ein breiter Block pro Zeile, übersichtlich und gut lesbar) und **Kreis („In een** cirkel“ – die Blöcke ringförmig um einen Mittelpunkt angeordnet, ähnlich einem Zifferblatt). Es handelt sich um eine Darstellungsoption, nicht um eine Inhaltsänderung: Durch Umschalten werden die Blöcke neu angeordnet, Ihre Eingaben bleiben jedoch unverändert. *(Hinzugefügt am 18.08.2026.)*

**Kategorien.** Ein langes Menü lässt sich in Gruppen unterteilen, die dieselben **Gruppenüberschriften** wie die Stichpunktfolien verwenden. Mit „Kategorie hinzufügen“ wird eine neue Kategorie hinzugefügt. Beim ersten Mal werden die bereits vorhandenen Blöcke unter der Kategorie **„** *Allgemein* “ zusammengefasst, sodass die Leiste nie mit einer unbenannten Gruppe geöffnet wird. Jeder Block kann dann über ein Dropdown-Menü „ **Kategorie** “ verschoben werden. Durch das Auflösen einer Kategorie (Ordner-Schaltfläche neben dem Namen) bleiben die zugehörigen Blöcke erhalten und werden in die benachbarte Kategorie verschoben – das Entfernen einer Überschrift sollte also keine Änderungen verwerfen. Während der Präsentation wechselt eine Leiste mit Kategoriensymbolen über den Blöcken zwischen den Gruppen, und das Beamer-Fenster folgt der Auswahl des Präsentators. Ein Menü ohne Gruppenüberschrift zeigt keine Leiste an. *(Hinzugefügt am 18.08.2026.)*

Während der Präsentation werden die Blöcke in den Farben des Designs angezeigt (Blöcke, die springen, sind mit einem dezenten Akzentrahmen und einem Pfeil versehen). Das Bild eines Blocks wird als kleines Quadrat neben seiner Beschriftung mit der zugehörigen Erklärung angezeigt. **Durch Klicken oder Tippen auf einen Block springt die Präsentation zur entsprechenden Folie.** Da ein Sprung denselben Pfadverlauf wie der Sprung aus der Folie nutzt, gelangen Sie mit „ **Zurück** “ wieder zum vorherigen Menü. Wird die Zielfolie später gelöscht, springt der Block nicht mehr – es wird kein Fehler angezeigt, die Qualitätsprüfung informiert Sie jedoch darüber, sodass Sie es nicht auf der Bühne bemerken. Beim Wechsel zu einer anderen Folie wird das Menü auf die erste Kategorie zurückgesetzt.

**Über die Tastatur.** Während der Präsentation `Tab` (und `Shift + Tab` zum Zurückblättern) können Sie durch die Kategorien und anschließend die Blöcke navigieren; alternativ können Sie `Enter` mit der Leertaste den Sprung oder die Kategorie wechseln und `Escape` die Tasten an die Folie zurückgeben, um direkt weiterzublättern. Das jeweils fokussierte Element wird deutlich hervorgehoben. Das Menü ist somit auch ohne Maus nutzbar – per Mausklick oder mit einem Screenreader, der die Blöcke als Schaltflächen vorliest. *(Hinzugefügt am 18.08.2026.)*

**Mehr Blöcke als Platz.** Jedes Layout sorgt dafür, dass der Text lesbar bleibt. Wenn kein weiterer Block mehr passt, ohne dass die Schrift zu klein wird, zeigt die Folie die passenden Blöcke an und fügt für die restlichen Blöcke ein **„+n“** hinzu. Dies bedeutet, dass das Menü für diese Form zu voll ist: Wählen Sie **„Raster“** (wodurch die meisten Blöcke auf einer Folie angezeigt werden) oder teilen Sie die Ansicht in **Kategorien** auf. Ihre Eingaben gehen nicht verloren – die Blöcke bleiben in der Datei erhalten und erscheinen wieder, sobald Platz vorhanden ist. *(Hinzugefügt am 18.08.2026: Früher wurden sechzehn Blöcke auf eine Schriftgröße von vier Pixeln verkleinert – der Text war zwar erhalten, aber unleserlich.)*

In der `.md` Datei sind die Blöcke gewöhnlich Markdown Link-Bullets – ein `- [Label]` Bulletpoint, dessen Link auf den Ankerpunkt der Zielfolie verweist, optional gefolgt von einem ` — the description` und einem `![](mem:…)` für das Bild – sodass ein Menü eine lesbare Liste von Links bleibt. Markdown Betrachter; nur das `<!-- _class: menu -->` Token kennzeichnet es als Menü für OciDeck Wenn Sie eines der beiden anderen Layouts auswählen, wird es zusammen mit `menu-list` oder daneben angezeigt. Ein Menü, das Sie vor der Einführung der Layouts erstellt haben, behält seine Datei genau so, wie es war. `menu-circle`

Der **HTML-Export** stellt dieselben Blöcke im selben Layout dar, und dort sind sie echte Links innerhalb der Seite: Ein Klick auf einen Block führt zur entsprechenden Folie. Kategorien werden zu Überschriften mit den zugehörigen Blöcken darunter anstatt zu Schaltflächen – auf der exportierten Seite gibt es keine Schaltflächen, die man anklicken kann. (Der PDF-Export zeigt dasselbe Bild, gedruckt statt anklickbar; der LaTeX-Export schreibt die Blöcke als Liste pro Kategorie, ohne die Blockbilder.)

<a id="source-code-slides"></a>

### Folien zum Quellcode

Wählen Sie eine Programmiersprache für die Syntaxhervorhebung (oder „Klartext“) und fügen Sie Ihren Code ein. Er wird als „Code-Sheet“ dargestellt, dessen Hintergrund, Textfarbe und **Monospace-Schriftart** vom aktiven **Stilprofil** (z. B. Courier) übernommen werden. Deaktivieren Sie **die Syntaxhervorhebung**, um den gesamten Block in einer einzigen Farbe anzuzeigen – z. B. in einem leuchtenden Grün auf Schwarz für den klassischen CRT-Terminal-Look. Die Textgröße passt sich dem Panel an – größer, wenn Platz vorhanden ist, kleiner für längere Codeabschnitte. Der Code wird als umschlossener Codeblock gespeichert. Markdown Die

<a id="tables"></a>

### Tabellen

Die erste Zeile ist die Kopfzeile. Drücken Sie die Taste, `Tab` um zur nächsten Zelle zu gelangen – in der letzten Zelle wird eine neue Zeile eingefügt. `Enter` Die Taste springt zur Zelle darunter (und fügt unten eine Zeile ein); `Shift+Enter` oder `Cmd+Enter` fügt einen Zeilenumbruch in die Zelle ein ( `<br>` im Kontextmenü). Markdown Um vorhandene Daten einzufügen, **fügen Sie eine Tabelle in eine beliebige Zelle** mit `Ctrl/Cmd+V` (oder `Shift+Insert`) ein: eine Auswahl, die aus einer Tabellenkalkulation (Excel, Numbers, LibreOffice Calc, Google Sheets), CSV-Text (kommage- oder semikolongetrennt) oder eine Markdown-Tabelle füllen das Raster ab der jeweiligen Zelle und fügen bei Bedarf Zeilen und Spalten hinzu. Normaler Text – selbst ein Satz mit Komma – wird weiterhin nur in eine Zelle eingefügt. Ist in der Zelle kein Text ausgewählt, `Ctrl/Cmd+C` wird das gesamte Raster als TSV kopiert. Die kompakte Symbolleiste über der Tabelle fügt links oder rechts neben der aktuellen Zelle eine Spalte ein, ohne dass der Cursor aus der Tabelle entfernt werden muss. Bei einer Tabellenfolie mit dem Firmenlogo bleibt der gesamte Logobereich frei, sodass Zellen nicht durch das Logo hindurchreichen.

Tick **Ablaufdaten markieren** In *Optionen pro Folie* Alle Zellen mit einem Datum vor heute werden rot eingefärbt. OciDeck berechnet dies anhand des Präsentationstages. Eine Präsentation, die drei Monate später zurückkommt, markiert daher ihre eigenen überfälligen Fristen, anstatt weiterhin zu behaupten, alles sei im Zeitplan. Es gibt kein „überfällig“, das man eingeben könnte, da eine von Ihnen gesetzte Markierung auf dem Stand vom Tag Ihrer Eingabe fixiert wird. **JJJJ-MM-TT** zählt als Datum; `05-08-2026` Es handelt sich um zwei verschiedene Tage, je nachdem, wer sie verfasst hat, und bei einer Deadline ist eine Abweichung von drei Monaten fatal. Die Einstellung ist standardmäßig deaktiviert, da eine Tabelle mit historischen Daten sonst komplett rot angezeigt würde und eine allgegenwärtige Warnung sinnlos wäre.

Standardmäßig kann eine Tabelle nur im Editor bearbeitet werden. Um die Bearbeitung auch während einer Präsentation zu ermöglichen, **aktivieren Sie die Option „Tabelle während der Präsentation bearbeitbar“** in *den Folienoptionen* (nur auf Tabellenfolien angezeigt). Siehe [Bearbeiten einer Tabelle während einer Präsentation](#editing-a-table-while-presenting).

<a id="charts"></a>

### Diagramme

Wählen Sie einen Diagrammtyp und einen Titel und geben Sie anschließend Daten in das Raster ein: Die erste Spalte enthält die Beschriftungen, jede weitere Spalte eine benannte Datenreihe. Das Raster verwendet dieselben Tasten wie eine Tabelle: `Tab` Mit den Tasten „Zeile“ und „Datenreihe“ wird eine Zeile ab der letzten Zelle hinzugefügt, mit den Tasten `Enter` „nach unten“ und `Ctrl/Cmd+V` „oder“ `Shift+Insert` wird eine Tabellenauswahl aus dieser Zelle eingefügt. Verwenden Sie **„Zeile“** und **„Datenreihe“**, um Daten hinzuzufügen; mit dem kleinen Kreuz (✕) wird eine Zeile/Spalte entfernt. Jeder Datenreihe und (bei Kreis-, Ring- und Radardiagrammen) jeder Beschriftung kann eine eigene Farbe zugewiesen werden. Wenn eine Diagrammfolie das Firmenlogo enthält, bleibt der Logobereich frei vom Diagramm.

Die verfügbaren Typen:

- **Balkendiagramm**, **gestapeltes Balkendiagramm**, **Liniendiagramm**, **Flächendiagramm** (eine ausgefüllte Linie), **Streudiagramm** — kartesische Diagramme (Beschriftungen auf der x-Achse, Werte auf der y-Achse).
- **Horizontaler Balken** – Balken von links nach rechts; am besten geeignet für Ranglisten und lange Kategorienamen.
- **Horizontal gestapelter Balken** – ein um eine Vierteldrehung gedrehter gestapelter Balken: ein Balken pro Kategorie, wobei die Reihen von links nach rechts gestapelt sind. Am besten geeignet für Teil-Ganzes-Vergleiche mit langen Kategorienamen; ein ausreichend breites Segment gibt seinen Wert wieder.
- **Kombinationsdiagramm** – Balken für alle Datenreihen **außer der letzten**, die als Linie auf einer eigenen rechten Achse dargestellt wird (z. B. Umsatzbalken + Wachstumslinie in Prozent). Bei nur einer Datenreihe wird ein einfaches Balkendiagramm verwendet.
- **Tortendiagramm** / **Donut** -Diagramm – proportionale Segmente; die Beschriftungen entsprechen den Segmenten. Ein Donut-Diagramm zeigt die Gesamtsumme der Reihe in seinem Mittelloch an; ein Tortendiagramm ist bis zur Mitte geschlossen. Beide zeigen maximal die ersten beiden Reihen an. In **Geavanceerd** können Sie die Prozentangaben auf den Segmenten ausblenden (ein sauberer Kreis) und einen **Startwinkel** in Grad festlegen – so lässt sich das Tortendiagramm drehen, sodass ein Segment an der gewünschten Stelle liegt. Dies ist besonders nützlich, wenn Sie ein Tortendiagramm als Grafik und nicht zum Einlesen von Daten verwenden.
- **Spinnennetz/Radar** — benötigt mindestens drei Beschriftungen (Achsen); jede Serie ist eine ausgefüllte Fläche.
- **Wasserfallmodell** – verwendet die **erste** Datenreihe; jeder Wert stellt einen Aufwärts- oder Abwärtsschritt dar, der auf der vorherigen Gesamtsumme aufbaut (grün: aufwärts, rot: abwärts). Gut geeignet für Budget-/Überbrückungsmodelle.
- **Heatmap** – ein farbiges Raster: Jede Datenreihe bildet eine Zeile, jede Beschriftung eine Spalte, die Zellenfarbe entspricht dem Wert. Beschriften Sie die Achsen *mit „Wahrscheinlichkeit* “ und *„Auswirkung“*, und sie dient als **Risikomatrix**.

- **CSV-Import** – Klicken Sie auf **„CSV importieren“**, um das Raster mit Daten aus einer CSV-Datei zu füllen. Wo die Daten letztendlich gespeichert werden, müssen Sie nicht entscheiden: siehe unten.
- **Die Diagrammdaten werden in einer separaten** Datei im Präsentationsverzeichnis gespeichert `data/`, die Präsentation selbst speichert lediglich eine Referenz darauf. Dadurch bleibt `.md` das Diagramm auch bei 40 Zeilen lesbar und Änderungen sind im Versionsverlauf nachvollziehbar.

  Dies geschieht automatisch beim Speichern; ältere Präsentationen werden beim ersten Speichern verschoben, ohne dass Sie etwas davon bemerken. Die Datei wird nach dem Titel des Diagramms benannt und behält diesen Namen auch nach einer Umbenennung des Diagramms. Für ein Diagramm ohne Daten wird keine Datei erstellt.

  Durch die Verknüpfung gehen keine Daten verloren. Das Raster bleibt vollständig bearbeitbar – bearbeiten Sie es, wird die Datei beim Speichern aktualisiert. Sie können die Datei genauso gut direkt in einer Tabellenkalkulation oder manuell bearbeiten. Die App erkennt die Änderungen beim nächsten Öffnen der Präsentation. Es gibt keine Konflikte: Beim Speichern wird nur die Datendatei überschrieben, deren Werte Sie in der App geändert haben. Änderungen, die Sie außerhalb der App vorgenommen haben, während die Präsentation geöffnet war, bleiben also erhalten. Und wenn Sie die Werte auf *beiden* Seiten geändert haben, bleibt die Datei unverändert, und Sie werden über den Konflikt informiert. Ihr Raster enthält weiterhin Ihre Eingaben, sie sind nur noch nicht auf der Festplatte gespeichert. Sie können also woanders speichern oder die Präsentation erneut öffnen und die Änderungen vornehmen.

  Wenn eine Datendatei gar nicht geschrieben werden kann – beispielsweise weil die `source` Datenpunkte außerhalb des Projektordners liegen, die Festplatte voll ist oder die Berechtigungen fehlen –, erhalten Sie eine Fehlermeldung beim Benennen der betroffenen Diagramme. Das ist kein Detail: Die Zahlen wurden gerade aus dem Code entfernt und `.md` existieren daher in diesem Moment nur in diesem Fenster. Speichern Sie die Datei an einem Ort, an dem sie geschrieben werden kann, oder verwenden Sie **„Verknüpfung entfernen“**, um die Referenz zu löschen. Beim nächsten Speichern wird dann eine neue Datei im Projektordner erstellt.

  Neue Datendateien werden im JSON-Format geschrieben. Eine Präsentation, die bereits eine `.csv` CSV-Datei verwendet, nutzt diese weiterhin, sodass alle anderen Elemente, die auf diese Datei verweisen, weiterhin funktionieren. Farben, Titel und Minimal-/Maximalwerte bleiben der Folie zugeordnet und werden niemals in der Datendatei gespeichert – Sie können die Datei also komplett austauschen, ohne dass das Diagramm sein Aussehen verliert.

  **Ontkoppelen** (unlink) bringt die Zahlen zurück in die Folie.
- **So könnte eine CSV-Datei aussehen** – Dateien mit Komma-, Semikolon- und Tabulatortrennzeichen werden alle gelesen; das Trennzeichen wird pro Datei erkannt, sodass ein niederländischer Excel-Export (der `;`) keine Konvertierung benötigt. Ein Wert kann in doppelte Anführungszeichen eingeschlossen werden, um ein Komma zu enthalten, wie z. B. 10.1.1. `"Amsterdam, NL"` Innerhalb `""` eines solchen Wertes befindet sich jeweils ein einzelnes Anführungszeichen. Ein Zeilenumbruch *innerhalb* eines in Anführungszeichen gesetzten Wertes wird nicht unterstützt. Bei Verwendung eines Semikolons oder Tabulators als Trennzeichen wird ein Komma als Dezimaltrennzeichen interpretiert, z `10,5`. B. 10.1 ...
- **Tausender und Dezimalstellen** — `1,234` ist in einem Land eintausendzweihundertvierunddreißig und in einem anderen eins-zwei-dreivier. OciDeck Die Berechnung erfolgt anhand der gesamten Datei und nicht anhand einer einzelnen Zelle: Ein `10,5` bestimmter Eintrag in derselben Datei beweist, dass das Komma ein Dezimaltrennzeichen ist, ein `10.5` weiterer, dass es Tausender gruppiert, und `1.234,56` die Lösung ergibt sich daraus, dass das letzte Zeichen immer das Dezimaltrennzeichen ist. Es werden keine Annahmen über Ihre Sprache oder Region getroffen.

  Wenn die Datei tatsächlich keine eindeutige Formatierung vorgibt – `1,234 · 2,500 · 12,000` also z. B. „jedes Komma gefolgt von genau drei Ziffern“, sodass beide Lesarten gleichwertig sind –, **fragt** der Importvorgang nach den entsprechenden Zahlen und zeigt diese für jede Lesart an. Durch Schließen dieser Frage wird der Import abgebrochen, anstatt eine Auswahl zu treffen.
- **Werte, die keine Zahlen sind** – eine Zelle wie beispielsweise „0“ `12%` oder `€ 1.000` „0“ kann nicht als Zahl interpretiert werden. Sie wird als 0 dargestellt **und nach dem Import benannt**, sodass Sie sie direkt in der Quelle korrigieren können, anstatt einen Fehler im Diagramm auf der Bühne zu entdecken. Eine leere Zelle bleibt unverändert – das ist ein fehlender Wert, kein Fehler.
- **Min/Max** (optional) – verfügbar für kartesische Diagrammtypen (Balken-, Linien-, Flächen-, Streu-, Kombinations- und Wasserfalldiagramme) sowie Radardiagramme. In kartesischen Diagrammen zeichnen sie horizontale **Referenzlinien**; in Spinnen-/Radardiagrammen fixieren sie die **Skala** (von der Mitte zum äußeren Ring). Sie werden nicht für Kreis-, Ring-, horizontale Balken-, gestapelte horizontale Balken- oder Heatmap-Diagramme angezeigt. Lassen Sie diese Felder leer, um die Skalierung automatisch durchzuführen.
- **Werte ablesen** – Beim Überfahren eines Legendeneintrags mit der Maus wird die zugehörige Datenreihe (oder das Tortensegment) hervorgehoben. Beim Überfahren des Diagramms mit der Maus passiert das Gegenteil: Der entsprechende Legendeneintrag wird hervorgehoben, während die übrigen Einträge ausgeblendet werden. In einem Liniendiagramm befindet sich die QuickInfo unter dem Punkt unter dem Cursor und zeigt alle überlappenden Punkte gleichzeitig an. In einem Spinnen-/Radardiagramm wird beim Überfahren eines Punktes mit der Maus dessen Wert ebenfalls in einer QuickInfo angezeigt. Für Bildschirmleseprogramme bietet jedes Diagramm zudem einen Alternativtext mit Diagrammtyp, Titel und den Werten der einzelnen Datenreihen.
- Diagramme werden in der Vorschau, im Presenter, im PDF und im PPTX gerendert sowie als Inline-SVG im HTML-Export.

<a id="cockpit-dashboards"></a>

### Cockpit-Armaturenbretter

Eine Cockpit-Folie zeigt mehrere KPIs auf einem Instrumentenpanel an. Im Folieneditor können Sie Instrumente hinzufügen, entfernen und neu anordnen. Der Zähler neben **den Cockpit-Anzeigen** zeigt an, wie viele der maximal **sechs** Plätze belegt sind. Jedes Instrument hat eine eigene Bezeichnung und die für seinen Typ relevanten Felder.

- **Geschwindigkeitsmesser**, **Voltmeter**, **Thermometer** und **Höhenmesser** zeigen einen Wert innerhalb eines Minimal-/Maximalbereichs mit einer Einheit und grünen, gelben, roten und Unterbereichszonen an.
- **Auf- und Abstieg** zeigen eine Bewegung um eine neutrale Zone an – nützlich für einen Trend, der steigen oder fallen kann.
- **Der künstliche Horizont** verwendet Neigung und Querneigung anstelle eines Skalarwertes.
- **Der Kursindikator** zeigt den aktuellen Kurs, einen separaten Zielkurs und optional eine Markierungsbezeichnung an.

**So ist eine Messzelle aufgebaut.** Jedes Instrument hat die gleichen drei Zonen, und auf dem Zifferblatt wird kein Text angezeigt: Es enthält nur die Skala, die Farbbänder, den Zeiger und die beiden Skalenziffern (das Thermometer zeigt seinen Messbereich neben dem Messrohr an, die Steig-/Sinkanzeige zeigt „+max / 0 / min“ an). Der Wert und seine Einheit befinden sich in einem **Anzeigefenster** neben dem Zifferblatt – an der Seite, die früher leer war – mit einer einheitlichen Zifferngröße pro Anzeigefeld, abgeleitet von der längsten Ziffer darauf. So sind alle Anzeigen deckungsgleich, und die Anzeige ändert ihre Größe nicht. Eine kurze Einheit wie „%“ oder „/10“ steht direkt hinter der Ziffer; eine längere Einheit („ml pro Stunde“) erhält eine oder zwei Zeilen darunter. Die Beschriftung erstreckt sich über die gesamte Breite der Messzelle unterhalb der Gruppe und wächst mit der Größe der Messzelle: Auf einem 1080p-Beamer mit sechs Metern Bildschirmdiagonale ist sie über 30 Pixel breit, bis zu etwa 30 Zeichen einzeilig, danach zweizeilig. Längerer Text wird etwas gekürzt, dann umgebrochen und nur im äußersten Notfall mit Auslassungspunkten abgeschlossen. Zellen mit einem Seitenverhältnis von weniger als 1,35:1 (zwei Messgeräte auf einer 16:9-Folie oder drei in einer Zeile) zeigen die Messwerte stattdessen unterhalb des Zifferblatts an. Drei Messgeräte teilen sich eine Zeile, und fünf Messgeräte zentrieren ihre zweite Zeile, sodass ein Dashboard nie leere Stellen aufweist. Dieselben Regeln gelten auch für den HTML-Export, sodass die exportierte Seite Zeilenumbrüche an den Stellen einfügt, an denen die Anwendung sie einfügt.

Das Erscheinungsbild ist eine Anwendungseinstellung, keine Eigenschaft einer einzelnen Folie. Gehen Sie zu **Einstellungen → Cockpit → Anzeige** und wählen Sie Folgendes:

- **Authentisches Cockpit** – Standardausstattung: eine dunkle Materialplatte, runde, gefräste Einfassungen, Schraubenköpfe, Instrumentenglas, Elfenbeinmarkierungen und kleine Testlampen.
- **Klassisch** – die bisherigen, leichteren Instrumente im Kartenstil, die aufgrund bestehender visueller Vorlieben und auf dieses Erscheinungsbild zugeschnittener Präsentationen beibehalten wurden.

Das ausgewählte Design wird sofort auf alle Cockpit-Folien angewendet. Das darunterliegende Farbschema ist unabhängig: Es steuert die semantischen Farben für „Gut“, „Warnung“, „Kritisch“, „Kalt“, Himmel und Boden. Sie können das integrierte Schema kopieren und Ihre eigene Variante benennen.

**Einschaltsequenz.** Bei aktivierter **Animation beim** Betreten des Bildschirms wird das Cockpit nicht einfach eingeblendet. Sobald die Folie in den Präsentationsmodus wechselt, werden die Instrumente nacheinander aktiviert: Warnleuchten leuchten kurz auf, Skalarzeiger bewegen sich vom Minimum zum Maximum und stellen den tatsächlichen Wert ein, und der Kursanzeiger vollführt eine vollständige Umdrehung, bevor er auf seinem Kurs stoppt. Die Messwerte folgen dieser Bewegung. Über die Dauersteuerung unterhalb des Animationsschalters können Sie die vom Stilprofil vorgegebene Dauer übernehmen oder eine für diese Folie festlegen. Wenn Sie die Animation deaktivieren, werden die endgültigen Messwerte sofort angezeigt. Die klassische Darstellung behält ihre ursprüngliche, einfachere Zeigerbewegung bei.

Die Editor-Vorschau und die statischen Exporte zeigen den finalen Zustand. PDF und PPTX verwenden denselben Flutter-Renderer wie die Vorschau. Offline-HTML bettet das ausgewählte Design und die Farben als SVG ein; das authentische Design zeigt einen kurzen, gestaffelten Helligkeits-/Einschalteffekt und berücksichtigt die Präferenz des Betrachters für reduzierte Bewegungen. Da Design und Farbschema Anwendungseinstellungen sind, werden sie **nicht in die Präsentation geschrieben. Markdown** Beim Export wird die aktuelle Auswahl eingefroren, während beim Öffnen derselben bearbeitbaren Präsentation auf einer anderen Installation die Cockpit-Einstellungen dieser Installation verwendet werden.

<a id="question-slides"></a>

### Fragefolien

Eine Fragefolie verwandelt die Präsentation in ein kurzes Quiz. Wählen Sie im Auswahlmenü **„Frage“** und anschließend im Editor die **Frageart aus:**

- **Multiple-Choice** -Fragen – eine richtige Antwort wird zusammen mit einer zufälligen Auswahl falscher Antworten angezeigt. Erstellen Sie einen Pool von bis zu 32 Antworten und markieren Sie die richtigen. Legen Sie fest, **wie viele Optionen angezeigt werden** (2–8, Standard 4). Bei der Präsentation wird eine richtige Antwort zusammen mit zufällig ausgewählten falschen Antworten gezogen, sodass sich jeder Durchgang unterscheidet, ohne dass der gesamte Pool angezeigt werden muss.
- **Wahr/Falsch** – die Eingabeaufforderung ist eine Aussage; ein Schalter im Editor legt fest, ob sie **wahr oder falsch** ist. Der Betrachter wählt *„Wahr“* (wahr) oder „Falsch“ ( *unwahr* ).
- **Mehrere** Antworten können richtig sein. **Alle** Ihre Eingaben (bis zu acht) werden in zufälliger Reihenfolge angezeigt. Sie markieren **alle** richtigen Antworten und bestätigen mit **„Bestätigen“**. Die Auswahl ist nur dann korrekt, wenn exakt alle richtigen Antworten ausgewählt wurden. Es werden keine Antworten ausgelassen, da die Option „Alle richtigen Antworten markieren“ bei einer zufällig ausgewählten Menge nicht beantwortet werden kann. Daher ist *die Anzahl der angezeigten Optionen* in diesem Fall irrelevant ( *korrigiert am 21.07.2026: Zuvor wurde eine zufällige Teilmenge der Antworten angezeigt, wie in dieser Anleitung beschrieben* ).
- **Reihenfolge** – Geben Sie die Antworten im Editor **in der richtigen Reihenfolge** ein (die Pfeiltasten ordnen sie neu an; der Pool kann bis zu 32 Antworten aufnehmen). Zur Präsentation wird eine Auswahl von maximal acht Antworten gezogen (die Reihenfolge der richtigen Antwort bleibt erhalten) und gemischt angezeigt – niemals versehentlich in der richtigen Reihenfolge. Der Betrachter tippt die Optionen in der Reihenfolge an, die er für richtig hält – jeder Tipp weist die nächste Position zu, ein weiterer Tipp entfernt sie – und tippt auf **„Bestätigen“,** sobald jede Option platziert ist. Bei einer falschen Antwort werden die Optionen **in der richtigen Reihenfolge** angezeigt: Richtig platzierte Optionen werden grün, falsch platzierte rot mit der Zeile *„Ihre Reihenfolge: n“,* die die ursprüngliche Platzierung des Betrachters anzeigt.
- **Zwei Bilder** – zwei Bilder nebeneinander; der Betrachter tippt auf das rechte. Wählen Sie die beiden Bilder im Editor aus, geben Sie jedem optional eine Bildunterschrift und legen Sie mit dem Schalter **„Bild 1 / Bild 2“** fest, welches Bild richtig ist. Die Bildunterschrift wird unter dem Bild angezeigt und dient gleichzeitig als Alternativtext – für Bildschirmleseprogramme und beim HTML-Export. Jedes Bild hat außerdem ein **A** / **B** -Symbol, das sich in ein ✓ oder ✗ verwandelt, sobald die Antwort eingegeben wurde, sodass Sie die Symbole laut vorlesen können. Bei der Präsentation werden **linkes und rechtes Bild in jeder Runde zufällig getauscht**, schreiben Sie also nicht „das linke“ in eine Bildunterschrift. Diese Variante hat kein separates Dekorationsbild: Die beiden Antworten *sind* die Bilder.

  Der Editor bietet zwei Slots an, aber Markdown Es kann einen Pool von maximal 32 Antwortbildern enthalten. In jeder Runde wird dann **ein richtiges und ein falsches** Bild aus diesem Pool gezogen. Ein größerer Pool liefert somit jedes Mal ein neues Paar anstatt immer die ersten beiden. Ein fehlendes Antwortbild wird von der Dateiprüfung wie jedes andere fehlende Bild gemeldet – ein leeres Feld, auf dem eine Antwort hingehört, fällt einem sonst nur im Raum auf.
- **Eingabe der Antwort** – der Betrachter tippt, anstatt auszuwählen. Markieren Sie alle Antworten, die als richtig gelten sollen (mehrere sind zulässig, bis zu 32), und legen Sie mit dem Schieberegler fest **, wie genau die eingegebene Antwort mit der richtigen übereinstimmen muss**: Standardmäßig 85 %, wodurch ein Tippfehler durchgelassen wird, aber kein anderes Wort. Großbuchstaben, führende/nachfolgende Leerzeichen und doppelte Leerzeichen werden vor dem Vergleich ignoriert; Satzzeichen werden beibehalten, da sie manchmal Teil der Antwort sind – ein einzelner Punkt führt selten zu einem Unterschreiten des Schwellenwerts. Der Betrachter tippt auf **Ihrem** Bildschirm; das Beamer-Fenster spiegelt das Getippte wider, kann aber nicht bearbeitet werden.

  Sobald die Antwort eingegeben ist, erscheint anstelle des Eingabefelds eine **Korrektur:** *Ihre Antwort* und *die richtige Antwort werden* in zwei Zeilen angezeigt, wobei die Unterschiede markiert sind. Zu viel ist rot durchgestrichen, zu wenig grün unterstrichen. Die Durchstreichung und Unterstreichung befinden sich bewusst *neben* der Farbe, damit die Markierung auch für diejenigen lesbar bleibt, die Rot und Grün nicht gut unterscheiden können. Darunter wird die Punktzahl angegeben, mit der sie verglichen wurde – *Übereinstimmung: 62 % · benötigt: 85 %* –, da ein reiner Prozentsatz eine Zahl und kein Urteil ist. Der Vergleich ignoriert Großbuchstaben und reduziert doppelte Leerzeichen, dieselbe Nachsicht, die auch bei der Bewertung der richtigen Antwort angewendet wird, sodass niemals ein Unterschied hervorgehoben wird, der nicht relevant ist. Eine Antwort, die (nach dieser Nachsicht) tatsächlich richtig war, wird gar nicht verglichen – es gibt nichts, worauf man hinweisen könnte. Bei mehreren akzeptierten Antworten bezieht sich die Korrektur auf diejenige, die **am nächsten kommt**, nicht auf die erste in der Liste.

Drei weitere Fragetypen wurden mit dem E-Learning-Modul eingeführt (Nr. 1998, 2000–2002 und 2012–2014, *hinzugefügt am 06.09.2026* ). Sie können **derzeit nur** erstellt, gespeichert und wieder geöffnet werden, es gibt jedoch keine Benutzeroberfläche, auf der ein Teilnehmer darauf antworten kann. Lesen Sie den nachfolgenden Absatz, bevor Sie eine Lektion darauf aufbauen.

- **Zuordnungsaufgabe** – Der Betrachter soll in zwei Spalten Paare bilden. Sie tragen die Paare links und rechts ein; Paar *i* ist die Lösung, d. h. das linke Element in Zeile 3 gehört zum rechten Element in Zeile 3. Sie können zusätzliche Elemente ohne Partner hinzufügen **.** Mindestens zwei Paare müssen vorhanden sein, damit die Aufgabe als gelöst gilt. Der Editor zeigt dies so lange an, bis alle Paare gefunden sind.
- **Ausfüllfeld** – ein oder mehrere Felder, in die der Betrachter seinen Text eingibt. Pro Feld listen Sie die **zulässigen Antworten** durch Kommas getrennt auf und legen fest, wie diese bewertet werden: *exakte Übereinstimmung*, *enthält die Antwort*, *Tippfehler erlaubt* oder *Zahl innerhalb eines Bereichs*. Sie können dem Feld auch einen Platzhalter zuweisen. Anders als **bei der Eingabe einer Antwort**, deren Toleranz sich aus einem einzigen Ähnlichkeitsprozentsatz ergibt, wird die Strategie hier für jedes Feld einzeln festgelegt und nicht abgeleitet.
- **Hotspot** – Der Betrachter soll einen Bildbereich auswählen. Wählen Sie das Bild aus und fügen Sie dann Bereiche hinzu. Jeder Bereich kann optional beschriftet werden und verfügt über einen **Schalter** „Richtig“ / „ **Ablenkend** “. Ein Schalter auf Folienebene legt fest, ob mehrere Bereiche ausgewählt werden können. Die Größe des Bereichs wird **als vierstellige Zahl** ( `x, y, w, h` normalisiert zwischen 0 und 1) eingegeben, da das Ziehen eines Rahmens im Bild noch nicht implementiert ist. „Normalisiert“ bedeutet, dass die Bereiche unabhängig von der Größe der Folie an ihrer Position bleiben.

> **Was diese drei Optionen noch nicht leisten:** Der Editor ist fertig, die Präsentation noch nicht. Nichts zeichnet zwei übereinstimmende Spalten, ein anklickbares Bild oder ein zweites Eingabefeld. Daher bietet die Darstellung einer dieser Fragen keinen bearbeitbaren Antwortbereich: Eine *übereinstimmende* Frage zeigt die Aufgabenstellung mit der linken Spalte darunter als einfache Liste an, *Eingabefelder* und *Hotspots* zeigen nur die Aufgabenstellung. Was sie jedoch **nicht** leisten, ist, Sie aufzuhalten: Sie werden als unbeantwortbare Fragen dargestellt, was die Präsentation in Bewegung hält – eine Frage. OciDeck Die Präsentation wird so lange fortgesetzt, bis eine Frage richtig beantwortet wurde. Eine Zeit lang funktionierten diese drei Varianten genau so, sodass das Beenden der Frage der einzige Ausweg war. Das Antippen eines Eintrags in einer passenden Liste kann nur als falsch gewertet werden. Behandeln Sie die Liste daher als Lesetext und nicht als Klicktext. Der graue Autorenhinweis unter der Fragekarte bleibt bei diesen Varianten absichtlich stumm, anstatt eine unbemerkte Neumischung zu versprechen. Die statischen Exporte verhalten sich genauso: Der HTML-Export gibt nur die Aufgabenstellung aus (siehe unten). Wenn Sie ein Quiz benötigen, das tatsächlich im Raum beantwortet wird, verwenden Sie eine der sechs älteren Varianten. *(Angegeben am 06.09.2026, korrigiert am selben Tag; die Präsentationsseite ist der nächste Schritt, siehe unten [`docs/design/ELEARNING_MODEL.md`](design/ELEARNING_MODEL.md).)*

Gängige Optionen für jede Art:

- **Antwortbeschränkungen** – die Anzahl der in einer Runde angezeigten Antworten ist auf maximal acht begrenzt. Fragetypen, die aus einem Pool schöpfen ( `multipleChoice`, `ordering` und `imagePair`) oder akzeptierte Antworten außerhalb des Bildschirms anzeigen ( `openText`), können bis zu 32 Datensätze speichern. `multipleCorrect` bleibt auf acht begrenzt, da hier jede Antwort angezeigt wird; `trueFalse` verwendet keine Antwortdatensätze. Die Schaltfläche „Hinzufügen“ folgt dem aktiven Fragetyp. Eine manuell bearbeitete Präsentation, die das Limit dieses Fragetyps überschreitet, wird als ungültige Frage angezeigt, bevor Antwortsteuerelemente oder Folienoptionen erstellt werden. OciDeck Meldet die tatsächlichen und zulässigen Zählungen und erhält jeden Quelldatensatz und jedes unbekannte JSON-Feld, anstatt sie stillschweigend zu verwerfen. Beim Speichern können die umgebenden Begrenzungen, Leerzeichen oder die JSON-Formatierung normalisiert werden; Speichervorgänge, die Bildpfade überschreiben, erhalten die Felder, können aber das JSON ebenfalls neu formatieren. *(Hinzugefügt am 06.09.2026:)* `matching` Es `hotspot` werden `fillIn` überhaupt keine Antwortdatensätze gespeichert – deren Paare, Regionen und Felder sind separate Listen – und die Schaltflächen zum Hinzufügen für diese enden bei denselben 32.

- **Antwortzeit** (optional) – ein Countdown startet, sobald die Folie erscheint; läuft die Zeit ab, gilt die Antwort als falsch. Eine Frage, die in ihrer jetzigen Form nicht richtig beantwortet werden kann – weil keine Frage als richtig markiert ist oder es zu wenige Antworten für diese Frageart gibt –, startet keinen Countdown und hindert Sie nicht am Weiterkommen.
- **Bei einer falschen Antwort** – *versuchen Sie es erneut* (Sie können nicht fortfahren; ein Klick zeigt einen neuen zufälligen Satz für einen weiteren Versuch an) oder *lassen Sie fortfahren* (die richtige Antwort wird angezeigt, der Schieberegler wird gesperrt, und Sie können ohne erneuten Versuch fortfahren).
- **Wie viele Optionen angezeigt werden** – nur bei **Multiple-Choice-** und **Sortieraufgaben**, den beiden Arten, die tatsächlich aus einem Pool auswählen. Bei den anderen Arten ist das Feld ausgeblendet, anstatt leer angezeigt zu werden. Die graue Linie am unteren Rand der Folienvorschau gibt für jede Art an, welche Optionen zufällig ausgewählt werden – „n von m Optionen werden zufällig angezeigt“ für diese beiden und etwas anderes für die übrigen. Bei den drei E-Learning-Arten bleibt diese Linie leer, da es noch keine Art gibt, deren Zufallsauswahl beschrieben werden könnte ( *hinzugefügt am 06.09.2026* ).
- **Bild** (optional) – wird neben der Frage mit einem geteilten Balken und einer Lupenschaltfläche angezeigt, die eine Detailansicht des Fotos mit **Schwenk- und Zoomfunktion öffnet. Diese Option wird nicht für** *zwei Bilder* angeboten, da bereits zwei Bilder vorhanden sind.
- **Bewertung, Feedback und Metadaten** (optional, ausgeblendet) – ein Abschnitt am Ende jedes Frageneditors, der standardmäßig ausgeblendet ist, da er bei den meisten Fragen nicht benötigt wird. Er enthält **die Punkte** für die Frage, eine **Bewertungsstrategie** (Alles-oder-Nichts, Teilwertung, pro Paar, pro Element), eine **Strafe** pro falscher Antwort, eine **maximale Anzahl an Versuchen** (0 = unbegrenzt), **Feedback zu jedem Ergebnis** (richtig, falsch, teilweise richtig, Zeitüberschreitung), **progressive Hinweise** (einer pro Zeile), einen  Verweis auf eine Feedback-Folie **zur Fehlerbehebung, Verweise auf** **Folien zu den Lernzielen** und lesbare **Metadaten** (Titel, Thema, Schwierigkeitsgrad, geschätzte Dauer, Schlagwörter). Alle hier **erfassten Daten werden noch nicht verarbeitet**. OciDeck Diese Felder werden in die Datei geschrieben und wieder eingelesen, jedoch werden keine Punkte gezählt, Strafen abgezogen, ein zweiter Versuch erlaubt oder Feedback-Text auf dem Bildschirm angezeigt. Die Antwortzeit und die *Reaktion auf eine falsche Antwort* (siehe oben) sind die beiden Einstellungen, die aktuell funktionieren; *die maximale Anzahl an Versuchen* hat keinen Einfluss darauf. Felder mit Standardeinstellungen werden nicht geschrieben, sodass das Aktivieren und Deaktivieren dieses Abschnitts die bestehende Präsentation byte-identisch hält. *(Hinzugefügt am 06.09.2026, #2003–#2005 und #2008.)*

Während der Präsentation können Sie erst dann zur nächsten Frage **übergehen, wenn diese korrekt beantwortet (oder beantwortet und gesperrt) wurde. Eine korrekte Antwort wird grün angezeigt und ermöglicht Ihnen die Fortsetzung; eine falsche Antwort wird rot angezeigt und die korrekte Antwort hervorgehoben. Bei einem** **Zwei-Bildschirm** -Setup ist das Publikumsfenster interaktiv: Klicks dort registrieren die Antwort, und beide Bildschirme bleiben synchronisiert. Der Antwortstatus ist sitzungsspezifisch – er wird nicht in der `.md` Datei gespeichert.

Solange eine **Antwort eingegeben** wird, werden die Tasten im Eingabefeld anstatt über die Tastenkombinationen betätigt – andernfalls `3` würde eine Eingabe in der Antwort zu Folie 3 springen. Vier Tasten bleiben funktionsfähig: `Enter` Bestätigt die Antwort, `Page Up`/ `Page Down` blättert zur Seite (damit der Präsentationsklicker nicht ausfällt), `Esc` beendet die Präsentation wie gewohnt und `Ctrl/Cmd + W` schließt sie. Die Antwort wird auf keinem der Bildschirme angezeigt, bevor sie gegeben wird. Dies dient jedoch eher der Vorbereitung als der Geheimhaltung: Das Beamer-Fenster erhält die gesamte Präsentation, daher ist eine Fragefolie kein Ort, um etwas vor jedem zu verbergen, der Zugriff auf den Rechner hat ( *korrigiert am 22.07.2026: In diesem Absatz hieß es, die akzeptierten Antworten würden erst nach Beantwortung der Frage im Beamer-Fenster angezeigt* ).

Ein **statischer Export** zeigt die Frage ohne Interaktivität. Der **HTML-** Export hingegen funktioniert je nach Fragetyp: Multiple Choice, Richtig/Falsch, Mehrfachauswahl und Sortierung geben die Optionen als Liste aus; bei einer Frage *mit zwei Bildern* werden die beiden Bilder als normale Liste ausgegeben. Markdown Bilder werden nach der Fragekarte ausgegeben, ohne anzugeben, welche die richtige ist. Bei einer *getippten Antwort* wird nur die Frage ausgegeben, da die akzeptierten Antworten den Lösungsschlüssel *bilden. Auch* *bei Zuordnungs-*, *Lückentext-* und *Hotspot-Aufgaben* wird nur die Frage ausgegeben, da deren Inhalte noch keine HTML-Struktur aufweisen. Im **HTML-** Export wird die richtige Antwort in keinem Fall ausgegeben.

Der **LaTeX/Beamer** -Export bildet die Ausnahme und war es schon immer: Er versteht den Frageblock nicht und gibt ihn stattdessen als Code-Listing aus, sodass die gesamte Spezifikation – einschließlich der als richtig markierten Antwort – auf der Folie erscheint. Geben Sie daher niemals einen Beamer-Export eines Quiz an die Teilnehmenden weiter. *(Korrigiert am 06.09.2026: Im obigen Satz wurde behauptet, die richtige Antwort werde „in keiner Weise“ gedruckt. Dies traf auf den beschriebenen HTML-Export zu, nicht aber auf den Beamer-Export.)*

<a id="timeline-slides"></a>

### Zeitleistenfolien

Eine Zeitleistenfolie verwandelt eine Liste datumsbezogener Ereignisse in eine animierte Grafik. Wählen Sie im Typauswahlmenü „ **Zeitleiste“, geben Sie der Folie einen Titel und fügen Sie anschließend Ereignisse hinzu. Jedes Ereignis hat eine** **Markierung** (optional: Jahr oder Phase), einen **Titel** und eine optionale **Beschreibung**. Ziehen Sie den Griff, um die Reihenfolge zu ändern, und verwenden Sie die Schaltflächen, um Ereignisse hinzuzufügen oder zu entfernen. **Mit „PTES-Phasen laden“** werden die sieben Phasen des Penetration Testing Execution Standard (Voorafgaande afspraken → Rapportage) als bearbeitungsbereite Ereignisse eingefügt, wobei bereits vorhandene Ereignisse erhalten bleiben.

Über der Ereignisliste befinden sich zwei Anzeigeoptionen:

- **Layout** – *Die automatische* Anordnung ordnet die Ereignisse als horizontale Leiste an und stapelt die Karten auf zusätzliche Ebenen, wobei die Lesbarkeit erhalten bleibt; alternativ kann auch eine *horizontale* oder *vertikale* Anordnung erzwungen werden (Karten abwechselnd links/rechts).
- **Animation** – *Beim Öffnen* wird zuerst die Linie gezeichnet und anschließend die Ereignisse nacheinander darauf platziert, sobald die Folie erscheint. Die Option „ *Schritt für Schritt“* zeigt während der Präsentation mit jedem Klick ein weiteres Ereignis an (und bleibt im Publikumsfenster synchron). Bei *„Keine Animation“* wird alles auf einmal angezeigt. Ist *„Beim Öffnen“* ausgewählt,  kann die Anzeigedauer über einen Schieberegler **für die Animationsgeschwindigkeit eingestellt werden (von ca. 0,4 s bis 30 s).**

Sobald eine Zeitleiste mehr Ereignisse enthält, als in der aktuellen Ansicht lesbar dargestellt werden können – vier in der schmalen Schiebeleiste und bis zu sechs auf einer Vollfolie –, verlängert sich die Leiste selbst, anstatt die Karten zu verkleinern. Die Funktion „ **Beim Öffnen einblenden“** folgt dieser Verlängerung automatisch; **„Schritt für Schritt“** blendet die neueste Einblendung ein. Bei **„Keine Animation“** verwenden Sie ein Mausrad oder Trackpad oder ziehen Sie den dezenten Scrollindikator. Auf einem zweiten Bildschirm folgt das Publikumsfenster der gleichen Position auf der Leiste. Die Position ist nur für den Präsentationsstatus relevant und wird nicht gespeichert. Markdown Ein statischer Export enthält immer die vollständige Sequenz.

Die Kartengröße passt sich automatisch dem eingegebenen Text an: Der Renderer misst Ihren Text und wählt die größte Schriftgröße, bei der alle Markierungen, Titel und Beschreibungen vollständig dargestellt werden. Lange Titel werden in die zweite Zeile, Beschreibungen in bis zu drei Zeilen umgebrochen. Die Felder haben keine Längenbegrenzung, aber einzelne Karten können nur bis zu einer bestimmten Größe wachsen. Falls eine Karte ein Leerzeichen anzeigt `…`, kürzen Sie Titel oder Beschreibung. Das Hinzufügen von Ereignissen führt nicht mehr zu kleineren Karten. Eine Zeitleiste akzeptiert maximal 64 Ereignisse als Sicherheitsgrenze für unsichere oder versehentlich zu große Dateien.

Die Zeitleiste übernimmt das aktive Stilprofil (Akzentfarbe, Schriftarten und Folienhintergrund) und passt sich so dem Rest der Präsentation an. Ereignisse werden als normale Ereignisse gespeichert. Markdown Liste, damit die Folie in der `.md` Datei lesbar und Marp-kompatibel bleibt.

<a id="scorecard-slides"></a>

### Scorecard-Folien

Eine Scorecard zeigt bis zu **fünf Hauptkennzahlen**, jeweils mit der Kennzahl aus dem vorherigen Bericht daneben. Sie ist für einen monatlichen oder vierteljährlichen Bericht konzipiert: Die Zahl selbst liefert den Kontext, die *Veränderung* die eigentliche Neuigkeit.

Pro ausgefüllter Zahl:

- ein **Etikett** – was es ist, in einfachen Worten;
- **Nun** – die Zahl in diesem Bericht;
- **Vorheriger Bericht** – dieselbe Zahl wie beim letzten Mal. Lassen Sie das Feld **leer,** wenn keine vorherige Messung vorlag. Die Folie zeigt dann die Zahl ohne Veränderung daneben an, anstatt zu behaupten, sie sei konstant geblieben;
- eine optionale **Einheit** ("Tage", "%"), die neben der Zahl angezeigt wird;
- Eine **Richtungsangabe**: *Niedriger ist besser*, *Höher ist besser* oder *Neutral*.

Bei dem letzten Punkt lohnt es sich, innezuhalten. OciDeck Man kann nicht wissen, ob ein Anstieg eine gute Nachricht ist – mehr verfügbare Anlagen bedeuten Fortschritt bei der Bestandsaufnahme und ein Problem bei der Stilllegung. Die Richtung bestimmt also nur die **Farbe** einer Veränderung; der Pfeil selbst folgt immer den Zahlen. Ein Rückgang bleibt ein abwärts gerichteter Pfeil, egal ob er grün oder rot gefärbt ist. Wählt man *„Neutral“*, wird die Veränderung weiterhin angezeigt, nur ohne Bewertung.

Wo die Änderung keine Farbe hat, wird sie dennoch mit einem **Vorzeichen versehen** ( `+37`, `-24`), sodass die Richtung auch im Graustufendruck erhalten bleibt. Eine unveränderte Zahl bedeutet „unverändert“ und zeigt keine Null an.

Jede Figur erhält eine eigene Karte. **Die Anzahl der Figuren bestimmt das Layout**: Eine Figur füllt die Rutsche als einzelne Heldenzahl, zwei oder drei stehen nebeneinander, vier bilden einen 2×2-Block und fünf Figuren stehen in Dreiergruppen übereinander. Die Schriftgröße richtet sich nach der Karte, die jede Figur erhält. So kann eine Punktetafel mit ein oder zwei Zahlen von hinten im Raum abgelesen werden, ohne dass Sie etwas einstellen müssen.

Unterhalb der Änderungsanzeige steht auch, welche Zahl ersetzt wurde („vorher 375“). Bei einer Folie mit vielen fünfstelligen Zahlen wird diese Zeile zugunsten einer größeren Zahl weggelassen – die Änderungsanzeige darüber gibt bereits an, welche Zahl sich geändert hat.

Beschriftungen sollten kurz und prägnant sein. Eine Beschriftung bricht in die zweite Zeile um und wird dort abgeschnitten, und eine lange Abbildung mit einer Einheit daneben wird verkleinert, um auf die Karte zu passen – das Layout gibt nach, bevor etwas vom Folienrand verdrängt wird, aber ein Satz, in den eine Beschriftung gehört, liest sich trotzdem schlecht.

Die Scorecard folgt dem Stilprofil der Präsentation hinsichtlich Hintergrund, Text und Schriftarten. Kartenfarbe und die Linie am oberen Rand jeder Karte entsprechen der **Akzentfarbe** des Profils, sodass die Folie den Hausstil aufgreift, anstatt einen zweiten einzuführen. Grün und Rot bilden die bewusste Ausnahme: Sie haben eine Bedeutung und dienen nicht der Dekoration, sodass sie unabhängig von der Farbpalette des Hauses erkennbar bleiben – nach demselben Prinzip wie die Farbskala der Heatmap.

Im Editor wird eine Abbildung als kompakte Karte mit zwei Zeilen dargestellt. Die Änderung wird als farbiger Chip in der Kopfzeile angezeigt, genau wie sie auf der Folie dargestellt wird – die Auswirkung der Richtungseinstellung ist also bereits beim Tippen sichtbar. Die Reihenfolge der Abbildungen kann durch Ziehen des Griffs auf der linken Seite geändert werden, genau wie bei Aufzählungszeichen, Zeitleistenereignissen und Folien.

Die Zahlen werden als gewöhnliche Daten gespeichert. Markdown Die Tabelle sorgt dafür, dass die Folie in der `.md` Datei lesbar bleibt und ein Skript, das bereits Ihre Zahlen generiert, die Tabelle direkt schreiben kann. Die Spalten sind in [FILE_FORMAT.md §5 beschrieben.](FILE_FORMAT.md)

<a id="asset-overview-slides"></a>

### Folien zur Anlagenübersicht

Dieser bestehende Folientyp bleibt auch in älteren Präsentationen lesbar.

Eine Übersichtsfolie zeigt Ihre **Angriffsfläche** – die von außen erreichbaren Objekte – unterteilt in bis zu acht **Kategorien**: Webanwendungen, Mailserver, VPN-Endpunkte, APIs, Zertifikate, alles, woraus Ihre Infrastruktur besteht.

Eine Zeile repräsentiert eine Art, nicht ein einzelnes Objekt. Genau das ist der Punkt: Ein Scan liefert Hunderte von Hosts, und eine Folie mit deren Auflistung ist ein Anhang, den niemand liest. Pro Art werden vier Zahlen angegeben:

- **Gefunden** – wie viele es sind;
- **Verbesserungsbedarf** – wie viele Fälle weisen ein offenes Ergebnis auf?
- **Neu** — wie viele davon wurden bei diesem Scan zum ersten Mal gesehen?
- **Kein Besitzer** – wie viele haben niemanden, der sich bei ihnen verantworten kann?

Der letzte Punkt ist meist derjenige, um den es in der Besprechung eigentlich geht. Ein Objekt ohne Verantwortlichen ist kein technisches, sondern ein organisatorisches Problem: Es gibt niemanden, der es beheben kann, und oft wusste auch niemand von seiner Existenz.

Jede Kategorie wird als Balken dargestellt, wobei der Anteil der Kategorie „Verbesserungsbedarf“ eingetragen ist. Alle Balken verwenden **dieselbe Skala**, die durch die größte Kategorie auf der Folie bestimmt wird. Daher ist eine Kategorie mit drei Elementen nicht so breit wie eine Kategorie mit dreihundert Elementen. Die Summenzeile am unteren Rand wird aus den Zeilen addiert und nicht manuell eingegeben, sodass sie den Zeilenwerten nicht widersprechen kann.

OciDeck Es wird nichts gescannt – die Zahlen stammen von dem Tool, das den Bericht erstellt hat. Der Editor addiert sie während der Eingabe, sodass ein Tippfehler dort und nicht auf dem Projektor erscheint. Außerdem warnt er, wenn eine Teilmenge größer ist als die zugehörige Gesamtmenge. Er korrigiert dies **nicht** automatisch: Eine stillschweigende Korrektur würde den Fehler im generierten Tool verschleiern, und genau solche Fehler sollte ein Bericht aufdecken.

Lagerung ist ein gewöhnlicher Markdown Tabelle, damit das Tool, das Ihre Zahlen enthält, die Folie direkt schreiben kann — siehe [FILE_FORMAT.md](FILE_FORMAT.md) §5.

<a id="discovery-slides"></a>

### Entdeckungsfolien

Dieser bestehende Folientyp bleibt auch in älteren Präsentationen lesbar.

Während die Anlagenübersicht Neuzugänge *erfasst, werden diese auf einer Entdeckungsfolie* **namentlich genannt**: die wenigen Objekte, die der Scan aufgedeckt hat und die zuvor in keinem Inventar erfasst waren. Schatten-IT, eine vergessene Abnahmeumgebung, ein Zertifikat, ausgestellt von einem Team, das inzwischen aufgelöst wurde.

Pro Entdeckung geben Sie vier Dinge an:

- **Was gefunden wurde** – der Hostname oder Dienst, wie ihn der Leser erkennen wird;
- **Art** – Webanwendung, Mailserver, Zertifikat;
- **Tagelang unbemerkt** – wie lange war es erreichbar, bevor es jemandem auffiel;
- **Eigentümer** – wem es jetzt gehört, da es bekannt ist.

Die Tage sind der Sinn des Dias. „Wir haben zwölf neue Dinge gefunden“ ist ein Scan-Ergebnis und liest sich wie eine Routineangabe; „Eines davon war seit vierzehn Monaten geöffnet“ ist der Satz, der im Gedächtnis bleibt. Das Dia **beginnt also mit der längsten Belichtungszeit**, nicht mit der Anzahl, und wiederholt die Angabe in Monaten, sobald zwei Monate erreicht sind – 420 Tage sagen auf den ersten Blick nichts aus, vierzehn Monate hingegen prägen sich sofort ein.

Jede Entdeckung wird als Balken entsprechend ihrer Belichtungszeit dargestellt, alle auf **einer einheitlichen Skala**, die durch die längste Belichtungszeit bestimmt wird. Drei Tage entsprechen also nicht der Breite eines Balkens, der vierhundert Tage entspricht. Lassen Sie die Felder für unbekannte Tage leer: Bei einem ersten Scan gibt es keine Vergleichswerte, und auf dem Dia wird „unbekannt“ angezeigt, anstatt einen Balken der Länge Null darzustellen, der suggeriert, man hätte die Entdeckung sofort gemacht.

Ein leerer Besitzer wird als **„geen eigenaar“** gelesen und rot hervorgehoben. Belichtung und Besitz sind zwei separate Sachverhalte und erhalten daher zwei separate Markierungen, sodass beide auch auf einem Graustufendruck sichtbar bleiben.

Maximal sechs Entdeckungen passen auf eine Folie. Das ist Absicht: Werden mehr genannt, entsteht ein Anhang. Die sechs wichtigsten – die am längsten unbemerkten oder noch nicht identifizierten – sollten von der jeweiligen Stelle, die den Bericht erstellt hat, ausgewählt werden.

Lagerung ist ein gewöhnlicher Markdown Tabelle, genau wie die Anlagenübersicht — siehe [FILE_FORMAT.md](FILE_FORMAT.md) §5.

<a id="actions-and-decisions"></a>

### Handlungen und Entscheidungen

Es gibt keinen separaten Folientyp dafür. Früher gab es einen, aber das war ein Fehler: Es war eine Tabelle mit festen Spalten, über die ein Formular gelegt wurde. Man bearbeitete also eine Tabelle, ohne deren Vorteile nutzen zu können. Verwenden Sie stattdessen eine **Tabellenfolie**.

Die Funktion *„Aktionen und Entscheidungen“* ist eine **Tabellenfolie**: Fügen Sie die benötigten Spalten hinzu (Aktion, Verantwortlicher, Frist, Status, falls zutreffend), und eine Tabelle kann abgelaufene Fristen für Sie markieren – siehe [Tabellen](#tables). Im Vergleich zum alten Typ erhalten Sie alle Vorteile der Tabelle: Sie können einen Block direkt aus einer Tabellenkalkulation einfügen, Spalten nach Bedarf hinzufügen und entfernen sowie Zellen während der Präsentation bearbeiten.

Eine Datei, die noch den alten `actions` Typ aufweist, öffnet sich unverändert und wird zu einer gewöhnlichen Tabelle; nichts wird konvertiert und nichts geht verloren.

<a id="video-slides"></a>

### Video-Folien

Eine Video-Diashow spielt einen Ausschnitt aus einem **lokale Datei** oder wenn Sie aktivieren **Online-Medien** In *Einstellungen → Sicherheit* (Sicherheit), von einem **Online-Quelle**: Fügen Sie eine direkte `http(s)` Link zu einem `.mp4`/`.mov`oder ein **YouTube/Vimeo** Hier können Sie den offiziellen Player einbetten. Bildfelder akzeptieren Online-URLs auf die gleiche Weise. Online-Medien sind aus Datenschutzgründen standardmäßig deaktiviert. Solange Sie diese Funktion nicht aktivieren, wird in einer Online-Folie ein Platzhalter mit der URL angezeigt, anstatt Inhalte zu laden. Beim Export wird eine Online-Quelle als anklickbarer Link dargestellt.

Der Platzhalter gibt nun den Grund für die fehlende Wiedergabe an und bietet – während der Bearbeitung – eine direkte Lösung. Ist die **Online-Medien-** Einstellung deaktiviert, wird dies angezeigt und eine Schaltfläche **„In Einstellungen aktivieren“ eingeblendet, die direkt zu** *„Einstellungen“ → „Sicherheit“* führt . Diese Schaltfläche ist nur in der Editor-Vorschau sichtbar, nicht im Presenter, in der Folienleiste oder beim Export, da die Einstellung dort nicht zugänglich ist. In der **Webversion** erklärt der Platzhalter, dass der Browser externe Medien unabhängig von der Einstellung blockiert (öffnen Sie die Präsentation in der App, um dies zu sehen). Ist die Einstellung aktiviert, die Quell-URL jedoch von der Sicherheitsprüfung abgelehnt worden, wird dies ebenfalls angezeigt.

Wenn ein eingebettetes Video nicht abgespielt wird, **zeigt die Folie nun den Grund an,** anstatt ein leeres Rechteck anzuzeigen: Der Eigentümer hat das Einbetten deaktiviert (mit Abstand der häufigste Grund – der Clip kann nur direkt auf YouTube/Vimeo angesehen werden), das Video wurde entfernt oder ist privat, der Link ist ungültig oder es besteht keine Verbindung zur Quelle. Solange ein funktionierendes eingebettetes Video noch lädt, wird ein kleiner Ladekreis angezeigt, sodass ein langsames Laden nicht mehr fälschlicherweise als Fehler interpretiert wird.

**Untertitel.** Bei einem Video, das von einer lokalen Datei stammt, können Sie eine Untertiteldatei anhängen (`.vtt` oder `.srt`) via **Ondertitels toevoegen…** im Videoeditor. Die Datei wird neben dem Video in den Projektordner importiert und bleibt mit der Präsentation erhalten – egal ob beim Speichern unter, Verpacken, Erstellen eines Dossiers, Herunterladen eines Bundles oder Kopieren der Folie in eine andere Präsentation. Untertitel werden standardmäßig im Referenten- und im Publikumsdisplay angezeigt; über die Untertitel-Schaltfläche in den Hover-Steuerelementen des Players können sie für jede Folie einzeln deaktiviert werden. Sie werden als Standard-HTML gespeichert (`<track>` innen `<video>`), sodass exportiertes Marp-HTML die Untertitel auch in jedem Browser anzeigt – OciDeck wird nicht benötigt. Vorerst eine Datei pro Folie; YouTube und Vimeo behalten die Untertitel in ihrem eigenen Player bei.

Ein **YouTube-** Einbettungsvideo wird ausschließlich auf dieser Plattform abgespielt `youtube-nocookie.com`: Der Player lädt kein Skript von der YouTube-Mediaserver-Seite `youtube.com`, und das „Auf YouTube ansehen“-Logo im Player wird nicht angezeigt, sondern ignoriert. So kann ein versehentlicher Klick während einer Präsentation Ihre Folie nicht durch die YouTube-Seite ersetzen. Das Einbettungsvideo ist dadurch jedoch nicht unsichtbar – YouTube erkennt weiterhin die Videoanfrage, und das Bild stammt nach wie vor von den Medienservern. Siehe [PRIVACY.md](PRIVACY.md#what-leaves-your-device--and-only-when-you-ask). *(Dies wurde am 22.07.2026 korrigiert; zuvor lud der Player ein Skript von der YouTube-Mediaserver-Seite `youtube.com` und wurde dort ausgeführt.)*


<a id="organising-the-slide-list"></a>

## Organisation der Folienliste

Die Leiste auf der linken Seite listet jede Folie als Miniaturansicht auf.

- **Öffnen Sie die Vollbildübersicht** mit der Rasterschaltfläche neben **„Folien“**. Dort werden die erstellten Folien in einem responsiven Raster angezeigt, sodass eine Fortsetzungsseite, die OciDeck Nur für Präsentationen oder den Export erstellte Folien werden nie als zusätzliche Folie zum Neuanordnen angezeigt. Klicken Sie auf eine Folie, um sie auszuwählen, doppelklicken Sie, um zu dieser Folie zurückzukehren, oder ziehen Sie ihren Griff an eine neue Position. **Mit einem Klick bei gedrückter Umschalttaste** wird ein Bereich ausgewählt, und **mit einem Klick bei gedrückter Strg-/Befehlstaste** wird eine Folie hinzugefügt oder entfernt; eine Mehrfachauswahl wird als ein Block verschoben. Die Funktionen **„Rückgängig“** und **„Wiederherstellen“** sind direkt in der Übersicht verfügbar.
- **Verwenden Sie die Übersicht ohne Mauszeiger** mit den Pfeiltasten `Home`. `End` Halten Sie **die Umschalttaste** gedrückt und drücken Sie eine Pfeiltaste, um einen Bereich zu erweitern. **Strg/Cmd+A** wählt alle Folien aus. **Strg/Cmd+Pfeiltaste** verschiebt die ausgewählte Folie oder den ausgewählten Block (nach oben/unten verschiebt sie eine Zeile im Raster), `Ctrl/Cmd+Z` macht Aktionen rückgängig und `Ctrl/Cmd+Shift+Z` stellt sie wieder her. Die Pfeiltaste `Esc` schließt die Übersicht. Abgeschlossene und spielbare Präsentationen können dort weiterhin eingesehen werden, die Reihenfolge ist jedoch schreibgeschützt.
- **Vergrößern Sie die Übersicht** mit den Lupensymbolen in der Titelleiste `Ctrl/Cmd +` oder scrollen Sie im Raster nach links oder rechts; `−` die Ansicht kehrt zur Standardgröße zurück. Beim Vergrößern werden weniger, aber größere Kacheln angezeigt – hilfreich, wenn die Miniaturansichten zu klein zum Lesen sind – und die gewählte Größe wird für die nächste Übersicht gespeichert. Dies funktioniert auch bei schreibgeschützten Präsentationen: Das Vergrößern ändert nur, was Sie sehen, nicht die Präsentation selbst. `Ctrl` `Ctrl/Cmd+0`
- **Klicken Sie auf** eine Folie, um sie auszuwählen. Halten Sie **die Umschalttaste** gedrückt, um einen Bereich auszuwählen, oder **drücken Sie Strg/Cmd,** um einzelne Folien hinzuzufügen oder zu entfernen; **Strg/Cmd+A** wählt alle Folien aus.
- **Die Reihenfolge lässt sich** durch Ziehen am Ziehpunkt einer Miniaturansicht ändern. Sind mehrere Folien ausgewählt, verschiebt das Ziehen einer beliebigen Folie die **gesamte Auswahl** als einen Block (die Reihenfolge bleibt erhalten); eine verstreute Auswahl wird am Ablagepunkt zusammengeführt. Die Auswahl folgt der neuen Position.
- **Mit den Schaltflächen unter der Liste können Sie Folien hinzufügen, einfügen, suchen oder importieren**. Neue Folien werden **direkt nach der aktuellen Folie** eingefügt, nicht am Ende, sodass sie sich an Ihrer aktuellen Arbeitsposition befinden. Aktionen zur Stapelverarbeitung (Löschen, Überspringen, In eine andere Präsentation kopieren) gelten für die gesamte Auswahl.

<a id="copy-selected-slides-to-another-presentation"></a>

### Ausgewählte Folien in eine andere Präsentation kopieren

1. Öffnen Sie die Quell- und Zielpräsentationen in separaten Ordnern. OciDeck Tabs.
2. Halten Sie im Quellcode-Tab **die Befehlstaste** gedrückt. macOS oder **Strg** an Windows Und Linux Klicken Sie auf die Miniaturansichten der gewünschten Folien. Halten Sie **die Umschalttaste** gedrückt und klicken Sie, um einen zusammenhängenden Bereich auszuwählen.
3. Wählen Sie in der Aktionsleiste oberhalb der Folienliste die Option „ **In andere Präsentation kopieren“** und anschließend die Zielpräsentation aus.

OciDeck Fügt bearbeitbare Kopien in der Reihenfolge hinzu, in der sie in der Quellpräsentation erscheinen. Der Ziel-Tab öffnet sich mit der ersten kopierten Folie.

<a id="images-and-media-travel-with-the-presentation"></a>

## Bilder und Medien begleiten die Präsentation

Sie können nicht davon ausgehen, dass der Empfänger Ihrer Präsentation über dieselben Laufwerke, Netzwerkfreigaben oder Berechtigungen verfügt wie Sie. Daher sollten Sie beim Einfügen von Bildern, Videos oder Audiodateien – sei es über die Dateiauswahl, per Einfügen, per Drag & Drop in die App oder aus der Bildbibliothek – stets die entsprechenden Sicherheitseinstellungen beachten. OciDeck **kopiert** es in den eigenen Ordner der Präsentation, anstatt auf den Speicherort zu verweisen, an dem es sich gerade befindet.

Wenn die Präsentation noch nicht gespeichert wurde, existiert kein solcher Ordner. Die Kopie wird daher in einem temporären Zwischenspeicher mit demselben Layout abgelegt; beim Speichern wird sie an ihren endgültigen Speicherort verschoben. In jedem Fall ist die Datei ab dem Einfügen geschützt: Das spätere Verschieben oder Umbenennen des Originals führt nicht mehr zu Beschädigungen der Folien.

Ein Bild, das Sie selbst in einen Rich-Text-Bereich eingefügt haben ( `![…](…)` siehe *Aufzählungszeichen und Listen* ), zählt überall dort, wo in diesem Leitfaden Bilder erwähnt werden, als eines der Folienbilder: Es wird beim Speichern in den Präsentationsordner kopiert, in ein `.ocideck` Paket gepackt, in den gemeinsam genutzten Assets eines Git-Repositorys gespeichert, für den PDF-/PPTX-Export vorgeladen, vom Qualitätspanel gemeldet, wenn es fehlt oder außerhalb der Präsentation liegt, von der Bildbibliothek als Verwendung gezählt, beim Bereinigen von Duplikaten neu referenziert und beim Übertragen der Folie aus einer anderen Präsentation als absolutes Bild festgelegt. *Hinzugefügt am 22.07.2026: Bis dahin berücksichtigten alle diese Funktionen nur die Bildfelder, sodass ein Bild, das ausschließlich im Text vorhanden war, von jeder einzelnen übersprungen wurde.*

Neben dem Dateipfad im Editor zeigt ein **Symbol** an, was beim Weitergeben der Präsentation geschieht. Bei Inhalten, die einfach weitergeleitet werden, bleibt es stumm, andernfalls wird eine Meldung angezeigt:

| Abzeichen | Was es bedeutet |
| --- | --- |
| **Noch nicht gespeichert** | Kopiert und gesichert; die Datei landet nach dem Speichern automatisch im Präsentationsordner. Kein Problem. |
| **Außerhalb der Präsentation** | Die Datei befindet sich außerhalb des Präsentationsordners und wird *nicht* mit diesem übertragen. Speichern Sie die Datei, um eine Kopie zu erstellen. |
| **Aus dem Internet** | Die Datei befindet sich online und ist nicht Teil der Präsentation. Ohne Internetverbindung oder bei Verlust der Quelle ist sie unwiederbringlich verloren. |
| **Nur in dieser Sitzung** | Nur für die Webversion: Die Datei befindet sich im Browserspeicher und ist nach dem Neuladen der Seite nicht mehr vorhanden. |

Das Symbol zeigt die aktuelle Folie an. Im Qualitätspanel wird für eine Gesamtübersicht der Präsentation jede Ressource aufgelistet, die sich außerhalb der Präsentation befindet, sowie Dateien, die vollständig fehlen.

Wenn eine Folie ihr Bild nicht anzeigen kann, gibt der Platzhalter den Grund dafür an – *Datei nicht gefunden*, *Außerhalb der Präsentation*, *Nach dem Neuladen nicht mehr vorhanden* – anstatt ein anonymes graues Feld anzuzeigen.

<a id="image-library"></a>

## Bildbibliothek

Bildfelder öffnen eine Bibliothek mit allen Bildern aus den Präsentationsverzeichnissen, inklusive Raster- und Coverflow-Ansicht, Suchfunktion und Vorschau. Pro Bild lassen sich eine **Bildunterschrift** (Quellenangabe, die auf der Folie angezeigt wird) und eine durchsuchbare **Beschreibung** – Ihre Schlagwörter – speichern. Die Suchfunktion gleicht Dateinamen und Beschreibungen ab.

Klicken Sie im rechten Vorschaufenster auf die Schaltfläche „Erweitern“ neben dem ausgewählten Bild, um es im Vollbildmodus anzuzeigen. Scrollen Sie oder verwenden Sie die Pfeiltasten, um durch die gefilterten Bilder zu blättern. Wenn Sie die Ansicht schließen, gelangen Sie zurück zur Bibliothek mit dem aktuell ausgewählten Bild.

Sie können die Bibliothek auch **ohne geöffnete Präsentation** direkt vom Startbildschirm aus öffnen: Sobald Sie einen oder mehrere Bibliotheksordner konfiguriert haben, erscheint dort die Schaltfläche **„Bilder verwalten“** (nur auf dem Desktop ). In diesem Modus läuft die Bibliothek im **Verwaltungsmodus – es gibt keine Folie,** *für die* ein Bild ausgewählt werden kann , daher sind die Aktionen *„Auswählen* “ und *„Durchsuchen“* nicht verfügbar. Es bleiben nur die Wartungsaktionen übrig: Duplikate entfernen und Bilder löschen. Die Bibliothek durchsucht Ihre konfigurierten Bibliotheksordner, sodass Sie diese zwischen den Aufträgen aufräumen können, ohne vorher eine temporäre Präsentation öffnen zu müssen. Bereits geöffnete Präsentationen in anderen Tabs bleiben erhalten, sodass beim Aufräumen keine Verweise beschädigt werden. *(Hinzugefügt am 02.08.2026.)*

Unterstützte Formate sind PNG, JPEG, **GIF (auch animiert)**, BMP, WebP und **SVG-Vektorgrafiken**. SVG-Dateien werden beim Import analysiert und bereinigt: Skripte, Ereignisbehandler, Animationen und externe Daten-URLs werden entfernt, bevor das Bild in die Präsentation oder Bibliothek eingefügt wird. SVG-Dateien bleiben in Vorschau, Präsentation und Export gestochen scharf; daher werden die für Rastergrafiken üblichen Steuerelemente zum Drehen und Zuschneiden nicht angezeigt. Animierte GIFs (und animierte WebP-Dateien) werden in der Vorschau, Präsentation und im Zuschauerfenster wiedergegeben. Sehr große Bilder werden zum Schutz des Speicherplatzes auf eine begrenzte Größe reduziert; Bilder innerhalb dieser Grenze – was praktisch alle Animationen abdeckt – werden in nativer Auflösung wiedergegeben. Der PDF/PPTX-Export erfasst ein Einzelbild.

- **Filtert ungetaggte Bilder** – der Label-Schalter neben dem Suchfeld zeigt nur Bilder an, die noch keine Beschreibung/Tags haben, sodass Sie auf einen Blick sehen können, welche noch Aufmerksamkeit benötigen.
- **Automatische Tag-Verschlagwortung mit KI** – Wenn das optionale KI-Backend aktiviert ist, durchläuft eine Schaltfläche für die automatische Tag-Verschlagwortung alle Bilder ohne **Tags**, fragt ein lokales Bilderkennungsmodell nach einigen durchsuchbaren Schlagwörtern in Ihrer Benutzeroberflächensprache und speichert diese im Beschreibungs-Sidecar, sodass das Bild auffindbar wird. Es werden nur leere Beschreibungen befüllt – ein von Ihnen (oder einem vorherigen Durchlauf) hinzugefügtes Tag wird niemals überschrieben – und eine **Ongedaan-Maken** -Aktion löscht genau die Tags, die der Durchlauf hinzugefügt hat, sodass ein fehlerhafter Massenverarbeitungsdurchlauf vollständig rückgängig gemacht werden kann.
- **Duplikate entfernen** – die Schaltfläche in der Fußzeile findet byteidentische Bilder anhand der MD5-Prüfsumme. Pro Gruppe wird eine Datei beibehalten (vorzugsweise die in den Folien verwendete, dann die älteste). Tags und Beschriftungen der Kopien werden in diese Datei integriert, jede Folie, die auf eine Kopie verweist, wird auf die beibehaltene Datei umgeleitet, und die Kopien werden gelöscht – nach einer Bestätigung, die den genauen Ablauf erläutert. Verweise werden in **allen geöffneten Präsentationen und Dokument-Tabs** aktualisiert, einschließlich ungespeicherter Änderungen in diesen Tabs, in gespeicherten lokalen Designlogos und in `.md` Präsentationen, die auf der Festplatte in den Suchverzeichnissen gefunden werden. Dadurch hinterlässt die Bereinigung keinen Tab oder kein Stilprofil, das auf die entfernte Kopie verweist, und auch nicht geöffnete Präsentationen funktionieren weiterhin.
- **Beim Löschen eines Bildes** wird eine Warnung ausgegeben, wenn es noch verwendet wird – in geöffneten Präsentationen (pro Folie) und in Präsentationen auf der Festplatte, die derzeit nicht geöffnet sind (pro Datei, gekennzeichnet als „nicht geöffnet“).

<a id="per-slide-options"></a>

## Optionen pro Folie

Unterhalb jedes Editors können Sie Folgendes einstellen:

- **Automatischer Filmvorschub** nach N Sekunden.
- **TLP dieser Folie** – eine Ampelprotokollebene (siehe unten).
- **Logo** und **Fußzeile** auf dieser Folie ein-/ausblenden.
- **Tabelle während der Präsentation bearbeitbar** (nur Tabellenfolien) – standardmäßig deaktiviert; wenn aktiviert, kann die Tabelle live während einer Präsentation geändert werden.
- **Sprechernotizen** – ausklappbarer gelber Block am unteren Rand des Editors (gespeichert im Marp) Markdown (und im PPTX-Export enthalten). Verwenden Sie die Schaltfläche „Verwerfen“ in der Kopfzeile, um das Feld zu leeren; mit „Rückgängig“ werden die gelöschten Sprechernotizen wiederhergestellt.
- **Benutzernotizen** – ausklappbarer blauer Block unterhalb der Sprechernotizen (gespeichert in einem separaten Ordner, nicht im Hauptfenster). Markdown Verwenden Sie die Schaltfläche „Verwerfen“ in der Kopfzeile, um die Notizen für diese Folie zu entfernen. Folien mit Benutzernotizen werden in der Folienliste mit einem blauen Symbol auf dem Vorschaubild gekennzeichnet.

Beide Notizblöcke **sind auf Folien ohne Notizen standardmäßig ausgeblendet und auf Folien mit Notizen standardmäßig ausgeblendet** – der Block ist also genau dann geöffnet, wenn etwas zu lesen ist. Das manuelle Ein- und Ausblenden bleibt erhalten, solange Sie sich auf der jeweiligen Folie (und auf dieser Seite einer mehrseitigen Rich-Text-Folie) befinden; beim Wechsel zu einer anderen Folie wird die Frage für diese Folie erneut angezeigt.
- Ein optionaler **Audioanschluss**.

<a id="style-from-a-slide-onward-2996"></a>

### Stil ab einer Folie (#2996)

Verwenden Sie **ab dieser Folie** oberhalb des Folieneditors die Option zum Auswählen eines Stilprofils. Jede Auswahl gilt **von der aktiven Folie bis zum Ende** und ersetzt alle späteren Stilwechsel. Um erneut zu wechseln, wählen Sie einen Stil auf der nachfolgenden Folie aus. Wählen Sie *„Präsentationsstil“*, um den Standardstil der Präsentation ab der aktiven Folie zu verwenden. Das Steuerelement zeigt den aktuellen Stil an. Wenn dieser auf einer vorherigen Folie festgelegt wurde, zeigt die QuickInfo die Foliennummer an. Die Folie, die den Wechsel einleitet, ist mit einem Symbol gekennzeichnet. Miniaturansichten, die Übersicht, das Referentenfenster, das Publikumsfenster und jeder Export zeigen den Wechsel an und übernehmen ihn. Markdown Es wird als `<!-- ocideck_style: <profile name> -->` Kommentar weitergegeben, den andere Marp-Tools stillschweigend ignorieren. Eine Markierung, die ein hier nicht existierendes Profil benennt, wird im Präsentationsstil gerendert – niemals ein Fehler, niemals verlorener Text.

Die Auswahl des Präsentationsstils in *den Präsentationseigenschaften* ändert nur den *Standardstil*: Folien unter einem Schalter behalten ihren Stil, und im Dialogfeld wird die Anzahl der betroffenen Folien angezeigt. Um die gesamte Präsentation dennoch zu vereinheitlichen, aktivieren Sie „ *Auf alle Folien anwenden“* – ein Schritt, der rückgängig gemacht werden kann, das ausgewählte Profil festlegt und die Schalter dieser Präsentation entfernt (#3143).

<a id="importing-openkat-reports-desktop"></a>

## Importieren OpenKAT Berichte (Desktop)

*(Geändert 2026-08-03, #1158: OpenKAT Es handelt sich nun um eine eigenständige Integration mit eigenem Schalter auf der Registerkarte „Integrationen“. Bis dahin nutzte es den einzigen Schalter des Importeren-Moduls.)*

OpenKAT ist eine Integration: **Installationen → Integraties**, standardmäßig deaktiviert. Auf der Registerkarte „Integrationen“ verfügt jede Verbindung über einen eigenen Ein-/Ausschalter (plus eine Steuerung *„Alles inschakelen* / *Alles uitschakelen* “ für alle gleichzeitig). Schalten OpenKAT an und unter dem Schalter erscheinen zwei Blöcke: **Vanuit een map** (Ordnerimport) und **Vanuit een OpenKAT-Server** (Live-Verbindung zu einer oder mehreren Rocky-Installationen). Der Ordnerimport liest nur den ausgewählten Ordner – der Inhalt wird weder verändert noch irgendwohin übertragen.

Die Registerkarte „Integrationen“ listet alle Integrationen auf, die Ihre Plattform unterstützt. Im Web OpenKAT Die Karte bleibt sichtbar, ist aber deaktiviert – Ordnerauswahl und OS-Schlüsselbund existieren nur auf dem Desktop – mit dem Hinweis, dass die Verbindung nur in der Desktop-Version funktioniert.

Umschalten OpenKAT Ein späteres Deaktivieren entfernt den Einstiegspunkt nicht, solange ein Berichtsordner eingerichtet **oder mindestens ein Server verbunden ist**: ein bestehender OpenKAT Die Präsentation kann weiterhin aktualisiert oder sicher als neuer Bericht erstellt werden. Was entfällt, ist der Menüpunkt für Benutzer, die nie Daten importieren.

<a id="from-a-folder"></a>

#### Aus einem Ordner

Es gibt drei Möglichkeiten, die gleiche Desktop-Route zu starten: **Rapportages controleren…** auf der Registerkarte Integrationen, **OpenKAT-rapport maken…** auf dem Startbildschirm und dem Menüpunkt. Wählen Sie zuerst den Berichtsordner aus (oder verwenden Sie ihn wieder). OciDeck Es wird geprüft, ob die Datei schreibgeschützt ist – es dürfen also keine Änderungen oder Sendungen im Ordner vorgenommen werden – und anschließend ein kurzer Assistent geöffnet. Dieser Startbildschirm wird angezeigt, wenn keine Präsentation geöffnet ist, was häufig der Fall ist, wenn man mit dem Export der gestrigen Präsentation beginnt.

Der Assistent stellt zunächst eine Frage und leitet daraus das Berichtslayout ab:

| Frage | Was Sie als Nächstes wählen |
| --- | --- |
| **Welche Organisationen haben Probleme?** | Die frühere Messung (die neueste ist die aktuelle); optional die Organisationen, Sprache und Titel. |
| **Was ist los mit einer Organisation?** | Die Organisation und ihre vorherige Messung (die neueste ist die aktuelle); optional Sprache und Titel. |
| **Welche Systeme sind für einen CVE geeignet?** | Eine in den Berichten gefundene CVE; optional Sprache und Titel. |
| **Ist die Sitzung tatsächlich abgeschlossen?** | Es sind keine weiteren Angaben erforderlich; Sprache und Titel bleiben optional. |

Die nebeneinanderliegende Vorschau und Überprüfung zeigen das ausgewählte Szenario und die Fakten. OciDeck Tatsächlich gefunden. Warnmeldungen in der Überprüfung identifizieren die betroffene Organisation; eine veraltete Messung zeigt auch ihr Alter und das konfigurierte Aktualitätslimit an. Eine Frage ist nicht verfügbar, sondern wird nicht nur vermutet, wenn die entsprechenden Belege fehlen: Für einen Vergleich werden zwei Messungen benötigt, und die CVE-Frage benötigt zuverlässige CVE-Referenzen, die explizit von der Quelle angegeben werden. OpenKAT Adapter deklarieren derzeit **keine** CVE-Zuverlässigkeit. Daher kann die CVE-Karte korrekterweise nicht verfügbar bleiben, selbst wenn ein Export Werte enthält, die wie CVE-IDs aussehen.

Mit einem OpenKAT Beim Öffnen des Berichts fragt der Assistent zunächst, ob **der vorhandene Bericht aktualisiert** oder **ein neuer Bericht erstellt werden** soll. Durch Aktualisieren werden nur bereits erstellte Berichte aktualisiert. OpenKAT Die Ansichten und Folien, die Sie manuell hinzugefügt haben, bleiben erhalten; beim Erstellen eines neuen Berichts wird ein neuer Tab geöffnet. OciDeck Überprüft die unveränderten Originale, bevor sie ersetzt werden. Wenn eine ältere Präsentation oder eine Folie kopiert und in einer anderen Anwendung bearbeitet wurde. Markdown Das Tool kann nicht mehr nachweisen, welcher Block das generierte Original ist. Die Aktualisierung wird abgebrochen und die Option „ **Als nieuw rapport maken** “ angeboten; die bestehende Präsentation bleibt unverändert. Schlägt der Build fehl, bleiben die Einstellungen erhalten, und der Assistent bietet **„Opnieuw proberen“**, **„Keuzes wijzigen…“** und den Importbericht an, anstatt Sie zum Anfang zurückzuleiten. Der resultierende Bericht ist eine normale Präsentation mit denselben Ansichtsbeschränkungen wie unten beschrieben, sodass große Datenquellen lesbar bleiben. Die meisten Übersichtsfolien enthalten alle in die Präsentation integrierten Zeilen und zeigen nur eine Auswahl an. Lebenszyklus-, CVE- und Überwachungstabellen verhalten sich bewusst anders: Die Präsentation enthält maximal die konfigurierte Anzahl an Zeilen sowie einen sichtbaren Hinweis darauf, dass Ergebnisse ausgelassen wurden. OpenKAT Das Quellverzeichnis bleibt vollständig und unverändert; Markdown und die Exporte enthalten nur die Berichtsdaten, die tatsächlich für ihre Zielgruppe erstellt wurden.

Bei der Managementfrage zeigt ein Portfolio mit mehreren Organisationen zunächst, wo Handlungsbedarf besteht, dann die Veränderungen und die Details. Die Tabelle **„Deze organisaties vragen aandacht“ (Hierarchische Fragen zu** Organisationen) ist transparent nach kritischen Befunden, schwerwiegenden Befunden und den von diesen Befunden betroffenen Systemen geordnet. Organisationen ohne diese Kriterien werden nicht berücksichtigt; wenn keine dieser Kategorien erfüllt ist, wird dies auf der Folie direkt angegeben. In einem niederländischen Bericht sind die Begriffe für Schweregrad, Befund und Kontrollmaßnahmen ebenfalls niederländisch.

| Gleiten | Was es aussagt |
| --- | --- |
| Diese Organisatoren sind unentschlossen | Organisationen nach kritischen Befunden, hohen Befunden und anfälligen Systemen geordnet. Bei einer Organisation fehlen diese Angaben. |
| Wat dit rapport zegt | Die Schlussfolgerung in Worten („42 meer middelzware bevindingen“) und besser/schlechter/gemischt. Sie erscheint nur, wenn die Messungen nachweislich vergleichbar sind; ein erster Bericht enthält keine Veränderungsmeldung. |
| Kerncijfers | Eine Übersicht: Jede Schweregradstufe und die Anzahl der gefährdeten Systeme, daneben die jeweilige Kategorie, wobei die Veränderung farblich dargestellt wird. |
| Verloop over de tijd | Eine Linie pro Schweregradstufe über alle Messdaten hinweg. Bei einer einzelnen Messung bleibt es ein Balkendiagramm der aktuellen Verteilung. Wenn die Messabdeckung nicht vergleichbar ist, weist diese Folie selbst darauf hin, dass die Reihe nicht als Trend interpretiert werden sollte; es wird keine separate Warnfolie hinzugefügt. |
| Wasser im Bild ist | Das Inventar – Systeme, Hostnamen, IPv4/IPv6, Suchtypen. Es wird getrennt von den farbigen Zahlen dargestellt, denn mehr sichtbare Systeme sind keine schlechte Nachricht. |
| Ernst per organisatie | Eine Heatmap, eine Zeile pro Organisation, die die vollständige Schweregradverteilung hinter dem Aufmerksamkeitsranking zeigt. |
| Meest voorkomende bevindingen | Die Befundtypen, beginnend mit den schlimmsten, mit Angabe, wie viele seit der vorherigen Messung neu hinzugekommen sind. |
| Wat OpenKAT aanraadt | Die Empfehlung OpenKAT selbst gibt die wichtigsten Themen unter jeweils einer Überschrift wieder. |
| Langst openstaande bevindingen | Älteste zuerst, nach Schweregrad und Dauer der Bearbeitung – gezählt nach dem Meldedatum, nicht nach der heutigen Uhrzeit, sodass die Darstellung auch in sechs Monaten noch die gleichen Zahlen anzeigt. |
| Beveilingscontroles | Pro Kontrolle: die Anzahl der konformen Fälle, die ermittelte Gesamtzahl und der daraus resultierende Anteil. Die Folie fehlt, wenn die Datenquelle keinen verwertbaren Nenner aufweist. |

Anschließend, pro Organisation: eine Abschnittsfolie, ihre eigene Scorecard, ihre eigene Trendlinie (ab der zweiten Messung), die Systeme mit den meisten Erkenntnissen und die Systeme, die sich verbessert haben.

Eine Folie ohne Inhalt wird weggelassen, anstatt sie leer anzuzeigen: keine Heatmap für eine einzelne Organisation, keine Empfehlungsfolie, wenn die Quelle keine Empfehlungen enthält, keine Trendlinie durch einen einzelnen Punkt. Und es wird nichts zusätzlich zur Messung erfunden – kein fiktiver Gesamtrisiko-Score und keine Zielbereiche unter dem Kontrolldiagramm, denn welcher Prozentsatz als ausreichend gilt, ist nicht etwas OpenKAT Die Importfunktion ist transparent und gibt genau an, was sie bewirkt hat. Die Meldung zählt die geladenen und die übersprungenen Dateien (Duplikate, nicht erkannte oder ungültige Dateien sowie Dateien, die die maximale Größe überschreiten; der Ordner stammt von außerhalb und wird daher innerhalb seiner Grenzen gelesen). Nur für Desktop-Computer: Der Import liest einen Ordner von der Festplatte.

<a id="from-an-openkat-server"></a>

#### Von einem OpenKAT Server

*(Hinzugefügt am 05.08.2026: Live-Rocky-Verbindung, Mehrfachinstallation.)*

Auf dem Desktop können Sie einen oder mehrere anschließen OpenKAT Umgebungen (z. B. Produktion und Abnahme). **Server toevoegen…** öffnet einen kurzen Assistenten: Anzeigename, Rocky-Basis-URL, optionaler Eigen-Netzwerk -Schalter *(LAN).* OpenKAT läuft in Ihrem privaten Netzwerk (HTTP und private Adressen sind nur mit aktiviertem Schalter zulässig; andernfalls ist HTTPS erforderlich) und ein API-Token von Ihrem OpenKAT Administrator. Das Token wird im Betriebssystem-Schlüsselbund dieses Geräts gespeichert – nicht in der Präsentation oder in den App-Einstellungen. Sie testen die Verbindung vor dem Speichern; jeder gespeicherte Server wird als Karte mit den Optionen **„Testen“**, **„Bewerken“** und **„Verwijderen“** angezeigt.

**Serverbericht…** (Integrationen, Menü oder Befehlspalette) führt Sie durch die Auswahl eines Servers, einer Organisation und eines aggregierten Organisationsberichts – genau die gleiche Berichtsstruktur, die der Ordnerimport erwartet. Die öffentliche REST-API von Rocky listet Organisationen und Berichte auf, stellt aber nicht immer den vollständigen JSON-Envelope bereit. OciDeck Daher wird der Berichtsinhalt auf die gleiche Weise wie bei einem manuellen Export abgerufen **:** Exportieren Sie den ausgewählten Bericht als JSON in OpenKAT Wählen Sie anschließend im Dialogfeld die entsprechende JSON-Datei oder einen Ordner mit Exporten aus. Falls Ihre Rocky-Version dies bereits anbietet `GET /api/v1/report/{id}/json/`, OciDeck Das System versucht dies zuerst und überspringt den manuellen Schritt, wenn es erfolgreich ist. Es gibt keine Rezeptplanung, keinen direkten Zugriff auf Octopoes oder Bytes und keine versteckte Sitzungsanmeldung. Jeder Durchlauf verwendet genau einen Server; die „aktive“ Installation wird nicht im Hintergrund gewechselt.

Es werden zwei Exportformen unterschieden, die beide OpenKAT Heute schreibt: der **Organisationsbericht** (eine flache Zusammenfassung der gesamten Organisation) und der Export **der Berichte pro Anlage** (nach Berichtstyp und dann nach Objekt sortiert). In der Ansicht pro Anlage befinden sich die Ergebnisse in den Unterberichten – `findings-report` diese sind normalerweise leer –, aus denen sie gelesen werden. Dateien, die nicht OpenKAT Berichte werden übersprungen und im Importprotokoll benannt, anstatt nur teilweise importiert zu werden.

Das Datum des Snapshots stammt aus dem Export selbst, wo es eine Eins ( `created_at`) enthält, ansonsten aus dem Dateinamenstempel. OpenKAT Verwendet Klammern ( `<organisation>_20260319200604.json`), ansonsten ab dem Änderungsdatum der Datei. Niemals ab „jetzt“: Beim erneuten Importieren desselben Ordners muss dieselbe Darstellung entstehen, andernfalls wird die Trendlinie zu einem Diagramm, das die Häufigkeit des Importierens anzeigt.

<a id="headless-reporting-api-and-wizard"></a>

#### Headless-Reporting-API und Assistent

Derselbe kanonische OpenKAT Fakten können von einem anderen Dart-Aufrufer an eine **Headless** -Reporting-API übergeben werden. Diese benötigt eine stabile Szenario-ID, den Portfolio- oder Organisationsbereich, Stichtage, optional eine CVE-ID, die Sprache Niederländisch oder Englisch, einen Titel und die zugehörige Richtlinie. Sie gibt einen normalen Wert zurück. OciDeck Die Präsentation enthält die Messwerte, Quellcode-Informationen und protokollierte Warnungen oder Fehler; es wird kein Berichtsdateiformat erstellt. Der Desktop-Assistent ist ein separates Frontend: Er bereitet einen lokalen Ordner vor, stellt vier verständliche Startfragen und fragt dann: **„Welch rapport beantwoordt uw vraag?“** Die Engine selbst hat keine Abhängigkeiten von Pickern, Providern oder Widgets.

Die vier Zaubererfamilien und ihre Rezepte sind:

| Ausgangsfrage | Szenario-IDs |
| --- | --- |
| **Welche Organisationen haben Probleme?** | `management-overview`, `organization-comparison`, `portfolio-trend`, `finding-type-prevalence`, `critical-high-concentration`, `control-coverage`, `recommendations-overview` |
| **Was ist los mit einer Organisation?** | `organization-overview`, `weekly-comparison`, `finding-lifecycle`, `finding-age`, `system-hotspots`, `system-changes`, `control-changes`, `asset-inventory`, `monitoring-coverage`, `monitoring-changes` |
| **Wie is geraakt door een CVE?** | `cve-exposure`, `cve-landscape`, `cve-changes` |
| **Ist die Sitzung tatsächlich abgeschlossen?** | `data-quality`, `measurement-accountability` |

Die ersten Rezepte jeder Familie werden empfohlen; die übrigen befinden sich hinter **„Weitere Rezepte finden Sie** unter ‚ ...

Jedes Rezept ist eine deklarative, geordnete Auswahl wiederverwendbarer Berichtsbausteine, wie z. B. Organisationsvergleich, Portfoliotrend, Prävalenzanalyse, Lebenszyklusanalyse, Altersanalyse, System-Hotspots, CVE-Landschaft, Kontrollen, Empfehlungen, Anlageninventar, Überwachung und Messverantwortlichkeit. Die Bausteinregistrierung, nicht der Assistent, definiert den Umfang, die erforderlichen Fähigkeiten, das vorherige Datum/die CVE-Anforderung, das Auslassungsverhalten und die Grenzwerte jedes Bausteins. Daher benötigt ein neues Rezept keine neue Kette von UI-Bedingungen, und ein eingefügtes Rezept kann eine Sicherheitsbarriere nicht schwächen.

Der Desktop-Assistent behält diesen Pfad und seine Auswahlmöglichkeiten bei, während Dialoge, Karten und Vorschau dem ausgewählten Anwendungsdarstellungsprofil folgen: seinen Oberflächen und Farbrollen, dem OciDeck Akzentuierte Sprache und die gleichen kompakten, abgerundeten Ecken.

Ein explizites Vergleichsdatum muss vor dem aktuellen Datum liegen und auf eine tatsächlich ältere Messung verweisen. Das konfigurierte Tabellenlimit stellt ein reales Budget für die Erstellung von Lebenszyklus-, CVE- und Überwachungstabellen dar; sind mehr Zeilen vorhanden, zeigt die letzte sichtbare Zeile an, dass Ergebnisse ausgelassen wurden. Eine wöchentliche Lebenszyklustabelle wird ausgelassen, wenn die Quelle keine stabilen Ergebnisse nachweisen kann.

Die CVE-Rezepte ermitteln CVE-IDs nicht anhand von beiläufigen Texten, sondern benötigen vom Adapter deklarierte Referenzen `reliableCveReferences`. Die Überwachung der Abdeckung erfordert ebenfalls vom Adapter deklarierte `reliableMonitoringStatus` Referenzen; die Überwachung von Änderungen erfordert zudem einen Verlauf und eine stabile Asset-Identität. CVE-Änderungen erfordern darüber hinaus eine vergleichbare Abdeckung. Die Ermittlung des Alters erfordert zuverlässige `openedAt` Referenzen; der Lebenszyklus erfordert eine stabile Ermittlungsidentität; Änderungen an der Steuerung erfordern zuverlässige Nenner und eine vergleichbare Abdeckung. Die beiden aktuellen Ordnerimport-Adapter deklarieren weder zuverlässige CVE-Referenzen noch einen zuverlässigen Überwachungsstatus. Diese Abfragen bleiben daher zwar sichtbar, sind aber nicht verfügbar und liefern ein typisiertes Ergebnis für eine fehlende Funktion, anstatt eine Antwort zu generieren. Ein fehlendes Asset oder ein unbekannter Status wird niemals als hinzugefügt, entfernt oder überwacht bezeichnet.

„Abwesend“, „unbekannt“ und „nicht mehr beobachtet“ werden bewusst unterschiedlich definiert. Eine fehlende ausgewählte Messung wird als fehlend gemeldet; ein fehlender Status, ein fehlendes Datum oder eine nicht nachgewiesene Identität gelten als unbekannt; und ein historischer Vergleich kann nur bei nachgewiesenen vergleichbaren Beobachtungen mit **„niet meer waargenomen“** gekennzeichnet werden. Er bedeutet niemals „gelöst“. Ebenso wenig belegen wenige Befunde die Sicherheit, ein Exportgut begründet keine Überwachung, und ein Verhältnis wird nur dann angegeben, wenn Zähler und Nenner beide zuverlässig sind.

Die Auswahl verwendet den aktuellsten verfügbaren Snapshot zum oder vor dem jeweiligen angeforderten Datum. Rezepte, die ein früheres Vergleichsdatum erfordern, müssen dieses Datum explizit auswählen; die Engine überprüft anschließend, ob es sich tatsächlich um einen älteren Snapshot handelt. Der Bericht protokolliert stets das angeforderte und das tatsächlich verwendete Datum, das Alter und die Organisation. Quelldateiname, Hash und Schema werden zu Diagnosezwecken gespeichert und nur im Block „Quellverantwortung“ angezeigt. Rangfolgen verwenden deterministische Kriterien zur Auflösung von Gleichständen: Der Vergleich der Organisation ist kritisch, gefolgt von den betroffenen Systemen und dann dem Namen; die Suche nach Typen und CVEs beginnt mit den betroffenen Organisationen; CVEs werden pro CVE, Organisation, System und Suche dedupliziert. Der Composer wendet ein Konstruktionsbudget an, bevor Zeilen erstellt werden, und verwendet ein nicht-destruktives Anzeigefenster für Tabellen; es wird ein deutlicher Hinweis angezeigt, wenn Zeilen nicht erstellt wurden.

Generierte Folien enthalten eine stabile Szenario-/Block-/Ansichtsmarkierung. Die Aktualisierung ersetzt nur bewährte, unveränderte Originale; veraltete Ansichten werden bei Änderungen der Vorlage entfernt, manuelle Folien und Kopien bleiben jedoch erhalten. Eine geänderte oder mehrdeutige Vorlage führt zu einem Fehler beim Aktualisieren und die bestehende Präsentation bleibt unverändert.

<a id="importing-presentations-powerpoint-keynote-impress"></a>

## Präsentationen importieren (PowerPoint, Keynote, Impress)

*(Hinzugefügt am 24.07.2026.)*

**Presentaties importeren…** dreht sich um PowerPoint ( `.pptx`, oder eine `.potx` Vorlage mit Beispielfolien), LibreOffice Impress ( `.odp`) oder Apple Keynote ( `.key`) Datei in eine reale OciDeck Präsentation: getippte Folien, die Sie bearbeiten können, im normalen Marp-Format Markdown Es handelt sich nicht um einen Stapel Bilder von fremden Folien. Es ist Teil des Moduls **„Importeren“ (** **Instellingen → Uitbreidingen → Importeren**, standardmäßig deaktiviert) und erscheint daher, sobald dieses Modul aktiviert wird. *(Geändert am 03.08.2026, #1158: Das Modul „Importeren“ deckt nun nur noch diesen Präsentationsimport ab; OpenKAT (verlegte sich in seine eigene Integration, wie oben beschrieben.)* Im Gegensatz zu OpenKAT Beim Import werden die Bytes der ausgewählten Datei anstatt eines Ordners auf der Festplatte gelesen, daher existiert diese Funktion auch in der Browserversion.

**A PowerPoint Eine Vorlage ohne Folien wird zu einem wiederverwendbaren Stil.** Wählen Sie diesen `.potx` über dieselbe Importaktion aus. OciDeck Es werden Titel-, Inhalts- und Abschnittsfarben in der Vorschau angezeigt und die zulässigen und unzulässigen Werte aufgelistet. Geben Sie dem Stil einen neuen Namen und speichern Sie ihn; bestehende Präsentationen behalten ihren ausgewählten Stil. Die Farben und die Schriftart des ersten Folienmasters sowie alle verfügbaren Hintergründe, Fußzeilen und Foliennummern können verwendet werden. Nach Prüfung eines fixierten Ecklogos oder Markenstreifens können Sie entscheiden, ob Sie es einfügen möchten. Freie Positionierung. PowerPoint Layouts, Animationen, Übergänge, zusätzliche Master und andere feste Bilder werden nicht in den Stil übernommen. Eine Vorlage ohne verwendbare Stileigenschaften wird abgelehnt, ohne dass ein leeres Profil erstellt wird. `.potm` Dies wird nicht unterstützt. Eine `.potx` Präsentation mit Beispielfolien wird wie gewohnt importiert; überprüfen Sie die Folien und die Formatierung nach der Konvertierung. Eine folienlose Präsentation `.potx` in der Importwarteschlange wird nicht als leere Präsentation gespeichert: Importieren Sie diese Datei separat, um ihren Stil zu überprüfen.

Sie finden es an zwei Stellen: auf dem **Startbildschirm** direkt unter *„Neue Präsentation* “ – an derselben Stelle wie *„Dokument importieren…“* unter *„Neues Dokument“* – und im **Menü „…“** eines geöffneten Arbeitsbereichs. *(Die Schaltfläche auf dem Startbildschirm wurde am 21.09.2026 hinzugefügt; zuvor führte der einzige Weg über das Menü einer geöffneten Präsentation, sodass Benutzer, die mit einem geöffneten Dokument kamen, `.pptx` stattdessen den Dokumentenimport fanden, wo Präsentationen ausgegraut sind, da dieser Pfad zu `.docx` „/“ führt `.odt`.)*

**Wenn Sie stattdessen auf „Öffnen…“ greifen, OciDeck weist Ihnen den richtigen Weg.**  *(Hinzugefügt am 03.08.2026, #1175.)* „Öffnen…“ steht für Markdown und `.ocideck` Dateien, sodass die Auswahl eines `.pptx`/ `.potx`/ `.odp`/ `.key` dort früher immer zu der Fehlermeldung "Diese Datei ist kein lesbarer Text" führte —OciDeck öffnet Markdown „…ohne jeglichen Hinweis darauf, dass überhaupt ein Importvorgang stattfindet.“ Diese Meldung erkennt nun die Darstellung und bietet eine Lösung: Ist das Modul **„Importeren“** aktiviert, enthält die Meldung eine Schaltfläche **„Importeren“**, die die Konvertierung der soeben ausgewählten Datei startet – Sie müssen weder den Menüpunkt suchen noch die Datei erneut auswählen. Ist das Modul weiterhin deaktiviert, wird die Auswahl angezeigt und Sie werden zu **„Instellingen“** weitergeleitet, um das Modul zu aktivieren, anstatt es im Hintergrund zu aktivieren.

**Sie können Präsentationen auch direkt in das Fenster ziehen.**  *(Hinzugefügt am 03.08.2026, #1175.)* Eine oder mehrere Dateien per `.pptx` Drag `.potx` & Drop in das Fenster ziehen. `.odp` `.key` OciDeck Sie werden in denselben Importvorgang eingebunden – eine Datei wird direkt geöffnet, mehrere landen im Warteschlangendialog (Reihenfolge und Ziel), genau wie beim Menüpunkt. Ein gemischter Abruf ist in Ordnung: Markdown Bilder und Präsentationen werden jeweils auf ihre eigene Weise verarbeitet. Ist das Modul **„Importeren“** deaktiviert, zeigt eine eingefügte Präsentation denselben Verweis auf **„Instellingen“** an, anstatt stillschweigend importiert zu werden. Funktioniert auf Desktop-Computern und im Browser.

Das Format wird anhand *des* Dateiinhalts und nicht anhand der Dateiendung bestimmt: Eine ZIP- `.pptx` Datei wird anhand des darin enthaltenen Präsentationsteils erkannt, eine ZIP-Datei `.odp` anhand ihres deklarierten Medientyps und eine Archivdatei `.key` anhand ihrer `Index/` Archivierung. Eine Datei, die kein lesbares Archiv ist, wird mit der korrekten Begründung („Diese Datei ist kein gültiges ZIP-Archiv“, „Beschädigtes ZIP-Archiv“) anstatt der viel irreführenden Meldung „Keine Folien gefunden“ abgelehnt. Der Präsentationstitel stammt aus den Dokumenteigenschaften der Quelle, andernfalls wird der Dateiname verwendet.

**Das Fenster bleibt reaktionsfähig, und Sie können den Vorgang jederzeit anhalten.** Das Einlesen einer Präsentation – Entpacken, Parsen, Dekomprimieren, Rekonstruieren, Klassifizieren – ist ein komplexer Prozess. Früher führte eine große oder fehlerhafte Datei dazu, dass das Fenster für Sekunden einfror, ohne dass man zwischen einem längeren Import und einem hängenden Import unterscheiden konnte. Diese Arbeit läuft nun im Hintergrund, sodass die Benutzeroberfläche währenddessen weiter gezeichnet wird und Eingaben entgegennimmt. Beim Import einer einzelnen Datei wird ein kleines Fortschrittsfenster mit einer *Stopp-* Schaltfläche angezeigt. Durch Anhalten wird der Lesevorgang sofort beendet und es wird nichts erzeugt – keine unvollständige Präsentation, nichts wird auf die Festplatte geschrieben. Die Browserversion verwendet keinen zweiten Thread, daher läuft dort dieselbe Arbeit direkt auf der Seite ab, weiterhin mit Fortschrittsfenster und *Stopp-* Schaltfläche und weiterhin begrenzt durch die Größe und die Zeitvorgaben des Imports.

**Ein sich wiederholendes Bild am oberen oder unteren Rand kann als Präsentationslogo dienen.** OciDeck Die Bilder werden anhand ihres tatsächlichen Inhalts verglichen, daher muss der Dateiname nicht identisch sein, und zwei Vorkommen genügen – das Logo muss nicht auf jeder Folie erscheinen. PowerPoint Bei manchen Vorlagen wird ein kleines Logo in eine weiße Kopf- oder Fußzeile in voller Breite auf der Masterfolie eingefügt. OciDeck Diese Konstruktion wird ebenfalls berücksichtigt: Sie bietet die kompakte Eckmarkierung zur besseren Wiedererkennung und behält gleichzeitig den gesamten Streifen als Teil des importierten Hausstils bei. Die ursprüngliche Kante, Höhe und Logogröße bleiben erhalten. Auf einer Titelfolie befinden sich Titel und Zusatzinformationen oberhalb des Streifens, während Untertitel/Autorenzeile wie im Original innerhalb des Streifens platziert werden können. Wenn dieses Bild bereits das Logo eines Ihrer Stilprofile ist, OciDeck Dies zeigt die Übereinstimmung als zusätzlichen Beleg und ermöglicht die Wiederverwendung der dauerhaften Logodatei; die übrigen Stilwerte stammen weiterhin aus der Quellpräsentation. Sie entscheiden stets, was damit geschieht: als normales Folienbild beibehalten, beim Import ganz weglassen oder als Logo verwenden. Bei Verwendung als Logo wird es aus den Folienlayouts in den Präsentationsstil verschoben; anschließend können Sie entscheiden, ob Sie diesen Stil nur in dieser Präsentation verwenden oder ihn auch anderen Präsentationen hinzufügen möchten. OciDeck unter einem Namen zur späteren Verwendung. In der Webversion bleibt das Logo bei dieser Darstellung erhalten: Der Browser kann es nicht als Teil eines wiederverwendbaren Stils speichern. Die Warteschlange unterbricht die Bearbeitung eines Batches für diese Frage nicht und speichert daher unbekannte Kandidaten als normale Bilder.

**Eine Titelfolie kann mehr als nur Titel und Untertitel enthalten.** Im Titel-Editor enthält die *Option „Zusätzliche Informationen “ die üblichen Informationen.* Markdown Details wie Datum, Ort oder Version werden in der Datei als Absätze nach dem `#` Titel und dem optionalen `##` Untertitel eingefügt, sodass sie auch außerhalb der Datei lesbar bleiben. OciDeck und das Speichern und Wiederöffnen überstehen. Bestehende Titelfolien müssen nicht migriert werden: Da das Feld leer ist und ein Stil ohne Markenleiste verwendet wird, bleibt das gewohnte klassische Titellayout unverändert.

**Es handelt sich nicht um eine exakte Kopie, und das wird auch vor Beginn deutlich angegeben.** OciDeck Das Folienmodell von 's ist bewusst einfacher als PowerPoint Die festen Layouts – ein Diagramm oder eine Tabelle pro Folie, keine freie Positionierung – führen bei einer Konvertierung immer zu Datenverlust. Ein Dialogfeld weist im Vorfeld darauf hin und empfiehlt, importierte Präsentationen in einem separaten Ordner zu speichern. Nach dem Lesen wird *die Option „Niet meer tonen“* angeboten. Jemandem im Nachhinein mitzuteilen, was verloren gegangen ist, ist nicht dasselbe wie ihn vorher darüber zu informieren.

**Was nicht passt, wird zu einer lesbaren Folie.** Nach jeder Quellfolie, die etwas verloren hat, fügt der Import eine freie Folie ein. Markdown Notizfolie – *Niet overgenomen van slide 7* – benennt jedes entfernte Element und, falls ein Teil davon wiederhergestellt wurde, dessen Zielort. Verluste, die das gesamte Dokument betreffen und nicht nur eine einzelne Folie, werden am Ende der Präsentation mit einer solchen Notiz versehen. Nichts verschwindet einfach: Sie lesen die Notiz, entscheiden, wie Sie vorgehen, und löschen sie. Die Meldung nach dem Import zeigt an, wie viele Folien tatsächlich Datenverluste aufweisen, sodass Sie wissen, ob überhaupt etwas zu überprüfen ist.

**Sie legen für jede Folie einzeln fest, was bei einer halben Konvertierung verloren gehen soll.** Der Import einer einzelnen Datei wird einmalig angehalten, nachdem die Datei eingelesen wurde und bevor die Präsentation erstellt wird. Dabei wird eine Abfrage durchgeführt – jedoch nur, wenn Folien tatsächlich Daten verlieren. Eine Folie, die fehlerfrei konvertiert wird, ist nie Teil der Abfrage und wird in der Antwort nicht berücksichtigt, unabhängig von Ihrer Wahl: Eine einzelne Option kann nicht zwangsläufig eine ganze Präsentation unbrauchbar machen. Jede problematische Folie wird mit ihrer Quellnummer und ihrem Titel sowie den dazugehörigen Gründen aufgelistet, da die Wahl ohne Kenntnis *der* Fehlerursache eine Vermutung ist. Jede Folie bietet folgende Optionen:

- **So volledig mogelijk** – die Folie wird so vollständig wie möglich übernommen, mit dem Hinweis „nicht übernommen“. Dies ist das oben beschriebene Verhalten und bleibt die Standardeinstellung, wenn die Frage nicht gestellt wird: in der Warteschlange, nach „ *Niet meer vragen“* und für jede Folie, die in der Antwort nicht erwähnt wird.
- **Alleen de afbeelding** – die bereits im Slide enthaltenen Bilder (ein oder zwei) werden zu einem Bild-Slide, der Text wird entfernt. **Der ursprüngliche Slide wird dabei nicht gerendert.** OciDeck Es wird kein externes Programm gestartet und es werden keine externen Abhängigkeiten benötigt, um eine Folie in eine Bitmap umzuwandeln; es bleibt nur das Bild erhalten, das in der Datei enthalten war. Diese Funktion wird nur für Folien mit einem Bild angeboten – und wenn Sie sie für alle Folien gleichzeitig aktivieren, wird eine Folie ohne Bild übersprungen, da eine solche Folie ohne Bild keinen Wert hat.
- **Overslaan** – die Folie selbst wird gar nicht erstellt; erhalten bleibt lediglich der Hinweis, welche Folie es war und warum sie entfernt wurde. Für eine Folie, deren Layout die Aussagekraft trug, kann eine unvollständige Umsetzung schlimmer sein als gar keine.

Die Überschrift der Notizfolie folgt der Auswahl, sodass die Präsentation selbst den Vorgang beschreibt: *„Niet overgenomen van slide 7“*, *„Dia 7 overgeslagen“* oder *„Dia 7: alleen de afbeelding overgenomen“*. Jede Folie beginnt mit dem vom Importvorgang vorgeschlagenen Wert – „ *Alleen de afbeelding“,* wenn die Folie ein Bild enthält, *„Zo volledig mogelijk“*, wenn dies nicht der Fall ist. Eine Reihe von Schaltflächen setzt alle Folien gleichzeitig, was bei zwanzig problematischen Folien die einzig praktikable Lösung ist. *„Niet meer vragen“* überspringt die Frage ab diesem Zeitpunkt und wählt jedes Mal *„Zo volledig mogelijk“*. Diese Einstellung wird nur beim Fortsetzen des Imports, nicht beim Abbrechen, gespeichert.

**Durch Abbrechen wird der Importvorgang abgebrochen.**  *„Import afbreken“* oder das Schließen des Dialogfelds erzeugt überhaupt keine Präsentation – nicht einmal eine stillschweigende, bestmögliche. Eine Frage, die man mit „Nein“ beantworten kann und die das Ergebnis trotzdem erhält, ist keine Frage.

**Die Warteschlange fragt nicht nach.** Beim gleichzeitigen Import mehrerer Dateien werden alle Daten so vollständig wie möglich übertragen. Zehn Dateien pro Frage und Folie sind nicht praktikabel, daher behält der Massenimport das bisherige, verlustfreie Verhalten bei.

| Trifft auf | Zurückgelassen |
| --- | --- |
| Titel und Untertitel; Abschnittsfolien. | Animationen und Folienübergänge —OciDeck hat keines von beiden. |
| Aufzählungslisten, einschließlich ihrer Verschachtelungsebene. | Freie Positionierung. Unabhängig platzierte Textfelder werden in Lesereihenfolge zusammengeführt, und die Notizfolie gibt die Anzahl der Felder an. |
| Zwei Textspalten, erkennbar daran, dass die Textfelder nebeneinander angeordnet sind. | Zusammengeführte Tabellenzellen. GFM-Tabellen haben keine Spannen, daher werden die Zellen zusammengeführt und die Zusammenführung gemeldet. |
| Ein oder zwei Bilder pro Folie mit ihren Bildunterschriften, wie vom Autor angeordnet: ein gedrehtes, gespiegeltes oder beschnittenes Bild in PowerPoint, Impress oder Keynote Das kommt so zustande, weil der Zuschnitt und die Spiegelung in die Pixel eingearbeitet und nicht verworfen werden. PowerPoint Titel- und Schlussbilder, die von einem Folienlayout übernommen wurden, sowie feste Bilder, die vom Folienmaster übernommen wurden, zählen ebenfalls zum sichtbaren Folieninhalt. Textorientierte EMF-Bilder werden in ein begrenztes PNG konvertiert; eine nicht unterstützte Metadatei wird als Verlust gemeldet, nicht als Verschwinden. Identische Bilder werden nur einmal gespeichert. | Audio. Da es keinen Audio-Folientyp gibt, auf dem die Datei platziert werden könnte, landet der Dateiname in der Notiz. |
| Tabellen, erste Zeile als Überschrift. | Eine Tabelle *und* ein Diagramm auf derselben Folie: jeweils eines pro Folie, und in der Notiz wird angegeben, welches weggelassen wurde. |
| Diagramme – Typen, Kategorien und numerische Reihen. | Die Farben und Schriftarten der Quelle werden übernommen, wenn kein wiederholtes Logo bestätigt wird. Ein bestätigtes Logo sorgt dafür, dass die verfügbaren Quellfarben und -schriftarten Teil des importierten Präsentationsstils werden. |
| Video (PowerPoint Und Keynote), Zitate und Zeitleisten, in denen die Aufzählungspunkte wie folgt lauten `marker :: event`:. | |
| Sprechernotizen und Hyperlinks werden als separate Elemente hinzugefügt, anstatt in den ursprünglichen Satz eingebunden zu werden. Ein Link mit einem ausführbaren Code ( `javascript:`, `data:`, `vbscript:`, `file:`) wird neutralisiert, anstatt übernommen zu werden. | |
| Versteckte Folien, die versteckt bleiben: Sie erscheinen als übersprungene Folien, anstatt ausgelassen oder stillschweigend angezeigt zu werden. | |

**Lange Listen und große Tabellen werden gekürzt, nicht abgeschnitten.** Eine Quelltabelle mit fünfhundert Zeilen würde eine unlesbare Folie ergeben, aber Zeilen zu verwerfen, um das zu beheben, ist genau das, was man tun sollte. OciDeck Das funktioniert nicht. Ab acht Stichpunkten oder zwölf Tabellenzeilen wird die [Ansicht der importierten Folie begrenzt](#showing-part-of-the-data-without-losing-any-of-it-view-limits): Alle Elemente bleiben in der Präsentation erhalten, nur die *Anzeige* wird eingeschränkt. Die Zeile „N von insgesamt“ signalisiert dem Publikum, dass es eine Auswahl sieht. Die Begrenzung richtet sich nach der Reihenfolge der Quellelemente und wählt nicht die obersten N aus – der Importeur hat keine Möglichkeit zu entscheiden, welche Zeilen am wichtigsten sind. Sie können die Begrenzung in den Folieneinstellungen deaktivieren, wenn Sie alle Elemente anzeigen möchten.

**Keynote ist ein Sonderfall.** A `.key` enthält überhaupt kein XML; sein Inhalt besteht aus komprimierten Protocol-Buffer-Daten, deren Bedeutung in Apples eigener Anwendung liegt. OciDeck Das Programm rekonstruiert, was es erkennen kann. In der Praxis sind das der Folientext, die Folienreihenfolge, Notizen und – sofern die Strukturen erkennbar sind – Tabellen, Diagramme und Medien. Lässt sich der Objektgraph überhaupt nicht rekonstruieren, greift das Programm auf das in der Datei gespeicherte Vorschaubild und eine Folie mit dem *wiederhergestellten* Text zurück. Diese Folie ist fehlerhaft und entsprechend gekennzeichnet. In jedem Fall gibt eine dokumentweite Notizfolie den verwendeten Weg an. Keynote Der Import sieht nie vollständig aus.

**Eine oder mehrere Dateien.** Die Auswahl einer einzelnen Datei öffnet das Ergebnis als neuen Tab, ungespeichert: Wo die importierte Datei auf der Festplatte gespeichert wird, entscheiden Sie, nicht die Anwendung. Bei der Auswahl mehrerer Dateien wird stattdessen eine Warteschlange geöffnet, da zehn Tabs nicht das gewünschte Ergebnis liefern. In der Warteschlange legen Sie die Reihenfolge fest (nach oben, nach unten oder eine Datei erneut entfernen), wählen einen Zielordner aus und beobachten, wie die Zeile Datei für Datei abgearbeitet wird. Jede Präsentation wird dort als eigene Datei `.md` in einem eigenen `images/` Ordner unter einem Namen gespeichert, der niemals etwas überschreibt – eine zweite Präsentation mit demselben Titel wird zu „Beispieldatei“ `-2`. Eine fehlgeschlagene Datei stoppt die Zeile nicht; sie wird markiert, benannt und die nächste Datei wird gestartet. *Der Stopp* wird sofort wirksam – er bricht sowohl die aktuell gelesene Datei als auch die noch nicht begonnenen Dateien ab – und hinterlässt niemals eine unvollständige Präsentation: Die unterbrochene Datei wird als nicht erreicht, nicht als fehlgeschlagen gezählt. Anschließend zählt der Dialog, was erfolgreich war, was fehlgeschlagen ist, wie viele Folien überarbeitet werden müssen und wie viele gar nicht angezeigt wurden. Besonders wichtig ist der Name des Ordners, da sich diese Präsentationen nicht in Tabs öffnen lassen und ohne diesen Pfad niemand weiß, wo seine Arbeit gespeichert ist. **Die Warteschlange funktioniert nur auf dem Desktop**: Jede Präsentation wird als Datei in einem ausgewählten Ordner gespeichert, ein Browser hat jedoch keinen solchen Ordner. Der Dialog weist darauf hin, anstatt eine Schaltfläche anzubieten, die nicht funktioniert.

**Warum ein separater Ordner?** Dieser Hinweis erscheint zweimal, in der Warnung und erneut über der Ordnerauswahl, und ist kein Fülltext. Die Konvertierungsqualität variiert je nach Quelldatei und Format, daher muss importiertes Material anders geprüft werden als Ihre eigene Arbeit. Durch die Trennung der Dateien behalten Sie stets den Überblick.

<a id="traffic-light-protocol-tlp"></a>

## Ampelprotokoll (TLP)

**Was es ist, in einem Satz:** Das Ampelprotokoll ist eine gemeinsame Methode, um festzulegen, *wie weit dieses Material geteilt werden darf* – eine Konvention aus der Arbeit bei der Reaktion auf Sicherheitsvorfälle (FIRST TLP 2.0), nicht etwas OciDeck erfunden. Von der geringsten zur größten Einschränkung: `CLEAR` (keine Einschränkung) · `GREEN` (die breitere Öffentlichkeit) · `AMBER` (Ihre Organisation und ihre Kunden, nur für diejenigen, die es wissen müssen) · `AMBER+STRICT` (nur Ihre Organisation) · `RED` (die namentlich genannten Personen im Raum, und sonst niemand).

**Es handelt sich lediglich um eine Markierung, nicht um eine Sperre.** Die Auswahl einer Stufe fügt die offizielle Markierung jeder Folie hinzu und übernimmt sie in Exporte und Dateimetadaten, was vom Protokoll gefordert wird – der Empfänger wird über die Regeln informiert. Die Stufe allein verhindert den Export nicht. Die Umwandlung in einen Schwellenwert erfolgt über einen separaten Schalter: *Einstellungen → Allgemein → Klassifizierungsdurchsetzung* (siehe unten). Der Exportdialog zeigt an, welche der beiden Stufen aktiv ist, da eine `TLP:RED` untätige Einstellung Erwartungen weckt, die sie nicht erfüllt. *(Anmerkung: Der Chip befand sich an der zweitwichtigsten Stelle in der App, ohne jegliche Erklärung.)*

Eine Präsentation hat eine allgemeine TLP-Stufe (festgelegt über das **TLP-** Symbol in der Titelleiste oder unter *Präsentationseigenschaften* ). Jede Folie kann *zudem* eine eigene Stufe haben ( *Optionen pro Folie* ). Beim Präsentieren oder Exportieren werden Folien mit einer **strengeren** Stufe als der für die Präsentation gewählten Stufe **ausgeblendet** – so kann dieselbe Präsentation einem Publikum mit unterschiedlichen Sicherheitsfreigaben sicher gezeigt werden. Reihenfolge (von am wenigsten bis am strengsten): keine \< FREIGEGEBEN \< GRÜN \< GELB \< GELB+STRENG \< ROT.

**Eine zurückgehaltene Folie wird während der Bearbeitung markiert**, da die Auswirkung sonst unsichtbar bleibt: Sie ist beim Präsentieren, Exportieren oder Verpacken einfach nicht vorhanden. In der Folienleiste wird eine solche Folie wie eine übersprungene Folie abgedunkelt und mit einem eigenen „ **Zurückgehalten** “-Symbol in ihrer eigenen Farbe versehen. Ein Tooltip gibt die entsprechende Ebene an, die die Folie zurückhält. Über der Liste zeigt eine Leiste die Anzahl der Folien an. Überspringen und Zurückhalten werden bewusst getrennt behandelt, obwohl in beiden Fällen die Folie nicht angezeigt wird: Das Überspringen ist eine Entscheidung, die Sie pro Folie treffen, das Zurückhalten ergibt sich aus einer Klassifizierung, die Sie möglicherweise nie festgelegt haben – beide Ebenen sind standardmäßig auf „ *Keine“* eingestellt. Daher fehlt eine einzelne gelbe Folie aus einer Präsentation, deren Ebene nie ausgewählt wurde. Es gibt keine Schaltfläche in der Leiste: Das Anheben der Präsentationsebene ist eine Klassifizierungsentscheidung und gehört zum TLP-Chip, nicht zu einer Aufräumaktion in der Seitenleiste.

Wenn *keine* Folien mehr angezeigt oder exportiert werden können, wird die tatsächliche Ursache genannt – übersprungen, zurückgehalten oder beides. Früher hieß es in jedem Fall „Alle Folien wurden übersprungen“, was auf die Schaltfläche „ *Alles tonen* “ in der Überspringleiste verwies – eine Schaltfläche, die keine Änderung an der Klassifizierung bewirkt. *(Korrigiert am 21.07.2026.)*

Die Klassifizierung einer Präsentation ist standardmäßig **optional. Eine Organisation kann dies mit den** **Klassifizierungsdurchsetzungseinstellungen** unter *Einstellungen → Allgemein → Klassifizierungsdurchsetzung* einschränken (siehe *Exportieren* unten).

<a id="visual-marking-wysiwyg"></a>

### Visuelle Kennzeichnung (WYSIWYG)

Wenn ein Dia klassifiziert wird, OciDeck Die offizielle FIRST TLP 2.0-Kennzeichnung wird in der Vorschau, im Referentenfenster, im Publikumsfenster, in den Miniaturansichten und in den Rasterexporten (PDF/PPTX) angezeigt. Was Sie auf dem Bildschirm sehen, wird von der Anwendung ausgegeben – die Kennzeichnung ist keine separate Überlagerung, die erst beim Export hinzugefügt wird.

Für jede sichtbare Folie gilt die **höhere der beiden** **folgenden** Stufen: die Präsentationsstufe und die Stufe der jeweiligen Folie. Darüber hinaus gilt:

- **Banner** — ein schwarzer Balken in voller Breite am oberen Rand mit dem farbigen TLP-Label (z. B. `TLP:AMBER`).
- **Badge** – das gleiche Label in einem kompakten Feld unten rechts (oder unten links, wenn sich das Logo unten rechts befindet), sodass der Fußzeilentext in den Hintergrund treten kann.
- **Wasserzeichen** (optional, standardmäßig deaktiviert) – eine schwache diagonale Wiederholung der TLP-Bezeichnung und des **Organisationsfelds** der Präsentation über die gesamte Folie. Aktivieren Sie es unter *Einstellungen → Allgemein → Klassifizierungsdurchsetzung → Klassifizierungswasserzeichen*.

Folien ohne Klassifizierung zeigen keine der oben genannten Informationen. Eine strengere TLP-Bewertung pro Folie als die Präsentationsbewertung trägt dennoch zu einer effektiven Bewertung der gezeigten Folien bei.

<a id="privacy-check"></a>

## Datenschutzprüfung

OciDeck Das Programm analysiert Ihre Präsentationen auf potenziell datenschutzrelevante Daten – wie Identifikationsnummern, Kontaktdaten, Adressen, Namen und Bankkonten – und zeigt die Ergebnisse im **Qualitätspanel** an, zusammen mit den Kontrast- und Lesbarkeitsprüfungen. Jede Zeile zum Thema Datenschutz ist mit dem **PrivacyKat-Schild anstelle des allgemeinen Warnsymbols gekennzeichnet, sodass Sie auf einen Blick erkennen, ob es sich um einen Befund bezüglich personenbezogener Daten oder um einen Kontrast- oder Dichte-Befund handelt. Die Funktion ist standardmäßig aktiviert und kann unter** *Einstellungen → Sicherheit → Datenschutzprüfung* deaktiviert werden .

Es läuft **vollständig auf diesem Gerät**. Die Folieninhalte werden nirgendwohin gesendet, keine Ergebnisse werden außerhalb der Sitzung gespeichert und keine Statistiken verlassen Ihren Rechner.

<a id="it-never-shows-you-the-value-it-found"></a>

### Es zeigt Ihnen niemals den gefundenen Wert an.

Ein Ergebnis gibt an, *welche Art* von Daten wo gefunden wurden, wobei ein Fragment maskiert wird ( `j…l`) – niemals der Wert selbst. Eine Datenschutzprüfung, die die gefundenen Bürgerservicenummern auflistet, hat das Problem lediglich verlagert, nicht gelöst.

<a id="why-some-findings-are-only-a-hint"></a>

### Warum manche Ergebnisse nur ein Hinweis sind

Die BSN-Prüfung ist das deutlichste Beispiel für dieses System. Eine Bürgerservicenummer wird von *elevenproof* validiert, doch nur etwa **eine von elf zufällig ausgewählten neunstelligen Nummern besteht diesen Test** – beispielsweise Bestellnummern, Rechnungsnummern oder Kundennummern. Ein Scanner, der bei all diesen Nummern Alarm schlägt, würde innerhalb einer Woche abgeschaltet und erkennt danach gar nichts mehr.

Die Prüfung benötigt also sowohl die Prüfsumme **als auch** ein Kontextwort in der Nähe ("BSN", "burgerservicenummer"):

- Prüfsumme **und** Kontext → eine echte Warnung;
- Prüfsumme ohne Kontext → ein informativer Hinweis, der niemanden unterbricht.

Die Prüfung von Telefonnummern unterscheidet drei Fälle. Bei einer internationalen Rufnummer (`+CC` gefolgt von der nationalen Nummer) prüft OciDeck, ob die ITU die Landesvorwahl vergeben hat und ob die Länge E.164 entspricht. Das führt bei einem Treffer zu einer Warnung. Eine nationale Rufnummer wird mit Trennzeichen erkannt, etwa das fiktive Muster `06-00000000`. Bei Ziffern ohne Trennzeichen muss ein Wort wie „tel“, „mobiel“ oder „phone“ in der Nähe stehen. Denn `0400000000` könnte für sich genommen auch ein altes Bankkonto bezeichnen.

(Sie werden feststellen, dass in diesem Handbuch niemals eine realistisch aussehende internationale Telefonnummer gedruckt wird. Das ist Absicht – und die Überprüfung würde dies erkennen, wenn es doch der Fall wäre.)

Dasselbe Prinzip zieht sich durch alles: Bekannte Beispielwerte werden absichtlich ignoriert. Die Beispiel-IBAN aus jedem niederländischen Bankhandbuch, der offizielle Test-BSN-Bereich, die Testnummern der Kartensysteme, `example.com` Adressen, die reservierten „Drama“-Telefonnummernbereiche, die in Filmen und Handbüchern verwendet werden ( `555-01xx`, `+49 30 23125 xx`) – nichts davon gehört irgendjemandem, und eine Präsentation, die bei ihren eigenen Demo-Inhalten rot aufleuchtet, zerstört das Vertrauen in alle anderen Ergebnisse.

<a id="which-countries-it-knows"></a>

### Welche Länder es kennt

Die Überprüfung beschränkt sich nicht auf Europa. Sie kennt die nationalen Identifikationsnummern der meisten EU-Staaten, des EWR, der Schweiz und Großbritanniens sowie darüber hinaus die der USA, Kanadas, Australiens, Indiens, Brasiliens, Südafrikas, Curaçaos und Arubas. **Alle diese Prüfungen sind standardmäßig aktiviert.**

„Die meisten“ ist beabsichtigt. Zypern, Luxemburg, Lettland, Malta, Island und Liechtenstein haben noch keine Regelung und sind daher **nicht** in der Liste enthalten. Ein Länderpaket, das man aktivieren kann, das dann aber nichts findet, ist schlechter als gar kein Paket, da es aus „niemand hat nachgesehen“ ein „nichts gefunden“ macht. Sie werden wieder hinzugefügt, sobald ihre Regelung existiert. Litauen und die Slowakei *sind* abgedeckt: Ihre nationalen Rufnummern haben das gleiche Format und die gleiche Prüfsumme wie die estnischen und tschechischen, sodass eine Regelung für beide Länder gilt und nicht dieselbe Nummer zweimal gemeldet wird.

Der letzte Punkt ist eine bewusste Entscheidung und keine bloße Bequemlichkeit. Die Aktivierung eines Länderpakets verursacht kaum zusätzliche Probleme, da jede Regel entweder eine Prüfsumme oder eine Kontextwortprüfung enthält – eine brasilianische CPF-Nummer wird beispielsweise zwei unabhängigen Modulo-11-Prüfungen unterzogen, und eine US-Sozialversicherungsnummer ist nur dann aussagekräftig, wenn die Wörter „SSN“ oder „Sozialversicherung“ daneben stehen. Der Grund, warum diese Funktion standardmäßig aktiviert sein *muss,* ist jedoch nicht technischer Natur. Der Schutz sollte nicht davon abhängen, ob der Autor von der Existenz des Kontrollkästchens wusste. Wer eine Präsentation mit amerikanischen oder südafrikanischen personenbezogenen Daten öffnet, benötigt die Prüfung am dringendsten in dem Moment, in dem er am wenigsten daran denkt.

*Sie können einzelne Länderpakete weiterhin unter Einstellungen → Sicherheit* deaktivieren , falls sich ein Paket als zu störungsanfällig für Ihre Arbeit erweist.

In den Niederlanden geht die Prüfung über die BSN hinaus: Geprüft werden die alte Umsatzsteuer-Identifikationsnummer eines Einzelunternehmers, die Ausländeridentifikationsnummer (V-Nummer), die BRP-Verwaltungsnummer (A-Nummer), die BIG-Nummer eines Pflegefachmanns, der AGB-Code und die Aktenzeichen der Polizei. Nur die Umsatzsteuer-Identifikationsnummer ist alleinstehend relevant. Die Kombination aus `NL` neun Ziffern und `B` zwei weiteren Ziffern ist einzigartig. Bestehen diese neun Ziffern die 11-stellige Prüfung, handelt es *sich um* die BSN des Inhabers – genau deshalb ist die alte Nummer verdächtig und die nach 2020 eingeführte neue Nummer unproblematisch. Die anderen fünf Nummern bestehen aus acht, zehn oder elf Ziffern und benötigen daher aus demselben Grund wie die BSN ein Kontextwort: `Order number 20250131` Sie ähneln einem AGB-Code.

Die A-Nummer hat absichtlich keine Prüfsumme. Oft wird zwar behauptet, eine zu haben, doch keine öffentliche Quelle von RvIG belegt dies, und ein Raten würde dazu führen, dass echte A-Nummern abgelehnt werden. Für eine Datenschutzprüfung ist eine übersehene persönliche Nummer schwerwiegender als eine einzige Warnung.

<a id="keys-tokens-and-password-hashes"></a>

### Schlüssel, Token und Passwort-Hashes

Die meisten Geheimnisse werden an ihrer Struktur erkannt: Ein AWS-Schlüssel beginnt mit ` aws.aws` `AKIA`, ein GitLab-Token mit `gitlab.gitlab` und `glpat-` ein privater Schlüssel mit `-----BEGIN` `gitlab.gitlab`. Diese Präfixe kommen sonst nirgends vor und benötigen daher keine weiteren Nachweise. Die Prüfung liest außerdem Azure-Verbindungszeichenfolgen und SAS-Token, Passwort-Hashes (bcrypt, argon2, sha512-crypt und NTLM in der Form, die ein Dump erzeugt) sowie den TOTP-Seed hinter einem Zwei-Faktor-QR-Code – letzterer ist wichtig, da jeder, der den Seed besitzt, dieselben Codes generieren kann wie Sie.

Eine Regel funktioniert anders. **Wenn ein Schlüssel oder ein Passwort** kein Präfix hat, wird die Zufälligkeit gemessen. Da Zufälligkeit in technischen Präsentationen allgegenwärtig ist, wird nur dann eine Meldung ausgegeben, wenn ein Wort wie „Schlüssel“, „Token“ oder „Passwort“ in der Nähe vorkommt, und es handelt sich dabei nie um mehr als einen informativen Hinweis. Commit-Hashes, UUIDs und Prüfsummen werden gänzlich ausgeschlossen – auch sie sind zufällig, und ihre Ausgabe würde dazu führen, dass man die gesamte Kategorie ignoriert.

<a id="making-certain-findings-block-the-export"></a>

### Bestimmte Feststellungen blockieren den Export

Standardmäßig wird selbst eine *bestimmte* Treffermeldung – beispielsweise eine BSN, eine IBAN oder eine E-Mail-Adresse – als Warnung angezeigt, die Sie lesen und ignorieren können. Unter *Einstellungen → Sicherheit können Sie* **die Option „Bestimmte Treffermeldungen als Fehler behandeln“** aktivieren . In Kombination mit der Einstellung, die den Export bei Fehlern blockiert, wird die Datenschutzprüfung dadurch zu einer echten Sicherheitsmaßnahme.

Diese Funktion ist absichtlich standardmäßig deaktiviert. Durch das Aktivieren ändert sich die Bedeutung einer bestehenden Einstellung, und niemand sollte feststellen, dass der Export plötzlich abbricht, nur weil er die App aktualisiert hat. Nur *bestimmte* Ergebnisse werden aktualisiert; wahrscheinliche und mögliche bleiben unverändert, da das Blockieren aufgrund eines Fehlalarms einen Export verhindert, den man nicht erzwingen kann.

<a id="why-the-yardstick-is-the-gdpr-not-the-local-law"></a>

### Warum die DSGVO und nicht das lokale Recht als Maßstab dient

Für Länder außerhalb Europas OciDeck Sie folgt bewusst nicht der lokalen Definition von personenbezogenen Daten. Das US-Recht beispielsweise ist sektorspezifisch – unterschiedliche Regeln für Gesundheit, Finanzen, Bildung – und arbeitet mit einer Liste *von Kategorien*. Die DSGVO hingegen basiert auf einem offenen Ansatz: Alle Informationen, die sich auf eine identifizierbare natürliche Person beziehen, fallen darunter.

Dieser Unterschied ist nicht akademischer Natur; er verändert, was als verdächtig eingestuft wird:

- **Gesundheitskennungen zählen zu den Daten besonderer Kategorie.** Eine Medicare-Nummer oder eine Anbieternummer gehört in den USA und Australien zur Routineverwaltung. Gemäß der DSGVO handelt es sich um Gesundheitsdaten. OciDeck behandelt es so.
- **Eine maskierte Nummer ist immer noch eine Nummer.** Die Angabe „Die letzten vier Ziffern der Sozialversicherungsnummer“ gilt in der amerikanischen Praxis als ausreichend maskiert. Nach einem offenen System verweisen diese vier Ziffern neben einem Namen oder Geburtsdatum weiterhin auf eine Person – so `XXX-XX-1234` wird es auch angegeben.
- **Eine Steuernummer kann mehr aussagen als nur die Steuerzahlung.** Eine US-amerikanische ITIN identifiziert jemanden, der Steuern zahlt, aber keinen Anspruch auf eine Sozialversicherungsnummer hat, was Aufschluss über den Aufenthaltsstatus gibt.

Das Umgekehrte gilt ebenfalls. Eine indische PAN-Karte kodiert die *Art* des Inhabers im vierten Buchstaben, und nur einer dieser Werte steht für eine natürliche Person – daher wird die PAN eines Unternehmens überhaupt nicht gemeldet. Die korrekte Definition von personenbezogenen Daten hat also in beide Richtungen Auswirkungen.

<a id="beyond-identification-numbers"></a>

### Über die Identifikationsnummern hinaus

Die Länderpakete umfassen nationale Identifikationsnummern. Einige andere Familien funktionieren unabhängig davon, welche Länder Sie aktiviert haben, da das, was sie erkennen, keine Nationalität besitzt.

**Zahlungskarten.** Eine Kartennummer wird drei Kriterien gleichzeitig erfüllen: Sie muss zwischen 13 und 19 Ziffern *lang sein, exakt* dem Nummernblock eines bekannten Kartenausstellers (Visa, Mastercard, Amex, Discover, JCB, UnionPay, Maestro) entsprechen und den Luhn-Test bestehen. Der Luhn-Test allein ist viel zu ungenau – nur etwa jede zehnte zufällige Ziffernfolge besteht ihn – und eine Nummer, die den Luhn-Test besteht, aber keinem Kartenaussteller zugeordnet ist, ist keine Kartennummer, sondern ein Zufall. Die offiziellen Testnummern der Kartenaussteller werden, wie alle anderen bekannten Beispielwerte, ignoriert.

Ein Sicherheitscode wird nur dann angezeigt, wenn im selben Text eine gültige Kartennummer steht. Die drei Ziffern nach „CVV“ haben allein keine Bedeutung; erst *in Verbindung mit der Kartennummer* stellen sie eine gültige Zahlungsanweisung dar – und erst dann wird der Code angezeigt.

**Reisedokumente.** Die maschinenlesbare Zone am unteren Rand eines Reisepasses oder Personalausweises wird in allen drei ICAO-Layouts erkannt – zwei Zeilen mit 44 Zeichen, zwei mit 36 Zeichen und drei mit 30 Zeichen. Jede Prüfziffer muss korrekt sein, einschließlich der zusammengesetzten Prüfziffer, die die anderen überlagert. Ein Kontextwort ist nicht erforderlich: Vier ineinandergreifende Prüfziffern verhindern, dass normaler Text durchgelassen wird. Umgekehrt bedeutet eine einzige falsche Ziffer, dass die Zone überhaupt nicht erkannt wird. Ein handkopierter oder per OCR erfasster Bereich mit einem Tippfehler bleibt unbemerkt – ein bewusst gewählter Kompromiss: Lieber ein übersehener Scan als ein Scanner, der bei jeder Tabelle mit Großbuchstaben „Reisepass!“ ruft.

**Digitale Spuren.** IP-Adressen (v4 und v6), MAC-Adressen, IMEI- und SIM-Nummern, Werbe-IDs und Social-Media-Profile.

Die Bereiche, die genau für die Dokumentation benötigt werden, werden übersprungen – `192.0.2.x` Loopback `2001:db8::`, Broadcast, Multicast, Link-Local. Ein Scanner, der diese Bereiche markiert `192.0.2.1`, markiert die Beispiele in seinem eigenen Handbuch. Versionsnummern werden ebenfalls übersprungen: `v1.2.3.4` Sie `versie 10.0.19041.1` sehen Adressen zum Verwechseln ähnlich und kommen in technischen Präsentationen viel häufiger vor als in der Realität.

Eine private Adresse (z. B. `10.x` 127 `192.168.x`, 127 und der zugehörige Carrier-Grade-Bereich) wird eher als Hinweis denn als Warnung gemeldet. Es handelt sich um interne Infrastruktur, nicht um eine Person – dennoch stellt ein interner Adressplan auf einer öffentlichen Folie ein Datenleck dar und wird daher nicht stillschweigend veröffentlicht.

Zwei Kollisionen sind erwähnenswert, da sie scheinbare Lücken erklären. Eine IMEI besteht aus 15 Ziffern mit gültigem Luhn-Code; ebenso eine American-Express-Kartennummer, und American Express ist das einzige System mit 15 Ziffern. Nummern, die mit 10 `34` oder 10 beginnen `37`, unterliegen daher der Kartenregel, was bedeutet, dass eine echte IMEI in diesem Bereich nicht als solche gemeldet wird. Eine SIM-Teilnehmernummer hat hingegen keine Prüfsumme und benötigt daher ein Kontextwort („imsi“, „sim“, „abonnee“, „subscriber“) in der Nähe, um gezählt zu werden.

Eine Werbe-ID ist eine UUID, und eine reine UUID kann genauso gut ein Sitzungsschlüssel, ein Dateiname oder ein Datenbankeintrag sein. Sie wird nur dann gemeldet, wenn daneben „idfa“, „gaid“, „advertising“ oder eine Geräte-ID steht.

Bei Social-Media-Profilen zählen Links zu LinkedIn, X, Facebook, Instagram, Telegram und Mastodon, ebenso wie einfache Links `@handle`. **GitHub hingegen nicht.** Ein `github.com/…` Link in einer technischen Präsentation verweist fast immer auf ein Repository und nicht auf eine Person – dies wurde durch die fehlerhafte Analyse der Projektdokumentation sofort bestätigt. Code-Anmerkungen wie `\<script\>` `@Override` und `@param` `\<script\>` werden aus demselben Grund ausgeschlossen. Ein Profil wird als *wahrscheinlich* und nicht *sicher* gemeldet, da die Existenz des Profils sicher ist, die Zugehörigkeit zu einer natürlichen Person jedoch nicht – auch Organisationen haben Konten, weshalb eine Profil-URL allein noch keinen Fall nach Artikel 9 begründet.

**Fahrzeugzulassungen.** Niederländische Kennzeichen, in den durch Bindestriche getrennten Seitencodes, nur mit einem vorangestellten Kontextwort: „kenteken“, „nummerbord“, „voertuig“, „auto“ – auch in Englisch, Deutsch, Französisch, Spanisch und Italienisch, da eine Präsentation in jeder dieser Sprachen verfasst sein kann. Das Kontextwort ist obligatorisch und nicht nur hilfreich, da `XX-99-99` es gleichermaßen Artikelcode, Versionskennzeichen oder Raumnummer sein kann; das Muster allein schließt nahezu nichts aus. Kombinationen, die das RDW nie ausgibt (Buchstabengruppen, die als Wörter gelesen werden), werden nicht berücksichtigt. Zwei der neuesten Seitencodes werden noch nicht behandelt.

**Koordinaten.** Ein Dezimalpaar zählt, wenn es auf beiden Seiten mindestens vier Nachkommastellen hat. Das entspricht der gesamten Länge eines Tores und ist ausreichend: Vier Nachkommastellen entsprechen etwa elf Metern, und niemand gibt eine Umsatzangabe oder eine Messung so an. Weniger Nachkommastellen deuten eher auf ein Dorf als auf eine Haustür hin, und dann handelt es sich nicht mehr um personenbezogene Daten. `geo:` URIs, Plus-Codes und what3words-Adressen (drei durch Punkte getrennte Wörter hinter drei Schrägstrichen) werden ebenfalls erkannt; ein Plus-Code bleibt ein Hinweis, da sein Alphabet mit einem Produktcode kollidieren kann. „Exakt“ `0,0` wird ignoriert – das bedeutet in fast jedem System „kein Standort bekannt“. Koordinaten in Kartendaten werden nicht gescannt, da Kartenwerte in einem eigenen Feld gespeichert sind und nicht aus dem Text erraten werden müssen.

**Geburtsdaten.** Diese benötigen ein Kontextwort innerhalb der vorhergehenden Wörter – „Geburtsdatum“, „geboren“, „Geburtsdatum“, „Dob“ und deren Entsprechungen in den anderen Sprachen. Ein Datum ist die gebräuchlichste Zahlenform in Geschäftspräsentationen: Veröffentlichungen, Fristen, Quartale, Besprechungen. Eine Überprüfung, die jedes Datum auflistet, würde im Wesentlichen den Kalender auswerten. Sowohl „Jahr“ `31-12-1980` als auch `12 maart 1980` „Jahr“ sind verständlich; das Jahr muss vierstellig sein und zwischen 1900 und 2035 liegen, um historische Listen und Tippfehler zu vermeiden.

<a id="who-a-criminal-law-finding-is-about"></a>

### Worum es in einem strafrechtlichen Urteil geht

Wenn die Überprüfung strafrechtliche Daten meldet, versucht sie zu erkennen, *wessen* Rolle sie liest: **Verdächtiger**, **Anzeigender, Opfer** oder **Zeuge**. Jemanden als Verdächtigen und als Anzeigenden zu nennen, führte früher zu einer identischen Meldung, obwohl dies rechtlich und menschlich zwei völlig unterschiedliche Dinge sind – und der Anzeigende ist die Person, die von einem Datenleck am stärksten betroffen ist.

Drei Dinge gewährleisten die Korrektheit dieser Aussage. Sie gilt ausschließlich für strafrechtliche Feststellungen, denn nur dort ist die Frage aussagekräftig: Eine Diagnose hat keinen Verdächtigen. Die Rolle wird aus dem Satzteil abgeleitet, in dem der Wert enthalten ist, und durch Formulierungen wie „aber“, „jedoch“, „obwohl“ und ähnliche Ausdrücke abgekürzt. So wird beispielsweise durch *die Aussage „Der Verdächtige gab an, die Klägerin habe gelogen“* nicht eine einzige Rolle im gesamten Satz definiert. Und wenn in derselben Aussage Hinweise auf mehrere Rollen auftauchen, lautet die Antwort: **keine Rolle** – *„Der Verdächtige und die Klägerin kannten einander“* nennt zwei, also keine.

Die letzte Entscheidung ist die entscheidende. Die verlockende, zweigleisige Lösung – Verdächtiger oder nicht – ist genau falsch: Wenn man raten muss, ist der kostspielige Fehler nicht „Ich weiß es nicht“, sondern „Ich habe einen Anzeigenerstatter als Verdächtigen bezeichnet“. Eine zweigleisige Lösung erzwingt diesen Fehler, da es keine dritte Möglichkeit gibt. Messungen dieser Art der Rollenerkennung ergaben eine Genauigkeit von etwa der Hälfte der Genauigkeit der Datenanalyse selbst. Dies ist keine Grundlage für die Gewissheit über die Rolle einer Person in einem Strafverfahren.

Die Rolle ändert lediglich den Wortlaut der Mitteilung – gleiche Schwere, gleiche Schwärzung, gleiches Exportgate.

<a id="a-special-category-datum-is-a-statement-not-a-word"></a>

### Ein Datum einer Sonderkategorie ist eine Aussage, kein Wort.

Wenn Gesundheits-, Straf-, Religions- oder Gewerkschaftsdaten auf eine Person auf derselben Folie zurückgeführt werden können, wird die **gesamte Zeile** geschwärzt, nicht nur das auslösende Schlüsselwort. Würde man nur das Wort schwärzen, bliebe Folgendes übrig:

> Marieke de Vries meldete sich mit einem ████████ krank

— Der Name steht noch da, die Krankschreibung steht noch da. Nichts wurde entfernt; ein Wort wurde unkenntlich gemacht. So lautet die ganze Aussage.

Dieselbe Regel gilt für Adressen, aus demselben Grund. Eine Wohnadresse wird von der Straße bis zum Ort in einem Schritt geschwärzt, niemals stückweise – damit man …

> Wohnadresse: ████████

Und niemals eine leere Postleitzahl, bei der Straße und Ortsname beidseitig noch lesbar sind. Eine Postleitzahl allein ist ein Hinweis; eine Postleitzahl mit Hausnummer verweist auf eine bestimmte Haustür. Folgt also auf eine Hausnummer eine Postleitzahl, wird die gesamte Adresse verwendet – unabhängig davon, ob der Straßenname auf etwas endet, das die App als Straße erkennt. Die Kennzeichnung bleibt absichtlich sichtbar: Man soll erkennen können, *dass* ein Teil der Adresse entfernt wurde.

(Sie finden in diesem Handbuch nirgends eine vollständige Musteradresse. Die Testsuite scannt diese Dokumente mit dem Scanner selbst, und eine realistisch aussehende Adresse in einem Handbuch kann ein Scanner nicht von einer echten Adresse unterscheiden.)

<a id="a-redacted-photo-looks-redacted"></a>

### Ein geschwärztes Foto sieht geschwärzt aus

Bilder, Videos und Audiodateien können nicht überprüft werden – die Bildprüfung erkennt *Gesichter*, übersieht aber nachweislich einige. Daher verliert eine Folie, die zum *Ausblenden von Inhalten* vorgesehen ist, ihre gesamten Medien, anstatt dass ein Teil davon mit einem Rahmen überdeckt wird.

Stattdessen erscheint ein schwarzer Schwärzungsblock mit der Aufschrift „ **Geschwärzt** “, in der gleichen visuellen Sprache wie die `████` Blöcke im Text. Nicht der hellgraue Platzhalter „Bild“, den man auf Folien sieht, auf denen noch kein Bild ausgewählt wurde – das würde eher auf Vergesslichkeit als auf eine bewusste Entscheidung hindeuten, und der Empfänger der Präsentation könnte die beiden nicht unterscheiden. Ihre Datei behält ihr Bild; dies betrifft nur die Anzeige und den Export.

<a id="it-is-an-aid-not-a-guarantee"></a>

### Es handelt sich um eine Hilfestellung, nicht um eine Garantie.

**Die Überprüfung garantiert nicht, dass alles gefunden wird; sie verringert jedoch das Risiko eines unbeabsichtigten Datenlecks.** Das ist das gesamte Versprechen, und es ist bewusst das weniger umfassende der beiden, die Sie vielleicht erwartet hätten.

Die Prüfung liest keinen Text in **Bildern**, öffnet keine **verknüpften Dateien** und kann sensible Informationen nur anhand eines erkennbaren Musters erkennen. Eine Folie ohne Befund bedeutet, dass *wir* nichts gefunden haben – nicht, dass die Folie als unbedenklich eingestuft wurde. Die grüne Meldung „ *Bereit zum Export“* bedeutet, dass die Prüfungen keine Auffälligkeiten ergeben haben; sie bedeutet nicht, dass die Präsentation sicher versendet werden kann.

Die Entscheidung darüber, was Sie teilen, und die damit verbundene Verantwortung bleiben also bei Ihnen. Ein Tool, mit dem Sie diese Beurteilung auslagern könnten, wäre gefährlicher als gar kein Tool – Sie würden aufhören zu suchen.

<a id="images-recognisable-faces"></a>

### Bilder: erkennbare Gesichter

Die Überprüfung analysiert auch die **Bilder** auf Ihren Folien. Ein Bild, auf dem eine Person erkennbar ist, stellt personenbezogene Daten dar, selbst wenn kein Name angegeben ist – und der Textscanner kann diese Daten niemals finden, da er nur das Bild selbst sieht `mem:11162735-…`.

Es läuft auf diesem Gerät und erkennt **Anwesenheit, niemals Identität**: OciDeck Es wird lediglich die Anzahl der Gesichter gespeichert und der Rest verworfen. Nichts wird gespeichert oder verglichen. Daher fällt dies nicht unter Artikel 9 der Biometrie – siehe PRIVACY.md.

Lesen Sie den Wortlaut sorgfältig, denn er ist präzise. Es ist **von Gesichtern** die Rede, nicht von Personen. Jemand, der von hinten, im Profil oder mit dem Kopf außerhalb des Bildausschnitts fotografiert wurde, wird nicht erfasst. Da die Zählung daher weder zu niedrig noch zu hoch ausfällt, lautet die Aussage „mindestens N“ anstatt einer exakt klingenden Zahl.

Ein Bild in einem Format, das die Prüfung nicht lesen kann – dem **HEIC-Bilddateiformat, dem Standardformat des iPhones – wird als** *nicht geprüft* gemeldet , niemals als *„nichts gefunden* “. Ein grünes Ergebnis darf niemals mit „Auf diesem Bild ist niemand“ verwechselt werden.

Dies ist die schwerste Prüfung OciDeck Da diese Funktion aktiv ist, verfügt sie über einen eigenen Schalter unter *Einstellungen → Sicherheit*, neben dem Hauptschalter. Wenn sie deaktiviert wird, bleibt die Textprüfung aktiv.

**Im Browser wird diese Prüfung überhaupt nicht ausgeführt.** Sie benötigt eine native Bibliothek, die die Webplattform nicht besitzt, daher die Webversion von OciDeck Die App prüft nur Text. Der Schalter ist nicht die Ursache, und seine Aktivierung ändert daran nichts. Anstatt stillschweigend keine Gesichter zu melden, lässt die App die Bildprüfung in der Liste der durchgeführten Prüfungen aus – man muss diese Liste aber einsehen, um sie zu finden. Wenn Sie mit Fotos von Personen arbeiten, verwenden Sie dafür die Desktop-Version. Siehe „Was die Browserversion nicht kann“ weiter unten.

Etwas gefunden, das Sie loswerden möchten? Setzen Sie es in doppelte eckige Klammern – siehe unten.

<a id="choose-the-dlp-export-behavior"></a>

### Wählen Sie das DLP-Exportverhalten aus

Unter **Einstellungen → Sicherheit → Datenschutz (DLP)** wählen Sie **„Vor dem Export warnen“** oder **„Export blockieren“**. Beide Profile aktivieren den lokalen Scan und behalten Ihre Länderpakete, die Image-Prüfung, deaktivierte Regeln und Ausnahmen für die eigene Identität bei. Beim Blockieren werden bestimmte Ergebnisse als Fehler markiert. Die aktive Zusammenfassung erläutert das Ergebnis; nicht behobene **Fehler** müssen behandelt werden, bevor ein blockierter Export fortgesetzt werden kann. Unklare Ergebnisse und Daten ohne erkennbares Muster garantieren keine Erkennung.

Das Deaktivieren der Haupt-Datenschutzprüfung deaktiviert diese Exportrichtlinie für Präsentationen; das zugehörige Dropdown-Menü ist dann nicht mehr verfügbar, und in der Zusammenfassung wird angezeigt, dass der Schutz deaktiviert ist. Der Dokumentenexport verfügt über eine eigene obligatorische Datenschutzprüfung; das Deaktivieren der Prüfungen während der Bearbeitung deaktiviert diese Dokumentenexportprüfung nicht. Eine Domänenausnahme blendet auch die Daten von Kollegen in dieser Domäne aus; fügen Sie daher nur bewusste Ausnahmen hinzu.

*(Hinzugefügt am 08.11.2026: Profile sorgen dafür, dass die bestehenden Scan-, Schweregrad- und Exporteinstellungen zusammenarbeiten, ohne Ausnahmen stillschweigend zurückzusetzen.)*

<a id="what-to-do-with-a-finding"></a>

## Was tun mit einem Fund?

Ein Ergebnis ist kein Urteil. Ein Polizeibericht enthält definitionsgemäß personenbezogene Daten; ein Penetrationstestbericht enthält definitionsgemäß erfasste Zugangsdaten. Das Tool sollte diesbezüglich keine Einwände erheben – es sollte Ihnen aber ermöglichen, Ihre Entscheidung mitzuteilen, und es sollte den *Empfänger* darüber informieren, welche Daten er in Händen hält.

Unter **den Folieneinstellungen** (das Zahnradsymbol in der Editorkopfzeile) bietet jede Folie Folgendes:

| Einstellung | Was geschieht |
| --- | --- |
| **Folgen Sie der Präsentation** | Die präsentationsweite Einstellung übernehmen (Standardeinstellung). |
| **Nur Bericht** | Die Ergebnisse bleiben im Qualitätsausschuss; auf der Folie wird nichts angezeigt. |
| **Akzeptieren** | Die Daten gehören hierher. Der Hinweis verschwindet. Auf der Folie ändert sich nichts. |
| **Akzeptieren + Warnung** | Die Daten bleiben erhalten, und die Folie erhält ein Gütesiegel **für personenbezogene Daten** – das PrivacyKat-Schild neben der TLP-Kennzeichnung –, das in die PDF-, PPTX- und HTML-Dateien übernommen wird. Jeder, der die Präsentation erhält, weiß, welche Daten er hat. |
| **Aus der Anzeige entfernen und exportieren** | Die gefundenen Daten wurden in der Präsentation, im Publikumsfenster, im PDF, PPTX, HTML, den Sprechernotizen und den Dokumentmetadaten geschwärzt. Markdown Der Originaltext bleibt erhalten. Die Editorvorschau zeigt weiterhin *Ihren* Text an, sodass Sie ihn bearbeiten können – siehe unten für den Schalter, der die andere Version anzeigt. |

Die gleichen vier Werte gelten für die gesamte Präsentation ( `privacy:` im Vorspann). Eine Folie **überschreibt** die Präsentation – anders als bei TLP, wo die strengere Stufe Vorrang hat. Eine Präsentation, die auf *Akzeptanz* eingestellt ist (das gesamte Briefing ist bekannt), bei der aber eine Folie *ausgelassen werden* soll (dieses Detail ist für niemanden relevant), muss einfach funktionieren, und der Autor dieser Folie weiß das am besten.

<a id="showing-part-of-the-data-without-losing-any-of-it-view-limits"></a>

### Anzeige eines Teils der Daten, ohne dass Daten verloren gehen (Anzeigebeschränkungen).

Eine aus einem großen Datensatz erstellte Folie mit Stichpunkten, Tabellen oder Diagrammen – beispielsweise aus Tausenden importierter Zeilen oder Messungen eines ganzen Jahres – kann nicht alle Daten übersichtlich darstellen. Bis Version 672 war das Löschen von Daten die einzige Möglichkeit, eine nutzbare Folie zu erhalten. **Die Option „Daten löschen“** in den Folieneinstellungen bietet die nicht-destruktive Lösung: Legen Sie eine maximale Anzahl sichtbarer Elemente fest, wählen Sie *die anzuzeigenden* Elemente aus (erstes oder letztes in der Reihenfolge der Quelle; höchster oder niedrigster Wert einer ausgewählten Tabellenspalte oder Diagrammreihe) und entscheiden Sie, was mit den übrigen Elementen geschieht – ausgeblendet, aber erhalten, oder in einer Gesamtsumme zusammengefasst, *sofern* dies sinnvoll ist (Balken-/Kreisdiagramme, numerische Spalten). Eine optionale Zeile „Anzahl der Gesamtwerte“ signalisiert dem Publikum, dass es sich um eine Auswahl handelt. Derselbe Text wird auch für die Barrierefreiheitskennzeichnung und jeden Export verwendet. In einer Tabelle wird er als Beschriftung unter dem Raster angezeigt, anstatt in einer eigenen Zelle, sodass er weder als Daten interpretiert wird noch die Spaltenproportionen verzerrt.

Die Begrenzung ist eine *Projektion*: Vorschau, Präsentation, PDF, PPTX und HTML zeigen alle dieselbe Auswahl, während die Datei die vollständigen Daten enthält – speichern, erneut öffnen, und alles ist weiterhin bearbeitbar. Der Editor zeigt an, wie viele Daten vorhanden sind und wie viel angezeigt wird, warnt, wenn eine Sortierspalte keine Zahlen enthält, und ein auf „Höchste“ eingestelltes Zeitreihendiagramm sortiert die Werte standardmäßig nach dem *letzten Wert*, da eine Wertsortierung die Chronologie zerstören würde. Gleiche Werte behalten ihre ursprüngliche Reihenfolge, sodass eine Präsentation bei jedem erneuten Öffnen dieselben Top-N-Werte anzeigt.

<a id="seeing-it-before-you-send-it"></a>

### Es vor dem Absenden ansehen

Eine Folie, die zum *Ausblenden* vorgesehen ist, wird nun oberhalb der Vorschau entsprechend gekennzeichnet, und der Hinweis beschreibt beide Seiten des zu erwartenden Ablaufs: Die gefundenen Daten werden geschwärzt, **und alle Bilder, Videos und Audiodateien dieser Folie werden entfernt** – die zweite Seite ist die kostspieligere Überraschung, da eine Folie, die beim Export plötzlich leer ist, eher wie ein Fehler als wie eine beabsichtigte Entscheidung wirkt. Markdown In dieser Datei wird alles gespeichert.

Neben dem Hinweis befindet sich ein Schalter **„Ansicht für andere / Mein Text“**. Dadurch wird die aktuelle Folie mit derselben Projektion dargestellt, die auch für die Präsentation und den Export verwendet wird. So können Sie das Ergebnis vor der Dateierstellung überprüfen. Diese Funktion ist **standardmäßig deaktiviert** und wird nur auf Folien angezeigt, die überprüft werden müssen. Sie dient der Kontrolle und ist nicht als Arbeitsmodus gedacht: Ein Autor, der seinen eigenen Satz nicht sieht, kann ihn auch nicht korrigieren. Die Bearbeitungsfelder neben der Vorschau zeigen immer Ihren eigenen Text an.

Damit wird eine leicht zu übersehende Lücke geschlossen. Bisher versprach das Label Schwärzung, die Anzeige änderte sich jedoch nicht, und die erste ehrliche Antwort kam aus der PDF-Datei – zu diesem Zeitpunkt war die Datei bereits erstellt. *(Hinzugefügt am 22.07.2026.)*

<a id="before-you-export"></a>

### Bevor Sie exportieren

Falls die Präsentation noch Ergebnisse enthält, über die Sie noch nicht entschieden haben, OciDeck Vor dem Schreiben der Datei wird angezeigt, wie viele Anfragen noch offen sind und – genauso wichtig – wie viele bereits bearbeitet *wurden* (akzeptiert, verwarnt, redigiert). Sie können diese Angabe bewusst ignorieren.

Unter *Einstellungen → Sicherheit* können Sie festlegen, dass **nichts passiert** oder dass **der Export blockiert wird,** bis zu jedem bestimmten Ergebnis eine Auswahlmöglichkeit besteht. Die Blockierung wird direkt am Export-Engpasspunkt durchgesetzt, nicht erst im Dialog: Ein Kontrollpunkt, der nur in einem Dialog existiert, ist kein Kontrollpunkt.

Auch die **Statusleiste** enthält diese Option neben den Optionen für Klassifizierung und Qualität: Sie zählt die Ergebnisse, für die noch keine Auswahl getroffen wurde, und färbt sich rot, sobald die Option zum Blockieren aktiviert ist. Früher konnte dort „ *Bereit zum Export“* grün angezeigt werden, obwohl eine blockierende Datenschutzoption nur einen Klick entfernt war – die Statusleiste versprach also genau das Gegenteil dessen, was der Export bewirken würde. Das ist nun nicht mehr möglich.

Der Sinn des Tores ist klar und muss erwähnt werden: **Es bestraft nicht personenbezogene Daten an sich, sondern *unbemerkte* personenbezogene Daten.** Eine polizeiliche Einsatzbesprechung, bei der alles bewusst akzeptiert wird, verläuft geräuschlos – sonst würde man nur eines lernen: dass dieser Dialog per Klick geschlossen werden kann. Auch informative Hinweise verzögern den Export nie; wir haben selbst gesagt, dass wir uns da nicht ganz sicher sind.

<a id="switching-off-a-single-rule"></a>

### Abschalten einer einzelnen Regel

Wenn eine Regel bei Ihren Inhalten immer wieder zu Fehlern führt – beispielsweise ein Bestellnummernformat, das die BSN-Prüfung auslöst –, klicken Sie direkt im entsprechenden Eintrag auf **„Diese Regel nie wieder melden“. Die Regel wird deaktiviert und bleibt deaktiviert. Sie können sie unter** *„Einstellungen“ → „Sicherheit“* wieder aktivieren . Dort werden deaktivierte Regeln als Chips angezeigt.

Dieser Ausweg ist wichtiger, als es zunächst scheint. Ohne ihn bleibt als einziger Ausweg aus einer unübersichtlichen Regel die Abschaltung der gesamten Prüfung – und in der Praxis ist das eine Einbahnstraße: Einmal abgeschaltet, lässt sie sich nicht wieder aktivieren. Ein präziser Schalter sorgt dafür, dass alles andere weiterhin funktioniert.

**Eine deaktivierte Regel wird ebenfalls nicht geschwärzt.** Das ist beabsichtigt und steht im Gegensatz zum unten beschriebenen Hauptschalter. Der Hauptschalter signalisiert „ *Nicht stören“*, was keine Bewertung Ihres Inhalts darstellt. Daher wird bei einer Präsentation, die auf „ *Auslassen“* eingestellt ist, weiterhin geschwärzt. Das Deaktivieren einer Regel bedeutet hingegen, dass *diese Regel in Bezug auf meinen Inhalt falsch ist* – und dies zu respektieren bedeutet, dass wir ihn auch nicht schwärzen dürfen. Jemand, der die BSN-Prüfung deaktiviert, weil seine Bestellnummern diese auslösen, möchte nicht, dass diese Bestellnummern im Export geschwärzt werden.

<a id="rules-that-start-out-off"></a>

### Regeln, die von Anfang an

Drei der wichtigsten Kategorien gemäß Artikel 9 – politische Meinung, ethnische Herkunft und sexuelle Orientierung – sind **standardmäßig deaktiviert**. Nicht etwa, weil sie weniger relevant wären, sondern weil ihre Schlüsselwörter im alltäglichen Geschäftsjargon viel zu häufig vorkommen. Eine Folie zur Diversitätspolitik behandelt zwar *das Thema* Ethnizität, enthält aber keine entsprechenden Daten.

Sie sind vorhanden und können durch Tippen unter *Einstellungen → Sicherheit* aktiviert werden. Diese Entscheidung liegt bei Ihnen, nicht bei uns.

<a id="turning-the-warnings-off-does-not-turn-redaction-off"></a>

### Das Deaktivieren der Warnungen deaktiviert nicht die Schwärzungsfunktion.

Die Datenschutzprüfung lässt sich unter *Einstellungen → Sicherheit* deaktivieren. Dadurch werden **Warnungen** deaktiviert – die Schwärzung selbst jedoch nicht. Eine Präsentation, die vorschlägt, bestimmte Informationen *auszulassen*, lässt weiterhin Daten aus, selbst für jemanden, der keine Benachrichtigung sehen möchte. Andernfalls könnten Sie die Meldungen unterdrücken und Ihre Präsentation unbemerkt weitergeben.

**Ist die Option deaktiviert, ändert sich die Anzeige des Exportstatus.** Im Statusleistensymbol erscheint in Grau die Meldung *„Bereit – Datenschutz nicht geprüft* “, und im Exportdialogfeld wird dasselbe in Worten angezeigt: Es wurde nicht nach personenbezogenen Daten, Daten besonderer Kategorien oder Geheimnissen gesucht. Die Option befindet sich unter *Einstellungen → Sicherheit*. Nichts ist blockiert – Sie haben die Option selbst deaktiviert, es besteht also kein Grund zur Sorge –, aber die Sicherheit entfällt. Ist die Option deaktiviert, liefert der Scanner kein Ergebnis, und von außen betrachtet bedeuten „Wir haben nichts gefunden“ und „Wir haben nicht geprüft“ dasselbe: Die grüne Anzeige „ *Bereit zum Export* “ ist ein leeres Versprechen. Die Anzeige ist grau statt gelb, weil im Feld bereits angezeigt wird, welche Prüfungen durchgeführt wurden, wenn die Anzeige grün ist.

<a id="accepting-is-not-consent-for-an-ai-backend"></a>

### Die Annahme einer Akzeptieren ist keine Zustimmung zu einem KI-Backend.

Wenn Sie die optionale KI-Unterstützung nutzen, werden alle vom Scanner gefundenen Daten entfernt, bevor der Text Ihr Gerät verlässt – **selbst bei Folien, die Sie als akzeptiert markiert haben**. Die Annahme, dass ein Raum einen Namen sehen darf, bedeutet nicht, dass ein Sprachmodell dies ebenfalls darf.

<a id="depth-a-management-version-and-a-technical-one"></a>

## Tiefe – eine Management-Version und eine technische Version

Eine Folie markieren als **Tiefe** In *Optionen pro Folie* Es wird mit dem vollständigen Export übertragen, fehlt aber im komprimierten Export. Der Exportdialog bietet dann Folgendes an **Mit Tiefe** / **Kondensiert**und die Wahl landet im Dateinamen (`…-beknopt.pdf`) aus dem gleichen Grund wie das Schwärzungsprofil: Das Senden der falschen Version ist ein Fehler, den Sie beheben sollten. *sehen*Ich muss es mir nicht merken.

Dies ist eine **dritte, unabhängige Achse**, und genau das ist der Punkt:

| Achse | Die Frage, die es beantwortet |
| --- | --- |
| TLP | *Wer* könnte diese Folie sehen? |
| Redaktion | *Welche Daten* dürfen das Gebäude verlassen? |
| Tiefe | *Wie viele Details* erwartete dieser Leser? |

Eine Folie kann völlig öffentlich sein und dennoch mehr enthalten, als das Management wünscht. Würde man die Details in die Kurzfassung einbeziehen, wäre diese Folie nicht mehr darstellbar – man müsste den Anhang als vertraulich einstufen, um ihn aus der Kurzfassung herauszuhalten, was eine Lüge ist, die später denjenigen schaden wird, der sich auf diese Einstufung verlässt.

Die Auswahlmöglichkeit wird nur dann angezeigt, wenn die Präsentation tatsächlich beide Arten von Folien enthält; andernfalls würde die Option „komprimiert“ entweder die gleiche Datei oder eine leere Datei erzeugen.

**Die Präsentation selbst bleibt unverändert** – sie enthält weiterhin alle Inhalte. Die Kurzfassung ist eine Eigenschaft der von Ihnen übergebenen Präsentation. Wenn Sie mitten im Vortrag feststellen, dass Folien fehlen, ist das keine Verbesserung. Falls Sie die Kurzfassung präsentieren möchten, exportieren Sie diese und verwenden Sie sie.

<a id="quiz-questions-apart-from-the-presentation"></a>

## Quizfragen abgesehen von der Präsentation

Eine **Fragefolie** ist ein Quiz. Im Exportdialog können Sie diese Folien einbeziehen, weglassen oder als separate Datei exportieren. Diese Auswahlmöglichkeit wird nur angezeigt, wenn die Präsentation sowohl eine Fragefolie als auch eine weitere Folie enthält, die dem Publikum präsentiert wird. Andernfalls würde eine der Optionen entweder dieselbe Datei oder eine leere Datei erzeugen.

| Auswahl | Was dabei herauskommt | Dateiname |
| --- | --- | --- |
| **Mit Fragen** | Die aktuelle Darstellung. Dies ist die Standardeinstellung. | unverändert |
| **Ohne Fragen** | Derselbe Export, jedoch ohne die Quizfolien. | endet in `-zonder-vragen` |
| **Nur Fragen** | Nur die Quizfolien. | endet in `-vragen` |

Die Präsentationsdatei selbst bleibt unverändert. Die Fragen werden weiterhin in der Präsentation angezeigt und sind auch im Paket enthalten: Das ist die Quelle, die jemand erneut öffnet. Wenn Sie beide Dateien benötigen, exportieren Sie sie zweimal. Die Dateiendungen machen eine Verwechslung sichtbar.

Eine als „Vertiefungsfrage“ gekennzeichnete Fragefolie wird aus dem komprimierten Export entfernt, auch wenn Sie **nur Fragen** auswählen. Vertiefungs- und Quizfragen sind zwei separate Optionen.

<a id="two-versions-from-one-source"></a>

## Zwei Versionen aus einer Quelle

Wenn eine Präsentation Ergebnisse enthält, fragt der Exportdialog, **für wen dieser Export bestimmt ist**:

| Profil | Was dabei herauskommt |
| --- | --- |
| **Voll** | Nur die von Ihnen als *auszulassenden Daten* werden entfernt. Alles andere bleibt lesbar – so können der Kunde oder der Prüfer die Ergebnisse tatsächlich überprüfen. |
| **geschwärzt** | Alles, was die Überprüfung findet, wird entfernt, auch auf Folien, die Sie freigegeben haben. „Dieser Raum kann es sehen“ ist nicht dasselbe wie „jeder kann es sehen“. |

Dies ist der Kern des Pentest-Berichts, und ohne ihn müssten Sie sich *zwischen* den beiden entscheiden – wobei die vollständige Version immer gewinnt, denn diese muss ja schließlich verschickt werden.

Das Profil wird im **Dateinamen** gespeichert ( `report-geredigeerd.pdf`). Das ist keine rein kosmetische Angelegenheit: Der teuerste Fehler, der bei dieser Funktion passieren kann, ist, die vollständige Kopie an den größeren Kreis weiterzugeben. Ein Fehler sollte sichtbar sein *,* nicht etwas, das man sich merken muss.

Das Schwärzungsmanifest folgt ebenfalls dem Profil, sodass ein geschwärzter Bericht weiterhin anhand der Quelle verifizierbar bleibt. Dieses Manifest besteht aus zwei Dateien, von denen eine nicht übertragen werden darf – siehe „ *Die beiden Manifestdateien“* weiter unten.

<a id="the-two-manifest-files"></a>

### Die beiden Manifestdateien

Wenn beim Export etwas gelöscht wird, erstellt die Desktop-App zwei zusätzliche Dateien neben dem Export. Im Browser enthält die **teilbare ZIP-Datei** `-redactions.json` nur den Bericht und die Schlüsseldatei, die keine Salts enthält. Nachdem der Download angeboten wird, klicken Sie im Exportdialog auf **„Verifizierungsschlüssel herunterladen“, um die Schlüsseldatei** `-redaction-keys.json` separat zu erhalten. Speichern Sie die Schlüsseldatei zusammen mit dem Quellcode, bevor Sie den Dialog schließen: Ein späterer Export erzeugt andere Salts und kann die Schlüssel für diesen Bericht nicht wiederherstellen. Überprüfen Sie, ob beide Downloads angekommen sind. Der Browser kann nicht bestätigen, ob ein Download Ihr Gerät erreicht hat. Senden Sie die Schlüsseldatei niemals weiter und fügen Sie sie nicht der teilbaren ZIP-Datei hinzu.

| Datei | Was ist darin enthalten? | Passt es zu dem Bericht? |
| --- | --- | --- |
| `<name>-redactions.json` | Pro Schwärzung ein Eintrag: eine kurze ID ( `a3f1e2b7`), die zugehörige Regel, die Folie und das Feld sowie eine kryptografische Bestätigung. **Keine Werte, keine Schlüssel.** | **Ja.** Dadurch kann ein Empfänger sagen: „Ich beanstande die Schwärzung a3f1e2b7“, und Sie können beweisen, was dadurch verborgen wurde – ohne die anderen Dokumente öffnen zu müssen. |
| `<name>-redaction-keys.json` | Die gleichen Einträge **plus die Salze**. | **Nein. Niemals.** |

Die Salts sind das gesamte Sicherheitsmerkmal dieses Systems. Eine Commitment-Nummer ist ein SHA-256-Hash `salt ‖ value`; ohne den Salt hat eine Bürgerservicenummer nur eine Milliarde Kandidaten und ist innerhalb von Sekunden ungültig. Gibt man jemandem die Schlüsseldatei zusammen mit dem geschwärzten Bericht, hat man ihm die geschwärzten Werte übergeben – man hat die eigene Schwärzung rückgängig gemacht, und das Dokument *sieht* immer noch geschwärzt aus.

Also: Bewahren Sie `-redaction-keys.json` die Originaldatei am selben Ort auf wie die ungeschwärzte Präsentation. Senden Sie sie standardmäßig an niemanden. Wenn eine bestimmte Schwärzung beanstandet wird, öffnen Sie **diese** – geben Sie ihren Wert und ihre Referenz an, und der Empfänger kann die Verpflichtung selbst neu berechnen. Alle anderen Schwärzungen bleiben geschlossen.

Der Exportdialog benennt beide Dateien vor dem Export. Jede Datei gibt außerdem in einem eigenen `notice` Feld ihren Inhalt an, da Dateinamen beim Umbenennen oder Komprimieren verloren gehen.

Die Namen sind bewusst auf Englisch, im Gegensatz zum `-geredigeerd` Suffix des Exports selbst: Diese Dateien werden an Empfänger in jeder beliebigen Sprache gesendet, und die Unterscheidung der beiden ist der Sinn der Sache.

<a id="redaction-leaving-data-out"></a>

## Schwärzen vertraulicher Daten

Manche Präsentationen enthalten Informationen, die nicht für die Anwesenden bestimmt sind: eine Bürgerservicenummer in einer Polizeibesprechung, abgefangene Zugangsdaten in einem Penetrationstestbericht, die Adresse eines Kunden in einer Schulungspräsentation. Setzen Sie diesen Text in **doppelte eckige Klammern** und OciDeck Es wird bei allem, was angezeigt und exportiert wird, nicht berücksichtigt.

```markdown
The suspect, [[Jan de Vries]], was arrested at [[Kalverstraat 12]].
```

In der Präsentation, im Zuschauerfenster, im PDF, im PPTX und im HTML-Code `████████`– überall dort, wo ein anderer Leser als Sie die Datei sehen kann.

**Ihre eigene Editor-Vorschau bildet die Ausnahme – und das ganz bewusst.** Sie zeigt den Text so an, wie Sie ihn eingegeben haben, inklusive Klammern. Eine Vorschau, die Ihren eigenen Satz schwärzt, lässt Ihnen nämlich nichts zum Bearbeiten. Bei Folien, die zum *Ausblenden* vorgesehen sind, können Sie die Vorschau auf die Version des Empfängers umschalten – siehe „ *Vor dem Senden ansehen* “ oben. *Korrektur vom 22.07.2026: Dieser Absatz begann mit „Auf der Folie“, was den Eindruck erweckte, der Editor hätte ebenfalls alles geschwärzt. Die Miniaturansichten und die Folienliste zeigen aber auch Ihren eigenen Text an.*

<a id="it-is-left-out-not-covered-up"></a>

### Es wird weggelassen, nicht vertuscht.

Das ist der entscheidende Punkt, und genau hier passieren die meisten Fehler beim Schwärzen. Ein schwarzes Rechteck über dem Text ist keine Schwärzung – der Text ist weiterhin in der Datei vorhanden und kann einfach kopiert und eingefügt werden. OciDeck Die Zeichen werden entfernt, *bevor* etwas gerendert oder geschrieben wird, also:

- Die PDF-Datei enthält **keine Textebene** unter den Blöcken – es handelt sich um Pixel;
- Die PPTX **-Sprechernotizen** ( `ppt/notesSlides/…`) enthalten den Wert nicht, obwohl sie in der Datei als Klartext vorliegen und auf der Folie unsichtbar sind;
- Der HTML- **Quelltext** enthält ihn nicht – weder im eingebetteten Code noch darin. Markdown nicht innerhalb eines `<meta>` Tags, nicht hinter einer CSS-Regel;
- Auch die **Dokumentmetadaten** (Titel, Autor, Schlüsselwörter in den PDF/PPTX-Eigenschaften) enthalten es nicht;
- Ein **Bildschirmleseprogramm** kann es nicht lesen, da es den Widget-Baum nie erreicht.

Ein Test in der Testsuite exportiert eine Präsentation mit einem bekannten Wert und sucht diesen an allen entsprechenden Stellen. Wird er gefunden, schlägt der Build fehl.

<a id="a-marked-value-stops-being-reported"></a>

### Ein markierter Wert wird nicht mehr gemeldet.

Die Markierung ist die stärkste Entscheidungsmöglichkeit dieser Funktion: Der Wert wird bedingungslos ausgeblendet, unabhängig von der ausgelösten Regel und dem aktuellen Status des Datensatzes. Die Prüfung warnt daher nicht mehr vor den markierten Daten. Setzt man eine Adresse, eine Bürgerservicenummer, eine IBAN, ein Koordinatenpaar oder eine IP-Adresse in Klammern, verschwindet der entsprechende Eintrag aus dem Qualitätspanel. Die Aufforderung, auf eine bereits getroffene Aktion zu reagieren, führt genau dazu, dass Nutzer die gesamte Prüfung deaktivieren.

**Die Meldung wird pro Position, nicht pro Wert**, stummgeschaltet . Erscheint dieselbe E-Mail-Adresse zweimal auf einer Folie und Sie markieren nur die erste, wird die zweite trotzdem angezeigt – und genau das ist der Sinn. Würde man stattdessen den Text abgleichen, könnte ein einziges Klammerpaar alle Vorkommen stummschalten, und ein vergessen markierter Wert würde unbemerkt aus dem Panel verschwinden – ein Fehler, der letztendlich keine Ergebnisse hinterlässt.

Ein halber Marker ist kein Marker `[[value` oder `value]]` wird als normaler Text gescannt, sodass ein Tippfehler in der Auszeichnungssprache nicht unbemerkt bleiben kann. Ein normaler Markdown Der Link `[text](url)` enthält einfache Klammern und ist davon nicht betroffen.

<a id="what-stays-reported-what-the-slide-is-about"></a>

### Was berichtet wird: Worum geht es in der Folie *?*

Durch das Markieren wird ein Wert ausgeblendet. Der Inhalt der Folie bleibt davon unberührt, und genau darum geht es in den Warnungen in Artikel 9 und 10. Betrachten wir das obige Beispiel:

```markdown
The suspect, [[Jan de Vries]], was arrested at [[Kalverstraat 12]].
```

Name und Adresse wurden aus dem Panel entfernt. Die Folie wird weiterhin als strafrechtlich relevant gemeldet – denn Name `suspect` und `arrested` Adresse lösen diese Warnung aus und sind nach wie vor deutlich sichtbar. Das ist das richtige Ergebnis: Der Satz bleibt ein Satz über ein Strafverfahren, und die Einklammerung der entsprechenden Wörter würde das Thema nur Ihnen, nicht aber dem Leser, verbergen.

Eine vollständig mit Anmerkungen versehene Folie kann also dennoch einen Hinweis gemäß Artikel 9 oder 10 enthalten. Lesen Sie ihn als „Diese Folie behandelt ein sensibles Thema“ und nicht als „Sie haben etwas übersehen“.

<a id="your-file-keeps-the-original"></a>

### Ihre Datei behält das Original.

Die Schwärzung bezieht sich auf das, was Sie *teilen*, niemals auf das, was Sie *speichern*. Markdown Die Datei bleibt auf der Festplatte `[[Jan de Vries]]` exakt so erhalten, wie Sie sie eingegeben haben. Sie können die Klammern später entfernen oder eine vollständige Version für den Kunden und eine redigierte Version für eine breitere Verbreitung aus derselben Quelle erstellen. Das Speichern einer Präsentation nach dem Redigieren ändert nichts an ihrem Inhalt.

<a id="live-table-editing-is-off-on-a-redacted-slide"></a>

### Die Live-Tabellenbearbeitung ist auf einer geschwärzten Folie deaktiviert.

Eine Folie mit Schwärzungen kann während einer Präsentation nicht tabellarisch bearbeitet werden. Der Präsentator schreibt die Änderungen live als Ganzes in die Präsentation zurück, und diese hat zuvor nur die Schwärzungen gesehen – das Zurückschreiben würde Ihre eigenen Daten überschreiben. Eine Oberfläche, die die Daten nicht sehen kann, schreibt sie möglicherweise auch nicht zurück.

<a id="what-it-does-not-do"></a>

### Was es nicht tut

Die Schwärzungsfunktion entfernt nur die markierten Stellen. Sie liest Ihre Bilder nicht: Ein Screenshot mit einem Namen bleibt ein Screenshot mit einem Namen. Und „a“ `~~strikethrough~~` ist keine Schwärzung, sondern eine Formatierung; der Text wird mit der Datei übertragen.

Auch das Markieren macht eine Folie nicht „bereinigt“. Es unterdrückt lediglich die Meldung für den markierten Wert, und nichts weiter: Die themenbezogenen Warnhinweise bleiben bestehen, und ein nicht markierter Wert wird weiterhin gefunden und gemeldet.

<a id="presenting"></a>

## Präsentieren

Starten Sie den Vollbild-Präsentator über die Symbolleiste. **Die Präsentation beginnt auf der Folie, auf der Sie sich gerade befanden.** Wenn Sie beispielsweise auf Folie 12 auf „Wiedergabe“ klicken, wird die Präsentation ab Folie 12 und nicht von Anfang an fortgesetzt. Wird diese Folie übersprungen oder ausgeblendet, wird automatisch zur nächsten sichtbaren Folie gewechselt. Um von einer anderen Folie aus zu präsentieren, ohne vorher dorthin navigieren zu müssen, klicken Sie mit der rechten Maustaste auf eine Folie im Folienstreifen und wählen Sie „ **Von hier präsentieren“**. Der **reine Wiedergabemodus** beginnt immer auf der ersten Folie, da dort kein Bearbeitungskontext vorhanden ist. *(Geändert am 25.07.2026, #846: Die Wiedergabetaste in der Symbolleiste startete zuvor immer auf Folie 1 (#607); die aktuelle Position wurde geändert, um den Erwartungen besser zu entsprechen.)* [`SHORTCUTS.md`](SHORTCUTS.md) Die vollständige Tastenbelegung finden Sie hier; die wichtigsten Symbole: Pfeile zum Navigieren, `G` für die Rasterübersicht, `B`/ `W` zum Leeren, `P` für die Referentenansicht, `K` für den Countdown, `R` zum Zurücksetzen der Zeitmessung, `H` für die Kurzanleitung in der App.

**Bewegt man die Maus, erscheint** am unteren Bildschirmrand für drei Sekunden eine kleine Leiste: ein Pfeil nach links und rechts sowie ein Schließen-Button. Sie verschwindet anschließend von selbst wieder. Das ist beabsichtigt – ein projiziertes Bild sollte keine permanenten Buttons enthalten, da diese sonst auf jedem Foto des Raumes zu sehen wären –, aber so muss man sich nie einen Schlüssel merken, um die Seite zu verlassen. \[Hier fehlt der Text im Originaltext, der hier nicht übersetzt wird.\] `Esc` funktioniert genauso, und der Schließen-Button zeigt dies an.

Die Folienleiste zeigt absichtlich **keine Foliennummer** (#864) an: Die Zählung lenkt vom projizierten Bild ab und wäre auf jedem Foto des Raumes zu sehen. Sie behalten sie – das Publikum nicht. Wechseln Sie zur Referentenansicht ( `P`), und die Folienposition wird direkt auf Ihrem Bildschirm angezeigt.

*Hinzugefügt am 22.07.2026 (#607): Es gab keine Leiste. Vollbildmodus, keine Pfeile, keine der im Bildschirm erwähnten Auswege. Jemand, der zum ersten Mal präsentierte, musste vor Publikum raten – der denkbar ungünstigste Zeitpunkt dafür. (Die Leiste zeigte ursprünglich auch die Foliennummer an; diese wurde in #864 entfernt.)*

<a id="finding-a-passage-while-presenting"></a>

### Eine Passage während einer Präsentation finden

Nutzen Sie in einem separaten Publikumsfenster die **Suchfunktion** `Ctrl/Cmd + F` im Referentenfenster. Geben Sie einen Suchbegriff ein, lesen Sie den Kontext der Ergebnisse und wählen Sie das gewünschte Ergebnis aus. Das Durchsuchen der Ergebnisse ist privat: Das Publikum bleibt auf der aktuellen Folie. Nur die Option **„Folie anzeigen“** ändert die Folie für das Publikum. Ein Ergebnis auf einer späteren Seite einer langen Folie öffnet diese Seite. Sprechernotizen müssen explizit aktiviert werden.

Das Öffnen der Suche pausiert die automatische Suche. Durch Schließen mit **Esc** wird nur die Suche beendet, die automatische Suche bleibt jedoch pausiert; setzen Sie sie manuell fort, sobald Sie bereit sind. Die Suche ist auf einer Oberfläche, die nur für den Betrachter sichtbar ist, nicht verfügbar. Teilen Sie das Fenster des Betrachters, nicht den gesamten Desktop. OciDeck Ein privates Fenster kann nicht vor einer Bildschirmfreigabe ausgeblendet werden, die dieses Fenster enthält. Die bestehenden Regeln für Klassifizierung, Schwärzung und zeitgesteuerte Präsentationsnavigation gelten weiterhin.

<a id="pechakucha-and-ignite-twenty-fixed-slides"></a>

### PechaKucha und Ignite: zwanzig feste Folien

Erstelle eine Präsentation als PechaKucha oder Ignite in **Markdown Modus** durch Hinzufügen seines Formatierungstokens zum Frontmatter:

```yaml
---
title: Five ways to fail with AI
format: pechakucha
---
```

Verwenden Sie `format: ignite` stattdessen Ignite. Beide Formate sind strikt auf 20 Folien ausgelegt und verfügen über einen automatischen Folienwechsel: PechaKucha ( **20 × 20 Folien,** **6:40 Minuten** ) ; Ignite ( **20 × 15 Folien,** **5:00 Minuten** ) . Sie müssen keinen separaten Timer einstellen. Falls ein `timing:` Block vorhanden ist, gewinnt die entsprechende Voreinstellung. OciDeck speichert sein kompaktes `format:` Token.

Der Folienstreifen zeigt sofort an, wie weit die Präsentation von zwanzig Folien entfernt ist und wie lange sie im Vergleich zur Gesamtdauer dieses Formats noch dauert. Er wird grün, sobald genau zwanzig Folien vorhanden sind, gelb, solange noch Folien fehlen, und rot, sobald zu viele Folien fehlen. Dies dient als Orientierungshilfe und ist keine Bearbeitungssperre: Eine unfertige Präsentation kann weiterhin bearbeitet werden. Markdown Bei einer Überprüfung wird derselbe Fehlbetrag oder Überschuss als Warnung gemeldet.

Öffnen Sie **die Folienübersicht** über die Rasterschaltfläche neben *„Folien“*, um das Format-Storyboard anzuzeigen. Es reserviert zwanzig nummerierte Plätze in einem kompakten Raster: Fehlende Folien bleiben als leere Plätze sichtbar, und Folien ab Nummer zwanzig werden als „ *Außerhalb des Formats“* markiert. Sie können dort, genau wie in der normalen Übersicht, Folien auswählen, neu anordnen und öffnen.

Unabhängig vom gewählten Format wird immer Folie 1 vorbereitet. Ein ruhiger Startbildschirm zeigt zunächst das Format, die Folienanzahl, die Sekunden pro Folie und die Gesamtzeit an. Wählen Sie „ **Countdown starten“** (oder drücken Sie `Enter` die entsprechende Taste `Space`), um einen separaten Countdown zu `3 · 2 · 1` starten; dieser Countdown wird nicht von Folie 1 übernommen. Die aktuelle Folie wird dann anhand der verstrichenen Zeit ermittelt, sodass eine verspätete Aktualisierung des Bildschirms die nachfolgenden Folien nicht weiter nach hinten verschiebt. Nach Folie 20 wird ein Abschlussbildschirm angezeigt und die Präsentation wird nicht wiederholt.

Während der Zeitmessung können Klicks, Klicker, Pfeiltasten, Bild auf/ab, Pos1/Ende, eingegebene Foliennummern und das Folienraster die Präsentation nicht vorzeitig verschieben. Die Präsentation `Space` wird pausiert und fortgesetzt, ohne dass die verbleibende Zeit auf der aktuellen Folie verloren geht. Die Präsentation `Esc` wird beendet, wenn keine andere Referentenebene geöffnet ist; `Ctrl/Cmd + W` ansonsten schließt sie sich direkt. Die Zeitmessung bleibt in der Referentenansicht erhalten: Dort werden die aktuelle Folie, die nächste Miniaturansicht, Sprechernotizen, die verbleibende Zeit in Sekunden auf dieser Folie, die Gesamtzeit und die formatierte Gesamtzeit angezeigt. Ein kleiner Fortschrittsbalken färbt sich in den letzten fünf Sekunden gelb. Auf dem Zuschauerbildschirm wird die Folie angezeigt, nicht die Zeitsteuerung.

Für einen Probelauf öffnen Sie das `⋮` Menü und wählen die Probefunktion für das aktive Format. Diese verwendet denselben Countdown, dieselbe automatische Zeitsteuerung und dasselbe Pausenverhalten, öffnet aber die Referentenansicht für den Autor, ohne ein separates Publikumsfenster zu starten. Sie ist nur für Präsentationen mit einem voreingestellten festen Format verfügbar.

Für Autoren, die ein anderes zeitbasiertes Format erstellen, OciDeck Liest außerdem einen generischen, verschachtelten `timing:` Block. Dessen Felder und zulässige Dauereinheiten sind in der Datei spezifiziert [`FILE_FORMAT.md`](FILE_FORMAT.md#3-front-matter). PechaKucha und Ignite sind die unterstützten benannten Voreinstellungen, die auf diesem generischen Timing-Modell aufbauen; eine Änderung dieser generischen Felder ändert nichts an ihren strikten Regeln.

<a id="non-linear-order-jump-to-another-slide-1162"></a>

### Nichtlineare Reihenfolge: Weiter zu einer anderen Folie (#1162)

Eine Präsentation muss nicht linear ablaufen. Jede Folie kann mit **„Nächste Folie hier“** versehen werden – danach springt die Präsentation zu einer von Ihnen ausgewählten Folie anstatt zur nächsten in der Liste. Öffnen Sie die Folieneinstellungen **und wählen Sie** unter „ *Während der Präsentation“* die Option **„Hierna** “ (im Folgenden „Nach dieser Folie“) für die Zielfolie aus. Die Folien werden standardmäßig nach Überschrift sortiert angezeigt; lassen Sie die Einstellung auf „ **Nächste Folie“,** um die normale lineare Reihenfolge beizubehalten.

So kann ein Exkurs wieder an seinen Ausgangspunkt zurückkehren: Man platziert eine menüartige Folie am Anfang, lässt eine Folie in der Nähe vorspringen und das Ende des Exkurses zurückspringen. Im Präsentationsprogramm führt die **Zurück-Taste den tatsächlich zurückgelegten Weg nach** – nach einem Sprung bringt ← (oder die Rücktaste) Sie zurück zur Folie, *von der* Sie gesprungen sind, nicht zur vorherigen Folie in der Datei. Eine lineare Präsentation bleibt davon unberührt: Die Zurück-Taste führt weiterhin zur vorherigen Folie.

Eine Folie mit einem Sprung wird in den reduzierten Einstellungen mit einem kleinen **Sprong** -Symbol („Sprung“) gekennzeichnet. Wird die Zielfolie später gelöscht, ist der Sprung kein Fehler – der Editor warnt lediglich, dass das Ziel nicht mehr vorhanden ist, und die Präsentation wird einfach in normaler Reihenfolge fortgesetzt. Im Hintergrund enthält das Ziel einen stabilen, unsichtbaren Anker, sodass der Link auch dann erhalten bleibt, wenn die Überschrift umbenannt oder die Reihenfolge der Präsentation geändert wird. Sie müssen diesen Anker weder eingeben noch sehen – Sie wählen einfach eine Folie aus.

<a id="play-only-decks"></a>

### Nur-Wiedergabe-Präsentationen

Sie können eine Präsentation austeilen. **Nur für Präsentationen gesperrt**Einschalten **Nur spielen (gesperrt)** unter *Präsentationseigenschaften* (oder fügen Sie hinzu `ocideck_play_only: true` (die Einleitung der Datei wird manuell hinzugefügt). Beim Öffnen einer solchen Präsentation zeigt OciDeck eine reduzierte Ansicht an: **nur die erste Folie und ein Wiedergabe-Button** — Kein Editor, keine Werkzeugleiste, keine Menüs, keine Exportfunktion und die Bearbeitungs-Shortcuts sind verschwunden. Drücken **Spielen** Die App wird in den Vollbildmodus geschaltet und die Präsentation läuft wie gewohnt weiter.

Das Schloss ist Teil der Datei und bleibt daher beim Teilen der Präsentation erhalten. **Durch Schließen der Präsentation wird die normale Funktion der App wiederhergestellt** – Sie können andere Präsentationen wie gewohnt öffnen und bearbeiten. Um eine Präsentation, die nur abgespielt werden kann, zur Bearbeitung *freizugeben*, entfernen Sie den `ocideck_play_only` Schlüssel aus dem Markdown-Code.

Eine reine Wiedergabepräsentation ebenfalls **zeigt nie die Zusammenfassung der Probe.** im Nachhinein, selbst wenn die Präsentation die *Zeitübersicht anzeigen* Der Schalter wurde eingeschaltet. Die Zeit wird während der Präsentation weiterhin gemessen, aber der Zeitmessbildschirm gehört der Person, die den Vortrag vorbereitet, nicht der Person, der die Präsentation übergeben wurde. Einschalten *Nur spielen* In *Präsentationseigenschaften* daher wird das ausgegraut *Zeitübersicht anzeigen* Der Schalter befindet sich direkt dort, mit der Begründung darunter – ein Schalter, der nur eingeschaltet ist, aber nichts bewirkt, ist schlimmer als gar kein Schalter. Ihre gespeicherte Auswahl bleibt erhalten, daher wird sie durch Entsperren der Präsentation wiederhergestellt.

<a id="rehearsing-and-timing"></a>

### Proben und Timing

Die Referentenansicht ( `P`) dient gleichzeitig als Probenuhr – sie misst die Zeit, ohne zu nörgeln. Die Zeitleiste zeigt vier Dinge an:

- **Verstrichene** Zeit – seit Beginn des Laufs (oder seit dem letzten `R`).
- **Verbleibende Zeit** – ein Countdown bis zur **Zielzeit**. Sobald die Zeit überschritten ist, färbt sich die Anzeige rot und zeigt ein Minuszeichen an; es gibt keine Aufforderung zum Beschleunigen, nur die Zahl.
- **Diese Folie** zeigt an, wie lange Sie sich bereits auf der aktuellen Folie aufgehalten haben. Die Zeit wird pro Folie über den gesamten Durchgang hinweg summiert, auch wenn Sie zwischen den Folien hin und her wechseln.
- **Uhrzeit** – die Uhrzeit der Wanduhr.

Legen Sie die Zielzeit im Voraus unter *Präsentationseigenschaften → Zielzeit* fest oder ändern Sie sie live während der Präsentation **`K`** (geben Sie Minuten und Sekunden ein `MMSS`, `Enter` bestätigen Sie mit, `0` um den Countdown zu deaktivieren). **`R`** Dadurch werden die Laufzeit – verstrichene Zeit und Zeit pro Folie – zurückgesetzt, während die Zielzeit beibehalten wird.

Wenn Sie den Präsentator verlassen, wird eine **Zusammenfassung** angezeigt, die die Gesamtzeit im Vergleich zum Zielwert und die Zeit pro Folie anzeigt. Über eine Schaltfläche können Sie die Zeiten in die Zwischenablage kopieren. Diese Funktion ist **standardmäßig deaktiviert und kann für jede Präsentation unter** *„Präsentationseigenschaften“ → „Zeitübersicht anzeigen“* aktiviert werden . Die Zusammenfassung dient der Vorbereitung, während ein Zeitbericht direkt nach der Präsentation vor Publikum nicht hilfreich ist. Auch wenn die Zusammenfassung aktiviert ist, werden die Daten **nur für die jeweilige Sitzung** gespeichert: Es werden keine Daten auf die Festplatte oder in eine Datei geschrieben `.md`. *(Die Standardeinstellung wurde am 23.07.2026 deaktiviert, #607: Zuvor wurde die Zusammenfassung automatisch angezeigt, was den Eindruck erweckte, die App würde Ihre Leistung im Moment des größten Stresses bewerten.)*

Unterhalb der Folienübersicht werden die beantworteten **Fragen aufgeführt: eine Zeile pro beantwortetem Versuch, inklusive der benötigten Zeit und ob die Antwort richtig war. Die Versuche werden einzeln und nicht addiert angezeigt – eine Frage, die zur** *Wiederholung aufgefordert* wird, kann beliebig oft beantwortet werden, und drei Versuche in fünf Sekunden bedeuten etwas anderes als ein Versuch von zwei Minuten. Ein wiederholter Versuch derselben Frage wird mit der entsprechenden Nummer in Klammern gekennzeichnet. Fragen, die Sie unbeantwortet übersprungen haben, werden nicht angezeigt. **Beim Kopieren** wird der Fragenblock mitkopiert.

Eine Präsentation, die auf „ **Nur Wiedergabe“** gesperrt ist, zeigt diese Zusammenfassung niemals an, unabhängig von der Einstellung vor der Präsentation: Sie ist zum Abspielen gedacht, und wer sie abspielt, sollte keinen Messbericht über sich selbst erhalten.

Wenn Sie zum Editor zurückkehren, ist die **Folie** ausgewählt, auf der Sie angehalten haben – also die, die beim Drücken der Eingabetaste sichtbar war `Esc`, nicht die, von der Sie begonnen haben. Wenn Sie auf einer bestimmten Folie pausiert haben, um etwas zu überprüfen oder zu korrigieren, landen Sie genau dort. Ein längerer Bericht, der sich über mehrere Seiten erstreckt, kehrt zur ursprünglichen Folie zurück, und eine Folie, die während der Präsentation gelöscht wird, behält die Auswahl an ihrem ursprünglichen Platz bei.

<a id="cost-mode-what-the-attendees-time-costs-2435-2438"></a>

### Kostenmodus: Was die Zeit der Teilnehmer kostet (#2435–#2438)

*Präsentationseigenschaften → Teilnehmerkosten:* Diese Option zeigt **den Zeitaufwand** der anwesenden Personen für diese Präsentation an. Sie ist **standardmäßig deaktiviert** und stellt eine *Zeitschätzung* dar, keinen exakten Kostenpreis – dies wird in der Zusammenfassung bei jeder Zahlenangabe deutlich vermerkt.

- **Im Normalmodus** wird während der Präsentation nichts angezeigt. Nach der Präsentation werden in der Zusammenfassung die Gesamtzeit, die Gesamtkosten und die Kosten pro Folie, basierend auf der pro Folie gemessenen Zeit, angezeigt.
- **Explicit** zeigt außerdem **unten rechts** auf der Folie und, falls vorhanden, im Publikumsfenster eine laufende Summe an. Diese steigt mit der verstrichenen Zeit sprungfrei an, wenn Sie die Folie wechseln, und beginnt auf der ersten Folie bei null. Es handelt sich um eine Sitzungsanzeige, nicht um Folieninhalt: Sie wird niemals exportiert.

Die Zusammenfassung erscheint nach dem Lauf in beiden Modi – auch wenn die *Option „Zeitübersicht anzeigen“* deaktiviert ist –, da dort die Gesamtsumme angezeigt wird. Ist der Kostenmodus deaktiviert, werden nirgendwo Kosteninformationen angezeigt.

**Der Stundensatz** ist entweder **ein einheitlicher Satz für die gesamte Gruppe** (festgelegt unter denselben Eigenschaften) oder **ein pro Teilnehmer, der zu Beginn eingegeben wird**. Im zweiten Fall erscheint vor der ersten Folie ein privates Fenster: Hier werden pro Person ein Betrag pro Stunde, Monat oder Jahr sowie die Währung angezeigt; Namen werden nicht abgefragt. Ein Monats- oder Jahresgehalt wird anhand von Annahmen umgerechnet, die Sie einsehen und ändern können – bezahlte Stunden pro Woche, Wochen pro Jahr und ein Arbeitgeberzuschlag – und der daraus resultierende Stundensatz wird angezeigt, sodass Sie das Ergebnis überprüfen können. Es werden keine Annahmen stillschweigend getroffen. Leere, negative, unrealistische oder falsch formatierte Beträge sowie Null-Stunden werden abgelehnt, und *„Abbrechen“* startet die Präsentation nicht, sondern beginnt sie mit einem irreführenden Wert von Null.

**Es werden keine personenbezogenen Daten gespeichert.** Individuelle Beträge und Gehälter gelten nur für diese Sitzung: Sie werden weder in der `.md` Datei noch in einem Export, der Zwischenablage oder einem Protokoll gespeichert. Der Startbildschirm wird ausschließlich auf dem Bildschirm des Präsentators angezeigt – niemals auf einem zweiten Bildschirm oder im Publikumsfenster. Mit der Präsentation übertragen werden der Modus, die Art der Kurseingabe, die Währung und (bei einem Gruppenkurs) der jeweilige Kurs – siehe [FILE_FORMAT.md](FILE_FORMAT.md). Die Zeitmessung beginnt nach Ihrer Bestätigung, vor der ersten Folie, und wird durch Folienwechsel oder Zurückspulen nicht unterbrochen. Eine Pause stoppt die Zeitmessung nicht – die Teilnehmer sitzen weiterhin –, `R` sondern setzt sie auf null zurück. Ein vorzeitiges Beenden der Präsentation beendet sie sofort.

**Andere Währungen.** Wählen Sie eine andere Währung als den Euro, dann wird jeder Betrag auch mit seinem **Euro-Gegenwert** ( `$ 10,00 ≈ € 9,20`) angezeigt, berechnet mit **einem für die gesamte Sitzung festgelegten Wechselkurs**, sodass die Zwischensumme und die Endabrechnung übereinstimmen. Vor dem Lauf erscheint ein kleines Fenster, in dem Sie diesen Kurs festlegen können – und dies ist die einzige Stelle, an der der Kostenmodus das Netzwerk erreicht, und auch nur dann, wenn Sie dies anfordern.

- **Fetch** fragt den Frankfurter Referenzkurs (die Referenzkurse der Europäischen Zentralbank) nach dem Kurs jeder beteiligten Währung: eine Anfrage pro Währung, die lediglich den Währungscode enthält. Der Dienst sieht Ihre IP-Adresse. Es werden keine Präsentationsdaten gesendet.
- **Geben Sie den Wert selbst ein**, und der Tarif wird überall dort, wo er angezeigt wird, *als manuell gekennzeichnet.*
- **Wird ohne Kurs fortgefahren, wird anstelle eines fiktiven Euro-Betrags** *ein fehlender Kurs* angezeigt . Eingabezeilen in einer Währung ohne Kurs werden nicht in die Gesamtsumme einbezogen, und die Zusammenfassung gibt die Anzahl an.

Der Kurs, seine Quelle und sein Bezugsdatum werden zusammen mit dem Ergebnis angezeigt; ein Kurs, der älter als eine Woche ist, wird als *veraltet* gekennzeichnet. Beträge in verschiedenen Währungen werden erst nach der Umrechnung auf eine Einheit addiert; das Ergebnis wird auf die kleinste Einheit der Währung aufgerundet (bei Währungen ohne Dezimalstellen, wie z. B. dem Yen, werden ganze Einheiten angezeigt).

<a id="slide-format-landscape-or-portrait-2433"></a>

### Folienformat: Quer- oder Hochformat (#2433)

Unter *Präsentationseigenschaften → Folienformat* wählen Sie zwischen dem **Bildschirmformat (16:9)** und einem **Papierformat** (ISO A-, B- oder C-Blatt, **Hoch- oder Querformat** ). Die Auswahl gilt für die gesamte Präsentation und bleibt auch nach dem Speichern und erneuten Öffnen erhalten; Präsentationen ohne Auswahl behalten das Format 16:9 bei.

Der Editor, die Miniaturansichten, der Präsentationsmodus, das Publikumsfenster und die Exportfunktionen (PDF, PowerPoint (OpenDocument, Beamer und HTML) verwenden alle dasselbe Seitenverhältnis, sodass kein Inhalt abgeschnitten wird. Die Wahl wird in der lesbaren Datei im bereits von Pandoc verwendeten Vokabular ( `papersize:` oder `geometry:` nur mit dem Tabellenblatt für Querformat) übernommen, sodass ein anderes Tool eine sinnvolle Seitengröße anstelle einer fehlerhaften erkennt. OciDeck-only key; the details are in [FILE_FORMAT.md](FILE_FORMAT.md). The theme file OciDeck Die neben der Präsentation angezeigten Texte unterliegen der entsprechenden `@size` Regel, sodass Marp selbst dasselbe Seitenverhältnis anzeigt. Die Papiereinstellungen eines *Dokuments* sind eine separate Einstellung und werden dadurch nicht beeinflusst.

<a id="two-screens-beamer-laptop"></a>

### Zwei Bildschirme mit Beamer und Laptop

Erweitern Sie unter **Windows, macOS oder Linux mit X11** den Desktop. Wählen Sie beim Start der Präsentation den Publikumsbildschirm. Dort erscheint die Folie. Auf Ihrem Bildschirm sehen Sie die aktuelle und die nächste Folie, Ihre Notizen und die Uhr. Beim Beenden werden beide Fenster wiederhergestellt. Die Pfeiltasten und `Esc` funktionieren in beiden Fenstern.

**Linux mit Wayland.** Wählen Sie **Fortfahren**, um im aktuellen Fenster zu präsentieren. Wenn **HTML-Datei (funktioniert offline)** verfügbar ist, können Sie die Präsentation auf einem eigenen Publikumsbildschirm zeigen. Speichern Sie den Export, öffnen Sie ihn im Browser auf diesem Bildschirm und blättern Sie dort durch die Folien. Bei einem Dokument öffnet sich der Exportdialog mit ausgewähltem HTML.

<a id="text-alternative-for-a-diagram"></a>

### Textalternative für ein Diagramm

Damit ein Screenreader das Mermaid-Diagramm beschreiben kann, geben Sie im Quelltext einen kurzen Titel mit `accTitle:` und eine Beschreibung mit `accDescr:` an. Ohne diese Zeilen verwendet OciDeck den Diagrammtyp und die ersten Inhaltszeilen.

<a id="zooming-a-large-diagram"></a>

### Vergrößern eines großen Diagramms

Ein großes Mermaid Das Diagramm (ein detailliertes Flussdiagramm, ein breites Gantt-Diagramm) wird während der Präsentation in gut lesbarer Größe angezeigt und kann **vergrößert und verschoben** werden, um einen Ausschnitt genauer zu betrachten: Verwenden Sie dazu die Pinch-Geste auf dem Trackpad, scrollen Sie mit der Maus, drücken Sie die Pfeiltaste `+` nach `-` oben oder die drei Schaltflächen im Diagramm – **Vergrößern**, **Verkleinern** und **Anpassen** (zurück zur lesbaren Standardgröße). Bei angeschlossenem Beamer folgt das Publikumsfenster Ihren Bewegungen: Ihre Zoom- und Scrollposition wird gespiegelt, sodass alle im Raum genau den Bereich sehen, den Sie gerade betrachten. Beim Wechsel zu einer anderen Folie wird der Zoom zurückgesetzt.

*(Die Tastaturvariante wurde in diesem Absatz und in der Datei SHORTCUTS.md bis zum 30.08.2026 nicht behandelt; sie ist die einzige der vier Varianten, die ohne Zeigegerät funktioniert.)*

<a id="annotating-while-presenting"></a>

### Anmerkungen während der Präsentation

Zeichnen Sie live auf der Folie mit **dem D-** Stift, **dem T-** Textmarker, **dem E-** Radierer, **dem X-** Laserpointer und **C** zum Löschen; `Esc` das Werkzeug wird dabei weggelegt. Zeichnungen befinden sich auf einer separaten Ebene (werden niemals in den Rahmen geschrieben). Markdown), werden live auf den Beamer gespiegelt und in einem `<name>.ink.json` Sidecar gespeichert, sodass sie mit der Präsentation erhalten bleiben.

<a id="editing-a-table-while-presenting"></a>

### Bearbeiten einer Tabelle während einer Präsentation

Tabellen, die **während der Präsentation als bearbeitbar** markiert sind (siehe *Optionen pro Folie* ), können live geändert werden, ohne die Präsentation zu verlassen – praktisch, um Zahlen einzutragen oder Punkte vor dem Publikum abzuhaken. Auf einer solchen Folie erscheint oben rechts ein dezentes Stiftsymbol: ausgegraut, wenn deaktiviert, hervorgehoben, wenn aktiviert. Klicken Sie darauf oder drücken Sie **E**, um den Bearbeitungsmodus zu aktivieren/deaktivieren (bei schreibgeschützten Tabellen dient **E** weiterhin als Radierer). Während der Bearbeitung bewegen Sie den Textcursor **mit den Pfeiltasten innerhalb der Zelle,** **mit Tab** / **⇧Tab** springen Sie zur nächsten / vorherigen Zelle (eine neue Zeile wird nach der letzten Zelle hinzugefügt), und Sie `Esc` beenden die Bearbeitung. Änderungen werden in die Präsentation zurückgeschrieben und im Dual-Screen-Modus auf den Beamer gespiegelt.

<a id="user-notes-recipient-course"></a>

### Benutzerhinweise (Empfänger / Kurs)

Getrennt von **Sprechernotizen** (Der oben abgebildete, ausklappbare gelbe Block). Benutzernotizen sind für die Person bestimmt, die der Präsentation folgt – beispielsweise während eines Kurses. Sie werden in einem gespeichert. `<name>.user-notes.json` Sidecar-Elemente werden nie in Marp Markdown geschrieben und sind bei Präsentationen standardmäßig ausgeblendet. Drücken Sie `N` (oder `Ctrl/Cmd + N`) im Moderator, um ein lokales **Meine Notizen** Das Display wird nur auf dem Laptop angezeigt (niemals auf den Beamer gespiegelt). `Esc` schließt das Panel vor anderen Schichten; ein blankes `N` Sobald sich der Cursor im Bedienfeld befindet, wird ein Buchstabe getippt, daher dauert das Schließen des Bedienfelds entsprechend lange. `Ctrl/Cmd + N`Die

Dateien neben Ihrer Präsentation. OciDeck Es werden drei Elemente neben der Präsentation `.md` anstatt darin gespeichert: Ihre Zeichnungen ( `<name>.ink.json`), diese Benutzernotizen ( `<name>.user-notes.json`) und – für einen Penetrationstestbericht – die Vereinbarungen mit dem Kunden über die geltenden Anforderungen ( `<name>.miauw.json`). Sie werden zusammen mit der Präsentation gespeichert: Sie verschwinden beim Löschen der Präsentation, sind in einem exportierten `.ocideck` Paket enthalten, werden nach einem Absturz wiederhergestellt und folgen der Präsentation in ein Git-Repository – letzteres wurde am 23.07.2026 festgestellt (#756). Der Grund, warum sie nicht in der Präsentation enthalten sind, `.md` ist für alle drei derselbe: Diese Datei sollte in einem Texteditor lesbar bleiben. Eine Zeichnung ist eine Liste von Koordinaten, und eine Vereinbarung mit einem Kunden bezieht sich auf das Dokument selbst und ist kein Bestandteil davon.

Wenn Sie nur den Ordner „irgendwo“ kopieren `.md`, bleiben diese drei Dateien erhalten. Kopieren Sie entweder den gesamten Ordner oder exportieren Sie ein Paket.

**Wer kann Ihre Notizen lesen?** Neben einer Datei auf Ihrer eigenen Festplatte – nur Sie. Sie werden weder auf dem Beamer angezeigt noch in einem PDF-, PPTX- oder HTML-Export gespeichert, und der Datenschutz-Scan liest sie nicht. Nichts, was Sie hier schreiben, wird also überprüft, bevor es irgendwohin gelangt. Dieser letzte Punkt ist besonders wichtig, wenn die Präsentation in einem **Git-Repository** gespeichert ist: Da diese Notizen auch dorthin übertragen werden, kann jeder mit Lesezugriff auf dieses Repository sie unter Ihrem Namen im Commit-Log lesen. Genau das ermöglicht das Teilen von Notizen in einer gemeinsamen Präsentation. Es ist gut, dies zu wissen, bevor Sie dieses Feld für etwas verwenden, das Sie nicht laut im Raum aussprechen würden. Für private Gedanken zu einer gemeinsamen Präsentation verwenden Sie am besten eine eigene Datei.

Im visuellen Editor können Sie **die Benutzernotizen** unterhalb **der Sprechernotizen** erweitern, um diese pro Folie zu erstellen. Beide Blöcke haben das gleiche Layout: eine ausklappbare Kopfzeile (Symbol, Titel, Löschbutton) und den darunterliegenden Markdown-Editor. Der Löschbutton ist nur aktiviert, wenn das Feld Inhalt enthält. Das Löschen von Benutzernotizen erfolgt sofort und ist nicht Teil der Rückgängig-/Wiederherstellen-Funktion; das Löschen von Sprechernotizen kann rückgängig gemacht werden.

Folien, die Benutzernotizen enthalten, werden in der Folienliste mit einem **blauen Symbol auf ihrem Vorschaubild angezeigt, sodass Sie sie erkennen können, ohne jede einzelne Folie öffnen zu müssen.**

<a id="exporting"></a>

## Export

Für ein A4-Handout im Hochformat aktivieren Sie die **Option „A4 · Sprechernotizen“** unterhalb der Formatierungsschaltflächen. Jede Folie beginnt auf einer neuen Seite mit einem skalierten Bild oben und den Sprechernotizen darunter. Längere Notizen werden auf den folgenden Seiten fortgesetzt. Die ausgewählte Zielgruppe, die Schwärzungen, der Detailgrad und der Fragenfilter gelten sowohl für das Bild als auch für die Notizen. Der Dateiname enthält eine Endung `-a4-notities`. Lassen Sie diese Option für ein PDF in normaler Foliengröße deaktiviert; die Auswahl hat keine Auswirkungen. PowerPoint oder die anderen Formate.


Exportieren nach:

- **PDF** und **PPTX** (PPTX enthält Sprechernotizen) – gerendert mit dem In-App-Folienrenderer.
- **OpenDocument (ODP)** – der gleiche Ansatz wie bei PPTX, ein Bild pro Folie, im offenen OpenDocument-Format, das LibreOffice Impress Der Empfänger sieht die Präsentation genau so, wie sie in der App angezeigt wird; die Beschreibung einer Bildbeschriftung wird als Alternativtext des Bildes übertragen. *(Hinzugefügt am 24.08.2026, #1769; hier aufgeführt am 30.08.2026 – der Exportdialog bot diese Funktion sechs Tage lang an, während diese Liste direkt von PPTX nach LaTeX aktualisiert wurde.)*
- **LaTeX (Beamer)** – eine `.tex` Datei mit einer Beamer-Präambel und einem Frame pro Folie. Mathematische Ausdrücke ( `$...$`/ `$$...$$`) werden nativ verarbeitet; Bilder werden über relative Pfade referenziert (im selben Verzeichnis wie das \<img\>-Tag ablegen `.tex`). Kompilieren Sie mit `pdflatex` einer `xelatex` Standardinstallation von TeX Live. Alle 32 Folientypen haben einen eigenen Handler: Einfache Typen erhalten ihr eigenes Beamer-Layout (Titel, Abschnitt, Aufzählungszeichen, zweispaltig, Bild, Zitat, Code, Tabelle); tabellenbasierte Typen (Checkliste, Scorecard, Scope-Matrix, Ergebnisübersicht, Entdeckungen, Assets, Gantt-Diagramm, Kontrollstatus, Verbesserungsmatrix) teilen sich einen `tabular` Konverter; Canvas- und Ergebnis-Folien werden verarbeitet. Markdown-zu-LaTeX-Konverter; Diagramm und Cockpit zeigen ihre Daten als Code-Liste an; Zeitleiste verwendet eine Liste mit Markierungen; Auswahlmenü wird zu einer Liste pro Kategorie mit dem Kategorienamen in Fettdruck darüber, wobei Beschriftung, Link und Erklärung erhalten bleiben und die Blockbilder entfernt werden *(18.08.2026)*; Baum-/Ablauf-/Phasendiagramme verwenden verschachtelte Listen; Video wird zu einem Hyperlink. *(Hinzugefügt am 07.08.2026.)*
- **HTML** – eine einzige Datei mit JavaScript (marked, highlight.js, MathJax, Mermaid), CSS, der mitgelieferten EB Garamond-Schriftart **und Ihren** eingebetteten Bildern. Diagramme werden als eingebettetes SVG vorgerendert, sodass Code-Highlighting, mathematische Formeln, Diagramme und Bilder offline ohne Netzwerkzugriff dargestellt werden. Versenden Sie die Datei `.html` separat per E-Mail, und alles wird korrekt angezeigt.

  **Was passiert mit Ihren Bildern?** Jedes Bild wird auf Bildschirmgröße neu kodiert (maximal 1920 Pixel an der längsten Seite – breiter als eine Folie, sodass das Zoomen in einen Screenshot scharf bleibt) und einmalig eingebettet, unabhängig davon, wie viele Folien es verwenden. Eine Präsentation mit zwanzig Fotos benötigt daher nur wenige Megabyte statt Dutzende. Transparenz bleibt erhalten, animierte GIFs laufen weiter und SVGs werden unverändert übertragen. Die **EXIF-Daten werden entfernt**: Ein Handyfoto enthält den GPS-Standort, die Aufnahmezeit und die Seriennummer der Kamera – all das gehört nicht in einen Bericht, den Sie weitergeben. Ein Bild, das der Export nicht lesen kann – weil es fehlt oder sich nicht im Präsentationsordner befindet – wird als „Bild nicht eingebettet“ angezeigt, anstatt stillschweigend zu bleiben.

  **Video bildet die Ausnahme.** Eine Videodatei wird nicht eingebettet (dadurch würde das Dokument Hunderte von Megabyte groß werden), und ein YouTube- oder Vimeo-Player funktioniert nicht in einem Dokument, das systembedingt keine Daten aus dem Internet abruft. Für eine Präsentation, die auf Videos basiert, verwenden Sie bitte das portable Format.

  **Die Berichtsfolien behalten ihre Form.** Scorecard, Angriffsfläche, Entdeckungen, Checkliste, Umfangsmatrix und Ergebnisübersicht werden als Karten, Balken und Abdeckungszähler in der App dargestellt, nicht als einfache Tabelle, in der sie gespeichert sind. *Aktualisiert am 22.07.2026: Bilder und diese sechs Folientypen waren zuvor die Schwachstellen des Exports.*

  **Die meisten Folien-Overlays werden nicht angezeigt.** Der HTML-Export rendert den Folieninhalt, die Farben des Designs und das Logo des Stilprofils (in derselben Ecke und Größe wie in der App, auf jeder Folie, die es anzeigt), jedoch nicht den Rest der Ebene. OciDeck *wird über* jede Folie gelegt : die Fußzeile (Text und Seitenzahlen), das diagonale Wasserzeichen und das TLP-Badge pro Folie. Die verbleibende Ebene gehört zum Renderer der App, nicht zu \[Name der Software/des Programms/der Software/des Programms\]. Markdown Daher fehlt es in der `.html` Präsentation; die Klassifizierung wird stattdessen als Banner am oberen Rand angezeigt. Die **PDF- und PPTX-** Exporte behalten die Fußzeile und die Seitenzahlen bei – diese können Sie bei Bedarf verwenden. → [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md#the-web-html-export-leaves-off-the-on-slide-overlays)  *(Hinzugefügt am 07.08.2026, #1330; das Logo wird nun ebenfalls mitgeliefert, 13.08.2026.)*
- **Tragbares Paket** ( `.ocideck`) — eine einzelne Zip-Datei mit dem Markdown und alle Assets, um die gesamte Präsentation an jemand anderen weiterzugeben. Ein von dieser Version erstelltes Paket kann wieder geöffnet werden: Wenn die Assets zusammen die vom Importer akzeptierte Größe von 512 MB überschreiten würden, wird der Export mit einer Meldung abgebrochen, bevor der Speicher voll ist ( *hinzugefügt am 01.08.2026* ). Verwenden Sie in diesem Fall weniger oder kleinere Bilder, Videos oder Audiodateien. **Das Format wird mitgeliefert** ( *hinzugefügt am 29.10.2026, #2644* ): Das Paket enthält das aktive Formatprofil sowie `theme.json` die referenzierten Logodateien – so öffnet der Empfänger die Präsentation im von Ihnen gesendeten Format und nicht in seinen eigenen Standardeinstellungen.

**Paket mit einem Passwort schützen (optional).** Beim Exportieren eines Pakets können Sie in einem Dialogfeld die **AES-256-Verschlüsselung** aktivieren und ein Passwort festlegen. Die Verschlüsselung ist standardmäßig deaktiviert. Eine Stärkeanzeige liefert ehrliches, entropiebasiertes Feedback: Eine lange Passphrase ist sicherer als ein kurzes Passwort mit Sonderzeichen, und es wird nichts erzwungen. Über die Schaltfläche **„Sicheres Passwort generieren“** wird ein zufälliges Passwort mit 32 oder 256 Zeichen erstellt, das Sie **kopieren** und separat weitergeben können. Bewahren Sie das Passwort sicher auf: Wenn Sie es verlieren, kann das Paket nicht mehr geöffnet werden. Öffnen eines verschlüsselten Pakets (aus einer Datei, per Drag & Drop, über eine URL oder …) Nextcloud Das Programm fordert das Passwort an und gibt bei falscher Eingabe eine eindeutige Fehlermeldung aus. Beachten Sie, dass die Dateinamen *innerhalb* des Pakets sichtbar bleiben und die Ableitung des WinZip-AES-Schlüssels schwach ist. Daher schützt ein sicheres Passwort die Datei tatsächlich – siehe [FILE_FORMAT.md](FILE_FORMAT.md) §7.1.

**Klassifizierungsdurchsetzung (optional).** Unter *Einstellungen → Allgemein → Barrierefreiheit → Klassifizierungsdurchsetzung* kann eine Organisation bis zu vier unabhängige Regeln konfigurieren. Standardmäßig sind alle deaktiviert; zusammen bilden sie eine **Exportkontrolle** für PDF, PPTX, HTML und das portable Paket. Wenn eine Regel den Export blockiert, **wird keine Datei geschrieben** (Fehlerbehandlung), und der Exportdialog zeigt den Grund an. Die QuickInfo der Exportschaltfläche in der Statusleiste wiederholt diesen Grund, wenn die Präsentation gespeichert und bereinigt wird.

| Einstellung | Wirkung |
| --- | --- |
| **Freigabeobergrenze** | Der Export von Blöcken wird blockiert, wenn der TLP-Wert der Präsentation den gewählten Maximalwert **überschreitet** (genau wie zuvor – eine Präsentation im Zustand ROT kann nicht exportiert werden, wenn der Maximalwert GELB ist). |
| **Erforderliches Mindestniveau** | Der Export wird blockiert, wenn der TLP-Wert der Präsentation unter dem gewählten Minimum liegt **(** z. B. werden Präsentationen mit dem Mindestwert GREEN, CLEAR und nicht klassifiziert, abgelehnt). |
| **Klassifizierung erforderlich** | Der Export wird blockiert, wenn für die Präsentation **kein** TLP-Level festgelegt ist, selbst wenn kein Mindestwert konfiguriert ist. |
| **Klassifizierungswasserzeichen** | Blockiert den Export nicht; fügt das unter *„Ampelprotokoll“* beschriebene diagonale Wasserzeichen hinzu. |

Die Prüfungsinstanz bewertet die **Präsentations-weite** TLP anhand des Frontmatters, nicht auf Folienebene. Strengere TLP-Werte auf Folienebene beeinflussen zwar, welche Folien im Export erscheinen (diese werden zurückgehalten), erfüllen aber allein nicht die Anforderung „Klassifizierung erforderlich“ – legen Sie die Präsentationsebene explizit fest.

Wenn der Export aufgrund der Nichtklassifizierung der Präsentation blockiert wird, erhält der **TLP-** Chip in der Titelleiste einen orangefarbenen Rahmen und sein Tooltip erklärt, dass eine Sicherheitsstufe erforderlich ist.

**Metadaten exportieren.** PDF-, PPTX- und HTML-Exporte betten Dokumenteigenschaften ein, die aus der Präsentation abgeleitet werden: Titel, Autor (alternativ Organisation), Beschreibung, Schlüsselwörter und TLP-Ebene. Wenn eine TLP-Ebene festgelegt ist, wird diese dem PDF/PPTX-Dokument vorangestellt. **Thema** (`TLP:GREEN — My deck`), hinzugefügt zu **Schlüsselwörter** (`TLP`, die Bezeichnung und der stabile Schlüssel) und in HTML geschrieben `<meta name="classification">` Und `<meta name="tlp">`HTML-Exporte zeigen außerdem ein festes Banner mit dem TLP-Label an, wenn sie klassifiziert sind. Diese Eigenschaften dienen der besseren Auffindbarkeit und Weiterverarbeitung – sie ersetzen nicht das sichtbare Banner, das Badge und das optionale Wasserzeichen auf den Folien selbst.

**Nicht überprüfter KI-Text wird in der Datei gekennzeichnet.** Wenn eine Folie noch ein KI-generiertes Feld enthält, das Sie nicht mit **„Nagekeken“** markiert haben (siehe *„KI-Generierung“ zum Auffinden von Text* weiter unten), wird dies im Export an mehreren Stellen vermerkt, da nicht jede einzelne Meldung jeden Leser erreicht:

| Wo | So sieht es aus |
| --- | --- |
| PDF- **Schlüsselwörter** / PPTX `cp:keywords` | `AI-generated (unreviewed)`, zusammen mit den eigenen Schlüsselwörtern der Präsentation und den TLP-Einträgen |
| PDF- **Betreff** / PPTX `dc:subject` | angehängt nach dem Titel: `TLP:GREEN — My deck — contains AI-drafted text that no human has checked` |
| HTML `<head>` | `<meta name="ai-generated">` mit derselben Kennzeichnung sowie `<meta name="ai-generated-slides">` der Anzahl der Folien, auf die sie sich bezieht. |
| HTML-Seite | Ein festes Banner oben, direkt unter dem TLP-Banner, wenn die Präsentation klassifiziert ist, und an dessen Stelle, wenn sie nicht klassifiziert ist. |
| Dateiname | `-ai-concept` vor der Erweiterung, nach der Erweiterung und `-geredigeerd`, `-beknopt` wenn ausgewählt, `-zonder-vragen` oder `-vragen` |

Das Stichwort und die Betreffzeile werden bewusst **nicht** übersetzt: Es handelt sich um Felder, die ein Tool ausliest, nicht um Sätze auf dem Bildschirm. Ein Wert, der sich mit der Sprache der Benutzeroberfläche ändert, kann nicht durchsucht werden. Der Banner im HTML-Code ist ein Satz und wird, wie der übrige Text, den der HTML-Export generiert (das Feld für geschwärzte Medien, die Bestätigungsseite), unabhängig von der Sprache der Benutzeroberfläche auf Niederländisch verfasst.

Auf den PDF- oder PPTX-Folien ist kein Banner vorhanden. Ein Folienbanner müsste auf jeder Seite eines gedruckten Handouts wiederholt werden, wo es mit dem eigentlichen Inhalt konkurriert; stattdessen wird es in den Dokumenteigenschaften und im Dateinamen enthalten sein.

Nur der HTML-Code erhält einen sichtbaren Banner, und zwar aus dem Grund der Spiegelung: Er wird auf einem Bildschirm gelesen, wo bereits eine Leiste am oberen Rand etwas über den Inhalt des gesamten Dokuments aussagt.

**Der Export wird dadurch nicht blockiert.**  *Afronden & verzegelen* bleibt so lange gesperrt, bis jedes KI-generierte Feld geprüft wurde – die Versiegelung ist eine Aussage über den Inhalt. Der Export hingegen nicht: Normalerweise lässt man etwas prüfen, indem man es jemandem zusendet. Im Exportdialog wird *vor* der Formatauswahl ein entsprechender Hinweis angezeigt, sodass der geänderte Dateiname später keine Überraschung ist.

Auch die **geschwärzte** Exportversion behält die Markierung. Durch die Schwärzung werden personenbezogene Daten entfernt, nicht die Herkunft des Textes – und genau diese Kopie erreicht den größten Kreis.

**Wenn Sie im letzten Feld auf „Nagekeken“** klicken, wird beim Export nichts angezeigt: kein Schlüsselwort, kein Banner, kein Suffix. Das ist kein Fehler, sondern der Zweck der Überprüfungsschaltfläche.

**Hinweise zu Drittanbietern in einem HTML-Export.** Ein HTML-Export ist eine einzelne Datei, die fünf JavaScript-Bibliotheken und, falls Ihr Theme die mitgelieferte Schriftart EB Garamond verwendet, die Schriftart selbst enthält. Durch das Weiterleiten dieser Datei werden *Sie* zum Vertreiber, daher sind die Hinweise darin enthalten: Jede eingebundene Bibliothek beginnt mit einer Lizenzzeile, und ganz unten in der Datei befindet sich ein ausgeblendeter **Lizenzhinweis** mit den vollständigen Lizenztexten. Dieser ist standardmäßig ausgeblendet und wird nicht gedruckt, sodass er auf keiner Folie angezeigt wird. Lassen Sie ihn beim Weitergeben der Datei an Ort und Stelle – nur so können Sie sie weitergeben.

Die gleichen Texte, zuzüglich der Lizenz für jedes Paket OciDeck wird daraus erstellt und befindet sich in der App unter **Einstellungen → Über OciDeck → Alle lizenzierten Texte**.

Im selben Fenster wird die Anwendungsversion angezeigt **.** Geben Sie diese Version an, falls Sie jemals ein Sicherheitsproblem melden (siehe `SECURITY.md`) – es ist die einzige Stelle in der App, an der die Versionsnummer erscheint.

**Folienqualität beim Export.** Wenn die Präsentation Qualitätsprobleme aufweist, zeigt der Exportdialog eine Zusammenfassung mit einem Link zur vollständigen Problemliste an. Je nach Ihren Einstellungen (siehe *„Folienqualität“* unten) kann der Export eine Bestätigung erfordern oder vollständig blockiert werden.

| Einstellung | Wirkung |
| --- | --- |
| **Warnung beim Export** (standardmäßig aktiviert) | Bei Warnungen oder Fehlern erscheint vor dem Export ein Bestätigungsdialog mit den entsprechenden Informationen. Wählen Sie „ **Trotzdem exportieren“,** um fortzufahren. Informationshinweise allein lösen diesen Dialog nicht aus. |
| **Export bei schwerwiegenden Qualitätsproblemen blockieren** (standardmäßig deaktiviert) | Bei schwerwiegenden Fehlern **wird** der Export blockiert, bis die Präsentation korrigiert ist. Im Exportdialog werden der Grund und die Problemliste angezeigt; die Option „Trotzdem exportieren“ ist nicht verfügbar. Warnungen und Hinweise allein führen nicht zu einer Blockierung. |

Diese Filter gelten für PDF, PPTX, HTML und das portable Paket. Sie sind unabhängig von der Klassifizierungsdurchsetzung – beides kann gleichzeitig angewendet werden.

<a id="accessibility"></a>

## Zugänglichkeit

OciDeck **Die Editorversion** strebt die Einhaltung der WCAG 2.1-Richtlinien an , die Exportversionen erreichen diese jedoch nicht: PDF- und PPTX-Dateien werden als ein Bild pro Folie gerendert und enthalten daher keine Textebene, keinen Alternativtext und keine Struktur. [Die Datei ACCESSIBILITY.md](ACCESSIBILITY.md) beschreibt die vorhandenen und fehlenden Funktionen sowie die Einschränkungen; die folgende Liste bezieht sich auf die Editorversion.

- **Die Textgröße der Benutzeroberfläche** lässt sich unter Einstellungen → Allgemein → Barrierefreiheit anpassen. Hier können Sie die Textgröße für die gesamte Bearbeitungsumgebung um 100–200 % erhöhen, zusätzlich zu den Vorgaben des Betriebssystems. Die Folien behalten ihr festes 16:9-Format bei, sodass die Präsentation und der Export exakt dem entsprechen, was Sie sehen.
- **Aufgabendialoge** – Dateibrowser, Export- und das größere Importfenster – haben eine feste Kopf- und Fußzeile, während nur ihr Inhalt scrollbar ist. Ihre Aktionen werden bei schmalen Fensterbreiten und vergrößertem Text umgebrochen, sodass die Hauptaktion nicht unter den Fensterrand fällt.
- **Der Dokumentenleser** – der integrierte Reader für die mitgelieferten Anleitungen – nutzt die volle Fensterbreite. So erhalten breite Tabellen ausreichend Platz und werden nicht in eine schmale Spalte gequetscht, während Fließtext eine angenehme Zeilenlänge behält. ```` ```mermaid ```` Diagramme werden als solche dargestellt (genau wie in den Folien) und scrollen seitlich, wenn ein Flussdiagramm breiter als die Spalte ist. Kann ein Diagramm nicht gezeichnet werden, wird stattdessen dessen Quelltext angezeigt, sodass nichts verloren geht. Die App-Leiste verfügt über eine dezente **A−/A+** -Steuerung zum Vergrößern oder Verkleinern des Dokumenttextes. Die Auswahl wird gespeichert und ist unabhängig von der Textgröße der Benutzeroberfläche. Das Suchsymbol öffnet eine **Suchleiste**, die innerhalb des geöffneten Dokuments sucht: Sie zeigt eine *Positions- und Gesamtanzahl* der Treffer an, ermöglicht das Durchblättern der Treffer mit den Auf- und Abwärtspfeilen (die an den Enden umbrechen) und scrollt den aktuellen Treffer in den sichtbaren Bereich.
- **Links im Reader** – ein Link innerhalb eines Dokuments führt nun zu einem Ziel. Ein Link zu einem anderen Dokument aus dem Repository öffnet dieses Dokument im Reader (mit dem Zurück-Button gelangen Sie zurück); ein Link zu einem Dokument, das nur im Repository verfügbar ist, öffnet die Repository-Version in Ihrem Browser; ein `#section` Link scrollt zur entsprechenden Überschrift; und ein normaler Weblink `mailto:` öffnet eine externe Webseite. Dasselbe gilt für einen Link im Folientext – er öffnet sich während Ihrer Präsentation in Ihrem Standardbrowser.
- **Ausgewähltes In-App-Set** – *Einstellungen → Dokumentation:* Hier finden Sie eine Auswahl an Dokumenten anstelle aller verfügbaren `docs/`: Benutzerhandbücher und Referenzmaterialien, Lizenz- und Konformitätsdokumente sowie technische Dokumente zur Nutzung und zum Betrieb der App. OciDeck (Performance, Sicherheitsdesign, Hosting, Migration). Die internen Entwicklerdokumente (Architektur, Build, Prüfungen, Quellcodeverwaltung, API, Mitwirkung, Entwicklungsumgebung) und die zukunftsorientierten Designhinweise sind nicht in der App enthalten; eine Fußzeile unter der Liste – „ **Mehr Dokumentation im Repository“** – verlinkt zum Repository, wo sich die vollständige Dokumentation befindet.
- **Die Dokumentationssuche** – im Bereich „ *Einstellungen → Dokumentation“* befindet sich oberhalb der Liste ein Suchfeld. Geben Sie ein oder mehrere Wörter ein, um die Liste auf Dokumente einzugrenzen, deren Titel oder Text **alle** eingegebenen Wörter enthält. Ein kurzer Auszug zeigt die Position jedes Treffers an, und die Wörter werden hervorgehoben. Durch Leeren des Suchfelds wird die vollständige gruppierte Liste wiederhergestellt. Die Repository-Fußzeile bleibt auch dann sichtbar, wenn keine Treffer gefunden werden. Die Suche erstreckt sich auf Dokumente in Ihrer aktuellen Benutzeroberflächensprache.
- **Die Dankesseite** – die Menschen, die mitgewirkt haben OciDeck Sie sind auf einer eigenen Seite aufgeführt, die drei Türen hat. *Einstellungen → Dokumentation* schließt die Liste mit einem „ **Über“. OciDeck** Abschnitt halten **Met dank aan**; die *Einstellungen → Über OciDeck* Die Registerkarte trägt die gleiche Kachel unter **Mogelijk gemaakt door**, in derselben Zeile wie das Vigilis-Logo und am rechten Kartenrand; und das Herz neben dem OciDeck Der Name im Banner dieses Tabs öffnet ihn ebenfalls. Hast du mitgewirkt und möchtest aufgeführt werden? Füge dich in deinem ersten Pull Request hinzu. Bist du dort aufgeführt und möchtest das nicht mehr? Schreibe an stichting@librekat.nl, und der Eintrag wird entfernt – ganz ohne Angabe von Gründen.
- **Diagnose** — *Einstellungen → Weiter OciDeck →* Unter „Diagnose“ finden Sie das lokale Protokoll, wenn Sie ein Problem melden. **„Diagnose kopieren“** kopiert die Version, Ihr Betriebssystem und die letzten 200 Protokollzeilen in die Zwischenablage, formatiert zum direkten Einfügen in ein Problem. **„Logmap öffnen“** öffnet den Ordner mit den Dateien. Das Protokoll enthält Fehler, Abstürze und Startvorgänge, nicht den Inhalt Ihrer Präsentationen oder Dokumente. Dateinamen werden durch einen kurzen Hash ersetzt. Es verlässt Ihren Computer niemals automatisch. Nur für Desktop-Computer. Die [Anleitung zur Fehlerbehebung](TROUBLESHOOTING_GUIDE.md#build-and-startup-problems) beschreibt den Speicherort des Ordners, falls die Anwendung gar nicht startet.
- **Tastatur** – Der Trennsteg zwischen der Folienliste und dem Editor kann mit der Taste „/“ fokussiert `Tab` und in der Größe verändert werden ; der Dialog zum Hinzufügen von Folien ist vollständig über die Tastatur bedienbar. `←` `→`
- **Bildschirmleseprogramme** geben auf den Folienminiaturen eine kurze Beschriftung an („Folie 3/12: Titel“, inklusive Übersprungen-Status und ob die Folie Benutzernotizen enthält), Diagramme lesen ihre Daten als Alternativtext vor, und der Vollbild-Präsentator kündigt jeden Folienwechsel an. Schaltflächen mit Symbolen sind beschriftet, sodass ihre Funktion vorgelesen wird.
- **Bild-Alt-Text (WCAG 1.1.1)** – Die Editoren für Bilder, Zwei-Bilder-Elemente und Aufzählungspunkte mit Bild verfügen über ein separates **Alt-Text-** Feld, das vom sichtbaren Bildtext getrennt ist. Ein Screenreader liest den Alt-Text vor, falls er festgelegt ist, und verwendet andernfalls den Bildtext und anschließend ein generisches „Bild“. Die Folienqualitätsprüfung versucht, einen Alt-Text zu finden, bis einer der beiden Texte vorhanden ist. Der Alt-Text wird in der `.md` Datei [FILE_FORMAT.md](FILE_FORMAT.md) §8 übertragen. Wenn das optionale KI-Backend aktiviert ist, erstellt die Schaltfläche **„Alt-Text für (KI)“** einen Entwurf mit dem konfigurierten KI-Backend. Dieser Entwurf ist als KI-Konzept gekennzeichnet und wird erst nach Ihrer Überprüfung zur Freigabe freigegeben. Der Befehl **„KI-Alt-Text löschen“** entfernt alle noch nicht überprüften KI-Entwürfe in einem Schritt, der rückgängig gemacht werden kann.
- **Folienqualität** – während der Bearbeitung OciDeck Die Präsentation wird fortlaufend auf Zugänglichkeits- und Lesbarkeitsprobleme überprüft. Siehe dazu den folgenden Unterabschnitt.

<a id="slide-quality"></a>

### Folienqualität

Die **Qualitätsleiste für Slide** befindet sich unterhalb der Editorvorschau. Sie fasst offene Probleme zusammen und kann zum Durchsuchen erweitert werden.

Eine Warnung hält sich anfangs bedeckt: *Diese Folie ist leer*. In einer Präsentation, die Sie noch nicht bearbeitet haben – frisch erstellt, nie gespeichert, nichts rückgängig zu machen – ist eine leere Folie genau das, was die Funktion *„Leere Präsentation“* verspricht. Darauf hinzuweisen, würde Sie für Ihre vorherige Anfrage korrigieren. Sobald Sie etwas tun (ein einziger Tastendruck macht eine Aktion rückgängig) oder die Datei speichern, erscheint die Warnung erneut – und genau dann ist es wichtig, vor dem Export über eine leere Folie Bescheid zu wissen. Alle anderen Hinweise werden von der ersten Sekunde an angezeigt: Sie beziehen sich auf den aktuellen Zustand *,* nicht auf zukünftige Aktionen. Mithilfe von Filtern können Sie **alle Probleme** oder nur **Fehler**, **Warnungen** oder **Tipps** anzeigen lassen. Klicken Sie auf ein Problem mit einer bestimmten Folie, um direkt zu dieser Folie zu springen und das entsprechende Bearbeitungsfeld zu fokussieren. Klicken Sie auf ein Problem **mit dem Design (der gesamten Präsentation), um** *Einstellungen → Stilprofil* zu öffnen. Das entsprechende Farbfeld wird dabei hervorgehoben und in den sichtbaren Bereich verschoben – auf der Oberfläche, auf der diese Farbe verwendet wird (Allgemein für eine gemeinsame Farbe, Präsentation für eine Titel- oder Abschnittsfarbe).

Viele Ergebnisse lassen sich mit **einem Klick beheben**. Bei einer Folie mit zu vielen Stichpunkten empfiehlt sich zunächst die **Option „Folie teilen“**. Durch das Verteilen der Stichpunkte auf mehrere Seiten bleibt jedes Wort sichtbar. **Die Option „Erklärung in Notizen** verschieben“ (den Text hinter der *Beschriftung „Erklärungsstichpunkt* “ in die Sprechernotizen verschieben) wird erst angezeigt, wenn die Folie maximal **acht Stichpunkte** enthält. Solange eine Folie noch zu viele Stichpunkte hat, würde das Verschieben von Text in die Notizen deren Anzahl nicht reduzieren, daher ist das Teilen der Folie die bessere Lösung. Alles, was in die Sprechernotizen verschoben wird, wird als gestrichelte Liste dargestellt und ist dort ebenfalls als Stichpunkt lesbar.

Wenn Sie lieber nicht selbst entscheiden möchten, behebt die Option „ **Alle Probleme beheben“** – oben im Bedienfeld und nur angezeigt, wenn ein Problem automatisch behoben werden kann – die Probleme in sicherer Reihenfolge (zu volle Folien teilen, mehrzeilige Aufzählungspunkte trennen, eine durch die Aufteilung verkleinerte Seite abtrennen). Dabei wird immer die Option gewählt, die jedes Wort sichtbar hält und niemals Inhalte von einer Folie entfernt. Die Aufteilung erfolgt nun auch, wenn eine Folie zu klein dargestellt wird, weil ihre Aufzählungspunkte zu  lang *sind: Einige* *wenige* lange Aufzählungspunkte, die den Text unter die lesbare Größe verkleinern, werden ebenfalls auf mehrere Seiten verteilt, sodass die Schrift größer wird – vorausgesetzt, es sind genügend Aufzählungspunkte vorhanden, um zwei Seiten zu füllen. Dies ist ein einziger Rückgängig-Schritt. Die verbleibenden Optionen – Alternativtext, Designkontrast, Datenschutzhinweis – müssen manuell ausgewählt werden und bleiben in der Liste. Dieselbe sichere Lösung ist während der Präsentation nur einen Tastendruck entfernt: Drücken Sie die entsprechende Taste, **`F`** um die Folie auf dem Bildschirm zu korrigieren, ohne die Präsentation zu unterbrechen (siehe [Tastenkombinationen](SHORTCUTS.md) ).

Nicht jede präsentationsweite Feststellung bezieht sich auf das Thema, und das Gremium gibt dies auch nicht mehr vor. Eine Datenschutzfeststellung zu einem **Feld im Frontmatter** – Autor, Organisation, Beschreibung, Schlüsselwörter, Version, Datum, verwendete Standards und Tools oder eine MIAUW-Begründung – trägt die Überschrift *„Präsentationsinformationen“*, und der zugehörige Button **„Präsentationsinformationen öffnen** “ öffnet das entsprechende Fenster. Früher wurde dies als themenbezogenes Problem gekennzeichnet und führte zu einer Farbauswahl, bei der nach einem nicht vorhandenen Feld gesucht wurde. *(Korrigiert am 22.07.2026.)*

Die Ergebnisse in einer **Tabelle** geben nun ihre Position an: *Tabellenzeile 4, Spalte 2* oder *Tabellenkopfzeile, Spalte 2* für die oberste Zeile, gezählt wie auf dem Folientext. Früher wurde dort *„Tabelle 14“* angezeigt – die laufende Zellennummer des Scanners, die nirgends auf der Folie erscheint und ohne Kenntnis der Tabellenbreite nicht umgerechnet werden kann.

Probleme werden auch als Badges auf den Folienminiaturen, als blaues Badge, wenn eine Folie **Benutzernotizen** enthält, und als Inline-Hinweise in relevanten Editorfeldern (z. B. Bildunterschriften) angezeigt.

<a id="the-two-thumbnail-badges"></a>

### Die beiden Miniatur-Abzeichen

Ein Vorschaubild enthält oben rechts bis zu **zwei** Abzeichen. Das linke steht für Qualität (das Barrierefreiheitszeichen), das rechte für Datenschutz (das PrivacyKat-Schild).

Früher war es ein einziges Symbol. Dadurch wurde das Symbol unlesbar: Derselbe gelbe Punkt konnte Kontrast, Textdichte oder eine Bürgerservicenummer im Text bedeuten. Jemand, der eine Präsentation auf personenbezogene Daten überprüfte, konnte nicht erkennen, welche Folien diese Daten enthielten – und jemand, der eine Kontrastwarnung sah, konnte sie fälschlicherweise für eine Warnung zu personenbezogenen Daten halten.

| Farbe | Qualität | Datenschutz |
| --- | --- | --- |
| **Rot** | Ein Fehler ist enthalten | — |
| **Bernstein** | Warnungen | Ein Ergebnis, bei dem wir uns ziemlich sicher sind |
| **Schiefer** | — | Ein Befund, bei dem wir uns *nicht* sicher sind |
| **Grau** | Sie haben diese Ergebnisse akzeptiert. | Sie haben diese Ergebnisse bearbeitet (angenommen, für den Empfänger markiert oder ausgelassen) |
| *(keiner)* | Nur Tipps oder gar nichts gefunden | Nichts gefunden |

Die Asymmetrie in der Reihe der Folien ist beabsichtigt. Ein guter Tipp ist ein Hinweis zum Thema Handwerk – „Dieser Punkt enthält zwei Sätze“ – und ein Abzeichen auf jeder Folie mit einem solchen Tipp macht die gesamte Reihe auffällig, ohne dass dabei etwas Konkretes preisgegeben wird. Ein unklares Ergebnis bezüglich des Datenschutzes ist ein *mögliches persönliches Datum*. Es handelt sich hierbei nicht um dieselben Aspekte, daher gelten für sie nicht dieselben Kriterien.

**Grau bedeutet „gefunden und entschieden“, nicht „bereinigtes Bild“.** Früher führte die Akzeptanz eines Befundes dazu, dass die Folie überall stummgeschaltet wurde: Der Hinweis verschwand aus dem Gremium *,* das Abzeichen aus dem Vorschaubild, und die Folie sah danach aus wie eine leere Folie. Akzeptieren war gleichbedeutend mit Verstecken. Das Abzeichen bleibt nun erhalten und wird grau – es signalisiert: *Hier ist etwas, und Sie wissen Bescheid*. Das Gremium verstummt, was richtig ist: Eine bereits getroffene Entscheidung sollte nicht weiter nachwirken.

Aus Datenschutzgründen zeigt das graue Symbol auch **Ihre getroffene Entscheidung an**. Beim Überfahren mit der Maus wird *„Persönliche Daten akzeptiert“*, *„Persönliche Daten für den Empfänger markiert“* oder *„Persönliche Daten ausgelassen“* angezeigt, je nach Einstellung der Folie. Diese Einstellungen sind nicht identisch – eine Folie, deren Daten *ausgelassen* wurden, haben Sie nicht akzeptiert – daher behauptet das Symbol nicht, dass Sie dies getan haben.

<a id="reading-and-answering-a-badge"></a>

### Lesen und Beantworten einer Abzeichen

**Klicken Sie auf** ein Symbol, um die zugehörigen Informationen anzuzeigen: die Ergebnisse der jeweiligen Folie, jeweils mit der zugehörigen Regel, dem Feld und einem ausgeblendeten Textfragment – *„Bankkontonummer (N…6), Stichpunkte 3“* anstelle eines farbigen Punktes. Die Liste zeigt die Rohdaten an, daher öffnet ein graues Symbol ebenfalls die vollständige Liste. Ein unlesbares graues Symbol wäre genauso nutzlos wie gar kein Symbol.

Ein Klick auf einen Befund im **Qualitätspanel** geht noch einen Schritt weiter: Es springt zur entsprechenden Folie, fokussiert das Feld und *markiert den gemeldeten Text*, sodass Sie genau sehen, um welche Zeichen es sich bei dem Befund handelt.

**Ein Doppelklick** entscheidet. Bei einem farbigen Symbol bestätigen Sie den Inhalt; bei einem grauen Symbol widerrufen Sie Ihre Zustimmung. Das funktioniert bewusst in beide Richtungen – eine Entscheidung, die Sie nicht mit derselben Geste rückgängig machen können, wagen Sie nicht zu treffen.

Zwei Ausnahmen, beide beabsichtigt: Ein Doppelklick hat keine Auswirkung auf Folien, die so eingestellt sind, dass *sie nicht angezeigt und exportiert werden* oder die *Option „Akzeptieren + Warnung“* aktiviert ist. Diese Einstellungen wirken sich auf die Daten selbst oder auf den Empfänger aus. Würde man sie per Doppelklick rückgängig machen, würden geschwärzte personenbezogene Daten ungefragt wieder in den Export eingefügt. Diese Option gehört in **die Folieneinstellungen**, wo Sie die Auswirkungen Ihrer Auswahl nachvollziehen können.

<a id="accepting-quality-findings"></a>

### Qualitätsbefunde akzeptieren

Qualitätsbefunde können pro Folie akzeptiert werden, genauso wie Datenschutzbefunde. Ein Titelbild mit bewusst dezentem Kontrast, eine Tabelle mit tatsächlich so vielen Zeilen – dazu gab es bisher nichts zu sagen. Der Hinweis blieb bestehen, das Badge blieb gelb, und die einzige Erkenntnis war, dass Badges ignoriert werden können.

Durch das Akzeptieren wird das Badge grau dargestellt, die Ergebnisse bleiben lesbar und werden nicht exportiert. Die Einstellung wird pro Folie gespeichert `<!-- ocideck_quality: accept -->`; siehe FILE_FORMAT.md §3.1c. Es gibt keine präsentationsweite Entsprechung – eine Präsentation, die alle Kontrastfehler gleichzeitig akzeptiert, ist keine Bewertung, sondern eine Einstellung, die sich bereits in *den Einstellungen* befindet.

**Wenn der grüne Balken keine Probleme anzeigt, können Sie ihn erweitern, um die durchgeführten Prüfungen** einzusehen – Kontrast, Alternativtext, Mediendateien, Textdichte und (falls aktiviert) die Datenschutzprüfung. Ist die Datenschutzprüfung deaktiviert **,** wird dies im Bedienfeld angezeigt und nicht einfach ignoriert: Ein grünes „Nichts gefunden“ darf niemals mit „Es wurde nichts gesucht“ verwechselt werden.

Übersprungene Folien werden nicht geprüft. Export und Präsentation verwenden denselben Analysator für die tatsächlich angezeigten Folien.

<a id="severity"></a>

#### Schwere

| Schwere | Bedeutung | Exportieren (Standardeinstellungen) |
| --- | --- | --- |
| **Tipp** | Gute Vorgehensweise, kein schwerwiegendes Lesbarkeitsproblem | Beim Export ignoriert |
| **Warnung** | Mögliches Problem; Überprüfung empfohlen | Bestätigungsdialog, wenn *die Exportwarnung* aktiviert ist |
| **Fehler** | Schwerwiegendes Problem (sehr geringer Kontrast oder extreme Textdichte) | Bestätigungsdialog, wenn *die Exportwarnung* aktiviert ist; vollständige Blockierung, wenn *die Exportblockierung bei schwerwiegenden Qualitätsproblemen* aktiviert ist. |

<a id="checks-performed"></a>

#### Durchgeführte Prüfungen

Die Probleme sind in drei Kategorien unterteilt. Die Tabelle listet auf, wonach der Analysator sucht ( `lib/services/slide_quality_analyzer.dart`).

| Kategorie | Schwere | Was wird geprüft? |
| --- | --- | --- |
| **Kontrast** | Fehler / Warnung | Stilprofil: Fließtext, Titel, Tabellentext, Tabellenkopf, Codefarben und Akzentfarbe vor ihren jeweiligen Hintergründen (WCAG 2.1 AA). Die drei Farbpaare, die nur auf der Dokumentoberfläche vorkommen, werden ebenfalls geprüft, jedoch erst, nachdem Sie die Farbe manuell festgelegt haben: die **Überschriftenfarbe** vor dem Papierhintergrund (bei der Schwelle für große Schrift, da Überschriften in Anzeigegröße formatiert sind), der Text der **Kopf-/Fußzeile** vor dem Hintergrund der Zeile und die **Akzentfarbe dieser Zeile** – ein Link in einer Kopf- oder Fußzeile wird in der Akzentfarbe dargestellt, sodass eine dunkle Zeile im Hausstil ihn verdecken kann, während beide Farben einzeln gut lesbar sind. Die beiden Zeilenpaare verwenden die Schwelle für normale Schrift. Wenn eine Farbe nicht festgelegt ist, greift das Dokument auf die Text-, Akzent- und Hintergrundfarben zurück, die in den vorherigen Zeilen bereits – ebenso streng oder sogar noch strenger – gemessen wurden. Fußzeilentext mit 70 % Deckkraft vor dem Folienhintergrund, wenn eine Fußzeile konfiguriert ist. Checklistenmarkierungsfarben vor dem Folienhintergrund, wenn die Präsentation Checklistenfolien enthält. Abschnittsfolien: Titelfarbe vor dem Abschnittshintergrund. |
| **Alternativtext** | Tipp / Warnung | Diagramme: Kein Titel, keine Seriennamen oder Beschreibung der verknüpften Daten. Bilder: Kein Alternativtext, keine Bildunterschrift, kein Titel oder Sprechernotizen zur Inhaltsbeschreibung. Videofolien werden **nicht** automatisch nach einer Beschreibung gefragt – ein selbsterklärender Clip benötigt keinen Titel. Fehlende Bildunterschriften werden nicht als Qualitätsprobleme gemeldet. Fehlende Bild- oder Videodateien **auf der Festplatte**, wenn die Präsentation in einem Projektordner gespeichert wird (der Pfad in der Folie verweist auf eine nicht vorhandene Datei). **Online-** Quellen ( `http(s)` URLs, einschließlich YouTube/Vimeo) werden niemals als fehlende Dateien gemeldet. |
| **Textdichte** | Fehler / Warnung | Folien mit Stichpunkten (einspaltig, zweispaltig, Stichpunkte + Bild): Die automatische Anpassung verkleinert den Text auf unter 70 % der Designgröße (Warnung) oder 20 % (Fehler), oder die Folie enthält zu viele Stichpunkte/Wörter, lange, freitextartige Stichpunkte, mehrere Sätze in einem Stichpunkt, tiefe Verschachtelungen oder stark unausgewogenen zweispaltigen Inhalt. Auch eine Folie, die *durch ihren geteilten Text nach unten gezogen* wird (siehe unten). Rich-Text und Freitext-Formatierung Markdown Listenelemente verwenden dieselben Lesbarkeitsprüfungen für Aufzählungszeichen. Tabellen: Zellentext in minimaler lesbarer Größe. Quellcode und freie Markdown Folien: sehr langer Inhalt. Titelfolien: langer Titel + Untertitel kombiniert. Zitatfolien: langes Zitat + Autor kombiniert. |

Themenübergreifende Kontrastprobleme werden einmal für die gesamte Präsentation aufgelistet; folienspezifische Probleme werden anhand der Foliennummer benannt.

Eine Folie mit zu vielen Stichpunkten bietet die Funktion **„Folie teilen“** (auch über das Menü der Folienminiatur verfügbar). Dabei werden alle Seiten mit so vielen Stichpunkten gefüllt, wie bei 80 % der Designgröße möglich sind, bis die optimale Anzahl an Stichpunkten erreicht ist. Eine Liste, die doppelt so lang ist wie die optimale Anzahl, wird in zwei Teile geteilt, eine längere in drei oder mehr. Lange Fließtext-Stichpunkte führen zu kürzeren Seiten, bevor die gesamte Folie verkleinert werden kann. Seitenumbrüche erfolgen an den Gruppenüberschriften, sodass ganze **Tussenkoppen-** Gruppen auf einer Seite zusammenbleiben und nicht halbiert werden. Beim Teilen einer **Folie mit Stichpunkten und Bild** bleibt das Bild auf der ersten Seite; die Folgeseiten werden zu Folien mit Stichpunkten in voller Breite. Die erste Seite verwendet daher die schmalere Textspalte (bei 40 % Bildbreite, maximal fünf statt acht Stichpunkte), während die späteren Seiten die freie Breite nutzen. Sie bleiben eine geteilte Folie und verwenden dieselbe Schriftgröße. Zweispaltige Folien verteilen beide Spalten auf denselben Seitenblock. Jede Seite eines geteilten Durchlaufs zeigt **`page/total`** neben ihrem Titel einen kleinen, abgedunkelten Zähler ( `1/3`, `2/3`, `3/3`), damit der Zuhörer weiß, dass die Liste fortgesetzt wird und wo er sich befindet; eine einzelne Folie zeigt keine zusätzlichen Informationen. Der Zähler ist eine Darstellungsoption: Er erscheint überall dort, wo die Anwendung die Folie darstellt – im Editor, in der Präsentationsleiste, im Publikumsfenster und beim exportierten gerasterten **PDF** –, jedoch nicht in der Präsentation selbst. Markdown-getreuer **HTML/Marp** -Export, der die Folie aus der `.md` Überschrift selbst rendert und abgeleitete Dekorationen bewusst auslässt.

**Die Option „Folie teilen“** wird nur dann angeboten, wenn dies die Folie tatsächlich entlasten würde – also wenn genügend Stichpunkte für zwei vollständige Seiten vorhanden sind. Bei Folien mit nur wenigen langen Stichpunkten (wo durch das Teilen lediglich ein oder zwei Reste übrig blieben) bleibt die Schaltfläche deaktiviert, und stattdessen wird **die Option „Erläuterung zu Notizen“** angeboten, da hier das Problem in der zu langen Formulierung liegt, die durch das Teilen nicht behoben wird.

Eine Folie mit Stichpunkten, die aus mehreren Sätzen bestehen oder zu lang sind, bietet im Qualitätspanel zwei weitere Ein-Klick-Korrekturen. „ **Sätze in Stichpunkte aufteilen“** wandelt jeden mehrsätzigen Stichpunkt in einen Stichpunkt pro Satz um – jedes Wort bleibt auf der Folie erhalten, und der ursprüngliche Satz wird in die **Sprechernotizen** kopiert (mit Unterüberschrift und Einrückung für den Kontext), da der Zusammenhang zwischen den Sätzen im ursprünglichen Satz enthalten war. Diese Option steht nur zur Verfügung, solange das Ergebnis die Lesbarkeitsgrenze nicht überschreitet: Durch das Aufteilen entstehen *mehr* Stichpunkte, was die Lesbarkeit einer bereits kritisch behafteten Folie verschlechtern würde – daher ist **„Folie aufteilen“** die einzige verbleibende Korrekturmöglichkeit. **„Erklärung in Notizen“** bewirkt das Gegenteil: Bei einem Stichpunkt in Form von *„Bezeichnung: Erklärung“* (aufgeteilt an einem Doppelpunkt, einem Bindestrich oder dem ersten Punkt, wenn die Erklärung mindestens einige Wörter umfasst) bleibt nur die Bezeichnung auf der Folie erhalten, und der vollständige Originalsatz wird in die Sprechernotizen verschoben – die Aussage bleibt erhalten, und mit einem Klick kann sie wiederhergestellt werden.

<a id="one-warning-for-a-whole-split-run"></a>

#### Eine Verwarnung für einen ganzen Split-Lauf

**Die Split-Folie** verteilt die Stichpunkte zwar auf mehrere Seiten, verkürzt sie aber nicht. Eine Liste langer, textartiger Stichpunkte bleibt weiterhin so *lang* wie üblich, *ebenso wie durchschnittlich lange Stichpunkte*, *Stichpunkte mit mehreren Sätzen* oder *tief verschachtelten Einträgen* auf jeder Seite. Auch die Warnung, dass *die Schriftgröße unter die Designgröße verkleinert wurde,* wird auf jeder Seite angezeigt. Die Aufteilung reduziert die Dichte, die durch *die Anzahl* der Stichpunkte auf einer Seite entsteht, nicht die Länge der Stichpunkte selbst. Ohne weitere Maßnahmen würde das Panel diese Längenwarnungen auf jeder Seite wiederholen, und die Empfehlung des Panels, die Seiten aufzuteilen, würde die Warnungen sogar noch verstärken, anstatt sie zu beseitigen.

Das Panel faltet die Folien daher zusammen. Eine längenabhängige Dichtewarnung, die auf **zwei oder mehr** Seiten desselben Abschnitts auftritt – also auf Folien desselben Typs, die als Fortsetzungen verbunden sind –, wird **einmal** für den gesamten Abschnitt aufgeführt. Zusätzlich wird hinzugefügt, dass diese Warnung *für alle N Folien dieses Abschnitts gilt*, damit der einzelne Eintrag nicht fälschlicherweise als Problem einer einzelnen Seite interpretiert wird. Was durch weiteres Aufteilen behoben *werden könnte,* bleibt auf jeder Seite erhalten: eine Warnung vor zu *vielen* Stichpunkten und ein etwaiges Flag für **die Fehlerdichte** (eine Seite über dem Limit), da ein weiteres Aufteilen weiterhin sinnvoll ist und der Abschnitt noch nicht abgeschlossen ist. Auch ein einzelner Fehler wird nicht behoben – das Zusammenfalten beginnt erst, wenn eine Warnung eine Eigenschaft des gesamten Abschnitts und nicht nur einer einzelnen Seite ist.

Dies ist nur die *Anzeige* im Bedienfeld. Die Miniaturansichten und das zugehörige Pop-up zeigen die vollständige Analyse an, sodass jede Seite mit einer Warnung weiterhin ihre eigene Markierung anzeigt. Die Option „ **Alle Probleme beheben“** – und die gleiche Funktion während der Präsentation – analysiert die Präsentation von Grund auf neu und arbeitet daher seitenweise. Das Ein- und Ausblenden der Warnungen ändert die Anzahl der im Bedienfeld angezeigten Warnungen, nicht aber den Inhalt der Präsentation.

<a id="a-slide-that-is-dragged-down-by-its-split-run"></a>

#### Eine Rutsche, die durch ihren geteilten Lauf nach unten gezogen wird.

Die Seiten eines geteilten Textabschnitts haben **dieselbe** Schriftgröße – die der umfangreichsten Seite. So ändert sich die Größe einer Liste, die sich über mehrere Folien erstreckt, nicht mittendrin. Das ist der Sinn eines geteilten Textabschnitts, aber es gibt einen Haken: Ist eine Seite deutlich umfangreicher als die anderen, zieht sie die Größe aller anderen Seiten mit hinein. Eine kurze Folie mit fünf Stichpunkten kann dann nur noch mit 20 % der Designgröße dargestellt werden, obwohl ihr Inhalt problemlos 85 % zulassen würde. Die übliche Dichteprüfung schlägt trotzdem fehl, weil der Text *auf dieser Folie* ausreichend groß ist.

OciDeck Dies wird separat gemeldet. Die Warnung erscheint auf der Folie, die zu klein dargestellt wird, zeigt deren aktuelle Größe und ihre ursprüngliche Größe an und verweist auf die verantwortliche Seite. Die Ein-Klick-Lösung „ **Seite aus dem Text entfernen“** trennt diese Seite: Der Text wird davor und danach abgeschnitten, sodass die zu kleine Seite separat angezeigt wird und alle anderen Seiten wieder ihre ursprüngliche Größe haben. Es werden keine Elemente verschoben oder zusammengeführt – nur die Fortsetzungsmarkierungen ändern sich. Ein einziger Rückgängig-Vorgang stellt die ursprüngliche Größe wieder her.

Da es sich hier um eine Warnung handelt, nach der man nicht suchen würde – die Folie auf dem Bildschirm sieht fehlerhaft aus, obwohl der Text in Ordnung ist –, befindet sich die Lösung auch in der Editor-Kopfzeile als Schaltfläche **„Folie reparieren** “ neben dem **Qualitätssymbol**. Sie wird nur angezeigt, solange die bearbeitete Folie nach unten gezogen wird, und verschwindet nach dem Klicken; die QuickInfo enthält die vollständige Erklärung. Alle anderen Korrekturen bleiben im Qualitätsfenster.

Sie müssen nicht auf die Warnung warten. Der Fortsetzungsstatus ist eine normale Editoreinstellung: Folien mit Aufzählungspunkten (einspaltig, zweispaltig, Aufzählungspunkte + Bild) verfügen über eine **Option „Fortsetzung der vorherigen Folie** “, die immer dann angezeigt wird, wenn die vorherige Folie mit dieser einen zusammenhängenden Textabschnitt bilden könnte (gleicher Typ, gleicher Listenstil). Es wird angegeben, welche Auswirkungen dies hat – die Folie teilt sich die Schriftgröße mit der längsten Seite des Textabschnitts –, sodass Sie eine Seite gezielt hinzufügen oder abtrennen können, ohne sie öffnen zu müssen. Markdown Modus. Beim Wechsel des Folientyps oder Listenstils, der keine Fortsetzung des Durchlaufs ermöglicht, wird die Kennzeichnung gelöscht, anstatt sie unsichtbar zurückzulassen.

Dies geschieht am häufigsten, wenn eine Seite handschriftlich als Fortsetzung gekennzeichnet wurde. Markdown Modus oder wenn eine Seite einer bestehenden Aufteilung später mit eingefügtem Text gefüllt wurde. Die überfüllte Seite behält ihre eigene Dichtewarnung und ihre eigenen Korrekturen ( **Folie teilen**, **Sätze in Stichpunkte aufteilen**, **Erläuterung zu Notizen** ) – das Abtrennen zeigt an OciDeck Die Seite ist nicht Teil der Liste; sie wird dadurch nicht kürzer.

<a id="settings"></a>

#### Einstellungen

Unter *Einstellungen → Allgemein → Barrierefreiheit*:

| Einstellung | Standard | Wirkung |
| --- | --- | --- |
| **Warnung vor dem Export** | An | Bei angezeigten Warnungen oder Fehlermeldungen bitten Sie vor dem Export um eine Bestätigung. Informative Hinweise zählen nicht. |
| **Export aufgrund schwerwiegender Qualitätsprobleme blockieren** | Aus | Der Export wird vollständig verweigert, solange ein **Fehler** mit unterschiedlicher Schweregradstufe besteht. Dies funktioniert zusammen mit *der Warnung beim Export* – wenn die Blockierung aktiviert ist, können Fehler nicht durch **einen Export** außer Kraft gesetzt werden. |

Wenn *die Option „Warnung beim Export“* deaktiviert ist, werden Qualitätsprobleme beim Export ignoriert (sie werden jedoch weiterhin beim Bearbeiten angezeigt).

<a id="extension-warnings-and-the-consent-log"></a>

### Erweiterungswarnungen und das Zustimmungsprotokoll

Aktivieren Sie optionale Module unter **Einstellungen → Erweiterungen**. KI, Online-Speicher, Zusammenarbeit, Anrufe, Transkription, LibrePlan Formulare und Serverintegrationen zeigen vor der Aktivierung eine Warnung bezüglich der Datenauswirkungen an. Darin wird deren Zweck erläutert und darauf hingewiesen, dass personenbezogene Daten oder Geschäftsinformationen an einen Dienst oder Empfänger gelangen und dort gespeichert werden können. Durch Abbrechen, Drücken der Escape-Taste oder Schließen des Dialogfelds wird die Erweiterung deaktiviert. Lokale Referenz- und Autorenmodule ohne diese Konsequenz zeigen keine Warnung bezüglich ausgehender Daten an. Die Deaktivierung erfordert keine Bestätigung.

Die Warnung ist keine Genehmigung für jede zukünftige Aktion: Die bestehenden Server-, Aufzeichnungs- und KI-Aufgabenbestätigungen bleiben bestehen. Unter **Einstellungen → Datenschutz und Klassifizierung → Einwilligungsprotokoll** können Sie die letzten 200 Warnereignisse einsehen oder kopieren. `shown` „Angezeigt“ bedeutet `accepted` „Zustimmung“, „Abbrechen“ bedeutet „Zustimmung“ und `declined` umfasst „Abbrechen“ oder „Schließen“. Einträge enthalten eine feste Komponentenkennung, die Versionsnummer der Benachrichtigung und die UTC-Zeit, jedoch keine Dokumentinhalte oder Konto-/Serverdetails. Diese Ereignisse werden auch im Anwendungsprotokoll gespeichert. Durch das Zurücksetzen der Einstellungen wird der Einwilligungsverlauf gelöscht.

*(Hinzugefügt am 08.11.2026.)*

<a id="ai-assistance-optional"></a>

## KI-Unterstützung (optional)

OciDeck Es verfügt über keine eigene KI und enthält kein integriertes Modell. Stattdessen bietet es einen **Client**: Sie greifen auf ein von Ihnen betriebenes oder erworbenes Modell zu, und einige Funktionen liefern Ihnen Entwürfe. Die KI ist standardmäßig deaktiviert, nur für Desktop-Computer verfügbar, und jede Ausgabe ist ein *Entwurf,* den Sie bestätigen oder bearbeiten – die Anwendung wendet niemals etwas im Hintergrund an.

Vier Funktionen nutzen die Bibliothek, sobald ein Backend konfiguriert ist: **Alternativtexte und automatische Verschlagwortung für Bilder** (siehe [Barrierefreiheit](#accessibility) und [Bildbibliothek](#image-library) ), **Textsuche** im Modul Informationssicherheit und **Wortfindungshilfe** im Modul Verarbeitungslogik. Jede Funktion wird in einem eigenen Abschnitt beschrieben; dieser Abschnitt befasst sich mit der ersten Einbindung eines Modells.

Der Client verwendet das OpenAI-kompatible `/v1/chat/completions` Datenformat. Dabei handelt es sich um ein *Format*, nicht um eine Anbieterangabe: Ollama, LM Studio, llama.cpp, vLLM, LocalAI, Jan und die gehosteten Anbieter unterstützen es alle. Daher genügt die **Kombination aus Basis-URL und Modellname** für die Modellauswahl. Es gibt keine festen Vorgaben, und die Einstellungen empfehlen standardmäßig, das Modell auf dem eigenen Rechner auszuführen.

<a id="switching-it-on"></a>

### Einschalten

Zwei Schalter, absichtlich voneinander getrennt:

1. **Einstellungen → Erweiterungen** – Aktivieren Sie die Modulkarte *„KI-Assistentie“. Wenn das Modul deaktiviert ist, gibt es keine KI-Registerkarte.*
2. **Einstellungen → KI-Assistent** – der dadurch geöffnete Tab enthält das Backend. Wählen Sie **„KI-Backend“**; standardmäßig ist „Kein **Backend** “ eingestellt, selbst wenn das Modul aktiviert ist. Daher kann nichts ausgeführt werden, bis Sie selbst eine Stufe auswählen.

Das erneute Deaktivieren des Moduls blendet ein bereits konfiguriertes Backend **nicht** aus – Sie können es jederzeit wieder aufrufen und löschen.

<a id="running-a-model-on-your-own-machine-ollama"></a>

### Ein Modell auf dem eigenen Rechner ausführen (Ollama)

Dies ist der empfohlene Weg, auf den auch die Einstellungsseite hinweist. Ollama stellt einen OpenAI-kompatiblen Endpunkt bereit `127.0.0.1:11434` und benötigt keinen Schlüssel.

Installieren Sie es (macOS angezeigt; es gibt Installateure für Windows Und Linux auf [ollama.com](https://ollama.com) ):

```sh
brew install ollama
```

Ein Modell auswählen – `gemma3:4b` ist eine gute erste Wahl, benötigt etwa 3,3 GB Speicherplatz:

```sh
ollama pull gemma3:4b
```

Starten Sie den Server und lassen Sie ihn laufen, während Sie ihn benutzen. OciDeck:

```sh
ollama serve
```

Dann auf der Registerkarte **„KI-Assistenten“:**

- **KI-Backend** → *Standort (auf diesem Gerät)*. Wenn Sie es auswählen, wird die URL für Sie ausgefüllt.
- **Server-URL** → `http://127.0.0.1:11434/v1`. Behalte das `/v1`; bei OciDeck Fügt etwas hinzu `chat/completions`, `models` was Sie hier einfügen. Ändern Sie nur den Port, falls Ihre Laufzeitumgebung abweicht – LM Studio läuft auf Port 1234, ein llama.cpp-Server auf Port 8080.
- **Modellname** → `gemma3:4b` oder was auch immer `ollama list` angezeigt wird. Der Name muss mit dem übereinstimmen, was der Endpunkt tatsächlich abgerufen hat; OciDeck errät es nicht.
- **API-Schlüssel** → leer lassen. Ollama fragt nicht danach. (Wenn ein Schlüssel benötigt wird, wird er im Schlüsselbund des Betriebssystems gespeichert, niemals in der Einstellungsdatei.)
- **Verbinding testen** → Dies fragt den Endpunkt nach seiner Modellliste. Es beweist den gesamten Pfad – Gate, DNS, Socket – ohne ein einziges Token zu generieren.
- **Opslaan**. Der Test allein speichert nichts.

Ein lokales Modell ist **lokale IPC, nicht ausgehend**: Die Bytes verlassen niemals den Rechner, daher benötigt diese Ebene keine ausgehende Datenschutz-Einwilligung und fragt auch nicht danach.

<a id="choosing-a-model-one-field-for-text-and-vision"></a>

### Modellauswahl – ein Feld für Text und Bild

Für jedes Feature, egal ob Text oder Bild, gibt es **ein Modellnamensfeld**. Das hat eine Konsequenz, die Sie kennen sollten, bevor Sie eine Auswahl treffen:

- Sie möchten **Alternativtexte oder automatische Verschlagwortung für Bilder**? Das Modell muss **multimodal** sein. Ein reines Textmodell lässt diese Schaltflächen wirkungslos, weil… OciDeck Das Bild wird als Base64-JPEG in derselben Anfrage gesendet.
- Erst nachdem **man einen Text oder eine Formulierungshilfe gefunden hat**? Jedes Textmodell ist geeignet.

`gemma3:4b` Deckt beides ab und ist die sichere Standardeinstellung. Bei Präsentationen mit vielen Screenshots, Diagrammen und gescannten Dokumenten `qwen2.5vl:7b` liest es diese deutlich besser, allerdings auf Kosten der Geschwindigkeit. `llama3.2-vision:11b` ist die Qualitätsstufe höher, wenn genügend Arbeitsspeicher vorhanden ist; `moondream` (~1,5 GB) ist die Ausweichlösung für Rechner ohne GPU. Keiner dieser Namen ist fest im Code verankert. OciDeck— Da sich die Liste ständig ändert, ist das Feld ein Freitextfeld, und der Endpunkt entscheidet, was gültig ist.

Vor dem Absenden OciDeck Das Bild wird verkleinert und als JPEG neu kodiert, damit ein 12-Megapixel-Foto nicht zu einer 16-MB-Anfrage wird. Entwürfe für Alternativtexte sind bewusst kurz gehalten (WCAG 1.1.1 fordert eine prägnante Beschreibung, keinen Absatz).

**Woher die Gewichte stammen und unter welcher Lizenz sie hergestellt wurden.** OciDeck Es werden keine Modelle ausgeliefert und keine abgerufen. `ollama pull` Die Kommunikation erfolgt über die Registry der Laufzeitumgebung – eine Instanz, der Sie vertrauen, außerhalb der Anwendung und ihrer Einwilligungsmechanismen. Überprüfen Sie die Lizenz der verwendeten Pakete, da diese stark variieren und einige der gängigen Pakete nicht Open Source sind: Ollama selbst ist unter der MIT-Lizenz `qwen2.5vl` und `moondream` Apache 2.0 lizenziert, während die Gemma- und Llama-Familien den Nutzungsbedingungen der Anbieter mit entsprechenden Einschränkungen unterliegen. Wenn eine strikte Open-Source-Lizenz wichtig ist, hat diese Vorrang vor der Bequemlichkeit.

<a id="the-three-backend-tiers"></a>

### Die drei Backend-Ebenen

| Stufe | Was es ist | Was es Sie kostet |
|---|---|---|
| **Lokaal (op dit apparaat)** | Ollama/LM Studio/llama.cpp auf Loopback | Nichts verlässt die Maschine. Keine Zustimmungsprüfung. |
| **Zelf gehost (eigen server)** | Ihr eigener Server im LAN oder VPN | Benötigt den **internen Server** -Switch Vertrouwde; die Adresse wird dann unter dem SSRF-Schutz aufgelöst und der Socket wird daran gebunden. |
| **Cloud (externer Dienst)** | Eine Drittanbieter-API | Erfordert die allgemeine Einwilligung zum Datenschutz ausgehender Verbindungen gemäß den *Datenschutzbestimmungen*  **sowie** eine separate Bestätigung pro Endpunkt unter Angabe des Ziels. Im Web blockiert. |

Die Ebenen werden vor dem Senden von Daten durchgesetzt, nicht danach. Auf der lokalen Ebene muss der Host tatsächlich ein Loopback-Host sein (z. B. 1234 oder 1234) `localhost`; alle anderen Anfragen werden abgelehnt, anstatt stillschweigend zu einem ausgehenden Anruf hochgestuft zu werden. Weiterleitungen werden nicht befolgt, und eine zu große Antwort wird abgeschnitten, anstatt sie zu verwerfen. `127.0.0.0/8` `::1`

<a id="what-ocideck-does-not-do-mcp"></a>

### Was OciDeck tut dies nicht: MCP

OciDeck **Es spricht kein MCP** – es ist weder ein MCP-Client noch ein MCP-Server, und es ist kein MCP-Paket im Build enthalten. Es handelt sich um eine entworfene, aber noch nicht implementierte Phase; siehe [AI_ASSIST.md §10](design/AI_ASSIST.md).

Es ist wichtig, dies klarzustellen, denn MCP ist zwar eine plausible Annahme, wie man ein lokales Modell einbinden könnte, aber sie ist in zweierlei Hinsicht falsch. Ein MCP-Server **enthält kein Modell** – er bietet Werkzeuge und Kontext, keine Inferenz – und kann daher nichts liefern. OciDeck Selbst wenn es gebaut würde, wäre es mit einem solchen System kompatibel. Und es zeigt auch das Gegenteil: Die in diesem Design integrierte Funktionalität würde es einem *externen* Agenten (Claude Desktop, Cursor, einer IDE) ermöglichen, das System zu steuern. OciDeck, wobei das Model vollständig außerhalb der App lebt.

Um ein lokales Modell einzubinden, verwenden Sie das Backend auf dieser Seite. Dies ist der einzige unterstützte Weg.

<a id="when-the-connection-test-fails"></a>

### Wenn der Verbindungstest fehlschlägt

- **Ungelige Server-URL** – die URL ist leer, enthält kein `http`/ `https` oder lässt sich nicht parsen. Ein einfacher `127.0.0.1:11434` Fehler ist häufig: Das Schema ist erforderlich.
- **Verbinding mislukt** auf der lokalen Ebene – normalerweise läuft die Laufzeitumgebung nicht ( `ollama serve`), verwendet einen anderen Port oder der Host ist keine Loopback-Adresse. Überprüfen Sie dies extern. OciDeck Erste: `curl http://127.0.0.1:11434/v1/models`.
- **Der Test ist erfolgreich, aber die Schaltfläche „Vorschlagen“ funktioniert nicht** – der Endpunkt ist erreichbar, aber der **Modellname** stimmt nicht mit einem abgerufenen Modell überein, oder das Modell ist rein textbasiert und die Funktion benötigt Bildverarbeitung. Die Grafik `ollama list` zeigt Ihre tatsächliche Konfiguration.
- **Es passiert überhaupt nichts** – überprüfen Sie, ob das Modul aktiviert ist *und* ob das **KI-Backend** nicht noch **auf Geen eingestellt** ist, und denken Sie daran, dass dies nur für Desktop-Computer gilt: Die Browserversion zeigt den Tab mit einer erklärenden Zeile und ohne Felder an.

Ein Fehler führt hier niemals zu einer Blockierung. Jedes Feld, das einen Entwurf anbietet, bleibt vollständig manuell bearbeitbar, und eine Präsentation, die noch nie das KI-Backend gesehen hat, unterscheidet sich in keiner Weise von einer, die es gesehen hat.

<a id="information-security-module-pentest-reports"></a>

## Informationssicherheitsmodul (Penetrationstestberichte)

MIAUW/pentest-Berichterstattung und die zugehörigen Berichtsvorlagen wurden entfernt. OciDeck CVE-Abfragen, Massen-Downloads und gebündelte CWE-Daten sind nicht mehr verfügbar. Zuvor heruntergeladene CVE-Daten werden beim Start entfernt. Vorhandene Präsentationsdateien und MIAUW-Sidecars bleiben lesbar. Dieser Workflow gehört in eine separate Lösung.

<a id="management-system-module-iso-progress-reporting"></a>

## Managementsystemmodul (ISO-Fortschrittsberichterstattung)

OciDeck **Sie können den Fortschritt Ihres Managementsystems** anhand einer ISO-Norm dokumentieren : ISO/IEC 27001 (Informationssicherheit), ISO 9001 (Qualität) oder ISO/IEC 42001 (KI). Ziel ist ein regelmäßiger Bericht an Vorstand, Geschäftsführung oder Zertifizierungsstelle – welche Kontrollen implementiert sind, welche noch geplant sind, wer dafür verantwortlich ist und welche Nachweise vorliegen. Die Daten werden offline erfasst; es werden keine Daten heruntergeladen.

Wie die anderen optionalen Module ist es **standardmäßig deaktiviert**. Aktivieren Sie es unter **Einstellungen → Erweiterungen → Managementsystem**. Nach der Aktivierung zeigt der Dialog **„Folie hinzufügen“ die Registerkarte** **„Managementsystem“** mit **dem Status** „Steuerungsstatus“ an. Eine Präsentation, die bereits eine solche Folie enthält, zeigt die Registerkarte auch bei deaktiviertem Modul an, sodass die Deaktivierung keine bestehenden Arbeiten beeinträchtigt.

> **Was ist im Paket enthalten und was nicht?** OciDeck Es wird lediglich das **Inhaltsverzeichnis** der drei Normen geliefert – die Klausel-/Kontrollnummern mit ihren kurzen kanonischen Titeln. ISO-Normen sind urheberrechtlich geschützt und werden von ISO/NEN vertrieben, daher **ist der normative Anforderungstext bewusst nicht enthalten**; um eine Anforderung zu lesen, erwerben Sie bitte die jeweilige Norm. Das beigefügte Inhaltsverzeichnis umfasst ISO/IEC 27001:2022 (die 93 Kontrollpunkte in Anhang A sind in vier Themenbereiche unterteilt), ISO 9001:2015 (Klauseln 4–10, kein Anhang A) und ISO/IEC 42001:2023 (die 38 Kontrollpunkte in Anhang A). Siehe [`docs/LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md).

<a id="loading-the-controls-of-a-standard"></a>

### Laden der Steuerelemente eines Standard

Fügen Sie eine Folie **mit dem Status „Beheersmaatregel“** hinzu und geben Sie ihr eine Überschrift (z. B. den zugehörigen Abschnitt, *ISO 27001 · Anhang A – Organisatorisch (A.5)* ). Anstatt 93 Kontroll-IDs manuell einzugeben, klicken Sie auf **„Beheersmaatregelen laden…“**: Wählen Sie eine Norm und anschließend entweder „ **Alle Abschnitte** “ oder einen einzelnen Abschnitt (z. B. *A.5 · Organisatorische Kontrollen* ). OciDeck Fügt alle Steuerelemente aus dem gebündelten Index hinzu, deren ID noch nicht auf der Folie vorhanden ist. Vorhandene Zeilen bleiben unberührt, und eine leere Startzeile wird ersetzt, sodass eine neue Folie sauber gefüllt wird. Jede hinzugefügte Zeile wird mit ihrer ID und ihrem kanonischen Titel sowie dem Status „ *Nicht begonnen“* angezeigt, sodass Sie sie bearbeiten können. Sie können Zeilen auch manuell hinzufügen, entfernen und neu anordnen.

<a id="filling-in-the-status"></a>

### Status ausfüllen

Jede Kontrollzeile enthält einen **Status**, eine optionale **Laufzeit**, einen **Eigentümer**, ein **Zieldatum** oder einen Zielzeitraum, eine **Nachweisreferenz** und eine freie **Notiz**:

- **Der Status** ist einer von *„Niet gestart* “ (nicht begonnen), *„Gepland“* (geplant), *„Deels* “ (teilweise), *„Geïmplementeerd* “ (umgesetzt) oder *„Niet van toepassing* “ (nicht anwendbar). Wählen Sie *„Niet van toepassing“* für eine Kontrolle, die Sie ausschließen – einen Ausschluss in der Erklärung zur Anwendbarkeit – und geben Sie den Grund in der Notiz an.
- **Das Niveau (Reifegrad)** ist optional und reicht von 0 bis 5; *„Niet gescoord“* (0) bedeutet, dass es noch nicht bewertet wurde. Es handelt sich um eine zweite, differenziertere Betrachtungsweise – die Fortschrittsanzeige misst den Status, nicht den Reifegrad.
- **Eigentümer**, **Zielperson** und **Beweismittel** sind Freitextfelder und können leer gelassen werden.

Auf der Diskette ist der Slide ein einfacher Slide. Markdown Die Tabelle enthält stabile englische Statusbezeichnungen ( `NotStarted`/ `Planned`/ `Partial`/ `Implemented`/ `NotApplicable`), sodass ein Bericht unabhängig von der Schnittstellensprache erstellt und auf jeder Installation geöffnet und dargestellt werden kann – die Datei ist die maßgebliche Datenquelle. Die Vorschau zeigt einen **Fortschrittsbalken**: den Anteil der implementierten Steuerelemente an den *anwendbaren* (nicht anwendbare Steuerelemente werden nicht berücksichtigt, sodass das Ausschließen eines Steuerelements den Wert weder verfälscht noch negativ beeinflusst).

<a id="generating-a-progress-overview"></a>

### Fortschrittsübersicht erstellen

**Die Funktion „Genere voortgangsoverzicht“** fasst alle Statusfolien der Beheersmaatregel in der Präsentation zusammen und erstellt **zwei** abgeleitete Folien. Die erste ist die **Übersichtstabelle** („Voortgang managementsysteem“): eine Zeile pro Abschnitt mit der Anzahl der anwendbaren, implementierten und prozentualen Werte sowie einer Summenzeile. Die zweite ist ein **Burn-up-Chart** („Voortgang per sectie“): ein horizontaler gestapelter Balken pro Abschnitt, dessen Länge den anwendbaren Steuerelementen des Abschnitts entspricht, aufgeteilt in den implementierten (grün) und den noch ausstehenden (grau) Anteil. So lässt sich auf einen Blick erkennen, wie weit die einzelnen Abschnitte in Richtung Fertigstellung fortgeschritten sind. Nicht anwendbare Steuerelemente befinden sich bereits außerhalb der anwendbaren Basis, sodass ein Abschnitt, der vollständig außerhalb des Geltungsbereichs liegt, einen leeren Balken anstelle eines irreführend vollen Balkens anzeigt.

Beide Elemente **basieren** auf den Detailfolien – nach einer Änderung können sie neu generiert werden und bleiben konsistent; es gibt keine zweite Grafik, die abweichen kann. Durch erneutes Ausführen der Aktion werden die bestehende Tabelle und das Diagramm aktualisiert, anstatt eine zweite Kopie hinzuzufügen (das Diagramm wird anhand seines Titels „Voortgang per sectie“ angepasst). Falls noch keine Kontrollstatusfolien vorhanden sind, wird dies angezeigt, anstatt leere Folien zu erstellen. Die Burn-up-Analyse ist eine **Momentaufnahme** der aktuellen Präsentation und kein Trendverlauf; ein Vergleich mit einem vorherigen Überprüfungszeitraum ist Teil der Perioden-/Trendanalyse, die noch nicht implementiert ist (siehe unten).

<a id="generating-a-management-review-clause-9-3"></a>

### Erstellung einer Managementbewertung (Abschnitt 9.3)

**Generisches Management-Review (9.3)** fügt eine zweiseitige Vorlage für das ISO-Management-Review hinzu, die bereits mit dem aktuellen Fortschritt vorausgefüllt ist. Die erste Folie enthält die **Eingabedaten** gemäß Abschnitt 9.3.2 (Status früherer Maßnahmen, Veränderungen im Organisationsumfeld und bei den Stakeholdern, Leistung und Effektivität – mit Angabe des Umsetzungsgrades und der Anzahl der umgesetzten Maßnahmen –, Angemessenheit der Ressourcen, Wirksamkeit im Umgang mit Risiken und Chancen sowie Verbesserungspotenziale). Die zweite Folie enthält die **Ausgabedaten** gemäß Abschnitt 9.3.3 (Entscheidungen zur kontinuierlichen Verbesserung, zu Änderungen des Managementsystems und zum Ressourcenbedarf).

Dies sind gewöhnliche, bearbeitbare Folien (kostenlos). Markdown Es handelt sich nicht um ein gesperrtes Formular, sodass Sie Ihre Entscheidungen, Maßnahmen und Verantwortlichen direkt eintragen können. Wenn Sie die Aktion erneut ausführen, wird **keine** zweite Kopie hinzugefügt: Eine unsichtbare Markierung auf der ersten Folie schützt Ihre Antworten. OciDeck Diese Meldung weist darauf hin, dass bereits eine Rezension vorhanden ist, anstatt sie zu überschreiben. Wenn Sie eine neue Vorlage wünschen, löschen Sie zuerst die vorhandenen Rezensionsfolien.

> **Noch nicht implementiert.** Perioden-/Trendmetadaten – die den Berichtszeitraum einer Präsentation überprüfen und den Fortschritt mit dem vorherigen Zeitraum vergleichen – sind zwar geplant, aber noch nicht in der App enthalten; siehe [`docs/design/ISO_MANAGEMENTSYSTEEM.md`](design/ISO_MANAGEMENTSYSTEEM.md). OciDeck Es wird über den Fortschritt berichtet – es wird jedoch keine Zertifizierung oder Konformitätsaussage getroffen und es ist kein Ersatz für einen Auditor.

<a id="elearning-module-course-material"></a>

## E-Learning-Modul (Kursmaterial)

*(Hinzugefügt am 06.09.2026, Nr. 1999.)*

Das E-Learning-Modul fügt Folientypen für Kursmaterialien hinzu: ein **Lernziel**, eine **Modulüberschrift**, eine **Feedback-** Folie und eine **Bewertungszusammenfassung. Zusammen mit den drei unter** [„Fragenfolien“](#question-slides) beschriebenen Fragetypen ermöglichen sie es Ihnen, eine Lektion in derselben Datei wie alle anderen Elemente zu erstellen – also in einer gewöhnlichen Marp-Datei. Markdown und kein separates Autorentool. Die Erstellung der Inhalte erfolgt lokal; die optionale E-Learning-Integration, die weiter unten beschrieben wird, ist der separate Wiedergabe- und Fortschrittskanal.

Wie die anderen optionalen Module ist es **standardmäßig deaktiviert**. Aktivieren Sie es unter **Einstellungen → Erweiterungen → eLearning**. Im Dialogfeld **„Folie hinzufügen“ wird dann ein** **eLearning-** Tab mit den vier Typen angezeigt; eine Präsentation, die bereits einen dieser Typen enthält, zeigt den Tab auch dann an, wenn das Modul deaktiviert ist. Das Deaktivieren des Moduls führt also nicht zu Problemen mit bestehenden Inhalten.

> **Lesen Sie dies, bevor Sie Zeit investieren.** Das Modul ist noch in der Entwicklung, und die Wiedergabefunktion fehlt. Es gibt keine Punktevergabe für Antworten, keine Zählung der Versuche und keine Anzeige des eingegebenen Feedbacks. Die drei neuen Fragetypen bieten keine Eingabemöglichkeit für den Betrachter. Der Text ist korrekt: Die Folientypen funktionieren einwandfrei, inklusive des Inhalts. Eine Wissensabfrage ist kein eigener Folientyp, sondern eine normale **Fragefolie** mit allen Funktionen. Die folgenden Abschnitte beschreiben die einzelnen Funktionen. Das Design des Moduls, einschließlich der bewusst nicht berücksichtigten Aspekte, ist \[hier fehlende Information einfügen\] [`docs/design/ELEARNING_MODEL.md`](design/ELEARNING_MODEL.md). *(Überarbeitet am 06.09.2026: Hier wurde darauf hingewiesen, dass der Inhalt dieser Folien beim erneuten Öffnen verloren ging und dass ein separater Folientyp **für Wissensabfragen** nicht als Quiz funktionierte. Beides traf zum Zeitpunkt der Erstellung zu; der Verlust des Inhalts wurde behoben und der Folientyp zugunsten der ursprünglichen Fragefolie entfernt.)*

<a id="the-four-slide-types"></a>

### Die vier Folientypen

- **Lernziel** – was der Lernende können soll. Markdown Der Herausgeber ist der freie Markdown Editor.
- **Modul** – eine Kapitel- oder Modulüberschrift, die die Struktur zwischen Lernzielen und Fragen kennzeichnet. Es handelt sich um eine Überschriftenfolie, die wie ein Abschnittstrenner dargestellt wird. Über- und Unterordnungsbeziehungen zwischen Modulen sind Teil des Designs, werden aber nicht implementiert; eine Modulfolie ist aktuell lediglich eine Überschrift.
- **Feedback** – die Erklärung nach einer Frage: welche Antwort richtig war und warum, oder ein Hinweis auf weiterführendes Material. Normal Markdown Die
- **Bewertungszusammenfassung** – eine lesbare Zusammenfassung eines Tests: Anzahl der Fragen, maximale Punktzahl, Bestehensgrenze. Sie schreiben sie selbst als Markdown Es handelt sich bewusst um eine Beschreibung der Testdefinition und niemals um ein Lernergebnis.

Jeder der vier Typen hat sein eigenes `_class` Token in der Datei ( `objective`, `module`, `feedback`, `assessment-summary`), sodass der **Typ** in seiner ursprünglichen Form wiederhergestellt wird. OciDeck und in jedem anderen Marp-Tool, das unbekannte Klassen unverändert lässt. Ihr Körper ist gewöhnlich. Markdown und kommt unverändert zurück, genau wie ein **freies Markdown** Slide's tut es; alle vier teilen sich die kostenlose Markdown Vorschau und Export erfolgen auf die gleiche Weise.

> **Eine Wissensabfrage ist eine Fragefolie.** Dafür gibt es keinen separaten Folientyp: Platzieren Sie eine **Fragefolie** an der Stelle, an der die Abfrage hingehört, und wählen Sie den gewünschten Typ aus. Das ist keine Abkürzung, sondern der springende Punkt: Alle Funktionen, die vom Fragetyp abhängen (die gezogene Runde, der Countdown, die Regel „ *Erneut versuchen* “, das Anhalten der Präsentation bis zur richtigen Antwort), funktionieren dann, und ein eigener Folientyp hätte keine dieser Funktionen. Eine Präsentation, die mit einem Entwicklungs-Build erstellt wurde, `_class: kennischeck` lässt sich weiterhin öffnen: Das Token wird korrekt gelesen, `question` und der Block darunter bleibt unverändert. *(Stand: 06.09.2026; der Typ existierte an diesem Tag zeitweise.)*

> **Ihr Inhalt ist sicher, was nicht immer so war.** Während diese vier Typen erstellt wurden, wurde ihr Text zwar korrekt in die Datei geschrieben, aber anschließend nicht wieder eingelesen: Eine Überschrift wurde als Folientitel zurückgegeben, Aufzählungszeichen landeten in einem Feld, das der Editor nicht anzeigte, ein einfacher Absatz ging verloren, und beim nächsten Speichern wurde dieser Verlust auf die Festplatte geschrieben. Schreiben und Lesen unterliegen nun einer gemeinsamen Regel, sodass der Inhalt eines Lernziels wie der Inhalt einer freien Datei erhalten bleibt. Markdown Folie. Keine veröffentlichte Version von OciDeck Ich hatte diese Folientypen noch nie, daher kann keine Ihrer Präsentationen diesen Fehler aufweisen; der Hinweis bleibt bestehen, da diese Anleitung bis zur Fehlerbehebung das Gegenteil behauptete. *(Korrigiert am 06.09.2026.)*

<a id="no-learner-results-by-design"></a>

### Keine Lernergebnisse, absichtlich

Der OciDeck **Das Dateiformat** speichert Kursinhalte und Testregeln – Antwortmodell, Bewertung, Feedback, Zeitvorgabe, Versuchsregeln, Bestehensgrenze und Kursstruktur. Es speichert **keine Lernergebnisse**: weder Antworten, Versuche, persönlichen Fortschritt, Beherrschung noch Daten zu abgebrochenen Kursen. Die optionale E-Learning-Sitzung (siehe unten) befindet sich außerhalb der Datei und sendet nur die explizit aufgeführten Fortschrittsfelder. Dies ist keine Lücke, die in den bestehenden Feldern gefüllt werden muss: Das Format reserviert bewusst keine Schlüssel dafür, da ein Schlüssel mit der Bedeutung „Ergebnisse werden später hier gespeichert“ entweder später seine Bedeutung ändert – was der Dateiformatvertrag verbietet – oder mit bereits vorhandenen Daten kollidiert. Sollte jemals eine Ergebnisebene erstellt werden, erhält diese neue Schlüssel in einer separaten Datei.

<a id="following-a-course-through-elearning"></a>

### Einen Kurs über E-Learning absolvieren

Die eLearning-Erweiterung ist standardmäßig deaktiviert. Aktivieren Sie sie unter **Einstellungen → Erweiterungen → eLearning** und konfigurieren Sie anschließend die von Ihrer Organisation bereitgestellte HTTPS-Adresse unter **Integrationen → eLearning**. Wenn die Erweiterung deaktiviert ist, werden **die Schaltflächen „Anmelden“**, **„Meine Kurse“** und etwaige Verbindungswarnungen nicht auf dem Begrüßungsbildschirm angezeigt; die gespeicherten Servereinstellungen bleiben erhalten. Melden Sie sich im Systembrowser an. Dies ist nur einmal pro Gerät erforderlich. OciDeck Bleibt angemeldet: Es speichert ein rotierendes Aktualisierungstoken im Schlüsselbund des Betriebssystems und meldet Sie beim nächsten Start automatisch wieder an, ohne dass der Browser geöffnet werden muss. Diese Funktion ist standardmäßig aktiviert. Deaktivieren Sie „ **Angemeldet bleiben“** unter **„Integrationen“ → „eLearning“**, dann ist das Token nur für die aktuelle App-Sitzung gültig; **„Abmelden“** entfernt es jederzeit. Wie lange eine gespeicherte Anmeldung gültig bleibt, wird vom Server Ihrer Organisation festgelegt; sobald die Gültigkeit abgelaufen ist, OciDeck Sie werden lediglich aufgefordert, sich erneut anzumelden. Wenn mehrere Personen einen Computer mit einem Benutzerkonto gemeinsam nutzen, deaktivieren Sie die Option oder melden Sie sich ab, wenn Sie fertig sind: Der nächste Benutzer dieses Kontos öffnet die Anwendung. OciDeck Sie sind bereits als Sie angemeldet. Die Browserversion kann diese Anmeldeinformationen nicht sicher speichern und bietet daher keine Anmeldung für eLearning an.

Manche Organisationen verlangen eine aktuelle oder sicherere Anmeldung, bevor Sie ihre Kurse nutzen können. Wenn das passiert OciDeck Der Systembrowser wird erneut geöffnet, fragt nach den vom Unternehmen benötigten Informationen und setzt dann Ihre Arbeit fort. Melden Sie sich mit demselben Konto an: Wenn der Browser Sie mit einem anderen Konto anmeldet, OciDeck lehnt dies ab und behält Ihre Sitzung bei. Ein Browser öffnet sich niemals für Vorgänge, die Sie nicht selbst gestartet haben, wie z. B. das Senden von Fortschritten im Hintergrund, das Laden von Bildern, das Schließen einer Lektion oder das Abmelden. Sollte die neue Anmeldung die Anforderungen weiterhin nicht erfüllen, erhalten Sie die übliche Fehlermeldung der Ansicht anstelle einer Endlosschleife.

Während eines Anmeldeversuchs OciDeck versucht zuerst die konfigurierte Adresse und dann denselben Server auf jedem bekannten Server. OciServe Ports: 8443, 1428, 8080 und der Standard-HTTPS-Port 443. Die funktionierende URL wird gespeichert. Ein „ **Keine Verbindung** “-Symbol erscheint neben **„Anmelden“** oder **„Meine Kurse“**, wenn keine dieser Adressen antwortet. Die Schaltfläche bleibt für einen erneuten Versuch verfügbar, und die darunter stehende Meldung beschreibt die Wiederherstellungsmaßnahmen. Bei einem Fehler beim Wiederherstellen der Sitzung, während der Server erreichbar ist, wird dieses Symbol nicht angezeigt. Das Symbol selbst sendet keine regelmäßigen Netzwerkanfragen.

Erst nachdem `/me` Sie Ihr Konto und Ihre aktive Organisationsmitgliedschaft bestätigt haben, erscheint **„Mijn cursussen“** unten im **neuen Tab**. Es öffnet Ihre Lernumgebung, in der Sie einen Kurs auswählen und die Anzahl der Lektionen, den Abschlussstatus, den Fortschritt und die angezeigte Gesamtzeit einsehen können. Der ausgewählte Kurs zeigt die nächste Lektion an: „ **Starten** “ beginnt die Lektion, **„Weiter“** setzt sie an der letzten stabilen Folie fort, und ein abgeschlossener Kurs kann von der ersten Lektion an neu begonnen werden. Nach Abschluss einer Lektion gelangen Sie über die Abschlussseite zurück zu **„Mijn cursussen“**. Diese Pakete können nur in \[Umgebung/Plattform einfügen\] abgespielt werden. OciDeck Bearbeitung und Speicherung sind nicht möglich. Dies ist eine Richtlinie zur Benutzerfreundlichkeit und kein Kopierschutz; Bildschirmaufnahmen sind weiterhin möglich.

Jede geöffnete Lektion erzeugt eine neue, kurzlebige Serversitzung. OciServe verschlüsselt das Sitzungspaket `.ocideck` mit AES-256; OciDeck Die Präsentation wird nur im Arbeitsspeicher überprüft und entschlüsselt. Beim Beenden der Lektion werden die Präsentation und ihre im Arbeitsspeicher befindlichen Elemente entfernt. OciDeck Die Serversitzung wird geschlossen. Um die Lektion erneut anzusehen, öffnen Sie sie erneut im Kurssystem; dadurch werden ein neuer Geheimtext und ein neuer Schlüssel generiert.

**Mijn examens** öffnet den separaten formalen Prüfungsclient. Eine Prüfung kann erst beginnen, nachdem ein Prüfer seine Serversitzung freigegeben hat. OciDeck Es wird jeweils nur eine persönliche Frage gestellt, und es gibt weder eine Bestätigung noch einen Lösungsschlüssel. Die Antworten werden kurzzeitig vom Server geprüft und überarbeitet, und die endgültige Einreichung erfordert eine Bestätigung. OciDeck Es lässt sich nicht feststellen, wer die Prüfung ablegt. Die Prüfungsinstitution muss daher eine Aufsichtsperson organisieren, wenn dies erforderlich ist. Die individuelle Auswahl und Reihenfolge der Fragen verringert zwar den Nutzen der Bildschirmkontrolle anderer Teilnehmer, ersetzt aber nicht die Aufsicht. Wenn die Institution ein Bild für die Prüfung bereitgestellt hat, erscheint dieses neben der Prüfung in der Liste, sodass Sie sie erkennen können; andernfalls… OciDeck zeigt ein Symbol an.

<a id="your-personal-learning-progress"></a>

### Ihr persönlicher Lernfortschritt

Wählen Sie unter **„Meine Kurse“ in der Seitenleiste** **„Meine Kurse** “ oder klicken Sie auf Ihr Profil. In einem schmalen Fenster öffnet sich mit Ihrem Profilbild in der Kopfzeile dieselbe Ansicht. Ihr Profil zeigt Ihren Namen, Ihre E-Mail-Adresse und Ihre aktiven Organisationen an, auch wenn aktuell keine Kurse verfügbar sind. Außerdem werden vier persönliche Kennzahlen angezeigt: abgeschlossene Kurse, abgeschlossene Lektionen, die Gesamtanzeigedauer der Folien und das Datum Ihrer letzten Aktivität. Darunter befindet sich ein Balkendiagramm, das den Abschlussprozentsatz für bis zu acht Kurse und anschließend maximal fünf zuletzt angesehene Lektionen (neueste zuerst) anzeigt.

Jede Kurskarte zeigt ihren Status, den Fortschritt in Prozent und die Anzahl der abgeschlossenen Lektionen an. Die Lektionsliste gibt an, ob die jeweilige Lektion neu, in Bearbeitung oder abgeschlossen ist, sowie die angezeigte Zeit. Wählen Sie eine Kurskarte aus, um zu „ **Meine Kurse** “ zurückzukehren und den entsprechenden Kurs auszuwählen.

Die angezeigte Zeit entspricht lediglich der Uhrzeit, zu der eine Folie auf dem Bildschirm zu sehen war. Sie ist kein Indiz für Aufmerksamkeit, aktives Lernen, Lernfortschritte oder Beherrschung des Lernprozesses.

<a id="viewing-the-personal-data-registered-by-elearning"></a>

### Einsicht in die von eLearning erfassten personenbezogenen Daten

Wählen Sie unter **„Mijn cursussen“** in der Seitenleiste **„Mijn gegevens“** aus. Öffnen Sie in einem schmalen Fenster zunächst **„Mijn voortgang“** und wählen Sie dann **„Bekijk mijn gegevens“** aus. OciDeck Ruft eine aktuelle Übersicht der ausgewählten Organisation ab. Bekannte Serverkategorien sind nach verständlichen Themen geordnet, z. B. Profil und Organisation, Kurse und Teilnahme, Ergebnisse und Nachweise, Datenschutz und Zugriff sowie Anmeldung und Sicherheit. Die Kategorien und ihre Einträge bleiben geschlossen, bis Sie sie öffnen; lange Listen werden in Gruppen von 50 Einträgen angezeigt. Leere Kategorien sind standardmäßig ausgeblendet, um die Übersicht übersichtlich zu halten. Falls welche vorhanden sind, wählen Sie **„Toon lege onderdelen“,** um auch diese anzuzeigen.

Bekannte Kategorien haben einen verständlichen Namen und eine kurze Beschreibung der enthaltenen Informationen. Bekannte Feldnamen, Datumsangaben, Ja/Nein-Werte, Prüfbegriffe und anerkannte codierte Werte werden als lesbare Bezeichnungen und Werte angezeigt. Ein `null` Wert wird neutral als **„Niet opgenomen in dit overzicht“** angezeigt: Es wird nicht angegeben, ob die Information fehlt, nicht verfügbar oder anderweitig nicht registriert ist. Öffnen Sie **„Begrippen uitgelegd“** für die Bedeutung einer Kategorie, einer Registrierung und einer ID sowie für eine Erklärung der angezeigten Datumsangaben und technischen Bezeichnungen. Wenn ein Server der Version 2 einen Wert absichtlich zurückhält, weil dieser auch eine andere Person betrifft, OciDeck Der Grund wird neben dem entsprechenden Feld angezeigt, anstatt den Wert als fehlend darzustellen. Ältere Server werden weiterhin unterstützt, können diese Unterscheidung jedoch nicht bieten. *(Aktualisiert am 24.09.2026.)*

Verschachtelte Objekte und Listen werden als beschriftete Felder und nummerierte Abschnitte anstatt als JSON-Block dargestellt. Der generische Viewer zeigt weiterhin Kategorien und Felder an, die von einem neueren Server eingeführt wurden, anstatt sie stillschweigend auszublenden. Bei einem unbekannten Feld werden sowohl eine lesbare Bezeichnung als auch der ursprüngliche technische Name angezeigt, sodass der Wert auch vor der Implementierung noch verständlich genug ist, um ihn mit der Organisation zu besprechen. OciDeck kennt dieses Serverfeld.

Verwenden Sie **„Zoeken in uw gegevens“,** um die Übersicht zu filtern. Die Suche findet lesbare Bezeichnungen, technische Originalnamen und Werte, einschließlich Werte, die in Objekten oder Listen verschachtelt sind. Bei einer Übereinstimmung in einem Kategorienamen oder einer Beschreibung wird die gesamte Kategorie beibehalten; bei einer Übereinstimmung innerhalb eines Datensatzes werden die entsprechenden Datensätze beibehalten. Übereinstimmende Kategorien werden automatisch geöffnet, sodass das Ergebnis sofort sichtbar ist. Die Ergebnisanzahl gibt Kategorien an, nicht einzelne Felder oder Datensätze. Leeren Sie das Suchfeld, um die vollständige Übersicht wiederherzustellen. Die Filterung erfolgt lokal über die bereits abgerufene Kopie. OciDeck Der Suchtext wird nicht an den eLearning-Server gesendet.

Diese Übersicht wird nur angezeigt, solange der Dialog **„Mijn cursussen“** geöffnet ist. OciDeck Die Datei wird weder automatisch gespeichert noch in die Zwischenablage kopiert. Beim Schließen des Dialogfelds wird die abgerufene Kopie freigegeben; beim späteren Öffnen **von „Meine Daten“** wird sie erneut abgerufen.

Die Kategorie **„Einsicht und Änderung“** zeigt an, wann Daten aus Ihrem Lerndatensatz eingesehen oder geändert wurden, welcher Teil und zu welchem Zweck dies geschah und welche organisatorische Rolle die Aktion ausführte. Der Server speichert das zugrunde liegende Konto intern zur Untersuchung, gibt aber nicht automatisch den Namen eines Mitarbeiters preis: Die Organisation muss zunächst die Rechte beider Personen abwägen. Ihr eigener Zugriff ist klar vom Mitarbeiterzugriff getrennt. Die Übersicht gibt außerdem an, seit wann diese Aufzeichnung verfügbar ist; frühere Zugriffe können nachträglich nicht rekonstruiert werden.

Die Übersicht dient der Überprüfung der angegebenen Werte und stellt keine vollständige Auskunft gemäß DSGVO dar. Sie bestätigt nicht, dass der Server alle personenbezogenen Daten bereitgestellt oder alle Zugriffsanforderungen erfüllt hat. Erkundigen Sie sich bei der ausgewählten Organisation nach den Verarbeitungszwecken, Empfängern, Quellen, Aufbewahrungsfristen, etwaigen Überprüfungen der verantwortlichen Person und Ihren weiteren Datenschutzrechten.

Eine Lektion kann eine Auswahl aus einer größeren Präsentation sein. OciDeck verwendet die gleichen dauerhaften **Überspringmarkierungen** wie bei herkömmlichen Präsentationen: Übersprungene Folien bleiben im erstellten Dokument erhalten. Markdown Diese Folien werden jedoch nicht angezeigt und stellen keine gültigen Kursfortschrittspositionen dar. Die übrigen Folien bilden in ihrer Präsentationsreihenfolge die Lektion.

Wenn Sie die Wiedergabe verlassen oder beenden, OciDeck Es wird ein Snapshot mit der letzten Folie, dem Fortschritt und den angezeigten Millisekunden pro Folie gesendet. Antworten, Punktzahlen, Notizen oder Kursinhalte werden nicht als Fortschritt übermittelt. „Angezeigt“ bezieht sich auf die tatsächliche Bildschirmzeit und ist kein Nachweis für Aufmerksamkeit oder Lernerfolg. Bei vorübergehender Serververfügbarkeit bleiben maximal 100 ausstehende Snapshots im Systemschlüsselbund gespeichert und werden nach der nächsten authentifizierten Verbindung erneut gesendet. Beim Abmelden wird das Aktualisierungstoken entfernt, der ausstehende Fortschritt bleibt jedoch erhalten. Ein Serverwechsel ist nicht möglich, solange der Fortschritt noch wartet; nur ein vollständiges Zurücksetzen der lokalen Daten entfernt die Warteschlange.

<a id="joining-through-an-invitation"></a>

### Teilnahme über eine Einladung

Eine Organisation kann Ihnen eine Einladungsnummer und einen Einmalcode aushändigen, anstatt Sie aufzufordern, zuerst ein Konto zu erstellen. Wählen Sie unter **Integraties → eLearning** **die Option „Einladungscode verwenden“** und geben Sie beides ein. OciDeck zeigt an, für wen die Einladung bestimmt ist, bevor irgendetwas erstellt wird. Wenn Sie noch kein Konto haben, registrieren Sie sich mit der eingeladenen E-Mail-Adresse, Ihrem Namen und einem selbst gewählten Passwort; OciDeck Sie werden dann angemeldet. Wenn Sie bereits angemeldet sind, verknüpft die Annahme die Organisation mit Ihrem bestehenden Konto. OciDeck Der Browser kann weiterhin aufgefordert werden, Ihre Identität zu bestätigen. Eine falsche oder abgelaufene Kombination führt zu einer allgemeinen Fehlermeldung, daher kann die Route nicht verwendet werden, um festzustellen, ob eine Adresse existiert.

<a id="bookings-and-your-calendar"></a>

### Buchungen und Ihr Kalender

**Meine Anmeldungen** listen Ihre gebuchten Termine auf – anstehende, angebotene und vergangene – und ermöglichen Ihnen, einen angebotenen Platz zu bestätigen oder abzulehnen. Die Terminkarte **„Agenda koppeln“** erstellt einen persönlichen Kalenderlink: Fügen Sie ihn einmalig in Ihre Kalender-App ein, und Ihre Termine werden dort angezeigt und bleiben über Änderungen und Stornierungen auf dem Laufenden. Der Link wird genau einmal angezeigt; jeder, der ihn besitzt, kann Ihre Termine einsehen, geben Sie ihn daher nicht weiter. Mit „ **Neuer Link“** wird der Link ausgetauscht (der alte Link funktioniert sofort nicht mehr), und **„Intrekken“** beendet das Abonnement vollständig. OciDeck Es wird lediglich das Ablaufdatum auf Ihrem Gerät gespeichert – der Link selbst wird niemals gespeichert – und Sie werden daran erinnert, die Gültigkeit vor Ablauf zu verlängern.

<a id="badges-evidence-and-certificates"></a>

### Abzeichen, Nachweise und Zertifikate

**„Meine Auszeichnungen“** zeigt die von Ihrer Organisation ausgestellten Auszeichnungen mit ihrem jeweiligen Gültigkeitsdatum an. Unter einer Auszeichnung listet „ **Noch nicht für diese Auszeichnung“** die noch offenen Anforderungen auf – beispielsweise einen Nachweis, einen Kurs oder eine bestandene Prüfung. Über die Schaltfläche „ **Einreichen** “ neben einer Nachweisanforderung wird der Einreichungsdialog geöffnet, in dem der entsprechende Nachweistyp bereits ausgewählt ist.

Unterhalb der Abzeichen befinden sich Ihre Uploads und die von Ihnen zur Prüfung eingereichten Nachweise: Solange sich ein Upload in der Quarantäne für den Virenscan befindet, gilt er noch nicht als Nachweis. Der Prüfstatus eines Dokuments wird von „ *eingereicht“* über *„angenommen“* bis „ *abgelehnt“* angezeigt. Ein noch nicht geprüftes Dokument kann zurückgezogen werden. **„Zertifikate“** listet die von der Organisation ausgestellten Zertifikate auf; **„Ansehen“** öffnet die PDF-Datei im Lesemodus und **„Bewaren“** speichert eine Kopie auf Ihrer Festplatte.

Unter **Externes Portfolio** können Sie Anmeldeinformationen importieren, die Sie bereits an anderer Stelle besitzen: Fügen Sie den öffentlichen Verifizierungslink ein oder wählen Sie eine Anmeldeinformationsdatei aus, wählen Sie aus den gefundenen Anmeldeinformationen aus, welche Sie teilen möchten – nichts, was Sie nicht auswählen, wird importiert – und **Delen als bewijs** übermittelt sie als Nachweis des von Ihnen gewählten Typs.

<a id="profile-photo"></a>

### Profilfoto

Ihr eLearning-Profil zeigt ein Foto an, sobald Sie eines festgelegt haben. In der Profilansicht können Sie unter **„Profilfoto ändern“** ein PNG-, JPEG- oder WebP-Bild mit bis zu 5 MB auswählen oder **unter „Profilfoto entfernen“** das Foto entfernen. Ihre Organisation und andere Teilnehmer sehen dann kein Foto mehr in Ihrem Konto.

<a id="organisation-themes"></a>

### Organisationsthemen

Wenn Ihre Organisation Präsentationsvorlagen veröffentlicht, erhält die Vorlagenauswahl in den Stileinstellungen die Schaltfläche **„Organisationsvorlage“**. Diese listet die von der Organisation bereitgestellten Vorlagen auf. Durch die Übernahme einer Vorlage wird deren Definition in Ihre eigenen Stilprofile kopiert. Sofern Sie die entsprechenden Berechtigungen besitzen, können Sie auch ein lokales Stilprofil an die Organisation zurückveröffentlichen. Es wird erkannt, wenn zwei Personen dieselbe Vorlage bearbeiten. OciDeck fragt dann, ob die Serverversion überschrieben oder übernommen werden soll, anstatt die andere Bearbeitung stillschweigend zu überschreiben.

<a id="importing-scorm-qti-xapi-cmi5-aicc-and-olx"></a>

### Importieren von SCORM, QTI, xAPI/cmi5, AICC und OLX

OciDeck Kann die Struktur eines E-Learning-Pakets lesen: SCORM- und IMS-Content-Packaging, QTI 2.x/3.x, cmi5- und xAPI-Aktivitätsmetadaten, AICC-Kursstrukturen und OLX (Open edX). Die Erkennung erfolgt anhand **des** Paketinhalts und nicht anhand der Dateiendung – beispielsweise einer `imsmanifest.xml`.xAPI-Datei, eines QTI-Namensraums, `cmi5.xml` einer .xAPI-Datei `course.xml` mit dem OLX-Namensraum oder den AICC- Dateien `.crs` ( `.au`/// `.cst`) `.des`. Auch lose xAPI-JSON- oder QTI-XML-Dateien werden erkannt. Alles findet auf Ihrem Rechner statt. OciDeck ist kein LRS und sendet keine xAPI-Anweisungen.

Was übernommen wird, sind **Struktur und Titel**: die Organisationselemente und Einträge eines Manifests, die Bewertungselemente einer QTI-Datei, die Lerneinheiten eines CMI5-Kurses, die Lektionen eines Online-Kurses `.au` und die Abläufe eines Online-Kurses `course.xml`. Pro Element wird eine Folie erstellt, bei einem QTI-Element zusätzlich dessen Kennung und den Aufgabentext. **Nicht** übernommen wird der restliche Inhalt – der HTML-Code eines SCORM-Elements, der Text einer OLX-Einheit und bei einer Frage die **Antwortmöglichkeiten und der Lösungsschlüssel**. Diese werden weder konvertiert noch irgendwo gespeichert, nicht einmal im Hintergrund: Die importierte Folie enthält eine sichtbare Platzhalterzeile, die darauf hinweist, dass der Inhalt nicht vollständig konvertiert wurde und Sie auffordert, die Frage und die Antworten manuell hinzuzufügen. Ein importiertes QTI-Element ist eine Textfolie, keine Fragefolie. Wenn Sie das Original später benötigen, müssen Sie das Paket aufbewahren. Lieber eine Folie, die signalisiert, dass sie noch nicht fertig ist, als eine, die fertig aussieht, aber leer ist.

> **Es gibt derzeit keine Möglichkeit, diesen Import über die Benutzeroberfläche zu starten.** Die Dateiauswahl hinter **„… → Präsentationen importieren…“** bietet weiterhin nur die Optionen „“ `.pptx`, `.odp` „“ und `.key` „“, und das Ziehen eines Pakets in das Fenster erfolgt über dieselbe Liste. Die Reader sind zwar im Build enthalten und getestet, aber nicht über ein Menü erreichbar. Daher beschreibt dieser Absatz eine Funktion und keinen Workflow. *(Stand: 06.09.2026, #1992–#1997.)*

<a id="the-assessment-definition-beside-the-file"></a>

### Die Bewertungsdefinition neben der Datei

Ein Test als Ganzes – seine Abschnitte, Bestehensgrenze, Zeitlimits, Navigationsmodus, Abschlussregel sowie die aus QTI übernommenen Barrierefreiheitsmetadaten – ist keine Eigenschaft einer einzelnen Folie und gehört daher neben `.md` diese, in eine separate Datei namens „sideal.txt“ `<name>.elearning.json` (die gleiche Anordnung wie bei Freihandanmerkungen und Benutzernotizen). Das Modell für diese Datei existiert, wird regelmäßig aktualisiert und enthält bereits die Regel, die alle anderen separaten Dateien verwenden: eine Datei aus einer neueren Version. OciDeck Ihre Datei wird vollständig abgelehnt, anstatt sie nur teilweise zu lesen, und Schlüssel, die Ihr Build nicht erkennt, werden unverändert übernommen, anstatt verworfen zu werden. **Die App schreibt oder liest die Datei noch nicht**. Bis dahin ist eine Zusammenfassungsfolie für die Bewertung das, was Sie manuell erstellen, und der Sidecar ist eine Form, die auf den Code wartet, der sie speichert. *(Angegeben am 06.09.2026, #2006–#2007; die Versionsregel wurde am selben Tag hinzugefügt, nachdem in diesem Absatz vermerkt wurde, dass sie versprochen, aber noch nicht umgesetzt wurde.)*

<a id="libreplan-connector-optional"></a>

## LibrePlan Anschluss (optional)

Der LibrePlan Der Konnektor ist ein optionales Modul, das einen Snapshot eines Projekts aus einem [LibrePlan](https://www.libreplan.dev/) Instanz und wandelt sie um in OciDeck Folien. Es ist **schreibgeschützt**: Der Connector ruft nur Daten ab (HTTP GET) und schreibt niemals etwas zurück. LibrePlan Wie die anderen optionalen Module ist es **standardmäßig deaktiviert** und nur in der Desktop-Version verfügbar. In der Webversion wird dies zwar im entsprechenden Tab erklärt, es werden aber keine weiteren Funktionen angeboten, da der Connector sein Passwort im Betriebssystem-Schlüsselbund speichert, auf den die Browserversion nicht sicher zugreifen kann. *(Hinzugefügt am 07.08.2026.)*

<a id="enabling-and-configuring"></a>

### Aktivieren und Konfigurieren

Aktivieren Sie es unter **Einstellungen → Erweiterungen** mit der **LibrePlan-Anschlussschalter**. Nach der Aktivierung wird ein **LibrePlan Der Reiter „Connector“** erscheint in der Seitenleiste der Einstellungen. Auf diesem Reiter geben Sie Folgendes ein:

- die **Server-URL** des LibrePlan Instanz (zum Beispiel `https://libreplan.example.org/libreplan/`);
- A **Benutzername** Und **Passwort**Das Passwort wird im Schlüsselbund Ihres Betriebssystems gespeichert und ist mit der Server-URL und dem Benutzernamen verknüpft – niemals in der Präsentation und niemals in den App-Einstellungen.

**Für einen Server in Ihrem eigenen Netzwerk können Sie den vertrauenswürdigen internen Server** aktivieren . Dadurch wird unverschlüsseltes HTTP ermöglicht und private Adressen können NetGuard passieren. OciDeck Andernfalls wird die Verbindung verweigert; ist HTTPS deaktiviert, ist HTTPS erforderlich. Klicken Sie auf **„Verbindung** testen“, um die Einstellungen zu überprüfen – dabei wird eine einzelne Anfrage an den Server gesendet und der Erfolg oder der Grund für das Fehlschlagen gemeldet.

<a id="importing"></a>

### Importieren

Press **Importeren uit LibrePlan** auf LibrePlan Registerkarte. In einem Dialogfeld können Sie auswählen, welche Folien angezeigt werden sollen; standardmäßig sind alle ausgewählt:

- **Gantt-Planung** – der Projektplan mit Terminen, Abhängigkeiten und Meilensteinen.
- **WBS** – die Projektstrukturplanung als hierarchischer Baum.
- **Projectstatus** – ein Cockpit mit Fortschrittsanzeige und Anzeige der geplanten Betriebsstunden.
- **Meilensteine** – eine Zeitleiste der Projektmeilensteine.
- **Kritieke-Pad** – ein Flussdiagramm der längsten Abhängigkeitskette.
- **Ressourcen** – eine Tabelle mit Maschinen und Arbeitskräften.
- **Stundenzettel** – eine Tabelle der protokollierten Stunden, die aus den Arbeitsberichten entnommen wird.
- **Resourcebelasting** — ein Balkendiagramm der Stunden pro Ressource und Tag über die letzten 30 Tage.

Die erstellten Folien werden in die aktuelle Präsentation eingefügt. Falls ein einzelner Teil fehlschlägt – beispielsweise ein Endpunkt nicht verfügbar ist – meldet der Konnektor dies als Warnung, fährt aber fort, sodass die restlichen Folien dennoch erstellt werden.

<a id="limits"></a>

### Grenzen

- Der Konnektor importiert **pro Durchlauf ein Projekt**: Er liest die Projektliste vom Server und wählt das erste Projekt aus. Sind mehrere Projekte auf dem Server vorhanden, wird dies in einer Warnung angezeigt. Derzeit gibt es jedoch keine Möglichkeit, ein anderes Projekt auszuwählen – die Auswahl eines bestimmten Projekts ist noch nicht implementiert.
- Die Gantt-Diagrammfolie ist auf 30 Aufgaben, der Projektstrukturplan auf 50 Knoten und Tabellen auf 100 Zeilen begrenzt. Eine Folie ist eine Zusammenfassung, keine vollständige Planungsdatei; ein größeres Projekt wird entsprechend gekürzt.
- Der kritische Pfad ist eine **Annäherung** – die längste Abhängigkeitskette – und nicht die CPM-Berechnung. LibrePlan wird serverseitig ausgeführt.
- Die Dauer wird auf 8 Arbeitsstunden pro Tag geschätzt, weil LibrePlan Der Kalender von ist über den REST-Export nicht verfügbar.

<a id="documents"></a>

## Unterlagen

<a id="document-dossiers"></a>

### Dokumentendossiers

Verwenden Sie die Ordner-Schaltfläche neben den Registerkarten oder **„Datei → Neues Dossier“**, um ein Dokumentendossier zu erstellen. Wählen Sie einen übergeordneten Ordner und einen Titel. OciDeck Erstellt einen Ordner mit `dossier.json` einem lesbaren Inhalt `overzicht.md`. Mit **„Dokumente hinzufügen“** werden vorhandene lokale Dateien ausgewählt. Markdown Dokumente oder Präsentationen ( `.md`). Das Dossier speichert Verweise auf diese Quelldateien; es kopiert oder verändert sie nicht. Deckblatt und Inhaltsverzeichnis zeigen die nummerierte Reihenfolge an. Durch Ziehen einer Zeile oder mithilfe der Verschiebefunktionen lässt sich die Reihenfolge ändern; beim Entfernen einer Zeile wird nur der Verweis gelöscht.

Jede Dokumentzeile enthält außerdem **Dokumentdetails**. Hier können Sie den Dossiertitel, eine Kurzbeschreibung, das Dokumentdatum `YYYY-MM-DD` und den Autor/Bearbeiter angeben. Lassen Sie Datum oder Autor leer, wenn die Quelle keine Angaben dazu enthält. Diese Angaben gehören zur Dossierliste und bearbeiten nicht die Quelle. Wenn KI aktiviert und konfiguriert ist, kann **die Funktion „Details mit KI vorschlagen“** einen Entwurf anhand dieser Daten erstellen. Markdown Quelle. Überprüfen und ändern Sie die vorgeschlagenen Werte, bevor Sie speichern. Ein Vorschlag wird nur angefordert, wenn Sie die Schaltfläche drücken; große Quellen, die nicht vollständig gelesen werden können, werden nicht im Hintergrund zusammengefasst.

Verwenden Sie **„Dossier öffnen“**, um es erneut zu öffnen `dossier.json`. Sie können entweder nur die Übersicht anzeigen lassen oder die referenzierten Dokumente in Registerkarten öffnen. Durch Auswählen einer Zeile wird das entsprechende Dokument oder die Präsentation geöffnet. OciDeck Die üblichen Sicherheitsprüfungen werden durchgeführt. Über die Schaltfläche **„Zurück zum Dossier“** gelangen Sie von der Registerkarte zur Übersicht. Die **Option „Als Dokument öffnen“** öffnet `overzicht.md` die normale Dokumentenregisterkarte, wo auch der übliche Dokumentenexport verfügbar ist.

Jede Zeile speichert den SHA-256-Hash der Bytes der Quelldatei zum Zeitpunkt des Hinzufügens. **„SHA-256 prüfen“** vergleicht die aktuell gespeicherte Quelldatei mit diesem Wert; „ **Alle** prüfen“ prüft jede Zeile. Geänderte, fehlende oder unlesbare Dateien werden separat angezeigt. Nicht gespeicherte Änderungen in einem geöffneten Tab werden bei dieser Festplattenprüfung nicht berücksichtigt. Der gespeicherte Wert ändert sich nur, wenn Sie nach Anzeige der vorherigen und aktuellen Hashwerte explizit eine neue Referenz akzeptieren. SHA-256 erkennt hier eine Abweichung vom im Dossier gespeicherten Wert; es beweist nicht, wer eine Datei erstellt oder genehmigt hat. Sie können eine Datei unabhängig prüfen `shasum -a 256 <filename>`.

Der Markdown Die Übersicht bleibt auch ohne OciDeck Die Bearbeitungsreihenfolge, Quellpfade und Hashwerte bleiben `dossier.json` erhalten. Beide Dossierdateien müssen zusammengehalten werden. Die Quelldokumente müssen beim Öffnen oder Überprüfen des Dossiers weiterhin unter ihren gespeicherten Pfaden verfügbar sein. Diese Version akzeptiert lokale `.md` Dokumente und Präsentationen als Referenzen.

**Die Funktion „Dossier als PDF exportieren“** erstellt ein einzelnes PDF-Dokument: ein Deckblatt, ein nummeriertes Inhaltsverzeichnis und die referenzierten Dokumente in der Reihenfolge des Dossiers. Sie können festlegen, ob vor jedem Dokument eine Informationsseite eingefügt werden soll. Diese Seite enthält die Nummer, den Titel, eine verfügbare Beschreibung, das Datum und den Autor sowie den gespeicherten SHA-256-Hash. Markdown Die Präsentation wird hier als Dokumentinhalt formatiert und nicht als Folien exportiert. Das Standard-Datenschutzprofil schwärzt erkannte personenbezogene Daten; wählen Sie das vollständige Profil explizit aus, falls dies für den Empfänger erforderlich ist. Klassifizierungs- und Datenschutzprüfungen für den Export gelten weiterhin. Vor dem Erstellen der PDF-Datei, OciDeck Jede Quelle wird anhand des im Dossier gespeicherten SHA-256-Hashs geprüft. Eine fehlende oder geänderte Quelle verhindert den Export; die PDF-Datei aktualisiert den Referenz-Hash nicht. In dieser Version können keine PDF- und Office-Dateien als Quellen hinzugefügt werden.

Neben Präsentationen, OciDeck bearbeitet **Dokumente**: ein fließender, einfacher Markdown Es handelt sich eher um eine Datei als um eine Präsentation mit Folien. Ein Dokument ist eine gewöhnliche Datei `.md` ohne Folienstruktur und ohne Marp-Vorspann, daher lässt es sich in jedem Browser problemlos öffnen und lesen. Markdown Tool. Dies ist ein separater Dateityp, der sich von Präsentationen unterscheidet; beide werden nebeneinander in Registerkarten angezeigt, und eine Dokumentenregisterkarte enthält ein kleines Dokumentsymbol, sodass Sie die beiden auf einen Blick unterscheiden können. *(Hinzugefügt am 06.08.2026.)*

Das Design hinter diesem Modus – der Festplattenvertrag, welche Daten gerendert werden und welche nicht, und warum die Konvertierung bewusst verlustbehaftet ist – ist in \[Referenz einfügen\] beschrieben [`docs/design/DOCUMENT_MODE.md`](design/DOCUMENT_MODE.md).

<a id="creating-opening-and-saving-a-document"></a>

### Erstellen, Öffnen und Speichern eines Dokuments

- **Ein neues Dokument,** das über die Menüleiste oder den Begrüßungsbildschirm geöffnet wird, startet ein leeres Dokument in einem neuen Tab. Ein einfaches Dokument, das `.md` Sie auf dem üblichen Weg **öffnen** (über den Begrüßungsbildschirm oder `Ctrl/Cmd + O`), wird als Dokument und nicht als Präsentation geöffnet; OciDeck Die beiden lassen sich durch das Fehlen von unterscheiden `marp: true`, sodass auf der Festplatte nichts eine Datei als " OciDeck 'S".
- **So finden Sie sie wieder**: Der Dialog „Öffnen“ ( `Ctrl/Cmd + O`) und *die Suchfunktion* listen Dokumente und Präsentationen in einer Liste auf. Jede Zeile zeigt mit einem Symbol und einer Bezeichnung an, um welchen Dateityp es sich handelt. Die Schaltflächen *„Alle“, „Präsentationen“ und „Dokumente“* – inklusive der Zählungen – filtern die Liste nach einem Typ. Neben Präsentationen zählen `.md` auch Dokumente `.markdown` und `.txt` Präsentationen. Um den Inhalt vor dem Öffnen anzuzeigen, aktivieren Sie unter *„Einstellungen“ → „Speicher“ → „Öffnen“ → „Vorschau beim Öffnen anzeigen“*: Eine gerenderte Vorschau der ausgewählten Datei erscheint neben der Liste – die erste Folie einer Präsentation, der Einleitungstext eines Dokuments. Diese Einstellung ist standardmäßig deaktiviert, da die Vorschau eine noch nicht ausgewählte Datei anzeigt. Außerdem wird dieselbe Datei geöffnet wie die Datei selbst. OciDeck Die Meldung „Öffnen verweigert“ wird hier ebenfalls nicht angezeigt. *(Hinzugefügt am 19.08.2026: Die Suchlisten zeigten nur Marp-Präsentationen an, daher konnten Ihre eigenen Dokumente dort nicht gefunden werden.)*
- **Startordner.**  *Unter Einstellungen → Speicher → Startordner* können Sie festlegen, dass Dokumente und Präsentationen in verschiedenen Bibliotheken beginnen. Lassen Sie eine Auswahl leer und OciDeck Verwendet wie zuvor die erste Bibliothek. Die nativen Dialogfelder zum Öffnen und Speichern werden dort geöffnet; die In-App-Liste durchsucht weiterhin alle Bibliotheken.
- **Schlüsselwörter.** Dokumenteigenschaften und Präsentationsinformationen werden `keywords` als Chips bearbeitet. Der Öffnen-Dialog verfügt über einen separaten Schlüsselwortfilter, der nur diese Zeile, nicht den Textkörper, berücksichtigt.
- **Save** ( `Ctrl/Cmd + S`) schreibt Ihre **bytegenaue Masterdatei**: Das Öffnen eines Dokuments und erneute Speichern ohne Bearbeitung ergibt eine bytegenaue Datei. OciDeck Es werden keine Vorspanntexte eingefügt, keine Folientrenner erzwungen und keine eigene Normalisierung angewendet. Dies ist die Kopie, die Sie behalten, sichern und später bereinigen. `Ctrl/Cmd + S` Der Menüpunkt *„Datei → Speichern“ speichert ein Dokument in* **jedem Modus** – sowohl im visuellen als auch im Quellcode-Modus – genau wie eine Präsentation. Für ein Dokument, das noch keine Datei besitzt oder dessen Datei nicht mehr beschrieben werden kann (verschoben, schreibgeschützt, keine Berechtigungen), wird auf „ *Speichern unter…“* zurückgegriffen, sodass Ihre Arbeit immer als Kopie erhalten bleibt und nicht verloren geht. *(Geändert am 08.08.2026: Das Speichern über eine Dokumentregisterkarte, insbesondere im visuellen Modus, hatte zuvor keine Auswirkung, da die Verknüpfung nur das Speichern von Präsentationen kannte.)*
- **Die Wiederherstellung nach einem Absturz umfasst auch Dokumente.** Ein ungespeichertes Dokument, das beim Absturz geöffnet war, wird ebenfalls wiederhergestellt. OciDeck Wenn die Anwendung unerwartet beendet wird, wird sie beim nächsten Start wie eine Präsentation wiederhergestellt. Der Snapshot enthält den Quelltext des Dokuments (einschließlich aller Formatvorlagen) und nichts anderes; ein bereits gespeichertes und seitdem nicht mehr verändertes Dokument wird nicht beibehalten. Wie bei einer Präsentation gibt es in der Browserversion keine Wiederherstellung nach einem Absturz – es gibt keinen Ordner, in dem ein Snapshot gespeichert werden könnte. *(Hinzugefügt am 08.08.2026.)*
- Ein Dokument hat ein **Arbeitsverzeichnis,** genau wie eine Präsentation: Bilder befinden sich im Ordner `\<image\>` `images/` und Diagrammdaten im Ordner `\<diagramm\> ` `data/*.json` **neben** dem Dokument `.md`. Ein Bild, das Sie vor dem ersten Speichern einfügen, bleibt im Arbeitsspeicher, bis Sie speichern, und wird dann in den Ordner `\<image\>` eingefügt `images/`– der gleiche Hinweis „Dieses Bild geht verloren“ gilt wie bei einer Präsentation.
- Ein Dokument kann nur eine **TLP-Klassifizierung** für die gesamte Datei haben. Wählen Sie diese in der Dokumentsymbolleiste über die **TLP-** Steuerung aus. Anders als bei einer Präsentation gibt es keine separate Ebene pro Seite oder Abschnitt. Wenn eine Ebene ausgewählt ist, erscheint deren offizielle Bezeichnung in der Kopf- und Fußzeile in Visual, Source und Pages und wird in die Datei übernommen. Markdown Kontinuierlicher HTML- und LaTeX-Export. Wählen Sie **„Grün“**, um die `tlp:` Zeile wieder zu entfernen; ein ansonsten einfaches Dokument wird zu einem einfachen Dokument. Markdown wieder Byte für Byte.

<a id="importing-a-word-or-libreoffice-document"></a>

### Importieren eines Word-Dokuments oder LibreOffice dokumentieren

**Der Dokumentenimporteur** (Begrüßungsbildschirm oder die Dokumentsymbolleiste) öffnet ein `.docx`, `.odt`, `.xlsx`, `.ods` oder `.csv` ein neues Dokument: Überschriften, Absätze, Listen, Tabellen, Fettdruck/Kursivschrift und Links werden übernommen. Markdown Der Import erfolgt nach bestem Bemühen und schreibt niemals in die Quelldatei. *(Hinzugefügt am 18.09.2026, #2101.)*

**Tabellenkalkulationen.** Seit dem 02.10.2026 (#2225) akzeptiert dieselbe Aktion auch Kommas und Tabellenblätter `.xlsx`: Jedes Tabellenblatt wird zu einer Überschrift, gefolgt von einer GFM-Tabelle, deren erste Zeile die Überschrift ist. Formeln werden als der zuletzt berechnete Wert des Tabellenblatts übernommen, Datumsangaben als Datumsangaben ; Bilder, Diagramme, verbundene Zellen und Formatierungen bleiben unverändert. `.ods` `.csv` `yyyy-mm-dd` Markdown Die Form und die nicht übernommenen Daten werden in der Liste der *nicht importierten Dateien* aufgeführt, anstatt stillschweigend verworfen zu werden. Eine per Drag & Drop in das Fenster gezogene Tabellenkalkulation verhält sich genauso, und eine über „ **Öffnen“** ausgewählte Tabellenkalkulation zeigt eine Snackbar mit dem Importangebot an, anstatt in einer Sackgasse zu landen. Der Import unterstützt bis zu 65.536 Zeilen und 1.024 Spalten pro Tabellenblatt sowie insgesamt eine Million Tabellenzellen. Größere Tabellenblätter werden mit einer Fehlermeldung abgelehnt, wobei jedoch Zeilen- und Spaltenwiederholungen oberhalb der Tabellenblattgrenzen abgeschnitten werden; fehlende Inhalte werden als nicht übernommen gemeldet. Die Originaldatei bleibt unverändert.

**Die Hausformatierung wird übernommen.** Seit dem 19.09.2026 (#2119) liest der Import auch die im Dokument hinterlegte Hausformatierung aus, und wenn er etwas findet, wird dies in einem Dialogfeld – „ **Stilübergabe?** “ – angezeigt, bevor das Dokument geöffnet wird:

- Die **Schriftarten** von Überschriften und Fließtext, benannt nach dem Namen, den das Dokument verwendet (Word-Design). *wesentlich* Und *unerheblich* Schriftarten, die `heading 1` Stil, die Standardabsatzschriftart; LibreOffices *Überschrift* Und *Standard* (Stile). Wenn OciDeck die gewünschte Schriftart nicht selbst anzeigen kann, gibt die Zeile an, welche angebotene Schriftart stattdessen verwendet wird. *Aptos (außerhalb von Calibri, vor dem Export)* — und der Name wird für den Export beibehalten, siehe [Erstellen eines Dokumentstils](#building-a-document-style);
- die **Farben** des Textes, der Überschriften (Überschrift 1) und des thematischen Akzents als Farbfelder;
- Das **Logo**: ein Bild, das in der Standardkopf- oder -fußzeile angezeigt wird – so funktioniert es bei Word und LibreOffice Fügen Sie auf jeder Seite ein Bild ein – oder ein Bild, das seitenverankert auf jeder Seite eingefügt wurde. Es wird zum Dokumentlogo, an der Seite (links/rechts) und am Rand (oben/unten), wo es sich befand, und in der Breite, die es hatte. Ein Bild, das nur auf der Titelseite erscheint, ist kein Logo und wird als solches aufgeführt; ebenso ein zentriertes Bild (das Format kennt links und rechts; es wird linksbündig platziert) und ein reines Vektorbild ohne Raster-Fallback.
- der **Kopf- und Fußzeilentext** und ob die Fußzeile eine **Seitenzahl** enthält;
- **Niet overgenomen**: was das Stilprofil nicht halten kann — meistens eine zweite Überschriftenfarbe (Word gibt Überschrift 2 eine eigene Farbe; ein Stilprofil hat eine Überschriftenfarbe).

Die Übernahme des Stils ist optional, da er bereits vorhanden sein oder absichtlich entfernt werden kann. **„Nur Text“** öffnet das Dokument ohne Stil. **„Stil übernehmen“** speichert ein neues Stilprofil unter dem Namen im Feld ( standardmäßig *„Stil von“ `<title>`*, ansonsten der Titel aus den Dokumenteigenschaften, die erste Überschrift oder der Dateiname) und fügt es `theme: <name>` in den Vorspann des Dokuments ein, genau wie die Schaltfläche „Stil“. Wenn bereits ein Profil diesen Hausstil *verwendet* – also dieselben Schriftarten, Farben, Kopf- und Fußzeilen sowie dieselben Logo-Bytes –, wird dies im Dialogfeld angezeigt und „ **Stil beibehalten“** angeboten, sodass beim Importieren eines zweiten Dokuments aus derselben Vorlage kein zweites Profil erstellt wird. Mit dem Kontrollkästchen **„Als Dokumentlogo verwenden“** können Sie den Stil ohne Bild übernehmen. In der Webversion bleibt das Profil erhalten, das Logo ist jedoch nur für diese Sitzung sichtbar.

<a id="document-properties-in-the-header-and-footer"></a>

### Dokumenteigenschaften in Kopf- und Fußzeile

Öffnen Sie **„Dokument“ \> „Eigenschaften“** in der Dokument-Symbolleiste, um die Werte für dieses Dokument festzulegen. **Titel**, **Untertitel** und **Autor** sind immer verfügbar; verwenden Sie **„Hinzufügen“** für weitere Felder wie z. B. `case-id` „Text“ `version` oder „Autor“. Ein benutzerdefinierter Name beginnt mit einem Kleinbuchstaben und besteht anschließend nur aus Kleinbuchstaben, Ziffern `_` oder „- `-` “. Namen für Seiteneinrichtung, Formatvorlage und TLP – sowie Namen, die mit „-“ beginnen `ocideck_`– sind reserviert. Werte werden in einer Zeile angezeigt, mit maximal 100 Feldern und 4096 Zeichen pro Wert. Wenn Sie einen Wert leer lassen, wird dieses Feld beim Speichern des Fensters entfernt. Enthält eine handschriftliche Datei denselben Namen zweimal, werden beide Werte als Zeilen angezeigt, und Sie werden aufgefordert, das Duplikat vor dem Speichern zu entfernen oder umzubenennen.

In *Einstellungen → Präsentation → Stilprofil → Dokument*, setzen `{title}`, `{subtitle}`, `{author}` oder eine individuelle `{case-id}` im **Kopfzeile** oder **Fußzeilentext**Der Stil ist die wiederverwendbare Vorlage; jedes Dokument liefert seine eigenen Werte. Wenn ein Platzhalter kein passendes Feld hat, hinterlässt OciDeck einen Fehler. `{name}` Die Eigenschaften sind sichtbar, sodass fehlende Elemente nicht unbemerkt bleiben können. Ein Wert wird als Literaltext und nicht als eigenständiges Markdown-Element behandelt. Daher kann eingegebener Text weder einen Link noch eine Formatierung zum Template hinzufügen.

Das gleiche Ergebnis erscheint in Visual, der Live-Quellcodevorschau und auf Seiten. Beim Export Markdown Die einzeiligen Felder bleiben im Frontmatter erhalten; fortlaufendes HTML und LaTeX platzieren ihre aufgelösten Werte in Kopf- und Fußzeile. OciWacht prüft diese Werte zusammen mit dem Dokumentkörper und wendet die gewählte Datenschutzprojektion an, bevor eine der drei Ausgaben erfolgt.

Der Dokumentenexport bietet diese Option absichtlich nicht an `.ocideck`: Dieses Paket ist ein Präsentationsformat und würde ein Dokument in Folien umwandeln. Verwenden Sie **„Speichern“**, um die bytegenaue Masterdatei zu erhalten. Markdown HTML oder LaTeX für eine projizierte Empfängerkopie.

<a id="the-editor-visual-source-and-pages"></a>

### Der Redakteur: Visuell, Quelltext und Seiten

Über einen Schalter am oberen Rand des Dokumenteditors kann die Arbeitsweise ausgewählt werden. *(Eine dritte Einstellung, **Paginas** ("Seiten"), wurde am 16.08.2026 hinzugefügt.)*

- **Visual** ist eine Rich-Text-Schreiboberfläche – Sie tippen direkt auf das Dokument, während es gerendert wird, wobei Tabellen und Bilder als bearbeitbare Blöcke angezeigt werden. Mermaid Diagramme werden als schreibgeschützte Karten direkt im Dokument angezeigt *(seit 02.09.2026; ein ```` ```chart ```` Zaun wird dort weiterhin als Quelltext angezeigt und kann im Quelltext bearbeitet werden).* In einem ausreichend breiten Fenster erscheint daneben eine **Gliederungsleiste** mit den Überschriften des Dokuments; ein Klick auf eine Überschrift führt direkt dorthin. Enthält die Datei eine Struktur, die die Rich-Text-Schnittstelle nicht verlustfrei verarbeiten kann – beispielsweise einen HTML-Kommentar, ein maskiertes Satzzeichen oder eine lose Tabellenzeile –, wird nur dieser Quelltextabschnitt zu einem bearbeitbaren **Quelltextblock** (mit der Beschriftung *„Quelle/Quelltext“* ): ein einzelner, nichtproportionaler Block, der den Text Byte für Byte enthält. Alles drumherum bleibt normaler Rich-Text, sodass ein einziger `<!-- marp -->` Fehler `\*` das gesamte Dokument in den Quelltextmodus zurücksetzt *(seit September 2026; zuvor zwang eine solche Zeile den gesamten Editor in den Quelltextmodus).* Innerhalb einer **Tabelle** wird jede Zelle so angezeigt, wie sie gedruckt wird – `**bold**` sie ist fettgedruckt und `` `code` `` befindet sich auf einem Code-Chip. Nur die Zelle, in der sich der Cursor befindet, zeigt ihren Code an. Markdown Denn genau das bearbeiten Sie gerade. Tippen, die Rücktaste und die Navigation halten Zelle, Cursor und Scrollposition an ihrem Platz; die Tabelle wird nicht bei jedem Tastendruck neu geöffnet. *(Geändert am 08.08.2026, erweitert am 24.08.2026.)*
- **Die Quelle** gibt die Rohdaten an Markdown Neben einer Live-Vorschau (die bei schmalem Fenster für zwei lesbare Spalten übereinander angezeigt wird) können Diagramme und Tabellen direkt in der Vorschau per Doppelklick bearbeitet werden. Jede Zeile hat links eine **Zeilennummer**: Diese zählt die Zeilenumbrüche in der Datei, kann nicht ausgewählt oder überschrieben werden und wird nicht im Kontext übernommen `.md`. Jeder Tastendruck wird direkt verarbeitet – im Gegensatz zu präsentationsorientierten Darstellungen gibt es keinen separaten „Anwenden“-Schritt. [Markdown Modus](#markdown-mode) unten.
- **Beim Umschalten bleibt die Position erhalten.** Beim Wechsel von der visuellen Ansicht zur Quelltextansicht oder zurück wird der Cursor an die entsprechende Stelle in der anderen Ansicht gesetzt, nicht an den Anfang des Dokuments. Genau das tun Sie, wenn Sie etwas im Quelltext *an einer bestimmten Stelle* anzeigen oder festlegen möchten. Zeichengenaue Präzision ist nicht immer möglich; befindet sich der Cursor innerhalb einer Formatierungsmarke, landet er an deren Anfang. *(Hinzugefügt am 19.08.2026.)*
- **Die Suche funktioniert in der aktuellen Ansicht.** Strg/Cmd+F öffnet die Suche auch dann, wenn die Registerkartenleiste oder Symbolleiste den Fokus hat. Wählen Sie ein Ergebnis aus, um den zugehörigen Textabschnitt in Visual, Quelltext oder Pages anzuzeigen. Strg/Cmd+H öffnet den separaten Ersetzungspfad; beim Ersetzen von Text bleiben Cursor und Ansicht in der Nähe der vorherigen Arbeitsstelle.
- **Beim Einfügen bleibt die Struktur eines Webeditors erhalten.** Cmd/Strg+V in Visual und Source bevorzugt weiterhin ein Bild, dann eine Tabellenkalkulationstabelle. Anschließend wird die **HTML-** Variante des Inhalts der Zwischenablage gelesen, sofern eine Webseite diese dort abgelegt hat (verschachtelte Listen, Überschriften, Links), und in HTML umgewandelt. Markdown Der HTML-Code selbst wird weder gespeichert noch gerendert. Falls kein HTML-Code vorhanden ist oder die Konvertierung kein brauchbares Ergebnis liefert, wird der Klartext aus der Zwischenablage verwendet, bereinigt von den üblichen Website-Elementen. Wortstile, Farben und Klassen werden nicht übernommen – nur die Dokumentstruktur. *(Hinzugefügt am 20.08.2026, #1595.)*
- **Einfügen ohne Formatierung entspricht einem Pluszeichen `Shift` (+ `Cmd/Ctrl`) `V`.** Die Einfügeposition bleibt gleich, aber nur die `text/plain` Zwischenablage-Variante wird übernommen: Kein Bildimport, keine Tabellenerkennung, keine HTML-Konvertierung, und in Visual Studio werden die eingefügten Zeichen nicht korrekt interpretiert. Markdown Dies ist der Akkord „Einfügen und Stil anpassen“ von macOS ( *Hinzugefügt am 27.10.2026, #2608.)*
- **Paginas** „Seiten“ formatiert das Dokument auf echten Blättern: mit der von Ihnen gewählten [Seitengröße und den Seitenrändern](#page-size-margins-bleed-and-writing-width) sowie – falls das Dokument eine Formatvorlage enthält – mit der zugehörigen Kopf- und Fußzeile und der Seitenzahl in der Fußzeile, sofern die Formatvorlage Seitenzahlen anzeigt. Eine festgelegte TLP-Ebene erzeugt diese beiden Zeilen auch dann, wenn das Dokument keine Formatvorlage hat, da die Klassifizierung möglicherweise nicht durch die Formatierung verschwindet. Ein nicht klassifiziertes Dokument ohne Formatvorlage wird als leeres Blatt angezeigt. Dies ist eine Lese- und Prüfansicht, keine dritte Schreibfläche: Sie schreiben im visuellen oder Quelltextmodus. Die Seitenumbrüche werden **gemessen**, nicht geschätzt – das Dokument wird einmal gerendert, und die Höhe jedes Blocks wird aus diesem Rendering übernommen, sodass ein Umbruch genau dort erfolgt, wo der Text tatsächlich endet. Ein Block, der noch passt, wird niemals halbiert; er wird als Ganzes auf das nächste Blatt verschoben. Nur ein Block, der auf kein Blatt passt (eine Tabelle oder ein Bild, das höher als der Textbereich ist), wird über so viele Blätter wie nötig geteilt, und der Block beginnt danach von neuem. Eine **Überschrift** steht nie allein am unteren Rand eines Blattes: Passen nicht mindestens zwei Textzeilen darunter auf derselben Seite, wird sie mit diesen verschoben – zwei Überschriften in einer Zeile bilden eine Gruppe, und eine zu große Tabelle zieht die darüber liegende Überschrift mit. *(Hinzugefügt am 16.08.2026; die Überschriftenregel vom 18.08.2026.)*

  **Was es nicht ist:** eine exakte Exportvorschau. Drei verschiedene Engines zerlegen die Seiten. OciDeck Die Darstellung erfolgt hier durch den Bildschirmrenderer von \[Name des Programms\], Ihren Browser beim Drucken des HTML-Exports und LaTeX beim Kompilieren `.tex`– und die Umbrüche erfolgen nicht unbedingt an derselben Stelle. Nutzen Sie diese Ansicht, um ungefähr zu sehen, wie das Dokument auf Papier aussieht und wo eine Überschrift ungünstig platziert ist; verlassen Sie sich nicht auf einen Zeilenumbruch.

Eine **Formatierungsleiste** für die gängigen Inline-Zeichen ist immer griffbereit – die Rich-Text-Werkzeugleiste in Visual, die Markdown Eine über der Quelle in Source und im visuellen Quell-Fallback. Eine **Einfügepalette** fügt die reichhaltigeren Blöcke als portable hinzu. Markdown: ein **Diagramm** (ein ```` ```chart ```` Zaun mit seinen Daten in `data/*.json`), eine **Tabelle** (eine GFM-Rohrtabelle), eine **Zeitleiste** (eine markierte GFM-Tabelle, die zuerst im normalen Tabelleneditor bearbeitet wurde), ein **Mermaid** Diagramm, **Bild** (kopiert in `images/`), **Seitenumbruch** ( `---` thematische Umbruchstelle) oder **Fußnote**. Jedes Element bleibt im Klartext, sodass die Datei weiterhin an anderer Stelle geöffnet werden kann. *(Seitenumbruch hinzugefügt am 08.08.2026 – siehe „ [Einfügen eines Seitenumbruchs“](#inserting-a-page-break) weiter unten; Fußnote hinzugefügt am 18.08.2026 – siehe [„Fußnoten](#footnotes) “.)*

<a id="tables-sorting-and-timelines"></a>

### Tabellen, Sortierung und Zeitleisten

In **der visuellen Ansicht** klicken Sie auf eine Tabellenzelle, um die Tabellensteuerelemente anzuzeigen. In **der Quelltextansicht** ist die Live-Vorschau dasselbe Raster: Klicken Sie auf eine Zelle und geben Sie den Text ein; es gibt kein Stiftdialogfeld. Die beiden Sortierschaltflächen sortieren die aktive Spalte aufsteigend oder absteigend. Mit **„Sortieren als…“** können Sie **„Automatisch“**, **„Text“**, **„Wert“**, **„Datum“** oder **„Zeit“ auswählen und anschließend** **„Abschließen“** oder **„Abschließen“** wählen . OciDeck Werte werden lokal erkannt. Falls eine Auswahl Werte nicht erkennt, wird zunächst erklärt, dass diese Zeilen in ihrer ursprünglichen Reihenfolge am Ende der Tabelle verbleiben. Wählen Sie **„Waarden bekijken“,** um die Zeilennummern und Literalwerte anzuzeigen, **„Sorteren toepassen“,** um fortzufahren, oder **„Annulleren“**, um die Tabelle unverändert zu lassen. Beim Sortieren werden ganze Quellzeilen verschoben, deren Zellinhalte jedoch nicht überschrieben werden. Mit dem Cursor in einer Zelle können Tastaturbenutzer die aktive Spalte mit `Alt+Shift+↑` den Pfeiltasten sortieren `Alt+Shift+↓` und **„Sorteren als…“** öffnen `Alt+Shift+S`.

**Über Einfügen → Zeitleiste** wird eine Tabelle mit Markierungen am Cursor eingefügt `Datum`. `Gebeurtenis` Klicken `Status` Sie beim Bearbeiten auf die erste Spalte: **„Datum speichern“** speichert nur Datum und Uhrzeit `yyyy-mm-dd`, während **„Datum und Uhrzeit speichern“** das gewählte lokale Datum und die Uhrzeit in einen ISO-8601-UTC-Zeitstempel umwandelt. Beim Lesen und Exportieren wird dieser Zeitpunkt auf die lokale Uhr zurückprojiziert und dessen UTC-Offset angezeigt. Ein Datum bleibt somit auf jedem Computer derselbe Kalendertag, während eine genaue Uhrzeit eindeutig bleibt. OciDeck Eine durch Sommerzeit übersprungene Wanduhrzeit wird nicht angezeigt; bei einer Stundenwiederholung fragt das System nach der gewünschten Zeitverschiebung. Vorhandene freie Markierungen wie z. `13:41` B. `Phase 2` bleiben `unknown` unverändert. Eine leere Ereigniszeile ist gültig; füllen Sie sie anschließend wie eine normale Tabelle aus. Die Zeitleiste übernimmt die Akzent-, Schrift- und Dokumentfarben des ausgewählten Stils; Datum, Uhrzeit und UTC-Abweichung erhalten jeweils eine eigene Zeile, sodass breitere Schriftarten die Ziffern nicht trennen. **Einfügen → Tabelle** fügt ein leeres 2×2-Raster auf die gleiche Weise ein: kein Dialogfeld, und Rückgängig macht den Block rückgängig. Eine Tabelle mit zwei oder drei Spalten bietet auch die Option **"Als tijdlijn weergeven"**. Dies ist eine explizite Auswahl: Eine Tabelle wird niemals aufgrund ihrer Überschriften "Zeit" oder "Ereignis" als formatiert angezeigt. Vor dem Erstellen OciDeck Die erste Spalte wird als Markierung, die zweite als Ereigniskarte, die optionale dritte als neutrale Metadaten und die Anzahl der gefundenen Ereignisse angezeigt. Sind die Markierungswerte nicht aufsteigend sortiert, wählen Sie „ **Aufsteigende Sortierung beibehalten“** oder **„Sortieren und Zeitstempel erstellen“**. Die erste Option behält die ursprüngliche Reihenfolge bei; die zweite sortiert die Markierungsspalte, bevor die Tabelle markiert wird.

Alle Zeilen bleiben sichtbar, ohne Begrenzung der Anzahl von Elementen oder Statusfarben. Eine markierte, ungeeignete Tabelle (z. B. mit vier Spalten) bleibt visuell bearbeitbar und erläutert das Problem. Mit „ **Als tabel weergeven“** wird die Markierung entfernt, der Tabelleninhalt bleibt erhalten. In **Pagina** startet ein neues Blatt, das mit einem nachfolgenden Zeitleistenereignis beginnt, seine Schiene neu und markiert die Fortsetzung im oberen Rand mit **„Tijdlijn · vervolg“**, gefolgt von der Markierung der ersten Spalte dieses Ereignisses (z. B. „ Tijdlijn · vervolg“ `Tijd · 13:41` oder `Fase · Herstel` „Tijdlijn · vervolg“). Ist die Markierung leer, wird nur die übersetzte Fortsetzungsbezeichnung angezeigt. Eine Karte wird normalerweise vollständig auf das nächste Blatt verschoben. Nur Karten, die höher als der verfügbare Seitenbereich sind, werden über mehrere Blätter fortgesetzt; jedes dieser Blätter wiederholt dieselbe Markierung, sodass kein Inhalt ausgeblendet oder künstlich verkleinert wird.

Auf der Festplatte ist die Zeitleiste noch eine gewöhnliche GFM-Tabelle mit einem direkt darüber liegenden HTML-Kommentar. Entfernen Sie diesen Kommentar, und jede Markdown Der Leser sieht einfach die Tabelle erneut:

```markdown
<!-- timeline -->
| Tijd | Gebeurtenis | Status |
| --- | --- | --- |
| 13:41 | Herstelclaim weerlegd | Vastgesteld |
```

<a id="when-visual-falls-back-to-source-added-2026-08-20"></a>

#### Wenn Visual auf Source zurückgreift *(hinzugefügt am 20.08.2026)*

**Visueller** Schutz für Ihre Markdown Wenn ein Dokument etwas enthält, das die Rich-Text-Brücke nicht ohne Änderung des Textes zurückkonvertieren kann, OciDeck Stattdessen wird die Quelle angezeigt, mit einem entsprechenden Hinweis in einer Leiste. Zwei Dinge lösten dies früher fälschlicherweise aus, tun es aber nun nicht mehr.

Ein **Zeilenumbruch innerhalb einer Tabellenzelle** ( `Shift+Enter`) wird als `<br>`, und ein eingegebener Backslash als gespeichert `\\`. Dies sind die tabellenspezifischen Zeichen – eine Tabelle wird in Visual als ein unteilbarer Block verarbeitet – daher gelten sie nicht mehr als rohes HTML oder als Escape-Zeichen. Die Eingabe in einer Tabelle hält Sie in Visual.

Was weiterhin Probleme *bereitet,* sind **Zeilen, die mit einem senkrechten Strich beginnen und nicht Teil einer echten Tabelle sind**: beispielsweise eine Kopfzeile und eine gestrichelte Zeile unterschiedlicher Breite oder eine einzelne `| … |` Zeile. Eine solche Zeile wird nicht als Tabellenblock behandelt, und ihre Umwandlung würde unerwünschte Backslashes im Text hinterlassen. OciDeck Es zeigt Ihnen den Quellcode, anstatt die Zeile stillschweigend zu verändern. Geben Sie der Kopfzeile und der gestrichelten Zeile die gleiche Anzahl an Spalten, und Visual übernimmt es erneut.

<a id="images-in-a-document-added-2026-08-20-changed-2026-08-20"></a>

#### Bilder in einem Dokument *(hinzugefügt am 20.08.2026, geändert am 20.08.2026)*

Ein Bild wird auf gewöhnliche Weise geschrieben Markdown Art und Weise `![description](path)`. In **Visual**, in der **Quellcode** -Vorschau und auf **Seiten.** OciDeck Das Bild wird selbst gezeichnet – genau wie das, was auch die **HTML-** und **PDF-** Ausgabe erzeugt. Sie sehen das Ergebnis, inklusive der Seitennummerierung, die die Bildhöhe berücksichtigen muss. Ihr `![…](…)` Text, einschließlich der Beschreibung, bleibt exakt so erhalten, wie Sie ihn eingegeben haben.

Wenn der Pfad nicht aufgelöst werden kann – die Datei fehlt oder verweist auf einen Bereich außerhalb des Dokumentenordners – wird anstelle des Bildes eine Markierung mit der Beschreibung (oder dem Dateinamen) angezeigt. Eine fehlende Datei sollte sichtbar sein, nicht leer.

Web **-Build** OciDeck Es wird lediglich ein `mem:` Pfad (ein in dieser Sitzung eingefügtes und im Speicher gehaltenes Bild) und ein gebündelter `asset:` Pfad aufgelöst. Ein relativer Pfad zu einer Datei im selben Verzeichnis kann dort nicht gerendert werden, da der Browser kein Dateisystem besitzt. Die HTML-Ausgabe enthält das Bild dennoch, allerdings über einen anderen Pfad.

<a id="footnotes"></a>

### Fußnoten

*(Hinzugefügt am 18.08.2026.)*  **Invoegen → Voetnoot** setzt eine Markierung an der Cursorposition und eine leere Notizzeile am Ende des Dokuments, wobei sich der Cursor bereits darin befindet. Auf der Festplatte entspricht dies der einfachen Pandoc-Fußnotensyntax, die auch von GitHub und Obsidian gelesen wird.

```
A sentence with a note [^1] in it.

[^1]: The text of the note.
```

Was Sie sehen, ist eine kleine Sequenznummer im Text; was sich in der Datei befindet, ist die Bezeichnung. Beides muss nicht übereinstimmen: Schreiben Sie `[^source]` es selbst, bleibt es unverändert `[^source]`, während die Nummer einfach der Lesereihenfolge folgt. Fügen Sie eine solche Nummer zwischen zwei andere ein, und es ist keine Neunummerierung erforderlich. Eine Nummer `[^1]` ohne zugehörige `[^1]:` Zeile bleibt reiner Text – eine Zeichenklasse in einem technischen Dokument wird nicht stillschweigend zu einer Markierung.

**Die Position der Fußnoten kann dokumentspezifisch** über das Menü ⋮ („ *Fußnoten* am Ende des Dokuments“) eingestellt werden. Die Standardeinstellung „Aus“ bedeutet, dass die Fußnoten am Ende der Seite platziert werden, auf der sich die Referenz befindet. Es wird nichts in die Datei geschrieben, da dies ohnehin jeder Leser automatisch tut. Die Option „Ein“ fügt eine einzelne Zeile im Vorspann hinzu ( `reference-location: document`), eine wichtige Einstellung, die Pandoc und Quarto automatisch vornehmen. Die Datei enthält somit die gewählte Einstellung außerhalb des Dokuments. OciDeck Die

Was die einzelnen Oberflächen leisten können:

| Wo | Am Ende der Seite | Am Ende |
|---|---|---|
| **Seitenansicht**  | Ja, wirklich auf dem Blatt. | Ja, am Ende |
| **Visuell** und **Quelle** | kontinuierlich, also am Ende | Am Ende |
| **LaTeX** ( `.tex`) | Ja ( `\footnote`) | nummerierte Liste unter eigener Überschrift |
| **HTML** (und die daraus gedruckte PDF-Datei) | Am Ende, mit einem Link hin und zurück | Dasselbe |

Die letzte Zeile ist eine echte Einschränkung, kein Versehen: Eine HTML-Seite hat keine Seiten, und das entsprechende CSS wird von keinem Browser unterstützt. Wenn Sie in einem PDF wirklich Notizen am Ende des Blattes haben möchten, verwenden Sie die LaTeX-Ausgabe.

<a id="inserting-a-page-break"></a>

### Einfügen eines Seitenumbruchs

*(Hinzugefügt am 08.08.2026.)* Die Einfügepalette enthält einen **Seitenumbruch-** Eintrag, der einen `---` gewöhnlichen Seitenumbruch einfügt. Markdown Thematische Trennung – am Cursor. Es bleibt einfacher, portabler Text: Ein Dokument lässt sich weiterhin in jedem beliebigen Browser öffnen. Markdown Leser, wo `---` es als horizontale Linie dargestellt wird. OciDeck Im eigenen visuellen Editor wird dasselbe `---` als horizontale Linie dargestellt, sodass Sie beim Schreiben sehen können, wo der Zeilenumbruch sitzt.

Auf dem Bildschirm bleibt das Dokument **zusammenhängend** – ein Seitenumbruch teilt die Schreibfläche nicht in Seiten. Die Änderung wird erst beim **Exportieren und Drucken** wirksam.

- **HTML** (und die **PDF-Datei,** die Sie durch Drucken dieses HTML erstellen) wird im Browser fortlaufend gelesen, aber wenn Sie es tatsächlich drucken – oder die Option " *Als PDF speichern"* wählen – `---` wird der nachfolgende Inhalt jeweils auf ein **neues Blatt** geschrieben.
- **LaTeX ( `.tex`)** wandelt jeden thematischen Bruch in ein um `\newpage`, sodass die kompilierte PDF-Datei dort eine neue Seite beginnt, anstatt eine Linie zu zeichnen.

Jede thematische Trennung von der Markdown Der Leser erkennt ( `---`, `- - -`, `***`) als Seitenumbruch beim Export; die Palette fügt das einfache ein `---`.

Wenn Sie die Umbrüche **nicht** manuell einfügen möchten, können Sie einstellen, dass jedes **neue Kapitel (jede `H1` Überschrift) automatisch auf einer neuen Seite beginnt**. *(Hinzugefügt am 08.08.2026.)* Aktivieren Sie **„Neues Kapitel auf neuer Seite“** ( *Nieuw hoofdstuk op een nieuwe pagina* ) unter *Einstellungen → Allgemein → Dokumentstil*. Diese Option ist standardmäßig deaktiviert und `---` ändert – wie der Umbruch – nur die exportierte oder gedruckte Version. Das Dokument wird weiterhin fortlaufend auf dem Bildschirm angezeigt, und die Einstellung schreibt nichts in die Datei. Ist die Option aktiviert, beginnt jede Kapitelüberschrift beim Drucken der HTML-Datei oder beim *Speichern als PDF* auf einem neuen Blatt, und auch der LaTeX-Export beginnt dort eine neue Seite. Das erste Kapitel bleibt an seiner Position, sodass der Export nicht mit einer leeren Seite geöffnet wird. Die beiden Funktionen arbeiten zusammen: Die Einstellung fügt vor jedem Kapitel einen Umbruch ein, und jeder von `---` Ihnen eingefügte Umbruch wird an der gewünschten Stelle platziert.

**Diese Kapitelumbrüche werden in das Dokument eingefügt.**  *(Hinzugefügt am 17.08.2026.)* Die obige Einstellung befindet sich in Ihrer Anwendung, nicht in Ihrer Datei: Wenn `.md` Sie die Datei an jemand anderen senden, werden dessen Kapitel fortlaufend gesetzt. Wenn die Umbrüche mit dem Dokument übertragen werden sollen, wählen Sie „Kapitel **auf** neuer Seite“ aus der Palette „ **Einfügen** “. Dies ist eine einmalige Bearbeitung Ihres Textes, keine Einstellung: Es wird `---` vor jede Kapitelüberschrift außer der ersten ein einfacher Zeilenumbruch eingefügt, genau an der Stelle, an der Sie ihn selbst gesetzt hätten. Da es sich um einen normalen Umbruch handelt, wird er von allen Lesern beachtet. OciDeck, Pandoc, GitHub und der Drucker desjenigen, an den Sie die Datei gesendet haben.

**Die Änderung ist in der Quelltextansicht** sichtbar , und **die Funktion „Rückgängig“** macht sie sofort rückgängig. Ein zweiter Aufruf ändert nichts: Ein Kapitel, das bereits einen Zeilenumbruch enthält, bleibt unverändert, sodass keine doppelten Einträge entstehen `---` (und dies wird auch in der Meldung angezeigt). Ein \<span\> `---`- oder \<h1\> `#`-Element innerhalb eines Codeblocks ist Code, kein Zeilenumbruch oder eine Überschrift, und bleibt daher unverändert – ebenso wie das Vorspann.

<a id="distributing-a-read-only-document"></a>

### Verteilen eines schreibgeschützten Dokuments

*(Hinzugefügt am 16.11.2026.)* Wie eine Präsentation, die nur abgespielt werden kann, kann ein Dokument **auch schreibgeschützt (nur lesbar** ) ausgegeben werden. Aktivieren Sie dazu im Menü ⋮ des Dokuments die Option „Nur lesen **(vergrendeld)** `ocideck_read_only: true` “ oder tragen Sie Ihre Daten handschriftlich in das Vorspann ein. Wenn ein solches Dokument geöffnet wird, OciDeck zeigt den Text im Dokumentstil mit einem Schlossbanner an, jedoch **ohne Editor, Symbolleiste, Suchleiste oder Bearbeitungs-Shortcuts**.

Das Schloss ist Teil der Datei und wird daher beim Teilen des Dokuments mitgesendet – auch innerhalb eines `.ocideck` Pakets, das sich nun als Dokument öffnet, obwohl die zugehörige Markdown-Datei ein Dokument ist. **Durch Schließen des Tabs wird die normale Funktion der App wiederhergestellt.** Um das Dokument *zu entsperren* `ocideck_read_only`, entfernen Sie den Schlüssel aus der Markdown-Datei.

<a id="inserting-extra-space"></a>

### Zusätzlichen Platz einfügen

*(Hinzugefügt am 19.10.2026.)* Manchmal ist eine Lücke zwischen zwei Absätzen beabsichtigt – ein Atemzug vor der Signatur, Platz über einem Tisch. Eine Leerzeile kann diese Bedeutung nicht vermitteln: jede Markdown Das Werkzeug behandelt Leerzeilen als Trennzeichen und entfernt überflüssige Zeilen automatisch. Die Einfügepalette enthält daher den Eintrag „ **Zusätzlicher Raum** “ („Zusätzlicher Abstand“), der an der Cursorposition eine Zeile einfügt:

```markdown
<!-- spacer -->
```

Der Marker ist ein HTML-Kommentar, daher jeder andere Markdown Der Leser überspringt es einfach – die Datei bleibt portabel und der Speicherplatz verschwindet einfach stillschweigend außerhalb des Speichers. OciDeck. Innen OciDeck Es handelt sich um einen sichtbaren Block, etwa eine Textzeile hoch; zwei Markierungen nebeneinander ergeben zwei Zeilen, sodass die Anzahl in Ihrer Datei tatsächlich zählbar ist. Im visuellen Editor ist der Abstandshalter ein einzelner Block, den Sie anklicken, mit der Rücktaste/Entf löschen und mit Rückgängig wiederherstellen können; im Reader und bei jedem Export (PDF, HTML, Word, …) LibreOffice, LaTeX, EPUB) wird es zum gleichen zusätzlichen Speicherplatz.

<a id="inserting-a-markdown-file"></a>

### Einfügen eines Markdown Datei

*(Hinzugefügt am 15.11.2026.)* Wenn sich der benötigte Text bereits in einer anderen `.md` Datei befindet – Notizen, ein vorheriger Abschnitt, ein Export aus einem anderen Tool –**Markdown-bestand…** (" Markdown Wenn Sie in der **Einfügen- Palette auf „Datei…“ klicken, wird der Inhalt der Datei direkt an der Cursorposition eingefügt, anstatt dass Sie sie manuell öffnen und kopieren müssen. Die Datei wird als eigener Block eingefügt, als einzelne Änderung, die Sie mit** **der Funktion „Rückgängig“** sowohl in **der Visualisierung** als auch **im Quelltext** rückgängig machen können – genau wie eine Tabelle oder ein Diagramm.

Der Text wird unverändert eingefügt: Nichts wird umgeschrieben, zusammengeführt oder „verbessert“. Der Inhalt der Datei entspricht dem Inhalt des Dokuments. Zwei Sicherheitsvorkehrungen werden getroffen, bevor etwas eingefügt wird. Eine Datei, die sich als nicht lesbarer Text erweist (z. B. eine umbenannte Binärdatei `.md`), wird mit einer entsprechenden Meldung abgelehnt. Derselbe Sicherheitsscan, der auch das Öffnen einer Präsentation überwacht, wird auf den Inhalt angewendet: Text, der Code ausführen kann – ein Skript, ein eingebetteter Frame, ein `javascript:` Link – wird gar nicht erst eingefügt, da ein Dokument Daten und keine Anweisungen enthalten soll. Die Fehlermeldung listet anschließend den gefundenen Inhalt wortgetreu auf.

<a id="giving-a-document-a-style"></a>

### Einem Dokument einen Stil verleihen

Über die Schaltfläche **„Stil“** in der Symbolleiste wird ein dokumentweiter Stil ausgewählt – ein Schrift- und Formatierungsprofil, das auch für die Folien verwendet wird ( *LibreKAT*, *Standard*, *Security*, *Vigilis* oder ein selbst erstelltes Profil). Der gewählte Stil passt die visuelle Schreiboberfläche und die Live-Dokumentvorschau während der Eingabe an, sodass ein Memo Ihrem Corporate Design entspricht und nicht dem Standardformat. Der **Quelltexteditor** bleibt bewusst neutral und verwendet eine nichtproportionale Zeichenbreite. Markdown Der Quelltext bleibt lesbar und wird nicht als fertiges Dokument ausgegeben. Die Auswahl eines Formats fügt eine kurze `theme:` Zeile in den Frontmatter der Datei ein; **„Geen (platte tekst)** ("Keine")“ entfernt diese Zeile wieder. Ein Dokument, das Sie nie formatieren und dem Sie keine [Seitenlayouts](#letting-the-page-setup-travel-with-the-document) zuweisen, bleibt unverändert `.md` und enthält keinen Frontmatter. Beim erneuten Öffnen und Speichern erhalten Sie Byte für Byte dieselbe Datei. Die Auswahl eines Formats und anschließende Auswahl von *„Geen“* stellt die ursprünglichen Bytes wieder her. Ein Format dient lediglich der Formatierung: Es wandelt ein Dokument niemals in eine Präsentation um. Falls ein nicht mehr existierendes Profil angegeben wird, greift das Dokument auf die Standardeinstellung zurück, anstatt einen Fehler auszulösen. *(Hinzugefügt am 08.08.2026.)*

<a id="building-a-document-style"></a>

### Erstellen eines Dokumentstils

Unter *Einstellungen → Präsentation* verwalten Sie die Profile für Dokumente und Präsentationen. Das integrierte **Vigilis** - Profil ist dort neben den anderen integrierten Profilen verfügbar. Profilkarten zeigen, sofern verfügbar, das Profillogo an und ermöglichen die Auswahl eines Profils oder das Erstellen eines neuen. Die Option **„Dokument** oder **Präsentation** auswählen “ befindet sich oberhalb des Editors. Im Dokumentmodus werden die kompakten Steuerelemente für Oberflächenfarbe, Textfarbe, Akzente und Schriftart neben einer Live-Vorschau von Titel und Inhalt im A4-Format angezeigt. Im Präsentationsmodus stehen Ihnen alle Steuerelemente für Schriftart, Farbe, Animation, Logo, Fußzeile und Schlussfolie sowie eine echte 16:9-Folienvorschau zur Verfügung. Das ausgewählte Logo wird neben der Dateiauswahl angezeigt und standardmäßig für Präsentationen und Dokumente verwendet. In den Dokumenteinstellungen können Sie die Verknüpfung aufheben und ein anderes Dokumentlogo auswählen oder bewusst auf ein Dokumentlogo verzichten. In der Webversion können Sie außerdem das Präsentationslogo, das dunkle Logo und das Dokumentlogo auswählen. Die Daten bleiben in dieser Browsersitzung: Sie werden in der Vorschau angezeigt und in einem `.ocideck` Paket oder einer `.ocideckstyle` Datei übertragen. Markdown Beim Herunterladen werden die Dateien nicht gespeichert; OciDeck warnt und bietet das Paket an. Durch das Neuladen der Seite werden diese Sitzungsbytes gelöscht. Die Breite des Dokumentlogos kann von 32 bis 480 Pixel eingestellt werden und entspricht der Größe des Präsentationslogos, bis sie geändert wird. Die **Schriftgröße** beträgt 9 bis 28 Punkt (standardmäßig 11 Punkt): die Punktgröße des Fließtextes, dieselbe Einheit wie bei PDF, Word (DOCX) und … LibreOffice (ODT). Der Bildschirm wandelt diese Punkte in CSS-Pixel um, sodass 11 pt auf dem Bildschirm der gleichen physischen Größe wie 11 pt im PDF entsprechen. Wortüberschriften behalten ihre eigene Größe; LibreOffice Überschriften behalten ihren prozentualen Anteil am Fließtext. Über dieselben Steuerelemente lassen sich auch die Position des Dokumentlogos, der **Kopf-** und **Fußzeilentext** sowie **die Seitenzahlen** festlegen. Kopf- und Fußzeilen können mehrzeilig und inline formatiert sein. Markdown ( `**bold**`, `*italic*`, `` `code` ``, `~~strike~~` und Links). Ihre gemeinsamen Text- und Hintergrundfarben können unabhängig voneinander festgelegt werden; bis zur Änderung passen sie sich den Dokumenttext- und Papierfarben an. Die A4-Vorschau wird sofort aktualisiert; der visuelle Editor und die Live-Vorschau zeigen die gleiche Seitenstruktur. HTML platziert diese um das Dokument herum und wiederholt sie beim Drucken oder Speichern als PDF am oberen und unteren Rand jeder Seite, wobei der Text darunter angezeigt wird, anstatt darunter verborgen zu sein. Die Seitenzahl ist der einzige Teil, der beim Drucken von HTML fehlt: Ein Browser teilt dem Inhalt nicht mit, welche Seite gedruckt wird (siehe BEKANNTE [EINSCHRÄNKUNGEN](KNOWN_LIMITATIONS.md) ). Markdown Der Inhalt bleibt unverändert: Diese Werte werden im Stilprofil, nicht im Dokumentkörper, gespeichert. Der Präsentationseditor selbst bleibt bewusst sachlich und auf Präsentationen ausgerichtet.

**Schriftarten: Was Sie sehen und was Sie exportieren.** Die Schriftartenliste wählt die Schriftart aus. OciDeck Verwendet diese Schriftart für Dokumente und Präsentationen. Darunter verwendet **Gewenst Lettertype (Export)** den Namen, den die Hausvorlage *vorgibt*, wenn dieser nicht der gewünschte ist. OciDeck kann `Aptos` beispielsweise anzeigen. Der Bildschirm behält das Gesicht aus der Liste als Platzhalter bei; ein Export benennt das angeforderte Gesicht zuerst, also Word, LibreOffice oder ein Browser, der die Schriftart unterstützt, zeigt das tatsächliche Schriftbild an (beim HTML-Export wird sie an den Anfang des Schriftartenstapels geschrieben, Word und LibreOffice Wenn Sie die Schriftart in den jeweiligen Stilen verwenden, übernimmt das PDF nur die Schriftartklasse (Serif oder Sans). Wenn Sie das Feld leer lassen, verwenden Bildschirmdarstellung und Export dieselbe Schriftart. Der Name wird während der Eingabe auf Buchstaben, Ziffern, Leerzeichen, Punkte und Bindestriche geprüft, da er in einem Stylesheet gespeichert wird. Die Dokumentoberfläche fügt eine **Schriftart** hinzu: die Schriftart der Dokumentüberschriften, mit *„Zelfde als de tekst“* davor und der eigenen **Schriftart „Gewenste kopletter“ (Export)**. Folien lesen niemals die Überschriftenschriftart; eine separate Überschriftenschriftart ist eine Dokumenteinstellung. Ein importiertes Word-Dokument oder LibreOffice Das Dokument füllt diese Felder automatisch aus; siehe [Importieren eines Word-Dokuments oder LibreOffice Dokument](#importing-a-word-or-libreoffice-document). *(Hinzugefügt am 19.09.2026, Nr. 2119.)*

Die Farben des Profils enthalten auch den **Tabellenstil**: den Rahmenstil ( *Lijnen (horizontal)*, dünne horizontale Linien wie in einem gesetzten Buch, *Omrand (volledig),* vollständig umrandet, oder *Geen randen,* gar keine Rahmen), die Rahmenfarbe, **Zebrastreifen** in einer eigenen Farbe, den **Zellenabstand** in Pixeln und eine **Akzentlinie unter der Kopfzeile**. Es handelt sich um einen Hausstil, nicht um eine tabellenspezifische Formatierung: Jede Tabelle in einem Dokument oder einer Präsentation folgt dem Stilprofil, das zu diesem Zeitpunkt angewendet wird. Eine einfache Datei `.md` enthält diesen Tabellenstil nicht. Wenn jemand sie öffnet, während ein anderes Profil aktiv ist, werden die Tabellen in diesem lokalen Profil angezeigt, nicht im Stil des Absenders. Eine `.ocideckstyle` Datei enthält das gesamte Profil, einschließlich des Tabellenstils. Ein `.ocideck` Paket fügt den Stil neben das Markdown ein `ocideck-style.json`. OciDeck Diese Präsentation verwendet das CSS, das globale Profil des Empfängers bleibt unverändert. Das CSS im Paket ist für Marp vorgesehen. Ein älteres Paket ohne diese Datei verwendet das lokale Profil. Siehe [DATEIFORMAT](FILE_FORMAT.md). Die Schreiboberfläche, die Vorschau, der HTML-Export und der LaTeX-Export verwenden jeweils den passenden Stil.

Für einen Signaturblock oder eine andere Tabelle, die wie normaler Text gelesen werden soll, wählen Sie im visuellen Editor oberhalb dieser Tabelle die **Option „Blanco-Tabelle“.** OciDeck Die Tabellenausrichtung bleibt erhalten und der Fließtext des Dokuments wird ohne Rahmen, Kopfzeilenfüllung oder Zebrastreifen verwendet. **Die Option „Tabelle im Huisstijl-** Stil“ stellt den Dokumentstil für diese Tabelle wieder her. Die Auswahl wird mit dem Dokument gespeichert. Markdown und gilt für die Dokumentenvorschau und den Export.

Eine Tabelle, die breiter ist als der ihr zugewiesene Platz, wird weder abgeschnitten noch darf sie über den Seitenrand hinausragen: Die Spalten behalten ihre natürliche Breite, solange sie hineinpassen, und werden ansonsten proportional verkleinert, bis die Tabelle innerhalb des vorgegebenen Bereichs liegt.

Unter *Einstellungen → Allgemein → Dokumentstil* können Sie einen **Standarddokumentstil** für Dokumente festlegen, die keinen eigenen Stil wählen. Aktivieren Sie anschließend die **Option** „Diesen Stil erzwingen“, um diesen Stil dokumentübergreifend als Hausstil zu verwenden und die individuellen Stile der einzelnen Dokumente zu ignorieren `theme:`. Beide Optionen wirken sich ausschließlich auf die Anzeige und den Export aus – sie schreiben keine Änderungen in die Dateien. Dies ist nur über die Schaltfläche „Stil“ im Editor pro Dokument möglich. Die Erzwingung des Stils ist verfügbar, sobald ein Standardstil festgelegt wurde.

Für einen HTML-Export OciDeck Übergibt den aufgelösten effektiven Stil (erzwungener Stil, Dokumentauswahl, dann Standardstil) an den Renderer. Markdown Export bleibt Markdown Inhalt und nicht Stilträger.

<a id="exporting-a-document"></a>

### Exportieren eines Dokuments

**Exportieren ist nicht Speichern.** Speichern speichert Ihr bytegenaues Original; **Exportieren** erstellt eine *abgeleitete, redigierte Kopie für einen Empfänger* in einer **neuen** Datei und verändert niemals Ihr Quellmaterial. Der Exportdialog fragt nach zwei Dingen:

Bevor Sie ein Ziel auswählen oder einen Download starten, OciDeck Prüft die konfigurierte Datenschutzexportregel anhand bestimmter Ergebnisse im Quelldokument. Die Standardregel „ **Vor dem Export warnen“** fordert Sie auf, einen Export mit Ergebnissen zu bestätigen, die Sie noch nicht geprüft haben. Die **Option „Export blockieren“** verweigert den Export, selbst wenn **„Schwärzen“** ausgewählt ist: Entfernen Sie die gefundenen Daten aus dem Dokument oder ändern Sie die Regel unter *„Sicherheit“* manuell. Diese Exportprüfung wird auch ausgeführt, wenn Datenschutzprüfungen während der Bearbeitung deaktiviert sind. Das Speichern des Originals ist weiterhin möglich.

- **Für wen** – das Profil. **„Volledig** “ lässt alles lesbar, außer den von Ihnen selbst markierten Einträgen; „ **Geredigeerd** “ entfernt alle vom Datenschutzcheck gefundenen Daten. Das gewählte Profil wird in den Dateinamen des Exports geschrieben, sodass eine Verwechslung der beiden Profile sichtbar ist. Wenn der Datenschutzcheck deaktiviert ist (unter „Sicherheit“), wird dies im Dialogfeld deutlich angezeigt: Eine geschwärzte Kopie wurde dann nicht auf personenbezogene Daten geprüft.
- **Welches Format** —**Markdown ( `.md`)** ist eine redigierte Kopie des Klartextes, die sich in jedem beliebigen Browser öffnen lässt. Markdown Leser; **HTML** ist eine in sich geschlossene HTML-Datei mit echtem Text, Überschriften und Alternativtexten, die sich in jedem Browser ohne Internetverbindung öffnen lässt, mit ihren Tabellen, mathematischen Formeln, Mermaid Diagramme und Grafiken werden direkt im Dokument gerendert – die Datei wurde nicht auf Barrierefreiheit geprüft, daher gilt die Garantie nur für den aktuellen Zustand, nicht für die Einhaltung der Standards *(korrigiert am 03.11.2026)*. **PDF** ist ein fertiges Dokument mit einer echten Textebene (siehe unten). **LaTeX ( `.tex`)** ist ein LaTeX- `article` Dokument – mathematische Ausdrücke ( `$...$`/ `$$...$$`) werden nativ verarbeitet, und Bilder werden über relative Pfade referenziert (direkt neben dem \<body\>-Tag platziert `.tex`). Aufgabenlisten unterscheiden zwischen aktivierten und deaktivierten Kontrollkästchen, und nummerierte Listen behalten ihre gewählte Startnummer, auch in verschachtelten Listen. Die GFM-Spaltenausrichtung sowie die Tabellenfarben, Rahmen, Zebrastreifen, Zellabstände und die Akzentregel für Kopfzeilen des Dokumentstils sind ebenfalls im LaTeX-Quelltext enthalten. Kopf- und Fußzeilentext wird unterstützt und inline angezeigt. Markdown (fett, kursiv, Code, Durchstreichung und sichere Links) und verwendet die Text- und Hintergrundfarben der jeweiligen Textkategorie; eingefügte Dokumentfeldwerte bleiben unveränderter Text. Kompilieren Sie mit `pdflatex` oder `xelatex` unter Verwendung einer Standard-TeX-Live-Installation. *(Hinzugefügt am 07.08.2026; Parität von Listen, Tabellen und Dokumentkategorien korrigiert am 22.08.2026.)*  **ePub ( `.epub`)** ist ein EPUB-3-Dokument mit dynamischem Textfluss für E-Reader, Tablets und Smartphones – die Überschriften bilden die Navigationsstruktur, die Notizen befinden sich am Ende als nummerierte Liste, und Bilder werden als separate Dateien innerhalb des ePub-Dokuments übertragen. Der Text ist in einem ZIP-Archiv als XHTML lesbar, sodass ein versehentlich eingefügter, geschwärzter Wert dort genauso lesbar ist wie im Original `.md`. *(Hinzugefügt am 24.08.2026, #1761.)*  **ODT ( `.odt`)** ist eine OpenDocument-Textdatei, die sich in LibreOffice oder Word – bearbeitbar, mit nativen Fußnoten und Überschriften mit Gliederungsebenen. Es ist das geöffnete Gegenstück einer Word-Datei. *(Hinzugefügt am 24.08.2026, #1768.)*  **Word ( `.docx`)** ist ein WordprocessingML-Dokument, das in Word, Pages und anderen Programmen geöffnet werden kann. LibreOffice— editierbar, mit nativen Fußnoten und Überschriften, die Gliederungsebenen enthalten, wie das daneben stehende ODT. Was sich unterscheidet, ist das Schicksal eines Mermaid Diagramme oder Formeln: Word kann den Quelltext nicht einfügen, daher werden sie als Bilder mit 300 dpi in Spaltenbreite in die Datei gerastert. Wenn ein Diagramm oder eine Formel nicht gerendert werden kann, wird der zugehörige Quelltext in einen Codeblock eingefügt, anstatt eine Lücke zu hinterlassen – genau wie beim PDF-Export. *(Hinzugefügt am 10.09.2026, #1918.)*

  *(Korrigiert am 30.08.2026: In dieser Liste wurden vier Formate genannt, während der Exportdialog seit dem 24.08.2026 sechs Formate anbietet. ePub war nur in der niederländischen Variante vorhanden, wo `make translate-docs` es beim nächsten Durchlauf überschrieben worden wäre – ein neues Format gehört zuerst in diese englische Quelle. Erneut korrigiert am 10.09.2026: In der Liste wurden dann sechs Formate angegeben, während der Dialog seit #1918 sieben Formate anbot – Word hatte keine der beiden Varianten erreicht, und nur das Änderungsprotokoll enthielt diese Information.)*

<a id="the-pdf"></a>

#### Das PDF

**Der Text bleibt Text.** Dies ist nicht dasselbe PDF, das eine *Präsentation* exportiert. Das PDF einer Präsentation besteht aus einer Bitmap pro Folie: nichts zum Auswählen, nichts zum Durchsuchen, nichts, was ein Screenreader vorlesen kann. Das PDF eines Dokuments ist **gesetzt** – der Text ist echter Text, sodass Sie ihn auswählen und kopieren, durchsuchen und vorlesen lassen können. Die Überschriften werden zur Lesezeichenstruktur, die die meisten Reader in einem Seitenbereich anzeigen. *(Hinzugefügt am 20.08.2026.)*

**Was die Datei enthält:** Seitengröße, Ränder und Anschnitt (festgelegt unter *Einstellungen → Allgemein → Exportseiteneinstellungen)*; Kopf- und Fußzeile aus dem Formatprofil (inkl. Seitenzahl und Klassifizierungskennzeichnung); `---` [Seitenumbrüche](#inserting-a-page-break) als neue Blätter und ein neues Blatt pro Kapitel (sofern „ *Neues Kapitel auf neuer Seite“* aktiviert ist); Inhaltsverzeichnis mit Seitenzahlen und anklickbaren Einträgen; anklickbare Links; eingebettete Bilder. Eine markierte Dokumentzeitleiste behält ihre Zeitleiste, Spaltenüberschriften, Ereigniskarten und Metadaten in PDF und fließendem HTML bei; sie wird nicht in eine nummerierte Liste oder eine einfache Tabelle umgewandelt. *(Aktualisiert: 22.08.2026)*

**Der Kopf- und Fußbereich trägt seine Markdown** Wie auf dem Bildschirm und im HTML-Export wird auch `**VERTROUWELIJK**` hier Text fett gedruckt, jedoch nicht mit Sternchen. Überschriften werden fett gedruckt, und Blockzitate erhalten denselben farbigen Rahmen mit Akzentlinie wie in der Bildschirmansicht. Ist die Logodatei zu klein für die gewählte Größe, wird dies nach dem Exportvorgang mit Angabe der Pixelgröße und der Breite für einen sauberen Druck vermerkt; es können keine Details hinzugefügt werden, die nicht in der Datei enthalten sind. *(Hinzugefügt am 21.08.2026.)*

**Formeln, Diagramme und Grafiken werden** als Vektorgrafiken und nicht als Bilder erstellt, sodass sie bei jeder Vergrößerung scharf bleiben und der darin enthaltene Text (Diagrammtitel, Achsenbeschriftungen, Legende) als echter Text dargestellt wird. Die Diagramme werden mit demselben Generator erstellt, der auch für den HTML-Export und die Bildschirmansicht verwendet wird, sodass alle drei Darstellungsformen übereinstimmen. Mermaid Diagramme und Formeln werden während des Exportvorgangs jeweils einmal gerendert. *(Hinzugefügt am 20.08.2026.)*

Kann eine der Formeln nicht dargestellt werden, druckt die PDF-Datei deren **Quelltext** als Block in nichtproportionaler Schrift mit einer darüberliegenden Beschreibung, anstatt eine leere Stelle zu hinterlassen – so sieht jeder, der das Diagramm benötigt, zumindest, was dort stehen sollte. Dies geschieht, wenn die Zahlen eines Diagramms in einer externen Datei gespeichert sind, `data/*.json` die nicht übertragen wurde, wenn ein Diagramm oder eine Formel nicht gerendert werden kann, und immer bei der **Webversion**, da diese keinen versteckten Renderer dafür besitzt. Eine Formel in einer eigenen Zeile ( `$$…$$`) wird als Block dargestellt; eine Formel innerhalb eines Satzes ( `$…$`) wird als Vektorgrafik im Text eingebettet und fügt sich in den umgebenden Text ein. Schlägt diese Darstellung im Text fehl, `$…$` bleibt der Quelltext im Satz lesbar, anstatt eine leere Stelle zu erzeugen. *(Aktualisiert am 22.08.2026.)*

**Was es nicht beinhaltet:**  **Fußnoten gehören ans Ende** des Blattes, nicht ans Fußende. Welche Fußnote auf welcher Seite landet, wird erst nach dem Layout deutlich, und dann ist das Blatt bereits gesetzt. Der LaTeX-Export platziert sie jedoch am Fußende.

**Die Schriftart ist nicht die Ihres Dokuments.** Das PDF wird je nach verwendetem Stilprofil in einer Serifenschrift oder einer serifenlosen Schrift formatiert, jedoch nicht in der exakt gleichen Schriftart – es wird dieselbe Zeile verwendet, die der LaTeX-Export zeichnet, wodurch die Schriftart ebenfalls vom Compiler bestimmt wird. Übertragen werden die Struktur und das Seitenlayout, nicht die Typografie dieses Bildschirms.

**Zeichen außerhalb des lateinischen Alphabets (Latin-1),** Polnisch, Griechisch und Kyrillisch werden durch eine mitgelieferte Schriftart abgedeckt. Für alle darüber hinausgehenden Zeichen – Chinesisch, Japanisch, Koreanisch, Arabisch, Hebräisch – stehen keine Formate zur Verfügung, und sie würden ohne Fehlermeldung aus der Textebene verschwinden. Sie verschwinden jedoch nicht einfach: Der Export gibt an, welche Zeichen nicht gesetzt werden konnten, und schlägt HTML oder LaTeX vor, da beide diese Zeichen verarbeiten können.

Der Weg über HTML zu einem PDF funktioniert weiterhin: Öffnen Sie das exportierte HTML und drucken Sie es über Ihren Browser ( *Speichern als PDF* ). OciDeck gibt keine Garantie für die Zugänglichkeit eines so erstellten PDFs – das ist Sache des Browsers.

Jeder Export durchläuft die gleiche Datenschutzprojektion (OciWacht) wie ein Präsentationsexport, sodass am Ende nur der redigierte Inhalt übrig bleibt, niemals die Rohdaten.

<a id="page-size-margins-bleed-and-writing-width"></a>

### Seitengröße, Ränder, Anschnitt und Schreibbreite

Unter *Einstellungen → Allgemein → Seiteneinstellungen exportieren* („Export Page Setup“) wählen Sie das **Seitenformat** und die vier **Ränder** in Millimetern. Das Format wird dreiteilig ausgewählt: der **Serie** (A für Dokumente, B für Poster und Bücher, C für Umschläge), der **Nummer** (0 bis 10, mit Angabe der Abmessungen, also `B7 — 88 × 125 mm` nicht nur ein Leerzeichen `B7`) und der **Ausrichtung** (Hoch- oder Querformat). Damit sind alle 66 ISO-216-Formate abgedeckt. Bis zum 16.08.2026 gab es eine einzelne Dropdown-Liste mit zehn gängigen Formaten, sodass Benutzer, die auf B1 oder C6 drucken wollten, diese Option nicht nutzen konnten. *(Geändert am 16.08.2026.)*

Größe und Ränder bestimmen das Format des exportierten Dokuments: Der HTML-Code erhält eine `@page` Regel, sodass das Dokument beim Drucken oder *Speichern als PDF* im Browser im gewählten Format ausgegeben wird. Der LaTeX-Export verwendet dieselbe Größe für die Seitenränder `\documentclass`. `geometry` Standardmäßig ist das Format A4 mit 25 mm Rand oben und unten sowie 20 mm Rand links und rechts. Seit dem 16.08.2026 gelten diese 20 mm auch für den LaTeX-Export, der bis dahin standardmäßig 25 mm Rand rundum beibehielt und daher ein anderes Format als der HTML-Code desselben Dokuments erzeugte. Im visuellen Modus wird die gewählte Größe in der unteren rechten Ecke angezeigt, sodass Sie beim Schreiben sehen, worauf Sie sich konzentrieren. Diese Ecke dient als Orientierungshilfe. In der [Seitenansicht](#the-editor-visual-source-and-pages) sehen Sie dann, wie das Dokument auf die einzelnen Seiten verteilt wird.

**Der Anschnitt (Afloop voor de drukker**, „Beschnittzugabe für den Drucker“) ist das Millimeterfeld unterhalb der Seitenränder und hat standardmäßig den Wert **0.** Mit Anschnitt wird die Seite an allen Seiten um den Millimeter größer als das gewählte Format, und der Textblock verschiebt sich, sodass er seine Position relativ zur Schnittlinie beibehält. Die Tinte, die bis zum Rand reicht, fließt dann durch die Schnittlinie *hindurch*, anstatt einen weißen Streifen zu hinterlassen, wenn der Schnitt minimal daneben liegt. Drucker benötigen üblicherweise drei Millimeter Anschnitt. Dieser wird in beiden Ausgabeformaten berücksichtigt: Der HTML-Export schreibt das vergrößerte Blatt in seine `@page` Regel (mit einer `bleed` entsprechenden Deklaration für Engines, die CSS Paged Media unterstützen), und der LaTeX-Export setzt den Anschnitt von `paperwidth`/ `paperheight` bis `geometry`. In der Seitenansicht wird der Anschnitt als Rand um das Blatt mit der markierten Schnittlinie dargestellt, sodass Sie sehen können, was abgeschnitten wird.

Zwei Dinge sind dazu zu wissen. **Es gibt keine Beschnittmarken** – kein Ausgabepfad erzeugt sie, also OciDeck Es gibt keine Option, die Druckergebnisse verspricht, die niemand liefert; geben Sie Ihrem Drucker das Endformat an. Der Anschnitt ist eine **anwendungsweite** Einstellung, sofern Sie ihn nicht im Dokument selbst festlegen (siehe unten): Einmal eingestellt, gilt er für jedes exportierte Dokument, bis Sie ihn wieder auf 0 setzen. Um dies zu verhindern, wird ein Anschnitt ungleich null neben der Seitengröße in der unteren rechten Ecke des visuellen Editors angezeigt. *(Hinzugefügt am 16.08.2026.)*

Die daneben angegebene **Schreibbreite (** *Schreibbreite-Editor*: schmal 860 px, Standard 1100 px, breit 1400 px) bezieht sich nicht auf den Export, sondern auf Ihre Bildschirmauflösung – genauer gesagt, auf die Breite der Lesespalte in Visual Studio. Schmal liest sich flüssiger, breit benötigt einen größeren Bildschirm. Diese Einstellung ist lediglich eine Anzeigeoption und wird nicht in Ihre Datei übernommen.

<a id="width-and-zoom-while-you-write-added-2026-08-18"></a>

#### Breitenanpassung und Zoomfunktion während des Schreibens *(hinzugefügt am 18.08.2026)*

*Die* Auswahl der Breite erfolgt über die Symbolleiste des Dokumenteditors und nicht über die Einstellungen – es handelt sich um eine Entscheidung, die Sie während der Arbeit treffen, nicht einmalig im Voraus:

- **Seitenbreite** – die Textbreite des Blattes. Nur hier haben die gestrichelten Seitenumbruchlinien eine Bedeutung, denn nur hier wird eine Zeile auf dem Bildschirm an der gleichen Stelle umgebrochen wie auf Papier.
- **Leeskolom** (Lesespalte) — die Breite aus der oben genannten Einstellung, zum Schreiben, ohne an das Blatt zu denken.
- **Volledige breedte** (full width) — the whole window, for a wide table or a second screen.

Außerhalb *von Paginabreedte* werden keine Seitenumbruchlinien gezeichnet: Sie würden auf etwas hinweisen, das nicht stattfindet. Der Button signalisiert dies, anstatt stumm zu bleiben.

Daneben befinden sich die **Zoom-Schaltflächen** (− / +, wobei die Prozentangabe selbst als Schaltfläche zum Zurücksetzen auf die Originalgröße dient) sowie die Tastenkombinationen **Cmd/Strg +**, **−** und **0.** In der visuellen Ansicht werden Text *und* Spalten skaliert, sodass der Zeilenumbruch – und damit jeder Seitenumbruch – exakt wie auf dem Papier erhalten bleibt. In der Seitenansicht wird das Tabellenblatt selbst skaliert; das Layout bleibt unverändert.

<a id="letting-the-page-setup-travel-with-the-document"></a>

#### Die Seiteneinrichtung wird mit dem Dokument übertragen.

Die oben genannten Einstellungen gelten für Dokumente, die keine abweichenden Vorgaben enthalten. Das ist für den täglichen Gebrauch ausreichend, wird aber problematisch, sobald ein Dokument für ein bestimmtes Seitenformat *bestimmt* `.md` ist: Gibt man es einem Kollegen, dessen Einstellungen A5 vorsehen, oder einem Drucker, wird es im jeweiligen Format anstatt im gewünschten gedruckt. Daher kann ein Dokument seine eigenen Seiteneinstellungen haben. *(Hinzugefügt am 17.08.2026; bis dahin war dies nicht in der Datei enthalten.)*

Die Steuerung erfolgt über die Größenanzeige unten rechts auf der Schreibfläche – diejenige, die beispielsweise `A4 · 25/25/20/20mm`. Sie ist jetzt anklickbar und zeigt außerdem an, **woher die aktuelle Einstellung stammt**: mit einer Stecknadel und einem farbigen Rahmen, wenn sie im Dokument selbst enthalten ist, und ohne Rahmen, wenn sie aus Ihren Einstellungen stammt. Klicken Sie darauf und OciDeck fragt einmalig in einem Dialog, bevor irgendetwas passiert: *In dit document vastleggen* ("In diesem Dokument aufzeichnen") schreibt die aktuelle Größe und die Ränder in die Datei, und *Uit het document halen* ("Aus dem Dokument entfernen") entfernt sie wieder, damit Ihre Einstellungen angewendet werden.

Was bei Ihnen landet, `.md` sind zwei Zeilen gewöhnlicher Vorspann:

```
---
papersize: a4
geometry: top=25mm,bottom=25mm,left=20mm,right=20mm
---
```

Das sind nicht OciDeck Pandocs eigene Erfindung – es handelt sich um die Schlüssel, **die Pandoc** liest, sodass jeder, der Ihr Dokument durch seine eigenen Tools laufen lässt, dieselbe Seite erhält, ohne OciDeck Ansonsten bleibt alles unverändert: Alle manuell hinzugefügten Vorspanntexte bleiben exakt erhalten, und durch das Entfernen der Einstellungen wird die Datei auf den ursprünglichen Zustand zurückgesetzt. Ein Dokument, das nie angeheftet wird, enthält keinerlei Vorspanntexte.

Bei Anschnitt oder auf einem Blatt im Querformat sehen die Linien anders aus – die Papierbezeichnung *entfällt* und die Blattgröße wird in Millimetern angegeben, da „A4“ für ein für den Drucker vergrößertes Blatt nicht zutreffen würde und `papersize:` keine Möglichkeit bietet, „Querformat“ anzugeben:

```
---
geometry: paperwidth=216mm,paperheight=303mm,top=28mm,bottom=28mm,left=23mm,right=23mm
---
```

Das entspricht A4 (210 × 297 mm) mit 3 mm Rand an jeder Seite. OciDeck Öffnet man eine solche Datei erneut, erkennt sie das vergrößerte Blatt und zeigt es als *A4 · +3mm* an.

**Beim Exportieren `.md` werden die Seiteneinstellungen immer mitexportiert.**  *(Hinzugefügt am 17.08.2026.)* Die exportierte Kopie – eine neue Datei, Ihr eigenes Dokument bleibt unverändert – öffnet sich mit denselben zwei Zeilen, ausgefüllt mit den aktuell gültigen Einstellungen. Sie müssen das Dokument nicht vorher fixieren: Wenn Größe und Ränder aus Ihren Einstellungen stammen, werden sie ohnehin in den Export übernommen, da der Empfänger Ihre Einstellungen nicht kennt. Was Sie gesehen haben, wird gedruckt. Die Formatvorlage **ist** das Einzige, was nicht exportiert wird – eine Formatvorlage ist ein Profil, das auf Ihrem Computer gespeichert ist. Daher wird nicht der Name der Formatvorlage mitgesendet. OciDeck Der Stil wird in den exportierten HTML-Code oder `.tex` in sich selbst eingebunden.

Zwei Einschränkungen sollten Sie kennen, bevor Sie sich darauf verlassen. **Nur der Inhalt der Datei wird übertragen** – das Fixieren eines Dokuments fixiert weder die Schreibbreite noch den Kapitelumbruch oder den Stil und ändert auch nichts an zuvor fixierten Dokumenten. **Ein fixiertes Dokument mit Anschnitt oder im Querformat behält derzeit seine Ränder und den Anschnitt, übernimmt aber das Format des öffnenden Geräts**: Ein A4-Dokument (3 mm), das in einem Gerät mit der Einstellung A5 geöffnet wird, wird als A5-Dokument (3 mm) angezeigt, und die Eckmarkierung zeigt die Fixierung für diese Dokumente nicht an. Pandoc liest die Datei korrekt; es ist OciDeck seine eigene Lesart, die hier unvollständig ist, wird als offener Punkt in [FILE_FORMAT.md](FILE_FORMAT.md) §14.8 vermerkt.

<a id="a-table-of-contents"></a>

### Inhaltsverzeichnis

Die Schaltfläche „ **Inhaltsverzeichnis** “ in der Einfügeleiste fügt an der Cursorposition eine Zeile in Ihr Dokument ein:

```markdown
<!-- toc -->
```

Das ist alles – die Liste selbst wird nicht gespeichert. Absichtlich: Eine im Inhaltsverzeichnis gespeicherte Liste wird veraltet, sobald man eine Überschrift umbenennt, und dann stimmt die Datei nicht mehr mit sich selbst überein. OciDeck Das System erkennt die Markierung und erstellt die Liste jedes Mal neu, ausgehend von den aktuell vorhandenen Überschriften (H1 bis H3). Im visuellen Modus und in der Vorschau wird dies sofort angezeigt; alle anderen Markdown Der Leser sieht einen HTML-Kommentar und ignoriert ihn.

Beim Export erhält jedes Format die dazugehörige Form. **HTML** behält die Markierung bei und rendert darunter eine anklickbare Liste. **Markdown** Der Export entfernt die Markierung und schreibt stattdessen die Liste, da ein Empfänger außerhalb des Exports liegt. OciDeck **LaTeX** benötigt keine Markierung. Es wandelt die Markierung in einen Platzhalter um `\tableofcontents` und lässt TeX den Inhalt inklusive Seitenzahlen selbst erstellen. Die Liste wird *nach* der Datenschutzprojektion generiert, sodass eine aus der redigierten Fassung entfernte Überschrift auch im Inhalt dieser Fassung fehlt.

<a id="filling-in-a-form"></a>

### Ausfüllen eines Formulars

Ein Dokument mit einem Formular (siehe DATEIFORMAT §14.14) öffnet sich im Reiter **„Ausfüllen“** anstatt im Editor. Die Seite zeigt den Titel, den Text des Autors über den Fragen, den Hinweis zu Ihren Angaben und anschließend jede Frage mit den jeweiligen Eingabefeldern: eine Zeile für eine Kurzantwort, ein größeres Feld für eine Geschichte, Optionsfelder für eine Auswahl, Kontrollkästchen für mehrere Auswahlen, eine Liste oder Tabelle zum Hinzufügen von Zeilen, ein Datum mit Kalender und ein Kästchen zum Ankreuzen zur Einwilligung. Es sind keine Markierungen sichtbar.

Unter jeder Frage wird Ihnen in einfachen Worten erklärt, was noch fehlt und wie Sie es beheben können – „Sie haben 90 Wörter geschrieben; mindestens 150 sind erforderlich“ – und Ihre Eingaben werden gezählt ( **Wörter: 90 (mindestens 150, höchstens 300)** ). Eine Pflichtfrage, die Sie noch nicht bearbeitet haben, wird nicht rot markiert; dies geschieht erst, wenn Sie die Frage bereits beantwortet oder direkt aufgerufen haben. Oben auf der Seite sehen Sie, wie viele Schritte noch ausstehen, bevor Sie Ihre Antwort absenden können. Für jeden Schritt gibt es einen Button, der Sie direkt zur jeweiligen Frage führt. Jede Abschnittsüberschrift zeigt an, ob der entsprechende Abschnitt bereits bearbeitet wurde.

Die Fotofrage enthält nach dem Speichern des Dokuments eine Schaltfläche **„Foto hinzufügen“**. Das Foto wird vor dem Einfügen in das Dokument bereinigt – Position, Zeit und Gerät werden entfernt, ohne das Bild neu zu kodieren. Die Seite zeigt an, wann die Standortdaten entfernt wurden. Das Foto wird auf Echtheit geprüft, sodass eine Datei, die nur vorgibt, ein Foto zu sein, abgelehnt wird. Es wird als \[Dateiname\] gespeichert `images/<question>-<number>`, niemals unter seinem ursprünglichen Dateinamen. Wenn im Formular danach gefragt wird, beschreiben Sie den Bildinhalt und geben den Urheber an. Ein HEIC-Foto kann hier nicht geprüft oder bereinigt werden und wird unverändert gesendet; dies wird auf der Seite angezeigt.

Alles, was Sie eingeben, wird direkt in das Dokument übernommen: Nur der Text zwischen den Antwortmarkierungen ändert sich, alles andere bleibt Byte für Byte unverändert. Die Funktion „ **Rückgängig** “ macht pro Frage jeweils ein ganzes Wort rückgängig, und sowohl **die visuelle** als auch **die Quelltextansicht** zeigen dasselbe Dokument an. Ein beschädigtes Formular – beispielsweise ein fehlendes Schlusszeichen – kann nicht ausgefüllt werden; die Seite erklärt den Grund und bietet an, zum Quelltext zu gelangen.

**Möchten Sie es ausprobieren?** Das Repository enthält ein Beispielformular in `examples/forms/` ( `recept.nl.md`, `recept.en.md`): eine Rezept-Einreichung mit allen möglichen Fragen, inklusive Fotos und einer Einwilligungserklärung. Kopieren Sie es, öffnen Sie die Kopie, und es öffnet sich unter „ **Ausfüllen“**. Öffnen Sie zuerst das leere Original (in derselben Sitzung), damit… OciDeck merkt sich das veröffentlichte Formular für den nächsten Schritt.

**Speichern Ihrer Einreichung. Klicken Sie** unten auf der Seite auf „ **Einreichung als ZIP speichern…“.** Dadurch wird eine ZIP-Datei mit Ihren Antworten und Fotos erstellt, die Sie per E-Mail an den Organisator senden. Die Schaltfläche ist immer sichtbar: Solange etwas geöffnet ist, zeigt sie den aktuellen Status an, anstatt die Datei zu speichern. Die ZIP-Datei enthält `submission.md` Ihr ausgefülltes Formular, die Fotos und eine kleine Datei `manifest.json`, die angibt, zu welchem Formular und welcher Version die Antworten gehören. Außerdem enthält sie eine Prüfsumme für jede Datei, damit der Organisator sie überprüfen kann `sha256sum`. Es werden keine Daten Ihres Geräts in die Datei aufgenommen. Die Fotos werden beim Exportieren nochmals gelöscht, auch wenn Sie `images` selbst eine Datei in den Ordner kopiert haben. Der Organisator benötigt das Formular genau so, wie es veröffentlicht wurde. OciDeck Das System merkt sich Ihre Eingaben ab dem Zeitpunkt, als Sie das leere Formular geöffnet haben. Wenn Sie ein halb ausgefülltes Dokument später erneut öffnen, werden Sie aufgefordert, die ursprünglich erhaltene Datei auszuwählen. Formulare, deren Text außerhalb der Antwortfelder verändert wurde, werden nicht akzeptiert.

**Speichern Sie die Datei.** Wenn Ihnen der Organisator eine **Bundle-Datei** ( `….bundle.json`, neben dem Formular) und einen **Fingerabdruck** (in der Einladung, nicht in der Bundle-Datei) gesendet hat, **erstellt „Speichern unter…“** eine *verschlüsselte* Datei, `….zip.age`, die nur der Organisator – und alle, die in der Bundle-Datei aufgeführt sind – öffnen können. OciDeck Es wird nach der Bundle-Datei und anschließend nach dem Fingerabdruck gefragt. Dabei wird geprüft, ob das Bundle tatsächlich von der in der Einladung angegebenen Person stammt, ob es sich um genau dieses Formular handelt, ob es nicht abgelaufen ist und ob es nicht älter ist als ein Bundle, das Sie bereits von diesem Veranstalter erhalten haben. Erst dann wird alles versiegelt, und die anschließende Nachricht gibt an, wer es öffnen darf. OciDeck Das System speichert das Datenpaket und den Fingerabdruck für dieses Formular, bis Sie es schließen. So wird bei einer erneuten Einreichung nicht erneut danach gefragt. Die *höchste bisher gespeicherte Sequenznummer* wird dauerhaft gespeichert, sodass Ihnen weder ein Organisator noch eine andere Person ein altes Datenpaket aushändigen kann, in dem noch eine Person aufgeführt ist, die das Formular bereits verlassen hat. Das System bricht ab und gibt den Grund dafür an, wenn: der Fingerabdruck ungültig ist oder nicht zum Datenpaket passt; das Datenpaket geändert wurde, zu einem anderen Formular oder Text gehört oder abgelaufen ist; das Formular geschlossen wurde (das Datenpaket gibt den letzten Tag an); oder die Einreichung größer ist als vom Organisator erlaubt. Die unverschlüsselte ZIP-Datei bleibt daneben verfügbar. **Dies gilt nicht für die Webversion:** Die Verschlüsselungsbibliothek ist dort noch nicht implementiert, daher wird die entsprechende Schaltfläche dort nicht angeboten.

**Einreichen über OciServe Wenn** Sie einen **Einladungslink** erhalten haben (beginnt `https://` beispielsweise mit `…/api/v1/intake/forms/…`), öffnen Sie ihn mit **„Uitnoding openen…“** auf dem Begrüßungsbildschirm – auch in der Webversion, wo das Formular als normales Dokument in einem Tab angezeigt wird. Auf einem herkömmlichen Computer speichern Sie das Formular als `.md` Datei; OciDeck `….md.intake.json` Es wird daneben eine kleine Datei abgelegt, die lediglich *Verweise* enthält (Server, Formular, Einreichung) – keine Codes, keine Schlüssel. Füllen Sie das Formular wie gewohnt aus und wählen Sie **Insturen über OciServe …** auf der Registerkarte „Ausfüllen“. Diese Schaltfläche wird nur bei Dokumenten angezeigt, die aus einer Einladung stammen. Im Fenster wird zunächst angezeigt, wohin das Dokument gesendet wird – welcher Server, welches Formular, wie lange der Organisator es aufbewahrt – und es wird erst nach Ihrer Bestätigung gesendet. Bei jedem Schritt, der mit der Übermittlung zusammenhängt (Absenden, Fortsetzen, Korrigieren, Zurückziehen), OciDeck Sie werden nach Ihrer **E-Mail-Adresse** gefragt, und der Server sendet Ihnen einen **Einmalcode**. Dieser Code dient lediglich dem Nachweis, dass Sie Ihr Postfach erreichen können – er ist weder ein Konto noch ein Passwort oder ein Schlüssel. Nach dem Absenden erhalten Sie per E-Mail einen **Rücklink**. Dieser öffnet Ihre Einreichung zusammen mit einem neuen Code. Der Link allein ist kein Schlüssel und kann bedenkenlos aufbewahrt werden. Wenn eine **Korrekturrunde** beginnt, reichen Sie eine neue Version ein; frühere Versionen bleiben auf dem Server gespeichert. **Mit „Inzending intrekken…“** wird die Einreichung aus dem Veranstalter entfernt. Sollte etwas schiefgehen – Serverausfall, Code abgelaufen –, wird Ihnen mitgeteilt, dass nichts gespeichert wurde und Ihre Arbeit in Ihrem Dokument sicher ist. Sie können die Datei jederzeit als ZIP-Datei speichern und selbst versenden.

**Frühere Formularübermittlungen finden Sie im Browser.** Öffnen Sie den Link „Zurück“ und bestätigen Sie Ihre E-Mail-Adresse mit einem neuen Code. Sie können frühere Übermittlungen abrufen und die von Ihnen eingereichte Formularversion einsehen. Falls Sie die Originalbestätigung verloren haben, können Sie diese erneut anfordern.

<a id="receiving-submissions-organiser"></a>

### Entgegennahme von Einreichungen (Veranstalter)

Die andere Seite eines Formulars ist das Empfangen der Antworten. Es handelt sich um eine optionale Erweiterung: Aktivieren Sie diese unter **Einstellungen → Erweiterungen → Formulare und Eingaben** (standardmäßig deaktiviert; zum Ausfüllen eines Formulars ist sie nicht erforderlich). Der Begrüßungsbildschirm enthält dann eine Schaltfläche **„Eingeben“**.

1. **Wählen Sie einen Arbeitsbereich** – einen Ordner, in dem die Einreichungen und das Register aufbewahrt werden. OciDeck Es merkt sich das. Alles darin ist eine einfache Datei, die man auch ohne Speicherung lesen kann. OciDeck Die
2. **Fügen Sie das Formular** so hinzu, wie Sie es veröffentlicht haben ( *Formulier toevoegen…*, eine `.md` Datei). Jede Einsendung wird anhand *dieses* Textes geprüft – niemals anhand der im Formular selbst enthaltenen Regeln. Daher ändert eine Kopie eines Teilnehmers, die eine Regel abschwächt, nichts. Eine veröffentlichte Version bleibt unverändert: Andere Texte mit derselben ID und Version werden abgelehnt; ändern Sie das Formular, ändern Sie dessen Versionsnummer.
3. **Importpakete** (*Pakketten binnenhalen…*, Die `.zip` Und `.zip.age` (Dateien, die angekommen sind). Eine einfache ZIP-Datei wird während der Übertragung nicht verschlüsselt; das wird im Fenster angezeigt. **versiegelt** Datei (`.zip.age`) wird mit Ihrem redaktionellen Schlüssel geöffnet (*Leitartikel…*(siehe unten) und ab da ist es eine gewöhnliche Verpackung – die Zeile besagt *Versiegelte Verpackung geöffnet und importiert*Wenn die Datei nicht geöffnet werden kann, wird der Grund dafür angezeigt, und es werden keine Daten importiert: Es ist noch kein redaktioneller Schlüssel vorhanden (erstellen oder wiederherstellen), der Schlüsselbund kann nicht gelesen werden (es wurde nichts versucht), der gespeicherte Schlüssel ist beschädigt, die Verpackung wurde für einen anderen Schlüssel versiegelt oder dieser wurde verändert oder gekürzt. Eine Datei mit einem `age` Der Header wird niemals an den Zip-Reader übergeben, und dem Schlüssel wird niemals ein Zip-Archiv angeboten. Jede Datei erhält eine Zeile: *importiert*, *importiert, aber es gibt Punkte zu überprüfen*, *bereits da*, *kein Paket, das OciDeck lesen kann*, *Formular nicht hinzugefügt* (zuerst hinzufügen) oder *nicht gespeichert*Jedes Foto wird erneut bereinigt und wirklich dekodiert; eine Datei, die nur vorgibt, ein Foto zu sein, wird markiert.

Unterhalb der Schaltflächen listet das Fenster **alle Einsendungen** auf, die neueste zuerst: Die Spalten enthalten die Formularbezeichnungen `overview=` (z. B. Name, Gericht) als Titel, gefolgt vom Status – „ *Om na te lopen* “ (zur Überprüfung), wenn ein Fehler vorliegt, *„Verwijderd“* (gelöscht), wenn nur noch der Datensatz vorhanden ist, ansonsten der Status aus dem Formular – Eingangsdatum und, falls festgelegt, Datum der Abmeldung. Öffnen Sie eine Zeile, um den Fehler einzusehen. Die Beschreibung **des** Teilnehmers wird in einfachen Worten angezeigt („90 Wörter; mindestens 150 erforderlich“). Jeder Fehler wird unter dem Namen des jeweiligen Feldes aufgeführt, mit einem Symbol für die Schwere des Fehlers und der Angabe, anhand welcher Formularversion er bewertet wurde. Die Fehler werden jedes Mal anhand der aktuellen Daten im Arbeitsbereich neu berechnet: Korrigieren Sie die Arbeitskopie ( `submission.edit.md`), und der Fehler wird behoben. Es erscheint ein Hinweis, dass sich die Bewertung auf die Arbeitskopie bezieht.

Zu einem geöffneten Antrag gehören folgende **Aktionen**:
- **Status ändern** – eine Auswahl aus der Liste der im Formular angezeigten Status ( `received`, `edited`, …). Sie können keinen Status auswählen, der nicht im Formular aufgeführt ist, und gelöschte Eingaben haben keinen Status.
- **Zurückziehen…** — Geben Sie das Datum ein, an dem der/die Befragte den Antrag zurückgezogen hat (heute wird vorgeschlagen). Ein zurückgezogener Antrag wird nicht in das Buch aufgenommen. **Mit „Zurückziehen rückgängig** machen“ wird er wiederhergestellt.
- **Löschen…** – löscht die Antworten, die Arbeitskopie und die Fotos aus dem Arbeitsbereich. Zuvor wird bestätigt, was gelöscht wird und was erhalten bleibt: ein **minimaler Datensatz** (Nummer, Eingangsdatum, Zustimmungsdatum und Status – sowie die Felder, die das Formular zuvor in seiner Mitteilung angekündigt hat `keep-record`). Dieser Vorgang kann nicht rückgängig gemacht werden. Ist der Datensatz nicht lesbar, werden die Inhalte dennoch gelöscht. OciDeck besagt, dass die Reihe von Hand verstellt werden muss.
- **Arbeitskopie öffnen** – eine Einreichung verbessern, ohne das Original zu verändern. OciDeck Es wird `submission.edit.md` eine Kopie erstellt und *diese* in einem neuen Tab geöffnet (der Posteingang wird geschlossen). Korrigiert man eine Antwort oder lässt einen Namen weg, öffnet sich das Formular **wie** jedes andere. Die eingegangene Antwort ( `submission.md`) wird nicht zur Bearbeitung geöffnet. Zurück im Posteingang wird die Eingabe anhand der Arbeitskopie erneut bewertet – ein korrigierter Punkt ist verschwunden, und es wird darauf hingewiesen, dass sich die Bewertung auf die Arbeitskopie bezieht. Anschließend kann der Status geändert werden. Ändert man den Text des Formulars in der Arbeitskopie, wird dies im Posteingang als ungültige Antwort gewertet.
- **Arbeitskopie löschen…** (nur falls vorhanden) – zurück zur Originalversion. Die Bestätigung zeigt an, was gelöscht wird (die Arbeitskopie und ihre Verbesserungen, endgültig) und was erhalten bleibt (die Originalversion, die Fotos, das Register). Sie werden gebeten, die Arbeitskopie zuerst zu schließen, falls sie noch in einem Tab geöffnet ist, da sie sonst beim Speichern wiederhergestellt würde. Die Einreichung wird dann anhand der Originalversion bewertet. Dies funktioniert auch für eine nicht lesbare Arbeitskopie, so können Sie diese löschen; nicht jedoch für eine gelöschte Einreichung.
- **Buch erstellen…** – Die angenommenen Beiträge werden in einem Dokument zusammengefasst. Wählen Sie das Formular, eine **Kapitelvorlage** (eine normale `.md` Datei, in der `{field-id}` für die Antwort im jeweiligen Feld steht), die **Statusangaben** (im Formular `maker-approved` ist eine bereits ausgewählt; andernfalls ist keine ausgewählt, und Sie wählen selbst), optional ein Sortier- **und** ein **Gruppierungsfeld** sowie einen Namen. Das Buch wird als **neues Dokument** im `book` Ordner des Arbeitsbereichs erstellt und niemals ein bestehendes Dokument überschreiben; die Fotos werden daneben kopiert `images/<id>-<field>-<n>.<ext>`. Eine Antwort wird als das Feld „Antwort“ eingefügt. Markdown Es ist vollständig; **zurückgezogene Einreichungen werden nie berücksichtigt**; eine Vorlage, die ein im Formular nicht vorhandenes Feld benennt, wird abgelehnt, wobei das Feld benannt wird. Woraus das Buch besteht – welche Einreichungen, unter welcher Einwilligung und pro Foto der Fingerabdruck, der Urheber und die Beweisgrundlage (die Einwilligung des Befragten mit dem Hash des Textes) – wird daneben `<name>.compile.json`, nicht im Text, vermerkt. Die Prüfung der Rechte an Vermögenswerten berücksichtigt noch nicht die Fotos eines Dokuments; hier werden die Beweise erfasst, damit sie bei der Prüfung verfügbar sind. Der nachfolgende Satz gibt an, wie viele Kapitel und Fotos eingegangen sind und wie viele Einreichungen zurückgezogen oder übersprungen wurden (andere Formularversion oder unleserlich), und bietet an, das Buch zu öffnen.
- **Autorprüfung…** – Bevor ein Beitrag veröffentlicht wird, sieht der Autor die Vorschau und gibt an, ob sie korrekt ist (FORM_INTAKE.md §7.4). Dies dient der **Integritätskontrolle**: Anonyme Antwortende können nicht authentifiziert werden. Nur eine Antwort von der im Formular angegebenen Adresse bestätigt, dass der Beitrag von dieser Person stammt. Drei Schritte, jeder einzeln: **1. Prüfdokument erstellen und öffnen: Das Kapitel** *dieses Beitrags* wird anhand einer Kapitelvorlage erstellt – vom selben Autor wie das Buch, sodass der Autor die Druckvorlage sieht – und in einem neuen Tab geöffnet (der Posteingang wird geschlossen). Anschließend wird es als PDF exportiert ( **Vollständiges** Profil auswählen: Der Inhalt gehört dem Autor). 2. **E-Mail schreiben:** Ein Entwurf wird im E-Mail-Programm an die im Formular angegebene Adresse (das erste ausgefüllte E-Mail-Feld; eine weitere Adresse ist möglich) mit einem kurzen Text und der Antwortfrist (zwei Wochen, anpassbar) erstellt. Die PDF-Datei kann manuell angehängt werden. 3. **Status „Gesendet“:** Der Status wird auf „Sendet“ gesetzt `maker-check-sent`. Wenn der Ersteller mit „Einverstanden“ antwortet, setzen Sie den Status auf `maker-approved` sich selbst – die Kompilierung verwendet standardmäßig nur diesen Status. Der Entwurf ist in Ihrer Schnittstellensprache; bearbeiten Sie ihn in Ihrem E-Mail-Programm. Dies gilt nicht für zurückgezogene oder gelöschte Einreichungen. **Die Prüfung wird** nur dann durchgeführt, wenn das Formular diesen Status hat. Jede Aktion protokolliert ihren Verlauf. Ein nicht lesbarer Eintrag wird niemals überschrieben.

**Der Redaktionsschlüssel** ( *Redaktionsschlüssel…*, unten im Posteingang; er lässt sich auch ohne Arbeitsbereich öffnen). Ein Organisator besitzt einen Schlüssel, mit dem versiegelte Einreichungen geöffnet und die zugehörigen Formularbündel signiert werden (FORM_INTAKE.md §5.9). Dieser Schlüssel befindet sich im Schlüsselbund Ihres Betriebssystems, daher muss er nicht im Web erstellt werden; das Fenster zeigt dies zwar an, bietet aber keine weiteren Optionen.

- **Erstellen Sie einen Redaktionsschlüssel** – ein Schritt, den Sie bewusst und niemals heimlich unternehmen. Das Fenster erklärt zunächst, was der Schlüssel ist und welche Folgen sein Verlust hat: Alle noch nicht abgerufenen, nur mit diesem Schlüssel gesicherten Beiträge werden unlesbar. Direkt im Anschluss wird der **Wiederherstellungsschlüssel** angezeigt – 109 Zeichen in Vierergruppen. Notieren Sie ihn und bewahren Sie ihn an einem anderen Ort als auf diesem Gerät auf.
- **Wiederherstellungsschlüssel anzeigen…** Und **Wiederherstellungsschlüssel prüfen** Geben Sie den Wiederherstellungsschlüssel erneut ein. Wenn er korrekt ist, wird er markiert. *geprüft*Das ist die Anforderung beim Veröffentlichen eines Formulars. Ein Schlüssel, den Sie nicht überprüft haben, weist in der Übersicht darauf hin. Groß- und Kleinschreibung, Leerzeichen und Bindestriche werden toleriert. `I`/`L` für `1` Und `O` für `0`; der Wiederherstellungsschlüssel eines *Zusammenarbeit* Die Identität wird als solche abgelehnt.
- **Wiederherstellung vom Wiederherstellungsschlüssel…** – nur wenn noch kein Schlüssel vorhanden ist. Ein wiederhergestellter Schlüssel gilt als geprüft: Wer ihn eingegeben hat, besitzt ihn.
- **Kopie des Fingerabdrucks** – das, was Sie einem Befragten über einen anderen Kanal als das Datenpaket selbst übermitteln.
- **Als Altersschlüsseldatei exportieren…** — speichert den Schlüssel als gewöhnliche `age` Schlüsseldatei (lesbar mit dem `age` Befehl), die so erstellt wird, dass nur Sie sie lesen können. Damit lässt sich eine versiegelte Datei öffnen, ohne dass… OciDeck Die
- **Redakteurskarte erstellen…** – für **Redakteure, die dem Team eines Formulars beitreten**: Der Formularinhaber fügt sie dem Paket hinzu, damit auch sie die Einsendungen öffnen können. Geben Sie Ihren Namen ein und klicken Sie dann auf **„Karte erstellen“**. Im Fenster werden die Karte (eine Textzeile zum **Kopieren** und Versenden, z. B. per Post) und der **Fingerabdruck der Karte** angezeigt. Geben Sie diesen Fingerabdruck dem Inhaber **auf einem anderen Weg als über die Karte** – telefonisch oder persönlich. Der Inhaber gibt ihn zurück, bevor er Sie hinzufügt. Der Fingerabdruck bedeckt die gesamte Karte, nicht nur Ihren Signaturschlüssel, sodass niemand, der die Karte besitzt, eine andere Adresse eingeben kann, um Ihre Einsendungen zu öffnen.
- **Redaktionellen Schlüssel löschen…** — nach einer Bestätigung, die erneut aufzeigt, was dazugehört.

**Ein Schlüssel wird niemals überschrieben.** Wenn der Schlüsselbund nicht gelesen werden kann, OciDeck Das wird so gesagt und es wird nichts erzeugt – ein Schlüsselbund, der nicht antwortet, ist kein leerer Schlüsselbund – und dasselbe gilt, wenn das Gespeicherte nicht als Schlüssel gelesen werden kann. Nichts, was Sie eingeben, wird in einer Nachricht wiederholt.

**Team…** (unten im Posteingang; benötigt einen Arbeitsbereich). Das Team eines Formulars besteht aus den Bearbeitern **neben Ihnen**, die in jedem von Ihnen unterzeichneten Paket aufgeführt sind, damit auch sie die Einreichungen öffnen können. Es handelt sich um die Datei `team.json` im Arbeitsbereich, daher teilt ein gemeinsamer Arbeitsbereich sein Team. **Um einen Bearbeiter hinzuzufügen**, erstellt dieser eine Karte ( *Bearbeiterkarte erstellen…* im Fenster *„Redaktionsschlüssel…“* ) und sendet sie Ihnen. Fügen Sie sie ein und wählen Sie „ **Karte prüfen“**: Im Fenster wird nur der Name des Bearbeiters angezeigt. **Geben Sie dann den Fingerabdruck der Karte ein**, den Sie *auf anderem Wege als über die Karte* erhalten haben – telefonisch oder persönlich – und wählen Sie **„Hinzufügen“**. Der Fingerabdruck wird Ihnen absichtlich nicht zuerst angezeigt: Das Kopieren vom Bildschirm würde keine Funktion haben. Der Vorgang wird abgebrochen und der Grund dafür angegeben, wenn der Fingerabdruck nicht zur Karte passt (die Karte wurde geändert oder stammt nicht von der vermuteten Person), die Karte Ihre eigene ist, der Bearbeiter bereits vorhanden ist, das Team voll ist (ein Paket enthält maximal 64 Organisatoren, einschließlich Ihnen) oder der `team.json` Fingerabdruck nicht lesbar ist (er wurde nicht verwendet). Zuerst wird **abgefragt**, was erhalten bleibt: Zuvor erstellte Einladungspakete bleiben unverändert, bis ein neues erstellt wird. Bereits versiegelte Inhalte bleiben für die betreffende Person weiterhin lesbar. Nach jeder Änderung wird ein neues Paket erstellt: Zuerst werden Sie, dann die Bearbeiter in der Reihenfolge ihres Hinzufügens aufgelistet. Im Fenster wird *neben Ihnen im Paket Folgendes angezeigt: …*

**Um einen solchen Fehler zu beheben, benötigt man einen Rückweg**: entweder die Eingabe des Wiederherstellungsschlüssels *oder* einen zweiten Bearbeiter im Team.

**Erstellen Sie ein Offline-Einladungspaket** (unter den Formularen im Posteingang). Dieser Weg ist vollständig offline: Es ist kein Server beteiligt, und das Paket wird per E-Mail, über ein gemeinsames Laufwerk oder einen anderen Dateiweg übermittelt. Ein Teilnehmer vertraut einem Formular nicht blind: Das **Paket** enthält den zu versiegelnden Schlüssel, den zugehörigen Text und ist mit Ihrem redaktionellen Schlüssel signiert. Wählen Sie das Formular aus – **jede Sprache hat ihren eigenen Text und erhält ein eigenes Paket** – den *Namen des Teilnehmers* (im Formular `controller`, andernfalls *„Redactie* “) und *die Gültigkeitsdauer* (bis zum Einsendeschluss des Formulars, andernfalls ein Jahr später; niemals vor dem Einsendeschluss). **Das Paket wird** `template.<language>.bundle.json` neben dem Formular gespeichert und enthält den **Fingerabdruck** Ihres Signaturschlüssels. Geben Sie den Fingerabdruck dem Teilnehmer **auf einem anderen Weg als über die Paketdatei** – beispielsweise in der Einladung. Das Paket allein kann den Absender nicht preisgeben; der Fingerabdruck hingegen schon. Bei der erneuten Erstellung wird ein neues Paket mit der nächsten fortlaufenden Nummer erstellt, die das vorherige überschreibt. Die Nummerierung läuft über alle Sprachen und Versionen eines Formulars hinweg, da ein Teilnehmer eine niedrigere Nummer als die zuvor gesehene ablehnt.

Es wird nichts signiert, und das Fenster gibt den Grund dafür an, wenn: kein verwendbarer Redaktionsschlüssel vorhanden ist; **kein Rückweg möglich ist** – der Wiederherstellungsschlüssel wurde nicht eingegeben und das Team hat keinen zweiten Bearbeiter (ohne einen solchen ist jede Einreichung unlesbar, falls dieses Gerät ausfällt – *Redaktionsschlüssel…*, *Team…* ); `team.json` das Formular nicht lesbar ist; der Name leer oder länger als 80 Zeichen ist; *das Gültigkeitsdatum* kein Datum ist oder vor dem Einsendeschluss liegt; oder ein Stapel dieses Formulars im Arbeitsbereich nicht lesbar ist, wodurch die nächste Sequenznummer nicht ermittelt werden kann. Einsendeschluss und Aufbewahrungsfrist werden aus dem Formular selbst übernommen.

Eine eingereichte Datei wird `submissions/<id>/` Byte für Byte `submission.md`, `manifest.json` inklusive ihrer Fotos, in einem Schritt übertragen: Ein Absturz führt niemals zu unvollständigen Dateien, und bereits vorhandene Dateien werden niemals überschrieben. Auch fehlerhafte Dateien werden mit dem Status „Nicht akzeptiert“ übertragen `needs-fixing`, sodass Sie in einer Kopie daran arbeiten können; nichts wird stillschweigend akzeptiert oder verworfen.

**Veröffentlichung via OciServe Wenn** Sie angemeldet sind bei OciServe (derselbe Server wie für eLearning), die Formularzeile enthält auch **Publiceren via OciServe Sie wählen das Formular und die Organisation aus und legen fest,** was der Befragte sieht: Titel, Zweck, Datenschutzhinweise, Aufbewahrungsdauer von Entwürfen und eingereichten Beiträgen sowie ob und innerhalb welcher Frist Korrekturen erlaubt sind. Jede Veröffentlichung ist eine **feste Version**: Geänderte Texte werden zu Version n+1, frühere Versionen bleiben unverändert. Anschließend wird der **Einladungslink** zum Teilen angezeigt – dieser verweist nur auf das Formular und öffnet keine Beiträge. Der Link ist `forms/<form>/intake.json` im Arbeitsbereich gespeichert und wird mit dem Ordner übertragen.

**Ophalen van OciServe** Ruft Einreichungen auf Anfrage ab – es gibt keine Hintergrundprozesse und keine Abfragen. Die folgende Zeile zeigt pro Formular an, wie viele neue, aktualisierte oder zurückgezogene Einreichungen eingegangen sind und wie viele fehlgeschlagen sind. Eingehende Einreichungen werden über denselben Importvorgang wie ZIP-Dateien verarbeitet und unterliegen denselben Regeln (das Original wird niemals überschrieben). OciServe Für die Einreichung gibt es drei Server-Schaltflächen: **Correctieronde openen…** (der Befragte kann eine neue Version einreichen; die alte bleibt bestehen), **Als behandeld markeren** / **Weer als open markeren** und **Opschonen op de server…** – das fragt nach einer Bestätigung und löscht die Einreichung erst bei OciServe Was sich in Ihrem Arbeitsbereich befindet, bleibt erhalten und kann separat gelöscht werden. Bei Server- oder Berechtigungsproblemen wird keine Änderung angezeigt.

**Das Register** ( `overview.md`, *Register öffnen* ) ist eines Markdown Tabelle mit einer Zeile pro Einreichung: ID, Spaltennamen (Formularnamen) `overview=`, Eingangsdatum, Status, Datum der Zustimmung, Widerruf und Löschung nach. Es handelt sich um ein normales Dokument: Bearbeiten Sie es mit dem Tabelleneditor und fügen Sie eigene Spalten hinzu. Wenn Sie es so beschädigen, dass es nicht mehr lesbar ist, OciDeck Es wird gemeldet und so belassen, anstatt Ihre Änderungen zu überschreiben. Antworten erscheinen darin als Klartext, niemals als Links oder Bilder.

<a id="converting-between-a-presentation-and-a-document"></a>

### Konvertierung zwischen einer Präsentation und einem Dokument

Sie können die Konvertierung in beide Richtungen durchführen, und das Ergebnis ist **immer eine Kopie in einem neuen Tab** – Ihre Originaldatei bleibt unberührt, und ein Bestätigungsdialog zeigt an, was verloren geht, bevor irgendetwas passiert:

- **Die Präsentation → Dokumentfunktion** reduziert die Folien auf ein einziges, fließendes Dokument. Die Folienstruktur, das Foliendesign `_class` und das **Siegel** gehen dabei verloren: Eine konvertierte Datei ist neu und enthält kein Siegel, da eine versiegelte Kopie einen falschen Integritätsanspruch darstellen würde.
- **Die Option „Dokument → Präsentation“** schlägt eine Folienanzahl (aufgeteilt nach Überschriften) vor und wandelt thematische `---` Abschnitte in Folienumbrüche um. Der Dialog verdeutlicht, dass eine Präsentation und ein Dokument nicht deckungsgleich sind – die Aufteilung ist ein Vorschlag, keine zwingende Entsprechung.

<a id="presenting-a-document"></a>

### Ein Dokument vorlegen

*(Hinzugefügt am 20.10.2026, #2487.)*  **Die Option „Presenteer-Dokument…“** im Menü „⋮“ der Dokument-Symbolleiste zeigt das Dokument unverändert an – nicht als konvertierte Folien, sondern als fortlaufenden Text Seite für Seite. Die Seitenumbrüche entsprechen denen des Exports: Ein Blockumbruch `---` erzeugt einen Seitenumbruch, und Kapitel beginnen nur dann auf einer neuen Seite, wenn die Einstellung *„Neues Kapitel auf neuer Seite“* aktiviert ist.

Vor Beginn der Präsentation wählen Sie die Tabellen aus, die während der Präsentation live bearbeitet werden dürfen. Sind keine Tabellen ausgewählt, sind alle Tabellen schreibgeschützt. In der Präsentation öffnet die Taste **„E“** (oder die Schaltfläche *„Tabellen bearbeiten“ (E)* ) den Bearbeitungsmodus für die erste ausgewählte Tabelle auf der Seite. **Mit Esc** wird nur der Bearbeitungsmodus, nicht aber die Präsentation beendet. Ihre Eingaben bleiben auf Ihrem Bildschirm sichtbar, bis die Zelle gespeichert wird. OciDeck Die Änderung wird in das Dokument geschrieben (derselbe chirurgische Rückschreibvorgang wie bei der Quellvorschau) und die aktualisierte Ansicht wird an den Bildschirm des Publikums übertragen – bei einem zweiten Bildschirm folgt diese Ansicht in der Reihenfolge; ohne einen solchen wird eine Einzelbildschirmansicht angezeigt.

Beim Verlassen der Sitzung wählt der/die Präsentator/in explizit aus, was mit der Sitzung geschehen soll: „ **Im Dokument speichern“**, **„Als Kopie speichern“** (in einem neuen Tab; das Original bleibt unverändert) oder **„Verwerfen“**. Ohne Änderungen wird diese Auswahlmöglichkeit nicht angezeigt, und die Präsentation wird einfach geschlossen.

<a id="markdown-mode"></a>

## Markdown Modus

Das Code-Symbol in der Symbolleiste schaltet den Editor um in den **Markdown Modus**: Die gesamte Präsentation wird als ein einziges Bild angezeigt. Markdown Dokument (die gleiche Struktur OciDeck (Schreibt auf die Festplatte). Verwenden Sie diese Funktion für Massenbearbeitungen, Kopieren und Einfügen aus einem anderen Tool oder Anpassungen, die im Rohdaten-Editor schneller vonstattengehen. Wechseln Sie mit **„Anwenden** “ (um den Text wieder in getippte Folien umzuwandeln) oder **„Abbrechen** “ (um Ihre Änderungen zu verwerfen und zum visuellen Editor zurückzukehren) zurück.

Wenn **Marp · Syntaxprüfung** in den Einstellungen aktiviert ist (Standardeinstellung), prüft eine zweite Statusleiste, ob die Quelle auch von Marp verwendet werden kann. Markdown Präsentationstool. Grün bedeutet, dass kein Unterschied bekannt ist, Gelb bedeutet, dass Marp die Datei zwar rendern kann, aber einige Änderungen möglich sind. OciDeck Verhaltensänderungen, und Rot bedeutet, dass Marp diese nicht sicher darstellen kann. Rot umfasst Schwärzungen zum Datenschutz und eine von TLP zurückgehaltene Folie, da das Original Markdown Das Material ist weiterhin enthalten. Die Prüfung erfolgt regelbasiert und nicht über einen zweiten Renderer; die zeilennummerierten Ergebnisse erklären, wo der Quellcode zu überprüfen ist. Beim Speichern einer markierten Präsentation wird eine Bestätigung angefordert und die vollständige Präsentation kann geöffnet werden. Markdown Ansicht. Amber-Ergebnisse verhindern das Speichern nicht.

Ein **Quellcode-** Symbol (Code-Symbol) in der Kopfzeile des strukturierten Editors bewirkt dasselbe, springt aber direkt zum Bereich *„Diese Folie“* (unten), sodass Sie im Markdown-Quelltext der bearbeiteten Folie landen. Es handelt sich um eine Verknüpfung zum bestehenden Markdown-Editor, nicht um einen separaten Modus: Die Funktionen „Anwenden“, „Validierung“ und „Zurück“ sind dieselben. *(Hinzugefügt am 03.08.2026, #1160.)*

<a id="whole-presentation-or-a-single-slide"></a>

### Die gesamte Präsentation oder eine einzelne Folie

Ein Schieberegler am oberen Rand des Markdown-Editors wählt den **Gültigkeitsbereich** aus:

- **Vollständige Präsentation** – die gesamte Präsentation als ein Dokument (Standardeinstellung) für Massenbearbeitungen und Änderungen am Vorspann.
- **Diese Folie** – nur die aktuell ausgewählte Folie, ohne Frontmatter. Die Beschriftung enthält die Foliennummer (z. B. `This slide · 3/12`). Durch Auswahl einer anderen Folie in der Menüleiste wird deren Markdown neu geladen; der Bereichswechsel wird animiert dargestellt.

Beide Ansichtsbereiche bearbeiten und prüfen auf dieselbe Weise. **Die Option „Anwenden“** in *diesem* Folienbereich fügt genau diesen Folienausschnitt wieder in die Präsentation ein und ersetzt die betreffende Folie. Wenn Sie `---` Trennzeichen hinzufügen, wird der Ausschnitt in mehrere Folien aufgeteilt. Das Bearbeiten und Anwenden verwirft Änderungen genauso wie in der Gesamtpräsentationsansicht: Nicht angewendete Änderungen an einzelnen Folienausschnitten gehen beim Wechseln von Folien oder des Ansichtsbereichs verloren, und nur die **angewendeten** Änderungen werden in der Präsentation übernommen. Benutzernotizen und Freihandanmerkungen werden, genau wie im Gesamtpräsentationsmodus, wieder an der neu analysierten Folie verankert.

<a id="marp-visual-directives"></a>

### Marp visuelle Richtlinien

Markdown Im Modus können Sie auch das Standard-Marp-Styling verwenden, das keine separate visuelle Steuerung bietet. OciDeck Rendert präsentationsweite \<img\>-Elemente `color`, `backgroundColor` \<head\> `backgroundImage`-Elemente `header` und `footer` Frontmatter sowie deren lokale Formen pro Folie, wie z. B. \<h1\> `<!-- _color: red -->`. Die \<h2\>-Elemente von Marp `![bg contain blur:2px](image.png)` nach `<!-- fit -->` einer Überschrift und gängige Shortcodes wie \<h3\> `:smile:` funktionieren in der Vorschau, der Präsentation und im PDF/PPTX-Format. Der eigenständige HTML-Export wendet die Eigenschaften „contain“ und „filter“ auf das vorhandene Bildelement an, fügt aber keine separate allgemeine Marpit- `![bg]` Layout-Engine hinzu.

Kopf- und Fußzeilen unterstützen Inline-Code Markdown Eine Marp-Fußzeile ersetzt den Text der OciDeck Die Fußzeilenüberlagerung wird nicht daneben angezeigt, sondern `no-footer` blendet die Überlagerung für die jeweilige Folie weiterhin aus. Emojis werden in lokale Unicode-Glyphen umgewandelt, daher ist für diese Funktion keine Netzwerkanfrage erforderlich. Syntax OciDeck Das Modell bleibt nicht im Markdown unverändert und weiterhin zur Quelltextbearbeitung verfügbar.

Legen Sie eine präsentationsweite Fußzeile fest, ohne den visuellen Modus zu verlassen, indem Sie auf **Präsentationseigenschaften → Fußzeilentext** klicken. OciDeck Diese Werte werden als Standard- `footer:` Frontmatter von Marp gespeichert, sodass sie in jedem Texteditor lesbar und bearbeitbar bleiben. Wenn das Design ein Logo in einer unteren Ecke platziert, verschiebt eine sichtbare Fußzeile dieses Logo in dieselbe obere Ecke – sowohl auf dem Bildschirm als auch beim Export. Ein Markenlogo-Streifen in voller Breite bleibt fixiert.

<a id="finding-text-and-jumping-to-it"></a>

### Text finden und direkt dorthin springen

Verwenden Sie **die Suchfunktion**, um `Ctrl/Cmd + F` Text in der geöffneten Präsentation oder dem Dokument zu finden. Das Suchfeld bleibt während der Eingabe fokussiert. Die Ergebnisse zeigen einen kurzen Textabschnitt und dessen Position an, sodass Sie die gewünschte Stelle auswählen können, anstatt jede passende Folie einzeln zu öffnen. Die Suche ist standardmäßig wörtlich und unterscheidet nicht zwischen Groß- und Kleinschreibung. Ein Suchbegriff kann sich über Inline-Formatierungen erstrecken, und sichtbare Linkbezeichnungen und Code sind durchsuchbar; Linkziele, Kommentare und eingebettete Systemspezifikationen sind keine normalen Textergebnisse. Die Suche folgt dem vom Autor erstellten Inhalt; generierte Benutzeroberflächenbezeichnungen, berechnete Summen und ausgeblendete Lösungsschlüssel sind nicht durchsuchbarer Fließtext.

- Klicken Sie auf ein Ergebnis, um das entsprechende Vorkommen anzuzeigen. In einer Präsentation wird dadurch die Folie ausgewählt und das zugehörige Textfeld geöffnet; in einem Dokument wird die Passage in der Ansicht **„Visuell“**, **„Quelltext“** oder **„Pages“** angezeigt, ohne dass die Ansicht gewechselt werden muss. **Pages** durchsucht die auf der Seite angezeigten Fußnoten. Eine nicht verwendete Fußnotendefinition ist weiterhin in **„Visuell“** und **„Quelltext“** durchsuchbar.
- Durch Drücken der ersten **Eingabetaste** nach der Eingabe wird das erste Ergebnis angezeigt; weitere **Eingaben** und **Umschalt + Eingabetaste** führen vorwärts und rückwärts. Die Tasten haben dieselbe Funktion.
- **Die Esc-Taste** beendet die Suche. Suchen und Springen bearbeiten die Datei nicht und fügen keinen Rückgängig-Schritt hinzu. Der Suchstatus bleibt auf die geöffnete Bearbeitungssitzung beschränkt.
- Die Präsentationssuche schließt Sprechernotizen standardmäßig aus. Aktivieren Sie die Option „ **Auch in Sprechernotizen“**, um diese einzubeziehen; die Suchergebnisse weisen dann darauf hin, dass es sich um Notizen handelt.

**Das Ersetzen ist ein separater Vorgang.** `Ctrl/Cmd + H` Öffnet die bestehende Ersetzungsroute. Markdown Die Dokumentensuchleisten bieten die Möglichkeit, aktuelle Übereinstimmungen und alle Übereinstimmungen zu ersetzen. Ihr Schutz Markdown Bereiche bleiben geschützt: Das Auffinden einer sichtbaren Linkbezeichnung oder eines Codes berechtigt nicht zum Überschreiben des Ziels oder der Maschinenspezifikation. Der Dialog zum Ersetzen der visuellen Präsentation funktioniert weiterhin für Folienfelder. Überprüfen Sie eine Ersetzung, bevor Sie sie speichern.

<a id="syntax-check"></a>

### Syntaxprüfung

Markdown Der Modus beinhaltet eine **Syntaxprüfung**, die Ihren Text anhand dessen validiert, was OciDeck Der Parser von 's ( `MarkdownService`) kann zuverlässig lesen. Fehlerhafte Strukturen führen oft nicht zu offensichtlichen Problemen – die Präsentation wird möglicherweise mit falschen Folientypen oder fehlenden Inhalten geladen – daher erkennt die Prüfung Probleme, bevor sie angewendet werden.

- **Prüfen** – Die Validierung kann jederzeit während der Bearbeitung durchgeführt werden. Die Ergebnisse werden in einer Übersichtsleiste angezeigt; erweitern Sie diese, um eine Liste der Probleme anzuzeigen. Die Zeilennummern in der Randleiste sind hervorgehoben (rot = Fehler, gelb = Warnung). Klicken Sie auf ein Problem oder eine Zeilennummer, um direkt zu dieser Zeile zu springen.
- **„ Anwenden** “ führt immer zuerst die Prüfung durch. Werden Fehler gefunden, werden diese in einem Dialogfeld aufgelistet. Dort stehen „ **Zurück zum Editor“**, **„Abbrechen** “ und **„Trotzdem anwenden** “ zur Verfügung. Mit „ **Trotzdem anwenden** “ wird die Prüfung trotz der Warnungen fortgesetzt (möglicherweise wird weiterhin das vorhandene „“ angezeigt). Markdown "konnte nicht verarbeitet werden"-Banner, wenn die Analyse einen Fehler zurückgibt `null`.

Die Prüfung ist **strukturell**, kein vollständiger Marp-Linter: Sie spiegelt wider OciDeck eigene Aufteilungsregeln (Vorspann, `\n---\n` Folientrenner, `_class` Kommentare, abgegrenzte Blöcke und die HTML-Fragmente) OciDeck generiert). Gültiges Marp, das OciDeck Wird nicht modelliert (z. B. willkürliche Anweisungen), wird dies nicht gemeldet.

<a id="checks-performed-1"></a>

#### Durchgeführte Prüfungen

Probleme werden mit einer **Zeilennummer**, einem **Schweregrad** und einer kurzen Nachricht gemeldet.

| Bereich | Schwere | Was wird geprüft? |
| --- | --- | --- |
| **Dokumentieren** | Warnung | Die Datei ist leer. |
| **Dokumentieren** | Fehler | Nach dem Vorwort folgen keine weiteren Folien. |
| **Dokumentieren** | Fehler | `MarkdownService.parseDeck` Rückgabe `null` (nicht behebbarer Analysefehler). |
| **Vorwort** | Fehler | Eröffnung `---` ohne Schlusszeile `---`. |
| **Vorwort** | Warnung | Eine Zeile innerhalb des Blocks ist nicht gültig `key: value`. |
| **Vorwort** | Fehler | `tlp:` Der Wert ist kein bekannter Schlüssel ( `clear`, `green`, `amber`, `amber+strict`, `red`, oder leer/ `none`). |
| **Kommentare** | Fehler | `<!--` ohne Übereinstimmung `-->` in derselben Zeile. |
| **Kommentare** | Warnung | Ein Kommentar sieht aus wie Metadaten, aber es fehlen `_class:`, `_style:`, `ocideck_…`, `skip`, `tlp:`, oder `advance:`. |
| **Eingezäunter Code** | Fehler | Eine ungerade Anzahl von ```` ``` ```` Zeilen in der Datei (nicht geschlossener Zaun). |
| **Folienklasse** | Fehler | Ein fehlgebildetes `<!-- _class: … -->` (vorhandenes, aber nicht auswertbares) Zeichen. |
| **Folienklasse** | Warnung | Ein unbekanntes Token in `_class` (nur `title`, `section`, `two-bullets`, `split`, `quote`, `video`, `table`, `code`, `chart`, `logo-safe`, `no-logo`, `no-footer` werden erkannt; andere Token werden als benutzerdefinierte CSS-Klassen beibehalten, können aber die automatische Erkennung ändern). |
| **Metadaten pro Folie** | Fehler | `<!-- tlp: … -->` mit einem unbekannten Niveau. |
| **Metadaten pro Folie** | Fehler | `<!-- advance: … -->` wobei der Wert keine Zahl ist. |
| **Metadaten pro Folie** | Fehler | `<!-- ocideck_list_style: … -->` nicht `bullets`, `numbered`, oder `checklist`. |
| **Zweispaltige Aufzählungszeichen** | Fehler | Ein Legacy- `ocideck_two_bullets_left/right` oder `*_title` Kommentarfehler mit ungültigem Base64/JSON-Code. Diese Kommentare werden nicht mehr geschrieben – die sichtbare Datei `<ul><li>` enthält die Spalten –, aber eine Datei aus einer älteren Version kann weiterhin gelesen werden. |
| **Bilder** | Fehler | `![…](…` ohne Abschluss `)`. |
| **Video / Audio** | Fehler | `<video>`/ `<audio>` Tag unvollständig oder `<video>` ohne `src="…"`. |
| **`code` Folien** | Fehler | `_class: code` aber weniger als zwei Zaunreihen (kein vollständig umzäuntes Gelände). |
| **`chart` Folien** | Fehler | Fehlender ```` ```chart ```` Block, nicht geschlossener Zaun oder JSON, das kein gültiges `{…}` Objekt ist. |
| **`chart` Folien** | Warnung | Leerer JSON-Code innerhalb eines geschlossenen ```` ```chart ```` Blocks. |
| **`split` Folien** | Fehler | Fehlend oder nicht geschlossen `<div class="split-text">` oder `<div class="split-image">`. |
| **`two-bullets` Folien** | Fehler | Fehlend oder nicht geschlossen `<div class="ocideck-two-bullets">`. |
| **`table` Folien** | Warnung | `_class: table` aber keine `\| … \|` Reihen. |
| **`table` Folien** | Fehler | Tabelle vorhanden, aber keine Trennzeile ( `\| --- \|`), oder die zweite Zeile ist kein gültiges GFM-Trennzeichen. |
| **HTML-Layout** | Fehler | Unausgewogen `<div>`/ `</div>` innerhalb einer Folie (zusätzliches schließendes Tag oder ein offenes öffnendes Tag). |

Implementierung: `lib/services/markdown_validator.dart` (Unit-Tests in `test/markdown_validator_test.dart`).

<a id="transcription-and-recording"></a>

## Transkription und Aufnahme

Das Modul ist deaktiviert, bis Sie **die Transkription und Aufnahme** unter „Erweiterungen“ aktivieren. In der Desktop-App können Sie **unter „Importieren → Mikrofon aufnehmen…“** eine Eingangsquelle auswählen oder die Systemvorgabe beibehalten. Sie werden darauf hingewiesen, dass für die Aufnahme anderer Personen deren Zustimmung erforderlich sein kann. Außerdem können Sie den Pegel für anderthalb Sekunden testen, ohne etwas zu speichern. Die Aufnahme speichert das Mikrofonsignal im Raum – nicht den Ton einer anderen Anwendung – als 16-kHz-Mono-PCM-Datei in einem temporären Ordner. Ein Streifen mit der Aufschrift „Stopp“ bleibt sichtbar und zeigt den Pegel an, solange das Mikrofon die Quelle ist.

Wenn Sie die Aufnahme stoppen, das Mikrofon ausfällt oder die Festplatte voll ist, haben Sie die Wahl: jetzt transkribieren, die Datei sieben Tage lang aufbewahren oder sie löschen. Präsentation und Aufnahme teilen sich ein Mikrofon; das andere bleibt inaktiv.

**Importieren → Systemaudio aufnehmen…** zeichnet auf, was dieser Computer nach der gleichen Zustimmungszeile wiedergibt. **Importieren → Mikrofon- und Systemaudio aufnehmen…** erstellt eine Stereodatei: Mikrofon links, Systemaudio rechts. Im Browser ist die Mikrofonzeile ebenfalls vorhanden, und **Tab-Audio aufnehmen…** wird angeboten, wenn der Browser den Ton eines Tabs tatsächlich freigeben kann (Chromium). Firefox Und Safari Dies ist nicht der Fall, und ein Dialogfeld zeigt dies an, anstatt ein stummes Video aufzuzeichnen. Eine Browseraufnahme bleibt im Tab erhalten; beim Neuladen geht sie verloren. Integrierte, USB- und Bluetooth-Eingänge sowie Systemaudio sind verfügbar. macOS, Windows Und Linux sind der vorgesehene Weg; dieser Text behauptet nicht, dass sie alle hier auf Hardware erprobt wurden.

**Vorläufiger Live-Text.** Wenn Ihr ASR-Serverprofil auch einen *Live-Endpunkt* (eine `ws://` oder `wss://` Adresse) hat —OciDeck Da das selbstgehostete Vosk-WebSocket-Protokoll verwendet wird (erprobt anhand des festgelegten Referenzservers `testbed/vosk-asr`), bietet der Aufnahmedialog nach erfolgreicher Verbindungsprüfung ein zusätzliches Kontrollkästchen. Dieses Kästchen nennt den empfangenden Host und gibt an, dass die Audiodaten dieses Gerät für die Dauer der Aufnahme verlassen. Durch Aktivieren des Kontrollkästchens stimmen Sie der Übertragung für diese eine Sitzung zu, nicht dauerhaft. Während der Verbindung wird im Aufnahmebereich ein vorläufiger Text angezeigt, und ein kleines Symbol zeigt den Verbindungsstatus an. Bei Verbindungsabbruch läuft die Aufnahme weiter, nur die Vorschau geht verloren. Im Aufnahmebereich befindet sich eine Schaltfläche zum erneuten Versuch – die Verbindung wird nicht automatisch wiederhergestellt. Der Text bleibt immer vorläufig: Das gespeicherte Transkript stammt weiterhin von **Transcribe Now** und basiert auf der fertigen Aufnahme. Auf einem Live-Server wird das gespeicherte Audio über denselben Endpunkt wiedergegeben. Im Browser kann ein WebSocket den API-Schlüssel-Header nicht übertragen, daher ist ein schlüsselgeschützter Live-Server dort nicht erreichbar – die Option zur Aktivierung wird nicht angezeigt, sondern ist somit nicht nutzbar.

Die plattformspezifischen Einstellungen, Berechtigungen, Modellgrößen, Serverkonfiguration und die Nachweise, auf denen jede Behauptung beruht, sind in der [Datei TRANSCRIPTION_SETUP.md](TRANSCRIPTION_SETUP.md) zu finden.

**Öffnen Sie Aufnahmen aus Zendkat.** Öffnen Sie auf dem Desktop die `.zendkat-handoff.json` von Zendkat erstellte Datei. Wählen Sie im Dialogfeld Ihre Transkriptionseinstellungen. Falls Sie die Übergabe bereits transkribiert haben, OciDeck Das bestehende Dokument wird geöffnet. Quellenbezeichnungen wie Mikrofon und Radio bleiben im Transkript erhalten.

<a id="video-meetings-jitsi"></a>

## Videokonferenzen (Jitsi)

Das Modul ist deaktiviert, bis Sie **Videokonferenzen** unter *Einstellungen → Erweiterungen* aktivieren. OciDeck Jitsi betreibt keinen eigenen Meeting-Service – Sie bringen den Jitsi-Server mit, und es wird nichts kontaktiert, bevor Sie danach fragen.

Fügen Sie einen Meeting-Link auf der Modulkarte ein oder verwenden Sie die Kamerataste in der oberen Leiste der App („ **An Meeting teilnehmen…** “). Die Anrufleiste wird erst angezeigt, wenn ein Anruf aktiv ist. Die Linkerkennung erfolgt ausschließlich auf Ihrem Gerät. Die Prüftaste stellt die erste Netzwerkverbindung her und fragt zunächst ab: Sie ruft die Konfiguration der Bereitstellung ab und meldet, was der Server bietet – ob eine Teilnahme möglich ist, welche Funktionen vorhanden sind und wohin der Mediendatenverkehr geleitet wird –, bevor eine Verbindung hergestellt wird. Für eine interne Serveradresse ist die explizite  Bestätigung *des vertrauenswürdigen internen Servers erforderlich.*

Wenn die Überprüfung anzeigt, dass der Raum beigetreten werden kann, öffnet **„Beitreten“** den Anruf. Die Anrufleiste zeigt die Teilnehmer und deren Video an, gibt den Verbindungsstatus an (Beitritt, Wiederverbindung, Fehler) und bietet die Optionen Stummschalten, Kamera einschalten und Verlassen an – allerdings nur, wenn der Server dies zulässt. Beim Beitritt zu einem zweiten Link während eines laufenden Anrufs wird zunächst angezeigt, dass der aktuelle Anruf verlassen wird – zwei Anrufe überschneiden sich nie – und anschließend beendet. OciDeck Das Modul beendet den Anruf ordnungsgemäß und lässt Sie nicht als unsichtbaren Teilnehmer zurück. Auch das Deaktivieren des Moduls blendet einen laufenden Anruf nicht aus: Die Gesprächsleiste bleibt sichtbar, bis Sie sie verlassen.

Das Beitreten zu einer Konferenz startet weder eine Aufzeichnung noch eine Transkription – dies sind separate, stets explizite Aktionen. Die Bildschirmfreigabe funktioniert, sofern die Plattform Aufnahmen ermöglicht: Auf dem Desktop öffnet die Schaltfläche „Teilen“ eine Auswahlliste mit Ihren Bildschirmen und Fenstern inklusive Miniaturansicht. Im Bedienfeld wird die aktive Quelle angezeigt, bis Sie die Übertragung beenden. Wird eine Quelle abgelehnt oder verschwindet sie, wird die Freigabe mit einer Benachrichtigung beendet, niemals mit einem inaktiven Steuerelement. Die Medienverschlüsselung wird als Tatsache und nicht als Versprechen angegeben: Das Bedienfeld zeigt den verifizierten Status des Anrufs und die tatsächlichen Ausgangsquellen an und behauptet keine Ende-zu-Ende-Verschlüsselung, wo keine nachgewiesen wurde. Das Beitreten zu einer Konferenz funktioniert auch über die Browserversion – getestet in einem realen Zwei-Personen-Anruf – mit zwei wesentlichen Unterschieden: Der Browser kann das Serverzertifikat nicht wie die Desktop-App fixieren, und ein einfacher `http` Besprechungslink wird nur akzeptiert, wenn er auf eine tatsächliche Loopback-Adresse verweist ( `127.0.0.1` nicht auf den Namen `localhost`).

**Aufzeichnung eines Anrufs.** Bei einem verbundenen Anruf, dessen Plattform die Audioaufzeichnung des Anrufs pro Quelle bereitstellt – die freigegebene macOS Sowohl die Build- als auch die Browserversion wurden in einem realen Anruf getestet. Die Anrufleiste bietet *die Option „Öffnen en transcriberen“ (Öffnen und Transkribieren* ). Fehlt diese Quelle, zeigt die Leiste den Grund an und keinen Button anstelle eines defekten. Der Startvorgang erfolgt in zwei Schritten: Zuerst wird die Teilnehmerbenachrichtigung angezeigt (die Aufzeichnung anderer Personen kann deren Zustimmung erfordern – dies ist in den Richtlinien des Anbieters festgelegt), dann *wird „Opname starten“ ausgeführt*. Das Beitreten, die Bildschirmfreigabe oder das Aktivieren des Moduls starten die Aufzeichnung nicht. Der Aufzeichnungshinweis des Meeting-Anbieters ist ein separater Satz und nicht Teil dieser Aufzeichnung.

Während es läuft, OciDeck Es wird eine 16-kHz-Mono-Mischung Ihrer ausgehenden und empfangenen Anrufaudiodaten im selben Zwischenspeicherordner wie die Mikrofonaufnahme gespeichert. Zusätzlich wird ein `sources.json` Manifest erstellt, das die Anrufquellen (Track-ID, Rolle, Teilnehmer-ID) und deren jeweilige Anteile angibt. Die Schaltfläche „Stopp“ bleibt im Banner sichtbar, auch wenn die Anrufleiste ausgeblendet ist; mit dem Beenden des Anrufs wird auch die Aufnahme beendet. Bei einem aktiven Endpunkt in Ihrem ASR-Profil erscheint nach der Überprüfung dasselbe Opt-in-Fenster wie beim Mikrofondialog. Durch Aktivieren dieser Option wird die Audioausgabe dieser Sitzung an den angegebenen Host gestreamt; andernfalls bleibt der vorläufige Text auf Ihrem Gerät gespeichert. Eine unterbrochene Live-Verbindung stoppt die Aufnahme nicht, und es wird keine automatische Wiederherstellung der Verbindung durchgeführt.

Das Beenden des Gesprächs oder der Verlust der Audioquelle beendet die Aufnahme und bietet dieselben drei Optionen wie eine Mikrofonaufnahme: jetzt transkribieren, sieben Tage aufbewahren oder verwerfen. Eine aufbewahrte Aufnahme kann später anhand der Teilnehmerliste transkribiert werden. Das Ergebnis öffnet sich als normales, bearbeitbares Dokument, das als Besprechungsaufzeichnung gekennzeichnet ist. Fehlende Audioquellen – beispielsweise eine ausgefallene Spur oder eine Netzwerkunterbrechung – werden in einer Zeile *mit dem Vermerk „Nicht unterbrochen“* gekennzeichnet. Sprecherbezeichnungen werden nicht anhand der Teilnehmerliste erstellt.

**Berechtigungen für macOS Die** macOS Anfragen pro Quelle, mit OciDeck Die Erklärung des Anbieters: Das Mikrofon wird beim Beitritt aktiviert, die Kamera nur, wenn sie eingeschaltet ist, und *die Bildschirmaufnahme* erst beim Teilen. Letzteres kann die Systemeinstellungen öffnen; erlauben Sie dies und teilen Sie erneut. Wenn Sie ablehnen, bleibt der Anruf auch ohne diese Quelle aktiv, und beim nächsten Versuch werden Sie erneut gefragt. Ein fehlgeschlagener Beitritt oder ein nicht erreichbarer Server meldet den eingegebenen Grund im selben Dialogfeld – es bleiben keine versteckten Anrufe oder hängenden Medien zurück, und die Anrufverwaltung kehrt in ihren Ausgangszustand zurück.

<a id="what-the-browser-version-cannot-do"></a>

## Was die Browserversion nicht kann

OciDeck Läuft ebenfalls vollständig innerhalb eines Browser-Tabs, ohne zugrundeliegende Anwendung. Diese Version ist nicht mit der Desktop-App auf einer Webseite vergleichbar: Ein Browser verfügt über kein Dateisystem, keine Unterprozesse und keine nativen Bibliotheken, daher sind manche Funktionen schlichtweg nicht vorhanden. Sie sind nicht irgendwo deaktiviert – es gibt keine entsprechende Einstellung.

Sie können diese Version testen, ohne etwas zu installieren: Der Herausgeber stellt sie unter <https://ocideck.librekat.nl/> bereit. Ihre Präsentation bleibt weiterhin in Ihrem Tab geöffnet, der Ursprung ist jedoch der des Herausgebers und nicht Ihr eigener. Die *Funktion „Von URL importieren“* wird auf diesem Host vom Server des Herausgebers abgerufen – siehe [die Server, die der Herausgeber verwendet,](PRIVACY.md#the-servers-the-publisher-runs) bevor Sie die Präsentation eines Clients darauf öffnen. Informationen zum Hosten desselben Pakets finden Sie in der Datei [HOSTING.md](HOSTING.md).

| Was | Im Browser |
|---|---|
| Lokale Projektordner und Sidecar-Dateien | Nicht verfügbar. Präsentationen starten im Tab-Speicher; Speichern bietet einen Download oder eine explizite Browser-Paketkopie. |
| WebDAV/Nextcloud als Präsentationsquelle | Abwesend. |
| OciServe | Öffentliche Freigabelinks und Formulareinladungen funktionieren. Um mit einem Konto auf Organisationsdateien zuzugreifen, OciDeck Die Website muss die Anmeldung unterstützen. OciServe Die |
| Ein S3-Bucket als Präsentationsquelle | Abwesend. |
| Ein Git-Repository als Präsentationsquelle | **Die Funktionen** über die REST-Schnittstelle der Forge-Plattform sind verfügbar (siehe *Git-Repository* oben): Öffnen, Speichern, Überprüfen, Zusammenführen und Versionsverwaltung sind vorhanden. Was fehlt, ist die lokale Kopie, die das eigentliche `git` Programm benötigt: keine dauerhafte Offline-Commit-Historie und keine `git grep` Möglichkeit zur Beschleunigung der plattformübergreifenden Suche. *(Korrigiert am 21.07.2026; in dieser Zeile stand „fehlend“, was dem Git-Abschnitt desselben Leitfadens widersprach.)* |
| Die Zweitbildschirm-Präsentatoransicht | Fehlend – es braucht ein echtes zweites Fenster. |
| **Wiederherstellung nach einem Unfall** | Nicht gespeicherte Änderungen werden nicht angezeigt. Es gibt keine Wiederherstellungs-Snapshots oder automatische Browserkopien; eine explizit gespeicherte Browserkopie kann unter Einstellungen → Speicher wiederhergestellt werden. Die App weist einmalig bei der ersten Bearbeitung darauf hin, und der Browser fragt vor dem Schließen eines Tabs mit nicht gespeicherten Änderungen um Bestätigung. |
| **Die Bildhälfte der Datenschutzprüfung** | Nicht anwesend. Siehe unten. |
| Bildunterschrift: Beiwagen | Fehlend – es handelt sich um Dateien neben dem Bild. |
| Die Warnung vor „fehlenden Medien“ | Nicht vorhanden — es scheint auf der Festplatte zu sein. |
| Cloud-KI | Die Blockierung erfolgte absichtlich, nicht durch den Browser. |
| Importieren einer Präsentation von einer URL | **Funktioniert**, durch dieselbe Sicherheitskontrolle wie auf dem Desktop. |
| Importieren OpenKAT Berichte | Auf Integraties sichtbar, aber **deaktiviert** – für den Ordnerimport und Server-Tokens wird der Desktop benötigt (Schlüsselbund und lokale Ordner). |
| Aufnahme vom Mikrofon | **Funktioniert** sowohl für das Mikrofon im Raum als auch für den Ton eines Browser-Tabs. Chromium Sie können die Datei teilen. Die Datei bleibt im Tab ( `mem:`) erhalten, bis Sie speichern; beim Neuladen geht sie verloren. Firefox Und Safari Tab-Audio nicht teilen. |
| Teilnahme an einem Jitsi-Treffen | **Funktioniert einwandfrei – getestet** in einem realen Zwei-Personen-Anruf mit dem veröffentlichten Paket (Vorabprüfung, Beitritt, bidirektionale Audio- und Videoübertragung, Stummschaltung, Kamera, Bildschirmfreigabe, Verlassen und erneuter Beitritt). Die Seite ermöglicht eine sichere WebSocket-Verbindung zum ausgewählten Meeting – ausschließlich Klartext an eine Loopback-Adresse – und, nach Aufforderung durch den Browser, die Freigabe von Kamera, Mikrofon und Bildschirm nur für diese Website. Der Browser kann das Serverzertifikat nicht wie die Desktop-App festlegen, daher basiert das Vertrauen in die Bereitstellung auf `https` Ihrer `wss` Serverwahl. |
| Ziehen einer Datei in das Fenster | **Funktioniert** – eine Präsentation, ein Paket, ein Bild oder eine zu importierende Präsentation. Der Browser übergibt den Inhalt der Datei anstelle eines Pfads, sodass dieselbe Inhaltsprüfung wie überall sonst gilt. *(Behoben am 21.09.2026; bis dahin weigerte sich die Sicherheitsrichtlinie der Seite, eine abgelegte Datei zurückzulesen, sodass das Ablegen keinerlei Auswirkungen hatte und auch keine Meldung ausgab.)* |
| Importieren **eines** PowerPoint, Keynote oder Impress Datei | **Funktioniert**. Die Konvertierung wird auf den von Ihnen ausgewählten Bytes ausgeführt und das Ergebnis wird in einem Tab geöffnet. |
| **Mehrere** Präsentationen gleichzeitig importieren | Fehlend. Die Warteschlange speichert jede konvertierte Präsentation als Datei in einem von Ihnen gewählten Ordner, der Browser kennt jedoch keinen solchen Ordner. Dies wird im Dialogfeld angezeigt, anstatt eine Schaltfläche anzubieten, die nicht funktioniert. |
| Exportieren, Versiegeln, Verschlüsseln von Paketen | **Die Dateien** werden als Downloads bereitgestellt. Ein Export, der aus mehreren Dateien besteht (z. B. ein redigierter Bericht mit Manifest, eine Sitzung mit einer Datei pro Folie), wird als eine einzige ZIP-Datei geliefert, da der Browser den zweiten automatischen Download in Folge abbricht. Die Formulierung ist bewusst anders: Die Browserversion spricht von „ *als Download angeboten“* anstatt von *„exportiert nach“*, da die Webseite nicht überprüfen kann, ob die Datei tatsächlich im Download-Ordner angekommen ist. |

**Die Datenschutzprüfung ist besonders wichtig.** Sie besteht aus zwei Teilen: Sie liest Ihren Text und sucht in Ihren Bildern nach erkennbaren Gesichtern. Im Browser wird jedoch nur der Textteil ausgeführt. Dieselbe Präsentation, die Desktop-Nutzer vor einem Gesicht auf Folie 4 warnt, zeigt im Browser keinerlei Bildwarnung an.

OciDeck Ich will nichts anderes behaupten: Die Liste der durchgeführten Prüfungen zeigt die Bildprüfung nicht als bestanden an, denn „Wir haben nichts gefunden“ und „Niemand hat nachgesehen“ dürfen nicht dasselbe bedeuten. Man muss die Liste aber lesen, um das zu bemerken. Falls Ihre Präsentation Fotos von Personen enthält, überprüfen Sie diese auf einem Desktop-Computer.

Beide Versionen bieten den Editor, TLP-Markierungen und die wichtigsten Exportformate. Prüfen Sie, welche Aufnahme-, Import- und Präsentationsoptionen Ihre Plattform bietet.

<a id="theming-and-language"></a>

## Thematisierung und Sprache

**Einen passenden Ort finden.** Verwenden Sie die **Suchfeld** Ganz oben im Einstellungsfenster. Geben Sie ein Wort ein, und Sie erhalten die passenden Einstellungen mit dem jeweiligen Tab und Abschnitt. Klicken Sie darauf, springt das Fenster zum entsprechenden Tab, scrollt den Abschnitt in den sichtbaren Bereich und hebt ihn kurz hervor. Die Suche passt auch **Synonyme, die nicht auf dem Bildschirm angezeigt werden** — `youtube`, `vimeo` oder `mp4` alle führen dich zu **Online-Medien**, Und `lettergrootte` zur Textgröße der Benutzeroberfläche. Sie müssen nicht wissen, wie die App ein Element nennt, um es zu finden.

- **Stilprofile** steuern die Präsentationsfarben (einschließlich Quellcode-Hintergrund, Text, Schriftart und optionaler Syntaxhervorhebung), Schriftarten, Logo und Fußzeile. Jede Farbe kann aus den Voreinstellungen ausgewählt oder als benutzerdefinierter Hexadezimalwert eingegeben werden. Die Registerkarten „Farben“ und „Logo“ zeigen das aktuell bearbeitete Profil an. Während der Bearbeitung erscheint eine Warnung unter jeder Farbe, deren Kontrast im Qualitätspanel beanstandet würde – z. B. ein weißer Titel auf weißem Titelhintergrund, wodurch die Überschrift unsichtbar würde, oder eine Dokumentüberschrift, die so blass ist, dass sie im Papier verschwindet. Die Prüfung entspricht dem Qualitätsbericht auf Präsentationsebene (gleicher Analysator und Kontrastschwellenwert): Gelb für eine Warnung und Rot für einen schwerwiegenden Fehler. Das genaue Kontrastverhältnis wird direkt angezeigt, die vollständigen Details erscheinen beim Überfahren mit der Maus. Das mitgelieferte Marp-Theme ist `assets/themes/ocideck.css` …
- **Ein Profil, drei Oberflächen.** Ein Stilprofil enthält Einstellungen dreier Art, und *Einstellungen → Stilprofil* hält diese mit einem Drei-Wege-Schalter über dem Editor strikt voneinander getrennt:
  - **Allgemein** – alles, was ein Dokument und eine Präsentation gemeinsam haben: Schriftart, Hintergrund-, Text- und Akzentfarben, Aufzählungszeichen, Checklistenfarben, Tabellenformatierung, Quellcodebereich und die Farben für die Schweregradeinstufung von Ergebnissen. Ändert man hier etwas, wird dies in beiden Darstellungsformen übernommen.
  - **Dokument** – das, was nur auf einer Seite existiert: die **Basisschriftgröße**, die **Überschriftenfarbe**, das Dokumentlogo (standardmäßig mit dem Präsentationslogo geteilt oder separat festgelegt), der Kopf- und Fußzeilentext mit ihren Bandfarben und die Seitennummerierung.
  - **Präsentation** – alles, was nur auf einer Folie vorhanden ist: Titel und Abschnittshintergründe, das Folienlogo, ein optionaler Markenstreifen in voller Breite, die Folienfußzeile, die optionale Schlussfolie und die Animationsdauer. Ein Markenstreifen gehört zum Profil, nicht zur Präsentation. Markdown Dadurch kann ein importiertes oder gemeinsam genutztes Corporate Design seine charakteristische Logohöhe und -anbindung beibehalten, ohne dass der Inhalt urheberrechtlich geschützt wird. Titelfolien können ihre Untertitel/Autorenzeile ebenfalls in diesem Streifen platzieren.

  **Eine Fußzeile für diese Präsentation.** Öffnen Sie **die Präsentationseigenschaften** und legen Sie die **Fußzeile** so fest, dass nur diese Präsentation einen eigenen Fußzeilentext erhält. OciDeck Speichert Inhalte, die als normale Marp- `footer:` Frontmatter gelten, können sie in jedem Marp-kompatiblen Editor bearbeitet werden. Bei einer Präsentation mit einem Logo in der unteren Ecke wird das Logo in die entsprechende obere Ecke verschoben, um die Fußzeile freizuhalten; ein Markenlogo in voller Breite bleibt an der im Stilprofil festgelegten Position.

  Die **Basisschriftgröße** entspricht der Größe des Fließtextes (9 bis 28 pt, standardmäßig 11 pt) – also der Seitengröße, nicht der Bildschirmgröße. Überschriften, Fußnoten und Zeitleistenkarten werden proportional dazu formatiert, sodass ein einziger Schieberegler die gesamte Typografie eines Dokuments zurücksetzt. Es handelt sich um eine Dokumenteinstellung, da nur Seiten eine feste Schriftgröße haben: Folien skalieren ihren Text auf das 16:9-Format. Die Größe wird mit dem Seitenprofil beibehalten und bleibt somit im Reader, im visuellen Editor, an der Seitenumbruchposition und beim HTML/PDF-Export erhalten. Die visuelle Ansicht rechnet die Punktgröße in CSS-Pixel (96/72) um, sodass 11 pt auf dem Bildschirm 11 pt im PDF entsprechen. Ohne diese Umrechnung wären es 11 CSS-Pixel auf dem Bildschirm und 11 pt auf Papier, und die Seite erschien ein Drittel kleiner als gedruckt.

  Die **Überschriftenfarbe** ist die Farbe, in der die Überschriften eines Dokuments dargestellt werden. Wenn sie nicht festgelegt ist, bleibt alles wie bisher: Eine Kapitelüberschrift ( `#`) folgt der Textfarbe, eine Unterüberschrift ( `##` und darunter) der Akzentfarbe. Ist sie festgelegt, wird jede Überschriftenebene in dieser Farbe dargestellt – ein Anwendungsfall ist beispielsweise ein Bericht mit ruhigem, dunklem Fließtext und Überschriften in der Hausfarbe, was durch „Text“ und „Akzent“ allein nicht ausgedrückt werden kann: Wird der Fließtext abgedunkelt, entsteht ein Grau `#` über einer farbigen Überschrift `##`. Wählt man eine Überschriftenfarbe, die im Papier verschwindet, oder einen Textbereich, der im Bereich verschwindet, erscheint hier dieselbe Warnung zum Kontrast wie unter den gemeinsamen Farben – diese Farbpaare kommen auf einer Folie nicht vor, daher wären sie auch sonst nicht aufgefallen. Der Hintergrund des Bereichs birgt eine eigene Warnung für ein drittes Farbpaar: Ein Link im Kopf- oder Fußtext wird in der **Akzentfarbe** gezeichnet, die von einem dunklen Bereich verdeckt werden kann, selbst wenn die Akzentfarbe auf dem Papier perfekt lesbar ist.

  **Lokale Schriftarten und Logoplatzierung.** In jedem Stilprofil können Sie eine installierte lokale Schriftfamilie für den Fließtext und die Dokumentüberschriften festlegen. Ein bevorzugter Schriftname kann separat angegeben werden, welche Schriftfamilie beim Export zuerst verwendet werden soll. Gemeinsam genutzte Stildateien enthalten Schriftfamiliennamen als Text. In den Dokument- und Präsentationseinstellungen können Sie die Logoposition unabhängig auswählen, einschließlich „ **Oben zentriert“**. In den Präsentationseinstellungen können Sie das Logo außerdem auf die erste und letzte Folie beschränken und einen Rahmen mit einer abgerundeten Ecke zeichnen.

  Jedes Feld befindet sich auf genau einer Oberfläche. Die aktuell angezeigte Einstellung gibt daher immer an, auf welcher Oberfläche es sich befindet. Die Zeile unter dem Schalter wiederholt dies in Worten, und die Vorschau neben dem Editor zeigt ausschließlich diese Oberfläche an – die gemeinsame Vorschau ist eine Seite *ohne* Kopf- und Fußzeilen, da diese zur Dokumentoberfläche gehören. Wenn Sie über die Einstellungssuche oder eine Kontrastwarnung im Qualitätspanel auf die entsprechende Oberfläche zugreifen, wird diese geöffnet.
- **Teilen eines Style-Profils.** Neben dem Profilnamen befinden sich die Schaltflächen „ **Exportieren“** und „ **Importieren“**. Mit „Exportieren“ wird das bearbeitete Profil in eine `.ocideckstyle` Datei geschrieben (in der Webversion wird es heruntergeladen). So lässt sich ein Corporate Design an Kollegen weitergeben oder in einem Repository speichern, ohne dass eine Präsentation erforderlich ist. Mit „Importieren“ wird diese Datei wieder eingelesen, als neues Profil hinzugefügt und ausgewählt. Ein vorhandener Name wird dabei nicht überschrieben, sondern erhält einen eindeutigen Namen. Ein **benutzerdefiniertes Logo und ein benutzerdefinierter Markenstreifen werden in die Datei übernommen**, sodass das Profil vollständig ist. Lokale Pfade werden bewusst weggelassen. Integrierte Logos dienen lediglich als Referenz. In der Webversion können Sie ein benutzerdefiniertes Logo auswählen, anzeigen, ersetzen und entfernen. Es wird als `mem:` Ressource im Browserspeicher gehalten und ist daher – wie ein wiederhergestelltes Logo – nur bis zum Neuladen der Seite sichtbar (es gibt keine dauerhafte Dateispeicherung im Browser). Alle anderen Elemente des Profils bleiben erhalten. Ungültige Profildateien werden mit einer entsprechenden Begründung abgelehnt.
- **Das Erscheinungsbild der App** (dunkle Benutzeroberfläche, Akzent- und Panelfarben sowie die **Schriftart** – Roboto, Inter, Lora oder EB Garamond, alle im Paket enthalten, sodass die Auswahl auch in der Webversion erhalten bleibt) lässt sich in den Einstellungen konfigurieren. Erstellen Sie ein benutzerdefiniertes App-Design (die integrierten Designs sind schreibgeschützt), um diese anzupassen.
- **Cockpit-Darstellung und Farbschemata** werden im **Cockpit-** Tab verwaltet. **Die authentische Cockpit-** Darstellung ist standardmäßig aktiviert; **die klassische** Darstellung behält die bisherigen Instrumente im Kartenstil bei. Das Farbschema legt separat fest: *Gut* (grün), *Warnung* (gelb), *Kritisch* (rot) und *Zu niedrig/Kalt* (blau, unterhalb des unteren Messbereichs), sowie den künstlichen Horizont ( *Himmel* blau, *Boden* braun). Das integrierte *Standard-* Schema behält die ursprünglichen Farben bei. Sie können eine Kopie erstellen, um eigene Varianten anzulegen und zu benennen. Beide Optionen gelten für jede Cockpit-Folie – im Editor, im Presenter und beim Export – und sind App-Einstellungen, keine in der `.md` Datei gespeicherten Felder. Informationen zu den Instrumenten und der Einschaltsequenz finden Sie unter [Cockpit-Dashboards.](#cockpit-dashboards)
- Wählen Sie die Sprache der Benutzeroberfläche unter **Einstellungen → Allgemein → Sprache**. Die [Bedienungsanleitung](USER_HANDBOOK.md) ist in jeder Sprache der Benutzeroberfläche verfügbar.

### Rijkshuisstijl

Wählen Sie **Rijkshuisstijl** bei den Stilen für Ihre Präsentation oder Ihr Dokument. Wenn der Stil fehlt, öffnen Sie **Einstellungen → Stile**, wählen Sie die Karte **Rijkshuisstijl** und speichern Sie. Die Folien haben einen Rahmen mit einer abgerundeten Ecke. Das Profil verwendet anfangs das Blau des Regierungsbands (`#154273`) als Akzentfarbe und Weiß als Hintergrund. Andere Farben können Sie im Profil auswählen. Fügen Sie das Logo Ihrer Organisation hinzu, wenn Sie es verwenden dürfen. OciDeck platziert es mittig am oberen Rand der ersten und letzten Folie sowie in der Dokumentkopfzeile in der Leseansicht, in HTML und in PDF. Verwenden Sie für ein Logo mit Wortmarke eine transparente Fläche, auf der das Band horizontal zentriert ist. [Präsentationsrichtlinien](https://www.rijkshuisstijl.nl/publiek/modules/product/DigitalStyleGuide/default/index.aspx?ItemId=10746)

Die Vorschau verwendet standardmäßig Verdana. Beim Export für Marp, HTML, Word und LibreOffice ist `RijksoverheidSansText` die bevorzugte Schrift für Fließtext. Für Dokumentüberschriften in HTML, Word und LibreOffice gilt `RijksoverheidSansHeading`. Nach der Installation der entsprechenden Schriften können Sie diese Namen oder `RijksoverheidSerif` in die lokalen Schriftartfelder des Stileditors der Desktop-App eintragen. Ändern Sie die bevorzugte Schriftfamilie, wenn Sie für den Export eine andere Schrift verwenden möchten. Für PDF-Dokumente verwendet OciDeck seine eingebetteten Schriften mit oder ohne Serifen.

`RijksoverheidSansText` und `RijksoverheidSansHeading` gehören zur älteren Schriftfamilie. Die aktuellen Richtlinien empfehlen die variable Rijksoverheid Sans für allgemeine Gestaltungsaufgaben. Das Profil enthält Farben und Layout. Fügen Sie die Regierungsschriften und das Logo hinzu, deren Verwendung Ihnen gestattet ist. [Typografierichtlinien](https://www.rijkshuisstijl.nl/publiek/modules/product/DigitalStyleGuide/default/index.aspx?ItemId=10512) · [Nutzungsrechte](https://www.rijkshuisstijl.nl/publiek/modules/product/DigitalStyleGuide/default/index.aspx?ItemId=6756)
