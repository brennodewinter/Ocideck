#!/usr/bin/env dart

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

Future<void> main(List<String> arguments) async {
  final paths = possibleTaggedSuites(Directory('test'));
  final process = await Process.start('flutter', [
    'test',
    ...paths,
    ...arguments,
  ], mode: ProcessStartMode.inheritStdio);
  exitCode = await process.exitCode;
}

/// Flutter evaluates the actual tag expression after loading these suites.
///
/// Include computed tags as well as literals. If a helper can register tagged
/// tests, keep discovery over the whole tree because its callers are unknown.
List<String> possibleTaggedSuites(Directory root) {
  final candidates = <String>[];
  try {
    for (final entry in root.listSync(recursive: true, followLinks: false)) {
      if (entry is Link) return [root.path];
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      final parsed = parseString(
        content: entry.readAsStringSync(),
        path: entry.path,
        throwIfDiagnostics: false,
      );
      if (parsed.errors.isNotEmpty) return [root.path];
      final visitor = _TagMetadata();
      parsed.unit.accept(visitor);
      if (!visitor.found) continue;
      if (!entry.path.endsWith('_test.dart')) return [root.path];
      candidates.add(entry.path);
    }
  } on FileSystemException {
    return [root.path];
  }
  return candidates.isEmpty ? [root.path] : (candidates..sort());
}

class _TagMetadata extends RecursiveAstVisitor<void> {
  bool found = false;

  @override
  void visitAnnotation(Annotation node) {
    if (node.name.toSource().split('.').last.trim() == 'Tags') found = true;
    super.visitAnnotation(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == 'tags') found = true;
    super.visitNamedArgument(node);
  }
}
