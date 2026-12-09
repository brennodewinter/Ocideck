# OciDeck — Käyttöopas

> **Stichting LibreKAT** · 2026-11-30

OciDeckillä voit tehdä esityksiä ja asiakirjoja. Aloita selaimessa tai asenna sovellus, jos haluat käyttää paikallisia projektikansioita.

## Avaa tai asenna OciDeck

### Selain

[Avaa OciDeck selaimessa](https://ocideck.librekat.nl/). Asennusta ei tarvita. Lataa työsi ennen välilehden sulkemista. Voit tallentaa esityksestä kopion selaimeen, mutta se voi kadota, jos poistat sivuston tiedot.

### Windows

1. Lataa Windows x64 -asennusohjelma `ocideck-windows-x64-setup-<version>.exe` [OciDeckin julkaisuista](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Käynnistä asennusohjelma ja avaa OciDeck Käynnistä-valikosta. Valitse käyttäjäkohtainen asennus, jos sinulla ei ole järjestelmänvalvojan oikeuksia. Jos SmartScreen varoittaa allekirjoittamattomasta tiedostosta, noudata julkaisutietojen tarkistusohjeita. Jos käytäntö estää asennuksen, ota yhteyttä ylläpitoon.
3. Päivitä sulkemalla OciDeck ja käynnistämällä uusi asennusohjelma. Voit myös purkaa siirrettävän ZIP-paketin ja avata tiedoston `OciDeck/ocideck.exe`.

### macOS

1. Lataa macOS:n ZIP-paketti [OciDeckin julkaisuista](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Sovellus on allekirjoitettu ja Applen tarkastama. Se vaatii macOS 12:n tai uudemman ja tukee Apple Siliconia ja Inteliä.
2. Pura ZIP, siirrä `OciDeck.app` Apit-kansioon ja avaa sovellus. Päivitä sulkemalla ja korvaamalla sovellus uudella kopiolla.
3. Apple Siliconilla voit käyttää myös [OciDeckin Homebrew-tapia](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Valitse 64-bittinen x86-paketti [OciDeckin julkaisuista](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu tai Linux Mint.** Asenna `.deb` paketinhallinnalla. Käytä Debian 13:lle tarkoitettua erillistä arkistoa.
- **Fedora tai openSUSE.** Asenna `.rpm` paketinhallinnalla.
- **Muut jakelut.** Anna AppImage-tiedostolle suoritusoikeus ja avaa se. Julkaisutiedoissa on ohjeet Flatpakille ja siirrettävälle arkistolle.
- Päivitä asentamalla uusi paketti tai korvaamalla siirrettävä tiedosto. Säilytä työsi sovelluskansion ulkopuolella.

## Luo tai avaa esitys tai asiakirja

1. Valitse aloitusnäytöltä **Uusi esitys** tai **Uusi asiakirja**. Valitse **Avaa...**, jos sinulla on Markdown-tiedosto (`.md`) tai OciDeck-paketti (`.ocideck`).
2. Lisää esitykseen dia ja valitse tyyppi, kuten otsikko, luettelo tai kuva. Kirjoita asiakirjaa visuaalisessa editorissa tai muokkaa Markdown-lähdetekstiä.
3. Tallenna Windowsissa ja Linuxissa painamalla `Ctrl+S` ja Macilla painamalla `Cmd+S`. Säilytä selaimesta ladattu tiedosto. Pidä tietokoneella koko projektikansio ja sen mediatiedostot yhdessä.

## Esitä, vie tai jaa

- Valitse **Esittäminen**, selaa nuolinäppäimillä ja poistu näppäimellä `Esc`. Waylandia käyttävässä Linuxissa esitä nykyisessä ikkunassa. Jos käytät toista näyttöä, avaa selaimessa offline-HTML-tiedosto kyseisellä näytöllä.
- Valitse **Vie**. PDF säilyttää asettelun, HTML avautuu selaimessa ja `.ocideck` siirtää muokattavan työn mediatiedostoineen.
- Tarkista tietosuojatarkistuksen tulokset ja jaettava kopio. Kun viet puhdistetun kopion, alkuperäiset tiedot säilyvät lähteessä. Selain tarkistaa tekstin. Tarkista henkilökuvat itse.
- Jos organisaatiosi käyttää OciServeä, avaa sen tiedostot aloitusnäytöstä. Noudata kutsu- ja jakolinkkien mukana tulleita ohjeita.

## Helpota OciDeckin käyttöä

- Valitse **Asetukset**, sitten **Yleiset**. Voit vaihtaa käyttöliittymän kieltä ja suurentaa tekstin 200 prosenttiin.
- Etsi sana tästä oppaasta hakupainikkeella ja säädä lukutekstin kokoa kokopainikkeilla.
- Kirjoita kuville kuvaava vaihtoehtoinen teksti. Valitse HTML-viennin tekstivaihtoehto apuvälineitä käyttäviä lukijoita varten ja tarkista tiedosto.

## Lisäohjeet

- [Pikanäppäimet](SHORTCUTS.md)
- [Saavutettavuustoiminnot ja rajoitukset](ACCESSIBILITY.md)
- [Yleisten ongelmien ratkaiseminen](TROUBLESHOOTING_GUIDE.md)
- [Tallennuksen ja litteroinnin asetukset](TRANSCRIPTION_SETUP.md)
- [Yksityiskohtainen käsikirja englanniksi ja hollanniksi](USER_GUIDE.md)
