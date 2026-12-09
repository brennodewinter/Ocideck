# Runtimebudget voor OciDeck-releases

## Vieruurdoel voor de volledige release (#3387)

Vier uur is een streefwaarde. Publiceer zodra de vereiste controles en
getekende kanaalbewijzen groen zijn, ook bij een langere doorlooptijd.
Registreer de overschrijding en gebruik voor #3387 de werkelijk gemeten keten
tot en met de openbare verificatie.

Bij [0.7.24](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/tag/v0.7.24)
liep de klok op 5 december 2026 van 02:24:23 UTC (eerste brongebonden poort)
tot 12:34:14 UTC (alle negen kanalen openbaar geverifieerd): 10 uur en 10
minuten. De getekende kandidaat was na 8 uur en 21 minuten klaar. Daarna
volgden 61 minuten tot de afzonderlijke publicatieopdracht en 48 minuten voor
publicatie en verificatie. De volgende wachttijden overlapten elkaar.

| Stap | Waarneming |
| --- | --- |
| [Exacte Linux-poort](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/7743) | 3 uur en 4 minuten in de wachtrij van de nachtelijke suite, daarna 1 uur en 55 minuten uitvoering. |
| [Linux tar](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/7749) | Eerste koude bouw. APT begon binnen een minuut. De bundelcache werd pas 75 minuten na de start bereikt. |
| Wachtrij van de Linux-pakketten | Alle zes formaten deelden één groep. De eerste Flatpak-bouw viel uit bij een hostherstart. Daarna liepen Debian 12 (54 minuten) en de geslaagde Flatpak-poging (69 minuten) na elkaar. |
| Windows | Eén GitHub-runner verloor verbinding. Alleen het getroffen werk werd hervat op de oorspronkelijke GitHub-run. |

Meet een nieuwe kandidaat vanaf de eerste dispatch voor de vastgelegde bron.
Bewaar per poort en kanaal de tijd van aanvraag, start en einde, plus de
terminalstatus, bron-SHA en artefactcontrole. De bronpoort draait op de
algemene runner met vier testworkers en vier geverifieerde CPU's. Als de
algemene runner bezet is en `linux-serial` vrij is, kies dan `linux-serial`
als `release_runner` bij de dispatch op de vastgelegde kandidaatref. De
vier-CPU-proef startte op die runner één seconde na aanvraag. Na 16 minuten
en 53 seconden Flutter telde de proef met vier CPU's 3.345 geslaagde tests.
De proef met twee CPU's telde na dezelfde tijd 2.175 geslaagde tests. De suite
van 0.7.24 voltooide 16.428 tests in 84 minuten en 23 seconden met vier
testworkers. Tar, deb, RPM en AppImage delen de exacte
Ubuntu-bundel. Debian 12 en Flatpak hebben eigen groepen en kunnen naast
die Ubuntu-groep draaien. Bereid de gepinde Ubuntu-bouwcontainer vóór de
release voor. Flatpak controleert zijn rechtstreekse bronversies vóór de
compilatie en controleert het volledige bronarchief opnieuw bij het verpakken.
In de 0.7.25-proef wachtte de tar-installatieproef ruim 70 minuten op `docker`
nadat het pakket klaar was. De controller gebruikt voor installatieproeven en
kandidaatbewijs `linux-serial` als die runner bij de dispatch vrij is. Anders
gebruikt de workflow `docker`. De dispatch slaat het gekozen label op.
De Windowscoördinatie kan dezelfde uitwijkroute gebruiken, ook bij hervatting.
De native Windows-bouw en tests blijven op GitHub draaien.

Voor een proef die stopt bij de getekende kandidaat geeft de publicatiemeting
van 0.7.24 een richtwaarde van 3 uur en 12 minuten voor die kandidaat. Bewaar
bij een echte release ook de tijden van de laatste openbare artefactcontrole,
webdemo, downloadpagina en beide Homebrew-repositories. Gebruik de volledige
gemeten keten als sluitbewijs voor #3387.

