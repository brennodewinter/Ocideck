import 'privacy_disposition.dart';

import 'package:app_appearance/app_appearance.dart' as foundation;

import 'privacy_finding.dart';
import '../services/privacy/privacy_regions.dart';
import 'ai_settings.dart';
import 'libreplan_settings.dart';
import 'chart.dart' show normalizeChartColor;
import 'checklist_template.dart';
import 'library_folder.dart';
import 'page_size.dart';
import 'recent_file.dart';
import 'storage_connection.dart';
import 'git_settings.dart';
import 's3_settings.dart';
import 'webdav_settings.dart';
import '../utils/sanitize_svg.dart';

export 'ai_settings.dart';
export 'libreplan_settings.dart';
export 'checklist_template.dart';
export 'library_folder.dart';
export 'recent_file.dart';
export 'git_settings.dart';
export 's3_settings.dart';
export 'webdav_settings.dart';

part 'parts/app_appearance_profile.dart';
part 'parts/cockpit_color_scheme.dart';
part 'parts/theme_profile_presets.dart';
part 'parts/app_settings.dart';

/// Glyph used for unordered (bullet) list markers. [dot] is the classic
/// typographic bullet, [paw] is OciDeck's mascot, and [customSvg] uses the
/// sanitised SVG embedded in [ThemeProfile.customBulletSvg]. The theme picks a
/// default; a slide may override it (see `Slide.bulletMarkerOverride`).
enum BulletMarker { dot, paw, customSvg }

/// Stable spelling used in JSON and Markdown. Dart enum values use lower
/// camel-case, while the portable file format uses snake_case.
String bulletMarkerToken(BulletMarker marker) => switch (marker) {
  BulletMarker.dot => 'dot',
  BulletMarker.paw => 'paw',
  BulletMarker.customSvg => 'custom_svg',
};

BulletMarker? bulletMarkerFromToken(Object? raw) => switch (raw) {
  'dot' => BulletMarker.dot,
  'paw' => BulletMarker.paw,
  'custom_svg' || 'customSvg' => BulletMarker.customSvg,
  _ => null,
};

/// Shared activation/animation duration (ms) that animated slide types
/// (timeline, cockpit) inherit from the theme when a slide sets no own value.
/// One knob drives both so a timeline builds up over the same span as a
/// cockpit. The ceiling matches the per-type maxima (30s); a slide that wants
/// different pacing overrides it (see `Slide.timelineAnimationMs` /
/// `CockpitSpec.animationDurationMs`, both nullable = inherit this).
const int kThemeDefaultAnimationDurationMs = 2000;
const int kThemeMinAnimationDurationMs = 400;
const int kThemeMaxAnimationDurationMs = 30000;

/// Clamp a stored/edited theme animation duration into the allowed range.
int clampThemeAnimationDuration(int ms) =>
    ms.clamp(kThemeMinAnimationDurationMs, kThemeMaxAnimationDurationMs);

/// De basislettergrootte van een document, in typografische punten — de maat
/// waarin de gewone tekst staat, en waar de koppen, de noten en de
/// tijdlijnkaartjes zich naar verhouden. Dezelfde eenheid als de PDF: een punt
/// is 1/72 duim.
///
/// Alleen voor documenten. Een dia schaalt haar tekst naar het 16:9-kader en
/// heeft dus geen vaste maat; een blad heeft er wel een, en dat is precies wat
/// hier ontbrak: je kon een documentstijl kiezen zonder te kunnen zeggen hoe
/// groot de letter erin was.
///
/// De ondergrens is de kleinste maat die op papier nog leest, de bovengrens de
/// grootste waarbij een A4 nog een alinea draagt in plaats van een zin.
const double kDocumentDefaultBodyFontSize = 11.0;

/// De lettergrootte van de koptekst (Marp `header:`) en de voettekst van een
/// dia, in typografische punten op een 1280-brede dia — dezelfde eenheid als
/// [ThemeProfile.logoSize]. De dia schaalt alles mee met zijn breedte, dus de
/// render rekent `w × punten / 1280`.
///
/// [kSlideChromeFontSizeDefault] is exact de maat die er altijd stond
/// (`w × 0,0145` → 18,56 pt op 1280), zodat een profiel zonder ingestelde maat
/// er onveranderd uitziet.
const double kSlideChromeFontSizeDefault = 18.56;

/// De grenzen waarbinnen een kop-/voetmaat zinvol is: kleiner wordt
/// onleesbaar op een beamer, groter vraagt een halve dia voor één regel.
const double kSlideChromeFontSizeMin = 6.0;
const double kSlideChromeFontSizeMax = 72.0;

/// Begrenst een opgeslagen of gekozen kop-/voetmaat op het bruikbare bereik.
double clampSlideChromeFontSize(double pt) =>
    pt.clamp(kSlideChromeFontSizeMin, kSlideChromeFontSizeMax);
const double kDocumentChromeFontSizeMin = 6;
const double kDocumentChromeFontSizeMax = 28;
const double kDocumentChromeScreenDefaultPt = 9;

/// A missing override keeps the existing size of each output format.
double? normalizeDocumentChromeFontSize(double? pt) =>
    pt == null || !pt.isFinite
    ? null
    : pt.clamp(kDocumentChromeFontSizeMin, kDocumentChromeFontSizeMax);

const double kDocumentMinBodyFontSize = 9.0;
const double kDocumentMaxBodyFontSize = 28.0;

