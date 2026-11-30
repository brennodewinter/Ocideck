// ODT (OpenDocument Text, ISO 26300) export voor een plat-Markdown-document.
//
// Bouwt een ODT-ZIP uit de geprojecteerde body: bewerkbare OpenDocument-XML
// met koppen, alinea's, tabellen, lijsten, voetnoten en afbeeldingen.
// Headless: geen Flutter, geen IO — de aanroeper schrijft de bytes weg.
//
// Hergebruikt de `archive`-package (pubspec: `archive: ^4.6.0`) voor de
// ZIP-verpakking en de `markdown`-package via markdown_to_odt.dart voor de
// ODT-conversie. Geen nieuwe dependency.
//
// ODT-structuur:
//   mimetype              (oncompressed, eerste entry)
//   META-INF/manifest.xml
//   content.xml           (stijlen + body)
//   meta.xml              (documentmetadata)
//   Pictures/image-N.ext  (afbeeldingen)

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../../models/deck.dart' show TlpLevelX;
import '../../models/settings.dart';
import '../document_chrome_template.dart';
import '../document_export_service.dart' show projectedDocumentBodyForRendering;
import '../document_footnote_setup.dart';
import '../docx/svg_to_png.dart';
import '../export_bundle.dart';
import '../export_metadata.dart';
import '../marp_html_service.dart' show HtmlImageResolver;
import '../pdf/document_pdf_export.dart' show MermaidSvgResolver;
import 'markdown_to_odt.dart';
import '../../utils/hex_color.dart';
import '../../utils/xml_escape.dart';

/// Bouwt de ODT-bytes voor een document-export. Headless: geen IO.
///
/// De inhoud die de deur uit gaat komt uit [projectedDocumentBody] — de
/// geprojecteerde body via de bundel, nooit de rauwe bron. De
/// projectiegrens blijft intact: deze functie neemt een [ExportBundle] en
/// geen `Deck`.
///
/// [embedImage] levert per afbeeldingsbron een `data:`-URI op (dezelfde
/// callback als de HTML- en ePub-export). De ODT-builder parseert de
/// data-URI, haalt de ruwe bytes eruit, en slaat ze op als aparte bestanden
/// in de ZIP — niet als inline data-URI's, want LibreOffice verwacht
/// aparte bestanden in Pictures/.
Future<Uint8List> buildDocumentExportOdt(
  ExportBundle bundle, {
  ExportDocumentMetadata? metadata,
  bool chapterPageBreak = false,
  FootnotePlacement footnotePlacement = FootnotePlacement.page,
  String footnotesTitle = 'Noten',
  HtmlImageResolver? embedImage,
  MermaidSvgResolver? renderMermaid,
  String? sourcePath,
  String outputPath = '',
}) async {
  final body = projectedDocumentBodyForRendering(bundle);
  final meta = metadata ?? ExportDocumentMetadata.fromDeck(bundle.audience);
  final title = meta.displayTitle('Document');

  // 1. Markdown → ODT body-XML.
  final conversion = markdownToOdtBody(
    body,
    chapterPageBreak: chapterPageBreak,
    footnotesTitle: footnotesTitle,
    footnotePlacement: footnotePlacement,
  );
  var odtBody = conversion.body;

  final images = <_OdtImage>[];

  // 2. Mermaid-diagrammen rasteriseren naar PNG in Pictures/ (#2471).
  odtBody = await _processMermaid(
    odtBody,
    conversion.mermaidSources,
    renderMermaid,
    images,
  );

  // 3. Afbeeldingen: data-URI's → aparte bestanden in de ZIP.
  if (embedImage != null) {
    odtBody = await _processImages(odtBody, embedImage, images);
  }

  // 3. content.xml (stijlen + body).
  final chrome = resolveDocumentChrome(bundle.audience.deck);
  final content = _buildContentXml(
    odtBody,
    bundle.audience.deck.themeProfile,
    chrome,
  );

  // 4. meta.xml.
  final metaXml = _buildMetaXml(meta, title);

  // 5. manifest.xml.
  final manifest = _buildManifest(images);

  // 6. ZIP samenstellen.
  final archive = Archive();

  // mimetype moet de eerste entry zijn, zonder compressie.
  final mimetypeData = utf8.encode('application/vnd.oasis.opendocument.text');
  final mimetypeFile = ArchiveFile.bytes('mimetype', mimetypeData);
  mimetypeFile.compression = CompressionType.none;
  archive.add(mimetypeFile);

  void addText(String name, String content) {
    final data = utf8.encode(content);
    archive.add(ArchiveFile.bytes(name, data));
  }

  addText('META-INF/manifest.xml', manifest);
  addText('content.xml', content);
  addText('meta.xml', metaXml);

  for (final image in images) {
    archive.add(ArchiveFile.bytes('Pictures/${image.name}', image.bytes));
  }

  // Dart-deflate over alle XML en afbeeldingen is CPU-werk van seconden op
  // een groot document — niet op de UI-isolate. Het archief bouwen mag
  // blijven waar het is: dat is geheugenwerk, geen compressie.
  if (kIsWeb) return ZipEncoder().encodeBytes(archive);
  return Isolate.run(() => ZipEncoder().encodeBytes(archive));
}

