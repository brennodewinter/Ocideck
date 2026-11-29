import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ocideck_form_core/ocideck_form_core.dart';

const _protocol = 'ocideck-form-validator/1';
const _maxRequestBytes = 161 * 1024 * 1024;
const _maxResponseBytes = 256 * 1024;
const _maxMarkdownBytes = 64 * 1024;
const _maxDiagnostics = 100;
const _limits = FormPackageLimits();
final _fieldIdPattern = RegExp(r'^[a-z][a-z0-9-]{0,127}$');

Future<void> main(List<String> args) async {
  if (args.length == 1 && args.single == '--version') {
    stdout.writeln(jsonEncode(_version()));
    return;
  }
  if (args.isNotEmpty) {
    stderr.writeln('Usage: ocideck-form-validator [--version]');
    exitCode = 64;
    return;
  }

  final _Request request;
  try {
    request = _decodeRequest(await _readInput());
  } on FormatException {
    stderr.writeln('Invalid validator request.');
    exitCode = 64;
    return;
  } on Object {
    stderr.writeln('Could not read the validator request.');
    exitCode = 70;
    return;
  }

  try {
    final result = _validate(request);
    final output = utf8.encode('${jsonEncode(result)}\n');
    if (output.length > _maxResponseBytes) {
      throw StateError('Validator response exceeds its bound');
    }
    stdout.add(output);
    await stdout.flush();
  } on Object {
    stderr.writeln('Validator execution failed.');
    exitCode = 70;
  }
}

Map<String, Object> _version() => {
  'protocol': _protocol,
  'rules_version': kFormRulesVersion,
};

Future<Uint8List> _readInput() async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in stdin) {
    if (chunk.length > _maxRequestBytes - builder.length) {
      throw const FormatException();
    }
    builder.add(chunk);
  }
  return builder.takeBytes();
}

class _Request {
  const _Request(this.markdown, this.archive, this.undecodable);

  final String markdown;
  final Uint8List? archive;
  final Set<String> undecodable;
}

_Request _decodeRequest(Uint8List input) {
  final value = jsonDecode(utf8.decode(input));
  if (value is! Map<String, dynamic> || value['protocol'] != _protocol) {
    throw const FormatException();
  }
  final markdown = value['markdown'];
  if (markdown is! String || !_boundedUTF8(markdown, _maxMarkdownBytes)) {
    throw const FormatException();
  }
  const parseKeys = {'protocol', 'operation', 'markdown'};
  switch (value['operation']) {
    case 'parse':
      if (!value.keys.every(parseKeys.contains)) throw const FormatException();
      return _Request(markdown, null, const {});
    case 'review':
      const reviewKeys = {...parseKeys, 'package_base64', 'undecodable'};
      final encoded = value['package_base64'];
      if (!value.keys.every(reviewKeys.contains) || encoded is! String) {
        throw const FormatException();
      }
      final paths = value.containsKey('undecodable')
          ? _decodeUndecodable(value['undecodable'])
          : const <String>{};
      return _Request(markdown, _decodeArchive(encoded), paths);
    default:
      throw const FormatException();
  }
}

bool _boundedUTF8(String value, int limit) {
  if (value.length > limit) return false;
  final encoded = utf8.encode(value);
  return encoded.length <= limit && utf8.decode(encoded) == value;
}

Set<String> _decodeUndecodable(Object? value) {
  if (value is! List || value.length > _limits.maxFiles) {
    throw const FormatException();
  }
  final paths = <String>{};
  for (final path in value) {
    if (path is! String ||
        !path.startsWith('images/') ||
        !_boundedUTF8(path, 255) ||
        !paths.add(path)) {
      throw const FormatException();
    }
  }
  return paths;
}

int _base64Digit(int char) => switch (char) {
  >= 65 && <= 90 => char - 65,
  >= 97 && <= 122 => char - 71,
  >= 48 && <= 57 => char + 4,
  43 => 62,
  47 => 63,
  _ => -1,
};

