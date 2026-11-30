import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/services/download_delivery.dart';
import 'package:ocideck/services/form/form_intake_snapshot.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/services/ociserve/ociserve_intake_respondent.dart';
import 'package:ocideck/widgets/forms/form_fill_view.dart';
import 'package:ocideck/widgets/forms/public_intake_form_page.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';

import 'support/pump_until.dart';

const _origin = 'https://serve.example.nl';
const _api = '/api/v1/intake';
const _mailbox = 'auteur@example.nl';
const _dish = 'Nasi goreng';
const _template = '''<!-- form id=recept version=1 lang=nl -->
# Recept
<!-- field id=gerecht type=text required -->
**Gerecht**
<!-- answer -->
<!-- /field id=gerecht -->
''';

class _IntakeTransport implements OciServeHttpTransport {
  final routes = <String>[];
  Uint8List? staged;
  final formHash = 'a' * 64;

  @override
  Future<OciServeHttpResponse> send({
    required String method,
    required Uri url,
    required bool trustedInternal,
    Map<String, String> headers = const {},
    List<int>? body,
    int maxResponseBytes = 0,
    Duration timeout = Duration.zero,
  }) async {
    expect(url.origin, _origin);
    expect(
      headers['authorization'],
      url.path.startsWith('$_api/submissions/') ? 'Bearer start-grant' : isNull,
    );
    final route = '$method ${url.path}';
    routes.add(route);
    switch (route) {
      case 'GET $_api/forms/ref':
        return _json(
          {
            'form_ref': 'ref',
            'version': 1,
            'accepting': true,
            'operational_status': 'open',
            'snapshot': buildIntakeSnapshot(
              markdown: _template,
              title: 'Het kookboek',
              purposes: const ['Recepten verzamelen'],
              privacyText: 'Een jaar bewaren.',
              retentionDraftDays: 30,
              retentionSubmittedDays: 365,
              correctionAllowed: true,
            ).toJson(),
          },
          headers: {'etag': '"$formHash"'},
        );
      case 'POST $_api/challenges':
        expect(jsonDecode(utf8.decode(body!)), {
          'purpose': 'start',
          'email': _mailbox,
          'form_ref': 'ref',
        });
        return _json({
          'challenge_id': 'mail',
          'expires_in': 600,
          'resend_after': 0,
        }, status: 202);
      case 'POST $_api/challenges/mail/verify':
        expect(jsonDecode(utf8.decode(body!)), {'code': '258469'});
        return _json({
          'grant': 'start-grant',
          'expires_in': 600,
          'purpose': 'start',
          'locator': 'draft',
          'form_ref': 'ref',
          'state': 'draft',
        });
      case 'GET $_api/submissions/draft':
        return _json({
          'locator': 'draft',
          'state': 'draft',
          'revision': 0,
          'draft_present': false,
          'allowed_actions': ['draft_put', 'submit'],
        });
      case 'PUT $_api/submissions/draft/draft':
        staged = Uint8List.fromList(body!);
        return _json(_receipt(staged!));
      case 'POST $_api/submissions/draft/submit':
        expect(jsonDecode(utf8.decode(body!)), {
          'form_sha256': formHash,
          'draft_sha256': _receipt(staged!)['sha256'],
        });
        return _json({
          ..._receipt(staged!),
          'revision': 1,
          'submitted_at': '2026-11-30T12:00:00Z',
        }, status: 201);
    }
    throw StateError('Onverwacht verzoek: $route');
  }
}

Map<String, Object> _receipt(List<int> bytes) => {
  'sha256': sha256.convert(bytes).toString(),
  'size': bytes.length,
};

OciServeHttpResponse _json(
  Object data, {
  int status = 200,
  Map<String, String> headers = const {},
}) => OciServeHttpResponse(
  statusCode: status,
  body: Uint8List.fromList(utf8.encode(jsonEncode(data))),
  headers: headers,
);

