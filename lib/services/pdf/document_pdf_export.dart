// Van exportbundel naar PDF-bytes.
//
// De schakel tussen `writeDocumentExport` en de PDF-lagen eronder: leest de
// *geprojecteerde* (geredigeerde) body uit de bundel, haalt de afbeeldingen op,
// zet het stijlprofiel om en levert de bytes.
//
// Deze functie schrijft zelf niets weg. Dat is opzet: het wegschrijven blijft in
// `writeDocumentExport`, het ene oppervlak dat als `SurfaceKind.audience`
// geregistreerd staat in `tool/check_audience_boundary.dart`. Zo blijft er één
// plek waar documentinhoud de map van de gebruiker verlaat.

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/chart.dart';
import '../../models/deck.dart' show TlpLevel, TlpLevelX;
import '../../models/page_size.dart';
import '../../models/settings.dart' show ThemeProfile;
import '../../theme/brand_logo.dart';
import '../../utils/bundled_asset.dart';
import '../../utils/log.dart';
import '../document_deck_bridge.dart';
import '../form_document_blocks.dart';
import '../document_chrome_template.dart';
import '../export_bundle.dart';
import '../export_metadata.dart';
import '../marp_html_service.dart' show HtmlImageResolver, MarpHtmlService;
import '../style_logo_bytes.dart';
import 'document_pdf_blocks.dart';
import 'document_pdf_font_assets.dart';
import 'document_pdf_renderer.dart';
import 'document_pdf_svg.dart';
import 'document_pdf_style.dart';
import 'markdown_to_pdf_blocks.dart';

/// Zet een mermaid-bron om in SVG.
///
/// De renderer daarvoor draait op een verborgen WebView en woont dus in de
/// schil; deze laag vraagt er alleen om. Levert `null` wanneer het diagram niet
/// gerenderd kan worden — dan valt het blok terug op zijn bron.
typedef MermaidSvgResolver = Future<String?> Function(String source);

/// Zet een TeX-formule om in SVG. Zelfde afspraak als [MermaidSvgResolver].
typedef MathSvgResolver = Future<String?> Function(String tex);

/// De teksten die de PDF-lagen nodig hebben maar niet zelf kennen.
///
/// De omzetting en de renderer zijn zuiver tekst-in, bytes-uit en dragen geen
/// vertalingen — hetzelfde patroon als `endnotesTitle` bij de LaTeX-export.
class DocumentPdfLabels {
  const DocumentPdfLabels({
    required this.footnotesTitle,
    required this.mathLabel,
    required this.mermaidLabel,
    required this.chartLabel,
  });

  final String footnotesTitle;

  /// De aanduiding boven een blok dat de PDF niet kan tekenen en daarom
  /// letterlijk toont.
  final String mathLabel;
  final String mermaidLabel;
  final String chartLabel;

  String labelFor(PdfVerbatimKind kind) => switch (kind) {
    PdfVerbatimKind.math => mathLabel,
    PdfVerbatimKind.mermaid => mermaidLabel,
    PdfVerbatimKind.chart => chartLabel,
  };
}

/// Hoe fijn het logo op het blad terechtkomt, en waar dat vandaan komt.
///
/// Een PDF is een drukbestand. Een beeldmerk dat op het scherm scherp oogt komt
/// er op papier uit met zijn eigen pixels erin, en dat is niets wat de export
/// kan repareren — het bestand hééft niet meer beeld. Wat de export wél kan is
/// het zeggen, met de maten erbij, zodat de gebruiker weet dat het aan het
/// bronbestand ligt en niet aan de export.
class LogoResolution {
  const LogoResolution({
    required this.pixelWidth,
    required this.pixelHeight,
    required this.dpi,
  });

  final int pixelWidth;
  final int pixelHeight;

  /// Beeldpunten per duim op de plek waar het logo komt te staan.
  final double dpi;

