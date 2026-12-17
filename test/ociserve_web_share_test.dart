import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/app.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/state/ociserve_edit.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/widgets/shell/ociserve_save.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

const _host = 'https://files.test:4040';
const _org = '11111111-2222-3333-4444-555555555555';
const _id = '12345678-90ab-cdef-0123-456789abcdef';
const _other = 'aaaaaaa1-bbbb-cccc-dddd-eeeeeeeeeeee';
const _button = Key('ociserve-share');
const _label = 'Laatst opgeslagen versie delen';

class _Launcher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String>[];
  bool success = true;

  @override
  get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    expect(options.webOnlyWindowName, '_blank');
    opened.add(url);
    return success;
  }
}

Future<OciServeFileSource> _read({
  String id = _id,
  bool guest = false,
  bool writable = true,
  String? canShare = 'true',
}) async {
  final path = guest
      ? '/files/shared/$_org/nodes/$id/content'
      : '/api/v1/organizations/$_org/files/$id/content';
  final source = OciServeFileSource.from(
    Uri.parse('$_host/ocideck/?deck=ignored#secret'),
    '$_host$path',
  )!;
  expect(source.shareUri, isNull);
  await source.read(
    client: MockClient((req) async {
      expect(req.method, 'GET');
      if (req.url.path.endsWith('/me')) {
        expect(guest, isFalse);
        return http.Response('{"csrf_token":"session"}', 200);
      }
      return http.Response(
        'Bron',
        200,
        headers: {
          'content-disposition': 'attachment; filename=bron.md',
          'x-ociserve-can-write': writable.toString(),
          'x-ociserve-can-share': ?canShare,
          'etag': '"${'a' * 64}"',
        },
      );
    }),
  );
  return source;
}

