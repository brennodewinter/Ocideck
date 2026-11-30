import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/privacy_finding.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/privacy/privacy_bulk_lexicon.dart';
import 'package:ocideck/services/privacy/privacy_own_identity.dart';
import 'package:ocideck/services/privacy/privacy_scanner.dart';

// De vals-positieven-regressietest.
//
// Een scanner die bij elk ordernummer "BSN!" roept, wordt binnen een week
// uitgezet — en detecteert daarna niets meer. Vals-positieven zijn in deze
// feature dus duurder dan vals-negatieven, en dat maakt dit de test die
// voorkomt dat een nieuwe regel de hele controle onbruikbaar maakt.
//
// De claim die hier bewaakt wordt: gewone zakelijke tekst levert GEEN zekere
// bevinding op. Een informatieve melding mag; die onderbreekt niemand.
void main() {
  const scanner = PrivacyScanner();

  // De gebundelde lexicons meeladen, anders bewaakt deze test ze niet.
  //
  // Dat was precies wat er misging toen ze erbij kwamen: de scanner las de
  // singleton, de tests vulden die nooit, en de vals-positievenmeting draaide
  // dus op de vloer van tweehonderd handgeschreven termen terwijl er
  // vierenzestigduizend gebundelde bij waren gekomen. De duurste soort groene
  // test: één die precies het nieuwe deel niet aanraakt.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PrivacyBulkLexicon.instance.ensureLoaded(bundle: _FileBundle());
    // Hard falen als het laden niet lukte. `ensureLoaded` slikt fouten met opzet
    // — de app moet doordraaien op de vloer — maar in déze test zou dat de
    // meting stilletjes terugbrengen tot waar ze vóór het bundelen stond.
    expect(
      PrivacyBulkLexicon.instance.termCount,
      greaterThan(50000),
      reason:
          'de gebundelde lexicons zijn niet geladen; de meting bewijst niets',
    );
  });
  tearDownAll(PrivacyBulkLexicon.instance.resetForTest);

  PrivacyScanResult scanLines(List<String> lines) => scanner.scan(
    Deck(
      title: 'Deck',
      slides: [Slide.create(SlideType.bullets).copyWith(bullets: lines)],
    ),
  );

  test('gewone zakelijke slides leveren geen zekere bevinding op', () {
    // Alles hieronder is aas: getallen en codes die op een persoonsgegeven
    // lijken maar het niet zijn. Dit is het materiaal waar een naïeve scanner
    // op stukloopt.
    final corpus = <String>[
      'Factuurnummer 100000001, betaald op 3 maart',
      'Ordernummer 202512345 staat klaar voor verzending',
      'Klantnummer 847362910 in het CRM',
      'Artikelcode 123-456-789 uit de catalogus',
      'Versie 1.2.3 is uitgerold naar productie',
      'CVE-2024-12345 is gepatcht in release 4.8.1',
      'Wij voldoen aan ISO 27001 en NEN 7510',
      'Omzet 1.250.000 euro, groei 12% ten opzichte van 2024',
      'De vergadering begint om 14:30 uur, zaal 3',
      'Telefoonnummer volgt nog',
      'Zie hoofdstuk 4, paragraaf 2.1, pagina 118',
      'BSN wordt niet verwerkt in dit proces',
      'Het IBAN van de leverancier staat in het contract',
      'Postcode en huisnummer zijn geanonimiseerd',
      'Referentie 2025-Q3-0042 bij de afdeling Inkoop',
      'Kubernetes 1.29 draait op 12 nodes',
      'Bereikbaar via het algemene nummer 0800 8844',
      'Contact: noreply@example.com voor testberichten',
      'Documentatie op https://example.com/handleiding',
      'Serienummer SN-2024-889231-XT van het apparaat',
      // Secrets-aas: uitleg over sleutels, zonder een sleutel.
      'Zet je API-sleutel in api_key: <your-key>',
      'export AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE',
      'Gebruik sk_test_A1b2C3d4E5f6G7h8I9j0K1l2 in de sandbox',
      'const token = null; // nog niet ingevuld',
      'password: changeme',
      'Verbind met postgres://db.intern:5432/prod',
      'Het certificaat begint met -----BEGIN CERTIFICATE-----',
      'De publieke sleutel staat in -----BEGIN PUBLIC KEY-----',
      // EU-aas: getallen in de lengtes van de landnummers, zonder context.
      'Batchnummer 85073003032 uit de productie',
      'Transactie 44051401358 verwerkt',
      'Meldnummer 1800510123457 in het systeem',
      'Bereikbaar op 811218 9875 tijdens kantooruren',
      // Art.9-aas: een slide OVER privacy noemt precies onze trefwoorden.
      'Onder de AVG zijn gezondheidsgegevens bijzondere persoonsgegevens',
      'Denk aan een diagnose, een strafblad of vakbondslidmaatschap',
      'Biometrische gegevens vragen een DPIA',
      'Een veroordeling valt onder artikel 10',
      // Structureel aas: paden en links die niemand aanwijzen.
      'De build draait in /home/runner/work/repo',
      'Zie C:\\Users\\Public\\Documents voor het sjabloon',
      'Documentatie: https://ocideck.nl/docs?page=2&sort=date',
      'Bekijk https://drive.google.com voor cloudopslag',
      'Campagne via https://example.com/?utm_source=nieuwsbrief',
      // Massa-aas: drie van hetzelfde, maar niets persoonlijks.
      'Ordernummer 100000001, 100000002 en 100000003 verwerkt',
      'Versies 1.2.3, 1.2.4 en 1.2.5 zijn uitgerold',
    ];

    final result = scanLines(corpus);

    expect(
      result.certain,
      isEmpty,
      reason:
          'Zekere bevindingen op gewone zakelijke tekst: '
          '${result.certain.map((f) => '${f.ruleId} (${f.maskedSample})').join(', ')}',
    );
  });

  test('onze eigen documentatie kleurt niet rood op haar eigen voorbeelden', () {
    // Een handleiding die de scanner laat afgaan op het voorbeeld-BSN uit die
    // handleiding, ondermijnt het vertrouwen in élke andere melding. De docs
    // zijn dus zelf een corpus.
    //
    // contact.email blijft hier buiten beschouwing: SECURITY.md hoort een echt
    // meldadres te bevatten, en dat is dan ook een echte treffer — geen
    // vals-positieve.
    // Ook de Markdown in de wortel: README, CHANGELOG, SECURITY, AUDIT_RESPONSE.
    // Die stonden er niet in, en dat was precies het gat waardoor een echt
    // ogend telefoonnummer drie bestanden lang kon blijven staan (#605). Ze
    // zijn net zo openbaar als docs/ — openbaarder zelfs, want het is het
    // eerste wat iemand op de forge ziet.
    final docs = [
      ...Directory('docs')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.md')),
      ...Directory('.')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.md'))
          // CHANGELOG.md niet. Dat is een historisch logboek dat de detectoren
          // zélf beschrijft en daarbij hun voorbeeldwaarden citeert — de
          // nep-BSN die de elfproef doorstaat, de voorbeeldadressen, de
          // bijzondere-categorie-termen. Het schoonvegen daarvan zou neerkomen
          // op het herschrijven van de geschiedenis om een scanner te
          // plezieren, en dan is het logboek minder waard dan de poort.
          //
          // Dat is geen vrijbrief: de bevinding uit #605 stond wél in dit
          // bestand en is er gewoon uit. Wat hier niet in mag komen is een
          // nieuwe echte waarde, en dat blijft mensenwerk.
          .where((f) => !f.path.endsWith('CHANGELOG.md')),
    ];
    expect(docs, isNotEmpty, reason: 'geen docs gevonden om te scannen');

    // De eigen afzender van dit project, precies zoals een gebruiker zijn
    // eigen gegevens in de instellingen opgeeft. `security@librekat.nl` staat
    // in README en SECURITY.md omdat lezers het nodig hebben; het is de
    // afzender, geen bevinding.
    //
    // Zonder dit escaleert de co-occurrence-regel: één contactwaarde tilt élke
    // artikel 9-term in hetzelfde bestand van `waarschijnlijk` naar `zeker`,
    // en README noemt er zes op één regel omdat hij de scanner beschrijft.
    // De melding ging dus af op het woord "health" naast ons eigen meldadres.
    const docsScanner = PrivacyScanner(
      ownIdentity: OwnIdentity(['security@librekat.nl', 'librekat.nl']),
    );

    for (final doc in docs) {
      final markdown = doc.readAsStringSync();
      final result = docsScanner.scan(
        Deck(
          title: 'Docs',
          slides: [
            Slide.create(
              SlideType.freeMarkdown,
            ).copyWith(customMarkdown: markdown),
          ],
        ),
      );
      // Niet alleen `certain`. Een nationaal telefoonnummer scoort
      // `waarschijnlijk`, en juist dát is de vorm die in een handleiding
      // terechtkomt — een `+31…` schrijft niemand in een voorbeeld. Deze poort
      // stond op `certain` en zag daardoor niets (#605).
      // Twee uitzonderingen, smal en met reden. OCIWACHT.md definieert de
      // telefoonregel en USER_GUIDE.md legt hem uit; allebei moeten ze per
      // definitie telefoonvormige voorbeelden bevatten, anders is de tekst
      // onleesbaar. Wat er wél voor geldt: elke gebruikte waarde is
      // ONUITGEEFBAAR gekozen (`06-00000000`, `020 0000000`, `0400000000` — de
      // Nederlandse reeksen beginnen nooit met een nul na het kengetal), zodat
      // hij van niemand kán zijn. Dát is de eis, niet dat de regel er niet
      // afgaat.
      //
      // De uitzondering geldt alleen voor `waarschijnlijk`. Een `certain`-hit
      // is de internationale E.164-vorm, en de handleiding belooft op diezelfde
      // bladzijde dat ze die nooit afdrukt — die belofte blijft hier dus
      // onverkort bewaakt, ook in deze twee bestanden.
      // COMPLIANCE.md identificeert de uitgever — dat is het doel van dat
      // document. Zijn vestigingsadressen en telefoonnummer zijn dus échte
      // treffers en geen valse positieven, net als het meldadres in SECURITY.md
      // hierboven. Een rechtspersoon die zichzelf kenbaar maakt is precies het
      // tegenovergestelde van een lek: de attestatie is waardeloos als niemand
      // weet wie hem afgeeft (#644).
      //
      // Dat de scanner hierop afgaat is trouwens het bewijs dat hij werkt. Wat
      // hij niet kan weten is wiens adres het is, en dat is nu juist waarom er
      // in de app een eigen-identiteitslijst zit.
      final identifiesThePublisher = doc.path.endsWith('COMPLIANCE.md');

      final explainsThePhoneRule =
          doc.path.endsWith('OCIWACHT.md') ||
          doc.path.endsWith('USER_GUIDE.md') ||
          doc.path.endsWith('USER_GUIDE.nl.md');
      final translatedReference =
          doc.path.endsWith('USER_GUIDE.de.md') ||
          doc.path.endsWith('USER_GUIDE.fy.md');
      // De vertalingen gebruiken dezelfde onuitgeefbare voorbeeldwaarden.
      // Voor die bestanden laten we alleen de exacte voorbeeldfragmenten toe.
      const translatedPhoneExamples = {'06-00000000', '0400000000'};
      bool isTranslatedExample(PrivacyFinding finding) =>
          translatedReference &&
          finding.field == 'customMarkdown' &&
          translatedPhoneExamples.contains(
            markdown.substring(finding.start, finding.end),
          );
      const publisherRules = {'contact.phone', 'contact.address'};
      final hits = [
        ...result.certain.where(
          (f) =>
              f.ruleId != 'contact.email' &&
              !(identifiesThePublisher && publisherRules.contains(f.ruleId)),
        ),
        if (!explainsThePhoneRule && !identifiesThePublisher)
          ...result.findings.where(
            (f) => f.ruleId == 'contact.phone' && !isTranslatedExample(f),
          ),
      ];
      expect(
        hits,
        isEmpty,
        // Mét het gemaskeerde fragment erbij: zonder dat weet je wél welke
        // regel afging, maar niet waaróp — en dan begint het zoeken pas.
        reason:
            '${doc.path} laat de scanner afgaan op: '
            '${hits.map((f) => '${f.ruleId} (${f.maskedSample})').join(', ')}',
      );
    }
  });

  test('een lange lijst willekeurige getallen geeft geen zekere melding', () {
    // Ongeveer één op de elf 9-cijferige getallen doorstaat de 11-proef. Zonder
    // contextpoort zou deze lijst dus ~90 waarschuwingen opleveren. Met de poort
    // zijn het er nul.
    final getallen = <String>[];
    var x = 7;
    for (var i = 0; i < 1000; i++) {
      x = (x * 1103515245 + 12345) & 0x7fffffff;
      getallen.add('Transactie ${x % 900000000 + 100000000} verwerkt');
    }

    final result = scanLines(getallen);

    expect(result.certain, isEmpty);
    // Maar ze verdwijnen niet stilletjes: ze zijn er wél, als informatieve
    // melding. De contextpoort onderdrukt de ONDERBREKING, niet de detectie.
    expect(result.findings, isNotEmpty);
    expect(
      result.findings.every((f) => f.confidence == PrivacyConfidence.possible),
      isTrue,
    );
  });
}

/// Leest de assets van schijf in plaats van uit een Flutter-bundel.
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.view(File(key).readAsBytesSync().buffer);
}
