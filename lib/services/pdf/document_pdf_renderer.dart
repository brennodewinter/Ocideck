// Het document als PDF-bestand: bladzijden, banden, snijtekens, bladwijzers.
//
// Dit is de laag die pagineert. Alles wat er binnenkomt is al beslist
// (`document_pdf_blocks.dart`) en al getekend (`document_pdf_widgets.dart`);
// hier krijgt het een vel, een marge en een volgorde.
//
// **Waarom twee opmaakrondes.** Een inhoudsopgave staat vooraan en noemt
// bladzijden die pas verderop worden bepaald — hetzelfde probleem waarvoor
// LaTeX zijn `.aux`-bestand heeft en waarom je een LaTeX-document twee keer
// compileert. De eerste ronde maakt het document op en onthoudt op welk blad
// elke kop landde; de tweede zet die nummers in de inhoudsopgave. Dat de opmaak
// tussen de rondes niet verschuift, is geen hoop maar bouw: de kolom met
// nummers heeft in beide rondes dezelfde breedte (zie `_tocEntry`).

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/page_size.dart';
import '../../utils/log.dart';
import '../export_metadata.dart';
import 'document_pdf_blocks.dart';
import 'document_pdf_fonts.dart';
import 'document_pdf_style.dart';
import 'document_pdf_table_widths.dart';
import 'document_pdf_widgets.dart';
import 'markdown_to_pdf_blocks.dart';

/// De band boven en onder elke bladzijde: vrije tekst, bladzijdenummer, de
/// classificatie-aanduiding en het logo.
///
/// De teksten komen al ingevuld binnen — tokens zijn vervangen en, belangrijker,
/// ze zijn al door de privacyprojectie gegaan (`privacy_projection.dart` doet
/// dat voor de kop- en voettekst van het stijlprofiel). Deze laag zet ze neer,
/// ze bedenkt er niets bij.
class DocumentPdfChrome {
  const DocumentPdfChrome({
    this.headerText = '',
    this.footerText = '',
    this.showPageNumbers = false,
    this.tlpLabel = '',
    this.tlpColor,
    this.logo,
    this.logoAtTop = false,
    this.logoAtRight = true,
    this.logoAtCenter = false,
    this.logoAnchorX = 0.5,
    this.logoWidth = 24,
  });

  final String headerText;
  final String footerText;
  final bool showPageNumbers;

  /// De classificatie-aanduiding (TLP), of leeg wanneer het document er geen
  /// draagt. Staat rechtsonder, net als in de HTML-export.
  final String tlpLabel;
  final PdfColor? tlpColor;

  final Uint8List? logo;
  final bool logoAtTop;
  final bool logoAtRight;
  final bool logoAtCenter;
  final double logoAnchorX;

  /// Hoe breed het logo op het blad staat, in punten. De hoogte volgt uit de
  /// beeldverhouding (zie [_logo]); een breed logo wordt dus niet op zijn
  /// natuurlijke pixelmaat neergezet, wat het vóór deze maat op de band deed —
  /// uitgerekt en korrelig. Spiegelt de HTML-export, die de logo-grootte ook
  /// als breedte gebruikt met een afgeleide hoogtegrens.
  final double logoWidth;

  bool get hasHeader =>
      headerText.trim().isNotEmpty || (logo != null && logoAtTop);

  bool get hasFooter =>
      footerText.trim().isNotEmpty ||
      showPageNumbers ||
      tlpLabel.trim().isNotEmpty ||
      (logo != null && !logoAtTop);
}

