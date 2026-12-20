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
terminalstatus, bron-SHA en artefactcontrole. De bronpoort gebruikt per suite
vier testworkers en vier geverifieerde CPU's. De historische vier-CPU-proef
startte op `linux-serial` één seconde na aanvraag. Na 16 minuten
en 53 seconden Flutter telde de proef met vier CPU's 3.345 geslaagde tests.
De proef met twee CPU's telde na dezelfde tijd 2.175 geslaagde tests. De suite
van 0.7.24 voltooide 16.428 tests in 84 minuten en 23 seconden met vier
testworkers. Tar, deb, RPM en AppImage delen de exacte
Ubuntu-bundel. Debian 13 en Flatpak hebben eigen groepen en kunnen naast
die Ubuntu-groep draaien. Bereid de gepinde Ubuntu-bouwcontainer vóór de
release voor. Flatpak controleert zijn rechtstreekse bronversies vóór de
compilatie en controleert het volledige bronarchief opnieuw bij het verpakken.
In de 0.7.25-proef wachtte de tar-installatieproef ruim 70 minuten op `docker`
nadat het pakket klaar was.

De AppImage-installatie en het bewijs gebruiken de repositoryrunner
`ocideck-appimage` op de Docker-in-Docker-host van Pawprint. Deze runner
heeft één eigen plaats, twee CPU’s en 4 GiB per taak. De overige
pakketproeven blijven op `docker`. De installaties gebruiken schone
consumentenomgevingen. De CPU-controle en het bewijs van herkomst blijven
verplicht. Een ontbrekende, offline of dubbelzinnige AppImage-registratie
leidt bij de aanvraag tot `docker`. Controleer na verzending eerst de
oorspronkelijke uitvoering en herstel de toegewezen runner bij uitval.

Het macOS-bewijs en een hervatting van Windows mogen `linux-serial` gebruiken
als die vrij is. Anders kiest de controller `docker`. De eerste
Windows-aanvraag en het webbewijs gebruiken `docker`.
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

## Kritieke pad van 0.7.31 op 15 en 16 december 2026 (#3668)

De eerste dispatch was om 16.52.52 CET. Het laatste kanaalbewijs was om
23.47.57 CET bevestigd en de openbare verificatie was op 16 december om
00.56.51 CET klaar. De wachttijden van de bronpoort en de pakketten liepen
grotendeels tegelijk.

