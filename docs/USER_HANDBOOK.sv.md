# OciDeck — Användarhandbok

> **Stichting LibreKAT** · 2026-11-30

Skapa presentationer och dokument med OciDeck. Börja i webbläsaren eller installera datorappen för att arbeta med lokala projektmappar.

## Öppna eller installera OciDeck

### Webbläsare

[Öppna OciDeck i webbläsaren](https://ocideck.librekat.nl/). Du behöver inte installera något. Ladda ned arbetet innan du stänger fliken. Du kan även spara en presentationskopia i webbläsaren, men den kan försvinna om du rensar webbplatsdata.

### Windows

1. Hämta installationsprogrammet för Windows x64, `ocideck-windows-x64-setup-<version>.exe`, från [OciDecks utgåvor](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Kör det och starta OciDeck från Start-menyn. Välj installation för ditt eget konto om du saknar administratörsbehörighet. Om SmartScreen varnar för att filen är osignerad, följ kontrollstegen i versionsinformationen. Kontakta administratören om en policy blockerar installationen.
3. Stäng OciDeck och kör det nya installationsprogrammet för att uppdatera. Du kan också packa upp den portabla ZIP-filen och öppna `OciDeck/ocideck.exe`.

### macOS

1. Hämta ZIP-filen för macOS från [OciDecks utgåvor](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Appen är signerad och notariserad. Den kräver macOS 12 eller senare och stöder Apple Silicon och Intel.
2. Packa upp ZIP-filen, flytta `OciDeck.app` till Program och öppna appen. Avsluta och ersätt appen vid en uppdatering.
3. På Apple Silicon kan du även använda [OciDecks Homebrew-källa](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Välj ett x86-paket för 64 bitar från [OciDecks utgåvor](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu eller Linux Mint.** Installera `.deb` med pakethanteraren. Använd det särskilda arkivet för Debian 13.
- **Fedora eller openSUSE.** Installera `.rpm` med pakethanteraren.
- **Andra distributioner.** Gör AppImage-filen körbar och öppna den. Versionsinformationen beskriver Flatpak och det portabla arkivet.
- Installera det nya paketet eller ersätt den portabla filen vid uppdatering. Förvara arbetet utanför appens mapp.

## Skapa eller öppna en presentation eller ett dokument

1. Välj **Ny presentation** eller **Nytt dokument** på välkomstskärmen. Använd **Öppna...** för en Markdown-fil (`.md`) eller ett OciDeck-paket (`.ocideck`).
2. Lägg till en bild i presentationen och välj en typ, till exempel titel, lista eller bild. Skriv dokument i den visuella redigeraren eller redigera Markdown-källan.
3. Spara med `Ctrl+S` i Windows och Linux eller `Cmd+S` på Mac. Behåll den nedladdade filen i webbläsaren. På datorn håller du ihop hela projektmappen och dess mediefiler.

## Presentera, exportera eller dela

- Välj **Presenterar**, bläddra med piltangenterna och avsluta med `Esc`. I Linux med Wayland använder du aktuellt fönster. För en separat skärm öppnar du HTML-exporten för offlinebruk i en webbläsare där.
- Välj **Exportera**. Använd PDF för fast layout, HTML för en webbläsare eller `.ocideck` för redigerbart arbete med mediefiler.
- Granska integritetskontrollen och filen du ska dela. Vid export med borttagna uppgifter finns originalen kvar i källan. Webbläsarkontrollen läser text. Kontrollera själv foton av personer.
- Om din organisation använder OciServe kan du öppna dess filer från välkomstskärmen. Följ instruktionerna för inbjudningar och delningslänkar.

## Gör OciDeck lättare att använda

- Under **Inställningar**, **Allmänt** kan du välja språk och förstora gränssnittstexten upp till 200 %.
- Använd sökknappen i handboken för att hitta ett ord och textstorleksknapparna för att ändra lässtorleken.
- Skriv meningsfulla alternativtexter till bilder. Välj textalternativet vid HTML-export för användare av hjälpmedel och kontrollera filen.

## Hitta mer hjälp

- [Kortkommandon](SHORTCUTS.md)
- [Tillgänglighetsfunktioner och begränsningar](ACCESSIBILITY.md)
- [Lös vanliga problem](TROUBLESHOOTING_GUIDE.md)
- [Ställ in inspelning och transkribering](TRANSCRIPTION_SETUP.md)
- [Detaljerad referens på engelska och nederländska](USER_GUIDE.md)
