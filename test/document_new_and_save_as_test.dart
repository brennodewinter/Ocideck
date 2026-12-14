import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/models/markdown_kind.dart';
import 'package:ocideck/models/settings.dart' show ThemeProfile;
import 'package:ocideck/models/storage_connection.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/services/image_service.dart';
import 'package:ocideck/services/markdown_service.dart';
import 'package:ocideck/state/deck_provider.dart' show fileServiceProvider;
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/widgets/document_editor_screen.dart';
import 'package:ocideck/widgets/shell/document_save_actions.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

/// Nieuw document maken + 'Opslaan als…' (DOCUMENT_MODE.md §3): een nieuw leeg
/// document opent in een eigen tabblad, en het eerste opslaan (nog geen pad)
/// kiest een pad en schrijft het byte-getrouw weg — de maak→bewaar-cyclus rond.
void main() {
  setUp(() {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({});
  });

  /// Een FileService waarvan het bewaar-venster [dest] teruggeeft (of null bij
  /// wegklikken), zodat het opslag-pad onder `flutter test` te toetsen is.
  FileService fileServiceReturning(String? dest) => FileService(
    MarkdownService(),
    ImageService(),
    () => const ThemeProfile(),
    saveDestination: ({dialogTitle, fileName, initialDirectory}) async => dest,
  );

  group('FileService.saveDocumentAs', () {
    test('vult .md aan en schrijft de bron byte-getrouw', () async {
      final temp = Directory.systemTemp.createTempSync('saveas');
      addTearDown(() => temp.deleteSync(recursive: true));
      final target = p.join(temp.path, 'memo'); // zonder .md
      final doc = MarkdownDocument.parse('# Memo\n\ninhoud\n');

      final saved = await fileServiceReturning(target).saveDocumentAs(doc);

      expect(saved?.path, '$target.md');
      expect(File('$target.md').readAsStringSync(), '# Memo\n\ninhoud\n');
    });

    test('wegklikken schrijft niets en geeft null', () async {
      final saved = await fileServiceReturning(
        null,
      ).saveDocumentAs(MarkdownDocument.parse('x'));
      expect(saved, isNull);
    });

    test('een voorgestelde naam komt in het bewaar-venster terecht', () async {
      String? seen;
      final files = FileService(
        MarkdownService(),
        ImageService(),
        () => const ThemeProfile(),
        saveDestination: ({dialogTitle, fileName, initialDirectory}) async {
          seen = fileName;
          return null;
        },
      );
      await files.saveDocumentAs(
        MarkdownDocument.parse('x'),
        fileName: 'Offerte ACME.md',
      );
      expect(seen, 'Offerte ACME.md');
    });
  });

  // Een nieuwe container waarvan de instellingen al asynchroon uit prefs
  // geladen zijn — de bibliotheek staat erin voor we newDocument aanroepen,
  // dat de thuismap leest. Pollen in plaats van een vaste vertraging: de
  // SettingsNotifier laadt op eigen snelheid, en een vaste wait is juist de
  // vorm die op een trage gate willekeurig faalt.
  Future<ProviderContainer> containerWithLibrary(Directory home) async {
    SharedPreferences.setMockInitialValues({
      'storageConnections': StorageConnection.encodeList([
        LocalConnection(id: 'lok', name: 'Werkmap', path: home.path),
      ]),
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    for (
      var i = 0;
      i < 500 && container.read(settingsProvider).libraries.isEmpty;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(
      container.read(settingsProvider).libraries,
      isNotEmpty,
      reason: 'bibliotheek uit prefs niet geladen',
    );
    return container;
  }

  group('newDocument op schijf', () {
    late Directory home;

    setUp(() {
      AppLocalizations.setActiveLanguageCode('nl');
      home = Directory.systemTemp.createTempSync('newdoc_on_disk');
    });

    tearDown(() {
      if (home.existsSync()) home.deleteSync(recursive: true);
    });

    test(
      'maakt meteen een bestand op de gekozen plek en opent het met dat pad',
      () async {
        final container = await containerWithLibrary(home);
        final chosen = p.join(home.path, 'mijn_document.md');
        final created = await container
            .read(tabsProvider.notifier)
            .newDocument(filePath: chosen);
        expect(created, isTrue);

        final tabs = container.read(tabsProvider).tabs;
        expect(container.read(tabsProvider).selectedIndex, tabs.length - 1);
        final current = container.read(tabsProvider).current!;
        expect(current.kind, MarkdownKind.document);
        expect(current.isOpen, isTrue);
        expect(
          current.documentNotifier!.currentState.document!.toMarkdown(),
          '',
        );
        final path = current.documentNotifier!.currentState.filePath!;
        expect(path, chosen);
        expect(File(path).existsSync(), isTrue);
        expect(File(path).readAsStringSync(), '');
        // Schoon: het bestand staat op schijf, dus de tab is niet vuil en de
        // eerste Cmd/Ctrl+S slaat in-place op in plaats van 'Opslaan als…'.
        expect(current.documentNotifier!.currentState.isDirty, isFalse);
      },
    );

    test('sjablooninhoud wordt opgeslagen en schoon geopend', () async {
      final container = await containerWithLibrary(home);
      final chosen = p.join(home.path, 'certificate.md');
      const source = '---\npapersize: a4\n---\n# Bewijs\n\n6,5 PE-uren\n';
      expect(
        await container
            .read(tabsProvider.notifier)
            .newDocument(filePath: chosen, source: source),
        isTrue,
      );
      expect(File(chosen).readAsStringSync(), source);
      final current = container.read(tabsProvider).current!;
      expect(current.documentNotifier!.currentState.document!.source, source);
      expect(current.documentNotifier!.currentState.isDirty, isFalse);
    });

    test(
      'een bestaand bestand wordt niet overschreven en geeft geen tabblad',
      () async {
        final container = await containerWithLibrary(home);
        final chosen = p.join(home.path, 'mijn_document.md');
        expect(
          await container
              .read(tabsProvider.notifier)
              .newDocument(filePath: chosen),
          isTrue,
        );
        File(chosen).writeAsStringSync('bestaand werk');
        final tabCount = container.read(tabsProvider).tabs.length;

        // Hetzelfde pad opnieuw: de naam is al geclaimd — false, geen tab,
        // en het bestaande bestand blijft byte-identiek staan (O_EXCL).
        expect(
          await container
              .read(tabsProvider.notifier)
              .newDocument(filePath: chosen),
          isFalse,
        );
        expect(container.read(tabsProvider).tabs.length, tabCount);
        expect(File(chosen).readAsStringSync(), 'bestaand werk');

        // Een andere naam lukt wel.
        final other = p.join(home.path, 'ander_document.md');
        expect(
          await container
              .read(tabsProvider.notifier)
              .newDocument(filePath: other),
          isTrue,
        );
        expect(File(other).existsSync(), isTrue);
      },
    );

    test('zonder pad blijft het document een naamloos klad', () async {
      final container = await containerWithLibrary(home);
      final created = await container.read(tabsProvider.notifier).newDocument();
      expect(created, isTrue);

      final current = container.read(tabsProvider).current!;
      expect(current.kind, MarkdownKind.document);
      expect(current.documentNotifier!.currentState.filePath, isNull);
      expect(current.documentNotifier!.currentState.isDirty, isFalse);
    });

    // #2468: een DOCX/ODT-import draagt zijn bronnaam mee — de tab toont die
    // naam in plaats van 'Nieuw', de tab is vuil (het is een niet-bewaarde
    // conversie) en 'Opslaan als' stelt '<naam>.md' voor.
    test(
      'een voorgestelde naam labelt, markeert en stuurt Opslaan als',
      () async {
        final container = await containerWithLibrary(home);
        container
            .read(tabsProvider.notifier)
            .newDocumentFromMarkdown(
              '# Offerte\n\nwerk\n',
              suggestedName: 'Offerte ACME',
            );

        final tab = container.read(tabsProvider).current!;
        expect(tab.label, 'Offerte ACME');
        expect(tab.isDirty, isTrue);
        expect(
          tab.documentNotifier!.currentState.suggestedName,
          'Offerte ACME',
        );

        // Na een echte opslag wint de gekozen bestandsnaam het van de suggestie.
        tab.documentNotifier!.markSaved(
          filePath: p.join(home.path, 'gekozen.md'),
        );
        expect(tab.label, 'gekozen');
      },
    );

    test(
      'twee imports met dezelfde naam krijgen elk hun eigen tablabel',
      () async {
        final container = await containerWithLibrary(home);
        final tabs = container.read(tabsProvider.notifier);
        tabs.newDocumentFromMarkdown('# A\n', suggestedName: 'Offerte ACME');
        tabs.newDocumentFromMarkdown('# B\n', suggestedName: 'Rapport 2026 Q3');

        final labels = container.read(tabsProvider).tabs.map((t) => t.label);
        expect(labels, containsAll(['Offerte ACME', 'Rapport 2026 Q3']));
      },
    );

    test('het nieuwe bestand komt bovenaan de recente lijst', () async {
      final container = await containerWithLibrary(home);
      final chosen = p.join(home.path, 'mijn_document.md');
      await container.read(tabsProvider.notifier).newDocument(filePath: chosen);

      final recents = container.read(settingsProvider).recentFiles;
      expect(recents.first.path, chosen);
      expect(recents.first.kind, MarkdownKind.document);
    });
  });

  testWidgets(
    'twee documenttabbladen claimen niet hetzelfde uiteindelijke pad',
    (tester) async {
      final temp = Directory.systemTemp.createTempSync('document_path_claim');
      addTearDown(() => temp.deleteSync(recursive: true));
      final target = p.join(temp.path, 'memo.md');
      final alternative = p.join(temp.path, 'kopie.md');
      final paths = [target, p.withoutExtension(target), alternative].iterator;
      final files = FileService(
        MarkdownService(),
        ImageService(),
        () => const ThemeProfile(),
        saveDestination: ({dialogTitle, fileName, initialDirectory}) async =>
            paths.moveNext() ? paths.current : null,
      );
      late BuildContext context;
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [fileServiceProvider.overrideWithValue(files)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (currentContext, currentRef, _) {
                  context = currentContext;
                  ref = currentRef;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
      final tabs = ref.read(tabsProvider.notifier);
      await tabs.newDocument(source: 'Eerste versie');
      final first = tabs.currentState.current!.documentNotifier!;
      await tabs.newDocument(source: 'Tweede versie');
      final second = tabs.currentState.current!.documentNotifier!;
      second.markDirty();

      Future<bool?> save(DocumentNotifier document) => tester.runAsync(
        () => saveDocumentWithDestination(context, ref, document),
      );

      expect(await save(first), isTrue);
      expect(await save(second), isFalse);
      await tester.pump();
      expect(find.textContaining('Dit bestand is in gebruik'), findsOneWidget);
      expect(File(target).readAsStringSync(), 'Eerste versie');
      expect(second.currentState.filePath, isNull);
      expect(second.currentState.document!.source, 'Tweede versie');
      expect(second.currentState.isDirty, isTrue);

      expect(await save(second), isTrue);
      expect(File(alternative).readAsStringSync(), 'Tweede versie');
      expect(second.currentState.filePath, alternative);
    },
  );

  testWidgets('Cmd+S op een document zonder pad valt terug op Opslaan als…', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('saveas_widget');
    addTearDown(() => temp.deleteSync(recursive: true));
    final target = p.join(temp.path, 'nieuw.md');

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Nieuw document\n'));
    expect(n.currentState.filePath, isNull);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          documentProvider.overrideWith((ref) => n),
          fileServiceProvider.overrideWithValue(fileServiceReturning(target)),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DocumentEditorScreen(),
        ),
      ),
    );

    // Roep de opslag-binding rechtstreeks aan (Flutters eigen toets→binding is
    // al gedekt); in runAsync, want het wegschrijven is echte schijf-IO.
    const saveActivator = SingleActivator(LogicalKeyboardKey.keyS, meta: true);
    final shortcuts = tester
        .widgetList<CallbackShortcuts>(find.byType(CallbackShortcuts))
        .firstWhere((w) => w.bindings.containsKey(saveActivator));
    await tester.runAsync(() async {
      shortcuts.bindings[saveActivator]!();
    });
    await pumpUntil(
      tester,
      () => n.currentState.filePath == target,
      reason: 'Cmd+S bevestigde het opgeslagen documentpad niet',
    );

    // Het gekozen pad is nu het pad van het document, byte-getrouw geschreven.
    expect(n.currentState.filePath, target);
    expect(n.currentState.isDirty, isFalse);
    expect(File(target).readAsStringSync(), '# Nieuw document\n');
  });

  testWidgets('Opslaan als stelt de geïmporteerde naam voor (#2468)', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('saveas_import');
    addTearDown(() => temp.deleteSync(recursive: true));
    final target = p.join(temp.path, 'Offerte ACME.md');

    String? seenFileName;
    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('# Offerte\n'),
        suggestedName: 'Offerte ACME',
      );
    n.markDirty();

    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          documentProvider.overrideWith((r) => n),
          fileServiceProvider.overrideWithValue(
            FileService(
              MarkdownService(),
              ImageService(),
              () => const ThemeProfile(),
              saveDestination:
                  ({dialogTitle, fileName, initialDirectory}) async {
                    seenFileName = fileName;
                    return target;
                  },
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, r, _) {
              ref = r;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final saved = await tester.runAsync(
      () => saveDocumentWithDestination(
        tester.element(find.byType(SizedBox)),
        ref,
        n,
      ),
    );

    expect(saved, isTrue);
    expect(seenFileName, 'Offerte ACME.md');
  });
}