  /// Onder deze fijnheid ziet een lezer de pixels in drukwerk terug.
  ///
  /// Honderdvijftig is de gebruikelijke ondergrens voor drukwerk waar niemand
  /// van dichtbij naar kijkt; driehonderd is wat een drukker vraagt. De grens
  /// ligt hier op de ondergrens en niet op de wens: een waarschuwing die bij elk
  /// tweede document afgaat leest niemand meer.
  static const printFloor = 150.0;

  bool get isCoarse => dpi < printFloor;

  /// De maat waarop dit logo wél fijn genoeg zou zijn, in beeldpunten breed.
  int get advisedPixelWidth => (pixelWidth * printFloor / dpi).ceil();
}

/// Wat de export opleverde: de bytes, plus wat er niet in kon.
class DocumentPdfResult {
  const DocumentPdfResult(
    this.bytes, {
    this.unsupportedCharacters = const {},
    this.tablesTooWide = 0,
    this.logo,
  });

  final Uint8List bytes;

  /// De fijnheid van het geplaatste logo, of `null` als er geen logo is.
  final LogoResolution? logo;

  /// Het logo dat te grof is voor drukwerk, of `null` wanneer er niets aan de
  /// hand is.
  LogoResolution? get coarseLogo {
    final resolution = logo;
    return resolution != null && resolution.isCoarse ? resolution : null;
  }

  /// De tekens waarvoor geen enkele beschikbare snede een vorm had.
  ///
  /// Leeg is de normale uitkomst. Staat er iets in, dan is de PDF geschreven
  /// maar mist hij die tekens — en dan hoort de gebruiker dat te horen in plaats
  /// van het zelf te ontdekken. Zie [DocumentPdfFonts.unsupportedRunes].
  final Set<int> unsupportedCharacters;

  /// Het aantal tabellen dat ook op de kleinste toegestane letter niet op de
  /// bladbreedte paste, en waarvan de export dus woorden en waarden middenin
  /// heeft doorgehakt.
  ///
  /// Nul is de normale uitkomst. Staat er iets, dan is het bestand geschreven
  /// maar draagt het een tabel waarvan een lezer een hash of IP-adres niet meer
  /// kan overnemen — en dat hoort de gebruiker te horen in plaats van het zelf
  /// te ontdekken (#1789).
  final int tablesTooWide;

  bool get isComplete => unsupportedCharacters.isEmpty;
}

