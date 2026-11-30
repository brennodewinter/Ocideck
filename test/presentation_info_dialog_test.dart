import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/marp_style.dart';
import 'package:ocideck/models/presentation_timing.dart';
import 'package:ocideck/models/page_size.dart';
import 'package:ocideck/models/presentation_cost.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/models/used_tool.dart';
import 'package:ocideck/state/info_safety_provider.dart';
import 'package:ocideck/widgets/dialogs/presentation_info_dialog.dart';
import 'package:ocideck/widgets/dialogs/style_profile_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // De MIAUW-vastleggingsvelden (EIS 4.3.2/4.8.2) horen alleen bij een
  // informatieveiligheidspresentatie. Bij een gewone presentatie zeggen ze
  // niets, dus dan staan ze er niet.
  Finder labelledField(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
  );

  Future<void> pumpDialog(
    WidgetTester tester, {
    required bool reveal,
    Deck deck = const Deck(title: 'Test'),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [infoSafetyRevealProvider.overrideWithValue(reveal)],
        child: MaterialApp(
          home: Scaffold(body: PresentationInfoDialog(deck: deck)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Een chart-slide degradeert in Marp (grafiek → codeblok).
  Deck degradedDeck() =>
      Deck(title: 'Test', slides: [Slide.create(SlideType.chart)]);

  testWidgets('Marp-sectie toont de status', (tester) async {
    await pumpDialog(tester, reveal: false, deck: degradedDeck());

    expect(find.textContaining('waarschuwing'), findsWidgets);
    expect(find.textContaining('geaccepteerd'), findsNothing);
  });

  testWidgets('controle uit in instellingen verbergt de Marp-sectie', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'marpCompatChecksEnabled': false});
    await pumpDialog(tester, reveal: false, deck: degradedDeck());
    // De instelling laadt asynchroon; geef _load de kans te ronden.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.textContaining('Marp ·'), findsNothing);
  });

  testWidgets('schoon deck toont de groene status', (tester) async {
    // Het standaardthema 'ocideck' is geen ingebouwd Marp-thema en zou als los
    // bestand een warning geven; 'default' is Marp-zuiver.
    await pumpDialog(
      tester,
      reveal: false,
      deck: const Deck(title: 'Test', theme: 'default'),
    );

    expect(find.text('Marp · Geen syntaxproblemen gevonden'), findsOneWidget);
  });

  testWidgets('footerveld toont de deckfooter en bewaart de wijziging', (
    tester,
  ) async {
    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(
                    title: 'Test',
                    marpStyle: MarpStyle(footer: 'Bestaande voet'),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final footer = find.byKey(const ValueKey('presentation-footer'));
    expect(tester.widget<TextField>(footer).controller!.text, 'Bestaande voet');

    await tester.enterText(footer, '  Nieuwe voet  ');
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    expect((await result!)!.footer, 'Nieuwe voet');
  });

  testWidgets('MIAUW-velden blijven weg als de module uitstaat', (
    tester,
  ) async {
    await pumpDialog(tester, reveal: false);

    expect(labelledField('Gebruikte standaarden'), findsNothing);
    expect(labelledField('Gebruikte hulpmiddelen'), findsNothing);
    // De gewone metadata staat er wél: dit bewijst geen leeg dialoog.
    expect(labelledField('Titel'), findsOneWidget);
  });

  testWidgets('de actieve presentatievorm is direct zichtbaar', (tester) async {
    await pumpDialog(
      tester,
      reveal: false,
      deck: const Deck(
        title: 'Test',
        presentationTiming: PresentationTimingConfig.ignitePreset(),
      ),
    );

    final ignite = find.byKey(const ValueKey('presentation-format-ignite'));
    expect(find.text('Presentatievorm'), findsOneWidget);
    expect(find.text('20 × 15 seconden · 5:00'), findsOneWidget);
    expect(
      find.descendant(of: ignite, matching: find.byIcon(Icons.check_circle)),
      findsOneWidget,
    );
  });

  testWidgets('Ignite kiezen komt als preset in het resultaat', (tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('presentation-format-ignite')));
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    expect((await result!)!.presentationTiming.isIgnite, isTrue);
  });

  testWidgets('vrij presenteren schakelt een preset uit', (tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(
                    title: 'Test',
                    presentationTiming:
                        PresentationTimingConfig.pechaKuchaPreset(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('presentation-format-free')));
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    expect((await result!)!.presentationTiming.hasSettings, isFalse);
  });

  testWidgets('aangepaste brontiming blijft bij alleen opslaan behouden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const custom = PresentationTimingConfig(
      autoplay: true,
      slideDuration: Duration(seconds: 42),
      maxSlides: 12,
      manualAdvance: false,
    );

    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test', presentationTiming: custom),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Aangepaste timing'), findsOneWidget);
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final timing = (await result!)!.presentationTiming;
    expect(timing.slideDuration, const Duration(seconds: 42));
    expect(timing.maxSlides, 12);
    expect(timing.manualAdvance, isFalse);
  });

  testWidgets('MIAUW-velden verschijnen met de module aan', (tester) async {
    await pumpDialog(tester, reveal: true);

    expect(labelledField('Gebruikte standaarden'), findsOneWidget);
    expect(labelledField('Gebruikte hulpmiddelen'), findsOneWidget);
  });

  // Anders leest een deck dat de gegevens al draagt als dataverlies: de velden
  // zijn dan onvindbaar terwijl de inhoud wel meegaat bij opslaan.
  testWidgets('een deck met ingevulde gegevens toont ze ook zonder module', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      reveal: false,
      deck: const Deck(
        title: 'Test',
        standardsUsed: ['OWASP WSTG@4.2'],
        toolsUsed: [UsedTool(name: 'Burp Suite', version: '2026.4')],
      ),
    );

    expect(labelledField('Gebruikte standaarden'), findsOneWidget);
    expect(labelledField('Gebruikte hulpmiddelen'), findsOneWidget);
  });

  testWidgets('papierformaat kiezen komt als diaformaat in het resultaat', (
    tester,
  ) async {
    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Standaard: scherm 16:9, geen papierkeuze.
    expect(find.byKey(const ValueKey('slide-size-orientation')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('slide-size-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Papierformaat').last);
    await tester.pumpAndSettle();

    // Nu staat het ISO-raster er; de default is A4 liggend.
    expect(
      find.byKey(const ValueKey('slide-size-orientation')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('slide-size-orientation')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Staand').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Opslaan'));
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    expect((await result!)!.slideSize, PageSizeSpec.a4);
  });

  testWidgets('kostenmodus en groepstarief komen in het resultaat', (
    tester,
  ) async {
    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Standaard staat de kostenmodus uit en is er geen tariefveld.
    expect(find.byKey(const ValueKey('cost-rate')), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('cost-mode')));
    await tester.tap(find.byKey(const ValueKey('cost-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gewoon — alleen in het eindoverzicht').last);
    await tester.pumpAndSettle();

    // Groepsuurtarief €75 invoeren.
    await tester.ensureVisible(find.byKey(const ValueKey('cost-rate')));
    await tester.enterText(find.byKey(const ValueKey('cost-rate')), '75');

    await tester.ensureVisible(find.text('Opslaan'));
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final info = (await result!)!;
    expect(info.presentationCosts.mode, PresentationCostMode.normal);
    expect(info.presentationCosts.groupHourlyRateMinor, 7500);
    expect(info.presentationCosts.currencyCode, 'EUR');
  });

  testWidgets('double-clicking date fills in the current date', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: PresentationInfoDialog(deck: Deck(title: 'Test')),
          ),
        ),
      ),
    );

    final dateField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Datum',
    );
    final now = DateTime.now();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final expected =
        '${now.year}-${twoDigits(now.month)}-${twoDigits(now.day)}';

    // De dialoog groeide (diaformaat-keuze, #2433); het datumveld staat
    // onder de fold, dus eerst zichtbaar scrollen zoals een gebruiker doet.
    await tester.ensureVisible(dateField);
    await tester.pumpAndSettle();
    await tester.tap(dateField);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(dateField);
    await tester.pump(const Duration(milliseconds: 100));

    final field = tester.widget<TextField>(dateField);
    expect(field.controller!.text, expected);
  });

  testWidgets('the today button fills in the current date', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: PresentationInfoDialog(deck: Deck(title: 'Test')),
          ),
        ),
      ),
    );

    final now = DateTime.now();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final expected =
        '${now.year}-${twoDigits(now.month)}-${twoDigits(now.day)}';

    // De knop maakt de dubbelklik-functie zichtbaar (#1210): hij hangt in de
    // suffix van het datumveld en vult dezelfde datum in.
    final todayButton = tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            widget.icon is Icon &&
            (widget.icon as Icon).icon == Icons.today,
      ),
    );
    expect(todayButton.tooltip, isNotEmpty);

    // De knop rechtstreeks aanroepen in plaats van te tikken: het datumveld
    // draagt ook een onDoubleTap, en die recognizer houdt de arena open tot de
    // dubbelklik-timer afloopt, waardoor een gesimuleerde enkele tik in de
    // fake-async testomgeving de knopdruk niet betrouwbaar laat winnen. De
    // gesture-route naar dezelfde datum staat al in de dubbelklik-test hierboven.
    todayButton.onPressed!();
    await tester.pump();

    final dateField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Datum',
    );
    final field = tester.widget<TextField>(dateField);
    expect(field.controller!.text, expected);
  });

  testWidgets('stijlkeuzelijst sorteert op naam ongeacht hoofdletters', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'themeProfiles': jsonEncode([
        const ThemeProfile(name: 'Zulu').toJson(),
        const ThemeProfile(name: 'álfa').toJson(),
        const ThemeProfile(name: 'Bravo').toJson(),
      ]),
    });
    await pumpDialog(tester, reveal: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    final dropdown = tester.widget<DropdownButton<String>>(
      find.descendant(
        of: find.byType(StyleProfilePicker),
        matching: find.byType(DropdownButton<String>),
      ),
    );
    expect(dropdown.items!.map((item) => item.value), [
      'álfa',
      'Bravo',
      'Zulu',
    ]);
    expect(dropdown.value, 'Zulu');
  });

  testWidgets('gekozen stijlprofiel komt in het resultaat', (tester) async {
    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    // De settings-provider laadt async; wacht tot de profielen er zijn.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    // De dialoog scrollt; de profielkiezer staat onder de vouw zodra er velden
    // bijkomen. Eerst in beeld brengen, zoals een gebruiker ook zou doen —
    // anders opent het dropdown-menu buiten het testvenster.
    await tester.ensureVisible(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    // De menu-items worden in een overlay-route geschilderd waarvan de
    // geometrie niet overeenkomt met de RenderBox-center die de finder
    // berekent, dus tap() leidt een offset af die niet op het item hit-test.
    // De gesture-arena levert de tik toch correct af (zonder dit zou de
    // assertie hieronder falen: het standaardprofiel is 'LibreKAT', niet
    // 'Standaard'). warnIfMissed: false stilt de false-positive warning;
    // dezelfde aanpak gebruiken image_carousel_picker_actions_test en
    // slide_badge_gestures_test.
    await tester.tap(find.text('Standaard').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final info = await result!;
    expect(info, isNotNull);
    expect(info!.styleProfileName, 'Standaard');
  });

  testWidgets('play-only toggle komt in het resultaat', (tester) async {
    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    // Scroll de schakelaar in beeld en zet 'Alleen afspelen' aan.
    await tester.scrollUntilVisible(
      find.text('Alleen afspelen (vergrendeld)'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Alleen afspelen (vergrendeld)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final info = await result!;
    expect(info, isNotNull);
    expect(info!.playOnly, isTrue);
  });

  testWidgets(
    "'Alleen afspelen' zet de tijden-overzichtschakelaar buiten werking",
    (tester) async {
      // Een schakelaar die aan lijkt te staan maar niets doet, is erger dan
      // geen schakelaar: bij een vergrendeld deck verschijnt het overzicht
      // hoe dan ook niet.
      await pumpDialog(
        tester,
        reveal: false,
        deck: const Deck(title: 'Test', showRehearsalSummary: true),
      );

      SwitchListTile summarySwitch() => tester.widget<SwitchListTile>(
        find.ancestor(
          of: find.text('Tijden-overzicht tonen na afloop'),
          matching: find.byType(SwitchListTile),
        ),
      );

      expect(summarySwitch().value, isTrue);
      expect(summarySwitch().onChanged, isNotNull);

      await tester.scrollUntilVisible(
        find.text('Alleen afspelen (vergrendeld)'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Alleen afspelen (vergrendeld)'));
      await tester.pumpAndSettle();

      expect(summarySwitch().value, isFalse);
      expect(summarySwitch().onChanged, isNull);
      expect(
        find.textContaining('deze schakelaar doet dan niets'),
        findsOneWidget,
      );
    },
  );

  testWidgets('120 min-preset komt in seconden in het resultaat', (
    tester,
  ) async {
    // Een ruim venster zodat de hele dropdown-lijst (incl. de laatste items)
    // in beeld rendert en aantikbaar is.
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('120 min').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final info = await result!;
    expect(info, isNotNull);
    expect(info!.presentationTargetSeconds, 7200);
  });

  testWidgets('aangepaste doeltijd komt in seconden in het resultaat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => result = PresentationInfoDialog.show(
                  context,
                  const Deck(title: 'Test'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    // Kies de custom-optie en vul een eigen tijd in minuten in.
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aangepast…').last);
    await tester.pumpAndSettle();

    final customField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Aangepaste tijd',
    );
    expect(customField, findsOneWidget);
    await tester.enterText(customField, '100');
    await tester.pump();

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final info = await result!;
    expect(info, isNotNull);
    expect(info!.presentationTargetSeconds, 100 * 60);
  });

  // #3143: de stijlkeuze wijzigt alleen de standaard. Het dialoog toont daarom
  // hoeveel dia's onder een eigen stijlmarkering lopen, en biedt de optie om
  // de markeringen mee te wissen.
  Deck markedDeck() => Deck(
    title: 'Test',
    slides: [
      Slide.create(SlideType.title).copyWith(styleName: 'Donker'),
      Slide.create(SlideType.bullets),
      Slide.create(SlideType.bullets).copyWith(styleName: 'deck'),
      Slide.create(SlideType.bullets),
    ],
  );

  testWidgets('toont hoeveel dia\'s een afwijkende stijl behouden', (
    tester,
  ) async {
    await pumpDialog(tester, reveal: false, deck: markedDeck());

    // Twee dia's lopen onder 'Donker' (de wissel erft door), de 'deck'-
    // markering en de dia erna volgen de standaard.
    expect(
      find.text('2 van de 4 dia\'s houden een afwijkende stijl.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('style-apply-to-all-slides')),
      findsOneWidget,
    );
  });

  testWidgets('zonder markeringen blijft de optie weg', (tester) async {
    await pumpDialog(tester, reveal: false, deck: const Deck(title: 'Test'));

    expect(
      find.byKey(const ValueKey('style-apply-to-all-slides')),
      findsNothing,
    );
    // De duiding dat dit alleen de standaard wijzigt staat er wél.
    expect(
      find.textContaining('dia\'s met een eigen stijlwissel behouden die'),
      findsOneWidget,
    );
  });

  testWidgets("'Toepassen op alle dia's' komt in het resultaat", (
    tester,
  ) async {
    Future<PresentationInfo?>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () =>
                    result = PresentationInfoDialog.show(context, markedDeck()),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('style-apply-to-all-slides')),
    );
    await tester.tap(find.byKey(const ValueKey('style-apply-to-all-slides')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Opslaan'));
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final info = await result!;
    expect(info, isNotNull);
    expect(info!.applyStyleToAllSlides, isTrue);
  });
}
