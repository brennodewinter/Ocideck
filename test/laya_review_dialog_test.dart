import 'dart:async';

import 'package:ai_client/ai_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/laya_settings.dart';
import 'package:ocideck/state/laya_settings_provider.dart';
import 'package:ocideck/widgets/dialogs/laya_review_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const excerpt = 'In de brief staat de datum van oplevering.';
  final textField = find.byKey(const Key('laya-review-text'));
  final statementField = find.byKey(const Key('laya-review-statement'));
  final start = find.byKey(const Key('laya-review-start'));
  final address = find.byKey(const Key('laya-review-server'));
  final model = find.byKey(const Key('laya-review-model'));
  final discoverButton = find.byKey(const Key('laya-review-discover'));
  final save = find.byKey(const Key('laya-review-save'));
  final close = find.byKey(const Key('laya-review-close'));
  final picker = find.byKey(const Key('laya-review-model-picker'));
  final launch = find.text('Open dialoog');
  Finder example(String statement) =>
      find.widgetWithText(ActionChip, statement);

  setUp(() {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({});
  });

  Future<OllayaDecision> noReview({
    required String baseUrl,
    required String model,
    required String state,
    required String question,
  }) async => throw StateError('er mag geen beoordeling starten');

  Future<LayaSettings?> savedSettings(WidgetTester tester) =>
      ProviderScope.containerOf(
        tester.element(address),
        listen: false,
      ).read(layaSettingsProvider.future);

  Future<void> open(
    WidgetTester tester,
    LayaReview review, {
    String text = excerpt,
    String language = 'nl',
    Future<OllayaCatalog> Function(String)? discover,
    bool settle = true,
  }) async {
    AppLocalizations.setActiveLanguageCode(language);
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          layaDiscoveryProvider.overrideWithValue(
            discover ??
                (_) async => OllayaCatalog(
                  version: '0.12.0',
                  models: [OllayaClient.defaultModel],
                ),
          ),
        ],
        child: MaterialApp(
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
      ),
    );
    await tester.tap(launch);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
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
    expect(tester.widget<TextField>(statementField).enabled, isFalse);
    final chips = tester.widgetList<ActionChip>(find.byType(ActionChip));
    expect(chips, hasLength(3));
    expect(chips.map((chip) => chip.onPressed), everyElement(isNull));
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
    expect(await savedSettings(tester), isNull);
  });

  testWidgets('voorbeelden vullen alleen de stelling en wissen een resultaat', (
    tester,
  ) async {
    const saved = LayaSettings(
      baseUrl: 'http://127.0.0.1:7777',
      model: 'laya:eigen-model',
    );
    final questions = <String>[];
    await open(tester, ({
      required baseUrl,
      required model,
      required state,
      required question,
    }) async {
      questions.add(question);
      expect(baseUrl, saved.baseUrl);
      expect(model, saved.model);
      expect(state, excerpt);
      return const OllayaDecision(
        model: 'laya:eigen-model',
        probability: 0.875,
      );
    });
    await tester.enterText(address, saved.baseUrl);
    await tester.enterText(model, saved.model);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Voorbeeldstellingen'), findsOneWidget);
    final labels = tester
        .widgetList<ActionChip>(find.byType(ActionChip))
        .map((chip) => (chip.label as Text).data);
    expect(labels, [
      'De hoofdboodschap is duidelijk.',
      'Vakjargon wordt uitgelegd.',
      'De volgende stap is concreet.',
    ]);
    for (final statement in [
      'Vakjargon wordt uitgelegd.',
      'De hoofdboodschap is duidelijk.',
      'De volgende stap is concreet.',
    ]) {
      await tester.ensureVisible(example(statement));
      await tester.tap(example(statement));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(statementField).controller!.text,
        statement,
      );
    }
    expect(questions, isEmpty);

    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Juist'), findsOneWidget);

    await tester.ensureVisible(example('Vakjargon wordt uitgelegd.'));
    await tester.tap(example('Vakjargon wordt uitgelegd.'));
    await tester.pumpAndSettle();
    expect(find.text('Juist'), findsNothing);
    expect(find.text('Ollaya-instellingen opgeslagen.'), findsOneWidget);
    expect(tester.widget<TextField>(textField).controller!.text, excerpt);
    expect(tester.widget<TextField>(address).controller!.text, saved.baseUrl);
    expect(tester.widget<TextField>(model).controller!.text, saved.model);
    expect(await savedSettings(tester), saved);
    expect(questions, ['De volgende stap is concreet.']);

    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(questions, [
      'De volgende stap is concreet.',
      'Vakjargon wordt uitgelegd.',
    ]);
  });

  testWidgets('een vertaald voorbeeld wist een fout en blijft bewerkbaar', (
    tester,
  ) async {
    var calls = 0;
    await open(tester, ({
      required baseUrl,
      required model,
      required state,
      required question,
    }) async {
      calls++;
      expect(question, 'The main message is clear.');
      throw const OllayaDecisionException(OllayaDecisionFailure.unavailable);
    }, language: 'en');
    expect(find.text('Example statements'), findsOneWidget);
    expect(example('The main message is clear.'), findsOneWidget);
    expect(example('Technical jargon is explained.'), findsOneWidget);
    expect(example('The next step is concrete.'), findsOneWidget);
    await tester.tap(start);
    await tester.pumpAndSettle();
    final error = find.text(
      'Check that Ollaya is running and the selected model is available.',
    );
    expect(error, findsOneWidget);

    final jargon = example('Technical jargon is explained.');
    await tester.ensureVisible(jargon);
    await tester.tap(jargon);
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    expect(
      tester.widget<TextField>(statementField).controller!.text,
      'Technical jargon is explained.',
    );
    await tester.enterText(statementField, 'Technical terms are defined.');
    expect(
      tester.widget<TextField>(statementField).controller!.text,
      'Technical terms are defined.',
    );
    expect(calls, 1);
  });

  testWidgets('een fout bewaart de invoer voor een nieuwe poging', (
    tester,
  ) async {
    var calls = 0;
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

  testWidgets('detecteert eenmaal en houdt modelkeuze handmatig', (
    tester,
  ) async {
    final addresses = <String>[];
    await open(
      tester,
      noReview,
      discover: (baseUrl) async {
        addresses.add(baseUrl);
        return OllayaCatalog(version: '0.12.1', models: ['laya:gevonden']);
      },
    );
    expect(addresses, [OllayaClient.defaultBaseUrl]);
    expect(find.text('Versie 0.12.1'), findsOneWidget);
    expect(
      find.text('Het gekozen model ontbreekt in de modellijst.'),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(model).controller!.text,
      OllayaClient.defaultModel,
    );

    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('laya:gevonden').last);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(model).controller!.text, 'laya:gevonden');
    expect(
      find.text('Het gekozen model ontbreekt in de modellijst.'),
      findsNothing,
    );
    expect(await savedSettings(tester), isNull);

    await tester.enterText(model, 'laya:handmatig');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(model).controller!.text, 'laya:handmatig');
    expect(addresses, hasLength(1));
    await tester.tap(close);
    await tester.pumpAndSettle();
    await tester.tap(launch);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(model).controller!.text,
      OllayaClient.defaultModel,
    );
    expect(addresses, hasLength(2));
  });

  testWidgets('toont netwerkfout, lege lijst en afwijkende API apart', (
    tester,
  ) async {
    var attempts = 0;
    await open(
      tester,
      noReview,
      discover: (_) async => switch (attempts++) {
        0 => throw const OllayaDecisionException(
          OllayaDecisionFailure.unavailable,
        ),
        1 => OllayaCatalog(version: '0.12.0', models: const []),
        _ => throw const OllayaDecisionException(
          OllayaDecisionFailure.invalidResponse,
        ),
      },
    );
    expect(find.text('Ollaya is onbereikbaar.'), findsOneWidget);
    await tester.ensureVisible(discoverButton);
    await tester.tap(discoverButton);
    await tester.pumpAndSettle();
    expect(find.text('Versie 0.12.0'), findsOneWidget);
    expect(find.text('Ollaya meldt een lege modellijst.'), findsOneWidget);
    expect(picker, findsNothing);
    await tester.ensureVisible(discoverButton);
    await tester.tap(discoverButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Onverwacht antwoord bij Ollaya-detectie.'),
      findsOneWidget,
    );
    expect(find.text('Versie 0.12.0'), findsNothing);
  });

  testWidgets('wijziging van het adres maakt een lopende probe ongeldig', (
    tester,
  ) async {
    final oldProbe = Completer<OllayaCatalog>();
    final probes = <String>[];
    await open(
      tester,
      noReview,
      settle: false,
      discover: (baseUrl) async {
        probes.add(baseUrl);
        if (probes.length == 1) return oldProbe.future;
        return OllayaCatalog(version: '1.0.0', models: ['laya:nieuw']);
      },
    );
    expect(probes, [OllayaClient.defaultBaseUrl]);
    await tester.enterText(address, 'http://127.0.0.1:7777');
    await tester.pumpAndSettle();
    expect(probes, hasLength(1));
    await tester.ensureVisible(discoverButton);
    await tester.tap(discoverButton);
    await tester.pumpAndSettle();
    expect(probes.last, 'http://127.0.0.1:7777');
    expect(find.text('Versie 1.0.0'), findsOneWidget);
    oldProbe.complete(OllayaCatalog(version: '0.1.0', models: ['laya:oud']));
    await tester.pumpAndSettle();
    expect(find.text('Versie 1.0.0'), findsOneWidget);
    expect(find.text('Versie 0.1.0'), findsNothing);
  });

  testWidgets(
    'slaat alleen op na Opslaan en heropent met dezelfde instellingen',
    (tester) async {
      final probes = <String>[];
      await open(
        tester,
        noReview,
        discover: (baseUrl) async {
          probes.add(baseUrl);
          throw const OllayaDecisionException(
            OllayaDecisionFailure.unavailable,
          );
        },
      );
      await tester.enterText(address, 'https://niet-lokaal.example');
      await tester.pumpAndSettle();
      expect(tester.widget<TextButton>(save).onPressed, isNull);
      await tester.enterText(address, 'http://127.0.0.1:7777');
      await tester.enterText(model, 'laya:offline');
      await tester.pumpAndSettle();
      await tester.ensureVisible(discoverButton);
      await tester.tap(discoverButton);
      await tester.pumpAndSettle();
      expect(find.text('Ollaya is onbereikbaar.'), findsOneWidget);
      expect(await savedSettings(tester), isNull);

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Ollaya-instellingen opgeslagen.'), findsOneWidget);
      expect(
        await savedSettings(tester),
        const LayaSettings(
          baseUrl: 'http://127.0.0.1:7777',
          model: 'laya:offline',
        ),
      );
      await tester.enterText(model, 'laya:niet-opgeslagen');
      await tester.tap(close);
      await tester.pumpAndSettle();
      await tester.tap(launch);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(address).controller!.text,
        'http://127.0.0.1:7777',
      );
      expect(tester.widget<TextField>(model).controller!.text, 'laya:offline');
      expect(probes.last, 'http://127.0.0.1:7777');
    },
  );
}