Bij 0.7.25 onderbrak de runner de Linux-bronpoort na 175 minuten met 16.321
geslaagde tests. De exacte releasepoort houdt de statische controles, twee
delen van de volledige Flutter-testsuite en de benchmarks en pakkettests bij
als afzonderlijke jobs. De eindcontrole vereist succes van alle onderdelen.
Herkans bij een runneronderbreking alleen de getroffen job in dezelfde run.

## Waarnemingen bij 0.7.27

| Fase | Bewijs en gevolg |
| --- | --- |
| Linux-bronpoort | De eerste suitejob had om 11.41 UTC een live verbinding maar nog geen audiotick. De job bleef daarna nog circa 85 minuten lopen. De rapportupload werd geannuleerd. De gerichte herkansing op dezelfde bron slaagde. De live-proef deed op het kritieke pad ook WAV-schijfwerk. De precieze oorzaak van deze incidentele fout is niet bewezen. [Eerste poging](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8214/jobs/1/attempt/1) |
| Linux-bouw en wachtrij | Alle zes bouw- en pakketproeven slaagden bij hun eerste uitvoering. Bij Flatpak duurde de voorbereiding van het bouwgereedschap 44 minuten en de runtime-installatie 4 minuten. De aparte Debian-bouwstap duurde 48 minuten. AppImage, RPM en tar herstelden de gedeelde bundel in 4 tot 7 seconden. [Flatpak](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8220) · [Debian](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8219) |
| Publicatie | De Flatpak-upload van 513.441.848 bytes liep stuk op de uniforme overdrachtslimiet van 240 seconden. De publicatielease hield een tweede schrijver tegen. Met meer tijd zijn dezelfde ondertekende bytes gepubliceerd en teruggelezen. [Release](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/tag/v0.7.27) |

Een falende Linux-releaseshard stopt na de eerste Flutter-fout en krijgt zo
tijd om het JSON-rapport te bewaren. De andere shard loopt door. De eindpoort
vereist succes van beide shards en de statische controles. De losse
native opnameproef blijft WAV en het bronmanifest controleren.

## Bewezen configuratie op 3 november 2026

Pawprint draait Forgejo 16.0.5 en runner-image `data.forgejo.org/forgejo/runner:13`. De effectieve daemonstart noemt `/data/config.yml`. Algemene runner: capacity 4, timeout 3h; seriële runner: capacity 1, timeout 3h. In de onderzochte `[actions]`-sectie en geselecteerde environment overrides staat geen ENDLESS_TASK_TIMEOUT. Forgejo documenteert daarvoor standaard 3h. De toepassing van deze standaard volgt uit de configuratie; een daadwerkelijke timeout op exact 180 minuten is niet met een verspillende proef uitgelokt.

De eerst onderzochte kanaalworkflow vroeg 960 minuten en de Mac-/consumerjobs 240 minuten. De huidige workflow begrenst de Windowsorchestratie op 90 minuten, met maximaal 20 minuten pollen en een afzonderlijk collectbudget van 30 minuten. De overige Docker-builds en Linuxconsumers krijgen 175 minuten, onder de geconfigureerde runnergrens van 180 minuten. Een eerdere volledige Linux-build-/consumercyclus duurde 124m48s; dit onderbouwt de gekozen marge, niet een bewezen maximum voor een koude bouw. Een ruimere workflowwaarde heft een kortere runnergrens niet op. Dit is geen bewijs dat een historische Windows lost-communication fout door deze grens ontstond.

De afzonderlijk gelezen dedicated Macrunnerconfig heeft een timeout van 24h; de Macjob blijft op 240 minuten. De Pawprint-Dockergrens van 3h is geen meting van het Macrunnerbudget. De instancebewaking ENDLESS_TASK_TIMEOUT en eventuele staplimieten zijn afzonderlijke grenzen; een feitelijke Macjob die de instancegrens bereikt is hier niet uitgelokt.

