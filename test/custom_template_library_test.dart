import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/library_folder.dart';
import 'package:ocideck/models/markdown_kind.dart';
import 'package:ocideck/services/custom_template_library.dart';
import 'package:ocideck/services/template_content_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late LibraryFolder library;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocideck-templates');
    library = LibraryFolder(name: 'Werk', path: root.path);
  });

  tearDown(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  test('marp is een presentatie en zonder marp een document', () {
    final deck = describeCustomTemplate(
      path: p.join(root.path, 'briefing.md'),
      source: '---\nmarp: true\n---\n\n# Briefing\n\n---\n\n# Vervolg\n',
      library: library,
    );
    expect(deck.kind, MarkdownKind.presentation);
    expect(deck.title, 'Briefing');
    expect(deck.isBroken, isFalse);

    final doc = describeCustomTemplate(
      path: p.join(root.path, 'factuur.md'),
      source: '# Factuur\n\nVaste tekst.\n',
      library: library,
    );
    expect(doc.kind, MarkdownKind.document);
    expect(doc.title, 'Factuur');
    expect(doc.offeredFor(MarkdownKind.document), isTrue);
    expect(doc.offeredFor(MarkdownKind.presentation), isFalse);
  });

  test('leeg of zonder dia’s is niet bruikbaar', () {
    expect(
      describeCustomTemplate(
        path: 'leeg.md',
        source: '   \n',
        library: library,
      ).problem,
      CustomTemplateProblem.empty,
    );
    // Alleen front matter is leeg: dat zou anders één lege dia worden.
    expect(
      describeCustomTemplate(
        path: 'kapot.md',
        source: '---\nmarp: true\n---\n',
        library: library,
      ).problem,
      CustomTemplateProblem.empty,
    );
  });

  test(
    'opslaan maakt templates/ en overschrijft een bestaande naam niet',
    () async {
      final first = await saveCustomTemplate(
        library,
        name: 'Factuur',
        source: '# Factuur\n',
      );
      final second = await saveCustomTemplate(
        library,
        name: 'Factuur',
        source: '# Factuur 2\n',
      );
      expect(first, p.join(root.path, 'templates', 'Factuur.md'));
      expect(second, p.join(root.path, 'templates', 'Factuur_2.md'));
      final found = await scanCustomTemplates([library]);
      expect(found.map((item) => item.title), ['Factuur', 'Factuur 2']);
      expect(found.every((item) => item.kind == MarkdownKind.document), isTrue);
    },
  );

  test(
    'een kapot bestand blijft zichtbaar en een submap telt niet mee',
    () async {
      final dir = Directory(p.join(root.path, 'templates'))..createSync();
      File(p.join(dir.path, 'leeg.md')).writeAsStringSync('  ');
      File(p.join(dir.path, '.verborgen.md')).writeAsStringSync('# Weg\n');
      Directory(p.join(dir.path, 'nested')).createSync();
      File(p.join(dir.path, 'nested', 'ook.md')).writeAsStringSync('# Ook\n');
      final found = await scanCustomTemplates([library]);
      expect(found, hasLength(1));
      expect(found.single.problem, CustomTemplateProblem.empty);
    },
  );

  test('importeren weigert een leeg bestand en maakt de map niet', () async {
    final source = File(p.join(root.path, 'bron.md'))..writeAsStringSync(' \n');
    expect(
      () => importCustomTemplate(library, source.path),
      throwsA(
        isA<CustomTemplateException>().having(
          (error) => error.problem,
          'problem',
          CustomTemplateProblem.empty,
        ),
      ),
    );
    expect(Directory(p.join(root.path, 'templates')).existsSync(), isFalse);
  });

  test('een ontbrekende map is geen fout', () async {
    expect(await scanCustomTemplates([library]), isEmpty);
  });

  test(
    'de parseroute van een eigen presentatie is dezelfde als de ingebouwde',
    () {
      final slides = slidesFromTemplateMarkdown(
        '---\nmarp: true\n---\n\n# Oud\n\n- een\n',
        deckTitle: 'Nieuw',
      );
      expect(slides, isNotNull);
      expect(slides!.first.title, 'Nieuw');
      expect(slidesFromTemplateMarkdown('', deckTitle: 'X'), isNull);
    },
  );
}
