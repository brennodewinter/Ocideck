import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/ociserve_intake.dart';
import 'package:ocideck/services/form/form_intake_context.dart';
import 'package:ocideck/services/form/form_intake_snapshot.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/services/ociserve/ociserve_intake_respondent.dart';
import 'package:ocideck/widgets/forms/form_intake_send_dialog.dart';

import 'support/pump_until.dart';

const _form = '''<!-- form id=kook version=1 overview="naam" -->
# Inzending

<!-- field id=naam type=text required -->
**Naam**
<!-- answer -->
<!-- /field id=naam -->
''';

const _context = FormIntakeContext(
  baseUrl: 'https://s.example.org',
  formRef: 'ref-1',
);

IntakePublicForm _publicForm({required bool editorial}) => IntakePublicForm(
  formRef: 'ref-1',
  version: 2,
  accepting: true,
  operationalStatus: IntakeOperationalStatus.open,
  editorial: editorial,
  snapshot: buildIntakeSnapshot(
    markdown: _form,
    title: 'Aanmelden',
    purposes: const ['deelname'],
    privacyText: 'Kort bewaren.',
    retentionDraftDays: 30,
    retentionSubmittedDays: 365,
    correctionAllowed: true,
  ),
);

/// De respondenttransport gesimuleerd: de stappen lopen zoals de server ze
/// beschrijft, zodat de reis zelf — en wat hij teruggeeft — getoetst wordt.
class _FakeClient extends IntakeRespondentClient {
  _FakeClient({
    this.failSubmit = false,
    this.loseFirstReceipt = false,
    this.expiredStartGrant = false,
    this.editorial = false,
    this.beforeReceipt,
  }) : super(baseUrl: 'https://s.example.org');

  final bool failSubmit;
  final bool loseFirstReceipt;
  final bool expiredStartGrant;
  final bool editorial;
  final Future<void>? beforeReceipt;
  final submissionKeys = <String>[];
  IntakePurpose? challengedPurpose;
  String? challengedLocator;

  List<int>? drafted;
  var draftWrites = 0;
  var submitted = false;

  static const _grant = IntakeGrant(
    token: 'tok',
    expiresIn: Duration(minutes: 5),
    purpose: IntakePurpose.start,
    locator: 'loc-1',
    formRef: 'ref-1',
  );

  @override
  Future<IntakePublicForm> publicForm(String formRef) async =>
      _publicForm(editorial: editorial);

  @override
  Future<IntakeChallenge> requestChallenge({
    required IntakePurpose purpose,
    required String email,
    String? formRef,
    String? locator,
    String? languageCode,
  }) async {
    challengedPurpose = purpose;
    challengedLocator = locator;
    return const IntakeChallenge(
      challengeId: 'ch-1',
      expiresIn: Duration(minutes: 10),
      resendAfter: Duration(seconds: 30),
    );
  }

  @override
  Future<IntakeGrant> verifyChallenge({
    required String challengeId,
    required String code,
  }) async => challengedPurpose == IntakePurpose.resume
      ? const IntakeGrant(
          token: 'renewed',
          expiresIn: Duration(minutes: 5),
          purpose: IntakePurpose.resume,
          locator: 'loc-1',
          formRef: 'ref-1',
        )
      : _grant;

  @override
  Future<OciServeEtag<IntakeRespondentSubmission>?> submission({
    required IntakeGrant grant,
    String? ifNoneMatch,
  }) async {
    if (expiredStartGrant && grant.purpose == IntakePurpose.start) {
      throw const OciServeException('unauthorized', statusCode: 401);
    }
    return OciServeEtag(
      IntakeRespondentSubmission(
        locator: grant.locator,
        state: IntakeSubmissionState.draft,
        revision: 0,
        draftPresent: false,
        allowedActions: const [IntakeAllowedAction.submit],
      ),
      'e1',
    );
  }

  @override
  Future<IntakeDraftReceipt> putDraft({
    required IntakeGrant grant,
    required List<int> bytes,
  }) async {
    draftWrites++;
    drafted = bytes;
    return IntakeDraftReceipt(sha256: 'x' * 64, size: bytes.length);
  }

  @override
  Future<IntakeSubmitReceipt> submit({
    required IntakeGrant grant,
    required String idempotencyKey,
    required String expectedSha256,
    required int expectedSize,
    String? expectedFormSha256,
  }) async {
    submissionKeys.add(idempotencyKey);
    if (failSubmit) {
      throw const OciServeException('http_error', statusCode: 409);
    }
    submitted = true;
    if (loseFirstReceipt && submissionKeys.length == 1) {
      throw const OciServeException('timeout');
    }
    await beforeReceipt;
    return IntakeSubmitReceipt(
      revision: 1,
      submittedAt: DateTime.utc(2026, 10, 5),
      sha256: expectedSha256,
      size: expectedSize,
    );
  }
}

