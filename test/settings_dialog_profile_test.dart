import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart' show SlideType;
import 'package:ocideck/theme/app_theme.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/state/transcription_provider.dart';
import 'package:ocideck/widgets/dialogs/settings/chrome_font_size_slider.dart';
import 'package:ocideck/widgets/dialogs/settings_dialog.dart';
import 'package:ocideck/widgets/document_page_chrome.dart';
import 'package:ocideck/widgets/reader/document_markdown_view.dart';
import 'package:ocideck/widgets/slides/inline_markdown.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';
import 'package:ocideck/widgets/theme_profile_logo.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';
import 'support/temp_dir.dart';

/// Dekking voor `settings_dialog_profile.dart` — de stijlprofiel-kiezer en
/// de actieknoppen (nieuw, standaard laden, exporteren, importeren,
/// verwijderen). De smoke-test opent het dialoog en wandelt door de tabbladen,
/// maar interageert niet met de profiel-kiezer.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> openAppearanceTab(
    WidgetTester tester, {
    Size surfaceSize = const Size(1500, 1100),
    Map<String, Object> prefs = const {},
    bool openDocumentStyles = false,
    void Function(ProviderContainer)? beforeOpen,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = surfaceSize;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        // Het instellingendialoog bouwt ook de transcriptiestatus op. De
        // profieltests hebben geen audiobronnen van de testhost nodig.
        overrides: [captureSourcesProvider.overrideWithValue(const {})],
        child: MaterialApp(
          home: Scaffold(
            // De watch triggert _load vóór de tik op 'open': het dialoog
            // leest zijn werkkopie eenmalig uit de provider in initState, en
            // zonder watch zou die uit de nog ongeladen beginstaat komen.
            body: Consumer(
              builder: (context, ref, _) {
                ref.watch(settingsProvider);
                return ElevatedButton(
                  onPressed: () => SettingsDialog.show(
                    context,
                    initialSection: SettingsSection.presentation,
                    openDocumentStyles: openDocumentStyles,
                  ),
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    beforeOpen?.call(container);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    return container;
  }

  /// De stijlbouwer opent op het algemene vlak — daar staat wat beide vlakken
  /// delen. Wie het documentvlak wil toetsen, moet er dus eerst heen.
  Future<void> openSurface(WidgetTester tester, String surface) async {
    final selector = find.byKey(Key('style-surface-$surface'));
    await tester.ensureVisible(selector);
    await tester.tap(selector);
    await tester.pumpAndSettle();
  }

  Future<void> pickProfile(WidgetTester tester, String name) async {
    final picker = find.byKey(const Key('style-profile-picker'));
    await tester.ensureVisible(picker);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    final option = find.byKey(Key('style-profile-$name')).last;
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).hitTestable().last);
    await tester.pumpAndSettle();
  }

  Future<void> newStyle(WidgetTester tester, {bool copy = false}) async {
    final create = find.byKey(const Key('style-profile-create'));
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        Key(
          copy ? 'style-profile-create-copy' : 'style-profile-create-standard',
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Finder> openStyleAction(WidgetTester tester, String label) async {
    final actions = find.byKey(const Key('style-profile-actions'));
    await tester.ensureVisible(actions);
    await tester.tap(actions);
    await tester.pumpAndSettle();
    return find.text(label).last;
  }

  Future<bool> deleteEnabled(WidgetTester tester) async {
    final option = await openStyleAction(tester, 'Profiel verwijderen');
    final entry = tester.widget<PopupMenuItem<Object?>>(
      find
          .ancestor(
            of: option,
            matching: find.byWidgetPredicate(
              (widget) => widget is PopupMenuItem<Object?>,
            ),
          )
          .first,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    return entry.enabled;
  }

  testWidgets('één keuzelijst sorteert eigen en ingebouwde profielen samen', (
    tester,
  ) async {
    const prefix = 'style-profile-';
    const expected = [
      'alfa',
      'Bravo',
      'LibreKAT',
      'Rijkshuisstijl',
      'Security',
      'Standaard',
      'Vigilis',
      'Zulu',
    ];
    final container = await openAppearanceTab(
      tester,
      prefs: {
        'themeProfiles': jsonEncode([
          const ThemeProfile(name: 'Zulu').toJson(),
          const ThemeProfile(name: 'alfa').toJson(),
          const ThemeProfile(name: 'Bravo').toJson(),
        ]),
      },
    );
    addTearDown(container.dispose);

    final picker = find.byKey(const Key('style-profile-picker'));
    expect(picker, findsOneWidget);
    final menu = tester.widget<DropdownButton<String>>(picker);
    expect(menu.items!.map((item) => item.key), [
      for (final name in expected) Key('$prefix$name'),
    ]);
    expect(menu.items!.map((item) => item.value), expected);
  });

  testWidgets(
    'bestaande installatie kan het profiel met middenlogo activeren',
    (tester) async {
      final container = await openAppearanceTab(
        tester,
        prefs: {
          'themeProfiles': jsonEncode([
            const ThemeProfile(name: 'Eigen huisstijl').toJson(),
          ]),
          'selectedThemeProfileName': 'Eigen huisstijl',
        },
      );
      addTearDown(container.dispose);

      await pickProfile(tester, 'Rijkshuisstijl');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
      await tester.pumpAndSettle();

      final settings = container.read(settingsProvider);
      expect(settings.themeProfile.name, 'Rijkshuisstijl');
      expect(settings.themeProfiles.map((profile) => profile.name), [
        'Eigen huisstijl',
        'Rijkshuisstijl',
      ]);
      expect(settings.themeProfile.logoPosition, 'top-center');
      expect(settings.themeProfile.documentLogoPosition, 'top-center');
      expect(settings.themeProfile.slideRoundedPanel, isTrue);
    },
  );

  testWidgets('een eigen profiel kan middenlogo en diaomranding instellen', (
    tester,
  ) async {
    const custom = ThemeProfile(
      name: 'Eigen huisstijl',
      accentColor: '#572576',
    );
    final container = await openAppearanceTab(
      tester,
      prefs: {
        'themeProfiles': jsonEncode([custom.toJson()]),
        'selectedThemeProfileName': custom.name,
      },
    );
    addTearDown(container.dispose);

    Future<void> centerLogo(String key) async {
      final position = find.byKey(Key(key));
      await tester.ensureVisible(position);
      await tester.tap(position);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Middenboven').last);
      await tester.pumpAndSettle();
    }

    await openSurface(tester, 'presentation');
    await centerLogo('style-logo-position');
    final anchor = find.byKey(const Key('style-logo-anchor-Eigen huisstijl'));
    await tester.ensureVisible(anchor);
    await tester.enterText(anchor, '25,636');
    await tester.pumpAndSettle();
    for (final key in [
      'style-logo-cover-closing-only',
      'style-rounded-slide-panel',
    ]) {
      final option = find.byKey(Key(key));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
    }

    await openSurface(tester, 'document');
    await centerLogo('document-logo-position');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
    await tester.pumpAndSettle();

    final profile = container.read(settingsProvider).themeProfile;
    expect(profile.name, custom.name);
    expect(profile.accentColor, custom.accentColor);
    expect(profile.logoPosition, 'top-center');
    expect(profile.slideLogoAnchorX, closeTo(0.25636, 0.000001));
    expect(profile.documentLogoPosition, 'top-center');
    expect(profile.slideLogoCoverAndClosingOnly, isTrue);
    expect(profile.slideRoundedPanel, isTrue);
  });

  for (final position in ['top-center', 'bottom-center']) {
    testWidgets('beide logokiezers openen met opgeslagen $position', (
      tester,
    ) async {
      final container = await openAppearanceTab(
        tester,
        prefs: {
          'themeProfiles': jsonEncode([
            {
              'name': 'Opgeslagen stijl',
              'logoPosition': position,
              'documentLogoPosition': position,
            },
          ]),
          'selectedThemeProfileName': 'Opgeslagen stijl',
        },
      );
      addTearDown(container.dispose);

      for (final (surface, key, fallback) in [
        ('presentation', 'style-logo-position', 'bottom-right'),
        ('document', 'document-logo-position', 'top-right'),
      ]) {
        await openSurface(tester, surface);
        final field = tester.widget<DropdownButtonFormField<String>>(
          find.byKey(Key(key)),
        );
        expect(
          field.initialValue,
          position == 'top-center' ? position : fallback,
        );
      }
    });
  }

  testWidgets('het tekstveld bijt de profielnaam bij', (tester) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    // Typ een nieuwe naam in het tekstveld.
    await tester.enterText(
      find.byKey(const Key('style-profile-name')),
      'Mijn profiel',
    );
    await tester.pump();

    // De naam is nu in het veld zichtbaar.
    expect(find.text('Mijn profiel'), findsOneWidget);
  });

  testWidgets('"Standaardprofiel laden" zet het profiel terug', (tester) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await tester.tap(await openStyleAction(tester, 'Standaardprofiel laden'));
    await tester.pumpAndSettle();

    // Het profiel is teruggezet — geen crash, dialoog staat nog.
    expect(find.byType(SettingsDialog), findsOneWidget);
  });

  testWidgets('"Nieuw profiel" maakt pas bij Opslaan een profiel aan (#2648)', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    final before = container.read(settingsProvider).themeProfiles.length;
    await newStyle(tester);
    await tester.pumpAndSettle();
    // Aanmaken zit in de werkkopie. De lijst in de instellingen groeit pas
    // bij Opslaan, zodat Annuleren het nieuwe profiel weer laat vallen (#2648).
    expect(container.read(settingsProvider).themeProfiles.length, before);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
    await tester.pumpAndSettle();

    expect(
      container.read(settingsProvider).themeProfiles.length,
      greaterThan(before),
    );
  });

  testWidgets('"Profiel verwijderen" is ingeschakeld bij meerdere profielen', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    // Maak een tweede profiel aan zodat de verwijderknop actief is.
    await newStyle(tester);
    await tester.pumpAndSettle();

    expect(await deleteEnabled(tester), isTrue);
  });

  testWidgets('een gewiste stijl keert niet terug via een open presentatie', (
    tester,
  ) async {
    const removed = ThemeProfile(name: '191126 Introslides');
    const active = ThemeProfile(name: 'RET');
    final container = await openAppearanceTab(
      tester,
      prefs: {
        'themeProfiles': jsonEncode([
          ThemeProfile.libreKat.toJson(),
          removed.toJson(),
          active.toJson(),
        ]),
        'selectedThemeProfileName': active.name,
        'documentDefaultStyle': removed.name,
        'documentStyleEnforced': true,
      },
      beforeOpen: (container) {
        container
            .read(tabsProvider.notifier)
            .newDeckInNewTab('Open presentatie');
        container
            .read(tabsProvider)
            .current!
            .deckNotifier
            .updateThemeProfile(removed);
      },
    );
    addTearDown(container.dispose);

    final picker = find.byKey(const Key('style-profile-picker'));
    DropdownButton<String> dropdown() => tester.widget(picker);
    final save = find.widgetWithText(ElevatedButton, 'Opslaan');
    final prefs = await SharedPreferences.getInstance();

    expect(dropdown().value, removed.name);
    await tester.tap(await openStyleAction(tester, 'Profiel verwijderen'));
    await tester.pumpAndSettle();
    expect(dropdown().value, active.name);
    expect(
      dropdown().items!.map((item) => item.value),
      isNot(contains(removed.name)),
    );

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(prefs.getString('themeProfiles'), isNot(contains(removed.name)));
    expect(prefs.getString('selectedThemeProfileName'), active.name);
    expect(prefs.getString('documentDefaultStyle'), isNull);
    expect(prefs.getBool('documentStyleEnforced'), isFalse);
    expect(
      container
          .read(tabsProvider)
          .current!
          .deckNotifier
          .currentState
          .deck!
          .themeProfile
          .name,
      removed.name,
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      dropdown().items!.map((item) => item.value),
      isNot(contains(removed.name)),
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(prefs.getString('themeProfiles'), isNot(contains(removed.name)));
  });

  // #2662: met één eigen profiel was de knop klikbaar omdat hij op de
  // zichtbare lijst (opgeslagen + ingebouwde) keek, terwijl _deleteProfile op
  // de werkkopie weigert. Een klikbare knop die niets doet is erger dan een
  // uitgeschakelde.
  testWidgets(
    '"Profiel verwijderen" is uit bij één eigen profiel of een ingebouwd profiel',
    (tester) async {
      // Eén opgeslagen profiel; de ingebouwde vullen de zichtbare lijst aan.
      final container = await openAppearanceTab(
        tester,
        prefs: {
          'themeProfiles': jsonEncode([
            const ThemeProfile(name: 'Eigen huisstijl').toJson(),
          ]),
          'selectedThemeProfileName': 'Eigen huisstijl',
        },
      );
      addTearDown(container.dispose);

      expect(await deleteEnabled(tester), isFalse);

      await newStyle(tester);
      expect(await deleteEnabled(tester), isTrue);

      await pickProfile(tester, 'Vigilis');
      expect(await deleteEnabled(tester), isFalse);
    },
  );

  testWidgets('Vigilis-profiel kleurt de documentpreview direct', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await pickProfile(tester, 'Vigilis');
    await openSurface(tester, 'document');

    final rule = tester.widget<Container>(
      find.byKey(const Key('document-style-accent-rule')),
    );
    final decorationColor = rule.color;
    expect(
      decorationColor,
      AppTheme.parseHexColor(ThemeProfile.vigilis.accentColor),
    );
    expect(find.byKey(const Key('document-style-preview')), findsOneWidget);
  });

  testWidgets('een nieuwe stijl heeft een expliciete basis en focust Naam', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);
    final name = find.byKey(const Key('style-profile-name'));
    final picker = find.byKey(const Key('style-profile-picker'));
    await pickProfile(tester, 'Vigilis');
    await newStyle(tester, copy: true);
    final field = tester.widget<TextField>(name);
    expect(field.focusNode!.hasFocus, isTrue);
    expect(
      field.controller!.selection.extentOffset,
      field.controller!.text.length,
    );
    await openSurface(tester, 'document');
    final content = find.descendant(
      of: find.byKey(const Key('document-style-preview')),
      matching: find.byType(DocumentMarkdownView),
    );
    expect(
      tester.widget<DocumentMarkdownView>(content).themeProfile!.accentColor,
      ThemeProfile.vigilis.accentColor,
    );
    await newStyle(tester);
    expect(
      tester.widget<DocumentMarkdownView>(content).themeProfile!.accentColor,
      const ThemeProfile().accentColor,
    );
    expect(
      tester.widget<DropdownButton<String>>(picker).value,
      isNot('Vigilis'),
    );
  });

  testWidgets('hetzelfde profiel kiezen na hernoemen behoudt de invoer', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);
    await pickProfile(tester, 'Vigilis');
    final field = find.byKey(const Key('style-profile-name'));
    await tester.enterText(field, 'Mijn Vigilis');
    await pickProfile(tester, 'Vigilis');
    expect(tester.takeException(), isNull);
    expect(tester.widget<TextField>(field).controller!.text, 'Mijn Vigilis');
  });

  testWidgets('elk vlak heeft zijn eigen voorvertoning', (tester) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    // Het algemene vlak staat voorop: dat is wat beide vlakken delen.
    expect(find.byKey(const Key('general-style-preview')), findsOneWidget);
    expect(find.byKey(const Key('document-style-preview')), findsNothing);
    expect(find.byKey(const Key('presentation-style-preview')), findsNothing);
    expect(find.text('Geldt voor documenten en presentaties'), findsOneWidget);

    await openSurface(tester, 'document');
    expect(find.byKey(const Key('document-style-preview')), findsOneWidget);
    expect(find.byKey(const Key('general-style-preview')), findsNothing);
    expect(find.text('Alleen voor documenten'), findsOneWidget);

    await openSurface(tester, 'presentation');
    expect(find.byKey(const Key('presentation-style-preview')), findsOneWidget);
    expect(find.byKey(const Key('document-style-preview')), findsNothing);
    expect(find.text('Alleen voor presentaties'), findsOneWidget);
  });

  testWidgets('het presentatievoorbeeld toont titeldia, sectie en slotdia', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);
    await openSurface(tester, 'presentation');
    final selector = find.byKey(const Key('style-slide-preview-type'));
    final preview = find.byKey(const Key('presentation-style-preview'));

    for (final (label, type) in [
      ('Titeldia', SlideType.title),
      ('Sectie', SlideType.section),
      ('Laatste slide', SlideType.freeMarkdown),
    ]) {
      await tester.tap(selector);
      await tester.pumpAndSettle();
      final option = find.text(label).hitTestable().last;
      await tester.tap(option);
      await tester.pumpAndSettle();
      final slide = tester.widget<SlidePreviewWidget>(
        find.descendant(of: preview, matching: find.byType(SlidePreviewWidget)),
      );
      expect(slide.slide.type, type);
    }
  });

  // De scheiding zelf: geen veld staat op twee vlakken, en geen vlak draagt een
  // veld van een ander. Dit is de test die terugvalt op het oude gedrag betrapt
  // — daar stonden de basiskleuren én in het document- én in het
  // presentatievlak, met een schakelaar die moest uitleggen wat waar gold.
  testWidgets('elk stijlveld staat op precies één vlak', (tester) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    // Algemeen: lettertype, basiskleuren, checklist, tabel, broncode, severity
    // én het logo — dat deelt het document immers mee tenzij je afwijkt.
    expect(find.text('Opsommingsteken'), findsOneWidget);
    expect(find.text('Tabelstijl'), findsOneWidget);
    expect(find.text('Syntaxkleuring'), findsOneWidget);
    expect(find.byKey(const Key('style-logo-preview')), findsOneWidget);
    expect(find.byKey(const Key('style-logo-paste')), findsOneWidget);
    // …en niets dat maar op één vlak bestaat.
    expect(find.textContaining('Titelachtergrond'), findsNothing);
    expect(find.text('Activatieduur'), findsNothing);
    expect(find.byKey(const Key('document-logo-shared')), findsNothing);
    expect(find.byKey(const Key('document-body-font-size')), findsNothing);
    expect(find.byKey(const Key('style-logo-position')), findsNothing);

    await openSurface(tester, 'document');
    expect(find.byKey(const Key('document-logo-shared')), findsOneWidget);
    expect(find.byKey(const Key('document-body-font-size')), findsOneWidget);
    expect(find.text('Opsommingsteken'), findsNothing);
    expect(find.textContaining('Titelachtergrond'), findsNothing);
    expect(find.text('Activatieduur'), findsNothing);
    expect(find.byKey(const Key('style-logo-preview')), findsNothing);

    await openSurface(tester, 'presentation');
    expect(find.textContaining('Titelachtergrond'), findsOneWidget);
    expect(find.text('Activatieduur'), findsOneWidget);
    // Alleen wat écht slide-only is blijft: de positie van het logo op de dia.
    expect(find.byKey(const Key('style-logo-position')), findsOneWidget);
    expect(find.text('Opsommingsteken'), findsNothing);
    expect(find.byKey(const Key('document-logo-shared')), findsNothing);
    expect(find.byKey(const Key('style-logo-preview')), findsNothing);
  });

  // Een sprong vanuit het kwaliteitspaneel wijst een kleurveld aan, en dat
  // anker hangt in de boom van één vlak. Landt de sprong op het verkeerde vlak,
  // dan staat de instelling er niet en gebeurt er zichtbaar niets — precies de
  // stille fout die de driedeling kan introduceren.
  //
  // Twee losse tests en niet twee sprongen in één: een tweede `pumpWidget`
  // ruimt het openstaande dialoog niet op, en dan toetst de tweede sprong het
  // venster van de eerste.
  Future<void> openWithField(WidgetTester tester, String field) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SettingsDialog.show(
                  context,
                  initialSection: SettingsSection.presentation,
                  highlightThemeField: field,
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
  }

  testWidgets('een sprong naar een diakleur opent het presentatievlak', (
    tester,
  ) async {
    await openWithField(tester, 'titleTextColor');
    expect(find.byKey(const Key('presentation-style-editor')), findsOneWidget);
    // De oplichting dooft na drie seconden; laat die timer aflopen.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('een sprong naar een gedeelde kleur opent het algemene vlak', (
    tester,
  ) async {
    await openWithField(tester, 'textColor');
    expect(find.byKey(const Key('general-style-editor')), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('een sprong naar de documentkop opent het documentvlak', (
    tester,
  ) async {
    await openWithField(tester, 'documentHeadingColor');
    expect(find.byKey(const Key('document-style-editor')), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('een sprong naar de bandtekst opent het documentvlak', (
    tester,
  ) async {
    await openWithField(tester, 'documentBandTextColor');
    expect(find.byKey(const Key('document-style-editor')), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('een sprong naar de bandachtergrond opent het documentvlak', (
    tester,
  ) async {
    await openWithField(tester, 'documentBandBackgroundColor');
    expect(find.byKey(const Key('document-style-editor')), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  // Het logo geldt voor document én presentatie, dus de kiezer staat op het
  // algemene vlak — niet op het presentatievlak waar hij eerst stond (#3003).
  testWidgets('het gekozen logo staat naast de logokiezer', (tester) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await pickProfile(tester, 'Vigilis');

    expect(find.byKey(const Key('style-logo-preview')), findsOneWidget);
  });

  // Naast "Kiezen" moet "Plakken" een logo rechtstreeks van het klembord
  // overnemen en hetzelfde traject volgen als een geïmporteerd logo: een
  // duurzaam bestand onder style_logos, geen tijdelijk pad (#3003).
  testWidgets('logo plakken zet het klembordbeeld in het profiel', (
    tester,
  ) async {
    final support = Directory.systemTemp.createTempSync('style_logo_paste');
    addTearDown(() => deleteTempDir(support));
    final previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _StyleLogoPaths(support.path);
    addTearDown(() => PathProviderPlatform.instance = previousPaths);

    const pasteboard = MethodChannel('pasteboard');
    final logoBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGNgYAAAAAMAASsJTYQAAAAASUVORK5CYII=',
    );
    // pasteboard retourneert op Windows een tijdelijk bestand dat de Dart-
    // laag leest en verwijdert; de overige desktopplugins leveren de bytes.
    final clipboardImage = File(p.join(support.path, 'clipboard-logo.png'));
    if (Platform.isWindows) clipboardImage.writeAsBytesSync(logoBytes);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pasteboard,
      (call) async => call.method == 'image'
          ? (Platform.isWindows ? clipboardImage.path : logoBytes)
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pasteboard,
        null,
      ),
    );

    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await tester.ensureVisible(find.byKey(const Key('style-logo-paste')));
    await tester.tap(find.byKey(const Key('style-logo-paste')));
    // De schrijfactie is echte schijf-IO (writeBytesAtomic legt eerst een
    // .tmp neer): wachten op de uitkomst in de boom — het materialiseerde
    // pad in de pad-box — en niet op een klokgok of een tussenstadium.
    await pumpUntil(
      tester,
      () => find.textContaining('style_logos').evaluate().isNotEmpty,
      reason: 'het geplakte logo werd niet in de pad-box getoond',
    );

    final logos = Directory(p.join(support.path, 'style_logos')).listSync();
    expect(logos, hasLength(1));
    expect(File(logos.single.path).readAsBytesSync(), logoBytes);
    if (Platform.isWindows) expect(clipboardImage.existsSync(), isFalse);
    expect(find.textContaining('style_logos'), findsOneWidget);
  });

  testWidgets('document deelt standaard het presentatielogo en kan afwijken', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await pickProfile(tester, 'Vigilis');
    await openSurface(tester, 'document');

    final shared = tester.widget<SwitchListTile>(
      find.byKey(const Key('document-logo-shared')),
    );
    expect(shared.value, isTrue);
    expect(find.byKey(const Key('document-logo-preview')), findsNothing);
    expect(find.byKey(const Key('document-header-text')), findsOneWidget);
    expect(find.byType(DocumentChromeBand), findsWidgets);
    expect(find.text('Bestuurlijk rapport'), findsWidgets);
    expect(find.byKey(const Key('document-footer-text')), findsOneWidget);
    expect(find.byKey(const Key('document-page-number')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('document-logo-shared')));
    await tester.tap(find.byKey(const Key('document-logo-shared')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('document-logo-preview')), findsOneWidget);
  });

  // Een blad heeft een vaste lettermaat en een dia niet, dus de schuif hoort
  // op het documentvlak — en hij moet het profiel werkelijk verzetten, niet
  // alleen bewegen.
  testWidgets('de basislettergrootte staat op het documentvlak en werkt', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await openSurface(tester, 'document');
    final slider = find.byKey(const Key('document-body-font-size'));
    expect(tester.widget<Slider>(slider).value, kDocumentDefaultBodyFontSize);

    // Rechts op de baan tikken: de waarde springt naar die plek. Slepen werkt
    // hier niet — de schuif zit in een scrollbaar paneel en de sleep belandt
    // bij de rol in plaats van bij de knop.
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final track = tester.getRect(slider);
    await tester.tapAt(Offset(track.right - 12, track.center.dy));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Slider>(slider).value,
      greaterThan(kDocumentDefaultBodyFontSize),
    );
    expect(find.textContaining('Basislettergrootte:'), findsOneWidget);
  });

  testWidgets('schuifbanen van documentkop en -voet zijn uitgelijnd', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 780,
            child: ChromeFontSizeSliders(
              profile: const ThemeProfile(
                documentHeaderFontSize: 12,
                documentFooterFontSize: 12,
              ),
              document: true,
              onProfileChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    final header = find.byKey(const Key('document-header-font-size'));
    final footer = find.byKey(const Key('document-footer-font-size'));
    expect(tester.getRect(header).left, tester.getRect(footer).left);
    expect(tester.getRect(header).right, tester.getRect(footer).right);
  });

  testWidgets('documentstijl opent direct en bewaart de kop- en voetmaat', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester, openDocumentStyles: true);
    addTearDown(container.dispose);

    expect(find.text('Stijlen'), findsWidgets);
    await pickProfile(tester, 'Vigilis');
    await tester.pumpAndSettle();
    final header = find.byKey(const Key('document-header-font-size'));
    final footer = find.byKey(const Key('document-footer-font-size'));
    expect(tester.widget<Slider>(header).value, kDocumentChromeScreenDefaultPt);

    tester.widget<Slider>(header).onChanged!(16);
    await tester.pumpAndSettle();
    tester.widget<Slider>(footer).onChanged!(12.5);
    await tester.pumpAndSettle();

    final heading = tester.widget<InlineMarkdownText>(
      find.byKey(const Key('document-header-text')),
    );
    expect(heading.style.fontSize, 16);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
    await tester.pumpAndSettle();

    final saved = container
        .read(settingsProvider)
        .themeProfiles
        .singleWhere((profile) => profile.name == 'Vigilis');
    final restored = ThemeProfile.fromJson(saved.toJson());
    expect(restored.documentHeaderFontSize, 16);
    expect(restored.documentFooterFontSize, 12.5);
    expect(restored.headerFontSize, kSlideChromeFontSizeDefault);
  });

  testWidgets('document biedt koptekst, voettekst en paginanummers aan', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);

    await openSurface(tester, 'document');

    expect(find.byKey(const Key('document-header-LibreKAT')), findsOneWidget);
    expect(find.byKey(const Key('document-footer-LibreKAT')), findsOneWidget);
    expect(find.byKey(const Key('document-page-numbers')), findsOneWidget);
    expect(find.byKey(const Key('document-band-text-color')), findsOneWidget);
    expect(
      find.byKey(const Key('document-band-background-color')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('document-logo-position')), findsOneWidget);
    expect(
      find.byKey(const Key('document-logo-size-LibreKAT')),
      findsOneWidget,
    );

    final header = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('document-header-LibreKAT')),
        matching: find.byType(TextField),
      ),
    );
    final footer = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('document-footer-LibreKAT')),
        matching: find.byType(TextField),
      ),
    );
    expect(header.maxLines, greaterThan(1));
    expect(footer.maxLines, greaterThan(1));
  });

  testWidgets(
    'meerregelige Markdown en documentlogomaat verversen de preview',
    (tester) async {
      final container = await openAppearanceTab(tester);
      addTearDown(container.dispose);

      await openSurface(tester, 'document');

      final header = find.byKey(const Key('document-header-LibreKAT'));
      await tester.enterText(header, '**Vertrouwelijk**\nTweede regel');
      await tester.pump();
      expect(find.text('Vertrouwelijk\nTweede regel'), findsOneWidget);

      final size = find.byKey(const Key('document-logo-size-LibreKAT'));
      await tester.enterText(size, '240');
      await tester.pump();
      final chrome = tester
          .widgetList<DocumentChromeBand>(find.byType(DocumentChromeBand))
          .first;
      expect(chrome.profile.effectiveDocumentLogoSize, 240);
    },
  );

  testWidgets('documentband gebruikt eigen tekst- en achtergrondkleur', (
    tester,
  ) async {
    const profile = ThemeProfile(
      documentHeaderText: 'Kop',
      documentBandTextColor: '#F8FAFC',
      documentBandBackgroundColor: '#172033',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DocumentChromeBand(profile: profile, header: true),
        ),
      ),
    );

    final text = tester.widget<InlineMarkdownText>(
      find.byKey(const Key('document-header-text')),
    );
    expect(text.style.color, const Color(0xFFF8FAFC));
    final band = tester.widget<ColoredBox>(
      find.byKey(const Key('document-header-band')),
    );
    expect(band.color, const Color(0xFF172033));
  });

  testWidgets('een gekozen lokaal logo wordt als afbeelding getoond', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('style_logo_preview');
    // Windows houdt een net ingelezen bestand nog even vast (errno 32); de
    // hulp probeert het daar een paar keer opnieuw en geeft daarna stil op —
    // een achtergebleven map in systemTemp is onschadelijk, een gooiende
    // tearDown maakt een geslaagde test rood.
    addTearDown(() => deleteTempDir(temp));
    final logo = File('${temp.path}/logo.png')
      ..writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGNgYAAAAAMAASsJTYQAAAAASUVORK5CYII=',
        ),
      );

    await tester.pumpWidget(
      MaterialApp(
        home: ThemeProfileLogo(
          profile: const ThemeProfile().copyWith(logoPath: logo.path),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
  });

  testWidgets('op brede schermen blijft het voorbeeld bij scrollen staan', (
    tester,
  ) async {
    final container = await openAppearanceTab(tester);
    addTearDown(container.dispose);
    final editor = find.byKey(const Key('general-style-editor'));
    final preview = find.byKey(const Key('general-style-preview'));
    final before = tester.getTopLeft(preview);
    expect(before.dx, greaterThan(tester.getTopLeft(editor).dx));

    final menu = find.byKey(const Key('style-section-menu'));
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Broncode').last);
    await tester.pumpAndSettle();
    expect(find.text('Syntaxkleuring').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(preview), before);
  });

  testWidgets(
    'op een smal scherm wisselen voorbeeld en formulier op dezelfde plek',
    (tester) async {
      final container = await openAppearanceTab(
        tester,
        surfaceSize: const Size(390, 780),
      );
      addTearDown(container.dispose);
      final toggle = find.byKey(const Key('style-preview-toggle'));
      expect(toggle.hitTestable(), findsOneWidget);
      expect(
        find.byKey(const Key('style-profile-picker')).hitTestable(),
        findsOneWidget,
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('general-style-preview')), findsOneWidget);
      expect(
        find.byKey(const Key('style-profile-picker')).hitTestable(),
        findsNothing,
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('style-profile-picker')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class _StyleLogoPaths extends PathProviderPlatform {
  _StyleLogoPaths(this.supportPath);

  final String supportPath;

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}