/// Bouwt het PDF-bestand voor een document en geeft de bytes terug.
///
/// [verbatimLabel] en [tocTitle] komen van de aanroeper omdat deze laag geen
/// vertalingen kent — hetzelfde patroon als de LaTeX-export met zijn
/// `endnotesTitle`.
Future<Uint8List> buildDocumentPdf(
  List<PdfBlock> blocks, {
  required DocumentPdfStyle style,
  required DocumentPdfFonts fonts,
  required String Function(PdfVerbatimKind kind) verbatimLabel,
  Map<String, Uint8List> images = const {},
  Map<String, PdfRenderedGraphic> graphics = const {},
  DocumentPdfChrome chrome = const DocumentPdfChrome(),
  PageSizeSpec? pageSize,
  PageMargins? pageMargins,
  bool cropMarks = false,
  ExportDocumentMetadata? metadata,
  // De tabellen die ook op de kleinste letter niet passen. Een terugroep en
  // geen retourwaarde, zodat de bestaande aanroepers ongemoeid blijven.
  void Function(List<PdfTableBlock> tables)? onTablesTooWide,
}) async {
  final size = pageSize ?? PageSizeSpec.a4;
  final margins = pageMargins ?? const PageMargins();
  final headings = headingEntriesOf(blocks);
  final needsSecondPass = blocks.any((b) => b is PdfTocBlock);

  final headingPages = <int, int>{};
  if (needsSecondPass) {
    // Eerste ronde: alleen om te weten te komen waar de koppen landen. De
    // bytes gooien we weg — het gaat om wat het opmaken heeft uitgerekend.
    await _render(
      blocks,
      style: style,
      fonts: fonts,
      headings: headings,
      verbatimLabel: verbatimLabel,
      images: images,
      graphics: graphics,
      chrome: chrome,
      size: size,
      margins: margins,
      cropMarks: cropMarks,
      metadata: metadata,
      onHeadingLaidOut: (index, page) => headingPages[index] = page,
    );
  }

  return _render(
    blocks,
    style: style,
    fonts: fonts,
    headings: headings,
    verbatimLabel: verbatimLabel,
    images: images,
    graphics: graphics,
    chrome: chrome,
    size: size,
    margins: margins,
    cropMarks: cropMarks,
    metadata: metadata,
    headingPages: headingPages,
    onTablesTooWide: onTablesTooWide,
  );
}

