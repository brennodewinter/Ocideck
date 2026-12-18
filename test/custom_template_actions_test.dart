import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/library_folder.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/models/storage_connection.dart';
import 'package:ocideck/services/custom_template_library.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/widgets/shell/custom_template_actions.dart';
import 'package:path/path.dart' as p;
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'support/pump_until.dart';

/// "Bewaar als sjabloon" kopieert het open bestand pas na de dialoog, en een
/// onleesbaar sjabloon krijgt de reden te zien in plaats van een leeg deck.
void main() {
  late Directory root;

  setUp(() async {
    AppLocalizations.setActiveLanguageCode('nl');
    root = await Directory.systemTemp.createTemp('ocideck-template-actions');
    SharedPreferences.setMockInitialValues({
      'storageConnections': StorageConnection.encodeList([
        LocalConnection(id: 'w', name: 'Werk', path: root.path),
      ]),
    });
  });

  tearDown(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  test('elke fout zegt wat er mis is en wat de gebruiker kan doen', () {
    final l10n = AppLocalizations.active;
    expect(
      customTemplateProblemText(l10n, CustomTemplateProblem.unreadable),
      contains('gelezen'),
    );
    expect(
      customTemplateProblemText(l10n, CustomTemplateProblem.notText),
      contains('UTF-8'),
    );
    expect(
      customTemplateProblemText(l10n, CustomTemplateProblem.tooLarge),
      contains('kleiner'),
    );
    expect(
      customTemplateProblemText(l10n, CustomTemplateProblem.empty),
      contains('leeg'),
    );
    expect(
      customTemplateProblemText(l10n, CustomTemplateProblem.noSlides),
      contains('marp: true'),
    );
    expect(
      customTemplateLoadError(
        l10n,
        const CustomTemplateException(CustomTemplateProblem.empty),
      ),
      contains('Kon het sjabloon niet laden'),
    );
  });

  testWidgets('een leesbaar sjabloon levert dia’s, een leeg bestand de reden', (
    tester,
  ) async {
    final library = LibraryFolder(name: 'Werk', path: root.path);
    final usable = File(p.join(root.path, 'briefing.md'))
      ..writeAsStringSync('---\nmarp: true\n---\n\n# Oud\n');
    final empty = File(p.join(root.path, 'leeg.md'))..writeAsStringSync('');
    List<Slide>? slides;
    await _host(tester, (context) async {
      final messenger = ScaffoldMessenger.of(context);
      slides = await loadCustomTemplateSlides(
        messenger,
        context.l10n,
        CustomTemplate(path: usable.path, title: 'Briefing', library: library),
        'Nieuw',
      );
    });
    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => slides != null,
      reason: 'het sjabloon leverde geen dia’s',
    );
    expect(slides!.first.title, 'Nieuw');

    var finished = false;
    await _host(tester, (context) async {
      slides = await loadCustomTemplateSlides(
        ScaffoldMessenger.of(context),
        context.l10n,
        CustomTemplate(path: empty.path, title: 'leeg', library: library),
        'Nieuw',
      );
      finished = true;
    });
    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => finished,
      reason: 'het lege sjabloon gaf geen antwoord',
    );
    expect(slides, isNull);
    expect(find.textContaining('marp: true'), findsOneWidget);
  });

  testWidgets('bewaren kopieert het deck pas na de dialoog', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = await _scoped(tester, (context) {
      saveDeckAsTemplate(context);
    });
    await pumpUntil(
      tester,
      () => container.read(settingsProvider).libraries.isNotEmpty,
      reason: 'de bibliotheek was nog niet geladen',
    );
    container.read(deckProvider.notifier).newDeck('Kust');
    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => find.text('Bewaar als sjabloon').evaluate().isNotEmpty,
      reason: 'de bewaardialoog verscheen niet',
    );
    expect(find.textContaining('persoonsgegevens'), findsOneWidget);
    await tester.tap(find.text('Annuleren'));
    await pumpUntil(
      tester,
      () => find.byType(AlertDialog).evaluate().isEmpty,
      reason: 'annuleren sloot de dialoog niet',
    );
    expect(Directory(p.join(root.path, 'templates')).existsSync(), isFalse);

    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => find.text('Opslaan').evaluate().isNotEmpty,
      reason: 'opslaan kwam niet terug',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
    final saved = File(p.join(root.path, 'templates', 'Kust.md'));
    await pumpUntil(
      tester,
      () => saved.existsSync() && saved.readAsStringSync().contains('Kust'),
      reason: 'het sjabloon is niet geschreven',
    );
  });

  testWidgets('een document wordt inclusief de brontekst bewaard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = await _scoped(tester, (context) {
      saveDocumentAsTemplate(context);
    });
    await pumpUntil(
      tester,
      () => container.read(settingsProvider).libraries.isNotEmpty,
      reason: 'de bibliotheek was nog niet geladen',
    );
    container
        .read(documentProvider.notifier)
        .loadDocument(
          MarkdownDocument.parse('# Factuur\n\nNaam: Ada\n'),
          suggestedName: 'Factuur',
        );
    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => find.text('Opslaan').evaluate().isNotEmpty,
      reason: 'de documentdialoog verscheen niet',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
    final saved = File(p.join(root.path, 'templates', 'Factuur.md'));
    await pumpUntil(
      tester,
      () =>
          saved.existsSync() && saved.readAsStringSync().contains('Naam: Ada'),
      reason: 'het documentsjabloon is niet geschreven',
    );
  });

  testWidgets('zonder bibliotheek en zonder map blijft het stil', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final container = await _scoped(tester, (context) {
      saveDeckAsTemplate(context);
    });
    container.read(deckProvider.notifier).newDeck('Kust');
    await tester.tap(find.text('start'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);

    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _ClosedLauncher();
    addTearDown(() => UrlLauncherPlatform.instance = previous);
    final library = LibraryFolder(name: 'Werk', path: root.path);
    await _host(tester, (context) => openTemplatesFolder(context, library));
    await tester.tap(find.text('start'));
    await pumpUntil(
      tester,
      () => find.textContaining('Kon de map niet openen').evaluate().isNotEmpty,
      reason: 'de weigering om de map te openen verscheen niet',
    );
    expect(Directory(p.join(root.path, 'templates')).existsSync(), isTrue);
  });
}

Future<void> _host(
  WidgetTester tester,
  Future<void> Function(BuildContext context) run,
) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('nl'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => run(context),
            child: const Text('start'),
          ),
        ),
      ),
    ),
  );
}

Future<ProviderContainer> _scoped(
  WidgetTester tester,
  void Function(BuildContext context) run,
) async {
  late ProviderContainer container;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        locale: const Locale('nl'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) {
              container = ProviderScope.containerOf(context);
              return ElevatedButton(
                onPressed: () => run(context),
                child: const Text('start'),
              );
            },
          ),
        ),
      ),
    ),
  );
  return container;
}

class _ClosedLauncher extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  @override
  get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async => false;
}