/// CSS-pixels per typografisch punt. De pagina-meetkunde van het document
/// staat op 96 dpi (`kPxPerMm` in de paginaweergave); een punt is 1/72 duim.
/// Zonder deze factor is een body van 11 pt op het scherm 11 CSS-pixels — een
/// derde kleiner dan dezelfde 11 pt in de PDF, en dat is hoe het blad op het
/// scherm kleiner las dan op papier (#1947).
const double kCssPxPerPoint = 96 / 72;

/// Klem een opgeslagen of bewerkte documentlettergrootte binnen het bereik.
double clampDocumentBodyFontSize(double pt) =>
    pt.clamp(kDocumentMinBodyFontSize, kDocumentMaxBodyFontSize);

/// Zet de opgeslagen puntmaat om naar CSS-pixels, zodat scherm, schrijfvlak
/// en HTML-export dezelfde fysieke letter tonen als de PDF.
double documentBodyFontSizeToCssPx(double pt) =>
    clampDocumentBodyFontSize(pt) * kCssPxPerPoint;

/// Op welke breedte je in de visuele documentmodus schrijft.
///
/// Drie standen, omdat er drie verschillende dingen zijn die je aan het doen
/// bent. [page] is de tekstbreedte van het vel: dan valt een pagina-einde op
/// het scherm waar het op papier valt, en alleen in deze stand betekenen de
/// streepjeslijnen iets. [column] is een rustige leesbreedte uit de
/// instellingen, voor wie schrijft zonder aan de bladzijde te denken. [full]
/// gebruikt het hele venster, voor een brede tabel of een tweede scherm.
enum DocumentEditorWidth { page, column, full }

/// De randstijl van een tabel in een document of presentatie. Huisstijl die
/// voor álle tabellen geldt — zie `ThemeProfile.tableBorderStyle`.
enum TableBorderStyle {
  /// Dunne horizontale lijnen tussen rijen (booktabs-stijl): geen verticale
  /// randen, alleen een lijn onder de kop en onder de laatste rij.
  lined,

  /// Volledig omkaderd: elke cel krijgt een rand aan alle zijden.
  boxed,

  /// Geen randen: de tabel leunt op witruimte en kopvulling.
  none,
}

class ThemeProfile {
  final String name;
  final String slideBackgroundColor;
  final String textColor;
  final String accentColor;
  final String checklistCheckedColor;
  final String checklistUncheckedColor;
  final bool checklistStrikeThrough;

  /// Default marker glyph; a slide can override it.
  final BulletMarker bulletMarker;

  /// Sanitised, self-contained SVG used when [bulletMarker] (or a slide
  /// override) is [BulletMarker.customSvg]. Stored inline so a style profile
  /// remains portable and does not retain a machine-local file path.
  final String? customBulletSvg;
  final String tableTextColor;
  final String tableHeaderTextColor;
  final String tableHeaderBackgroundColor;

  /// Tabelstijl — huisstijl die voor alle tabellen in documenten en slides
  /// geldt (feature 5). Zebrastrepen kleuren elke tweede body-rij (de tweede,
  /// vierde, … — `tbody tr:nth-child(even)` in de HTML-export, dezelfde rijen
  /// in de Flutter-weergave) met
  /// [tableZebraColor]; [tableBorderStyle] bepaalt de randvorm; [tableBorderColor]
  /// is de randkleur (standaard lichtgrijs); [tableCellPaddingPx] is de
  /// celopvulling in px (CSS) / logical pixels (Flutter); [tableAccentHeaderBorder]
  /// trekt een accentkleurige onderrand onder de koprij.
  final bool tableZebraStriped;
  final String tableZebraColor;
  final TableBorderStyle tableBorderStyle;
  final String tableBorderColor;
  final double tableCellPaddingPx;
  final bool tableAccentHeaderBorder;

  final String titleBackgroundColor;
  final String titleTextColor;
  final String sectionBackgroundColor;

  /// Colours for code (broncode) slides.
  final String codeBackgroundColor;
  final String codeTextColor;

  /// When false, code is shown monochrome in [codeTextColor].
  final bool codeHighlightSyntax;

  final String codeFontFamily;
  final String? logoPath;
  final String logoPosition;
  final int logoSize;

  /// Horizontale fractie van het afzonderlijke logo die bij `top-center`
  /// op de middenlijn van de dia staat. Nul is de linkerrand van de afbeelding.
  final double slideLogoAnchorX;

  /// Limit the presentation logo to the first and last slide.
  final bool slideLogoCoverAndClosingOnly;

  /// Draw a slide frame with one rounded corner.
  final bool slideRoundedPanel;

  /// Optionele brede merkstrook aan dezelfde boven- of onderrand als het logo.
  /// Het beeld bevat de volledige bronstrook; wanneer die bestaat rendert de
  /// presentatielaag haar in plaats van het losse logo, zodat vorm en verankering
  /// van een huisstijl niet tot een generiek hoeklogo worden afgevlakt.
  final String? brandStripPath;

  /// Reusable background images for title and content slides.
  final Map<String, String> slideBackgroundImages;

  static const slideBackgroundSlots = ['content', 'title'];

  String? slideBackgroundImage({required bool title}) =>
      (title ? slideBackgroundImages['title'] : null) ??
      slideBackgroundImages['content'];

  Map<String, String> mapSlideBackgroundImages(
    String? Function(String path) transform,
  ) => {
    for (final slot in slideBackgroundSlots)
      if (slideBackgroundImages[slot] case final path?) slot: ?transform(path),
  };
  final double brandStripHeight;
  final bool titleSubtitleInBrandStrip;

  /// Donkere variant van het logo, gekozen op donkere dia-achtergronden (#1931).
  /// `null` betekent: geen donkere variant. Gebundelde merk-logo's kiezen
  /// automatisch via [BrandLogo.effectiveAssetKey] en hebben dit veld niet nodig.
  final String? logoDarkPath;

