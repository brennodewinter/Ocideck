import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/state/ociserve_edit.dart';
import 'package:ocideck/widgets/shell/ociserve_conflict.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'support/pump_until.dart';

/// Na een conflict of een verloren antwoord schrijft niets vanzelf. De
/// dialoog kiest, en een derde wijziging tijdens die keuze maakt de keuze
/// ongeldig.
void main() {
  const id = '12345678-90ab-cdef-0123-456789abcdef';
  const host = 'https://files.test:4040';
  final page = Uri.parse('$host/ocideck/');
  final url = '$host/files/shared/$id/nodes/$id/content';
  final initial = '"${'a' * 64}"';
  final updated = '"${'b' * 64}"';
  final third = '"${'c' * 64}"';
  final local = Uint8List.fromList(utf8.encode('# Lokaal\n'));
  final server = Uint8List.fromList(utf8.encode('# Server\n'));

  setUp(() => AppLocalizations.setActiveLanguageCode('nl'));

  testWidgets(
    'een verloren antwoord wordt bevestigd zonder tweede schrijfactie',
    (tester) async {
      final remote = _Remote(id: id, body: local, etag: initial);
      final source = await _open(tester, page, url, remote);
      remote.loseNextPut = true;
      expect(
        await tester.runAsync(() => source.save(server, client: remote.client)),
        0,
      );
      expect(source.saveUnconfirmed, isTrue);
      remote.body = server;
      remote.etag = updated;
      await http.runWithClient(() async {
        final recovery = await _run(
          tester,
          () => OciServeEdit.open('kust.md', server, source: source),
          status: 0,
          sent: server,
        );
        await _tap(tester, 'Controleren');
        await pumpUntil(
          tester,
          () => recovery.done,
          reason: 'de controle gaf geen uitkomst',
        );
        expect(recovery.error, isNull);
        expect(recovery.value, OciServeRecovery.stored);
        expect(remote.puts, 1);
        expect(find.textContaining('staat op de server'), findsOneWidget);
      }, () => remote.client);
    },
  );

  testWidgets('de serverversie vervangt het deck en schrijft niet terug', (
    tester,
  ) async {
    final remote = _Remote(id: id, body: local, etag: initial);
    final source = await _open(tester, page, url, remote);
    remote.body = server;
    remote.etag = updated;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final deck = container.read(deckProvider.notifier);
    deck.newDeck('Lokaal');
    final revision = container.read(deckProvider).revision;
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 409,
        sent: local,
        deck: deck,
      );
      await _tap(tester, 'Serverversie laden');
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'de serverkeuze gaf geen uitkomst',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.loaded);
      expect(container.read(deckProvider).revision, revision + 1);
      expect(remote.puts, 0);
    }, () => remote.client);
  });

  testWidgets('een document neemt de servertekst over en blijft schoon', (
    tester,
  ) async {
    final remote = _Remote(id: id, body: local, etag: initial);
    final source = await _open(tester, page, url, remote);
    remote.body = server;
    remote.etag = updated;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final document = container.read(documentProvider.notifier);
    document.loadDocument(MarkdownDocument.parse('# Lokaal\n'));
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 409,
        sent: local,
        document: document,
      );
      await _tap(tester, 'Serverversie laden');
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'het document kreeg de serverversie niet',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.loaded);
      expect(container.read(documentProvider).document!.source, '# Server\n');
      expect(container.read(documentProvider).isDirty, isFalse);
      expect(remote.puts, 0);
    }, () => remote.client);
  });

  testWidgets('mijn versie gaat pas na de keuze naar de server', (
    tester,
  ) async {
    final remote = _Remote(id: id, body: local, etag: initial);
    final source = await _open(tester, page, url, remote);
    remote.body = server;
    remote.etag = updated;
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 412,
        sent: local,
      );
      await _tap(tester, 'Mijn versie bewaren');
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'de eigen versie werd niet opgeslagen',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.stored);
      expect(remote.puts, 1);
    }, () => remote.client);
  });

  testWidgets('annuleren laat de lokale tekst en de server met rust', (
    tester,
  ) async {
    final remote = _Remote(id: id, body: local, etag: initial);
    final source = await _open(tester, page, url, remote);
    remote.body = server;
    remote.etag = updated;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final deck = container.read(deckProvider.notifier);
    deck.newDeck('Lokaal');
    final revision = container.read(deckProvider).revision;
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 409,
        sent: local,
        deck: deck,
      );
      await _tap(tester, 'Annuleren');
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'annuleren gaf geen uitkomst',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.abandoned);
      expect(container.read(deckProvider).revision, revision);
      expect(remote.puts, 0);
    }, () => remote.client);
  });

  testWidgets('een wijziging tijdens de keuze maakt die keuze ongeldig', (
    tester,
  ) async {
    final remote = _Remote(id: id, body: local, etag: initial, third: third);
    final source = await _open(tester, page, url, remote);
    remote.body = server;
    remote.etag = updated;
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 409,
        sent: local,
      );
      await _tap(tester, 'Mijn versie bewaren');
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'de derde wijziging werd niet gezien',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.abandoned);
      expect(remote.puts, 0);
      expect(find.textContaining('niet opgeslagen'), findsOneWidget);
    }, () => remote.client);
  });

  testWidgets('een andere ontvanger mag niet terugschrijven', (tester) async {
    final remote = _Remote(id: id, body: local, etag: initial, listed: false);
    final source = await _open(tester, page, url, remote);
    remote.body = server;
    remote.etag = updated;
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 409,
        sent: local,
      );
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'een vreemde ontvanger kreeg geen weigering',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.abandoned);
      expect(find.textContaining('niet vastgesteld'), findsOneWidget);
      expect(remote.puts, 0);
    }, () => remote.client);
  });

  testWidgets('afmelden bij een verlopen sessie schrijft niet', (tester) async {
    final remote = _Remote(id: id, body: local, etag: initial);
    final source = await _open(tester, page, url, remote);
    await http.runWithClient(() async {
      final recovery = await _run(
        tester,
        () => OciServeEdit.open('kust.md', local, source: source),
        status: 401,
        sent: local,
      );
      await _tap(tester, 'Annuleren');
      await pumpUntil(
        tester,
        () => recovery.done,
        reason: 'de verlopen sessie bleef open',
      );
      expect(recovery.error, isNull);
      expect(recovery.value, OciServeRecovery.abandoned);
      expect(remote.puts, 0);
    }, () => remote.client);
  });

  testWidgets('opnieuw aanmelden opent geen tweede schrijfactie', (
    tester,
  ) async {
    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _ClosedLauncher();
    addTearDown(() => UrlLauncherPlatform.instance = previous);
    bool? again;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('nl'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                again = await promptOciServeLogin(
                  context,
                  Uri.parse('$host/files/'),
                );
              },
              child: const Text('start'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => find.text('Opnieuw aanmelden').evaluate().isNotEmpty,
      reason: 'de aanmeldvraag verscheen niet',
    );
    await tester.tap(find.text('Opnieuw aanmelden'));
    await pumpUntil(
      tester,
      () => again == false,
      reason: 'de browser kon niet worden geopend en dat bleef hangen',
    );
  });
}

