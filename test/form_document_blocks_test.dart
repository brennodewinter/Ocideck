import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/form_document_blocks.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';

import 'support/fastest_of.dart';

/// Een geldig formulier; de regelnummers (0-gebaseerd) staan in de commentaren.
const String formulier = '''<!-- form id=f version=1 -->
# Formulier

Welkom.

<!-- notice -->
We bewaren je gegevens.
<!-- /notice -->

## A. Jij

<!-- field id=naam type=text required -->
**Naam**
<!-- answer -->
Sari
<!-- /field id=naam -->

<!-- field id=verhaal type=prose -->
## Het verhaal
> uitleg
<!-- answer -->

<!-- /field id=verhaal -->

Tot slot.
''';

String _formulierMetVelden(int aantal) {
  final bron = StringBuffer('<!-- form id=f -->\n');
  for (var i = 0; i < aantal; i++) {
    bron.write(
      '<!-- field id=f$i type=text -->\nL$i\n<!-- answer -->\nx\n<!-- /field id=f$i -->\n',
    );
  }
  return bron.toString();
}

void main() {
  group('scanFormBlocks', () {
    test('legt kop, notice en velden vast als atomaire blokken', () {
      final scan = scanFormBlocks(formulier);
      expect(scan.blocks.map((b) => b.kind), [
        FormBlockKind.header,
        FormBlockKind.notice,
        FormBlockKind.field,
        FormBlockKind.field,
      ]);
      // regelindex 0: de form-marker; 5-7: notice; 11-15: eerste veld.
      expect(
        [for (final b in scan.blocks) (b.start, b.end)],
        [(0, 1), (5, 8), (11, 16), (17, 23)],
      );
    });

    test('isAtomicLine en blockAt kennen alleen regels in een blok', () {
      final scan = scanFormBlocks(formulier);
      for (final line in [0, 5, 6, 7, 11, 13, 15, 17, 22]) {
        expect(scan.isAtomicLine(line), isTrue, reason: 'regel $line');
      }
      for (final line in [1, 3, 4, 8, 9, 10, 16, 23, 24]) {
        expect(scan.isAtomicLine(line), isFalse, reason: 'regel $line');
        expect(scan.blockAt(line), isNull);
      }
      expect(scan.blockAt(13)!.kind, FormBlockKind.field);
    });

    test(
      'de markerregels zijn alleen de drie per veld, twee per notice, en de kop',
      () {
        expect(scanFormBlocks(formulier).markerLines, {
          0,
          5,
          7,
          11,
          13,
          15,
          17,
          20,
          22,
        });
      },
    );

    test('een notice na de velden staat in documentvolgorde', () {
      const na = '''<!-- form id=f -->
<!-- field id=a type=text -->
L
<!-- answer -->
<!-- /field id=a -->
<!-- notice -->
x
<!-- /notice -->
''';
      expect(scanFormBlocks(na).blocks.map((b) => b.kind), [
        FormBlockKind.header,
        FormBlockKind.field,
        FormBlockKind.notice,
      ]);
    });

    test('front matter erboven schuift de indices mee', () {
      final scan = scanFormBlocks('---\ntheme: x\n---\n\n$formulier');
      expect(scan.blocks.first.start, 4);
    });

    test('een document zonder formulier levert niets', () {
      for (final doc in [
        '',
        '# Titel\n\ntekst',
        '<!-- toc -->\n# a',
        '<!-- a note -->',
      ]) {
        final scan = scanFormBlocks(doc);
        expect(scan.isEmpty, isTrue, reason: doc);
        expect(scan.isAtomicLine(0), isFalse);
      }
    });

    test('markers in een codeblok maken er geen formulier van', () {
      final readme =
          '```\n<!-- form id=f -->\n<!-- field id=a type=text -->\n```\n';
      expect(scanFormBlocks(readme).isEmpty, isTrue);
    });

    test(
      'een kapot formulier levert geen atomaire bereiken: het blijft zichtbaar kapot',
      () {
        final kapot = formulier.replaceFirst('<!-- /field id=naam -->\n', '');
        expect(parseForm(kapot), isA<BrokenForm>());
        expect(scanFormBlocks(kapot).isEmpty, isTrue);
        final dubbel = formulier
            .replaceFirst('id=verhaal', 'id=naam')
            .replaceFirst('/field id=verhaal', '/field id=naam');
        expect(scanFormBlocks(dubbel).isEmpty, isTrue);
      },
    );

    test('hetzelfde tekstobject geeft dezelfde scan terug', () {
      final a = scanFormBlocks(formulier);
      expect(identical(scanFormBlocks(formulier), a), isTrue);
      expect(
        identical(scanFormBlocks(String.fromCharCodes(formulier.codeUnits)), a),
        isTrue,
      );
    });

    test('CRLF-bronnen geven dezelfde bereiken', () {
      final lf = scanFormBlocks(
        formulier,
      ).blocks.map((b) => (b.start, b.end)).toList();
      final crlf = scanFormBlocks(
        formulier.replaceAll('\n', '\r\n'),
      ).blocks.map((b) => (b.start, b.end)).toList();
      expect(crlf, lf);
    });

    test('houdt ook bij veel velden de volledige uitkomst', () {
      expect(scanFormBlocks(_formulierMetVelden(2000)).blocks, hasLength(2001));
      final plain = List.generate(
        20000,
        (i) => 'regel $i met <!-- een opmerking -->',
      ).join('\n');
      expect(scanFormBlocks(plain), same(FormBlockScan.none));
    });

    test('formulierscan schaalt mee met het aantal velden', () {
      const schaal = 4;
      final klein = _formulierMetVelden(500);
      final groot = _formulierMetVelden(500 * schaal);

      void scanZonderMemo(String bron) {
        scanFormBlocks('');
        scanFormBlocks(bron);
      }

      scanZonderMemo(klein);
      scanZonderMemo(groot);
      var laagsteVerhouding = double.infinity;
      for (var poging = 0; poging < 3; poging++) {
        final kleineScans = fastestOf(3, () {
          for (var i = 0; i < schaal; i++) {
            scanZonderMemo(klein);
          }
        });
        final groteScan = fastestOf(3, () => scanZonderMemo(groot));
        final verhouding =
            groteScan.inMicroseconds / kleineScans.inMicroseconds;
        if (verhouding < laagsteVerhouding) laagsteVerhouding = verhouding;
      }

      // Gelijk werk op dezelfde machine. Lineaire groei zit rond 1, kwadratische
      // groei rond 4. De aparte meetstap draait met één test tegelijk.
      expect(laagsteVerhouding, lessThan(2.5));
    }, tags: 'benchmark');
  });

  group('stripFormMarkers', () {
    test(
      'maakt van elke markerregel een lege regel, en houdt het aantal regels',
      () {
        final out = stripFormMarkers(formulier);
        expect(out.split('\n').length, formulier.split('\n').length);
        expect(out, isNot(contains('<!--')));
        expect(out, contains('**Naam**'));
        expect(out, contains('Sari'));
        expect(out, contains('## Het verhaal'));
        expect(out, contains('> uitleg'));
        expect(out, contains('We bewaren je gegevens.'));
      },
    );

    test(
      'alleen markerregels verdwijnen: elke andere regel blijft byte-gelijk',
      () {
        final scan = scanFormBlocks(formulier);
        final before = formulier.split('\n');
        final after = stripFormMarkers(formulier).split('\n');
        for (var i = 0; i < before.length; i++) {
          expect(
            after[i],
            scan.markerLines.contains(i) ? '' : before[i],
            reason: 'regel $i',
          );
        }
      },
    );

    test('CRLF blijft CRLF', () {
      final out = stripFormMarkers(formulier.replaceAll('\n', '\r\n'));
      final scan = scanFormBlocks(formulier);
      final lines = out.split('\n');
      for (final i in scan.markerLines) {
        expect(lines[i], '\r', reason: 'regel $i');
      }
      expect(out, isNot(contains('<!--')));
    });

    test(
      'een markerregel in een antwoord is antwoordtekst en blijft staan',
      () {
        final doc = formulier.replaceFirst('Sari', 'a\n<!-- notice -->\nb');
        final out = stripFormMarkers(doc);
        expect(
          out,
          contains('<!-- notice -->'),
          reason: 'het is tekst van de inzender',
        );
      },
    );

    test('een document zonder (geldig) formulier komt ongewijzigd terug', () {
      const plain = '# Titel\n\n<!-- toc -->\n';
      expect(identical(stripFormMarkers(plain), plain), isTrue);
      final kapot = formulier.replaceFirst('<!-- /field id=naam -->\n', '');
      expect(stripFormMarkers(kapot), kapot);
    });
  });

  test('het voorbeeld in FILE_FORMAT §14.14 is een geldig formulier', () {
    // Een beschrijving van het formaat die zelf niet ontleedt is een belofte
    // die niemand heeft nagelopen.
    final doc = File('docs/FILE_FORMAT.md').readAsStringSync();
    final section = doc.substring(doc.indexOf('### 14.14 Form'));
    final example = RegExp(
      r'````markdown\n(.*?)````',
      dotAll: true,
    ).firstMatch(section)!.group(1)!;

    expect(parseForm(example), isA<ParsedForm>());
    expect(scanFormBlocks(example).blocks.map((b) => b.kind), [
      FormBlockKind.header,
      FormBlockKind.notice,
      FormBlockKind.field,
    ]);
  });
}