/// Eén afbeelding in de ODT-ZIP.
class _OdtImage {
  const _OdtImage(this.name, this.bytes, this.mediaType);

  final String name;
  final Uint8List bytes;
  final String mediaType;
}

/// Vervang elke `OCIDECKMERMAID<i>END`-sentinel door een `draw:frame` met een
/// gerasteriseerde PNG in Pictures/. Lukt de render niet (of is er geen
/// [renderMermaid]), dan valt de sentinel terug op de mermaid-bron als
/// Preformatted_Text — dezelfde afspraak als de DOCX- en PDF-export.
Future<String> _processMermaid(
  String odtBody,
  List<String> sources,
  MermaidSvgResolver? renderMermaid,
  List<_OdtImage> images,
) async {
  var result = odtBody;
  for (var i = 0; i < sources.length; i++) {
    Uint8List? png;
    if (renderMermaid != null) {
      final svg = await renderMermaid(sources[i]);
      if (svg != null && svg.trim().isNotEmpty) png = await svgToPng(svg);
    }
    final String replacement;
    if (png == null) {
      replacement = sources[i]
          .split('\n')
          .map(
            (line) =>
                '<text:p text:style-name="Preformatted_Text">'
                '${xmlEscape(line)}</text:p>',
          )
          .join();
    } else {
      final name = 'mermaid-$i.png';
      images.add(_OdtImage(name, png, 'image/png'));
      replacement =
          '<text:p text:style-name="Standard">'
          '<draw:frame draw:style-name="Graphics" text:anchor-type="paragraph" '
          'svg:width="15cm" svg:height="auto" draw:z-index="0">'
          '<draw:image xlink:href="Pictures/$name" xlink:type="simple">'
          '<svg:title>Mermaid-diagram</svg:title>'
          '</draw:image>'
          '</draw:frame>'
          '</text:p>';
    }
    result = result.replaceAll('OCIDECKMERMAID${i}END', replacement);
  }
  return result;
}

/// Vervang alle `<draw:image xlink:href="...">` in [odtBody] door relatieve
/// paden en verzamel de bytes in [images]. Voor elke afbeeldingsbron wordt
/// [embedImage] aangeroepen om een `data:`-URI op te halen; die bytes worden
/// als apart bestand in de ZIP opgeslagen.
Future<String> _processImages(
  String odtBody,
  HtmlImageResolver embedImage,
  List<_OdtImage> images,
) async {
  final imgRegex = RegExp(
    r'<draw:image xlink:href="([^"]*)" xlink:type="simple">',
  );
  final matches = imgRegex.allMatches(odtBody).toList();
  if (matches.isEmpty) return odtBody;

  final seen = <String, String>{};
  var result = odtBody;

  for (final match in matches) {
    final src = match.group(1)!;
    final original = match.group(0)!;

    if (seen.containsKey(src)) {
      final odtPath = seen[src]!;
      result = result.replaceFirst(
        original,
        '<draw:image xlink:href="$odtPath" xlink:type="simple">',
      );
      continue;
    }

    final dataUri = src.startsWith('data:') ? src : await embedImage(src);
    if (dataUri == null) {
      result = result.replaceFirst(original, '');
      continue;
    }

    final parsed = _parseDataUri(dataUri);
    if (parsed == null) {
      result = result.replaceFirst(original, '');
      continue;
    }

    final ext = _extensionForMediaType(parsed.mediaType);
    final name = 'image-${images.length}.$ext';
    final odtPath = 'Pictures/$name';
    images.add(_OdtImage(name, parsed.bytes, parsed.mediaType));
    seen[src] = odtPath;

    result = result.replaceFirst(
      original,
      '<draw:image xlink:href="$odtPath" xlink:type="simple">',
    );
  }

  return result;
}

