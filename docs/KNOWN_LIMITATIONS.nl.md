> 🤖 Machinevertaling — het Engelse bronbestand is leidend.
>
> _Machine translation — the English source document is authoritative. _

# OciDeck — Bekende beperkingen

> **Status:** actuele lijst van wat er nog niet is · **Status laatst nagekeken:** 2026-11-08 · **Uitgegeven door:** Stichting LibreKAT

Deze pagina bestaat zodat je hem niet zelf hoeft samen te stellen. Elk punt
hieronder stond al ergens in deze repository opgeschreven; ze waren verspreid
over vijf documenten, waardoor een lezer ze één verrassing tegelijk tegenkwam.
Niets hier is nieuw — de verwijzingen zeggen waar het volledige verhaal staat.

Voor een alfa is deze lijst een pluspunt. Lees hem voordat je besluit of OciDeck
past bij wat je aan het doen bent.

Een bewuste browserkopie kan een presentatiepakket met media bewaren, maar
blijft onversleuteld en gebonden aan browserprofiel en websiteherkomst. Wissen
van sitegegevens of opslagdruk kan de kopie verwijderen; de gezamenlijke
begroting is 5 MiB gecodeerde gegevens. Er is geen automatisch crashherstel
voor wijzigingen daarna. Een lokaal bestand met back-up is veiliger.
Zie [USER_GUIDE.md](USER_GUIDE.md). *(Bijgewerkt 2026-11-08.)*

## Releases zijn alfa en niet ondertekend

