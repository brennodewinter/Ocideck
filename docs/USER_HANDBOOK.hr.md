# OciDeck — Korisnički priručnik

> **Stichting LibreKAT** · 2026-11-30

U OciDecku izradite prezentacije i dokumente. Počnite u pregledniku ili instalirajte aplikaciju za rad s lokalnim mapama projekata.

## Otvaranje ili instaliranje OciDecka

### Preglednik

[Otvorite OciDeck u pregledniku](https://ocideck.librekat.nl/). Ne morate ništa instalirati. Preuzmite svoj rad prije zatvaranja kartice. Neobavezna kopija prezentacije u pregledniku može nestati ako izbrišete podatke web-mjesta.

### Windows

1. Preuzmite instalacijski program za Windows x64 `ocideck-windows-x64-setup-<version>.exe` sa stranice [izdanja OciDecka](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Pokrenite ga i otvorite OciDeck s izbornika Start. Bez administratorskih prava odaberite instalaciju za svoj račun. Ako SmartScreen upozori na nepotpisanu datoteku, provjerite preuzimanje prema napomenama o izdanju. Ako pravila blokiraju instalaciju, obratite se administratoru.
3. Za ažuriranje zatvorite OciDeck i pokrenite novi instalacijski program. Možete i raspakirati prijenosni ZIP te otvoriti `OciDeck/ocideck.exe`.

### macOS

1. Preuzmite ZIP za macOS sa stranice [izdanja OciDecka](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Aplikacija ima potpis i Appleovu ovjeru. Traži macOS 12 ili noviji te podržava Apple Silicon i Intel.
2. Raspakirajte ZIP, premjestite `OciDeck.app` u mapu Aplikacije i otvorite je. Za ažuriranje zatvorite aplikaciju i zamijenite je novom kopijom.
3. Na Apple Siliconu možete koristiti i [Homebrew repozitorij za OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Odaberite 64-bitni paket x86 sa stranice [izdanja OciDecka](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu ili Linux Mint.** Instalirajte `.deb` upraviteljem paketa. Za Debian 13 koristite zasebnu arhivu.
- **Fedora ili openSUSE.** Instalirajte `.rpm` upraviteljem paketa.
- **Druge distribucije.** Omogućite izvršavanje datoteke AppImage pa je otvorite. Upute za Flatpak i prijenosnu arhivu nalaze se u napomenama o izdanju.
- Za ažuriranje instalirajte novi paket ili zamijenite prijenosnu datoteku. Rad čuvajte izvan mape aplikacije.

## Izrada ili otvaranje prezentacije ili dokumenta

1. Na početnom zaslonu odaberite **Nova prezentacija** ili **Novi dokument**. Odaberite **Otvori...** za datoteku Markdown (`.md`) ili paket OciDeck (`.ocideck`).
2. Dodajte slajd i odaberite njegovu vrstu, primjerice naslov, popis ili sliku. Dokument pišite u vizualnom uređivaču ili uredite izvorni Markdown.
3. Spremite pomoću `Ctrl+S` u Windowsu i Linuxu ili `Cmd+S` na Macu. U pregledniku sačuvajte preuzetu datoteku. Na računalu držite cijelu mapu projekta zajedno s medijima.

## Prezentiranje, izvoz ili dijeljenje

- Odaberite **Prezentiranje**, krećite se strelicama i izađite tipkom `Esc`. Na Linuxu s Waylandom prezentirajte u trenutačnom prozoru. Za drugi zaslon otvorite HTML izvoz koji radi bez veze u pregledniku na tom zaslonu.
- Odaberite **Izvoz**. Koristite PDF za fiksni izgled, HTML za preglednik ili `.ocideck` za rad koji se može uređivati zajedno s medijima.
- Pregledajte rezultate provjere privatnosti i točnu kopiju koju ćete dijeliti. Pri izvozu sa skrivenim podacima izvornik ih zadržava. Preglednik provjerava tekst. Fotografije osoba provjerite sami.
- Ako vaša organizacija koristi OciServe, otvorite njezine datoteke s početnog zaslona. Za pozivnice i poveznice za dijeljenje slijedite priložene upute.

## Jednostavnija upotreba OciDecka

- Otvorite **Postavke**, zatim **Općenito**, kako biste odabrali jezik i povećali tekst sučelja do 200 %.
- U priručniku upotrijebite gumb za pretraživanje i gumbe za veličinu teksta.
- Slikama dodajte smislen alternativni tekst. Za čitanje s pomoćnim tehnologijama odaberite tekstualnu alternativu pri izvozu HTML-a i provjerite datoteku.

## Dodatna pomoć

- [Tipkovni prečaci](SHORTCUTS.md)
- [Mogućnosti i ograničenja pristupačnosti](ACCESSIBILITY.md)
- [Rješavanje čestih problema](TROUBLESHOOTING_GUIDE.md)
- [Postavljanje snimanja i transkripcije](TRANSCRIPTION_SETUP.md)
- [Podroban pregled funkcija na engleskom i nizozemskom](USER_GUIDE.md)
