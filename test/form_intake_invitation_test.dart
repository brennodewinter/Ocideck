import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/ociserve_intake.dart';
import 'package:ocideck/services/form/form_intake_context.dart';
import 'package:ocideck/services/form/form_intake_snapshot.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/services/ociserve/ociserve_intake_respondent.dart';
import 'package:ocideck/widgets/forms/form_intake_challenge.dart';
import 'package:ocideck/widgets/forms/form_intake_invitation_dialog.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';

import 'support/pump_until.dart';
import 'support/temp_dir.dart';

const _form = '''<!-- form id=kook version=1 overview="naam" -->
# Inzending

<!-- field id=naam type=text required -->
**Naam**
<!-- answer -->
<!-- /field id=naam -->

<!-- field id=beeld type=consent -->
Ik geef toestemming voor het gebruik van de foto.
<!-- answer -->
<!-- /field id=beeld -->

<!-- field id=akkoord type=consent required -->
Ik geef toestemming voor publicatie.
<!-- answer -->
<!-- /field id=akkoord -->
''';

const _snapshotHash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

IntakePublicForm _publicForm({bool accepting = true}) => IntakePublicForm(
  formRef: 'ref-1',
  version: 2,
  accepting: accepting,
  operationalStatus: IntakeOperationalStatus.open,
  snapshotSha256: _snapshotHash,
  snapshot: buildIntakeSnapshot(
    markdown: _form,
    title: 'Aanmelden',
    purposes: const ['deelname'],
    privacyText: 'Kort bewaren.',
    retentionDraftDays: 30,
    retentionSubmittedDays: 365,
    correctionAllowed: false,
  ),
);

class _FakeClient extends IntakeRespondentClient {
  _FakeClient({this.form, this.error})
    : super(baseUrl: 'https://s.example.org');

  IntakePublicForm? form;
  Object? error;
  final challengeEmails = <String>[];

  @override
  Future<IntakeChallenge> requestChallenge({
    required IntakePurpose purpose,
    required String email,
    String? formRef,
    String? locator,
    String? languageCode,
  }) async {
    challengeEmails.add(email);
    return const IntakeChallenge(
      challengeId: 'test-challenge',
      expiresIn: Duration(minutes: 5),
      resendAfter: Duration.zero,
    );
  }

  @override
  Future<IntakePublicForm> publicForm(String formRef) async {
    if (error != null) throw error!;
    return form!;
  }
}

class _ReturnLinkClient extends _FakeClient {
  static const locator = 'bestaande-inzending';
  static const email = 'inzender@example.test';
  final purposes = <IntakePurpose>[];
  final verified = <IntakePurpose>[];
  final receipt = Completer<IntakeWithdrawReceipt>();
  int statusRequests = 0;
  int withdrawals = 0;

  @override
  Future<IntakeChallenge> requestChallenge({
    required IntakePurpose purpose,
    required String email,
    String? formRef,
    String? locator,
    String? languageCode,
  }) async {
    expect(email, _ReturnLinkClient.email);
    expect(formRef, isNull);
    expect(locator, _ReturnLinkClient.locator);
    purposes.add(purpose);
    return IntakeChallenge(
      challengeId: purpose.name,
      expiresIn: const Duration(minutes: 5),
      resendAfter: Duration.zero,
    );
  }

  @override
  Future<IntakeGrant> verifyChallenge({
    required String challengeId,
    required String code,
  }) async {
    final purpose = IntakePurpose.values.byName(challengeId);
    expect(code, purpose == IntakePurpose.resume ? '123456' : '654321');
    verified.add(purpose);
    return IntakeGrant(
      token: 'test-${purpose.name}',
      expiresIn: const Duration(minutes: 5),
      purpose: purpose,
      locator: locator,
    );
  }

  @override
  Future<OciServeEtag<IntakeRespondentSubmission>?> submission({
    required IntakeGrant grant,
    String? ifNoneMatch,
  }) async {
    expect(grant.purpose, IntakePurpose.resume);
    statusRequests++;
    return const OciServeEtag(
      IntakeRespondentSubmission(
        locator: locator,
        state: IntakeSubmissionState.submitted,
        revision: 2,
        draftPresent: false,
        allowedActions: [IntakeAllowedAction.withdraw],
      ),
      '"test-revisie"',
    );
  }

