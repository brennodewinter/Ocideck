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

  @override
  Future<IntakePublicForm> publicForm(String formRef) async {
    if (error != null) throw error!;
    return form!;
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
}