Future<Uint8List> _render(
  List<PdfBlock> blocks, {
  required DocumentPdfStyle style,
  required DocumentPdfFonts fonts,
  required List<PdfHeadingEntry> headings,
  required String Function(PdfVerbatimKind kind) verbatimLabel,
  required Map<String, Uint8List> images,
  required Map<String, PdfRenderedGraphic> graphics,
  required DocumentPdfChrome chrome,
  required PageSizeSpec size,
  required PageMargins margins,
  required bool cropMarks,
  ExportDocumentMetadata? metadata,
  Map<int, int> headingPages = const {},
  void Function(int index, int page)? onHeadingLaidOut,
  // De tabellen die ook op de kleinste letter niet passen. Een terugroep en
  // geen retourwaarde, zodat de bestaande aanroepers ongemoeid blijven.
  void Function(List<PdfTableBlock> tables)? onTablesTooWide,
}) async {
  final document = pw.Document(
    title: metadata?.title,
    author: metadata?.documentAuthor,
    subject: metadata?.description,
    keywords: metadata?.keywords,
    creator: metadata?.creator,
    producer: metadata?.producer,
    // De bladwijzerboom staat open zodra de lezer het bestand opent: in een
    // document van enige lengte is dat de snelste weg naar het hoofdstuk dat je
    // zoekt, en een dichtgeklapt zijpaneel vindt niemand uit zichzelf.
    pageMode: headings.isEmpty ? PdfPageMode.none : PdfPageMode.outlines,
  );

  final pageTheme = _pageTheme(
    style: style,
    fonts: fonts,
    size: size,
    margins: margins,
    cropMarks: cropMarks,
  );
  late final DocumentPdfWidgets builder;
  final headerSpans = markdownToPdfSpans(chrome.headerText);
  final footerSpans = markdownToPdfSpans(chrome.footerText);
  final logo = _logoImage(chrome.logo);
  double bodyHeight(pw.Context context) {
    var height = pageTheme.pageFormat.availableHeight;
    for (final top in [true, false]) {
      if (top ? !chrome.hasHeader : !chrome.hasFooter) continue;
      final band = _band(
        context,
        chrome,
        style,
        fonts,
        builder,
        spans: top ? headerSpans : footerSpans,
        logo: logo,
        top: top,
      );
      band.layout(
        context,
        pw.BoxConstraints(maxWidth: pageTheme.pageFormat.availableWidth),
      );
      height -= band.box!.height;
    }
    return height;
  }

  builder = DocumentPdfWidgets(
    style: style,
    fonts: fonts,
    headings: headings,
    verbatimLabel: verbatimLabel,
    // Ruim onder de bladspiegel: de banden boven en onder eten er nog van, en
    // een afbeelding die net niet past kan `MultiPage` nergens kwijt.
    maxImageWidth: pageTheme.pageFormat.availableWidth,
    maxImageHeight: pageTheme.pageFormat.availableHeight * 0.8,
    images: images,
    graphics: graphics,
    headingPages: headingPages,
    onHeadingLaidOut: onHeadingLaidOut,
    pageBodyHeight: bodyHeight,
  );
  if (onTablesTooWide != null) {
    final tooWide = pdfTablesThatCannotFit(
      blocks: blocks,
      tableWidth: pageTheme.pageFormat.availableWidth,
      fontSize: style.bodyFontSize,
      cellPadding: style.tableCellPadding,
    );
    if (tooWide.isNotEmpty) onTablesTooWide(tooWide);
  }

  // Eén keer ontleden en één keer inlezen, niet per bladzijde: de band wordt
  // voor élk blad opnieuw gebouwd. Een logo dat daarbij telkens een nieuwe
  // `MemoryImage` werd, kreeg per blad een eigen object in het bestand — bij een
  // notitie van vijfentwintig bladzijden een kwart van de omvang aan
  // vijfentwintig identieke plaatjes.
  document.addPage(
    pw.MultiPage(
      pageTheme: pageTheme,
      // De veiligheidsgrens uit `package:pdf` is twintig bladzijden per
      // enkele widget — bedoeld om een oneindige opmaaklus te vangen, niet om
      // de lengte van een document te beperken. Een lange tabel, een alinea
      // met `TextOverflow.span` of een inhoudsopgave met honderden koppen
      // kan legitiem meer dan twintig bladzijden beslaan; de standaardwaarde
      // slaat dan de hele export stuks (zie `PdfTooBigPageException`).
      // Geen praktisch maximum: een miljoen bladzijden voor één widget is
      // onbereikbaar voor elk echt document, maar vangt een echte lus af.
      maxPages: 1000000,
      header: chrome.hasHeader
          ? (context) => _band(
              context,
              chrome,
              style,
              fonts,
              builder,
              spans: headerSpans,
              logo: logo,
              top: true,
            )
          : null,
      footer: chrome.hasFooter
          ? (context) => _band(
              context,
              chrome,
              style,
              fonts,
              builder,
              spans: footerSpans,
              logo: logo,
              top: false,
            )
          : null,
      build: (context) => builder.build(blocks),
    ),
  );

  return Uint8List.fromList(await document.save());
}

/// Het vel: het formaat plus de afloop, met de tekstspiegel op zijn plek.
///
/// Bij afloop wordt het blad rondom [PageMargins.bleedMm] groter dan het
/// gekozen formaat, en schuift de marge evenveel op — precies zoals
/// [PageMargins.latexGeometry] het voor LaTeX en `cssMargin` het voor de
/// HTML-afdruk doet. Eén afspraak, drie uitvoerpaden.
pw.PageTheme _pageTheme({
  required DocumentPdfStyle style,
  required DocumentPdfFonts fonts,
  required PageSizeSpec size,
  required PageMargins margins,
  required bool cropMarks,
}) {
  final (trimWidthMm, trimHeightMm) = size.dimensions;
  final bleed = margins.bleedMm;
  final format = PdfPageFormat(
    mmToPt(trimWidthMm + bleed * 2),
    mmToPt(trimHeightMm + bleed * 2),
    marginTop: mmToPt(margins.topMm + bleed),
    marginBottom: mmToPt(margins.bottomMm + bleed),
    marginLeft: mmToPt(margins.leftMm + bleed),
    marginRight: mmToPt(margins.rightMm + bleed),
  );
  final drawCropMarks = cropMarks && margins.hasBleed;
  return pw.PageTheme(
    pageFormat: format,
    theme: fonts.themeData(
      fontSize: style.bodyFontSize,
      color: style.textColor,
    ),
    buildBackground: drawCropMarks
        ? (context) => _cropMarks(format, mmToPt(bleed))
        : null,
  );
}