  @override
  Future<IntakeWithdrawReceipt> withdraw({
    required IntakeGrant grant,
    required String idempotencyKey,
  }) {
    expect(grant.purpose, IntakePurpose.withdraw);
    expect(grant.locator, locator);
    expect(idempotencyKey, isNotEmpty);
    withdrawals++;
    return receipt.future;
  }
}

Widget _app({
  required IntakeRespondentClient Function(String) clientFor,
  Future<void> Function(String)? onOpenPath,
  void Function(String, FormIntakeSession)? onOpenText,
  Future<String?> Function(String, String)? pickDestination,
}) => MaterialApp(
  locale: const Locale('nl'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: FormIntakeInvitationDialog(
      clientFor: clientFor,
      onOpenPath: onOpenPath ?? (_) async {},
      onOpenText: onOpenText ?? (_, _) {},
      pickDestination: pickDestination,
    ),
  ),
);

void main() {
  testWidgets(
    'na correctie van de naam wijst de melding naar het lege e-mailveld',
    (tester) async {
      final client = _FakeClient();
      final credit = TextEditingController();
      addTearDown(credit.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('nl'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: IntakeChallengeFlow(
              client: client,
              purpose: IntakePurpose.start,
              formRef: 'ref-1',
              creditName: (
                controller: credit,
                maxChars: 80,
                valid: (value) => value.trim().isNotEmpty,
              ),
              onGrant: (_) {},
            ),
          ),
        ),
      );
      final request = find.text('Code aanvragen');
      final name = find.widgetWithText(
        TextField,
        'Gewenste naamvermelding in het boek',
      );
      final email = find.widgetWithText(TextField, 'Je e-mailadres');
      final missingName = find.text(
        'Vul een naam, initialen of een pseudoniem in voor de naamvermelding.',
      );
      const missingEmail =
          'Dit veld is verplicht. Vul het in om te kunnen versturen.';

      await tester.tap(request);
      await tester.pumpAndSettle();
      expect(missingName, findsOneWidget);

      await tester.enterText(name, 'Pseudoniem');
      await tester.tap(request);
      await tester.pumpAndSettle();
      expect(missingName, findsNothing);
      expect(tester.widget<TextField>(email).decoration?.error, isNotNull);
      expect(
        find.descendant(of: email, matching: find.text(missingEmail)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: email, matching: find.byTooltip('Kopiëren')),
        findsOneWidget,
      );
      expect(client.challengeEmails, isEmpty);

      await tester.enterText(email, 'inzender@example.test');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(email).decoration?.error, isNull);
      expect(find.text(missingEmail), findsNothing);
      await tester.tap(request);
      await tester.pumpAndSettle();
      expect(client.challengeEmails, ['inzender@example.test']);
      expect(
        find.widgetWithText(TextField, 'Code uit de e-mail'),
        findsOneWidget,
      );
    },
  );

  testWidgets('een link die geen uitnodiging is krijgt een uitleg', (
    tester,
  ) async {
    await tester.pumpWidget(_app(clientFor: (_) => _FakeClient()));
    await tester.enterText(find.byType(TextField), 'dit is geen link');
    await tester.tap(find.text('Link openen'));
    await pumpUntil(
      tester,
      () => find
          .textContaining('geen uitnodigings- of terugkeerlink')
          .evaluate()
          .isNotEmpty,
      reason: 'de foutmelding verscheen niet',
    );
  });

  testWidgets('een http-link wordt niet vervoerd', (tester) async {
    var called = false;
    await tester.pumpWidget(
      _app(
        clientFor: (_) {
          called = true;
          return _FakeClient();
        },
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'http://s.example.org/forms/ref-1',
    );
    await tester.tap(find.text('Link openen'));
    await tester.pump();
    expect(called, isFalse);
    expect(find.textContaining('https://'), findsWidgets);
  });

  testWidgets('een uitnodiging opent het nieuwe formulier op dit platform', (
    tester,
  ) async {
    final dir = kIsWeb
        ? null
        : await tester.runAsync(
            () => Directory.systemTemp.createTemp('intake_inv'),
          );
    if (dir != null) addTearDown(() => deleteTempDir(dir));
    final path = dir == null ? null : '${dir.path}/inzending.md';
    String? opened;
    String? openedText;
    FormIntakeSession? openedSession;
    await tester.pumpWidget(
      _app(
        clientFor: (_) => _FakeClient(form: _publicForm()),
        onOpenPath: (p) async => opened = p,
        onOpenText: (text, session) {
          openedText = text;
          openedSession = session;
        },
        pickDestination: (title, fileName) async => path,
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'https://s.example.org/api/v1/intake/forms/ref-1',
    );
    await tester.tap(find.text('Link openen'));
    await pumpUntil(
      tester,
      () => find.text('Formulier invullen').evaluate().isNotEmpty,
      reason: 'de landingsstap kwam nooit',
    );

    expect(find.text('Aanmelden'), findsOneWidget);
    expect(find.textContaining('s.example.org'), findsWidgets);

    await tester.tap(find.text('Formulier invullen'));
    await pumpUntil(
      tester,
      () => opened != null || openedText != null,
      reason: 'het formulier werd niet geopend',
    );

    if (kIsWeb) {
      expect(opened, isNull);
      expect(openedSession?.publishedMarkdown, _form);
      expect(openedSession?.context.formRef, 'ref-1');
      expect(openedSession?.context.formSha256, _snapshotHash);
      expect(templateTextIssues(_form, openedText!), isEmpty);
      final form = (FormFill.open(openedText!) as FormFillReady).fill;
      expect(form.answerOf('beeld').consent, isFalse);
      expect(form.answerOf('akkoord').consent, isFalse);
      return;
    }

    // Het document is geschreven, de sidecar staat ernaast en de tab opent.
    expect(opened, path);
    expect(openedText, isNull);
    expect(openedSession, isNull);
    expect(File(path!).readAsStringSync(), _form);
    final context = await tester.runAsync(() => readIntakeContext(path));
    expect(context, isNotNull);
    expect(context!.formRef, 'ref-1');
    expect(context.formSha256, _snapshotHash);
    expect(context.baseUrl, 'https://s.example.org');
  });

  testWidgets('een server die niet bereikbaar is meldt dat, geen crash', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        clientFor: (_) =>
            _FakeClient(error: const OciServeException('unavailable')),
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'https://s.example.org/forms/ref-1',
    );
    await tester.tap(find.text('Link openen'));
    await pumpUntil(
      tester,
      () => find.textContaining('niet bereikbaar').evaluate().isNotEmpty,
      reason: 'de foutmelding verscheen niet',
    );
    expect(find.text('Link openen'), findsOneWidget);
  });

  testWidgets('een bestaande terugkeerlink vraagt bevestiging voor intrekken', (
    tester,
  ) async {
    final client = _ReturnLinkClient();
    await tester.pumpWidget(
      _app(
        clientFor: (baseUrl) {
          expect(baseUrl, 'https://s.example.org');
          return client;
        },
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'https://s.example.org/intake?locator=${_ReturnLinkClient.locator}',
    );
    await tester.tap(find.text('Link openen'));
    await tester.pumpAndSettle();
    const status = 'Je inzending is binnen (revisie 2).';
    expect(find.text(status), findsNothing);
    expect(client.statusRequests, 0);

    Future<void> verifyMailbox(String code) async {
      await tester.enterText(
        find.widgetWithText(TextField, 'Je e-mailadres'),
        _ReturnLinkClient.email,
      );
      await tester.tap(find.text('Code aanvragen'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Code uit de e-mail'),
        code,
      );
      final verify = find.text('Code controleren');
      await tester.ensureVisible(verify);
      await tester.tap(verify);
      await tester.pumpAndSettle();
    }

    await verifyMailbox('123456');
    expect(find.text(status), findsOneWidget);
    expect(client.statusRequests, 1);
    expect(find.text('Formulier invullen'), findsNothing);
    await tester.tap(find.text('Inzending intrekken…'));
    await tester.pumpAndSettle();
    await verifyMailbox('654321');
    expect(client.purposes, [IntakePurpose.resume, IntakePurpose.withdraw]);
    expect(client.verified, client.purposes);
    expect(
      find.textContaining('kan niet ongedaan worden gemaakt'),
      findsOneWidget,
    );
    expect(client.withdrawals, 0);

    await tester.tap(find.text('Inzending intrekken'));
    await tester.pump();
    expect(client.withdrawals, 1);
    const done = 'Je inzending is ingetrokken.';
    expect(find.text(done), findsNothing);
    client.receipt.complete(
      const IntakeWithdrawReceipt(state: IntakeSubmissionState.withdrawn),
    );
    await tester.pumpAndSettle();
    expect(find.text(done), findsOneWidget);
  });
}