Widget _app({
  required _FakeClient client,
  required void Function(FormIntakeContext?) onDone,
  IntakeGrant? verifiedGrant,
  ValueChanged<IntakeSubmitReceipt>? onSubmitted,
}) => MaterialApp(
  locale: const Locale('nl'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () async => onDone(
          await showFormIntakeSendDialog(
            context,
            intakeContext: verifiedGrant == null
                ? _context
                : _context.copyWith(
                    locator: verifiedGrant.locator,
                    lastState: IntakeSubmissionState.draft,
                  ),
            package: const [1, 2, 3],
            verifiedGrant: verifiedGrant,
            onSubmitted: onSubmitted,
            clientFor: (_) => client,
          ),
        ),
        child: const Text('open'),
      ),
    ),
  ),
);

/// Rijdt de dialoog: open → bestemming → Insturen → e-mail → code →
/// bevestigen → done. Geeft terug hoe ver hij kwam.
Future<void> _driveToConfirm(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await pumpUntil(
    tester,
    () => find.text('Insturen…').evaluate().isNotEmpty,
    reason: 'de bestemmingsstap kwam nooit',
  );
  await tester.tap(find.text('Insturen…'));
  await tester.pump();
  await _verify(tester);
}

Future<void> _verify(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Je e-mailadres'),
    'sari@example.org',
  );
  await tester.tap(find.text('Code aanvragen'));
  await pumpUntil(
    tester,
    () => find
        .widgetWithText(TextField, 'Code uit de e-mail')
        .evaluate()
        .isNotEmpty,
    reason: 'het codeveld kwam nooit',
  );
  await tester.enterText(
    find.widgetWithText(TextField, 'Code uit de e-mail'),
    '123456',
  );
  await tester.tap(find.text('Code controleren'));
  await pumpUntil(
    tester,
    () => find.text('Definitief insturen').evaluate().isNotEmpty,
    reason: 'de bevestigingsstap kwam nooit',
  );
}

