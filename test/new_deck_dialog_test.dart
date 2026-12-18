import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/deck_template.dart';
import 'package:ocideck/models/library_folder.dart';
import 'package:ocideck/models/markdown_kind.dart';
import 'package:ocideck/services/custom_template_library.dart';
import 'package:ocideck/state/custom_templates_provider.dart';
import 'package:ocideck/state/info_safety_provider.dart';
import 'package:ocideck/state/procesverbetering_provider.dart';
import 'package:ocideck/widgets/dialogs/new_deck_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pompt een minimale app met een "open"-knop en opent de dialoog. De
/// uiteindelijke uitkomst landt in [_Harness.choice] zodra de dialoog sluit.
class _Harness {
  _Harness({
    this.revealProcesverbetering = false,
    this.languageCode,
    this.brightness = Brightness.light,
    this.textScaler = TextScaler.noScaling,
    this.customTemplates = const [],
  });

  /// Whether the Informatieveiligheid module is revealed (gates MIAUW-only
  /// templates). Off by default, matching a fresh install.
  final bool revealProcesverbetering;
  final String? languageCode;
  final Brightness brightness;
  final TextScaler textScaler;

  /// Eigen sjablonen uit de bibliotheken, in plaats van een echte scan.
  final List<CustomTemplate> customTemplates;
  NewDeckChoice? choice;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          infoSafetyRevealProvider.overrideWithValue(false),
          procesverbeteringRevealProvider.overrideWithValue(
            revealProcesverbetering,
          ),
          customTemplatesProvider.overrideWith((ref) async => customTemplates),
        ],
        child: MaterialApp(
          locale: languageCode == null ? null : Locale(languageCode!),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async =>
                    choice = await NewDeckDialog.show(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'open'));
    await tester.pumpAndSettle();
  }
}