Future<void> _press(WidgetTester tester, String label) async {
  final button = find.text(label);
  await pumpUntil(tester, () => button.evaluate().isNotEmpty, reason: label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets('openbare inzending bewaart de bevestigde ZIP voor download', (
    tester,
  ) async {
    final transport = _IntakeTransport();
    final downloads = <DownloadFile>[];
    final originalSink = debugDownloadSink;
    debugDownloadSink = (name, bytes, mimeType) {
      expect(mimeType, 'application/zip');
      downloads.add((name: name, bytes: bytes));
      return downloads.length > 1;
    };
    addTearDown(() => debugDownloadSink = originalSink);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('nl'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: PublicIntakeFormPage(
          invitation: '$_origin$_api/forms/ref',
          clientFor: (baseUrl) =>
              IntakeRespondentClient(baseUrl: baseUrl, transport: transport),
        ),
      ),
    );
    final email = find.widgetWithText(TextField, 'Je e-mailadres');
    await pumpUntil(tester, () => email.evaluate().isNotEmpty);
    final tabTitle = find.descendant(
      of: find.byType(PublicIntakeFormPage),
      matching: find.byType(Title),
    );
    expect(tester.widget<Title>(tabTitle).title, 'Het kookboek');
    expect(find.text('Een jaar bewaren.'), findsOneWidget);
    expect(find.byType(FormFillView), findsNothing);
    await tester.enterText(email, _mailbox);
    await _press(tester, 'Code aanvragen');
    final code = find.widgetWithText(TextField, 'Code uit de e-mail');
    await pumpUntil(tester, () => code.evaluate().isNotEmpty);
    await tester.enterText(code, '258469');
    await _press(tester, 'Code controleren');

    final name = find.descendant(
      of: find.byType(FormFillView),
      matching: find.byType(TextField),
    );
    await pumpUntil(tester, () => name.evaluate().length == 1);
    expect(tester.widget<Title>(tabTitle).title, 'Het kookboek');
    expect(email, findsNothing);
    await tester.enterText(name, _dish);
    await tester.pump();
    const downloadLabel = 'Download mijn inzending (.zip)';
    expect(find.text(downloadLabel), findsNothing);
    await _press(tester, 'Inzending versturen…');
    expect(transport.staged, isNull);
    expect(find.text(downloadLabel), findsNothing);
    await _press(tester, 'Definitief insturen');

    final receipt = find.text('Inzending verstuurd');
    await pumpUntil(tester, () => receipt.evaluate().isNotEmpty);
    expect(tester.widget<Title>(tabTitle).title, 'Het kookboek');
    expect(find.text('Verstuurd als revisie 1.'), findsOneWidget);
    expect(name, findsNothing);
    expect(downloads, isEmpty);
    await _press(tester, downloadLabel);
    expect(
      find.text('De inzending kon niet worden opgeslagen.'),
      findsOneWidget,
    );
    await _press(tester, downloadLabel);
    expect(find.text('De inzending kon niet worden opgeslagen.'), findsNothing);
    expect(receipt, findsOneWidget);
    expect(downloads, hasLength(2));
    for (final download in downloads) {
      expect(download.name, matches(RegExp(r'^recept-[a-z2-7]{6}\.zip$')));
      expect(download.bytes, orderedEquals(transport.staged!));
    }
    final opened = readFormPackage(downloads.last.bytes) as FormPackageOpened;
    expect(opened.submission, contains('<!-- answer -->\n$_dish\n'));
    expect(opened.submission, isNot(contains(_mailbox)));
    expect(transport.routes, [
      'GET $_api/forms/ref',
      'POST $_api/challenges',
      'POST $_api/challenges/mail/verify',
      'GET $_api/forms/ref',
      'GET $_api/submissions/draft',
      'PUT $_api/submissions/draft/draft',
      'POST $_api/submissions/draft/submit',
    ]);
  });
}
