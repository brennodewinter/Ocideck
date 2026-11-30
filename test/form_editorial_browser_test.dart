@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/ociserve_intake.dart';
import 'package:ocideck/services/form/form_intake_snapshot.dart';
import 'package:ocideck/services/form/form_intake_context.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/services/ociserve/ociserve_intake_respondent.dart';
import 'package:ocideck/widgets/forms/form_intake_invitation_dialog.dart';

import 'support/pump_until.dart';

const _markdown = '''<!-- form id=recept version=1 lang=nl -->
# Recept
<!-- field id=gerecht type=text required -->
**Gerecht**
<!-- answer -->
<!-- /field id=gerecht -->
<!-- field id=foto type=image -->
**Foto**
<!-- answer -->
<!-- /field id=foto -->
''';

final _creditMarkdown = '''${_markdown.replaceFirst('version=1', 'version=2')}
<!-- field id=auteur type=text required max-chars=80 -->
**Gewenste naamvermelding in het boek**
<!-- answer -->
<!-- /field id=auteur -->
''';

const _sampleAnswer = 'Een antwoord uit het sjabloon';
final _previewMarkdown = _markdown
    .replaceFirst('version=1', 'version=2')
    .replaceFirst('<!-- answer -->\n', '<!-- answer -->\n$_sampleAnswer\n');
const _historyEntry = 'Eerder iets ingestuurd?';
const _historyPrompt =
    'Bevestig je e-mailadres om je eerdere inzendingen te bekijken.';

final _filled = _markdown
    .replaceFirst('<!-- answer -->', '<!-- answer -->\nNasi goreng')
    .replaceFirst(
      '**Foto**\n<!-- answer -->',
      '**Foto**\n<!-- answer -->\n![Foto van de nasi](images/foto-1.png "Eigen foto")',
    );

final _photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMw90sBAAGpAOr5IuiuAAAAAElFTkSuQmCC',
);

IntakeFormSnapshot _snapshot({String markdown = _markdown}) =>
    buildIntakeSnapshot(
      markdown: markdown,
      title: 'Kookboek',
      purposes: ['recept'],
      privacyText: 'Een jaar bewaren.',
      retentionDraftDays: 30,
      retentionSubmittedDays: 365,
      correctionAllowed: true,
    );

class _EditorialTransport implements OciServeHttpTransport {
  _EditorialTransport({
    this.withoutFormHash = false,
    this.shortGrant = false,
    this.publishedMarkdown,
  });