void main() {
  test('De bestandsbron bindt beheer aan de gekozen organisatie', () async {
    final file = await _read(canShare: 'false');
    final guest = await _read(guest: true);
    expect(file.filesUri.toString(), '$_host/files/#organization=$_org');
    expect(guest.filesUri.toString(), '$_host/files/');
    var calls = 0;
    final membership = {
      'organization_id': _org,
      'status': 'active',
      'effective_capabilities': ['org:admin'],
    };
    Future<Uri?> check(
      OciServeFileSource source, {
      Object available = true,
      Map<String, Object>? entry,
      int status = 200,
      String? response,
    }) => source.keikoUri(
      client: MockClient((req) async {
        calls++;
        expect(req.url.toString(), '$_host/api/v1/me');
        expect(req.followRedirects, isFalse);
        expect(req.headers.containsKey('Authorization'), isFalse);
        expect(req.headers.containsKey('X-CSRF-Token'), isFalse);
        return http.Response(
          response ??
              jsonEncode({
                'keiko_available': available,
                'memberships': [
                  {...membership, 'organization_id': _other},
                  entry ?? membership,
                ],
              }),
          status,
        );
      }),
    );
    expect(await check(guest), isNull);
    expect(calls, 0);
    expect((await check(file)).toString(), '$_host/keiko/?organization=$_org');
    expect(await check(file, status: 401), isNull);
    expect(await check(file, status: 302), isNull);
    expect(await check(file, response: '<html>'), isNull);
    expect(await check(file, available: 'true'), isNull);
    expect(await check(file, available: false), isNull);
    expect(
      await check(file, entry: {...membership, 'status': 'suspended'}),
      isNull,
    );
    expect(
      await check(
        file,
        entry: {
          ...membership,
          'effective_capabilities': ['content:edit'],
        },
      ),
      isNull,
    );
  });

  test('Opslaan kan deelrecht alleen behouden of intrekken', () async {
    Future<void> save(OciServeFileSource source, String? share) async {
      final result = await source.save(
        utf8.encode('Bewerkt'),
        client: MockClient((req) async {
          expect(req.method, 'PUT');
          return http.Response(
            '',
            204,
            headers: {'etag': '"${'b' * 64}"', 'x-ociserve-can-share': ?share},
          );
        }),
      );
      expect(result, 204);
      expect(source.canWrite, isTrue);
    }

    for (final denied in [null, 'false', '1', 'true, false']) {
      final writer = await _read(canShare: denied);
      expect(writer.canWrite, isTrue);
      expect(writer.shareUri, isNull);
      await save(writer, 'true');
      expect(writer.shareUri, isNull);
      final owner = await _read();
      await save(owner, 'true');
      expect(owner.shareUri, isNotNull);
      await save(owner, denied);
      expect(owner.shareUri, isNull);
      await save(owner, 'true');
      expect(owner.shareUri, isNull);
    }
  });

  test('Alleen de bevoegde accountbron opent deelbeheer', () async {
    final guest = await _read(guest: true);
    expect(guest.canWrite, isTrue);
    expect(guest.shareUri, isNull);
    expect((await _read(writable: false)).shareUri, isNull);
    final source = await _read();
    final converted = OciServeEdit.imported(
      'bron.key',
      utf8.encode('Bron'),
      source: source,
      document: MarkdownDocument.parse('Bron'),
    );
    expect(converted.canWrite, isFalse);
    expect(converted.shareUri.toString(), '$_host/files/#share=$_org/$_id');
    await source.save(
      utf8.encode('Na'),
      client: MockClient((_) async => http.Response('', 403)),
    );
    expect(converted.shareUri, isNull);
  });

  testWidgets('De deelknop volgt het tabblad en bewaart de lokale tekst', (
    tester,
  ) async {
    final previous = UrlLauncherPlatform.instance;
    final launcher = _Launcher();
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = previous);
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({
      'app_consent_accepted': true,
      'languageCode': 'nl',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final tabs = container.read(tabsProvider.notifier);
    final bytes = utf8.encode('Bron');
    Future<TabInfo> open(OciServeFileSource source) async {
      final file = OciServeEdit.open('bron.md', bytes, source: source);
      await tabs.openDeckFromBytes(bytes, 'bron.md', serverFile: file);
      return tabs.currentState.current!;
    }

    final first = await open((await tester.runAsync(_read))!);
    await open((await tester.runAsync(() => _read(id: _other)))!);
    await open((await tester.runAsync(() => _read(canShare: 'false')))!);
    await open((await tester.runAsync(() => _read(guest: true)))!);
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OciDeckApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_button), findsNothing);
    await tester.tap(find.byKey(const Key('ociserve-files')));
    await tester.pumpAndSettle();
    expect(launcher.opened.single, '$_host/files/');
    launcher.opened.clear();
    tabs.selectTab(2);
    await tester.pumpAndSettle();
    expect(find.byKey(_button), findsNothing);
    expect(tabs.currentState.current!.serverFile!.canWrite, isTrue);
    tabs.selectTab(0);
    await tester.pumpAndSettle();
    first.documentNotifier!.edit('Concept');
    await tester.pump();
    await tester.tap(find.byKey(const Key('ociserve-files')));
    await tester.pumpAndSettle();
    expect(launcher.opened.single, '$_host/files/#organization=$_org');
    launcher.opened.clear();
    expect(find.text(_label), findsOneWidget);
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(launcher.opened, ['$_host/files/#share=$_org/$_id']);
    expect(first.isDirty, isTrue);
    expect(first.documentNotifier!.currentState.document!.source, 'Concept');
    tabs.selectTab(1);
    await tester.pumpAndSettle();
    launcher.success = false;
    await tester.tap(find.byKey(_button));
    await tester.pumpAndSettle();
    expect(launcher.opened.last, '$_host/files/#share=$_org/$_other');
    expect(
      find.text('Delen is niet gelukt. Probeer het opnieuw.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Op een smal scherm heeft de deelknop een toegankelijke naam', (
    tester,
  ) async {
    AppLocalizations.setActiveLanguageCode('nl');
    final file = OciServeEdit.open(
      'bron.md',
      utf8.encode('Bron'),
      source: (await tester.runAsync(_read))!,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: OciServeFileBar(file: file, save: () {}),
          ),
        ),
      ),
    );
    expect(tester.widget<IconButton>(find.byKey(_button)).tooltip, _label);
  });
}