  /// Documenten delen standaard het presentatielogo; `null` deelt en leeg zet het uit.
  final String? documentLogoPath;
  final String documentLogoPosition;
  final int? documentLogoSize;
  final double documentBodyFontSize;
  final String documentHeaderText;
  final String documentFooterText;

  /// Optional page header and footer sizes in typographic points.
  final double? documentHeaderFontSize;
  final double? documentFooterFontSize;

  /// De kleur van de koppen ván een document. `null` houdt de verdeling die er
  /// altijd was: een hoofdstukkop volgt de tekstkleur, een subkop het accent.
  /// Wie hem zet, krijgt één kopkleur voor alle niveaus — het geval waarvoor
  /// hij bestaat is een rapport met rustige broodtekst en koppen in de
  /// huisstijlkleur, en dat kon met de bestaande velden niet.
  final String? documentHeadingColor;
  final String? documentBandTextColor;
  final String? documentBandBackgroundColor;
  final bool documentShowPageNumbers;

  /// Het lettertype van de koppen ván een document. `null` zet de koppen in
  /// [fontFamily], zoals het altijd was. Alleen documenten: een dia zet haar
  /// titels in [fontFamily] — een huisstijl met een aparte kopletter is een
  /// documentgegeven (Word noemt het de *major*-letter), geen dia-gegeven.
  final String? documentHeadingFontFamily;

  /// Het lettertype dat de huisstijl wérkelijk vraagt — het `Aptos` van een
  /// geïmporteerd Word-document, bijvoorbeeld — wanneer OciDeck het zelf niet
  /// kan tonen. [fontFamily] is dan de plaatsvervanger op het scherm; een
  /// export noemt éérst dit lettertype, zodat Word, LibreOffice of een browser
  /// die het wél heeft het echte gezicht laat zien. `null`: geen voorkeur, het
  /// scherm en de export zetten dezelfde letter.
  ///
  /// Vrije tekst, dus gesaneerd bij het lezen ([_styleFont]): de naam
  /// belandt in een CSS-declaratie en in een XML-attribuut.
  final String? preferredFontFamily;

  /// Als [preferredFontFamily], maar voor de koppen van een document.
  final String? preferredDocumentHeadingFontFamily;

  final String fontFamily;

  /// Vrije footertekst onderaan elke slide; ondersteunt tokens.
  final String footerText;

  /// Toon pagina/totaal rechtsonder op elke slide.
  final bool footerShowPageNumbers;
  final String footerPosition;

  /// Lettergrootte van de Marp-koptekst (`header:`) bovenop de dia, in punten
  /// op een 1280-brede dia; schaalt mee met het kader. Zie
  /// [kSlideChromeFontSizeDefault].
  final double headerFontSize;

  /// Lettergrootte van [footerText] en het dianummer onderaan, in dezelfde
  /// eenheid als [headerFontSize].
  final double footerFontSize;

  /// Optionele afsluitslide bij presenteren en exporteren.
  final bool closingSlideEnabled;
  final String closingSlideMarkdown;

  final int animationDurationMs;

  /// Severity-kleuren voor bevindingen (Critical→Informational).
  final String severityCriticalColor;
  final String severityHighColor;
  final String severityMediumColor;
  final String severityLowColor;
  final String severityNoneColor;

  const ThemeProfile({
    this.name = 'Standaard',
    this.slideBackgroundColor = '#FFFFFF',
    this.textColor = '#222222',
    this.accentColor = '#2E7D64',
    this.checklistCheckedColor = '#2E7D64',
    this.checklistUncheckedColor = '#64748B',
    this.checklistStrikeThrough = true,
    this.bulletMarker = BulletMarker.dot,
    this.customBulletSvg,
    String? tableTextColor,
    this.tableHeaderTextColor = '#FFFFFF',
    String? tableHeaderBackgroundColor,
    this.tableZebraStriped = false,
    String? tableZebraColor,
    this.tableBorderStyle = TableBorderStyle.boxed,
    String? tableBorderColor,
    this.tableCellPaddingPx = 8.0,
    this.tableAccentHeaderBorder = false,
    this.titleBackgroundColor = '#1C2B47',
    this.titleTextColor = '#FFFFFF',
    this.sectionBackgroundColor = '#2E7D64',
    this.codeBackgroundColor = '#282C34',
    this.codeTextColor = '#ABB2BF',
    this.codeHighlightSyntax = true,
    this.codeFontFamily = 'monospace',
    this.logoPath,
    this.logoPosition = 'bottom-right',
    this.logoSize = 96,
    this.slideLogoAnchorX = 0.5,
    this.slideLogoCoverAndClosingOnly = false,
    this.slideRoundedPanel = false,
    this.brandStripPath,
    this.slideBackgroundImages = const {},
    this.brandStripHeight = 0,
    this.titleSubtitleInBrandStrip = false,
    this.logoDarkPath,
    this.documentLogoPath,
    this.documentLogoPosition = 'top-right',
    this.documentLogoSize,
    this.documentBodyFontSize = kDocumentDefaultBodyFontSize,
    this.documentHeaderText = '',
    this.documentFooterText = '',
    this.documentHeaderFontSize,
    this.documentFooterFontSize,
    this.documentHeadingColor,
    this.documentBandTextColor,
    this.documentBandBackgroundColor,
    this.documentShowPageNumbers = false,
    this.documentHeadingFontFamily,
    this.preferredFontFamily,
    this.preferredDocumentHeadingFontFamily,
    this.fontFamily = 'Arial',
    this.footerText = '',
    this.footerShowPageNumbers = false,
    this.footerPosition = 'right',
    this.headerFontSize = kSlideChromeFontSizeDefault,
    this.footerFontSize = kSlideChromeFontSizeDefault,
    this.closingSlideEnabled = false,
    this.closingSlideMarkdown = '# Bedankt\n\nVragen?',
    this.animationDurationMs = kThemeDefaultAnimationDurationMs,
    this.severityCriticalColor = '#B91C1C',
    this.severityHighColor = '#EA580C',
    this.severityMediumColor = '#D97706',
    this.severityLowColor = '#15803D',
    this.severityNoneColor = '#475569',
  }) : tableTextColor = tableTextColor ?? textColor,
       tableHeaderBackgroundColor = tableHeaderBackgroundColor ?? accentColor,
       tableZebraColor = tableZebraColor ?? '#F1F5F9',
       tableBorderColor = tableBorderColor ?? '#CBD5E1';