/// Bouwt de PDF voor het document in [bundle].
///
/// De inhoud komt uit `bundle.audience.deck` — de geprojecteerde body, nooit de
/// rauwe bron. [embedImage] is dezelfde resolver die de HTML-export gebruikt: hij
/// levert een `data:`-URI, waaruit hier de bytes komen die in het bestand
/// belanden.
Future<DocumentPdfResult> buildDocumentExportPdf(
  ExportBundle bundle, {
  required DocumentPdfLabels labels,
  List<ByteData> fallbackFonts = const [],
  HtmlImageResolver? embedImage,
  MermaidSvgResolver? renderMermaid,
  MathSvgResolver? renderMath,
  bool chapterPageBreak = false,
  bool cropMarks = false,
  PageSizeSpec? pageSize,
  PageMargins? pageMargins,
  ExportDocumentMetadata? metadata,
}) async {
  final deck = bundle.audience.deck;
  final body = stripFormMarkers(
    DocumentDeckBridge.deckToDocumentMarkdown(deck),
  );
  final theme = deck.themeProfile;
  final blocks = markdownToPdfBlocks(
    body,
    chapterPageBreak: chapterPageBreak,
    footnotesTitle: labels.footnotesTitle,
  );

  // De klasse (schreef/schreefloos) volgt de letter die de huisstijl vraagt,
  // niet de plaatsvervanger op het scherm (#2119).
  final fonts = await loadDocumentPdfTypefaces(
    theme.exportFontFamily,
    headingFamily: theme.exportDocumentHeadingFontFamily,
    fallbackFonts: fallbackFonts,
  );
  final images = await _resolveImages(blocks, embedImage);
  final style = DocumentPdfStyle.fromTheme(theme);
  final graphics = await _resolveGraphics(
    blocks,
    theme,
    style,
    renderMermaid: renderMermaid,
    renderMath: renderMath,
  );
  final logo = await _resolveLogo(theme.effectiveDocumentLogoPath, embedImage);
  // Eén gedeelde maat (#2462): `documentLogoWidthPt` is de papieren breedte
  // die scherm en voorvertoning al beloven. De oude rekensom (`size * 0.5`,
  // stil afgekapt op 72 pt) negeerde de terugval op `logoSize` en maakte
  // zelfs een groot logo hooguit 72 pt — daarom las een huisstijl op de
  // export niet.
  //
  // De begrenzingen die de band oplegt (aandeel van de tekstspiegel,
  // margehoogte) rekent de renderer op het blad zelf uit; hier staan ze
  // opnieuw, zodat de resolutiewaarschuwing over het kader praat dat er
  // ook echt komt.
  final size = pageSize ?? PageSizeSpec.a4;
  final margins = pageMargins ?? const PageMargins();
  final (trimWidthMm, _) = size.dimensions;
  final contentWidthPt = mmToPt(trimWidthMm - margins.leftMm - margins.rightMm);
  final logoAtCenter = theme.documentLogoPosition.endsWith('center');
  final logoAnchorX = theme.effectiveDocumentLogoAnchorX;
  final logoWidth = math.min(
    theme.documentLogoWidthPt,
    contentWidthPt *
        (logoAtCenter
            ? documentLogoWidthShare(logoAnchorX)
            : kDocumentBandLogoWidthShare),
  );
  final logoBoxHeight = math.min(
    logoWidth,
    documentBandLogoHeightBudgetPt(
      mmToPt(
        (theme.documentLogoPosition.startsWith('top')
                ? margins.topMm
                : margins.bottomMm) +
            margins.bleedMm,
      ),
      style.bodyFontSize,
    ),
  );

  final fields = documentChromeFields(deck);
  final headerText = resolveDocumentChromeTemplate(
    theme.documentHeaderText.trim(),
    fields,
  );
  final footerText = resolveDocumentChromeTemplate(
    theme.documentFooterText.trim(),
    fields,
  );
  // De twee opmaakrondes plus `document.save()` zijn het zwaarste stuk van de
  // export — op een document van honderd pagina's seconden puur CPU. Alles wat
  // de UI-isolate zelf nodig had (afbeeldingen, grafieken, logo, lettertypen)
  // is hierboven al tot bytes en structuren opgelost; vanaf hier is het puur
  // rekenen en hoort het in een eigen isolate. De te-brede-tabellen komen als
  // retourwaarde mee terug: een callback die `tablesTooWide` zou muteren,
  // muteert binnen de isolate alleen de gekopieerde omgeving — de teller hier
  // zou dan stil op nul blijven.
  final (bytes, tooWideTables) = await _offloadPdfLayout(() async {
    final tooWide = <PdfTableBlock>[];
    final pdf = await buildDocumentPdf(
      blocks,
      onTablesTooWide: tooWide.addAll,
      style: style,
      fonts: fonts,
      verbatimLabel: labels.labelFor,
      images: images,
      graphics: graphics,
      chrome: DocumentPdfChrome(
        headerText: headerText,
        footerText: footerText,
        showPageNumbers: theme.documentShowPageNumbers,
        tlpLabel: deck.tlp == TlpLevel.none ? '' : deck.tlp.label,
        tlpColor: deck.tlp == TlpLevel.none
            ? null
            : PdfColor.fromInt(0xFF000000 | (deck.tlp.foreground & 0xFFFFFF)),
        logo: logo,
        logoAtTop: theme.documentLogoPosition.startsWith('top'),
        logoAtRight: theme.documentLogoPosition.endsWith('right'),
        logoAtCenter: logoAtCenter,
        logoAnchorX: logoAnchorX,
        logoWidth: logoWidth,
      ),
      pageSize: pageSize,
      pageMargins: pageMargins,
      cropMarks: cropMarks,
      metadata: metadata,
    );
    return (pdf, tooWide);
  });
  final tablesTooWide = tooWideTables.length;

  return DocumentPdfResult(
    bytes,
    // Ook de tekst ín de tekeningen. Een tekening die getekend wordt is
    // helemaal zetbaar (zie [DocumentPdfFonts.svgTypesetting]), dus die voegt
    // hier niets toe; een tekening die dat niet was, is door haar bron
    // vervangen en die telt hierboven al mee. Toch meegewogen, want dit is de
    // plek die belooft te melden wat er niet gezet kon worden — en die belofte
    // hoort niet af te hangen van een regel die verderop staat.
    unsupportedCharacters: fonts.unsupportedRunes(
      [
        _textOf(blocks),
        for (final band in [headerText, footerText])
          for (final span in markdownToPdfSpans(band)) span.text,
        for (final graphic in graphics.values)
          if (graphic.svg case final svg?) svgTextContent(svg),
      ].join(' '),
    ),
    tablesTooWide: tablesTooWide,
    logo: logoResolutionOf(logo, boxWidth: logoWidth, boxHeight: logoBoxHeight),
  );
}