/// De snijtekens rond het uiteindelijke formaat.
///
/// Alleen zinvol mét afloop: zonder afloop valt de snijlijn samen met de rand
/// van het blad en zouden de tekens ín het drukwerk staan. Dezelfde voorwaarde
/// als in de LaTeX-preamble, en de HTML-afdruk belooft ze helemaal niet — geen
/// browser kent `marks` uit CSS Paged Media.
pw.Widget _cropMarks(PdfPageFormat format, double bleed) {
  const markLength = 8.0;
  const gap = 3.0;
  const thickness = 0.3;
  final right = format.width - bleed;
  final bottom = format.height - bleed;
  return pw.FullPage(
    ignoreMargins: true,
    child: pw.CustomPaint(
      size: PdfPoint(format.width, format.height),
      painter: (canvas, pdfSize) {
        canvas
          ..setStrokeColor(PdfColors.black)
          ..setLineWidth(thickness);
        // De PDF telt van onderaf; de vier hoeken krijgen elk een horizontaal
        // en een verticaal streepje, met een tussenruimte zodat ze het
        // drukwerk zelf niet raken.
        for (final x in [bleed, right]) {
          for (final y in [bleed, bottom]) {
            final flipped = format.height - y;
            final inwardX = x == bleed ? -1.0 : 1.0;
            final inwardY = flipped < format.height / 2 ? 1.0 : -1.0;
            canvas
              ..drawLine(
                x + inwardX * gap,
                flipped,
                x + inwardX * (gap + markLength),
                flipped,
              )
              ..drawLine(
                x,
                flipped + inwardY * gap,
                x,
                flipped + inwardY * (gap + markLength),
              );
          }
        }
        canvas.strokePath();
      },
    ),
  );
}

/// De band boven of onder de bladzijde.
pw.Widget _band(
  pw.Context context,
  DocumentPdfChrome chrome,
  DocumentPdfStyle style,
  DocumentPdfFonts fonts,
  DocumentPdfWidgets builder, {
  required List<PdfSpan> spans,
  required pw.ImageProvider? logo,
  required bool top,
}) {
  // Twee begrenzingen die de papieren werkelijkheid oplegt: de kopregel moet
  // ruimte houden (aandeel van de tekstspiegel) en de band mag de marge niet
  // overstijgen (hoogtebudget). `package:pdf` zou een breder beeld gewoon
  // tekenen — tot over de tekst heen.
  final bandWidth = context.page.pageFormat.availableWidth;
  final logoWidthShare = chrome.logoAtCenter
      ? documentLogoWidthShare(chrome.logoAnchorX)
      : kDocumentBandLogoWidthShare;
  final logoWidth = math.min(chrome.logoWidth, bandWidth * logoWidthShare);
  final logoHeight = math.min(
    logoWidth,
    documentBandLogoHeightBudgetPt(
      top
          ? context.page.pageFormat.marginTop
          : context.page.pageFormat.marginBottom,
      style.bodyFontSize,
    ),
  );
  final showLogo = logo != null && chrome.logoAtTop == top && logoHeight > 0;
  final textStyle = pw.TextStyle(
    fontSize: style.bandSize,
    color: style.bandTextColor,
  );
  final bandFontSize =
      (top ? style.headerFontSize : style.footerFontSize) ?? style.bandSize;
  // Keep room for body content even when a profile contains a very long band.
  final maxLines = math.max(
    1,
    (context.page.pageFormat.availableHeight / (4 * bandFontSize * 1.5))
        .floor(),
  );
  final children = <pw.Widget>[
    if (showLogo && !chrome.logoAtCenter && !chrome.logoAtRight)
      _logo(logo, logoWidth, logoHeight)
    else
      pw.SizedBox(),
    pw.Expanded(
      child: builder.bandText(
        spans,
        style: textStyle.copyWith(fontSize: bandFontSize),
        maxLines: maxLines,
      ),
    ),
    if (!top && chrome.showPageNumbers)
      pw.Text('${context.pageNumber}', style: textStyle),
    if (!top && chrome.tlpLabel.trim().isNotEmpty)
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 8),
        child: _tlpBadge(chrome, style, fonts),
      ),
    if (showLogo && !chrome.logoAtCenter && chrome.logoAtRight)
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 8),
        child: _logo(logo, logoWidth, logoHeight),
      ),
  ];
  final row = pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: children,
  );
  return pw.Container(
    margin: pw.EdgeInsets.only(
      bottom: top ? style.bodyFontSize * 0.8 : 0,
      top: top ? 0 : style.bodyFontSize * 0.8,
    ),
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    decoration: pw.BoxDecoration(
      color: style.bandBackgroundColor,
      border: pw.Border(
        top: top
            ? pw.BorderSide.none
            : pw.BorderSide(color: style.bandTextColor, width: 0.3),
        bottom: top
            ? pw.BorderSide(color: style.bandTextColor, width: 0.3)
            : pw.BorderSide.none,
      ),
    ),
    child: showLogo && chrome.logoAtCenter
        ? pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              _centeredLogo(
                logo,
                logoWidth,
                logoHeight,
                bandWidth,
                chrome.logoAnchorX,
              ),
              if (spans.isNotEmpty || !top) row,
            ],
          )
        : row,
  );
}

