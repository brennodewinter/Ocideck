import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/models/positioned_slide.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/import/logo_detection.dart';
import 'package:ocideck/services/import/presentation_import_service.dart';
import 'package:ocideck/services/markdown_service.dart';
import 'package:ocideck/services/web_asset_store.dart';
import 'package:ocideck/widgets/editors/free_markdown_editor.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';

const _xml = 'http://schemas.openxmlformats.org';
const _p = '$_xml/presentationml/2006/main';
const _a = '$_xml/drawingml/2006/main';
const _r = '$_xml/officeDocument/2006/relationships';

String _box({
  required int x,
  required int y,
  required int w,
  required int h,
  String? fill,
  String paragraphs = '',
}) =>
    '''
<p:sp><p:spPr>
<a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$w" cy="$h"/></a:xfrm>
<a:prstGeom prst="rect"/>
${fill == null ? '<a:noFill/>' : '<a:solidFill><a:srgbClr val="$fill"/></a:solidFill>'}
</p:spPr>${paragraphs.isEmpty ? '' : '<p:txBody><a:bodyPr lIns="0" rIns="0" tIns="0" bIns="0"/>$paragraphs</p:txBody>'}</p:sp>''';

String _pptParagraph(
  String text,
  String font,
  String color, {
  int size = 1800,
}) => '<a:p>${_pptRun(text, font, color, size: size)}</a:p>';

String _pptRun(String text, String font, String color, {int size = 1800}) =>
    '<a:r><a:rPr sz="$size" b="1"><a:solidFill><a:srgbClr val="$color"/></a:solidFill>'
    '<a:latin typeface="$font"/></a:rPr><a:t>$text</a:t></a:r>';

Uint8List _presentation(
  String accent,
  String font, {
  String title = 'PptxGenJS Presentation',
  bool image = false,
  bool gradientBackground = false,
}) {
  final heading = _box(
    x: 400000,
    y: 450000,
    w: 10500000,
    h: 800000,
    paragraphs: _pptParagraph('Edited heading', font, '123456', size: 3200),
  );
  final bottom = _box(
    x: 400000,
    y: 6010000,
    w: 10500000,
    h: 600000,
    paragraphs: _pptParagraph('Threshold note', font, '345678'),
  );
  final content = [
    _box(x: 0, y: 0, w: 12192000, h: 130000, fill: accent),
    heading,
    for (final (index, x) in [400000, 4250000, 8100000].indexed) ...[
      _box(x: x, y: 1900000, w: 3500000, h: 2600000, fill: 'EEEEEE'),
      _box(
        x: x + 120000,
        y: 2050000,
        w: 3250000,
        h: 2000000,
        paragraphs:
            '${_pptParagraph('Card ${index + 1}', font, '123456')}'
            '<a:p><a:pPr><a:buChar char="•"/></a:pPr>${_pptRun('• First', font, '123456')}'
            '<a:br/>${_pptRun('Second', font, accent)}</a:p>'
            '<a:p><a:pPr><a:buAutoNum type="arabicPeriod" startAt="4"/></a:pPr>'
            '${_pptRun('Main item', font, accent)}</a:p>'
            '<a:p><a:pPr lvl="1" marL="457200"><a:buAutoNum type="alphaLcParenR"/></a:pPr>'
            '${_pptRun('Nested item', font, accent)}</a:p>'
            '<a:p><a:pPr><a:buAutoNum type="arabicPeriod"/></a:pPr>'
            '${_pptRun('Next item', font, accent)}</a:p>',
      ),
    ],
    bottom,
  ].join();
  final picture = '''
<p:pic><p:blipFill><a:blip r:embed="rIdImage"/></p:blipFill>
<p:spPr><a:xfrm><a:off x="-100000" y="220000"/><a:ext cx="12192000" cy="6858000"/></a:xfrm></p:spPr></p:pic>''';
  const background =
      '<p:bg><p:bgPr><a:gradFill><a:gsLst>'
      '<a:gs pos="0"><a:srgbClr val="102030"/></a:gs>'
      '<a:gs pos="100000"><a:srgbClr val="DDEEFF"/></a:gs>'
      '</a:gsLst></a:gradFill></p:bgPr></p:bg>';
  String slide(String objects) =>
      '<p:sld xmlns:p="$_p" xmlns:a="$_a" xmlns:r="$_r"><p:cSld>'
      '${gradientBackground ? background : ""}<p:spTree>$objects</p:spTree></p:cSld></p:sld>';
  final zip = Archive();
  final parts = {
    'ppt/presentation.xml':
        '<p:presentation xmlns:p="$_p" xmlns:r="$_r">'
        '<p:sldSz cx="12192000" cy="6858000"/><p:sldIdLst><p:sldId id="256" r:id="rId1"/>'
        '${image ? '<p:sldId id="257" r:id="rId2"/>' : ''}</p:sldIdLst></p:presentation>',
    'ppt/_rels/presentation.xml.rels':
        '<Relationships><Relationship Id="rId1" Target="slides/slide1.xml"/>'
        '${image ? '<Relationship Id="rId2" Target="slides/slide2.xml"/>' : ''}</Relationships>',
    'docProps/core.xml':
        '<coreProperties><title>$title</title></coreProperties>',
    'ppt/slides/slide1.xml': slide(content),
    if (image) 'ppt/slides/slide2.xml': slide(picture + heading + bottom),
    if (image)
      'ppt/slides/_rels/slide2.xml.rels':
          '<Relationships><Relationship Id="rIdImage" Target="../media/image.png"/></Relationships>',
  };
  for (final entry in parts.entries) {
    zip.addFile(ArchiveFile.bytes(entry.key, utf8.encode(entry.value)));
  }
  if (image) {
    zip.addFile(
      ArchiveFile.bytes(
        'ppt/media/image.png',
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X8KkAAAAASUVORK5CYII=',
        ),
      ),
    );
  }
  return Uint8List.fromList(ZipEncoder().encode(zip));
}