({Uint8List bytes, String mediaType})? _parseDataUri(String uri) {
  final comma = uri.indexOf(',');
  if (comma < 0) return null;
  final header = uri.substring(5, comma);
  final data = uri.substring(comma + 1);
  if (!header.contains('base64')) return null;
  final mime = header.split(';').first;
  try {
    final bytes = base64Decode(data);
    return (bytes: Uint8List.fromList(bytes), mediaType: mime);
  } on FormatException {
    return null;
  }
}

String _extensionForMediaType(String mediaType) => switch (mediaType) {
  'image/png' => 'png',
  'image/jpeg' => 'jpg',
  'image/gif' => 'gif',
  'image/svg+xml' => 'svg',
  'image/webp' => 'webp',
  _ => 'bin',
};

/// content.xml met automatic-styles, master-styles en body.
String _buildContentXml(
  String body,
  ThemeProfile theme,
  ({String header, String footer}) chrome,
) {
  final showPageNumbers = theme.documentShowPageNumbers;
  final buf = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<office:document-content '
      'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
      'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
      'xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" '
      'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
      'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
      'xmlns:xlink="http://www.w3.org/1999/xlink" '
      'xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" '
      'xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" '
      'office:version="1.2">',
    )
    ..writeln(
      _odtFontFaceDecls({
        theme.exportFontFamily,
        theme.exportDocumentHeadingFontFamily,
      }),
    )
    ..writeln('<office:automatic-styles>')
    ..writeln(_odtStyles(theme))
    ..writeln(_odtPageLayout(chrome, showPageNumbers: showPageNumbers))
    ..writeln('</office:automatic-styles>')
    ..writeln(_odtMasterStyles(chrome, showPageNumbers: showPageNumbers))
    ..writeln('<office:body>')
    ..writeln('<office:text>')
    ..write(body)
    ..writeln('</office:text>')
    ..writeln('</office:body>')
    ..writeln('</office:document-content>');
  return buf.toString();
}

/// meta.xml met documentmetadata (titel, auteur, taal, TLP, datum).
String _buildMetaXml(ExportDocumentMetadata meta, String title) {
  final now = DateTime.now().toUtc();
  final buf = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<office:document-meta '
      'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0" '
      'office:version="1.2">',
    )
    ..writeln('<office:meta>')
    ..writeln('<dc:title>${xmlEscape(title)}</dc:title>')
    ..writeln('<dc:creator>${xmlEscape(meta.documentAuthor)}</dc:creator>')
    ..writeln(
      '<dc:language>${xmlEscape(meta.language.isNotEmpty ? meta.language : "nl")}</dc:language>',
    )
    ..writeln(
      '<meta:creation-date>${now.toIso8601String().split(".").first}Z</meta:creation-date>',
    );
  if (meta.description.trim().isNotEmpty) {
    buf.writeln(
      '<dc:description>${xmlEscape(meta.description.trim())}</dc:description>',
    );
  }
  if (meta.keywords.trim().isNotEmpty) {
    buf.writeln('<dc:subject>${xmlEscape(meta.keywords.trim())}</dc:subject>');
  }
  if (meta.tlp.label.isNotEmpty) {
    buf.writeln(
      '<meta:user-defined meta:name="TLP">${xmlEscape(meta.tlp.label)}</meta:user-defined>',
    );
  }
  if (meta.hasUnreviewedAi) {
    buf.writeln(
      '<meta:user-defined meta:name="AI-drafted">contains AI-drafted text that no human has checked</meta:user-defined>',
    );
  }
  buf
    ..writeln('</office:meta>')
    ..writeln('</office:document-meta>');
  return buf.toString();
}