Releases zijn getagd (zie de [releasefeed](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases)) en elke release draagt de app
voor alle vier de platformen — macOS, Windows, Linux en web — plus beide
SBOM-formaten en een `SHA256SUMS`-lijst. Die lijst is zelf ondertekend met
minisign (`SHA256SUMS.minisig`, publieke sleutel `minisign.pub` in de root van de
repository), zodat de checksumketen een verifieerbaar anker heeft — één
handtekening over de lijst dekt elk artefact dat erin genoemd wordt (#1014). De
macOS-build is ondertekend met een Developer ID en genotariseerd door Apple, dus
die opent normaal; de **Windows- en Linux-builds zijn niet ondertekend**, dus
Windows waarschuwt bij de eerste start. De release-notities leggen uit hoe je
elke build opent. Bouwen vanaf de bron blijft de route waarbij je onze
bouwmachine niet hoeft te vertrouwen — de toolchain is vastgepind, en
`make check-web` toetst op jouw bundel wat wij op de onze toetsen. →
[BUILD.md](BUILD.md), [FAQ.md](FAQ.md#is-ocideck-free-to-use)

**Dat Windows niet ondertekend blijft is een afgewogen besluit, geen
nalatigheid** (#1013, gesloten 2026-07-31). Authenticode-ondertekening is
beoordeeld en afgewezen. Sinds maart 2024 verleent geen enkel certificaattype —
noch OV, noch EV — directe SmartScreen-vertrouwenstatus: reputatie wordt alleen
opgebouwd door downloadvolume, dus ondertekenen zou de waarschuwing vooraf niet
wegnemen. En elke betaalde route kost óf een hardwaretoken dat de beheerder moet
bewaren, óf een ondertekeningsgeheim dat op de release-runner leeft, wat de
least-privilege-houding van het project uitsluit. De met minisign ondertekende
`SHA256SUMS` plus bouwen vanaf de bron blijven de herkomstgarantie. Mocht
downloadvolume de SmartScreen-waarschuwing ooit tot een echte drempel maken, dan
is de terugval een OV-certificaat dat met de hand op een lokale machine wordt
ondertekend — hetzelfde handmatige model als de macOS-notarisatie — nooit een
geheim in CI. Ondertekening van Linux-artefacten wordt een niveau hoger geregeld —
door de minisign-handtekening over `SHA256SUMS` (#1014) — dus een certificaat per
binary is daar evenmin nodig. →
[BUILD.md](BUILD.md#signing-status-of-the-published-artifacts),
[SECURITY.md](../SECURITY.md#release-artifact-integrity-and-signing)

*(Gecorrigeerd 2026-07-28: deze sectie zei "Er is niets uitgebracht" en
beschreef een scope-besluit waarbij alleen een webbundel zou worden uitgebracht.
Releases bevatten alle vier de platformen sinds `0.1.0` op 2026-07-25. De
ondertekenings- en notarisatiepunten blijven waar — de Windows- en
Linux-binaries zijn niet ondertekend, macOS is genotariseerd — maar de bewering
dat er geen binary bestaat is achterhaald.)*

## De exports van een presentatie zijn plaatjes, geen documenten

De PDF en PPTX van een **deck** zijn één bitmap per dia: geen tekstlaag, geen
alt-tekst, geen leesvolgorde, geen selecteerbare tekst. Geef de Markdown of de
HTML-export door wanneer de ontvanger moet kunnen *lezen* in plaats van *kijken*.
Er wordt geen WCAG-conformiteit geclaimd, en er is niets getest met een echte
schermlezer. → [ACCESSIBILITY.md](ACCESSIBILITY.md)

*(Ingeperkt 2026-08-20: dit geldt voor een presentatie. Een **document**
exporteert naar een PDF die gezet wordt in plaats van gefotografeerd — echte
tekst, te selecteren, te doorzoeken en voor te lezen, met de koppen als
bladwijzerboom. Zijn eigen grenzen staan hieronder.)*

## De PDF van een document valt terug op de bron als een tekening niet lukt

Formules, Mermaid-diagrammen en grafieken worden als vectortekening in de PDF
**getekend**. Lukt dat niet, dan drukt de PDF de **bron** van het blok af in een
kader met vaste letterafstand en een regel erboven die zegt wat het is — liever
dat dan een leeg vlak, want wie het diagram nodig heeft ziet zo tenminste wát er
hoort te staan. Dat gebeurt in drie gevallen: een grafiek waarvan de cijfers in
een los `data/*.json` staan dat niet meekwam; een diagram of formule die de
renderer niet kon maken; een tekening die de SVG-lezer van de PDF niet kan
ontleden. Windows en Linux hebben nu een offline native renderer voor
Mermaid en formules. De Linux-WebKitGTK-backend heeft echte SVG-uitvoer voor
flowchart, Gantt en formule geleverd; de Windows-releaseproef staat nog open. Grafieken worden in Dart getekend en
reizen op elk platform mee. Exporteer naar HTML voor alle drie gerenderd in een
browser, of naar LaTeX voor gezette wiskunde. *(Toegevoegd 2026-08-20; nog
dezelfde dag ingeperkt van "toont altijd de bron" toen de tekeningen er waren, en
nogmaals gecorrigeerd toen de platformgrenzen werkelijk gemeten waren.)*

## Grafieken in de visuele documentbewerker

Een geldig `chart`-blok wordt ook in de visuele documentbewerker als grafiek
getoond. Dubbelklik om de grafiek te bewerken, of wijzig de Markdown in Bron.
Onleesbare of ongeldige bron blijft bewerkbaar; deze weergave garandeert niet
dat elke externe grafieknotatie ondersteund is. *(Gecorrigeerd 2026-11-08:
de eerdere beperking over ontbrekende grafiek-embeds is vervallen.)*

## Een document exporteren komt in de webversie als download, niet als opgeslagen bestand

Elk formaat exporteert in de browser, maar je kunt het geen map aanwijzen: de
bestandskiezer in de browser wil de bytes vooraf in plaats van een opslagplek, dus de
klaargemaakte bytes worden als gewone download aan de browser gegeven en belanden waar
je browser downloads neerzet. Een .md- of .tex-export houdt verwijzingen naar
afbeeldingen en grafiekdata in plaats van ze in te sluiten — die bestanden reizen niet
mee in een losse download, dus de export vraagt het voordat hij er een verstuurt; HTML,
PDF en DOCX sluiten alles in het ene bestand in. Let op de PDF — in de webversie is er
geen verborgen renderer voor Mermaid-diagrammen en formules, dus die drukken hun bron
af in plaats van getekend te worden (de regel hieronder).

*(Toegevoegd 2026-08-20 als "een document exporteren werkt niet in de webversie" — toen
meldde de export dat het niet gelukt was en liet hij het document ongemoeid. Gecorrigeerd
2026-08-30: #1720 liet het op 2026-08-22 werken via een browser-download, en deze pagina
bleef ondertussen zeggen dat het niet kon.)*

## De PDF van een document staat in een standaardletter, niet in die van je document

De PDF kiest een schreef- of schreefloze letter afhankelijk van welke het
stijlprofiel gebruikt, maar niet het exacte lettertype — dezelfde lijn die de
LaTeX-export trekt, die de letterkeuze aan de compiler laat. Wat meereist is de
structuur en de paginaopmaak, niet de typografie van het scherm. Tekens buiten
Latin-1 vallen terug op een meegeleverd lettertype dat Latijns uitgebreid, Grieks
en Cyrillisch dekt. Op desktop kun je in het PDF-exportvenster een extra
lettertype voor ontbrekende tekens aanwijzen, mits de licentie insluiten
toestaat. Dit wijzigt het standaardbasislettertype niet en bewijst niet dat elk
schrift goed wordt gezet. De export meldt nog ontbrekende tekens; HTML of
LaTeX kan dan geschikter zijn. *(Gecorrigeerd 2026-11-08: de eerdere absolute
bewering over ontbrekende CJK-, Arabische en Hebreeuwse glyphs hield geen
rekening met het extra lettertype.)*
*(Toegevoegd 2026-08-20.)*

## Een rasterlogo kan korrelig afdrukken, en de PDF zegt dat in plaats van het te repareren

Het logo van het stijlprofiel gaat de PDF in op de maat die het profiel vraagt.
Een kleine PNG die tot die maat wordt opgeblazen laat op papier zijn eigen pixels
zien, en dat kan geen export repareren — het bestand hééft niet meer beeld. Wat de
export wél doet is het na afloop zeggen, met de beeldmaat van het bestand erbij,
de fijnheid waar het op uitkomt, en de breedte die wél schoon zou afdrukken (150
dpi op de plek waar het logo terechtkomt). Een vectorlogo zou dit helemaal omzeilen, maar
alleen de HTML-export tekent er een: de documentweergave op het scherm en de PDF
lezen allebei uitsluitend rasterbeeld, en een SVG-logo blijft uit de PDF weg in
plaats van de export te breken.
*(Toegevoegd 2026-08-21.)*

## Voetnoten in de HTML-export staan achteraan, nooit onderaan de bladzijde

Een document kan zijn voetnoten onderaan de bladzijde vragen waar de verwijzing op
valt, en de weergave **Pagina's** en de **LaTeX**-export doen dat ook echt. De
**HTML**-export in één bestand kan het niet: een HTML-pagina is één doorlopende
stroom zonder bladzijden erin, en de enige standaard die een noot op een gedrukt
vel zou kunnen plaatsen — `float: footnote` uit CSS Paged Media — is door geen
enkele browser geïmplementeerd. De HTML-export zet de noten daarom altijd achterin
het document, genummerd, met een sprong naar elke noot en weer terug. De nummers
zijn dezelfde als op het scherm, dus er gaat niets verloren en er wordt niets
hernummerd; alleen de plaats verschilt. Die HTML naar PDF afdrukken houdt ze
achterin, en de ingebouwde **PDF**-export doet dat ook: welke noot op welk vel
landt blijkt pas ná de opmaak, en dan staat het vel er al. Heb je de noten écht
onderaan het vel nodig, gebruik dan de LaTeX-export (`.tex`).
*(Toegevoegd 2026-08-18; de ingebouwde PDF-export toegevoegd 2026-08-20.)*

## Een afgedrukt HTML-document heeft geen paginanummers

Druk je de HTML-export van een document af — of kies je *Opslaan als PDF* — dan
herhalen de kop- en voetband van de stijl zich op elk vel, mét de tekst eronder
in plaats van eronder verdwenen. Het **paginanummer** in die voet is het enige
dat achterblijft. Een browser vertelt de inhoud niet welke pagina hij afdrukt:
`counter(page)` werkt alleen in een `@page`-margeblok, dat geen browser kent, en
drukte hier op elk vel een letterlijke `0` af. Liever geen nummer dan een
verkeerd nummer, dus de export drukt er geen. Op het scherm is het document één
doorlopende pagina en staat er 1 — daar klopt dat. Heeft de ontvanger genummerde
pagina's nodig, gebruik dan de **LaTeX-export (`.tex`)**: die motor telt zijn
pagina's zelf. *(Toegevoegd 2026-08-20.)*

## De web-export (HTML) laat de overlays op de dia weg

De app tekent een laag chroom *over* elke dia heen: de voettekst (de tekst, de
positie en het paginanummer `N / totaal`), het logo, het diagonale
classificatiewatermerk, de TLP-badge per dia en de badge voor persoonsgegevens
(PrivacyKat). De voorvertoning in de bewerker, de presentatormodus en de
**PDF/PPTX**-exports tekenen die laag allemaal, omdat ze door de eigen
dia-renderer van OciDeck gaan. De **HTML**-export in één bestand geeft daarvan
alleen het logo terug: dat wordt op elke dia die het toont als ingesloten
afbeelding gelegd, in dezelfde hoek en maat als in de app. De rest laat hij weg —
hij sluit de Markdown van elke dia in voor een renderer in de browser, samen met
de kleuren en het lettertype van het thema, en draagt de classificatie van het
deck als eigen banner boven het document in plaats van als badge per dia. Een
voettekst als `www.chateau-it.nl`, het paginanummer, het watermerk en de
TLP-/PrivacyKat-badges ontbreken dus simpelweg in de `.html` — die overlaylaag is
een eigenschap van hoe OciDeck rendert, niet van de deck-Markdown, en in het
geëxporteerde bestand staat niets om haar uit te reproduceren. Heeft de ontvanger
de voettekst of de paginanummers nodig in een gedeeld bestand, geef dan de
**PDF**- (of **PPTX**-)export, die ze wél behoudt. *(Toegevoegd 2026-08-07 — de
classificatie reist mee als banner bovenaan; het logo reist sinds 2026-08-13 ook
op elke dia mee; #1330.)*

## Een presentatie importeren is een conversie, geen kopie

Een PowerPoint-, Keynote- of Impress-bestand kan worden geïmporteerd, maar het
diamodel van OciDeck is bewust eenvoudiger dan dat van de bronnen: vaste
lay-outs, één grafiek of één tabel per dia, geen vrije plaatsing. Animaties,
overgangen, samengevoegde tabelcellen, audio en de eigen kleuren en lettertypen
van de bron komen niet mee, en vrij geplaatste tekstvakken worden samengevoegd
tot leesvolgorde. Wat is weggelaten wordt op een notitiedia geschreven naast de
dia waar het vandaan kwam in plaats van aan jou over te laten om te ontdekken, en
er worden nooit gegevens uitgedund om een dia passend te maken — maar je moet het
resultaat wel controleren. Keynote is de zwakste van de drie: de inhoud ervan is
een binair formaat waarvan de betekenis in Apples applicatie leeft, dus een
`.key` die niet gereconstrueerd kan worden valt terug op de voorbeeldafbeelding
plus geredde tekst.

Eén bestand importeren laat je per verliezende dia kiezen tussen zo volledig
mogelijk overnemen, alleen de al aanwezige plaatjes behouden, en overslaan met de
notitie die zegt waarom; de wachtrij voor meerdere bestanden tegelijk vraagt niets
en neemt altijd alles over. Let op wat "alleen de plaatjes behouden" níét is:
OciDeck kan een brondia niet naar een afbeelding renderen. Dat zou betekenen dat
een externe kantoorsuite aangestuurd moet worden, wat de import bewust niet doet,
dus een dia waarvan de betekenis in de lay-out lag kan niet als een afbeelding van
zichzelf behouden blijven. *(Toegevoegd 2026-07-24.)*

De "niet geconverteerd"-notitiedia's en de foutmeldingen van de import worden in
de eigen taal van de gebruiker geschreven en zo opgeslagen, omdat de notitie
inhoud is die in het bestand leeft (#806). Eén ding blijft bewust onvertaald: de
voortgangsregel per dia "Dia 3/10" die getoond wordt terwijl een bestand wordt
gelezen. Die is vluchtig en vrijwel volledig een getal, en hem lokaliseren zou een
aparte voortgangsnaad vergen; de notitie-inhoud en de foutmeldingen, die de
gebruiker daadwerkelijk bewaart of waarnaar hij handelt, worden gelokaliseerd als
de rest van de interface. *(Toegevoegd 2026-07-24.)*

Los daarvan: de importeurs zijn alleen ooit gedraaid tegen archieven die de
testsuite zelf bouwt. Geen enkel bestand geschreven door PowerPoint, Impress of
Keynote is er doorheen gegaan. →
[USER_GUIDE.md](USER_GUIDE.md#importing-presentations-powerpoint-keynote-impress),
[design/VERIFICATION.md](design/VERIFICATION.md) punt 11 *(toegevoegd 2026-07-24)*

## Een document importeren neemt de stijl mee, maar een profiel heeft één kopkleur

Een `.docx`- of `.odt`-import leest de huisstijl en biedt die aan als
stijlprofiel (lettertypen, kleuren, het logo op elke bladzijde, kop- en
voettekst — zie de
[gebruikersgids](USER_GUIDE.nl.md#een-word--of-libreoffice-document-importeren)).
Eén ding blijft achter: een stijlprofiel heeft **één kopkleur**, dus een
document waarvan Kop 2 een eigen kleur heeft houdt die alleen voor Kop 1; de
dialoog noemt de andere kleuren onder *Niet overgenomen*. De letter die het
document vraagt blijft op naam bewaard, ook als OciDeck hem niet kan tonen; het
scherm gebruikt een plaatsvervanger en de exports noemen de echte, behalve de
PDF en LaTeX, die alleen de klasse schreef/schreefloos overnemen (zie
hierboven). *(Toegevoegd 2026-09-19, #2119.)*

## Een spreadsheet-import bewaart waarden, niet het blad

Een `.xlsx`/`.ods`/`.csv`-import maakt van elk werkblad één GFM-tabel: de
*waarden* die een lezer zou zien — formules landen als de waarde die het blad
het laatst berekende, datums als `yyyy-mm-dd`. Wat geen tabelvorm heeft,
blijft achter: opmaak, samengevoegde cellen (platgeslagen), kolombreedtes,
grafieken, afbeeldingen en draaitabellen, en rijen of kolommen voorbij het
importbudget (65 536 × 1024, hetzelfde plafond dat Excel trekt). Cellen die
zo verloren gaan worden onder *niet overgenomen* geteld in plaats van stil
weg te vallen. `.xls` (het binaire OLE2-formaat) wordt helemaal niet herkend
— die bytes dragen geen leesbare structuur voor een zip+XML-parser.
*(Toegevoegd 2026-10-02, #2225.)*

## Alleen van links naar rechts

De interface en het diacanvas zijn van links naar rechts. Geen van de 32
interfacetalen is van rechts naar links, en er zijn geen richtinggevoelige
lay-outprimitieven in gebruik. Dit geldt ook voor je *inhoud*: een Arabische of
Hebreeuwse alinea op een dia krijgt de verkeerde basisrichting. →
[ACCESSIBILITY.md](ACCESSIBILITY.md)

## De vertalingen zijn niet nagekeken

Ongeveer 107.800 vertaalde strings over 32 interfacetalen (geteld 2026-08-30;
Nederlands is de bron waaruit de andere eenendertig zijn vertaald), geproduceerd
tijdens AI-ondersteunde ontwikkeling en nooit woord voor woord nagekeken door een
moedertaalspreker. Een build-poort vangt een *ontbrekende* string, niet een
verkeerde. →
[README.md](../README.md#contributing)

*(Gecorrigeerd 2026-08-30 op twee punten. Het getal stond op 71.500 en was sinds het
opschrijven met de helft gegroeid — het telt tabelregels en beweegt mee met elke string
die erbij komt, dus lees de datum als onderdeel van het getal. En hier stond "ongeveer
vijftig veldlabels in de dia-editors en een handvol blokkerende meldingen tonen nog
steeds hun Nederlandse brontekst, ongeacht je taalinstelling": dat klopt niet meer. Het
label van een editorveld bereikt het scherm via `l10n.d(widget.label)` net als elke
andere string, en `test/app_localizations_test.dart` laat de build vallen zodra zo'n
bronsleutel ontbreekt in een taal die hij moet dekken.)*

## De webbuild kan minder dan de desktopbuild

De browser kan geen lokale projectmappen of WebDAV-bronnen doorzoeken. Een
URL-import die de browser op CORS-gronden blokkeert wordt opnieuw geprobeerd via
een proxy op de host die de app serveerde — dus die host ziet het adres dat je
typte. Het eerste bezoek downloadt een grote bundel. → [HOSTING.md](HOSTING.md),
sectie *Web build limitations to communicate*

## Videocalls zijn bewezen op macOS en web — nog niet op Windows of Linux

Een echte tweepersoons-Jitsi-call is bewezen op de uitgebrachte macOS-build en
op de uitgebrachte webbundel (preflight, join, tweeweg audio/video, dempen,
camera, schermdelen, verlaten en opnieuw deelnemen — de volledige matrix staat
in [design/NATIVE_CALLS.md](design/NATIVE_CALLS.md)). De Windows- en
Linux-builds delen hetzelfde codepad maar zijn **niet** bewezen op hardware,
dus worden ze niet geclaimd; behandel een call daar als ongetest tot een echte
call het tegendeel zegt. Browsergrenzen: de pagina kan het servercertificaat
niet pinnen, kale `http`-vergaderlinks werken alleen naar een letterlijk
loopback-adres (`127.0.0.1`, niet de naam `localhost`), en de browser vraagt
zelf per site om camera, microfoon en schermdelen. Een audiobron van de hele
call voor transcriptie is geïmplementeerd op macOS, Windows, Linux en web.
De meegeleverde Windows/Linux-binding hangt nu een native sink aan iedere
gedecodeerde audiotrack. Eigendom van PCM, afzonderlijke bronnen, dempen, stoppen
en begrensde wachtrijen zijn in C++ getest. Een echte tweepersoonscall is nog
alleen bewezen op macOS en web; de Windows/Linux-release- en apparaatproeven
staan open. iOS en Android hebben in OciDeck geen per-bron-tap.
De opname, de live-server-opt-in en het transcript volgen daarna hetzelfde
contract als een microfoonopname — toestemming per sessie, geen stille
upload, en een weggevallen live-verbinding stopt de opname nooit. Wat een
call toevoegt is herkomst: `sources.json` legt per bron track-id's, rollen,
frame-aantallen en stilte-ticks vast, dus een transcript kan ontbrekende
bronaudio benoemen in een *Ontbrekend*-regel — maar het labelt sprekers
nooit uit de deelnemerslijst, en een ontbrekend of stuk manifest claimt
niets. *(Toegevoegd 2026-10-26, issues #2538 en #2527; opnamecontract
#2528–#2530.)*

## Lokale transcriptie is alleen op macOS en web gemeten

De lokale whisper.cpp-engine is gemeten op de vrijgegeven macOS-build en
op de verscheepte webbundel (Chrome, Firefox en WebKit; modellen `small`
en `base` — `large-v3-turbo` past niet in het 2 GB-WASM-geheugen). Windows
en Linux draaien dezelfde gepinde bron maar hebben **geen hardwarebewijs
op zak**: de module wordt daar aangeboden, maar niet als gemeten geclaimd.
De matrix per platform — welke bronnen er zijn, welke routes waar bewezen
zijn en wat het bewijs van elke claim is — staat in
[TRANSCRIPTION_SETUP.nl.md](TRANSCRIPTION_SETUP.nl.md). *(Toegevoegd
2026-10-26, #2523.)*

## De Windows single-instance en runtime-verpakking zijn niet op hardware bewezen

Twee wijzigingen uit #2627 en #2630 raken Windows-code die de
ontwikkelmachines niet kunnen uitvoeren: de named-mutex
single-instance-controle met `WM_COPYDATA`-argumentdoorvoer (een tweede
`ocideck.exe report.md` geeft het bestand door aan het draaiende venster in
plaats van een tweede app te openen), en de app-lokale Microsoft Visual C++
runtime-DLL's (`msvcp140.dll`, `vcruntime140.dll`, `vcruntime140_1.dll`)
die CMake nu naast de executable installeert voor zowel de ZIP als de
Inno-installer. Beide zijn geschreven tegen de gedocumenteerde
Win32-contracten en statisch nagekeken; de release-rookproef controleert
dat de runtimebestanden in de geïnstalleerde payload landen. Wat geen
enkele machine hier kon doen is het runtimegedrag op echte
Windows-hardware bewijzen — beschouw beide als ongetest tot een
Windows-run het tegendeel zegt, in lijn met de call- en
transcriptievermeldingen hierboven. De tijd-tot-eerste-frame-grens voor
Windows is eveneens open (#2657): er is nog geen mijlpaallogging of
baseline-getal. *(Toegevoegd 2026-10-29.)*

## Linux-tweeschermpresentatie steunt op een upstream-workaround

Op Linux opent de presentator een tweede Flutter-engine op de beamer. Onder
X11/XWayland stapelen twee upstream enginedefecten: GTK houdt zijn GLX-context
vast op de thread na het tekenen, waardoor de compositor van het
publieksvenster nooit een EGL-context krijgt en het venster solide zwart maar
wel interactief blijft (flutter/flutter#196708), en het vernietigen van die
tweede view kan het proces met een GLX BadAccess eindigen
(flutter/flutter#196709). De meegeleverde vensterplugin ontkoppelt daarom
GDK's huidige GL-context vóór het aanmaken van de view, en de presentator
verbergt en hergebruikt het publieksvenster in plaats van het te vernietigen.
Een XWayland-proef met twee virtuele schermen controleert de diabeelden,
een sluitverzoek van de vensterbeheerder en hergebruik van het
publieksvenster. Automatisch verplaatsen onder Sway vereist toegang tot
`SWAYSOCK` en een uitgangsnaam die Sway herkent vanuit XWayland. Blijft het
publieksvenster op het verkeerde scherm, dan verbergt OciDeck het en gaat
de presentatie op één scherm verder. De [handleiding](USER_GUIDE.nl.md)
beschrijft hoe je de zaaluitgang voor één Sway-sessie kunt toewijzen.
Native Wayland gebruikt de éénschermpresentatie of de offline HTML-export
(#3323). *(Bijgewerkt 2026-12-17.)*

## Bladeren… toont wat het systeemvenster toont

Openen → Bladeren… laat het kiezen over aan het bestandsvenster van het
besturingssysteem. OciDeck stelt de bibliotheekmap voor en zet geen bestandsfilter;
hoe het venster die map sorteert en groepeert, bepaalt het systeem. Op twee
systemen kan een bestand dat een ander programma net heeft geschreven daardoor
lijken te ontbreken:

- **macOS.** De open- en bewaarvensters van alle apps delen één
  weergave-instelling. Groepeert het venster op *Openingsdatum* (*Date Last
  Opened*), dan kan een nieuw bestand dat je nog nooit hebt geopend onderaan
  in *Eerder* (*Earlier*) belanden, ook als het in Finder bovenaan staat.
  Open in het systeemvenster dezelfde map als in Finder, bijvoorbeeld
  *Downloads* in de zijbalk of via **Shift-Command-G** en `~/Downloads`.
  Kies onder *Groepeer op* (de rasterknop met het pijltje) *Geen* om groepering
  uit te zetten, of *Toevoegingsdatum* om nieuwe downloads bij elkaar te zien.
  De instelling geldt ook voor andere apps. Je kunt een `.md`- of
  `.ocideck`-bestand ook vanuit Finder naar het hoofdvenster van OciDeck
  slepen om het direct te openen. In OciDeck Web op een Mac kan dezelfde
  groepering zichtbaar zijn wanneer de browser het macOS-openvenster gebruikt.
- **Linux.** Het venster komt van de desktopportal. Tot en met
  xdg-desktop-portal 1.16 (Debian 12, Ubuntu 22.04) laat de portal bij het openen
  van een bestand de voorgestelde map weg, waardoor een GTK-venster in *Recent*
  kan beginnen. Die lijst bevat alleen bestanden die de desktop als gebruikt
  heeft vastgelegd. Ga in het venster zelf naar de map waarin het bestand staat.
  Vanaf versie 1.18 geeft de portal de voorgestelde map door. De bestandskiezer
  van je desktop bepaalt of die map wordt geopend.
  [XDG Desktop Portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.FileChooser.html#org-freedesktop-portal-filechooser-openfile)

Voor een bestand in de OciDeck-bibliotheek kun je ook de lijst in het
Openen-venster zelf gebruiken. Zie [#2561](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/2561)
en [#3498](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3498).

## Marp CLI: het thema laadt, met één gedocumenteerde kanttekening

De opgeslagen `.md` is ontworpen om verwerkt te worden door de Marp CLI en de VS
Code Marp-extensie. *(Gecorrigeerd 2026-08-27: deze sectie zei dat
compatibiliteit "niet geverifieerd" was. Dat is nu getest tegen de echte Marp
CLI — zie hieronder.)*

Een opgeslagen project schrijft een `.marprc.yml` naast de `.md` die de
gegenereerde `themes/<thema>.css` via Marp's `themeSet`-optie registreert. Een
gewone aanroep **uitgevoerd vanuit de projectmap** laadt het thema zonder extra
vlaggen:

```sh
marp deck.md -o out.html
```

Dit is geverifieerd door een gepinde, repo-eigen echte-Marp-controle
(`tool/marp-check`, via `make check-marp` / `make check-full`) die een minimaal
split-fixture rendert en stelt dat de `section.split`-tweekolomslay-out
overleeft in zowel de DOM/CSS als een schermafbeelding — ook na verhuizen van de
map en op paden met spaties.

**De ene kanttekening:** Marp CLI ontdekt een stylesheet naast de deck niet
automatisch. De `.marprc.yml` is wat de gewone aanroep laat werken, dus **draai
Marp vanuit de projectmap** (waar `.marprc.yml` staat). Draai je het elders, of
met `--no-config-file`, dan valt Marp terug op zijn standaardthema en gaat de
`section.split`-lay-out verloren — dat is de gedocumenteerde beperking, geen bug.
Het draagbare `.ocideck`-pakket draagt dezelfde `.marprc.yml` aan zijn root, dus
uitpakken en `marp <naam>.md` draaien vanuit de uitgepakte map werkt hetzelfde.
→ [FILE_FORMAT.md](FILE_FORMAT.md)

## Samenwerken: tabelcel-bewerkingen synchroniseren niet

Als twee of meer mensen tegelijk aan een deck werken, synchroniseert elk veld
op een dia bij bewerking — behalve de **tabelcellen** zelf. Een nieuwe dia komt
compleet aan (de hele tabel reist mee bij invoegen), maar het bewerken van een
cel op een bestaande dia bereikt de andere deelnemers niet. De titel, notities en
alle andere velden van dezelfde dia synchroniseren wél; alleen de celinhoud
blijft achter.

Dit is een bewuste v1-grens: sync per cel vraagt een fijnere operatie dan "vervang
de hele tabel" om te voorkomen dat twee mensen in verschillende cellen elkaar
overschrijven, en dat is ontwerpwerk voor een latere fase. De editor toont een
waarschuwing als een tabelia open is in een actieve samenwerkingssessie. →
[USER_GUIDE.nl.md](USER_GUIDE.nl.md#samen-aan-een-deck-werken)

## Veel ervan heeft nog nooit een echte server ontmoet

Een werklijst van wat gebouwd is, zijn eigen tests doorstaat, en nog nooit is
beproefd tegen een echte forge, een tweede besturingssysteem of een echt rapport
wordt bewust bijgehouden. Hij is in het Nederlands. →
[design/VERIFICATION.md](design/VERIFICATION.md)

## AI-assistentie brengt zijn eigen model mee, en spreekt geen MCP

Er wordt niets meegeleverd: AI-functies blijven donker tot je de app naar een
OpenAI-compatibel eindpunt wijst dat je zelf draait of afneemt. Twee vormen
daarvan zijn het waard om vooraf te weten. **Eén modelnaam bedient alle functies**
— tekstconcepten zowel als alt-tekst voor afbeeldingen — dus bij een model dat
alleen tekst kan, falen de afbeeldingsfuncties in plaats van minder goed te
werken. En OciDeck **is geen MCP-client of -server**; hem als zodanig aanbieden,
zodat een externe agent hem kan besturen, is ontworpen maar ongebouwd, en zou
sowieso geen manier zijn om een model aan te haken. →
[USER_GUIDE.nl.md](USER_GUIDE.nl.md#ai-assistentie-optioneel),
[design/AI_ASSIST.md](design/AI_ASSIST.md)

## De privacycheck is een hulpmiddel, geen garantie

Hij verkleint de kans dat persoonsgegevens onbedoeld naar buiten lekken. Hij
belooft niet dat alles gevonden wordt, en afbeeldingsscanning kan niet zien wat
een foto *voorstelt*. → [PRIVACY.md](PRIVACY.md),
[USER_GUIDE.md](USER_GUIDE.md#privacy-check)

## Schermafbeeldingen staan in de root-README

*(Gecorrigeerd 2026-07-28: hier stond "Er zijn geen schermafbeeldingen" — de
root-[`README.md`](../README.md) draagt nu schermafbeeldingen van de editor, de
presentator, grafieken, cockpit, tijdlijn, quiz, TLP-markering, donkere modus,
het privacypaneel en het exportvenster, en `docs/images/` bevat twaalf
afbeeldingen.)*

---

*Deze pagina vervangt de roadmap-sectie die vroeger in [FAQ.md](FAQ.md) stond —
een roadmap die niemand onderhoudt is erger dan geen. Wat gepland staat, wordt in
de issue-tracker beslist, in het openbaar.*

## Vereisten voor desktopvideo

MP4 gebruikt op Windows Media Foundation en de geïnstalleerde codecs.
YouTube/Vimeo vereist Microsoft Edge WebView2 Runtime en toestemming voor online
media in OciDeck. Linux gebruikt libmpv voor bestanden en WebKitGTK 4.1 met
GStreamer-codecs voor embeds. Linux decodeert standaard met software; grote
video’s kunnen daardoor meer CPU gebruiken. Debian-, RPM- en AUR-pakketten vermelden de
runtime-afhankelijkheden; gebruikers van AppImage en tarball installeren deze
zelf. Op Debian/Ubuntu:
`sudo apt install libmpv2 libwebkit2gtk-4.1-0 gstreamer1.0-plugins-good gstreamer1.0-libav`.
Flatpak bundelt libmpv en gebruikt WebKitGTK uit de GNOME-runtime.

De Windows/Linux-webview gebruikt een native venster boven de Flutter-weergave.
Daardoor werken overlays (ook diatitels) en uitsnijden beperkt. De native speler
wordt tijdelijk verborgen wanneer een dialoogvenster of andere route de dia
bedekt. Native video heeft een integratietest in
`integration_test/desktop_media_test.dart`; YouTube vereist daarnaast een
handmatige controle met een video die insluiten toestaat.
