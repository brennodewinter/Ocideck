# OciDeck — Felhasználói kézikönyv

> **Stichting LibreKAT** · 2026-11-30

Készítsen bemutatókat és dokumentumokat az OciDeckkel. Kezdje a böngészőben, vagy telepítse az alkalmazást a helyi projektmappák használatához.

## Az OciDeck megnyitása vagy telepítése

### Böngésző

[Nyissa meg az OciDecket a böngészőben](https://ocideck.librekat.nl/). Telepítés nem szükséges. A lap bezárása előtt töltse le munkáját. A böngészőben tárolt opcionális bemutatómásolat a webhelyadatok törlésekor elveszhet.

### Windows

1. Töltse le a Windows x64-es `ocideck-windows-x64-setup-<version>.exe` telepítőt az [OciDeck kiadásai közül](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Futtassa a telepítőt, majd indítsa el az OciDecket a Start menüből. Rendszergazdai jog nélkül válassza a telepítést saját fiókjához. Ha a SmartScreen aláíratlan fájlra figyelmeztet, ellenőrizze a letöltést a kiadási megjegyzések alapján. Ha egy házirend tiltja a telepítést, forduljon a rendszergazdához.
3. Frissítéshez zárja be az OciDecket, és futtassa az új telepítőt. A hordozható ZIP-et is kibonthatja, majd nyissa meg a `OciDeck/ocideck.exe` fájlt.

### macOS

1. Töltse le a macOS ZIP-fájlt az [OciDeck kiadásai közül](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Az alkalmazás aláírt és Apple által hitelesített. Legalább macOS 12 szükséges, és Apple Silicon, valamint Intel is támogatott.
2. Bontsa ki a ZIP-et, helyezze át az `OciDeck.app` fájlt az Alkalmazások mappába, és nyissa meg. Frissítéshez zárja be az alkalmazást, majd cserélje le az új példányra.
3. Apple Siliconon használhatja az [OciDeck Homebrew-tárolóját](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck) is.

### Linux

Válasszon 64 bites x86-csomagot az [OciDeck kiadásai közül](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu vagy Linux Mint.** Telepítse a `.deb` fájlt a csomagkezelővel. Debian 13-höz a külön archívumot használja.
- **Fedora vagy openSUSE.** Telepítse az `.rpm` fájlt a csomagkezelővel.
- **Más disztribúció.** Tegye futtathatóvá az AppImage-fájlt, majd nyissa meg. A kiadási jegyzetekben találja a Flatpak és a hordozható archívum lépéseit.
- Frissítéshez telepítse az új csomagot, vagy cserélje ki a hordozható fájlt. Munkáját az alkalmazás mappáján kívül tárolja.

## Bemutató vagy dokumentum létrehozása és megnyitása

1. A kezdőképernyőn válassza az **Új bemutató** vagy az **Új dokumentum** lehetőséget. A **Megnyitás...** gombbal Markdown-fájlt (`.md`) vagy OciDeck-csomagot (`.ocideck`) nyithat meg.
2. Adjon hozzá egy diát, és válasszon típust, például cím, lista vagy kép. A dokumentumot a vizuális szerkesztőben írhatja, vagy a Markdown-forrást módosíthatja.
3. Windows és Linux alatt az `Ctrl+S`, Macen az `Cmd+S` billentyűkombinációval menthet. A böngészőben őrizze meg a letöltött fájlt. A számítógépen tartsa együtt a teljes projektmappát és a médiafájlokat.

## Bemutatás, exportálás és megosztás

- Válassza a **Előadás** lehetőséget, lapozzon a nyilakkal, és lépjen ki az `Esc` billentyűvel. Waylandet használó Linuxon az aktuális ablakban mutasson be. Külön képernyőhöz nyissa meg az offline HTML-exportot azon a képernyőn egy böngészőben.
- Válassza az **Exportálás** lehetőséget. PDF-et használjon rögzített elrendezéshez, HTML-t böngészőhöz, `.ocideck` csomagot a szerkeszthető munka és a média átadásához.
- Ellenőrizze az adatvédelmi találatokat és a megosztani kívánt példányt. Kitakart adatokkal exportálva az eredeti adatok megmaradnak a forrásban. A böngésző szöveget ellenőriz. Az emberekről készült képeket nézze át saját maga.
- Ha szervezete OciServe-et használ, a kezdőképernyőről nyissa meg a fájlokat. Meghívó- és megosztási linkeknél kövesse a kapott utasításokat.

## Az OciDeck használatának megkönnyítése

- A **Beállítások**, majd az **Általános** részen válasszon nyelvet, és növelje a felület betűméretét akár 200%-ra.
- A kézikönyvben a keresőgombbal kereshet szavakat, a szövegméret gombjaival pedig módosíthatja a méretet.
- Adjon a képeknek hasznos helyettesítő szöveget. Segítő technológiákhoz válassza a szöveges alternatívát a HTML-exportban, és ellenőrizze a fájlt.

## További segítség

- [Billentyűparancsok](SHORTCUTS.md)
- [Akadálymentességi lehetőségek és korlátok](ACCESSIBILITY.md)
- [Gyakori problémák megoldása](TROUBLESHOOTING_GUIDE.md)
- [Felvétel és átírás beállítása](TRANSCRIPTION_SETUP.md)
- [Részletes útmutató angolul és hollandul](USER_GUIDE.md)