void main() {
  for (final expires in [false, true]) {
    testWidgets(
      'hergebruikt de verificatie van de invuller (verlopen: $expires)',
      (tester) async {
        final client = _FakeClient(expiredStartGrant: expires);
        await tester.pumpWidget(
          _app(
            client: client,
            verifiedGrant: _FakeClient._grant,
            onDone: (_) {},
          ),
        );
        await tester.tap(find.text('open'));
        await pumpUntil(
          tester,
          () => find
              .text(expires ? 'Code aanvragen' : 'Definitief insturen')
              .evaluate()
              .isNotEmpty,
        );
        expect(client.draftWrites, 0);
        expect(client.challengedPurpose, isNull);
        if (expires) {
          expect(
            find.textContaining('Je verificatie is verlopen'),
            findsOneWidget,
          );
          await _verify(tester);
          expect(client.challengedPurpose, IntakePurpose.resume);
          expect(client.challengedLocator, 'loc-1');
        }
        await tester.tap(find.text('Definitief insturen'));
        await pumpUntil(tester, () => client.submitted);
        expect(client.drafted, [1, 2, 3]);
        expect(client.draftWrites, 1);
      },
    );
  }

  testWidgets(
    'de volledige verzendreis legt de revisie vast en meldt de context',
    (tester) async {
      final client = _FakeClient();
      FormIntakeContext? result;
      var closed = false;
      await tester.pumpWidget(
        _app(
          client: client,
          onDone: (r) {
            result = r;
            closed = true;
          },
        ),
      );

      await _driveToConfirm(tester);
      expect(find.textContaining('revisie 1'), findsOneWidget);

      await tester.tap(find.text('Definitief insturen'));
      await pumpUntil(
        tester,
        () => find
            .textContaining('Verstuurd als revisie 1')
            .evaluate()
            .isNotEmpty,
        reason: 'de inzending werd niet vastgelegd',
      );
      expect(client.drafted, [1, 2, 3]);
      expect(client.submitted, isTrue);

      await tester.tap(find.text('Sluiten'));
      await tester.pump();
      expect(closed, isTrue);
      expect(result!.locator, 'loc-1');
      expect(result!.revision, 1);
      expect(result!.lastState, IntakeSubmissionState.submitted);
    },
  );

  testWidgets('het redactionele formulier noemt wijzigen vóór publicatie', (
    tester,
  ) async {
    final client = _FakeClient(editorial: true);
    await tester.pumpWidget(_app(client: client, onDone: (_) {}));

    await _driveToConfirm(tester);
    expect(
      find.textContaining(
        'Tot publicatie kun je via Mijn inzendingen een wijziging indienen.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'na een ontoegankelijk ontvangstbewijs herhaalt de app dezelfde indiening',
    (tester) async {
      final client = _FakeClient(loseFirstReceipt: true);
      await tester.pumpWidget(_app(client: client, onDone: (_) {}));

      await _driveToConfirm(tester);
      await tester.tap(find.text('Definitief insturen'));
      await pumpUntil(
        tester,
        () => find.textContaining('Netwerkfout').evaluate().isNotEmpty,
      );
      expect(client.submitted, isTrue);
      expect(find.textContaining('Verstuurd als revisie'), findsNothing);
      expect(find.textContaining('Er is niets verstuurd'), findsNothing);

      await tester.tap(find.text('Definitief insturen'));
      await pumpUntil(
        tester,
        () => find.text('Verstuurd als revisie 1.').evaluate().isNotEmpty,
      );
      expect(client.draftWrites, 1);
      expect(client.submissionKeys, hasLength(2));
      expect(client.submissionKeys.toSet(), hasLength(1));
    },
  );

  testWidgets('het openbare formulier ontvangt alleen een bevestigd bewijs', (
    tester,
  ) async {
    final pending = Completer<void>();
    final client = _FakeClient(
      loseFirstReceipt: true,
      beforeReceipt: pending.future,
    );
    final receipts = <IntakeSubmitReceipt>[];
    FormIntakeContext? result;
    await tester.pumpWidget(
      _app(
        client: client,
        onSubmitted: receipts.add,
        onDone: (value) => result = value,
      ),
    );

    await _driveToConfirm(tester);
    expect(find.text('Bevestigen'), findsOneWidget);
    expect(find.textContaining('Dit wordt revisie'), findsNothing);
    expect(receipts, isEmpty);

    await tester.tap(find.text('Definitief insturen'));
    await pumpUntil(
      tester,
      () => find.textContaining('Netwerkfout').evaluate().isNotEmpty,
    );
    expect(client.submitted, isTrue);
    expect(receipts, isEmpty);
    expect(result, isNull);

    await tester.tap(find.text('Definitief insturen'));
    await pumpUntil(tester, () => client.submissionKeys.length == 2);
    await tester.pump();
    await tester.tapAt(const Offset(20, 20));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Bevestigen'), findsOneWidget);
    expect(result, isNull);
    expect(receipts, isEmpty);

    pending.complete();
    await pumpUntil(tester, () => result != null);
    await tester.pumpAndSettle();
    expect(find.text('Bevestigen'), findsNothing);
    expect(receipts.single.revision, 1);
    expect(receipts.single.size, client.drafted!.length);
    expect(result!.locator, 'loc-1');
    expect(result!.revision, receipts.single.revision);
    expect(result!.lastState, IntakeSubmissionState.submitted);
    expect(client.draftWrites, 1);
  });

  testWidgets(
    'het openbare formulier krijgt geen bewijs na afwijzen of sluiten',
    (tester) async {
      final client = _FakeClient(failSubmit: true);
      final receipts = <IntakeSubmitReceipt>[];
      await tester.pumpWidget(
        _app(client: client, onSubmitted: receipts.add, onDone: (_) {}),
      );

      await _driveToConfirm(tester);
      await tester.tap(find.text('Definitief insturen'));
      await pumpUntil(
        tester,
        () => find.textContaining('Dat lukte niet.').evaluate().isNotEmpty,
      );
      expect(find.textContaining('zip'), findsNothing);
      expect(receipts, isEmpty);
      await tester.tap(find.text('Sluiten'));
      await tester.pumpAndSettle();
      expect(receipts, isEmpty);
    },
  );

  testWidgets('een mislukt versturen legt niets vast en het werk blijft', (
    tester,
  ) async {
    final client = _FakeClient(failSubmit: true);
    await tester.pumpWidget(_app(client: client, onDone: (_) {}));

    await _driveToConfirm(tester);
    await tester.tap(find.text('Definitief insturen'));
    await pumpUntil(
      tester,
      () => find.textContaining('Versturen lukte niet').evaluate().isNotEmpty,
      reason: 'de foutmelding verscheen niet',
    );
    expect(find.textContaining('je werk staat veilig'), findsWidgets);
    expect(client.drafted, [1, 2, 3]);
    expect(client.submitted, isFalse);
  });
}