/// Hoe fijn een rasterlogo op het blad terechtkomt.
///
/// [boxWidth] en [boxHeight] vormen het kader waarin de band het logo met
/// `BoxFit.contain` plaatst (zie `_logo` in `document_pdf_renderer.dart`):
/// een breed logo raakt de breedte, een hoog logo de margehoogte. `null`
/// wanneer er geen logo is of de maat er niet uit te lezen viel.
LogoResolution? logoResolutionOf(
  Uint8List? bytes, {
  required double boxWidth,
  required double boxHeight,
}) {
  if (bytes == null || bytes.isEmpty || boxWidth <= 0 || boxHeight <= 0) {
    return null;
  }
  final int pixelWidth;
  final int pixelHeight;
  try {
    final image = pw.MemoryImage(bytes);
    pixelWidth = image.width ?? 0;
    pixelHeight = image.height ?? 0;
  } on Exception {
    return null;
  }
  if (pixelWidth <= 0 || pixelHeight <= 0) return null;
  // `contain`: de as die het kader het eerst raakt bepaalt de schaal.
  final placedWidth =
      pixelWidth * math.min(boxWidth / pixelWidth, boxHeight / pixelHeight);
  if (placedWidth <= 0) return null;
  return LogoResolution(
    pixelWidth: pixelWidth,
    pixelHeight: pixelHeight,
    dpi: pixelWidth / (placedWidth / 72),
  );
}

/// Haalt de bytes op van elke afbeelding die in de blokken voorkomt.
///
/// Een bron die niets oplevert wordt overgeslagen; de renderer zet er dan de
/// beschrijving neer in plaats van een gat (`_image` in
/// `document_pdf_widgets.dart`).
Future<Map<String, Uint8List>> _resolveImages(
  List<PdfBlock> blocks,
  HtmlImageResolver? embedImage,
) async {
  if (embedImage == null) return const {};
  final sources = <String>{};
  void walk(List<PdfBlock> list) {
    for (final block in list) {
      switch (block) {
        case PdfImageBlock(:final source):
          if (source.trim().isNotEmpty) sources.add(source);
        case PdfQuoteBlock(:final blocks):
          walk(blocks);
        case PdfListBlock(:final items):
          for (final item in items) {
            walk(item.blocks);
          }
        default:
          break;
      }
    }
  }

  walk(blocks);
  final images = <String, Uint8List>{};
  for (final source in sources) {
    final bytes = await _bytesOf(source, embedImage);
    if (bytes != null) images[source] = bytes;
  }
  return images;
}