void main() {
  setUp(WebAssetStore.clear);
  tearDown(WebAssetStore.clear);

  test(
    'PowerPoint-indeling en bronstijl blijven bewerkbaar en reizen door Markdown',
    () async {
      for (final (accent, font) in [
        ('E40520', 'Arial'),
        ('227859', 'Verdana'),
      ]) {
        final prepared = await PresentationImportService().prepare(
          _presentation(accent, font, image: true),
          filename: 'Source.pptx',
        );
        expect(prepared.failure, isNull);
        final source = prepared.prepared!;
        final outcome = source.build();
        final deck = outcome.deck;
        expect(deck.title, 'Edited heading');
        expect(outcome.problemSlides, isEmpty);
        expect(outcome.safetyFindings, isEmpty);
        expect(source.sourceDeck.theme!.fontFamily, font);
        expect(source.sourceDeck.theme!.accentColor, '#$accent');
        final service = MarkdownService();
        final reopened = service.parseDeck(service.generateDeck(deck))!;
        final frames = PositionedSlide.parse(
          reopened.slides.first.customMarkdown,
        )!;
        final cards = frames.frames.where((frame) => frame.fill == 0xFFEEEEEE);
        expect(cards.map((frame) => frame.x).toSet(), hasLength(3));
        expect(frames.blocks.any((b) => b.contains('Threshold note')), isTrue);
        final list = frames.blocks.firstWhere((b) => b.startsWith('Card 1'));
        expect(list, contains('• First  \nSecond'));
        expect(list, isNot(contains('• •')));
        expect(
          PositionedSlide.plainText(list),
          contains('4. Main item  \na) Nested item  \n5. Next item'),
        );
        final card = frames.frames.singleWhere(
          (frame) => frame.block == frames.blocks.indexOf(list),
        );
        expect(card.paragraphs[4].left, closeTo(.0375, .0001));
        expect(
          frames.frames
              .firstWhere((f) => f.paragraphs.isNotEmpty)
              .paragraphs
              .first
              .runs
              .first
              .font,
          font,
        );
        final last = PositionedSlide.parse(
          reopened.slides.last.customMarkdown,
        )!;
        expect(last.frames.first.kind, SlideFrameKind.image);
        expect(last.frames.first.x, lessThan(0));
        expect(last.frames.first.width, 1);
        expect(last.blocks.first, startsWith('![](mem:'));
        expect(last.blocks, contains('Threshold note'));
      }
    },
  );

  test(
    'het verlies van alleen een verloop staat na import bij de dia',
    () async {
      final prepared = await PresentationImportService().prepare(
        _presentation('E40520', 'Arial', gradientBackground: true),
        filename: 'Source.pptx',
      );
      final source = prepared.prepared!;
      final built = source.build();
      expect(built.problemSlides.single.sourceSlideNumber, 1);
      expect(built.problemSlides.single.issueDescriptions, [
        'Achtergrond: Niet overgenomen',
      ]);
      final markdown = MarkdownService();
      final slide = markdown
          .parseDeck(markdown.generateDeck(built.deck))!
          .slides
          .single;
      expect(slide.notes, contains('Achtergrond: Niet overgenomen'));
      expect(
        PositionedSlide.parse(slide.customMarkdown)!.blocks,
        contains('Threshold note'),
      );
    },
  );

  testWidgets('de diaweergave toont afzonderlijke tekstvakken en voettekst', (
    tester,
  ) async {
    final prepared = await tester.runAsync(
      () => PresentationImportService().prepare(
        _presentation('E40520', 'Arial', title: 'Editorial title'),
        filename: 'Source.pptx',
      ),
    );
    final input = prepared!.prepared!;
    final deck = input.build().deck;
    expect(deck.title, 'Editorial title');
    final profile = importedThemeProfile(
      input.sourceDeck.theme,
      name: 'Source',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 720,
            child: SlidePreviewWidget(
              slide: deck.slides.single,
              themeProfile: profile,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edited heading', findRichText: true), findsOneWidget);
    expect(find.text('Card 1', findRichText: true), findsOneWidget);
    expect(find.text('Card 3', findRichText: true), findsOneWidget);
    expect(find.text('Threshold note', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);

    Slide? edited;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FreeMarkdownEditor(
            slide: deck.slides.single,
            onUpdate: (slide) => edited = slide,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'Nieuwe titel');
    final layout = PositionedSlide.parse(edited!.customMarkdown)!;
    expect(edited!.title, 'Nieuwe titel');
    expect(layout.blocks.first, '# Nieuwe titel');
    expect(layout.frames.first.fill, 0xFFE40520);
    expect(layout.blocks, contains('Threshold note'));
  });
}