  final bool withoutFormHash;
  final bool shortGrant;
  final String? publishedMarkdown;
  final routes = <String>[];
  String? _purpose;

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
    expect(url.origin, 'https://serve.example.nl');
    routes.add('$method ${url.path}');
    switch (url.path) {
      case '/api/v1/intake/forms/ref':
        expect(headers['authorization'], isNull);
        return _json(
          {
            'form_ref': 'ref',
            'version': 2,
            'accepting': true,
            'operational_status': 'open',
            'snapshot': _snapshot(
              markdown:
                  publishedMarkdown ??
                  _markdown.replaceFirst('version=1', 'version=2'),
            ).toJson(),
          },
          headers: {
            'x-ociserve-editorial': 'true',
            if (!withoutFormHash) 'etag': '"${'b' * 64}"',
          },
        );
      case '/api/v1/intake/challenges':
        final challenge = jsonDecode(utf8.decode(body!)) as Map;
        final purpose = challenge['purpose'] as String;
        expect(purpose, anyOf('start', 'resume', 'history'));
        _purpose = purpose;
        expect(challenge, {
          'purpose': purpose,
          if (purpose == 'resume') 'locator': 'existing' else 'form_ref': 'ref',
          'email': 'auteur@example.nl',
        });
        return _json({
          'challenge_id': 'challenge',
          'expires_in': 600,
          'resend_after': 0,
        }, status: 202);
      case '/api/v1/intake/challenges/challenge/verify':
        expect(jsonDecode(utf8.decode(body!)), {'code': '258469'});
        final resume = _purpose == 'resume';
        final start = _purpose == 'start';
        return _json({
          'grant': start
              ? 'start-proof'
              : (resume ? 'status-proof' : 'mailbox-proof'),
          'expires_in': !resume && shortGrant ? 2 : 600,
          'purpose': _purpose,
          'locator': start ? 'new-draft' : (resume ? 'existing' : ''),
          'form_ref': 'ref',
          if (start) 'state': 'draft',
        });
      case '/api/v1/intake/submissions/existing':
        expect(headers['authorization'], 'Bearer status-proof');
        return _json({
          'locator': 'existing',
          'state': 'correction_open',
          'revision': 1,
          'draft_present': false,
          'allowed_actions': ['draft_put', 'submit', 'withdraw'],
        });
      case '/api/v1/intake/own':
        expect(headers['authorization'], 'Bearer mailbox-proof');
        return _json({
          'items': [
            {
              'submission_id': 'one',
              'title': 'Recept dat opnieuw kan',
              'revision': 1,
              'editorial_status': 'rejected',
              'submitted_at': '2026-11-26T12:00:00Z',
              'reason_for_submitter': 'Voeg de bereiding toe.',
            },
            {
              'submission_id': 'two',
              'title': 'Recept dat online staat',
              'revision': 2,
              'editorial_status': 'published',
              'submitted_at': '2026-11-27T13:00:00Z',
              'public_article_url': 'https://public.example.nl/recept/indo',
            },
            {
              'submission_id': 'three',
              'title': 'Recept in behandeling',
              'revision': 1,
              'editorial_status': 'submitted',
              'submitted_at': '2026-11-27T14:00:00Z',
            },
            {
              'submission_id': 'four',
              'title': 'Goedgekeurd recept',
              'revision': 1,
              'editorial_status': 'approved',
              'submitted_at': '2026-11-27T15:00:00Z',
            },
          ],
          'next_cursor': '',
        });
      case '/api/v1/intake/own/one':
        expect(headers['authorization'], 'Bearer mailbox-proof');
        return _json({
          'snapshot': _snapshot().toJson(),
          'revision': 1,
          'form_sha256': 'a' * 64,
        });
      case '/api/v1/intake/own/one/content':
        expect(headers['if-match'], '"1"');
        expect(headers['authorization'], 'Bearer mailbox-proof');
        final form = parseForm(_markdown) as ParsedForm;
        return OciServeHttpResponse(
          statusCode: 200,
          body: buildFormPackage(
            submission: _filled,
            template: _markdown,
            spec: form.spec,
            images: {'images/foto-1.png': _photo},
            submissionId: 'a' * 26,
            created: DateTime.utc(2026, 11, 27),
            clientRules: form.spec.rules,
          ),
          headers: {'content-type': 'application/octet-stream'},
        );
      case '/api/v1/intake/own/one/revision-grant':
        expect(headers['authorization'], 'Bearer mailbox-proof');
        expect(jsonDecode(utf8.decode(body!)), {'revision': 1});
        return _json({
          'grant': 'revision-proof',
          'expires_in': 600,
          'purpose': 'revise',
          'locator': 'existing',
          'form_ref': 'ref',
          'state': 'submitted',
        }, status: 201);
    }
    throw StateError('Onverwacht pad: ${url.path}');
  }
}

OciServeHttpResponse _json(
  Object value, {
  int status = 200,
  Map<String, String> headers = const {},
}) => OciServeHttpResponse(
  statusCode: status,
  body: Uint8List.fromList(utf8.encode(jsonEncode(value))),
  headers: headers,
);

Future<void> _verifyMailbox(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Je e-mailadres'),
    'auteur@example.nl',
  );
  await tester.ensureVisible(find.text('Code aanvragen'));
  await tester.tap(find.text('Code aanvragen'));
  await pumpUntil(
    tester,
    () => find.text('Code controleren').evaluate().isNotEmpty,
  );
  expect(find.text('Recept dat opnieuw kan'), findsNothing);
  expect(find.text('Mijn inzendingen'), findsNothing);
  await tester.enterText(
    find.widgetWithText(TextField, 'Code uit de e-mail'),
    '258469',
  );
  await tester.ensureVisible(find.text('Code controleren'));
  await tester.tap(find.text('Code controleren'));
}

