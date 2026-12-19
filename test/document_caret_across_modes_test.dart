import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/utils/markdown_caret_map.dart';
import 'package:ocideck/utils/markdown_quill_codec.dart';
import 'package:ocideck/widgets/document_editor_screen.dart';

import 'support/document_navigation_fixture.dart';

/// Wisselen tussen Visueel en Bron laat je staan waar je stond (#1566).
///
/// De kaart wordt niet tegen zelfbedachte getallen getoetst maar tegen de
/// échte platte tekst van de visuele editor: wat de omzetting oplevert, is
/// waar de cursor heen moet.
void main() {
  setUp(() => AppLocalizations.setActiveLanguageCode('nl'));

  test(
    'positiekaart wordt hergebruikt en vervalt zodra de tekst verandert',
    () {
      const original = '# Kop\n\nEen **lange** alinea.\n\n## Slot';
      final first = MarkdownCaretMap.of(original);
      final sameText = String.fromCharCodes(original.codeUnits);
      expect(identical(first, MarkdownCaretMap.of(sameText)), isTrue);
      final changed = original.replaceFirst('lange', 'veel langere');
      final next = MarkdownCaretMap.of(changed);
      expect(identical(first, next), isFalse);
      final plain = MarkdownQuillCodec.documentFromMarkdown(
        changed,
      ).toPlainText();
      expect(identical(first, MarkdownCaretMap.of(original)), isFalse);
      expect(
        next.visualOffsetOf(changed.indexOf('Slot')),
        plain.indexOf('Slot'),
      );
    },
  );

  test(
    'lang deelbaar rapport houdt hoofdstukposities en hergebruikt de kaart',
    () {
      final source = documentNavigationFixture();
      final plain = MarkdownQuillCodec.documentFromMarkdown(
        source,
      ).toPlainText();
      final map = MarkdownCaretMap.of(source);
      for (final title in ['Hoofdstuk 01', 'Hoofdstuk 20', 'Hoofdstuk 39']) {
        expect(map.visualOffsetOf(source.indexOf(title)), plain.indexOf(title));
        expect(map.sourceOffsetOf(plain.indexOf(title)), source.indexOf(title));
        expect(identical(map, MarkdownCaretMap.of(source)), isTrue);
      }
    },
  );

  const bron =
      '# Kop\n'
      '\n'
      'Alinea met **vet** en `code` erin.\n'
      '\n'
      '- een\n'
      '- twee\n'
      '\n'
      '| A | B |\n'
      '| --- | --- |\n'
      '| 1 | 2 |\n'
      '\n'
      'Slot van het stuk.\n';

  test('zoekbereiken volgen inline opmaak en herhaalde linklabels exact', () {
    const source =
        'een **belangrijke** passage en [belangrijke](belangrijke.invalid) passage';
    final map = MarkdownCaretMap.of(source);
    final plain = MarkdownQuillCodec.documentFromMarkdown(source).toPlainText();
    final start = source.indexOf('belangrijke');
    final end = source.indexOf(' passage') + ' passage'.length;
    expect(
      plain.substring(map.visualOffsetOf(start), map.visualOffsetOf(end)),
      'belangrijke passage',
    );
    final second = source.lastIndexOf(' passage');
    expect(map.visualOffsetOf(second), plain.lastIndexOf(' passage'));
  });

  test(
    'alinea-eindspaties verschuiven latere geformatteerde zoekselectie niet',
    () {
      final source =
          '${List.generate(30, (i) => '## Hoofdstuk $i\n\nEen lange alinea met gewone tekst. ').join('\n\n')}\n\n## Slot\n\nEen **belangrijke** [passage](https://example.invalid). Zoekanker staat hier tweemaal: zoekanker.';
      final map = MarkdownCaretMap.of(source);
      final plain = MarkdownQuillCodec.documentFromMarkdown(
        source,
      ).toPlainText();
      final start = source.lastIndexOf('Een **belangrijke**');
      final end = source.indexOf('](https://example.invalid)', start);
      expect(
        plain.substring(map.visualOffsetOf(start), map.visualOffsetOf(end)),
        'Een belangrijke passage',
      );
      expect(
        map.visualOffsetOf(start),
        plain.indexOf('Een belangrijke passage'),
      );
    },
  );

  test('zichtbare code behoudt eindspaties in de positiekaart', () {
    const source = '```text\na **letterlijk**  \n```\n\nSlot';
    final map = MarkdownCaretMap.of(source);
    final plain = MarkdownQuillCodec.documentFromMarkdown(source).toPlainText();
    expect(map.visualOffsetOf(source.indexOf('Slot')), plain.indexOf('Slot'));
  });

  test('softbreak-frases en tekst erna hebben exacte codecposities', () {
    for (final source in [
      'Een **belangrijke**\n  [passage](https://example.invalid).\n\nSlot',
      'Een **belangrijke**  \npassage.\n\nSlot',
      'Een **belangrijke**\\\npassage.\n\nSlot',
    ]) {
      final map = MarkdownCaretMap.of(source);
      final plain = MarkdownQuillCodec.documentFromMarkdown(
        source,
      ).toPlainText();
      for (final word in ['belangrijke', 'passage', 'Slot']) {
        expect(
          map.visualOffsetOf(source.indexOf(word)),
          plain.indexOf(word),
          reason: '$word in $source',
        );
      }
    }
  });

  test('ATX-sluithek en beide fencevarianten volgen de echte codec', () {
    for (final prefix in [
      '# Titel #\n\n',
      '<!-- toc -->\n\n',
      '```mermaid\ngraph TD; A-->B;\n```\n\n',
      '```chart\ntype: bar\nlabels: [A]\nvalues: [1]\n```\n\n',
      '```mermaid extra\nletterlijk\n```\n\n',
      '```mermaid\ngraph TD; A-->B;\n````\n\n',
      '```chart\ntype: bar\nlabels: [A]\nvalues: [1]\n````\n\n',
      '~~~~mermaid\nletterlijk\n~~~~\n\n',
      '~~~text\na **letterlijk**  \n~~~\n\n',
      '````text\na\n```\nb\n````\n\n',
    ]) {
      final source = '${prefix}Een **belangrijke** passage.';
      final map = MarkdownCaretMap.of(source);
      final plain = MarkdownQuillCodec.documentFromMarkdown(
        source,
      ).toPlainText();
      final start = source.indexOf('Een **');
      final end = source.indexOf(' passage.') + ' passage'.length;
      expect(
        plain.substring(map.visualOffsetOf(start), map.visualOffsetOf(end)),
        'Een belangrijke passage',
        reason: source,
      );
      expect(
        map.sourceOffsetOf(plain.indexOf('belangrijke')),
        source.indexOf('belangrijke'),
        reason: source,
      );
    }
  });

  group('MarkdownCaretMap volgt de echte omzetting', () {
    final plat = MarkdownQuillCodec.documentFromMarkdown(bron).toPlainText();
    final kaart = MarkdownCaretMap.of(bron);

    for (final woord in [
      'Kop',
      'Alinea',
      'vet',
      'code',
      'een',
      'twee',
      'Slot',
    ]) {
      test('"$woord" staat aan beide kanten op dezelfde plek', () {
        final inBron = bron.indexOf(woord);
        final inPlat = plat.indexOf(woord);
        expect(inBron, isNonNegative);
        expect(inPlat, isNonNegative);
        expect(kaart.visualOffsetOf(inBron), inPlat);
        expect(kaart.sourceOffsetOf(inPlat), inBron);
      });
    }

    test('een tabel telt als één blok, geen zes regels', () {
      // De hele tabel is in de rijke-tekstlaag één embed; de tekst erna mag dus
      // niet vijf regels verschoven raken.
      expect(kaart.visualOffsetOf(bron.indexOf('Slot')), plat.indexOf('Slot'));
    });

    test('een positie voorbij het einde valt binnen de tekst', () {
      expect(
        kaart.visualOffsetOf(bron.length + 50),
        lessThanOrEqualTo(plat.length),
      );
      expect(
        kaart.sourceOffsetOf(plat.length + 50),
        lessThanOrEqualTo(bron.length),
      );
    });

    test('een leeg document geeft geen fout', () {
      final leeg = MarkdownCaretMap.of('');
      expect(leeg.visualOffsetOf(0), 0);
      expect(leeg.sourceOffsetOf(0), 0);
    });
  });

  Widget editorApp(DocumentNotifier n) => ProviderScope(
    overrides: [documentProvider.overrideWith((ref) => n)],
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

  testWidgets('van Bron naar Visueel houdt de cursor zijn plek', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1300, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse(bron));
    await tester.pumpWidget(editorApp(n));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Bron'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // De broneditor is het veld met de hele body erin.
    final veld = tester
        .widgetList<TextField>(find.byType(TextField))
        .firstWhere(
          (v) => (v.controller?.text ?? '').contains('Slot van het stuk'),
        );
    veld.controller!.selection = TextSelection.collapsed(
      offset: veld.controller!.text.indexOf('Slot'),
    );
    await tester.pump();

    await tester.tap(find.text('Visueel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    final plat = quill.controller.document.toPlainText();
    expect(quill.controller.selection.baseOffset, plat.indexOf('Slot'));
  });

  testWidgets('van Visueel naar Bron houdt de cursor zijn plek', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1300, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse(bron));
    await tester.pumpWidget(editorApp(n));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    final plat = quill.controller.document.toPlainText();
    quill.controller.updateSelection(
      TextSelection.collapsed(offset: plat.indexOf('Slot')),
      ChangeSource.local,
    );
    await tester.pump();

    await tester.tap(find.text('Bron'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final veld = tester
        .widgetList<TextField>(find.byType(TextField))
        .firstWhere(
          (v) => (v.controller?.text ?? '').contains('Slot van het stuk'),
        );
    expect(
      veld.controller!.selection.baseOffset,
      veld.controller!.text.indexOf('Slot'),
    );
  });
}
