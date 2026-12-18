import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/services/file/ociserve_import_save.dart';
import 'package:ocideck/services/import/document_import_service.dart';
import 'package:ocideck/services/import/presentation_import_service.dart';
import 'package:ocideck/services/import/utils/archive_utils.dart';

import 'import/helpers/docx_fixture.dart';
import 'import/helpers/ods_fixture.dart';
import 'import/helpers/odt_fixture.dart';
import 'import/helpers/pptx_fixture.dart';
import 'import/helpers/xlsx_fixture.dart';

MarkdownDocument _read(String name, Uint8List bytes) => MarkdownDocument.parse(
  importDocumentBytes(bytes, filename: name).markdown!,
);

String _part(Uint8List bytes, String part) =>
    utf8.decode(safeDecodeZip(bytes).find(part)!.content);

Future<Uint8List?> _change(
  String name,
  Uint8List bytes,
  String from,
  String to,
) {
  final doc = _read(name, bytes);
  expect(doc.source, contains(from));
  final save = OciServeImportSave.open(name, bytes, document: doc)!;
  return save.encode(document: doc.withBody(doc.body.replaceFirst(from, to)));
}

void main() {
  for (final (name, bytes, part) in [
    ('Brief.docx', docxFixture(), 'word/document.xml'),
    ('Brief.odt', odtFixture(), 'content.xml'),
  ]) {
    test('$name behoudt alle andere onderdelen, stijl, links en XML', () async {
      final result = await _change(name, bytes, 'Titel', 'Blauw & geel');
      expect(result, isNotNull);
      final saved = safeDecodeZip(result!);
      for (final file in safeDecodeZip(bytes)) {
        if (file.name == part) {
          expect(
            _part(result, part),
            utf8.decode(file.content).replaceFirst('Titel', 'Blauw &amp; geel'),
          );
        } else {
          expect(saved.find(file.name)!.content, file.content);
        }
      }
      expect(_read(name, result).body, contains('Blauw & geel'));
      final emphasis = await _change(name, bytes, 'vet', 'dik');
      expect(emphasis, isNotNull);
      expect(
        _part(emphasis!, part),
        _part(bytes, part).replaceFirst('>vet<', '>dik<'),
      );
    });
  }

  for (final (name, bytes) in [
    ('Plan.pptx', pptxFixture()),
    ('Plan.potx', pptxFixture()),
    ('Plan.odp', odpFixture()),
  ]) {
    test('$name past alleen de tekst van de originele dia aan', () async {
      final importer = PresentationImportService();
      final deck = (await importer.importBytes(bytes, filename: name)).deck!;
      final source = OciServeImportSave.open(name, bytes, deck: deck)!;
      final slide = deck.slides.single;
      final edited = deck.copyWith(
        slides: [
          name.endsWith('.odp')
              ? slide.copyWith(
                  customMarkdown: slide.customMarkdown.replaceFirst(
                    'Plan',
                    'Bijgesteld plan',
                  ),
                )
              : slide.copyWith(title: 'Bijgesteld plan'),
        ],
      );
      final result = await source.encode(deck: edited);
      expect(result, isNotNull);
      final path = name.endsWith('.odp')
          ? 'content.xml'
          : 'ppt/slides/slide1.xml';
      expect(
        _part(result!, path),
        _part(bytes, path).replaceFirst('>Plan<', '>Bijgesteld plan<'),
      );
      final reread = (await importer.importBytes(result, filename: name)).deck!;
      expect(reread.title, 'Bijgesteld plan');
      expect(await source.encode(deck: deck), bytes);
      expect(await source.encode(deck: deck.copyWith(slides: [])), isNull);
      expect(
        await source.encode(deck: edited.copyWith(title: 'Een andere titel')),
        isNull,
      );
      expect(
        await source.encode(
          deck: edited.copyWith(userNotes: {slide.id: 'Extra notitie'}),
        ),
        isNull,
      );
      expect(OciServeImportSave.open('Plan.key', bytes, deck: deck), isNull);
    });
  }

  for (final (name, bytes) in [
    ('Plan.xlsx', xlsxFixture()),
    ('Plan.ods', odsFixture()),
  ]) {
    test('$name bewaart een cel zonder de werkmap te vervangen', () async {
      final result = await _change(name, bytes, 'Kolom', 'Periode');
      expect(result, isNotNull);
      expect(_read(name, result!).body, contains('| Periode | Waarde |'));
      expect(_read(name, result).body, contains('| A | 42 |'));
    });
  }

  test(
    'XLSX wijzigt direct getal en tekst, nooit formule of cachewaarde',
    () async {
      final bytes = xlsxFixture(
        sheets: {
          'Data':
              '<row r="1"><c r="A1" t="inlineStr"><is><t>Aantal</t></is></c><c r="B1"><v>12</v></c>'
              '<c r="C1"><f>2+3</f><v>5</v></c></row>',
        },
      );
      final result = await _change(
        'Data.xlsx',
        bytes,
        'Aantal | 12',
        'Basis | 14',
      );
      expect(result, isNotNull);
      expect(
        _part(result!, 'xl/worksheets/sheet1.xml'),
        contains('<f>2+3</f><v>5</v>'),
      );
      expect(await _change('Data.xlsx', bytes, '5', '6'), isNull);
      expect(await _change('Data.xlsx', bytes, '12', '=6+6'), isNull);
    },
  );

  test(
    'XLSX wijst een onbedoelde tweede celwijziging af bij gedeelde tekenreeksen',
    () async {
      final bytes = xlsxFixture(
        sheets: {
          'Data':
              '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>0</v></c></row>',
        },
      );
      expect(await _change('Data.xlsx', bytes, 'Kolom', 'Groep'), isNull);
      final hidden = xlsxFixture(
        extra: {
          'xl/worksheets/unlisted.xml': utf8.encode(
            '<worksheet><sheetData><row><c t="s"><v>0</v></c></row></sheetData></worksheet>',
          ),
        },
      );
      expect(await _change('Data.xlsx', hidden, 'Kolom', 'Groep'), isNull);
    },
  );

  test(
    'DOCX weigert dubbelzinnige tekst, structuur, bescherming en ondertekening',
    () async {
      final duplicate = docxFixture(
        body: '<w:p><w:r><w:t>Titel</w:t></w:r></w:p>' * 2,
      );
      expect(await _change('Brief.docx', duplicate, 'Titel', 'Anders'), isNull);
      expect(
        await _change('Brief.docx', docxFixture(), 'Titel', 'Titel\n\nExtra'),
        isNull,
      );
      for (final binary in [
        {'_xmlsignatures/sig1.xml': utf8.encode('<Signature/>')},
        {
          'word/settings.xml': utf8.encode(
            '<settings><documentProtection/></settings>',
          ),
        },
      ]) {
        expect(
          await _change(
            'Brief.docx',
            docxFixture(binaries: binary),
            'Titel',
            'Anders',
          ),
          isNull,
        );
      }
    },
  );

  test(
    'CSV bewaart BOM, CRLF en aanhalingstekens, weigert formule-invoer',
    () async {
      final csv = '\ufeffGroep;Totaal\r\n"West";12\r\n';
      final bytes = utf8.encode(csv);
      final document = _read('Kaart.csv', bytes);
      final writer = OciServeImportSave.open(
        'Kaart.csv',
        bytes,
        document: document,
      )!;
      for (final value in ['Zuid', 'Oost', 'West']) {
        final result = await writer.encode(
          document: document.withBody(
            document.body.replaceFirst('West', value),
          ),
        );
        expect(result, utf8.encode(csv.replaceFirst('West', value)));
      }
      for (final value in ['=2+2', '+2', '@data', 'Zuid;Oost']) {
        expect(await _change('Kaart.csv', bytes, 'West', value), isNull);
      }
    },
  );
}

Uint8List odpFixture() {
  const office = 'urn:oasis:names:tc:opendocument:xmlns';
  final xml =
      '<office:document-content xmlns:office="$office:office:1.0" xmlns:draw="$office:drawing:1.0" '
      'xmlns:text="$office:text:1.0" xmlns:presentation="$office:presentation:1.0">'
      '<office:body><office:presentation><draw:page draw:name="p1">'
      '<draw:frame presentation:class="title"><draw:text-box><text:p>Plan</text:p></draw:text-box></draw:frame>'
      '<draw:frame presentation:class="outline"><draw:text-box><text:p>Een</text:p></draw:text-box></draw:frame>'
      '</draw:page></office:presentation></office:body></office:document-content>';
  return ZipEncoder().encodeBytes(
    Archive()
      ..add(
        ArchiveFile.bytes(
          'mimetype',
          utf8.encode('application/vnd.oasis.opendocument.presentation'),
        ),
      )
      ..add(ArchiveFile.bytes('content.xml', utf8.encode(xml))),
  );
}
