# OciDeck — Podręcznik użytkownika

> **Stichting LibreKAT** · 2026-11-30

W OciDeck możesz tworzyć prezentacje i dokumenty. Zacznij w przeglądarce lub zainstaluj aplikację do pracy z lokalnymi folderami projektów.

## Otwieranie lub instalowanie OciDeck

### Przeglądarka

[Otwórz OciDeck w przeglądarce](https://ocideck.librekat.nl/). Instalacja nie jest potrzebna. Pobierz swoją pracę przed zamknięciem karty. Opcjonalna kopia prezentacji w przeglądarce może zniknąć po wyczyszczeniu danych witryny.

### Windows

1. Pobierz instalator dla Windows x64 `ocideck-windows-x64-setup-<version>.exe` ze strony [wydań OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Uruchom instalator, a potem otwórz OciDeck z menu Start. Bez uprawnień administratora wybierz instalację dla swojego konta. Jeśli SmartScreen ostrzega o braku podpisu, sprawdź plik według instrukcji w informacjach o wydaniu. Jeśli zasady blokują instalację, skontaktuj się z administratorem.
3. Aby zaktualizować, zamknij OciDeck i uruchom nowy instalator. Możesz też rozpakować przenośny ZIP i otworzyć `OciDeck/ocideck.exe`.

### macOS

1. Pobierz ZIP dla macOS ze strony [wydań OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Aplikacja jest podpisana i poświadczona przez Apple. Wymaga macOS 12 lub nowszego i obsługuje Apple Silicon oraz Intel.
2. Rozpakuj ZIP, przenieś `OciDeck.app` do folderu Aplikacje i ją otwórz. Aby zaktualizować, zamknij aplikację i zastąp ją nową kopią.
3. Na Apple Silicon możesz też użyć [repozytorium Homebrew dla OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Wybierz 64-bitowy pakiet x86 ze strony [wydań OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu lub Linux Mint.** Zainstaluj `.deb` za pomocą menedżera pakietów. W Debianie 13 użyj osobnego archiwum.
- **Fedora lub openSUSE.** Zainstaluj `.rpm` za pomocą menedżera pakietów.
- **Inne dystrybucje.** Nadaj plikowi AppImage uprawnienie do uruchamiania i otwórz go. Instrukcje dla Flatpak i przenośnego archiwum są w informacjach o wydaniu.
- Aby zaktualizować, zainstaluj nowy pakiet lub zastąp plik przenośny. Przechowuj swoje prace poza folderem aplikacji.

## Tworzenie lub otwieranie prezentacji i dokumentów

1. Na ekranie powitalnym wybierz **Nowa prezentacja** lub **Nowy dokument**. Użyj **Otwórz...**, aby otworzyć plik Markdown (`.md`) lub pakiet OciDeck (`.ocideck`).
2. Dodaj slajd i wybierz jego typ, na przykład tytuł, listę lub obraz. Dokument możesz pisać w edytorze wizualnym lub edytować źródło Markdown.
3. Zapisz przez `Ctrl+S` w Windows i Linux albo `Cmd+S` na Macu. W przeglądarce zachowaj pobrany plik. Na komputerze przechowuj cały folder projektu razem z multimediami.

## Prezentowanie, eksportowanie i udostępnianie

- Wybierz **Prezentowanie**, używaj strzałek i zakończ z `Esc`. W systemie Linux z Wayland prezentuj w bieżącym oknie. Dla osobnego ekranu otwórz na nim w przeglądarce eksport HTML działający bez internetu.
- Wybierz **Eksportuj**. Użyj PDF dla stałego układu, HTML dla przeglądarki albo `.ocideck` dla edytowalnej pracy z multimediami.
- Sprawdź wyniki kontroli prywatności i dokładnie tę kopię, którą udostępnisz. Eksport po usunięciu danych pozostawia oryginał w źródle. Przeglądarka sprawdza tekst. Zdjęcia osób przejrzyj samodzielnie.
- Jeśli Twoja organizacja używa OciServe, otwórz jej pliki z ekranu powitalnego. W przypadku zaproszeń i linków do udostępniania postępuj według otrzymanych instrukcji.

## Dostosowanie OciDeck do swoich potrzeb

- Otwórz **Ustawienia**, a następnie **Ogólne**. Wybierz język i powiększ tekst interfejsu do 200%.
- W podręczniku użyj przycisku wyszukiwania i przycisków rozmiaru tekstu.
- Dodaj zrozumiały tekst alternatywny do obrazów. Dla osób korzystających z technologii wspomagających wybierz tekstową alternatywę w eksporcie HTML i sprawdź plik.

## Dalsza pomoc

- [Skróty klawiaturowe](SHORTCUTS.md)
- [Funkcje i ograniczenia dostępności](ACCESSIBILITY.md)
- [Rozwiązywanie typowych problemów](TROUBLESHOOTING_GUIDE.md)
- [Konfiguracja nagrywania i transkrypcji](TRANSCRIPTION_SETUP.md)
- [Szczegółowy opis funkcji po angielsku i niderlandzku](USER_GUIDE.md)
