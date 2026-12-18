import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ociserve_file_contract/ociserve_file_contract.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/ociserve_models.dart';
import 'package:ocideck/models/ociserve_settings.dart';
import 'package:ocideck/services/ociserve/ociserve_gateway.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/state/ociserve_provider.dart';
import 'package:ocideck/widgets/dialogs/ociserve_file_browser.dart';
import 'package:ocideck/widgets/dialogs/ociserve_file_shares.dart';
import 'package:ocideck/widgets/dialogs/ociserve_passkeys_button.dart';
import 'package:ocideck/widgets/shell/ociserve_file_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

const file = CatalogEntry(
  id: '12345678-1234-4234-8234-123456789abc',
  name: 'Veilig.md',
  directory: false,
  size: 3,
  etag: '"v1"',
);
const folder = CatalogEntry(
  id: '12345678-1234-4234-8234-123456789abd',
  name: 'Lesmateriaal',
  canShare: true,
  directory: true,
);
const root = CatalogEntry(id: 'root', name: '', directory: true);
const memberships = [
  OciServeMembership(
    organizationId: 'org-a',
    name: 'Team A',
    capabilities: ['content:create', 'content:edit'],
  ),
  OciServeMembership(
    organizationId: 'org-b',
    name: 'Team B',
    capabilities: ['content:create'],
  ),
];
const initial = OciServeState(
  settings: OciServeSettings(enabled: true, baseUrl: 'https://files.example'),
  status: OciServeStatus.authenticated,
  account: OciServeAccount(id: 'a', memberships: memberships),
);

class Api implements OciServeApi {
  final folders = <String>[];
  String? cursor;
  Completer<CatalogPage>? delay;
  bool revoked = false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Future<CatalogPage> files({
    required String accessToken,
    required String organizationId,
    String folderId = 'root',
    String? cursor,
  }) async {
    folders.add('$organizationId:$folderId');
    this.cursor = cursor;
    if (delay != null && organizationId == 'org-a') {
      return delay!.future;
    }
    if (organizationId == 'org-b') {
      return const CatalogPage(root, [], [CatalogCrumb('root', '')], null);
    }
    return CatalogPage(
      folderId == 'root' ? root : folder,
      folderId == 'root' ? [folder] : [file],
      [
        const CatalogCrumb('root', ''),
        if (folderId != 'root') CatalogCrumb(folder.id, folder.name),
      ],
      folderId == 'root'
          ? null
          : cursor == null
          ? 'page2'
          : null,
    );
  }

  @override
  Future<Uint8List> fileContent({
    required String accessToken,
    required String organizationId,
    required CatalogEntry entry,
  }) async => Uint8List.fromList([35, 32, 65]);
  @override
  Future<ManagedSharePage> fileShares({
    required String accessToken,
    required String organizationId,
    String? cursor,
  }) async => ManagedSharePage([
    ManagedFileShare(
      id: file.id,
      rootId: folder.id,
      expiresAt: DateTime.utc(2099),
      status: 'active',
      passwordProtected: true,
      revision: 2,
    ),
  ], null);
  @override
  Future<void> revokeFileShare({
    required String accessToken,
    required String organizationId,
    required String shareId,
  }) async {
    revoked = true;
  }
}

class Session extends OciServeNotifier {
  Session(this.api);
  final Api api;
  OciServeState starting = initial;
  int passkeyCalls = 0;
  @override
  Future<bool> managePasskeys() async {
    passkeyCalls++;
    return true;
  }

  @override
  OciServeState build() => starting;
  @override
  Future<T> fileOperation<T>(
    String organizationId,
    Future<T> Function(OciServeApi, String) operation, {
    OciServeRequestScope? scope,
  }) => operation(api, 'not-a-real-token');
  void switchAccount() => state = initial.copyWith(
    account: const OciServeAccount(id: 'b', memberships: memberships),
  );
  void signOut() =>
      state = const OciServeState(status: OciServeStatus.signedOut);
}