/// META-INF/manifest.xml — lijst alle bestanden in het pakket.
String _buildManifest(List<_OdtImage> images) {
  final buf = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<manifest:manifest '
      'xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" '
      'manifest:version="1.2">',
    )
    ..writeln(
      '<manifest:file-entry manifest:media-type="application/vnd.oasis.opendocument.text" manifest:full-path="/"/>',
    )
    ..writeln(
      '<manifest:file-entry manifest:media-type="text/xml" manifest:full-path="content.xml"/>',
    )
    ..writeln(
      '<manifest:file-entry manifest:media-type="text/xml" manifest:full-path="meta.xml"/>',
    );
  for (final img in images) {
    buf.writeln(
      '<manifest:file-entry manifest:media-type="${img.mediaType}" manifest:full-path="Pictures/${img.name}"/>',
    );
  }
  buf.writeln('</manifest:manifest>');
  return buf.toString();
}

/// De pagina-layout met de bandruimte voor kop en voet. Zonder
/// `style:header-footer-properties` kapt LibreOffice de band af op haar
/// minimale hoogte; met meerregelige chrome groeit hij mee (#3166).
String _odtPageLayout(
  ({String header, String footer}) chrome, {
  required bool showPageNumbers,
}) {
  final buf = StringBuffer()
    ..writeln('<style:page-layout style:name="OciDeckPageLayout">')
    ..writeln(
      '<style:page-layout-properties fo:page-width="21cm" '
      'fo:page-height="29.7cm" style:print-orientation="portrait" '
      'fo:margin-top="2.5cm" fo:margin-bottom="2.5cm" '
      'fo:margin-left="2cm" fo:margin-right="2cm"/>',
    );
  if (chrome.header.isNotEmpty) {
    buf.writeln(
      '<style:header-style><style:header-footer-properties '
      'fo:min-height="0.5cm" fo:margin-bottom="0.5cm"/></style:header-style>',
    );
  }
  if (chrome.footer.isNotEmpty || showPageNumbers) {
    buf.writeln(
      '<style:footer-style><style:header-footer-properties '
      'fo:min-height="0.5cm" fo:margin-top="0.5cm"/></style:footer-style>',
    );
  }
  buf.writeln('</style:page-layout>');
  return buf.toString();
}

/// De master-page die elke pagina van het document een kop- en/of voetband
/// geeft. ODF herhaalt `<style:header>`/`<style:footer>` vanzelf op elke
/// pagina — de inhoud zit eenmaal in het bestand (#3166).
String _odtMasterStyles(
  ({String header, String footer}) chrome, {
  required bool showPageNumbers,
}) {
  final hasFooter = chrome.footer.isNotEmpty || showPageNumbers;
  if (chrome.header.isEmpty && !hasFooter) {
    return '<office:master-styles>'
        '<style:master-page style:name="Standard" '
        'style:page-layout-name="OciDeckPageLayout"/>'
        '</office:master-styles>';
  }
  final buf = StringBuffer()
    ..writeln('<office:master-styles>')
    ..writeln(
      '<style:master-page style:name="Standard" '
      'style:page-layout-name="OciDeckPageLayout">',
    );
  void band(
    String element,
    String styleName,
    String text, {
    bool pageNumber = false,
  }) {
    buf.writeln('<style:$element>');
    if (text.isNotEmpty) {
      for (final line in text.split('\n')) {
        buf.writeln(
          '<text:p text:style-name="$styleName">'
          '${markdownToOdtInline(line)}</text:p>',
        );
      }
    }
    if (pageNumber) {
      buf.writeln(
        '<text:p text:style-name="FooterPageNumber">'
        '<text:page-number text:select-page="current">1</text:page-number>'
        '</text:p>',
      );
    }
    buf.writeln('</style:$element>');
  }

  if (chrome.header.isNotEmpty) band('header', 'Header', chrome.header);
  if (hasFooter) {
    band('footer', 'Footer', chrome.footer, pageNumber: showPageNumbers);
  }
  buf
    ..writeln('</style:master-page>')
    ..writeln('</office:master-styles>');
  return buf.toString();
}