  static const logoPositions = [
    'top-left',
    'top-center',
    'top-right',
    'bottom-left',
    'bottom-right',
  ];

  static const footerPositions = ['left', 'center', 'right'];

  static const libreKat = _libreKat;
  static const security = _security;
  static const vigilis = _vigilis;
  static const middenlogoAfgerondeHoek = _middenlogoAfgerondeHoekProfile;

  /// Ingebouwde stijlprofielen voor een verse installatie: LibreKAT voorop
  /// (en dus de standaardselectie), met het neutrale 'Standaard' en het
  /// beveiligingsprofiel ernaast. Bestaande installaties behouden hun eigen
  /// opgeslagen profielenlijst.
  static const builtIns = [
    libreKat,
    ThemeProfile(),
    security,
    vigilis,
    middenlogoAfgerondeHoek,
  ];

  ThemeProfile copyWith({
    String? name,
    String? slideBackgroundColor,
    String? textColor,
    String? accentColor,
    String? checklistCheckedColor,
    String? checklistUncheckedColor,
    bool? checklistStrikeThrough,
    BulletMarker? bulletMarker,
    String? customBulletSvg,
    String? tableTextColor,
    String? tableHeaderTextColor,
    String? tableHeaderBackgroundColor,
    bool? tableZebraStriped,
    String? tableZebraColor,
    TableBorderStyle? tableBorderStyle,
    String? tableBorderColor,
    double? tableCellPaddingPx,
    bool? tableAccentHeaderBorder,
    String? titleBackgroundColor,
    String? titleTextColor,
    String? sectionBackgroundColor,
    String? codeBackgroundColor,
    String? codeTextColor,
    bool? codeHighlightSyntax,
    String? codeFontFamily,
    String? logoPath,
    String? logoPosition,
    int? logoSize,
    double? slideLogoAnchorX,
    bool? slideLogoCoverAndClosingOnly,
    bool? slideRoundedPanel,
    String? brandStripPath,
    Map<String, String>? slideBackgroundImages,
    double? brandStripHeight,
    bool? titleSubtitleInBrandStrip,
    String? logoDarkPath,
    String? documentLogoPath,
    String? documentLogoPosition,
    int? documentLogoSize,
    double? documentBodyFontSize,
    String? documentHeaderText,
    String? documentFooterText,
    double? documentHeaderFontSize,
    double? documentFooterFontSize,
    bool clearDocumentHeaderFontSize = false,
    bool clearDocumentFooterFontSize = false,
    String? documentHeadingColor,
    String? documentBandTextColor,
    String? documentBandBackgroundColor,
    bool? documentShowPageNumbers,
    String? documentHeadingFontFamily,
    String? preferredFontFamily,
    String? preferredDocumentHeadingFontFamily,
    String? fontFamily,
    String? footerText,
    bool? footerShowPageNumbers,
    String? footerPosition,
    double? headerFontSize,
    double? footerFontSize,
    bool? closingSlideEnabled,
    String? closingSlideMarkdown,
    int? animationDurationMs,
    String? severityCriticalColor,
    String? severityHighColor,
    String? severityMediumColor,
    String? severityLowColor,
    String? severityNoneColor,
    bool clearLogo = false,
    bool clearBrandStrip = false,
    bool clearLogoDark = false,
    bool clearDocumentLogoOverride = false,
    bool clearDocumentHeadingFontFamily = false,
    bool clearPreferredFontFamily = false,
    bool clearPreferredDocumentHeadingFontFamily = false,
    bool clearCustomBulletSvg = false,
  }) => ThemeProfile(
    name: name ?? this.name,
    slideBackgroundColor: slideBackgroundColor ?? this.slideBackgroundColor,
    textColor: textColor ?? this.textColor,
    accentColor: accentColor ?? this.accentColor,
    checklistCheckedColor: checklistCheckedColor ?? this.checklistCheckedColor,
    checklistUncheckedColor:
        checklistUncheckedColor ?? this.checklistUncheckedColor,
    checklistStrikeThrough:
        checklistStrikeThrough ?? this.checklistStrikeThrough,
    bulletMarker: bulletMarker ?? this.bulletMarker,
    customBulletSvg: clearCustomBulletSvg
        ? null
        : (customBulletSvg ?? this.customBulletSvg),
    tableTextColor: tableTextColor ?? this.tableTextColor,
    tableHeaderTextColor: tableHeaderTextColor ?? this.tableHeaderTextColor,
    tableHeaderBackgroundColor:
        tableHeaderBackgroundColor ?? this.tableHeaderBackgroundColor,
    tableZebraStriped: tableZebraStriped ?? this.tableZebraStriped,
    tableZebraColor: tableZebraColor ?? this.tableZebraColor,
    tableBorderStyle: tableBorderStyle ?? this.tableBorderStyle,
    tableBorderColor: tableBorderColor ?? this.tableBorderColor,
    tableCellPaddingPx: tableCellPaddingPx ?? this.tableCellPaddingPx,
    tableAccentHeaderBorder:
        tableAccentHeaderBorder ?? this.tableAccentHeaderBorder,
    titleBackgroundColor: titleBackgroundColor ?? this.titleBackgroundColor,
    titleTextColor: titleTextColor ?? this.titleTextColor,
    sectionBackgroundColor:
        sectionBackgroundColor ?? this.sectionBackgroundColor,
    codeBackgroundColor: codeBackgroundColor ?? this.codeBackgroundColor,
    codeTextColor: codeTextColor ?? this.codeTextColor,
    codeHighlightSyntax: codeHighlightSyntax ?? this.codeHighlightSyntax,
    codeFontFamily: codeFontFamily ?? this.codeFontFamily,
    logoPath: clearLogo ? null : (logoPath ?? this.logoPath),
    logoPosition: logoPosition ?? this.logoPosition,
    logoSize: logoSize ?? this.logoSize,
    slideLogoAnchorX: slideLogoAnchorX ?? this.slideLogoAnchorX,
    slideLogoCoverAndClosingOnly:
        slideLogoCoverAndClosingOnly ?? this.slideLogoCoverAndClosingOnly,
    slideRoundedPanel: slideRoundedPanel ?? this.slideRoundedPanel,
    slideBackgroundImages: slideBackgroundImages ?? this.slideBackgroundImages,
    brandStripPath: clearBrandStrip
        ? null
        : (brandStripPath ?? this.brandStripPath),
    brandStripHeight: brandStripHeight ?? this.brandStripHeight,
    titleSubtitleInBrandStrip:
        titleSubtitleInBrandStrip ?? this.titleSubtitleInBrandStrip,
    logoDarkPath: clearLogoDark ? null : (logoDarkPath ?? this.logoDarkPath),
    documentLogoPath: clearDocumentLogoOverride
        ? null
        : (documentLogoPath ?? this.documentLogoPath),
    documentLogoPosition: documentLogoPosition ?? this.documentLogoPosition,
    documentLogoSize: documentLogoSize ?? this.documentLogoSize,
    documentBodyFontSize: documentBodyFontSize ?? this.documentBodyFontSize,
    documentHeaderText: documentHeaderText ?? this.documentHeaderText,
    documentFooterText: documentFooterText ?? this.documentFooterText,
    documentHeaderFontSize: clearDocumentHeaderFontSize
        ? null
        : documentHeaderFontSize ?? this.documentHeaderFontSize,
    documentFooterFontSize: clearDocumentFooterFontSize
        ? null
        : documentFooterFontSize ?? this.documentFooterFontSize,
    documentHeadingColor: documentHeadingColor ?? this.documentHeadingColor,
    documentBandTextColor: documentBandTextColor ?? this.documentBandTextColor,
    documentBandBackgroundColor:
        documentBandBackgroundColor ?? this.documentBandBackgroundColor,
    documentShowPageNumbers:
        documentShowPageNumbers ?? this.documentShowPageNumbers,
    documentHeadingFontFamily: clearDocumentHeadingFontFamily
        ? null
        : (documentHeadingFontFamily ?? this.documentHeadingFontFamily),
    preferredFontFamily: clearPreferredFontFamily
        ? null
        : (preferredFontFamily ?? this.preferredFontFamily),
    preferredDocumentHeadingFontFamily: clearPreferredDocumentHeadingFontFamily
        ? null
        : (preferredDocumentHeadingFontFamily ??
              this.preferredDocumentHeadingFontFamily),
    fontFamily: fontFamily ?? this.fontFamily,
    footerText: footerText ?? this.footerText,
    footerShowPageNumbers: footerShowPageNumbers ?? this.footerShowPageNumbers,
    footerPosition: footerPosition ?? this.footerPosition,
    headerFontSize: headerFontSize ?? this.headerFontSize,
    footerFontSize: footerFontSize ?? this.footerFontSize,
    closingSlideEnabled: closingSlideEnabled ?? this.closingSlideEnabled,
    closingSlideMarkdown: closingSlideMarkdown ?? this.closingSlideMarkdown,
    animationDurationMs: animationDurationMs ?? this.animationDurationMs,
    severityCriticalColor: severityCriticalColor ?? this.severityCriticalColor,
    severityHighColor: severityHighColor ?? this.severityHighColor,
    severityMediumColor: severityMediumColor ?? this.severityMediumColor,
    severityLowColor: severityLowColor ?? this.severityLowColor,
    severityNoneColor: severityNoneColor ?? this.severityNoneColor,
  );