void main() {
  for (final link in [
    'forms/ref',
    'forms/new',
    'forms/new-with-credit',
    'forms/preview',
    'submissions/existing',
    'forms/unversioned',
    'forms/sign-out',
    'forms/expire',
  ]) {
    final isReturnLink = link.startsWith('submissions/');
    final withoutFormHash = link == 'forms/unversioned';
    final withCredit = link == 'forms/new-with-credit';
    final previews = link == 'forms/preview';
    final startsNew = link == 'forms/new' || withCredit;
    final signsOut = link == 'forms/sign-out';
    final expires = link == 'forms/expire';
    testWidgets('browserintake behoudt de formulierversie via $link', (
      tester,
    ) async {
      final transport = _EditorialTransport(
        withoutFormHash: withoutFormHash,
        shortGrant: expires,
        publishedMarkdown: previews
            ? _previewMarkdown
            : (withCredit ? _creditMarkdown : null),
      );
      FormIntakeSession? editing;
      String? openedText;
      await tester.binding.setSurfaceSize(
        previews ? const Size(430, 850) : const Size(1050, 850),
      );
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('nl'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FormIntakeInvitationDialog(
              standalone: previews,
              clientFor: (origin) =>
                  IntakeRespondentClient(baseUrl: origin, transport: transport),
              onOpenPath: (_) async {},
              onOpenText: (text, session) {
                editing = session;
                openedText = text;
              },
              initialLink:
                  'https://serve.example.nl/api/v1/intake/${isReturnLink ? link : 'forms/ref'}',
            ),
          ),
        ),
      );
      if (isReturnLink) {
        await pumpUntil(
          tester,
          () => find.text('Code aanvragen').evaluate().isNotEmpty,
        );
        await _verifyMailbox(tester);
      }
      await pumpUntil(
        tester,
        () => find.text(_historyEntry).evaluate().isNotEmpty,
      );
      expect(find.text('Mijn inzendingen'), findsNothing);
      if (isReturnLink) {
        expect(find.text('Formulier invullen'), findsNothing);
        expect(find.text('Inzending intrekken…'), findsOneWidget);
      }
      if (withoutFormHash) {
        expect(editing, isNull);
        expect(find.text('Code aanvragen'), findsNothing);
        expect(
          find.text(
            'Deze publicatie bevat geen formulier dat OciDeck kan invullen.',
          ),
          findsOneWidget,
        );
        return;
      }
      if (previews) {
        final preview = find.text('Bekijk wat je kunt insturen');
        final request = find.text('Code aanvragen');
        expect(find.text('Een jaar bewaren.'), findsOneWidget);
        expect(
          tester.getTopLeft(request).dy,
          lessThan(tester.getTopLeft(preview).dy),
        );
        expect(find.text('Gerecht'), findsNothing);
        await tester.ensureVisible(preview);
        await tester.tap(preview);
        await tester.pumpAndSettle();
        expect(find.text('Gerecht'), findsOneWidget);
        expect(find.text('Foto'), findsOneWidget);
        expect(find.text(_sampleAnswer), findsNothing);
        expect(find.byType(TextField), findsOneWidget);

        final selectHistory = find.text(_historyEntry);
        await tester.ensureVisible(selectHistory);
        await tester.tap(selectHistory);
        await tester.pumpAndSettle();
        expect(find.text(_historyPrompt), findsOneWidget);
        expect(find.text('Mijn inzendingen'), findsNothing);
        await tester.ensureVisible(find.text('Terug'));
        await tester.tap(find.text('Terug'));
        await tester.pumpAndSettle();
        expect(selectHistory, findsOneWidget);
        expect(find.text('Een jaar bewaren.'), findsOneWidget);
        expect(transport.routes, ['GET /api/v1/intake/forms/ref']);
        expect(editing, isNull);
        return;
      }
      if (startsNew) {
        expect(editing, isNull);
        expect(find.text('Formulier invullen'), findsNothing);
        expect(transport.routes, ['GET /api/v1/intake/forms/ref']);
        final credit = find.widgetWithText(
          TextField,
          'Gewenste naamvermelding in het boek',
        );
        expect(credit, withCredit ? findsOneWidget : findsNothing);
        if (withCredit) {
          await tester.enterText(
            find.widgetWithText(TextField, 'Je e-mailadres'),
            'auteur@example.nl',
          );
          await tester.ensureVisible(find.text('Code aanvragen'));
          await tester.tap(find.text('Code aanvragen'));
          await tester.pump();
          expect(
            find.text(
              'Vul een naam, initialen of een pseudoniem in voor de naamvermelding.',
            ),
            findsOneWidget,
          );
          expect(transport.routes, ['GET /api/v1/intake/forms/ref']);
          expect(find.text('Code controleren'), findsNothing);
          expect(editing, isNull);
          await tester.ensureVisible(credit);
          await tester.enterText(credit, '  R. de Jesús  ');
        }
        await _verifyMailbox(tester);
        await pumpUntil(tester, () => editing != null);
        expect(openedText, contains('version=2'));
        if (withCredit) {
          expect(editing!.publishedMarkdown, _creditMarkdown);
          expect(templateTextIssues(_creditMarkdown, openedText!), isEmpty);
          final opened = FormFill.open(openedText!) as FormFillReady;
          expect(opened.fill.answerOf('auteur').value.text, 'R. de Jesús');
          expect(opened.fill.problemsOf('auteur'), isEmpty);
          expect(opened.fill.answerOf('gerecht').isEmpty, isTrue);
        }
        expect(editing!.context.locator, 'new-draft');
        expect(editing!.context.lastState, IntakeSubmissionState.draft);
        expect(editing!.context.formSha256, 'b' * 64);
        expect(editing!.verifiedGrant?.token, 'start-proof');
        expect(transport.routes, [
          'GET /api/v1/intake/forms/ref',
          'POST /api/v1/intake/challenges',
          'POST /api/v1/intake/challenges/challenge/verify',
        ]);
        return;
      }
      expect(find.text('Recept dat opnieuw kan'), findsNothing);
      await tester.ensureVisible(find.text(_historyEntry));
      await tester.tap(find.text(_historyEntry));
      await tester.pump();
      expect(find.text(_historyPrompt), findsOneWidget);
      await _verifyMailbox(tester);
      await pumpUntil(
        tester,
        () => find.text('Gepubliceerd').evaluate().isNotEmpty,
      );
      expect(find.text('Mijn inzendingen'), findsOneWidget);
      expect(find.text('Kookboek'), findsOneWidget);
      expect(find.text('Bestemming: https://serve.example.nl'), findsOneWidget);
      expect(find.textContaining('Ontvangen '), findsNWidgets(4));
      for (final status in [
        'Ingediend',
        'Goedgekeurd',
        'Gepubliceerd',
        'Geweigerd',
      ]) {
        expect(find.text(status), findsOneWidget);
      }
      expect(find.text('Voeg de bereiding toe.'), findsOneWidget);
      expect(find.text('Wijziging indienen'), findsNWidgets(3));
      expect(
        find.descendant(
          of: find.widgetWithText(Card, 'Recept dat online staat'),
          matching: find.text('Wijziging indienen'),
        ),
        findsNothing,
      );
      expect(
        find.text('https://public.example.nl/recept/indo'),
        findsOneWidget,
      );
      if (signsOut || expires) {
        final open = find.descendant(
          of: find.widgetWithText(Card, 'Recept dat opnieuw kan'),
          matching: find.text('Bekijken'),
        );
        await tester.ensureVisible(open);
        await tester.tap(open);
        await pumpUntil(
          tester,
          () => find.text('Eigen foto').evaluate().isNotEmpty,
        );
        expect(find.text(_filled), findsOneWidget);
        expect(find.bySemanticsLabel('Foto van de nasi'), findsOneWidget);
        if (signsOut) {
          final signOut = find.text('Uitloggen');
          await tester.ensureVisible(signOut);
          await tester.tap(signOut);
        } else {
          await tester.pump(const Duration(seconds: 3));
        }
        await tester.pump();
        expect(find.bySemanticsLabel('Foto van de nasi'), findsNothing);
        expect(find.text('Recept dat opnieuw kan'), findsNothing);
        expect(find.text('Mijn inzendingen'), findsNothing);
        expect(find.text(_historyEntry), findsOneWidget);
        expect(editing, isNull);
        return;
      }
      final reviseRejected = find.descendant(
        of: find.widgetWithText(Card, 'Recept dat opnieuw kan'),
        matching: find.text('Wijziging indienen'),
      );
      await tester.ensureVisible(reviseRejected);
      await tester.tap(reviseRejected);
      await pumpUntil(tester, () => editing != null);
      expect(openedText, _filled);
      expect(editing!.publishedMarkdown, _markdown);
      expect(editing!.context.revision, 1);
      expect(editing!.context.formSha256, 'a' * 64);
      expect(editing!.context.locator, 'existing');
      expect(editing!.verifiedGrant?.token, 'revision-proof');
      expect(transport.routes, [
        if (isReturnLink) ...[
          'POST /api/v1/intake/challenges',
          'POST /api/v1/intake/challenges/challenge/verify',
          'GET /api/v1/intake/submissions/existing',
        ],
        'GET /api/v1/intake/forms/ref',
        'POST /api/v1/intake/challenges',
        'POST /api/v1/intake/challenges/challenge/verify',
        'GET /api/v1/intake/own',
        'GET /api/v1/intake/own/one',
        'GET /api/v1/intake/own/one/content',
        'POST /api/v1/intake/own/one/revision-grant',
      ]);
    });
  }
}