Bronnen: https://forgejo.org/docs/latest/user/actions/reference/#jobsjob_idtimeout-minutes ; https://forgejo.org/docs/v15.0/admin/config-cheat-sheet/ (actions ENDLESS_TASK_TIMEOUT); https://forgejo.org/docs/latest/admin/actions/configuration/ .

## Werkelijk gemeten middelen

Server: 8 CPU, circa31GB RAM. Voorbereidingsmetingen wisselden tussen 0–78% CPU idle; vrije capaciteit is geen constante. Native fullgatecontainers kregen 2 CPU,8GB,TEST_JOBS2; eerste volledige95run duurde 11:19:28–14:00:51UTC (161m24) en eindigde EXIT2 bij ShellCheck0.9.0. Hoofd15083/pakket1238/Python128proeven slaagden. De zeven resterende native doelen slaagden later op dezelfde bron met officieel geverifieerde ShellCheck0.11.0 in een aparte container16:50:19–16:59:05 (8m46 incl1m39voorbereiding). Dit is geen oorspronkelijke makecheckfull EXIT0.

Een oorspronkelijke focusedrun compileerde OpenCV ongeveer37min koud. Hergebruik van passende pub/.dart_tool/native_assets cache voorkwam die herhaling. Een snapshot van3,24GB writablelayer kostte ruim15min zonder resultaat en werd alleen aan de clientkant afgebroken. Daemonafwikkeling was onbekend. Gerichte proeven zijn daardoor niet uitgevoerd. Nieuwe remainderbron+cachevoorbereiding zonder snapshot kostte1m39.

Preparedconsumerbuilds zijn expliciet2CPU/4GB via classicbuilder; werkelijke intermediateHostConfig100000period/200000quota/4294967296memory bevestigd. Een clientcontainerlimiet alleen begrenst daemonbuildstappen niet.

## Nog onbekend

- Geen causaal bewijs dat IO de tiktellertest liet falen. Identieke test/productcode faalde in59 en slaagde in95; de geplande gecontroleerde125msflushproef is niet uitgevoerd.
- Geen procesprofiel of netwerk/IOcorrelatie waarmee crawlerbelasting als oorzaak is bewezen.
- Windows lost-communication root cause blijft onbekend; geen blind retry of opgelostclaim.
- Geen gemeten maximum voor de volledige Macbouw of vergelijkbare koude/warme OS-kandidaatruns. Het gelezen Macrunnerbudget van24h bewijst geen bouwduur of volledige instance-/stapruimte.

## Kleinste begrensde aanpak

1. Vóór duur werk runner-, instance-, job- en stapbudget vergelijken en onuitvoerbare combinaties melden; niet pas na drie uur.
2. Onveranderlijke source en preparedcontainerdigests gebruiken; packageinstallatie uit iedere release halen. Eén OS/kanaal per publicatie, expliciete receipts en hervatten van dezelfde bytes.
3. Producttestpoort, bouwen, consumerproeven en publiceren als afzonderlijke jobs onder hun effectieve budget meten. Een guard vereist terminal kwaliteitsbewijs van exact dezelfde bron.
4. Capaciteit begrenzen per daadwerkelijke buildcontainer, niet alleen de Dockerclient. Geen gelijktijdige koude nativebuilds bij hoge load.
5. Alleen wanneer een gemeten noodzakelijke fase ondanks voorbereiding langer dan het budget is: dedicatedrunner en instancebudget in één onderhoudsstap afstemmen, na lopende jobs, met terugrol en readback. Geen algemene blinde timeoutverhoging.
6. Serverlokale30swatcher legt machinewaarneming apart van menselijke detectie vast; Dockerstate en volledige foutenlog zijn gezaghebbend. Codexwachttijd is geen livenessbewijs.

## Huidige begrenzing en verdere fasekalibratie

