// Adds new `d('…')` source strings to every language's additions overlay in
// one go — the mechanical half of localisation that used to be hand-work.
//
// Usage:
//   dart run tool/add_l10n.dart <spec.json>
//
// Spec format:
//   {
//     "additions": {
//       "<Dutch source string>": { "en": "…", "de": "…", … all 30 non-nl … },
//       …
//     },
//     "unchanged": ["Heatmap", "Combo"]   // optional: loanwords kept identical
//   }
//
// For each addition the tool inserts the translation into every
// `_dutchSourceAdd<Lang>` map (skipping a language that already carries the key
// in either its overlay or its base map — so it never creates a duplicate), then
// runs `dart format` on the touched files so the result is always check-clean.
// Each "unchanged" term is added to the guard-test whitelists instead of being
// translated. Re-running is safe: everything already present is left untouched.
import 'dart:convert';
import 'dart:io';

import 'package:app_localizations/app_language_registry.dart';

// Same order/codes as _dutchSourceStrings in app_localizations.dart (nl is the
// source language and needs no translation).
final langs = AppLanguages.standardNames.keys
    .where((code) => code != 'nl')
    .toList();

String cap(String code) => code[0].toUpperCase() + code.substring(1);

/// A Dart single-quoted string literal for [value].
///
/// Escaping only `\` and `'` was not enough, en het gat was de stille soort.
/// Een bronstring met een echt regeleinde — de toestemmingsteksten en de
/// afbeeldingsplaceholder hebben er meerdere — kwam als de regeleinde-BYTE in
/// een enkelquote-literal terecht. Dat parseert Dart niet, dus viel `dart
/// format` om en stopte de run halverwege; de omweg was `\n` met de hand in de
/// spec zetten, waarna deze functie de backslash escapete tot `\\n` en de lezer
/// twee tekens backslash-n te zien kreeg. In beide gevallen belandde er een
/// andere string in de overlay dan er gevraagd was.
///
/// Dus: de spec draagt de tekst precies zoals de gebruiker hem leest (een echt
/// regeleinde is in JSON `"\n"`), en dit maakt er een literal van die parseert
/// én hetzelfde betekent. `$` gaat mee omdat een niet-geëscapete dollar een
/// interpolatie begint — in het beste geval een compileerfout, in het slechtste
/// een verkeerde tekst.
String dartStr(String value) {
  final escaped = value
      .replaceAll('\\', r'\\')
      .replaceAll(r'$', r'\$')
      .replaceAll("'", "\\'")
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r')
      .replaceAll('\t', r'\t');
  return "'$escaped'";
}

Never fail(String message) {
  stderr.writeln('add_l10n: $message');
  exit(1);
}

/// De naam van de overlay-map van [code], zoals hij in de bron staat.
String overlayAnchor(String code) => 'const _dutchSourceAdd${cap(code)} = ';

/// Het deel van [text] waar de Nederlandse bronsleutels wonen: vanaf de
/// declaratie van `_dutchSource<Lang>` tot het einde van het bestand, dus de
/// primaire map plus de overlay.
///
/// Bewust NIET het hele bestand. De `t()`-map `_strings<Lang>` staat er vóór en
/// heeft een eigen sleutelruimte: `t('slides')` en `d('slides')` zijn twee
/// verschillende dingen, en de dubbele-sleutelwacht toetst dan ook per map. Een
/// bestandsbrede zoektocht las de `t()`-sleutel als "al vertaald", sloeg de
/// bronstring in alle 31 talen over en liet de poort rood achter zonder dat
/// `make add-l10n` er nog iets aan kon doen.
String dutchSourceRegion(String text, String code) {
  final at = text.indexOf('const _dutchSource${cap(code)} = ');
  return at < 0 ? text : text.substring(at);
}

/// Zet [lines] in de overlay-map die op [anchor] volgt, direct ná haar
/// OPENENDE ACCOLADE. Geeft `null` als die map niet te vinden is.
///
/// Bewust ná de accolade en niet ná de regel waarop de declaratie begint. Die
/// twee vallen alleen samen zolang de map over meerdere regels loopt. Een nog
/// lege overlay staat op één regel — `const _dutchSourceAddTr = <String,
/// String>{};`, zoals Turks die had — en dan zet "na de regel" de nieuwe
/// sleutel ónder de sluitende `};`, buiten elke declaratie. Het bestand
/// parseerde daarna niet meer, en omdat het schrijven vóór de opmaakcontrole
/// gebeurt bleef die kapotte versie op schijf achter.
String? withOverlayEntries(String text, String anchor, List<String> lines) {
  final anchorAt = text.indexOf(anchor);
  if (anchorAt < 0) return null;
  final braceAt = text.indexOf('{', anchorAt);
  if (braceAt < 0) return null;
  final at = braceAt + 1;
  return '${text.substring(0, at)}\n${lines.join('\n')}${text.substring(at)}';
}

