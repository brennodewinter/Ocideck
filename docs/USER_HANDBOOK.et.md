# OciDeck — Kasutusjuhend

> **Stichting LibreKAT** · 2026-11-30

OciDeckiga saad luua esitlusi ja dokumente. Alusta brauseris või paigalda rakendus, et töötada kohalike projektikaustadega.

## OciDecki avamine või paigaldamine

### Brauser

[Ava OciDeck brauseris](https://ocideck.librekat.nl/). Midagi pole vaja paigaldada. Laadi töö alla enne vahekaardi sulgemist. Esitluse koopia brauseris on valikuline ja võib saidiandmete kustutamisel kaduda.

### Windows

1. Laadi Windows x64 paigaldusprogramm `ocideck-windows-x64-setup-<version>.exe` alla [OciDecki väljalasete lehelt](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Käivita paigaldusprogramm ja ava OciDeck menüüst Start. Kui sul pole administraatoriõigusi, paigalda rakendus oma kasutajakontole. Kui SmartScreen hoiatab allkirjastamata faili eest, järgi väljalaskemärkuste kontrollijuhiseid. Kui reeglid paigalduse blokeerivad, pöördu administraatori poole.
3. Uuendamiseks sulge OciDeck ja käivita uus paigaldusprogramm. Võid ka kaasaskantava ZIP-faili lahti pakkida ja avada `OciDeck/ocideck.exe`.

### macOS

1. Laadi macOS-i ZIP alla [OciDecki väljalasete lehelt](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Rakendus on allkirjastatud ja Apple'i notariseeritud. See vajab macOS 12 või uuemat ning töötab Apple Siliconi ja Inteliga.
2. Paki ZIP lahti, tõsta `OciDeck.app` rakenduste kausta ning ava see. Uuendamiseks sulge ja asenda rakendus.
3. Apple Siliconil võid kasutada ka [OciDecki Homebrew hoidlat](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Vali [OciDecki väljalasete lehelt](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) 64-bitine x86 pakett.

- **Debian 13, Ubuntu või Linux Mint.** Paigalda `.deb` paketihalduriga. Debian 13 jaoks kasuta eraldi arhiivi.
- **Fedora või openSUSE.** Paigalda `.rpm` paketihalduriga.
- **Muud distributsioonid.** Anna AppImage-failile käivitusõigus ja ava see. Flatpaki ja kaasaskantava arhiivi juhised on väljalaskemärkustes.
- Uuendamiseks paigalda uus pakett või asenda kaasaskantav fail. Hoia tööd väljaspool rakenduse kausta.

## Esitluse või dokumendi loomine või avamine

1. Vali avakuval **Uus esitlus** või **Uus dokument**. Markdowni faili (`.md`) või OciDecki paketi (`.ocideck`) avamiseks vali **Ava...**.
2. Lisa esitlusele slaid ja vali selle tüüp, näiteks pealkiri, loend või pilt. Dokumenti saad kirjutada visuaalredaktoris või muuta Markdowni lähtekoodi.
3. Salvesta Windowsis ja Linuxis klahvidega `Ctrl+S` ning Macil klahvidega `Cmd+S`. Brauseris säilita allalaaditud fail. Arvutis hoia kogu projektikaust ja selle meediafailid koos.

## Esitamine, eksportimine või jagamine

- Vali **Esitamine**, liigu nooleklahvidega ja lõpeta klahviga `Esc`. Waylandiga Linuxis esita praeguses aknas. Teisel ekraanil näitamiseks ava võrguühenduseta HTML-eksport selle ekraani brauseris.
- Vali **Ekspordi**. PDF säilitab paigutuse, HTML avaneb brauseris ja `.ocideck` jagab muudetavat tööd koos meediaga.
- Vaata üle privaatsuskontroll ja jagatav fail. Varjatud andmetega eksport jätab originaalandmed lähtefaili. Brauser kontrollib teksti, inimeste fotod vaata ise üle.
- Kui su organisatsioon kasutab OciServe'i, ava failid avakuvalt. Kutsete ja jagamislinkide puhul järgi nendega saadud juhiseid.

## OciDecki kasutamise hõlbustamine

- Ava **Seaded**, seejärel **Üldine**. Seal saad valida keele ja suurendada kasutajaliidese teksti kuni 200%-ni.
- Juhendis otsi sõna otsingunupuga ja muuda lugemissuurust tekstisuuruse nuppudega.
- Lisa piltidele sisukas asendustekst. Abitehnoloogia jaoks vali HTML-eksportimisel tekstialternatiiv ja kontrolli faili.

## Rohkem abi

- [Kiirklahvid](SHORTCUTS.md)
- [Ligipääsetavus ja selle piirangud](ACCESSIBILITY.md)
- [Levinud probleemide lahendamine](TROUBLESHOOTING_GUIDE.md)
- [Salvestamise ja transkribeerimise seadistamine](TRANSCRIPTION_SETUP.md)
- [Põhjalik teatmik inglise ja hollandi keeles](USER_GUIDE.md)