Uint8List _decodeArchive(String value) {
  if (value.isEmpty) return Uint8List(0);
  final maxEncodedLength = ((_limits.maxPackageBytes + 2) ~/ 3) * 4;
  if (value.length % 4 != 0 || value.length > maxEncodedLength) {
    throw const FormatException();
  }
  final padding = value.endsWith('==')
      ? 2
      : value.endsWith('=')
      ? 1
      : 0;
  final end = value.length - padding;
  if (value.length ~/ 4 * 3 - padding > _limits.maxPackageBytes) {
    throw const FormatException();
  }
  for (var i = 0; i < end; i++) {
    if (_base64Digit(value.codeUnitAt(i)) < 0) throw const FormatException();
  }
  final last = _base64Digit(value.codeUnitAt(end - 1));
  final unusedBits = padding == 2 ? 0x0f : (padding == 1 ? 0x03 : 0);
  if ((last & unusedBits) != 0) throw const FormatException();
  return base64Decode(value);
}

Map<String, Object> _validate(_Request request) {
  final archive = request.archive;
  if (archive == null) return _parse(request.markdown);
  return switch (readFormPackage(archive, limits: _limits)) {
    FormPackageRefused(:final problems) => _result([
      for (final problem in problems) _Diagnostic(problem.issue.wireName),
    ]),
    final FormPackageOpened opened => _review(request, opened),
  };
}

Map<String, Object> _parse(String markdown) {
  switch (parseForm(markdown)) {
    case NotAForm():
      return _result(const [_Diagnostic('not-a-form')]);
    case BrokenForm(:final problems):
      return _result(problems.map(_Diagnostic.form).toList());
    case ParsedForm(:final spec, :final notes):
      return _result([
        for (final note in notes)
          note.code == FormIssueCode.unknownRule
              ? _Diagnostic(
                  note.code.wireName,
                  line: note.line,
                  field: note.fieldId,
                )
              : _Diagnostic.form(note),
        if (spec.fields.isEmpty) const _Diagnostic('no-fields'),
        for (final field in spec.fields)
          if (markdown
              .substring(field.zone.start, field.zone.end)
              .trim()
              .isNotEmpty)
            _Diagnostic(
              'prefilled-answer',
              line: field.answer.line,
              field: field.id,
            ),
      ], published: spec);
  }
}

Map<String, Object> _review(_Request request, FormPackageOpened opened) {
  final reviewed = reviewFormPackage(opened, [
    request.markdown,
  ], undecodable: request.undecodable);
  // Only published field IDs may leave review. A submission can introduce its
  // own fields or put an answer in a forged marker.
  final publishedFields = {
    for (final field in reviewed.spec?.fields ?? <FormFieldSpec>[]) field.id,
  };
  return _result([
    for (final problem in reviewed.problems)
      _Diagnostic.form(
        problem,
        includeField: publishedFields.contains(problem.fieldId),
      ),
  ]);
}

class _Diagnostic {
  const _Diagnostic(
    this.code, {
    this.severity = FormSeverity.error,
    this.line,
    this.field,
  });

  factory _Diagnostic.form(FormProblem problem, {bool includeField = true}) =>
      _Diagnostic(
        problem.code.wireName,
        severity: problem.severity,
        line: problem.line,
        field: includeField ? problem.fieldId : null,
      );

  final String code;
  final FormSeverity severity;
  final int? line;
  final String? field;

  Map<String, Object> toJson() {
    final safeField = field;
    return {
      'code': code,
      'severity': severity.name,
      'line': ?line,
      if (safeField != null && _fieldIdPattern.hasMatch(safeField))
        'field_id': safeField,
    };
  }
}

Map<String, Object> _result(
  List<_Diagnostic> diagnostics, {
  FormSpec? published,
}) {
  final firstError = diagnostics.indexWhere(
    (problem) => problem.severity == FormSeverity.error,
  );
  final valid = firstError < 0;
  final visible = diagnostics.take(_maxDiagnostics).toList();
  if (firstError >= _maxDiagnostics) {
    visible[visible.length - 1] = diagnostics[firstError];
  }
  return {
    ..._version(),
    'valid': valid,
    'diagnostics': [for (final problem in visible) problem.toJson()],
    if (valid && published != null) ...{
      'fields': [
        for (final field in published.fields)
          {'id': field.id, 'type': field.type},
      ],
      'declares_retention': published.retainUnused != null,
    },
  };
}
