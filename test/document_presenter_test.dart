// Widget-tests voor de documentpresentatie (#2487): alleen aangewezen
// tabellen zijn live bewerkbaar, een bevestigde edit patcht de bron via
// dezelfde chirurgische route als de documenteditor, en het afsluiten
// dwingt de bewaar-/kopie-/verwerpkeuze af.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/platform/presenter_fullscreen.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'support/pump_until.dart';

const _doc = '''
# Rapport

| Risico | Score |
|---|---|
| Brand | 5 |

---

# Deel 2

gewone tekst
''';

Widget _host(Widget child) => MaterialApp(
  localizationsDelegates: const [
    ...GlobalMaterialLocalizations.delegates,
    FlutterQuillLocalizations.delegate,
  ],
  home: child,
);

/// Duwt het presentatorscherm over een launcher en levert het
/// afsluitresultaat terug via [resultHolder] — zo meet de test wat de
/// afsluitkeuze opleverde.
Widget _overLauncher(
  List<DocumentPresentationResult?> resultHolder, {
  Set<int> editableTables = const {},
}) => _host(
  Builder(
    builder: (ctx) => ElevatedButton(
      onPressed: () async => resultHolder.add(
        await Navigator.push(
          ctx,
          MaterialPageRoute(
            builder: (_) => DocumentPresenterScreen(
              body: _doc,
              themeProfile: null,
              projectPath: null,
              editableTables: editableTables,
            ),
          ),
        ),
      ),
      child: const Text('open'),
    ),
  ),
);

void main() {
  group('Wayland fallback for document presentations (#3323)', () {
    const channel = MethodChannel('mixin.one/desktop_multi_window');
    const wakelockChannel = MethodChannel('wakelock_plus_macos');
    final methods = <String>[];
    final fullscreen = <bool>[];

    Future<void> start(
      WidgetTester tester, {
      Future<void> Function()? onHtmlExport,
    }) async {
      methods.clear();
      fullscreen.clear();
      debugCanCreateLinuxAudience = () async => false;
      debugSetPresenterFullscreen = (value) async => fullscreen.add(value);
      final messenger = tester.binding.defaultBinaryMessenger;
      // Use a mocked method-channel wakelock on every test host.
      final wakelock = wakelockPlusPlatformInstance;
      wakelockPlusPlatformInstance = WakelockPlusMacOSPlugin();
      messenger.setMockMethodCallHandler(
        wakelockChannel,
        (call) async => call.method == 'enabled' ? false : null,
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        return null;
      });
      addTearDown(() {
        debugCanCreateLinuxAudience = null;
        debugSetPresenterFullscreen = null;
        wakelockPlusPlatformInstance = wakelock;
        messenger.setMockMethodCallHandler(wakelockChannel, null);
        messenger.setMockMethodCallHandler(channel, null);
      });
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => presentDocument(
                context,
                body: _doc,
                projectPath: null,
                themeProfile: null,
                editableTables: const {},
                dualScreen: true,
                onHtmlExport: onHtmlExport,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('ander scherm: niet bereikbaar'), findsOneWidget);
      expect(find.byType(DocumentPresenterScreen), findsNothing);
    }

    tearDown(() {
      expect(methods.where((name) => name.startsWith('create')), isEmpty);
      expect(fullscreen, isEmpty);
    });

    testWidgets('HTML export leaves the document editor open', (tester) async {
      var exports = 0;
      await start(tester, onHtmlExport: () async => exports++);
      await tester.tap(find.text('HTML-bestand (werkt offline)'));
      await tester.pumpAndSettle();
      expect(exports, 1);
      expect(find.byType(DocumentPresenterScreen), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('Continue presents on one screen and Escape returns', (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.text('Doorgaan'));
      final presenter = find.byType(DocumentPresenterScreen);
      await pumpUntil(tester, () => presenter.evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      expect(
        tester.widget<DocumentPresenterScreen>(presenter).audience,
        isNull,
      );
      expect(find.textContaining('1 / 2'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(presenter, findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });

  testWidgets('paginatie en paginanavigatie volgen de bron', (tester) async {
    final resultHolder = <DocumentPresentationResult?>[];
    await tester.pumpWidget(_overLauncher(resultHolder));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 / 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.textContaining('2 / 2'), findsOneWidget);
    expect(find.text('gewone tekst'), findsOneWidget);
  });

  testWidgets('E wijst de tabel op de pagina aan en opent haar (#2743)', (
    tester,
  ) async {
    // Zonder vooraf-aanwijzing is E zélf de bewuste opt-in per tabel: de
    // toetsaanslag is de aanwijzing, de tabel wordt impliciet nooit
    // bewerkbaar.
    await tester.pumpWidget(
      _host(
        const DocumentPresenterScreen(
          body: _doc,
          themeProfile: null,
          projectPath: null,
          editableTables: {},
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Brand'), findsOneWidget);

    // Opgeslagen als aangewezen: dezelfde tabel is meteen bewerkbaar.
    await tester.pumpWidget(
      _host(
        const DocumentPresenterScreen(
          body: _doc,
          themeProfile: null,
          projectPath: null,
          editableTables: {0},
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Brand'), findsOneWidget);
  });

  testWidgets('bewaarde sessie-edit komt chirurgisch in de body terug', (
    tester,
  ) async {
    final resultHolder = <DocumentPresentationResult?>[];
    await tester.pumpWidget(_overLauncher(resultHolder, editableTables: {0}));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Open de bewerkmodus en pas de scorecel aan.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '5'), '8');
    await tester.pump();
    // Esc verlaat de bewerkmodus, niet de presentatie.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // Nogmaals Esc: de afsluitkeuze verschijnt.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Presentatie afsluiten'), findsOneWidget);
    await tester.tap(find.text('Bewaren in document'));
    await tester.pumpAndSettle();

    final result = resultHolder.single;
    expect(result, isNotNull);
    expect(result!.choice, DocumentExitChoice.keep);
    expect(result.body, contains('| Brand | 8 |'));
    expect(result.body, contains('# Deel 2'));
  });

  testWidgets('verwerpen geeft de onaangetaste body terug', (tester) async {
    final resultHolder = <DocumentPresentationResult?>[];
    await tester.pumpWidget(_overLauncher(resultHolder, editableTables: {0}));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '5'), '9');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerpen'));
    await tester.pumpAndSettle();
    final result = resultHolder.single;
    expect(result!.choice, DocumentExitChoice.discard);
    expect(result.body, contains('| Brand | 5 |'));
  });
}
