import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/git_settings.dart';
import 'package:ocideck/services/disk_traces.dart';
import 'package:ocideck/services/secret_store.dart';
import 'package:ocideck/state/info_safety_provider.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/state/storage_status_provider.dart';
import 'package:ocideck/widgets/connection_status.dart';
import 'package:ocideck/widgets/dialogs/settings_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

final class _TestTraces extends DiskTraces {
  _TestTraces({required super.supportDir, required this.failOnce});
  bool failOnce;

  @override
  Future<TraceRemoval> removeGitTraces(
    String slug, {
    bool discardPendingWork = false,
    PendingGitWork? confirmedGitWork,
  }) async {
    if (failOnce) {
      failOnce = false;
      return const TraceRemoval(cleanupIncomplete: true);
    }
    return super.removeGitTraces(
      slug,
      discardPendingWork: discardPendingWork,
      confirmedGitWork: confirmedGitWork,
    );
  }
}

/// Het opslagtabblad: één lijst bestandsverbindingen, en de navigatie eronder.
///
/// De aanleiding voor deze suite staat in de voorlaatste test: de tabbladen
/// werden met een volgnummer aangewezen, en toen het git-tabblad ertussen schoof
/// bleef de zoekindex naar de oude nummers wijzen. Zoeken op "checklist" sprong
/// daardoor naar Git-repository. Zulke fouten geven geen crash en geen melding —
/// je landt gewoon op het verkeerde tabblad — dus ze horen door een test
/// gevonden te worden en niet door een gebruiker.
///
/// Daar is sinds de verbindingenlijst een tweede soort stille fout bij gekomen:
/// de volgorde van de lijst bepaalt wélke server de app gebruikt. Een lijst die
/// in de verkeerde volgorde terugkomt, schrijft je werk naar de verkeerde klant
/// zonder ergens te klagen.
void main() {
  // De module Online opslag aan: deze suite toetst de online soorten zelf,
  // niet de modulepoort — die heeft zijn eigen test (#570,
  // online_storage_module_test.dart).
  setUp(
    () =>
        SharedPreferences.setMockInitialValues({'onlineStorageEnabled': true}),
  );

  // De sectiekop binnen een uitgeklapt paneel — het enige opschrift dat maar bij
  // één soort verbinding hoort. De hoofdletters komen van _sectionTitle.
  final webdavPanel = find.text('WebDAV-bron'.toUpperCase());
  final gitPanel = find.text('Git-repository'.toUpperCase());
  final s3Panel = find.text('S3-bucket'.toUpperCase());

  /// Zet verbindingen klaar in prefs, zoals ze na een eerdere sessie zouden
  /// staan.
  void seedConnections(List<Map<String, Object?>> connections) {
    SharedPreferences.setMockInitialValues({
      'onlineStorageEnabled': true,
      'storageConnections': jsonEncode(connections),
    });
  }

  Map<String, Object?> local(String id, String name, String path) => {
    'id': id,
    'name': name,
    'kind': 'local',
    'config': {'path': path},
  };

  Map<String, Object?> webdav(String id, String name, String host) => {
    'id': id,
    'name': name,
    'kind': 'webdav',
    'config': {'baseUrl': 'https://$host', 'username': 'brenno'},
  };

  Map<String, Object?> git(
    String id,
    String name, {
    String owner = '',
    String repo = '',
  }) => {
    'id': id,
    'name': name,
    'kind': 'git',
    'config': {
      'baseUrl': 'https://git.voorbeeld.nl',
      'owner': owner,
      'repo': repo,
      'provider': 'gitea',
    },
  };

  Future<void> openSettings(
    WidgetTester tester, {
    SettingsSection section = SettingsSection.storage,
    List<Override> overrides = const [],
  }) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              // Watcht de instellingen zodat de notifier al bestaat vóór de
              // dialoog opengaat. De dialoog kopieert de verbindingen één keer
              // in initState; laadt de provider pas daarna klaar, dan opent het
              // venster met een lege lijst en test deze suite niets.
              builder: (context, ref, _) {
                ref.watch(settingsProvider);
                return ElevatedButton(
                  onPressed: () =>
                      SettingsDialog.show(context, initialSection: section),
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Tikt iets aan dat onder de vouw kan liggen. Het venster is hoogstens 760
  /// hoog en het opslagtabblad is langer dan dat, dus zonder eerst scrollen tikt
  /// de test op coördinaten buiten beeld.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Voegt een verbinding van de gekozen soort toe via het menu op de knop.
  Future<void> addConnection(WidgetTester tester, String kindLabel) async {
    await tapVisible(tester, find.text('Verbinding toevoegen'));
    await tapVisible(tester, find.text(kindLabel));
  }

  /// Volgt een zoektreffer. `pumpAndSettle` kan hier niet: de sprong laat de
  /// sectiekop drie seconden oplichten, en op die lopende timer loopt settle
  /// stuk. Dus met de hand doorpompen — eerst het scrollen, dan de oplichttimer
  /// helemaal uit, zodat de test hem niet als leksel achterlaat.
  Future<void> followHit(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('opslag draagt één lijst verbindingen plus de exportmap', (
    tester,
  ) async {
    await openSettings(tester);

    // Wat er stond toen het nog verspreid lag: een lijst "Bibliotheken" en
    // daaronder een aparte lijst "Opslagwijzen" met vaste regels. Nu één lijst.
    expect(find.text('Bestandsverbindingen'.toUpperCase()), findsOneWidget);
    expect(find.text('Bibliotheken'.toUpperCase()), findsNothing);
    expect(find.text('Opslagwijzen'.toUpperCase()), findsNothing);
    expect(find.text('Verbinding toevoegen'), findsOneWidget);
  });

  testWidgets('zonder verbindingen staat er een uitnodiging', (tester) async {
    await openSettings(tester);
    expect(
      find.text('Nog geen verbinding — voeg er hieronder een toe.'),
      findsOneWidget,
    );
  });

  testWidgets('de lijst houdt de opgeslagen volgorde aan', (tester) async {
    // De volgorde is geen cosmetica: de bovenste van een soort is de server
    // waar de app naartoe schrijft. Komt de lijst in de verkeerde volgorde
    // terug, dan landt je werk stilletjes bij de verkeerde klant.
    seedConnections([
      webdav('b', 'Klant B', 'b.voorbeeld.nl'),
      webdav('a', 'Klant A', 'a.voorbeeld.nl'),
      local('c', 'Privé', '/home/prive'),
    ]);
    await openSettings(tester);

    final namen = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .map((f) => f.initialValue)
        .where((v) => v != null && v.isNotEmpty)
        .toList();
    expect(namen, containsAllInOrder(['Klant B', 'Klant A', 'Privé']));
  });

  testWidgets('een WebDAV-verbinding toevoegen klapt hem meteen open', (
    tester,
  ) async {
    await openSettings(tester);
    expect(webdavPanel, findsNothing);

    // Dichtgeklapt toevoegen zou als een mislukking lezen: er is nog niets te
    // zien tot de gebruiker hem invult.
    await addConnection(tester, 'WebDAV-server');
    expect(webdavPanel, findsOneWidget);
  });

  testWidgets('het git-paneel biedt een verbindingstest', (tester) async {
    // Git was de enige opslagsoort zonder testknop; elke instelfout kwam pas
    // bij de eerste opslag boven.
    seedConnections([git('g', 'Werk', owner: 'librekat', repo: 'decks')]);
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();

    expect(gitPanel, findsOneWidget);
    expect(find.text('Verbinding testen'), findsOneWidget);
  });

  testWidgets('de tokenrechten-uitleg wisselt met de soort forge', (
    tester,
  ) async {
    // Proactieve hulp onder het tokenveld: welke scope het token nodig heeft
    // verschilt per forge, en die uitleg hoort mee te bewegen met de keuze.
    seedConnections([git('g', 'Werk', owner: 'librekat', repo: 'decks')]);
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();

    // Gitea (de standaard): lokaal zoeken, geen serverzoeken.
    expect(find.textContaining('OciDeck zoekt lokaal'), findsOneWidget);
    expect(find.textContaining('repo-scope'), findsNothing);

    // Naar GitHub: de repo-scope, en de standaardbranch-beperking.
    await tester.ensureVisible(find.text('Forgejo of Gitea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgejo of Gitea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('repo-scope'), findsOneWidget);
    expect(find.textContaining('OciDeck zoekt lokaal'), findsNothing);

    // Naar GitLab: de drie scopes en de Advanced/Exact Search-voorwaarde.
    await tester.tap(find.text('GitHub').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitLab').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('read_api'), findsOneWidget);
    expect(find.textContaining('repo-scope'), findsNothing);
  });

  testWidgets('een halve git-configuratie test niet, maar zegt wat er '
      'mist', (tester) async {
    // Zonder eigenaar en repo valt er niets te bellen. Dat moet vóór het
    // netwerk worden afgevangen: een time-out als antwoord op een leeg veld
    // is een dure manier om "vul iets in" te zeggen.
    seedConnections([git('g', 'Werk')]);
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text('Verbinding testen'));

    expect(
      find.text('Vul server-URL, eigenaar en repository in'),
      findsOneWidget,
    );
  });

  testWidgets('er staat er hooguit één open', (tester) async {
    await openSettings(tester);

    await addConnection(tester, 'WebDAV-server');
    expect(webdavPanel, findsOneWidget);

    // Git openen sluit WebDAV: twee panelen tegelijk maken de lijst
    // onleesbaar, dus dat mag niet kunnen.
    await addConnection(tester, 'Git-repository');
    expect(gitPanel, findsOneWidget);
    expect(webdavPanel, findsNothing);
  });

  testWidgets('een S3-verbinding toevoegen klapt hem meteen open', (
    tester,
  ) async {
    await openSettings(tester);
    expect(s3Panel, findsNothing);

    await addConnection(tester, 'S3-bucket');
    expect(s3Panel, findsOneWidget);
    // De adresseringskeuze hoort meteen zichtbaar te zijn: bij een eigen MinIO
    // is dat de knop die het verschil maakt tussen werken en een 404.
    expect(find.text('Adressering'), findsOneWidget);
  });

  testWidgets('de statusregel van een S3-bron toont de bucketnaam', (
    tester,
  ) async {
    await openSettings(tester);
    await addConnection(tester, 'S3-bucket');

    expect(find.text('Niet ingesteld'), findsWidgets);

    // Niet de endpoint-host: twee buckets op hetzelfde endpoint is het
    // gangbare geval, dus de host onderscheidt de rijen juist niet.
    await tester.enterText(
      find.widgetWithText(TextField, 'Endpoint'),
      'https://s3.eu-central-1.amazonaws.com',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Bucket'), 'decks');
    await tester.pumpAndSettle();

    expect(find.text('Niet ingesteld'), findsNothing);
    // Twee keer: in het invulveld zelf en in de statusregel van de rij. Anders
    // dan bij WebDAV, waar de statusregel de host uit de URL afleidt, is de
    // bucketnaam letterlijk wat je intypte. De statusregel draagt er sinds de
    // derde stand een achtervoegsel bij, dus niet op exacte tekst matchen.
    expect(find.textContaining('decks'), findsNWidgets(2));
  });

  testWidgets('een lokale map heeft niets uit te klappen', (tester) async {
    seedConnections([local('a', 'Privé', '/home/prive')]);
    await openSettings(tester);

    // Een map is met het kiezen van de map al klaar; er hoort dus geen
    // uitklapknop bij te staan.
    expect(find.byTooltip('Instellingen tonen'), findsNothing);
    expect(find.text('prive'), findsOneWidget);
  });

  testWidgets('de statusregel beweegt mee met wat je intypt', (tester) async {
    await openSettings(tester);
    await addConnection(tester, 'WebDAV-server');

    expect(find.text('Niet ingesteld'), findsWidgets);

    // Een TextEditingController laat het venster met rust, dus zonder een
    // uitdrukkelijke koppeling blijft hier "Niet ingesteld" staan terwijl de
    // server er net onder is ingevuld. Dat is precies de regel waarop je afgaat
    // als de lijst weer dichtgeklapt is.
    await tester.enterText(
      find.widgetWithText(TextField, 'Server-URL'),
      'https://cloud.voorbeeld.nl',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Gebruikersnaam'),
      'brenno',
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('cloud.voorbeeld.nl'), findsWidgets);
  });

  testWidgets('een geplakte DAV-URL wordt opgemerkt en uit elkaar gehaald', (
    tester,
  ) async {
    // Nextcloud toont deze URL in zijn eigen scherm, dus mensen plakken hem
    // hier. Het pad verdween daarna stil — inclusief de submap die ze er
    // bewust in hadden staan.
    await openSettings(tester);
    await addConnection(tester, 'WebDAV-server');

    await tester.enterText(
      find.widgetWithText(TextField, 'Server-URL'),
      'https://cloud.voorbeeld.nl/remote.php/dav/files/jan/Presentaties',
    );
    await tester.pumpAndSettle();

    expect(find.text('Overnemen'), findsOneWidget);
    await tapVisible(tester, find.text('Overnemen'));

    final url = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Server-URL'),
    );
    expect(url.controller!.text, 'https://cloud.voorbeeld.nl');
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Gebruikersnaam'))
          .controller!
          .text,
      'jan',
    );
    expect(
      tester
          .widget<TextField>(
            find.widgetWithText(TextField, 'Submap (optioneel)'),
          )
          .controller!
          .text,
      '/Presentaties',
    );
    // De hint hoort te verdwijnen zodra er niets meer te corrigeren valt.
    expect(find.text('Overnemen'), findsNothing);
  });

  testWidgets('een gewone server-URL levert geen hint op', (tester) async {
    await openSettings(tester);
    await addConnection(tester, 'WebDAV-server');

    await tester.enterText(
      find.widgetWithText(TextField, 'Server-URL'),
      'https://cloud.voorbeeld.nl',
    );
    await tester.pumpAndSettle();

    expect(find.text('Overnemen'), findsNothing);
  });

  testWidgets('overnemen overschrijft niet wat je zelf hebt ingetypt', (
    tester,
  ) async {
    // De geplakte URL is jonger dan de velden eronder, maar niet
    // gezaghebbender: wie zelf een gebruikersnaam koos, houdt hem.
    await openSettings(tester);
    await addConnection(tester, 'WebDAV-server');

    await tester.enterText(
      find.widgetWithText(TextField, 'Gebruikersnaam'),
      'brenno',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Server-URL'),
      'https://cloud.voorbeeld.nl/remote.php/dav/files/jan/Presentaties',
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Overnemen'));

    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Gebruikersnaam'))
          .controller!
          .text,
      'brenno',
    );
    // De URL wordt wél altijd opgeschoond — daar staat de knop voor.
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Server-URL'))
          .controller!
          .text,
      'https://cloud.voorbeeld.nl',
    );
  });

  testWidgets('een ingevulde maar ongeteste bron leest niet als in orde', (
    tester,
  ) async {
    // De regel werd groen zodra de vélden gevuld waren — ook bij een server
    // die nog nooit was aangeraakt. Dat beloofde iets wat niemand had
    // gecontroleerd.
    seedConnections([webdav('a', 'Klant A', 'a.voorbeeld.nl')]);
    await openSettings(tester);

    expect(find.textContaining('niet getest'), findsOneWidget);
  });

  testWidgets('een eerder geslaagde test blijft staan', (tester) async {
    seedConnections([
      {
        ...webdav('a', 'Klant A', 'a.voorbeeld.nl'),
        'verifiedAt': '2026-07-19T14:22:00.000',
      },
    ]);
    await openSettings(tester);

    expect(find.textContaining('niet getest'), findsNothing);
  });

  testWidgets('de server wijzigen laat de oude uitslag vervallen', (
    tester,
  ) async {
    // Een geslaagde test ging over een andere server. Hem laten staan zou een
    // groen vinkje opleveren voor iets dat nooit is geprobeerd.
    seedConnections([
      {
        ...webdav('a', 'Klant A', 'a.voorbeeld.nl'),
        'verifiedAt': '2026-07-19T14:22:00.000',
      },
    ]);
    await openSettings(tester);
    expect(find.textContaining('niet getest'), findsNothing);

    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Server-URL'),
      'https://b.voorbeeld.nl',
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('niet getest'), findsOneWidget);
  });

  testWidgets('de branch is in te vullen en blijft bewaard', (tester) async {
    // Er was geen veld voor, dus stond hij altijd op `main`: een repo op
    // `master` was via de instellingen onbruikbaar, en bewust op een andere
    // branch werken kon niet.
    seedConnections([
      {
        ...git('g', 'Werk', owner: 'librekat', repo: 'decks'),
        'config': {
          'baseUrl': 'https://git.voorbeeld.nl',
          'owner': 'librekat',
          'repo': 'decks',
          'provider': 'gitea',
          'defaultBranch': 'ontwikkel',
        },
      },
    ]);
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(
            find.widgetWithText(TextField, 'Branch (optioneel)'),
          )
          .controller!
          .text,
      'ontwikkel',
    );
  });

  testWidgets('een verbinding verwijderen haalt hem uit de lijst', (
    tester,
  ) async {
    seedConnections([
      webdav('a', 'Klant A', 'a.voorbeeld.nl'),
      local('b', 'Privé', '/home/prive'),
    ]);
    await openSettings(tester);
    // findsWidgets en niet findsOneWidget: de hosttekst staat zowel in de
    // statusregel als — onzichtbaar — als hint van het lege naamveld.
    expect(find.text('a.voorbeeld.nl'), findsWidgets);

    await tapVisible(tester, find.byTooltip('Verbinding verwijderen').first);
    expect(find.text('a.voorbeeld.nl'), findsNothing);
    expect(find.text('prive'), findsOneWidget);
  });

  for (final outcome in [
    'annuleren',
    'opslaan',
    'wisfout en opnieuw proberen',
    'nieuw werk vóór Opslaan',
    'bijgewerkt concept vóór Opslaan',
    if (!kIsWeb) 'gewijzigd bestand vóór Opslaan',
    if (!kIsWeb) 'annuleren op schijf',
  ]) {
    testWidgets('los Git-concept na bevestiging en $outcome', (tester) async {
      const repo = GitRepoConfig(
        baseUrl: 'https://git.voorbeeld.nl',
        owner: 'team',
        repo: 'proef',
      );
      seedConnections([git('g', 'Proef', owner: repo.owner, repo: repo.repo)]);
      final prefs = await SharedPreferences.getInstance();
      final draft = 'git_draft::${repo.storageSlug}::decks/los';
      final lateDraft = outcome.startsWith('nieuw');
      final changed = outcome.endsWith('vóór Opslaan');
      final onDisk =
          outcome.contains('bestand') || outcome.endsWith('op schijf');
      if (!lateDraft && !onDisk) await prefs.setString(draft, '{}');
      final failOnce = outcome.startsWith('wisfout');
      final save = !outcome.startsWith('annuleren');
      final support = Directory.systemTemp.createTempSync(
        'ocideck_git_settings_',
      );
      addTearDown(() => support.deleteSync(recursive: true));
      final file = File(
        '${support.path}/git_mirror/${repo.storageSlug}/decks/los/deck.md',
      );
      if (onDisk) {
        file.parent.createSync(recursive: true);
        file.writeAsStringSync('eerste');
      }
      bool hasDraft() => onDisk ? file.existsSync() : prefs.containsKey(draft);
      await openSettings(
        tester,
        overrides: [
          settingsProvider.overrideWith(
            (ref) => SettingsNotifier(
              diskTraces: _TestTraces(supportDir: support, failOnce: failOnce),
              secretStore: SecretStore(canStore: false),
            ),
          ),
        ],
      );
      final remove = find.byTooltip('Verbinding verwijderen');
      Future<void> requestRemoval() async {
        await tapVisible(tester, remove);
        await pumpUntil(
          tester,
          () =>
              find.text('Toch verwijderen').evaluate().isNotEmpty ||
              remove.evaluate().isEmpty,
        );
      }

      await requestRemoval();
      if (!lateDraft) {
        expect(find.textContaining('decks/los'), findsOneWidget);
        await tapVisible(tester, find.text('Verbinding behouden'));
        expect(remove, findsOneWidget);
        expect(hasDraft(), isTrue);
        await requestRemoval();
        await tapVisible(tester, find.text('Toch verwijderen'));
        expect(hasDraft(), isTrue);
      }
      if (changed) {
        if (onDisk) {
          file.writeAsStringSync('tweede');
        } else {
          await prefs.setString(draft, '{"deck.md":"later"}');
        }
      }
      final action = find.descendant(
        of: find.byKey(const Key('settings-footer')),
        matching: find.text(save ? 'Opslaan' : 'Annuleren'),
      );
      await tapVisible(tester, action);
      final error = find.text(
        'Verwijderen is niet gelukt. Probeer het opnieuw.',
      );
      if (changed) {
        await pumpUntil(
          tester,
          () => find
              .text('Er wacht nog werk dat niet verstuurd is')
              .evaluate()
              .isNotEmpty,
        );
        expect(
          find.text('Er wacht nog werk dat niet verstuurd is'),
          findsOneWidget,
        );
        if (onDisk) {
          expect(file.readAsStringSync(), 'tweede');
        } else {
          expect(prefs.getString(draft), '{"deck.md":"later"}');
        }
        expect(
          jsonDecode(prefs.getString('storageConnections')!) as List,
          hasLength(1),
        );
        await tapVisible(tester, find.text('OK'));
        await requestRemoval();
        expect(find.textContaining('decks/los'), findsOneWidget);
        await tapVisible(tester, find.text('Toch verwijderen'));
        await tapVisible(tester, action);
      }
      if (failOnce) {
        expect(error, findsOneWidget);
        expect(hasDraft(), isTrue);
        expect(
          jsonDecode(prefs.getString('storageConnections')!) as List,
          hasLength(1),
        );
        await tapVisible(tester, find.text('OK'));
        await tapVisible(tester, action);
      }
      await pumpUntil(
        tester,
        () =>
            find.byType(SettingsDialog).evaluate().isEmpty ||
            error.evaluate().isNotEmpty,
      );
      expect(error, findsNothing);
      expect(hasDraft(), !save);
      final stored = jsonDecode(prefs.getString('storageConnections')!) as List;
      expect(stored.length, save ? 0 : 1);
    });
  }

  testWidgets('een zoektreffer landt op het tabblad dat hij noemt', (
    tester,
  ) async {
    await openSettings(
      tester,
      section: SettingsSection.general,
      overrides: [infoSafetyRevealProvider.overrideWithValue(true)],
    );

    // Dit is de regressie. Met volgnummers sprong "sjabloon" naar
    // Git-repository, omdat de zoekindex onder het ingeschoven git-tabblad niet
    // was hernummerd.
    await tester.enterText(find.byType(TextField).first, 'Nieuw sjabloon');
    await tester.pumpAndSettle();
    await followHit(tester, 'Nieuw sjabloon');

    expect(find.text('Eigen checklists'.toUpperCase()), findsOneWidget);
  });

  testWidgets('een treffer in een soort klapt de bovenste ervan open', (
    tester,
  ) async {
    // De bovenste, want dat is ook de verbinding die de app als standaard
    // gebruikt — springen naar een andere zou over de verkeerde server gaan.
    seedConnections([
      webdav('a', 'Klant A', 'a.voorbeeld.nl'),
      webdav('b', 'Klant B', 'b.voorbeeld.nl'),
    ]);
    await openSettings(
      tester,
      section: SettingsSection.general,
      overrides: [infoSafetyRevealProvider.overrideWithValue(true)],
    );

    // Zonder het uitklappen staat het anker niet in de boom en komt de sprong
    // stilletjes nergens op uit: je landt op Opslag en mag zelf gaan zoeken.
    await tester.enterText(find.byType(TextField).first, 'Verbinding testen');
    await tester.pumpAndSettle();
    await followHit(tester, 'Verbinding testen');

    expect(webdavPanel, findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'Server-URL'),
      findsOneWidget,
      reason: 'precies één paneel open, dat van de bovenste verbinding',
    );
  });

  testWidgets('de verbindingsrij toont de live-status als stip', (
    tester,
  ) async {
    // Eén lokale map (altijd bereikbaar) en één remote die de nep-probe
    // onbereikbaar vindt: twee rijen, twee kleuren uit dezelfde provider als
    // het lampje op het openscherm.
    seedConnections([
      local('l1', 'Schijf', '/tmp/decks'),
      webdav('w1', 'Kantoor', 'cloud.example'),
    ]);
    await openSettings(
      tester,
      overrides: [
        storageProbeProvider.overrideWithValue(
          (c, secrets) async => c.id != 'w1',
        ),
      ],
    );

    final dots = tester.widgetList<StatusDot>(find.byType(StatusDot)).toList();
    // De lokale map staat meteen groen; de remote is geprobed en rood.
    expect(
      dots.map((d) => d.level),
      containsAllInOrder([StatusLevel.ok, StatusLevel.unreachable]),
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Tooltip &&
            (w.message ?? '').contains('Kantoor: niet bereikbaar'),
      ),
      findsOneWidget,
    );
  });
}
