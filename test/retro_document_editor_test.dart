import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/widgets/document_editor_screen.dart';
import 'package:ocideck/widgets/markdown_editor/retro_document_palette.dart';
import 'package:ocideck/widgets/markdown_editor/retro_document_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Retro deelt het document, selectie en opmaakgeschiedenis', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const source = '# Kop\n\nDe **conceptversie** is *klaar*.';
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(_editor(notifier));
    await tester.pumpAndSettle();

    final controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    const caret = TextSelection.collapsed(offset: 8);
    controller.updateSelection(caret, ChangeSource.local);
    await tester.tap(find.text('Retro'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<QuillEditor>(find.byType(QuillEditor)).controller,
      same(controller),
    );
    expect(controller.selection, caret);
    expect(find.text('Wit op zwart'), findsOneWidget);

    await tester.tap(find.text('Wit op zwart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groen CRT'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RetroDocumentDisplay>(find.byType(RetroDocumentDisplay))
          .palette,
      RetroDocumentPalette.green,
    );
    expect(controller.selection, caret);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.byType(RetroDocumentCodePanel), findsOneWidget);
    expect(controller.selection, caret);

    await tester.tap(find.text('[/Vet]'));
    await tester.pumpAndSettle();
    expect(
      controller.document.toPlainText().substring(
        controller.selection.start,
        controller.selection.end,
      ),
      'conceptversie',
    );
    expect(notifier.currentState.document!.source, source);
    expect(notifier.currentState.isDirty, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(find.text('[Vet]'), findsNothing);
    expect(find.text('[/Vet]'), findsNothing);
    expect(
      notifier.currentState.document!.body,
      contains('De conceptversie is *klaar*.'),
    );
    expect(notifier.currentState.isDirty, isTrue);

    final undo = find.descendant(
      of: find.byType(RetroDocumentCodePanel),
      matching: find.text('Ongedaan maken'),
    );
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(find.text('[Vet]'), findsOneWidget);
    expect(notifier.currentState.document!.source, source);
    expect(notifier.currentState.isDirty, isFalse);

    // Typen is nog niet teruggeschreven wanneer de opmaakbewerking start.
    final end = controller.document.length - 1;
    const added = ' Even nakijken.';
    controller.replaceText(
      end,
      0,
      added,
      TextSelection.collapsed(offset: end + added.length),
    );
    await tester.pump();
    await tester.tap(find.text('[Cursief]'));
    await tester.pump();
    await tester.tap(find.text('Opmaak verwijderen'));
    await tester.pump();
    expect(
      notifier.currentState.document!.body,
      contains('**conceptversie** is klaar.$added'),
    );
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(
      notifier.currentState.document!.body,
      contains('**conceptversie** is *klaar*.$added'),
    );
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(notifier.currentState.document!.source, source);

    final toggle = find.descendant(
      of: find.byType(RetroDocumentToolbar),
      matching: find.text('Onderwaterscherm'),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(RetroDocumentCodePanel), findsNothing);

    await tester.tap(find.text('Bron'));
    await tester.pumpAndSettle();
    expect(find.byType(QuillEditor), findsNothing);
    expect(notifier.currentState.document!.source, source);
  });
}

Widget _editor(DocumentNotifier notifier) => ProviderScope(
  overrides: [documentProvider.overrideWith((ref) => notifier)],
  child: MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
      FlutterQuillLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: const DocumentEditorScreen(),
  ),
);
