# OciDeck — Používateľská príručka

> **Stichting LibreKAT** · 2026-11-30

V OciDecku môžete vytvárať prezentácie a dokumenty. Začnite v prehliadači alebo si nainštalujte aplikáciu na prácu s miestnymi priečinkami projektov.

## Otvorenie alebo inštalácia OciDecku

### Prehliadač

[Otvorte OciDeck v prehliadači](https://ocideck.librekat.nl/). Inštalácia nie je potrebná. Pred zatvorením karty si stiahnite svoju prácu. Voliteľná kópia prezentácie v prehliadači môže zmiznúť po vymazaní údajov lokality.

### Windows

1. Stiahnite inštalátor Windows x64 `ocideck-windows-x64-setup-<version>.exe` zo stránky [vydaní OciDecku](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Spustite inštalátor a otvorte OciDeck z ponuky Štart. Bez oprávnení správcu vyberte inštaláciu pre svoj účet. Ak SmartScreen upozorní na nepodpísaný súbor, overte stiahnutý súbor podľa poznámok k vydaniu. Ak pravidlá blokujú inštaláciu, obráťte sa na správcu.
3. Pri aktualizácii ukončite OciDeck a spustite nový inštalátor. Môžete tiež rozbaliť prenosný ZIP a otvoriť `OciDeck/ocideck.exe`.

### macOS

1. Stiahnite ZIP pre macOS zo stránky [vydaní OciDecku](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Aplikácia je podpísaná a overená spoločnosťou Apple. Vyžaduje macOS 12 alebo novší a podporuje Apple Silicon aj Intel.
2. Rozbaľte ZIP, presuňte `OciDeck.app` do priečinka Aplikácie a spustite ju. Pri aktualizácii ukončite aplikáciu a nahraďte ju novou kópiou.
3. Na Apple Silicon môžete použiť aj [repozitár Homebrew pre OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Vyberte 64-bitový balík x86 zo stránky [vydaní OciDecku](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu alebo Linux Mint.** Nainštalujte `.deb` správcom balíkov. Pre Debian 13 použite samostatný archív.
- **Fedora alebo openSUSE.** Nainštalujte `.rpm` správcom balíkov.
- **Iné distribúcie.** Nastavte súbor AppImage ako spustiteľný a otvorte ho. Postup pre Flatpak a prenosný archív je v poznámkach k vydaniu.
- Pri aktualizácii nainštalujte nový balík alebo vymeňte prenosný súbor. Prácu ukladajte mimo priečinka aplikácie.

## Vytvorenie alebo otvorenie prezentácie či dokumentu

1. Na uvítacej obrazovke vyberte **Nová prezentácia** alebo **Nový dokument**. Cez **Otvoriť...** vyberte súbor Markdown (`.md`) alebo balík OciDeck (`.ocideck`).
2. Pridajte snímku a vyberte typ, napríklad nadpis, zoznam alebo obrázok. Dokument píšte vo vizuálnom editore alebo upravte zdroj Markdown.
3. Uložte pomocou `Ctrl+S` vo Windows a Linuxe alebo `Cmd+S` na Macu. V prehliadači si ponechajte stiahnutý súbor. V počítači uchovajte celý priečinok projektu s médiami.

## Prezentovanie, export a zdieľanie

- Vyberte **Prezentovanie**, pohybujte sa šípkami a skončite klávesom `Esc`. V Linuxe s Waylandom prezentujte v aktuálnom okne. Na ďalšej obrazovke otvorte offline export HTML v jej prehliadači.
- Vyberte **Exportovať**. PDF zachová rozloženie, HTML otvoríte v prehliadači a `.ocideck` odovzdá upraviteľnú prácu s médiami.
- Prezrite výsledky kontroly súkromia a presnú kópiu, ktorú chcete zdieľať. Pri exporte so skrytými údajmi zostanú pôvodné údaje v zdroji. Prehliadač kontroluje text. Fotografie osôb skontrolujte sami.
- Ak vaša organizácia používa OciServe, otvorte jej súbory z uvítacej obrazovky. Pri pozvánkach a odkazoch na zdieľanie použite doručené pokyny.

## Jednoduchšie používanie OciDecku

- Otvorte **Nastavenia**, potom **Všeobecné**, kde môžete zvoliť jazyk a zväčšiť text rozhrania až na 200 %.
- V príručke použite vyhľadávanie slov a tlačidlá na zmenu veľkosti textu.
- K obrázkom pridajte výstižný alternatívny text. Pri exporte do HTML vyberte textovú alternatívu pre asistenčné technológie a skontrolujte súbor.

## Ďalšia pomoc

- [Klávesové skratky](SHORTCUTS.md)
- [Funkcie a obmedzenia prístupnosti](ACCESSIBILITY.md)
- [Riešenie bežných problémov](TROUBLESHOOTING_GUIDE.md)
- [Nastavenie nahrávania a prepisu](TRANSCRIPTION_SETUP.md)
- [Podrobný prehľad funkcií v angličtine a holandčine](USER_GUIDE.md)