  Map<String, Object?> toJson() {
    return {
      'slideBackgroundColor': slideBackgroundColor,
      'name': name,
      'textColor': textColor,
      'accentColor': accentColor,
      'checklistCheckedColor': checklistCheckedColor,
      'checklistUncheckedColor': checklistUncheckedColor,
      'checklistStrikeThrough': checklistStrikeThrough,
      'bulletMarker': bulletMarkerToken(bulletMarker),
      'customBulletSvg': customBulletSvg,
      'tableTextColor': tableTextColor,
      'tableHeaderTextColor': tableHeaderTextColor,
      'tableHeaderBackgroundColor': tableHeaderBackgroundColor,
      'tableZebraStriped': tableZebraStriped,
      'tableZebraColor': tableZebraColor,
      'tableBorderStyle': tableBorderStyle.name,
      'tableBorderColor': tableBorderColor,
      'tableCellPaddingPx': tableCellPaddingPx,
      'tableAccentHeaderBorder': tableAccentHeaderBorder,
      'titleBackgroundColor': titleBackgroundColor,
      'titleTextColor': titleTextColor,
      'sectionBackgroundColor': sectionBackgroundColor,
      'codeBackgroundColor': codeBackgroundColor,
      'codeTextColor': codeTextColor,
      'codeHighlightSyntax': codeHighlightSyntax,
      'codeFontFamily': codeFontFamily,
      'logoPath': logoPath,
      'logoPosition': logoPosition,
      'logoSize': logoSize,
      if (slideLogoAnchorX != 0.5) 'slideLogoAnchorX': slideLogoAnchorX,
      if (slideLogoCoverAndClosingOnly) 'slideLogoCoverAndClosingOnly': true,
      if (slideRoundedPanel) 'slideRoundedPanel': true,
      'brandStripPath': brandStripPath,
      if (slideBackgroundImages.isNotEmpty)
        'slideBackgroundImages': slideBackgroundImages,
      'brandStripHeight': brandStripHeight,
      'titleSubtitleInBrandStrip': titleSubtitleInBrandStrip,
      'logoDarkPath': logoDarkPath,
      'documentLogoPath': documentLogoPath,
      'documentLogoPosition': documentLogoPosition,
      'documentLogoSize': documentLogoSize,
      'documentBodyFontSize': documentBodyFontSize,
      'documentHeaderText': documentHeaderText,
      'documentFooterText': documentFooterText,
      if (documentHeaderFontSize != null)
        'documentHeaderFontSize': documentHeaderFontSize,
      if (documentFooterFontSize != null)
        'documentFooterFontSize': documentFooterFontSize,
      'documentHeadingColor': documentHeadingColor,
      'documentBandTextColor': documentBandTextColor,
      'documentBandBackgroundColor': documentBandBackgroundColor,
      'documentShowPageNumbers': documentShowPageNumbers,
      'documentHeadingFontFamily': documentHeadingFontFamily,
      'preferredFontFamily': preferredFontFamily,
      'preferredDocumentHeadingFontFamily': preferredDocumentHeadingFontFamily,
      'fontFamily': fontFamily,
      'footerText': footerText,
      'footerShowPageNumbers': footerShowPageNumbers,
      'footerPosition': footerPosition,
      'headerFontSize': headerFontSize,
      'footerFontSize': footerFontSize,
      'closingSlideEnabled': closingSlideEnabled,
      'closingSlideMarkdown': closingSlideMarkdown,
      'animationDurationMs': animationDurationMs,
      'severityCriticalColor': severityCriticalColor,
      'severityHighColor': severityHighColor,
      'severityMediumColor': severityMediumColor,
      'severityLowColor': severityLowColor,
      'severityNoneColor': severityNoneColor,
    };
  }