void main(List<String> args) {
  if (args.length != 1) {
    fail('usage: dart run tool/add_l10n.dart <spec.json>');
  }
  final specFile = File(args.single);
  if (!specFile.existsSync()) fail('spec not found: ${args.single}');
  final spec = jsonDecode(specFile.readAsStringSync()) as Map<String, dynamic>;

  final additions =
      (spec['additions'] as Map?)?.cast<String, dynamic>() ?? const {};
  final unchanged = [
    for (final t in (spec['unchanged'] as List? ?? const [])) t.toString(),
  ];

  // Validate every addition covers exactly the 31 target languages up front, so
  // a gap fails here (with a clear message) rather than deep in `make check`.
  additions.forEach((source, value) {
    if (sharedTranslations['en']?.containsKey(source) == true) {
      fail('"$source" staat al in de gedeelde AppFoundation-catalogus');
    }
    final t = (value as Map).cast<String, dynamic>();
    final missing = langs.where((l) => !t.containsKey(l)).toList();
    final extra = t.keys.where((k) => k != 'nl' && !langs.contains(k)).toList();
    if (missing.isNotEmpty) {
      fail('"$source" is missing translations for: ${missing.join(', ')}');
    }
    if (extra.isNotEmpty) {
      fail('"$source" has unknown language codes: ${extra.join(', ')}');
    }
  });

  final touched = <String>{};
  var inserted = 0;
  var skipped = 0;

  for (final code in langs) {
    final file = File('lib/l10n/translations/$code.dart');
    if (!file.existsSync()) fail('missing language file: ${file.path}');
    var text = file.readAsStringSync();
    final anchor = overlayAnchor(code);
    if (!text.contains(anchor)) {
      fail('no overlay map in ${file.path} (run migration?)');
    }

    final region = dutchSourceRegion(text, code);
    final lines = <String>[];
    additions.forEach((source, value) {
      final t = (value as Map).cast<String, dynamic>();
      // Skip if this language already carries the key in one of its Dutch-source
      // maps (overlay or base) — avoids duplicate keys. De `t()`-map telt niet
      // mee: die heeft haar eigen sleutelruimte.
      if (region.contains('${dartStr(source)}:')) {
        skipped++;
        return;
      }
      lines.add('  ${dartStr(source)}: ${dartStr(t[code].toString())},');
      inserted++;
    });
    if (lines.isEmpty) continue;
    text =
        withOverlayEntries(text, anchor, lines) ??
        fail('overlay map in ${file.path} has no `{`');
    file.writeAsStringSync(text);
    touched.add(file.path);
  }

  if (unchanged.isNotEmpty) {
    _addToWhitelists(unchanged, touched);
  }

  // Guarantee format-clean output — the gate that is easy to forget by hand.
  if (touched.isNotEmpty) {
    final fmt = Process.runSync('dart', ['format', ...touched]);
    if (fmt.exitCode != 0) fail('dart format failed:\n${fmt.stderr}');
  }

  stdout.writeln(
    'add_l10n: ${additions.length} string(s) × ${langs.length} languages — '
    '$inserted inserted, $skipped already present. '
    '${unchanged.length} loanword(s) whitelisted. '
    'Touched ${touched.length} file(s).',
  );
  stdout.writeln('Run `make l10n-check` to verify.');
}

/// Add loanwords to the two guard-test whitelists so an identical-in-every-
/// language term (Heatmap, Combo, …) doesn't trip the coverage tests.
void _addToWhitelists(List<String> terms, Set<String> touched) {
  final test = File('test/app_localizations_test.dart');
  if (!test.existsSync()) fail('whitelist test not found: ${test.path}');
  final original = test.readAsStringSync();
  var text = original;
  for (final set in ['unchangedInEnglish', 'unchangedInAllLanguages']) {
    final at = text.indexOf('$set = {');
    if (at < 0) fail('whitelist set `$set` not found in ${test.path}');
    final insertAt = text.indexOf('\n', at) + 1;
    final additions = [
      for (final term in terms)
        if (!_setContains(text, at, dartStr(term))) '      ${dartStr(term)},',
    ];
    if (additions.isEmpty) continue;
    text =
        '${text.substring(0, insertAt)}${additions.join('\n')}\n'
        '${text.substring(insertAt)}';
  }
  if (text == original) return; // every loanword already whitelisted
  test.writeAsStringSync(text);
  touched.add(test.path);
}

/// Whether the `{ … }` block starting at [setAt] already lists [literal].
bool _setContains(String text, int setAt, String literal) {
  final open = text.indexOf('{', setAt);
  final close = text.indexOf('};', open);
  if (open < 0 || close < 0) return false;
  return text.substring(open, close).contains(literal);
}