Future<ProviderContainer> host(
  WidgetTester tester,
  Api api,
  Widget dialog, {
  void Function(OciServeFileSelection?)? onSelection,
}) async {
  AppLocalizations.setActiveLanguageCode('nl');
  final container = ProviderContainer(
    overrides: [ociServeProvider.overrideWith(() => Session(api))],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('nl'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<OciServeFileSelection>(
                context: context,
                builder: (_) => dialog,
              ).then((value) => onSelection?.call(value)),
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Start'));
  await tester.pumpAndSettle();
  return container;
}

const editable = CatalogEntry(
  id: '12345678-1234-4234-8234-123456789abf',
  name: 'Bron.md',
  directory: false,
  canShare: true,
  canWrite: true,
);

class _CatalogGateway extends Api implements OciServeGateway {
  _CatalogGateway(this.listed, this.writable);
  final bool listed, writable;

  @override
  Future<CatalogPage> files({
    required String accessToken,
    required String organizationId,
    String folderId = 'root',
    String? cursor,
  }) async => CatalogPage(
    root,
    [
      CatalogEntry(
        id: editable.id,
        name: editable.name,
        directory: false,
        canShare: true,
        canWrite: listed,
      ),
    ],
    const [CatalogCrumb('root', '')],
    null,
  );

  @override
  Future<({Uint8List bytes, String? writableVersion, bool canShare})>
  openCatalogContent({
    required String accessToken,
    required String organizationId,
    required CatalogEntry entry,
  }) async => (
    bytes: Uint8List.fromList('# Voorbeeld'.codeUnits),
    writableVersion: writable ? '"${'a' * 64}"' : null,
    canShare: true,
  );
}

class ShareApi extends Api {
  String? recipient, password;
  bool? write;
  DateTime? expiry;
  final requests = <String>[];
  Completer<void>? pending;
  int revision = 0;
  bool rejectNext = false;

  ManagedFileShare get result => ManagedFileShare(
    id: file.id,
    rootId: editable.id,
    targetName: editable.name,
    expiresAt: expiry!,
    status: 'active',
    passwordProtected: password?.isNotEmpty == true,
    revision: revision,
    canShare: true,
    emailShare: recipient != null,
    canWrite: write ?? false,
    link: 'https://files.example/secret',
  );

  @override
  Future<ManagedSharePage> fileShares({
    required String accessToken,
    required String organizationId,
    String? cursor,
  }) async => ManagedSharePage([], null);

  @override
  Future<ManagedFileShare> createFileShare({
    required String accessToken,
    required String organizationId,
    required String fileId,
    required String requestKey,
    DateTime? expiresAt,
    String password = '',
    String? recipientEmail,
    bool canWrite = false,
  }) async {
    recipient = recipientEmail;
    this.password = password;
    write = canWrite;
    expiry = expiresAt;
    revision = 1;
    requests.add(requestKey);
    await pending?.future;
    return result;
  }

  @override
  Future<ManagedFileShare> updateFileShare({
    required String accessToken,
    required String organizationId,
    required ManagedFileShare share,
    DateTime? expiresAt,
    String? password,
    bool clearPassword = false,
    bool rotate = false,
    bool? canWrite,
  }) async {
    expect(share.revision, revision);
    expect(password, isNull);
    expect(clearPassword || rotate, isFalse);
    if (expiresAt != null) expect(canWrite, isNull);
    if (rejectNext) {
      rejectNext = false;
      throw const OciServeException('file_changed', statusCode: 412);
    }
    write = canWrite ?? write;
    expiry = expiresAt ?? expiry;
    revision++;
    return result;
  }
}

Future<void> tapControl(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  const sharing = OciServeFileShares(organizationId: 'org-a', target: editable);
  const emailTitle = 'Delen via e-mailcode';
  const email = 'editor@example.test';
  const submit = 'Bevestigen';

  for (final (listed, writable) in [
    (true, true),
    (true, false),
    (false, true),
  ]) {
    testWidgets(
      'Bewerken toestaan bij een geopend catalogusbestand vereist schrijfrecht in lijst ($listed) en inhoud ($writable)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await host(
          tester,
          _CatalogGateway(listed, writable),
          Consumer(
            builder: (context, ref, _) => AlertDialog(
              actions: [
                TextButton(
                  onPressed: () => openOciServeFiles(context, ref),
                  child: const Text('Bladeren'),
                ),
                TextButton(
                  onPressed: () => shareOciServeCurrent(context, ref),
                  child: const Text('Huidige bron delen'),
                ),
              ],
            ),
          ),
        );
        await tapControl(tester, find.text('Bladeren'));
        expect(
          find.textContaining(listed ? 'Kan bewerken' : 'Alleen-lezen'),
          findsOneWidget,
        );
        await tapControl(tester, find.text(editable.name));
        await tapControl(tester, find.text('Huidige bron delen'));
        await tapControl(tester, find.text(emailTitle));
        expect(
          find.text('Bewerken toestaan'),
          listed && writable ? findsOneWidget : findsNothing,
        );
      },
    );
  }

  testWidgets(
    'E-maildeling is standaard alleen-lezen met een lokale eindtijd en een korte referentie',
    (tester) async {
      final api = ShareApi();
      await host(tester, api, sharing);
      await tapControl(tester, find.text(emailTitle));
      expect(find.text('Optioneel wachtwoord'), findsNothing);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      await tapControl(tester, find.text(submit));
      expect(find.text('Dit is geen geldig e-mailadres.'), findsOneWidget);
      expect(api.requests, isEmpty);
      await tester.enterText(find.byType(TextField), ' $email ');
      await tapControl(tester, find.text(submit));
      expect(api.recipient, email);
      expect(api.password, isEmpty);
      expect(api.write, isFalse);
      expect(api.expiry!.isUtc, isTrue);
      expect(
        api.expiry!.difference(DateTime.now()).inMinutes,
        closeTo(7 * 24 * 60, 2),
      );
      expect(find.textContaining('Alleen-lezen · #56789abc'), findsOneWidget);
      expect(find.textContaining('Geldig tot'), findsOneWidget);
      expect(find.textContaining('secret'), findsNothing);
      expect(find.text('Deellink kopiëren'), findsNothing);
      await tapControl(tester, find.byType(PopupMenuButton<String>));
      expect(find.text('Alleen lezen instellen'), findsNothing);
      expect(find.text('Nieuwe link uitgeven'), findsNothing);
      await tapControl(tester, find.text('Intrekken'));
      await tapControl(tester, find.text(submit));
      expect(api.revoked, isTrue);
      expect(find.textContaining('#56789abc'), findsNothing);
    },
  );
  testWidgets(
    'Datum en tijd aanpassen houdt schrijfrecht vast en terugzetten naar lezen gebruikt de laatste revisie',
    (tester) async {
      final api = ShareApi();
      await host(tester, api, sharing);
      await tapControl(tester, find.text(emailTitle));
      await tester.enterText(find.byType(TextField), email);
      await tapControl(tester, find.text('Bewerken toestaan'));
      await tapControl(tester, find.text(submit));
      expect(api.write, isTrue);
      expect(api.password, isEmpty);
      expect(find.textContaining('Kan bewerken'), findsOneWidget);
      await tapControl(tester, find.byType(PopupMenuButton<String>));
      await tapControl(tester, find.text('Einddatum en tijd'));
      expect(find.byType(TextField), findsNothing);
      final old = api.expiry!.toLocal();
      final selected = DateTime(old.year, old.month, old.day + 1);
      await tapControl(tester, find.byIcon(Icons.calendar_today_outlined));
      final calendar = find.byType(CalendarDatePicker);
      tester.widget<CalendarDatePicker>(calendar).onDateChanged(selected);
      await tester.pump();
      final ok = MaterialLocalizations.of(
        tester.element(calendar),
      ).okButtonLabel;
      await tapControl(tester, find.text(ok));
      await tapControl(tester, find.byIcon(Icons.access_time));
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tapControl(tester, find.text(ok));
      await tapControl(tester, find.text(submit));
      expect(api.revision, 2);
      expect(api.write, isTrue);
      expect(
        api.expiry,
        DateTime(
          old.year,
          old.month,
          old.day + 1,
          old.hour,
          old.minute,
        ).toUtc(),
      );
      await tapControl(tester, find.byType(PopupMenuButton<String>));
      await tapControl(tester, find.text('Alleen lezen instellen'));
      expect(api.write, isTrue);
      await tapControl(tester, find.text(submit));
      expect(api.revision, 3);
      expect(api.write, isFalse);
      expect(find.textContaining('Alleen-lezen'), findsOneWidget);
      await tapControl(tester, find.byType(PopupMenuButton<String>));
      await tapControl(tester, find.text('Bewerken toestaan'));
      api.rejectNext = true;
      await tapControl(tester, find.text(submit));
      expect(api.write, isFalse);
      expect(api.revision, 3);
      expect(find.textContaining('Alleen-lezen'), findsOneWidget);
      await tapControl(tester, find.byType(PopupMenuButton<String>));
      await tapControl(tester, find.text('Bewerken toestaan'));
      await tapControl(tester, find.text(submit));
      expect(api.revision, 4);
      expect(api.write, isTrue);
      expect(find.textContaining('Kan bewerken'), findsOneWidget);
    },
  );
  testWidgets(
    'E-mail zonder schrijfrechten en wachtwoordlink blijven gescheiden',
    (tester) async {
      final api = ShareApi();
      await host(
        tester,
        api,
        const OciServeFileShares(organizationId: 'org-a', target: folder),
      );
      await tapControl(tester, find.text(emailTitle));
      expect(find.text('Bewerken toestaan'), findsNothing);
      await tester.enterText(find.byType(TextField), email);
      await tapControl(tester, find.text(submit));
      expect(api.write, isFalse);
      await tapControl(tester, find.text('Deellink maken'));
      expect(find.text('E-mailadres ontvanger'), findsNothing);
      expect(find.text('Bewerken toestaan'), findsNothing);
      await tester.enterText(find.byType(TextField), 'test-only');
      await tapControl(tester, find.text(submit));
      expect(api.requests.toSet(), hasLength(2));
      expect(api.write, isFalse);
      expect(api.recipient, isNull);
      expect(api.password, 'test-only');
      expect(find.text('Deellink kopiëren'), findsOneWidget);
    },
  );
  testWidgets('Accountwissel sluit het deelvenster met adres en datumkiezer', (
    tester,
  ) async {
    final api = ShareApi();
    final scope = await host(tester, api, sharing);
    await tapControl(tester, find.text(emailTitle));
    await tester.enterText(find.byType(TextField), email);
    await tapControl(tester, find.byIcon(Icons.calendar_today_outlined));
    (scope.read(ociServeProvider.notifier) as Session).switchAccount();
    await tester.pumpAndSettle();
    expect(find.byType(CalendarDatePicker), findsNothing);
    expect(find.text(email), findsNothing);
    expect(find.text(editable.name), findsNothing);
    expect(
      find.text('De sessie is gewijzigd. Open de bron opnieuw.'),
      findsOneWidget,
    );
    expect(api.requests, isEmpty);
  });
  testWidgets('Laat antwoord na uitloggen toont geen deellink of referentie', (
    tester,
  ) async {
    final api = ShareApi()..pending = Completer<void>();
    final scope = await host(tester, api, sharing);
    await tapControl(tester, find.text('Deellink maken'));
    await tester.tap(find.text(submit));
    await tester.pump();
    expect(api.requests, hasLength(1));
    (scope.read(ociServeProvider.notifier) as Session).signOut();
    api.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('#56789abc'), findsNothing);
    expect(find.textContaining('secret'), findsNothing);
    expect(
      find.text('De sessie is gewijzigd. Open de bron opnieuw.'),
      findsOneWidget,
    );
  });

  for (final target in [file, folder]) {
    testWidgets('Deelvenster bewaakt eigendom van ${target.name}', (
      tester,
    ) async {
      await host(
        tester,
        Api(),
        OciServeFileShares(organizationId: 'org-a', target: target),
      );
      expect(
        find.text('Deellink maken'),
        target.canShare ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets(
    'account passkey action is capability driven and explicitly opens the provider',
    (tester) async {
      final session = Session(Api())
        ..starting = initial.copyWith(
          account: OciServeAccount(
            id: 'a',
            memberships: memberships,
            passwordlessEnrollable: true,
            passkeyManagementUrl: Uri.parse('https://id.example/account'),
          ),
        );
      final container = ProviderContainer(
        overrides: [ociServeProvider.overrideWith(() => session)],
      );
      addTearDown(container.dispose);
      AppLocalizations.setActiveLanguageCode('nl');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('nl'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: OciServePasskeysButton()),
          ),
        ),
      );
      expect(session.passkeyCalls, 0);
      await tester.tap(find.text('Passkeys beheren'));
      await tester.pumpAndSettle();
      expect(session.passkeyCalls, 1);
      session.signOut();
      await tester.pumpAndSettle();
      expect(find.text('Passkeys beheren'), findsNothing);
    },
  );

  testWidgets(
    'catalog navigates breadcrumbs, paginates and returns a credential-free copy',
    (tester) async {
      final api = Api();
      OciServeFileSelection? selection;
      await host(
        tester,
        api,
        const OciServeFileBrowser(),
        onSelection: (value) => selection = value,
      );
      expect(find.text('Team A'), findsOneWidget);
      expect(find.byTooltip('Delen'), findsOneWidget);
      await tester.tap(find.text('Lesmateriaal'));
      await tester.pumpAndSettle();
      expect(find.text('Veilig.md'), findsOneWidget);
      expect(find.byTooltip('Delen'), findsNothing);
      await tester.tap(find.text('Volgende pagina'));
      await tester.pumpAndSettle();
      expect(api.cursor, 'page2');
      await tester.tap(find.text('Hoofdmap'));
      await tester.pumpAndSettle();
      expect(api.folders.last, 'org-a:root');
      expect(find.text('Veilig.md'), findsNothing);
      await tester.tap(find.text('Lesmateriaal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Veilig.md'));
      await tester.pumpAndSettle();
      expect(selection?.origin.fileId, file.id);
      expect(selection?.origin.etag, file.etag);
      expect(selection?.origin.organizationId, 'org-a');
      expect(selection?.bytes, [35, 32, 65]);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'switching organization rejects a late listing and clears tenant metadata',
    (tester) async {
      final api = Api()..delay = Completer<CatalogPage>();
      // The listing deliberately remains pending; do not settle an animated progress bar.
      AppLocalizations.setActiveLanguageCode('nl');
      final container = ProviderContainer(
        overrides: [ociServeProvider.overrideWith(() => Session(api))],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('nl'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: OciServeFileBrowser()),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Team B').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      api.delay!.complete(
        const CatalogPage(root, [file], [CatalogCrumb('root', '')], null),
      );
      await tester.pumpAndSettle();
      expect(find.text('Veilig.md'), findsNothing);
      expect(find.text('Deze map is leeg.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('logout clears a browser listing and management metadata', (
    tester,
  ) async {
    final api = Api();
    final container = await host(tester, api, const OciServeFileBrowser());
    expect(find.text('Lesmateriaal'), findsOneWidget);
    (container.read(ociServeProvider.notifier) as Session).signOut();
    await tester.pumpAndSettle();
    expect(find.text('Lesmateriaal'), findsNothing);
    expect(
      find.text('De sessie is gewijzigd. Open de bron opnieuw.'),
      findsOneWidget,
    );
  });
  testWidgets(
    'revocation requires confirmation and does not copy anything implicitly',
    (tester) async {
      var clipboardCalls = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') clipboardCalls++;
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final api = Api();
      await host(
        tester,
        api,
        const OciServeFileShares(organizationId: 'org-a'),
      );
      expect(find.textContaining('Met wachtwoord'), findsOneWidget);
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('Aanpassen'), findsNothing);
      expect(find.text('Nieuwe link uitgeven'), findsNothing);
      await tester.tap(find.text('Intrekken'));
      await tester.pumpAndSettle();
      expect(api.revoked, false);
      await tester.tap(find.text('Bevestigen'));
      await tester.pumpAndSettle();
      expect(api.revoked, true);
      expect(clipboardCalls, 0);
    },
  );
}
