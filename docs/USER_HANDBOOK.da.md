# OciDeck — Brugervejledning

> **Stichting LibreKAT** · 2026-11-30

Brug OciDeck til at lave præsentationer og dokumenter. Start i browseren, eller installér programmet for at arbejde med lokale projektmapper.

## Åbn eller installér OciDeck

### Browser

[Åbn OciDeck i browseren](https://ocideck.librekat.nl/). Du behøver ikke installere noget. Download dit arbejde, før du lukker fanen. En præsentationskopi i browseren er valgfri og kan forsvinde, hvis du rydder webstedets data.

### Windows

1. Hent Windows x64-installationsprogrammet `ocideck-windows-x64-setup-<version>.exe` fra [udgivelserne af OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Kør installationsprogrammet, og åbn OciDeck fra startmenuen. Uden administratorrettigheder vælger du installation for din egen bruger. Hvis SmartScreen advarer om manglende signatur, følger du kontroltrinnene i udgivelsesnoterne. Kontakt administratoren, hvis en politik blokerer installationen.
3. Luk OciDeck og kør det nye installationsprogram for at opdatere. Du kan også pakke den portable ZIP-fil ud og åbne `OciDeck/ocideck.exe`.

### macOS

1. Hent macOS-ZIP-filen fra [udgivelserne af OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Programmet er underskrevet og notariseret. Det kræver macOS 12 eller nyere og understøtter Apple Silicon og Intel.
2. Pak ZIP-filen ud, flyt `OciDeck.app` til Programmer, og åbn programmet. Afslut og erstat programmet ved opdatering.
3. På Apple Silicon kan du også bruge [OciDecks Homebrew-tap](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Vælg en 64-bit x86-pakke fra [udgivelserne af OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu eller Linux Mint.** Installér `.deb` med pakkehåndteringen. Brug det særskilte arkiv til Debian 13.
- **Fedora eller openSUSE.** Installér `.rpm` med pakkehåndteringen.
- **Andre distributioner.** Gør AppImage-filen kørbar, og åbn den. Se udgivelsesnoterne for Flatpak og det portable arkiv.
- Installér den nye pakke eller erstat den portable fil ved opdatering. Gem dit arbejde uden for programmappen.

## Opret eller åbn en præsentation eller et dokument

1. Vælg **Ny præsentation** eller **Nyt dokument** på velkomstsiden. Brug **Åbn...** til en Markdown-fil (`.md`) eller en OciDeck-pakke (`.ocideck`).
2. Tilføj et dias og vælg en type, f.eks. titel, liste eller billede. Skriv dokumenter i den visuelle editor, eller redigér Markdown-kilden.
3. Gem med `Ctrl+S` på Windows og Linux eller `Cmd+S` på Mac. Behold den downloadede fil i browseren. Behold hele projektmappen med mediefilerne på computeren.

## Præsentér, eksportér eller del

- Vælg **Præsenterer**, brug piletasterne, og afslut med `Esc`. På Linux med Wayland præsenterer du i det aktuelle vindue. Til en separat skærm kan du åbne den offline HTML-eksport i browseren på den skærm.
- Vælg **Eksportér**. Brug PDF til fast layout, HTML til en browser eller `.ocideck` til redigerbart arbejde med mediefiler.
- Gennemgå privatlivskontrollen og den kopi, du vil dele. Ved eksport med udeladte oplysninger bevarer kilden originalen. Browseren kontrollerer tekst, så tjek selv billeder af personer.
- Hvis din organisation bruger OciServe, kan du åbne dens filer fra velkomstsiden. Følg de medfølgende instruktioner til invitationer og delingslinks.

## Gør OciDeck lettere at bruge

- Åbn **Indstillinger**, derefter **Generelt**, for at vælge sprog og forstørre grænsefladeteksten op til 200 %.
- Brug søgeknappen i vejledningen til at finde et ord og knapperne til at ændre tekststørrelsen.
- Giv billeder en meningsfuld alternativ tekst. Vælg tekstalternativet ved HTML-eksport til brug med hjælpemidler, og kontrollér resultatet.

## Find mere hjælp

- [Tastaturgenveje](SHORTCUTS.md)
- [Tilgængelighed og begrænsninger](ACCESSIBILITY.md)
- [Løs almindelige problemer](TROUBLESHOOTING_GUIDE.md)
- [Opsæt optagelse og transskription](TRANSCRIPTION_SETUP.md)
- [Detaljeret opslagsværk på engelsk og nederlandsk](USER_GUIDE.md)