  /// Houdt profielkleuren veilig voor interpolatie in HTML en CSS.
  static String _color(Object? value, String fallback) =>
      normalizeChartColor(value is String ? value : null) ?? fallback;

  static String _logoPosition(Object? value, String fallback) =>
      value is String && logoPositions.contains(value) ? value : fallback;

  static double _slideLogoAnchor(num? value) =>
      value != null && value.isFinite ? value.clamp(0, 1).toDouble() : 0.5;

  /// Saneert een lettertypenaam. De naam is vrije tekst uit een
  /// brondocument of uit een tekstveld en belandt in `font-family:'…'` en in
  /// `w:rFonts w:ascii="…"`; alles wat uit een aanhalingsteken of een attribuut
  /// kan breken valt af. Letters, cijfers, spatie, punt en koppelteken volstaan
  /// voor elke lettertypenaam die een kantoorpakket schrijft.
  static String? _styleFont(Object? value) {
    if (value is! String) return null;
    final name = value.trim();
    return kPreferredFontFamilyPattern.hasMatch(name) ? name : null;
  }

  factory ThemeProfile.fromJson(Map<String, Object?> json) {
    String? stringValue(String key) =>
        json[key] is String ? json[key] as String : null;

    bool boolValue(String key, bool fallback) =>
        json[key] is bool ? json[key] as bool : fallback;

    // Geen `as num?` hier: een sidecar met een verkeerd type gooide een
    // TypeError waar de aanroepers alleen FormatException verwachtten, en
    // nam zo een verder geldige openactie mee (#2877).
    num? numValue(String key) => json[key] is num ? json[key] as num : null;

    final customBulletSvg = stringValue('customBulletSvg');

    return ThemeProfile(
      slideBackgroundColor: _color(json['slideBackgroundColor'], '#FFFFFF'),
      name: stringValue('name') ?? 'Standaard',
      textColor: _color(json['textColor'], '#222222'),
      accentColor: _color(json['accentColor'], '#2E7D64'),
      checklistCheckedColor: _color(
        json['checklistCheckedColor'] ?? json['accentColor'],
        '#2E7D64',
      ),
      checklistUncheckedColor: _color(
        json['checklistUncheckedColor'],
        '#64748B',
      ),
      checklistStrikeThrough: boolValue('checklistStrikeThrough', true),
      bulletMarker:
          bulletMarkerFromToken(json['bulletMarker']) ?? BulletMarker.dot,
      customBulletSvg: customBulletSvg == null
          ? null
          : sanitizeCustomBulletSvg(customBulletSvg),
      tableTextColor: _color(
        json['tableTextColor'] ?? json['textColor'],
        '#222222',
      ),
      tableHeaderTextColor: _color(json['tableHeaderTextColor'], '#FFFFFF'),
      tableHeaderBackgroundColor: _color(
        json['tableHeaderBackgroundColor'] ?? json['accentColor'],
        '#2E7D64',
      ),
      tableZebraStriped: boolValue('tableZebraStriped', false),
      tableZebraColor: _color(json['tableZebraColor'], '#F1F5F9'),
      tableBorderStyle: TableBorderStyle.values.firstWhere(
        (s) => s.name == json['tableBorderStyle'],
        orElse: () => TableBorderStyle.boxed,
      ),
      tableBorderColor: _color(json['tableBorderColor'], '#CBD5E1'),
      tableCellPaddingPx: numValue('tableCellPaddingPx')?.toDouble() ?? 8.0,
      tableAccentHeaderBorder: boolValue('tableAccentHeaderBorder', false),
      titleBackgroundColor: _color(json['titleBackgroundColor'], '#1C2B47'),
      titleTextColor: _color(json['titleTextColor'], '#FFFFFF'),
      sectionBackgroundColor: _color(json['sectionBackgroundColor'], '#2E7D64'),
      codeBackgroundColor: _color(json['codeBackgroundColor'], '#282C34'),
      codeTextColor: _color(json['codeTextColor'], '#ABB2BF'),
      codeHighlightSyntax: boolValue('codeHighlightSyntax', true),
      codeFontFamily: AppSettings.codeFonts.contains(json['codeFontFamily'])
          ? json['codeFontFamily'] as String
          : 'monospace',
      logoPath: stringValue('logoPath'),
      logoPosition: _logoPosition(json['logoPosition'], 'bottom-right'),
      logoSize: numValue('logoSize')?.round() ?? 96,
      slideLogoAnchorX: _slideLogoAnchor(numValue('slideLogoAnchorX')),
      slideLogoCoverAndClosingOnly: boolValue(
        'slideLogoCoverAndClosingOnly',
        false,
      ),
      slideRoundedPanel: boolValue('slideRoundedPanel', false),
      brandStripPath: stringValue('brandStripPath'),
      slideBackgroundImages: _readSlideBackgroundImages(
        json['slideBackgroundImages'],
      ),
      brandStripHeight: (numValue('brandStripHeight')?.toDouble() ?? 0).clamp(
        0.0,
        0.25,
      ),
      titleSubtitleInBrandStrip: boolValue('titleSubtitleInBrandStrip', false),
      logoDarkPath: stringValue('logoDarkPath'),
      documentLogoPath: stringValue('documentLogoPath'),
      documentLogoPosition: _logoPosition(
        json['documentLogoPosition'],
        'top-right',
      ),
      documentLogoSize: numValue('documentLogoSize')?.round().clamp(32, 480),
      documentBodyFontSize: clampDocumentBodyFontSize(
        numValue('documentBodyFontSize')?.toDouble() ??
            kDocumentDefaultBodyFontSize,
      ),
      documentHeaderText: stringValue('documentHeaderText') ?? '',
      documentFooterText: stringValue('documentFooterText') ?? '',
      documentHeaderFontSize: normalizeDocumentChromeFontSize(
        numValue('documentHeaderFontSize')?.toDouble(),
      ),
      documentFooterFontSize: normalizeDocumentChromeFontSize(
        numValue('documentFooterFontSize')?.toDouble(),
      ),
      documentHeadingColor: json['documentHeadingColor'] == null
          ? null
          : _color(json['documentHeadingColor'], '#222222'),
      documentBandTextColor: json['documentBandTextColor'] == null
          ? null
          : _color(json['documentBandTextColor'], '#222222'),
      documentBandBackgroundColor: json['documentBandBackgroundColor'] == null
          ? null
          : _color(json['documentBandBackgroundColor'], '#FFFFFF'),
      documentShowPageNumbers: boolValue('documentShowPageNumbers', false),
      documentHeadingFontFamily: _styleFont(json['documentHeadingFontFamily']),
      preferredFontFamily: _styleFont(json['preferredFontFamily']),
      preferredDocumentHeadingFontFamily: _styleFont(
        json['preferredDocumentHeadingFontFamily'],
      ),
      fontFamily: _styleFont(json['fontFamily']) ?? 'Arial',
      footerText: stringValue('footerText') ?? '',
      footerShowPageNumbers: boolValue('footerShowPageNumbers', false),
      footerPosition: stringValue('footerPosition') ?? 'right',
      headerFontSize: clampSlideChromeFontSize(
        numValue('headerFontSize')?.toDouble() ?? kSlideChromeFontSizeDefault,
      ),
      footerFontSize: clampSlideChromeFontSize(
        numValue('footerFontSize')?.toDouble() ?? kSlideChromeFontSizeDefault,
      ),
      closingSlideEnabled: boolValue('closingSlideEnabled', false),
      closingSlideMarkdown:
          stringValue('closingSlideMarkdown') ?? '# Bedankt\n\nVragen?',
      animationDurationMs: clampThemeAnimationDuration(
        numValue('animationDurationMs')?.round() ??
            kThemeDefaultAnimationDurationMs,
      ),
      severityCriticalColor: _color(json['severityCriticalColor'], '#B91C1C'),
      severityHighColor: _color(json['severityHighColor'], '#EA580C'),
      severityMediumColor: _color(json['severityMediumColor'], '#D97706'),
      severityLowColor: _color(json['severityLowColor'], '#15803D'),
      severityNoneColor: _color(json['severityNoneColor'], '#475569'),
    );
  }