/// De letterdeclaraties die `style:font-name` in de stijlen nodig heeft
/// (#2119). Eén per unieke naam; de namen zijn al gesaneerd door het profiel.
String _odtFontFaceDecls(Set<String> families) {
  final buf = StringBuffer('<office:font-face-decls>');
  for (final family in families) {
    final name = xmlAttr(family);
    buf.write(
      '<style:font-face style:name="$name" svg:font-family="&apos;$name&apos;"/>',
    );
  }
  buf.write('</office:font-face-decls>');
  return buf.toString();
}

/// ODT-stijlen voor de automatic-styles sectie. Definieert koppen, alinea's,
/// inline-opmaak, tabellen en lijsten die de converter refereert.
///
/// De default-paragraph-stijl en de kop-marges zorgen ervoor dat het document
/// ademt: alinea's hebben onderlinge ruimte en een kop blijft nooit wees
/// onderaan een pagina (`fo:keep-with-next`). Zonder deze zou alles tegen
/// elkaar plakken — issue #1917.
///
/// De kleuren komen uit het stijlprofiel van het document: broodtekstkleur op
/// de default-stijl, kopkleur op Heading_20_1 en subkop-accent op 2–6 (de
/// verdeling die de documentweergave en de HTML-/PDF-export ook hanteren),
/// en de tabelkop-vulling op Table_Header_Cell.
///
/// De letters komen er ook uit (#2119): [ThemeProfile.exportFontFamily] voor
/// de lopende tekst, [ThemeProfile.exportDocumentHeadingFontFamily] voor de
/// koppen — de letter die de huisstijl vraagt, niet de plaatsvervanger van
/// het scherm.
/// De lopende tekst in punten. Koppen blijven een percentage daarvan, zodat
/// ze meeschalen zonder een tweede absolute maat te krijgen. Een hele punt
/// schrijft `11pt`, een halve `11.5pt`.
String _odtBodyPoints(ThemeProfile theme) {
  final text = clampDocumentBodyFontSize(
    theme.documentBodyFontSize,
  ).toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

String _odtBandSize(ThemeProfile theme, bool header) {
  final size = theme.documentChromeFontSize(header);
  return size == null ? '80%' : '${size}pt';
}

String _odtPageNumberStyle(ThemeProfile theme) {
  final color = theme.documentBandTextColor;
  final bandColor = color == null ? '' : ' fo:color="#${hexRgbTriplet(color)}"';
  final fontFamily = xmlAttr(theme.exportFontFamily);
  return '''
<style:style style:name="FooterPageNumber" style:family="paragraph">
  <style:paragraph-properties fo:margin-bottom="0cm" fo:text-align="right"/>
  <style:text-properties style:font-name="$fontFamily" fo:font-size="${_odtBandSize(theme, false)}"$bandColor/>
</style:style>
''';
}

String _odtStyles(ThemeProfile t) {
  final bodyFont = 'style:font-name="${xmlAttr(t.exportFontFamily)}"';
  final headingFont =
      'style:font-name="${xmlAttr(t.exportDocumentHeadingFontFamily)}"';
  final text = '#${hexRgbTriplet(t.textColor)}';
  final accent = '#${hexRgbTriplet(t.accentColor)}';
  final heading = '#${hexRgbTriplet(t.effectiveDocumentHeadingColor)}';
  final subheading = '#${hexRgbTriplet(t.effectiveDocumentSubheadingColor)}';
  final tableHeader = '#${hexRgbTriplet(t.tableHeaderBackgroundColor)}';
  final tableHeaderText = '#${hexRgbTriplet(t.tableHeaderTextColor)}';
  final tableText = '#${hexRgbTriplet(t.tableTextColor)}';
  // LibreOffice past het standaard-lettertype toe via de alineastijl zelf.
  final bodyTextProperties =
      '<style:text-properties $bodyFont '
      'fo:font-size="${_odtBodyPoints(t)}pt" fo:color="$text" '
      'style:font-name-asian="Noto Sans CJK SC"/>';
  return '''
<style:default-style style:family="paragraph">
  <style:paragraph-properties fo:margin-bottom="0.3cm" fo:line-height="115%" fo:text-align="start" style:justify-single-word="false"/>
  $bodyTextProperties
</style:default-style>
<style:style style:name="Standard" style:family="paragraph" style:class="text">
  <style:paragraph-properties fo:margin-bottom="0.3cm" fo:line-height="115%"/>
  $bodyTextProperties
</style:style>
<style:style style:name="Header" style:family="paragraph">
  <style:paragraph-properties fo:margin-bottom="0cm"/>
  <style:text-properties fo:font-size="${_odtBandSize(t, true)}"/>
</style:style>
<style:style style:name="Footer" style:family="paragraph">
  <style:paragraph-properties fo:margin-bottom="0cm"/>
  <style:text-properties fo:font-size="${_odtBandSize(t, false)}"/>
</style:style>
${t.documentShowPageNumbers ? _odtPageNumberStyle(t) : ''}<style:style style:name="Heading_20_1" style:family="paragraph" style:next-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0.8cm" fo:margin-bottom="0.3cm" fo:keep-with-next="true"/>
  <style:text-properties $headingFont fo:font-size="170%" fo:font-weight="bold" fo:color="$heading" style:font-name-asian="Noto Sans CJK SC" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Heading_20_2" style:family="paragraph" style:next-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0.6cm" fo:margin-bottom="0.25cm" fo:keep-with-next="true"/>
  <style:text-properties $headingFont fo:font-size="140%" fo:font-weight="bold" fo:color="$subheading" style:font-name-asian="Noto Sans CJK SC" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Heading_20_3" style:family="paragraph" style:next-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0.5cm" fo:margin-bottom="0.2cm" fo:keep-with-next="true"/>
  <style:text-properties $headingFont fo:font-size="120%" fo:font-weight="bold" fo:color="$subheading" style:font-name-asian="Noto Sans CJK SC" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Heading_20_4" style:family="paragraph" style:next-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0.4cm" fo:margin-bottom="0.2cm" fo:keep-with-next="true"/>
  <style:text-properties $headingFont fo:font-size="110%" fo:font-weight="bold" fo:color="$subheading" style:font-name-asian="Noto Sans CJK SC" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Heading_20_5" style:family="paragraph" style:next-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0.3cm" fo:margin-bottom="0.15cm" fo:keep-with-next="true"/>
  <style:text-properties $headingFont fo:font-size="100%" fo:font-weight="bold" fo:color="$subheading" style:font-name-asian="Noto Sans CJK SC" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Heading_20_6" style:family="paragraph" style:next-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0.3cm" fo:margin-bottom="0.15cm" fo:keep-with-next="true"/>
  <style:text-properties $headingFont fo:font-size="100%" fo:font-weight="bold" fo:font-style="italic" fo:color="$subheading" style:font-name-asian="Noto Sans CJK SC" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Strong" style:family="text">
  <style:text-properties fo:font-weight="bold" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Emphasis" style:family="text">
  <style:text-properties fo:font-style="italic" style:font-style-asian="italic" style:font-style-complex="italic"/>
</style:style>
<style:style style:name="Strike" style:family="text">
  <style:text-properties style:text-line-through-style="solid" style:text-line-through-type="single"/>
</style:style>
<style:style style:name="Source_Text" style:family="text">
  <style:text-properties style:font-name="Liberation Mono" fo:font-family="Liberation Mono" style:font-name-asian="Liberation Mono" style:font-name-complex="Liberation Mono"/>
</style:style>
<style:style style:name="Preformatted_Text" style:family="paragraph" style:parent-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-top="0cm" fo:margin-bottom="0.4cm" fo:background-color="transparent" fo:line-height="100%"/>
  <style:text-properties style:font-name="Liberation Mono" fo:font-family="Liberation Mono" style:font-name-asian="Liberation Mono" style:font-name-complex="Liberation Mono" fo:font-size="90%"/>
</style:style>
<style:style style:name="Quote" style:family="paragraph" style:parent-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:margin-left="1cm" fo:margin-right="1cm" fo:margin-top="0.4cm" fo:margin-bottom="0.4cm" fo:text-indent="0cm" style:justify-single-word="false"/>
  <style:text-properties fo:font-style="italic" style:font-style-asian="italic" style:font-style-complex="italic"/>
</style:style>
<style:style style:name="Horizontal_Line" style:family="paragraph" style:parent-style-name="Standard" style:class="text">
  <style:paragraph-properties fo:border-bottom="0.5pt solid #000000" fo:padding="0cm" fo:margin-top="0.4cm" fo:margin-bottom="0.4cm"/>
</style:style>
<style:style style:name="Table_Header_Cell" style:family="table-cell">
  <style:table-cell-properties fo:background-color="$tableHeader"/>
</style:style>
<style:style style:name="Table_20_Heading" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-bottom="0cm"/>
  <style:text-properties fo:font-weight="bold" fo:color="$tableHeaderText" style:font-weight-asian="bold" style:font-weight-complex="bold"/>
</style:style>
<style:style style:name="Table_20_Contents" style:family="paragraph" style:parent-style-name="Standard">
  <style:paragraph-properties fo:margin-bottom="0cm"/>
  <style:text-properties fo:color="$tableText"/>
</style:style>
<style:style style:name="Table_20_Center" style:family="paragraph" style:parent-style-name="Table_20_Contents">
  <style:paragraph-properties fo:text-align="center" style:justify-single-word="false"/>
</style:style>
<style:style style:name="Table_20_Right" style:family="paragraph" style:parent-style-name="Table_20_Contents">
  <style:paragraph-properties fo:text-align="end" style:justify-single-word="false"/>
</style:style>
<style:style style:name="Graphics" style:family="graphic">
  <style:graphic-properties text:anchor-type="paragraph" svg:x="0cm" svg:y="0cm" style:wrap="none" style:vertical-pos="top" style:vertical-rel="paragraph" style:horizontal-pos="center" style:horizontal-rel="paragraph"/>
</style:style>
<text:list-style text:name="Ordered_List">
  <text:list-level-style-number text:level="1" text:style-name="Number" style:num-format="1." text:start-value="1"/>
  <text:list-level-style-number text:level="2" text:style-name="Number" style:num-format="a." text:start-value="1"/>
  <text:list-level-style-number text:level="3" text:style-name="Number" style:num-format="i." text:start-value="1"/>
  <text:list-level-style-number text:level="4" text:style-name="Number" style:num-format="1." text:start-value="1"/>
  <text:list-level-style-number text:level="5" text:style-name="Number" style:num-format="a." text:start-value="1"/>
  <text:list-level-style-number text:level="6" text:style-name="Number" style:num-format="i." text:start-value="1"/>
  <text:list-level-style-number text:level="7" text:style-name="Number" style:num-format="1." text:start-value="1"/>
  <text:list-level-style-number text:level="8" text:style-name="Number" style:num-format="a." text:start-value="1"/>
  <text:list-level-style-number text:level="9" text:style-name="Number" style:num-format="i." text:start-value="1"/>
  <text:list-level-style-number text:level="10" text:style-name="Number" style:num-format="1." text:start-value="1"/>
</text:list-style>
<style:style style:name="Link" style:family="text">
  <style:text-properties fo:color="$accent" style:text-underline-style="solid" style:text-underline-type="single"/>
</style:style>
''';
}

/// Voor tests: de ODT-bytes bouwen met vaste parameters.
@visibleForTesting
Future<Uint8List> buildDocumentExportOdtForTesting(
  ExportBundle bundle, {
  ExportDocumentMetadata? metadata,
  bool chapterPageBreak = false,
  FootnotePlacement footnotePlacement = FootnotePlacement.page,
  String footnotesTitle = 'Noten',
  HtmlImageResolver? embedImage,
}) => buildDocumentExportOdt(
  bundle,
  metadata: metadata,
  chapterPageBreak: chapterPageBreak,
  footnotePlacement: footnotePlacement,
  footnotesTitle: footnotesTitle,
  embedImage: embedImage,
);