/// Tekent wat er te tekenen valt: grafieken, mermaid-diagrammen en formules.
///
/// **Grafieken gaan zuiver in Dart.** `MarpHtmlService.chartSpecSvg` is dezelfde
/// generator die de HTML-export en de documentweergave gebruiken, dus er komt
/// geen vierde renderwereld bij — de PDF toont wat het scherm toont, van
/// dezelfde regels afgeleid.
///
/// **Mermaid en wiskunde komen van de aanroeper**, want hun renderers draaien op
/// een verborgen WebView en dat is schilwerk. Levert zo'n renderer niets op, dan
/// blijft het blok gewoon weg uit de kaart en valt het terug op zijn bron.
///
/// Op de *bron* gesleuteld, niet op volgorde: twee keer hetzelfde diagram in één
/// document wordt één keer gerenderd.
Future<Map<String, PdfRenderedGraphic>> _resolveGraphics(
  List<PdfBlock> blocks,
  ThemeProfile theme,
  DocumentPdfStyle style, {
  MermaidSvgResolver? renderMermaid,
  MathSvgResolver? renderMath,
}) async {
  final wanted = <String, PdfVerbatimKind>{};
  void wantSpans(Iterable<PdfSpan> spans) {
    for (final span in spans) {
      final key = span.text.trim();
      if (span.math && key.isNotEmpty) wanted[key] = PdfVerbatimKind.math;
    }
  }

  void walk(List<PdfBlock> list) {
    for (final block in list) {
      switch (block) {
        case PdfVerbatimBlock(:final source, :final kind):
          final key = source.trim();
          if (key.isNotEmpty) wanted[key] = kind;
        case PdfHeadingBlock(:final spans):
        case PdfParagraphBlock(:final spans):
          wantSpans(spans);
        case PdfTableBlock(:final rows):
          for (final row in rows) {
            for (final cell in row) {
              wantSpans(cell);
            }
          }
        case PdfTimelineBlock(:final events):
          for (final event in events) {
            wantSpans(event.marker);
            wantSpans(event.event);
            wantSpans(event.metadata ?? const []);
          }
        case PdfQuoteBlock(:final blocks):
          walk(blocks);
        case PdfListBlock(:final items):
          for (final item in items) {
            walk(item.blocks);
          }
        default:
          break;
      }
    }
  }

  walk(blocks);
  final graphics = <String, PdfRenderedGraphic>{};
  for (final entry in wanted.entries) {
    final svg = switch (entry.value) {
      PdfVerbatimKind.chart => _chartSvg(entry.key, theme),
      PdfVerbatimKind.mermaid => await renderMermaid?.call(entry.key),
      PdfVerbatimKind.math => await renderMath?.call(entry.key),
    };
    if (svg == null || svg.trim().isEmpty) continue;
    // Klaarmaken vóór het de renderer in gaat: de maat eraf en zelf uitgerekend,
    // en `currentColor` vervangen. Zie `document_pdf_svg.dart` voor waarom een
    // SVG die in een browser klopt hier anders scheef of onzichtbaar wordt.
    final prepared = prepareSvgForPdf(
      svg,
      // `toHex()` levert `#RRGGBBAA`; de doorzichtigheid hoort niet in een
      // SVG-kleur thuis en maakte er `#22222ff` van — een kleur die de lezer
      // niet kent, en een onbekende kleur tekent niets.
      inkHex: style.textColor.toHex().substring(0, 7),
      fontSizePt: style.bodyFontSize,
    );
    graphics[entry.key] = PdfRenderedGraphic.svg(
      prepared.svg,
      naturalWidth: prepared.size?.width,
      naturalHeight: prepared.size?.height,
    );
  }
  return graphics;
}