/// De TLP-markering als badge: zwarte achtergrond, monospace-letters in de
/// officiële TLP-kleur. Spiegelt de schermweergave (_TlpOverlay in overlays.dart)
/// en voldoet aan FIRST TLP 2.0, die de markering op zwart vereist (#1725).
pw.Widget _tlpBadge(
  DocumentPdfChrome chrome,
  DocumentPdfStyle style,
  DocumentPdfFonts fonts,
) => pw.Container(
  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
  decoration: pw.BoxDecoration(
    color: PdfColors.black,
    borderRadius: pw.BorderRadius.circular(2),
  ),
  child: pw.Text(
    chrome.tlpLabel,
    style: pw.TextStyle(
      font: fonts.mono,
      fontSize: style.bandSize * 0.92,
      fontWeight: pw.FontWeight.bold,
      color: chrome.tlpColor ?? PdfColors.white,
      letterSpacing: 0.4,
    ),
  ),
);

/// Het logo als afbeelding, of `null` wanneer de bytes er geen dragen.
///
/// Een `.svg` komt hier wél binnen — de afbeeldingsresolver laat dat formaat
/// door — maar de rasterlezer maakt er niets van en gooit. Zonder deze `try`
/// kost één ongelukkig gekozen logobestand de hele export; nu blijft het
/// document staan en ontbreekt alleen het beeldmerk.
pw.ImageProvider? _logoImage(Uint8List? bytes) {
  if (bytes == null || bytes.isEmpty) return null;
  try {
    return pw.MemoryImage(bytes);
  } on Exception catch (error) {
    logWarning('DocumentPdf: logo kon niet gelezen worden', error);
    return null;
  }
}

pw.Widget _logo(pw.ImageProvider image, double width, double height) =>
    pw.Image(
      image,
      // Beide assen begrensd, met `contain`: het logo schaalt binnen het
      // `width` × `height`-kader naar zijn beeldverhouding. Een breed logo
      // pakt de breedte als bindende maat (hoogte = width / verhouding),
      // een hoog logo de margehoogte uit [height]. Vóór deze begrenzing
      // kreeg het logo in een `pw.Row` een onbegrensde breedte, viel het
      // terug op zijn natuurlijke pixelmaat (250 × 59 pt, 72 ppi) en stond
      // het uitgerekt over de band.
      width: width,
      height: height,
      fit: pw.BoxFit.contain,
    );

pw.Widget _centeredLogo(
  pw.ImageProvider image,
  double width,
  double height,
  double bandWidth,
  double anchor,
) {
  final drawableWidth = math.min(width, height * image.width! / image.height!);
  // Align verdeelt alleen de ruimte naast het getekende beeld. Schaal de
  // afwijking van het midden daarom naar die vrije breedte.
  final alignmentX =
      (1 - 2 * anchor) * drawableWidth / (bandWidth - drawableWidth);
  return pw.Align(
    alignment: pw.Alignment(alignmentX, 0),
    child: _logo(image, width, height),
  );
}