/// Brengt een tegel in de geneste sjabloonlijst in beeld.
///
/// De dialoog scrolt als geheel op een klein venster en de catalogus heeft een
/// eigen scrollpositie. `scrollUntilVisible` kiest dan niet betrouwbaar de
/// binnenste positie en kan op de vaste dialoogknoppen terechtkomen. Deze helper
/// verplaatst eerst de buitenste viewport en loopt daarna uitsluitend door de
/// catalogus, waarna de echte tegel nog steeds gewoon wordt aangetikt.
Future<void> _revealTemplate(WidgetTester tester, Finder target) async {
  final outerScrollable = find
      .descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      )
      .first;
  final outerPosition = tester.state<ScrollableState>(outerScrollable).position;
  if (outerPosition.hasContentDimensions &&
      outerPosition.pixels < outerPosition.maxScrollExtent) {
    outerPosition.jumpTo(outerPosition.maxScrollExtent);
    await tester.pump();
  }

  final templateScrollable = find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;
  final templatePosition = tester
      .state<ScrollableState>(templateScrollable)
      .position;

  for (var attempt = 0; attempt < 200; attempt++) {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pump();
      return;
    }
    if (!templatePosition.hasContentDimensions ||
        templatePosition.pixels >= templatePosition.maxScrollExtent) {
      break;
    }
    templatePosition.jumpTo(
      (templatePosition.pixels + 60).clamp(
        templatePosition.minScrollExtent,
        templatePosition.maxScrollExtent,
      ),
    );
    await tester.pump();
  }

  fail(
    'Kon sjabloontegel ${target.describeMatch(Plurality.many)} niet bereiken',
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const processTemplateIds = [
    'procesverbetering-dmaic',
    'procesverbetering-dmadv',
    'procesverbetering-kaizen',
    'procesverbetering-a3',
    'procesverbetering-8d',
    'procesverbetering-sipoc',
  ];

  testWidgets('titel + standaardprofiel bij aanmaken', (tester) async {
    final harness = _Harness();
    await harness.open(tester);
    await tester.enterText(find.byType(TextFormField), 'Mijn briefing');
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();
    expect(harness.choice, isNotNull);
    expect(harness.choice!.title, 'Mijn briefing');
    // Standaard = het globaal geselecteerde profiel (LibreKAT op een verse
    // installatie).
    expect(harness.choice!.profileName, 'LibreKAT');
  });

  testWidgets('stijlprofiel is in de dialoog te kiezen', (tester) async {
    final harness = _Harness();
    await harness.open(tester);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Titel');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Standaard').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();
    expect(harness.choice!.profileName, 'Standaard');
  });

  testWidgets('shows the template picker with title field', (tester) async {
    await _Harness().open(tester);
    expect(find.text('Sjabloon'), findsOneWidget);
    // "Leeg deck" staat vastgepind bovenaan, dus altijd in de eerste viewport.
    expect(find.text('Leeg deck'), findsOneWidget);
    // Een niet-bovenaan sjabloon is via scrollen bereikbaar.
    await _revealTemplate(tester, find.text('Korte briefing'));
    expect(find.text('Korte briefing'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
  });

  testWidgets('an empty title blocks creation', (tester) async {
    final harness = _Harness();
    await harness.open(tester);
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();
    expect(find.text('Vul een titel in'), findsOneWidget);
    expect(find.text('Sjabloon'), findsOneWidget); // dialog still open
    expect(harness.choice, isNull);
  });

  testWidgets('returns the title and the tapped template', (tester) async {
    final harness = _Harness();
    await harness.open(tester);
    await tester.enterText(find.byType(TextFormField), '  Kick-off Q3  ');
    await _revealTemplate(tester, find.text('Projectstart / kick-off'));
    // Volledig in beeld brengen: scrollUntilVisible kan de tegel aan de rand
    // laten staan, waar een tap net naast zou vallen.
    await tester.ensureVisible(find.text('Projectstart / kick-off'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projectstart / kick-off'));
    await tester.pump();
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();

    expect(harness.choice, isNotNull);
    expect(harness.choice!.title, 'Kick-off Q3');
    expect(harness.choice!.template.id, 'kickoff');
  });

  testWidgets('defaults to the empty deck template', (tester) async {
    final harness = _Harness();
    await harness.open(tester);
    await tester.enterText(find.byType(TextFormField), 'Mijn deck');
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();

    expect(harness.choice!.template.id, deckTemplates.first.id);
  });

  testWidgets('every template is reachable in the scrollable list', (
    tester,
  ) async {
    await _Harness().open(tester);
    // In weergavevolgorde itereren zodat het scrollen monotoon omlaag gaat —
    // scrollUntilVisible scrolt maar één richting op. Module-only sjablonen
    // (MIAUW, DMAIC) blijven verborgen tot hun module aanstaat en horen dus
    // niet in deze standaardcatalogus.
    for (final template in sortTemplatesForDisplay(
      deckTemplates.where(
        (t) => !t.requiresInfoSafety && !t.requiresProcesverbetering,
      ),
      (t) => t.title,
    )) {
      await _revealTemplate(tester, find.text(template.title));
      expect(find.text(template.title), findsOneWidget);
    }
  });

  testWidgets('all process templates appear with badges only after reveal', (
    tester,
  ) async {
    final processTemplates = processTemplateIds
        .map((id) => deckTemplates.firstWhere((template) => template.id == id))
        .toList();

    await _Harness().open(tester);
    for (final template in processTemplates) {
      expect(find.text(template.title), findsNothing, reason: template.id);
      expect(
        find.byKey(ValueKey('templateModuleBadge-${template.id}')),
        findsNothing,
        reason: template.id,
      );
    }
    await tester.tap(find.text('Annuleren'));
    await tester.pumpAndSettle();

    await _Harness(revealProcesverbetering: true).open(tester);
    for (final template in sortTemplatesForDisplay(
      processTemplates,
      (template) => template.title,
    )) {
      await _revealTemplate(tester, find.text(template.title));
      expect(find.text(template.title), findsOneWidget, reason: template.id);
      expect(
        find.byKey(ValueKey('templateModuleBadge-${template.id}')),
        findsOneWidget,
        reason: template.id,
      );
    }
  });

  testWidgets('every template has a picker icon', (tester) async {
    for (final template in deckTemplates) {
      expect(
        templatePickerIcons.containsKey(template.icon),
        isTrue,
        reason: '${template.id} mist een icoon in templatePickerIcons',
      );
    }
  });

  testWidgets('picker stays operable in German at 200% in light and dark', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final harness = _Harness(
        revealProcesverbetering: true,
        languageCode: 'de',
        brightness: brightness,
        textScaler: TextScaler.linear(2),
      );
      await harness.open(tester);
      await tester.enterText(find.byType(TextFormField).first, 'SIPOC intake');
      await tester.enterText(
        find.byKey(const ValueKey('templateSearchField')),
        'SIPOC',
      );
      await tester.pumpAndSettle();

      await _revealTemplate(
        tester,
        find.byKey(
          const ValueKey('templateModuleBadge-procesverbetering-sipoc'),
        ),
      );
      expect(
        find.byKey(
          const ValueKey('templateModuleBadge-procesverbetering-sipoc'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull, reason: brightness.name);
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: brightness.name);
    }
  });

  test('sortTemplatesForDisplay pins the empty deck, then sorts by title', () {
    final sorted = sortTemplatesForDisplay(deckTemplates, (t) => t.title);
    // Volledige catalogus, niets verloren of gedupliceerd.
    expect(
      sorted.map((t) => t.id).toSet(),
      deckTemplates.map((t) => t.id).toSet(),
    );
    expect(sorted, hasLength(deckTemplates.length));
    // "Leeg deck" bovenaan als startpunt-vanaf-nul.
    expect(sorted.first.id, 'empty');
    // De rest alfabetisch op de gevouwen titelsleutel (diacriet-ongevoelig).
    final restTitles = sorted.skip(1).map((t) => t.title).toList();
    final expected = [...restTitles]
      ..sort(
        (a, b) =>
            AppLocalizations.sortKey(a).compareTo(AppLocalizations.sortKey(b)),
      );
    expect(restTitles, expected);
  });

  final searchField = find.byKey(const ValueKey('templateSearchField'));

  testWidgets('searching narrows the list to matching templates', (
    tester,
  ) async {
    await _Harness().open(tester);
    await tester.enterText(searchField, 'quiz');
    await tester.pumpAndSettle();
    expect(find.text('Interactieve quiz'), findsOneWidget);
    expect(find.text('Leeg deck'), findsNothing);
  });

  testWidgets('search matches descriptions too', (tester) async {
    await _Harness().open(tester);
    await tester.enterText(searchField, 'kernboodschap');
    await tester.pumpAndSettle();
    expect(find.text('Voorbespreking communicatie'), findsOneWidget);
    expect(find.text('Rapportage'), findsNothing);
  });

  testWidgets('a search without matches explains itself', (tester) async {
    await _Harness().open(tester);
    await tester.enterText(searchField, 'xyzzy-bestaat-niet');
    await tester.pumpAndSettle();
    expect(find.text('Geen sjablonen gevonden'), findsOneWidget);
  });

  testWidgets('a search without matches cannot create the old selection', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.open(tester);
    await tester.enterText(
      find.byType(TextFormField).first,
      'Mag niet als leeg deck ontstaan',
    );
    await tester.enterText(searchField, 'xyzzy-bestaat-niet');
    await tester.pumpAndSettle();

    final create = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Aanmaken'),
    );
    expect(create.onPressed, isNull);
    expect(harness.choice, isNull);
    expect(find.text('Nieuwe presentatie'), findsOneWidget);
  });

  testWidgets('searching the improvement badge finds the SIPOC template', (
    tester,
  ) async {
    await _Harness(revealProcesverbetering: true).open(tester);
    await tester.enterText(searchField, 'Procesverbetering');
    await tester.pumpAndSettle();

    // Anders dan de vijf projecttitels noemt SIPOC de module niet in titel of
    // omschrijving. Dit resultaat bewijst daarom dat de badge meedoet.
    await _revealTemplate(tester, find.text('SIPOC-procesoverzicht'));
    expect(find.text('SIPOC-procesoverzicht'), findsOneWidget);
    expect(find.text('Leeg deck'), findsNothing);
  });

  testWidgets('selection follows the filter and lands in the result', (
    tester,
  ) async {
    final harness = _Harness();
    await harness.open(tester);
    await tester.enterText(searchField, 'BOB');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Crisis 12:00');
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();

    expect(harness.choice, isNotNull);
    expect(harness.choice!.template.id, 'bobCrisis');
    expect(harness.choice!.title, 'Crisis 12:00');
  });

  testWidgets('eigen sjablonen staan als eigen groep en zijn te kiezen', (
    tester,
  ) async {
    const werk = LibraryFolder(name: 'Werk', path: '/werk');
    final harness = _Harness(
      customTemplates: const [
        CustomTemplate(
          path: '/werk/templates/kwartaal.md',
          title: 'Kwartaalstart',
          library: werk,
          kind: MarkdownKind.presentation,
        ),
        CustomTemplate(
          path: '/werk/templates/kapot.md',
          title: 'Kapot deck',
          library: werk,
          kind: MarkdownKind.presentation,
          problem: CustomTemplateProblem.noSlides,
        ),
        // Een documentsjabloon hoort niet in de presentatiekiezer.
        CustomTemplate(
          path: '/werk/templates/inkoop.md',
          title: 'Inkoopaanvraag',
          library: werk,
          kind: MarkdownKind.document,
        ),
      ],
    );
    await harness.open(tester);
    expect(find.text('Eigen sjablonen'), findsOneWidget);
    expect(find.text('Ingebouwde sjablonen'), findsOneWidget);
    expect(find.text('Inkoopaanvraag'), findsNothing);
    // Het kapotte sjabloon staat er met zijn fout, maar kiezen doet niets.
    expect(find.text('Kapot deck'), findsOneWidget);
    await tester.tap(find.text('Kapot deck'));
    await tester.pump();
    await tester.tap(find.text('Kwartaalstart'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'Q3');
    await tester.tap(find.text('Aanmaken'));
    await tester.pumpAndSettle();

    expect(harness.choice, isNotNull);
    expect(harness.choice!.customTemplate?.path, '/werk/templates/kwartaal.md');
    expect(harness.choice!.template.id, emptyDeckTemplateId);
  });
}