De Windowshelper ondersteunt nu een begrensde pending-uitkomst en expliciete collect-only voortzetting met dezelfde GitHub-ID's. Een tijdelijk ontbrekende run in GitHubs lijst wordt binnen dat budget gepolld; er volgt geen nieuwe dispatch of annulering om alleen die zichtbaarheid te herstellen. De kanaalcontroller bindt vervolgpogingen met een duurzame nonce en voorganger aan de oorspronkelijke bron/controller. Macvoortzetting gebruikt dezelfde opgeslagen Apple-inzending en kandidaatbytes en maakt daarna consumercontrole/upload af. Pending is nooit publicatiebewijs. Er zijn geen runner- of instance-timeoutinstellingen verruimd.

Onderstaande verdere fasesplitsing is een richtbegroting, geen beschrijving van reeds gemeten of volledig opgesplitste banen. De Windowsgrenzen van20/30min zijn geïmplementeerd; de Applehelper wacht momenteel maximaal2h per notarytool-wachtfase. De voorgestelde Applepoll van20min is dus geen huidige runtimeclaim:

| Fase | Voorgesteld jobbudget | Hervatbare toestand |
| --- | --- | --- |
| Windowsdispatch/identiteit | 10min | operation-ID, volledigebronSHA, workflow/ref en ontvangen upstreamrun-ID duurzaam bewaren vóór vervolgstap |
| Windowspoll | maximaal20min per aanroep | dezelfde operation/run-ID alleen volgen; bij nog lopende externe bouw statuspending bewaren; volgende expliciete hervatting dispatcht niets nieuws |
| Windowsartifact ophalen/controleren | 30min | terminalupstreamsucces, bronidentiteit en archivehash verifiëren; dezelfde bytes opnieuw downloadbaar |
| Macbouwen/tekenen | maximaal150min bij bewezenpassendeMacrunner | app/archivehashes bewaren; niet opnieuw tekenen bij hervatten |
| Appleinzending | 15min | submission-ID, bronSHA, bundle/app/ziphashes duurzaam vastleggen |
| Applepoll | maximaal20min per aanroep | bestaande submission volgen via `--resume-notary`; geen rebuild/sign/nieuwesubmission |
| Staple/package/controle | 30min | dezelfde geaccepteerde inzending en appbytes, daarnaartefactreceipt |
| Voorbereide Linuxconsumer | 45min | gepindeconsumerdigest en exacte kandidaatarchivehash; geen apt/runtimeinstallatie per release |

Deze waarden zijn begrensde beginbudgetten voor aanroepen, geen snelheidsbelofte. De bestaande Windowsopslag en notarysubmissionherstart vormen de basis; een tijdslimiet mag geen eigenaarschap of state verliezen. Een 'pending' externe taak is geen afgeronde publicatie. Publicatie vereist later terminalsucces plus echte artefacten. De externe Windowsbuild mag zijn eigen240minbudget behouden: de Forgejopolljob hoeft niet240min een runner vast te houden. De huidige controller bewaart pending werk en voert expliciete voortzetting uit; het oorspronkelijke lange blockingfetchpad is vervangen. Alleen YAMLtimeoutaanpassen zou onvoldoende zijn geweest.

De Macrunnerconfig is afzonderlijk gelezen:24h. De jobgrens van240min en de bovenstaande richtbegroting van150min zijn daarmee nog geen bewezen maximale bouwduur of volledige serverruimte. De blijvende Maccache heeft een afzonderlijk toelatingsbeleid: maximaal twee kandidaatbomen,16GiB extra vrije ruimte per aanroep en32GiB cachebudget inclusief die reservering. Een cachebrede lease bewaakt toelating en uitvoering; weigering verwijdert geen pending bewijs. Deze conservatieve beleidsreservering moet op de aangewezen Mac worden gekalibreerd en is geen gemeten bouwmaximum.

De beoogde totale releasehandeling volgt één gekozen OS/kanaal, met dezelfde onveranderlijkebron en candidatebytes. Een andereOSjob die nogpendingis verhindert geen afgerond kanaal, maar het publieke statusoverzicht noemt perOS eerlijk beschikbaar/pending/gefaald.
