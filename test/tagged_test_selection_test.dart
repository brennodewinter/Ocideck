import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../tool/run_tagged_flutter_tests.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ocideck-tagged-suites-');
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  String fixture(String name, String content) {
    final path = p.join(root.path, name);
    File(path).writeAsStringSync(content);
    return path;
  }

  test('selects file annotations and named tags, including computed tags', () {
    final annotation = fixture(
      'annotated_test.dart',
      "@Tags(['registration']) library;",
    );
    final named = fixture(
      'named_test.dart',
      "void main() {test('scale', () {}, tags: config.tags);}",
    );
    fixture('plain_test.dart', 'void main() {} // tags: benchmark');
    expect(possibleTaggedSuites(root), [annotation, named]);
  });

  test('scans all suites when a helper can register tagged tests', () {
    fixture('plain_test.dart', 'void main() {}');
    fixture('helper.dart', "void register() {test('x', () {}, tags: tags);}");
    expect(possibleTaggedSuites(root), [root.path]);
  });

  test('lets Flutter report syntax errors during full discovery', () {
    fixture('broken_test.dart', 'void main( ');
    expect(possibleTaggedSuites(root), [root.path]);
  });
}
