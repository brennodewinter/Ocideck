import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/app.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/ociserve_edit.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

void main() {
  const button = Key('ociserve-save');
  const deckSource = '---\nmarp: true\n---\n\n# Voor\n';
  late ProviderContainer container;
  late TabsNotifier tabs;

  setUp(() {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({
      'app_consent_accepted': true,
      'languageCode': 'nl',
    });
    container = ProviderContainer();
    tabs = container.read(tabsProvider.notifier);
    addTearDown(container.dispose);
  });

  Future<TabInfo> open(
    String name,
    Uint8List bytes, {
    OciServeWriter? write,
  }) async {
    final file = OciServeEdit.open(name, bytes, write: write);
    final result = await tabs.openDeckFromBytes(bytes, name, serverFile: file);
    expect(result, OpenResult.opened);
    final tab = tabs.currentState.current!;
    expect(tab.serverFile, same(file));
    return tab;
  }

  Future<void> shell(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OciDeckApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> saveShortcut(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  testWidgets(
    'Alleen-lezen blokkeert bewerken, knop, sneltoets en sluitprompt',
    (tester) async {
      final tab = await open('bron.md', utf8.encode('Voor'));
      await shell(tester);
      tab.documentNotifier!.edit('Na');
      await tester.pump();
      expect(tester.widget<TextButton>(find.byKey(button)).onPressed, isNull);
      expect(find.text('Alleen-lezen'), findsWidgets);
      // #3711: de bewerking wordt geweigerd — er ontstaat geen onredbaar werk.
      expect(tab.documentNotifier!.currentState.document!.source, 'Voor');
      expect(tab.isDirty, isFalse);
      await saveShortcut(tester);
      expect(
        find.text('U hebt geen schrijfrechten voor dit bestand.'),
        findsWidgets,
      );
      // Een ongewijzigd leesbestand vraagt bij sluiten niet om op te slaan.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ElevatedButton, 'Opslaan en sluiten'),
        findsNothing,
      );
      expect(tab.isDirty, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  testWidgets('Opslaan behoudt BOM, waarna intrekking alle ingangen sluit', (
    tester,
  ) async {
    final writes = <List<int>>[];
    final tab = await open(
      'proef.markdown',
      utf8.encode('\uFEFFVoor'),
      write: (bytes) async {
        writes.add(bytes);
        return writes.length == 1 ? 204 : 403;
      },
    );
    await shell(tester);
    tab.documentNotifier!.edit('Na');
    await tester.pump();
    await tester.tap(find.byKey(button));
    await tester.pumpAndSettle();
    expect(writes.single, utf8.encode('\uFEFFNa'));
    expect(tab.isDirty, isFalse);
    tab.documentNotifier!.edit('Later');
    await tester.pump();
    await saveShortcut(tester);
    await tester.pumpAndSettle();
    expect(writes, hasLength(2));
    expect(tab.isDirty, isTrue);
    expect(tester.widget<TextButton>(find.byKey(button)).onPressed, isNull);
    await saveShortcut(tester);
    expect(writes, hasLength(2));
    expect(tab.documentNotifier!.currentState.document!.source, 'Later');
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'Een versieconflict bewaart de bewerking en de andere tab blijft onafhankelijk',
    (tester) async {
      final writes = <String>[];
      final first = await open(
        'een.md',
        utf8.encode('A'),
        write: (bytes) async {
          writes.add(utf8.decode(bytes));
          return 412;
        },
      );
      final second = await open('twee.md', utf8.encode(deckSource));
      await shell(tester);
      expect(second.canSave, isFalse);
      expect(await second.deckNotifier.save(), isFalse);
      expect(await second.deckNotifier.saveAs(), isFalse);
      tabs.selectTab(0);
      await tester.pumpAndSettle();
      first.documentNotifier!.edit('B');
      await tester.pump();
      await tester.tap(find.byKey(button));
      await tester.pumpAndSettle();
      expect(writes, ['B']);
      expect(first.isDirty, isTrue);
      expect(first.documentNotifier!.currentState.document!.source, 'B');
      // De balk toont de afwijzing blijvend naast de snackbar.
      expect(
        find.textContaining('Dit bestand is gewijzigd in OciServe.'),
        findsWidgets,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  testWidgets(
    'De bestandsbalk toont per bestand wat er met de opslag gebeurde',
    (tester) async {
      var allowed = true;
      final tab = await open(
        'status.md',
        utf8.encode('Voor'),
        write: (_) async => allowed ? 204 : 403,
      );
      await shell(tester);
      tab.documentNotifier!.edit('Na');
      await tester.pump();
      expect(find.textContaining('Niet-opgeslagen wijzigingen'), findsWidgets);
      await tester.tap(find.byKey(button));
      await tester.pumpAndSettle();
      // De snackbar noemt het bestand; de balk houdt de status blijvend vast.
      expect(
        find.textContaining('status.md is opgeslagen in OciServe.'),
        findsOneWidget,
      );
      expect(find.textContaining('Opgeslagen in OciServe.'), findsOneWidget);
      // Latere invoer laat weer zien dat er wijzigingen openstaan.
      tab.documentNotifier!.edit('Later');
      await tester.pump();
      expect(find.textContaining('Niet-opgeslagen wijzigingen'), findsWidgets);
      // Een geweigerde opslag blijft leesbaar bij de naam.
      allowed = false;
      await tester.pump();
      await saveShortcut(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('U hebt geen schrijfrechten voor dit bestand.'),
        findsWidgets,
      );
      // De statusregel staat in een live region voor schermlezers.
      expect(
        find.ancestor(
          of: find.textContaining(
            'U hebt geen schrijfrechten voor dit bestand.',
          ),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && (w.properties.liveRegion ?? false),
          ),
        ),
        findsWidgets,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  testWidgets(
    'Een opslagopdracht tijdens een lopende opslag wordt beantwoord, niet ingepland',
    (tester) async {
      final confirmation = Completer<int>();
      final secondWrites = <List<int>>[];
      final first = await open(
        'eerste.md',
        utf8.encode('A'),
        write: (_) => confirmation.future,
      );
      final second = await open(
        'tweede.md',
        utf8.encode('B'),
        write: (bytes) async {
          secondWrites.add(bytes);
          return 204;
        },
      );
      await shell(tester);
      tabs.selectTab(0);
      await tester.pumpAndSettle();
      first.documentNotifier!.edit('A2');
      await tester.pump();
      await saveShortcut(tester);
      await tester.pump();
      expect(find.textContaining('Opslaan in OciServe'), findsWidgets);
      tabs.selectTab(1);
      await tester.pumpAndSettle();
      second.documentNotifier!.edit('B2');
      await tester.pump();
      // De knop is uit, de sneltoets bereikt de opslag wel: geen stille return.
      expect(tester.widget<TextButton>(find.byKey(button)).onPressed, isNull);
      await saveShortcut(tester);
      await tester.pump();
      expect(
        find.text(
          'Bezig met opslaan. Nog een keer opslaan doet niets tot dit klaar is.',
        ),
        findsOneWidget,
      );
      expect(secondWrites, isEmpty);
      expect(find.textContaining('Niet-opgeslagen wijzigingen'), findsWidgets);
      confirmation.complete(204);
      // De bevestiging wacht achter de "bezig met opslaan"-snackbar in de
      // ScaffoldMessenger-wachtrij; diens hide-timer start pas als de
      // entrance-animation klaar is, dus twee vensters.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(first.isDirty, isFalse);
      expect(second.isDirty, isTrue);
      // De bevestiging van eerste.md mag niet suggereren dat tweede.md klaar is.
      expect(
        find.textContaining('eerste.md is opgeslagen in OciServe.'),
        findsOneWidget,
      );
      expect(find.textContaining('Niet-opgeslagen wijzigingen'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  testWidgets('Een trage opslag wist geen latere documentbewerking', (
    tester,
  ) async {
    final confirmation = Completer<int>();
    final writes = <String>[];
    final tab = await open(
      'proef.txt',
      utf8.encode('A'),
      write: (bytes) {
        writes.add(utf8.decode(bytes));
        return confirmation.future;
      },
    );
    await shell(tester);
    tab.documentNotifier!.edit('B');
    await tester.pump();
    await tester.tap(find.byKey(button));
    await tester.pump();
    expect(writes, ['B']);
    await saveShortcut(tester);
    expect(writes, ['B']);
    tab.documentNotifier!.edit('C');
    confirmation.complete(204);
    await tester.pumpAndSettle();
    expect(tab.isDirty, isTrue);
    expect(tab.documentNotifier!.currentState.document!.source, 'C');
    expect(tab.documentNotifier!.currentState.savedSource, 'B');
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'Marp-deck schrijft terug en een nieuwe presentatie erft geen rechten',
    (tester) async {
      final writes = <String>[];
      final tab = await open(
        'dia.md',
        utf8.encode(deckSource),
        write: (bytes) async {
          writes.add(utf8.decode(bytes));
          return 204;
        },
      );
      await shell(tester);
      expect(
        tab.deckNotifier.applyMarkdown(
          deckSource.replaceFirst('Voor', 'Hallo'),
        ),
        isTrue,
      );
      await tester.pump();
      await tester.tap(find.byKey(button));
      await pumpUntil(tester, () => writes.isNotEmpty);
      await tester.pumpAndSettle();
      expect(writes.single, contains('Hallo'));
      expect(tab.isDirty, isFalse);
      tabs.newDeckInNewTab('lokaal');
      await tester.pumpAndSettle();
      expect(tabs.currentState.current?.serverFile, isNull);
      expect(find.byKey(button), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  test(
    'Documentpakket blijft een documentpakket en een losse afbeelding is alleen-lezen',
    () async {
      final bytes = await buildDocumentPackageBytes(
        MarkdownDocument.parse('Voor'),
        title: 'Proef',
      );
      final tab = await open(
        'proef.ocideckdoc',
        bytes,
        write: (_) async => 204,
      );
      final files = container.read(fileServiceProvider);
      final encoded = await tab.serverFile!.encode(
        files,
        document: MarkdownDocument.parse('Na'),
      );
      final entries = files.decodePackageEntries(
        encoded!,
        strictIntegrity: true,
      )!;
      expect(utf8.decode(FileService.mainMarkdownEntry(entries)!.bytes), 'Na');
      expect(entries.any((e) => e.name == documentPackageManifest), isTrue);
      final image = OciServeEdit.open(
        'beeld.png',
        Uint8List(20),
        write: (_) async => 204,
      );
      expect(image.canWrite, isFalse);
    },
  );
}
