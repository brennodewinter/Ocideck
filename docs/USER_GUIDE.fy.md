# OciDeck — Neislachwurk

> Masine-oersetting. Lês de oarspronklike technyske útlis yn de [Ingelske boarnetekst](https://pawprint.vigilis.online/LibreKAT/Ocideck/src/commit/3af77d4e2b1c92fdec4bfa4b42fbcbe69294627b/docs/USER_GUIDE.md).

> **Status:** aktuele funksjereferinsje · **Status lêst besjoen:** 2026-11-30 · **Publisearre troch:** Stichting LibreKAT

Brûk de [brûkershantlieding](USER_HANDBOOK.md) om te ynstallearjen OciDeck of meitsje jo earste presintaasje of dokumint. Brûk dizze referinsje om in funksje op te sykjen. Yn 'e app siket de sykknop boppe-oan dit dokumint.

<a id="contents"></a>

## Ynhâld

- [Iepenje of ynstallearje OciDeck](#open-or-install-ocideck)
  - [Browser](#browser)
  - [Windows](#windows)
  - [macOS](#macos)
  - [Ynstallearje op Linux](#installing-on-linux)
- [Presintaasjes oanmeitsje en iepenje](#creating-and-opening-decks)
- [Kommandopalet](#command-palette)
- [De menubalke (macOS)](#the-menu-bar-macos)
- [Opslach](#storage)
  - [OciServe bestannen en diele keppelings](#ociserve-files-and-share-links)
- [S3-bucket](#s3-bucket)
- [Git-repository](#git-repository)
- [Kontrôle fan ôfbyldingsrjochten](#image-rights-check)
- [WebDAV](#webdav)
- [Tegearre wurkje oan in presintaasje](#working-on-a-deck-together)
- [Diatypen](#slide-types)
- [De dialist organisearjen](#organising-the-slide-list)
- [Ofbyldings en mediareizen mei de presintaasje](#images-and-media-travel-with-the-presentation)
- [Ofbyldbibleteek](#image-library)
- [Opsjes per dia](#per-slide-options)
- [Ymportearjen OpenKAT rapporten](#importing-openkat-reports-desktop)
- [Presintaasjes ymportearje](#importing-presentations-powerpoint-keynote-impress)
- [Ferkearsljochtprotokol (TLP)](#traffic-light-protocol-tlp)
- [Privacykontrôle](#privacy-check)
- [Wat te dwaan mei in fynst](#what-to-do-with-a-finding)
- [Djipte - in behearferzje en in technyske](#depth-a-management-version-and-a-technical-one)
- [Kwisfragen neist de presintaasje](#quiz-questions-apart-from-the-presentation)
- [Twa ferzjes fan ien boarne](#two-versions-from-one-source)
- [Fertroulike gegevens weilitte](#redaction-leaving-data-out)
- [Presintearje](#presenting)
- [Eksportearjen](#exporting)
- [Tagonklikens](#accessibility)
- [AI-assistinsje (opsjoneel)](#ai-assistance-optional)
- [Ynformaasjefeiligensmodule (pentestrapporten)](#information-security-module-pentest-reports)
- [Managementsysteemmodule (ISO-foarútgongsrapportaazje)](#management-system-module-iso-progress-reporting)
- [eLearning-module (kursusmateriaal)](#elearning-module-course-material)
- [LibrePlan ferbining (opsjoneel)](#libreplan-connector-optional)
- [Dokuminten](#documents)
- [Markdown wize](#markdown-mode)
- [Transkripsje en opname](#transcription-and-recording)
- [Fideofergaderingen (Jitsi)](#video-meetings-jitsi)
- [Wat de browserferzje net kin](#what-the-browser-version-cannot-do)
- [Tema's en taal](#theming-and-language)
  - [Rijkshuisstijl](#rijkshuisstijl)

Mei OciDeck bouwe jo [Marp](https://marp.app/)-presintaasjes yn in dia-foar-dia-bewurker. Jo kieze in diatype, besjogge it resultaat fuort en presintearje op ien of twa skermen. Jo kinne eksportearje nei Markdown, PDF, PPTX, OpenDocument (ODP), LaTeX/Beamer, ien offline HTML-bestân mei ôfbyldings of in draachber `.ocideck`-pakket. Sjoch [Eksportearje](#exporting).

Presintaasjetriemmen bliuwe standert Marp-Markdown en binne ek yn oare Marp-ark te brûken. By it bewarjen fan in projekt set OciDeck in `.marprc.yml` neist de `.md`-triem. Dêryn stiet it oanmakke tema. Fier dit kommando út yn de projektmap:

```sh
marp deck.md -o out.html
```

Start Marp bûten de projektmap of mei `--no-config-file`, dan brûkt it it standerttema. Dêrby falt de yndieling mei twa kolommen fan `section.split` fuort. Sjoch [Triemformaat §1.1](FILE_FORMAT.md#11-marp-cli-config-marprcyml). *(Op 2026-08-27 kontrolearre mei de Marp CLI fia `make check-marp`, #1804.)*

Sa ferwurkje jo in presintaasje yn OciDeck.

```mermaid
flowchart LR
    New["Presintaasje meitsje of iepenje"] --> Edit["Diatypen kieze en ynhâld bewurkje"]
    Edit --> Preview["Fuortendaliks in foarbyld"]
    Preview --> Edit
    Edit --> Present["Op ien of twa skermen presintearje"]
    Edit --> Export["Eksportearje nei Markdown, PDF, PPTX, ODP, Beamer, offline HTML of in pakket"]
    Export --> Reuse["Yn OciDeck of mei in oar Marp-ark iepenje"]
```

<a id="open-or-install-ocideck"></a>

## OciDeck iepenje of ynstallearje

Yn de [brûkershantlieding](USER_HANDBOOK.md) steane de stappen foar de browser, Windows, macOS en Linux. Yn de browser kinne jo daliks begjinne. De buroblêd-app stipet lokale projektmappen en in apart publykfinster op macOS, Windows en Linux mei X11.

Gean yn de buroblêd-app nei **Ynstellingen → Oer OciDeck → Nije ferzjes** om te sjen oft der in update is. As jo dat ynstelle, freget OciDeck Pawprint op syn heechst ien kear deis nei in nije ferzje. Brûk foar in update deselde ynstallaasjerûte as de earste kear.

### Browser

[Iepenje OciDeck yn de browser](https://ocideck.librekat.nl/). Download jo wurk foardat jo it ljepblêd slute. By [Opsjonele browserkopyen](#optional-browser-copies) stiet hoe't jo ek in presintaasje yn dizze browser bewarje kinne.

### Windows

Kies it x64-ynstallaasjeprogramma op de [releaseside](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). Slút OciDeck foar in update. Brûke jo de draachbere ZIP, pak dan de nije ferzje út yn deselde boppelizzende map en ferfang de app-triemmen. Helje jo eigen wurk út in âldere app-map foardat jo dy map fuortsmite.

### macOS

Pak de ûndertekene ZIP út fan de [releaseside](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest) en ferpleats `OciDeck.app` nei de map mei apps. De ZIP wurket op Apple Silicon en Intel. Op Apple Silicon kinne jo OciDeck ek mei Homebrew ynstallearje.

```sh
brew tap librekat/ocideck https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck.git
brew install --cask librekat/ocideck/ocideck
```

Wurkje in Homebrew-ynstallaasje by mei `brew upgrade --cask ocideck`.

<a id="installing-on-linux"></a>

### Ynstallearje op Linux

Op de releaseside stiet in direkte Flatpak-download foar x86-64-Linux. Ynstallearje Flatpak fia jo distribúsje en foegje in boarne ta dy't de GNOME 50-runtime leveret, bygelyks mei `flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo`. Ynstallearje de runtime mei `flatpak install flathub org.gnome.Platform//50` en it pakket mei `flatpak install ./ocideck-linux-x86_64-<version>.flatpak`. Start de app mei `flatpak run com.dewinter.ocideck`. De runtime komt fan Flathub. De app komt fan de releaseside. De Flatpak-app kin by jo thúsmappen, netwurk, skerm, lûd en de Secret Service. Oare Linux-pakketten steane by de [release-downloads](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases).

<a id="creating-and-opening-decks"></a>

## Presintaasjes oanmeitsje en iepenje

- **Nij / Iepenje**: brûk it wolkomskerm of `Ctrl/Cmd + O`. Meardere presintaasjes iepenje yn **ljepblêden**. It iepenjen fan in presintaasje dy't al iepen is, springt gewoan nei it besteande ljepblêd - itselde bestân wurdt nea tagelyk yn twa ljepblêden laden, dus jo kinne net per ongelok twa net-syngronisearre kopyen bewurkje. **Iepenje** akseptearret sawol in platte Marp `.md` as in draachber `.ocideck` pakket (in zip mei de presintaasje en syn assets): kies ien fan beide en OciDeck pakt it pakket foar jo út - it slepen fan it bestân nei it finster docht itselde. **Mear as ien tagelyk**: hâld yn `Ctrl/Cmd` (of `Shift` foar in run) wylst jo op rigen klikke yn it iepen dialoochfinster, druk dan op *Iepenje (n)* - elk bestân komt yn syn eigen ljepblêd telâne, en it lêste wurdt it aktive ljepblêd. In gewoane klik iepenet dat iene bestân noch altyd direkt, lykas it altyd die. Efter *Blêdzje ...* nimt de systeembestânskiezer ek in meardere seleksje. *(Tafoege 2026-09-02, #1928: it pleatsen fan in stapel bestannen op it finster wurke al, mar it iepenje dialoochfinster soarge derfoar dat jo der ien kear per bestân trochhinne rûnen.)*
- **It wolkomskerm** beantwurdet de fraach dy't jo hawwe foardat jo ien fan 'e oaren hawwe. Under it logo seit ien rigel wat OciDeck makket (presintaasjes dy't gewoan bliuwe Markdown bestannen). Under *Nij* sitte de twa manieren om te begjinnen, neist elkoar en yn deselde aksintkleur: **Nije presintaasje** en **Nij dokumint**. Elke knop seit wat it makket, dus gjin fan beiden wurdt lêzen as de minste fan 'e twa. *(Korrizjearre 2026-08-19: in rigel ûnder de presintaasjeknop dy't brûkt wurdt om te rapportearjen hoefolle sjabloanen derachter wachten. In telling is net wat immen nedich hat op it iene plak dêr't ien ding te dwaan is - en hokker sjabloanen it binne, is wat de kiezer toant, ien klik fuort.)* In knop **foar brûkershantlieding** neist *Ynstellings* iepenet dit dokumint yn 'e ynboude lêzer. It siet eartiids trije klikken djip ûnder *Ynstellings → Dokumintaasje*, wat presys is wêr't immen dy't noch neat wit net sjocht.
- **Begjin fan in sjabloan**: it dialoochfinster foar nije presintaasjes biedt in trochsykbere katalogus fan útgongspunten. *In lege presintaasje* is standert en is krekt dat: ien lege dia. De titel dy't jo ynfiere bliuwt de presintaasjetitel (foarkant, tablabel, bestânsnamme) en wurdt net op in dia skreaun, dus neat op it skerm seit wat oant jo it sels ynfiere. De rest giet fan briefings oer shifts, presintaasjes oer feiligens en privacy, krisis- en flechttariedingssesjes, presintaasjes **oer beslútfoarming en budzjet, sjabloanen** **foar rolspesifike oerdracht en feiligens**, **sektorsjabloanen** foar de publike sektor, ûnderwiis en ferienings, en sjabloanen **foar tarieding op petearen**. De beslútfoarming- en budzjetset befettet de gearkomsten dêr't jild en go/no go op tafel lizze: in business case/ynvestearringsfoarstel, in budzjetpresintaasje, in beslútfoarmingsgearkomste mei in beslútlist en eigen aksjes, in sprintbeoardieling/demo, en in bedrigingsmodelleringssesje (berik, gegevensstreamen, fertrouwensgrinzen en bedrigingen per STRIDE-kategory). De rolspesifike set folget erkende metoaden út feilichheidskritysk wurk: medyske, soarch- en sosjale domeinpetearen (SBAR, (A)MIST-trauma, de WHO-sjirurgyske feiligenskontrôle, oerdracht fan ferpleechkundige skiften, de multydissiplinêre teamgearkomste, in famyljepetear oer soarch en soarchferliening, en in anonymisearre gefalbeoardieling yn it sosjale domein), de onboarding- en HR-libbensyklus (in 30-60-90 onboardingplan, ynlieding op 'e earste dei, buddy/mentorplan, offboarding, en in advysfersyk fan 'e ûndernimmingsried), loftfeart (de IMSAFE-fitnesskontrôle, in briefing foar bemanning/fertrek, in briefing foar passazjiers foar lytse fleantugen, in flechtdebriefing mei in TEM-weromsjoch, en in rapport oer just-culture-foarfallen), fysike feiligens en wurkplakfeiligens (in toolbox/LMRA-kontrôle, briefing oer eveneminten en mannichtefeiligens, evakuaasjeoefening en wurkfergunning), helptsjinsten (it rapport oer in grut ynsidint fan METHANE, GRIP-eskalaasje, in briefing foar de brânwacht foar ynsetten en oefeningen, en in beoardieling/debriefing nei aksje) en de briefing oer de maritime brêgepassaazje. De sektorsjabloanen omfetsje in foarstel fan 'e ried/bestjoer en in gearkomste foar ynwennerspartisipaasje foar de publike sektor, in ynformaasjejûn foar âlden en in staazjepresintaasje foar ûnderwiis, en in algemiene ledengearkomste (ALV) foar ferienings. De **peteartariedingsfamylje** begjint mei twa generike útgongspunten - it tarieden fan elk petear dat jo goed wolle hawwe, en it tarieden fan in *krúsjaal* petear (hege ynset, sterke emoasjes, it folgjen fan 'e *Krúsjale Gesprekken).* metoade) - neist de senario-spesifike sjabloanen (sollicitaasjegesprek, prestaasjebeoardieling, salarisûnderhanneling, freegje om mear ferantwurdlikens, in probleem op it wurk oankaart, in konflikt oplosse, krityk jaan of ûntfange, min nijs bringe, grinzen stelle, in gespannen relaasje, klant- en ferkeappetearen, leveransierûnderhannelings, in pitch, of stipe krije yn in gearkomste). De emosjonele senario's mei hege ynset binne yn deselde *Crucial Conversations-* metoade weefd; elk komt mei ynfolbere tariedingstabellen en in foarútgongschecklist. Alles is plakferfangende tekst dy't jo oerskriuwe mei jo eigen ynhâld.

  **De foarbylddia's yn in sjabloan besteane yn it Nederlânsk en Ingelsk.** De ynhâld fan in sjabloan is in bondele Markdown dokumint per taal, lêzen troch deselde parser dy't elke presintaasje iepenet: mei in Nederlânske ynterface krije jo it Nederlânske dokumint, mei elke oare ynterfacetaal de Ingelske. As jo ynterfacetaal gjin fan beide is, seit de kiezer dat boppe de list - en op it wolkomskerm seit de tooltip op *Nije presintaasje* itselde: de foarbylddia's sille Ingelsk wêze, wylst de namme en beskriuwing fan it sjabloan noch altyd jo eigen taal folgje. Dat de dia-ynhâld ophâldt by twa talen is in beslút, gjin fersin: sjabloanynhâld wurdt *jo* ynhâld op it momint dat de presintaasje makke wurdt, dus it bestiet as in dokumint per taal of hielendal net - it troch de ynterface-oersettingslaach útfiere soe meitsje dat wat in dokumint seit ôfhinklik is fan 'e menutaal wêryn it tafallich makke is. *(Korrizjearre 2026-07-23: oant #622 bestienen de foarbylddia's allinich yn it Nederlânsk, as koade ynstee fan as dokuminten.)*
- **Begjin mei in presintaasje dy't jo al hawwe**: a PowerPoint, Keynote of Impress triem kin omset wurde yn in bewurkbere triem OciDeck presintaasje — sjoch [Presintaasjes ymportearje](#importing-presentations-powerpoint-keynote-impress) foar wat dy konverzje wol en net oerlibet. It sit efter de opsjonele module *Importeren*, dus jo sille it net sjen oant jo dy ynskeakelje.
- **Iepenje fia URL**: kies **Iepenje fia URL…** — op it wolkomskerm, efter *Importeren…* yn it `…` menu, of fia it kommandopalet — en plak de keppeling nei in `.md` bestân (iepent as in presintaasje of in dokumint) of in `.ocideck` pakket. De browser kin it bestân allinich lêze as de server it talit (CORS); as it wegeret, OciDeck biedt oan om it adres troch te jaan oan syn eigen fetch-helper - allinich nei jo útdruklike tastimming, om't dy webside dan it folsleine adres sjocht. In presintaasje dy't ophelle is fan in webadres (de URL-ymport, of in `?deck=…` dielkeppeling op 'e webbuild) toant in **"Ekstern"** privacybadge yn 'e statusbalke; hâld de mûs oer de badge om de boarnehost te sjen. Presintaasjes dy't jo iepenje fan jo eigen skiif hawwe gjin badge.
- **Keppeling diele ( `?deck=…`)**: op 'e webbou kinne jo in keppeling meitsje dy't iepenet OciDeck *en* in presintaasje tagelyk:. `https://<host>/?deck=<url>` De boarne-URL moat **URL-kodearre** wêze, foaral as it in eigen query ( `?a=1&b=2`) of in `#` fragmint befettet - oars snije dy tekens de dielkeppeling koart. Kodearje it mei `encodeURIComponent()` yn JavaScript of in online encoder:

  ```
  https://ocideck.librekat.nl/?deck=https%3A%2F%2Fexample.org%2Fnotes.md
  https://ocideck.librekat.nl/?deck=https%3A%2F%2Fexample.org%2Fsearch%3Fq%3Dcat%26n%3D5%23section
  ```

  Nei in mei súkses iepene URL, OciDeck biedt **diele keppeling kopiearje**, dy't de korrekt kodearre keppeling op jo klamboerd pleatst. Sadree't de presintaasje iepene is, `?deck=` ferdwynt út 'e adresbalke - oars soe in opnij laden it bestân opnij ophelje as in ekstra ljepper. *(Tafoege 2026-11-08, #2826.)*
- **Markdown oanbean troch in webside**: op in ynset dy't it eksplisyt talit, kin in eksterne webside jo in oanbiede Markdown tekst (bygelyks fan in yntakformulier). OciDeck lit in tastimmingsprompt sjen dy't de oarsprong neamt; pas nei *Iepenje* giet de tekst troch deselde poarte as de plakte tekst - sjoch hjirboppe. *(Tafoege 2026-11-08, #2827.)*
- **Plak Markdown** As jo tekst yn in oare app stiet (in wiki, chat of AI-assistint), hoege jo it net `.md` earst as in bestân op te slaan. Kies **Plakke Markdown...** — op it wolkomskerm, efter *Importeren…* yn it `…` menu, of fia it kommandopalet — plak de tekst en klik op **Iepenje yn OciDeck** Mei `marp: true` yn 'e foarkant iepenet it as in presintaasje, sûnder as in dokumint, yn in nij ljepblêd sûnder in bestânspaad. De tekst giet nergens hinne: deselde feiligensscan en gruttelimyt jilde as foar in iepene bestân, mar gjin fersyk ferlit de app - sels net nei in server. *(Tafoege 2026-11-08, #2825.)*
- **Bewarje**: `Ctrl/Cmd + S`. Bewarje makket in skjinne projektmap neist jo `.md` ( `images/`, `data/`, `logos/`, `themes/`) beskikber en kopiearret aktiva deryn. Sjoch [`FILE_FORMAT.md`](FILE_FORMAT.md). Lettere opslachmaterialen materialisearje allinich nij tafoege ôfbyldings yn it ûnthâld; it feroarjen fan tekst wurdt net opnij lêzen en hasht troch it besteande ôfbyldingsargyf. Net-wizige generearre tema-, konfiguraasje- en sidecar-bestannen wurde net oanrekke.
- **Wylst in opslach rint,** feroaret de opslachchip oan de linkerkant fan 'e statusbalke yn in spinner dy't de bestimming neamt - *Bewarje...*, *Uploade nei WebDAV...*, *Uploade nei S3…*, *Committing nei git…* — en de knop 'Opslaan' yn 'e arkbalke is útskeakele oant it klear is. In opslach nei in server is ien upload per mediabestân, en in git commit is ferskate rûne reizen; op in trage line dy't eartiids net te ûnderskieden wie fan in fêstsittende app, sadat minsken wer en wer klikten. De bestimming wurdt neamd om't it jo fertelt oft jo jo skiif of jo ferbining de skuld jaan moatte.
- **Crash herstel**: net-opsleine wurk wurdt automatysk snapshot-makke en werom oanbean nei in ûnferwachte ôfsluting. De snapshot befettet de presintaasjetekst, jo brûkersnotysjes en de tekenlaach, sadat in presintaasje wêrop jo allinich tekene hawwe weromkomt mei de tekeningen derop. **Yn 'e browser is der hielendal gjin crash herstel** - gjin map om in snapshot nei te skriuwen - en de app seit dat ien kear, sa gau as jo jo earste bewurking meitsje. Wylst net-opsleine wurk iepen is, freget de browser ek om befêstiging foardat it ljepblêd slút; de formulearring fan dy fraach is fan 'e browser sels en kin net ynsteld wurde troch de app. Op it buroblêd freget it finster itselde sels.
- **Sporen op dit apparaat**: *Ynstellings → Beveiliging → Sporen op dit apparaat* lit sjen wat OciDeck hâldt lokaal en lit jo it fuortsmite: de resinte list (dy't it folsleine paad en de TLP-klassifikaasje fan elke presintaasje dy't jo iepene hawwe bewarret), de snapshots fan crash-recovery, en in folsleine reset dy't ek de git-wurkkopyen en de wachtwurden yn jo keychain wisket. Jo presintaasjes wurde nea oanrekke. It fuortheljen fan in git-ferbining nimt no syn wurkkopy mei - útsein as commits noch wachtsje om te wurden pushed, yn dat gefal OciDeck neamt se en freget earst.

<a id="optional-browser-copies"></a>

### Opsjonele browserkopieën

Yn 'e webferzje biedt **Bewarje de opsje** **"Download as in bestân"** of **"Bewarje yn browser"**. As jo kieze foar browseropslach, wurdt earst in warskôging iepene; annulearje of slút it om de presintaasje net opslein te litten. Befêstigje allinich nei't jo beskôge hawwe wa't tagong hat ta dit browserprofyl en hoe't jo in reservekopy bewarje sille. It bewarjen fan in bestân op 'e lokale skiif is feiliger: jo kontrolearje de tagong en reservekopylokaasje.

In browserkopy is in net-fersifere, selsstannich `.ocideck` pakket mei syn ynbêde media. Oare brûkers fan it profyl en skripts op deselde webside kinne it lêze. It wiskjen fan sidegegevens, privee blêdzjen of opslachdruk kin it fuortsmite. De app beheint kodearre browserkopyen ta **5 MiB yn totaal**. In mislearre opslach hâldt net-opsleine wizigingen as sadanich markearre; dit is in eksplisite opslach, net automatysk bewarje of crashherstel. Gewoane dokuminten brûke dizze presintaasje-opslachopsje net.

Iepenje **Ynstellings → Opslach → Presintaasjes opslein yn browser** om in kopy opnij te iepenjen of te wiskjen. Wer iepenjen brûkt de gewoane feiligenskontrôles foar pakketymport. Wiskjen freget om befêstiging; it weromsette fan app-ynstellingen bewarret dizze presintaasjes. Download of eksportearje in lokaal bestân foardat jo in kopy fuortsmite dy't jo noch nedich binne.

*(Tafoege 2026-11-08: presintaasjes binne net langer beheind ta tabgeheugen en downloads.)*

<a id="command-palette"></a>

## Kommandopalet

Druk op `Ctrl/Cmd + K` foar in trochsykbere list mei de gewoane aksjes - presintearje, eksportearje, bewarje, **ûngedien meitsje** en **opnij dwaan**, **fine**, in diagram tafoegje, fine en ferfange, de ôfbyldingsbibleteek, tusken markdown/fisuele modus wikselje, foarbyld fan folsleine presintaasje, nij ljepblêd, iepenje, pakket/URL-ymportearje, **presintaasje-eigenskippen**, ynstellings, **dizze brûkershantlieding**, **it fluchtoetsblêd**, en it ynstellen fan elk TLP-nivo. Begjin te typen om te filterjen (aksinten en lytse letters dogge der net ta), brûk `↑`/ `↓` om te ferpleatsen, `Enter` út te fieren en `Esc` te sluten. Aksjes dy't noch net beskikber binne (bygelyks eksportearje foardat jo bewarre hawwe, of ûngedien meitsje sûnder dat jo ûngedien meitsje kinne) bliuwe sichtber, mar griis. It palet is ek yn it `⋮` menu.

Undo en opnij dwaan wiene de opmerklike ôfwêzigen: se bestienen as twa lytse arkbalke-ikoanen en nergens oars, wylst it palet de plak is wêr't in funksje yn dizze app fûn wurdt.

<a id="the-menu-bar-macos"></a>

## De menubalke (macOS)

Op macOS de app hat in echte menubalke -**OciDeck, Triem, Bewurkje, Presintaasje, Finster, Help** — mei deselde aksjes dy't de arkbalke en it palet oanbiede, plus knippe/kopiearje/plakke/alles selektearje en de standert finsteritems. It bestiet om't op macOS De menubalke is wêr't jo útfine wat in programma dwaan kin sûnder al te witten wêr't jo sykje moatte. Items dy't in iepen presintaasje nedich binne, bliuwe sichtber en griis ynstee fan te ferdwinen.

Windows en Linux nim har finstermenu fan 'e buroblêdomjouwing en de browserbuild hat gjinien, dus dizze balke is macOS-allinnich. De folsleine list mei menu's en harren kaaien is te finen yn [SHORTCUTS.md](SHORTCUTS.md).

<a id="storage"></a>

## Opslach

Alles oer *wêr't jo presintaasjes lizze,* stiet ûnder *Ynstellings → Opslach*, as ien list: **Bestânsferbiningen**.

In ferbining is in plak dêr't jo presintaasjes weikomme en nei ta geane. Mappen op dizze kompjûter, WebDAV servers, S3-buckets en git-repositories sitte allegear yn dy iene list, mingd mei-inoar - om't de fraach dy't jo eins stelle is "wêr stiet it wurk fan dizze kliïnt?", net "hokker protokol is dit?". Jou elk in namme ( *Kliïnt A - Nextcloud*, *Privee* ) sadat jo se yn ien eachopslach útinoar hâlde kinne.

**De online soarten binne in module** (#570). WebDAV, S3 en git live efter de **Online opslach-** kaart op *Ynstellings → Útwreidingen (Extensions)*, standert útskeakele, sadat immen dy't dia's makke hat net trije servertypen oanbean wurdt foardat de earste dia bestiet - en om't in diel fan dy paden oant no ta meast bewiisd is tsjin testomjouwings, moat it kiezen dêrfan in beslút wêze, net in ûngelok; de kaart seit dat. As de module útskeakele is, biedt *Ferbining tafoegje* allinich lokale mappen; alles lokaal - bestannen, mappen, pakketten - wurket net feroare. As jo al in online ferbining konfigurearre hawwe, begjint de module **oan** (standert út is foar nije ynstallaasjes, net foar in wurkjende opset), en it útskeakeljen ferberget noait besteande ferbiningen, it git-menu of offline wurk yn 'e wachtrige: it foarkomt allinich dat *nije* online ferbiningen tafoege wurde.

It `…` menu folget itselde idee: **ien**  *Iepenje fan…* en **ien**  *Bewarje nei…*, net in pear per protokol. Beide begjinne mei deselde fraach - hokker ferbining - en dy fraach wurdt folslein oerslein as jo mar ien hawwe, sadat in opset mei ien server noait in kiezer sjocht.

**It opslaan giet werom nei wêr't de presintaasje weikomt.** Iepenje in presintaasje fanút in WebDAV tsjinner en de gewoane bewarje-knop (of `Ctrl/Cmd+S`) skriuwt it werom nei dy tsjinner, op itselde paad, yn itselde formaat. Itselde jildt foar S3 en git. Jo hoege noait te ûnthâlden hokker fan ferskate bewarje-kommando's oerienkomt mei wêr't jo it iepene hawwe - as jo dat ferkeard dogge, soe de bewurke ferzje op jo laptop bliuwe, wylst de tsjinner de âlde bewarre, en jo soene it net fernimme kinne.

*Bewarje nei…* is de útsûndering: it set de presintaasje mei opsetsin earne **oars. Brûk it om in presintaasje tusken ferbiningen te ferpleatsen of te kopiearjen.**

- **Foegje** ien ta mei *Ferbining tafoegje* en kies it type. In map is klear sa gau as jo it kieze; in WebDAV server, S3-bucket of git-repository iepenet syn ynstellings direkt, sadat jo se ynfolje kinne.
- **Folchoarder is wichtich.** Sleep ferbiningen mei de hânfet oan de linkerkant. De boppeste brûkbere ferbining *fan elke soarte* is de standert foar dy soarte: it is de bibleteek wêrfan it iepenjen en opslaan begjint, en de tsjinner dy't de app brûkt as er net freget. Dus it befoarderjen fan in ferbining is hoe't jo sizze "dizze kliïnt is wêr't ik no oan wurkje" - sûnder wat te wiskjen.
- **Elke rige lit syn status sjen**: de mapnamme, de serverhost, de namme fan 'e bucket, of `owner/repo`, yn grien as de ferbining brûkber is en griis as er noch net kompleet is. In healfolle ferbining bliuwt yn 'e list; it telt gewoan net as in brûkbere boarne.
- **De eksportmap** is wêr't eksport telâne komt. Lit it leech en se komme neist it presintaasjebestân telâne.

As in aksje in server nedich hat en jo mear as ien fan dat soarte hawwe, OciDeck freget hokker. Mei krekt ien freget it hielendal net, en in presintaasje dy't jo iepene hawwe fanút in ferbining bewarret werom nei dyselde ferbining sûnder te freegjen - dat jildt likefolle foar git as foar WebDAV Aksjes dy't ta in iepen presintaasje hearre (syn skiednis, syn ferzjes, resinsje, gearfoegjen, tagging) freegje noait: se folgje de repository wêr't de presintaasje weikomt. As jo dy ferbining wiske hawwe, OciDeck seit it ynstee fan te rieden nei in oar.

It opwurdearjen fan in âldere ferzje fereasket gjin wurk: jo bibleteken, jo WebDAV server en jo git repository wurde ferbiningen yn dy folchoarder, dus dejingen dy't standert wiene, bliuwe standert.

De netwurktypen wurde hjirûnder folslein beskreaun.

<a id="ociserve-files-and-share-links"></a>

### OciServe-bestannen en dielkeppelings

Kies **OciServe triemmen** op it wolkomstskerm of ga nei **Bestân → OciServe**. Meld jo oan yn de systeembrowser, kies jo organisaasje en iepenje in Markdown-bestân of in `.ocideck`-pakket. Jo kinne in passkey brûke as jo server dat stipet. OciDeck iepenet in lokale kopy. Bewarjen yn de bewurker skriuwt feroarings net werom nei jo organisaasje. Om yn de webferzje oan te melden mei in organisaasje-akkount moat dy OciDeck-webside OciServe stypje.

Mei de goede rjochten kinne jo njonken in publisearre bestân of map **Diele** kieze. De keppeling wiist nei de ferzje dy't op dat stuit op de server stiet. Kies wannear't de keppeling ferrint en foegje sa nedich in wachtwurd ta. Iepenje in krigen keppeling mei **Iepenje fia URL…** en folje it wachtwurd yn as de app derom freget. Meitsje in nije keppeling as de ûntfanger in nijere ferzje nedich hat.

## S3-bucket

Jo kinne presintaasjes yn in S3-bucket hâlde: AWS S3, of elke S3-kompatibele tsjinst - MinIO op jo eigen server, Ceph, Wasabi, Scaleway, Hetzner.

- **Stel it yn** op in S3-ferbining yn *Ynstellings → Opslach*: it **einpunt** ( `https://s3.eu-central-1.amazonaws.com`, of jo eigen `https://minio.example.org`), de **bucket**, de **regio**, en in **tagongskaai-ID** mei syn **geheime tagongskaai**. It geheim wurdt fersifere opslein yn 'e kaaisleutel fan jo bestjoeringssysteem, nea yn it ynstellingsbestân.
- **Adressearjen** bepaalt wêr't de namme fan 'e bucket yn 'e URL komt te stean. AWS wol it yn 'e hostnamme hawwe; de measte sels-hoste einpunten wolle it yn it paad hawwe. As in bucket dy't wis bestiet weromkomt as "net fûn", is dit hast altyd de ynstelling om te feroarjen.
- **Regio** docht der ta, sels as it derop liket dat it net sa wêze moat: in ferkearde regio wurdt ôfwiisd mei deselde flater as in ferkearde kaai. Tsjinsten dy't gjin eigen regio's hawwe, akseptearje `us-east-1`.
- **Foarheaksel** is opsjoneel en wurket as in map: folje yn `presentations` en it blêdzjen begjint dêr en presintaasjes komme dêr telâne.
- **In fertroud yntern einpunt** is nedich as it einpunt op in privee- of thúsnetwurk rint, wat normaal it gefal is foar jo eigen MinIO. Sûnder dat wegeret de SSRF-beskerming de ferbining.

**Iepenje en bewarje** fia *Iepenje fan…* en *Bewarje nei…* yn it bestânmenu - deselde twa yngongen dy't brûkt wurde foar elke soart opslach. In presintaasje dy't jo iepene hawwe fanút in bucket wurdt sûnder te freegjen werom bewarre yn dyselde bucket, krekt lykas it docht foar WebDAV en git. Jo kieze tusken ien `.ocideck` pakket en in flat `.md` mei syn assetmappen, krekt lykas foar WebDAV.

Ien ferskil mei de oare soarten is it wurdich te witten. S3 is objektopslach, gjin bestânsysteem, en de beskerming tsjin twa minsken dy't elkoars wurk oerskriuwe hinget ôf fan it einpunt dat *betingste skriuwen* stipet. AWS hat dat sûnt 2024 dien; oare ymplemintaasjes fariearje. Wêr't in einpunt dat net docht, OciDeck seit it ynstee fan stil oerskriuwe - simultane bewurking is dêr minder goed beskerme as op WebDAV.

<a id="git-repository"></a>

## Git-repository

Jo kinne presintaasjes iepenje fanút in git-repository - jo eigen Forgejo, foarearst. Elke bewarre ferzje bliuwt werom te heljen, wat in gewoane map jo net jaan kin.

- **Stel it yn** op in git-ferbining yn *Ynstellings → Opslach*: de server-URL ( `https://git.example.org`), de eigener (brûker of organisaasje), de namme fan 'e repository, en in **persoanlik tagongstoken**. Wikselje it token nei allinich dat repository dêr't jo forge it stipet; it paniel jout per forge oan hokker tagongsrjochten it nedich is - lêze en skriuwe op it repository, en foar GitLab `read_api` boppe-oan as jo de server-side sykje wolle. It wurdt fersifere opslein yn 'e keychain fan jo bestjoeringssysteem, net yn it gewoane ynstellingsbestân. In iepenbiere repository hat hielendal gjin token nedich.
- **Selshoste op in priveeadres**: selektearje **Fertroude ynterne server**, deselde beskerming as foar Nextcloud.
- **De statusline fan elke ferbining** hat trije steaten, net twa: *net ynsteld* (griis), *ynsteld mar nea hifke* (amber - it ynfoljen fan 'e fjilden is net itselde as witte dat se wurkje), en *wurke*, mei de datum en tiid yn 'e tooltip. In suksesfolle ferbiningstest wurdt ûnthâlden nei opnij opstarten. It feroarjen fan 'e server wisket it, om't it eardere resultaat oer wat oars gie; in *mislearre* test wisket neat, om't it allinich bewiist dat de ferbining no net wurket.
- **Tûke**: lit it leech en de ferbiningstest nimt oan wat de forge as standert rapportearret - dat is it gewoane gefal, en de ienige manier wêrop in repo `master` wurket sûnder dat jo it witte hoege. Folje wat yn en de test sil in net-oerienkomst oanwize, mar lit jo kar mei rêst.
- **Test de ferbining** foardat jo it opslaan. Ien oprop beantwurdet fjouwer fragen tagelyk, en elk antwurd liedt ta in mislearring dy't jo oars allinich by jo earste opslach tsjinkomme soene:
  - oft de repository hielendal berikber is mei dizze token;
  - **wat syn standerttûke hjit**. Der is gjin fjild hjirfoar, dus oars soe it bliuwe `main`- in repository oan `master` soe gewoan net wurkje. De test nimt oan wat de forge rapportearret en seit.
  - oft de repository noch leech is (goed - jo earste opslach follet it);
  - oft it token skriuwe mei. In allinnich-lêzen token wurdt werjûn as in warskôging ynstee fan in flater: de ferbining wurket, mar it opslaan soe letter mislearje.
- De git-yngongen hjirûnder ferskine allinich yn it `…` menu **as in repository konfigurearre is**. Oant dy tiid binne se ferburgen ynstee fan werjûn-mar-mislearjend, sadat it menu noait in aksje biedt dy't net slagje kin.
- **Wurk dat wachtet op in ferbining** wurdt werjûn yn 'e statusbalke, yn amber, mei in telling oer al jo git-ferbiningen. Bewarje wylst de forge net berikber is, hâldt de presintaasje op dizze kompjûter oant der wer in ferbining is; de balke is wat jo fertelt dat it der noch is. It bliuwt stil as neat wachtet, en it is net klikber - brûk *Wachtrige leechmeitsje* yn it `…` menu om it no te ferstjoeren.
- **Herstel fan âldere Git-konsepten.** De lokale opslach fan Git skiedt no ferbiningen op folsleine server-URL (ynklusyf poarte en paad), eigener, repository, forge-type en tûke. OciDeck lit âldere wurkkopieën en wachtrigen ûnoantaaste, om't har âlde kaai net bewiist hokker repository se hat. Se wurde net automatysk syngronisearre. As jo in ferbining of tûke letter bewurkje, lit it wurk ek yn it foarige opslachgebiet. De statusbalke en it Git-ynstellingspaniel warskôgje as gegevens ta gjin aktuele ferbining hearre. Wiskje de app- of browsersidegegevens net as jo dizze warskôging sjogge. Meitsje earst in reservekopy. OciDeck 's applikaasjegegevens op it buroblêd of de opslach fan 'e side yn 'e browser. In âldere buroblêdkloon stiet ûnder `git_clone/<old key>`, in offline wurkjende kopy ûnder `git_mirror/<old key>`; wurk yn 'e wachtrige en browserkonsepten steane yn app-foarkarren ûnder `git_outbox::` en `git_draft::` kaaien. Foar in kloon, kontrolearje `origin` yn `.git/config` en alle net-pushed commits. In wachtrige of konsept sûnder in kloon hat gjin sokke oarsprong: lit in behearder de presintaasjebestannen fan 'e reservekopy weromhelje, de ynhâld ynspektearje, en kies dan eksplisyt de juste repository mei *Bewarje nei…*. Syngronisearje in âlde wachtrige net direkt mei in nije ferbining. Iepenje in presintaasje opnij nei it feroarjen fan syn Git-ferbining; *Bewarje nei…* bliuwt beskikber as jo mei opsetsin in oare bestimming kieze.
- **Iepenje** fia it `…` menu ( *Iepenje fan…*, kies dan de repository): de presintaasje wurdt ophelle, kontrolearre troch deselde feiligensscan as elke oare presintaasje, en iepene. In repository is net-fertroude ynfier - as it út jo eigen forge komt, wurdt it net fertroud. De lokale Git-wurkkopy wiist symboalyske keppelings ôf yn in presintaasje en yn paden wêr't OciDeck skriuwt of wisket bestannen. Ferfang in keppeling mei in gewoan bestân yn 'e repository foardat jo trochgean; keppelings nei in oare lokaasje yn deselde repository wurde ek ôfwiisd.
- **Ofbyldings yn in Git-presintaasje:** ôfbyldings dy't al as repository-aktiva opslein binne, reizgje mei de presintaasje. Nije ôfbyldings dy't jo selektearje of plakke OciDeck wurde staged troch de app en kinne tafoege wurde by it opslaan. In lokaal bestânspaad dat yn in Git-presintaasje skreaun is, wurdt net lêzen of uploaden; selektearje dy ôfbylding yn OciDeck as jo it taheakje wolle.
- **Bewarje** mei de gewoane knop Bewarje, of *Bewarje nei…* om earne oars te publisearjen: de presintaasje wurdt weromskreaun as ien commit - de markdown, de ôfbyldings en media, dy't krekt sa't it iepenjen se lêst yn 'e dielde pool geane, de keppele diagramgegevensbestannen en jo notysjes. In presintaasje dy't jo fanút git iepene hawwe, biedt syn eigen namme en wurdt op syn plak bywurke; in nije presintaasje wurdt publisearre troch in namme te kiezen (it wurdt `decks/<name>`). As immen de tûke ferpleatst hat sûnt jo it iepene hawwe, wurdt it bewarjen wegere, sadat jo har wurk net oerskriuwe - opnij lade en bewarje opnij.
- **Elke laach fan in gewoane presintaasje reizget nei git.** In commit befettet `deck.md`, de ôfbyldings **en** de fideo en audio yn 'e dielde pool, de keppele kaartgegevensbestannen, jo notysjes, de tekeningen dy't makke binne op jo dia's ( `deck.ink.json`, #541), de oan 'e kant set privacybefiningen ( `deck.dismissals.json`, #651) en - foar in pentestrapport - de MIAUW-beslissing ( `deck.miauw.json`, #756). In set-aside is in beoardielingsbeslissing oer it rapport, dus in twadde resinsint dy't de presintaasje iepenet fanút it repository, besprekt net opnij wat in kollega al beoardiele hat; de oardielen fan twa resinsinten fusearje per uny, lêste feroaring wint per befining. De beslissing folget deselde redenearring: ûntheffingen en befêstigingen fusearje per uny per eask, it beslút dat it lêst nommen is wint, en it ynlûken fan ien is sels in beslút dat de gearfoeging oerlibet - in ûntheffing dy't in resinsint krekt ynlutsen hat, komt net stilswijend werom fan 'e oare kant. De segel en hantekening reizgje ek ( `deck.seal.json`, #541): in fersegele rapport dat weromkomt fan in repository lêst noch altyd as fersegele. Git bewarret it segel; wat de seal *betsjut* - it rapport is fêstige en allinich-lêzen - de app sels bewachtet. Ien earlike notysje: de hash fan 'e seal dekt it orizjinele `.md` bestân, dus in presintaasje dy't iepene wurdt fanút git toant syn seal as "net ferifiearber hjir" ynstee fan falsk yntakt - ferifiearje tsjin it orizjinele bestân, krekt as by in `.ocideck` pakket. *(Korrizjearre 2026-07-23: in fersegele presintaasje waard eartiids direkt wegere op in wurktûke - wêrtroch't it hielendal gjin wei nei in repository liet, en de wegering wurdt ynlutsen.)*  *(Der wie hjir eartiids in blokkearjende "net alles reizget" dialooch dy't telde wat efterbleau. It krimp mei elke laach dy't learde te reizgjen - media, kaartgegevens, notysjes - en mei de tekeningen oan board hie it gjin wiere line mear foar in gewoane presintaasje, dus it is fuort: in warskôging dy't mear listet dan eins mis giet, is ien dy't minsken leare om hielendal te ûntslaan.)*
- **Dyn notysjes reizgje, en de notysjes fan dyn mei-auteurs fusearje.** De notysjes steane neist de presintaasje yn it repository as `deck.user-notes.json`, dus twa minsken dy't notysjes skriuwe op ferskillende dia's hâlde beide harren eigen as har wurk byinoar komt. Twa minsken dy't de *selde* In notysje is in oprjochte ûnienigens en git sil dat sizze. It wiskjen fan jo lêste notysje ferwideret it bestân, sadat in notysje dy't jo wiske hawwe net weromkomt de folgjende kear dat jo de presintaasje iepenje.
- **Dyn tekeningen reizgje, en fusearje troch gear te foegjen.** De annotaasjelaach leit neist de presintaasje as `deck.ink.json`. Twa minsken dy't op deselde presintaasje tekene hawwe, wiene it net iens - se tekenen beide - dus as har wurk byinoar komt, wurde de streken fan beide kanten bewarre. Wissen is de ienige útsûndering mei tosken: in wiske streek wurdt ûnthâlden as wiske, dus bliuwt it fuort, sels nei in gearfoeging mei ien dy't it noch hie. In wisking dy't weromkomt is slimmer as ien dy't net wurket, om't jo it ferdwine seagen.
- **Ferlies jo ferbining by it opslaan** en de tekst fan 'e presintaasje wurdt lokaal bewarre en yn 'e wachtrige pleatst ynstee fan te mislearjen - jo sjogge "opslein, syngronisearret as jo wer online binne". De wachtrige oerlibet it sluten fan 'e app; it wurdt leech by jo folgjende suksesfolle opslach en fia *Syngronisearje no* yn it `…` menu. In ôfbylding dy't jo tafoegje wylst jo offline binne, wurdt gearfoege en befêstige as de wachtrige syngronisearret, sadat in opnij ferbining de heule presintaasje krijt - útsein as jo de app earst slute (in net-opsleine ôfbylding yn it ûnthâld oerlibet in opnij starte net, deselde limyt dy't in gewoane opsleine presintaasje al hat). Jo tekst is altyd feilich.
- **Hokker forge**: kies it **forge-type** op 'e git-ferbining yn *Ynstellings → Opslach* — Forgejo/Gitea, GitHub, of GitLab — neist de server-URL, eigener en repository. Alles hjirûnder wurket itselde, wat jo ek kieze; allinich it token ferskilt (in persoanlik tagongstoken yn alle trije, mar elk neamt it wat oars). Op GitLab kin de presintaasjeblêder gjin bestânsgruttes sjen litte: de list befettet se net.
- **Yndieling**: in repository befettet in protte presintaasjes ûnder `decks/<name>/deck.md`, mei ôfbyldings dy't dield wurde yn ien `assets/` pool, sadat deselde ôfbylding ien kear opslein wurdt.
- **Bewurkjen bart op in konseptbranch - *Uitbrengen ter review…*.** As jo in presintaasje bewurkje dy't iepene is fanút git, komme jo opslach net direkt op 'e haadbranch telâne. De earste opslach fan in bewurkingsronde begjint in datearre *konseptbranch* ( `decks/<name>/<date>`) en elke opslach giet dêrhinne; jo hoege it noait te neamen of te kiezen. Dit wurket itselde op 'e REST- en native-git-flakken, en bliuwt offline-feilich - in ronde kin begjinne op in flak en de branch wurdt foar jo makke by opnij ferbining. As it klear is, iepenet *Uitbrengen ter review…* yn it `…` menu in pull-oanfraach fan jo konsept nei de haadbranch, sadat it beoardiele wurde kin foardat it útgiet; jo krije de keppeling werom. As jo organisaasje in TLP-releaseplafond ynsteld hat, wurdt de release kontrolearre tsjin de **strangste** klassifikaasje oeral yn 'e presintaasje (in inkele `TLP:RED` dia telt), en in presintaasje oer it plafond wurdt wegere foardat wat pushed wurdt.
- **Gearfoegje it konsept en registrearje de ferzje - *Konsept gearfoegje…* en *Ferzje fêstlizze…*.** Sadree't de resinsje klear is, gearfoegt *Konsept gearfoegje…* it pull-oanfraach yn 'e haadtûke (jo kinne it de konsepttûke opskjinmeitsje litte) en set jo ljepper werom op 'e haadtûke, sadat jo folgjende bewurking in nije ronde begjint. *Ferzje fêstlizze…* registrearret dan de ferzje dy't jo presintearre hawwe as in releasetag ( `decks/<name>/vX`) op 'e haadtûke - deselde ferzjes *dy't Fersies…* listet en iepenet allinich-lêzen. It opnimmen fan in ferzje giet troch deselde klassifikaasjekontrôle as it frijjaan foar resinsje, dus in ferzje kin nea tagged wurde foarby syn plafond.
- **As immen oars tagelyk bewurke hat, wurdt it gearfoege.** By it opslaan moatte jo net mear werom nei de fernijing. OciDeck fergeliket wêr't jo mei begûn binne, wat jo derfan makke hawwe, en wat sy derfan makke hawwe, en fusearret de twa. Bewurkings oan ferskillende dia's, identike bewurkings en opnij folchoarder oplosse fansels en jo opslach giet gewoan troch. Allinnich dia's dy't jo beide oars feroare hawwe - of wêr't ien fan jimme wiske hat wat de oare bewurke hat - wurde jo as kar per dia presintearre, mei jo eigen ferzje bewarre oant jo kieze. It wurk fan gjin fan beide kanten wurdt fuortsmiten. As de klassifikaasje fan 'e presintaasje ferskilt, wint de strangere fan 'e twa. Dit wurket sawol yn 'e browser as op buroblêd mei native `git`; op buroblêd wurdt it in echte merge-commit, sadat `git log` de twa wurklinen byinoar komme te sjen.
- **Native git (buroblêd):** as jo `git` (2.37 of nijer) ynstalleare hawwe, toant de git-ferbining yn *Ynstellings → Opslach* it, en OciDeck hâldt in echte kloon fan 'e repository. Dan **is elke opslach in echte lokale commit** - duorsum en offline: bewurkje bûten in netwurk, bewarje sa faak as jo wolle, en elke commit wachtet om te pushen as jo opnij ferbine ( *Syngronisearje no*, of automatysk by jo folgjende suksesfolle opslach). As immen de tûke ferpleatst hat wylst jo offline wiene, wurdt jo commit feilich op jo masine bewarre en wurdt de syngronisaasje fêsthâlden ynstee fan har wurk te oerskriuwen. Op it web, of in buroblêd sûnder `git`, wurdt it REST-paad hjirboppe brûkt en feroaret neat. Op macOS De kontrôle siket earst nei de kommandorigel-ark fan Xcode, sadat jo noait frege wurde om wat te ynstallearjen. Sadree't in presintaasje op dizze manier fanút git iepene is, toant *Git-skiednis...* yn it `…` menu de tiidline fan commit, mei in badge op elke commit om oan te jaan oft it al yn 'e forge is of noch wachtet om te pushen.
- **Iepenje in eardere ferzje — *Fersies…*.** As in presintaasje as in ferzje útbrocht is, listet *Fersies…* yn it `…` menu dy ferzjes op, mei de nijste earst. Kies ien om it **allinich-lêzen** te iepenjen: in momintopname fan hoe't de presintaasje der by dy útjefte útsjocht, om nei te sjen — net iets dat jo oerslaan kinne, dus it besjen fan in âlde ferzje kin jo hjoeddeistige wurk noait oerskriuwe. Dit wurket ek yn 'e browser.
- **Fergelykje twa ferzjes - *Fergelykjen…*.** Yn dyselde list kinne jo *mei Fergelykjen…* twa ferzjes kieze en sjen wat der tusken feroare is: dia's tafoege, fuorthelle, feroare of ferpleatst. In presintaasje hat gjin dia-ID's, dus dia's wurde oerienkommen op har ynhâld - in identike dia wurdt herkend, sels as er ferpleatst is, en in opnij formulearre dia wurdt werjûn as ien *feroare* yngong ynstee fan in tafoeging plus in wisking. Foar in feroare dia toant *Ferskillen* de twa neist elkoar mei de ferskillende fjilden neamd.
- **Sykje yn elke presintaasje - *Sykje yn alle presintaasjes…*.** Fyn en ferfange wurken binnen de presintaasje dy't jo iepen hawwe; dit siket yn elke presintaasje yn 'e repository. Elke treffer neamt de presintaasje en de dia wêrop it stiet, mei de rigel wêryn it fûn is, sadat jo in foarbygongende fermelding kinne ûnderskiede fan 'e dia dy't jo eins woenen. Kies in treffer en dy presintaasje iepenet. Twa dingen sil it jo fertelle ynstee fan te ferbergjen: as in presintaasje net lêzen wurde koe, wurdt it neamd as oerslein (de treffers dy't jo sjogge binne noch altyd echt), en as d'r mear treffers wiene dan passend, seit it dat ynstee fan de list stil te knippen. Op buroblêd, as de repository lokaal kloond wurdt, lêst it `git grep` allinich de presintaasjes dy't de term eins befetsje - folle rapper dan elkenien te lêzen. Sûnder in lokale kloon (yn 'e browser) freget it op GitLab de eigen koadesykaksje fan 'e forge hokker presintaasjes oerienkomme en lêst allinich dy; dat paad is yndeks-basearre, dus in presintaasje dy't mominten lyn feroare is, is miskien noch net opnommen - it dialoochfinster seit dat as dat it gefal is. As gjin fan beide beskikber is, falt it werom op it scannen fan elke presintaasje, dêrom rint it as jo op Sykje drukke *-* net wylst jo typen. (Gitea/Forgejo hat hielendal gjin API foar koadesykjen, en dy fan GitHub komt allinnich oerien mei hiele wurden, dus it soe stil in presintaasje misse dy't jo troch in fragmint socht hawwe - beide fertrouwe dêrom op `git grep` of de folsleine scan.)
- **Hokker presintaasjes brûke in ôfbylding — *Ofbyldings yn 'e repository…*.** Ofbyldings wurde ien kear opslein en dield troch elke presintaasje dy't se brûkt, dus foardat jo ien oanreitsje, is it nuttich om te witten wa't der noch mear fan ôfhinklik is. Dit oersjoch listet elke ôfbylding yn 'e repository mei de presintaasjes dy't dernei ferwize. Trije antwurden binne mooglik, en it ferskil is wichtich: in presintaasje brûkt it; gjin presintaasje brûkt it mear, mar in *útbrochte ferzje* docht it noch (it fuortheljen soe in ferzje dy't jo al presintearre hawwe, brekke); of neat ferwiist der hielendal nei. Dy lêste groep wurdt ûnderoan neamd as in suggestje — it is wat dizze tûke sjen kin, en in oare tûke brûkt se miskien noch. As in presintaasje of in útbrochte ferzje net lêzen wurde koe, wurdt de suggestjelist folslein ûnthâlden en seit it oersjoch hokker net lêsber wie, om't de ûnlêsbere de ienige brûker fan in ôfbylding wêze koe en in wiskjen net ûngedien makke wurde kin. It fuortheljen fan in ôfbylding bliuwt in hânmjittige hanneling; dit skerm fertelt jo allinich wat jo fuortsmite soene.
- **In repository is in fertrouwensgrins.** Elkenien dy't it lêze kin lêst *elke* presintaasje dêryn, dus brûk ien repository per kliïnt, engagement- of klassifikaasjenivo - de tagongsrjochten fan 'e forge binne wat se skiedt, net OciDeck.

Net leuk WebDAV, dit wurket ek yn 'e browserferzje.

<a id="image-rights-check"></a>

## Kontrôle fan ôfbyldingsrjochten

De opsjonele útwreiding **Ofbyldingsrjochten** helpt in repositorybehearder ôfbyldings te finen dy't miskien in rjochtenbeoardieling nedich binne. Skeakelje it yn ûnder *Ynstellings → Útwreidingen (Extensions) → Ofbyldingsrjochten*. It is standert útskeakele.

Dit is in warskôgingssysteem, gjin auteursrjochtútspraak. De kontrôle rint lokaal, uploadt gjin ôfbyldingsbytes en docht gjin reverse-ôfbyldingssykjen. It kin ûntbrekkende of ferrûne lisinsjebewiis, ynbêde auteur-/auteursrjocht-/lisinsjemetadata en bekende stockbibleteekmarkers yn bestânsnammen werkenne. It kin gjin auteurskip, de territoriale omfang fan in lisinsje, sitaatrjochten, tastimming of earlik gebrûk fêststelle. In skjin resultaat betsjut dêrom allinich dat dizze lokale regels gjin reden fûnen om te warskôgjen.

Der binne twa manieren wêrop in beoardieling makke wurdt:

- **By tafoeging.** Wylst de útwreiding ynskeakele is, wurdt in ôfbylding dy't nij tafoege is oan 'e dielde pool tidens in git-opslach beoardiele yn deselde commit.
- **Oer de repository.** Kies *Afbeeldingsrechten kontrolearje...* yn it `…` menu, selektearje in ynstelde git repository, en OciDeck kontrolearret elke stipe ôfbylding hjirûnder `assets/` op syn standerttûke. Untbrekkende of ferâldere beoardielingen wurde ynset as *Scanôfbyldingsrjochten*; aktuele resultaten wurde opnij brûkt.

De resinsjedialooch is in wachtrige, gjin modale blokker. Foar elk krekt sinjaal kin in behearder **Jildige rjochten oantoand**, **Falsk posityf** of **Net brûke** opnimme en kin in notysje tafoegje. De earste twa besluten ferwiderje dy warskôging; *Net brûke* lit it bewust sichtber. OciDeck foeget it beslút ta oan de beoardieling en befêstiget it as *Beoardielingsrjochten*, sadat in oare behearder itselde resultaat sjocht en de kontrôlehistoarje beskikber bliuwt. As in lettere scan in materieel oar sinjaal fynt, wurdt dat nije sinjaal net ûnderdrukt troch de eardere akseptaasje.

It útskeakeljen fan de útwreiding ferberget de menuaksje en stoppet de beoardieling fan nij tafoege ôfbyldings. Besteande beoardielingen en besluten fan behearders bliuwe yn 'e repository; it útskeakeljen fan in brûkersynterface-útwreiding wisket nea auditgegevens. De records steane op `.ocideck/asset-assessments/<sha256>.json`, apart fan in presintaasje, om't ien gearfoege ôfbylding troch ferskate presintaasjes brûkt wurde kin.

Foar ûnderhâld of CI, fier út `dart run tool/scan_asset_rights.dart [repository]`. Foegje `--json` (of `--format=json`) ta foar masine-lêsbere útfier. Iepen befiningen meitsje it kommando net mislearjen: se fereaskje minsklik oardiel. Útgongsstatus 2 betsjut dat ien of mear ôfbyldingsbestannen net lêzen wurde koene, sadat de ronde ûnfolslein wie.

<a id="webdav"></a>

## WebDAV

Jo kinne in map brûke op in WebDAV server as boarne foar presintaasjes en aktiva. Nextcloud is de meast foarkommende, mar elk WebDAV tsjinner wurket.

- **Kies it servertype** op 'e WebDAV ferbining yn *Ynstellings → Opslach*. Dit is it ienige ding dat ferskilt tusken servers - it protokol hjirûnder is gewoan WebDAV hoe dan ek:
  - **Nextcloud of ownCloud** — fier allinich de URL fan 'e server yn ( `https://cloud.example.com`). It DAV-paad ( `/remote.php/dav/files/<username>`) wurdt foar jo ôflaat.
  - **Oar WebDAV server** - der is gjin paad om te rieden, dus it paad dat jo yn 'e server-URL ynfiere *is* de WebDAV woartel ( `https://dav.example.com/dav/files`).
- **De URL plakke Nextcloud lit sjen dat it goed mei dy** giet. Nextcloud toant de folsleine DAV URL ( `https://cloud.example.com/remote.php/dav/files/jan/Presentaties`) yn syn eigen ynstellingsskerm, en dat is wat de measte minsken hjir plakke. Op de *Nextcloud* servertype soe it paad oars stilwei fuortsmiten wurde - ynklusyf in submap dy't jo fan doel wiene te bewarjen. OciDeck sjocht no de foarm en biedt oan om it op te splitsen: server, brûkersnamme en submap elk yn har eigen fjild. It is in knop, gjin automatyske herskriuwing, en fjilden dy't jo sels al ynfold hawwe, wurde mei rêst litten.
- **Folje de rest yn**: jo brûkersnamme, jo wachtwurd en in opsjonele submap. Oan Nextcloud, brûk in **app-wachtwurd** (meitsje ien oan ûnder *Ynstellings → Feiligens* ) ynstee fan jo oanmeldwachtwurd. Brûk **Ferbining testje** om it te kontrolearjen foardat jo it opslaan. It wachtwurd wurdt fersifere opslein yn 'e kaaisleutel fan jo bestjoeringssysteem, net yn it gewoane ynstellingsbestân.
- **Sels-hostede / thústsjinner**: as de tsjinner op in privee- of LAN-adres rint, selektearje dan **Fertroude ynterne tsjinner** - oars wurdt de ferbining wegere (deselde beskerming dy't foarkomt dat in presintaasje ynterne hosts berikt).
- **In selsûndertekene sertifikaat** is gewoan op in sels-hoste server. As de ferbiningstest op it sertifikaat mislearret, brûk dan **Sertifikaat besjen**: OciDeck lit jo sjen wa't it útjûn hat, oant wannear't it jildich is, en syn SHA-256-fingerprint. Fergelykje dy fingerprint mei wat jo eigen server rapportearret - as se oerienkomme, prate jo mei de juste masine - en kies dan **Fertrouwe**.

  Allinnich dat iene sertifikaat wurdt fertroud, net "wat selsûndertekene": it sertifikaat fan in ôflústerer is ek selsûndertekene. As de tsjinner syn sertifikaat letter ferfangt, OciDeck freget opnij, om't fan 'e kant fan' e app in fernijing en in oanfaller identyk lykje.

  Itselde jildt foar in sels-hoste S3-einpunt en in sels-hoste forge: elke ferbining hat syn eigen fêstmakke sertifikaat.
- **Iepenje** fia it wolkomskerm of it `…` menu ( *Iepenje fan…*, kies dan de tsjinner): blêdzje troch de map en kies in `.ocideck` pakket of in Marp `.md`. It bestân wurdt ynladen, kontrolearre troch deselde feiligensscan as elke oare presintaasje, en iepene yn in ljepblêd.
- **Bewarje werom** mei de gewoane bewarjeknop - in presintaasje fan WebDAV giet werom nei WebDAV Brûk *Bewarje nei…* ( `…` menu) om it earne oars te pleatsen. Kies in doelpaad en in formaat: in inkele **`.ocideck` pakket** (ien bestân, ynklusyf aktiva) of in **flat `.md` plus syn aktivamappen** ( `images/`, `themes/`, …) spegele yn deselde map. In presintaasje iepene fan WebDAV ûnthâldt wêr't it weikomt, dus it opslaan suggerearret de oarspronklike lokaasje.
- **As immen oars dêr earst kaam**: it werom bewarjen nei it bestân dat jo iepene hawwe giet allinich troch as dat bestân sûnt net feroare is op 'e server. As dat sa is, krije jo in kar - *Bewarje as* (beide ferzjes bewarje) of *Oerskriuwe* (harres fuortsmite). Neat wurdt stil oerskreaun. Servers dy't gjin ferzje (in `ETag`) melde, kinne net kontrolearre wurde; dêr hâlde jo it âlde gedrach fan in gewoane skriuwfunksje.

<a id="working-on-a-deck-together"></a>

## Tegearre wurkje oan in presintaasje

Twa of mear minsken kinne deselde presintaasje tagelyk bewurkje, salang't it mar op in **WebDAV** boarne (Nextcloud, of hokker oar WebDAV tsjinner). It kommandopalet ( `Ctrl/Cmd + K`) biedt dan **"Samenwerking starten"** (begjin in sesje dêr't oaren meidwaan kinne) en **"Deelnemen aan samenwerking"** (doch mei oan ien dy't al begûn is foar dizze presintaasje); as jo *meidwaan* kieze as noch nimmen in sesje begûn hat, seit dat jo dat gewoan. Wylst in sesje rint, biedt it palet ynstee allinich **"Samenwerking verlaten"** om te ferlitten. Dizze yngongen ferskine allinich foar in presintaasje dy't iepene is fan WebDAV; in presintaasje op jo eigen skiif, in S3-bucket of in git-repository hat gjin dielde plak om mei-auteur te wurden.

De bewurkings geane troch in lyts wurkgebiet neist de presintaasje op itselde WebDAV tsjinner, net fia de `.md` sels, sadat it bewarre bestân net oanrekke wurdt wylst in sesje rint. Omdat dat wurkgebiet útwiksele wurdt troch polling, wurdt de feroaring fan in mei-auteur nei in koarte fertraging werjûn ynstee fan op it momint dat se it typen. *(Tafoege 2026-07-31: dizze asynchrone, WebDAV-basearre foarm fan ko-auteurskip is wat der hjoed de dei bestiet.)*

**Allinnich de persoan dy't de sesje begûn hat, bewarret it dielde bestân.** De bewurkings fan elkenien oars binne live yn 'e sesje, mar se berikke de dielde presintaasje allinich as de starter - de *eigener* - it bestân bewarret. As jo meidien hawwe en op bewarje drukke, OciDeck fertelt jo dat en hâldt jo wurk yn 'e sesje oant de eigener it bewarret.

**As de eigener him ôfmeldt** - de app slút, of de ferbining ferliest - komt ien fan 'e oerbleaune dielnimmers yn aksje en hâldt de sesje geande, sadat de groep trochgean kin mei bewurkjen. In koart berjocht fertelt dy persoan dat se de sesje no fêsthâlde en dat harren feroarings net bewarre wurde oant de eigener werom is; yn 'e tuskentiid wurdt der neat nei it dielde bestân skreaun. **As de eigener weromkomt**, nimme se de sesje opnij oer (in berjocht kundiget it oan) en is it opslaan wer fan harren. In weromkommende eigener begjint de sesje net opnij en ferliest it wurk dat dien is wylst se fuort wiene net.

Dizze ferfanger is in 'best-in', gjin garânsje. As twa minsken de sesje tagelyk oernimme, kin ien fan harren úteinlik in werjefte krije dy't stilwei fan dy fan elkenien oars ôfdriuwd is oant se de presintaasje opnij iepenje - dus as in oerdracht rommelich oanfielt, ferfarskje dan om der wis fan te wêzen dat jo de dielde steat sjogge. En jo sitte noait fêst: in mei-auteur dy't syn eigen kopy hâlde wol, kin **de sesje ferlitte** - it opslaan is fuortendaliks wer fan har - of **in pakket eksportearje** ( `.ocideck`), dat de folsleine bewurkbere presintaasje en de ôfbyldings befettet, nettsjinsteande wa't de sesje hat.

*(Fuortsmiten 2026-11-03: twa paragrafen hjir beskreaune dielnimmersferifikaasje mei fingerôfdrukken en in identiteitsherstelsleutel ûnder *Ynstellings → Realtime gearwurking*, en neamden it fuortheljen fan in Matrix-akkount. Dy rûte is ûntworpen `design/SELF_ENCRYPTED_RELAY.md` mar net boud - gjin fan dy kommando's of ynstellingen bestiet yn 'e app. De sesje hjirboppe, oer de WebDAV map neist de presintaasje, is wat OciDeck docht hjoed, en it draacht gjin OciDeck-nivo fersifering.)*

**Bewurkingen yn tabelsellen wurde net syngronisearre.** As jo in sel yn in tabeldia bewurkje tidens in sesje, berikt dy feroaring de oare dielnimmers net - de titel en alle oare fjilden fan deselde dia dogge dat wol, mar de selynhâld sels net. In nije dia dy't jo ynfoegje komt foltôge oan; allinich *bewurkingen* oan besteande sellen bliuwe lokaal. De bewurker toant in warskôging as dit fan tapassing is. Dit is in bekende beheining: syngronisaasje op selnivo hat finerkorrelige operaasjes nedich as it hjoeddeistige model biedt, en is pland foar in lettere faze. *(Tafoege 2026-08-27.)*

<a id="slide-types"></a>

## Diatypen

Foegje in dia ta en kies in type: **titel**, **seksjeferdieling**, **opsommingstekens**, **twa opsommingstekenkolommen**, **opsommingstekens + ôfbylding**, **twa ôfbyldings**, **ôfbyldingsgroep**, **grutte ôfbylding**, **fideo**, **sitaat**, **tabel**, **boarnekoade**, **diagram** (balke, horizontale balke, stapele balke, horizontale stapele balke, kombinaasje, line, gebiet, taart, donut, spider/radar, fersprieding, wetterfal, waarmtekaart/risikomatrix, of doel-en-aktueel - plus acht statistyske typen as de Procesverbetering-module oan is; *korrizjearre 2026-08-30, dit sei seis wylst `chartTypeRequiresProcesverbetering` it acht neamd waard, en de eigen seksje fan 'e module fierderop seit acht* ), **cockpit** (in dashboard fan ynstrumintmeters yn loftfeartstyl), **fraach** (in kwisdia, yn njoggen soarten - seis dêrfan binne ynteraktyf by it presintearjen; *korrizjearre 2026-09-06, dit sei seis soarten foardat de eLearning-module tafoege waard `matching`, `hotspot` en `fillIn`* ), **tiidline** (in animearre tiidline fan datearre barrens), **skoarekaart** (in pear koptekstsifers, elk neist de figuer út it foarige rapport), **karmenu** (blokken dy't elk nei in oare springe dia, as in raster, in list of in ring, #1162), en **frij Markdown** Elke kaart yn 'e kiezer lit in miniatuer wireframe fan 'e yndieling sjen, en **ûnder it raster stiet de útlis fan wat de mûs- of toetseboerdfokus nei wiist** - dus jo kieze op in sin ynstee fan op in wireframe en ien wurd. Deselde sin is wat in skermlêzer op 'e kaart sels oankundiget. De dialooch wurket folslein mei it toetseboerd ( `Tab`/ `Enter` om te kiezen, `Esc` om te annulearjen). Elk type hat in tawijde bewurker oan 'e linkerkant en in live foarbyld oan 'e rjochterkant. Jo kinne it type fan in besteande dia op elk momint feroarje fanút it **TYPE-** kontrôle yn 'e bewurkerkoptekst: it iepenet deselde kiezer, sadat it tafoegjen en opnij typen fan in dia altyd presys deselde set typen biedt. Diatypen **foar prosesferbettering**, **behearsystemen** en **eLearning** ferskine as jo de oerienkommende útwreiding ynskeakelje. Jo kinne noch [besteande dia's foar ynformaasjefeiligens](#information-security-module-pentest-reports) iepenje en bewurkje.

Net wis wêr't in diatype foar is? De kiezer fertelt it jo al foardat jo kieze (hjirboppe), en dêrnei werhellet de lytse knop **"Wat kin ik hjir dwaan?"** boppe-oan de bewurker de hint foar it selektearre type (bygelyks hoe't jo CSV-gegevens yn in diagram ymportearje kinne, hoe't jo in fideo bysnije kinne, of hoe't jo in tabel út in spreadsheet plakke kinne). It ynfo-ikoantsje neist de **TLP-** kiezer fan in dia leit út dat dia's dy't boppe it nivo fan 'e presintaasje klassifisearre binne, weilitten wurde as jo presintearje of eksportearje. De koptekst fan 'e bewurker hâldt alles op ien strip: de type- en stylkiezers, dy hint, in kompakte **kwaliteitschip** (de kleur lit de status sjen; hâld de mûs deroer of iepenje it foar de tellingen) en in tandwielknop foar **dia-ynstellingen** - de minder brûkte opsjes per dia (audio, logo, fuottekst, timing, de [sprong nei in oare dia](#non-linear-order-jump-to-another-slide-1162), TLP). Elk wreidet krekt ûnder de strip út; in ynstelde TLP per dia wurdt werjûn as in lyts badge op it tandwiel, sadat de klassifikaasje yn ien eachopslach sichtber bliuwt.

Tekstfjilden stypje inline Markdown ( `**bold**`, `*italic*`, `` `code` ``, `[links](…)`). Frij-Markdown Dia's renderje ek ôffrede koade mei syntaksismarkearring, `$…$`/ `$$…$$` LaTeX-wiskunde en ```` ```mermaid ```` diagrammen (rendered yn foarbyld, presintator, PDF/PPTX en HTML-eksport).

Brûk foar in dia **mei opsommingstekens + ôfbyldings** **Ofbylding lofts** yn 'e bewurker om de ôfbylding links en de opsommingstekens (of rike tekst) rjochts te pleatsen. Lit de skeakel út foar de bekende tekst-lofts, ôfbylding-rjochts-yndieling. De breedtekontrôle fan it ôfbyldingspaniel jildt foar de kant fan 'e ôfbylding yn beide yndielingen. De kar wurdt bewarre yn 'e presintaasje as de opsjonele `<!-- ocideck_split_image_side: left -->` opmerking; presintaasjes sûnder hâlde de ôfbylding rjochts. Foar in dia **mei twa ôfbyldings wikselt** **Swap-ôfbyldings** de lofter- en rjochterôfbyldings út, ynklusyf har ûnderskriften, alt-tekst, útsnijpuntpunten. In dia **mei ôfbyldingsgroepen** befettet in ûnbeheind oantal ôfbyldings op ien dia (#2838): yn 'e bewurker kieze jo de yndieling - **it raster** lit se allegear tagelyk neist elkoar sjen, **it** stapelt se mei lytse offsets en tidens in presintaasje lit elke klik ien ôfbylding op 'e stapel falle (lykas it dellizzen fan krantekoppen, de earste dêr al). Foegje ôfbyldings ta út 'e bibleteek, jou elk syn eigen alt-tekst, en feroarje of ferwiderje se per rige. Statyske eksporten litte altyd alle ôfbyldings sjen; de stapel falt allinich yn it skerm fan 'e live presintator en beamer, en brûkers mei fermindere beweging sjogge de ôfbyldings sûnder de fal en panielbreedtes. De bewarre Markdown brûkt noch altyd it gewoane `![bg left:…]` en `![bg right:…]` ôfbyldings, dus is der gjin ekstra yndielingsmarker foar dy aksje.

<a id="bullets-and-lists"></a>

### Opsommingstekens en listen

In dia mei opsommingstekens hat in opsjonele titel en subkoptekst en in list dy't jo rige foar rige bewurkje: **Enter** foeget in opsommingsteken ta, **Tab** / **Shift+Tab** ynspringt, sleep de handgreep om opnij te foljen. De liststylkiezer wikselt de hiele list tusken gewoane **opsommingstekens**, **nûmere**, in **kontrôlelist** (finkjes mei in opsjonele foarútgongsbalke) en **rike tekst** (in frije-Markdown lichem). Gewoane kogels kinne in stip of in kattepoatmarker brûke.

Foar **opsommingstekens** en **opsommingstekens + ôfbylding**, skeakelje **Stap-foar-stap** (stap foar stap) yn 'e dia-editor yn om ien haadpunt per foarútklik of toetsoanslach te sjen litten. De dia begjint mei de titel en elke fêste ôfbylding; subpunten ferskine mei har haadpunt. Werom ferberget it lêst iepenbiere punt, en foarút ferlit de dia pas as alle punten sichtber binne. Ferburgen punten behâlde har romte, sadat de yndieling stabyl bliuwt. It publyksfinster folget deselde stappen. De bewurker en statyske eksporten litte alle punten sjen; rike-tekst-dia's behâlde har besteande sidenavigaasje. De ynstelling wurdt bewarre mei de dia. Aldere presintaasjes bliuwe alles tagelyk sjen litte.

**In rike-tekst-lichem dat net past, rint troch nei in folgjende side.** De tekst wurdt earst skaalber makke om de dia te foljen; allinich as it foarby de lêsbere flier krimpe moat, wurdt it yn siden opdield. Alle siden diele ien lettergrutte - de grutte fan 'e folste side - sadat it trochblêdzjen de letters net springe lit, en de titel en subkop ferskine allinich op 'e earste side. De ferdieling wurdt útwurke by it renderjen, fanút it tema (it lettertype en de keamer dy't in logo of fuottekst opeasket) op 'e fêste 16:9 diagrutte, sadat neat deroer opslein wurdt yn 'e `.md`: feroarje it tema en deselde tekst kin ien side mear of minder nedich hawwe.

Hokker side jo besjogge wurdt werjûn yn 'e eigen chrome fan it programma, nea op 'e dia: de foarbyldkoptekst lêst `7 / 24 · Pagina 2 / 3`, de kontrôlebalke fan 'e presintator lit itselde sjen neist it dianûmer, en sawol de pylktoetsen fan 'e foarbyld as de folgjende/foarige fan 'e presintator geane troch de siden foardat se nei de folgjende dia geane. *Oant 2026-07-22 `1 / 3` waard in badge tekene yn 'e rjochter boppeste hoeke fan 'e dia sels. It telde opnij fan ien op elke dia wylst it publyk nei dia 7 fan 24 seach, en it is fuorthelle.*

Yn 'e **PDF- en PPTX-** eksport wurdt elke side skreaun as in eigen dia op folsleine grutte, dus in fuottekst mei sidenûmers telt de fuortsettingssiden tegearre mei al it oare. *Korrizjeare 2026-07-22: dêrfoar makke de eksport de earste side fan sa'n dia wer en liet de rest sûnder dat te sizzen út it bestân wei.* Presintearjen wurdt net beynfloede - dêr bliuwe de siden siden fan ien dia. De **HTML-** eksport skriuwt sa'n dia **ien kear**, mei de hiele tekst deryn: de sidesplitsing is in eigenskip fan OciDeck 's eigen rendering en dêr stiet neat oer yn 'e Markdown om te reprodusearjen.

**In ôfbylding yn 'e tekst.** Set in ôfbylding op in eigen rigel yn in rike teksttekst en it wurdt dêr tekene, yn 'e stream fan 'e tekst:

```markdown
What we found on the third day:

![The login screen, with the error message in red](images/login.png)

The message names a user account that does not exist.
```

Jou it de grutte oan lykas Marp dat docht, mei `w:` en `h:` tusken fjouwerkante heakjes — `![Login screen w:600 h:400](images/login.png)`. Dy sifers telle yn Marp syn eigen mjitte, wêrby't in dia 1280 breed is, dus itselde `w:600` betsjut itselde yn 'e app en yn' e HTML-eksport. Lit it `w:` wei en de ôfbylding brûkt de folsleine breedte fan 'e tekstkolom; lit `h:` it wei en it krijt in fêst fakje dat in kwart fan 'e diabreedte heech is. Dat fakje is bewust útwurke út 'e Markdown en net fan 'e ôfbylding: de sidesplitsing moat witte hoefolle romte de ôfbylding ynnimt foardat in bestân lêzen is, en in fak dat feroaret doe't de ôfbylding oankaam soe de tekst springe litte. Binnen it fak wurdt de ôfbylding skaalber makke - nea bysnien, nea útrekt - dat jildt ek `h:` foar hoe't jo it heger of koarter meitsje. Alles oars tusken de heakjes is gewoane alt-tekst, wat ek is wat oare teksten Markdown lêzers meitsje fan it `w:`/ `h:` diel.

Allinnich in ôfbylding dy't allinnich op syn line stiet wurdt op dizze manier tekene; ien yn 'e midden fan in sin bliuwt tekst, sadat in sin nea yn twaen brutsen wurdt troch in ôfbylding. De ôfbylding reizget mei de presintaasje lykas elke oare (sjoch *Ofbyldings en media reizgje mei de presintaasje* ), en op in dia dy't ynsteld is om **te redigeren** wurdt it fuorthelle tegearre mei de oare media fan 'e dia.

**In plakt dokumint yn haadstikken opsplitsen.** Plak in lang dokumint yn in rike teksttekst en de `#` kopteksten komme yn 'e midden fan ien dia telâne. Yn Marp `#` *is* in de titel fan in dia, dus sa'n koptekst liket op in titel sûnder ien te wêzen, en jo kinne dat haadstik net op himsels ferpleatse, oerslaan of presintearje.

In rigel boppe it tekstfak seit dêrom hoefolle dia's it splitsen opleverje soe, mei in knop **Splits op haadstikken** (Split op haadstikken). Elk haadstik wurdt in eigen dia mei de koptekst as titel; in `##` direkt ûnder sa'n koptekst wurdt de subkoptekst fan dy dia. Wat foar it earste haadstik kaam, bliuwt op 'e dia dêr't jo al op wiene, mei syn besteande titel. It is ien bewurking, dus ien ûngedien meitsjen set alles werom.

It bart allinnich as jo freegje. In presintaasje dy't hjoed kopteksten yn in lichem hat, iepenet moarn net feroare - herstrukturearjen by it lêzen fan it bestân soe stil feroarje wat jo skreaun hawwe. In `##` bliuwt in koptekst *binnen* de dia, en in `#` binnen in ôfsletten kodeblok is boarnekoade en splitst net. De knop wurdt net oanbean op in dia mei opsommingstekens mei ôfbylding: wêr't dy ôfbylding moat komme is in kar dy't allinich jo meitsje kinne.

**Groepskoppen ("tussenkoppen").** Om de opsommingstekens fan ien dia te splitsen yn fisueel skieden groepen - de *moarns* en *middei* fan in aginda, foar- en neidielen - klikje jo op **Tussenkop tafoegje** (Groepskop tafoegje), of feroarje in rige yn ien mei de skiedingsknop oan de linkerkant. In groepskop wurdt werjûn as in fet aksintlabel boppe in tinne line; lit de tekst leech foar in **wurdleaze skiedingsteken** - allinich de line, in gewoane brek tusken twa groepen. Kopteksten hawwe gjin opsommingsteken, seleksjefakje of nûmer, en telle net mei foar de list. Se wurkje itselde op gewoane, nûmere en kontrôlelistlisten en yn yndielingen mei twa kolommen en opsommingstekens-mei-ôfbylding, en se reizgje mei de presintaasje yn 'e `.md` (sjoch FILE_FORMAT § Opsommingstekens).

**Ofbyldingsopropen.** Op in dia mei opsommingstekens mei ôfbylding kinne jo elke opsommingsteken keppele oan in marker op 'e ôfbylding - in pin (nûmere stip) of in regio (omrande rjochthoek). Iepenje de **Opsommingsteken** -bewurker fanút de opsommingstekens-mei-ôfbylding-bewurker, klik op in opsommingsteken en klik dan op 'e ôfbylding om it doel te pleatsen. Elke opsommingsteken krijt in ferwizingsletter (A-Z) dy't oan 'e ein fan 'e opsommingsteken ferskynt as `(A)`; de marker op 'e ôfbylding hat deselde letter.

It **beskriuwingsfjild** is wat in skermlêzer lêst. It wurdt net op 'e dia tekene, mar it is ek gjin privee notysje: it is gewoane ynhâld. OciWacht scant it lykas elke opsommingsteken, en redigeret it as de dia ynsteld is op *redigeren*, en it reizget nei de HTML-eksport, de LaTeX-notysjes en - nij - de alt-tekstslot fan PPTX en ODP, sadat de betsjutting net ferlern giet by in ûntfanger dy't de ôfbylding net sjen kin. Skriuw it as wat jo graach ferstjoere soene.

Trije presintaasjemodi binne beskikber: **Pins** (nûmere punten), **Gebieden** (Regio's - omskreaune rjochthoeken mei dimmen bûten), en **Pijlen** (Pylken - pylken fan in fêste rail oan 'e linkerrâne fan' e ôfbylding nei elk doel). Yn pylkmodus krijt in puntdoel in pylk nei it punt; in regiodoel krijt in omskreaune rjochthoek mei de pylk dy't einiget op syn linkerrâne. De LaTeX/Beamer-eksport degradearret pylken nei pins plus de tekstuele ferwizing.

Standert binne elke opsommingsteken en syn markers sichtber fan it momint dat de dia ferskynt. Skeakelje de iepenbieringsmodus nei **Stap-foar-stap** (Stap foar stap) om se ien klik tagelyk te iepenbierjen tidens in presintaasje: de dia iepenet allinich mei de titel en ôfbylding, en elke klik foarút bringt ien opsommingsteken plus al syn markers tagelyk te sjen. Efterút ferberget se yn omkearde folchoarder. Statyske eksport (PDF, PPTX, HTML, LaTeX) lit altyd alles sjen - de stapstatus is allinich sesje-.

<a id="large-image"></a>

### Grutte ôfbylding

Ien ôfbylding follet de dia as eftergrûn. Selektearje **Ofbylding slidefollend** (dia-opfoljend) om de ôfbylding de hiele dia **te dekken, wêrby't alles wat bûten it frame falt, bysnien wurdt - handich foar foto's mei folsleine útrin. Lit it út om de** **folsleine** ôfbylding te sjen litten (letterbox as it aspekt ferskilt); de **zoomkontrôle** skaalje it dan fan râne-oan-râne-passing nei lytser, of ynzoomd foarby it frame. In opsjonele titel-overlay kin der boppe-op sitte.

**De ôfbylding oanpasse.** As in ôfbylding bysnien is (dia-opfoljend of ynzoomd) en it ferkearde diel wurdt werjûn, klik dan op **Ofbylding oanpasse** (Ofbylding oanpasse). In live bewurker iepenet mei de ôfbylding yn syn slot: **sleep** de ôfbylding om te kiezen hokker diel yn sicht bliuwt, **zoom** mei de skúf tusken de twa fergrutglêsikoanen, en draai de ôfbylding in kwart tagelyk mei **Linksom** / **Rechtsom** (tsjin de klok yn / mei de klok yn). Deselde knop is op 'e titelachtergrûn, it paniel mei opsommingstekens en ôfbyldings, en elke ôfbylding fan in dia mei twa ôfbyldings (ôfstâns-/URL-ôfbyldings kinne net op dizze manier oanpast wurde).

**Gjin fan 'e trije rekket dyn ôfbylding oan.** It útsnijen en it ynzoomen bewarje in fokuspunt en in skaal yn 'e presintaasje. `.md`. **Rotearjen skriuwt in draaide kopy** neist it orizjineel - `foto.jpg` wurdt `foto.r90.jpg` — en rjochtet de dia derop, sadat it bestân dat jo deryn brocht hawwe der noch is, en elke oare dia of presintaasje dy't it brûkt, wurdt net beynfloede. De kopy wurdt skreaun as jo op drukke **Klaar** (Klear); **Annulearje** (Annulearje) skriuwt neat.

Draai deselde ôfbylding nochris en de hoeke sammelet him op yn ien kopy ynstee fan te stapeljen: in oar kwart fan `foto.r90.jpg` jout `foto.r180.jpg`, nea `foto.r90.r90.jpg`. Draai it hielendal werom en de dia wiist gewoan wer nei it orizjineel. Rotaasje wurdt allinich oanbean foar in ôfbylding. OciDeck kin neist skriuwe: net foar in bondele foarbyldôfbylding en net foar ien dy't laden is fan in URL, wêr't de knoppen ôfwêzich binne ynstee fan te mislearjen.

*(Oant 30 augustus 2026 oerskreau it rotearjen jo bestân - gjin ûngedien meitsjen, gjin kopy, en in ôfbylding dield troch ferskate presintaasjes dy't yn allegear ynlevere waarden. Dat is wat feroare is; de redenearring stiet yn [design/IMAGE_ROTATION.md](design/IMAGE_ROTATION.md) .)*

**Ien ding dat rotaasje net mei him bringt: ôfbyldingsoproppen.** It doel fan in oprop wurdt opslein tsjin de ôfbylding sa't it wie, dus nei in beurt wize de markers nei de ferkearde dielen. Plak de oproppen neidat jo de oriïntaasje ynsteld hawwe, of ferpleats se letter.

***(Korrizjearre 2026-08-30: dizze alinea sei dat jo op Bijsnijden** klikke moasten , in knop dy't dat label net yn ien fan 'e fiif bewurkers hat, en sei dat it dialoochfinster "it ôfbyldingsbestân nea opnij skriuwt", wylst de rotearjeknoppen yn datselde dialoochfinster krekt dat dogge.)*

<a id="choice-menu-slides-1162"></a>

### Keuzemenu-dia's (#1162)

In **karmenu** feroaret in dia yn in set *blokken* dy't elk nei in oare dia springe - de ynteraktive tsjinhinger fan 'e [útspringmenu](#non-linear-order-jump-to-another-slide-1162). Yn 'e bewurker bouwe jo de blokken ien foar ien op: typ in **label**, foegje in ien-rigel **Uitleg** ("Beskriuwing") derûnder ta as it helpt, kies de doeldia ûnder **Springt nei** ("Sprong nei") út in list mei dia's fan 'e presintaasje op koptekst, en foegje opsjoneel in ôfbylding ta. In blok dat jo sûnder doel litte is gewoan in tekstblok. Jo typen of sjogge noait in anker - jo kieze in dia, en de app hâldt de keppeling stabyl, sels as jo de koptekst fan dy dia feroarje of de presintaasje opnij foldogge.

**De yndieling.** Boppe-oan de bewurker biedt **Indeling** ("Layout") trije foarmen foar deselde blokken: **Raster** ("Grid" - kaarten yn in raster, de standert en dejinge dy't de measte blokken op in dia past), **Onder elkaar** ("List" - ien breed blok per rige, rêstich en maklik te lêzen) en **In een sirkel** ("Circle" - de blokken op in ring om it midden, lykas in draaiknop). It is in presintaasjekeuze, net ynhâld: it wikseljen feroardet de blokken en feroaret neat dat jo typt hawwe. *(Tafoege 2026-08-18.)*

**Kategoryen.** In lang menu kin opdield wurde yn groepen mei deselde **tuskenkoppen** (groepskoppen) dy't de opsommingsdia's brûke. **Kategory tafoegje** ("Kategory tafoegje") foeget ien ta; de earste kear dat jo dat dogge, wurde de blokken dy't jo al hiene sammele ûnder in kategory mei de namme *Algemeen* ("Algemien"), sadat de balke nea iepenet mei in groep dy't net neamd wurdt. Elk blok krijt dan in útklapmenu **Kategory** ("Kategory") om it te ferpleatsen. It opheffen fan in kategory (de mapknop neist de namme) hâldt de blokken en ferpleatst se nei de oanbuorjende kategory - it fuortheljen fan in koptekst moat gjin wurk fuortsmite. By it presintearjen wikselt in balke mei kategorypillen boppe de blokken tusken de groepen, en it beamerfinster folget de kar fan 'e presintator. In menu sûnder groepskoptekst toant hielendal gjin balke. *(Tafoege 2026-08-18.)*

By it presintearjen wurde de blokken werjûn yn 'e kleuren fan it tema (blokken dy't springe hawwe in subtile aksintrâne en in pylk); de ôfbylding fan in blok sit as in lyts fjouwerkant neist it label mei de útlis derûnder. **Klik of tik op in blok en de presintaasje springt nei dy dia.** Omdat in sprong deselde rûtehistoarje brûkt as de útsprong, bringt **werom** jo werom nei it menu wêr't jo wei kamen. As de doeldia letter wiske wurdt, hâldt it blok gewoan op mei springen - gjin flater, mar de kwaliteitskontrôle fertelt jo it wol, sadat jo it net op it poadium fine. Nei in oare dia gean set it menu werom nei syn earste kategory.

**Fan it toetseboerd.** By it presintearjen `Tab` (en `Shift + Tab` om werom te gean) rint de kategoryen en dan de blokken; `Enter` of de spaasjebalke folget de sprong of wikselt tusken kategoryen, en `Escape` jout de toetsen werom nei de dia, sadat jo direkt fierder kinne. Alles wat fokus hat, krijt in dúdlike aksintring. In menu is dêrom brûkber sûnder mûs - mei in klikker, of mei in skermlêzer, dy't de blokken as knoppen oankundiget. *(Tafoege 2026-08-18.)*

**Mear blokken as der passe.** Elke yndieling hâldt de tekst lêsber. As der gjin fierdere blokken mear passe sûnder dat it type te lyts wurdt, toant de dia de blokken dy't wol passe en set in **+n-** tegel dernei foar de rest. Lês dat as in teken dat it menu te fol is foar dizze foarm: kies **Raster** (dat de measte blokken op ien dia befettet) of ferdiel it yn **kategoryen**. Neat dat jo typt hawwe giet ferlern - de blokken bliuwe yn it bestân en ferskine wer sa gau as der romte is. *(Tafoege 2026-08-18: sechstjin blokken waarden eartiids yndrukt ta in typegrutte fan fjouwer piksels - yntakt en ûnlêsber.)*

Yn it `.md` bestân binne de blokken gewoan Markdown keppeling-opsommingstekens - in `- [Label]` opsommingsteken wêrfan de keppeling nei it anker fan 'e doeldia wiist, opsjoneel folge troch ` — the description` en troch `![](mem:…)` foar de ôfbylding - sadat in menu in lêsbere list mei keppelings bliuwt yn elke Markdown werjouwer; allinich it `<!-- _class: menu -->` token markearret it as in menu foar OciDeck, mei `menu-list` of `menu-circle` derneist as jo ien fan 'e oare twa layouts kieze. In menu dat jo makke hawwe foardat de layouts bestienen, hâldt syn bestân krekt sa't it wie.

De **HTML-eksport** tekenet deselde blokken yn deselde yndieling, en dêr binne se echte keppelings op 'e side: klik op in blok en de side rôlet nei dy dia. Kategoryen wurde kopteksten mei har blokken derûnder ynstee fan pillen - in eksportearre side hat gjin presintator om se oan te drukken. (De PDF-eksport toant deselde ôfbylding, printe ynstee fan klikber; de LaTeX-eksport skriuwt de blokken as in list per kategory, sûnder de blokôfbyldings.)

<a id="source-code-slides"></a>

### Boarnekoade-dia's

Kies in programmeartaal foar syntaksismarkearring (of "gewoane tekst") en plak jo koade. It wurdt werjûn as in "koadeblêd" wêrfan de eftergrûn, tekstkleur en **monospace-lettertype** komme fan it aktive **stylprofyl** (bygelyks Courier). Skeakel **syntaksiskleuring** út om it heule blok yn ien kleur te sjen - bygelyks heldergrien op swart foar in klassike CRT-terminal-útstrieling. De tekst wurdt op grutte brocht om it paniel te foljen - grutter as der romte is, lytser foar lange fragminten. Opslein as in ôffrede koadeblok yn 'e Markdown.

<a id="tables"></a>

### Tabellen

De earste rige is de koptekst. Druk op `Tab` om nei de folgjende sel te gean - op 'e lêste sel wurdt in nije rige groeid. `Enter` ferpleatst nei de sel hjirûnder (en groeit in rige ûnderoan); `Shift+Enter` of `Cmd+Enter` foeget in rigelbrekken yn 'e sel yn ( `<br>` yn 'e Markdown Om besteande gegevens yn te bringen, **plakke in tabel yn in sel** mei `Ctrl/Cmd+V` (of `Shift+Insert`): in seleksje kopiearre fan in spreadsheet (Excel, Numbers, LibreOffice Calc, Google Sheets), CSV-tekst (skieden troch komma's of puntkomma's), of in markdown-tabel follet it raster fan dy sel ôf, en foeget rigen en kolommen ta as nedich. Gewoane tekst - sels in sin mei in komma deryn - wurdt noch altyd yn mar ien sel plakt. As der gjin tekst yn 'e sel selektearre is, `Ctrl/Cmd+C` wurdt it heule raster as TSV kopiearre. De kompakte arkbalke boppe de tabel foeget in kolom yn links of rjochts fan 'e sel wêryn jo binne sûnder de kursor út 'e tabel te heljen. In tabelslide mei it logo yn hûsstyl hâldt it heule logofak leech, sadat sellen noait troch it mark tekenje.

Markearje **ferrûne datums** yn ' *e opsjes per slide* om elke sel mei in datum foar hjoed read te kleuren. OciDeck wurket dit út tsjin de dei dat jo presintearje, dus in presintaasje dy't trije moannen letter weromkomt, markearret syn eigen ferrûne deadlines ynstee fan te beweare dat alles op skema is - d'r is gjin "te let" dat jo kinne typen, om't in flagge dy't jo typen befriest op wat wier wie op 'e dei dat jo it skreaunen. Allinnich **jjjj-mm-dd** telt as in datum; `05-08-2026` binne twa ferskillende dagen ôfhinklik fan wa't it skreaun hat, en in deadline is in minne plak om trije moannen ferkeard te wêzen. De ynstelling is standert útskeakele, om't in tabel mei histoaryske datums oars folslein read wurde soe, en in warskôging dy't oeral is, warskôget foar neat.

Standert kin in tabel allinnich yn 'e bouwer feroare wurde. Om it ek live bewurke te litten tidens in presintaasje, selektearje **Tabel bewurkber by presintaasje** yn *opsjes per dia* (allinich werjûn op tabeldia's). Sjoch [In tabel bewurkje by presintaasje](#editing-a-table-while-presenting).

<a id="charts"></a>

### Diagrammen

Kies in type en in titel, en fier dan gegevens yn it raster yn: de earste kolom binne de labels, elke fierdere kolom is in neamde searje. It raster brûkt deselde toetsen as in tabel: `Tab` rint troch de sellen en lit in rige groeie op 'e lêste sel, `Enter` beweecht nei ûnderen, en `Ctrl/Cmd+V`/of `Shift+Insert` plakt yn in sel in spreadsheetseleksje út dy sel. Brûk **Rij** en **Searje** om gegevens ta te foegjen; de lytse ✕ ferwideret in rige/kolom. Elke searje en (foar taart/donut/radar) elk label kin syn eigen kleur krije. In diagramdia mei it hûsstyllogo derop hâldt it hiele logofak frij fan 'e plot.

De beskikbere typen:

- **Balke**, **stapele balke**, **line**, **gebiet** (in folle line), **fersprieding** — kartesyske diagrammen (labels op 'e x-as, wearden op 'e y-as).
- **Horizontale balke** - balken dy't fan lofts nei rjochts lein binne; it bêste foar ranglist en lange kategorynammen.
- **Horizontale stapelbalke** - in stapelbalke dy't in kwartslag draaid is: ien balke per label mei de searje fan lofts nei rjochts steapele. It bêste foar fergelikingen fan diel nei gehiel mei lange kategorynammen; in breed genôch segmint printet syn wearde.
- **Kombinaasje** - balken foar elke searje **útsein de lêste**, dy't tekene wurdt as in line op syn eigen rjochteras (bygelyks ynkomstenbalken + in groei-% line). Mei in inkele searje falt it werom op in gewoane staafdiagram.
- **Taart** / **Donut** - proporsjonele stikken; de labels binne de segminten. In donut print it searjetotaal yn it sintrale gat; in taart is fol oant it sintrum. Beide litte maksimaal de earste twa searjes sjen. Yn **Geavanceerd** kinne jo de persintaazjes op 'e stikken (in skjinne sirkel) ferbergje en in **starthoeke** yn graden ynstelle - de taart draaie sadat in stikken sitte wêr't jo se wolle, handich as jo in taart brûke as in tekening ynstee fan in gegevenslêzing.
- **Spin/radar** — hat teminsten trije labels (assen) nedich; elke searje is in fol gebiet.
- **Wetterfal** — brûkt de **earste** searje; elke wearde is in stap omheech of omleech dy't bout op it foarige rinnende totaal (grien omheech, read omleech). Goed foar budzjet-/brêgeferhalen.
- **Heatmap** - in kleurd raster: elke searje is in rige, elk label in kolom, de selkleur folget de wearde. Label de assen *wierskynlikheid* en *ynfloed* en it tsjinnet as **risikomatrix**.

- **CSV-ymport** - klik op **CSV-ymportearje** om it raster fanút in CSV-bestân te foljen. Wêr't de gegevens úteinlik telâne komme, hoege jo net te besluten: sjoch hjirûnder.
- **In apart gegevensbestân** - diagramgegevens wurde bewarre yn in bestân yn 'e `data/` map fan' e presintaasje, en de presintaasje sels hâldt allinich in ferwizing nei dy gegevens. Dat is wat in `.md` diagram lêsber hâldt as it fjirtich rigen hat, en wat de feroarings lêsber makket yn 'e ferzjeskiednis.

  Dit bart fansels as jo bewarje; âldere presintaasjes wurde oerskeakele de earste kear dat jo se bewarje, en jo moatte neat fernimme. It bestân wurdt neamd nei de titel fan 'e grafyk, en behâldt dy namme neitiid, sels as jo de grafyk omneame. In grafyk wêryn jo noch gjin sifers hawwe ynfoege, krijt gjin bestân.

  Jo ferlieze neat troch te keppeljen. It raster bliuwt folslein bewurkber - bewurkje it en it bestân wurdt opnij skreaun as jo bewarje. Jo kinne it bestân likegoed bewurkje, yn in spreadsheet of mei de hân, en de app pakt it op de folgjende kear as de presintaasje iepenet. De twa fjochtsje net tsjin elkoar: it bewarjen herskriuwt allinich in gegevensbestân wêrfan jo de sifers eins yn 'e app feroare hawwe, sadat in bewurking dy't jo earne oars makke hawwe wylst de presintaasje iepen wie, der neitiid noch is. En as jo de sifers oan *beide* kanten feroare hawwe, wurdt it bestân bûten de app sa't it wurden is litten en wurde jo ferteld oer de botsing - jo raster befettet noch wat jo typt hawwe, it stiet gewoan noch net op skiif, dus jo kinne earne oars bewarje of de presintaasje opnij iepenje en beslute.

  As in gegevensbestân hielendal net skreaun wurde kin - de `source` punten bûten de projektmap, de skiif is fol, de tagongsrjochten binne der net - krije jo in flater by it neamen fan de diagrammen dêr't it bard is. Dat is gjin detail: de sifers binne krekt út 'e helle `.md`, dus op dat stuit besteane se allinich yn dit finster. Bewarje earne wêr't it bestân skreaun wurde kin, of brûk **Ontkoppelen** om de referinsje te ferwiderjen - de folgjende opslach jout de diagram dan in nij bestân yn 'e projektmap.

  Nije gegevensbestannen wurde skreaun as JSON. In presintaasje dy't al in `.csv` CSV brûkt, bliuwt dus CSV brûke, dus alles wat nei dat bestân wiist bliuwt wurkjen. Kleuren, titel en min/max bliuwe by de dia, nea yn it gegevensbestân - sadat jo it bestân folslein ferfange kinne sûnder dat de grafyk syn uterlik ferliest.

  **Unlink** (ûntkoppelje) bringt de sifers werom yn 'e dia.
- **Hoe't de CSV der útsjen kin** - komma-, puntkomma- en tab-skiedingsbestannen wurde allegear lêzen; de skiedingsteken wurdt per bestân detektearre, dus in Nederlânske Excel-eksport (dy't brûkt `;`) hoecht gjin konverzje te hawwen. In wearde kin tusken dûbele oanhalingstekens lein wurde om in komma te befetsjen, lykas yn `"Amsterdam, NL"`, en `""` binnen sa'n wearde sit ien letterlike oanhalingsteken. In rigelbrekken *binnen* in oanhalingstekenwearde wurdt net stipe. Mei in puntkomma- of tab-skiedingsteken wurdt in komma lêzen as in desimaalteken, dus `10,5` tsien en in heal ek.
- **Tûzenen en desimalen** - `1,234` is tûzen twahûndert fjouwerentritich yn ien lân en ien-komma-twa-trije-fjouwer yn in oar. OciDeck berekkent it út it bestân as gehiel ynstee fan út ien sel: in `10,5` earne yn itselde bestân bewiist dat de komma in desimaal teken is, in `10.5` bewiist dat it tûzenen groepearret, en `1.234,56` himsels fêstiget om't it lêste teken altyd it desimaal teken is. Neat wurdt oannommen fan jo taal of jo regio.

  As it bestân echt neat seit - elke komma folge troch presys trije sifers, dus `1,234 · 2,500 · 12,000` lêst it beide kanten like goed - **freget** de ymportearder, en lit sjen wat dy sifers ûnder elke lêzing wurde. As jo dy fraach slute, annulearret de ymportearder ynstee fan ien foar jo te kiezen.
- **Wearden dy't gjin getallen binne** - in sel lykas `12%` of `€ 1.000` kin hielendal net as in getal lêzen wurde. It wurdt yn kaart brocht as 0 **en neamd nei de ymport**, sadat jo it by de boarne kinne korrigearje ynstee fan in ferkearde grafyk op it poadium te ûntdekken. In lege sel wurdt allinnich litten - dat is in ûntbrekkende wearde, gjin flater.
- **Min/maks** (opsjoneel) — oanbean foar de kartesyske typen (balke, line, gebiet, fersprieding, kombinaasje, wetterfal) en radar. Op de kartesyske diagrammen tekenje se horizontale **referinsjelinen**; op in spider/radar-diagram befestigje se de **skaal** (sintrum nei bûtenste ring). Se wurde net werjûn foar taart, donut, horizontale balke, horizontale stapelde balke of waarmtekaart. Lit se leech om automatysk te skalearjen.
- **Wearden lêze** - as jo oer in leginde-yngong sweve, markearret it de searje (of taartstik), en as jo oer de grafyk sweve, docht it krekt oarsom: de oerienkommende leginde-yngong ljochtet op, wylst de rest werom ferdwynt. Op in linegrafyk heart de tooltip by de stip ûnder de kursor en toant elke oerlappende stip tagelyk; op in spider-/radargrafyk toant it sweven fan in punt ek de wearde yn in tooltip. Foar skermlêzers hat elke grafyk ek in tekstalternatyf mei it type, de titel en de wearden per searje.
- Diagrammen wurde werjûn yn 'e foarbyld, presintator, PDF en PPTX, en as inline SVG yn 'e HTML-eksport.

<a id="cockpit-dashboards"></a>

### Cockpit-dashboards

In cockpit-slide set ferskate KPI's op ien ynstrumintpaniel. Foegje de ynstruminten ta, ferwiderje se en feroarje de folchoarder yn 'e slide-editor; de teller neist **Cockpit-meters** lit sjen hoefolle fan 'e maksimaal **seis** plakken yn gebrûk binne. Elk ynstrumint hat syn eigen label en de fjilden dy't sin hawwe foar syn type:

- **Snelheidsmeter**, **voltmeter**, **termometer** en **hichtemeter** litte in wearde sjen binnen in minimum/maksimum berik, mei in ienheid en griene, amber, reade en ûnder-berik sônes.
- **Klimme/delgean** lit beweging om in neutrale band sjen - nuttich foar in trend dy't kin opkomme of sakje.
- **In keunstmjittige horizon** brûkt pitch en bank ynstee fan in skalêre wearde.
- **De koptekstyndikator** lit de hjoeddeiske koers sjen, in aparte doelkoptekst en in opsjoneel markerlabel.

**Hoe't in sel yndield is.** Elk ynstrumint krijt deselde trije sônes, en der wurdt noait frije tekst op 'e wizerplaat skildere: de wizerplaat hat allinich syn skaal, kleurbannen, nulle en de twa skaalsifers (de termometer lit syn berik neist de buis sjen, de klim-/delgongswizerplaat lêst "+maks / 0 / min"). De wearde en syn ienheid sitte yn in **útlêsfinster** neist de wizerplaat - yn 'e flank dy't eartiids leech bleau - mei ien nûmergrutte per dia, ôflaat fan it langste nûmer derop, sadat alle útlêzingen op ien line steane en de rôljende útlêzing nea fan grutte feroaret. In koarte ienheid lykas "%" of "/10" sit ynline efter it nûmer; in langere ("ml per oere") krijt syn eigen rigel of twa derûnder. It label beslacht de folsleine breedte fan 'e sel ûnder de groep en groeit mei de sel: op in 1080p-beamer mei seis meter is it mear as 30 piksels, op ien rigel oant sa'n tritich tekens, dan twa rigels. Lange tekst krimpt in bytsje, wikkelt dan, en einiget allinich as lêste rêdmiddel yn in ellips. Sellen smeller as 1.35:1 (twa meter op in 16:9 dia, of trije op ien rige) steapelje de útlêzing ûnder de draaiknop. Trije meters diele ien rige en fiif meter sintraal harren twadde rige, sadat in dashboard nea in lege plak sjen lit. Deselde regels driuwe de HTML-eksport oan, sadat de eksportearre side rigels ûnderbrekt wêr't de app dat docht.

It uterlik is in applikaasje-ynstelling, net in eigenskip fan ien dia. Gean nei **Ynstellings → Cockpit → Werjefte** en kies:

- **Autentike cockpit** - de standert: in paniel fan donker materiaal, rûne masjinearre rânen, skroefkoppen, ynstrumintglês, ivoaren markearrings en lytse testlampen.
- **Klassik** - de foarige lichtere meters yn kaartstyl, bewarre bleaun foar besteande fisuele foarkarren en presintaasjes dy't om dat uterlik hinne ûntwurpen binne.

De selektearre uterlik jildt direkt foar elke cockpitslide. It kleurskema derûnder is ûnôfhinklik: it kontrolearret de kleuren foar semantysk goed, warskôging, kritysk, kâld, loft en grûn. Jo kinne it ynboude skema kopiearje en jo eigen fariant in namme jaan.

**Ynskeakeljen-sekwinsje.** Mei **Animate by enter** ynskeakele, ferdwynt in autentike cockpit net samar yn. As de dia yn presintatormodus giet, komme de ynstruminten ien foar ien ta libben: har warskôgingslampen testje koart, skalêre naalden geane fan minimum nei maksimum en sette har del op 'e echte wearde, en de rjochtingsindikator makket in folsleine draai foardat er op syn koers stoppet. De wearde-útlêzingen folgje de sweep. Brûk de doerkontrôle ûnder de animaasjeskeakel om de dielde doer fan it stylprofyl te erven of stel ien yn foar dizze dia; as jo de animaasje útskeakelje, wurde de definitive útlêzingen direkt werjûn. De klassike útstrieling behâldt syn orizjinele, ienfâldiger naaldbeweging.

De foarbyld fan 'e bewurker en statyske eksporten litte de fêststelde steat sjen. PDF en PPTX brûke deselde Flutter-renderer as de foarbyld. Offline HTML ynbêdet de selektearre uterlik en kleuren as SVG; de autentike uterlik fiert in koart, ferspraat helderheids-/opwurdearringseffekt út en respektearret de foarkar fan 'e sjogger foar fermindere beweging. Omdat it uterlik en it kleurskema app-ynstellingen binne, wurde se **net nei de presintaasje skreaun. Markdown** in eksport befriest de hjoeddeiske kar, wylst it iepenjen fan deselde bewurkbere presintaasje op in oare ynstallaasje de cockpit-ynstellingen fan dy ynstallaasje brûkt.

<a id="question-slides"></a>

### Fraachdia's

In fraachslide feroaret de presintaasje yn in koarte kwis. Kies **Fraach** yn 'e kiezer, en kies dan it **type** yn 'e bewurker:

- **Meardere kar** - ien goed antwurd wurdt werjûn tegearre mei in willekeurige kar fan ferkearde. Meitsje in bank fan maksimaal 32 antwurden en krúsje de juste oan; stel yn **hoefolle opsjes werjûn wurde** (2–8, standert 4). By de presintaasje wurdt ien goed antwurd plus willekeurige ferkearde lutsen, sadat elke run ferskilt sûnder de hiele bank op it skerm te sjen.
- **Wier / falsk** — de prompt is in útspraak; in skeakel yn 'e bewurker stelt yn oft it **wier of falsk** is. De sjogger kiest *Juist* (wier) of *Onjuist* (falsk).
- **Meardere juste antwurden** - ferskate antwurden kinne korrekt wêze. **Elk** antwurd dat jo ynfold hawwe (oant acht) wurdt werjûn, yn in willekeurige folchoarder; de werjouwer krúsket **alle** juste oan en drukt **op Befêstigje**, en it is allinich korrekt as krekt de juste set selektearre is. Neat wurdt hjir weilitten, om't "alle juste oankrúsje" net te beantwurdzjen is yn in set wêrfan guon willekeurich fuorthelle binne - dus *hoefolle opsjes werjûn wurde* is net fan tapassing op dit soarte ( *korrizjearre 2026-07-21: it brûkte om in willekeurige subset te tekenjen, wat dizze hantlieding beskreau* ).
- **Folchoarder** - fier de antwurden **yn 'e juste folchoarder** yn' e bewurker yn (de pylken omheech/omleech feroarje se; de bank kin maksimaal 32 befetsje). By de presintaasje wurdt in subset fan maksimaal acht lutsen (de relative folchoarder as it juste antwurd behâlden) en mingd werjûn - nea tafallich al yn 'e juste folchoarder. De sjogger tikt op 'e opsjes yn' e folchoarder dy't se tinke dat goed is - elke tik kent it folgjende posysjenûmer ta, opnij tikken ferwideret it - en drukt op **Befêstigje** as elke opsje in plak hat. By in ferkeard antwurd wurde de opsjes **yn 'e juste folchoarder** werjûn: goed pleatste opsjes wurde grien, ferkeard pleatste opsjes wurde read mei in eksplisite *Jo folchoarder: n-* line dy't oanjout wêr't de sjogger se pleatst hie.
- **Twa ôfbyldings** - twa ôfbyldings neist elkoar; de sjogger tikt op de juste. Kies de twa ôfbyldings yn 'e bewurker, jou elk in opsjoneel ûnderskrift, en stel yn hokker goed is mei de wikseling **Ofbylding 1 / Ofbylding 2.** It ûnderskrift wurdt ûnder de ôfbylding werjûn en tsjinnet ek as alt-tekst - foar skermlêzers en yn 'e HTML-eksport. Elke ôfbylding hat ek in **A** / **B** -badge, dy't feroaret yn in ✓ of ✗ as it antwurd yn is, sadat jo der lûdop nei ferwize kinne. By de presintaasje **wikselje lofts en rjochts willekeurich elke ronde**, dus skriuw net "de lofter" yn in ûnderskrift. Dit soarte hat gjin aparte dekorative ôfbylding: de twa antwurden *binne* de ôfbyldings.

  De bewurker biedt twa slots, mar Markdown mei in pool fan maksimaal 32 antwurdôfbyldings befetsje. Elke ronde lûkt dan **ien juste en ien ferkearde** ôfbylding út 'e pool, sadat in langere pool elke kear in nij pear jout ynstee fan altyd de earste twa. In ûntbrekkende antwurdôfbylding wurdt rapportearre troch de bestânskontrôle lykas elke oare ûntbrekkende ôfbylding - in lege tegel dêr't in antwurd heart is wat jo oars allinich yn 'e keamer soene fernimme.
- **Typearre antwurd** - de sjogger typt ynstee fan te kiezen. Selektearje elk antwurd dat as goed telle moat (mear as ien is tastien, oant 32) en stel yn **hoe ticht it typearre antwurd oerienkomme moat** mei de slider: standert 85%, wat in typfout trochlit, mar net in oar wurd. Haadletters, foar-/efterspaasjes en dûbele spaasjes wurde negearre foardat fergeliking makke wurdt; ynterpunksje wurdt bewarre, om't it soms diel útmakket fan it antwurd - in losse punt bringt jo selden ûnder de drompel. De sjogger typt op **jo** skerm; it beamerfinster spegelet wat typt is, mar wêryn net yntypt wurde kin.

  As it antwurd ienris binnen is, nimt in **korreksje** de plak yn fan it ynfierfjild: *Dyn antwurd* en *It goede antwurd* op twa rigels, mei de ferskillen markearre. Wat der tefolle wie, is read en trochstreke; wat der ûntbriek is grien en ûnderstreke. De trochstreke en ûnderstreke steane mei opsetsin *neist* de kleur, sadat de markearring noch altyd lêst foar elkenien dy't read en grien min útinoar hâldt. Dêrûnder neamt de skoare de balke dêr't it tsjin mjitten waard - *Oerienkomst: 62% · nedich: 85%* - om't in bleat persintaazje in getal is ynstee fan in útspraak. De ferliking negeart haadletters en ferdûbele spaasjes ferdwynt, deselde mildheid dy't brûkt wurdt om it antwurd goed te markearjen, sadat it nea wiist nei in ferskil dat net telde. In antwurd dat letterlik goed wie (nei dy mildheid) krijt hielendal gjin ferliking - der is neat om nei te wizen. Mei ferskate akseptearre antwurden is de korreksje tsjin de **tichtstby lizzende**, net de earste yn 'e list.

Trije fierdere soarten kamen mei de eLearning-module (#1998, #2000–#2002 en #2012–#2014, *tafoege 2026-09-06* ). Se binne **foarearst allinich oan it skriuwen**: jo kinne se skriuwe, bewarje en opnij iepenje, mar der is gjin oerflak wêrop in sjogger se beantwurdet. Lês de alinea dêrnei foardat jo in les derop bouwe.

- **Koppelje (oerienkomme)** - twa kolommen dy't de sjogger bedoeld is om te pearen. Jo folje de pearen lofts en rjochts yn; pear *i* is de antwurdsleutel, dus it lofter item op rige 3 heart by it rjochter item op rige 3. Jo kinne **ôfliedingen** tafoegje: ekstra items oan 'e rjochterkant sûnder partner. Teminsten twa ynfolde pearen binne nedich foardat de fraach as foltôge telt, en de bewurker seit dat oant se der binne.
- **Ynfolje (ynfolfraach)** — ien of mear lege fjilden dêr't de sjogger yn typt. Per fjild listje jo de **akseptearre antwurden op**, skieden troch komma's, en kieze jo hoe't se beoardiele wurde: *krekte oerienkomst*, *befettet it antwurd*, *tastiene typfout* of *nûmer binnen in berik*. Jo kinne it fjild ek in tydlike oanwizing jaan. Oars as **typearre antwurd**, dat syn mildheid ûntlient oan ien oerienkomstpersintaazje, wurdt de strategy hjir per fjild opskreaun ynstee fan ôflaat.
- **Hotspot** - de sjogger moat nei in regio fan in ôfbylding wize. Kies de ôfbylding, en foegje dan regio's ta; elk hat in opsjoneel label en in **Juist** (korrekt) / **Afleider** (ôflieding) skeakel, en in dia-nivo skeakel beslút oft mear as ien regio keazen wurde kin. De rjochthoeke fan 'e regio wurdt **ynfierd as fjouwer sifers** - `x, y, w, h`, normalisearre tusken 0 en 1 - om't it slepen fan in fakje op 'e ôfbylding noch net boud is. Normalisearre betsjut dat de regio's op har plak bliuwe, nettsjinsteande de grutte fan 'e dia.

> **Wat dizze trije noch net dogge.** De bewurker is klear; de presintaasje net. Neat tekenet twa oerienkommende kolommen, in klikbere ôfbylding of in twadde ynfolfjild, dus it presintearjen fan ien fan dizze fragen jout jo gjin wurkber antwurdgebiet: in *oerienkommende* fraach toant de prompt mei de lofterkolom derûnder as in gewoane list, *ynfolje* en *hotspot* litte allinich de prompt sjen. Wat se **net** dogge is jo tsjinhâlde: se wurde tekene as fragen dy't net beantwurde wurde kinne, wat de presintaasje yn beweging hâldt - in fraach. OciDeck beskôget beantwurde en net beantwurde hâldt de presintaasje fêst oant it goed beantwurde is, en in skoftke diene dizze trije krekt dat, wêrtroch't stopjen de ienige útwei wie. It oanreitsjen fan in item fan in oerienkommende list kin allinich ferkeard skoard wurde, dus behannelje de list as eat om te lêzen en net om op te klikken. De grize auteurshint ûnder de fraachkaart bliuwt mei opsetsin stil foar dizze soarten, ynstee fan in shuffle te beloven dy't nimmen sil sjen. De statyske eksporten dogge itselde: de HTML-eksport print allinich de prompt (sjoch hjirûnder). As jo in kwis nedich binne dy't eins yn 'e keamer beantwurde wurdt, brûk dan ien fan 'e seis âldere soarten. *(Fermeld 2026-09-06, deselde dei korrizjeare; de presintaasjekant is de folgjende stap, sjoch [`docs/design/ELEARNING_MODEL.md`](design/ELEARNING_MODEL.md).)*

Algemiene opsjes foar elke soart:

- **Antwurdlimiten** - it oantal dat yn ien ronde werjûn wurdt, bliuwt maksimaal acht. Fraachsoarten dy't út in bank ( `multipleChoice`, `ordering` en `imagePair`) helje of akseptearre antwurden bûten it skerm hâlde ( `openText`) kinne maksimaal 32 records opslaan. `multipleCorrect` bliuwt beheind ta acht, om't it elk antwurd werjout; `trueFalse` brûkt gjin antwurdrecords. De knop tafoegje folget op it aktive soart. In mei de hân bewurke presintaasje dy't de limyt fan dat soart oerskriuwt, wurdt werjûn as in ûnjildige fraach foardat antwurdkontrôles of dia-opsjes boud binne; OciDeck rapportearret de werklike en tastiene tellingen en bewarret elke boarne-record en ûnbekend JSON-fjild ynstee fan se stil te wiskjen. Bewarjen kin de omlizzende hek, wytromte of JSON-opmaak normalisearje; opslachoperaasjes dy't ôfbyldingspaden herskriuwe, behâlde de fjilden, mar kinne de JSON ek opnij formatearje. *(Tafoege 2026-09-06:)* `matching`, `hotspot` en `fillIn` bewarje hielendal gjin antwurdrecords - har pearen, regio's en fjilden binne aparte listen - en de tafoegknoppen foar dy stopje by deselde 32.

- **Antwurdtiid** (opsjoneel) - in ôftelling begjint op it momint dat de slide ferskynt; it oprekken telt as in ferkeard antwurd. In fraach dy't net goed kin wurde steld sa't er stiet - neat oankrúst as goed, of te min antwurden foar it soarte - krijt gjin ôftelling en hâldt jo noait tsjin om fierder te gean.
- **By in ferkeard antwurd** - *besykje it opnij* (jo kinne net trochgean; in klik lit in nije willekeurige set sjen foar in oare poging) of *lit trochgean* (it juste antwurd wurdt iepenbiere, de slide slút, en jo kinne fierdergean sûnder opnij te besykjen).
- **Hoefolle opsjes wurde werjûn** - allinich foar **meardere kar** en **folchoarder**, de twa soarten dy't echt út in pool lûke. Foar de oare soarten wurdt it fjild ferburgen ynstee fan werjûn sûnder wat te dwaan. De grize line ûnderoan de foarbyld fan 'e dia jout per soarte oan wat de presintaasje willekeurich sil werjaan - "n fan m opsjes wurde willekeurich werjûn" foar dy twa, en wat oars foar de rest. Foar de trije eLearning-soarten bliuwt dy line leech, om't der noch neat is wêrfan de randomisaasje beskreaun wurde kin ( *tafoege 2026-09-06* ).
- **Ofbylding** (opsjoneel) - werjûn neist de fraach mei in splitbalke, mei in fergrutglêsknop dy't in **pan-en-zoom** detailwerjefte fan 'e foto iepenet. Net oanbean foar *twa ôfbyldings*, dy't al har eigen twa hawwe.
- **Skoare, feedback en metadata** (opsjoneel, ynklapt) - in seksje ûnderoan elke fraacheditor, tichtklapt om't de measte fragen it noait nedich binne. It befettet **punten** foar de fraach, in **skoarestrategy** (alles-of-niets, diels, per pear, per item), in **straf** per ferkearde poging, in **maksimaal oantal pogingen** (0 = ûnbeheind), **feedback per útkomst** (goed, ferkeard, diels goed, time-out), **progressive hints** ien per rigel, in **remediaasjeferwizing** nei in feedbackslide, ferwizings nei **leardoelslides**, en lêsbere **metadata** (titel, ûnderwerp, muoite, skatte doer, tags). Alles hjir is **opnommen, noch net dien**: OciDeck skriuwt dizze fjilden nei it bestân en lêst se werom, mar neat telt punten, lûkt in straf ôf, lit in twadde poging ta of set jo feedbacktekst op it skerm. Antwurdtiid en *by in ferkeard antwurd* (hjirboppe) binne de twa ynstellingen dy't hjoed wurkje, en *it maksimum oantal pogingen* oerskriuwt se net. Fjilden dy't op har standert litten wurde, wurde hielendal net skreaun, dus it wikseljen fan dizze seksje iepen en wer ticht lit in besteande presintaasje byte-identyk. *(Tafoege 2026-09-06, #2003–#2005 en #2008.)*

By it presintearjen kinne jo **net fierder gean** as in fraach goed beantwurde is (of beantwurde en fêstset). In goed antwurd wurdt grien en lit jo trochgean; in ferkeard antwurd wurdt read en markearret it juste antwurd. Op in **twa-skerm** opset is it publyksfinster ynteraktyf: klikken dêr registrearje it antwurd en beide skermen bliuwe syngronisearre. De antwurdstatus is allinich sesje - it wurdt nea nei it `.md` bestân skreaun.

Wylst in **typt antwurd** iepen is, geane de toetsen nei it ynfierfjild ynstee fan nei de fluchtoetsen - oars `3` soe in yn it antwurd nei slide 3 springe. Fjouwer toetsen bliuwe wurkjen: `Enter` befêstiget it antwurd, `Page Up`/ `Page Down` noch in side (sadat in presintaasjeklikker net dea giet), `Esc` slút de presintaasje lykas altyd, en `Ctrl/Cmd + W` slút it. Neat fan it antwurd ferskynt op ien fan beide skermen foardat it jûn wurdt, mar behannelje dat as staging ynstee fan geheimhâlding: it beamerfinster krijt de hiele presintaasje oerlevere, dus in fraachslide is gjin plak om wat te ferbergjen foar elkenien dy't dy masine berikke kin ( *korrizjeare 2026-07-22: dizze alinea sei dat de akseptearre antwurden allinich nei it beamerfinster reizgje neidat de fraach beantwurde is* ).

In **statyske eksport** lit de fraach sûnder ynteraktiviteit sjen. Yn 'e **HTML-** eksport wurdt de folgjende soarte útwurke: meardere kar, wier/falsk, meardere korrekt en folchoarder, printsje har opsjes as in list; in fraach *mei twa ôfbyldings* printsje de twa ôfbyldings as gewoane. Markdown ôfbyldings nei de fraachkaart, sûnder te sizzen hokker de juste is; in *typt antwurd* print de fraach allinnich, om't dêr de akseptearre antwurden de antwurdsleutel *binne; en* *matching*, *fill-in* en *hotspot* printsje ek de fraach allinnich, om't gjin fan har ynhâld noch in HTML-foarm hat. Yn 'e **HTML-** eksport wurdt it juste antwurd nea printe, fan hokker soart dan ek.

De **LaTeX/Beamer-** eksport is de útsûndering en is dat altyd al west: it begrypt it fraachblok net en falt werom op it printsjen as in koadelist, sadat de hiele spesifikaasje - ynklusyf hokker antwurd as goed markearre is - op 'e slide telâne komt. Jou gjin Beamer-eksport fan in kwis oan 'e minsken dy't it op it punt steane om it te dwaan. *(Beheind 2026-09-06: de sin hjirboppe bewearde dat it juste antwurd nea printe wurdt "foar hokker soart dan ek", wat wier wie foar de HTML-eksport dy't it beskreau en net foar de Beamer-eksport.)*

<a id="timeline-slides"></a>

### Tiidline-dia's

In tiidline-dia feroaret in list mei datearre barrens yn in animearre fisuele foarstelling. Kies **Tiidline** yn 'e typekiezer, jou de dia in titel, en foegje dan barrens ta; elk barren hat in **marker** (in jier of faze, opsjoneel), in **titel** en in opsjonele **beskriuwing**. Sleep de handgreep om de folchoarder te feroarjen, en brûk de knoppen om barrens ta te foegjen of te ferwiderjen. **PTES-fazen laden (Load PTES phases)** siedt de sân Penetration Testing Execution Standard-fazen (Foarôfgeande ôfspraken → Rapportage) as klear-om-te-bewurkjen barrens, wêrby't alle barrens dy't jo al hawwe bewarre bliuwe.

Twa werjefteopsjes sitte boppe de evenemintenlist:

- **Yndieling** - *Automatysk* leit de barrens út as in horizontale rail, wêrby't de kaarten op ekstra nivo's stapele wurde wylst se tegearre lêsber bliuwe; jo kinne ek in *horizontale* of *fertikale* rêch forsearje (kaarten dy't ôfwikseljend links/rjochts wikselje).
- **Animaasje** - *Tekenje by iepening* tekenet earst de line, en pleatst dan de barrens der ien foar ien op as de dia ferskynt; *Stap foar stap* lit by elke klik by it presintearjen noch ien barren sjen (en bliuwt syngronisearre yn it publyksfinster); *Gjin animaasje* lit alles tagelyk sjen. As *Tekenje by iepening* selektearre is, stelt in slider **foar animaasjesnelheid** yn hoe lang it tekenjen duorret (fan ~0,4 s oant 30 s).

As in tiidline mear eveneminten hat as lêsber yn 'e hjoeddeiske werjefte passe - fjouwer yn 'e smelle sliderail en maksimaal seis op in folsleine slide - wurdt de rail sels langer ynstee fan de kaarten lytser te meitsjen. **Tekenje yn by iepening** folget it automatysk; **Stap foar stap** glydt de lêste iepenbiering yn it sicht. Brûk **sûnder animaasje** in mûswiel of trackpad, of sleep de subtile skrollindikator. Op in twadde skerm folget it publyksfinster deselde plak op 'e rail. De posysje is allinich presintaasjestatus en wurdt net opslein yn Markdown In statyske eksport befettet altyd de folsleine sekwinsje.

Kaarten feroarje harsels nei wat jo skreaun hawwe: de renderer mjit jo werklike tekst en kiest de grutste lettergrutte wêrby't elke marker, titel en beskriuwing noch altyd yn it gehiel past, wêrtroch in lange titel op in twadde rigel en in beskriuwing op maksimaal trije rigels wikkele wurdt. Der is gjin lingtelimyt op 'e fjilden, mar in yndividuele kaart kin mar oant in bepaalde hichte groeie. As ien kaart in toant `…`, koarter dan dy titel of beskriuwing; it tafoegjen fan eveneminten makket net mear elke kaart lytser. In tiidline akseptearret maksimaal 64 eveneminten as in feilichheidsplafond foar net-fertroude of tafallich enoarme bestannen.

De tiidline nimt it aktive stylprofyl op (aksintkleur, lettertypen en dia-eftergrûn), sadat it oerienkomt mei de rest fan 'e presintaasje. Eveneminten wurde opslein as in gewoane Markdown list, sadat de dia lêsber en Marp-kompatibel bliuwt yn it `.md` bestân.

<a id="scorecard-slides"></a>

### Skoarekaartdia's

In skoarekaart lit maksimaal **fiif haadsifers** sjen, elk mei it sifer fan it foarige rapport derneist. It is boud foar in rapport dat jo elke moanne of kwartaal ferstjoere: it sifer sels is kontekst, en de *feroaring* is it nijs.

Per figuer dat jo ynfolje:

- in **label** - wat it is, yn gewoane wurden;
- **No** - it sifer yn dit rapport;
- **Foarich rapport** - itselde sifer de lêste kear. Lit it **leech** as der gjin eardere mjitting wie. De dia lit dan it sifer sjen sûnder feroaring derneist, ynstee fan te beweare dat it stabyl bleau;
- in opsjonele **ienheid** ("dagen", "%"), werjûn neist de figuer;
- in **rjochting**: *Leger is better*, *Heger is better*, of *Neutraal*.

Dy lêste is it wurdich om even by stil te stean. OciDeck kin net witte oft in stiging goed nijs is - mear aktiva yn sicht is foarútgong as jo ynventarisearje en in probleem as jo bûten gebrûk stelle. Dat rjochting bepaalt allinich de **kleur** fan in feroaring; de pylk sels folget altyd de sifers. In daling bliuwt in nei ûnderen pylk, of it no grien of read kleurd is. Kies *Neutraal* en de feroaring wurdt noch altyd werjûn, allinich sûnder in útspraak derby.

Wêr't de feroaring gjin kleur hat om te dragen, wurdt it noch altyd **tekene** ( `+37`, `-24`), sadat de rjochting in griisskaalprint oerlibet. In net-feroare sifer seit "net-feroare" ynstee fan in nul te sjen litten.

Elke figuer krijt syn eigen kaart, en **hoefolle figueren der binne bepaalt de yndieling**: ien figuer follet de slide as in inkele heldennûmer, twa of trije sitte neist elkoar, fjouwer foarmje in 2×2 blok en fiif sitte trije boppe twa. De grutte fan it type wurdt bepaald fan 'e kaart dy't elke figuer eins krijt, sadat in skoarekaart mei ien of twa nûmers fan 'e efterkant fan 'e keamer lêzen wurdt sûnder dat jo wat ynstelle.

Under de feroaring neamt de kaart ek wat it sifer ferfongen hat ("wie 375"). Op in fol oantal dia's mei fiif sifers wurdt dy line weilitten yn it foardiel fan in grutter getal - de feroaring derboppe seit al wat der ferpleatst is.

Hâld labels by in pear wurden. In label wikkelt oer in twadde rigel en wurdt dêr ôfsnien, en in lange figuer mei in ienheid derneist krimpt om op syn kaart te passen - de yndieling jout plak foardat it wat fan 'e dia skowt, mar in sin dêr't in label heart sil noch altyd min lêze.

De skoarekaart folget it stylprofyl fan 'e presintaasje foar eftergrûn, tekst en lettertypen; de tint fan 'e kaart en de line lâns de boppekant fan elke kaart binne de **aksintkleur** fan it profyl, sadat de dia de hûsstyl oernimt ynstee fan in twadde yn te fieren. Grien en read binne de bewuste útsûndering: se betsjutte wat ynstee fan fersiere, sadat se werkenber bliuwe, wat it hûspalet ek is - deselde redenearring as de eigen kleurramp fan 'e heatmap.

Yn 'e bewurker is in figuer ien kompakte kaart fan twa rigen, wêrby't de feroaring werjûn wurdt as in kleurde chip yn 'e koptekst krekt sa't de dia it tekenet - sadat it effekt fan 'e rjochtingsynstelling sichtber is wylst jo typen. Feroarje de folchoarder fan 'e figueren troch de hânfet oan 'e lofterkant te slepen, itselde as opsommingstekens, tiidline-eveneminten en dia's.

Sifers wurde opslein as in gewoane Markdown tabel, sadat de slide lêsber bliuwt yn it `.md` bestân en in skript dat jo sifers al produseart, de tabel direkt skriuwe kin. Sjoch [FILE_FORMAT.md](FILE_FORMAT.md) §5 foar de kolommen.

<a id="asset-overview-slides"></a>

### Oersjoch fan aktiva-dia's

Dit besteande diatype bliuwt lêsber yn âldere presintaasjes.

In dia mei in oersjoch fan aktiva lit jo **oanfalsflak** sjen - de objekten dy't fan bûten berikber binne - opdield yn maksimaal acht **soarten**: webapplikaasjes, e-postservers, VPN-eindpunten, API's, sertifikaten, wat jo aktiva ek omfettet.

In rige is in soarte, net ien objekt. Dat is it punt: in scan jout jo hûnderten hosts, en in dia dy't se oplist is in taheaksel dy't nimmen lêst. Per soarte jouwe jo fjouwer sifers:

- **Fûn** - hoefolle der binne;
- **Hat wurk nedich** - hoefolle hawwe in iepen fynst;
- **Nij** - hoefolle waarden foar it earst sjoen yn dizze scan;
- **Gjin eigener** - hoefolle hawwe nimmen syn namme tsjin har.

De lêste is meastal dejinge dêr't de gearkomste eins oer giet. In objekt sûnder eigener is gjin technysk probleem, mar in bestjoersprobleem: der is nimmen om it te reparearjen, en faak nimmen dy't wist dat it bestie.

Elk soarte wurdt tekene as in balke mei it oandiel "wurk nedich" ynfold. Alle balken diele **ien skaal**, ynsteld troch it grutste soarte op 'e dia, sadat in kategory fan trije net sa breed tekent as in kategory fan trijehûndert. De totalenline ûnderoan wurdt opteld fan 'e rigen, nea ynfierd, sadat it se net kin tsjinsprekke.

OciDeck scant neat - de sifers komme fan hokker ark it rapport ek produsearre hat. De bewurker telt se byinoar op wylst jo typen, sadat in ferkeard typearre sifer dêr ferskynt ynstee fan op 'e projektor, en it warskôget as in subset grutter is as it totaal dêr't it ta heart. It korrizjearret dat **net** foar jo: it stil korrigearjen fan in getal soe de flater yn wat it ek generearre hat ferbergje, en dat is krekt it soarte flater dat in rapport nei foaren bringe moat.

Opslach is gewoan Markdown tabel, sadat it ark dat jo nûmers hat de dia direkt skriuwe kin - sjoch [FILE_FORMAT.md](FILE_FORMAT.md) §5.

<a id="discovery-slides"></a>

### Untdekkingsdia's

Dit besteande diatype bliuwt lêsber yn âldere presintaasjes.

Wêr't it oersjoch fan aktiva *telt wat nij is,* **neamt** in ûntdekkingsdia it: it hantsjefol objekten dat de scan opsmiet dy't net earder yn in ynventaris stiene. Shadow IT, in fergetten akseptaasjeomjouwing, in sertifikaat útjûn troch in team dat sûnt reorganisearre is.

Per ûntdekking jouwe jo fjouwer dingen:

- **Wat fûn waard** - de hostnamme of tsjinst, sa't de lêzer it werkenne sil;
- **Soart** - webapplikaasje, e-posttsjinner, sertifikaat;
- **Dagen ûnopmurken** - hoe lang it berikber wie foardat immen it opmurk;
- **Eigner** - wa is de eigener derfan no't it bekend is.

De dagen binne dêr't de dia foar bestiet. "Wy hawwe tolve nije dingen fûn" is in scanresultaat en lêst as húshâlding; "ien fan harren wie al fjirtjin moannen iepen" is de sin dy't de keamer ûnthâldt. Dat de dia **begjint mei de langste bleatstelling**, net mei de telling, en werhellet it yn moannen as it twa foarby is - 420 dagen betsjut neat yn ien eachopslach, fjirtjin moannen komme fuortendaliks.

Elke ûntdekking wurdt tekene as in balke fan syn bleatstelling, allegear op **ien skaal** ynsteld troch de langste, sadat trije dagen net sa breed tekenje as fjouwerhûndert. Lit de dagen leech as jo it net witte: in earste scan hat gjin skiednis om tsjin te mjitten, en de dia seit "onbekend" ynstee fan in balke fan nul lingte te tekenjen dy't beweart dat jo it fuortendaliks fongen hawwe.

In lege eigener lêst as **"gjin eigener"** en falt op yn it read. Bleatstelling en eigendom binne twa aparte feiten en krije twa aparte markearrings, sadat beide in griisskaalprint oerlibje.

Op syn heechst seis ûntdekkingen passe op ien slide. Dat is bewust: neam mear en jo hawwe in taheaksel skreaun. Lit dejinge dy't it rapport produsearre hat de seis kieze dy't it neamen wurdich binne - it langst ûnopmurken, of net bekend.

Opslach is gewoan Markdown tabel, krekt lykas it oersjoch fan aktiva - sjoch [FILE_FORMAT.md](FILE_FORMAT.md) §5.

<a id="actions-and-decisions"></a>

### Aksjes en besluten

Der is gjin apart diatype hjirfoar. Eartiids wie dat wol sa, en it wie in flater: it wie in tabel mei fêste kolommen en in formulier deroerhinne bout, dus jo bewurken in tabel sûnder de gemakken fan in tabel te hawwen. Brûk in **tabeldia**.

It wurk fan *Aksjes en besluten* is in **tabeldia**: jou it de kolommen dy't jo nedich binne (Aksje, Eigner, Deadline, Status as dat past), en in tabel kin ferrûne deadlines foar jo markearje - sjoch [Tabellen](#tables). Wat jo krije boppe it âlde type is alles wat de tabel al hie: plak in blok direkt út in spreadsheet, foegje kolommen ta en ferwiderje se as it rapport se nedich hat, en bewurkje sellen by it presintearjen.

In triem dy't noch it âlde `actions` type befettet, iepenet ûnferoare en wurdt in gewoane tabel; neat wurdt konvertearre en neat giet ferlern.

<a id="video-slides"></a>

### Fideo-dia's

In fideodia spilet in klip ôf fan in **lokaal bestân** of, as jo **Online media** ynskeakelje yn *Ynstellings → Befeiliging*, fan in **online boarne**: plak in direkte `http(s)` keppeling nei in `.mp4`/ `.mov`, of in **YouTube/Vimeo** -keppeling om de offisjele spiler yn te foegjen. Ofbyldingsfjilden akseptearje in online URL op deselde manier. Online media is standert útskeakele foar jo privacy - oant jo it ynskeakelje, toant in online dia in plakferfanger mei de URL ynstee fan wat te laden, en by eksport wurdt in online boarne skreaun as in klikbere keppeling.

Dy plakhâlder neamt no de reden wêrom't it net ôfspilet, en - wylst jo oan it bewurkjen binne - biedt in ien-klik wei út. As de ynstelling **Online media** út is, seit it dat en toant in knop **Ynskeakelje yn ynstellings dy't direkt nei** *Ynstellings → Befeiliging* springt; dy knop ferskynt allinich yn 'e foarbyld fan' e bewurker, net yn 'e presintator, de sliderail, of in eksport, wêr't de ynstelling net berikt wurde kin. Yn 'e **webferzje** leit de plakhâlder út dat de browser eksterne media blokkearret, nettsjinsteande de ynstelling (iepenje de presintaasje yn' e app om it te sjen), en as de ynstelling oan is, mar de boarne-URL waard wegere troch de feiligenskontrôle, seit it dat ek.

As in ynbêde fideo net ôfspilet, **seit de dia no wêrom** ynstee fan in lege rjochthoek te sjen litten: de eigener hat ynbêding útskeakele (fierwei it meast foarkommende - de klip kin allinich besjoen wurde op YouTube/Vimeo sels), de fideo is fuorthelle of is privee, de keppeling is ûnjildich, of der is gjin ferbining mei de boarne. Wylst in jildige ynbêding noch oan it laden is, sjogge jo in lytse spinner, dus in stadich laden wurdt net mear oansjoen foar in defekte.

**Undertitels.** Foar in fideo út in lokaal bestân kinne jo in ûndertitelbestân ( `.vtt` of `.srt`) taheakje fia **Undertitels tafoegje…** yn 'e fideobewurker. It bestân wurdt neist de fideo ymportearre yn 'e projektmap, en it reizget mei de presintaasje - opslaan as, pakket, dossier, downloadbundel en it kopiearjen fan 'e dia nei in oare presintaasje hâlde it allegear. Undertitels wurde standert werjûn yn 'e presintator en op it publyksskerm; de ûndertitelknop yn 'e sweefkontrôles fan' e spiler skeakelje se per dia út. Se wurde opslein as standert HTML ( `<track>` binnen `<video>`), dus eksportearre Marp HTML toant se ek yn elke browser - nee OciDeck nedich. Ien bestân per dia foarearst; YouTube en Vimeo hâlde ûndertiteling yn har eigen spiler.

In **YouTube-** ynbêding wurdt ôfspile op `youtube-nocookie.com`, en allinnich dêr: it spilerframe hellet gjin skript op fan `youtube.com`, en it "Watch on YouTube"-logo yn 'e spiler wurdt wegere ynstee fan folge, dus in losse klik tidens in presintaasje kin jo dia net ferfange troch de eigen watchside fan YouTube. Dat makket de ynbêding net ûnsichtber - YouTube sjocht noch altyd dat de fideo oanfrege wurdt, en de ôfbylding komt noch altyd fan syn mediaservers. Sjoch [PRIVACY.md](PRIVACY.md#what-leaves-your-device--and-only-when-you-ask). *(Dit is korrizjeare op 22-07-2026; dêrfoar laden de spiler in skript fan `youtube.com` en einige dêr.)*


<a id="organising-the-slide-list"></a>

## De dialist organisearjen

De rail oan 'e lofterkant listet elke dia as in miniatuer.

- **Iepenje it oersjoch op folslein skerm** mei de rasterknop neist **SLIDES**. It toant de skreaune dia's yn in responsyf raster, dus in ferfolchside dy't OciDeck allinich makket foar presintearjen of eksportearjen ferskynt nea as in ekstra dia om opnij te oarderjen. Klik op in dia om it te selektearjen, dûbelklik om werom te gean nei dy dia, of sleep de handgreep nei in nije posysje. **Shift-klik** selektearret in berik en **Ctrl/Cmd-klik** foeget ien dia ta of ferwideret it; in meardere seleksje ferpleatst as ien blok. **Ungedien meitsje** en **Opnij dwaan** binne beskikber yn it oersjoch sels.
- **Brûk it oersjoch sûnder in oanwizer** mei de pylktoetsen, `Home` en `End`. Hâld **Shift** yn mei in pylktoets om in berik út te wreidzjen; **Ctrl/Cmd+A** selektearret alle dia's. **Ctrl/Cmd + pylktoets** ferpleatst de selektearre dia of blok (omheech/omleech ferpleatst ien rasterrige), `Ctrl/Cmd+Z` makket ûngedien en `Ctrl/Cmd+Shift+Z` docht it opnij. `Esc` slút it oersjoch. Finalisearre en allinich-ôfspielpresintaasjes kinne dêr noch ynspektearre wurde, mar de folchoarder is allinich-lêzen.
- **Zoome it oersjoch yn** mei de fergrutglêsknoppen yn 'e titelbalke, `Ctrl/Cmd +`/ `−` of `Ctrl`-scrolle op it raster; `Ctrl/Cmd+0` jout werom nei de standertgrutte. Ynzoomjen lit minder mar gruttere tegels sjen - handich as de miniatueren te lyts binne om te lêzen - en de keazen grutte wurdt ûnthâlden foar it folgjende oersjoch. It wurket ek op allinich-lêzen presintaasjes: ynzoomjen feroaret allinich wat jo sjogge, nea de presintaasje.
- **Selektearje** in dia troch derop te klikken. Hâld **Shift** yn om in berik te selektearjen, of **Ctrl/Cmd** om yndividuele dia's ta te foegjen/fuortsmite; **Ctrl/Cmd+A** selektearret se allegear.
- **Feroarje de folchoarder** troch de sleephendel fan in miniatuer te slepen. As ferskate dia's selektearre binne, ferpleatst it slepen fan ien fan harren de **hiele seleksje** as ien blok (de folchoarder behâldt); in fersprate seleksje wurdt byinoar sammele by it delsettingspunt. De seleksje folget nei de nije posysje.
- **Tafoegje, plakke, fine of ymportearje** dia's mei de knoppen ûnder de list. Nije dia's wurde ynfoege **krekt nei de hjoeddeiske slide**, net oan 'e ein, sadat se telâne komme dêr't jo wurkje. Bulkaksjes (wiskje, oerslaan, kopiearje nei in oare presintaasje) jilde foar de hiele seleksje.

<a id="copy-selected-slides-to-another-presentation"></a>

### Kopiearje selektearre dia's nei in oare presintaasje

1. Iepenje de boarne- en bestimmingspresentaasjes apart OciDeck ljepblêden.
2. Yn it ljepblêd boarne, hâld **Cmd** yndrukt macOS of **Ctrl** oan Windows en Linux en klik op de miniatueren fan 'e dia's dy't jo wolle. Hâld **Shift** yn en klik om in opienfolgjend berik te selektearjen.
3. Kies yn 'e aksjebalke boppe de dialist **Kopiearje nei in oare presintaasje** en selektearje de bestimmingspresintaasje.

OciDeck foeget bewurkbere kopyen ta yn 'e folchoarder wêryn't se ferskine yn 'e boarnepresintaasje. It bestimmingsljepblêd iepenet by de earste kopiearre dia.

<a id="images-and-media-travel-with-the-presentation"></a>

## Ofbyldings en mediareizen mei de presintaasje

Jo kinne net oannimme dat wa't jo presintaasje ûntfangt deselde skiven, netwurkdielingen of tagongsrjochten hat as jo. Dus as jo in ôfbylding, fideo of audiobestân ynfoegje - fia de bestânskiezer, troch it te plakken, troch it nei de app te slepen, of troch it te kiezen út 'e ôfbyldingsbibleteek -OciDeck **kopiearret** it nei de eigen map fan 'e presintaasje ynstee fan te wizen nei wêr't it tafallich stie.

As de presintaasje noch net bewarre is, is der gjin sa'n map, dus giet de kopy nei in tydlik plak mei deselde yndieling; by it bewarjen wurdt it nei syn definitive plak ferpleatst. Hoe dan ek, it bestân is feilich fan it momint dat jo it ynfoegje: it ferpleatsen of omneamen fan it orizjineel letter ferbrekt de dia net mear.

In ôfbylding dy't jo sels yn in rich-text-lichem typt hawwe - `![…](…)` sjoch *Opsommingstekens en listen* - telt as ien fan 'e ôfbyldings fan' e dia oeral wêr't dizze hantlieding se neamt: it wurdt kopiearre nei de presintaasjemap by it bewarjen, ynpakt yn in `.ocideck` pakket, gearfoege yn 'e dielde aktiva fan in git-repository, foarladen foar PDF/PPTX-eksport, rapportearre troch it kwaliteitspaniel as it ûntbrekt of bûten de presintaasje leit, telt as gebrûk troch de ôfbyldingsbibleteek, opnij oanwiisd as duplikaten opskjinmakke wurde, en absolút makke as jo de dia oernimme fan in oare presintaasje. *Tafoege 2026-07-22: oant doe seagen al dy allinich nei de ôfbyldingsfjilden, dus in ôfbylding dy't allinich yn 'e tekst bestie, waard troch elk fan har oerslein.*

Njonken it bestânspaad yn 'e bewurker fertelt in **badge** jo wat der barre sil as jo de presintaasje trochjaan. It bliuwt stil foar materiaal dat gewoan trochreizget, en sprekt oars wat út:

| Badge | Wat it betsjut |
| --- | --- |
| **Noch net opslein** | Kopiearre en feilich; it krijt syn plak yn 'e presintaasjemap sa gau as jo bewarje. Neat te reparearjen. |
| **Bûten de presintaasje** | It bestân leit bûten de presintaasjemap en sil der *net mei reizgje. Bewarje om in kopy te meitsjen.* |
| **Fan it ynternet** | It bestân stiet online en makket gjin ûnderdiel út fan 'e presintaasje. Sûnder in ferbining, of as de boarne ferdwynt, is it fuort. |
| **Allinnich yn dizze sesje** | Allinnich webferzje: it bestân stiet yn it ûnthâld fan 'e browser en is fuort nei it opnij laden fan 'e pagina. |

De badge lit sjen op hokker dia jo binne. Foar in presintaasjewide werjefte listet it kwaliteitspaniel alle asset dy't bûten de presintaasje leit, neist bestannen dy't hielendal ûntbrekke.

As in dia syn ôfbylding net sjen litte kin, seit de tydlike oanwizing wêrom - *Bestân net fûn*, *Bûten de presintaasje*, *Fuort nei opnij laden* - ynstee fan in anonym griis fakje efter te litten.

<a id="image-library"></a>

## Ofbyldbibleteek

Ofbyldingsfjilden iepenje in bibleteek dy't elke ôfbylding toant dy't fûn wurdt yn 'e mappen fan' e presintaasje, mei in raster en in coverflow-werjefte, sykjen en in foarbyldpaniel. Per ôfbylding kinne jo in **ûnderskrift** (boarne/kredytline, werjûn op 'e dia) en in trochsykbere **beskriuwing** opslaan - yn 'e praktyk jo tags. It sykfak komt oerien mei bestânsnammen en beskriuwingen.

Brûk de útwreidingsknop op 'e selektearre ôfbylding yn it rjochter foarbyldpaniel om it yn folslein skerm te besjen. Rôlje of brûk de pylktoetsen om troch de filterde ôfbyldings te blêdzjen; as jo de werjefte slute, geane jo werom nei de bibleteek mei de hjoeddeiske selektearre ôfbylding.

Jo kinne de bibleteek ek iepenje **sûnder in presintaasje iepen te hawwen**, direkt fan it startskerm: as jo ien of mear bibleteekmappen konfigurearre hawwe, ferskynt dêr in knop ' **Ofbyldings beheare' allinich foar it buroblêd. As it op dizze manier iepene wurdt, rint it yn in** **behearmodus** - d'r is gjin dia om in ôfbylding *foar* te kiezen, dus de aksjes *'Kies'* en *'Blêdzje'* falle fuort en allinich de ûnderhâldsaksjes bliuwe oer: it opromjen fan duplikaten en it wiskjen fan ôfbyldings. It siket yn jo konfigurearre bibleteekmappen, sadat jo se tusken taken kinne opromje sûnder earst in wegwerppresintaasje te iepenjen. Alle presintaasjes dy't iepen binne yn oare ljepblêden wurde noch altyd respektearre, sadat in opromjen har ferwizings noait ûnderbrekt. *(Tafoege 2026-08-02.)*

Stipe formaten binne PNG, JPEG, **GIF (ynklusyf animearre)**, BMP, WebP en **SVG-fektorôfbyldings**. SVG wurdt parsearre en skjinmakke by ymport: skripts, eventhandlers, animaasje en eksterne/data-URL's wurde fuorthelle foardat de ôfbylding de presintaasje of bibleteek yngiet. SVG bliuwt vektorskerp yn foarbylden, presintaasjes en eksporten; allinich rasterrotaasje-/bysnijkontrôles wurde dêrom net werjûn. Animearre GIF's (en animearre WebP) wurde ôfspile yn it foarbyld-, presintaasje- en publykfinster. Hiel grutte ôfbyldings wurde dekodearre mei in beheinde grutte om ûnthâld te beskermjen; in ôfbylding binnen dy limyt - dy't praktysk alle animaasjes beslacht - wurdt ôfspile mei native resolúsje. PDF/PPTX-eksport fangt ien stilbyld.

- **Filterje net-tagged ôfbyldings** - de label-wikselknop neist it sykfak toant allinich ôfbyldings dy't noch gjin beskriuwing/tags hawwe, sadat jo yn ien eachopslach kinne sjen hokker noch oandacht nedich binne.
- **Auto-tag mei AI** - as de opsjonele AI-backend oan is, rint in knop foar auto-tag troch elke ôfbylding dy't noch **gjin** tags hat, freget in lokaal fisymodel om in hantsjefol trochsykbere kaaiwurdtags yn jo ynterfacetaal, en bewarret se yn 'e beskriuwingssidecar, sadat de ôfbylding fynber wurdt. It follet allinich lege beskriuwingen - in tag dy't jo (of in eardere run) skreaun hawwe, wurdt nea oerskreaun - en in **Ongedaan maken-** aksje wist krekt de tags dy't skreaun binne, sadat in minne bulkpass folslein omkearber is.
- **Duplikaten opromje** - de knop yn 'e fuottekst fynt byte-identike ôfbyldings mei in md5-kontrôlesom. Per groep wurdt ien bestân bewarre (foarkar wurdt jûn oan it bestân dat brûkt wurdt yn dia's, dan it âldste), tags en ûnderskriften fan 'e kopyen wurde deryn gearfoege, elke dia dy't nei in kopy ferwiisde wurdt opnij ferwiisd nei it bewarre bestân, en de kopyen wurde wiske - nei in befêstiging dy't krekt oanjout wat der barre sil. Referinsjes wurde bywurke yn **elke iepen presintaasje- en dokumintljepper**, ynklusyf net-opsleine feroarings yn dy ljeppers, yn opsleine lokale temalogo's, en yn `.md` presintaasjes dy't op skiif fûn binne yn 'e sykmappen. Sa lit it opromjen gjin ljepper of stylprofyl efter dat nei de kopy wiist dy't fuorthelle is, wylst presintaasjes dy't op it stuit net iepen binne ek trochgean te wurkjen.
- **It wiskjen fan in ôfbylding** warskôget as it noch yn gebrûk is - yn iepen presintaasjes (per dia) en yn presintaasjes op skiif dy't op it stuit net iepen binne (per bestân, markearre as "net iepen").

<a id="per-slide-options"></a>

## Opsjes per dia

Under elke bewurker kinne jo ynstelle:

- **Automatysk foarútgean** nei N sekonden.
- **TLP fan dizze dia** - in Traffic Light Protocol-nivo (sjoch hjirûnder).
- **It logo** en **de fuottekst** op dizze dia sjen litte/ferbergje.
- **Tabel bewurkber by it presintearjen** (allinich tabeldia's) - standert út; as oan, kin de tabel live feroare wurde tidens in presintaasje.
- **Sprekkersnotysjes** - ynklapber amber blok ûnderoan de bewurker (opslein yn 'e Marp Markdown en opnommen yn PPTX-eksport). Brûk de knop "ôfwize" yn 'e koptekst om it fjild te wiskjen; "ûngedien meitsje" herstelt wiske sprekkersnotysjes.
- **Brûkersnotysjes** - ynklapber blau blok ûnder sprekkersnotysjes (opslein yn in sydspan, net yn 'e Markdown). Brûk de knop 'ôfwize' yn 'e koptekst om se foar dy dia te ferwiderjen. Dia's mei brûkersnotysjes litte in blauwe badge sjen op 'e miniatuer yn' e dialist.

Beide notysjeblokken **begjinne ynklapt op in dia dy't gjin hat, en begjinne útwreide op in dia dy't se hat** - sadat it blok krekt iepen is as der wat te lêzen is. Mei de hân útwreidzje of ynklapje bliuwt wylst jo op dy dia bliuwe (en op dy side fan in dia mei meardere siden mei rike tekst); nei in oare dia gean stelt de fraach opnij foar dy dia.
- In opsjonele **audio-** taheaksel.

<a id="style-from-a-slide-onward-2996"></a>

### Styl fan in dia ôf (#2996)

Brûk **Fan dizze dia ôf** boppe de dia-editor om in stylprofyl te kiezen. Elke kar jildt **fan 'e aktive dia oant it ein** en ferfangt alle lettere stylwikselingen. Om opnij te wikseljen, selektearje in styl op 'e lettere dia. Kies *Presintaasjestyl* om de standertstyl fan 'e presintaasje te brûken fan 'e aktive dia ôf. De kontrôle toant de hjoeddeiske styl. As it ynsteld wie op in eardere dia, toant de tooltip it dianûmer. De dia dy't de wikseling begjint hat in badge. Miniatueren, it oersjoch, de presintator, it publykfinster en elke eksport litte de wikseling sjen en drage; yn 'e Markdown it reizget as `<!-- ocideck_style: <profile name> -->`, in opmerking dy't oare Marp-ark stil negearje. In marker dy't in profyl neamt dat hjir net bestiet, wurdt werjûn yn 'e presintaasjestyl - nea in flater, nea ferlerne tekst.

De kar foar presintaasjestyl yn *Presintaasje-eigenskippen* feroaret allinich de *standertstyl*: dia's ûnder in skeakel hâlde harren eigen, en it dialoochfinster seit hoefolle dat binne. Om de hiele presintaasje dochs te ferienigjen, selektearje Tapasse *op alle dia's* - ien ûngedienbere stap dy't it keazen profyl ynstelt en de skeakels fan dizze presintaasje fuortsmyt (#3143).

<a id="importing-openkat-reports-desktop"></a>

## Ymportearjen OpenKAT rapporten (buroblêd)

*(Wizige 2026-08-03, #1158: OpenKAT is no in eigen yntegraasje mei in eigen skeakel op it ljepblêd Yntegraasjes. Oant doe dielde it de ienige skeakel fan 'e module Importeren.)*

OpenKAT is in yntegraasje: **Ynstellingen → Yntegraasjes**, standert útskeakele. Op it ljepblêd Yntegraasjes hat elke ferbining syn eigen oan/út-skeakel (plus in *Alles inschakelen* / *Alles útskeakelen* kontrôle foar allegear tagelyk). Omskeakelje OpenKAT op en twa blokken ferskine ûnder de skeakel: **Vanuit een map** (map ymportearje) en **Vanuit een OpenKAT-tsjinner** (live ferbining mei ien of mear Rocky-ynstallaasjes). De mapymport lêst allinich de map dy't jo kieze - neat dêryn wurdt feroare of earne hinne stjoerd.

It ljepblêd Yntegraasjes listet elke yntegraasje op dy't jo platfoarm sjen litte kin. Op it web de OpenKAT kaart bliuwt sichtber mar útskeakele - de mapkiezer en OS-kaaisleutel besteane allinich op buroblêd - mei in rigel dy't oanjout dat de ferbining allinich wurket yn 'e buroblêdbuild.

Oerskeakelje OpenKAT letter útskeakelje nimt it yngongspunt net fuort salang't in rapportmap ynsteld is **of teminsten ien server ferbûn is**: in besteande OpenKAT presintaasje kin noch altyd bywurke of feilich opnij makke wurde as in nij rapport. Wat fuortgiet is it menu-item foar ien dy't noait wat ymportearret.

<a id="from-a-folder"></a>

#### Fanút in map

Der binne trije manieren om deselde buroblêdrûte te begjinnen: **Rapportages controleren…** yn it ljepblêd Yntegraasjes, **OpenKAT-rapport meitsje…** op it iepeningsskerm, en it menu-item. Kies earst (of brûk it opnij) de rapportmap. OciDeck kontrolearret it allinich-lêzen - neat yn 'e map wurdt feroare of ferstjoerd - en iepenet dan in koarte wizard. It iepeningsskerm is wêr't jo telâne komme as der gjin presintaasje iepen is, wat faak is wêr't jo begjinne mei de eksport fan juster.

De wizard stelt earst ien fraach en liedt de rapportlayout dêrfan ôf:

| Fraach | Wat jo folgjende kieze |
| --- | --- |
| **Hokker organisaasjes freegje oandacht?** | De eardere mjitting (de nijste is aktueel); opsjoneel de organisaasjes, taal en titel. |
| **Wat feroaret by ien organisaasje?** | De organisaasje en har eardere mjitting (de nijste is aktueel); opsjoneel taal en titel. |
| **Hokker systemen binne kwetsber foar in CVE?** | In CVE fûn yn 'e rapporten; opsjoneel taal en titel. |
| **Zijn de metingen compleet en actueel?** | Gjin ekstra ynfier nedich; taal en titel bliuwe opsjoneel. |

De side-by-side foarbyld- en resinsjestap litte it selektearre senario en de feiten sjen OciDeck eins fûn. Warskôgings foar resinsjes identifisearje de troffen organisaasje; in ferâldere mjitting lit ek syn leeftyd en de konfigurearre frisheidslimyt sjen. In fraach is net beskikber ynstee fan te rieden as it bewiis ûntbrekt: in ferliking hat twa mjittingen nedich, en de CVE-fraach hat betroubere CVE-referinsjes nedich dy't eksplisyt troch de boarne oanjûn binne. De konkrete OpenKAT Adapters ferklearje op it stuit **net** dy CVE-betrouberens. Dêrtroch kin de CVE-kaart korrekt net beskikber bliuwe, sels as in eksport wearden befettet dy't lykje op CVE ID's.

Mei in OpenKAT rapport iepen, freget de wizard earst oft **dit rapport bywurke wurde** moat of **in nij rapport makke wurde moat**. Allinnich bywurkjen fan ferfarskingen generearre OpenKAT werjeften en bewarret dia's dy't jo mei de hân tafoege hawwe; it meitsjen fan in nij rapport iepenet in nij ljepblêd. OciDeck ferifiearret de net-feroare generearre orizjinelen foardat se ferfongen wurde. As in âlde presintaasje of in dia kopiearre en bewurke is yn in oare Markdown ark bewiist net mear hokker blok it generearre orizjineel is, de bywurking stoppet en biedt **As nij rapport meitsje**; de besteande presintaasje bliuwt net feroare. As it bouwen mislearret, bliuwe de keuzes op har plak en biedt de wizard **Opnij besykje**, **Keuzes wizen…**, en it ymportrapport ynstee fan jo werom te stjoeren nei it begjin. It resultearjende rapport is in gewoane presintaasje, mei deselde werjeftegrinzen hjirûnder, sadat grutte boarnen lêsber bliuwe. De measte oersjochdia's behâlde elke rige dy't yn 'e presintaasje boud is en litte allinich in seleksje sjen. Libbensyklus-, CVE- en monitoringtabellen binne bewust oars: de presintaasje befettet maksimaal it konfigurearre oantal rigen plus in sichtbere meidieling dat resultaten weilitten binne. De OpenKAT boarnemap bliuwt kompleet en net feroare; Markdown en eksporten befetsje allinich de rapportgegevens dy't eins foar har publyk boud binne.

Foar de managementfraach lit in portefúlje mei mear as ien organisaasje earst sjen wêr't oandacht nedich is, dan wat der feroare is en de details. De tabel ' **Deze organisaties vragen aandacht'** wurdt transparant rangearre op basis fan krityske befiningen, hege befiningen en de systemen dy't kwetsber binne foar dy befiningen. Organisaasjes sûnder ien fan beide wurde weilitten; as gjinien kwalifisearret, seit de slide dat direkt. Yn in Nederlânsk rapport binne earnst-, befinings- en kontrôletermen ek Nederlânsk:

| Glide | Wat it seit |
| --- | --- |
| Dizze organisaasjes freegje oandacht | Organisaasjes rangearre op basis fan krityske befiningen, hege befiningen en kwetsbere systemen. It is ôfwêzich foar ien organisaasje. |
| Wat seit dit rapport | De konklúzje yn wurden ("42 meer middelzware bevindingen"), en better/slechter/mingd. It ferskynt allinich as de mjittingen oantoanber fergelykber binne; in earste rapport hat gjin feroaring te melden. |
| Kernpijfers | In skoarekaart: elke earnstberik en it oantal kwetsbere systemen, neist wat it wie, mei de feroaring yn kleur. |
| Ferloop oer de tiid | In line per earnstichheidsbân oer elke mjitdatum. Mei ien mjitting bliuwt it in staafdiagram fan 'e hjoeddeistige ferdieling. As de mjitdekking net te fergelykjen is, seit dizze dia sels dat de searje net as in trend lêzen wurde moat; der wurdt gjin aparte warskôgingsdia tafoege. |
| Wat is der yn byld | De ynventaris - systemen, hostnammen, IPv4/IPv6, fyntypen. Apart hâlden fan 'e sifers dy't kleurje, om't mear systemen yn sicht gjin min nijs is. |
| Ernst per organisaasje | In waarmtekaart, ien rige per organisaasje, dy't de folsleine earnstferdieling efter de oandachtsranglist sjen lit. |
| Meast foarkommende befyndingen | De fynsttypen, earst it minste, mei hoefolle nij binne sûnt de foarige mjitting. |
| Wat OpenKAT oanried | De oanbefelling OpenKAT sels jout foar de swierste problemen, ûnder in kopke elk. |
| Langst iepenstaande befiningen | Aldste earst, mei earnst en iepen dagen - teld tsjin de rapportdatum, net de klok fan hjoed, sadat de presintaasje noch deselde sifers sjen lit oer seis moannen. |
| Befeiligingskontrôles | Per kontrôle: it oantal dat oerienkomt mei de easken, it beoardielde totaal en it resultearjende oandiel. De dia is ôfwêzich as de boarne gjin brûkbere noemer hat. |

Dan, per organisaasje: in seksjedia, in eigen skoarekaart, in eigen trendline (fan 'e twadde mjitting ôf), de systemen mei de measte befiningen, en de systemen dy't ferbettere binne.

In dia sûnder wat te sizzen wurdt weilitten ynstee fan leech werjûn: gjin heatmap foar ien organisaasje, gjin oanbefellingsdia as de boarne gjin oanbefellings befettet, gjin trendline troch ien punt. En der wurdt neat útfûn boppe-op de mjitting - gjin útfûne algemiene risikoskoare, en gjin doelbannen ûnder de kontrôlekaart, want hokker persintaazje telt as goed genôch is net iets... OpenKAT mjitten. De ymport is earlik oer wat it dien hat - it berjocht telt wat laden is en wat oerslein is (duplikaten, net-erkende of ûnjildige bestannen, en bestannen boppe de gruttelimyt; de map komt fan bûten, dus it wurdt binnen grinzen lêzen). Allinnich buroblêd: de ymport lêst in map fan skiif.

<a id="from-an-openkat-server"></a>

#### Fan in OpenKAT tsjinner

*(Tafoege 2026-08-05: live Rocky-ferbining, meardere ynstallaasjes.)*

Op it buroblêd kinne jo ien of mear ferbine OpenKAT omjouwings (bygelyks produksje en akseptaasje). **Server tafoegje…** iepenet in koarte wizard: werjaannamme, Rocky basis-URL, in opsjonele *Eigen netwurk (LAN)* switch as OpenKAT rint op jo privee netwurk (HTTP en privee adressen binne allinich tastien as dy skeakel oan is; oars is HTTPS fereaske), en in API-token fan jo OpenKAT behearder. De token wurdt opslein yn 'e OS-kaaisleutelhanger op dit apparaat - net yn 'e presintaasje of yn app-foarkarren. Jo testje de ferbining foardat jo opslaan; elke bewarre server ferskynt as in kaart mei **Testen**, **Bewerken** en **Ferwideren**.

**Rapportage van server…** (Yntegraasjes, menu of kommandopalet) begeliedt jo troch it kiezen fan in server-, organisaasje- en aggregaatorganisaasjerapport - deselde rapportfoarm dy't de mapymport ferwachtet. Rocky's iepenbiere REST API listet organisaasjes en rapporten op, mar bleatstelt net altyd de folsleine JSON-envelop. OciDeck dêrom hellet de rapportynhâld **op** deselde wize op as in hânmjittige eksport: eksportearje it keazen rapport as JSON yn OpenKAT, kies dan dat JSON-bestân of in map mei eksporten yn it dialoochfinster. As jo Rocky-ferzje al oanbiedt `GET /api/v1/report/{id}/json/`, OciDeck besiket dat earst en slaat de hânmjittige stap oer as it slagget. Der is gjin reseptplanning, gjin direkte tagong ta Octopoes of Bytes, en gjin ferburgen sesje-oanmelding. Elke run brûkt presys ien server; neat wikselt stilwei de "aktive" ynstallaasje.

Twa eksportfoarmen wurde erkend, beide OpenKAT skriuwt hjoed: it **organisaasjerapport** (ien platte gearfetting fan 'e hiele organisaasje) en de eksport **fan rapporten per asset** (opdield op rapporttype en dan op objekt). Yn 'e foarm per asset steane de befiningen yn 'e subrapporten - `findings-report` is normaal leech - dêr't se wei lêzen wurde. Bestannen dy't net OpenKAT rapporten wurde oerslein en neamd yn it ymportlogboek ynstee fan heal ymportearre.

De snapshotdatum komt fan 'e eksport sels dêr't it ien ( `created_at`) draacht, oars fan 'e bestânsnammestempel OpenKAT brûkt ( `<organisation>_20260319200604.json`), en oars fan 'e wizigingsdatum fan it bestân. Nea fan "no": it opnij ymportearjen fan deselde map moat deselde presintaasje produsearje, oars wurdt de trendline in grafyk fan hoe faak jo op Ymportearje drukt hawwe.

<a id="headless-reporting-api-and-wizard"></a>

#### Headless rapportaazje API en wizard

Deselde kanonike OpenKAT **feiten kinne oan in headless** reporting API jûn wurde troch in oare Dart-oprop. It nimt in stabile senario-ID, portefúlje- of organisaasje-berik, as-fan-datums, opsjonele CVE ID, Nederlânsk of Ingelsk, titel en beheind belied. It jout in normale OciDeck presintaasje tegearre mei de werklike mjittingen, boarnespoaren en typde warskôgings of flaters; it makket gjin rapportbestânsformaat. De buroblêdwizard is in aparte frontend: it bereidt in lokale map foar, biedt fjouwer begryplike begjinfragen, en freget dan: **Welk rapport beantwurdet jo fraach?** De motor sels hat gjin ôfhinklikens fan kiezer, provider of widget.

De fjouwer tsjoenderfamyljes en harren resepten binne:

| Begjinfraach | Senario-ID's |
| --- | --- |
| **Hokker organisaasjes freegje oandacht?** | `management-overview`, `organization-comparison`, `portfolio-trend`, `finding-type-prevalence`, `critical-high-concentration`, `control-coverage`, `recommendations-overview` |
| **Wat feroaret by ien organisaasje?** | `organization-overview`, `weekly-comparison`, `finding-lifecycle`, `finding-age`, `system-hotspots`, `system-changes`, `control-changes`, `asset-inventory`, `monitoring-coverage`, `monitoring-changes` |
| **Hoe is it makke troch in CVE?** | `cve-exposure`, `cve-landscape`, `cve-changes` |
| **Zijn de metingen compleet en actueel?** | `data-quality`, `measurement-accountability` |

De earste pear resepten yn elke famylje wurde oanrikkemandearre; de rest steane efter **Mear rapportfragen**. In kaart is of beskikber of jout syn konkrete bewiisbasearre reden. It is net allinich ynskeakele om't in fjild tafallich nuttich liket.

Elk resept is in ferklearjende oardere seleksje fan werbrûkbere rapportblokken, lykas organisaasjeferliking, portefúljetrend, fynprevalinsje, libbenssyklus, leeftyd, systeemhotspots, CVE-lânskip, kontrôles, oanbefellings, aktiva-ynventarisaasje, monitoring en mjitferantwurdlikens. It blokregister, net de wizard, is eigener fan 'e omfang, fereaske kapasiteit, foarige-datum/CVE-easken, weglatingsgedrach en limiten fan elk blok. Dêrom fereasket in nij resept gjin nije keatling fan UI-betingsten en wêrom't in ynjektearre resept in feiligenspoarte net ferswakje kin.

De buroblêdwizard hâldt dy rûte en syn keuzes by, wylst syn dialooch, kaarten en foarbyld it selektearre uterliksprofyl fan 'e applikaasje folgje: syn oerflakken en kleurrollen, de OciDeck aksinttaal, en deselde kompakte rûne hoeken.

In eksplisite fergelikingsdatum moat foarôfgean oan de hjoeddeiske datum en moat oplosse nei in echt âldere mjitting. De konfigurearre tabellimyt is in echt konstruksjebudzjet foar libbenssyklus-, CVE- en monitoringtabellen; as der mear rigen besteane, seit de lêste sichtbere rige dat resultaten weilitten binne. In wyklikse libbenssyklustabel wurdt weilitten as de boarne gjin stabile fynidentiteiten bewize kin.

De CVE-resepten riede CVE-ID's net út tafallige tekst: se fereaskje adapter-ferklearre `reliableCveReferences`. Monitoaring fan dekking fereasket adapter-ferklearre `reliableMonitoringStatus`; it kontrolearjen fan feroarings fereaskje ek skiednis en stabile asset-identiteit. CVE-feroarings fereaskje dêrneist fergelykbere dekking. Fyntiid fereasket betrouber `openedAt`; libbenssyklus fereasket stabile fynidentiteit; kontrôleferoarings fereaskje betroubere neamers en fergelykbere dekking. De twa hjoeddeiske map-ymport-adapters ferklearje noch betroubere CVE-referinsjes noch betroubere monitoaringsstatus. Dy fragen bliuwe dêrom sichtber mar net beskikber en jouwe in typearre resultaat fan ûntbrekkende mooglikheden werom, ynstee fan in antwurd út te finen. In ûntbrekkende asset of in ûnbekende status wurdt nea tafoege, fuorthelle of monitoarre neamd.

"Afwêzich", "ûnbekend" en "net mear waarnommen" binne bewust ferskillend. In ûntbrekkende selektearre mjitting wurdt rapportearre as ûntbrekkend; in nulstatus, datum of net-bewiisde identiteit is ûnbekend; en in histoaryske ferliking kin allinich sizze " **net mear waarnommen"** foar bewiisde fergelykbere waarnimmings. It betsjut nea oplost. Likegoed binne der mar in pear befiningen dy't gjin feiligens fêststelle, in asset yn in eksport stelt gjin monitoaring fêst, en in ratio wurdt allinich werjûn as de teller en de noemer beide betrouber binne.

Seleksje brûkt de lêste brûkbere snapshot op of foar elke oanfrege datum. Resepten dy't freegje om in eardere fergelikingsdatum fereaskje dat jo dy datum eksplisyt kieze; de motor ferifiearret dan dat it oplost nei in echt âldere snapshot. It rapport registrearret altyd de oanfrege en eins brûkte datums, leeftyd en organisaasje. Boarnebestânsnamme, hash en skema wurde brûkt foar diagnostyk en wurde allinich werjûn troch it boarne-ferantwurdingsblok. Ranglist hat deterministyske tiebreakers: organisaasjeferliking is kritysk, heech, troffen systemen, dan namme; fyntypen en CVE's begjinne mei troffen organisaasjes; CVE's wurde deduplikearre per CVE, organisaasje, systeem en fynst. De komponist past in konstruksjebudzjet ta foardat rigen boud wurde en in net-destruktyf werjaanfinster op tabellen; it toant in dúdlike weglatingsmelding wêr't rigen net boud binne.

Generearre dia's hawwe in stabile senario-/blok-/werjeftemarker. Bywurkjen ferfangt allinich bewiisde, net-feroare generearre orizjinelen; it ferwideret ferâldere generearre werjeften as it resept feroaret, mar bewarret hânmjittige dia's en kopyen. In feroare of dûbelsinnige generearre oarsprong stopet de bywurking mei in fail-close en lit de besteande presintaasje net-feroare.

<a id="importing-presentations-powerpoint-keynote-impress"></a>

## Presintaasjes ymportearje (PowerPoint, Keynote, Impress)

*(Tafoege 2026-07-24.)*

**Presentaties importeren...** turns a PowerPoint ( `.pptx`, of in `.potx` sjabloan mei foarbylddia's), LibreOffice Impress ( `.odp`) of Appel Keynote ( `.key`) bestân yn in echte OciDeck presintaasje: typearre dia's dy't jo bewurkje kinne, yn gewoane Marp Markdown, net in stapel ôfbyldings fan 'e dia's fan in oar. It stiet efter de module **Ymportearje (** **Ynstellings → Útbreidingen → Ymportearje**, standert út), dus it ferskynt as dy module ynskeakele is. *(Wizige 2026-08-03, #1158: de module Ymportearje beslacht no allinich dizze presintaasje-ymport; OpenKAT ferhuze nei syn eigen yntegraasje, hjirboppe beskreaun.)* Oars as de OpenKAT ymportearje it lêst de bytes fan it bestân dat jo keazen hawwe ynstee fan in map op skiif, dus dizze bestiet ek yn 'e browserferzje.

**IN PowerPoint sjabloan sûnder dia's wurdt in werbrûkbere styl.** Selektearje de `.potx` troch deselde ymportaksje. OciDeck jout in foarbyld fan titel-, ynhâld- en seksjekleuren en listet de wearden dy't it wol en net oannimme kin. Jou de styl in nije namme en bewarje it; besteande presintaasjes behâlde har selektearre styl. De kleuren en it lettertype fan 'e earste diamaster, en alle beskikbere eftergrûn-, fuottekst- en dianûmers kinne brûkt wurde. Nei it ynspektearjen fan in fêst hoekelogo of merkstrip kinne jo kieze om it op te nimmen. Frije posysjonearring, PowerPoint yndielingen, animaasjes, oergongen, ekstra masters en oare fêste ôfbyldings wurde net yn 'e styl opnommen. In sjabloan sûnder brûkbere styleigenskippen wurdt ôfwiisd sûnder in leech profyl oan te meitsjen. `.potm` wurdt net stipe. In sjabloan `.potx` mei foarbylddia's folget de normale presintaasje-ymport; kontrolearje de dia's en opmaak nei konverzje. In dia-frij `.potx` yn in ymportwachtrige wurdt net bewarre as in lege presintaasje: ymportearje dat bestân apart om de styl te kontrolearjen.

Jo sille it op twa plakken fine: op it **iepeningsskerm**, direkt ûnder *Nieuwe presentatie* — deselde plak dy't *Dokumint ymportearjen…* ynnimt ûnder *Nieuw document* — en yn it **… menu** fan in iepen wurkromte. *(De knop foar it iepeningsskerm is tafoege op 21-09-2026; dêrfoar gie de ienige rûte troch it menu fan in iepene presintaasje, dus immen dy't mei in oankaam `.pptx` fûn ynstee de dokumintymport, wêr't presintaasjes griis binne, om't dy wei nei `.docx`/ liedt `.odt`.)*

**As jo ynstee nei "Iepenje ..." gripe, OciDeck wiist jo de goede wei.**  *(Tafoege 2026-08-03, #1175.)* "Iepenje…" is foar Markdown en `.ocideck` bestannen, dus it kiezen fan in `.pptx`/ `.potx`/ `.odp`/ `.key` dêr gie eartiids dea ein op "dit bestân is gjin lêsbere tekst —OciDeck iepenet Markdown ", sûnder oanwizing dat der sels in ymport bestiet. No herkent dat berjocht de presintaasje en biedt in útwei: mei de module **Ymportearje oan, befettet de melding in knop** **Ymportearje** dy't de konverzje begjint op it bestân dat jo krekt keazen hawwe - jo hoege it menu-item net opnij te finen of it bestân opnij te kiezen. As de module noch út is, neamt it wat jo keazen hawwe en stjoert it jo nei **Ynstellings** om de module yn te skeakeljen, ynstee fan it stil yn te skeakeljen.

**Jo kinne presintaasjes ek direkt nei it finster slepe.**  *(Tafoege 2026-08-03, #1175.)* Ien of mear `.pptx`/ `.potx`/ `.odp`/ `.key` bestannen pleatse op OciDeck stjoert se nei deselde ymport - ien bestân iepenet direkt, ferskate geane nei it wachtrige-dialoochfinster (folchoarder en bestimming), krekt lykas it menu-item. In mingde drop is prima: Markdown, ôfbyldings en presintaasjes nimme elk har eigen rûte. As de module **Importearje** útskeakele is, toant in pleatste presintaasje deselde oanwizer nei **Ynstellings** ynstee fan stil te ymportearjen. Wurket op buroblêd en yn 'e browser.

It formaat wurdt bepaald troch *yn* it bestân te sjen, net troch de útwreiding: a `.pptx` wurdt erkend troch it presintaasjediel dat it altyd befettet, an `.odp` troch it oanjûne mediatype, a `.key` troch syn `Index/` argiven. In bestân dat gjin lêsber argyf is, wurdt wegere mei de eigentlike reden ("dit bestân is gjin jildich zip-argyf", "beskeadige zip-argyf") ynstee fan it folle betiizjender "gjin dia's fûn". De presintaasjetitel komt fan 'e eigen dokuminteigenskippen fan' e boarne, weromfallend op 'e bestânsnamme.

**It finster bliuwt responsyf, en jo kinne stopje.** It lêzen fan in presintaasje - útpakke, parse, dekomprimearje, rekonstruearje, klassifisearje - is echt wurk, en in grut of fijannich bestân soe it finster sekonden befrieze sûnder dat der in lange ymport te ûnderskieden wie fan in fêstsittende. Dat wurk rint no op in eftergrûnwurker, sadat de ynterface bliuwt tekenjen en ynfier nimt wylst it giet. In ymport fan ien bestân lit in lyts foarútgongsfinster sjen mei in *Stoppen-* knop; stopjen beëiniget it lêzen binnen in momint en produseart neat - gjin healboude presintaasje, neat dat nei skiif skreaun is. De browserferzje hat gjin twadde thread, dus dêr rint itselde wurk yn 'e pagina, noch altyd mei it foarútgongsfinster en de *Stoppen-* knop en noch altyd beheind troch de eigen grutte- en tiidsgrinzen fan 'e ymport.

**In werhelle ôfbylding boppe- of ûnderkant kin it presintaasjelogo wurde.** OciDeck fergeliket ôfbyldings op basis fan har werklike ynhâld, sadat de bestânsnamme net itselde hoecht te wêzen, en twa kear foarkomme is genôch - it logo hoecht net op elke dia te ferskinen. PowerPoint Sjabloanen sette soms in lyts logo yn in wite koptekst of fuottekst oer folsleine breedte op 'e diamaster. OciDeck erkent dy konstruksje ek: it biedt de kompakte hoekemark foar erkenning, wylst de folsleine strip bewarre bliuwt as ûnderdiel fan 'e ymportearre hûsstyl. De boarnerâne, hichte en logogrutte wurde bewarre. Op in titelslide bliuwe de titel en ekstra ynformaasje boppe de strip, wylst de ûndertitel/byline deryn sitte kin, krekt as yn 'e boarne. As dy ôfbylding al it logo is fan ien fan jo stylprofilen, OciDeck lit sjen dat oerienkomt as ekstra bewiis en kin it duorsume logo-bestân opnij brûke; de oare stylwearden komme noch altyd út 'e boarnepresintaasje. Jo kieze altyd wat dermei bart: hâld it as in gewoane diaôfbylding, lit it hielendal út 'e ymport wei, of brûk it as it logo. As jo it as it logo brûke, ferpleatst it út 'e dia-layouts en yn 'e presintaasjestyl; jo kieze dan tusken it brûken fan dy styl allinich yn dizze presintaasje of it tafoegjen oan OciDeck ûnder in namme foar letter gebrûk. Yn 'e webferzje bliuwt it logo by dizze presintaasje: de browser kin it net bewarje as ûnderdiel fan in werbrûkbere styl. De wachtrige ûnderbrekt gjin batch foar dizze fraach en hâldt dêrom ûnbekende kandidaten as gewoane ôfbyldings.

**In titelslide kin mear befetsje as in titel en ûndertitel.** Yn 'e titelbewurker befettet *Oanfoljende ynformaasje* gewoane Markdown foar details lykas in datum, lokaasje of ferzje. Yn it bestân binne dit gewoan paragrafen nei de `#` titel en opsjonele `##` ûndertitel, sadat se bûten lêsber bliuwe OciDeck en oerlibje it opslaan en opnij iepenjen. Besteande titeldia's hoege net te migrearjen: mei in leech fjild, en mei in styl dy't gjin merkstrip hat, bliuwt de bekende klassike titellayout net feroare.

**It is gjin ien-op-ien kopy, en it seit dat foardat it begjint.** OciDeck 's slidemodel is bewust ienfâldiger as PowerPoint 's - fêste yndielingen, ien diagram of ien tabel per dia, gjin frije posysjonearring - dus in konverzje ferliest altyd wat. In dialooch seit dat foarôf, tegearre mei it advys om ymportearre presintaasjes yn in eigen map te hâlden, en biedt *Net mear toanen* as jo it lêzen hawwe. Immen letter fertelle wat ferlern gien is, is net deselde belofte as it har fan tefoaren fertelle.

**Wat net past wurdt in dia dy't jo lêze kinne.** Nei elke boarnedia dy't wat ferlern hat, foeget de ymport in frije- yn. Markdown notysjeslide — *Net oernommen fan slide 7* — it neamen fan elke ferlern funksje en, wêr't in diel dêrfan rêden is, wêr't dat diel hinne gien is. Ferliezen dy't ta it dokumint as gehiel hearre ynstee fan ta ien slide krije ien sokke notysje oan 'e ein fan' e presintaasje. Neat ferdwynt stil: jo lêze de notysje, beslute wat jo dwaan wolle en wiskje it. It berjocht nei de ymport telt hoefolle dia's echt ferlies meidroegen, sadat jo witte oft der wol wat is om nei te sjen.

**Jo beslute per dia wat in heale konverzje wurde moat.** It ymportearjen fan in inkele triem stoppet ien kear, nei it lêzen fan it triem en foar it bouwen fan 'e presintaasje, en freget - mar allinich as der dia's binne dy't echt wat ferlieze. In dia dy't skjin konvertearret is nea ûnderdiel fan 'e fraach en wurdt nea rekke troch it antwurd, hoe't jo it ek beantwurdzje: ien kar hoecht net in hiele presintaasje leech te meitsjen. Elke probleemdia wurdt neamd mei syn boarnenûmer en titel mei de redenen derûnder, want sûnder te witten *wat* der misgien is, is de kar in rieden, en elk biedt:

- **Sa folslein mooglik** — de slide wurdt sa folslein mooglik oerdroegen, mei de notysje "net oerdroegen" derneist. Dit is it gedrach dat hjirboppe beskreaun is, en it bliuwt de fallback wêr't de fraach net steld wurdt: yn 'e wachtrige, nei *Net mear fragen*, en foar elke slide dy't it antwurd net neamt.
- **Alle ôfbyldings** - de ôfbyldings dy't de dia al befette (ien of twa) wurde in ôfbyldingsdia en de tekst wurdt fuortsmiten. **Dit wurdt de boarnedia net werjûn.** OciDeck start gjin ekstern programma en nimt gjin eksterne ôfhinklikens om in dia yn in bitmap te feroarjen; wat jo bewarje is wat yn it bestân wie as in ôfbylding, neat mear. Allinnich oanbean foar in dia dy't in ôfbylding hat - en as jo it ynstelle foar alles tagelyk, wurdt in dia sûnder in ôfbylding oerslein, om't in ôfbyldingsdia sûnder in ôfbylding neat is.
- **Oerslaan** — de dia sels wurdt hielendal net oanmakke; wat oerbliuwt is de notysje dy't seit hokker dia dit wie en wêrom't er fuort is. Foar in dia waans yndieling de betsjutting hie, kin in heale konverzje slimmer wêze as neat.

De koptekst fan 'e notysjeslide folget de kar, dus de presintaasje sels seit wat der bard is: *Net oernommen fan slide 7*, *Dia 7 oergeslagen*, of *Dia 7: allinnich de ôfbylding oernommen*. Elke slide begjint mei it eigen foarstel fan 'e ymport - *Alleen de ôfbylding* wêr't de slide in ôfbylding hat, *Sa folslein mooglik* wêr't it gjin hat - en ien rige knoppen stelt elke slide tagelyk yn, wat it ienige wurkbere antwurd is by tweintich probleemslides. *Net mear fragen* slaat de fraach fan doe ôf oer en nimt *Sa folslein mooglik* elke kear; it wurdt allinich ûnthâlden as jo trochgean mei ymportearjen, net as jo annulearje.

**Annulearjen annulearret de ymport.**  *Import afbreken*, of it sluten fan it dialoochfinster, produseart hielendal gjin presintaasje - gjin stilswijende 'best-effort'. In fraach dy't jo mei "nee" kinne beantwurdzje en it ding dochs krije, is gjin fraach.

**De wachtrige freget net.** It ymportearjen fan mear as ien bestân tagelyk bringt altyd alles sa folslein mooglik oer. Tsien bestannen kear in fraach per slide is gjin rûte, dus it bulkpad hâldt it âlde, ferliesleaze-per-notysje-gedrach sûnder ûnderbrekking.

| Komt oer | Efterlitten |
| --- | --- |
| Titels en ûndertitels; seksjedia's. | Animaasjes en dia-oergongen —OciDeck hat gjin fan beiden. |
| Opsommingslisten, ynklusyf har nêstnivo. | Frije posysjonearring. Unôfhinklik pleatste tekstfakken wurde gearfoege yn lêsfolchoarder, en de notysjedia seit hoefolle it der wiene. |
| Twa tekstkolommen, te werkennen oan hoe't de tekstfakken neist elkoar sitte. | Gearfoege tabelsellen. GFM-tabellen hawwe gjin spans, dus de sellen wurde flak makke en de gearfoeging wurdt rapportearre. |
| Ien of twa ôfbyldings per dia, mei harren ûnderskriften, sa't de auteur se pleatst hat: in ôfbylding rotearre, spegele of bysnien yn PowerPoint, Impress of Keynote komt op dy manier oan, om't it útsnijen en it omdraaien yn 'e piksels bakt wurde ynstee fan falle te litten. PowerPoint Omslach- en slútôfbyldings dy't erfd binne fan in dia-opmaak, en fêste ôfbyldings dy't erfd binne fan syn diamaster, telle ek as sichtbere dia-ynhâld. Tekst-oriïntearre EMF-ôfbyldings wurde konvertearre nei in beheinde PNG; in net-stipe metabestân wurdt rapportearre as ferlies ynstee fan ferdwining. Identike ôfbyldings wurde ien kear opslein. | Audio. Der is gjin audiodiatype om it op te setten, dus de bestânsnamme komt úteinlik yn 'e notysje telâne. |
| Tabellen, earste rige as koptekst. | In tabel *en* in diagram op deselde dia: ien fan 'e twa per dia, en de notysje seit hokker der weilitten is. |
| Diagrammen - type, kategoryen en numerike searjes. | De kleuren en lettertypen fan 'e boarne as der gjin werhelle logo befêstige is. In befêstige logo makket de beskikbere boarnekleuren en it lettertype ûnderdiel fan 'e ymportearre presintaasjestyl. |
| Fideo (PowerPoint en Keynote), sitaten en tiidlinen dêr't de opsommingstekens lêze as `marker :: event`. | |
| Sprekkersnotysjes en hyperlinks - tafoege as eigen items ynstee fan werom te weven yn 'e sin dêr't se weikomme. In keppeling mei in útfierber skema ( `javascript:`, `data:`, `vbscript:`, `file:`) wurdt neutralisearre ynstee fan oerdroegen. | |
| Ferburgen dia's, dy't ferburgen bliuwe: se komme oan as oersleine dia's ynstee fan dat se falle litten of stil werjûn wurde. | |

**Lange listen en grutte tabellen binne beheind, net besunige.** In boarnetabel fan fiifhûndert rigen soe in ûnlêsbere slide meitsje, mar rigen fuortsmite om dat te reparearjen is krekt wat OciDeck docht net. Boppe acht opsommingstekens of tolve tabelrigen krijt de ymportearre dia in [werjeftelimyt](#showing-part-of-the-data-without-losing-any-of-it-view-limits): elk item bliuwt yn 'e presintaasje en allinich de *werjefte* wurdt beheind, wêrby't de line "N fan totaal" it publyk fertelt dat it nei in seleksje sjocht. De limyt folget de boarnefolchoarder ynstee fan in top N te kiezen - in ymporteur hat gjin grûnen om te besluten hokker rigen it wichtichst binne - en jo skeakelje it út yn 'e dia-ynstellingen as jo alles werjûn wolle hawwe.

**Keynote is in spesjaal gefal.** A `.key` befettet hielendal gjin XML; de ynhâld bestiet út komprimearre protokolbuffergegevens waans betsjutting yn 'e eigen applikaasje fan Apple sit. OciDeck rekonstruearret wat it werkenne kin, wat yn 'e praktyk de diatekst, de diafolchoarder, notysjes, en - wêr't de struktueren werkenber binne - tabellen, diagrammen en media is. Wêr't de objektgrafyk hielendal net rekonstruearre wurde kin, falt de ymport werom op 'e foarbyldôfbylding dy't yn it bestân opslein is plus in *Geredde tekst-* dia fan 'e tekst dy't it weromhelje koe, dy't lawaaierich is en as sadanich markearre is. Hoe dan ek, in dokumintbrede notysjedia seit hokker rûte nommen is, dus in tinne Keynote ymport liket noait in folsleine.

**Ien triem, of meardere.** It kiezen fan ien triem iepenet it resultaat as in nij ljepblêd, net bewarre: wêr't in ymport op skiif heart is jo kar, net dy fan 'e app. It kiezen fan mear as ien triem iepenet ynstee in wachtrige, om't tsien ljepblêden gjin resultaat binne. Yn 'e wachtrige stelle jo de folchoarder yn (omheech, omleech, of helje in triem der wer út), wize jo nei ien doelmap, en sjogge jo de rige triem foar triem rinne. Elke presintaasje wurdt dêr bewarre as syn eigen `.md` mei in eigen `images/` map derneist, ûnder in namme dy't noait wat oerskriuwt - in twadde presintaasje mei deselde titel wurdt `-2`. In triem dat mislearret, stoppet de rige net; it wurdt markearre, neamd, en de folgjende begjint. *Stoppen* wurdt fuortendaliks fan krêft - it ûnderbrekt it triem dat lêzen wurdt, lykas de triemmen dy't noch net begûn binne - en lit noait in healskreaune presintaasje efter: it triem dat it ûnderbrekt telt as net berikt, net as mislearre. Dêrnei telt it dialoochfinster wat slagge is, wat mislearre is, hoefolle dia's oandacht nedich binne en hoefolle der noait kaam binne, en - it wichtichste - neamt de map, om't dizze presintaasjes net iepenje yn ljepblêden en sûnder dat paad wit nimmen wêr't har wurk hinne gien is. **De wachtrige is allinich foar buroblêden**: it skriuwt elke presintaasje as in bestân yn in map wêr't jo nei wize, en in browser hat gjin map om nei te wizen. It dialoochfinster seit dat ynstee fan in knop oan te bieden dy't net wurkje kin.

**Wêrom in aparte map.** It advys ferskynt twa kear, yn 'e warskôging en wer boppe de mapkiezer, en it is gjin filler. De konverzjekwaliteit ferskilt per boarnebestân en per formaat, dus ymportearre materiaal moat kontrolearre wurde op in manier dy't jo eigen wurk net hoecht te dwaan. As jo it apart hâlde, witte jo altyd hokker hokker is.

<a id="traffic-light-protocol-tlp"></a>

## Ferkearsljochtprotokol (TLP)

**Wat it is, yn ien sin:** it Traffic Light Protocol is in mienskiplike manier om oan te jaan *hoe breed dit materiaal dield wurde mei* - in konvinsje fan ynsidint-responswurk (FIRST TLP 2.0), net wat OciDeck útfûn. Minst oant meast beheind: `CLEAR` (gjin beheining) · `GREEN` (de bredere mienskip) · `AMBER` (jo organisaasje en har kliïnten, dy't it witte moatte) · `AMBER+STRICT` (allinich jo organisaasje) · `RED` (de neamde minsken yn 'e keamer, en nimmen oars).

**Op himsels is it in markearring, gjin slot.** It kiezen fan in nivo set de offisjele markearring op elke dia en bringt it nei eksport en bestânsmetadata, wat it protokol freget - de ûntfanger wurdt ferteld wat de regels binne. It hâldt jo net op himsels tsjin om te eksportearjen. It yn in drompel feroarje is in aparte skeakel: *Ynstellings → Algemien → Klassifikaasjehanthavening*, hjirûnder beskreaun. It eksportdialoochfinster seit yn hokker fan 'e twa jo binne, om't in `TLP:RED` dy't stil neat docht in ferwachting wekket dy't it net foldocht. *(Lûdop sein hjir en yn 'e ynterface op 2026-07-22, #627: de chip siet op it twadde meast promininte plak yn 'e app sûnder útlis.)*

In presintaasje hat in algemien TLP-nivo (ynsteld fanút de **TLP-** chip yn 'e titelbalke, of ûnder *Presintaasje-eigenskippen* ). Elke dia kin *ek* syn eigen nivo hawwe ( *opsjes per dia* ). As jo presintearje of eksportearje, wurde dia's wêrfan it nivo **stranger** is as it nivo dat foar de presintaasje keazen is, **ûnthâlden** - sadat deselde presintaasje feilich werjûn wurde kin oan publyk mei ferskillende klaring. Folchoarder, fan minst oant meast beheind: gjin \< Dúdlik \< Grien \< Amber \< Amber+Strang \< Read.

**In weromhâlden dia wurdt markearre wylst jo bewurkje**, om't it gefolch oars ûnsichtber is: it is der gewoan net as jo presintearje, eksportearje of ynpakke. Yn 'e diarail wurdt sa'n dia dimd lykas in oersleine dia en draacht in eigen **Achtergehouden-** flagge, yn syn eigen kleur, mei in tooltip dy't it nivo neamt dat it tsjinhâldt. Boppe de list telt in balke hoefolle der binne. Oerslaan en weromhâlden wurde bewust útinoar hâlden, ek al einigje beide dermei dat de dia net werjûn wurdt: oerslaan is in kar dy't jo per dia makke hawwe, weromhâlden folget út in klassifikaasje dy't jo miskien noait ynsteld hawwe - beide nivo's binne standert op *gjin*, dus ien AMBER-dia falt út in presintaasje wêrfan it eigen nivo noait keazen is. Der is gjin knop op 'e balke: it ferheegjen fan it nivo fan 'e presintaasje is in klassifikaasjebeslút, en it heart by de TLP-chip, net by in opromaksje yn in sydbalke.

As *der neat* mear oer is om te sjen litten of te eksportearjen, neamt it berjocht de eigentlike oarsaak - oerslein, ûnthâlden, of beide. Earder stie der yn alle gefallen "alle dia's wurde oerslein", wat nei *Alles tonen* op 'e oerslaanbalke wiisde - in knop dy't neat feroaret oan in klassifikaasje. *(Korrizjearre 21-07-2026.)*

It klassifisearjen fan in presintaasje is standert **opsjoneel**. In organisaasje kin dat oanskerpe mei de ynstellings **foar hanthavenjen fan klassifikaasje ûnder** *Ynstellings → Algemien → Hanthavenjen fan klassifikaasje* (sjoch *Eksportearje* hjirûnder).

<a id="visual-marking-wysiwyg"></a>

### Fisuele markearring (WYSIWYG)

As in dia klassifisearre wurdt, OciDeck lit de offisjele FIRST TLP 2.0-markering sjen yn 'e foarbyld, presintator, publykfinster, miniatueren en rastereksport (PDF/PPTX). Wat jo op it skerm sjogge is wat de app ferlit - de markering is gjin aparte overlay dy't allinich tafoege wurdt by de eksport.

Foar elke sichtbere dia is it **effektive** nivo it **strangere** fan it presintaasjenivo en it nivo fan dy dia sels. Derneist:

- **Banner** — in swarte balke oer de folsleine breedte oan 'e boppekant mei it kleurde TLP-label (bygelyks `TLP:AMBER`).
- **Badge** - itselde label yn in kompakt fakje rjochtsûnder (of loftsûnder as it logo rjochtsûnder sit), sadat de tekst yn 'e fuottekst oan 'e kant skowe kin.
- **Wettermerk** (opsjoneel, standert út) - in swakke diagonale werhelling fan it TLP-label en it **organisaasjefjild** fan 'e presintaasje oer de dia. Skeakelje it yn ûnder *Ynstellings → Algemien → Klassifikaasjehanthavening → Klassifikaasjewettermerk*.

Dia's sûnder klassifikaasje litte gjin fan it boppesteande sjen. In TLP per dia dy't stranger is as de presintaasje draacht noch altyd by oan de effektive markearring op dia's dy't werjûn wurde.

<a id="privacy-check"></a>

## Privacykontrôle

OciDeck lêst jo dia's op gegevens dy't privacygefoelich kinne wêze - identifikaasjenûmers, kontaktgegevens, adressen en nammen, bankrekken - en rapportearret wat it fynt yn it **kwaliteitspaniel**, neist de kontrast- en lêsberenskontrôles. Elke privacyrige draacht it **PrivacyKat-** skyldmerk ynstee fan it generike warskôgingspictogram, sadat jo yn ien eachopslach in fynst foar persoanlike gegevens kinne ûnderskiede fan in kontrast- of tichtheidsfynst. It is standert oan en kin útskeakele wurde ûnder *Ynstellings → Feiligens → Privacykontrôle*.

It rint **folslein op dit apparaat**. Dia-ynhâld wurdt nergens hinne stjoerd, gjin befiningen wurde bûten de sesje bewarre, en gjin statistiken ferlitte jo masine.

<a id="it-never-shows-you-the-value-it-found"></a>

### It lit jo noait de wearde sjen dy't it fûn hat

In fynst seit *hokker soarte* gegevens it seach en wêr, mei in maskere fragmint ( `j…l`) - nea de wearde sels. In privacykontrôle dy't de fûne nûmers fan boargerservices neamt, hat it probleem ferpleatst, net oplost.

<a id="why-some-findings-are-only-a-hint"></a>

### Wêrom guon befiningen allinich in hint binne

De BSN-kontrôle is it dúdlikste foarbyld fan it ûntwerp. In boargerservicenûmer wurdt validearre troch de *elevenproof*, mar sawat **ien op alve willekeurige njoggensifersnûmers slacht dy test** - bestelnûmers, faktuernûmers, klantnûmers. In scanner dy't foar al dy warskôge, soe binnen in wike útskeakele wurde, en dan detektearret er hielendal neat mear.

Dat betsjut dat de kontrôle sawol de kontrôlesom **as** in kontekstwurd yn 'e buert nedich hat ("BSN", "burgerservicenummer"):

- kontrôlesom **en** kontekst → in echte warskôging;
- kontrôlesom mar gjin kontekst → in ynformative hint, dy't nimmen ûnderbrekt.

De kontrôle fan telefoannûmers ûnderskiedt trije gefallen. By in ynternasjonaal nûmer (`+CC` mei dêrnei it nasjonale nûmer) kontrolearret OciDeck oft de ITU de lânkoade tawiisd hat en oft de lingte oan E.164 foldocht. Dat jout by in treffer in warskôging. In nasjonaal nûmer wurdt werkend mei in skiedingsteken, bygelyks it betochte patroan `06-00000000`. By in rige sifers sûnder skiedingsteken is in wurd as “tel”, “mobiel” of “phone” yn 'e buert nedich. It patroan `0400000000` kin op himsels ek in âld bankrekkennûmer wêze.

(Jo sille fernimme dat dizze hantlieding nea in echt útsjend ynternasjonaal nûmer printet. Dat is mei opsetsin - en de kontrôle soe it markearje as it dat die.)

Deselde redenearring rint troch alles hinne: bekende foarbyldwearden wurde mei opsetsin negearre. It foarbyld IBAN út elke Nederlânske bankhânlieding, it offisjele test-BSN-berik, de testnûmers fan 'e kaartskema's, `example.com` adressen, de reservearre "drama" tillefoanberiken dy't films en hantliedingen brûke ( `555-01xx`, `+49 30 23125 xx`) - gjinien fan har heart ta ien, en in presintaasje dy't read opljochtet op syn eigen demo-ynhâld ferneatiget jo fertrouwen yn elke oare fynst.

<a id="which-countries-it-knows"></a>

### Hokker lannen it ken

De kontrôle is net beheind ta Europa. It ken de nasjonale identifikaasjenûmers fan it grutste part fan 'e EU, de EER, Switserlân en it Feriene Keninkryk, en dêrbûten de Feriene Steaten, Kanada, Austraalje, Yndia, Brazylje, Súd-Afrika, Curaçao en Aruba. **Se binne allegear standert oan.**

"'It measte fan' is mei opsetsin. Syprus, Lúksemboarch, Letlân, Malta, Iislân en Liechtenstein hawwe noch gjin regel, dus se steane **net** yn 'e list - in lânpakket dat jo ynskeakelje kinne dat dan fynt dat neat slimmer is as hielendal gjin pakket, om't it "nimmen hat sjoen" feroaret yn "neat fûn". Se komme werom de dei dat har regel bestiet. Litouwen en Slowakije *falle* ûnder: har nasjonale nûmers diele in formaat en in kontrôlesom mei de Estyske en Tsjechyske nûmers, sadat ien regel beide lannen tsjinnet ynstee fan itselde nûmer twa kear te melden.

Dat lêste diel is in bewuste beslissing ynstee fan in gemak. It ynskeakeljen fan in lânpakket kostet hast neat yn lûd, om't elke regel in kontrôlesom of in kontekstwurdpoarte hat - in Braziliaanske CPF hat twa ûnôfhinklike mod-11-kontrôles, en in Amerikaansk sosjaal feiligensnûmer seit hielendal neat, útsein as de wurden "SSN" of "sosjale feiligens" derneist steane. Mar de reden dat it standert oan *moat* wêze, is net technysk. Beskerming moat net ôfhingje fan oft de auteur wist dat der in seleksjefakje wie. Wa't in presintaasje iepenet mei Amerikaanske of Súd-Afrikaanske persoanlike gegevens deryn, hat de kontrôle it meast nedich op it momint dat se der it minst oan tinke sille.

Jo kinne yndividuele lannen noch útskeakelje ûnder *Ynstellings → Feiligens* as in pakket lûd makket foar jo wurk.

Foar Nederlân giet de kontrôle fierder as it BSN: it âlde BTW-nûmer fan in ienmansbedriuw, it bûtenlânsk boargersnûmer (V-nûmer), it BRP-administraasjenûmer (A-nûmer), it BIG-nûmer fan in soarchprofessional, de AGB-koade en in plysjerapportnûmer. Allinnich de earste dêrfan stiet op himsels. `NL` + njoggen sifers + `B` + twa sifers is in foarm dy't nergens oars foarkomt, en as dy njoggen sifers it alveproof trochkomme, *binne* se it BSN fan 'e eigener - wat krekt is wat it âlde nûmer it wurdich makket om te markearjen en de ferfanging fan nei 2020 ûnskealik makket. De oare fiif binne bleate rigen fan acht, tsien of alve sifers, dus se hawwe in kontekstwurd nedich om deselde reden as it BSN: `Order number 20250131` hat de foarm fan in AGB-koade.

It A-nûmer hat bewust gjin kontrôlesom. Der wurdt faak ien opeaske, mar gjin iepenbiere boarne fan RvIG dokumintearret ien, en rieden soe derfoar soargje dat de kontrôle echte A-nûmers ôfwiist. Foar in privacykontrôle kostet in miste persoanlik nûmer mear as ien warskôging te folle.

<a id="keys-tokens-and-password-hashes"></a>

### Kaaien, tokens en wachtwurdhashes

De measte geheimen wurde werkenber oan harren foarm: in AWS-kaai begjint mei `AKIA`, in GitLab-token mei `glpat-`, in priveekaai mei `-----BEGIN`. Dy foarheaksels komme nergens oars foar, dus se hawwe gjin fierder bewiis nedich. De kontrôle lêst ek Azure-ferbiningsstrings en SAS-tokens, wachtwurdhashes (bcrypt, argon2, sha512-crypt, en NTLM yn 'e foarm dy't in dump produseart), en it TOTP-sied efter in twa-faktor QR-koade - dy lêste is wichtich, om't wa't it sied hat deselde koades genereart as jo.

Ien regel wurket oars. **Mooglik hat in kaai of wachtwurd** gjin foarheaksel om op te gean; it mjit willekeurichheid. Omdat willekeurichheid oeral yn in technyske presintaasje is, rapportearret it allinich as in wurd lykas "kaai", "token" of "wachtwurd" tichtby stiet, en it komt noait boppe in ynformative hint út. Commit-hashes, UUID's en kontrôlesums wurde folslein útsletten - se binne ek willekeurich, en it rapportearjen dêrfan soe jo leare om de hiele famylje te negearjen.

<a id="making-certain-findings-block-the-export"></a>

### It blokkearjen fan bepaalde befiningen fan 'e eksport

Standert is sels in *bepaalde* fynst - in BSN, in IBAN, in e-mailadres - in warskôging dy't jo lêze en oerslaan kinne. Under *Ynstellings → Feiligens* kinne jo Behannelje **bepaalde fynsten as flaters** ynskeakelje. Yn kombinaasje mei de ynstelling dy't eksport by flaters blokkearret, feroaret dat de privacykontrôle yn in echte poarte.

It is standert mei opsetsin útskeakele. As jo it ynskeakelje, feroaret dat wat in besteande ynstelling betsjut, en nimmen moat ûntdekke dat harren eksport ynienen stoppet om't se de app bywurke hawwe. Allinnich *bepaalde* befiningen feroarje; wierskynlike en mooglike bliuwe dêr't se binne, om't it blokkearjen by in falsk-positive jo in eksport kostet dy't jo net troch kinne twinge.

<a id="why-the-yardstick-is-the-gdpr-not-the-local-law"></a>

### Wêrom't de maatstêf de GDPR is, net de lokale wet

Foar lannen bûten Europa, OciDeck folget bewust net de lokale definysje fan persoanlike gegevens. Amerikaanske wetjouwing is bygelyks sektoraal - ferskillende regels foar sûnens, foar finânsjes, foar ûnderwiis - en wurket fanút in *opsomde* list. De AVG wurket fanút in iepen noarm: alle ynformaasje dy't relatearre is oan in identifisearbere natuerlike persoan.

Dat ferskil is net akademysk; it feroaret wat markearre wurdt:

- **Sûnensidentifikatoaren telle as gegevens fan in spesjale kategory.** In Medicare-nûmer of in fersoargernûmer is routinebehear yn 'e FS en Austraalje. Under de GDPR binne it gegevens oangeande sûnens, en OciDeck behannelet it sa.
- **In maskere nûmer is noch altyd in nûmer.** "De lêste 4 fan it BSN" wurdt yn 'e Amerikaanske praktyk as foldwaande maskere beskôge. Under in iepen noarm wize dy fjouwer sifers, neist in namme of in bertedatum, noch altyd nei ien persoan - sa `XXX-XX-1234` wurdt rapportearre.
- **In belestingnûmer kin mear sizze as allinnich belesting.** In Amerikaanske ITIN identifisearret ien dy't belesting betellet sûnder rjocht te hawwen op in sosjaal feiligensnûmer, wat ynfloed hat op ferbliuwsstatus.

It tsjinoerstelde jildt ek. In Yndiaaske PAN kodearret it *type* hâlder yn syn fjirde letter, en mar ien fan dy wearden betsjut in natuerlike persoan - dus de PAN fan in bedriuw wurdt hielendal net rapportearre. Gelijk hawwe oer wat persoanlike gegevens binne, snijt oan beide kanten.

<a id="beyond-identification-numbers"></a>

### Fierder as identifikaasjenûmers

De lânpakketten omfetsje nasjonale identifikaasjenûmers. Ferskate oare famyljes rinne nettsjinsteande hokker lannen jo ynskeakele hawwe, om't it ding dat se werkenne gjin nasjonaliteit hat.

**Betelkaarten.** In kaartnûmer wurdt tagelyk op trije testen fongen: it moat 13 oant 19 sifers lang wêze, it moat oerienkomme mei it útjouwersberik fan in echte regeling *op 'e krekte lingte fan dy regeling* (Visa, Mastercard, Amex, Discover, JCB, UnionPay, Maestro), en it moat de Luhn-kontrôle trochstean. Luhn allinich is folle te swak - sawat ien op de tsien willekeurige sifers komt der trochhinne - en in nûmer dat Luhn trochstean wylst it hielendal net ta in regeling heart, is gjin kaartnûmer mar in tafal. De offisjele testnûmers fan 'e regelingen wurde negearre, lykas elke oare bekende foarbyldwearde.

In feiligenskoade wurdt allinnich rapportearre as in jildich kaartnûmer yn itselde tekststik stiet. Trije sifers nei it wurd "cvv" betsjutte neat op harsels; trije sifers nei "cvv" *neist in kaartnûmer* binne in brûkbere betellingsynstruksje, en dat is wannear't jo deroer hearre.

**Reisdokuminten.** De masine-lêsbere sône ûnderoan in paspoart of ID-kaart wurdt erkend yn alle trije ICAO-layouts - twa rigels fan 44, twa fan 36, trije fan 30. Elk kontrôlesifer moat goed wêze, ynklusyf it gearstalde sifer dat oer de oaren rint, en der is gjin kontekstwurd nedich: fjouwer yninoar gripende kontrôlesifers litte gjin gewoane tekst troch. De oare kant is dat ien ferkeard sifer betsjut dat der hielendal gjin oerienkomst is. In mei de hân kopiearre of OCR-behannele sône mei in typfout giet ûnopmurken, wat de hannel is dy't mei opsetsin keazen is - better in miste scan as in scanner dy't "paspoart!" ropt by elke tabel mei haadletters.

**Digitale spoaren.** IP-adressen (v4 en v6), MAC-adressen, IMEI- en SIM-nûmers, reklame-identifikatoaren en sosjale profilen.

De beriken dy't krekt besteane sadat dokumintaasje se brûke kin, wurde oerslein - `192.0.2.x`, `2001:db8::`, loopback, broadcast, multicast, link-local. In scanner dy't markearret, `192.0.2.1` markearret de foarbylden yn syn eigen hantlieding. Ferzjenûmers wurde ek oerslein: `v1.2.3.4` en `versie 10.0.19041.1` sjogge der krekt sa út as adressen en komme folle faker foar yn in technyske presintaasje as echte.

In privee-adres ( `10.x`, `192.168.x`, en it berik fan 'e carrier-grade) wurdt rapportearre as in hint ynstee fan in warskôging. It is ynterne ynfrastruktuer, net in persoan - mar in yntern adresplan op in iepenbiere dia is noch altyd in lek, dus it wurdt ek net stilswijend weilitten.

Twa botsingen binne it wurdich om te witten, om't se skynbere gatten ferklearje. In IMEI is fyftjin sifers mei in jildige Luhn; dat jildt ek foar in American Express-kaartnûmer, en Amex is it ienige skema mei fyftjin sifers. Nûmers dy't begjinne mei `34` of `37` wurde dêrom oan 'e kaartregel oerlitten, wat betsjut dat in echte IMEI yn dat berik net as ien rapportearre wurdt. En in SIM-abonneenûmer hat hielendal gjin kontrôlesom, dus it hat in kontekstwurd ("imsi", "sim", "abonnee", "abonnee") yn 'e buert nedich foardat it telt.

In advertinsje-identifikator is in UUID, en in bleate UUID is likegoed wierskynlik in sesjekaai, in bestânsnamme of in databaserige. It wurdt allinich rapportearre as "idfa", "gaid", "advertising" of in apparaat-ID-label derneist stiet.

Foar sosjale profilen telle keppelings nei LinkedIn, X, Facebook, Instagram, Telegram en Mastodon, en in bleate `@handle`. **GitHub docht dat bewust net.** In `github.com/…` keppeling yn in technyske presintaasje is hast altyd in repository ynstee fan in persoan - it falsk-positive korpus bewiisde dit fuortendaliks troch de eigen dokumintaasje fan dit projekt te markearjen. Koade-annotaasjes lykas `@Override` en `@param` wurde om deselde reden útsletten. In profyl wurdt rapportearre as *wierskynlik* en net *wis*, om't it wis is dat in profyl bestiet, mar dat it ta in natuerlike persoan heart net - organisaasjes hawwe ek akkounts, en dat betsjut ek dat in profyl-URL op himsels gjin slide in artikel 9-gefal makket.

**Kentekens fan auto's.** Nederlânske kentekenplaten, yn 'e sydkoades mei in keppelteken, en allinnich mei in kontekstwurd derfoar: "kenteken", "nummerbord", "voertuig", "auto" - ek yn it Ingelsk, Dútsk, Frânsk, Spaansk en Italiaansk, om't in presintaasje yn elk fan dizze skreaun wurde kin. It kontekstwurd is ferplicht ynstee fan allinich nuttich, om't it `XX-99-99` likegoed in artikelkoade, in ferzjemarker of in keamernûmer is; it patroan op himsels slút hast neat út. Kombinaasjes dy't de RDW noait útjout (lettergroepen dy't as wurden lêze) binne weilitten. Twa fan 'e nijste sydkoades wurde noch net behannele.

**Koördinaten.** In desimaal pear telt as it teminsten fjouwer desimalen oan beide kanten hat. Dat is de hiele poarte, en it is genôch: fjouwer desimalen is sawat alve meter, en nimmen skriuwt op dy manier in ynkomstensifer of in mjitting. Minder desimalen wize op in doarp as op in foardoar, en dan binne it gjin persoanlike gegevens mear. `geo:` URI's, plus-koades en what3words-adressen (trije punten skieden wurden efter in trijefâldige slash) wurde ek erkend; in plus-koade bliuwt in hint, om't it alfabet mei in produktkoade kin botsje. Presies `0,0` wurdt negearre - dat is "gjin lokaasje bekend" yn hast elk systeem. Koördinaten yn kaartgegevens wurde net skend, om't kaartwearden yn har eigen fjild libje en net út proaza hoege te wurden riede.

**Bertedatums.** Dizze hawwe in kontekstwurd nedich binnen de wurden krekt derfoar - "geboortedatum", "born", "date of birth", "dob" en harren ekwivalinten yn 'e oare hantliedingstalen. In datum is de meast foarkommende getalfoarm yn in saaklike presintaasje: releases, deadlines, kwartalen, gearkomsten. In sjek dy't elke datum rapportearre soe meast de kalinder rapportearje. Sawol `31-12-1980` as `12 maart 1980` wurde begrepen; it jier moat fjouwer sifers hawwe en tusken 1900 en 2035 falle, wat histoaryske listen en typflaters bûten hâldt.

<a id="who-a-criminal-law-finding-is-about"></a>

### Oer wa giet in strafrjochtlike útspraak

As de kontrôle strafrjochtlike gegevens rapportearret, besiket it te sizzen *waans* rol it lêst: **fertochte**, **melder of slachtoffer**, of **tsjûge**. It neamen fan ien as fertochte en it neamen fan har as de persoan dy't it misdriuw rapportearre hat, produsearre eartiids in identike melding, wylst dat juridysk en minsklik twa folslein ferskillende dingen binne - en de twadde is de persoan dy't in lek it meast sear docht.

Trije dingen hâlde dit earlik. It jildt allinnich foar strafrjochtlike befiningen, om't allinnich dêr de fraach wat betsjut: in diagnoaze hat gjin fertochte. De rol wurdt lêzen út 'e útspraak wêryn't de wearde sit, ôfbrutsen by "mar", "lykwols", "hoewol" en harren ekwivalinten, dus *"de fertochte stelde dat de klager leaude"* smyt net ien rol oer de hiele sin. En as triggers foar mear as ien rol yn deselde útspraak ferskine, is it antwurd **hielendal gjin rol** - *"de fertochte en de klager kenden inoar"* neamt twa, dus it neamt gjin fan beiden.

Dy lêste kar is de wichtige. It ferliedlike ûntwerp is in twasidige splitsing, fertochte of net, en it is krekt ferkeard: as jo riede moatte, is de djoere flater net "Ik wit it net" mar "Ik haw in klager in fertochte neamd", en in twasidige splitsing twingt dy flater om't der gjin tredde fakje is om yn te lânjen. Mjittingen fan dit soarte roldeteksje sette it sawat de helte fan 'e krektens fan it werkennen fan' e gegevens sels, wat gjin basis is om wis te wêzen fan ien syn rol yn in strafsaak.

De rol feroaret de formulering fan 'e meidieling en neat oars - deselde earnst, deselde redaksje, deselde eksportpoarte.

<a id="a-special-category-datum-is-a-statement-not-a-word"></a>

### In spesjale kategory-gegevens binne in útspraak, gjin wurd

As sûnens-, kriminele, religieuze of fakbûnsgegevens werom te fieren binne nei in persoan op deselde slide, nimt redaksje de **hiele rigel** yn beslach, net allinich it kaaiwurd dat aktivearre is. As jo allinich it wurd leechmeitsje, krije jo

> Marieke de Vries meldde siik mei in ████████

— de namme stiet der noch, de siikbrief stiet der noch. Neat is fuorthelle; in wurd is bedekt. Sa giet de hiele útspraak.

Deselde regel jildt foar adressen, om deselde reden. In hûsadres wurdt yn ien kear fan 'e strjitte oant yn 'e stêd redigearre, nea yn stikken - sadat jo krije

> Hûsadres: ██████████

en nea in lege postkoade mei de strjitte en it plak noch lêsber oan beide kanten dêrfan. In postkoade op himsels is in oanwizing; in postkoade mei in hûsnûmer wiist nei ien foardoar. Dus as in postkoade nei in hûsnûmer folget, wurdt it hiele adres nommen - en it wurdt nommen oft de strjitnamme einiget op eat dat de app as in strjitte herkent of net. It label bliuwt mei opsetsin sichtber: jo binne bedoeld om te sjen *dat* in adres fuorthelle is.

(Jo sille nergens yn dizze hantlieding in folslein foarbyldadres fine. De testsuite scant dizze dokuminten mei de scanner sels, en in echt útsjend adres yn in hantlieding is net iets dat in scanner ûnderskiede kin fan in echt adres.)

<a id="a-redacted-photo-looks-redacted"></a>

### In redigearre foto sjocht der redigearre út

Ofbyldings, fideo en audio kinne net ynspektearre wurde - de ôfbyldingskontrôle fynt *gesichten*, en mist oantoanber guon. Dat in dia dy't ynsteld is om *wei te litten,* ferliest syn media folslein ynstee fan in fakje oer in diel derfan te tekenjen.

Wat jo yn plak dêrfan krije is in swart redaksjeblok mei de tekst **Redacted**, yn deselde fisuele taal as de `████` blokken yn 'e tekst. Net de ljochtgrize "Ofbylding"-pleatshâlder dy't jo sjogge op in dia wêr't jo gewoan noch gjin ôfbylding keazen hawwe - dat soe lêze as ferjitnis ynstee fan as in beslút, en de persoan dy't de presintaasje ûntfangt soe gjin manier hawwe om de twa útinoar te hâlden. Jo eigen bestân hâldt syn ôfbylding; dit hat allinich ynfloed op wat werjûn en eksportearre wurdt.

<a id="it-is-an-aid-not-a-guarantee"></a>

### It is in helpmiddel, gjin garânsje

**De kontrôle garandearret net dat alles fûn wurdt; it ferminderet de kâns dat persoanlike gegevens ûnbedoeld útlekt wurde.** Dy sin is de hiele belofte, en it is bewust de lytsere fan 'e twa dy't jo miskien ferwachte hiene.

De kontrôle lêst gjin tekst yn **ôfbyldings**, iepenet gjin **keppele bestannen** en kin gjin gefoelige ynformaasje sjen sûnder in werkenber patroan. In dia sûnder befiningen is in dia wêryn't *wy* neat fûn hawwe - gjin dia dy't skjin bewiisd is. It griene ' *Klear om te eksportearjen'* betsjut dat de kontrôles dy't wy útfiere neat fûn hawwe om te sizzen; it betsjut net dat de presintaasje feilich is om te ferstjoeren.

Dat de beslissing oer wat jo diele, en de ferantwurdlikens dêrfoar, bliuwt by jo. In ark dat jo dat oardiel útbesteegje lit soe gefaarliker wêze as hielendal gjin ark - jo soene ophâlde mei sykjen.

<a id="images-recognisable-faces"></a>

### Ofbyldings: werkenbere gesichten

De kontrôle sjocht ek nei de **ôfbyldings** op jo dia's. In ôfbylding wêryn immen werkenber is, is persoanlike gegevens, sels sûnder namme - en de tekstscanner kin dat noait fine, om't alles wat it sjocht is `mem:11162735-…`.

It rint op dit apparaat, en it detektearret **oanwêzigens, nea identiteit**: OciDeck hâldt allinnich it oantal gesichten by en smyt de rest fuort. Neat wurdt opslein en neat wurdt fergelike. Dat is wat dit bûten de biometrie fan Artikel 9 hâldt - sjoch PRIVACY.md.

Lês de tekst goed troch, want it is presys. It seit **gesicht**, net persoan. Iemand dy't fan efteren, yn profyl, of mei de holle bûten de krop fotografearre is, wurdt mist. Omdat it dêrom ûndertelt en nea oertelt, seit it berjocht "op syn minst N" ynstee fan in getal dat krekt klinkt.

En in ôfbylding yn in formaat dat de kontrôle net lêze kin - it **HEIC-ôfbyldingsbestânsformaat**, de standert iPhone - wurdt rapportearre as *net kontrolearre*, nea as *neat fûn*. In grien resultaat moat nea betize wurde mei "der is nimmen op dizze ôfbylding".

Dit is de swierste kontrôle OciDeck rint, dus it hat syn eigen skeakel ûnder *Ynstellings → Feiligens*, neist de haadskeakel. As jo it útskeakelje, bliuwt de tekstkontrôle rinnen.

**Yn in browser rint dizze kontrôle hielendal net.** It hat in native bibleteek nedich dy't it webplatfoarm net hat, dus de webferzje fan OciDeck kontrolearret allinich tekst. De skeakel is net de reden en it ynskeakeljen feroaret dêr neat. Ynstee fan stilswijend nul gesichten te melden, lit de app de ôfbyldingskontrôle bûten de list mei kontrôles dy't it útfierd hat - mar jo moatte nei dy list sjen om it te sjen. As jo wurkje mei foto's fan minsken, brûk dan in buroblêdferzje hjirfoar. Sjoch hjirûnder "Wat de browserferzje net kin".

Hawwe jo wat fûn dat jo fuort wolle? Set it tusken dûbele fjouwerkante heakjes - sjoch hjirûnder.

<a id="choose-the-dlp-export-behavior"></a>

### Kies it DLP-eksportgedrach

Kies ûnder **Ynstellings → Feiligens → Previnsje fan gegevensferlies (DLP)** **Warskôgje foar eksport** of **Eksport blokkearje**. Beide profilen skeakelje de lokale scan yn en bewarje jo lânpakketten, kar foar ôfbyldingskontrôle, útskeakele regels en útsûnderingen foar eigen identiteit. Blokkearjen bringt ek bepaalde befiningen ta flaters. De aktive gearfetting ferklearret it resultaat; net-oploste **bepaalde** befiningen moatte behannele wurde foardat in blokkearre eksport trochgean kin. Unwisse befiningen en gegevens sûnder in werkenber patroan binne gjin garânsje foar deteksje.

It útskeakeljen fan 'e haadkontrôle foar privacy skeakelje dit presintaasje-eksportbelied út; it útklapmenu wurdt net mear beskikber en de gearfetting seit dat beskerming út is. Dokuminteksport hat syn eigen ferplichte privacyscan; it útskeakeljen fan kontrôles by it bewurkjen skeakeljet dy dokuminteksportscan net út. In domeinútsûndering ferberget ek de gegevens fan kollega's op dat domein, dus foegje allinich bewuste útsûnderings ta.

*(Tafoege 2026-11-08: profilen meitsje dat de besteande scan-, earnst- en eksportynstellingen tegearre wurkje sûnder útsûnderingen stil werom te setten.)*

<a id="what-to-do-with-a-finding"></a>

## Wat te dwaan mei in fynst

In fynst is gjin útspraak. In plysjebriefing befettet per definysje persoanlike gegevens; in pentestrapport befettet per definysje fêstleine ynloggegevens. De ark moat jo dêr net oer bestride - mar it moat jo sizze litte wat jo besletten hawwe, en it moat de *ûntfanger* witte litte wat se by har hawwe.

Under **Dia-ynstellingen** (it tandwiel yn 'e bewurkerkoptekst) biedt elke dia:

| Ynstelling | Wat bart der |
| --- | --- |
| **Folgje de presintaasje** | De presintaasjebrede ynstelling erfje (de standert). |
| **Allinnich rapportearje** | Befiningen bliuwe yn it kwaliteitspaniel; neat wurdt werjûn op 'e dia. |
| **Oannimme** | De gegevens hearre hjir. De meidieling ferdwynt. Neat feroaret op 'e slide. |
| **Akseptearje + warskôgje** | De gegevens bliuwe, en de dia krijt in **PERSOANLIKE GEGEVENS-** badge - it PrivacyKat-skildmerk neist de TLP-markering, dat trochgiet nei de PDF, de PPTX en de HTML. Wa't de presintaasje ûntfangt, wit wat se hawwe. |
| **Bûten werjefte litte en eksportearje** | De fûne gegevens wurde redigearre yn 'e presintaasje, it publyksfinster, PDF, PPTX, HTML, de sprekkersnotysjes en de dokumintmetadata. Dyn Markdown hâldt de orizjinele tekst. De foarbyld fan 'e bewurker bliuwt *jo* tekst sjen litte, sadat jo it noch bewurkje kinne - sjoch hjirûnder foar de skeakel dy't de oare ferzje sjen lit. |

Deselde fjouwer wearden besteane presintaasjebreed ( `privacy:` yn it foarste diel). In dia **hat foarrang by** de presintaasje - oars as TLP, dêr't it strangere nivo wint. In presintaasje dy't ynsteld is om te *akseptearjen* (de hiele briefing is bekend) mei ien dia dy't ynsteld is om *wei te litten* (dit iene detail is foar nimmen) moat gewoan wurkje, en de auteur fan dy dia wit it it bêste.

<a id="showing-part-of-the-data-without-losing-any-of-it-view-limits"></a>

### In diel fan 'e gegevens werjaan sûnder der wat fan te ferliezen (werjeftelimiten)

In opsommingsteken, tabel of diagramdia boud út in grutte dataset - in ymport fan tûzenen rigen, in jier fan mjittingen - kin net alles lêsber sjen litte, en oant #672 wie de ienige manier nei in brûkbere dia it wiskjen fan gegevens. **Weergave beperken** yn 'e dia-ynstellingen is it net-destruktive antwurd: kies in maksimaal oantal sichtbere items, kies *hokker* items (earst of lêst yn boarnefolchoarder; heechst of leechst troch in keazen tabelkolom of diagramsearje), en beslút wat der mei de rest bart - ferburgen mar bewarre, of gearfette yn ien *Overig-* emmer wêr't dat earlik is (balke-/taartstyldiagrammen, numerike kolommen). In opsjonele "N fan totaal"-line fertelt it publyk dat de dia in seleksje is; deselde tekst fiedt it tagonklikheidslabel en elke eksport. Op in tabel sit it ûnder it raster as in ûnderskrift ynstee fan yn in eigen sel, sadat it net lêst as gegevens en de kolommen ek net út proporsje skoodt.

De limyt is in *projeksje*: foarbyld, presintator, PDF, PPTX en HTML litte allegear deselde seleksje sjen, wylst it bestân de folsleine gegevens bewarret - bewarje, opnij iepenje, en alles is der noch om te bewurkjen. De bewurker seit hoefolle der is en hoefolle werjûn wurdt, warskôget as in sortearkolom gjin sifers befettet, en in tiidsearjediagram dat ynsteld is op "heechste" wurdt stilwei as *lêste* rangearre, om't it sortearjen fan in tiidsline syn kronology ferneatigje soe. Gelike wearden behâlde har boarnefolchoarder, sadat in presintaasje deselde top-N sjen lit by elke opnij iepenje.

<a id="seeing-it-before-you-send-it"></a>

### It sjen foardat jo it ferstjoere

In dia dy't ynsteld is om *wei te litten* seit dat no boppe de foarbyld, en de meidieling stelt beide helten fan wat der barre sil: de fûne gegevens wurde swart makke, **en alle ôfbyldings, fideo en audio fan dy dia falle fuort** - de twadde is de djoerdere ferrassing, om't in dia dy't ynienen leech is yn 'e eksport derút sjocht as in flater ynstee fan in beslút. Dyn Markdown triem hâldt alles by.

Njonken de meidieling sit in skeakel foar **Wat se sjogge / Myn tekst**. It lit de dia dy't jo besjogge troch deselde projeksje rinne dy't de presintaasje en de eksport brûke, sadat jo it resultaat kinne kontrolearje foardat it bestân bestiet ynstee fan dêrnei. It is **standert útskeakele**, it ferskynt allinich op dia's wêr't wat te kontrolearjen is, en it is bedoeld as in kontrôle ynstee fan in wurkmodus: in auteur dy't syn eigen sin net sjen kin, kin it net korrigearje. De bewurkerfjilden neist de foarbyld litte altyd jo eigen tekst sjen.

Dit slút in gat dat maklik te missen wie. Oant no ta beloofde it label redaksje, it skerm feroare neat, en it earste earlike antwurd kaam út 'e PDF - op hokker punt it bestân al skreaun wie. *(Tafoege 2026-07-22.)*

<a id="before-you-export"></a>

### Foardat jo eksportearje

As de presintaasje noch befiningen befettet dêr't jo noch gjin beslút oer hawwe, OciDeck seit it foardat it bestân skreaun wurdt: hoefolle binne der net oplost, en - like wichtich - hoefolle *hawwe* jo wol behannele (akseptearre, warskôge, redigearre). Jo kinne der bewust oerhinne gean.

Under *Ynstellings → Feiligens* kinne jo dit ek ynstelle om **neat te dwaan**, of om **de eksport te blokkearjen** oant elke bepaalde fynst in kar hat. Blokkearjen wurdt hanthavene by it eksport-chokepoint sels, net allinich yn 'e dialooch: in poarte dy't allinich yn in dialooch libbet is gjin poarte.

De **statusbalke** hat dizze poarte ek, neist de klassifikaasje- en kwaliteitspoarten: it telt de befiningen dy't noch gjin kar hawwe, en wurdt read as de poarte ynsteld is op blokkearjen. Earder koe dy hoeke in griene " *Klear om te eksportearjen"* lêze, wylst in blokkearjende privacypoarte ien klik fuort wachte - de statusbalke beloofde it tsjinoerstelde fan wat de eksport dwaan soe. Dat kin net mear.

It punt fan 'e poarte is smel, en it is it neamen wurdich: **it bestraft gjin persoanlike gegevens, it bestraft *ûnopmurken* persoanlike gegevens.** In plysjebriefing dêr't alles bewust akseptearre wurdt, giet sûnder in piep troch - oars soene jo krekt ien ding leare, nammentlik dat dizze dialooch fuortklikt wurde kin. Ynformative hints hâlde in eksport ek noait tsjin: wy hawwe sels sein dat wy dêr net wis fan binne.

<a id="switching-off-a-single-rule"></a>

### It útskeakeljen fan in inkele regel

As ien regel hieltyd mislearret op jo ynhâld - in bestelnûmerformaat dat bygelyks de BSN-kontrôle aktivearret - klik dan op **Dizze regel nea wer melde** op 'e fynst sels. De regel wurdt útskeakele en bliuwt út, en jo kinne it wer ynskeakelje ûnder *Ynstellings → Feiligens*, wêr't de útskeakele regels as chips ferskine.

Dit ûntsnappingsluik is wichtiger as it liket. Sûnder it is de ienige manier om út in lawaaierige regel te kommen it útskeakeljen fan 'e hiele kontrôle - en yn 'e praktyk is dat in ienrjochtingsdoar: as it ienris út is, draait nimmen him wer oan. In sjirurgyske skeakel hâldt alles oars wurkjend.

**In útskeakele regel wurdt ek net redigearre.** Dat is mei opsetsin, en it is it tsjinoerstelde fan 'e masterskeakel hjirûnder. De masterskeakel seit " *leau my net"*, wat gjin oardiel is oer jo ynhâld, dus in presintaasje dy't ynsteld is om *út te litten* bliuwt redigearje. It útskeakeljen fan in regel seit dat *dizze regel ferkeard is oer myn ynhâld* - en dat te respektearjen betsjut dat wy it ek net útslute meie. Ien dy't de BSN-kontrôle útskeakelt om't har bestelnûmers útskeakelje, wol net dat dy bestelnûmers útsluten wurde yn 'e eksport.

<a id="rules-that-start-out-off"></a>

### Regels dy't begjinne

Trije fan 'e swierste artikel-9 kategoryen - politike miening, etnyske komôf en seksuele oriïntaasje - binne **standert útskeakele**. Net om't se minder wichtich binne; om't har kaaiwurden folle te faak ferskine yn gewoane saaklike taal. In dia oer ferskaatbelied giet *oer* etnisiteit sûnder etnyske gegevens te befetsjen.

Se binne dêr, en ien tik ûnder *Ynstellings → Feiligens* skeakelt se yn. Dy kar is oan jo, net oan ús.

<a id="turning-the-warnings-off-does-not-turn-redaction-off"></a>

### It útskeakeljen fan warskôgings skeakelje redaksje net út

De privacykontrôle kin útskeakele wurde ûnder *Ynstellings → Feiligens*. Dat skeakelje **warskôgings** út - it skeakelje redaksje net út. In presintaasje dy't seit dat jo gegevens *moatte litte*, bliuwt gegevens litte, sels foar ien dy't noait in berjocht sjen wol. Oars kinne jo de berjochten stil meitsje en jo briefing lekke sûnder it te merken.

**En mei it útskeakele kontrôle hâldt it eksportoardiel op mei grien te wêzen.** De statusbalke-chip seit *Klear - privacy net kontrolearre*, yn griis, en de banner fan it eksportdialoochfinster seit itselde yn wurden: der is nei neat sjoen foar persoanlike gegevens, gegevens fan spesjale kategoryen of geheimen, en de skeakel is ûnder *Ynstellings → Feiligens*. Neat is blokkearre - jo hawwe de kontrôle sels útskeakele, dus dit is gjin alarm - mar de gerêststelling wurdt ynlutsen. Mei it útskeakele kontrôle jout de scanner in leech resultaat werom, en fan bûten binne "wy fûnen neat" en "wy hawwe net socht" itselde lege resultaat; in griene Klear om te *eksportearjen* boppe-op dat is in belofte dy't nimmen dien hat. Griis ynstee fan oranje om deselde reden dat it paniel al seit hokker kontrôles útfierd binne as de balke grien is.

<a id="accepting-is-not-consent-for-an-ai-backend"></a>

### Akseptearjen is gjin tastimming foar in AI-backend

As jo de opsjonele AI-assistinsje brûke, wurdt alles wat de scanner fynt fuortsmiten foardat de tekst jo apparaat ferlit - **sels op in dia dy't jo as akseptearre markearre hawwe**. Beslute dat in keamer in namme sjen mei, is net beslute dat in taalmodel dat mei.

<a id="depth-a-management-version-and-a-technical-one"></a>

## Djipte - in behearferzje en in technyske

Markearje in dia as **Djipte** yn *'e opsjes Per dia* en it giet mei de folsleine eksport, mar falt út 'e kondinsearre. It eksportdialoochfinster biedt dan **Mei djipte** / **Kondinsearre**, en de kar komt telâne yn 'e bestânsnamme ( `…-beknopt.pdf`) om deselde reden as it redaksjeprofyl: it ferstjoeren fan 'e ferkearde ferzje is in flater dy't jo moatte kinne *sjen*, net hoege te ûnthâlden.

Dit is in **tredde, ûnôfhinklike as**, en dat is it punt:

| As | De fraach dy't it beantwurdet |
| --- | --- |
| TLP | *Wa* mei dizze slide sjen? |
| Redaksje | *Hokker gegevens* meie it gebou ferlitte? |
| Djipte | *Foar hoefolle detail* kaam dizze lêzer? |

In dia kin perfekt iepenbier wêze en dochs mear wêze as in managementpublyk wol. Djipgong yn TLP ynfoegje soe dy dia ûnmooglik meitsje om út te drukken - jo soene jo taheaksel as fertroulik moatte klassifisearje om it bûten de koarte ferzje te hâlden, wat in leagen is dy't letter byt wa't op 'e klassifikaasje fertrout.

De kar ferskynt allinich as de presintaasje eins beide soarten dia's hat; oars soe "kondinsearre" itselde bestân produsearje, of in leech bestân.

**Presintearjen wurdt net beynfloede** - it lit altyd alles sjen. De koarte ferzje is in eigenskip fan wat jo oerleverje, en it is gjin ferbettering om healwei in presintaasje te ûntdekken dat jo presintaasje dia's mist. As jo de koarte ferzje presintearje wolle, eksportearje it dan en presintearje dat.

<a id="quiz-questions-apart-from-the-presentation"></a>

## Kwisfragen neist de presintaasje

In **fraachdia** is in kwis. Yn it eksportdialoochfinster kinne jo dy dia's opnimme, weilitte of as in eigen bestân eksportearje. De kar ferskynt allinich as de presintaasje sawol in fraachdia as in oare dia hat dy't it publyk berikt; oars soe ien opsje itselde bestân produsearje, of in leech bestân.

| Kar | Wat derút komt | Bestânsnamme |
| --- | --- | --- |
| **Mei fragen** | De presintaasje sa't er is. Dit is de standertynstelling. | net feroare |
| **Sûnder fragen** | Deselde eksport, sûnder de kwisdia's. | einiget yn `-zonder-vragen` |
| **Allinnich fragen** | Allinnich de kwisdia's. | einiget yn `-vragen` |

It presintaasjebestân sels feroaret net. Presintearjen lit de fragen noch sjen, en in pakket befettet se ek: dat is de boarne dy't immen opnij iepenet. As jo beide bestannen wolle, eksportearje se dan twa kear. De efterheaksels meitsje in betizing sichtber.

In fraachslide markearre as djipte falt út 'e kondinsearre eksport, ynklusyf as jo **allinich om fragen** freegje. Djipte- en kwisfragen binne twa aparte karren.

<a id="two-versions-from-one-source"></a>

## Twa ferzjes fan ien boarne

As in presintaasje befiningen befettet, freget it eksportdialoochfinster foar **wa't dizze eksport is**:

| Profyl | Wat derút komt |
| --- | --- |
| **Fol** | Allinnich wat jo ynstelle om *wei te litten* wurdt fuorthelle. Alles oars bliuwt lêsber - sadat de kliïnt of auditor de befiningen eins ferifiearje kin. |
| **Redigearre** | Alles wat de kontrôle fynt wurdt fuorthelle, ynklusyf dia's dy't jo akseptearre hawwe. "Dizze keamer kin it sjen" is net itselde as "elkenien kin it sjen". |

Dit is de kearn fan 'e pentest-rapportsaak, en sûnder dat soene jo moatte kieze *tusken* dy twa - op hokker punt de folsleine ferzje altyd wint, om't dat dejinge is dy't de doar út moat.

It profyl komt telâne yn 'e **bestânsnamme** ( `report-geredigeerd.pdf`). Dat is net kosmetysk: de djoerste flater dy't jo mei dizze funksje meitsje kinne is it ferstjoeren fan 'e folsleine kopy nei de bredere sirkel. In betizing moat wat wêze dat jo kinne *sjen*, net wat jo ûnthâlde moatte.

It redaksjemanifest folget ek it profyl, sadat in redigearre rapport ferifiearber bliuwt tsjin de boarne. Dat manifest bestiet út twa bestannen, en ien dêrfan mei net reizgje - sjoch *De twa manifestbestannen* hjirûnder.

<a id="the-two-manifest-files"></a>

### De twa manifestbestannen

As in eksport eins wat fuorthellet, skriuwt de buroblêd-app twa ekstra bestannen neist de eksport. Yn 'e browser befettet it **dielbere ZIP-bestân** `-redactions.json` allinich it rapport en, dat gjin salts hat. Nei't dy download oanbean wurdt, klikje jo op **Ferifikaasjekaaien downloade** yn it eksportdialoochfinster om it `-redaction-keys.json` apart te krijen. Bewarje it kaaibestân mei de boarne foardat jo it dialoochfinster slute: in lettere eksport makket ferskillende salts en kin de kaaien foar dit rapport net weromhelje. Kontrolearje dat beide downloads oankaam binne. De browser kin net befestigje oft in download jo apparaat berikt hat. Stjoer it kaaibestân noait en foegje it noait ta oan it dielbere ZIP-bestân.

| File | Wat sit deryn | Past dat by it rapport? |
| --- | --- | --- |
| `<name>-redactions.json` | Ien yngong per redaksje: in koarte id ( `a3f1e2b7`), de regel dy't it fûn hat, de dia en it fjild, en in kryptografyske tasizzing. **Gjin wearden, gjin kaaien.** | **Ja.** It is wat in ûntfanger lit sizze "Ik bestrid redaksje a3f1e2b7" en jo lit bewize wat it ferburgen hat - sûnder ien fan 'e oaren te iepenjen. |
| `<name>-redaction-keys.json` | Deselde yngongen **plus de sâlt**. | **Nee. Nea.** |

De sâlten binne de hiele feiligens fan dizze regeling. In tasizzing is in SHA-256 oer `salt ‖ value`; sûnder de sâlt hat in boargerservicenûmer mar in miljard kandidaten en falt binnen sekonden. Jou immen it kaaibestân neist it redigearre rapport en jo hawwe har de redigearre wearden jûn - jo hawwe jo eigen redigearring ûngedien makke, en it dokumint *sjocht der* noch altyd redigearre út.

Dus: hâld it `-redaction-keys.json` by de boarne, op itselde plak dêr't jo de net-redigearre presintaasje bewarje. Stjoer it standert nei nimmen. As in spesifike redaksje yn diskusje is, iepenje **dy dan** - lit de sâlt en wearde sjen, en de ûntfanger kin de tasizzing sels opnij berekkenje. Elke oare redaksje bliuwt ticht.

It eksportdialoochfinster neamt beide bestannen foardat jo eksportearje. Elk bestân seit ek wat it is yn syn eigen `notice` fjild, om't in bestânsnamme net oerlibet as it omneamd of zipped wurdt.

De nammen binne bewust yn it Ingelsk, oars as it `-geredigeerd` efterheaksel op 'e eksport sels: dizze bestannen reizgje nei ûntfangers yn elke taal, en it is it punt om de twa útinoar te ûnderskieden.

<a id="redaction-leaving-data-out"></a>

## Fertroulike gegevens weilitte

Guon presintaasjes befetsje dingen dy't de keamer net sjen moat: in boargerservicenûmer yn in plysjebriefing, in fêstleine referinsje yn in penetraasjetestrapport, it adres fan in klant yn in trainingspresintaasje. Set dy tekst tusken **dûbele fjouwerkante heakjes** en... OciDeck lit it bûten alles wat it sjen lit en eksportearret.

```markdown
The suspect, [[Jan de Vries]], was arrested at [[Kalverstraat 12]].
```

Yn 'e presintaasje, yn it publykfinster, yn 'e PDF, de PPTX en de HTML krije jo `████████`. Oeral dêr't in oare lêzer as josels telâne komme kin.

**Dyn eigen foarbyld fan 'e bewurker is de útsûndering, en mei opsetsin.** It toant de tekst sa't jo it typt hawwe, mei heakjes en al, om't in foarbyld dat jo eigen sin swart makket, jo neat oerlit om te bewurkjen. Op in dia dy't ynsteld is om *út te litten,* kinne jo de foarbyld wikselje nei de ferzje fan 'e ûntfanger - sjoch *It sjen foardat jo it ferstjoere* hjirboppe. *Korrizjearre 2026-07-22: dizze alinea iepene mei "Op 'e dia", wat lies as hie de bewurker dingen ek swart makke; de miniatueren en de dialist litte ek jo eigen tekst sjen.*

<a id="it-is-left-out-not-covered-up"></a>

### It wurdt bûten litten, net bedekt

Dit is it diel dat wichtich is, en it is wêr't de measte redaksje mis giet. In swarte rjochthoek dy't oer tekst tekene is, is gjin redaksje - de tekst sit noch yn it bestân, ien kopiear-plak-stapke fuort. OciDeck ferwideret de karakters *foardat* der wat werjûn of skreaun wurdt, dus:

- de PDF hat **gjin tekstlaach** ûnder de blokken - it binne piksels;
- de PPTX **-sprekkersnotysjes** ( `ppt/notesSlides/…`) befetsje de wearde net, ek al binne se gewoane tekst yn it bestân en ûnsichtber op 'e dia;
- de HTML- **boarne** befettet it net - net yn 'e ynbêde Markdown, net yn in `<meta>` tag, net efter in CSS-regel;
- de **dokumintmetadata** (titel, auteur, kaaiwurden yn 'e PDF/PPTX-eigenskippen) befetsje it ek net;
- in **skermlêzer** kin it net lêze, om't it noait de widgetbeam berikt.

In test yn 'e suite eksportearret in presintaasje mei in bekende wearde en siket dernei op al dy plakken. As it ea ferskynt, mislearret de build.

<a id="a-marked-value-stops-being-reported"></a>

### In markearre wearde wurdt net mear rapportearre

Markearjen is de sterkste beslissing dy't de funksje hat: it lit de wearde ûnfoarwaardelik weilitten, hokker regel ek aktivearre is en hokker steat de dia ek is. Dat de kontrôle hâldt op mei warskôgjen oer wat jo markearre hawwe. Set in adres, in boargerservicenûmer, in IBAN, in koördinaatpear of in IP-adres tusken heakjes en de fynst foar dy wearde ferdwynt út it kwaliteitspaniel - jo freegje om te hanneljen op wat jo krekt dien hawwe is krekt it soarte melding dat minsken de hiele kontrôle útskeakelje lit.

It wurdt stil **per plak, net per wearde**. As itselde e-mailadres twa kear op in dia ferskynt en jo allinich de earste tusken heakjes sette, wurdt de twadde noch altyd rapportearre - en dat is it punt. Oerienkomst op tekst ynstee soe ien pear heakjes elke foarkomst stil meitsje litte, en in wearde dy't jo fergetten binne te markearjen soe út it paniel ferdwine sûnder dat immen it merkt - it soarte misser dat neat efterlit om te sjen.

In heale marker is gjin marker: `[[value` of `value]]` wurdt skend as gewoane tekst, sadat in typfout yn 'e opmaak net stil wat ferbergje kin. In gewoane Markdown de keppeling `[text](url)` hat inkele heakjes en wurdt net beynfloede.

<a id="what-stays-reported-what-the-slide-is-about"></a>

### Wat bliuwt rapportearre: wêr't de slide *oer giet*

Markearjen ferberget in wearde. It feroaret net wêr't de slide oer giet, en de warskôgings fan artikel 9 en 10 geane krekt dêroer. Nim it foarbyld hjirboppe:

```markdown
The suspect, [[Jan de Vries]], was arrested at [[Kalverstraat 12]].
```

De namme en it adres binne út it paniel ferdwûn. De dia wurdt noch altyd rapportearre as in dia mei strafrjochtlike kontekst - om't `suspect` en `arrested` dy warskôging triggerje, en se binne der noch altyd yn it sicht. Dat is de juste útkomst: de sin bliuwt in sin oer in strafsaak, en it tusken heakjes setten fan 'e wurden dy't dat sizze soe it ûnderwerp allinich foar jo ferbergje, net foar de lêzer.

Dus in dia dy't folslein markearre is, kin noch altyd in berjocht fan artikel 9 of 10 drage. Lês it as "dizze dia giet oer in gefoelich ûnderwerp", net as "jo hawwe wat mist".

<a id="your-file-keeps-the-original"></a>

### Dyn bestân hâldt it orizjineel

Redaksje jildt foar wat jo *diele*, nea foar wat jo *opslaan*. De Markdown op skiif bliuwt `[[Jan de Vries]]` krekt sa't jo it typt hawwe, sadat jo de heakjes letter opheffe kinne, of in folsleine ferzje foar de kliïnt produsearje kinne en in redigearre ferzje foar bredere fersprieding fan deselde boarne. It bewarjen fan in presintaasje nei it redigearjen feroaret neat oan de ynhâld.

<a id="live-table-editing-is-off-on-a-redacted-slide"></a>

### Live tabelbewurking is útskeakele op in redigearre dia

In dia mei in redaksje kin net yn in tabel bewurke wurde tidens in presintaasje. De presintator skriuwt in live bewurking werom nei de presintaasje as in hiele dia, en it seach allinnich de blokken - it weromskriuwen dêrfan soe jo eigen gegevens oerskriuwe. In oerflak dat de gegevens net sjen kin, skriuwt se miskien ek net werom.

<a id="what-it-does-not-do"></a>

### Wat it net docht

Redaksje ferwideret allinnich wat jo markearje. It lêst jo ôfbyldings net: in skermôfbylding mei in namme deryn bliuwt in skermôfbylding mei in namme deryn. En in `~~strikethrough~~` is gjin redaksje - it is styling, en de tekst giet mei it bestân mei.

Markearjen makket in dia ek net "skjin". It stilet de fynst foar de wearde dy't jo markearre hawwe, en neat mear: de warskôgings oer it ûnderwerp bliuwe, en in wearde dy't jo net markearre hawwe, wurdt noch altyd fûn en rapportearre.

<a id="presenting"></a>

## Presintearje

Start de presintator op folslein skerm fanút de arkbalke. **It begjint by de dia dêr't jo op wiene** - druk op ôfspylje wylst jo oan dia 12 wurkje en jo presintearje fan dia 12 ôf, net fan it begjin ôf. As dy dia oerslein of achterholden wurdt, giet er troch nei de folgjende sichtbere. Om fan in oare dia te presintearjen sûnder earst nei dy te navigearjen, klikje jo mei de rjochtermûsknop op in dia yn 'e strip en kies **"Presintearje fan hjir"**. It **allinich-** ôfspyljeskerm begjint altyd by de earste dia, om't dêr gjin bewurkingskontekst is. *(Wizige 2026-07-25, #846: de ôfspyljeknop fan 'e arkbalke begon altyd by dia 1 (#607); begjinnend wêr't jo hinne stjoerd waarden om better te foldwaan oan ferwachtingen.)* Sjoch [`SHORTCUTS.md`](SHORTCUTS.md) foar de folsleine kaailist; markearrings: pylken om te bewegen, `G` foar it rasteroersjoch, `B`/ `W` om leech te meitsjen, `P` foar presintatorwerjefte, `K` foar de ôftelling, `R` om de timing werom te setten, `H` foar it cheatblêd yn 'e app.

**Ferpleats de mûs en in lytse balke ferskynt trije sekonden lang**, ûnderoan it skerm: in pylk yn elke rjochting en in slútknop. It ferdwynt wer fan himsels. Dat is bewust - in projeksjearre ôfbylding moat gjin permaninte knoppen hawwe, om't dy yn elke foto fan 'e keamer telâne komme - mar it betsjut dat jo noait in kaai hoege te ûnthâlden om derút te kommen. `Esc` docht itselde, en de slútknop seit dat.

De balke lit bewust **gjin dianûmer** sjen (#864): de telling is in ôflieding op it projeksjearre byld en soe yn elke foto fan 'e keamer telâne komme. Jo hâlde it - it publyk net. Skeakelje nei de presintatorwerjefte ( `P`) en de diaposysje is dêr, op jo eigen skerm.

*Tafoege 2026-07-22 (#607): der wie gjin balke. Folslein skerm, gjin pylken, gjin útwei dy't it skerm neamde. Iemand dy't foar it earst presintearre moast riede, foar in publyk, wat it minste mooglike momint is om te rieden. (De balke liet oarspronklik ek it dianûmer sjen; dat is fuorthelle yn #864.)*

<a id="finding-a-passage-while-presenting"></a>

### In passaazje fine by it presintearjen

Mei in apart publykfinster, brûk **Sykje** of `Ctrl/Cmd + F` yn it presintatorfinster. Typ in sin, lês de resultaatkontekst en selektearje it resultaat dat jo nedich binne. It blêdzjen troch resultaten is privee: it publyk bliuwt op 'e hjoeddeiske dia. Allinnich **Dia sjen litte** feroaret de publyksdia. In resultaat op in lettere pagina fan in lange dia iepenet dy pagina. Sprekkersnotysjes binne in eksplisite opt-in.

It iepenjen fan it sykjen pauzearret automatyske foarútgong. It sluten mei **Esc** slút allinich it sykjen en lit automatyske foarútgong pauzearre; werhelje it bewust as it klear is. Sykje is net beskikber op in allinich-publyk-oerflak. Diel it publykfinster, net it hiele buroblêd: OciDeck kin gjin privee finster ferbergje foar in skermdieling dy't dat finster omfettet. De besteande regels foar klassifikaasje, redaksje en navigaasje mei tiidpresintaasje binne noch altyd fan tapassing.

<a id="pechakucha-and-ignite-twenty-fixed-slides"></a>

### PechaKucha en Ignite: tweintich fêste dia's

Meitsje in presintaasje in PechaKucha of Ignite in **Markdown modus** troch syn formaattoken ta te foegjen oan 'e foarste saak:

```yaml
---
title: Five ways to fail with AI
format: pechakucha
---
```

Brûk `format: ignite` ynstee foar Ignite. Beide binne strikte formaten fan tweintich dia's mei automatyske foarútgong: PechaKucha is **20 × 20** foar **6:40**; Ignite is **20 × 15** foar **5:00**. Jo hoege gjin aparte timer yn te stellen. As der `timing:` ek in blok oanwêzich is, wint de neamde preset en OciDeck bewarret syn kompakte `format:` token.

De diastrip lit fuortendaliks sjen hoe fier de presintaasje fan tweintich dia's ôf is en de hjoeddeiske doer yn ferliking mei it totaal fan dat formaat. It wurdt grien by presys tweintich, oranje as der noch dia's ûntbrekke, en read as der tefolle binne. Dit is in begelieding, gjin bewurkingsslot: in net-foltôge presintaasje bliuwt bewurkber. Markdown kontrolearje rapporten itselde tekoart of oerskot as in warskôging.

Iepenje **it dia-oersjoch** mei de rasterknop neist *SLIDES* om it storyboard fan it formaat te sjen. It reservearret tweintich nûmere plakken yn in kompakt raster: ûntbrekkende dia's bliuwe sichtber as lege plakken, en dia's boppe nûmer tweintich wurde markearre *as Bûten it formaat*. Jo kinne dêr echte dia's selektearje, opnij oarderje en iepenje, krekt as yn it gewoane oersjoch.

It presintearjen fan beide formaten taret altyd dia 1 ta, nettsjinsteande hokker dia selektearre is yn 'e bewurker. In rêstich startskerm jout earst it formaat, it oantal dia's, sekonden per dia en de totale tiid oan. Kies **Start ôftelling** (of druk op `Enter` of `Space`) foar in aparte `3 · 2 · 1`; neat fan dy ôftelling wurdt ôfnommen fan dia 1. De run liedt dan de hjoeddeiske dia ôf fan ien ferrûne klok, sadat in lette skermferfarsking net elke lettere dia fierder efterút skowt. Nei dia 20 toant it in foltôge skerm en wurdt it net werhelle yn in lus.

Tidens de tiidrûne kinne klikken, klikknoppen, pylken, Page Up/Down, Home/End, typte dianûmers en it diaraster de presintaasje net earder ferpleatse. `Space` pauzearret en hervat sûnder de oerbleaune tiid op 'e hjoeddeiske dia te ferliezen. `Esc` slút ôf as der gjin oare presintatorlaach iepen is; `Ctrl/Cmd + W` slút direkt. De timing bliuwt yn 'e presintatorwerjefte: it toant de hjoeddeiske dia, de folgjende miniatuer, sprekkersnotysjes, sekonden dy't oer binne op dizze dia, totale ferrûne tiid en it totale formaat, mei in lytse foarútgongsline dy't de lêste fiif sekonden amber wurdt. It publyksskerm toant de dia, net de timingkontrôles.

Foar in oefenrun, iepenje it `⋮` menu en kies de oefenaksje foar it aktive formaat. It brûkt deselde ôftelling, automatyske timing en pauzegedrach, mar iepenet de presintatorwerjefte foar de auteur sûnder in apart publykfinster te starten. It is allinich beskikber op in presintaasje mei in fêste foarôf ynstelde opmaak.

Foar auteurs dy't in oar tiidformaat bouwe, OciDeck lêst ek in generyk nestele `timing:` blok. De fjilden en akseptearre doer-ienheden binne oantsjutte yn [`FILE_FORMAT.md`](FILE_FORMAT.md#3-front-matter). PechaKucha en Ignite binne de stipe neamde foarynstellingen boppe op dat generike timingmodel; it feroarjen fan dy generike fjilden feroaret har strange regels net.

<a id="non-linear-order-jump-to-another-slide-1162"></a>

### Net-lineêre folchoarder: gean nei in oare dia (#1162)

In presintaasje hoecht net rjochttroch te rinnen. Elke dia kin sizze **"gean hjir folgjende"** - dêrnei springt de presintaasje nei in dia dy't jo kieze ynstee fan de folgjende yn 'e list. Iepenje de **ynstellings per dia fan '** e dia, en ûnder *Tidens presintearjen* set **Hierna** ("Hjirnei") op 'e doeldia. De list toant de dia's mei har koptekst; lit it op **Folgjende dia** stean foar de gewoane lineêre folchoarder.

Dit is wat in sydspoar werom lit nei wêr't it weifertakket: set in menu-eftige dia betiid, lit in dia der tichtby nei foaren springe, en lit it ein fan it sydspoar werom springe. Yn 'e presintator **giet werom mei "werom" de rûte dy't jo eins nommen hawwe** - nei in sprong bringt ← (of Backspace) jo werom nei de dia wêr't jo *fan* sprongen binne, net nei de foarige dia yn it bestân. In lineêre presintaasje wurdt net beynfloede: werom is noch altyd allinich de foarige dia.

In dia mei in sprong lit in lyts **Sprong** ("Spring") badge sjen op syn ynklapte ynstellings. As de doeldia letter wiske wurdt, is de sprong gjin flater - de bewurker warskôget dat it doel fuort is en de presintaasje giet gewoan troch yn normale folchoarder. Under de motorkap hat it doel in stabyl, ferburgen anker, sadat de keppeling it omneamen fan syn koptekst of it opnij ordenjen fan 'e presintaasje oerlibet; jo typen of sjogge dat anker noait - jo kieze in dia.

<a id="play-only-decks"></a>

### Presintaasjes allinnich foar spieljen

Jo kinne in presintaasje útdiele **dy't allinich foar presintaasje beskoattele is**. Skeakelje **Allinnich spielje (beskoattele)** yn ûnder *Presintaasje-eigenskippen* (of foegje `ocideck_play_only: true` mei de hân ta oan it foarste diel fan it bestân). As sa'n presintaasje iepene wurdt, OciDeck lit in fermindere skerm sjen: **allinich de earste dia en in Ofspielknop** - gjin bewurker, gjin arkbalke, gjin menu's, gjin eksport, en de bewurkingsfluchtoetsen binne fuort. As jo op Ofspielje drukke, **wikselt** de app nei folslein skerm en rint de presintaasje krekt lykas gewoanlik.

It slot is ûnderdiel fan it bestân, dus it bliuwt by de presintaasje as jo it diele. **It sluten fan 'e presintaasje bringt altyd de normale wurking fan 'e app werom** - jo kinne oare presintaasjes lykas gewoanlik iepenje en bewurkje. Om in allinich-ôfspielpresintaasje *te ûntsluten* `ocideck_play_only` foar bewurkjen, ferwiderje de kaai út syn markdown.

In presintaasje dy't allinnich ôfspile wurdt, lit ek **nea de gearfetting fan 'e repetysje sjen litte** nei ôfrin, sels net as de presintaasje de skeakel *"gearfetting fan timing* sjen litte" oan hat. De tiid wurdt noch altyd metten by it presintearjen, mar it timingskerm heart ta de persoan dy't de presintaasje taret, net ta de persoan oan wa't de presintaasje oerlevere is. It ynskeakeljen fan " *Allinnich ôfspile"* yn ' *e eigenskippen fan presintaasje makket de skeakel* *"gearfetting fan timing* sjen litte" dêrom griis , mei de reden derûnder - in skeakel dy't oan liket wylst jo neat dogge is slimmer as gjin skeakel. Jo opsleine kar wurdt mei rêst litten, dus it ûntsluten fan 'e presintaasje jout it werom.

<a id="rehearsing-and-timing"></a>

### Oefenjen en timing

De presintatorwerjefte ( `P`) is ek in repetiteklok - it mjit, it seurt net. De klokbalke lit fjouwer dingen sjen:

- **Ferrûn** - tiid sûnt de run begon (of sûnt de lêste `R`).
- **Oerbleaun** - in ôftelling tsjin in **doeltiid**. It wurdt read en toant in minteken as jo der oerhinne geane; d'r is gjin "fersnelle" coaching, allinich it getal.
- **Dizze slide** - hoe lang jo oan 'e hjoeddeiske slide bestege hawwe. Tiid sammelet him per slide oer de hiele run, sels as jo hinne en wer springe.
- **Klok** - de tiid op 'e muorreklok.

Stel de doeltiid foarôf yn ûnder *Presintaasje-eigenskippen → Doeltiid*, of feroarje it live by it presintearjen mei **`K`** (typ de minuten en sekonden as `MMSS`, `Enter` om te befêstigjen, `0` om de ôftelling út te skeakeljen). **`R`** set de rin werom - ferrûne tiid en tiden per dia - wylst it doel bewarre bliuwt.

As jo de presintator ferlitte, kin in **gearfetting** de totale tiid tsjin it doel en de tiid per dia sjen litte, mei in knop om de tiden nei it klamboerd te kopiearjen. It is **standert útskeakele** en ynskeakele per presintaasje ûnder *Presintaasje-eigenskippen → Tiidsgearfetting sjen litte* - de gearfetting is in repetysjehulpmiddel, en in timingrapport krije op it momint dat jo foar in keamer klear binne is it tsjinoerstelde fan ien. As it oan is, is it noch altyd **allinich sesje**: neat wurdt nei skiif of yn it `.md` bestân skreaun. *(Standert útskeakele 2026-07-23, #607: it ferskynde eartiids automatysk, wat lies as de app dy't jo prestaasje beoardiele op it punt fan 'e measte stress.)*

Under de list per slide stiet yn 'e gearfetting ek de **fragen** dy't jo beantwurde hawwe: ien rigel per beantwurde poging, mei de tiid dy't dy poging duorre en oft it goed wie. Pogingen wurde apart neamd ynstee fan byinoar opteld - in fraach dy't ynsteld is om *opnij te besykjen* kin sa faak as nedich beantwurde wurde, en trije pogingen yn fiif sekonden sizze wat oars as ien poging fan twa minuten. In werhelle poging op deselde fraach hat it nûmer tusken heakjes. In fraach dy't jo foarbyblêde hawwe sûnder te beantwurdzjen, ferskynt net. **Kopiearje** nimt it fraachblok mei.

In presintaasje dy't **allinich as ôfspieljen** fêstset is, toant dizze gearfetting noait, wat de skeakel per presintaasje ek seit: it is bedoeld om ôfspile te wurden, en wa't it ek ôfspilet, moat gjin mjitrapport oer himsels krije.

As jo weromkomme nei de bewurker, wurdt de **dia wêrop jo stoppe** binne selektearre - de dia dy't op it skerm wie doe't jo op drukten `Esc`, net de dia wêr't jo fan begûn binne. As jo op in bepaalde dia pauzearre binne om wat te kontrolearjen of te reparearjen, dan komme jo dêr telâne. In lange fynst dy't oer ferskate siden presintearre wurdt, giet werom nei de ienige boarnedia, en in dia dy't midden yn in presintaasje wiske wurdt, lit de seleksje stean dêr't er wie.

<a id="cost-mode-what-the-attendees-time-costs-2435-2438"></a>

### Kostenmodus: wat de tiid fan 'e dielnimmers kostet (#2435–#2438)

*Presintaasje-eigenskippen → Kosten fan dielnimmers* skeakelt in **oantsjutting yn fan 'e tiidskosten** fan' e minsken yn 'e keamer, foar dizze presintaasje. It is **standert útskeakele**, en it is in *skatting fan tiid*, gjin boekhâldkundige kostenpriis - de gearfetting seit dat elke kear as it in sifer toant.

- **Normaal** lit neat sjen wylst jo presintearje. Nei de útfiering krijt de gearfetting de totale tiid, de totale kosten en in kosten per dia, basearre op de tiid dy't per dia metten is.
- **Eksplisyt** toant ek in **rinnende totaalwearde rjochtsûnder** op 'e dia, en op it publykfinster as der ien is. It nimt ta mei de ferrûne tiid sûnder sprongen as jo fan dia wikselje, en begjint by nul op 'e earste dia. It is in sesje-overlay, gjin dia-ynhâld: it komt noait yn in eksport telâne.

De gearfetting ferskynt nei de rin yn beide modi - ek as *"Tiidsgearfetting sjen litte"* út is - om't dêr it totaal stiet. As de kostenmodus út is, ferskynt der nergens neat oer kosten.

**It oeretaryf** is **ien taryf foar de hiele groep** (ynsteld ûnder deselde eigenskippen) of **per dielnimmer, ynfierd oan it begjin**. Yn it twadde gefal ferskynt in privee skerm foar de earste dia: per persoan in bedrach per oere, moanne of jier en in faluta; nammen wurde net frege. In moanliks of jierliks salaris wurdt omrekkene mei oannames dy't jo kinne sjen en feroarje - betelle oeren per wike, wiken per jier en in wurkjouwerskostenopslach - en it ôflaat oeretaryf wurdt werjûn, sadat it resultaat kontrolearre wurde kin. Neat wurdt stilswijend oannommen. Lege, negative, unrealistyske of ferkeard opmakke bedraggen en nul oeren wurde wegere, en *Annulearje* begjint de presintaasje net ynstee fan it te begjinnen by in misliedende nul.

**Neat persoanliks wurdt bewarre.** Yndividuele bedraggen en salarissen bliuwe allinich foar dy sesje: net yn it `.md` bestân, in eksport, it klamboerd of in logboek. It startskerm wurdt allinich werjûn op it skerm fan 'e presintator - nea op in twadde skerm of it publyksfinster. Wat mei de presintaasje meigiet is de modus, de manier wêrop it taryf ynfierd wurdt, de faluta en (foar in groepstaryf) dat iene taryf - sjoch [FILE_FORMAT.md](FILE_FORMAT.md). De klok begjint nei't jo befêstigje, foar de earste dia, en wurdt net fersteurd troch diawikselingen of troch werom te gean. In pauze hâldt it net op - de dielnimmers sitte dêr noch - `R` set it werom nei nul, en betiid stopjen beëindiget it op dat stuit.

**Oare faluta.** Kies in oare faluta as de euro en elk bedrach wurdt ek werjûn mei syn **euro-ekwivalint** ( `$ 10,00 ≈ € 9,20`), berekkene mei **ien wikselkoers dy't fêst is foar de hiele sesje**, sadat it rinnende totaal en de slutende gearfetting oerienkomme. Foar de run krije jo in lyts skerm om dat taryf yn te stellen - en dit is de ienige plak wêr't de kostenmodus it netwurk berikt, en allinich as jo derom freegje:

- **Fetch** freget Frankfurter (de referinsjetariven fan 'e Europeeske Sintrale Bank) om it taryf fan elke belutsen faluta: ien fersyk per faluta, mei neat oars as de falutakoade. De tsjinst sjocht jo IP-adres wol. Der wurde gjin presintaasjegegevens ferstjoerd.
- **Fier it sels yn** en it taryf wurdt oeral as werjûn as *hânmjittich markearre.*
- **Trochgean sûnder in taryf** en de bedraggen litte *in ûntbrekkend taryf* sjen ynstee fan in útfûn euro-sifer. Ynfierrigels yn in faluta sûnder in taryf wurde bûten it totaal weilitten, en de gearfetting seit hoefolle.

De koers, de boarne en de referinsjedatum wurde werjûn mei it resultaat; in koers âlder as in wike wurdt markearre as *ferâldere*. Bedragen yn ferskate faluta wurde allinich byinoar opteld nei de konverzje nei ien ienheid; it resultaat wurdt heal omheech ôfrûne nei de lytste ienheid fan 'e faluta (in faluta sûnder desimalen, lykas de yen, toant hiele ienheden).

<a id="slide-format-landscape-or-portrait-2433"></a>

### Diaformaat: lânskip of portret (#2433)

Under *Presintaasje-eigenskippen → Diaformaat* kieze jo tusken it **skermformaat (16:9)** en in **papiergrutte** (in ISO A-, B- of C-blêd, **portret of lânskip** ). De kar jildt foar de hiele presintaasje en oerlibet it opslaan en opnij iepenjen; presintaasjes sûnder kar bliuwe 16:9, lykas earder.

De bewurker, de miniatueren, presintaasjemodus, it publyksfinster en de eksport (PDF, PowerPoint, OpenDocument, Beamer en HTML) brûke allegear deselde ferhâlding, sadat ynhâld net ôfsnien wurdt. De kar giet troch it lêsbere bestân yn 'e wurdskat dy't Pandoc al ken ( `papersize:`, of `geometry:` mei allinich it wurkblêd foar lânskip), sadat in oar ark in ferstannige sidegrutte sjocht ynstee fan in OciDeck-allinnich kaai; de details binne yn [FILE_FORMAT.md](FILE_FORMAT.md). It temabestân OciDeck skriuwt neist de presintaasje draacht de oerienkommende `@size` regel, sadat Marp sels deselde ferhâlding sjen lit. De papierynstelling fan in *dokumint* is in aparte ynstelling en wurdt net beynfloede.

<a id="two-screens-beamer-laptop"></a>

### Twa skermen mei beamer en laptop

Brûk op **Windows, macOS of Linux mei X11** in útwreide buroblêd. Kies by it begjin fan de presintaasje it skerm foar it publyk. Dêr stiet de dia. Op jo eigen skerm steane de hjoeddeiske en folgjende dia, de notysjes en de klok. Nei it ôfsluten komme beide finsters werom op har plak. De pylktoetsen en `Esc` wurkje yn beide finsters.

**Linux mei Wayland.** Kies **Trochgean** om yn it hjoeddeiske finster te presintearjen. As **HTML-bestân (wurket offline)** beskikber is, kinne jo de presintaasje op in apart publyksskerm sjen litte. Bewarje de eksport, iepenje dy yn in browser op dat skerm en blêdzje dêr troch de dia's. By in dokumint giet it eksportfinster iepen mei HTML al selektearre.

<a id="text-alternative-for-a-diagram"></a>

### Tekstalternatyf foar in diagram

Foegje yn de boarne fan in Mermaid-diagram in koarte titel ta mei `accTitle:` en in beskriuwing mei `accDescr:`. Sa kin in skermlêzer it diagram beskriuwe. Sûnder dy rigels brûkt OciDeck it diagramtype en de earste rigels fan de ynhâld.

<a id="zooming-a-large-diagram"></a>

### In grut diagram ynzoomje

In grutte Mermaid In diagram (in detaillearre flowchart, in brede Gantt) wurdt werjûn op in lêsbere grutte tidens de presintaasje en kin wurde **ynzoomd en pand** om in ûnderdiel tichtby te bringen: knyp op it trackpad, rôlje mei de mûs, druk op `+` en `-` op it toetseboerd, of brûk de trije knoppen op it diagram - **ynzoomje**, **útzoomje** en **passe** (werom nei de lêsbere standert). Mei in beamer ferbûn folget it publyksfinster: jo ynzoom- en rôlposysje wurde spegele, sadat de keamer presys it ûnderdiel sjocht wêr't jo nei sjogge. As jo nei in oare dia geane, wurdt de ynzoom weromset.

*(De toetseboerdrûte waard oant 30-08-2026 út dizze paragraaf en út SHORTCUTS.md weilitten; it is de ienige fan 'e fjouwer dy't sûnder in oanwiisapparaat wurket.)*

<a id="annotating-while-presenting"></a>

### Annotearje by it presintearjen

Tekenje live op 'e dia mei **D-** pinne, **T-** markearstift, **⇧E** -gum, **X-** laseroanwizer en **C** om te wiskjen; `Esc` set it ark fuort. Tekeningen binne in aparte laach (nea skreaun yn 'e Marp). Markdown), spegelje live nei de beamer, en wurde bewarre yn in `<name>.ink.json` sydspan sadat se trochgean mei de presintaasje.

<a id="editing-a-table-while-presenting"></a>

### In tabel bewurkje by it presintearjen

Tabellen dy't markearre binne **as bewurkber by it presintearjen** (sjoch *Opsjes per dia* ) kinne live feroare wurde sûnder de presintaasje te ferlitten - handich foar it ynfoljen fan sifers of it oankrúsjen fan items foar in publyk. Op sa'n dia ferskynt in subtyl potleadikoan rjochtsboppe: dimd as út, markearre as oan. Klik derop, of druk op **E**, om te wikseljen tusken bewurkjen (allinich-lêzen tabellen hâlde **E** as gum). By it bewurkjen ferpleatse de **pylktoetsen** de tekstkursor yn 'e sel, geane **Tab** / **⇧Tab** nei de folgjende / foarige sel (in nije rige wurdt tafoege nei de lêste sel), en `Esc` ferlitte it bewurkjen. Wizigingen wurde weromskreaun nei de presintaasje en spegele nei de beamer yn dûbele skermmodus.

<a id="user-notes-recipient-course"></a>

### Brûkersnotysjes (ûntfanger / kursus)

Los fan **sprekkersnotysjes** (it ynklapbere amber blok hjirboppe). Brûkersnotysjes binne foar de persoan dy't de presintaasje folget - bygelyks tidens in kursus. Se wurde opslein yn in `<name>.user-notes.json` sydspan, nea skreaun yn 'e Marp. Markdown, en standert ferburgen by it presintearjen. Druk op `N` (of `Ctrl/Cmd + N`) yn 'e presintator om in lokaal **Myn notysjes** -paniel allinich op 'e laptop te iepenjen (nea spegele nei de beamer). `Esc` slút it paniel foar oare lagen; in bleate `N` typt in letter as it paniel de kursor hat, dus it sluten duorret `Ctrl/Cmd + N`.

Bestannen neist jo presintaasje. OciDeck hâldt trije dingen neist de `.md` ynstee fan deryn: jo tekeningen ( `<name>.ink.json`), dizze brûkersnotysjes ( `<name>.user-notes.json`), en - foar in pentestrapport - de ôfspraken mei de kliïnt oer hokker easken fan tapassing binne ( `<name>.miauw.json`). Se reizgje mei de presintaasje: se geane mei as jo it wiskje, se sitte yn in eksportearre `.ocideck` pakket, se komme werom nei in crash, en se folgje de presintaasje nei in git-repository - de lêste fan 'e trije learde dat op 2026-07-23 (#756). De reden dat se net yn 'e binne, `.md` is itselde foar alle trije: dat bestân moat wat bliuwe dat jo yn in tekstbewurker iepenje kinne en begripe kinne. In tekening is in list mei koördinaten, en in oerienkomst mei in kliïnt giet oer it dokumint ynstee fan in ûnderdiel derfan.

As jo allinnich `.md` earne kopiearje, bliuwe dy trije efter. Kopiearje de hiele map, of eksportearje in pakket.

**Wa kin jo notysjes lêze.** Njonken in bestân op jo eigen skiif, allinich jo. Se wurde nea werjûn op 'e projektor, nea yn in PDF-, PPTX- of HTML-eksport, en de privacyscan lêst se net - dus neat dat jo hjir skriuwe wurdt kontrolearre foardat it earne hinne giet. Dat lêste punt is wichtiger as de presintaasje yn in **git-repository** stiet: om't dizze notysjes dêr ek hinne reizgje, kin elkenien mei lêstagong ta dy repository se lêze, ûnder jo namme yn it commit-logboek. Dat is wat dielde notysjes oer in dielde presintaasje wurkje lit, en it is it wurdich te witten foardat jo dit fjild brûke foar wat jo net lûdop yn 'e keamer sizze soene. Foar in privee gedachte oer in presintaasje dy't jo diele, hâld in eigen bestân.

Yn 'e fisuele bewurker, wreidzje **Brûkersnotysjes** ûnder **Sprekkersnotysjes** út om se per dia te auteurjen. Beide blokken diele deselde yndieling: in ynklapbere koptekst (ikoan, titel, fuortsmite-knop) en de markdown-bewurker derûnder. De fuortsmite-knop is allinich ynskeakele as it fjild ynhâld hat. It wiskjen fan brûkersnotysjes is direkt en makket gjin diel út fan ûngedien meitsje/opnij dwaan; it wiskjen fan sprekkersnotysjes kin ûngedien makke wurde.

Dia's mei brûkersnotysjes litte in **blauwe badge** sjen op har miniatuer yn 'e dialist, sadat jo se kinne fine sûnder elke dia te iepenjen.

<a id="exporting"></a>

## Eksportearjen

Foar in portret A4-handout, skeakelje **A4 · Sprekkersnotysjes** yn ûnder de opmaakknoppen. Elke dia begjint op in nije pagina mei in skaalde ôfbylding boppe en de sprekkersnotysjes derûnder. Lange notysjes geane troch op folgjende siden. It selektearre publyk, redaksjes, detailnivo en fraachfilter jilde foar sawol de ôfbylding as de notysjes. De bestânsnamme befettet `-a4-notities`. Lit dizze opsje út foar de gewoane PDF fan diagrutte; de kar hat gjin ynfloed op PowerPoint of de oare formaten.


Eksportearje nei:

- **PDF** en **PPTX** (PPTX omfettet sprekkersnotysjes) - werjûn fanút de yn-app dia-renderer.
- **OpenDocument (ODP)** - deselde oanpak fan ien ôfbylding per dia as PPTX, yn it iepen OpenDocument-formaat dat LibreOffice Impress lêst. De ûntfanger sjocht de presintaasje krekt sa't it der yn 'e app útsjocht; de beskriuwing fan in ôfbyldingsoprop reizget as de alt-tekst fan 'e ôfbylding. *(Tafoege 2026-08-24, #1769; hjir neamd 2026-08-30 - it eksportdialoochfinster hie it seis dagen oanbean, wylst dizze list direkt fan PPTX nei LaTeX gie.)*
- **LaTeX (Beamer)** - in `.tex` bestân mei in Beamer-preamble en ien frame per dia. Wiskunde ( `$...$`/ `$$...$$`) giet native troch; ôfbyldings wurde ferwiisd troch in relatyf paad (hâld se neist de `.tex`). Kompilearje mei `pdflatex` of `xelatex` mei in standert TeX Live-ynstallaasje. Alle 32 diatypen hawwe in tawijde handler: ienfâldige typen krije har eigen Beamer-yndieling (titel, seksje, opsommingstekens, twa kolommen, ôfbylding, sitaat, koade, tabel); tabel-stipe typen (kontrôlelist, skoarekaart, omfangsmatrix, gearfetting fan befiningen, ûntdekkingen, aktiva, Gantt, kontrôlestatus, ferbetteringsmatrix) diele in `tabular` converter; kanvas en befiningen geane troch de Markdown-nei-LaTeX-konverter; diagram en cockpit litte har gegevens sjen as in koadelist; tiidline brûkt in list mei markers; in karmenu wurdt ien list per kategory mei de kategorynamme yn fetdruk derboppe, wêrby't label, keppeling en útlis bliuwe en de blokôfbyldings weilitten wurde *(2026-08-18)*; beam/stream/fazepoarte brûke nestele listen; fideo wurdt in hyperlink. *(Tafoege 2026-08-07.)*
- **HTML** - ien bestân, mei de JavaScript (markearre, highlight.js, MathJax, mermaid), de CSS, it bondele EB Garamond-lettertype **en jo ôfbyldings** ynline, en diagrammen dy't foarôf werjûn binne nei inline SVG, sadat koademarkearring, wiskunde, diagrammen, grafiken en ôfbyldings allegear offline werjûn wurde sûnder netwurkopheljen. Stjoer it `.html` allinich per post en it lit noch alles sjen.

  **Wat bart der mei jo ôfbyldings?** Elk wurdt opnij kodearre nei skermgrutte (op syn heechst 1920 piksels oan 'e lange râne - breder as in dia, dus ynzoomjen op in skermôfbylding bliuwt skerp) en ien kear ynbêde, hoefolle dia's it ek brûke. In presintaasje fan tweintich foto's kostet dêrom in pear megabytes ynstee fan tsientallen. Transparânsje wurdt bewarre, in animearre GIF bliuwt animearjen, en in SVG reizget sa't it is. De **EXIF wurdt stripped**: in tillefoanfoto draacht syn GPS-lokaasje, de tiid dat it makke is en it serienûmer fan 'e kamera, en neat dêrfan heart yn in rapport dat jo oan immen oars jouwe. In ôfbylding dy't de eksport net lêze kin - ûntbrekt, of bûten de eigen map fan 'e presintaasje - wurdt in sichtbere "ôfbylding net ynbêde" notysje ynstee fan in stille gat.

  **Fideo is de útsûndering.** In fideobestân is net ynbêde (it soe it dokumint hûnderten megabytes grut meitsje), en in YouTube- of Vimeo-spiler kin net wurkje yn in dokumint dat fan doel is neat fan it ynternet op te heljen. Foar in presintaasje dy't om fideo hinne boud is, jou it draachbere pakket oer.

  **De rapportaazjedia's hâlde har foarm.** Skoarekaart, oanfalsflak, ûntdekkingen, kontrôlelist, omfangsmatrix en gearfetting fan befiningen wurde werjûn as de kaarten, balken en dekkingtellers dy't jo yn 'e app sjogge, net as de gewoane tabel wêryn't se opslein binne. *Bywurke 2026-07-22: ôfbyldings en dy seis diatypen wiene eartiids de blinde flekken fan 'e eksport.*

  **De measte oerlaachjes op 'e dia wurde weilitten.** De HTML-eksport werjout de ynhâld fan 'e dia, de kleuren fan it tema en it logo fan it stylprofyl (yn deselde hoeke en grutte as yn 'e app, op elke dia dy't it werjout), mar net de rest fan 'e laach. OciDeck tekent *oer* elke dia: de fuottekst (de tekst en sidenûmers), it diagonale wettermerk en de TLP-badge per dia. Dy oerbleaune laach heart ta de eigen renderer fan 'e app, net ta de Markdown, dus it is ôfwêzich fan 'e `.html`; de klassifikaasje fan 'e presintaasje reizget as in banner oer de boppekant ynstee. De **PDF- en PPTX** -eksporten hâlde de fuottekst en sidenûmers - berikke dy as de ûntfanger se nedich hat. → [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md#the-web-html-export-leaves-off-the-on-slide-overlays)  *(Tafoege 2026-08-07, #1330; it logo reizget no ek, 2026-08-13.)*
- **Draachber pakket** ( `.ocideck`) - in inkele rits mei de Markdown en alle aktiva, om de hiele presintaasje oan immen oars te jaan. In pakket dat dizze ferzje skriuwt, kin it opnij iepenje: as de aktiva tegearre it fierder bringe as de 512 MB dy't de ymporteur akseptearret, stopet de eksport mei in berjocht foardat it it ûnthâld follet ( *tafoege 2026-08-01* ). Brûk minder of lytsere ôfbyldings, fideo's of audiobestannen as jo it reitsje. **De styl giet mei** ( *tafoege 2026-10-29, #2644* ): it pakket draacht it aktive stylprofyl as `theme.json`, plus de logobestannen dy't it ferwiist nei - sadat de ûntfanger de presintaasje iepenet yn 'e hûsstyl dy't jo ferstjoerd hawwe, net yn har eigen standertynstellingen.

**In pakket mei in wachtwurd beskermje (opsjoneel).** As jo in pakket eksportearje, kinne jo yn in dialoochfinster **AES-256-fersifering** ynskeakelje en in wachtwurd ynstelle. Fersifering is standert útskeakele. In sterktemeter jout earlike, op entropie basearre feedback - in lange wachtwurdfrase ferslacht in koart wachtwurd mei symboalen, en neat wurdt twongen - en in knop **'Sterk wachtwurd generearje'** makket in willekeurich wachtwurd fan 32 of 256 tekens dat jo kinne **kopiearje** om apart troch te jaan. Hâld it wachtwurd feilich: as jo it kwytreitsje, kin it pakket net mear iepene wurde. It iepenjen fan in fersifere pakket (fan in bestân, drag & drop, URL, of Nextcloud) freget om it wachtwurd, mei in dúdlike melding as it in ferkeard wachtwurd is. Tink derom dat de bestânsnammen *yn* it pakket sichtber bliuwe, en de WinZip-AES-kaaiôflieding is swak, dus in sterk wachtwurd is wat it eins beskermet - sjoch [FILE_FORMAT.md](FILE_FORMAT.md) §7.1.

**Klassifikaasjehanthavening (opsjoneel).** Under *Ynstellings → Algemien → Tagonklikens → Klassifikaasjehanthavening* kin in organisaasje maksimaal fjouwer ûnôfhinklike regels ynstelle. Standert binne se allegear útskeakele; tegearre foarmje se ien **eksportpoarte** dy't jildt foar PDF, PPTX, HTML en it draachbere pakket. As in regel eksport blokkearret, **wurdt der gjin bestân skreaun** (fail-closed) en toant it eksportdialoochfinster de reden. De tooltip fan 'e eksportknop op 'e statusbalke werhellet dy reden as de presintaasje bewarre en skjin is.

| Ynstelling | Effekt |
| --- | --- |
| **Plafond frijlitte** | Blokkearret eksportearje as de TLP fan 'e presintaasje **heger** is as it keazen maksimum (itselde as earder - in presintaasje op RED kin net eksportearje as it plafond AMBER is). |
| **Ferplichte minimumnivo** | Blokkearret eksport as de TLP fan 'e presintaasje **leger** is as it keazen minimum (bygelyks minimum GREEN wiist DUIDELIKE en net-klassifisearre presintaasjes ôf). |
| **Klassifikaasje fereaske** | Blokkearret eksport as der **gjin** TLP-nivo ynsteld is foar de presintaasje, sels as der gjin minimum konfigurearre is. |
| **Klassifikaasje wettermerk** | Blokkearret gjin eksport; foeget it diagonale wettermerk ta dat beskreaun wurdt ûnder *Traffic Light Protocol*. |

De poarte evaluearret de **presintaasjebrede** TLP fanút de foarkant, net fan 'e nivo's per dia. Striktere nivo's per dia hawwe noch altyd ynfloed op hokker dia's ferskine yn 'e eksport (se wurde ûnthâlden), mar se foldogge net oan "ferplichte klassifikaasje" op harsels - stel it presintaasjenivo eksplisyt yn.

As eksport blokkearre wurdt om't de presintaasje net klassifisearre is, krijt de **TLP-** chip yn 'e titelbalke in oranje râne en leit de tooltip út dat in nivo fereaske is.

**Metadata eksportearje.** PDF-, PPTX- en HTML-eksporten befetsje dokuminteigenskippen dy't ôflaat binne fan 'e presintaasje: titel, auteur (weromgean op organisaasje), beskriuwing, kaaiwurden en TLP. As in TLP-nivo ynsteld is, wurdt it foarôfgien yn it PDF/PPTX- **ûnderwerp** ( `TLP:GREEN — My deck`), tafoege oan **kaaiwurden** ( `TLP`, it label en de stabile kaai), en skreaun nei HTML `<meta name="classification">` en `<meta name="tlp">`. HTML-eksporten litte ek in fêste topbanner sjen mei it TLP-label as se klassifisearre binne. Dizze eigenskippen binne foar ûntdekking en ôfhanneling downstream - se ferfange net de sichtbere banner, badge en opsjonele wettermerk op 'e dia's sels.

**Net-beoardiele AI-tekst wurdt yn it bestân oanjûn.** As in dia noch in AI-konseptfjild befettet wêr't jo net op **Nagekeken** drukt hawwe (sjoch *AI-konsept foar it finen fan tekst* hjirûnder), seit de eksport dat - op mear as ien plak, om't gjin inkele fjild elke lêzer berikt:

| Wêr | Hoe't it derút sjocht |
| --- | --- |
| PDF- **kaaiwurden** / PPTX `cp:keywords` | `AI-generated (unreviewed)`, neist de eigen kaaiwurden fan 'e presintaasje en de TLP-yngongen |
| PDF- **ûnderwerp** / PPTX `dc:subject` | tafoege nei de titel: `TLP:GREEN — My deck — contains AI-drafted text that no human has checked` |
| HTML `<head>` | `<meta name="ai-generated">` mei deselde markearring, plus `<meta name="ai-generated-slides">` mei it oantal dia's dêr't it op fan tapassing is |
| HTML-side | in fêste banner boppe-oan, direkt ûnder de TLP-banner as de presintaasje klassifisearre is en op syn plak as it net sa is |
| Bestânsnamme | `-ai-concept` foar de útwreiding, nei `-geredigeerd`, `-beknopt` en, as keazen, `-zonder-vragen` of `-vragen` |

It kaaiwurd en de ûnderwerpnotysje binne bewust **net** oerset: it binne fjilden dy't in ark lêst, gjin sinnen op it skerm, en in wearde dy't feroaret mei de ynterfacetaal kin net socht wurde. De banner yn 'e HTML is in sin, en lykas de rest fan 'e tekst dy't de HTML-eksport sels genereart (it fakje mei bewurke media, de ôfmeldside) is it skreaun yn it Nederlânsk, nettsjinsteande jo ynterfacetaal.

Der is gjin banner op 'e PDF- of PPTX-dia's. In stempel op dianivo soe op elke side fan in printe hand-out werhelle wurde moatte, dêr't it konkurrearret mei jo ynhâld; de dokuminteigenskippen en de bestânsnamme drage it ynstee.

Allinnich de HTML krijt in sichtbere banner, om de spegelbyldreden: it wurdt lêzen op in skerm, wêr't in balke boppe al oanjout hoe't dizze presintaasje wat seit oer it hiele dokumint.

**Eksportearjen wurdt hjir net troch blokkearre.**  *Afronden & verzegeljen* bliuwt blokkearre oant elk troch AI opsteld fjild is beoardiele - fersegeljen is in ferklearring oer de ynhâld. Eksportearjen is dat net: de normale manier om wat te beoardieljen is om it nei ien te stjoeren. It eksportdialoochfinster lit in rigel deroer sjen *foardat* jo in formaat kieze, sadat de feroare bestânsnamme dêrnei gjin ferrassing is.

De **redigearre** eksport hâldt de markearring ek. Redigearring ferwideret persoanlike gegevens, net de oarsprong fan 'e tekst - en dy kopy is dejinge dy't de breedste sirkel berikt.

Druk op **Nagekeken** op it lêste fjild en de eksport ferklearret neat: gjin kaaiwurd, gjin banner, gjin efterheaksel. Dat is gjin weglating; it is wêr't de knop "beoardielje" foar is.

**Meidielings fan tredden yn in HTML-eksport.** In HTML-eksport is in inkele triem dy't fiif JavaScript-bibleteken befettet en, as jo tema it byhearrende EB Garamond brûkt, it lettertype sels. It trochstjoeren fan dat triem makket *jo* de distribúsjepartij, sadat de meidielings deryn reizgje: elke ynline bibleteek iepenet mei in lisinsjerigel, en de ûnderkant fan it triem befettet in ynklapt **Lizenzen fan tredden-** blok mei de folsleine lisinsjeteksten. It is standert ynklapt en wurdt net printe, dus it ferskynt noait op in dia. Lit it op syn plak as jo it triem trochjaan - dat is wat jo it trochjaan lit.

Deselde teksten, plus de lisinsje fan elk pakket OciDeck is boud fan, binne yn 'e app ûnder **Ynstellings → Oer OciDeck → Alle lisinsjeteksten toane**.

Datselde paniel iepenet mei de applikaasjeferzje **.** Neam it as jo ea in feiligensprobleem melde (sjoch `SECURITY.md`) - it is it iene plak yn 'e app wêr't it nûmer ferskynt.

**Diakwaliteit by eksport.** As de presintaasje iepen kwaliteitsproblemen hat, toant it eksportdialoochfinster in gearfettingsbanner mei in keppeling nei de folsleine list mei problemen. Ofhinklik fan jo ynstellings (sjoch *Diakwaliteit* hjirûnder) kin eksport om befêstiging freegje of folslein blokkearre wurde.

| Ynstelling | Effekt |
| --- | --- |
| **Warskôgje by eksport** (standert oan) | As der warskôgings of flaters binne, wurdt in befêstigingsdialoochfinster mei de problemen neamd foardat de eksport trochgiet. Kies **Dochs eksportearje** om troch te gean. Ynformative tips allinich aktivearje dit dialoochfinster net. |
| **Eksport blokkearje by serieuze kwaliteitsproblemen** (standert út) | As in probleem de earnst **fan 'e flater** hat, wurdt eksport blokkearre oant jo de presintaasje reparearje. It eksportdialoochfinster lit de reden en de list mei problemen sjen; der is gjin "Eksportearje dochs". Warskôgings en tips allinich blokkearje net. |

Dizze poarten jilde foar PDF, PPTX, HTML, en it draachbere pakket. Se binne ûnôfhinklik fan klassifikaasje-hanthavening - beide kinne tagelyk jilde.

<a id="accessibility"></a>

## Tagonklikens

OciDeck rjochtet him op WCAG 2.1 **yn 'e bewurker**, en berikt it net yn 'e eksport: PDF en PPTX wurde werjûn as ien ôfbylding per dia, sadat se gjin tekstlaach, gjin alt-tekst en gjin struktuer hawwe. [ACCESSIBILITY.md](ACCESSIBILITY.md) stelt út wat op syn plak is en wat net, ynklusyf beheiningen; de list hjirûnder is de bewurkerhelte dêrfan.

- **Tekstgrutte fan ynterface** — Ynstellings → Algemien → Tagonklikens biedt 100–200% tekstskalering foar de hiele bewurkingsomjouwing, boppe-op wat it bestjoeringssysteem freget. Dia's behâlde har fêste ûntwerpgrutte fan 16:9, dus wat jo sjogge is noch altyd presys wat jo presintearje en eksportearje.
- **Taakdialoochfinsters** - bestânsblêders, eksport- en de gruttere ymportfinsters diele in fêste koptekst en fuottekst, wylst allinich har ynhâld rôlet. Harren aksjes wikkelje op smelle breedtes en mei fergrutte ynterfacetekst, sadat de primêre aksje net ûnder de finsterrâne ferdwynt.
- **Dokumintlêzer** - de yn-app-lêzer foar de bondele hantliedingen brûkt de folsleine finsterbreedte, sadat brede tabellen romte krije ynstee fan yn in smelle kolom te wurden parse, wylst rinnende tekst in noflike rigellingte bliuwt. ```` ```mermaid ```` Diagrammen wurde tekene as diagrammen (op deselde manier as de dia's se werjaan), sydlings rôlje as in flowchart breder is as de kolom; as in diagram net tekene wurde kin, wurdt de boarne ynstee werjûn, sadat neat ferlern giet. De app-balke hat in subtile **A−/A+** kontrôle om de dokuminttekst te fergrutsjen of te krimpen; de kar wurdt ûnthâlden en is ûnôfhinklik fan 'e tekstgrutte fan' e ynterface hjirboppe. It sykpictogram iepenet in **fine-yn-pagina** -balke dy't siket binnen it iepene dokumint: it toant in *posysje-/totaalteller*, stapt troch de oerienkomsten mei de pylken omheech/omleech (om 'e einen hinne), en rôlet de aktuele oerienkomst yn sicht.
- **Keppelings yn 'e lêzer** - in keppeling yn in dokumint giet no earne hinne. In keppeling nei in oar bondele dokumint iepenet dat dokumint yn 'e lêzer (de knop werom rint it paad werom); in keppeling nei in dokumint dat allinich yn 'e repository ferstjoerd wurdt, iepenet de repository-ferzje yn jo browser; in `#section` keppeling rôlet nei dy koptekst; en in gewoane web of `mailto:` keppeling iepenet ekstern. Itselde jildt foar in keppeling skreaun yn diatekst - it iepenet yn jo standertbrowser wylst jo presintearje.
- **Gearstalde yn-app set** — *Ynstellings → Dokumintaasje* ferstjoert in selektearre set dokuminten ynstee fan alles ûnder `docs/`: de brûkersgidsen en referinsje, de lisinsje- en neilibingsdokuminten, en de technyske dokuminten dy't betrekking hawwe op it brûken en útfieren OciDeck (prestaasjes, befeiligingsûntwerp, hosting, migraasje). De ynterne dokuminten fan 'e ûntwikkelder (arsjitektuer, build, kontrôles, boarnekaart, API, bydrage, ûntwikkelingsynstelling) en de foarútstribjende ûntwerpnotysjes wurde net yn 'e app opnommen; in fuottekst ûnder de list - **Mear dokumintaasje op 'e repository** - keppelet nei de repository, dêr't de folsleine dokumintaasje te finen is.
- **Sykje yn 'e dokumintaasje** - itselde *Ynstellings → Dokumintaasjepaniel* hat in sykfak boppe de list. Typ ien of mear wurden en de list ferminderet ta de dokuminten wêrfan de titel of lichem se **allegear** befettet, mei in koart úttreksel dat sjen lit wêr elke oerienkomst stiet en de wurden markearre. As jo it fakje útskeakelje, wurdt de folsleine groepearre list weromset, en de fuottekst fan 'e repository bliuwt sichtber, sels as neat oerienkomt. De sykaksje rint oer de dokuminten yn jo hjoeddeistige ynterfacetaal.
- **De tankside** - de minsken dy't holpen hawwe foarm te jaan OciDeck wurde neamd op in eigen side, en it hat trije doarren. *Ynstellings → Dokumintaasje* slút syn list mei in **Oer OciDeck** section holding **Met dank aan**; de *Ynstellings → Oer OciDeck* it ljepblêd draacht deselde tegel ûnder **Mooglik makke doar**, op deselde line as it Vigilis-logo en tsjin de rjochterrâne fan 'e kaart; en it hert neist de OciDeck namme yn 'e banner fan dat ljepblêd iepenet it ek. Bydroegen en wolle jo graach neamd wurde? Foegje josels ta yn jo earste pull request. Dêr neamd en leaver net? Skriuw nei stichting@librekat.nl en it komt der ôf - gjin reden nedich.
- **Diagnostyk** — *Ynstellings → Oer OciDeck → Diagnose* is wêr't jo it lokale logboek ophelje as jo in probleem melde. **Diagnose kopiearjen** set de ferzje, jo bestjoeringssysteem en de lêste 200 logboekrigels op it klamboerd, opmakke om direkt yn in probleem te plakken; **Logmap iepenet** iepenet de map mei de bestannen. It logboek befettet flaters, fêstrinnende situaasjes en opstartstappen, net de ynhâld fan jo presintaasjes of dokuminten, en de bestânsnammen dêryn wurde ferfongen troch in koarte hash. It ferlit jo kompjûter noait allinnich. Allinnich buroblêd; de [hantlieding foar probleemoplossing](TROUBLESHOOTING_GUIDE.md#build-and-startup-problems) jout oan wêr't de map is as de app hielendal net start.
- **Toetseboerd** — de panielskieder tusken de dialist en de bewurker kin fokussearre wurde mei `Tab` en de grutte feroarje mei `←`/ `→`; it dialoochfinster foar it tafoegjen fan dia's is folslein te betsjinjen mei it toetseboerd.
- **Skermlêzers** - diaminiaturen kundigje in bondige label oan ("Slide 3/12: titel", ynklusyf de oersleine status en oft de dia brûkersnotysjes hat), diagrammen lêze har gegevens foar as in tekstalternatyf, en de presintator op folslein skerm kundiget elke diawikseling oan. Knoppen mei allinich ikoanen hawwe in label, sadat har doel lûdop foarlêzen wurdt.
- **Ofbylding alt-tekst (WCAG 1.1.1)** - de ôfbylding-, twa-ôfbyldings- en opsommingstekens-mei-ôfbylding-editors hawwe in tawijd **Alt-tekst-** fjild, apart fan it sichtbere ûnderskrift. In skermlêzer kundiget de alt-tekst oan as dy ynsteld is, weromgeande op it ûnderskrift en dan in generike "ôfbylding"; de kontrôle fan 'e diakwaliteit ferskowt oant ien fan beide oanwêzich is. Alt-tekst reizget yn 'e `.md` (sjoch [FILE_FORMAT.md](FILE_FORMAT.md) §8). As de opsjonele AI-backend oan is, makket in knop **Stel alt-tekst foar (AI)** ien konsept mei de konfigurearre AI-backend - allinich konsept, markearre as in AI-konsept en allinich frijjûn foar fersegeling nei't jo it beoardiele hawwe; in **Wis AI-alt-teksten** -kommando ferwideret elke noch net-beoardiele AI-konsept yn ien ûngedienbere stap.
- **Diakwaliteit** - wylst jo bewurkje, OciDeck kontrolearret de presintaasje kontinu op tagonklikens- en lêsberensproblemen. Sjoch de subseksje hjirûnder.

<a id="slide-quality"></a>

### Diakwaliteit

De **kwaliteitsbalke** foar dia's sit ûnder de foarbyld fan 'e bewurker. It jout in gearfetting fan iepen problemen en kin útwreide wurde om se te blêdzjen.

Ien warskôging hâldt oan it begjin syn tonge: *dizze dia is leech*. Op in presintaasje dy't jo noch net oanrekke hawwe - nij makke, nea bewarre, neat om ûngedien te meitsjen - is in lege dia presys wat *Lege presintaasje* tasein hat, en dernei wize soe jo korrigearje foar wat jo krekt frege hawwe. Op it momint dat jo wat dogge (in inkele toetsoanslach is in ûngedien meitsjen stap) of it bestân bewarje, telt de warskôging opnij - dat is it punt wêrop in lege dia it wurdich is om te witten foardat jo eksportearje. Elke oare fynst is te sjen fan 'e earste sekonde ôf: dy geane oer wat der *is*, nea oer wat jo noch moatte dwaan. Filterchips litte jo **Alle problemen** of allinich **Flaters**, **Warskôgings** of **Tips** sjen litte. Klik op in dia-spesifyk probleem om nei dy dia te springen en it relevante bewurkerfjild te fokusjen; klik op in **tema (folsleine presintaasje)** probleem om *Ynstellings → Stylprofyl* te iepenjen mei it oerienkommende kleurfjild rôle yn sicht en markearre - op it oerflak dat kleur libbet (Algemien foar in dielde kleur, Presintaasje foar in titel- of seksjekleur).

In protte befiningen hawwe in **ien-klik-oplossing** neist har. Op in oerfolle opsommingsdia dy't altyd **"Split dia** earst" is - bliuwt it fersprieden fan 'e opsommings oer siden elk wurd op it skerm. **Útlis foar notysjes** (de tekst efter in *label ferpleatse: útlis* opsommings yn 'e sprekkersnotysjes) ferskynt allinich as de dia noch **acht opsommings of minder** hat: wylst in dia noch tefolle opsommings hat, soe it ferpleatsen fan tekst nei de notysjes har oantal net ferminderje, dus it splitsen liedt. Alles wat nei de sprekkersnotysjes ferpleatst wurdt, wurdt skreaun as in stippele list, dus it lêst dêr ek as opsommings.

As jo leaver net beslute wolle, **wurket "Alle problemen oplosse"** - boppe-oan it paniel, allinich werjûn as der eins automatysk wat oplost wurde kin - der trochhinne yn 'e feilige folchoarder (oerfolle dia's splitse, opsommingstekens mei meardere sinnen útinoar knippe, in side dy't lyts sleept wurdt troch syn splitsing losmeitsje), altyd de opsje kieze dy't elk wurd sichtber hâldt en nea ynhâld fan in dia fuortsmite. Splitsen wurdt no ek brûkt as in dia te lyts werjûn wurdt, om't de opsommingstekens *lang* binne ynstee fan in *protte*: in hantsjefol lange opsommingstekens dy't de tekst ûnder de lêsbere grutte krimpje, wurde ek oer siden ferspraat, sadat it lettertype groeit - salang't der genôch opsommingstekens binne om twa echte siden te meitsjen. It is in ienige ûngedien meitsjen-stap. Wat oerbliuwt hat in minsklike kar nedich - alt-tekst, temakontrast, in privacyfûns - en bliuwt yn 'e list. Deselde feilige oplossing is ien toetsoanslach fuort by it presintearjen: druk **`F`** om de dia op it skerm te reparearjen sûnder te ûnderbrekken (sjoch [Toetseboerdkoarttoetsen](SHORTCUTS.md) ).

Net elke presintaasjebrede fynst giet oer it tema, en it paniel docht net mear as wie it sa. In privacyfynst op in **front-matter fjild** - auteur, organisaasje, beskriuwing, kaaiwurden, ferzje, datum, de brûkte noarmen en ark, of in MIAUW-motivaasje - hat de kop *Presintaasjeynfo*, en de knop seit **Iepenje presintaasjeynfo** en iepenet dat finster. It waard eartiids markearre as in temaprobleem en stjoerde jo nei de kleurkiezers om te sykjen nei in fjild dat der net is. *(Korrizjearre 2026-07-22.)*

Befiningen yn in **tabel** jouwe no oan wêr't se sitte: *Tabelrige 4, kolom 2*, of *tabelkoprige, kolom 2* foar de boppeste rige, teld lykas jo se telle op 'e dia. Earder lêzen se *tabel 14* - it rinnende selnûmer fan 'e scanner, dat nergens op 'e dia ferskynt en net werom konvertearre wurde kin sûnder de breedte fan 'e tabel te kennen.

Problemen ferskine ek as badges op diaminiaturen, as in blauwe badge as in dia **brûkersnotysjes** hat, en as inline hints op relevante bewurkerfjilden (bygelyks ôfbyldingsûnderskriften).

<a id="the-two-thumbnail-badges"></a>

### De twa thumbnail-badges

In thumbnail befettet maksimaal **twa** badges, rjochtsboppe. De lofter is kwaliteit (it tagonklikheidsmerk); de rjochter is privacy (it PrivacyKat-skyld).

Se wiene der eartiids ien. Dat makke de badge ûnlêsber: deselde amber stip koe kontrast betsjutte, of teksttichtens, of in boargerservicenûmer yn 'e tekst. Iemand dy't in presintaasje kontrolearre op persoanlike gegevens koe net sjen hokker dia's dêr oer gongen - en immen dy't nei in kontrastwarskôging seach, koe tinke dat it oer persoanlike gegevens gie.

| Kleur | Kwaliteit | Privacy |
| --- | --- | --- |
| **Read** | In flater is opnommen | — |
| **Amber** | Warskôgings | In fynst dêr't wy frij wis fan binne |
| **Leisteen** | — | In fynst dêr't wy *net* wis fan binne |
| **Griis** | Jo hawwe dizze befiningen akseptearre | Jo hawwe dizze befiningen behannele (akseptearre, markearre foar de ûntfanger, of weilitten) |
| *(gjin)* | Allinnich tips, of neat fûn | Neat fûn |

De asymmetrie yn 'e leisteenrige is bewust. In kwaliteitstip is advys oer ambacht - "dizze kûgel befettet twa sinnen" - en in badge op elke dia mei in tip makket de hiele reling lûd sûnder immen wat te fertellen. In ûnwisse privacybefining is in *mooglik persoanlik gegeven*. Dat binne net deselde ynset, dus se krije net deselde drompel.

**Griis betsjut fûn-en-besletten, net skjin.** Earder soarge it akseptearjen fan in fynst derfoar dat de dia oeral stil waard: de melding ferliet it paniel *en* de badge ferliet de miniatuer, en dêrnei seach dy dia der krekt út as in dia mei neat derop. Akseptearjen wie itselde wurden as ferbergjen. De badge bliuwt no stean en wurdt griis - it seit *dat hjir wat is, en jo witte derfan*. It paniel wurdt stil, wat kloppet: in beslút dat al makke is, moat net bliuwe seuren.

Foar privacy **neamt de grize badge ek de beslissing dy't jo makke hawwe**. As jo der oerhinne sweve, stiet der *Persoanlike gegevens akseptearre*, *Persoanlike gegevens markearre foar de ûntfanger*, of *Persoanlike gegevens weilitten*, wat oerienkomt mei de disposysje dy't op dy dia ynsteld is. Dat is net itselde - in dia wêrfan de gegevens *weilitten* binne, is net ien dy't jo akseptearre hawwe - dus de badge beweart net dat jo dat dien hawwe.

<a id="reading-and-answering-a-badge"></a>

### In badge lêze en beantwurdzje

**Klik op** in badge om te sjen wat derachter sit: de befiningen op dy dia, elk mei de regel, it fjild wêryn it sit en in maskere fragmint - *"bankrekkennûmer (N…6), Opsommingstekens 3"* ynstee fan in kleurde stip. De list lêst de rûge resultaten, dus in grize badge iepenet ek in folsleine list. In grize badge dy't jo net lêze kinne soe like ûnynformatyf wêze as hielendal gjin badge.

Klikke op in fynst yn it **kwaliteitspaniel** giet noch in stap fierder: it springt nei de dia, fokuset it fjild en *selektearret de rapportearre tekst*, sadat jo krekt sjogge oer hokker tekens de fynst giet.

**Dûbelklik** beslút. Op in kleurde badge akseptearje jo wat der is; op in grize nimme jo dy akseptaasje werom. It wurket mei opsetsin beide kanten op - in beslút dat jo net mei itselde gebaar ûngedien meitsje kinne, is ien dat jo net doarre te nimmen.

Twa útsûnderings, beide mei opset sin: dûbelklikken docht neat op in diaset om *út 'e werjefte te litten en te eksportearjen* of *te akseptearjen + warskôgjen*. Dy ynstellingen dogge wat mei de gegevens sels of mei de ûntfanger, en as jo se mei in dûbelklik weromdraaie, soene bewurke persoanlike gegevens werom yn jo eksport pleatst wurde sûnder dat immen derom freget. Dy kar heart yn ' **e dia-ynstellingen**, dêr't jo kinne sjen wat jo kieze.

<a id="accepting-quality-findings"></a>

### Akseptearjen fan kwaliteitsresultaten

Kwaliteitsresultaten kinne per dia akseptearre wurde, op deselde wize as privacyresultaten dat kinne. In titelôfbylding dy't bewust sêft kontrastearret, in tabel dy't echt safolle rigen hat - oant no ta wie dêr neat oer te sizzen. De meidieling bleau, de badge bleau amber, en it iennige dat jo learden wie dat badges negearre wurde kinne.

Akseptearjen makket de badge griis, hâldt de befiningen lêsber, en nimt se út 'e eksportpoarte. It wurdt per dia opslein as `<!-- ocideck_quality: accept -->`; sjoch FILE_FORMAT.md §3.1c. Der is gjin presintaasjebreed lykweardich - in presintaasje dy't elke kontrastflater tagelyk akseptearret is gjin oardiel, it is in skeakel, en dy skeakel stiet al ûnder *Ynstellings*.

As de griene balke gjin problemen sjen lit, wreidzje it dan út om te sjen **hokker kontrôles útfierd binne** - kontrast, alt-tekst, mediabestannen, teksttichtens, en (as it ynskeakele is) de privacykontrôle. As de privacykontrôle **út** is, seit it paniel dat dêr ynstee fan it stilswijend wei te litten: in griene "neat fûn" moat nea betize wurde mei "der waard nei socht".

Oersleine dia's wurde net kontrolearre. Eksport en presintaasje brûke deselde analyzer op 'e dia's dy't eins werjûn wurde sille.

<a id="severity"></a>

#### Ernst

| Ernst | Betsjutting | Eksportearje (standertynstellings) |
| --- | --- | --- |
| **Tip** | Goede praktyk, gjin lestich lêsberheidsprobleem | Negeare by eksport |
| **Warskôging** | Wierskynlik probleem; resinsje oanrikkemandearre | Befêstigingsdialooch as *Warskôgje by eksport* oan is |
| **Fersin** | Serieus probleem (heul leech kontrast of ekstreme teksttichtens) | Befêstigingsdialooch as *Warskôgje by eksport* oan is; hurde blokkearring as *Eksport blokkearje by serieuze kwaliteitsproblemen* oan is |

<a id="checks-performed"></a>

#### Kontrôles útfierd

Problemen wurde groepearre yn trije kategoryen. De tabel jout in list mei wêr't de analysator nei siket ( `lib/services/slide_quality_analyzer.dart`).

| Kategory | Ernst | Wat wurdt kontrolearre |
| --- | --- | --- |
| **Kontrast** | flater / warskôging | Stylprofyl: lichemstekst, titel, tabeltekst, tabelkoptekst, koadekleuren en aksintkleur tsjin harren eftergrûnen (WCAG 2.1 AA). De trije pearen dy't allinich op it dokumintoerflak besteane, wurde ek kontrolearre, mar allinich as jo de kleur sels ynstelle: de **koptekstkleur** tsjin it papier (by de drompel foar grutte tekst, om't in koptekst ynsteld is yn werjeftegrutte), de **koptekst/fuottekst** tsjin de bandeftergrûn, en de **aksintkleur op dy band** - in keppeling yn in koptekst of fuottekst wurdt tekene yn it aksint, sadat in donkere hûsstylband it kin ferslinde, wylst beide kleuren perfekt op harsels lêze. De twa bandpearen brûke de drompel foar normale tekst. Lit in kleur net ynsteld en it dokumint falt werom op 'e tekst-, aksint- en eftergrûnkleuren, dy't de rigen hjirboppe al mjitte - like strikt of mear. Fuottekst mei 70% dekking tsjin de dia-eftergrûn as in fuottekst konfigurearre is. Kontrôlelistmarkearkleuren tsjin de dia-eftergrûn as de presintaasje kontrôlelistdia's befettet. Seksjedia's: titelkleur tsjin de seksje-eftergrûn. |
| **Alt-tekst** | tip / warskôging | Diagrammen: gjin titel, searjenammen of beskriuwing fan keppele gegevens. Ofbyldings: gjin alt-tekst, ûnderskrift, titel of sprekkersnotysjes dy't de ynhâld beskriuwe. Fideodia's wurde **net** oanstutsen foar in beskriuwing - in klip dy't foar himsels sprekt, hat gjin titel nedich. Untbrekkende ôfbyldingsûnderskriften wurde net rapportearre as kwaliteitsproblemen. Untbrekkende ôfbyldings- of fideobestannen **op skiif** as de presintaasje wurdt bewarre yn in projektmap (paad yn 'e dia wiist nei in bestân dat dêr net is). In **online** boarne ( `http(s)` URL, ynklusyf YouTube/Vimeo) wurdt nea rapportearre as in ûntbrekkend bestân. |
| **Tekstdichtheid** | flater / warskôging | Opsommingstekens (ien kolom, twa kolommen, opsommingstekens + ôfbylding): automatysk oanpassen krimpt tekst ûnder 70% fan ûntwerpgrutte (warskôging) of 20% (flater), of de dia hat tefolle opsommingstekens/wurden, lange proaza-eftige opsommingstekens, meardere sinnen yn in opsommingsteken, djip nesteljen, of sterk ûnbalansearre ynhâld fan twa kolommen. Ek in dia dy't *nei ûnderen sleept wurdt troch syn splitsing* (sjoch hjirûnder). Rike tekst en frije-Markdown list items brûke deselde lêsberenskontrôles foar opsommingstekens. Tabellen: seltekst op 'e minimale lêsbere grutte. Boarnekoade en frije-Markdown dia's: tige lange ynhâld. Titeldia's: lange titel + ûndertitel kombineare. Sitaatdia's: lange sitaat + auteur kombineare. |

Tema-wide kontrastproblemen wurde ien kear neamd foar de hiele presintaasje; diaspesifike problemen neame it dianûmer.

In te tichte opsommingstekenslide biedt in ien-klik- oplossing **foar it splitsen fan 'e dia** (ek beskikber yn it menu fan 'e miniatuer fan 'e dia). It follet elke side mei safolle opsommingstekens as der passe by 80% fan 'e ûntwerpgrutte, oant de lêsbere opsommingslidelimyt. In list twa kear it lêsbere optimale splitst yn twaen, in langere yn trije of mear, en lange proaza-opsommingstekens produsearje koartere siden foardat se de hiele run kinne krimpje. Side-einden lânje op groepskoppen, sadat hiele **tuskenkoppengroepen** byinoar bliuwe op in side ynstee fan yn 'e helte te wurden snien. By it splitsen fan in **opsommingstekens + ôfbyldingslide** bliuwt de ôfbylding op 'e earste side; fuortsettingssiden wurde gewoane opsommingstekenslides mei folsleine breedte. De earste side observearret dêrom de smelle tekstkolom (by 40% ôfbyldingsbreedte, maksimaal sawat fiif opsommingstekens ynstee fan acht), wylst lettere siden de frijjûne breedte brûke. Se bliuwe ien splitsing en diele ien lettergrutte. Dia's mei twa kolommen ferspriede beide kolommen oer deselde set siden. Elke side fan in split run lit in lytse, dimde **`page/total`** teller sjen neist de titel ( `1/3`, `2/3`, `3/3`), sadat in harker wit dat de list trochgiet en wêr't se binne; in standalone dia lit neat ekstra's sjen. De teller is in renderdekoraasje: it ferskynt oeral wêr't de app de dia tekenet - de bewurker, de rail, presintaasje, it publykfinster en de rasterisearre **PDF-** eksport - mar net yn 'e Markdown-trouwe **HTML/Marp** -eksport, dy't de dia fan 'e `.md` koptekst sels rendert en bewust ôflaatte dekoraasjes weilit.

**Dia splitsen** wurdt allinnich oanbean as it splitsen de dia eins ûntlêste soe - as der genôch opsommingstekens binne om twa echte siden te meitsjen. Op in dia mei mar in pear lange opsommingstekens (wêr't it splitsen mar stikken fan ien of twa oerbliuwe soe), bliuwt de knop fuort en wurdt ynstee **Útlis op notysjes** oanbean, om't dêr it probleem wurdgefoel is, wat it splitsen net oplost.

In dia mei opsommingstekens en meardere sinnen of te lange opsommingstekens biedt noch twa ien-klik-korreksjes yn it kwaliteitspaniel. **Sinnen opsplitsen yn opsommingstekens** feroaret elk opsommingsteken mei meardere sinnen yn ien opsommingsteken per sin - elk wurd bliuwt op 'e dia, en de rigel sa't er wie wurdt kopiearre nei de **sprekkersnotysjes** (mei syn subkoptekst en ynspringnivo foar kontekst), om't de ferbining tusken dy sinnen yn 'e folsleine sin libbe dy't jo krekt útinoar helle hawwe. It wurdt allinich oanbean as it resultaat binnen de lêsberensdrompel bliuwt: splitsen produseart *mear* opsommingstekens, dus op in dia dy't al op 'e limyt sit, soe it de saken slimmer meitsje - dêr is **Split slide** de ienige korreksje dy't oerbliuwt. **Útlis foar notysjes** docht it tsjinoerstelde: foar in opsommingsteken yn 'e foarm fan *label: útlis* (splitsen op in dûbele punt, in streepke mei romte tusken twa spaasjes, of de earste punt, as de útlis op syn minst in pear wurden is) hâldt it allinich it label op 'e dia en ferpleatst de folsleine orizjinele rigel nei de sprekkersnotysjes - it punt bliuwt bestean wêr't jo it noch sizze kinne, en ien ûngedien meitsjen bringt it werom.

<a id="one-warning-for-a-whole-split-run"></a>

#### Ien warskôging foar in hiele split run

**In split slide** ferspriedt de opsommingstekens oer siden, mar it makket se net koarter. In list mei lange, proaza-eftige opsommingstekens lêst noch altyd likefolle *wurden*, *opsommingstekens dy't gemiddeld lang binne*, *in opsommingsteken mei ferskate sinnen* of *djip nestele* op elke side dêr't it op lânt, en de warskôging *foar it lettertype dat ûnder de ûntwerpgrutte krimpt,* reizget ek mei elke side mei. Splitsen ferminderet de tichtheid dy't ûntstiet troch *hoefolle* opsommingstekens in side diele, net de lingte fan 'e opsommingstekens sels - dus, as it allinnich litten wurdt, soe it paniel elk fan dy lingtewarskôgings op elke side fan 'e run werhelje, en it eigen advys fan it paniel opfolgje om te splitsen soe de warskôgings fermannichfâldigje ynstee fan se te wiskjen.

It paniel foldt se dêrom byinoar. In warskôging foar lingte-oandreaune tichtens dy't weromkomt op **twa of mear** siden fan deselde splitrun - itselde soarte kûgeldia, ferbûn as fuortsettings - wurdt **ien kear** neamd foar de hiele run, en de rigel foeget ta dat it *jildt foar alle N dia's fan dizze splitrun*, sadat de ienige yngong net wurdt oansjoen foar in probleem fan ien pagina. Wat fierder splitsen *soe* ferminderje, wurdt op elke pagina litten: in warskôging oer tefolle *kûgels*, en elke **flater** - earnsttichtensflagge (in pagina oer de hurde limyt), om't dêr in oare splitsing noch de juste beweging is en de run noch net klear is. In inkele losse treffer wurdt ek allinnich litten - it foldjen begjint allinich as in warskôging in eigenskip fan 'e run is ynstee fan fan ien pagina.

Dit is allinich wat it paniel *toant*. De miniatuerbadges en de badge-popover lêze de folsleine analyze, sadat elke side mei in ynfolde warskôging noch altyd syn eigen markearring toant; en **Alle problemen oplosse** - en deselde oplossing by it presintearjen - analysearret de presintaasje opnij fanôf it begjin, sadat it side foar side bliuwt hanneljen. It ynfolden fan 'e warskôgings feroaret hoefolle it paniel neamt, net wat de presintaasje befettet.

<a id="a-slide-that-is-dragged-down-by-its-split-run"></a>

#### In slide dy't troch syn splitrun nei ûnderen sleept wurdt

De siden fan in split-run diele **ien** lettergrutte - de grutte fan 'e folste side - sadat in list ferspraat oer ferskate dia's net fan grutte feroaret healwei. Dat is it punt fan in split, mar it hat in mislearringmodus: as ien side yn 'e run folle foller is as de rest, lûkt it elke oare side mei nei ûnderen. In koarte dia mei fiif opsommingstekens kin úteinlik werjûn wurde op 20% fan 'e ûntwerpgrutte, wylst de eigen ynhâld noflik 85% tastean soe, en de gewoane tichtheidskontrôle stil bliuwt, om't de tekst *op dy dia* prima is.

OciDeck rapportearret dit apart. De warskôging komt telâne op 'e dia dy't te lyts werjûn wurdt, neamt de grutte dy't it krijt en de grutte dy't it op himsels hawwe soe, en wiist nei de side dy't ferantwurdlik is. De ien-klik-oplossing " **Nim de folsleine side út 'e run"** makket dy side los: de run wurdt derfoar en dêrnei ôfsnien, sadat de te folle side allinnich stiet en elke oare side weromkomt nei syn eigen grutte. Neat beweecht en neat wurdt gearfoege - allinich de fuortsettingsmarkers feroarje, dus in ienmalige ûngedien meitsjen set it werom.

Omdat dit de iene warskôging is dy't jo net tinke soene om nei te sykjen - de dia op jo skerm sjocht der brutsen út, wylst de eigen tekst goed is - sit de reparaasje ek yn 'e koptekst fan' e bewurker, as in knop ' **Dia reparearje'** neist de **Kwaliteit-** chip. It ferskynt allinich as de dia dy't jo bewurkje nei ûnderen sleept wurdt, en ferdwynt as jo derop drukke; de tooltip befettet de folsleine útlis. Elke oare reparaasje bliuwt yn it kwaliteitspaniel.

Jo hoege net te wachtsjen op de warskôging. De fuortsettingsstatus is in gewoane bewurkerynstelling: opsommingsdia's (ien kolom, twa kolommen, opsommings + ôfbylding) hawwe in **fuortsetting fan 'e foarige** diawiksel, dy't werjûn wurdt as de foargeande dia in rin mei dizze koe foarmje (itselde type, deselde liststyl). It jout oan wat it kostet - de dia dielt ien lettergrutte mei de folste pagina fan 'e rin - sadat jo in pagina bewust kinne gearfoegje of losmeitsje, sûnder te iepenjen. Markdown modus. It wikseljen fan de dia nei in type of liststyl dy't net trochgean kin mei in run, wisket de flagge ynstee fan dat it ûnsichtber efterbliuwt.

Dit bart meast as in side mei de hân markearre is as in fuortsetting Markdown modus, of as ien side fan in besteande split letter fol waard mei ynplakt proaza. De te folle side hâldt syn eigen tichtheidswarskôging en syn eigen reparaasjes ( **Dia splitsen**, **Sinnen splitsen yn opsommingstekens**, **Útlis by notysjes** ) - losmeitsjen fertelt OciDeck de side is gjin ûnderdiel fan 'e list; it makket de side net koarter.

<a id="settings"></a>

#### Ynstellings

Under *Ynstellings → Algemien → Tagonklikens*:

| Ynstelling | Standert | Effekt |
| --- | --- | --- |
| **Warskôgje by eksport** | Op | Freegje om befêstiging foardat jo eksportearje as warskôgings of flaters iepen binne. Ynformative tips telle net mei. |
| **Blokkearje eksport by serieuze kwaliteitsproblemen** | Út | Eksport folslein wegerje wylst der noch in probleem mei de earnst **fan 'e flater** bestiet. Wurket tegearre mei *Warskôgje by eksport* - as it blokkearjen oan is, kinne flaters dochs net oerskreaun wurde mei **Eksport**. |

As *Warskôgje by eksport* út is, wurde kwaliteitsproblemen by de eksport negearre (se binne noch altyd te sjen by it bewurkjen).

<a id="extension-warnings-and-the-consent-log"></a>

### Warskôgings foar útwreiding en it tastimmingslogboek

Skeakelje opsjonele modules yn ûnder **Ynstellings → Útwreidings**. KI, online opslach, gearwurking, oprop, transkripsje, LibrePlan, formulieren en de serveryntegraasjes litte in warskôging oer gegevensynfloed sjen foar aktivearring. It ferklearret har doel en de mooglikheid dat persoanlike gegevens of bedriuwsynformaasje in tsjinst of ûntfanger berikt en dêr opslein bliuwt. Annulearje, Escape of it sluten fan it dialoochfinster lit de útwreiding út. Lokale referinsje- en auteursmodules sûnder dizze gefolgen litte gjin warskôging oer útgeande gegevens sjen. Utskeakeljen fereasket gjin befêstiging.

De warskôging is gjin tastimming foar elke takomstige operaasje: de besteande server-, opname- en AI-taakbefêstigingen binne noch altyd fan tapassing. Sjoch **Ynstellings → Privacy en klassifikaasje → Tastimmingslogboek** om de lêste 200 warskôgingseveneminten te ynspektearjen of te kopiearjen. `shown` betsjut werjûn, `accepted` betsjut ôfpraat, en `declined` omfettet annulearje of slute. Yngongen befetsje in fêste komponintidentifikator, meldingsferzje en UTC-tiid, net dokumintynhâld of akkount-/serverdetails. It applikaasjelogboek ûntfangt ek dizze eveneminten. It weromsette fan ynstellings wisket de tastimmingshistoarje.

*(Tafoege 2026-11-08.)*

<a id="ai-assistance-optional"></a>

## AI-assistinsje (opsjoneel)

OciDeck hat gjin eigen AI en bondelt gjin model. Wat it hat is in **kliïnt**: jo rjochtsje it op in model dat jo útfiere of foar betelje, en in hantsjefol funksjes begjinne konsepten oan te bieden. It is standert útskeakele, it is allinich foar buroblêden, en elke útfier is in *konsept* dat jo akseptearje of bewurkje - nea iets dat de app efter jo rêch tapast.

Fjouwer funksjes brûke it as in backend ienris konfigurearre is: **alt-tekst en automatyske tagging foar ôfbyldings** (sjoch [Tagonklikens](#accessibility) en [ôfbyldingsbibleteek](#image-library) ), **tekst fine** yn 'e ynformaasjefeiligensmodule, en **wurdhulp** yn 'e Procesverbetering-module. Elk wurdt yn in aparte seksje beskreaun; dizze giet oer it yn it foarste plak taheakjen fan in model.

De kliïnt sprekt it OpenAI-kompatible `/v1/chat/completions` triedformaat. Dat is in *formaat*, gjin leveransier: Ollama, LM Studio, llama.cpp, vLLM, LocalAI, Jan en de hosted providers sprekke it allegear, dus **basis-URL + modelnamme** is de hiele modelkeuze. Neat is ynboud, en it útfieren fan it model op jo eigen masine is de standert dy't it ynstellingsskerm suggerearret.

<a id="switching-it-on"></a>

### It oanskeakelje

Twa skeakels, bewust útinoar:

1. **Ynstellings → Útwreidingen (Extensions)** — skeakelje de kaart fan 'e *AI-assistinsjemodule* yn. As de module út is, is der hielendal gjin AI-ljepper.
2. **Ynstellings → AI-assistinsje** — it ljepblêd dat dit iepenet befettet de backend. Kies **AI-backend**; it begjint by **Gjin** (gjin) sels as de module oan is, dus neat kin aktivearre wurde oant jo sels in tier kieze.

It wer útskeakeljen fan 'e module ferberget in backend dy't jo al konfigurearre hawwe **net** - jo kinne altyd weromkomme om it te sjen en te wiskjen.

<a id="running-a-model-on-your-own-machine-ollama"></a>

### In model útfiere op jo eigen masine (Ollama)

Dit is de oanrikkemandearre rûte en dejinge dêr't it ynstellingsskerm nei ferwiist. Ollama tsjinnet in OpenAI-kompatibel einpunt op `127.0.0.1:11434` en hat gjin kaai nedich.

Ynstallearje it (macOS werjûn; d'r binne ynstallearders foar Windows en Linux op [ollama.com](https://ollama.com) ):

```sh
brew install ollama
```

In model ophelje - `gemma3:4b` is in goede earste kar, sawat 3,3 GB op skiif:

```sh
ollama pull gemma3:4b
```

Start de tsjinner, en lit it rinne wylst jo it brûke OciDeck:

```sh
ollama serve
```

Dan, op it ljepblêd **AI-assistinsje**:

- **AI-backend** → *Lokaal (op dit apparaat)*. It kiezen folt de URL foar jo yn.
- **Tsjinner-URL** → `http://127.0.0.1:11434/v1`. Hâld de `/v1`; OciDeck foeget ta `chat/completions` en `models` oan wat jo hjir pleatse. Feroarje allinich de poarte as jo runtime oars is - LM Studio tsjinnet op 1234, in llama.cpp-tsjinner op 8080.
- **Modelnamme** → `gemma3:4b`, of wat der ek mar `ollama list` oanjûn wurdt. De namme moat oerienkomme mei wat it einpunt eins lutsen hat; OciDeck riedt it net.
- **API-sleutel** → leech litte. Ollama freget der net om. (Wêr't in sleutel nedich is, giet dy nei de OS-sleutelhanger, nea nei it ynstellingsbestân.)
- **Ferbiningstest** → dit freget it einpunt om syn modellist. It bewiist it hiele paad - gate, DNS, socket - sûnder ien token te generearjen.
- **Opslaan**. De test allinnich bewarret neat.

In lokaal model is **lokale IPC, net útgong**: de bytes ferlitte de masine noait, dus dizze tier hat de tastimming foar útgeande privacy net nedich - en freget net om.

<a id="choosing-a-model-one-field-for-text-and-vision"></a>

### In model kieze - ien fjild foar tekst en fisy

Der is **ien Modelnaam-fjild foar elke funksje**, sawol tekst as ôfbylding. Dat hat in gefolch dat it wurdich is om te witten foardat jo kieze:

- Wolle jo **alt-tekst of automatyske tagging foar ôfbyldings**? It model moat **multimodaal** wêze. In model mei allinich tekst lit dy knoppen mislearje, om't OciDeck stjoert de ôfbylding as in base64 JPEG yn itselde fersyk.
- Allinnich nei **it finen fan tekst of wurdearringshulp**? Elk tekstmodel is genôch.

`gemma3:4b` beslacht beide en is de feilige standert. Foar presintaasjes mei in soad skermôfbyldings, diagrammen en skende dokuminten, `qwen2.5vl:7b` lêst it se merkber better ten koste fan snelheid. `llama3.2-vision:11b` is de kwaliteitsferheging as jo it ûnthâld derfoar hawwe; `moondream` (~1.5 GB) is de reservekopy op in masine sûnder in GPU. Gjin fan dizze nammen binne hurd kodearre yn OciDeck— de roster ferpleatst, dus it fjild is frije tekst en it einpunt beslút wat jildich is.

Foar it ferstjoeren, OciDeck feroaret de grutte fan 'e ôfbylding en kodearret it opnij as JPEG, sadat in foto fan 12 megapixels gjin fersyk fan 16 MB wurdt. Alt-tekstkonsepten wurde mei opsetsin koart ôfsletten (WCAG 1.1.1 wol in bondige beskriuwing, gjin alinea).

**Wêr't de gewichten weikomme, en ûnder hokker lisinsje.** OciDeck ferstjoert gjin model en hellet gjinien op. `ollama pull` praat mei it eigen register fan 'e runtime - in partij dy't jo beslute te fertrouwen, bûten de app en bûten har tastimmingspoarten. Kontrolearje de lisinsje fan wat jo helje, om't se sterk ferskille en ferskate fan 'e populêre binne net iepen boarne: Ollama sels is MIT, `qwen2.5vl` en `moondream` binne Apache-2.0, wylst de Gemma- en Llama-famyljes ûnder gebrûksbetingsten fan leveransiers falle mei beheiningen deroan ferbûn. Wêr't in strange iepen boarnelisinsje wichtich is, is dat wichtiger as gemak yn 'e kar.

<a id="the-three-backend-tiers"></a>

### De trije eftergrûnlagen

| Tier | Wat it is | Wat it jo kostet |
|---|---|---|
| **Lokaal (op dit apparaat)** | Ollama/LM Studio/llama.cpp op loopback | Neat ferlit de masine. Gjin tastimmingspoarte. |
| **Eigen server (sels host)** | Dyn eigen server op it LAN of VPN | Hat de **Vertroude ynterne server** switch nedich; it adres wurdt dan oplost ûnder de SSRF-beskerming en de socket wurdt deroan fêstmakke. |
| **Cloud (eksterne tsjinst)** | In API fan tredden | Hat de algemiene tastimming foar útgeande privacy ûnder *Privacy en klassifikaasje*  **en** in aparte befêstiging per einpunt mei de namme fan 'e bestimming nedich. Blokkearre op it web. |

De tiers wurde hanthavene foardat der wat ferstjoerd wurdt, net dêrnei. Yn it lokale tier moat de host echt in loopback wêze - `localhost`, `127.0.0.0/8` of `::1`; alles oars wurdt wegere ynstee fan stil promovearre te wurden nei in útgeande oprop. Trochferwizings wurde nea folge, en in te grut antwurd wurdt ôfsnien ynstee fan ynslokt te wurden.

<a id="what-ocideck-does-not-do-mcp"></a>

### Wat OciDeck docht net: MCP

OciDeck **sprekt gjin MCP** - it is noch in MCP-kliïnt noch in MCP-tsjinner, en der is gjin MCP-pakket yn 'e bou. It is in ûntworpen-mar-net-boude faze; sjoch [AI_ASSIST.md §10](design/AI_ASSIST.md).

It is it wurdich om dúdlik te sizzen, om't MCP in ridlike rieden is oer hoe't men in lokaal model taheakje soe, en it is op twa manieren de ferkearde. In MCP-tsjinner **befettet gjin model** - it biedt ark en kontekst, gjin ynferinsje - dus it koe net leverje OciDeck mei ien sels as it boud waard. En it wiist de oare kant út: de mooglikheid yn dat ûntwerp soe in *eksterne* agint (Claude Desktop, Cursor, in IDE) ride litte OciDeck, wêrby't it model folslein bûten de app wennet.

Om in lokaal model ta te foegjen, brûk de backend op dizze side. Dat is de stipe rûte, en de ienige.

<a id="when-the-connection-test-fails"></a>

### As de ferbiningstest mislearret

- **Ongeldige server-URL** — de URL is leech, is net `http`/ `https`, of kin net parse. In bare `127.0.0.1:11434` is in faak foarkommende misser: it skema is ferplicht.
- **Ferbiningsmislukt** op it lokale nivo - meastentiids rint de runtime net ( `ollama serve`), sit op in oare poarte, of is de host gjin loopback-adres. Kontrolearje it bûten. OciDeck earste: `curl http://127.0.0.1:11434/v1/models`.
- **De test slagget, mar in knop "Suggestje" mislearret** - it einpunt is berikber, mar de **Modelnamme** komt net oerien mei in oplutsen model, of it model is allinich tekst en de funksje hat fisy nedich. `ollama list` lit sjen wat jo eins hawwe.
- **Der bart hielendal neat** - kontrolearje dat de module oan is *en* dat de **AI-backend** net noch **Geen** is, en tink derom dat dit allinich foar buroblêden is: de browserbuild toant it ljepblêd mei in útlisrigel en gjin fjilden.

In flater hjir is nea blokkearjen. Elk fjild dat in konsept oanbiedt bliuwt folslein mei de hân bewurkber, en in presintaasje dy't de AI-backend noch nea sjoen hat, is op gjin inkelde manier oars as ien dy't dat wol dien hat.

<a id="information-security-module-pentest-reports"></a>

## Ynformaasjefeiligensmodule (pentestrapporten)

MIAUW/pentest-rapportaazje en de byhearrende rapportsjabloanen binne fuorthelle fan OciDeck CVE-opslach, bulkdownloads en bondele CWE-gegevens binne net mear beskikber. Earder downloade CVE-gegevens wurde by opstarten fuorthelle. Besteande presintaasjebestannen en MIAUW-sydkarren bliuwe lêsber. Dizze workflow heart ta in aparte oplossing.

<a id="management-system-module-iso-progress-reporting"></a>

## Managementsysteemmodule (ISO-foarútgongsrapportaazje)

OciDeck kinne de **foarútgong fan jo eigen managementsysteem** rapportearje tsjin in ISO-standert: ISO/IEC 27001 (ynformaasjefeiligens), ISO 9001 (kwaliteit) of ISO/IEC 42001 (KI). It is rjochte op in periodike rapportaazje oan it bestjoer, it management of in sertifisearringsynstelling - hokker kontrôles wurde ymplementearre, hokker binne noch pland, wa't de eigener is en wat it bewiis is. Alles is offline; neat wurdt downloade.

Lykas de oare opsjonele modules is it **standert útskeakele**. Skeakelje it yn ûnder **Ynstellings → Útwreidingen → Behearsysteem**. As it ynskeakele is, toant it dialoochfinster **Dia tafoegje in ljepblêd** **Behearsysteem** mei **de status Behearsmaatregel**. In presintaasje dy't al sa'n dia befettet, toant it ljepblêd sels as de module útskeakele is, dus it útskeakeljen lit besteand wurk nea efter.

> **Wat is ynpakt, en wat net.** OciDeck ferstjoert allinnich de **yndeks** fan 'e trije noarmen - de klausule-/kontrôlenûmers mei harren koarte kanonike titels. ISO-noarmen binne auteursrjochtlik beskerme en wurde ferkocht troch ISO/NEN, dus de **tekst fan 'e normative eask is bewust net opnommen**; om in eask te lêzen, keapje de standert. De bondele yndeks beslacht ISO/IEC 27001:2022 (de 93 Annex A-kontrôles yn fjouwer tema's), ISO 9001:2015 (klausules 4–10, gjin Annex A) en ISO/IEC 42001:2023 (de 38 Annex A-kontrôles). Sjoch [`docs/LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md).

<a id="loading-the-controls-of-a-standard"></a>

### De kontrôles fan in standert laden

Foegje in slide **mei de status fan Beheersmaatregel** ta en jou it in koptekst (de seksje dy't it beslacht, bygelyks *ISO 27001 · Annex A — Organisatorysk (A.5)* ). Ynstee fan 93 kontrôle-ID's mei de hân te typen, druk op **Beheersmaatregels laden…**: kies in standert, dan **Alle seksjes** (alle seksjes) of ien seksje (bygelyks *A.5 · Organisaasjekontrôles* ). OciDeck foeget elke kontrôle ta fan 'e bondele yndeks waans id net al op 'e dia stiet - besteande rigen wurde nea oanrekke, en in inkele lege startrige wurdt ferfongen, sadat in nije dia skjin follet. Elke tafoege rige komt oan mei syn id en kanonike titel ynfold en syn status op *net begûn*, sadat jo der trochhinne wurkje kinne. Jo kinne ek rigen mei de hân tafoegje, fuortsmite en opnij oarderje.

<a id="filling-in-the-status"></a>

### De status ynfolje

Elke kontrôlerige hat in **status**, in opsjonele **ferfaldatum**, in **eigener**, in **doeldatum** of -perioade, in **bewiisreferinsje** en in frije **notysje**:

- **Status** is ien fan *Niet gestart* (net begûn), *Gepland* (pland), *Deels* (diel), *Geïmplementeerd* (implementearre) of *Niet fan tapassing* (net fan tapassing). Kies *Niet van toepassing* foar in kontrôle jo útslute - in Statement-of-Applicability útsluting - en set de reden yn 'e notysje.
- **Nivo (folwoeksenheid)** is opsjoneel, 0–5; *Niet gescoord* (0) betsjut dat noch nimmen it beoardiele hat. It is in twadde, finer sicht - it foarútgongssifer telt status, nea folwoeksenheid.
- **Eigner**, **doelwyt** en **bewiis** binne frije tekst en meie leech litten wurde.

Op skiif is de slide in gewoane Markdown tabel mei stabile Ingelske statuswurden ( `NotStarted`/ `Planned`/ `Partial`/ `Implemented`/ `NotApplicable`), sadat in rapport rûn en rûn giet, nettsjinsteande de ynterfacetaal, en iepenet en rendert by elke ynstallaasje - it bestân is de boarne fan 'e wierheid. De foarbyld lit in **foarútgongbalke** sjen: it oandiel kontrôles dy't ymplementearre binne, fan dyjingen dy't *fan tapassing* binne (net-tapasselike kontrôles wurde bûten de som weilitten, dus it útsluten fan in kontrôle flatteart of ûntkracht it sifer noait).

<a id="generating-a-progress-overview"></a>

### In foarútgongsoversjoch generearje

**Genereer voortgangsoverzicht** rôlet elke slide mei de status fan 'e Beheersmaatregel' yn 'e presintaasje op en tekent **twa** ôflaatte slides. De earste is de **oersjochtabel** ("Voortgang managementsysteem"): ien rige per seksje mei syn jildende oantal, ymplementearre oantal en persintaazje, plus in totaalrige. De twadde is in **burn-up-diagram** ("Voortgang per seksje"): in horizontale stapelde balke per seksje, de lingte dêrfan is de jildende kontrôles fan 'e seksje, ferdield yn it diel dat ymplementearre is (grien) en it diel dat noch dien wurde moat (griis), sadat jo yn ien eachopslach sjogge hoe fier elke seksje opbrând is nei klear. Net-tapasselike kontrôles binne al bûten de jildende basis, dus in seksje dy't folslein bûten it berik falt, toant in lege balke ynstee fan in misliedend folle.

Beide binne **ôflaat** fan 'e detaildia's - generearje se nei in feroaring en se bliuwe konsekwint; der is gjin twadde figuer dy't kin ferskowe. It opnij útfieren fan 'e aksje ferfarsket de besteande tabel en grafyk op har plak ynstee fan in twadde kopy ta te foegjen (de grafyk wurdt oerienkommen op syn eigen titel, "Voortgang per seksje"). As der noch gjin kontrôlestatusdia's binne, fertelt it jo dat ynstee fan lege dia's te skriuwen. De burn-up is in **momintopname** fan 'e presintaasje sa't dy der no foar stiet, gjin trend oer tiid; in ferliking mei in eardere resinsjeperioade is ûnderdiel fan it perioade-/trendwurk dat noch net boud is (sjoch hjirûnder).

<a id="generating-a-management-review-clause-9-3"></a>

### In managementbeoardieling generearje (klausule 9.3)

**Genereer managementreview (9.3)** foeget in sjabloan mei twa dia's ta foar de ISO-managementreview, foarôf ynfold mei de aktuele foarútgong. De earste dia is de **ynfier** nei klausule 9.3.2 (status fan eardere aksjes, feroarings yn 'e kontekst fan' e organisaasje en yn 'e belanghawwenden, prestaasjes en effektiviteit - mei it persintaazje ymplementearre en it oantal ymplementearre fan tapassing ynfold - foldwaande boarnen, effektiviteit tsjin risiko's en kânsen, en kânsen foar ferbettering). De twadde is de **útfier** nei klausule 9.3.3 (besluten oer trochgeande ferbettering, oer feroarings oan it managementsysteem, en oer de nedige boarnen).

Dit binne gewoane bewurkbere dia's (fergees Markdown), gjin beskoattele formulier, dus skriuwst dyn besluten, aksjes en eigners der direkt yn. It opnij útfieren fan de aksje foeget **gjin** twadde kopy ta: in ûnsichtbere marker op 'e earste slide beskermet dyn antwurden, en OciDeck fertelt jo dat in resinsje al oanwêzich is ynstee fan it te oerskriuwen. As jo in nije sjabloan wolle, wiskje dan earst de besteande resinsjedia's.

> **Noch net boud.** Perioade/trendmetadata - hokker perioade in presintaasje rapportearret, en de foarútgong fergeliket mei de foargeande perioade - stiet op 'e roadmap mar is noch net yn 'e app; sjoch [`docs/design/ISO_MANAGEMENTSYSTEEM.md`](design/ISO_MANAGEMENTSYSTEEM.md). OciDeck rapportearret foarútgong - it makket gjin sertifikaasje- of konformiteitsclaim en is gjin ferfanging foar in auditor.

<a id="elearning-module-course-material"></a>

## eLearning-module (kursusmateriaal)

*(Tafoege 2026-09-06, #1999.)*

De eLearning-module foeget diatypen ta foar kursusmateriaal: in **leardoel**, in **modulekoptekst**, in **feedbackdia** en in **gearfetting fan in beoardieling**. Tegearre mei de trije soarten fragen dy't beskreaun binne ûnder [Fraachdia's](#question-slides) kinne jo in les skriuwe yn itselde bestân as alles oars - gewoane Marp. Markdown en gjin aparte auteurstool. Auteurswurk bliuwt lokaal; de opsjonele eLearning-yntegraasje dy't hjirûnder beskreaun wurdt, is it aparte ôfspiel- en foarútgongskanaal.

Lykas de oare opsjonele modules is it **standert útskeakele**. Skeakelje it yn ûnder **Ynstellings → Útwreidingen (Extensions) → eLearning**. It **dialoochfinster Dia tafoegje** lit dan in **eLearning-** ljepper sjen mei de fjouwer typen; in presintaasje dy't al ien fan dizze befettet, lit it ljepper sjen sels as de module útskeakele is, dus it útskeakeljen lit besteand wurk nea yn 'e steek.

> **Lês dit foardat jo der wurk yn stekke.** De module is jong, en wat mist is de ôfspielkant. Neat skoart in antwurd, telt pogingen of set de feedback dy't jo typt hawwe op it skerm, en de trije nije fraachsoarten hawwe gjin oerflak wêrop in sjogger antwurdzje kin. Wat skreaun is, is goed skreaun: de diatypen hinne en wer, lichem en al. In kenniskontrôle is gjin type op himsels - it is in gewoane **fraachslide**, mei alles wat in fraachslide dwaan kin, en de paragrafen hjirûnder sizze per ûnderdiel wat wol en net wurket. It ûntwerp efter de module, ynklusyf wat bewust bûten it berik falt, is [`docs/design/ELEARNING_MODEL.md`](design/ELEARNING_MODEL.md). *(Op 'e nij skreaun 2026-09-06: dit warskôge dat de lichem fan dizze dia's ferlern gie by it opnij iepenjen, en dat in apart **kenniskontrôle** -diatype net as in kwis rûn. Beide wiene wier doe't se skreaun waarden; it lichemsferlies is reparearre en it type is weromlutsen yn it foardiel fan 'e fraachslide dy't it altyd wie.)*

<a id="the-four-slide-types"></a>

### De fjouwer slidetypen

- **Leardoel (leardoel)** - wat de learling dwaan moat kinne. Gewoan Markdown; de redakteur is de frije-Markdown redakteur.
- **Module** - in haadstik- of modulekoptekst, om struktuer tusken doelen en fragen oan te jaan. It is in koptekstdia, dus it wurdt werjûn as in seksjeskieder. Ouder/bern-relaasjes tusken modules binne ûnderdiel fan it ûntwerp, mar wurde net boud; in moduledia is hjoed-de-dei in koptekst en neat mear.
- **Feedback** - de útlis nei in fraach: hokker antwurd wie goed en wêrom, of in ferwizing nei fierder materiaal. Gewoan Markdown.
- **Gearfetting fan beoardieling (assessment)** - in lêsbere gearfetting fan in toets: hoefolle fragen, de maksimale skoare, it slagingspunt. Jo skriuwe it sels as Markdown; it is bewust in beskriuwing fan 'e testdefinysje en nea in resultaat fan in learling.

Elk fan 'e fjouwer hat syn eigen `_class` token yn it bestân ( `objective`, `module`, `feedback`, `assessment-summary`), sadat it **type** opnij iepenet as wat it wie, yn OciDeck en yn elk oar Marp-ark dat ûnbekende klassen mei rêst lit. Harren lichem is gewoan Markdown en komt ûnferoare werom, krekt as in **fergese Markdown** slide's docht; alle fjouwer diele de frije-Markdown foarbyld en eksportearje op deselde wize.

> **In kenniskontrôle is in fraachslide.** Der is gjin apart slidetype foar ien: set in **fraachslide** dêr't de kontrôle heart en kies it type dat jo wolle. Dat is gjin fluchtoets, mar it punt - elke funksje dy't oan it fraachtype hinget (de tekene rûnde, de ôftelling, de regel *foar opnij besykje*, de presintaasje fêsthâlde oant it antwurd goed is) wurket dan, en in eigen type hie gjinien fan dizze. In presintaasje dêr't in ûntwikkelingsbuild mei skreaun hat, `_class: kennischeck` iepenet noch altyd: it token wurdt lêzen as `question` en it blok derûnder bliuwt ûnferoare. *(Ferklearre 2026-09-06; it type bestie foar in part fan dy dei.)*

> **Harren lichem is feilich, en wie dat net altyd.** Wylst dizze fjouwer typen boud waarden, waard harren tekst korrekt nei it bestân skreaun en doe net weromlêzen: in koptekst weromjûn as de titel fan 'e dia, opsommingstekens kamen telâne yn in fjild dat harren bewurker net toant, in gewoane alinea waard weilitten, en de folgjende opslach skreau dat ferlies nei skiif. Skriuwen en lêzen beslute no oer ien dielde regel, sadat de lichem fan in leardoel oerlibet lykas de lichem fan in frije ... Markdown slide. Gjin útbrochte ferzje fan OciDeck ea dizze diatypen hân, dus gjin presintaasje fan jo kin dy skea drage; de notysje bliuwt om't dizze hantlieding it tsjinoerstelde sei oant de oplossing kaam. *(Korrizjearre 2026-09-06.)*

<a id="no-learner-results-by-design"></a>

### Gjin learlingresultaten, troch ûntwerp

De OciDeck **bestânsformaat** bewarret kursusynhâld en testregels - it antwurdmodel, skoare, feedback, timing, pogingregels, slagingsscore en kursusstruktuer. It bewarret **gjin learlingresultaten**: net wa't wat antwurde hat, net pogingen, net persoanlike foarútgong, net behearsking, gjin ûnderbrekkende gegevens. De opsjonele eLearning-sesje hjirûnder bliuwt bûten it bestân en stjoert allinich de eksplisyt neamde foarútgongsfjilden. Dit is gjin gat dat wachtet om ynfold te wurden yn 'e besteande fjilden: it formaat reservearret bewust gjin kaaien derfoar, om't in kaai waans betsjutting "resultaten geane hjir letter" is, letter fan betsjutting feroaret - wat it bestânsformaatkontrakt ferbiedt - of botst mei wat in oare build dêr al skreaun hat. As in resultatenlaach ea boud wurdt, krijt it nije kaaien yn in nij bestân.

<a id="following-a-course-through-elearning"></a>

### In kursus folgje fia eLearning

De eLearning-útwreiding is standert útskeakele. Skeakelje it yn ûnder **Ynstellings → Útwreidingen → eLearning**, en konfigurearje dan it HTTPS-adres dat troch jo organisaasje levere is ûnder **Yntegraasjes → eLearning**. As de útwreiding útskeakele is, bliuwe **Oanmelde**, **Myn kursussen** en elke ferbiningswarskôging bûten it wolkomskerm; opsleine serverynstellingen wurde bewarre. Meld jo oan yn 'e systeembrowser. Jo hoege dat mar ien kear te dwaan op in apparaat. OciDeck bliuwt oanmeld: it hâldt in rotearjende ferfarskingstoken yn 'e kaaisleutel fan it bestjoeringssysteem en meldt jo opnij oan by de folgjende start sûnder de browser te iepenjen. Dat is standert oan. Skeakelje **Ynlogd bliuwt op dit apparaat** út ûnder **Yntegraasjes → eLearning** en de token bestiet allinich foar de hjoeddeiske app-sesje; **Útlogge** ferwideret it op elk momint. Hoe lang in ûnthâlden oanmelding jildich bliuwt, wurdt bepaald troch de server fan jo organisaasje; as it ienris ferrûn is, OciDeck freget jo gewoan om opnij oan te melden. Op in kompjûter dy't ferskate minsken diele ûnder ien brûkersaccount, ûntselektearje de opsje of meld jo ôf as jo klear binne: wa't dat akkount as folgjende brûkt, iepenet OciDeck al oanmeld as jo. De browser-build kin dizze ynloggegevens net feilich opslaan en biedt dêrom gjin eLearning-oanmelding.

Guon organisaasjes fereaskje in resinte of sterkere oanmelding foardat jo har kursussen brûke kinne. As dat bart OciDeck iepenet de systeembrowser nochris, freget om wat de organisaasje nedich hat, en giet dan troch mei wat jo diene. Meld jo oan mei itselde akkount: as de browser immen oars oanmeldt, OciDeck wegeret dat en hâldt jo eigen sesje. In browser iepenet nea foar wurk dat jo net sels begûn binne, lykas it ferstjoeren fan foarútgong op 'e eftergrûn, it laden fan ôfbyldings, it sluten fan in les of it ôfmelden. As de nije oanmelding noch altyd net oan 'e eask foldocht, krije jo it gewoane flaterberjocht fan 'e werjefte ynstee fan in lus.

Tidens in oanmeldpoging, OciDeck besiket earst it konfigurearre adres en dan deselde server op elke bekende OciServe poarte: 8443, 1428, 8080 en de standert HTTPS-poarte 443. It bewarret de wurkjende URL. In badge ' **Gjin ferbining ' ferskynt allinich neist** **Oanmelde** of **Myn kursussen** as gjin fan dy adressen reagearret. De knop bliuwt beskikber foar opnij besykjen, en it berjocht derûnder jout ek de herstelaksje oan. In sesjeherstelflater wylst de server berikber is, krijt dizze badge net. De badge sels docht gjin periodike netwurkoanfragen.

Pas nei't `/me` jo jo akkount en aktive lidmaatskip fan 'e organisaasje befêstige hawwe, ferskynt **Myn kursus** ûnderoan it **Nije ljepblêd**. It iepenet jo learomjouwing, dêr't jo in kursus selektearje kinne en it oantal lessen, de foltôgingsstatus, de foarútgong en de totale werjûne tiid sjen kinne. De selektearre kursus toant de folgjende les: **Start** begjint it, **Trochgean** hervat it by it lêste stabile dia-anker, en in foltôge kursus kin opnij begûn wurde fanôf de earste les. Nei it foltôgjen fan in les kin it foltôgingsskerm jo werombringe nei **Myn kursus**. Dizze pakketten kinne allinich spile wurde yn OciDeck: bewurkjen en opslaan binne net beskikber. Dit is in brûkberheidsbelied, gjin kopybeskerming; skermôfbylding bliuwt mooglik.

Elke iepene les makket in nije koarte serversesje. OciServe fersiferet it pakket fan dy sesje `.ocideck` mei AES-256; OciDeck ferifiearret en ûntsiferet it allinich yn it ûnthâld. It beëinigjen fan 'e les ferwideret de presintaasje en syn yn-ûnthâld-aktiva foarôfgeand oan OciDeck slút de serversesje. Om de les opnij te besjen, iepenje it opnij fanút it kursussysteem; dat makket nije fersifere tekst en in nije kaai.

**Myn eksamen** iepenet de aparte formele eksamenkliïnt. In eksamen kin pas begjinne nei't in eksaminator syn serversesje frijjûn hat. OciDeck lit ien persoanlike fraach tagelyk sjen en krijt nea de krektens of in antwurdsleutel. Antwurden binne keppele oan in koarte serverútdaging en revisy, en de definitive ynstjoering freget om befêstiging. OciDeck kin net fêststelle wa't efter it toetseboerd sit. De eksamenynstelling moat minsklik tafersjoch organisearje as dy garânsje fereaske is. Yndividuele fraachseleksje en -folchoarder ferminderje de wearde fan it sjen nei it skerm fan in oare dielnimmer, mar ferfange gjin tafersjoch. As de ynstelling it eksamen in ôfbylding jûn hat, ferskynt dy neist it eksamen yn 'e list, sadat jo it werkenne kinne; sûnder ien, OciDeck lit in ikoan sjen.

<a id="your-personal-learning-progress"></a>

### Dyn persoanlike learfoarútgong

Selektearje fanút **Myn kursussen** **Myn foargong** yn 'e sydbalke of klik op jo profyl. Yn in smel finster iepenet jo profylôfbylding yn 'e koptekst deselde werjefte. Jo profyl toant jo namme, e-mailadres en aktive organisaasjes, ynklusyf wannear't der noch gjin kursussen beskikber binne. It toant ek fjouwer persoanlike yndikatoaren: foltôge kursussen, foltôge lessen, de totale tiid dat dia's werjûn waarden, en de datum fan jo meast resinte aktiviteit. Dêrûnder toant in staafdiagram it foltôgingspersintaazje foar maksimaal de earste acht kursussen, folge troch maksimaal fiif koartlyn besjoene lessen, de nijste earst.

Elke kursuskaart lit syn status, persintaazje en oantal foltôge lessen sjen. De leslist lit sjen oft elke les nij, yn útfiering of foltôge is, tegearre mei de werjûne tiid. Selektearje in kursuskaart om werom te gean nei **Myn kursus** mei dy selektearre kursus.

De werjûne tiid is gewoan de tiid op 'e muorreklok dat in dia op it skerm wie. It is gjin bewiis fan oandacht, aktive stúdzjetiid, learen of behearsking.

<a id="viewing-the-personal-data-registered-by-elearning"></a>

### De persoanlike gegevens besjen dy't registrearre binne troch eLearning

Selektearje út **Mijn cursussen** **Mijn gegevens** yn de sydbalke. Iepenje yn in smel finster earst **Mijn voortgang** en selektearje dan **Bekijk mijn gegevens**. OciDeck hellet in aktueel oersjoch op foar de selektearre organisaasje. Bekende serverkategoryen wurde sammele ûnder begryplike ûnderwerpen, lykas profyl en organisaasje, kursussen en dielname, resultaten en bewiis, privacy en tagong, en oanmelde en feiligens. De kategoryen en har records bliuwe sluten oant jo se iepenje; lange listen ferskine yn batches fan 50 records. Lege kategoryen wurde standert ferburgen om it oersjoch nuttich te hâlden. As der ien binne, selektearje **Toan lege ûnderdielen** om se ek te ynspektearjen.

Bekende kategoryen hawwe in gewoane namme en in koarte beskriuwing fan it soarte ynformaasje dat se befetsje. Bekende fjildnammen, datums, ja/nee-wearden, kontrôletermen en erkende kodearre wearden wurde werjûn as lêsbere labels en wearden. In `null` wearde wurdt neutraal werjûn as **Niet opgenomen in dit overzicht**: it seit net oft de ynformaasje ôfwêzich, net beskikber of oars net registrearre is. Iepenje **Begrippen útlein** foar de betsjutting fan in kategory, in registraasje en in ID, en foar in útlis fan 'e werjûne datums en technyske nammen. As in ferzje 2-tsjinner mei opsetsin in wearde achterhâldt om't it ek in oare persoan oanbelanget, OciDeck lit dy reden sjen neist it krekte fjild ynstee fan de wearde te presintearjen as normaal ûntbrekkend. Aldere servers wurde noch stipe, mar kinne dat ûnderskied net leverje. *(Bywurke 2026-09-24.)*

Nestele objekten en listen wurde werjûn as labelde fjilden en nûmere dielen ynstee fan as in JSON-blok. De generike werjouwer toant noch altyd kategoryen en fjilden dy't troch in nijere server yntrodusearre binne ynstee fan se stilswijend wei te litten. Foar in ûnbekend fjild toant it sawol in lêsber label as de orizjinele technyske namme, sadat de wearde begryplik genôch bliuwt om sels foarôfgeand oan it besprekken mei de organisaasje te besprekken. OciDeck wit dat serverfjild.

Brûk **Sykje yn jo gegevens** om it oersjoch te filterjen. Sykje komt oerien mei lêsbere labels, orizjinele technyske nammen en wearden, ynklusyf wearden dy't yn in objekt of list nestele binne. In oerienkomst yn in kategorynamme of beskriuwing hâldt dy hiele kategory; in oerienkomst binnen in record hâldt de oerienkommende records. Oerienkommende kategoryen iepenje automatysk, sadat it resultaat direkt sichtber is. De resultaattelling rapportearret kategoryen, net yndividuele fjilden of records. Meitsje it sykfjild skjin om it folsleine oersjoch te herstellen. Filterjen bart lokaal oer de al ophelle kopy: OciDeck stjoert de syktekst net nei de eLearning-tsjinner.

Dit oersjoch wurdt allinich hâlden as it dialoochfinster **Mijn cursussen** iepen is. OciDeck bewarret it net automatysk of pleatst it op it klamboerd. It sluten fan it dialoochfinster makket de ophelle kopy frij; as jo letter **Myn gegevens** iepenje, wurdt it opnij ophelle.

De kategory **Ynsette en wizigingen** lit sjen wannear't gegevens fan jo learlingrecord besjoen of feroare binne, hokker ûnderdiel en doel it wiene, en hokker organisaasjerol deryn hannele hat. De server hâldt it ûnderlizzende akkount yntern traceerber foar ûndersyk, mar makket net automatysk de namme fan in meiwurker bekend: de organisaasje moat earst de rjochten fan beide minsken ôfweagje. Jo eigen tagong wurdt dúdlik ûnderskieden fan tagong fan meiwurkers. It oersjoch jout ek oan sûnt wannear't dizze opname beskikber is; eardere tagong kin net achterôf rekonstruearre wurde.

It oersjoch is in manier om de levere wearden te ynspektearjen, net in folsleine GDPR-tagongsreaksje. It stelt net fêst dat de server alle persoanlike gegevens levere hat of oan elke tagongseasken foldocht. Freegje de selektearre organisaasje oer ferwurkingsdoelen, ûntfangers, boarnen, bewarperioaden, fierdere kontrôle fan 'e persoan dy't hannele hat, en jo oare privacyrjochten.

In les kin in seleksje wêze út in gruttere presintaasje. OciDeck brûkt deselde duorsume **oerslaanmarkeringen** as gewoane presintaasje: oersleine dia's bliuwe yn it skreaune formaat Markdown, mar wurde net werjûn en binne gjin jildige posysjes foar kursusfoarútgong. De oerbleaune dia's, yn har presintaasjefolchoarder, binne de les.

As jo it ôfspyljen ferlitte of ôfmeitsje, OciDeck stjoert ien snapshot mei de lêste dia, foltôging en werjûne millisekonden per dia. It stjoert gjin antwurden, skoares, notysjes of kursusynhâld as foarútgong. "Werjûn" betsjut tiid op 'e muorreklok op it skerm en is gjin bewiis fan oandacht of learen. As de server tydlik net beskikber is, bliuwe maksimaal 100 útsteande snapshots yn 'e OS-kaaisleutelhanger en wurde opnij besocht nei de folgjende autentisearre ferbining. Útlogge ferwideret it ferfarskingstoken, mar bewarret útsteande foarútgong. It feroarjen fan server wurdt wegere wylst de foarútgong noch wachtet; allinich de folsleine reset fan lokale gegevens ferwideret bewust de wachtrige.

<a id="joining-through-an-invitation"></a>

### Meidwaan fia in útnoeging

In organisaasje kin jo in útnoegingsnûmer en in ienmalige koade jaan ynstee fan jo te freegjen om earst in akkount oan te meitsjen. Kies ûnder **Yntegraasjes → eLearning** **Útnoeging brûke** en fier beide yn. OciDeck lit sjen foar wa't de útnoeging is foardat der wat oanmakke wurdt. As jo noch gjin akkount hawwe, registrearje jo jo mei it útnoege e-mailadres, jo namme en in wachtwurd dat jo sels kieze; OciDeck dan meldt jo jo oan. As jo al oanmeld binne, keppelet akseptearjen de organisaasje oan jo besteande akkount -OciDeck kin de browser noch freegje om te befestigjen dat jo it echt binne. In ferkearde of ferrûne kombinaasje produseart ien generyk berjocht, sadat de rûte net brûkt wurde kin om út te finen oft in adres bestiet.

<a id="bookings-and-your-calendar"></a>

### Boekingen en jo kalinder

**Myn ynskriuwingen** list de sesjes dy't jo boekt hawwe - kommende, oanbeane en ferline - en lit jo in oanbean plak befêstigje of wegerje. De **Agenda koppelen** -kaart makket in persoanlike kalinderlink: plak it ien kear yn jo eigen kalinder-app en jo sesjes ferskine dêr en bliuwe op 'e hichte fan feroarings en annulearrings. De link wurdt presys ien kear werjûn; elkenien dy't him reservearret kin jo ôfspraken lêze, dus diel him net. **Nije link** rotearret de link (de âlde hâldt direkt op mei wurkjen) en **Intrekken** beëiniget it abonnemint folslein. OciDeck bewarret allinnich de ferfaldatum op jo apparaat - de keppeling sels wurdt nea opslein - en herinnert jo deroan om te fernijen foardat it ferrint.

<a id="badges-evidence-and-certificates"></a>

### Badges, bewiis en sertifikaten

**Myn bewiis** lit de badges sjen dy't jo organisaasje útjûn hat, elk mei syn jildigensdatum. Under in badge listet **Noch nedich foar dizze badge** de easken dy't noch iepen binne - bygelyks in bewiisstik, in kursus of in slagge eksamen - en in knop **Oanleverje** neist in bewiiseask iepenet it yntsjinningsdialoochfinster mei dat bewiistype al selektearre.

Under de badges sitte jo uploads en de bewiisstikken dy't jo yntsjinne hawwe foar resinsje: wylst in upload noch yn firusscan-karantêne is, is it noch gjin bewiis, en in item lit syn resinsjestatus sjen fan *yngediend* oant *akseptearre* of *ôfwezen*. In item dat noch net beoardiele is, kin ynlutsen wurde. **Sertifikaten** listet de sertifikaten dy't de organisaasje útjûn hat; **Sjoch** iepenet de PDF yn 'e allinich-lêzen werjouwer en **Bewarje** bewarret in kopy op jo skiif.

Under **Eksterne portefeuille** kinne jo ynloggegevens ymportearje dy't jo al earne oars hawwe: plak de iepenbiere ferifikaasjekeppeling of kies in ynloggegevensbestân, kies hokker fan 'e fûne ynloggegevens jo diele wolle - neat dat jo net selektearre litte, ferlit de ymport - en **Diel as bewiis** yntsjinnet se as bewiis fan it type dat jo kieze.

<a id="profile-photo"></a>

### Profylfoto

Dyn eLearning-profyl lit in foto sjen as jo ien ynstelle. Kies yn 'e profylwerjefte **Profielfoto wijzigen** om in PNG-, JPEG- of WebP-ôfbylding oant 5 MB te kiezen, of **Profielfoto fuorthelje** om it te ferwiderjen; de organisaasje en oare dielnimmers sjogge dan gjin foto op dyn akkount.

<a id="organisation-themes"></a>

### Organisaasjetema's

As jo organisaasje presintaasjetema's publisearret, krijt de temakiezer yn 'e stylynstellingen in knop **'Tema's fan 'e organisaasje'**. It listet wat de organisaasje dielt; as jo ien oannimme, kopiearret it definysje dêrfan nei jo eigen stylprofilen, en as jo dy beheare kinne, kinne jo ek in lokaal stylprofyl werom publisearje nei de organisaasje. Twa minsken dy't itselde tema bewurkje wurde ûntdutsen: OciDeck freget dan oft de serverferzje oerskreaun wurde moat of oannommen wurde moat ynstee fan de oare bewurking stilswijend te ferneatigjen.

<a id="importing-scorm-qti-xapi-cmi5-aicc-and-olx"></a>

### SCORM, QTI, xAPI/cmi5, AICC en OLX ymportearje

OciDeck kin de struktuer fan in eLearning-pakket lêze: SCORM en IMS Content Packaging, QTI 2.x/3.x, cmi5 en xAPI-aktiviteitsmetadata, AICC-kursusstrukturen en OLX (Open edX). Erkenning is troch wat der **yn** it pakket sit ynstee fan troch syn útwreiding - an `imsmanifest.xml`, in QTI-nammeromte, a `cmi5.xml`, a `course.xml` mei de OLX-nammeromte, of de AICC `.crs`/ `.au`/ `.cst`/ `.des` bestannen - en in losse xAPI JSON of QTI XML wurdt ek erkend. Alles bart op jo masine; OciDeck is gjin LRS en stjoert gjin xAPI-ferklearrings earne hinne.

Wat oerkomt is **struktuer en titels**: de organisaasjes en items fan in manifest, de beoardielingsitems fan in QTI-bestân, de AU's fan in cmi5-kursus, de lesienheden fan in `.au`, de sekwinsjele eleminten fan in `course.xml`. Ien dia per elemint, en foar in QTI-item ek syn identifier en de tekst fan syn prompt. Wat net **oerkomt** is de rest fan 'e ynhâld - de HTML fan in SCORM-item, de lichem fan in OLX-ienheid, en foar in fraach syn **antwurdopsjes en syn antwurdsleutel**. Dy wurde net konvertearre en se wurde ek nergens opslein, sels net út it sicht: de ymportearre dia hat in sichtbere plakhâlderline dy't oanjout dat de ynhâld net folslein konvertearre is en jo freget om de fraach en de antwurden mei de hân ta te foegjen. In ymportearre QTI-item is in tekstdia, gjin fraachdia, en as jo it orizjineel letter nedich binne, moatte jo it pakket bewarje. Better in dia dy't seit dat it net foltôge is as ien dy't der klear útsjocht en leech is.

> **Der is noch gjin manier om dizze ymport fanút de ynterface te begjinnen.** De triemkiezer efter **... → Presintaasjes ymportearje…** biedt noch altyd allinich `.pptx`, `.odp` en `.key`, en it slepen fan in pakket nei it finster giet troch deselde list. De lêzers binne yn 'e bou en testen, mar se kinne net berikt wurde fanút in menu, dus dizze alinea beskriuwt in mooglikheid ynstee fan in workflow. *(Ferklearre 2026-09-06, #1992–#1997.)*

<a id="the-assessment-definition-beside-the-file"></a>

### De beoardielingsdefinysje neist it bestân

In test as gehiel - syn seksjes, slagingsscore, tiidsgrinzen, navigaasjemodus, foltôgingsregel, plus tagonklikheidsmetadata oerdroegen fan QTI - is gjin eigenskip fan ien dia, dus it heart neist de ynstee `.md` fan dêryn, yn in sydkar mei de namme `<name>.elearning.json` (deselde opset as inketannotaasjes en brûkersnotysjes). It model foar dat bestân bestiet, rûnreizen, en hâldt al de regel dy't elke oare sydkar hâldt: in bestân fan in nijere OciDeck as dy fan jo wurdt hielendal wegere ynstee fan foar in part te lêzen, en kaaien dy't jo build net werkenne wurde sûnder oanreitsjen trochfierd ynstee fan falle litten te wurden. **De app skriuwt of lêst it bestân noch net**. Oant dat wol sa is, is in gearfettingsslide fan in beoardieling wat jo mei de hân skriuwe, en de sydspan is in foarm dy't wachtet op de koade dy't it bewarret. *(Ferklearre 2026-09-06, #2006–#2007; de ferzjeregel waard deselde dei tafoege, nei't dizze alinea oanjûn hie dat it tasein en net boud wie.)*

<a id="libreplan-connector-optional"></a>

## LibrePlan ferbining (opsjoneel)

De LibrePlan connector is in opsjonele module dy't in snapshot fan in projekt út in [LibrePlan](https://www.libreplan.dev/) foarbyld en feroaret it yn OciDeck dia's. It is **allinnich-lêzen**: de ferbining hellet allinich (HTTP GET) op en skriuwt noait wat werom nei LibrePlan Lykas de oare opsjonele modules is it **standert útskeakele**, en it is allinich beskikber yn 'e buroblêdferzje - op 'e webbuild wurdt dat yn it ljepblêd útlein en neat oanbean, om't de ferbining syn wachtwurd yn 'e kaaisleutel fan it bestjoeringssysteem bewarret, dy't de browserbuild net feilich brûke kin. *(Tafoege 2026-08-07.)*

<a id="enabling-and-configuring"></a>

### Ynskeakelje en konfigurearje

Skeakelje it yn ûnder **Ynstellings → Útwreidingen (Extensions)** mei de **LibrePlan-ferbiningsskeakel**. As it ienris ynskeakele is, in **LibrePlan-ferbiningsljepper** ferskynt yn 'e ynstellingssydbalke. Op dat ljepper folje jo yn:

- de **URL fan 'e server** fan' e LibrePlan foarbyld (bygelyks `https://libreplan.example.org/libreplan/`);
- in **brûkersnamme** en **wachtwurd**. It wachtwurd wurdt opslein yn 'e kaaisleutel fan jo bestjoeringssysteem, ynfierd op 'e URL en brûkersnamme fan' e server - nea yn 'e presintaasje en nea yn' e foarkarren fan 'e app.

**Foar in server op jo eigen netwurk kinne jo de fertroude ynterne server** (fertroude ynterne server) ynskeakelje . Dat makket gewoane HTTP mooglik en lit priveeadressen troch NetGuard, wat OciDeck oars wegeret; as it útskeakele is HTTPS fereaske. Druk op **Ferbining testen** (testferbining) om de ynstellings te kontrolearjen - it docht ien lêzing tsjin de server en rapportearret sukses of de reden foar it mislearjen.

<a id="importing"></a>

### Ymportearjen

Druk **ymportearje út LibrePlan** op de LibrePlan tab. In dialoochfinster lit jo oankrúsje hokker dia's jo produsearje wolle; allegear binne standert oan:

- **Gantt-planning** - it projektplan mei datums, ôfhinklikheden en mylpeallen.
- **WBS** - de wurkferdielingsstruktuer as in hiërargyske beam.
- **Projektstatus** - in cockpit mei in foarútgongsmeter en in meter foar plande oeren.
- **Mylpeallen** - in tiidsline fan 'e mylpeallen fan it projekt.
- **Kritieke pad** - in flowchart fan 'e langste ôfhinklikheidsketen.
- **Boarnen** - in tabel mei masines en arbeiders.
- **Tiidregistraasje** - in tabel mei registrearre oeren ôflaat fan 'e wurkrapporten.
- **Boarnenbelasting** - in staafdiagram fan oeren per boarne per dei oer de lêste 30 dagen.

De resultearjende dia's wurde ynfoege yn 'e hjoeddeiske presintaasje. As in yndividueel ûnderdiel mislearret - bygelyks as ien einpunt net beskikber is - rapportearret de ferbining dat as warskôging, mar giet troch, sadat de oerbleaune dia's noch altyd produsearre wurde.

<a id="limits"></a>

### Limiten

- De ferbining ymportearret **ien projekt per run**: it lêst de projektlist fan 'e server en nimt it earste projekt. As de server ferskate projekten befettet, seit it dat yn in warskôging, mar der is op it stuit gjin manier om in oar te kiezen - it kiezen fan in spesifyk projekt is noch net boud.
- De Gantt-dia is beheind ta 30 taken, de WBS ta 50 knooppunten en tabellen ta 100 rigen. In dia is in gearfetting, gjin planbestân; in grutter projekt wurdt ôfkoarte.
- It krityske paad is in **benadering** - de langste ôfhinklikheidsketen - net de CPM-berekkening LibrePlan docht server-side.
- De wurktiid wurdt rûsd op 8 oeren deis, om't LibrePlan De kalinder fan is net beskikber fia de REST-eksport.

<a id="documents"></a>

## Dokuminten

<a id="document-dossiers"></a>

### Dokumintdossiers

Brûk de mapknop neist de ljeppers, of **Triem → Nij dossier**, om in dokumintdossier te meitsjen. Kies in âldermap en in titel. OciDeck makket in map mei `dossier.json` en in lêsbere `overzicht.md`. **Dokuminten tafoegje** selektearret besteande lokale Markdown dokuminten of presintaasjes ( `.md`). It dossier bewarret ferwizings nei dy boarnebestannen; it kopiearret of feroaret se net. De omslach en ynhâldsopjefte litte de nûmere folchoarder sjen. Sleep in rige of brûk de ferpleatsaksjes om dy folchoarder te feroarjen; it fuortheljen fan in rige ferwideret allinich de ferwizing.

Elke dokumintrige hat ek **dokumintdetails**. Stel dêr de dossiertitel, in koarte beskriuwing, dokumintdatum ( `YYYY-MM-DD`) en auteur/tarieder yn. Lit in datum of auteur leech as de boarne it net seit. Dizze details hearre ta de dossierlist; se bewurkje de boarne net. As AI ynskeakele en konfigurearre is, kin **Details foarstelle mei AI** in konsept fan dat ynfolje. Markdown boarne. Kontrolearje en feroarje de foarstelde wearden foardat jo opslaan. In suggestje wurdt allinich frege as jo op de knop drukke; grutte boarnen dy't net folslein lêzen wurde kinne, wurde net stil gearfette.

Brûk **Dossier iepenje** om opnij te iepenjen `dossier.json`. Jo kinne begjinne mei allinich it oersjoch of de ferwiisde dokuminten ek yn ljepblêden iepenje. As jo in rige selektearje, iepenet dat dokumint of de presintaasje fia OciDeck 's normale feilichheidskontrôles. De sichtbere knop **Werom nei dossier** bringt jo fan it ljepblêd nei it oersjoch. **Iepenje as dokumint** iepenet `overzicht.md` yn it normale dokumintljepblêd, dêr't de gewoane dokuminteksport beskikber is.

Elke rige registrearret de SHA-256 fan 'e bytes fan it boarnebestân doe't it tafoege waard. **Kontrolearje SHA-256** fergeliket it aktuele bewarre boarnebestân mei dy wearde; **Kontrolearje alles** kontrolearret elke rige. In feroare, ûntbrekkend of ûnlêsber bestân wurdt apart werjûn. Net-opsleine bewurkingen yn in iepen ljepper binne gjin ûnderdiel fan dizze skiifkontrôle. De opnommen wearde feroaret allinich as jo in nije ferwizing eksplisyt akseptearje nei't jo de foarige en aktuele hashes sjoen hawwe. SHA-256 detektearret hjir in ferskil mei de wearde opslein yn it dossier; it bewiist net wa't in bestân oanmakke of goedkard hat. Jo kinne in bestân ûnôfhinklik kontrolearje mei `shasum -a 256 <filename>`.

De Markdown oersjoch bliuwt lêsber sûnder OciDeck; `dossier.json` hâldt de bewurkbere folchoarder, boarnepaden en hashes. Hâld beide dossierbestannen byinoar. De boarnedokuminten moatte noch beskikber wêze op har opnommen paden as jo it dossier iepenje of ferifiearje. Dizze ferzje akseptearret lokale `.md` dokuminten en presintaasjes as referinsjes.

**Eksportearje dossier as PDF** makket ien PDF yn dokumintstyl: in omslach, nûmere ynhâld en de ferwiisde dokuminten yn dossierfolchoarder. Kies oft jo in ynformaasjepagina foar elk dokumint pleatse wolle. Dy pagina toant it nûmer, titel, beskikbere beskriuwing, datum en auteur, plus de opsleine SHA-256. In Markdown presintaasje wurdt hjir as dokumintynhâld ynsteld, net as dia's eksportearre. It standert privacyprofyl redigeret ûntdutsen persoanlike gegevens; kies it folsleine profyl eksplisyt as it passend is foar de ûntfanger. Klassifikaasje- en privacy-eksportkontrôles binne noch fan tapassing. Foardat jo de PDF skriuwe, OciDeck kontrolearret elke boarne tsjin de bewarre SHA-256 fan it dossier. In ûntbrekkende of feroare boarne stoppet de eksport; de PDF bywurket de referinsjehash net. PDF- en Office-bestannen kinne net tafoege wurde as boarnen yn dizze ferzje.

Neist presintaasjes, OciDeck bewurket **dokuminten**: in streamende, ienfâldige Markdown bestân ynstee fan in presintaasje fan dia's. In dokumint is in gewoan dokumint `.md` sûnder diastruktuer en sûnder Marp-foarkant, dus it iepenet en lêst prima yn elke Markdown ark. Dit is in oar bestânstype as in presintaasje; beide steane neist elkoar yn ljepblêden, en in dokumintljepblêd hat in lyts dokumintikoantsje, sadat jo de twa yn ien eachopslach útinoar hâlde kinne. *(Tafoege 2026-08-06.)*

It ûntwerp efter dizze modus - it skiifkontrakt, hokker rûnreizen en hokker net, en wêrom't konverzje mei opsetsin ferliesjaanber is - wurdt beskreaun yn [`docs/design/DOCUMENT_MODE.md`](design/DOCUMENT_MODE.md).

<a id="creating-opening-and-saving-a-document"></a>

### In dokumint oanmeitsje, iepenje en bewarje

- **Nij dokumint** fanút de menubalke of it wolkomskerm begjint in leech dokumint yn in nij ljepblêd. In gewoane ljepper dy't `.md` jo op 'e gewoane manier **iepenje** (it wolkomskerm of `Ctrl/Cmd + O`) iepenet as in dokumint ynstee fan in presintaasje; OciDeck ûnderskiedt de twa troch de ôfwêzigens fan `marp: true`, dus neat op skiif markearret in bestân as " OciDeck 's".
- **Se wer fine**: it dialoochfinster iepenje ( `Ctrl/Cmd + O`) en *Sykje op dizze kompjûter* list dokuminten neist presintaasjes, yn ien list. Elke rige seit mei in ikoan en in label hokker fan 'e twa it is, en de knoppen *Alles · Presintaasjes · Dokuminten* - ynklusyf oantallen - beheine de list ta ien soarte. Neist `.md`, beide `.markdown` en `.txt` oantal. Om te sjen wat deryn sit foardat jo it iepenje, skeakelje *Ynstellings → Opslach → Iepenje → In foarbyld sjen litte by it iepenjen*: in werjûn foarbyld fan it bestân wêr't jo nei wize ferskynt neist de list - de earste dia fan in presintaasje, de iepeningstekst fan in dokumint. Dy ynstelling is standert útskeakele, om't it foarbyld in bestân lêst dat jo noch net keazen hawwe. It lêst ek troch presys deselde poarte as it himsels iepenet, dus in bestân OciDeck wegeret te iepenjen wurdt hjir ek net tekene. *(Tafoege 2026-08-19: de syklisten lieten allinich Marp-presintaasjes sjen, dus jo eigen dokuminten koene dêr net fûn wurde.)*
- **Startmappen.**  *Ynstellings → Opslach → Startmappen* lit dokuminten en presintaasjes begjinne yn ferskate bibleteken. Lit in kar leech en OciDeck brûkt de earste bibleteek, lykas earder. De native iepen- en opslaan-dialoochfinsters iepenje dêr; de list yn 'e app siket noch altyd yn elke bibleteek.
- **Kaaiwurden.** Dokuminteigenskippen en presintaasje-ynformaasje wurde bewurke `keywords` as chips. It iepenjen fan it dialoochfinster hat in apart kaaiwurdfilter dat allinich oerienkomt mei dy rigel, net mei de ynhâld.
- **Bewarje** ( `Ctrl/Cmd + S`) skriuwt jo **byte-trouwe master**: it iepenjen fan in dokumint en it opnij bewarje sûnder te bewurkjen jout in byte-identyk bestân. OciDeck ynjektearret gjin frontmateriaal, twingt gjin diaskieders ôf, en past gjin eigen normalisaasje ta. Dit is de kopy dy't jo bewarje, reservekopy meitsje en úteinlik skjinmeitsje. `Ctrl/Cmd + S` en it menu-item *Triem → Bewarje* bewarje in dokumint yn **elke modus** - sawol fisueel as boarne - krekt sa't se in presintaasje bewarje. In dokumint dat noch gjin bestân hat, of ien wêrfan it bestân net mear skreaun wurde kin (ferpleatst, allinich-lêzen, gjin tastimming), falt werom op *Bewarje as ...* sadat jo wurk altyd as in kopy bewarre wurdt ynstee fan ferlern. *(Wizige 2026-08-08: bewarje op in dokumintljepper, it meast sichtber yn fisueel, die eartiids neat om't de fluchtoets allinich wist hoe't in presintaasje bewarre wurde moast.)*
- **Herstel nei in crash omfettet ek dokuminten.** In net-opsleine dokumint dat iepen wie doe't OciDeck ûnferwachts ôfsletten wurdt, wurdt by de folgjende start werom oanbean, krekt as in presintaasje. De snapshot is de eigen boarne fan it dokumint (ynklusyf alle stylfoarkanten) en neat oars; in dokumint dat jo al bewarre hawwe en sûnt net feroare hawwe, wurdt net bewarre. Lykas by in presintaasje is der gjin crashherstel yn 'e browserbuild - der is gjin map om in snapshot nei te skriuwen. *(Tafoege 2026-08-08.)*
- In dokumint hat in **wurkmap** krekt as in presintaasje: ôfbyldings sitte yn `images/` en diagramgegevens neist `data/*.json` **de**. `.md` In ôfbylding dy't jo ynfoegje foar de earste opslach bliuwt yn it ûnthâld oant jo bewarje, en dan materialisearret it yn `images/`- deselde warskôging "jo sille dizze ôfbylding kwytreitsje" jildt as foar in presintaasje.
- In dokumint kin ien **TLP-klassifikaasje** foar it hiele bestân hawwe. Kies it út it **TLP-** kontrôle yn 'e dokumintarkbalke. Oars as by in presintaasje is der gjin apart nivo per side of seksje. As in nivo selektearre is, ferskynt it offisjele label sawol yn 'e koptekst as de fuottekst yn Visual, Source en Pages, en giet it nei Markdown, trochgeande HTML- en LaTeX-eksporten. Kies **Gjin** om de `tlp:` rigel wer te ferwiderjen; in oars gewoan dokumint wurdt gewoan Markdown wer byte foar byte.

<a id="importing-a-word-or-libreoffice-document"></a>

### In wurd ymportearje of LibreOffice dokumint

**Dokumint ymportearje…** (wolkomskerm, of de dokumintarkbalke) iepenet in `.docx`, `.odt`, `.xlsx`, `.ods` of `.csv` as in nij dokumint: kopteksten, paragrafen, listen, tabellen, fet/kursyf en keppelings wurde Markdown De ymport is op syn bêst en skriuwt nea nei it boarnebestân. *(Tafoege 2026-09-18, #2101.)*

**Spreadsheets.** Sûnt 2026-10-02 (#2225) akseptearret deselde aksje ek `.xlsx`, `.ods` en `.csv`: elk wurkblêd wurdt in koptekst folge troch in GFM-tabel wêrfan de earste rige de koptekst is. Formules lânje as de wearde dy't it wurkblêd it lêst berekkene hat, datums as `yyyy-mm-dd`; ôfbyldings, diagrammen, gearfoege sellen en opmaak hawwe gjin Markdown foarm en wurde rapportearre yn 'e *net meinommen* telling ynstee fan stil te fallen litten. In spreadsheet dy't op it finster pleatst wurdt nimt deselde rûte, en in spreadsheet dy't fia **Iepenje** helle wurdt krijt in snackbalke dy't de ymport oanbiedt ynstee fan in deade ein. De ymport akseptearret maksimaal 65.536 rigen en 1.024 kolommen per wurkblêd en ien miljoen tabelsellen yn totaal. In grutter wurkblêd wurdt wegere mei in limytberjocht, útsein dat ODS-rige- en kolomwerhellingen boppe de limiten per wurkblêd ôfkoarte wurde; weilitten ynhâld wurdt rapportearre as net meinommen. It orizjinele bestân bliuwt ûnoantaaste.

**De hússtyl meinimme.** Sûnt 2026-09-19 (#2119) lêst de ymport ek wat it dokumint befettet as hússtyl, en as it wat fynt, toant ien dialoochfinster - **Stijl oernimmen?** - it foardat it dokumint iepenet:

- de **lettertypen** fan kopteksten en lichemstekst, neffens de namme dy't it dokumint brûkt (it tema fan Word, *haad-* en *lytse* lettertypen, de `heading 1` styl, it standert alinealettertype; LibreOffice 's *Koptekst* en *Standertstilen* ). Wannear OciDeck kin dat gesicht sels net sjen litte, de rigel seit hokker oanbean lettertype derfoar yn 'e plak stiet - *Aptos (werjûn as Calibri, bewarre foar eksport)* - en de namme wurdt bewarre foar eksport, sjoch [In dokumintstyl bouwe](#building-a-document-style);
- de **kleuren** fan tekst, kopteksten (koptekst 1) en it tema-aksint, as swatches;
- it **logo**: in ôfbylding dy't yn 'e standertkoptekst of fuottekst sit - sa is Word en LibreOffice set in ôfbylding op elke side - of ien dy't side-ankere op elke side plakt wie. It wurdt it dokumintlogo, oan 'e kant (lofts/rjochts) en râne (boppe/ûnder) dêr't it siet en op 'e breedte dy't it hie. In ôfbylding dy't allinich op 'e titelside ferskynt is gjin logo en wurdt as sadanich neamd; dat jildt ek foar in sintrearre ôfbylding (de styl ken lofts en rjochts; it komt lofts telâne) en in allinich-fektorôfbylding sûnder in rasterfallback;
- de **koptekst en fuottekst** en oft de fuottekst in **sidenûmer** hat;
- **Net oernommen**: wat it stylprofyl net befetsje kin - meastentiids in twadde kopkleur (Word jout Koptekst 2 syn eigen kleur; in stylprofyl hat ien kopkleur).

It nimmen fan de styl is opsjoneel, om't it miskien al bestiet of mei opsetsin fuortsmiten is. **Alleen tekst** iepenet it dokumint sûnder styl. **Styl oernimme** bewarret in nij stylprofyl ûnder de namme yn it fjild ( standert *Styl fan `<title>`*, de titel is de titel dy't it dokumint himsels neamt yn syn eigenskippen, oars de earste koptekst, oars de bestânsnamme) en set `theme: <name>` de foarkant fan it dokumint yn, krekt sa't de knop Styl soe dwaan. As in profyl al dizze hûsstyl *hat - deselde lettertypen, kleuren, koptekst/fuottekst en deselde logobytes - seit it dialoochfinster dat en biedt* **Bestaande stijl gebruiken**, dus it ymportearjen fan in twadde dokumint fan itselde sjabloan makket gjin twadde profyl oan. Mei it fakje **As dokumintlogo brûke** kinne jo de styl sûnder de ôfbylding nimme. By it webbouwen wurdt it profyl bewarre, mar it logo libbet allinich foar dizze sesje.

<a id="document-properties-in-the-header-and-footer"></a>

### Dokuminteigenskippen yn 'e koptekst en fuottekst

Iepenje **Dokumint · Eigenskippen** fanút de dokumintarkbalke om de wearden yn te stellen dy't by dit dokumint hearre. **Titel**, **Undertitel** en **Auteur** binne altyd klear; brûk **Tafoegje** foar in oar fjild lykas `case-id` of `version`. In oanpaste namme begjint mei in lytse letter en brûkt dan allinich lytse letters, sifers `_` of `-`. Nammen dy't brûkt wurde foar side-opset, styl en TLP - en nammen dy't begjinne mei `ocideck_`- binne reservearre. Wearden bliuwe op ien rigel, mei maksimaal 100 fjilden en 4096 tekens per wearde. As jo in wearde leech litte, wurdt dat fjild fuortsmiten as jo it finster bewarje. As in mei de hân skreaun bestân twa kear deselde namme befettet, ferskine beide wearden as rigen en freget it finster jo om it duplikaat te ferwiderjen of te neamen foardat jo it bewarje.

Yn *Ynstellings → Presintaasje → Stylprofyl → Dokumint*, set `{title}`, `{subtitle}`, `{author}` of in oanpaste tekst `{case-id}` yn 'e **koptekst** of **fuottekst**. De styl is de werbrûkbere sjabloan; elk dokumint leveret syn eigen wearden. As in plakferfanger gjin oerienkommende fjild hat, OciDeck lit `{name}` sichtber sadat in ûntbrekkende eigenskip net ûngemurken foarby kin gean. In wearde wurdt behannele as letterlike tekst, net as Markdown fan himsels, sadat tekst dy't as in wearde ynfierd wurdt gjin keppeling of opmaak oan it sjabloan tafoegje kin.

Itselde resultaat ferskynt yn Visual, de live Source-foarbyld en Pages. By eksport, Markdown hâldt de ien-rigelfjilden foaroan; trochgeande HTML en LaTeX sette har oploste wearden yn 'e koptekst en fuottekst. OciWacht kontrolearret dizze wearden tegearre mei de dokuminttekst en past de keazen privacyprojeksje ta foardat ien fan 'e trije útfier makke wurdt.

De dokuminteksport biedt bewust gjin oanbiedingen `.ocideck`: dat pakket is in presintaasjeformaat en soe in dokumint yn dia's feroarje. Brûk **Bewarje** foar de byte-trouwe dokumintmaster, en Markdown, HTML of LaTeX foar in projektearre ûntfangerkopy.

<a id="the-editor-visual-source-and-pages"></a>

### De bewurker: Fisueel, Boarne en Siden

In wikselknop boppe-oan de dokumintbewurker kiest hoe't jo wurkje. *(In tredde ynstelling, **Pagina's** ("Siden"), is tafoege op 16-08-2026.)*

- **Fisueel** is in skriuwflak mei rike tekst - jo typen direkt op it dokumint as it werjûn wurdt, mei tabellen en ôfbyldings werjûn as bewurkbere blokken en Mermaid diagrammen dy't op har plak tekene binne as allinich-lêzen kaarten *(sûnt 2026-09-02; in ```` ```chart ```` hek wurdt dêr noch altyd werjûn as boarne, en wurdt bewurke yn Boarne).* Op in breed genôch finster ferskynt in **omtrekrail** fan 'e kopteksten fan it dokumint derneist; as jo op in koptekst klikke, rôlje jo derhinne. As it bestân in konstruksje befettet, kin de rich-text-brêge net sûnder ferlies hinne en wer gean - in HTML-opmerking, in ûntsnappe leesteken, in losse tabelline - allinich dat stik fan 'e boarne wurdt in bewurkber **boarneblok** (mei it ûnderskrift *Bron/Boarne* ): ien atomysk, monospace-fakje dat de tekst byte-foar-byte befettet. Alles deromhinne bliuwt normale rich-text, dus ien `<!-- marp -->` of `\*` noait it heule dokumint werom nei de Boarnemodus *(sûnt 2026-09; dêrfoar twong sa'n line de heule bewurker nei de boarne).* Binnen in **tabel** lêst elke sel sa't it printe wurdt - `**bold**` is fet en `` `code` `` sit op in koadechip. Allinnich de sel wêryn it daai stiet lit syn Markdown, om't dat is wat jo op dat stuit bewurkje. Typjen, Backspace en navigaasje hâlde dy sel-, caret- en scrollposysje op har plak; de tabel wurdt net opnij iepene foar elke toetsoanslach. *(Wizige 2026-08-08, útwreide 2026-08-24.)*
- **Boarne** set de rau Markdown neist in live werjûn foarbyld (steapele as it finster te smel is foar twa lêsbere kolommen), mei dûbelklikbewurking fan diagrammen en tabellen yn 'e foarbyld. Elke rigel hat in **rigelnûmer** oan 'e lofterkant: it telt nije rigels yn it bestân, jo kinne der net oerhinne selektearje of typen, en it reizget net yn 'e `.md`. Elke toetsoanslach streamt rjocht troch - d'r is gjin aparte "Tapasse" stap, oars as de presintaasje-oriïntearre [Markdown modus](#markdown-mode) hjirûnder.
- **Oerskeakeljen lit jo wêr't jo wiene.** Gean fan Fisueel nei Boarne of werom set it daaiteken op it oerienkommende plak yn 'e oare werjefte, net oan' e boppekant fan it dokumint - wikseljen is presys wat jo dogge as jo wat yn 'e boarne *op ien plak* sjen of ynstelle wolle. Karakter-eksakte presyzje is net altyd mooglik; as jo binnen in opmaakmarker sitte, komt it daaiteken oan it begjin telâne. *(Tafoege 2026-08-19.)*
- **Sykje wurket yn 'e hjoeddeiske werjefte.** Ctrl/Cmd+F iepenet sykjen sels as de ljepbalke of arkbalke fokus hat. Kies in resultaat om de passaazje yn sicht te bringen yn Visual, Source of Pages. Ctrl/Cmd+H iepenet de aparte ferfangingsrûte; it ferfangen fan tekst hâldt it tekenmark en de werjefte tichtby it plak dêr't jo oan it wurk wiene.
- **Plakke hâldt de struktuer fan in webeditor.** Cmd/Ctrl+V yn Visual en Source hat noch altyd de foarkar foar in ôfbylding, dan in spreadsheettabel. Dêrnei lêst it de **HTML-** fariant fan it klamboerd as in webside ien dêr pleatst (nêste listen, kopteksten, keppelings) en feroaret dat yn Markdown De HTML sels wurdt nea bewarre en nea werjûn. As der gjin HTML is, of de konverzje neat nuttichs oplevert, wurdt it platte tekst-klamboerd brûkt, skjinmakke fan 'e gewoane webside-lûd. Wurdstilen, kleuren en klassen komme net foar - allinich de dokumintstruktuer. *(Tafoege 2026-08-20, #1595.)*
- **Plakken sûnder opmaak is `Shift` + `Cmd/Ctrl` + `V`.** Deselde plakposysje, mar allinich de `text/plain` klamboerdfariant komt telâne: gjin ôfbyldingsymport, gjin tabelherkenning, gjin HTML-konverzje, en yn Visual wurde de plakte tekens net lêzen as Markdown Dit is it "Plakke en Match Styl" akkoard fan macOS. *(Tafoege 2026-10-27, #2608.)*
- **Pagina's** ("Siden") leit it dokumint út op echte blêden: de [sidegrutte en marzjes](#page-size-margins-bleed-and-writing-width) dy't jo keazen hawwe, en - as it dokumint in styl hat - de werhellende koptekst- en fuottekstbân fan dy styl, mei it sidenûmer yn 'e fuottekst as de styl sidenûmers toant. In ynsteld TLP-nivo makket ek dy twa bannen as it dokumint gjin styl hat, om't de klassifikaasje miskien net ferdwynt mei de dekoraasje. In net-klassifisearre dokumint sûnder styl toant in bleat blêd. Dit is in lês- en kontrôlewerjefte, net in tredde skriuwflak: jo typen yn Fisueel of Boarne. De side-einden wurde **metten**, net skatte - it dokumint wurdt ien kear werjûn en de hichte fan elk blok wurdt fan dy werjefte nommen, sadat in brek falt dêr't de tekst eins einiget. In blok dat noch past wurdt nea yn 'e helte snien; it ferpleatst yn syn gehiel nei it folgjende blêd. Allinnich in blok dat hielendal net op in blêd past (in tabel of ôfbylding heger as it tekstgebiet) wurdt snien, oer safolle blêden as it nedich is, en it blok dêrnei begjint opnij op 'e nij. In **koptekst** wurdt nea allinnich litten oan 'e ûnderkant fan in blêd: as teminsten twa tekstrigels der net ûnder op deselde side passe, ferpleatst it mei har mei - twa kopteksten efterinoar as groep, en in te grutte tabel nimt de koptekst derboppe mei. *(Tafoege 2026-08-16; de koptekstregel 2026-08-18.)*

  **Wat it net is:** in krekte foarbyld fan 'e eksport. Trije ferskillende motors brekke de siden -OciDeck 's eigen skermrenderer hjir, jo browser as jo de HTML-eksport printsje, en LaTeX as jo de kompilearje `.tex`- en se brekke net needsaaklik op itselde plak. Brûk dizze werjefte om rûchwei te sjen hoe't it dokumint op papier falt en wêr't in koptekst ûnhandich lânet, om net te rekkenjen op in rigelbrek.

In **opmaakbalke** foar de gewoane inline-markeringen is altyd binnen berik - de rike tekstbalke yn Visual, de Markdown ien oer de boarne yn Boarne en yn de Fisuele boarne-fallback. In **ynfoegpalet** foeget de rikere blokken ta as draachber Markdown in **diagram** (in ```` ```chart ```` hek mei syn gegevens yn `data/*.json`), in **tabel** (in GFM-pipe-tabel), in **tiidline** (in markearre GFM-tabel, earst bewurke yn 'e gewoane tabeleditor), in **Mermaid** diagram, in **ôfbylding** (kopiearre nei `images/`), in **side-ein** (in `---` tematyske ein), of in **fuotnoat**. Elk bliuwt gewoane, parseerbere tekst, sadat it bestân earne oars iepenet. *(Side-ein tafoege 2026-08-08 - sjoch [In side-ein ynfoegje](#inserting-a-page-break) hjirûnder; fuotnoat 2026-08-18 - sjoch [Fuotnoaten](#footnotes) .)*

<a id="tables-sorting-and-timelines"></a>

### Tabellen, sortearjen en tiidlinen

Klik yn **Visual** op in tabelsel om de tabelkontrôles wer te jaan. Yn **Source** is de live foarbyld itselde raster op it plak: klik op in sel en typ; d'r is gjin potleaddialoochfinster. De twa sortearknoppen sette de aktive kolom yn oprinnend of ôfnimmend. **Sortearje as…** lit jo **Automatysk**, **Tekst**, **Getal**, **Datum** of **Tiid** selektearje, en dan **Oplopend** of **Aflopend** kieze. OciDeck werkennet wearden lokaal. As in keazen lêzing wearden net werkenber lit, ferklearret it earst dat dy rigen ûnderoan byinoar bliuwe yn har oarspronklike folchoarder. Selektearje **Waarden besjen** om har rigenûmers en letterlike wearden te sjen, **Sorteren trochgean** om troch te gean, of **Annuleren** om de tabel mei rêst te litten. Sortearjen ferpleatst hiele boarnerige en herskriuwt har selynhâld net. Mei it teken yn in sel kinne toetseboerdbrûkers de aktive kolom sortearje mei `Alt+Shift+↑` of `Alt+Shift+↓`, en **Sorteren as…** iepenje mei `Alt+Shift+S`.

**Ynfoegje → Tiidline** lit in markearre tabel falle mei `Datum`, `Gebeurtenis` en `Status` op 'e kursor. Klik by it bewurkjen op de earste kolom: **Datum kieze** bewarret allinich `yyyy-mm-dd`, wylst **Datum en tiid kieze** de keazen lokale datum en tiid konvertearret nei in ISO-8601 UTC-momint. Lês en eksportearje projekt dat momint werom nei de lokale klok en lit altyd syn UTC-offset sjen. In datum bliuwt dêrom deselde kalinderdei op elke kompjûter, wylst in krekte tiid ûndûbelsinnich bliuwt. OciDeck wiist in muorrekloktiid ôf dy't oerslein is troch simmertiid; as de klok in oere werhellet, freget it hokker offset bedoeld wie. Besteande frije markers lykas `13:41`, `Phase 2` en `unknown` bliuwe ûnferoare tekst. In lege evenemintrige is jildich; folje it letter yn, lykas in normale tabel. De tiidline erft it aksint, type en dokumintkleuren fan 'e selektearre styl; datum, klok en UTC-offset krije elk har eigen rigel, sadat bredere merklettertypen de sifers noait splitse. **Ynfoegje → Tabel** lit in leech 2×2 raster op deselde manier falle: gjin dialooch, en Undo nimt it blok fuort. In tabel mei twa of trije kolommen biedt ek **Als tijdlijn weergeven**. Dit is in eksplisite kar: in tabel wurdt nea promovearre, om't de kopteksten tafallich "tiid" of "evenemint" sizze. Foardat it oanmakke wurdt, OciDeck jout in foarbyld fan 'e earste kolom as de marker, de twadde as de barrenkaart, de opsjonele tredde as neutrale metadata, en it oantal fûn barren. As de markerwearden net oplopend binne, kies dan **Huidige volgorde behâlden** of **Sorteren en tijdlijn maken**. De earste hâldt jo boarnefolchoarder; de twadde sortearret dy markerkolom foardat de tabel markearre wurdt.

Alle rigen bliuwe sichtber, sûnder in limyt foar items yn presintaasjestyl of statuskleuren. In markearre tabel dy't net geskikt is (bygelyks mei fjouwer kolommen) bliuwt fisueel bewurkber en ferklearret it probleem. **As tabel werjûn wurdt,** ferwideret de marker en hâldt de tabelynhâld. Yn **Pagina's** start in nij blêd dat begjint mei in folgjende tiidline-evenemint syn rail op 'e nij en markearret de fuortsetting yn 'e boppeste marzje as **Tijdlijn · folge**, folge troch de marker fan 'e earste kolom fan dat barren (bygelyks `Tijd · 13:41` of `Fase · Herstel`). As de marker leech is, wurdt allinich it oersette fuortsettingslabel werjûn. In kaart ferpleatst normaal folslein nei it folgjende blêd. Allinnich in kaart dy't sels heger is as it beskikbere sidegebiet wurdt trochset oer mear blêden; elk fan dy blêden werhellet deselde marker, sadat gjin ynhâld ferburgen of keunstmjittich lytser makke wurdt.

Op skiif is de tiidline noch altyd in gewoane GFM-tabel mei ien HTML-kommentaar direkt derboppe. Ferwiderje dy kommentaar en elke Markdown De lêzer sjocht de tabel gewoan wer:

```markdown
<!-- timeline -->
| Tijd | Gebeurtenis | Status |
| --- | --- | --- |
| 13:41 | Herstelclaim weerlegd | Vastgesteld |
```

<a id="when-visual-falls-back-to-source-added-2026-08-20"></a>

#### As Visual weromfalt nei Boarne *(tafoege 2026-08-20)*

**Visueel** beskermet jo Markdown as in dokumint wat befettet dat de rich-text bridge net werom konvertearje kin sûnder jo tekst te feroarjen, OciDeck lit ynstee de boarne sjen, mei in balke dy't dat oanjout. Twa dingen brûkten dat ferkeard, en dogge dat net mear.

In **rigelbrekken yn in tabelsel** ( `Shift+Enter`) wurdt opslein as `<br>`, en in typearre backslash wurdt opslein as `\\`. Dat binne de eigen stavering fan 'e tabel - in tabel reizget troch Visual as ien ûndielber blok - dus telle se net mear as rûge HTML of as in escape-teken. Typjen yn in tabel hâldt jo yn Visual.

Wat noch *wol* weromfalt is in **rigel dy't begjint mei in pipe dy't gjin ûnderdiel is fan in echte tabel**: in koprige en in streeprige fan ferskillende breedtes, of in losse `| … |` rigel op himsels. Sa'n rigel wurdt net as in tabelblok droegen, en it konvertearjen dêrfan soe losse backslashes yn jo tekst efterlitte - dus OciDeck lit jo de boarne sjen ynstee fan stilswijend de rigel te beskeadigjen. Jou de koptekst en de streeprige itselde oantal kolommen en Visual nimt it opnij.

<a id="images-in-a-document-added-2026-08-20-changed-2026-08-20"></a>

#### Ofbyldings yn in dokumint *(tafoege 2026-08-20, feroare 2026-08-20)*

In ôfbylding wurdt gewoan skreaun Markdown wei, `![description](path)`. Yn **Visual**, yn 'e **boarnefoarbyld** en yn **siden** OciDeck tekenet de ôfbylding sels - deselde dy't de **HTML-** en **PDF-** útfier produsearje. Jo sjogge wat jo krije, ynklusyf wêr't paginaasje rekken hâlde moat mei de hichte fan 'e ôfbylding. Jo `![…](…)` tekst, ynklusyf de beskriuwing, wurdt krekt bewarre sa't jo it typd hawwe.

As it paad net oplost wurdt - it bestân ûntbrekt, of it wiist bûten de dokumintmap - dan stiet in marker mei de beskriuwing (of de bestânsnamme) foar de ôfbylding. In ûntbrekkend bestân moat sichtber wêze, net leech.

Op 'e **webbou** OciDeck lost allinnich in `mem:` paad op (in ôfbylding dy't dizze sesje ynfoege is en yn it ûnthâld bewarre is) en in bondele `asset:` paad. In relatyf paad nei in bestân neist it dokumint kin dêr net werjûn wurde: de browser hat gjin bestânsysteem. De HTML-útfier draacht de ôfbylding noch altyd, fia in oare rûte.

<a id="footnotes"></a>

### Fuotnoten

*(Tafoege 2026-08-18.)*  **Ynfoegje → Voetnoot** set in marker by de kursor en in lege notysjerigel oan 'e ein fan it dokumint, mei de kursor der al yn. Op skiif is dat gewoane Pandoc-fuotnoatsyntaksis, dy't GitHub en Obsidian ek lêze:

```
A sentence with a note [^1] in it.

[^1]: The text of the note.
```

Wat jo sjogge is in lyts folchoardernûmer yn 'e tekst; wat yn it bestân is, is it label. De twa hoege net oerien te kommen: skriuw `[^source]` josels en it bliuwt `[^source]`, wylst it nûmer gewoan de lêsfolchoarder folget. Foegje ien tusken twa oaren yn en neat hoecht opnij nûmere te wurden. In `[^1]` sûnder oerienkommende `[^1]:` rigel bliuwt letterlike tekst - in karakterklasse yn in technysk dokumint wurdt net stilswijend in marker.

**Wêr't de notysjes telâne komme is in kar per dokumint** ûnder it ⋮ menu: *Fuotnoten achter it dokumint* (fuotnoten oan 'e ein fan it dokumint). Út - de standert - betsjut dat ûnderoan de pagina de ferwizing falt, en neat yn jo bestân skriuwt, om't dat is wat elke lêzer docht sûnder dat er of sy it ferteld wurdt. Oan skriuwt ien rigel foar it foarste diel ( `reference-location: document`), in kaai Pandoc en Quarto fiere harsels út, sadat it bestân syn eigen kar bûten hat. OciDeck.

Wat elk oerflak dwaan kin:

| Wêr | Oan 'e foet fan 'e pagina | Oan 'e ein |
|---|---|---|
| **Siden** werjefte | ja, echt op it blêd | ja, oan 'e ein |
| **Fisueel** en **Boarne** | trochgeande, dus oan 'e ein | oan 'e ein |
| **LaTeX** ( `.tex`) | Ja ( `\footnote`) | nûmere list ûnder in eigen koptekst |
| **HTML** (en de PDF dy't jo derfan ôfdrukke) | oan 'e ein, mei in keppeling dêrhinne en werom | selde |

Dy lêste rige is in echte beheining, gjin fersin: in HTML-side hat gjin siden, en de CSS dy't it dwaan koe, wurdt troch gjin browser ymplementearre. As jo notysjes echt ûnderoan it blêd yn in PDF wolle, nim dan de LaTeX-útfier.

<a id="inserting-a-page-break"></a>

### In side-ein ynfoegje

*(Tafoege 2026-08-08.)* It ynfoegpalet hat in **side-ein-** item dat in `---`- in gewoane - delset. Markdown tematyske brek - by de kursor. It bliuwt gewoane, draachbere tekst: in dokumint bliuwt iepenje yn elke Markdown lêzer, wêr't `---` as horizontale regel te sjen is. Yn OciDeck 's eigen fisuele bewurker itselde `---` wurdt tekene as in horizontale line, sadat jo kinne sjen wêr't de brek sit wylst jo skriuwe.

Op it skerm bliuwt in dokumint **oanhâldend** - in side-ein dielt it skriuwflak net yn siden. Wêr't it effekt hat is **eksportearje en printsje**:

- **HTML** (en de **PDF** dy't jo meitsje troch dy HTML te printsjen) lêst kontinu yn in browser, mar as jo it eins printsje - of kieze foar *Bewarje as PDF* - twingt elk `---` de ynhâld dêrnei nei in **nij blêd**.
- **LaTeX( `.tex`)** feroaret elke tematyske ûnderbrekking yn in `\newpage`, sadat de gearstalde PDF dêr in nije pagina begjint ynstee fan in regel te tekenjen.

Elke tematyske ûnderbrekking fan 'e Markdown lêzer herkent ( `---`, `- - -`, `***`) telt as in side-ein by eksport; it palet foeget de gewoane yn `---`.

As jo leaver **gjin** ûnderbrekkingen mei de hân pleatse wolle, kinne jo elk **nij haadstik (in `H1` koptekst) op in nije side** foar jo begjinne litte. *(Tafoege 2026-08-08.)* Skeakelje **Nij haadstik op in nije side** *yn* ûnder Ynstellings *→ Algemien → Dokumintstyl*. It is standert út en `---` feroaret, lykas it ûnderbrekkingspunt, allinich wat jo eksportearje of printsje - it dokumint lêst noch altyd kontinu op it skerm en de ynstelling skriuwt neat yn it bestân. As it oan is, begjint elke haadstikkoptekst mei in nij blêd as jo de HTML printsje of *Bewarje as PDF*, en de LaTeX-eksport begjint dêr in nije side; it earste haadstik wurdt litten wêr't it is, sadat de eksport net iepenet mei in lege side. De twa wurkje gear: de ynstelling ûnderbrekt foar elk haadstik, en alle `---` ûnderbrekkingen dy't jo pleatse binne dêr't jo it pleatse.

**Dy haadstikbrekken yn it dokumint skriuwe.**  *(Tafoege 2026-08-17.)* De ynstelling hjirboppe stiet yn jo app, net yn jo bestân: stjoer de `.md` nei immen oars en harren haadstikken rinne troch. As jo wolle dat debrekken mei it dokumint meireizgje, kies dan **Hoofdstukken op nieuwe pagina** ("Haadstikken op in nije pagina") út it **Ynfoegje** -palet. It is in ienmalige bewurking fan jo tekst, gjin ynstelling: it skriuwt in gewoane koptekst `---` foar elke haadstikkoptekst útsein de earste, krekt wêr't jo sels ien typt hawwe soene. Omdat it in gewoane ûnderbrekking is, respektearret elke lêzer it -OciDeck, Pandoc, GitHub, en de printer fan wa't jo it bestân nei stjoerd hawwe.

Jo kinne de feroaring sjen yn 'e **Boarne-** werjefte, en **Undo** bringt it direkt werom. It in twadde kear útfiere feroaret neat: in haadstik dat al in ûnderbrekking derfoar hat, wurdt mei rêst litten, sadat jo noait einigje mei in dûbele `---` (en it berjocht seit dat). In `---` of in `#` binnen in ôffrede kodeblok is koade, gjin ûnderbrekking of in koptekst, en wurdt net oanrekke - lykas de foarkant.

<a id="distributing-a-read-only-document"></a>

### In allinnich-lêzen dokumint ferspriede

*(Tafoege 2026-11-16.)* Lykas in presintaasje dy't allinnich spielje kin, kin in dokumint útrikt wurde **mei in beskoattele funksje allinnich foar lêzen**. Skeakelje allinnich **lêze (fergrendeld** ) yn ûnder it menu ⋮ fan it dokumint - of skriuw `ocideck_read_only: true` mei de hân yn 'e foarkant. As sa'n dokumint iepene wurdt, OciDeck toant de tekst yn syn dokumintstyl mei in slútbanner, mar **gjin bewurker, arkbalke, sykbalke of bewurkingskoarttoetsen**.

It slot is ûnderdiel fan it bestân, dus it reizget mei it dokumint as jo it diele - ynklusyf binnen in `.ocideck` pakket, dat no iepenet as in dokumint as de haadmarkdown ien is. **It sluten fan it ljepblêd herstelt de normale wurking fan 'e app.** Om it dokumint *te ûntsluten* `ocideck_read_only`, ferwiderje de kaai út syn markdown.

<a id="inserting-extra-space"></a>

### Ekstra romte ynfoegje

*(Tafoege 2026-10-19.)* Soms is in gat tusken twa paragrafen mei opsetsin - in azem foar in hantekeningsblok, romte boppe in tafel. In lege rigel kin dy betsjutting net drage: elke Markdown ark behannelet lege rigels as skiedingstekens en ferwideret stil de ekstra's. It ynfoegpalet hat dêrom in item **Ekstra romte** ("Ekstra romte") dat ien rigel by de kursor skriuwt:

```markdown
<!-- spacer -->
```

De marker is in HTML-kommentaar, dus elke oare Markdown lêzer slaat it gewoan oer - it bestân bliuwt draachber en de romte ferdwynt gewoan stil nei bûten OciDeck Binnen OciDeck it is ien sichtber blok, sawat ien tekstrigel heech; twa markers op in rige jouwe twa rigels, dus it bedrach is letterlik te tellen yn jo bestân. Yn 'e fisuele bewurker is de spacer ien blok wêr't jo op klikke kinne, wiskje mei Backspace/Delete en werombringe mei Undo; yn 'e lêzer en elke eksport (PDF, HTML, Word, LibreOffice, LaTeX, EPUB) wurdt it deselde ekstra romte.

<a id="inserting-a-markdown-file"></a>

### In ynfoegje fan in Markdown file

*(Tafoege 2026-11-15.)* As de tekst dy't jo nedich binne al yn in oar `.md` bestân stiet - notysjes, in eardere seksje, in eksport fan in oar ark -**Markdown-bestân…** (" Markdown `triem…") yn it **`Ynfoegje`** -palet set de ynhâld by de kursor ynstee fan dat jo it mei de hân iepenje en kopiearje moatte. It bestân komt telâne as in apart blok, as in inkele bewurking dy't jo werom kinne nimme mei **`Undo`**, sawol yn **fisueel** as **yn boarneformaat** - op deselde wize as in tabel of diagram telâne komt.

De tekst giet der krekt yn sa't er stiet: neat wurdt opnij skreaun, gearfoege of "ferbettere", dus wat jo yn it bestân hiene is wat jo yn it dokumint krije. Twa befeiligingsmaatregels jilde foardat der wat ynfoege wurdt. In bestân dat gjin lêsbere tekst blykt te wêzen (bygelyks in binêr bestân dat omneamd is `.md`) wurdt wegere mei in berjocht dat dat seit. En deselde feiligensscan dy't it iepenjen fan in presintaasje bewaakt, rint op 'e ynhâld: tekst dy't wat befettet dat koade útfiere kin - in skript, in ynbêde frame, in `javascript:` keppeling - wurdt hielendal net ynfoege, om't in dokumint bedoeld is om gegevens te befetsjen, net ynstruksjes. It alarm listet dan letterlik op wat fûn is.

<a id="giving-a-document-a-style"></a>

### In dokumint in styl jaan

In knop **Styl** yn 'e arkbalke kiest ien dokumintbrede styl - in lettertype- en stylprofyl, deselde profilen dy't de diakant brûkt ( *LibreKAT*, *Standaard*, *Feiligens*, *Vigilis*, of ien dy't jo sels makke hawwe). De keazen styl kleuret it fisuele skriuwflak en de live dokumintfoarbyld as jo typen, sadat in memo derút kin sjen as jo hûsstyl ynstee fan de standert. De **Boarne-** editor bliuwt bewust neutraal, monospaced. Markdown: de boarne bliuwt lêsber as tekst ynstee fan te dwaan as it foltôge dokumint. It kiezen fan in styl skriuwt in lytse `theme:` rigel yn 'e foarkant fan it bestân, en neat oars; **Gjin (platte tekst)** ("Gjin") nimt dy rigel werom. In dokumint dat jo noait stylearje - en noait in [side-opset](#letting-the-page-setup-travel-with-the-document) op pinne - bliuwt in gewoan dokumint `.md` sûnder foarkant; it iepenjen en opnij bewarjen is byte-foar-byte itselde bestân, en it ynstellen fan in styl en dan *Gjin* kieze jout jo werom nei de orizjinele bytes. In styl is allinich styling: it feroaret noait in dokumint yn in presintaasje, en as it in profyl neamt dat net mear bestiet, falt it dokumint werom nei de standert ynstee fan te mislearjen. *(Tafoege 2026-08-08.)*

<a id="building-a-document-style"></a>

### In dokumintstyl bouwe

Brûk *Ynstellings → Presintaasje* om de profilen te behearjen dy't brûkt wurde troch sawol dokuminten as presintaasjes. It ynboude **Vigilis** - profyl is dêr beskikber neist de oare ynboude profilen. Profylkaarten litte it profyllogo sjen as it beskikber is en selektearje in profyl of begjin in nij profyl. De Kies **dokumint** of **presintaasje** boppe de bewurker. Dokumint toant de kompakte oerflakkleur, tekstkleur, aksint en lettertypekontrôles neist in live A4 titel/ynhâldfoarbyld. Presintaasje herstelt it folsleine lettertype, kleur, animaasje, logo, fuottekst en slútdiakontrôles neist in echte 16:9 diafoarbyld. In selektearre logo wurdt werjûn neist de triemkiezer en wurdt standert dield troch presintaasjes en dokuminten. Yn 'e dokumintkontrôles kinne jo it ûntkeppelje en in oar dokumintlogo kieze, of bewust gjin dokumintlogo brûke. Op 'e webbuild kinne jo ek it presintaasjelogo, it tsjustere logo en it dokumintlogo kieze. De bytes bliuwe yn dizze browsersesje: se wurde werjûn yn 'e foarbyld en reizgje yn in `.ocideck` pakket of in `.ocideckstyle` bestân. In bleate ... Markdown download hâldt se net; OciDeck warskôget en biedt it pakket oan. It opnij laden fan 'e side ferwideret dy sesjebytes. De breedte fan it dokumintlogo kin ynsteld wurde fan 32 oant 480 px en folget de grutte fan it presintaasjelogo oant it feroare wurdt. De **lichemsgrutte** is 9 oant 28 pt (standert 11 pt): de puntgrutte fan 'e lichemstekst, deselde ienheid as de PDF, Word (DOCX) en LibreOffice (ODT). It skerm feroaret dy punten yn CSS-piksels, sadat 11 pt op it skerm deselde fysike grutte hat as 11 pt yn 'e PDF. Word-kopteksten behâlde har eigen grutte; LibreOffice Kopteksten bliuwe in persintaazje fan 'e ynhâld. Deselde kontrôles stelle ek de posysje fan it dokumintlogo, de **koptekst**, **fuottekst** en **sidenûmers yn**. Koptekst en fuottekst akseptearje ferskate rigels en inline. Markdown ( `**bold**`, `*italic*`, `` `code` ``, `~~strike~~` en keppelings). Harren dielde tekst- en eftergrûnkleuren kinne ûnôfhinklik ynsteld wurde; oant se feroare wurde, folgje se de tekst- en papierkleuren fan it dokumint. De A4-foarbyld wurdt direkt bywurke; de fisuele bewurker en live foarbyld litte itselde sidemeubilêr sjen. HTML pleatst it om it dokumint hinne en werhellet it boppe- en ûnderkant fan elk blêd by it printsjen of opslaan as PDF, mei de tekst derûnder ynstee fan ferburgen derûnder. It sidenûmer is it iene diel dat in printe HTML weilit: in browser fertelt de ynhâld net hokker side it printset (sjoch [KNOWN_LIMITATIONS](KNOWN_LIMITATIONS.md) ). Markdown ynhâld bliuwt ûnferoare: dizze wearden reizgje yn it stylprofyl, net yn 'e dokuminttekst. De presintaasje-editor sels bliuwt bewust sober en presintaasje-rjochte.

**Lettertypen: wat jo sjogge en wat jo eksportearje.** De list mei lettertypen kiest it gesicht OciDeck tekenet mei, foar sawol dokuminten as presintaasjes. Dêrûnder nimt **Gewenst lettertype (eksport)** de namme oan dy't de hûsstyl *eins* freget as dat net ien is OciDeck kin sjen litte — `Aptos`, bygelyks. It skerm hâldt it gesicht fan 'e list as in ferfanger; in eksport neamt it oanfrege gesicht earst, dus Word, LibreOffice of in browser dy't it lettertype it echte gesicht toant (de HTML-eksport skriuwt it foaroan yn 'e lettertypestapel, Word en LibreOffice krije it yn harren stilen, en de PDF nimt allinich syn klasse, serif of sans). Lit it leech en skerm en eksport brûke itselde gesicht. De namme wurdt kontrolearre as jo typen - letters, sifers, spaasjes, punten en keppeltekens - om't it yn in stylblêd telâne komt. It dokumintoerflak foeget in **Kopletter** ta: it gesicht fan 'e kopteksten fan in dokumint, mei *Zelfde als de tekst* derfoar, en syn eigen **Gewenste kopletter (eksport)**. Dia's lêze noait it gesicht fan 'e koptekst; in apart koptekstlettertype is in dokumintfeit. In ymportearre Word of LibreOffice dokumint follet dizze foar jo yn, sjoch [In wurd ymportearje of LibreOffice dokumint](#importing-a-word-or-libreoffice-document). *(Tafoege 2026-09-19, #2119.)*

De kleuren fan it profyl drage ek de **tabelstyl**: de rânestyl ( *Lijnen (horizontaal)*, tinne horizontale rigels op 'e manier fan in setboek, *Omrand (folslein* yn in fakje), of *Gjin rânen* hielendal gjin rânen), de rânekleur, **sebrastriping** mei in eigen kleur, de **selopvulling** yn px, en in **aksintregel ûnder de koprige**. It is in hûsstyl, gjin opmaak per tabel: elke tabel yn in dokumint of presintaasje folget it stylprofyl dat op dat stuit jildt. In bare `.md` draacht dy tabelstyl net. Iemand dy't it iepenet wylst in oar profyl aktyf is, sjocht de tabellen yn dat lokale profyl, net yn 'e styl fan' e stjoerder. In `.ocideckstyle` bestân draacht it heule profyl, ynklusyf de tabelstyl. In `.ocideck` pakket set de styl neist de markdown yn `ocideck-style.json`: OciDeck brûkt it foar dizze presintaasje en lit it globale profyl fan 'e ûntfanger mei rêst. De CSS yn it pakket is der foar Marp. In âlder pakket sûnder dat bestân folget it lokale profyl. Sjoch [FILE_FORMAT](FILE_FORMAT.md). It skriuwflak, de foarbyld, de HTML-eksport en de LaTeX-eksport tekenje, hokker styl dan ek fan tapassing is.

Foar in hantekeningsblok of in oare tabel dy't as gewoane tekst lêzen wurde moat, kies **Blanco tabel** boppe dy tabel yn 'e fisuele bewurker. OciDeck behâldt de útrjochting fan 'e tabel en brûkt de lichemstekst fan it dokumint sûnder rânen, koptekstopfoling of sebrastriping. **Tabel yn hússtyl** herstelt de dokumintstyl foar dy tabel. De kar giet mei de Markdown en jildt foar de dokumintfoarbyld en eksport.

In tabel dy't breder is as de romte dy't deroan jûn wurdt, wurdt net ôfsnien en ek net fan 'e side ôfrûn: de kolommen nimme har natuerlike breedte oan salang't se passe, en wurde oars proporsjoneel lytser makke oant de tabel binnen de mjitte sit.

Under *Ynstellings → Algemien → Dokumintstyl* kinne jo in **standert dokumintstyl** ynstelle foar dokuminten dy't har eigen styl net kieze, en **Dizze styl ôfdwingen** ynskeakelje om dy iene styl oeral as hûsstyl te brûken, wêrby't de styl fan elk dokumint negearre wurdt `theme:`. Beide binne allinich werjaan-en-eksportearje-keuzes - se skriuwe neat yn in bestân; allinich de knop Styl per dokumint yn 'e bewurker docht dat. Ofdwingen is beskikber as in standertstyl ynsteld is.

Foar in HTML-eksport, OciDeck jout de oploste effektive styl (ôftwongen styl, dokumintkar, dan standert) troch oan de renderer. Markdown eksport bliuwt Markdown ynhâld ynstee fan in styldrager.

<a id="exporting-a-document"></a>

### In dokumint eksportearje

**Eksportearje is net Bewarje.** Bewarje skriuwt jo byte-trouwe orizjineel; **Eksportearje** makket in *ôflaat, redigearre kopy foar in ûntfanger* op in **nij** bestân, en rekket jo boarne nea oan. It eksportdialoochfinster freget om twa dingen:

Foardat jo in bestimming kieze of in download begjinne, OciDeck kontrolearret de konfigurearre privacy-eksportregel tsjin bepaalde befiningen yn it boarnedokumint. De standertregel **Warskôgje foar eksport** freget jo om in eksport te befêstigjen mei befiningen dy't jo net hawwe beoardiele. **Eksport blokkearje** wegeret it, sels as **Redacted** selektearre is: ferwiderje de fûne gegevens út it dokumint of feroarje de regel bewust ûnder *Feiligens*. Dizze eksportkontrôle rint ek as privacykontrôles by it bewurkjen útskeakele binne. It bewarjen fan it orizjineel bliuwt beskikber.

- **Foar wa** - it profyl. **Folslein** lit alles lêsber útsein wat jo sels markearre hawwe om wei te litten; **Geredigearre** ferwideret alles wat de privacykontrôle fynt. It keazen profyl wurdt skreaun yn 'e bestânsnamme fan' e eksport, sadat in betizing tusken de twa sichtber is. As de privacykontrôle útskeakele is (ûnder Befeiliging), seit it dialoochfinster it dúdlik: in redigearre kopy is dan net eins kontrolearre op persoanlike gegevens.
- **Hokker formaat** -**Markdown ( `.md`)** is in redigearre kopy fan 'e gewoane tekst dy't iepenet yn elke Markdown lêzer; **HTML** is ien selsstannich HTML-bestân mei echte tekst, kopteksten en alt-teksten dy't iepenet yn elke browser sûnder ynternet, mei syn tabellen, wiskunde, Mermaid diagrammen en grafiken dy't op har plak werjûn wurde - it bestân is net kontrolearre op tagonklikens, dus de belofte hâldt op by wat it is, net wêr't it oan foldocht *(korrizjeare 2026-11-03)*; **PDF** is in ôfmakke blêd mei in echte tekstlaach (sjoch hjirûnder); **LaTeX ( `.tex`)** is in LaTeX- `article` dokumint - wiskunde ( `$...$`/ `$$...$$`) giet native troch, en ôfbyldings wurde ferwiisd troch in relatyf paad (hâld se neist de `.tex`). Taaklisten hâlde oankrúste en net-oankrúste fakjes apart, en nûmere listen behâlde har keazen startnûmer, ynklusyf yn nestele listen. GFM-kolomútrjochting en de tabelkleuren, rânen, sebrastriping, selpadding en koptekstaksintregel fan 'e dokumintstyl wurde ek yn 'e LaTeX-boarne skreaun. Koptekst- en fuotteksttekst bliuwt inline stipe. Markdown (fet, kursyf, koade, trochstreke en feilige keppelings) en brûkt de tekst- en eftergrûnkleuren fan 'e bân; ynfoege dokumintfjildwearden bliuwe letterlike tekst. Kompilearje mei `pdflatex` of `xelatex` mei in standert TeX Live-ynstallaasje. *(Tafoege 2026-08-07; list-, tabel- en dokumintbânpariteit korrizjeare 2026-08-22.)*  **ePub ( `.epub`)** is in EPUB 3-dokumint mei opnij te streamen tekst foar e-readers, tablets en tillefoans - de kopteksten wurde de navigaasjebeam, de notysjes sitte efteryn as in nûmere list, en ôfbyldings reizgje as aparte bestannen binnen de ePub. De tekst is lêsber XHTML yn in ZIP, dus in redigearre wearde dy't der dochs yn glydt is dêr like lêsber as yn 'e `.md`. *(Tafoege 2026-08-24, #1761.)*  **ODT ( `.odt`)** is in OpenDocument Text-bestân dat iepenet yn LibreOffice of Word - bewurkber, mei native fuotnoten en kopteksten dy't oersjochnivo's drage. It is de iepen tsjinhinger fan in Word-bestân. *(Tafoege 2026-08-24, #1768.)*  **Word ( `.docx`)** is in WordprocessingML-dokumint dat iepenet yn Word, Pages en LibreOffice— bewurkber, mei native fuotnoten en kopteksten dy't oersjochnivo's drage, lykas de ODT derneist. Wat ferskilt is it lot fan in Mermaid diagram of in formule: Word hat nearne om har boarne te pleatsen, dus wurde se yn it bestân rasterisearre as ôfbyldings mei 300 dpi op kolombreedte. As ien net rendert, komt de boarnetekst yn in kodeblok telâne ynstee fan in gat te litten - deselde opset as de PDF-eksport. *(Tafoege 2026-09-10, #1918.)*

  *(Korrizjearre 2026-08-30: dizze list neamde fjouwer formaten, wylst it eksportdialoochfinster seis oanbean hat sûnt 2026-08-24. ePub wie allinnich yn 'e Nederlânske fariant skreaun, dêr't de folgjende `make translate-docs` run it oerskreaun hie - in nij formaat heart earst yn dizze Ingelske boarne. Wer korrizjearre 2026-09-10: de list sei doe seis, wylst it dialoochfinster sân oanbean hie sûnt #1918 - Word hie nea ien fan beide farianten berikt, en allinnich de CHANGELOG hie it.)*

<a id="the-pdf"></a>

#### De PDF

**De tekst bliuwt tekst.** Dit is net deselde PDF dy't in *presintaasje* eksportearret. De PDF fan in presintaasje is ien bitmap per dia: neat om te selektearjen, neat om te sykjen, neat dat in skermlêzer lêze kin. De PDF fan in dokumint is **typearre** - de tekst is echte tekst, dus jo kinne it selektearje en kopiearje, it sykje en it lûdop foarlêze litte, en de kopteksten wurde de blêdwizerbeam dy't de measte lêzers yn in sydpaniel sjen litte. *(Tafoege 2026-08-20.)*

**Wat it befettet.** De sidegrutte, marzjes en bleed dy't jo ynstelle ûnder *Ynstellings → Algemien → Side-ynstelling eksportearje*; de koptekst- en fuottekstbân fan it stylprofyl, ynklusyf it sidenûmer en de klassifikaasjemarkering; jo `---` [side wurdt ûnderbrutsen](#inserting-a-page-break) as echte nije blêden, en in nij blêd per haadstik as *Nij haadstik op in nije side* oan is; de ynhâldsopjefte mei sidenûmers en klikbere yngongen; keppelings wêrop jo kinne klikke; ôfbyldings ynbêde yn it bestân sels. In markearre dokuminttiidline hâldt syn tiidsline, kolomlabels, evenemintkaarten en metadata yn PDF en streamende HTML; it is net platmakke yn in nûmere list of in gewoane tabel. *(Bywurke 2026-08-22.)*

**De koptekst- en fuottekstbân draacht syn Markdown**, itselde as op it skerm en yn 'e HTML-eksport: `**VERTROUWELIJK**` printet fet, net mei de asterisken deromhinne. Kopteksten printsje fet, en in bloksitaat krijt itselde tinted paniel mei in aksintregel dat de dokumintwerjefte op it skerm toant. As it logo-bestân te lyts is foar de grutte wêrop it pleatst is, seit de eksport dat nei it skriuwen, en neamt de pikselgrutte fan it bestân en de breedte dy't skjin printe wurde soe; it kin gjin details tafoegje dy't net yn it bestân steane. *(Tafoege 2026-08-21.)*

**Formules, diagrammen en grafiken wurde tekene** - as fektorkeunst, net as ôfbyldings, sadat se skerp bliuwe by elke ynzooming en de tekst dêryn (de titel fan in grafik, de asslabels, de leginde) echte tekst bliuwt. Grafiken wurde tekene troch deselde generator dy't de HTML-eksport en de dokumintwerjefte op it skerm brûke, sadat de trije oerienkomme troch konstruksje. Mermaid Diagrammen en formules wurde ien kear werjûn wylst de eksport rint. *(Tafoege 2026-08-20.)*

As ien fan harren net tekene wurde kin, printet de PDF syn **boarne** yn in monospaced blok mei in rigel derboppe dy't seit wat it is, ynstee fan in lege romte te litten - wa't it diagram nedich hat, sjocht teminsten wat dêr wêze moat. Dat bart as de sifers fan in diagram yn in eksterne wize libje `data/*.json` dy't net reizge is, as in diagram of formule net rendert, en altyd op 'e **webbuild**, dy't gjin ferburgen renderer foar har hat. In formule op syn eigen rigels ( `$$…$$`) wurdt tekene as in blok; in formule yn in sin ( `$…$`) wurdt tekene as inline vektorkeunst en streamt mei de omlizzende wurden. As dy inline-tekening mislearret, `$…$` bliuwt syn boarne lêsber yn 'e sin ynstee fan in lege gat te wurden. *(Bywurke 2026-08-22.)*

**Wat it net befettet.**  **Fuotnoten komme efteroan**, net ûnderoan it blêd: hokker notysje op hokker side telâne komt, wurdt pas dúdlik nei de opmaak, en dan is it blêd ynsteld. De LaTeX-eksport set se wol ûnderoan.

**It lettertype is net it lettertype fan jo dokumint.** De PDF wurdt ynsteld yn in serif of in sans, ôfhinklik fan hokker jo stylprofyl brûkt, mar net yn it krekte lettertype - deselde line dy't de LaTeX-eksport tekenet, wêrtroch it lettertype ek oan de compiler oerbliuwt. Wat reizget is de struktuer en de side-opset, net de typografy fan dit skerm.

**Tekens bûten Latyn-1.** Poalsk, Gryksk en Syrillysk wurde dekt troch in bondele lettertype. Alles dêrbûten - Sineesk, Japansk, Koreaansk, Arabysk, Hebrieusk - hat gjin foarm beskikber en soe sûnder kleie út 'e tekstlaach ferdwine. It ferdwynt net stil: de eksport seit hokker tekens net ynsteld wurde koene en suggerearret HTML of LaTeX, dy't beide se behannelje.

De HTML-rûte nei in PDF wurket noch altyd: iepenje de eksportearre HTML en printsje it út jo browser ( *Bewarje as PDF* ). OciDeck docht gjin belofte oer de tagonklikens fan in PDF dy't op dy manier produsearre is - dat is it wurk fan 'e browser.

Elke eksport rint troch deselde privacyprojeksje (OciWacht) as in presintaasje-eksport, dus wat oerbliuwt is de redigearre ynhâld, nea de rûge boarne.

<a id="page-size-margins-bleed-and-writing-width"></a>

### Sidegrutte, marzjes, ôfrin en skriuwbreedte

Under *Ynstellings → Algemien → Side-ynstellingen eksportearje* ("Eksportearje side-ynstelling") kieze jo de **sidegrutte** en de fjouwer **marzjes** yn millimeters. De grutte wurdt keazen yn trije dielen - de **searje** (A foar dokuminten, B foar posters en boeken, C foar enveloppen), it **getal** (0 oant en mei 10, oanjûn mei syn ôfmjittings, dus `B7 — 88 × 125 mm` ynstee fan in bleate râne `B7`) en de **oriïntaasje** (portret of lânskip). Dat omfettet alle 66 ISO 216-gruttes; oant 2026-08-16 wie de ynstelling in inkele útklaplist mei tsien mienskiplike formaten, sadat elkenien dy't printe op B1 of C6 dêr net komme koe. *(Wizige 2026-08-16.)*

Grutte en marzjes bepale it wurkblêd wêr't de eksport op telâne komt: de HTML krijt in `@page` regel fan harren, dus printsjen of *Bewarje as PDF* fanút de browser komt út op it keazen formaat, en de LaTeX-eksport set deselde grutte yn `\documentclass` en `geometry`. De standert is A4 mei 25 mm boppe en ûnder en 20 mm lofts en rjochts - fanôf 2026-08-16 jilde dy 20 mm ek foar de LaTeX-eksport, dy't oant doe stillein 25 mm rûnom hold en sa in oar wurkblêd produsearre as de HTML fan itselde dokumint. Yn fisuele modus wurdt de keazen grutte werjûn yn 'e rjochter ûnderhoeke, sadat jo kinne sjen wêr't jo nei skriuwe wylst jo skriuwe; dy hoeke is in bewustwêzensindikator, en de [Siden-werjefte](#the-editor-visual-source-and-pages) is wêr't jo it dokumint eins op wurkblêden falle sjogge.

**Afloop voor de drukker** ("Bleed for the printer") is it millimeterfjild ûnder de marzjes, en it is **0,** útsein as jo it ynstelle. Mei in bleed wurdt de side oan alle kanten safolle grutter as it keazen formaat, en it tekstblok ferskowt lâns sadat it syn plak hâldt relatyf oan de snijline; inket dy't nei de râne rint, rint dan *troch* wêr't de printer snijt, ynstee fan in wyt stikje efter te litten as de knip in hier ôf lânt. Trije millimeter is wat in printer meastentiids freget. It berikt beide paginearre útfier: de HTML-eksport skriuwt it fergrutte wurkblêd yn syn `@page` regel (mei in `bleed` deklaraasje derneist foar motors dy't CSS Paged Media kenne), en de LaTeX-eksport stelt `paperwidth`/ `paperheight` yn fia `geometry`. Yn 'e sidenwerjefte wurdt de bleed tekene as in râne om it wurkblêd mei de snijline markearre, sadat jo kinne sjen wat fuortsnien wurdt.

Twa dingen om deroer te witten. **Der binne gjin snijmerken** - gjin útfierpaad stjoert se út, dus OciDeck biedt gjin skeakel dy't printwurk belooft dat nimmen leveret; fertel jo printer wat de snijgrutte is. En de ôfloop is in **app-brede** ynstelling, útsein as jo it yn it dokumint sels opnimme (sjoch hjirûnder): as it ienris ynsteld is, jildt it foar elk folgjend dokumint dat jo eksportearje oant jo it weromsette nei 0. Om te foarkommen dat dat stil bart, wurdt in ôfloop net-nul werjûn neist de sidegrutte yn 'e rjochter ûnderhoeke fan' e fisuele bewurker. *(Tafoege 2026-08-16.)*

De **skriuwbreedte** derneist ( *Schrijfbreedte-editor*: smel 860 px, standert 1100 px, breed 1400 px) giet net oer de eksport, mar oer jo eigen skerm - hoe breed de lêskolom yn Visual is. Smel lêst rêstiger, breed brûkt in grut skerm. It is allinich in werjeftekeuze en berikt noait jo bestân.

<a id="width-and-zoom-while-you-write-added-2026-08-18"></a>

#### Breedte en ynzoomje wylst jo skriuwe *(tafoege 2026-08-18)*

*Hokker* breedte fan tapassing is in kar yn 'e arkbalke fan 'e dokumintbewurker ynstee fan yn 'e ynstellings - it is in kar dy't jo meitsje wylst jo wurkje, net ienris foaroan:

- **Paginabreedte** (paginabreedte) — de tekstbreedte fan it blêd. Allinnich hjir betsjutte de stippele pagina-einlinen wat, om't allinnich hjir in rigel op it skerm wikkelt dêr't er op papier wikkelt.
- **Leeskolom** (lêskolom) - de breedte fan 'e ynstelling hjirboppe, foar skriuwen sûnder oan it blêd te tinken.
- **Folsleine breedte** (folsleine breedte) — it hiele finster, foar in brede tafel of in twadde skerm.

Bûten *Paginabreedte* wurde de side-einlinen net tekene: se soene nei eat wize dat net bart. De knop seit it ynstee fan stil te wurden.

Njonken it sit de **zoom** (− / +, mei it persintaazje sels as de knop werom nei de werklike grutte) en **Cmd/Ctrl +**, **−** en **0** as fluchtoetsen. Yn Visual skaalt it de tekst *en* de kolom, sadat de rigelomloop - en dus elke side-ein - krekt sa bliuwt as op papier. Yn 'e sidenwerjefte skaalt it it wurkblêd sels; de yndieling derop feroaret net.

<a id="letting-the-page-setup-travel-with-the-document"></a>

#### De side-opset mei it dokumint reizgje litte

De boppesteande ynstellings binne wat jildt foar in dokumint dat net oars seit. Dat is prima foar deistich wurk, en ûngemaklik op it momint dat in dokumint *bedoeld* is foar in bepaald blêd: jou it `.md` oan in kollega waans ynstellings A5 sizze, of oan in printer, en it komt út op harren formaat ynstee fan dy fan jo. Sa kin in dokumint syn eigen side-opset hawwe. *(Tafoege 2026-08-17; oant doe wie neat hjirfan nei it bestân skreaun.)*

De kontrôle is de grutte-yndikator yn 'e rjochter ûnderhoeke fan it skriuwflak - dejinge dy't bygelyks sjen lit. `A4 · 25/25/20/20mm` It is no klikber, en it fertelt jo ek **wêr't de hjoeddeiske ynstelling weikomt**: mei in pinne en in kleurde râne as it dokumint sels it draacht, gewoan as it fan jo ynstellings komt. Klik derop en OciDeck freget ien kear, yn in dialooch, foardat der wat dien wurdt: *Yn dit dokumint* wurdt de hjoeddeiske grutte en marzjes yn it bestân skreaun, en *Ut it dokumint halen* wurdt se wer fuorthelle, sadat jo ynstellings jilde.

Wat yn jo lânt `.md` binne twa rigels fan gewoane frontmaterie:

```
---
papersize: a4
geometry: top=25mm,bottom=25mm,left=20mm,right=20mm
---
```

Dy binne net OciDeck 's eigen útfining - it binne de kaaien dy't **Pandoc** lêst, sadat elkenien dy't jo dokumint fia har eigen ark útfiert deselde pagina krijt sûnder OciDeck Neat oars wurdt oanrekke: elke foarkant dy't jo mei de hân skreaun hawwe bliuwt krekt sa't it wie, en as jo de opset opnij brûke, wurdt it bestân weromjûn nei de bytes dy't it earder hie. In dokumint dat jo noait fêstpinne hâldt hielendal gjin foarkant.

Mei in ôfrinnende tekst, of op in lânskipsblêd, sjogge de linen der oars út - de papiernamme *wurdt* weilitten en it blêd wurdt yn millimeters skreaun, om't "A4" net wier wêze soe foar in blêd dat fergrutte is foar de printer, en `papersize:` dêr't gjin manier is om "lânskip" te sizzen:

```
---
geometry: paperwidth=216mm,paperheight=303mm,top=28mm,bottom=28mm,left=23mm,right=23mm
---
```

Dat is A4 (210 × 297 mm) mei 3 mm oan elke kant. Wannear OciDeck iepenet sa'n bestân opnij, it herkent it fergrutte blêd en toant it as *A4 · +3mm*.

**Eksportearjen nei `.md` nimt altyd de side-ynstelling mei.**  *(Tafoege 2026-08-17.)* De eksportearre kopy - in nij bestân, jo eigen dokumint wurdt nea oanrekke - iepenet mei dizze twa rigels, ynfold mei de ynstelling dy't op dat stuit jildt. Jo hoege it dokumint net earst fêst te pinnen: as de grutte en marzjes fan jo ynstellings komme, wurde se dochs yn 'e eksport skreaun, om't de persoan dy't it ûntfangt jo ynstellings net hat. Wat jo seagen is wat se printsje. De **styl** is it iene ding dat net dizze kant op reizget - in styl is in profyl dat op jo masine libbet, dus ynstee fan syn namme te ferstjoeren OciDeck jout de styl wer yn 'e eksportearre HTML of `.tex` himsels.

Twa beheiningen dy't it wurdich binne om te witten foardat jo derop fertrouwe. **Allinnich wat yn it bestân sit, reizget** - it fêstpinnen fan in dokumint pinnet de skriuwbreedte, it haadstikpagina-ein of de styl net fêst, en it feroaret neat oan dokuminten dy't jo earder fêstpinne hawwe. En **in fêstpinned bleed- of lânskipdokumint behâldt op it stuit syn marzjes en bleed, mar nimt syn formaat fan 'e iepenmasine**: in A4-plus-3 mm dokumint iepene wêr't de ynstelling seit dat A5 op A5 plus 3 mm leit, en de hoeke-yndikator lit de pinne net sjen foar dy dokuminten. Pandoc lêst it bestân korrekt; it is OciDeck 's eigen lêzing dy't hjir ûnfolslein is, en it is opnommen as in iepen punt yn [FILE_FORMAT.md](FILE_FORMAT.md) §14.8.

<a id="a-table-of-contents"></a>

### In ynhâldsopjefte

De knop **Ynhâldsopjefte** ("Ynhâld") op de ynfoegbalke set ien rigel yn jo dokumint by de kursor:

```markdown
<!-- toc -->
```

Dat is alles - de list sels wurdt net opslein. Mei opsetsin: in ynhâldslist dy't yn it bestân bewarre wurdt, wurdt ferâldere op it momint dat jo in koptekst omneame, en dan komt it bestân net mear oerien mei himsels. OciDeck werkennet de marker en bout de list elke kear opnij op, út 'e kopteksten dy't op dat stuit oanwêzich binne (H1 oant en mei H3). De fisuele modus en de foarbyld litte it fuortendaliks sjen; alle oare Markdown De lêzer sjocht in HTML-kommentaar en negeart it.

By eksport krijt elk formaat de foarm dy't dêr heart. **HTML** hâldt de marker en jout in klikbere list derûnder wer. **Markdown** eksportearje lit de marker falle en skriuwt de list op syn plak, om't in ûntfanger bûten OciDeck hat gjin gebrûk foar in marker. **LaTeX** feroaret de marker yn `\tableofcontents` en lit TeX de ynhâld sels bouwe, mei sidenûmers. De list wurdt generearre *nei* de privacyprojeksje, dus in koptekst dy't fuorthelle is út 'e redigearre kopy is ek net oanwêzich yn 'e ynhâld fan dy kopy.

<a id="filling-in-a-form"></a>

### In formulier ynfolje

In dokumint dat in formulier befettet (sjoch FILE_FORMAT §14.14) iepenet op it ljepblêd **Ynfolje** ynstee fan de bewurker. De side toant de titel, wat de auteur boppe de fragen skreaun hat, de meidieling oer jo gegevens, en dan elke fraach mei syn eigen ynfier: in rigel foar in koart antwurd, in grutter fakje foar in ferhaal, radioknoppen foar ien kar, seleksjefakjes foar ferskate, in list of in tabel wêr't jo rigen oan tafoegje kinne, in datum mei in kalinder, en in fakje dat jo oankrúsje om tastimming te jaan. Der binne gjin markers sichtber.

Under elke fraach fertelt de side jo wat der noch mis is, yn gewoane wurden en seit wat jo deroan dwaan kinne - "Jo hawwe 90 wurden skreaun; teminsten 150 binne nedich" - en telt as jo typen ( **Wurden: 90 (teminsten 150, maksimaal 300)** ). In fereaske fraach dy't jo noch net oanrekke hawwe, wurdt net read markearre; it is ienris as jo der west hawwe of dernei sprongen binne. Boppe-oan seit de side hoefolle dingen der noch oer binne foardat jo kinne ferstjoere, mei in knop foar elk dy't jo nei de fraach bringt; elke seksjekop lit sjen oft it dien is.

In fotofraach hat in knop **'Foto tafoegje'** as it dokumint bewarre is. De foto wurdt skjinmakke foardat er yn it dokumint komt - de posysje, tiid en apparaat wurde derút helle sûnder de ôfbylding opnij te kodearjen, en de side fertelt jo wannear't lokaasjegegevens fuorthelle binne - en op echtheid kontrolearre, sadat in bestân dat allinich foardocht as in foto wurdt wegere. It wurdt opslein as `images/<question>-<number>`, nea ûnder de orizjinele bestânsnamme. Wêr't it formulier derom freget, beskriuwe jo wat der op 'e foto stiet en sizze jo fan wa't it is. In HEIC-foto kin hjir net kontrolearre of skjinmakke wurde en wurdt ferstjoerd sa't er is; de side seit dat.

Alles wat jo typen giet direkt yn it dokumint: allinnich it diel tusken de antwurdmarkers feroaret, alles oars bliuwt byte foar byte sa't de auteur it skreaun hat. **Undo** nimt in hiel wurd tagelyk per fraach werom, en **Visual** en **Source** litte itselde dokumint sjen. In formulier dat skansearre is - in slútmarker is fuort - kin net ynfold wurde; de pagina seit wêrom en biedt oan om nei de boarne te gean.

**Wolle jo it besykje?** De repository hat in foarbyldformulier yn `examples/forms/` ( `recept.nl.md`, `recept.en.md`): in reseptynstjoering mei alle soarten fragen, ynklusyf foto's en in tastimmingsfak. Kopiearje it, iepenje de kopy en it iepenet by **Ynfolje**. Iepenje it lege orizjineel earst ien kear (yn deselde sesje) sadat OciDeck ûnthâldt it publisearre formulier foar de folgjende stap.

**Dyn ynstjoering bewarje.** Underoan de side makket **"Ynstjoering bewarje as zip…"** ien zip-bestân mei dyn antwurden en foto's, dy'tsto nei de organisator e-postest. De knop is der altyd: wylst der noch wat iepen is, lit it sjen wat der bart, ynstee fan op te slaan. De zip befettet `submission.md` (dyn ynfolde formulier), de foto's en in lyts bestân `manifest.json` dat oanjout ta hokker formulier en ferzje de antwurden hearre en in kontrôlesom fan elk bestân befettet, sadat de organisator it kin ferifiearje mei `sha256sum`. Neat oer dyn apparaat giet deryn. De foto's wurde nochris skjinmakke by it fuortgean, sels as jo sels in bestân yn 'e `images` map pleatst hawwe. De organisator hat it formulier krekt nedich sa't it publisearre is: OciDeck ûnthâldt it fan it momint dat jo it lege formulier iepene hawwe; as jo letter in healfol dokumint opnij iepenje, freget it jo om it orizjinele bestân te kiezen dat jo ûntfongen hawwe. It wegeret in formulier wêrfan de tekst bûten de antwurden feroare is.

**Bewarje it fersegele.** As de organisator jo in **bondelbestân** ( `….bundle.json`, neist it formulier) en in **fingerprint** (yn 'e útnoeging, net yn it bondelbestân) stjoerd hat, makket **"Bewarje fersegele..."** in *fersifere* triem, `….zip.age`, dy't allinich de organisator - elkenien dy't de bondelnammen neamt - iepenje kin. OciDeck freget om it bondelbestân, dan om de fingerprint, en kontrolearret oft it bondel echt is fan wa't de útnoeging seit, krekt foar dit formulier is, net ferrûn is, en net âlder is as in bondel dy't jo al fan dizze organisator krigen hawwe. Allinnich dan wurdt alles fersegele, en it berjocht seit dêrnei wa't it iepenje kin. OciDeck ûnthâldt de bondel en fingerprint foar dit formulier oant jo it slute, sadat in twadde ynstjoering net opnij freget; it *heechste folchoardernûmer dat it sjoen hat,* ûnthâldt it foargoed, sadat in organisator - of immen dêrtuskenyn - jo gjin âlde bondel kin jaan dy't noch immen neamt dy't fuortgien is. It stoppet, en seit wêrom, wannear: de fingerprint is gjin fingerprint of past net yn 'e bondel; de bondel is feroare, heart ta in oar formulier of tekst, of is ferrûn; it formulier is sletten (de bondel neamt de lêste dei); of de ynstjoering is grutter as de organisator talit. De gewoane zip bliuwt derneist beskikber. **Net yn 'e webferzje:** de fersiferingsbibleteek rint dêr noch net, dus dêr wurdt de knop net oanbean.

**Yntsjinje fia OciServe As** jo in **útnoegingslink** krigen hawwe (begjint `https://` bygelyks mei `…/api/v1/intake/forms/…`), iepenje dizze dan mei **Uitnodiging iepenje…** op it wolkomskerm - ynklusyf yn 'e webferzje, wêr't it formulier in gewoan dokumint yn in ljepblêd wurdt. Op in gewoane kompjûter bewarje jo it formulier as in `.md` bestân; OciDeck pleatst in lyts `….md.intake.json` bestân derneist mei allinnich *ferwizings* (hokker server, hokker formulier, hokker ynstjoering) - gjin koades, gjin kaaien. Folje it formulier yn lykas gewoanlik en kies **Ynstueren fia OciServe...** op it ljepblêd Ynfolje. Dy knop ferskynt allinich op in dokumint dat fan in útnoeging komt. It finster lit earst sjen wêr't it hinne giet - hokker server, hokker formulier, hoe lang de organisator it bewarret - en ferstjoert it allinich nei't jo it befêstigje. By elke stap dy't de yntsjinning oanrekket (yntsjinje, trochsette, korrigearje, weromlûke) OciDeck freget om jo **e-mailadres** en de server stjoert in **ienmalige koade**; dy koade bewiist allinich dat jo de postfak berikke kinne - it is gjin akkount, in wachtwurd of in kaai. Nei it yntsjinjen krije jo in **weromlink** per e-post; it iepenet jo yntsjinning tegearre mei in nije koade - de link allinich is gjin kaai en kin feilich bewarre wurde. As in **korreksjeronde** iepen is, stjoere jo in nije ferzje yn; eardere ferzjes bliuwe op 'e server. **Inzending intrekken…** ferwideret it út 'e organisearder. As der wat mislearret - server útskeakele, koade ferrûn - seit it finster dat neat opnommen is en jo wurk feilich is yn jo dokumint; it opslaan as in zip-bestân en it sels ferstjoere bliuwt altyd mooglik.

**Eardere ynstjoeringen yn 'e browser.** Iepenje de weromlink en ferifiearje jo e-mailadres mei in nije koade. Jo kinne eardere ynstjoeringen weromhelje en de formulierferzje besjen dy't jo yntsjinne hawwe. Jo kinne opnij in ûntfangstbewiis oanfreegje fan 'e ynstjoering as jo it orizjineel ferlern hawwe.

<a id="receiving-submissions-organiser"></a>

### Untfangst fan ynstjoeringen (organisator)

De oare kant fan in formulier ûntfangt wat weromkomt. It is in opsjonele útwreiding: skeakelje **Ynstellings → Útwreidingen → Formulieren en ynzendingen yn** (it is standert útskeakele; it ynfoljen fan in formulier hat it noait nedich). It wolkomskerm hat dan in knop **Ynzendingen.**

1. **Kies in wurkromte** - in map wêr't de ynstjoeringen en it register bewarre wurde. OciDeck ûnthâldt it. Alles dêryn is in gewoan bestân dat jo ek sûnder lêze kinne OciDeck.
2. **Foegje it formulier ta** sa't jo it publisearre hawwe ( *Formulier tafoegje…*, in `.md` bestân). Elke ynstjoering wurdt kontrolearre oan 'e hân *fan dizze* tekst - nea oan 'e hân fan 'e regels dy't de ynstjoering sels befettet, dus in kopy fan in respondent dy't in regel ferswakke hat, feroaret neat. In publisearre ferzje feroaret nea: oare tekst ûnder deselde id en ferzje wurdt wegere; feroarje it formulier, feroarje it ferzjenûmer.
3. **Pakketten ymportearje** ( *Pakketten binnenhalen…*, de `.zip` en `.zip.age` bestannen dy't oankamen). In gewoane zip wurdt net fersifere ûnderweis; it finster seit dat. In **fersegele** triem ( `.zip.age`) wurdt iepene mei jo bewurkingskaai ( *Bewurkingskaai…*, hjirûnder) en fan dêrút is in gewoan pakket - de rigel seit *fersegele pakket iepene en ymportearre*. As it net iepene wurde kin, seit de rigel wêrom, en wurdt der neat ymportearre: der is noch gjin bewurkingskaai (meitsje of weromsette ien), de kaaisleutel kin net lêzen wurde (neat is besocht), de opsleine kaai is beskeadige, it pakket is fersegele foar de kaai fan in oar, of it is feroare of koart makke. In triem mei in `age` header wurdt nea oan de zip-lêzer oerlevere, en in zip wurdt nea oan de kaai oanbean. Elk triem krijt in rigel: *ymportearre*, *ymportearre, mar der binne punten om te besjen*, *se binne der al*, *gjin pakket. OciDeck kin lêze*, *formulier net tafoege* (foegje it earst ta) of *net bewarre*. Elke foto wurdt opnij skjinmakke en echt dekodearre; in bestân dat allinich foardocht as in foto wurdt markearre.

Under de knoppen listet it finster **elke ynstjoering**, de nijste earst: de kolommen dy't it formulier neamt `overview=` (in namme, in gerjocht) as titel, dan de status - *Om na te lopen* (om te besjen) as it in flater befettet, *Verwijderd* (wiske) as allinich it rekord oer is, oars de status fan it formulier - de ûntfongen dei en, as ynsteld, de ynlutsen dei. Iepenje in rigel om te sjen **wat der mis mei is**, yn gewoane wurden oer de respondent ("90 wurden; teminsten 150 nedich"), elk punt ûnder de namme fan syn fjild, mei in ikoan foar hoe serieus it is, en hokker formulier en ferzje it beoardiele is. De punten wurde elke kear opnij útwurke fanút wat der yn 'e wurkromte stiet: korrigearje de wurkkopy ( `submission.edit.md`) en it punt is fuort, mei in notysje dat it oardiel oer de wurkkopy giet.

Under in iepene ynstjoering binne syn **aksjes**:
- **Status feroarje** - in kar út 'e eigen list mei steaten fan it formulier ( `received`, `edited`, ...). Jo kinne gjin steat kieze dy't it formulier net neamt, en in wiske ynstjoering hat der gjin.
- **Ynlûke…** — fier de dei yn dat de respondent it ynlutsen hat (hjoed wurdt foarsteld). In ynlutsen ynstjoering komt nea yn it boek. **Ynlûking ûngedien meitsje** bringt it werom.
- **Wiskje…** — wisket de antwurden, de wurkkopy en de foto's út 'e wurkromte. Earst seit in befêstiging wat wiske wurdt en wat oerbliuwt: in **minimaal rekord** (it oantal, de dagen fan ûntfangst en tastimming en de status — en de fjilden dy't it formulier fan tefoaren yn syn oankundiging oankundige hat `keep-record`). It kin net ûngedien makke wurde. As it register net lêzen wurde kin, wurdt de ynhâld noch altyd wiske, en OciDeck seit dat de rige mei de hân oanpast wurde moat.
- **Iepen wurktekst** - ferbetterje in ynstjoering sûnder oan te reitsjen wat oankaam is. OciDeck makket `submission.edit.md`, in letterlike kopy, en iepenet *dat* yn in ljepblêd (de Postfak slút). Ferbetterje in antwurd, lit in namme wei; it formulier iepenet op **Ynfolje** lykas elk formulier. Wat oankaam ( `submission.md`) wurdt nea iepene foar bewurking. Werom yn 'e Postfak wurdt de ynstjoering opnij beoardiele op 'e wurkkopy - in punt dat jo reparearre hawwe is fuort, en de rigel seit dat it oardiel oer de wurkkopy giet - en jo kinne dan de status derfan ferpleatse. Feroarje de eigen tekst fan it formulier yn 'e wurkkopy en de Postfak seit it: dat is gjin antwurd.
- **Smyt wurkkopy fuort…** (allinich as der ien is) — werom nei wat oankaam is. De befêstiging seit wat giet (de wurkkopy en de ferbetteringen dêrfan, foargoed) en wat bliuwt (wat oankaam is, de foto's, it register), en freget jo om de wurkkopy earst te sluten as it noch iepen is yn in ljepblêd, oars soe it bewarjen it werombringe. De ynstjoering wurdt dan beoardiele op wat der wer oankaam is. It wurket ek foar in wurkkopy dy't net lêzen wurde kin, en dat is hoe't jo derút komme; nea foar in wiske ynstjoering.
- **Boek gearstalle…** — meitsje fan de akseptearre ynstjoeringen ien dokumint. Kies it formulier, in **haadstiksjabloan** (in gewoan `.md` bestân dêr't yn `{field-id}` stiet foar it antwurd op dat fjild), hokker **statussen** deryn geane (mei de `maker-approved` steat fan it formulier, dy is al oankrúst; oars is neat en kinne jo kieze), opsjoneel ien fjild om **op te sortearjen** en ien om op te **groepearjen**, en in namme. It boek wurdt skreaun as in **nij dokumint** yn 'e `book` map fan 'e wurkromte en nea oer in besteand dokumint; de foto's wurde derneist kopiearre as `images/<id>-<field>-<n>.<ext>`. In antwurd giet deryn as de Markdown it is, hiel; **in ynlutsen ynstjoering giet der noait yn**; in sjabloan dat in fjild neamt dat it formulier net hat wurdt wegere, wêrby't it fjild neamd wurdt. Wêr't it boek fan makke is - hokker ynstjoerings, ûnder hokker tastimming, en per foto syn fingerprint, syn makker en it bewiis dat it dêr ûnder wêze kin (de tastimming dy't de respondent joech, mei de hash fan syn tekst) - wurdt derneist skreaun yn `<name>.compile.json`, net yn 'e tekst. De kontrôle fan fermogenrjochten sjocht noch net nei de foto's fan in dokumint; dit registrearret it bewiis, sadat it der is as it dat docht. De sin dêrnei seit hoefolle haadstikken en foto's deryn gienen en hoefolle ynstjoerings ynlutsen of oerslein binne (in oare formulierferzje, of ûnlêsber), en biedt oan om it boek te iepenjen.
- **Makkerkontrôle…** — foardat in bydrage publisearre wurdt, sjocht de makker hoe't it der útsjen sil en seit oft it goed is (FORM_INTAKE.md §7.4). It is in **yntegriteitskontrôle**: in anonime respondent kin net autentisearre wurde, dus allinich in antwurd fan it adres dat de ynstjoering opjûn hat, befêstiget dat de bydrage fan dy persoan is. Trije stappen, elk op himsels: **Meitsje in kontrôledokumint oan en iepenje it,** makket it haadstik fan *dizze iene ynstjoering* fanút in haadstiksjabloan — deselde makker as it boek, sadat de makker sjocht wat der printe wurdt — en iepenet it yn in ljepblêd (de Postfak slút); jo eksportearje it as in PDF mei de gewoane eksport (kies it **folsleine** profyl: de ynhâld is fan 'e makker sels). **Skriuw e-post** iepenet in konsept yn jo e-postprogramma, adressearre oan it adres dat de makker yn it formulier opjûn hat (it earste e-postfjild dat ynfold is; jo kinne in oar typen), mei in koarte tekst en de dei om te antwurdzjen foar (twa wiken, jo kinne it feroarje); hechtsje de PDF sels ta. **Kontrôle ferstjoerd** stelt de status yn op `maker-check-sent`. As de makker 'akkoard' antwurdet, stel dan de status yn op `maker-approved` josels - kompilearje krijt standert allinich dy status. De konsept is yn jo ynterfacetaal; bewurkje it yn jo e-postprogramma. Net foar in ynlutsen of wiske ynstjoering, en **Kontrôle wurdt** allinich ferstjoerd as it formulier dy status hat. Elke aksje seit hoe't it gie. In register dat net lêzen wurde kin, wurdt nea oerskreaun.

**De redaksjekaai** ( *Redaksjekaai…*, ûnderoan de Postfak; it iepenet ek sûnder wurkromte). In organisearder hat ien kaai dy't fersegele ynstjoeringen iepenet en de bondels fan har formulieren ûndertekenet (FORM_INTAKE.md §5.9). It sit yn 'e kaaisleutel fan jo bestjoeringssysteem, dus der is neat te meitsjen op it web; dêr seit it finster dat en biedt neat.

- **Meitsje in redaksjonele kaai** - in stap dy't jo mei opsetsin nimme, nea stilswijend. It finster seit earst wat de kaai is en wat it kostet om him te ferliezen: elke ynstjoering dy't noch net ophelle is en allinich dêrfoar fersegele wie, wurdt ûnlêsber. Direkt dêrnei toant it de **herstelkaai** - 109 tekens yn groepkes fan fjouwer. Skriuw it op en bewarje it earne oars as dit apparaat.
- **Herstelkaai sjen litte…** en **Herstelkaai kontrolearje** — typ de herstelkaai werom yn. As it goed is, wurdt de kaai as *kontrolearre* markearre; dat is wat it publisearjen fan in formulier freget. In kaai dy't jo net kontrolearre hawwe, seit dat yn it oersjoch. It ferjout lytse letters, spaasjes en koppeltekens, en `I`/ `L` foar `1` en `O` foar `0`; de herstelkaai fan in *gearwurkingsidentiteit* wurdt as sadanich wegere.
- **Weromsette fan herstelkaai…** — allinnich as der noch gjin kaai is. In weromsette kaai telt as kontrolearre: wa't it ek ynfierd hat, hat it.
- **Kopiearje fingerprint** - wat jo in respondent jouwe fia in oar kanaal as de bondel sels.
- **Eksportearje as leeftydskaaibestân…** — skriuwt de kaai as in gewoan `age` kaaibestân (lêsber troch it `age` kommando), makke sadat allinich jo it lêze kinne. Dêrmei kin in fersegele bestân iepene wurde sûnder OciDeck.
- **Bewurkerskaart oanmeitsje…** — foar in **bewurker dy't by** it team fan in formulier komt: de eigener fan it formulier neamt se yn 'e bondel, sadat se de ynstjoeringen ek iepenje kinne. Typ jo namme yn, en dan **Kaart oanmeitsje**: it finster toant de kaart (in tekstregel om **te kopiearjen** en te ferstjoeren, per post as jo wolle) en de **fingerprint fan 'e kaart**. Jou dy fingerprint oan 'e eigener **op in oare manier as de kaart** — fia de tillefoan, persoanlik. De eigener typt it werom foardat hy jo tafoeget. De fingerprint beslacht de hiele kaart, net allinich jo ûndertekeningskaai, sadat nimmen dy't de kaart by him hat in oar adres kin ynruilje om jo ynstjoeringen te iepenjen.
- **Redaksjonele kaai wiskje…** — nei in befêstiging dy't opnij seit wat derby heart.

**In kaai wurdt nea oerskreaun.** As de kaaisleutel net lêzen wurde kin, OciDeck seit it en makket neat - in kaaisleutel dy't net antwurdet is gjin lege kaaisleutel - en itselde as wat opslein is net as in kaai lêzen wurde kin. Neat dat jo typen wurdt werhelle yn in berjocht.

**Team…** (ûnderoan de Postfak; hat in wurkromte nedich). It team fan in formulier bestiet út de bewurkers **neist josels** dy't yn elke bondel dy't jo ûndertekenje neamd wurde, sadat se de ynstjoeringen ek iepenje kinne. It is it bestân `team.json` yn 'e wurkromte, dus in dielde wurkromte dielt syn team. **Om in bewurker ta te foegjen**, meitsje se in kaart ( *Bewurkerskaart oanmeitsje…* yn har finster *Redaksjekaai…* ) en stjoere dy nei jo. Plak it en kies **Kaart kontrolearje**: it finster toant allinich harren namme. **Typ dan de fingerprint fan 'e kaart** dy't se jo *fia in oare rûte as de kaart* jûn hawwe - fia de tillefoan, persoanlik - en kies **Tafoegje**. De fingerprint wurdt jo net earst toand, mei opsetsin: it kopiearjen fan it skerm soe neat kontrolearje. It stoppet en seit wêrom, as de fingerprint net op 'e kaart past (de kaart is feroare, of is net fan wa't jo tinke), de kaart fan josels is, de bewurker der al is, it team fol is (in bondel neamt maksimaal 64 organisatoaren, jo ynbegrepen), of `team.json` net lêzen wurde kin (it wurdt allinnich litten). **Fuortsmite** freget earst en seit wat bliuwt: útnoegingspakketten dy't jo earder makke hawwe bliuwe sa't se binne oant jo in nije meitsje, en wat al foar dy persoan fersegele wie, bliuwt lêsber foar har. Meitsje in nij pakket nei elke feroaring: de bondel listet jo earst, dan de bewurkers yn 'e folchoarder wêryn't se tafoege binne, en seit *Neist jo yn 'e bondel: ...* yn it finster.

**Om ien te meitsjen is in wei werom nedich**: jo herstelsleutel werom typt, *of* in twadde bewurker yn it team.

**Meitsje in offline útnoegingspakket…** (ûnder de formulieren yn 'e Postfak). Dizze rûte is folslein offline: der is gjin server by belutsen en it pakket reizget per post, dielde skiif of in oare bestânsrûte. In respondent nimt gjin formulier op fertrouwen oan: de **bondel** seit oan hokker kaai om te fersegeljen en ta hokker tekst it heart, en wurdt ûndertekene mei jo redaksjekaai. Kies it formulier - **elke taal is syn eigen tekst en krijt syn eigen bondel** - de *namme foar de respondent* (it formulier syn `controller`, oars *Redactie* ) en *jildich oant* (de slútingsdei fan it formulier, oars in jier letter; nea foar de slútingsdei). **Meitsje in bondel** dy't `template.<language>.bundle.json` neist it formulier bewarre wurdt en de **fingerprint** fan jo ûndertekeningskaai sjen lit. Jou de fingerprint oan 'e respondent **fia in oare rûte as it bondelbestân** - bygelyks yn 'e útnoeging. De bondel allinich kin net sjen litte fan wa't it komt; de fingerprint kin dat wol. It opnij meitsjen fan ien makket in bondel mei it folgjende folchnûmer, oer it âlde; it nûmer rint troch de talen en ferzjes fan ien formulier, om't in respondent in leger nûmer wegeret as se sjoen hawwe.

Neat is ûndertekene, en it finster seit wêrom, wannear: der gjin brûkbere redaksjekaai is; **der is gjin wei werom** - de herstelkaai is net werom typd en it team hat gjin twadde bewurker (sûnder ien is elke ynstjoering ûnlêsber as dit apparaat stikken giet - *Redaksjekaai…*, *Team…* ); `team.json` kin net lêzen wurde; de namme is leech of langer as 80 tekens; *jildich oant* is gjin datum of leit foar de slútingsdei; of in bondel fan dit formulier yn 'e wurkromte kin net lêzen wurde, wêrtroch it folgjende folchnûmer ûnmooglik is om te witten. Slútingsdei en bewarperioade binne oernommen fan it formulier sels.

In ynstjoering komt binnen `submissions/<id>/` as `submission.md` en `manifest.json` byte foar byte sa't er oankaam plus syn foto's, yn ien stap: in crash lit nea in heale ynstjoering achter, en in ynstjoering dy't der al is wurdt nea oerskreaun. Ien mei in flater komt noch altyd telâne, mei de status `needs-fixing`, sadat jo der yn in kopy oan wurkje kinne; neat wurdt akseptearre of stilswijend fuortsmiten.

**Publisearje fia OciServe As** jo oanmeld binne by OciServe (deselde server as foar eLearning), de formulierenrige hat ek **Publiceren fia OciServe...** Jo kieze it formulier en de organisaasje, en folje yn wat de respondent sjocht: titel, doelen, privacytekst, hoe lang in konsept en in yntsjinne ynstjoering bewarre wurde, en oft korreksje neitiid tastien is (en binnen hoefolle dagen). Elke publikaasje is in **fêste ferzje**: in feroare tekst wurdt ferzje n+1, eardere ferzjes feroarje nea. It finster toant dan de **útnoegingslink** om te dielen - it wiist allinich nei it formulier en iepenet gjin ynstjoerings. De link bliuwt yn `forms/<form>/intake.json` 'e wurkromte en reizget mei de map.

**Ophalen van OciServe** hellet ynstjoeringen op oanfraach op - der is gjin eftergrûntaak en der wurdt neat frege. Per formulier rapportearret de rigel hjirûnder hoefolle nij, bywurke of ynlutsen binnenkamen en hoefolle mislearre binne; wat oankomt, komt troch deselde ymport as in zip en krijt deselde regels (it orizjineel wurdt nea oerskreaun). Hjirûnder in OciServe ynstjoering sitte trije serverknoppen: **Correctieronde openen...** (de respondint kin in nije ferzje yntsjinje; de âlde bliuwt), **Als behannele markeren** / **Weer as open markeren**, en **Opschonen op de server...** - dat freget om in befêstiging en wisket de ynstjoering allinnich op OciServe; wat yn jo wurkromte sit bliuwt en jo meitsje it apart skjin. As de server of jo rjochten mislearje, seit de knop dat der neat feroare is.

**De kassa** ( `overview.md`, *Register iepenen* ) is ien Markdown tabel mei in rige per ynstjoering: syn id, de kolommen dy't it formulier neamt `overview=`, de ûntfongen dei, de status, de dei fan tastimming, ynlutsen en wiskje-nei. It is in gewoan dokumint: bewurkje it mei de tabelbewurker, foegje jo eigen kolommen ta. As jo it brekke sadat it net mear lêzen wurde kin, OciDeck rapportearret it en lit it mei rêst ynstee fan oer jo wizigingen te skriuwen. Antwurden ferskine deryn as gewoane tekst, nea as keppelings of ôfbyldings.

<a id="converting-between-a-presentation-and-a-document"></a>

### Konvertearjen tusken in presintaasje en in dokumint

Jo kinne op beide manieren konvertearje, en it resultaat is **altyd in kopy yn in nij ljepblêd** - jo orizjinele bestân wurdt net oanrekke, en in befêstigingsdialooch seit wat ferlern giet foardat der wat bart:

- **Presintaasje → dokumint** makket de dia's flak ta ien streamend dokumint. De diastruktuer, it per-dia `_class`/tema, en de **segel** wurde weilitten: in konvertearre bestân is nij en hat gjin segel, om't in fersegele kopy in falske yntegriteitsclaim soe wêze.
- **Dokumint → presintaasje** stelt in diatelling foar (splitsing op kopteksten) en feroaret tematyske `---` ûnderbrekkingen yn dia-ûnderbrekkingen. De dialooch is earlik dat in presintaasje en in dokumint gjin perfekte spegel fan elkoar binne - de splitsing is in foarstel, gjin byeksje.

<a id="presenting-a-document"></a>

### In dokumint presintearje

*(Tafoege 2026-10-20, #2487.)*  **Presenteer-dokumint…** yn it ⋮-menu fan 'e dokumintarkbalke presintearret it dokumint sa't it is - net konvertearre dia's, mar de trochgeande tekst side foar side. De side-einden binne deselde dy't de eksport brûkt: in bloknivo `---` ûnderbrekt de side, en haadstikken begjinne allinich in nije side as de ynstelling *Nij haadstik op in nije side* oan is.

Foardat jo begjinne, selektearje jo hokker tabellen live bewurke wurde meie tidens de presintaasje; as neat oankrúst is, is alles allinich-lêzen. Yn 'e presintaasje iepenet **E** - of de knop *Tabel bewurkjen (E)* - de bewurkingsmodus foar de earste oanwiisde tabel op 'e pagina; **Esc** slút allinich de bewurkingsmodus, net de presintaasje. Wat jo typen bliuwt op jo eigen skerm oant de sel wurdt befêstige: allinich dan wurdt OciDeck skriuw de feroaring yn it dokumint (deselde sjirurgyske weromskriuwing as de foarbyld fan 'e boarne) en stjoer de bywurke werjefte nei it publyksskerm - mei in twadde werjefte dy't yn folchoarder folget; sûnder ien presintearje jo ien skerm.

By it fuortgean kiest de presintator eksplisyt wat der mei de sesje bart: **Bewarje yn dokumint**, **Bewarje as kopy** (in nij ljepblêd; it orizjineel bliuwt ûnoantaaste) of **Fuortsmite**. Sûnder bewurkingen ferskynt de kar nea en slút de presintaasje gewoan.

<a id="markdown-mode"></a>

## Markdown wize

It ikoan mei de arkbalkekoade wikselt de bewurker nei **Markdown modus**: de hiele presintaasje wurdt werjûn as ien Marp Markdown dokumint (deselde struktuer OciDeck skriuwt nei skiif). Brûk dit foar bulkbewurkingen, kopiearje-plakke fan in oar ark, of oanpassingen dy't rapper binne yn rûge tekst. Wikselje werom mei **Tapasse** (om de tekst werom te parsearjen yn typearre dia's) of **Annulearje** (fuortsmite jo bewurkingen en gean werom nei de fisuele bewurker).

As **Marp · Check syntaksis** ynskeakele is yn Ynstellings (de standert), kontrolearret in twadde statusbalke oft de boarne ek brûkt wurde kin troch Marp, de Markdown presintaasje-ark. Grien betsjut gjin bekend ferskil, oranje betsjut dat Marp it bestân kin renderje, mar guon OciDeck gedrachsferoarings, en read betsjut dat Marp it net feilich werjaan kin. Read omfettet privacyredaksje en in dia dy't troch TLP achterholden is, om't it orizjineel Markdown befettet dat materiaal noch. De kontrôle is basearre op regels ynstee fan in twadde renderer; rigelnûmere befiningen ferklearje wêr't de boarne ynspektearre wurde moat. It bewarjen fan in reade presintaasje freget om befêstiging en kin de folsleine presintaasje iepenje Markdown werjefte. Amber-befiningen blokkearje it opslaan net.

In **Boarne-** chip (koade-ikoan) yn 'e koptekst fan 'e strukturearre bewurker docht itselde, mar springt direkt nei it berik *fan dizze dia* (hjirûnder), sadat jo telâne komme op 'e rûge markdown fan 'e dia dy't jo oan it bewurkjen wiene. It is in fluchtoets nei de besteande markdown-bewurker, gjin aparte modus: deselde Tapasse, falidaasje en werom tapasse. *(Tafoege 2026-08-03, #1160.)*

<a id="whole-presentation-or-a-single-slide"></a>

### Hiele presintaasje of in inkele slide

In skuifknop boppe-oan de markdown-editor kiest it **berik**:

- **Folsleine presintaasje** - de hiele presintaasje as ien dokumint (de standert), foar bulkbewurkingen en feroarings oan 'e frontmatter.
- **Dizze dia** - allinnich de op it stuit selektearre dia, werjûn sûnder foarkant. It label hat it dianûmer (bygelyks `This slide · 3/12`). It selektearjen fan in oare dia yn 'e rail laadt syn markdown opnij; it wikseljen fan berik wurdt animearre.

Beide beriken bewurkje en kontrolearje op deselde manier. **Tapasse** yn *Dit diaberik* parse allinich dat fragmint werom yn 'e presintaasje, wêrby't de iene dia ferfongen wurdt - en as jo `---` skiedingstekens tafoegje, wurdt it opdield yn ferskate dia's. Bewurkjen en tapasse wurdt op deselde manier fuortsmiten as de werjefte fan 'e heule presintaasje: net-tapaste fragmintbewurkingen geane ferlern as jo fan dia's of berik wikselje, en allinich wat jo **Tapasse** feroaret de presintaasje. Brûkersnotysjes en inketannotaasjes wurde opnij ankere oan 'e opnij parsearre dia, krekt lykas yn 'e modus foar de heule presintaasje.

<a id="marp-visual-directives"></a>

### Marp fisuele rjochtlinen

Markdown modus is ek wêr't jo standert Marp-styling brûke kinne dy't gjin aparte fisuele kontrôle hat. OciDeck rendert presintaasjebrede `color`, `backgroundColor`, `backgroundImage`, `header` en `footer` front matter, en harren lokale foarmen per-slide lykas `<!-- _color: red -->`. Marp's `![bg contain blur:2px](image.png)`, `<!-- fit -->` nei in koptekst, en gewoane koarte koades lykas `:smile:` wurkje yn 'e foarbyld, presintaasje en PDF/PPTX. De selsstannige HTML-eksport past befetsje en filters ta op syn besteande ôfbyldingselemint, mar foeget gjin aparte algemiene Marpit- `![bg]` layoutmotor ta.

Kopteksten en fuotteksten stypje ynline Markdown In Marp-foettekst ferfangt de tekst fan 'e OciDeck fuottekst-oerlaach ynstee fan derneist te ferskinen; `no-footer` ferberget noch altyd de oerlaach foar dy dia. Emoji's wurde konvertearre nei lokale Unicode-glyphs, dus dizze funksje docht gjin netwurkfersyk. Syntaksis OciDeck bliuwt it model net yn 'e Markdown net feroare en bliuwt beskikber foar boarnebewurking.

Stel in presintaasjebrede fuottekst yn sûnder de fisuele modus te ferlitten fia **Presintaasje-eigenskippen → Fuottekst**. OciDeck bewarret dy wearde as standert Marp- `footer:` foarkant, sadat it lêsber en bewurkber bliuwt yn elke tekstbewurker. As de styl in logo yn in ûnderste hoeke pleatst, ferpleatst in sichtbere fuottekst dat logo nei deselde boppeste hoeke op it skerm en yn eksport. In merkstrip oer folsleine breedte bliuwt fêst.

<a id="finding-text-and-jumping-to-it"></a>

### Tekst fine en dernei springe

Brûk **Sykje** of `Ctrl/Cmd + F` om tekst te finen yn 'e presintaasje of it dokumint dat iepen is. It sykfjild hâldt de fokus wylst jo typen. Resultaten litte in koarte passaazje en de lokaasje sjen, sadat jo it foarkommen kinne kieze dat jo nedich binne ynstee fan elke oerienkommende dia sels te iepenjen. Sykje is standert letterlik en gefoelich foar haadletters en lytse letters. In sin kin ynline-opmaak oerstekke, en sichtbere keppelinglabels en koade binne trochsykber; keppelingbestimmingen, opmerkings en ynbêde masinespesifikaasjes binne gjin gewoane tekstresultaten. Sykje folget auteursrjochte ynhâld; generearre ynterfacelabels, berekkene totalen en ferburgen antwurdsleutels binne gjin trochsykber proaza.

- Klik op in resultaat om dat foarkommen te sjen litten. Yn in presintaasje selektearret dit de dia en iepenet it relevante tekstfjild; yn in dokumint bringt it de passaazje yn sicht yn **Fisueel**, **Boarne** of **Siden**, sûnder fan werjefte te wikseljen. **Siden** siket yn 'e fuotnoten dy't op' e pagina werjûn wurde. In net brûkte fuotnoatdefinysje is noch trochsykber yn **Fisueel** en **Boarne**.
- De earste **Enter-toets** nei it typen iepenet it earste resultaat; fierder geane **Enter** en **Shift + Enter** foarút en werom. De knoppen dogge itselde.
- **Esc** slút it sykjen. Sykjen en springen bewurkje it bestân net en foegje gjin ûngedien meitsjende stap ta. De sykstatus bliuwt lokaal foar de iepene bewurkingssesje.
- Presintaasjesykjen slút standert sprekkersnotysjes út. Skeakelje **Ek yn sprekkersnotysjes** yn om se op te nimmen; dy resultaten jouwe oan dat it notysjes binne.

**Ferfangen is in aparte aksje.** `Ctrl/Cmd + H` iepenet de besteande ferfangingsrûte. De Markdown en dokumintfinebalken biede ferfanging foar aktuele wedstriden en alle wedstriden. Harren beskerme Markdown regio's bliuwe beskerme: it finen fan in sichtbere keppelingslabel of koade jout gjin tastimming om de doel- of masinespesifikaasje opnij te skriuwen. It dialoochfinster foar it ferfangen fan fisuele presintaasjes wurket noch altyd op diafjilden. Besjoch in ferfanging foardat jo it bewarje.

<a id="syntax-check"></a>

### Syntakskontrôle

Markdown modus omfettet in **syntaksiskontrôle** dy't jo tekst validearret tsjin wat OciDeck 's parser( `MarkdownService`) kin betrouber lêze. De brutsen struktuer mislearret faak net lûd - de presintaasje kin laden wurde mei de ferkearde diatypen of ûntbrekkende ynhâld - sadat de kontrôle problemen fangt foardat jo tapasse.

- **Kontrolearje** - fier falidaasje op elk momint út by it bewurkjen. Resultaten ferskine yn in gearfettingsbalke; wreidzje it út foar in list mei problemen. Rigelnûmers yn 'e goot binne markearre (read = flater, oranje = warskôging). Klik op in probleem of in rigelnûmer om nei dy rigel te springen.
- **Tapasse** - fiert de kontrôle altyd earst út. As der wat fûn wurdt, listet in dialooch de problemen op en biedt **Werom nei bewurker**, **Annulearje** of **Dochs tapasse**. As jo **Toch tapasse** kieze, wurdt trochgien nettsjinsteande de warskôgings (jo kinne noch altyd de besteande " Markdown koe net ferwurke wurde" banner as it parsen werombringt `null`).

De kontrôle is **struktureel**, gjin folsleine Marp-linter: it spegelt OciDeck 's eigen splitsregels (foarkant, `\n---\n` diaskieders, `_class` opmerkings, ôffrede blokken en de HTML-fragminten OciDeck genereart). Jildige Marp dy't OciDeck modellearret net (bygelyks willekeurige rjochtlinen) wurdt net rapportearre.

<a id="checks-performed-1"></a>

#### Kontrôles útfierd

Problemen wurde rapportearre mei in **rigelnûmer**, in **earnst** en in koart berjocht.

| Krite | Ernst | Wat wurdt kontrolearre |
| --- | --- | --- |
| **Dokumint** | warskôging | It bestân is leech. |
| **Dokumint** | fersin | Gjin dia-ynhâld nei de foarkant. |
| **Dokumint** | fersin | `MarkdownService.parseDeck` weromjeften `null` (ûnherstelbere parseflater). |
| **Frontmaterie** | fersin | Iepenjen `---` sûnder in `---` slutline. |
| **Frontmaterie** | warskôging | In line binnen it blok is net `key: value`. |
| **Frontmaterie** | fersin | `tlp:` wearde is gjin bekende kaai ( `clear`, `green`, `amber`, `amber+strict`, `red`, of leech/ `none`). |
| **Reaksjes** | fersin | `<!--` sûnder in oerienkomst `-->` op deselde line. |
| **Reaksjes** | warskôging | In kommentaar liket op metadata, mar mist `_class:`, `_style:`, `ocideck_…`, `skip`, `tlp:`, of `advance:`. |
| **Omheinde koade** | fersin | In ûneven oantal ```` ``` ```` rigels yn it bestân (net-sletten hek). |
| **Diaklasse** | fersin | In misfoarme `<!-- _class: … -->` (oanwêzich mar net te parsearjen). |
| **Diaklasse** | warskôging | In ûnbekende token yn `_class` (allinich `title`, `section`, `two-bullets`, `split`, `quote`, `video`, `table`, `code`, `chart`,, `logo-safe`, `no-logo`, `no-footer` wurde erkend; oare tokens wurde bewarre as oanpaste CSS-klassen, mar kinne de automatyske deteksje feroarje). |
| **Metadata per dia** | fersin | `<!-- tlp: … -->` mei in ûnbekend nivo. |
| **Metadata per dia** | fersin | `<!-- advance: … -->` wêrby't de wearde gjin getal is. |
| **Metadata per dia** | fersin | `<!-- ocideck_list_style: … -->` net `bullets`, `numbered`, of `checklist`. |
| **Twa-kolom opsommingstekens** | fersin | In âldere ferzje `ocideck_two_bullets_left/right` of `*_title` kommentaar mei ûnjildige base64/JSON. Dy kommentaren wurde net mear skreaun - it sichtbere `<ul><li>` befettet de kolommen - mar in bestân fan in âldere ferzje lêst noch wol. |
| **Ofbyldings** | fersin | `![…](…` sûnder in sluting `)`. |
| **Fideo / audio** | fersin | `<video>`/ `<audio>` tag ûnfolslein, of `<video>` sûnder `src="…"`. |
| **`code` dia's** | fersin | `_class: code` mar minder as twa heklinen (gjin sletten omheind blok). |
| **`chart` dia's** | fersin | Untbrekkend ```` ```chart ```` blok, net-sletten hek, of JSON dat gjin jildich `{…}` objekt is. |
| **`chart` dia's** | warskôging | Lege JSON binnen in sletten ```` ```chart ```` blok. |
| **`split` dia's** | fersin | Untbrekkend of net sluten `<div class="split-text">` of `<div class="split-image">`. |
| **`two-bullets` dia's** | fersin | Mist of net sluten `<div class="ocideck-two-bullets">`. |
| **`table` dia's** | warskôging | `_class: table` mar gjin `\| … \|` rigen. |
| **`table` dia's** | fersin | Tabel oanwêzich mar gjin skiedingsrige ( `\| --- \|`), of de twadde rige is gjin jildige GFM-skiedingsregel. |
| **HTML-yndieling** | fersin | Unbalansearre `<div>`/ `</div>` binnen in slide (ekstra slúttag, of in iepeningtag iepen litten). |

Ymplemintaasje: `lib/services/markdown_validator.dart` (ienheidstests yn `test/markdown_validator_test.dart`).

<a id="transcription-and-recording"></a>

## Transkripsje en opname

De module is útskeakele oant jo **Transkripsje en opname** ynskeakelje ûnder Útwreidings. Op 'e buroblêd-app kinne jo **mei Ymportearje → Mikrofoan opnimme…** in ynfier kieze of de systeemstandert litte, jo deroan herinnerje dat it opnimmen fan oare minsken miskien har tastimming nedich hat, en it nivo oardel sekonde teste kin sûnder wat te bewarjen. Opnimme skriuwt 16 kHz mono PCM fan 'e mikrofoan yn 'e keamer - net de audio fan in oare applikaasje - nei in tydlike map. In strip mei Stop bliuwt sichtber en toant it nivo wylst de mikrofoan de boarne is.

As jo stopje, of de mikrofoan falt út, of de skiif fol rekket, kieze jo: no transkribearje, it bestân sân dagen bewarje, of it fuortsmite. Presintaasje-trochfier en in opname diele ien mikrofoan; de oare wachtet.

**Ymportearje → Systeemaudio opnimme…** nimt op wat dizze kompjûter ôfspilet, nei deselde tastimmingsline. **Ymportearje → Mikrofoan- en systeemaudio opnimme…** skriuwt ien stereobestân: de mikrofoan oan de linkerkant, systeemaudio oan de rjochterkant. Yn de browser is de mikrofoanrige dêr ek, en **Ljepblêdaudio opnimme…** wurdt oanbean wêr't de browser eins it lûd fan in ljepblêd diele kin (Chromium). Firefox en Safari net dwaan, en it dialoochfinster seit dat ynstee fan in stille fideo op te nimmen. In browseropname bliuwt yn it ljepblêd; opnij laden ferliest it. Ynboude USB- en Bluetooth-ynputen, en systeemaudio, oan macOS, Windows en Linux binne de bedoelde rûte; dizze tekst beweart net dat se allegear hjir op hardware bewiisd binne.

**Live tydlike tekst.** As jo ASR-tsjinnerprofyl ek in *live einpunt* hat (in `ws://` of `wss://` adres —OciDeck sprekt it sels-hostbere Vosk WebSocket-protokol, bewiisd tsjin de fêstmakke referinsjeserver yn `testbed/vosk-asr`), biedt it opnamedialoochfinster ien ekstra seleksjefakje nei in suksesfolle ferbiningsonde. It fakje neamt de ûntfangende host en seit dat de audio dit apparaat ferlit salang't de opname rint - it oankrúsjen is jo tastimming foar dy iene sesje, nea in steande tastimming. Wylst jo ferbûn binne, rôlet tydlike tekst yn 'e opnamestrip en in lyts badge lit de keppelingsstatus sjen. As de ferbining falt, giet de opname troch en allinich de foarbyld is fuort; de strip biedt in opnij besykje knop dy't opnij freget - neat ferbynt opnij fan himsels. De tekst bliuwt altyd tydlik: it transkript dat jo bewarje komt noch altyd fan **Transcribe no** oer de foltôge opname, dy't op in live-serverrûte de opsleine audio fia itselde einpunt werhellet. Yn 'e browser kin in WebSocket de API-kaai-header net drage, dus in kaai-beskerme live server is dêr earlik sein net berikber - de opt-in ferskynt net ynstee fan in deade kar oan te bieden.

Ynstellings per platfoarm, tagongsrjochten, modelgruttes, serverkonfiguraasje en it bewiis wêrop elke bewearing rêst, binne yn [TRANSCRIPTION_SETUP.md](TRANSCRIPTION_SETUP.md).

**Iepenje opnames fan Zendkat.** Iepenje op it buroblêd it `.zendkat-handoff.json` bestân dat troch Zendkat makke is. Kies jo transkripsje-ynstellingen yn it dialoochfinster. As jo dy oerdracht al transkribearre hawwe, OciDeck iepenet it besteande dokumint. Boarne-labels lykas mikrofoan en radio bliuwe beskikber yn it transkript.

<a id="video-meetings-jitsi"></a>

## Fideofergaderingen (Jitsi)

De module is út oant jo **Fideogearkomsten** ynskeakelje ûnder *Ynstellings → Útwreidingen (Extensions)*. OciDeck hat gjin eigen gearkomstetsjinst - jo bringe de Jitsi-tsjinner mei, en der wurdt neat kontakt opnommen foardat jo derom freegje.

Plak in gearkomstekeppeling op 'e modulekaart, of brûk de kameraknop yn 'e boppeste balke fan' e app ( **Doch mei oan in gearkomste…** ) - de oproprail sels ferskynt allinich as in oprop live is. De keppeling wurdt allinich op jo apparaat werkenne. De kontrôleknop is it earste netwurkkontakt en freget earst: it hellet de konfiguraasje fan 'e ynset op en rapportearret wat de server biedt - oft meidwaan mooglik is, hokker mooglikheden besteane en wêr't mediaferkear hinne soe - foardat der wat meidwaan kin. In yntern serveradres hat de eksplisite  befêstiging *fan 'e fertroude ynterne server nedich.*

As de kontrôle seit dat der meidien wurde kin oan de keamer, iepenet **Join** de oprop. De oproprail lit de dielnimmers en harren fideo sjen, neamt de ferbiningsstatus (meidwaan, opnij ferbine, mislearre), en biedt mute, kamera en ferlitte allinich foar wat de server eins talit. Meidwaan oan in twadde keppeling wylst in oprop rint seit earst dat de hjoeddeiske oprop ferlitten wurdt - twa oproppen oerlaapje noait - en stopje OciDeck ferlit de oprop goed ynstee fan jo as in spoekdielnimmer te strandjen. It útskeakeljen fan 'e module ferberget ek gjin rinnende oprop: de rail bliuwt sichtber oant jo it ferlitte.

Meidwaan begjint nea in opname of in transkripsje - dat binne aparte, altyd eksplisite aksjes. Skermdieling wurket wêr't it platfoarm kin fêstlizze: op buroblêd iepenet de dieleknop in kiezer mei in list fan jo skermen en finsters mei in thumbnail, en it paniel lit sjen hokker boarne live is oant jo it stopje; in boarne dy't wegere wurdt of ferdwynt, beëiniget it dielen mei in melding, nea in deade kontrôle. Mediafersifering wurdt rapportearre as in feit, net as in belofte: it paniel lit de ferifiearre status foar de oprop en de wiere útgeande oarsprong sjen, en beweart gjin end-to-end-fersifering wêr't gjinien bewiisd is. Meidwaan wurket ek fanút de browserbuild - bewiisd yn in echt twapersoansoprop - mei twa earlike ferskillen: de browser kin it serversertifikaat net pinne lykas de buroblêd-app docht, en in gewoane `http` gearkomstekeppeling wurdt allinich akseptearre as it nei in letterlik loopback-adres wiist ( `127.0.0.1`, net de namme `localhost`).

**In oprop opnimme.** Op in ferbûne oprop wêrfan it platfoarm de opropaudio per boarne bleatstelt - de frijjûne macOS build en de browser-build, elk bewiisd yn in echte oprop - de oproprail biedt *Opnemen en transkribearjen*. Wêr't dy boarne ûntbrekt, toant de rail de reden en gjin knop ynstee fan in brutsen. Starten nimt twa bewuste stappen: de dielnimmer-notifikaasjeline (it opnimmen fan oare minsken kin har tastimming nedich hawwe - it belied fan 'e ynset beslút), dan *Start opname*. Meidwaan, skerm dielen of de module ynskeakelje start it noait, en de eigen opname-yndikator fan 'e gearkomste-oanbieder is in aparte sin, net dizze opname.

Wylst it rint, OciDeck skriuwt ien 16 kHz mono-miks fan jo útgeande en ûntfongen opropaudio nei deselde staging-map dy't in mikrofoanopname brûkt, plus in `sources.json` manifestnammejouwing hokker opropboarnen - track-id, rol, dielnimmer-id - it fiede en hoefolle fan elk oankaam. Stop bliuwt sichtber yn 'e banner, sels as de oproprail ferburgen is; it beëinigjen fan 'e oprop beëiniget de opname ek. Mei in live einpunt op jo ASR-profyl ferskynt deselde opt-in as it mikrofoandialoochfinster nei syn sonde - as jo it oankrúsje, streamt de audio fan dizze sesje nei de neamde host en neat oars; sûnder it bliuwt tydlike tekst op jo apparaat. In ferbrutsen live ferbining stopet de opname noait, en neat ferbynt opnij fan himsels.

Stopje, it petear ferlitte of de audioboarne kwytreitsje, beëiniget de opname en biedt deselde trije keuzes as in mikrofoanopname: no transkribearje, sân dagen bewarje, of fuortsmite - in bewarre opname kin letter transkribearre wurde fan 'e staged list. It resultaat iepenet as in gewoan bewurkber dokumint markearre as in gearkomsteopname; boarne-audio dy't bewiisber ferlern gien is - in ferlern spoar of in netwurkgat - wurdt neamd yn in *Ontbrekend* -rigel, en sprekkerlabels wurde nea útfûn fan 'e dielnimmerslist.

**Tastimming oan macOS.** macOS freget per boarne, mei OciDeck 's eigen útlis: de mikrofoan as jo meidogge, de kamera allinich as jo it oansette, en *skermopname* as jo diele - de lêste kin Systeemynstellingen iepenje; jou it ta en diel opnij. As jo wegerje, bliuwt de oprop wurkje sûnder dy boarne, en de folgjende poging freget opnij. In mislearre ferbining of in net berikbere server rapportearret de ynfierde reden yn itselde dialoochfinster - gjin ferburgen oprop of hingjende media wurdt efterlitten, en de oproprail giet werom nei syn oarspronklike steat.

<a id="what-the-browser-version-cannot-do"></a>

## Wat de browserferzje net kin

OciDeck rint ek folslein yn in browsertab, sûnder applikaasje-backend derachter. Dy ferzje is net de buroblêd-app op in webside: in browser hat gjin bestânsysteem, gjin subprosessen en gjin native bibleteken, dus guon dingen binne der gewoan net. Se binne net earne útskeakele - der is gjin ynstelling te finen.

Jo kinne dy ferzje besykje sûnder wat te ynstallearjen: de útjouwer tsjinnet it op <https://ocideck.librekat.nl/>. Jo presintaasje bliuwt noch yn jo ljepper dêr, mar de oarsprong is fan 'e útjouwer ynstee fan fan jo eigen, en *Ymportearje fan URL* op dy host wurdt ophelle troch de server fan 'e útjouwer - sjoch [de servers dy't de útjouwer útfiert](PRIVACY.md#the-servers-the-publisher-runs) foardat jo de presintaasje fan in kliïnt derop iepenje. Itselde bondel sels hostje is [HOSTING.md](HOSTING.md).

| Wat | Yn 'e browser |
|---|---|
| Lokale projektmappen en sidecar-bestannen | Ofwêzich. Presintaasjes begjinne yn tabûnthâld; Bewarje biedt in download of in eksplisite kopy fan it browserpakket. |
| WebDAV/Nextcloud as in presintaasjeboarne | Ôfwêzich. |
| OciServe | Iepenbiere dielelinks en útnoegings foar formulieren wurkje. Om tagong te krijen ta organisaasjebestannen mei in akkount, de OciDeck side moat oanmelde by stypje OciServe. |
| In S3-bucket as in presintaasjeboarne | Ôfwêzich. |
| In git-repository as in presintaasjeboarne | **Wurket**, oer de REST-ynterface fan 'e forge - sjoch *Git-repository* hjirboppe; iepenje, bewarje, besjen, gearfoegjen en ferzjes binne allegear oanwêzich. Wat ûntbrekt is de lokale kloon, dy't it echte `git` programma nedich hat: gjin duorsume offline commit-skiednis, en nee `git grep` om cross-presintaasjesykjen te fersnellen. *(Korrizjearre 21-07-2026; dizze rige sei "ôfwêzich", wat yn tsjinspraak wie mei de git-seksje fan dizze hantlieding.)* |
| De presintatorwerjefte fan it twadde skerm | Ôfwêzich - it hat in echt twadde finster nedich. |
| **Herstel nei in ûngelok** | Net oanwêzich foar net-opsleine feroarings. Der binne gjin herstel-snapshots of automatyske browser-kopy-opslach; in eksplisyt opsleine browser-kopy kin opnij iepene wurde fanút Ynstellings → Opslach. De app seit dit ien kear, by jo earste bewurking, en de browser freget om befêstiging foardat jo in ljepblêd slute dat net-opsleine wurk befettet. |
| **De ôfbyldingshelte fan 'e privacykontrôle** | Ofwêzich. Sjoch hjirûnder. |
| Ofbylding ûnderskrift sydspannen | Ôfwêzich - it binne bestannen neist de ôfbylding. |
| De warskôging foar "ûntbrekkende media" | Ôfwêzich - it liket op skiif. |
| Cloud AI | Mei opsetsin blokkearre, net troch de browser. |
| In presintaasje ymportearje fan in URL | **Wurket**, fia deselde befeiligingspoarte as op buroblêd. |
| Ymportearjen OpenKAT rapporten | Sichtber op Integraties mar **útskeakele** - mapymport en servertokens hawwe buroblêd (kaaihanger en lokale mappen nedich). |
| Opname fanút de mikrofoan | **Wurket** foar de mikrofoan yn 'e keamer, en foar de audio fan in browsertab wêr Chromium kin it diele. It bestân bliuwt yn it ljepblêd ( `mem:`) oant jo it opslaan; by it opnij laden ferliest it it. Firefox en Safari diele gjin tab-audio. |
| Meidwaan oan in Jitsi-gearkomste | **Wurket - bewiisd** yn in echte twapersoansoprop op 'e útbrochte bondel (preflight, meidwaan, twa-wei audio en fideo, mute, kamera, skermdieling, ferlitte en opnij meidwaan). De side lit in feilige WebSocket ta oan 'e gearkomste dy't jo keazen hawwe - allinich gewoane tekst nei in letterlik loopback-adres - en, nei't de browser freget, kamera, mikrofoan en skermdieling allinich foar dizze side. De browser kin it serversertifikaat net fêstpinne lykas de buroblêd-app dat docht, dus fertrouwen yn 'e ynset rêst op `https`/ `wss` en jo eigen kar fan server. |
| In triem nei it finster slepe | **Wurket** — in presintaasje, in pakket, in ôfbylding of in presintaasje om te ymportearjen. De browser jout de ynhâld fan it bestân oer ynstee fan in paad, sadat deselde ynhâldspoarte jildt as oeral oars. *(Ferholpen 21-09-2026; oant doe wegere it eigen feiligensbelied fan 'e pagina in pleatst bestân werom te lêzen, dus in pleatsen die hielendal neat en sei ek neat.)* |
| Ymportearjen **ien** PowerPoint-, Keynote- of Impress-bestân | **Wurket**. De konverzje rint op 'e bytes dy't jo keazen hawwe en it resultaat iepenet yn in ljepblêd. |
| **Meardere** presintaasjes tagelyk ymportearje | Ofwêzich. De wachtrige skriuwt elke konvertearre presintaasje as in bestân yn in map dy't jo kieze, en de browser hat gjin map om te kiezen. It dialoochfinster seit dat ynstee fan in knop oan te bieden dy't net wurkje kin. |
| Eksportearjen, fersegeljen, fersifere pakketten | **Wurket**, levere as downloads. In eksport dy't bestiet út mear as ien bestân (in redigearre rapport mei syn manifest, in sesje mei in bestân per dia) komt oan as ien ZIP, om't in browser de twadde automatyske download op rige stopet. En de formulering is mei opsetsin oars: de browserferzje seit *oanbean as in download* ynstee fan *eksportearre nei*, om't in side net kin sjen oft it bestân eins jo downloadmap berikt hat. |

**De privacykontrôle is dejinge dêr't jo foarsichtich mei wêze moatte.** It hat twa helten - it lêst jo tekst, en it siket nei jo ôfbyldings foar werkenbere gesichten. Yn in browser wurdt allinich de teksthelte útfierd. Deselde presintaasje dy't in buroblêdbrûker warskôget foar in gesicht op dia 4 jout hielendal gjin ôfbyldingswarskôging yn in browser.

OciDeck sil net oars foardwaan: de list mei kontrôles dy't útfierd binne lit de ôfbyldingskontrôle bûten beskôging ynstee fan it as slagge te sjen, om't "wy hawwe neat fûn" en "nimmen hat sjoen" der noait itselde útsjen meie. Mar jo moatte dy list lêze om it te fernimmen. As jo dia's foto's fan minsken befetsje, kontrolearje se dan op in buroblêdbuild.

Beide ferzjes biede de bewurker, TLP-markeringen en de wichtichste eksportformaten. Kontrolearje hokker opname-, ymport- en presintaasjeopsjes jo platfoarm biedt.

<a id="theming-and-language"></a>

## Tema's en taal

**In ynstelling fine.** Brûk it **sykfak** boppe-oan it ynstellingsfinster. Typ in wurd en jo krije de oerienkommende ynstellings, elk mei it ljepblêd en de seksje wêryn it stiet; klik derop en it finster springt nei dat ljepblêd, rôlet de seksje yn byld en markearret it koart. Sykje komt ek oerien mei **synonimen dy't net op it skerm printe binne** - `youtube`, `vimeo` of `mp4` allegear liede jo nei **Online media**, en `lettergrootte` nei de tekstgrutte fan 'e ynterface. Jo hoege net te witten hoe't de app in ding neamt om it te finen.

- **Stylprofilen** kontrolearje presintaasjekleuren (ynklusyf de eftergrûn fan 'e boarnekoade, tekst, lettertype en in opsjonele syntaksiskleurwiksel), lettertypen, logo en fuottekst. Elke kleur kin keazen wurde út 'e foarynstellingen of ynfierd wurde as in oanpaste heksadesimale wearde. De ljepblêden Kleuren en Logo litte sjen hokker profyl jo bewurkje. As jo bewurkje, ferskynt in warskôging ûnder elke kleur wêrfan it kontrast it kwaliteitspaniel soe markearje - bygelyks in wite titel op in wite titeleftergrûn, wêrtroch de koptekst ûnsichtber wurdt, of in dokumintkoptekst dy't sa bleek is dat it yn it papier ferdwynt. De kontrôle spegelt it kwaliteitsrapport op presintaasjenivo (deselde analysator en kontrastdrompel), amber foar in warskôging en read foar in hurde flater, mei de krekte kontrastferhâlding ynline werjûn en de folsleine details as jo der oerhinne sweve. It bondele Marp-tema is `assets/themes/ocideck.css`.
- **Ien profyl, trije oerflakken.** In stylprofyl hat ynstellings fan trije soarten, en *Ynstellings → Stylprofyl* hâldt se strikt útinoar mei in trijefâldige skeakel boppe de bewurker:
  - **Algemien** - alles wat in dokumint en in presintaasje diele: it lettertype, de eftergrûn, de tekst en aksintkleuren, de opsommingsteken, de kleuren fan 'e kontrôlelist, de hiele tabelstyl, it boarnekoadeblok en de earnstkleuren foar befiningen. As jo hjir wat feroarje, folgje beide oerflakken.
  - **Dokumint** - wat allinnich op in side bestiet: de **basislettergrutte**, de **koptekstkleur**, it dokumintlogo (standert dield mei it presintaasjelogo, of apart ynsteld), de koptekst en fuottekst mei harren bânkleuren, en sidenûmering.
  - **Presintaasje** - wat allinnich op in dia bestiet: de titel en seksje-eftergrûnen, it dialogo, in opsjonele merkstrip oer folsleine breedte, de fuottekst fan 'e dia, de opsjonele slútdia en de animaasjedoer. In merkstrip heart ta it profyl, net ta de Markdown: dat is wat in ymportearre of dielde hûsstyl syn ûnderskiedende logohichte en rânebefestiging behâldt sûnder de ynhâld proprietêr te meitsjen. Titeldia's kinne ek har ûndertitel/byline yn dy strip pleatse.

  **In fuottekst foar dizze presintaasje.** Iepenje **de presintaasje-eigenskippen** en stel de **fuottekst** yn om allinich dizze presintaasje in eigen fuottekst te jaan. OciDeck bewarret dy wearde as gewoane Marp- `footer:` foarkant, sadat it bewurkber bliuwt yn elke Marp-bewuste bewurker. Op in presintaasje mei in logo yn in ûnderste hoeke ferpleatst it logo nei de oerienkommende boppeste hoeke om de fuottekst leech te litten; in merkstrip oer de folsleine breedte bliuwt dêr't it yn it stylprofyl pleatst is.

  De **basislettergrutte** is de grutte wêryn gewoane lichemstekst ynsteld is, fan 9 oant 28 pt, standert 11 pt - in sidegrutte ynstee fan in skermgrutte. Kopteksten, fuotnoten en tiidlinekaarten binne proporsjes dêrfan, dus ien slider set de hiele typografy fan in dokumint werom. It is in dokumintynstelling, om't allinich in side in fêste lettergrutte hat: in dia skaalet syn tekst nei it 16:9-frame. De grutte reizget mei it profyl, sadat it bliuwt yn 'e lêzer, yn' e fisuele bewurker, wêr't de side-einden falle, en yn 'e HTML/PDF-eksport. De fisuele werjefte konvertearret de puntgrutte nei CSS-piksels (96/72), sadat 11 pt op it skerm oerienkomt mei 11 pt yn 'e PDF; sûnder dy konverzje wie itselde oantal 11 CSS-piksels op it skerm en 11 pt op papier, en de side lies in tredde lytser as printe.

  De **koptekstkleur** is de kleur wêryn't de kopteksten fan in dokumint ynsteld binne. Lit it net ynsteld en it bliuwt sa't it altyd wie: in haadstikkoptekst ( `#`) folget op de tekstkleur en in subkoptekst ( `##`) folget op de aksintkleur. As jo it ynstelle, draacht elk koptekstnivo dy iene kleur - it gefal dêr't it foar bestiet is in rapport mei rêstige, donkere lichemstekst en kopteksten yn 'e hûskleur, dy't 'tekst' en 'aksint' allinnich net útdrukke koene: as jo de lichemstekst nei ûnderen draaie, wurdt der in griis `#` boppe in kleurde set `##`. Kies in koptekstkleur dy't yn it papier ferdwynt, of in bântekst dy't yn syn bân ferdwynt, en deselde warskôging foar in ynline-kontrast ferskynt hjir as ûnder de dielde kleuren - dizze pearen besteane nergens op in dia, dus neat oars soe se fongen hawwe. De bânachtergrûn hat in eigen warskôging foar in tredde pear: in keppeling yn 'e koptekst of fuottekst wurdt tekene yn 'e **aksintkleur**, dy't in donkere bân ferslokje kin, sels as dat aksint perfekt op it papier lêst.

  **Lokale lettertypen en logo-pleatsing.** Yn elk stylprofyl kinne jo in ynstalleare lokale lettertypefamylje ynfiere foar de haadtekst en foar dokumintkoppen. In foarkar lettertypenamme kin in eksport apart fertelle hokker famylje earst besocht wurde moat. Dielde stylbestannen drage famyljenammen as tekst. Kies yn 'e dokumint- en presintaasje-ynstellingen ûnôfhinklik in logo-posysje, ynklusyf **Boppe-sintrum**. Mei de presintaasje-ynstellingen kinne jo it logo ek beheine ta de earste en lêste dia's en in frame tekenje mei ien rûne hoeke.

  Elk fjild stiet op presys ien oerflak, dus de ynstelling dy't jo besjogge fertelt jo altyd wêr't it telâne komt. De line ûnder de skeakel werhellet it yn wurden, en de foarbyld neist de bewurker lit dat oerflak sjen en gjin oar - de dielde foarbyld is in side *sûnder* koptekst- en fuottekstbannen, om't dy ta it dokumintoerflak hearre. As jo ynspringe fanút de ynstellingssykopdracht of fanút in kontrastwarskôging yn it kwaliteitspaniel, iepenet it oerflak wêrop de ynstelling stiet.
- **In stylprofyl diele.** Njonken de profylnamme sitte in **eksport-** en in **ymportknop**. Eksport skriuwt it profyl dat jo bewurkje nei in `.ocideckstyle` bestân (op 'e webbuild wurdt it downloade) - sadat in hûsstyl trochjûn wurde kin oan in kollega of yn in repository bewarre wurde kin sûnder in presintaasje deromhinne. Ymport lêst sa'n bestân werom, foeget it ta as in nij profyl en selektearret it; in besteande namme wurdt nea oerskreaun, de ymport krijt ynstee in unike namme. In **oanpast logo reizget binnen it bestân**, en dat docht ek in oanpaste merkstrip, sadat it profyl kompleet oankomt; lokale paden wurde bewust weilitten. Ynboude logo's bliuwe in referinsje. Op 'e webbuild kinne jo ek in oanpast logo kieze, besjen, ferfange en fuortsmite - it wurdt bewarre yn it browserûnthâld as in `mem:` asset, dus lykas in werombrocht logo libbet it allinich oant jo de side opnij lade (d'r is gjin oanhâldende bestânsopslach yn 'e browser) - alles oars yn it profyl bliuwt wurkje. Alles dat gjin jildich profylbestân is, wurdt wegere mei in útlis.
- **It uterlik fan 'e app** (in tsjustere ynterface, de aksint- en panielkleuren, en it **lettertype fan 'e ynterface** - Roboto, Inter, Lora of EB Garamond, allegear bondele sadat de kar ek jildt foar de webbouw) is ynstelber yn ynstellings. Meitsje in oanpast app-tema (de ynboude funksjes binne allinich-lêzen) om se te feroarjen.
- **It uterlik en de kleurskema's fan 'e cockpit** wurde beheard op it ljepblêd **Cockpit.** **Autentike cockpit** is it standert uterlik; **Klassike** behâldt de foarige meters yn kaartstyl. It kleurskema stelt apart *goed* (grien), *warskôging* (amber), *kritysk* (read) en *te leech/kâld* (blau, brûkt ûnder de legere grins fan in meter), plus de *loft* (blau) en *grûn* (brún) fan 'e keunstmjittige hoarizon. It ynboude *Standaard-* skema behâldt de orizjinele semantyske kleuren, en jo kinne in kopy meitsje om jo eigen farianten te meitsjen en in namme te jaan. Beide keuzes jilde foar elke cockpit-dia - yn 'e bewurker, presintator en eksport - en binne app-ynstellingen, gjin fjilden dy't yn it `.md` bestân opslein binne. Sjoch [Cockpit-dashboards](#cockpit-dashboards) foar de ynstruminten en de ynskeakelsekwinsje.
- Kies de ynterfacetaal ûnder **Ynstellings → Algemien → Taal**. De [brûkershantlieding](USER_HANDBOOK.md) is beskikber yn elke ynterfacetaal.

### Rijkshuisstijl

Kies **Rijkshuisstijl** by de stilen foar jo presintaasje of dokumint. As de styl der net by stiet, iepenje dan **Ynstellingen → Stilen**, kies de kaart **Rijkshuisstijl** en bewarje. De dia's hawwe in ramt mei ien rûne hoeke. It profyl brûkt earst lintblau (`#154273`) as aksintkleur en wyt as eftergrûn. Jo kinne oare kleuren kieze yn it profyl. Foegje it logo fan jo organisaasje ta as jo it brûke meie. OciDeck set it middenboppe op de earste en lêste dia en yn de dokumintkop yn de lêzer, HTML en PDF. Brûk foar in logo mei in wurdmerk in trochsichtich doek mei it lint horizontaal yn it midden. [Rjochtlinen foar presintaasjes](https://www.rijkshuisstijl.nl/publiek/modules/product/DigitalStyleGuide/default/index.aspx?ItemId=10746)

De foarbyldwerjefte brûkt standert Verdana. By eksport nei Marp, HTML, Word en LibreOffice is `RijksoverheidSansText` it foarkarslettertype foar rinnende tekst. Foar dokumintkoppen yn HTML, Word en LibreOffice is dat `RijksoverheidSansHeading`. Nei it ynstallearjen fan de lettertypen kinne jo dy nammen of `RijksoverheidSerif` ynfiere by de lokale lettertypefjilden yn de stylbewurker op it buroblêd. Pas de foarkarsfamylje oan as jo in oar lettertype by it eksportearjen wolle. Foar PDF-dokuminten brûkt OciDeck de ynboude lettertypen mei of sûnder skreef.

`RijksoverheidSansText` en `RijksoverheidSansHeading` hearre by de âldere set. De hjoeddeiske rjochtlinen riede de fariabele Rijksoverheid Sans oan foar algemien ûntwerpwurk. It profyl befettet kleuren en yndieling. Foegje sels de Rykslettertypen en it logo ta dy't jo brûke meie. [Typografyrjochtlinen](https://www.rijkshuisstijl.nl/publiek/modules/product/DigitalStyleGuide/default/index.aspx?ItemId=10512) · [Brûkersrjochten](https://www.rijkshuisstijl.nl/publiek/modules/product/DigitalStyleGuide/default/index.aspx?ItemId=6756)