| Stap | Meting en ingreep |
| --- | --- |
| [Linux-bronpoort](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8897) | 6 uur en 12 minuten. De statische job duurde 40 minuten en de suitejobs duurden 2 uur en 44 minuten en 2 uur en 22 minuten. Op `linux-serial` liepen ze achter elkaar. De standaard releaseconfiguratie verdeelt de suites over beide bestaande runnerlabels. |
| [Tar](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8908) en [AppImage](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8911) | De tar-bouw was om 19.32 CET klaar. AppImage startte om 23.27 CET en had 6 uur en 33 minuten gewacht sinds de dispatch. Deb, RPM en AppImage kunnen voortaan vanaf het einde van de tar-bouwjob de exacte cache gebruiken terwijl de installatieproeven en bewijsvorming overlappen. |
| [Downloadpagina](https://pawprint.vigilis.online/LibreKAT/website/actions/runs/180) | Acht afzonderlijke website-uitrollen volgden elkaar op. De release was om 23.48 CET openbaar en de eindcontrole was circa 69 minuten later klaar. Een volledige desktoprelease gebruikt voortaan één websitecommit en uitrol, met verificatie van elk getekend kanaal. |
| [Flatpak](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8913) | De eerste poging stopte op Ubuntu-downloads met HTTP 404. De hervatte bouw startte ongeveer een uur later. De job probeert nu maximaal drie keer en haalt telkens de ondertekende pakketindex opnieuw op. Controle van de exacte bronversies blijft verplicht. |

Meet de nieuwe opzet bij de volgende echte release. Beide Linux-runners delen
de capaciteit van de server; de overlappende tijd is geen belofte over de
besparing. De vieruurdoelstelling en de vereiste bewijzen gelden onverkort.

## APT-publicatie (#3680)

Bij `publish` van `linux-deb` hoort ook de controle van de APT-bron, zelfs
met `--assets-only`. Installeer `gpg` en `gpgv` op de controller. De
controller leest de al openbare, getekende releasebestanden terug. Als de
versie ontbreekt, start hij één keer `publish-apt.yml` op de gecontroleerde
commit van `main`. Pawprint haalt dezelfde bestanden op, controleert beide
minisign-handtekeningen en vergelijkt de manifesthash met de vastgelegde
kandidaat. De upload gebruikt alleen het bestaande pakketgeheim.

Controleer bij een storing de volgende gegevens.

1. Houd de releasecommit, kandidaat en handtekeningen intact. Bekijk
   `linux-deb-candidate/apt-dispatch.json` in de statusmap van de versie.
   Vergelijk `operation_id`, `publisher_sha`, `source_sha` en
   `manifest_sha256` met de uitvoering op Pawprint.
2. Bij een verloren antwoord leest dezelfde publicatieopdracht de bestaande
   poging terug. Bij een afgebroken job herstel je de oorzaak en herkans je
   die job in dezelfde run. Wacht bij een onbekende toestand op verificatie
   van de oorspronkelijke aanvraag. Start geen tweede upload en verwijder
   het vastgelegde verzoek niet. Bij een afgebroken lokale publicatie
   gelden ook de bestaande controles op de publicatielease en het journaal.
   Na een expliciete weigering of een aantoonbaar overgeslagen taak
   bij een intussen gewijzigde `main` bewaart de controller de aanvraag als
   `apt-not-started-<operation_id>.json`. Alleen in deze gevallen mag een
   nieuwe publicatieopdracht de code opnieuw controleren en een nieuwe
   aanvraag doen. Plan Windows eerst als beide kanalen klaar zijn. Het
   publicatieslot voor de tag blijft tijdens de APT-controle in gebruik.
3. Herhaal `publish` met dezelfde kandidaat. Een aanwezig pakket met dezelfde
   bytes wordt hergebruikt. Een conflict op versienummer blokkeert afronding.
   De alleen-lezen controle `--verify-only` kan geen upload starten.
4. De controller verifieert de handtekening van `dists/stable/InRelease` met
   primaire vingerafdruk `D73A575A0612E6BF62F8D781F511E50F5E3E9997`.
   De grootte en SHA-256 van `main/binary-amd64/Packages` moeten kloppen.
   Voor `ocideck` controleert hij exact één regelgroep voor de releaseversie,
   architectuur `amd64`, het pad `pool/stable/main/ocideck_VERSIE_amd64.deb`
   en de grootte en SHA-256 van het openbare bestand. Bij sleutelrotatie
   moet de nieuwe vingerafdruk eerst onafhankelijk worden bevestigd.

## Onafhankelijke Linux-bouw (#3697)

Controleer voor een versie-PR of `ocideck-macbook-build` vrij is en de
Mac tijdens de controle beschikbaar blijft. Gebruik dan de PR-bronbranch
`codex/release-bouw-vX.Y.Z`. Alleen een PR vanuit deze repository met het
voorvoegsel `codex/release-bouw-` kiest voor de stap `linux-start` de
gereserveerde runner `ocideck-build`. Gebruik de gewone versiebranch
`codex/release-vX.Y.Z` als de runner vooraf niet beschikbaar is.
Sessies gebruiken standaard de algemene plaatsen. Andere PR’s en pushes naar
main blijven daarop draaien.
Een handmatige proef mag `build_runner=ocideck-build` kiezen op de vaste
kandidaatref die eindigt op de volledige bron-SHA. De standaard is `docker`.
Herstel na een onderbreking alleen de getroffen taak op de oorspronkelijke
bron. Controleer het al bewaarde archief voordat de vensterproeven verdergaan.

De bouw draait in een eigen Colima-VM op de Mac met vier virtuele CPU’s,
10 GiB geheugen en een virtuele schijf van 36 GiB. De runner voert één
amd64-taak van maximaal 8 GiB tegelijk uit met Rosetta. De VM deelt geen
thuismap of SSH-agent. Alleen de runner heeft toegang tot de Docker-socket
van de VM. Houd `privileged: false`, `docker_host: "-"`, `valid_volumes: []`
en de gedeelde cache uitgeschakeld. Bewaar de registratie in de VM onder
`/var/lib/ocideck-build/config.yml` met modus 0600. De bestaande Linux-worker
en statische controle hebben elk een eigen VM. Alle drie delen de fysieke Mac.

```sh
colima start --profile ocideck-build --activate=false --mount none --ssh-agent=false --ssh-config=false --port-forwarder none
colima ssh --profile ocideck-build -- docker ps
```

Bouw de twee gepinde images bij een wijziging van de toolchain of de
voorbereiding met `bash scripts/build_linux_ci_images.sh VOLLEDIGE_SHA nieuw.json`.
Gebruik de commit met het beoordeelde recept en de verificatiescripts.
Controleer de ontvangen hashes, werk `.forgejo/ci-image/linux-desktop.json`
en de digests in de twee workflows samen bij en controleer vóór de proef
of de images op beide hosts beschikbaar zijn. De bouw en Linux-appreis
gebruiken de bouwimage. De twee vensterproeven gebruiken de sessie-image.
Beide controleren de pakketversies zonder netwerkverkeer.

## Aparte runner voor de statische releasecontrole (#3697)

`static-gate.yml` gebruikt standaard `docker`. Kies bij de handmatige
aanvraag alleen `release_check=ocideck-release-check` als de runner met dat
label op Pawprint vrij is en de Mac tijdens de controle actief blijft.
De route geldt alleen voor `LibreKAT/Ocideck` op
`codex/release-candidate-vX.Y.Z-<volledige SHA>`. De SHA in de branchnaam,
de uitvoering en de werkkopie moeten overeenkomen. Beide routes draaien
`make check-static` en `make check-registrations` in dezelfde gepinde image.
Bij een onderbroken opdracht controleer je eerst de eindstatus en de bron.
Start alleen de getroffen statische controle opnieuw op diezelfde ref met
`release_check=docker` als de Mac niet beschikbaar is.

Het aparte Colima-profiel `ocideck-release-check` heeft vier virtuele
CPU’s, 10 GiB RAM en 36 GiB schijf. Rosetta draait de amd64-image. De
repositoryrunner `ocideck-macbook-release-check` heeft alleen het label
`ocideck-release-check` met `?platform=linux/amd64` achter de image en
accepteert één job van 8 GiB tegelijk. De Docker-socket van de VM is alleen
voor de runner. Gebruik in de runnerconfiguratie `docker_host: "-"`,
`privileged: false`, `valid_volumes: []` en geen gedeelde cache.
Bewaar de registratie alleen in de VM onder
`/var/lib/ocideck-release-check/config.yml` met modus 0600. Controleer bij
een nieuwe Flutter-pin ook het imagedigest in het runnerlabel.

Start het bestaande profiel en controleer de runnerstatus op Pawprint.
Stop het profiel pas zodra de runner vrij is en er geen werk meer op wacht.
Andere Colima-profielen blijven draaien.

```sh
colima start --profile ocideck-release-check --activate=false --mount none --ssh-agent=false
colima ssh --profile ocideck-release-check -- docker ps
colima stop --profile ocideck-release-check
```

Trek bij definitieve verwijdering ook de registratie bij de repository in.

## Automatische Linux-tests bij releases (#3679)

Zodra de releasecontroller de nieuwe branch
`codex/release-candidate-vX.Y.Z-<40 hexadecimale tekens>` naar Pawprint
pusht, start `linux-worker.yml` op de MacBook. De SHA in de naam moet de
uitgecheckte commit zijn. De twee verplichte suitejobs van `linux-gate.yml`
draaien altijd op Pawprint. De statische controle, benchmarks en pakketproeven
blijven op hun eigen plaats. De nachtelijke controle draait de gewone suite.

`scripts/linux_release_suite.py` leest alle `test/**/*_test.dart` uit de
Git-boom en verdeelt de bestanden op grootte over vier groepen. Beide
serverjobs draaien één groep. De MacBook draait de andere twee samen.
Alle jobs gebruiken dezelfde uitsluitingen en stoppen bij de eerste fout.
De server controleert vóór hergebruik de bron, uitvoering, taak, poging,
runner, geslaagde stappen en de bevestiging met de hash van de bestandslijst.
Het JSON-testrapport staat bij de uitvoering op de MacBook.

| Toestand van de MacBook | Gedrag van Pawprint |
| --- | --- |
| Niet gestart of geen bereikbaar resultaat | Beide jobs nemen meteen elk hun eigen groep en één extra groep mee. |
| Gestart en nog bezig | Na de eerste groep controleert elke job de uitkomst opnieuw. Zolang de worker nog actief lijkt, volgt hoogstens tien minuten aan wachttijd plus de API-aanroepen. |
| Uitgevallen, ongeldige bevestiging of geen tijdige uitslag | De job draait alleen zijn ontbrekende groep op dezelfde commit. De lokale rapporten blijven apart beschikbaar als `test-report.json` en `test-report-recovery.json`. |
| Mislukte Linux-tests met geslaagde stap **Testfout bevestigd** | De verplichte suitejob faalt. Bekijk de fout in de workerlog. |

De MacBook mag voor dit Linux-werk slapen. Het opnieuw opstarten van een
onderbroken testgroep gebeurt op Pawprint. Een wachtrij of afgebroken
worker op de MacBook blokkeert de serverjobs niet. De macOS-bouw en lokale
releasebesturing hebben wél een actieve Mac nodig. Meet de volledige release
tot en met de laatste openbare verificatie afzonderlijk.

### Beheer van de releaseworker

Alleen de geïsoleerde Linux-VM van de MacBook heeft het extra label
`ocideck-linux-release`. De systemd-service `ocideck-linux-release.service`
draait buiten de job als root in die VM. De service voert
`scripts/attest_linux_worker.py --image <gepinde image met digest> --key /etc/ocideck-linux-release/worker.key`
uit. De private Ed25519-sleutel blijft in de VM met modus 0600. De service
bevestigt de identiteit van de container, diens isolatie en de grenzen van
vier CPU's en 8 GiB. De job vergelijkt de handtekening met de publieke
sleutel in `tool/enforce_linux_worker.cjs`, de kernelgrenzen en de actuele
taak in Forgejo. De job krijgt geen toegang tot Docker of ondertekensleutels.

Werk bij een nieuwe Flutter-pin zowel de twee runnerlabels als het
servicedigest bij. Vervang bij een nieuwe VM ook de publieke sleutel via
review. Controleer `systemctl status ocideck-linux-release` in het
Colima-profiel `ocideck-ci` en controleer bij de eerstvolgende kandidaat
de stap **Runner controleren**. Gebruik de handmatige diagnose hieronder
voor een losse prestatietest.

## Extra Linux-runner op de MacBook (#3677)

Kies in Pawprint Actions **Linux-hulp** en selecteer de branch. De
workflow controleert de uitgecheckte SHA en publiceert niets. Start
`extra` voor de extra capaciteit of `pawprint` voor een meting op de
vaste Docker-runner. Kies dezelfde SHA en suite om tijden te vergelijken.

| Suite | Wat de runner uitvoert |
| --- | --- |
| `source` | `make check-release-channels` en de Python-tests in `test/python` |
| `flutter` | De toolchain controleren, de afhankelijkheden ophalen en `make test-unit-suite` met vier parallelle testers uitvoeren |

De releasepoorten, ondertekening en publicatie gebruiken deze diagnose
niet. Laat `docker`, `linux-serial` en de macOS-labels van de extra
Linux-runner af. Een macOS-taak vereist een beschikbare Mac. Een lokaal
gestarte releasecontroller pauzeert mee met de laptop.

### Bij uitval

De repositoryrunner op de Mac vraagt om de vijf seconden werk met het label
`ocideck-linux-extra` op. De reserve op Pawprint doet dat om de 45 seconden.
De eerste beschikbare runner die de controle ophaalt krijgt de taak.
Wachttijd kan oplopen wanneer de runners bezet zijn.

De reserve heeft een extra plaats voor de bewaking en als enige het label
`ocideck-linux-reserve`. De groep `linux-extra` laat één uitvoering tegelijk
toe. De bewaker leest de openbare status van de oorspronkelijke run. Hij
gebruikt geen beheertoken en houdt geen plaats op de algemene runner bezet.

1. Bij een slapende Mac haalt de reserve ook de nieuwe controle op.
2. Bij verlies van de verbinding tijdens het werk wacht de bewaker op de
   eindstand van de oorspronkelijke taak. Forgejo kan na een afgebroken
   verbinding een afhankelijke taak geblokkeerd laten. Daarom start de
   bewaking onafhankelijk.
3. Bij een afgebroken poging controleert de bewaker de SHA, taak en poging.
   Alleen als Forgejo de actieve stap en de eindstap tegelijk als mislukt
   heeft gesloten en de runner zijn laatste stap niet bereikte, draait
   `hervatten` de controle op dezelfde commit opnieuw. Dit is een nieuwe
   uitvoering van die controle. Er wordt geen procesgeheugen overgezet.
4. Controleer de log van `hervatten` op de SHA en het testresultaat. De
   oorspronkelijke fout blijft zichtbaar, ook na geslaagd herstel. Bij een
   normale testfout, annulering of onduidelijke eindstand stopt de bewaker
   zonder een groene uitslag te suggereren.

### Beheer

Het Colima-profiel `ocideck-ci` heeft acht virtuele cores, 12 GiB geheugen,
een eigen schijf van 80 GiB en geen gedeelde thuismap of SSH-agent.
De job draait met vier cores en 8 GiB. De runner gebruikt de gepinde
x86-64-image via Rosetta met `?platform=linux/amd64` achter het Docker-label.
De job krijgt geen Docker-socket, hostvolumes of gedeelde buildcache.
De reserve gebruikt de bestaande Docker-in-Docker-omgeving van Pawprint.
Houd de hostvermelding voor Pawprint in de reserve én de job gelijk aan
die van de vaste runner.

De LaunchAgent `online.vigilis.ocideck.linux-extra` start alleen dit
profiel bij aanmelding. Controleer op Pawprint of de runner vrij is
voordat je hem voor onderhoud stopt.

```sh
colima ssh --profile ocideck-ci -- docker ps
colima stop --profile ocideck-ci
colima start --profile ocideck-ci --activate=false --mount none
```

Controleer daarna in de runnerlijst van de repository of
`ocideck-macbook-linux` en `ocideck-pawprint-standby` beschikbaar zijn.
Bij definitieve verwijdering moeten ook beide runnerregistraties
in Pawprint worden ingetrokken. Houd de registratiegegevens buiten Git.

## Runnerconfiguratie op 9 december 2026

De algemene en de seriële Docker-runner op Pawprint hebben een ingestelde
jobgrens van 12 uur. Forgejo 17.0.2 heeft `ENDLESS_TASK_TIMEOUT` op 14 uur
staan. De bouw- en pakketproeven, Linux-releasepoort en Linux-opstartproeven
stellen daar geen kortere workflowgrens bovenop. Bij de opstartproef voor
Debian 13 liep eerder 111 minuten weg in pakketinstallatie. De toenmalige
workflowgrens van 120 minuten brak de lopende build af. De buildjob
installeert proefgereedschap nu alleen voor expliciet gevraagde negatieve
proeven. De normale X11- en Wayland-jobs blijven de gedeelde bundel testen.
[Linux-opstartjob 8247](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/8247/jobs/0/attempt/1)

De tijdmeting van vier uur is een streefwaarde. De Windows- en macOS-helpers
kunnen tijdens het wachten de lopende externe werkzaamheden vastleggen en
later met dezelfde run-ID of notarisatie-ID hervatten.

## Meting op 3 november 2026

Pawprint draaide Forgejo 16.0.5 en runner-image `data.forgejo.org/forgejo/runner:13`. De daemon las `/data/config.yml`. De algemene runner had vier plaatsen en de seriële runner één. Beide hadden een grens van drie uur. De Forgejo-instantie gebruikte ook de standaardgrens van drie uur.

De toen ingevoerde workflowgrenzen van 175 minuten pasten binnen deze
runnerconfiguratie. Een gemeten Linux-bouw met pakketproef duurde 124m48s.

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

De Windowshelper ondersteunt een pending-uitkomst en expliciete collect-only voortzetting met dezelfde GitHub-ID's. Een tijdelijk ontbrekende run in GitHubs lijst wordt gepolld. De kanaalcontroller bindt vervolgpogingen met een duurzame nonce en voorganger aan de oorspronkelijke bron/controller. Macvoortzetting gebruikt dezelfde opgeslagen Apple-inzending en kandidaatbytes en maakt daarna consumercontrole/upload af. Publicatie vereist afgeronde controles.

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

## Vrije releaseplaatsen vóór de eerste aanvraag (#3697)

Bij 0.8.0 duurden de negen kanalen samen van eerste aanvraag tot openbare
eindcontrole 13:56:18. Dat is 9:56:18 boven het vieruurdoel. Wayland wachtte
2:51:10 en de webpoort bereikte driemaal de tijdlimiet. Leg daarom vóór de
eerste aanvraag ook de capaciteit voor de webpoort en beide vensters vast.

1. Kies voor de webpoort en beide vensters één extra Docker-plaats naast de
   vier bestaande plaatsen op Pawprint. Gebruik de stand `fifth`. Kies voor
   extra pakketproeven en kanaalbewijzen de stand `enabled` en reserveer in
   dat geval vier afzonderlijke Docker-registraties. Gebruik runners voor deze
   repository met elk één uitvoerplaats en uitsluitend het label
   `ocideck-release-pool`. Gebruik de isolatie van de Linux-bouw hierboven.
   Controleer bij de beheerder per host de capaciteit, het uitvoertype, de
   image-digests en de afdwinging van CPU- en geheugengrenzen. Pawprint toont
   registraties en status, geen bewijs van fysieke capaciteit. Laat de
   bouwrunner, statische controle en seriële Linux-plaats ongemoeid.
2. Voer op de tekenende Mac op de kandidaatcommit
   `python3 tool/release_capacity.py --fifth` uit. Laat `--fifth` weg voor
   vier gereserveerde registraties. Vergelijk `source` met de beoogde
   SHA. De opdracht leest de vrije registraties en past de bestaande
   macOS-cachegrenzen toe. Hij reserveert niets en verwijdert geen bewijs.
   Los blokkades eerst op en controleer vlak voor de aanvraag opnieuw.
3. Zet alleen tijdens de gereserveerde periode de repositoryvariabele
   `OCIDECK_RELEASE_POOL` op de gekozen stand. De webpoort en X11/Wayland kiezen
   deze plaatsen bij eigen PR’s met `codex/release-bouw-` en handmatige
   aanvragen op een kandidaatref met de eigen SHA. Bij `enabled` gebruikt de
   kanaalworkflow de pool ook voor de webbouw, pakketproeven en bewijs. De
   Linux-bouw blijft bij de gedeelde bundelcache en de Debian 13-bouwdaemon.
   Houd de Docker-socket buiten de extra taken. De gespecialiseerde AppImage-,
   macOS- en seriële routes houden voorrang.
4. Verwijder de variabele na afloop of bij uitval. Nieuwe aanvragen gebruiken
   dan weer `docker`. Controleer vóór hervatting welke taak nog in de wachtrij
   staat. Hervat alleen de getroffen stap op de vastgelegde bron en behoud
   eerder gecontroleerde resultaten.

Een lokale capaciteitsproef kan vooraf met
`python3 tool/release_capacity.py --trial BASIS EXTRA ubuntu:24.04`.
Beide Docker-contexten moeten dezelfde lokale image op verschillende daemons
hebben. Gebruik voor EXTRA een afzonderlijke VM zonder gedeelde mappen.
Vier processen op BASIS en één op EXTRA controleren hun cgroup-grenzen
(2 CPU’s en 8 GiB per proces) en wachten tot ze alle vijf gereed zijn.
Elk verwerkt 256 MiB zonder netwerk of schrijfbare systeemschijf.

In de lokale proef op 20 december 2026 waren de tijden van vrijgave tot
antwoord 0,822, 0,847, 0,821, 0,856 en 0,949 seconde. De aanvragen overlapten
0,821 seconde met image
`sha256:b70dd3c4c01054b2d52f59986b17a9b070612a0a8eee1bc8a8dde885bd120e18`.
De twee VM’s deelden één fysieke Mac. De Mac-cache liet weer een kandidaat
toe na controle van tag, handtekening en archiefhash en archivering van de
volledige 0.7.34-boom met controllerbewijs onder de cachebrede lease.

Bij de proef op Pawprint waren de vier algemene plaatsen bezet. Een aparte
Colima-VM met een eigen Docker-daemon nam via `one-job --handle` de
[webpoort](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/9390)
over. Geef op Apple Silicon het Docker-label de optie
`?platform=linux/amd64`. De eerste poging zonder die optie stopte al bij
de imagekeuze. Na hervatting op dezelfde bron toonde de kernel een CPU-quota
van 200000 per 100000 en een geheugenlimiet van 8589934592 bytes.
Drie lichte controles van de Windows-spiegel liepen daarnaast na elkaar op
die VM met elk één CPU en 1 GiB. De wachttijden waren 35:30, 16:02 en 17:31.
De bijbehorende taken 25252, 25253 en 25254 slaagden in 25, 27 en 24 seconden.
Dat zijn alleen de controles van de al gebouwde Windows-resultaten.

### Meting van de gereserveerde plaats op 20 december 2026

De afgeschermde proef op `ac89f772b2f92a82fe0ddb519aa50e423d221656`
gebruikte één vrije plaats voor de [webpoort](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/9406)
en daarna voor de [vensterproeven](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/9407).
De runner werd per taak opnieuw geregistreerd op dezelfde geïsoleerde VM.
De wachttijd begint bij de aanvraag of, voor beide vensters, bij het einde
van de laatste bouwstap. De tijden voor bouw en vensters lopen van de eerste
tot en met de laatste stap in het taaklog.

| Taak | Wachttijd | Uitvoering |
| --- | ---: | ---: |
| Webpoort | 2 s | 37 min 47 s |
| Linux-bouw op een andere VM | 56 min 45 s | 30 min 38 s |
| Wayland | 30 s | 5 min 18 s |
| X11 | 6 min 45 s | 1 min 4 s |

Alle vier slaagden. Eén plaats volstond voor deze drie gereserveerde taken.
De Linux-bouw en de pakketwachtrij vielen buiten deze reservering. Verwijder
de tijdelijke variabele zodra de laatste vensterproef klaar is als alleen
deze drie taken gereserveerd zijn.

De [extra Linux-worker](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/9404)
liep eerst tegen een time-out in de signaaltest aan. Bij de tweede poging
bleef het rapport op 7.235 tests staan. Controleer in dat geval
`/sys/fs/cgroup/memory.events` en het kerneljournaal van de VM. Hier had
de kernel twee testprocessen en de Dart-compiler beëindigd. Hervat alleen
de getroffen taak na controle van de bron en het uitvoeringsnummer.

Voor de derde poging kreeg de VM tijdelijk een zram-apparaat met een
logische grootte van 4 GiB en een opslaglimiet van 2 GiB in RAM. De taak
behield vier CPU’s en 8 GiB resident geheugen. De derde poging slaagde met
8.662 tests en zeven overgeslagen tests. Verwijder tijdelijke swap pas als
de runner vrij is en controleer daarna `/proc/swaps`. In deze proef is
geen wisselbestand op schijf gebruikt.

Registreer bij de volledige proef per taak wachttijd en bezetting,
de eindcontrole van alle negen kanalen en het verschil met vier uur in #3697.

## Volledige release met gereserveerde capaciteit (#3697–#3701)

Gebruik één vaste bron en één statusmap. Controleer vóór aanvang de beschikbaarheid
van de algemene plaatsen, de bouw- en AppImage-runner, de seriële Linux-plaats, de Mac en de drie
publicatierunners. De releasebesturing blijft actief tot na de openbare controle.
Meet vanaf de eerste brongebonden taak, ook wanneer een tweede poging nodig is.

1. Zet de vaste kandidaatref op Pawprint en controleer ook de Windows-spiegel.
   Start direct de eerste groep met `python3 tool/release_schedule.py early
   --state-dir "$STATE" --tag "$TAG" --sha "$SOURCE" --controller-sha "$CONTROLLER"`.
   Windows en het Linux-tar-archief starten parallel. De argumenten blijven voor
   alle volgende groepen gelijk. Gebruik de gecontroleerde main-commit van vóór
   de versie-merge als controller van deze groepen.
2. Start de exacte broncontroles en de versie-PR. Start daarna `other` voor
   Flatpak, Debian 13 en web. Gebruik `cached` zodra de bouwtaak van tar is
   geslaagd. Deb, RPM en AppImage gebruiken uitsluitend de bijbehorende bundel.
   Een herhaalde opdracht leest bestaande reserveringen en uitvoeringen terug.
   Onderzoek een onbekende verzending via de kanaalbesturing op dezelfde bron.
3. Roep ongeveer iedere minuut `windows-step` aan met dezelfde argumenten en met
   het GitHub-token in de omgeving van die stap. Die opdracht kan één bewezen
   verbindingsverlies van een testgroep herstellen en de bekende resultaten
   ophalen. Controleer de SHA, resultaten en handtekeningen van alle kanalen.
   Start macOS pas na de versie-merge en de vereiste controles.
4. Gebruik na de volledige vrijgavecontrole de volgorde van
   `release_schedule.publish_assets` met de bestaande publicatieopdracht per
   kanaal. Zo blokkeert een wachtende APT-opdracht geen andere upload.
   Hervat een bestaande APT-aanvraag via haar opgeslagen identiteit. Laat
   de downloadpagina voor alle desktops in één keer bijwerken. Controleer
   website, webdemo, Homebrew en de openbare bytes met `overview`.

### Publicatieplaatsen

De repositories OciDeck en homebrew-ocideck hebben op Pawprint elk een eigen
runner met capaciteit één en uitsluitend het label `ocideck-publication`.
De website heeft voor haar eigen uitrol een extra repositoryrunner met het
bestaande label `docker`. De drie runners gebruiken de vertrouwde Docker-in-Docker-
omgeving op Pawprint. Zij delen de fysieke server met andere taken. Ze voeren
geen code uit op de laptop. Controleer voor onderhoud in de betreffende
repository dat geen taak meer draait. De containernamen beginnen met
`ocideck-publication-`, gevolgd door de repositorynaam in kleine letters.
Bewaar de afzonderlijke registratiegegevens alleen op de host.

Als een publicatieplaats uitvalt, herstel dan de oorspronkelijke plaats en
controleer het oorspronkelijke uitvoeringsnummer en het fasejournaal. Geef geen
tweede schrijfopdracht bij een onbekend antwoord. Houd per workflow de
aanvraag-, start- en eindtijd bij. Twee minuten tot de start is het meetdoel
voor APT, de downloadpagina, de website-uitrol en de expliciete tapupdate.

### Proef zonder openbare publicatie (#3697)

Gebruik een eigen statusmap en één onveranderlijke kandidaatref. Het
versienummer komt uit `pubspec.yaml`. Maak geen nieuwe tag of
bouwreservering. Meet vanaf de eerste aanvraag, inclusief de Linux-worker
bij het pushen van de kandidaatref. Houd dezelfde klok bij een storing.

Start `release-channel.yml` handmatig op
`codex/release-candidate-vX.Y.Z-<volledige SHA>`. Kies `rehearsal=true`,
`tag=vX.Y.Z`, `source_sha` gelijk aan de volledige SHA, `frozen_ref` gelijk
aan die branchnaam en per kanaal een eigen `operation_id`. Laat de velden
voor hervatting leeg. Start `linux-tar` als eerste kanaal naast de
gesplitste Linux-broncontrole, de overige broncontroles en de versie-PR.
Start vervolgens `linux-flatpak`, `linux-debian13` en `web`. Kies na een
geslaagde tar-bouw voor `linux-appimage`, `linux-rpm` en `linux-deb`
de optie `bundle_cache_only=true`. Kies voor AppImage na controle van
de runner `verification_runner=ocideck-appimage`. De overige zes kanalen
gebruiken `docker`.

Lees per uitvoering het artefact `channel-rehearsal-<kanaal>` terug en
controleer met `tool/release_channel.py verify --rehearsal` de bestanden,
de bron, het kanaal en de controller. Vergelijk ook het uitvoeringsnummer
met dat van de aanvraag. De proef gebruikt aparte caches en manifesten.
De productiecontrole weigert deze manifesten.

Meet de Windows-kandidaat en tests op de spiegel en de ad-hocbouw via
`macos-build.yml` apart op dezelfde SHA. Noteer de tijd tot het laatste
geslaagde resultaat. Rapporteer hoeveel tijd dan nog beschikbaar is voor
ondertekening, notarisatie en de openbare controles. Alleen een werkelijke
publicatie met de negen geverifieerde kanalen kan het vieruurdoel bevestigen.