  /// [number] is one-based; a standalone preview is treated as an opening slide.
  bool allowsSlideLogo(int? number, int? count) =>
      !slideLogoCoverAndClosingOnly ||
      number == null ||
      number == 1 ||
      number == count;

  String? get effectiveDocumentLogoPath => documentLogoPath ?? logoPath;

  /// Het uitlijnpunt hoort bij het gekozen afbeeldingsbestand.
  double get effectiveDocumentLogoAnchorX =>
      documentLogoPath == null ? slideLogoAnchorX : 0.5;

  int get effectiveDocumentLogoSize =>
      (documentLogoSize ?? logoSize).clamp(32, 480);

  /// De breedte van het documentlogo zoals het op papier staat, in
  /// typografische punten. [effectiveDocumentLogoSize] is in CSS-pixels
  /// (96 dpi); delen door [kCssPxPerPoint] geeft dezelfde fysieke breedte
  /// die de PDF tekent. Dit is de enige maat waaruit PDF-export, band en
  /// voorvertoning werken — vroeger rekende elke laag een eigen schaal uit
  /// en was het logo op papier onherstelbaar klein (#2462).
  double get documentLogoWidthPt => effectiveDocumentLogoSize / kCssPxPerPoint;

  /// Hoeveel groter of kleiner de documenttekst staat dan de standaardmaat.
  ///
  /// Eén verhouding, want alles op een blad hangt aan dezelfde maat: een kop is
  /// een veelvoud van de bodytekst, een noot een breukdeel ervan. Zouden ze elk
  /// hun eigen maat krijgen, dan liep de verhouding scheef zodra iemand de
  /// bodytekst verzette — en dat zie je pas op papier.
  double get documentFontScale =>
      clampDocumentBodyFontSize(documentBodyFontSize) /
      kDocumentDefaultBodyFontSize;

