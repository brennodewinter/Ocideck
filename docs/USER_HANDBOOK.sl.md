# OciDeck — Uporabniški priročnik

> **Stichting LibreKAT** · 2026-11-30

Z OciDeckom ustvarjajte predstavitve in dokumente. Začnite v brskalniku ali namestite aplikacijo za delo z lokalnimi mapami projektov.

## Odpiranje ali namestitev OciDecka

### Brskalnik

[Odprite OciDeck v brskalniku](https://ocideck.librekat.nl/). Namestitev ni potrebna. Preden zaprete zavihek, prenesite svoje delo. Izbirna kopija predstavitve v brskalniku lahko izgine, če izbrišete podatke spletnega mesta.

### Windows

1. Prenesite namestitveni program za Windows x64 `ocideck-windows-x64-setup-<version>.exe` s strani [izdaj OciDecka](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Zaženite namestitev in odprite OciDeck iz menija Start. Brez skrbniških pravic izberite namestitev za svoj račun. Če SmartScreen opozori, da datoteka ni podpisana, upoštevajte navodila za preverjanje v opombah ob izdaji. Če pravilnik preprečuje namestitev, se obrnite na skrbnika.
3. Za posodobitev zaprite OciDeck in zaženite nov namestitveni program. Lahko tudi razširite prenosni ZIP in odprete `OciDeck/ocideck.exe`.

### macOS

1. Prenesite ZIP za macOS s strani [izdaj OciDecka](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Aplikacija je podpisana in overjena pri Applu. Zahteva macOS 12 ali novejši in podpira Apple Silicon ter Intel.
2. Razširite ZIP, premaknite `OciDeck.app` v mapo Aplikacije in jo odprite. Za posodobitev aplikacijo zaprite in jo zamenjajte z novo kopijo.
3. Na Apple Silicon lahko uporabite tudi [vir Homebrew za OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Izberite 64-bitni paket x86 s strani [izdaj OciDecka](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu ali Linux Mint.** Namestite `.deb` z upravljalnikom paketov. Za Debian 13 uporabite ločeni arhiv.
- **Fedora ali openSUSE.** Namestite `.rpm` z upravljalnikom paketov.
- **Druge distribucije.** Datoteki AppImage dovolite izvajanje in jo odprite. Navodila za Flatpak in prenosni arhiv so v opombah ob izdaji.
- Za posodobitev namestite novi paket ali zamenjajte prenosno datoteko. Svoje delo hranite zunaj mape aplikacije.

## Ustvarjanje ali odpiranje predstavitve ali dokumenta

1. Na začetnem zaslonu izberite **Nova predstavitev** ali **Nov dokument**. Z možnostjo **Odpri ...** odprite datoteko Markdown (`.md`) ali paket OciDeck (`.ocideck`).
2. Dodajte diapozitiv in izberite vrsto, na primer naslov, seznam ali sliko. Dokument lahko pišete v vizualnem urejevalniku ali urejate izvorno besedilo Markdown.
3. Shranite z `Ctrl+S` v Windows in Linuxu ali z `Cmd+S` na Macu. V brskalniku obdržite preneseno datoteko. V računalniku hranite celotno mapo projekta z medijskimi datotekami.

## Predstavitev, izvoz ali deljenje

- Izberite **Predstavljanje**, premikajte se s puščicami in končajte z `Esc`. V Linuxu z Waylandom predstavite v trenutnem oknu. Za drug zaslon tam v brskalniku odprite izvoz HTML, ki deluje brez povezave.
- Izberite **Izvozi**. PDF je za nespremenljivo postavitev, HTML za brskalnik, `.ocideck` pa za delo z mediji, ki ga je mogoče urejati.
- Preglejte rezultate preverjanja zasebnosti in kopijo, ki jo boste delili. Pri izvozu s skritimi podatki izvirniki ostanejo v viru. Brskalnik preverja besedilo. Fotografije ljudi preverite sami.
- Če vaša organizacija uporablja OciServe, odprite njene datoteke na začetnem zaslonu. Pri vabilih in povezavah za deljenje sledite prejetim navodilom.

## Enostavnejša uporaba OciDecka

- Odprite **Nastavitve**, nato **Splošno**, da izberete jezik in povečate besedilo vmesnika do 200 %.
- V priročniku uporabite gumb za iskanje in gumbe za velikost besedila.
- Slikam dodajte smiselno nadomestno besedilo. Za podporne tehnologije pri izvozu HTML izberite besedilno alternativo in preverite datoteko.

## Dodatna pomoč

- [Bližnjice na tipkovnici](SHORTCUTS.md)
- [Možnosti in omejitve dostopnosti](ACCESSIBILITY.md)
- [Reševanje pogostih težav](TROUBLESHOOTING_GUIDE.md)
- [Nastavitev snemanja in prepisovanja](TRANSCRIPTION_SETUP.md)
- [Podroben opis funkcij v angleščini in nizozemščini](USER_GUIDE.md)
