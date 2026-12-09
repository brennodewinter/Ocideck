# OciDeck — Uživatelská příručka

> **Stichting LibreKAT** · 2026-11-30

V OciDecku můžete vytvářet prezentace i dokumenty. Začněte v prohlížeči nebo si nainstalujte aplikaci pro práci s místními složkami projektů.

## Otevření nebo instalace OciDecku

### Prohlížeč

[Otevřete OciDeck v prohlížeči](https://ocideck.librekat.nl/). Instalace není potřeba. Před zavřením karty si stáhněte svou práci. Volitelná kopie prezentace v prohlížeči může zmizet, pokud smažete data webu.

### Windows

1. Stáhněte instalační program pro Windows x64 `ocideck-windows-x64-setup-<version>.exe` ze stránky [vydání OciDecku](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Spusťte instalátor a otevřete OciDeck z nabídky Start. Nemáte-li oprávnění správce, zvolte instalaci pro svůj účet. Pokud SmartScreen upozorní na chybějící podpis, ověřte soubor podle poznámek k vydání. Pokud pravidla instalaci blokují, obraťte se na správce.
3. Chcete-li aktualizovat, zavřete OciDeck a spusťte nový instalátor. Případně rozbalte přenosný ZIP a otevřete `OciDeck/ocideck.exe`.

### macOS

1. Stáhněte ZIP pro macOS ze stránky [vydání OciDecku](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Aplikace je podepsaná a ověřená společností Apple. Vyžaduje macOS 12 nebo novější a podporuje Apple Silicon i Intel.
2. Rozbalte ZIP, přesuňte `OciDeck.app` do složky Aplikace a spusťte ji. Při aktualizaci aplikaci ukončete a nahraďte novou kopií.
3. Na Apple Silicon můžete použít také [repozitář Homebrew pro OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Vyberte 64bitový balíček x86 ze stránky [vydání OciDecku](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu nebo Linux Mint.** Nainstalujte `.deb` pomocí správce balíčků. Pro Debian 13 použijte samostatný archiv.
- **Fedora nebo openSUSE.** Nainstalujte `.rpm` pomocí správce balíčků.
- **Jiné distribuce.** Nastavte soubor AppImage jako spustitelný a otevřete ho. Postup pro Flatpak a přenosný archiv je v poznámkách k vydání.
- Při aktualizaci nainstalujte nový balíček nebo vyměňte přenosný soubor. Svou práci ukládejte mimo složku aplikace.

## Vytvoření nebo otevření prezentace či dokumentu

1. Na úvodní obrazovce vyberte **Nová prezentace** nebo **Nový dokument**. Tlačítkem **Otevřít...** vyberete soubor Markdown (`.md`) nebo balíček OciDeck (`.ocideck`).
2. Přidejte snímek a vyberte typ, například nadpis, seznam nebo obrázek. Dokument pište ve vizuálním editoru nebo upravte zdroj Markdown.
3. Uložte pomocí `Ctrl+S` ve Windows a Linuxu nebo `Cmd+S` na Macu. V prohlížeči ponechte stažený soubor. V počítači zachovejte celou projektovou složku včetně médií.

## Prezentování, export a sdílení

- Zvolte **Prezentování**, procházejte šipkami a ukončete klávesou `Esc`. V Linuxu s Waylandem prezentujte v aktuálním okně. Na dalším displeji otevřete export HTML bez připojení v tamním prohlížeči.
- Vyberte **Exportovat**. PDF má pevné rozložení, HTML otevřete v prohlížeči a `.ocideck` předá upravitelnou práci s médii.
- Zkontrolujte výsledky kontroly soukromí a kopii, kterou chcete sdílet. Při exportu s vynechanými údaji zůstávají originály ve zdroji. Prohlížeč kontroluje text. Fotografie osob zkontrolujte sami.
- Pokud vaše organizace využívá OciServe, otevřete její soubory z úvodní obrazovky. U pozvánek a odkazů pro sdílení použijte přiložené pokyny.

## Snazší používání OciDecku

- V **Nastavení**, v části **Obecné**, vyberte jazyk a zvětšete text rozhraní až na 200 %.
- V příručce použijte vyhledávání slov a tlačítka pro velikost textu.
- K obrázkům přidejte smysluplný alternativní text. Pro čtení s asistenčními technologiemi vyberte při exportu HTML textovou alternativu a soubor zkontrolujte.

## Další pomoc

- [Klávesové zkratky](SHORTCUTS.md)
- [Funkce a omezení přístupnosti](ACCESSIBILITY.md)
- [Řešení běžných problémů](TROUBLESHOOTING_GUIDE.md)
- [Nastavení nahrávání a přepisu](TRANSCRIPTION_SETUP.md)
- [Podrobný přehled funkcí v angličtině a nizozemštině](USER_GUIDE.md)