  /// De bodymaat in CSS-pixels — wat de weergave, het schrijfvlak en de
  /// HTML-export zetten. De PDF leest [documentBodyFontSize] rechtstreeks als
  /// punten: zonder deze omzetting is 11 pt op het scherm 11 px (#1947).
  double get documentBodyFontSizeCssPx =>
      documentBodyFontSizeToCssPx(documentBodyFontSize);

  /// De kopkleur van een document, met de oude verdeling als terugval: een
  /// hoofdstukkop volgt de tekstkleur, een subkop het accent. Zo verandert er
  /// niets aan een profiel dat de kleur niet zet.
  String get effectiveDocumentHeadingColor => documentHeadingColor ?? textColor;
  String get effectiveDocumentSubheadingColor =>
      documentHeadingColor ?? accentColor;

  String get effectiveDocumentBandTextColor =>
      documentBandTextColor ?? textColor;
  String get effectiveDocumentBandBackgroundColor =>
      documentBandBackgroundColor ?? slideBackgroundColor;

  /// De letter waarin een documentkop op het scherm staat: de kopletter als
  /// die gezet is, anders de bodyletter.
  String get effectiveDocumentHeadingFontFamily =>
      documentHeadingFontFamily ?? fontFamily;

  /// De letter die een export als éérste noemt voor de lopende tekst: de
  /// gewenste als die er is, anders wat het scherm ook toont.
  String get exportFontFamily => preferredFontFamily ?? fontFamily;

  /// De letter die een export als éérste noemt voor een documentkop. Een
  /// gewenste kopletter wint; anders een expliciet gezette kopletter; anders
  /// volgt de kop de lopende tekst — inclusief háár voorkeur, want een
  /// huisstijl zonder aparte kopletter zet de koppen in de bodyletter.
  String get exportDocumentHeadingFontFamily =>
      preferredDocumentHeadingFontFamily ??
      documentHeadingFontFamily ??
      exportFontFamily;

  /// De ingestelde puntmaat van de paginakop of -voet.
  double? documentChromeFontSize(bool header) =>
      normalizeDocumentChromeFontSize(
        header ? documentHeaderFontSize : documentFooterFontSize,
      );

  /// De koptekstmaat op een dia van breedte [w]: [headerFontSize] is in
  /// punten op een 1280-brede dia en schaalt mee met het kader.
  double slideHeaderFontSizeAt(double w) => w * headerFontSize / 1280;

  /// De voettekstmaat op een dia van breedte [w], zelfde eenheid als
  /// [slideHeaderFontSizeAt].
  double slideFooterFontSizeAt(double w) => w * footerFontSize / 1280;
}

Map<String, String> _readSlideBackgroundImages(Object? raw) {
  if (raw is! Map) return const {};
  return Map.unmodifiable({
    for (final slot in ThemeProfile.slideBackgroundSlots)
      if (raw[slot] case final String path when path.trim().isNotEmpty)
        slot: path.trim(),
  });
}

/// Verplaatst een hoeklogo uit de footerzone; een merkstrook blijft vast staan.
ThemeProfile themeWithFooterSafeLogo(ThemeProfile profile, String footerText) {
  final strip = profile.brandStripPath?.trim() ?? '';
  final visibleFooter = footerText.trim().isEmpty
      ? profile.footerText.trim()
      : footerText.trim();
  if (visibleFooter.isEmpty ||
      strip.isNotEmpty ||
      !profile.logoPosition.startsWith('bottom')) {
    return profile;
  }
  return profile.copyWith(
    logoPosition: profile.logoPosition.replaceFirst('bottom', 'top'),
  );
}

/// Wat een lettertypenaam in een stijlprofiel mag zijn:
/// letters, cijfers, spatie, punt en koppelteken, beginnend met een letter of
/// cijfer, hooguit 64 tekens. Geen aanhalingstekens, puntkomma's, accolades of
/// haken — de naam wordt in CSS en XML geïnterpoleerd. Publiek zodat het
/// invoerveld in de instellingen dezelfde grens hanteert als de lezer.
final RegExp kPreferredFontFamilyPattern = RegExp(
  r'^[\p{L}\p{N}][\p{L}\p{N} .\-]{0,63}$',
  unicode: true,
);
