part of '../settings.dart';

/// Ingebouwd LibreKAT-profiel: de huisstijl (EU-blauw op wit, EB Garamond,
/// gebundeld logo) die als standaard wordt uitgerold. Het logo is een
/// `asset:`-pad zodat het op elk platform — ook web — rendert en mee kan in
/// pakket-exports.
const _libreKat = ThemeProfile(
  name: 'LibreKAT',
  slideBackgroundColor: '#FFFFFF',
  textColor: '#003399',
  accentColor: '#003399',
  checklistCheckedColor: '#003399',
  checklistUncheckedColor: '#DC2626',
  checklistStrikeThrough: true,
  bulletMarker: BulletMarker.dot,
  tableTextColor: '#003399',
  tableHeaderTextColor: '#FFCC00',
  tableHeaderBackgroundColor: '#003399',
  titleBackgroundColor: '#FFFFFF',
  titleTextColor: '#003399',
  sectionBackgroundColor: '#FFFFFF',
  codeBackgroundColor: '#111827',
  codeTextColor: '#2E7D64',
  codeHighlightSyntax: true,
  codeFontFamily: 'monospace',
  logoPath: 'asset:assets/images/librekat-logo.png',
  logoPosition: 'bottom-left',
  logoSize: 96,
  fontFamily: 'EB Garamond',
);

/// Ingebouwd beveiligingsprofiel voor pentest-/MIAUW-rapporten (PENTEST_MIAUW
/// §11): een strakke, zakelijke look — leesbare lichte pagina's met een
/// donkere slate-titelbalk en een rood accent dat de beveiligingscontext
/// signaleert. De severity-tokens blijven op de FIRST-standaardpalet, zodat
/// bevindingskaarten meteen de vertrouwde bandkleuren tonen.
const _security = ThemeProfile(
  name: 'Security',
  slideBackgroundColor: '#FFFFFF',
  textColor: '#1E293B',
  accentColor: '#B91C1C',
  checklistCheckedColor: '#15803D',
  checklistUncheckedColor: '#64748B',
  checklistStrikeThrough: true,
  bulletMarker: BulletMarker.dot,
  tableTextColor: '#1E293B',
  tableHeaderTextColor: '#FFFFFF',
  tableHeaderBackgroundColor: '#0F172A',
  titleBackgroundColor: '#0F172A',
  titleTextColor: '#FFFFFF',
  sectionBackgroundColor: '#B91C1C',
  codeBackgroundColor: '#0F172A',
  codeTextColor: '#E2E8F0',
  codeHighlightSyntax: true,
  codeFontFamily: 'monospace',
  fontFamily: 'Arial',
);

/// Ingebouwd Vigilis-profiel: sober zwart op wit, met het gele merkaccent.
/// De bestaande semantische kleurvelden dragen de documentstijl én de
/// presentatie-opmaak; er is bewust geen tweede, documentspecifiek formaat.
const _vigilis = ThemeProfile(
  name: 'Vigilis',
  slideBackgroundColor: '#FFFFFF',
  textColor: '#111318',
  accentColor: '#FFB800',
  checklistCheckedColor: '#15803D',
  checklistUncheckedColor: '#64748B',
  checklistStrikeThrough: true,
  bulletMarker: BulletMarker.dot,
  tableTextColor: '#111318',
  tableHeaderTextColor: '#FFFFFF',
  tableHeaderBackgroundColor: '#111318',
  titleBackgroundColor: '#111318',
  titleTextColor: '#FFFFFF',
  // De sectiedia tekent `titleTextColor` op deze achtergrond, en dat wit
  // haalde op het merkgeel 1,73 — onleesbaar (#1818). Het geel kan hier niet
  // blijven zolang de sectie zijn tekstkleur deelt met de titeldia, en die
  // moet wit blijven voor de bijna-zwarte titelachtergrond hierboven. Het
  // merkaccent zelf blijft ongemoeid: `accentColor` is nog steeds #FFB800.
  sectionBackgroundColor: '#111318',
  codeBackgroundColor: '#111318',
  codeTextColor: '#F8FAFC',
  codeHighlightSyntax: true,
  codeFontFamily: 'monospace',
  logoPath: 'asset:assets/images/vigilis-logo.png',
  logoPosition: 'top-right',
  logoSize: 112,
  fontFamily: 'Arial',
  footerText: 'Vigilis',
  footerShowPageNumbers: true,
  documentLogoPosition: 'top-right',
  documentHeaderText: 'Bestuurlijk rapport',
  documentFooterText: 'Vigilis · Vertrouwelijk',
  documentShowPageNumbers: true,
);

/// Het profiel volgt de huisstijlkleuren en de vormtaal van het Rijk.
/// Het logo kan per organisatie worden toegevoegd aan het profiel.
const _rijkshuisstijlLintblauw = '#154273';
const _rijkshuisstijlProfile = ThemeProfile(
  name: 'Rijkshuisstijl',
  textColor: '#000000',
  accentColor: _rijkshuisstijlLintblauw,
  checklistCheckedColor: _rijkshuisstijlLintblauw,
  checklistUncheckedColor: _rijkshuisstijlLintblauw,
  tableBorderStyle: TableBorderStyle.lined,
  tableBorderColor: '#B8C6D5',
  tableZebraStriped: true,
  tableZebraColor: '#DCE3EA',
  titleBackgroundColor: '#FFFFFF',
  titleTextColor: _rijkshuisstijlLintblauw,
  sectionBackgroundColor: '#FFFFFF',
  slideRoundedPanel: true,
  slideLogoCoverAndClosingOnly: true,
  logoPosition: 'top-center',
  logoSize: 144,
  fontFamily: 'Verdana',
  preferredFontFamily: 'RijksoverheidSansText',
  preferredDocumentHeadingFontFamily: 'RijksoverheidSansHeading',
  documentHeadingColor: _rijkshuisstijlLintblauw,
  documentBandTextColor: _rijkshuisstijlLintblauw,
  documentLogoPosition: 'top-center',
  documentShowPageNumbers: true,
);