/// De SVG van één grafiekblok, of `null` als er niets te tekenen valt.
///
/// De grond is het papier en niet de kaartkleur van het scherm: de generator
/// kiest zijn inkt zo dat titel en legenda leesbaar blijven op de ondergrond die
/// je hem noemt, en in een PDF is dat wit.
String? _chartSvg(String source, ThemeProfile theme) {
  final spec = ChartSpec.parse(source);
  // Zonder inline cijfers geeft de generator een lege SVG terug — een leeg vlak
  // op papier, waar de bron tenminste nog leesbaar is. Dat gebeurt wanneer de
  // gegevens in een los `data/*.json` staan dat niet mee kon komen.
  if (!spec.hasInlineData) return null;
  return MarpHtmlService.chartSpecSvg(spec, theme, background: '#FFFFFF');
}

Future<Uint8List?> _resolveLogo(
  String? logoPath,
  HtmlImageResolver? embedImage,
) async {
  final path = logoPath?.trim();
  if (path == null || path.isEmpty) return null;
  // Het ingebouwde merk hoort bij de app en heeft geen projectmap nodig.
  if (isBundledAssetPath(path)) {
    final key = bundledAssetKey(path);
    if (BrandLogo.forAssetKey(key) == null) return null;
    try {
      final data = await rootBundle.load(key);
      return styleLogoFromBytes(Uint8List.sublistView(data));
    } catch (e) {
      logWarning('PDF-export: gebundeld documentlogo niet beschikbaar', e);
      return null;
    }
  }
  return embedImage == null ? null : _bytesOf(path, embedImage);
}

/// De bytes achter één bron, via de `data:`-URI die de resolver teruggeeft.
Future<Uint8List?> _bytesOf(String source, HtmlImageResolver embedImage) async {
  final uri = await embedImage(source);
  if (uri == null) return null;
  final comma = uri.indexOf(',');
  if (comma < 0 || !uri.startsWith('data:')) return null;
  // Alleen base64 — een `data:`-URI met platte tekst draagt geen afbeelding die
  // een PDF kan plaatsen (SVG hoort daar ook bij: `package:pdf` tekent geen SVG
  // zonder de losse `printing`-laag, die deze export niet heeft).
  if (!uri.substring(0, comma).contains(';base64')) return null;
  try {
    return base64Decode(uri.substring(comma + 1));
  } on FormatException {
    return null;
  }
}

/// Alle tekst die in het bestand terechtkomt, voor de dekkingscontrole van de
/// lettersneden.
String _textOf(List<PdfBlock> blocks) {
  final buffer = StringBuffer();
  void walk(List<PdfBlock> list) {
    for (final block in list) {
      switch (block) {
        case PdfHeadingBlock(:final spans):
        case PdfParagraphBlock(:final spans):
          for (final span in spans) {
            buffer.write(span.text);
          }
        case PdfCodeBlock(:final code):
          buffer.write(code);
        case PdfVerbatimBlock(:final source):
          buffer.write(source);
        case PdfTableBlock(:final rows):
          for (final row in rows) {
            for (final cell in row) {
              for (final span in cell) {
                buffer.write(span.text);
              }
            }
          }
        case PdfTimelineBlock(:final headers, :final events):
          buffer.writeAll(headers);
          for (final event in events) {
            for (final span in [
              ...event.marker,
              ...event.event,
              ...?event.metadata,
            ]) {
              buffer.write(span.text);
            }
          }
        case PdfQuoteBlock(:final blocks):
          walk(blocks);
        case PdfListBlock(:final items):
          for (final item in items) {
            walk(item.blocks);
          }
        default:
          break;
      }
    }
  }

  walk(blocks);
  return buffer.toString();
}

/// Draait de PDF-opmaak van de UI-isolate af. Het argument is een closure
/// (geen vooraf opgebouwde lijst) zodat de hele `_render`-keten — beide
/// opmaakrondes én `document.save()` — in de werk-isolate loopt. Op het web
/// bestaan isolates niet en is dit gewoon `Future.sync`, zoals
/// `ExportService._offload` het ook doet.
Future<R> _offloadPdfLayout<R>(FutureOr<R> Function() body) {
  if (kIsWeb) return Future.sync(body);
  return Isolate.run(body);
}
