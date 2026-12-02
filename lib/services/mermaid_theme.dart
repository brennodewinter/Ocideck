import 'dart:convert';

import 'package:yaml/yaml.dart';

import '../models/settings.dart';
import '../utils/color_contrast.dart';

/// Mermaid `themeVariables` afgeleid uit een [ThemeProfile], zodat diagrammen
/// (vooral gantt) de kleuren van de gekozen stijl volgen in plaats van het
/// vaste `neutral`-thema uit [kMermaidInitConfig]. `theme` en `themeVariables`
/// staan bewust niet in de `secure`-lijst, dus een per-diagram `%%{init}%%`-
/// directive mag ze overschrijven.
///
/// De mapping dekt zowel algemene diagrammen (flowchart, sequence, …) als
/// gantt-specifieke variabelen. Tekst op een accentkleurige balk krijgt een
/// contrastkleur via [nearestContrastingHex], zodat de balk leesbaar blijft
/// ongeacht of het accent donker of licht is.
///
/// `ponytail:` ceiling — `primaryTextColor`/`taskTextColor` vertrekken vanuit
/// de slide-achtergrondkleur en schuiven naar zwart/wit tot WCAG-large (3:1)
/// haalbaar is. Bij een accent dat zelf al op de slide-achtergrond lijkt
/// (bv. beide wit) kan de tekst op de balk daardoor op de achtergrond van de
/// balk zelf vallen — oplossing: een expliciet donkerder accent in het profiel.
Map<String, String> mermaidThemeVariablesFor(ThemeProfile p) {
  final onAccent = nearestContrastingHex(
    p.slideBackgroundColor,
    p.accentColor,
    minRatio: 3.0,
  );
  return {
    // Algemeen: knopen en lijnen.
    'primaryColor': p.accentColor,
    'primaryBorderColor': p.accentColor,
    'primaryTextColor': onAccent,
    'secondaryColor': p.titleBackgroundColor,
    'secondaryBorderColor': p.titleBackgroundColor,
    'secondaryTextColor': p.titleTextColor,
    'tertiaryColor': p.sectionBackgroundColor,
    'tertiaryBorderColor': p.sectionBackgroundColor,
    'tertiaryTextColor': p.textColor,
    'lineColor': p.textColor,
    'textColor': p.textColor,
    // Gantt: balken, statussen, rooster.
    'taskBkgColor': p.accentColor,
    'taskBorderColor': p.accentColor,
    'taskTextColor': onAccent,
    'taskTextDarkColor': onAccent,
    'taskTextLightColor': p.textColor,
    'taskTextOutsideColor': p.textColor,
    'activeTaskBkgColor': p.accentColor,
    'activeTaskBorderColor': p.textColor,
    'doneTaskBkgColor': p.checklistUncheckedColor,
    'doneTaskBorderColor': p.checklistUncheckedColor,
    'critBkgColor': p.severityCriticalColor,
    'critBorderColor': p.severityCriticalColor,
    'todayLineColor': p.severityCriticalColor,
    'sectionBkgColor': p.tableZebraColor,
    'altSectionBkgColor': p.slideBackgroundColor,
    'gridColor': p.tableBorderColor,
  };
}

/// Biedt profielkleuren als standaard aan. Mermaid past de vul- en randkleuren
/// pas toe met het thema `base`. De auteur kan die defaults per diagram
/// aanvullen of voor een eigen Mermaid-thema kiezen.
String mermaidWithThemeColors(String source, ThemeProfile profile) {
  final frontmatter = _mermaidFrontmatter.matchAsPrefix(source);
  final frontConfig = _frontmatterConfig(frontmatter?.group(1));
  final start = frontmatter?.end ?? 0;
  final diagram = source.substring(start);
  final init = _findMermaidInit(diagram);
  final config = init?.config;
  final explicitTheme = config?['theme'] ?? frontConfig['theme'];
  if (explicitTheme is String && explicitTheme != 'base') return source;

  final overrides = {
    ..._stringEntries(frontConfig['themeVariables']),
    ..._stringEntries(config?['themeVariables']),
  };
  final fill = overrides['primaryColor'];
  if (fill is String &&
      tryParseHexColor(fill) != null &&
      !overrides.containsKey('primaryTextColor')) {
    overrides['primaryTextColor'] = nearestContrastingHex(
      profile.slideBackgroundColor,
      fill,
      minRatio: kWcagAaNormalText,
    );
  }
  final themed = <String, Object?>{
    ...?config,
    'theme': 'base',
    'themeVariables': {...mermaidThemeVariablesFor(profile), ...overrides},
  };
  final directive = '%%{init: ${jsonEncode(themed)}}%%';
  final body = init == null
      ? '$directive\n$diagram'
      : diagram.replaceRange(init.start, init.end, directive);
  return start == 0 ? body : '${source.substring(0, start)}$body';
}

final _mermaidFrontmatter = RegExp(
  r'^\s*---[ \t]*\r?\n(.*?)^---[ \t]*(?:\r?\n|$)',
  multiLine: true,
  dotAll: true,
);

Map<String, Object?> _frontmatterConfig(String? yaml) {
  if (yaml == null) return const {};
  try {
    final metadata = loadYaml(yaml);
    return metadata is Map ? _stringEntries(metadata['config']) : const {};
  } on YamlException {
    // De renderer behandelt ongeldige Mermaid-frontmatter zelf.
    return const {};
  }
}

Map<String, Object?> _stringEntries(Object? value) => value is Map
    ? {
        for (final entry in value.entries)
          if (entry.key is String) entry.key as String: entry.value,
      }
    : const {};

/// Voegt [overrides] toe aan de JSON van de eerste `%%{init: {…}}%%`-directive
/// in [source] (bestaande sleutels behouden, nieuwe toegevoegd/overschreven).
/// Geeft `null` terug wanneer er geen parseerbare directive is — de aanroeper
/// zet de directive er dan zelf voor. Gebruikt door de donkere lezermodus
/// (`mermaidWithDarkTheme`).
String? injectIntoMermaidInit(String source, Map<String, dynamic> overrides) {
  final init = _findMermaidInit(source);
  if (init == null) return null;
  final updated = {...init.config, ...overrides};
  return source.replaceRange(
    init.start,
    init.end,
    '%%{init: ${jsonEncode(updated)}}%%',
  );
}

({int start, int end, Map<String, dynamic> config})? _findMermaidInit(
  String source,
) {
  final idx = source.indexOf('%%{init:');
  if (idx < 0) return null;
  final jsonStart = source.indexOf('{', idx + 8);
  if (jsonStart < 0) return null;
  var depth = 0;
  var i = jsonStart;
  for (; i < source.length; i++) {
    if (source[i] == '{') {
      depth++;
    } else if (source[i] == '}') {
      if (--depth == 0) {
        i++;
        break;
      }
    }
  }
  if (depth != 0) return null;
  var j = i;
  while (j < source.length && source[j] == ' ') {
    j++;
  }
  if (!source.startsWith('}%%', j)) return null;
  try {
    final config =
        jsonDecode(source.substring(jsonStart, i)) as Map<String, dynamic>;
    return (start: idx, end: j + 3, config: config);
  } on FormatException {
    return null;
  }
}