class _Remote {
  _Remote({
    required this.id,
    required this.body,
    required this.etag,
    this.third,
    this.listed = true,
  });

  final String id;
  Uint8List body;
  String etag;
  final String? third;
  final bool listed;
  var contentGets = 0;
  var puts = 0;
  var loseNextPut = false;

  late final MockClient client = MockClient((req) async {
    if (req.url.path == '/files/shared') {
      final raw = listed ? '{"items":[{"share_id":"$id"}]}' : '{}';
      return http.Response(raw, 200);
    }
    if (req.method == 'PUT') {
      puts++;
      if (loseNextPut) {
        loseNextPut = false;
        return http.Response('', 204);
      }
      return http.Response('', 204, headers: {'etag': '"${'d' * 64}"'});
    }
    contentGets++;
    final tag = third != null && contentGets >= 3 ? third! : etag;
    return http.Response.bytes(
      body,
      200,
      headers: {
        'content-disposition': 'attachment; filename=kust.md',
        'etag': tag,
        'x-ociserve-can-write': 'true',
      },
    );
  });
}

Future<OciServeFileSource> _open(
  WidgetTester tester,
  Uri page,
  String url,
  _Remote remote,
) async {
  final source = OciServeFileSource.from(page, url)!;
  // Een widgettest draait op nep-tijd. De mock-lezing komt pas vooruit in
  // runAsync; zonder dat blijft het wachten op een antwoord dat er al is.
  final read = await tester.runAsync(() => source.read(client: remote.client));
  expect(read, isNotNull);
  expect(source.canWrite, isTrue);
  expect(source.name, 'kust.md');
  // De dialoog gooit de http-zone weg. Zonder deze client gaat de controle
  // na de knop het echte netwerk op.
  source.harnessClient = remote.client;
  return source;
}

/// De uitkomst komt binnen nadat de test op een knop heeft gedrukt.
Future<_Outcome> _run(
  WidgetTester tester,
  OciServeEdit Function() edit, {
  required int status,
  required Uint8List sent,
  DeckNotifier? deck,
  DocumentNotifier? document,
}) async {
  final outcome = _Outcome();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('nl'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: const Scaffold(body: SizedBox.shrink()),
    ),
  );
  // Start in de zone van de aanroeper. Een knop laat Flutter de callback
  // buiten die zone uitvoeren, en dan gaat het verzoek het echte netwerk op.
  final context = tester.element(find.byType(Scaffold));
  unawaited(
    resolveOciServeSave(
      context: context,
      file: edit(),
      status: status,
      sent: sent,
      deck: deck,
      document: document,
    ).then(
      (value) => outcome.value = value,
      onError: (Object error) => outcome.error = error,
    ),
  );
  await tester.pump();
  return outcome;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await pumpUntil(
    tester,
    () => find.text(label).evaluate().isNotEmpty,
    reason: 'de knop "$label" verscheen niet',
  );
  await tester.tap(find.text(label));
  await tester.pump();
}

class _Outcome {
  OciServeRecovery? value;
  Object? error;
  bool get done => value != null || error != null;
}

class _ClosedLauncher extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  @override
  get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    throw Exception('geen browser');
  }
}
