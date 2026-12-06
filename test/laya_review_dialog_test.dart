import 'dart:async';

import 'package:ai_client/ai_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/widgets/dialogs/laya_review_dialog.dart';

void main() {
  const excerpt = 'In de brief staat de datum van oplevering.';
  final textField = find.byKey(const Key('laya-review-text'));
  final statementField = find.byKey(const Key('laya-review-statement'));
  final start = find.byKey(const Key('laya-review-start'));

  setUp(() => AppLocalizations.setActiveLanguageCode('nl'));

  Future<void> open(
    WidgetTester tester,
    LayaReview review, {
    String text = excerpt,
    String language = 'nl',
  }) async {
    AppLocalizations.setActiveLanguageCode(language);
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: AppLocalizations.materialLocaleFor(language),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showLayaReviewDialog(context, text: text, review: review),
              child: const Text('Open dialoog'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open dialoog'));
    await tester.pumpAndSettle();
  }

  testWidgets('beoordeelt pas na Starten de bewerkte tekst en stelling', (
    tester,
  ) async {
    final pending = Completer<OllayaDecision>();
    var calls = 0;
    await open(tester, ({
      required baseUrl,
      required model,
      required state,
      required question,
    }) {
      calls++;
      expect(baseUrl, OllayaClient.defaultBaseUrl);
      expect(model, OllayaClient.defaultModel);
      expect(state, 'De eerste versie is dinsdag opgeleverd.');
      expect(question, 'De tekst noemt een dag van oplevering.');
      return pending.future;
    });
    expect(tester.widget<TextField>(textField).controller!.text, excerpt);
    expect(
      tester.widget<TextField>(statementField).controller!.text,
      'De hoofdboodschap is duidelijk.',
    );
    expect(calls, 0);

    await tester.enterText(
      textField,
      'De eerste versie is dinsdag opgeleverd.',
    );
    await tester.enterText(
      statementField,
      'De tekst noemt een dag van oplevering.',
    );
    await tester.tap(start);
    await tester.pump();
    expect(calls, 1);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    pending.complete(
      const OllayaDecision(model: 'laya:multilingual', probability: 0.875),
    );
    await tester.pumpAndSettle();

    expect(find.text('Juist'), findsOneWidget);
    expect(find.text('Kans dat de stelling klopt'), findsOneWidget);
    expect(find.textContaining('87,5'), findsOneWidget);
    await tester.enterText(statementField, 'De tekst noemt dinsdag.');
    await tester.pumpAndSettle();
    expect(find.text('Juist'), findsNothing);
    expect(calls, 1);
  });

  testWidgets('een fout bewaart de invoer voor een nieuwe poging', (
    tester,
  ) async {
    var calls = 0;
    final address = find.byKey(const Key('laya-review-server'));
    await open(tester, ({
      required baseUrl,
      required model,
      required state,
      required question,
    }) async {
      expect(baseUrl, 'http://127.0.0.1:7777');
      expect(state, excerpt);
      expect(question, 'De tekst noemt een datum.');
      if (calls++ == 0) {
        throw const OllayaDecisionException(OllayaDecisionFailure.unavailable);
      }
      return const OllayaDecision(model: 'laya:multilingual', probability: 0.5);
    });
    await tester.enterText(statementField, 'De tekst noemt een datum.');
    await tester.enterText(address, 'http://127.0.0.1:7777');
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Controleer of Ollaya draait en het gekozen model beschikbaar is.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(textField).controller!.text, excerpt);
    expect(
      tester.widget<TextField>(statementField).controller!.text,
      'De tekst noemt een datum.',
    );
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Onbeslist'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('te lange invoer vraagt om een eigen tekstfragment', (
    tester,
  ) async {
    await open(
      tester,
      ({
        required baseUrl,
        required model,
        required state,
        required question,
      }) async => throw StateError('er mag geen verzoek vertrekken'),
      text: 'a' * (OllayaClient.maxStateChars + 1),
    );
    expect(tester.widget<TextField>(textField).controller!.text, isEmpty);
    expect(
      find.text('Plak een kort tekstfragment om te beoordelen.'),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
  });

  testWidgets('Papiaments resultaat gebruikt beschikbare getalnotatie', (
    tester,
  ) async {
    await open(tester, ({
      required baseUrl,
      required model,
      required state,
      required question,
    }) async {
      return const OllayaDecision(
        model: 'laya:multilingual',
        probability: 0.125,
      );
    }, language: 'pap');
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Probabilidat ku e deklarashon ta korekto'),
      findsOneWidget,
    );
    expect(find.textContaining('12.5'), findsOneWidget);
  });
}
