@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ocideck_form_core/ocideck_form_core.dart';
import 'package:test/test.dart';

const _protocol = 'ocideck-form-validator/1';
const _fixture = '''<!-- form id=proef version=1 rules=1 lang=nl -->
# Publicatietekst

<!-- field id=aantal type=number required -->
Aantal
<!-- answer -->
<!-- /field id=aantal -->

<!-- field id=toestemming type=consent required -->
Akkoord met het gepubliceerde formulier.
<!-- answer -->
<!-- /field id=toestemming -->
''';

void main() {
  late String executable;

  setUpAll(() async {
    final workspace = await Directory.systemTemp.createTemp('form-validator-');
    addTearDown(() => workspace.delete(recursive: true));
    final name = Platform.isWindows ? 'form-validator.exe' : 'form-validator';
    executable = '${workspace.path}${Platform.pathSeparator}$name';
    final build = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'exe',
      '-o',
      executable,
      'bin/ocideck_form_validator.dart',
    ]);
    expect(build.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');
  });

  Future<ProcessResult> run(Map<String, Object> request) =>
      _runValidator(executable, request);

  test(
    'parses the published grammar and returns field IDs and types',
    () async {
      final result = await run(_parse(_fixture));
      final response = _response(result);
      expect(response['valid'], true);
      expect(response['declares_retention'], false);
      expect(response['fields'], [
        {'id': 'aantal', 'type': 'number'},
        {'id': 'toestemming', 'type': 'consent'},
      ]);
      expect(result.stdout, isNot(contains('Publicatietekst')));
    },
  );

  test('reports a retention declaration without copying its text', () async {
    const canary = 'private-retention-clause';
    final result = await run(
      _parse(
        _fixture.replaceFirst('lang=nl', 'lang=nl retain-unused="$canary"'),
      ),
    );
    final response = _response(result);
    expect(response['valid'], true);
    expect(response['declares_retention'], true);
    expect(result.stdout, isNot(contains(canary)));
  });

  test('rejects a newer rule version and unknown rules', () async {
    final future = _response(
      await run(_parse(_fixture.replaceFirst('rules=1', 'rules=2'))),
    );
    expect(future['valid'], false);
    expect(_codes(future), contains('rules-too-new'));
    final unknown = _response(
      await run(
        _parse(_fixture.replaceFirst('type=number', 'type=number mysterie=2')),
      ),
    );
    expect(unknown['valid'], false);
    expect(_codes(unknown), contains('unknown-rule'));
  });

  test(
    'reports a prefilled answer by field and line without its value',
    () async {
      const canary = 'private-prefilled-answer';
      final result = await run(_parse(_answer(_fixture, 'aantal', canary)));
      final response = _response(result);
      expect(response['valid'], false);
      expect(response['fields'], isNull);
      expect(
        response['diagnostics'],
        contains(
          equals({
            'code': 'prefilled-answer',
            'severity': 'error',
            'line': 6,
            'field_id': 'aantal',
          }),
        ),
      );
      expect(result.stdout, isNot(contains(canary)));
    },
  );

  test(
    'validates a ZIP against the exact immutable published Markdown',
    () async {
      final submission = _answer(
        _answer(_fixture, 'aantal', '12'),
        'toestemming',
        '- [x]',
      );
      final archive = _bundle(submission);
      final response = _response(await run(_review(_fixture, archive)));
      expect(response['valid'], true);
      expect(response['fields'], isNull);
      expect(response['declares_retention'], isNull);
      final changed = _response(
        await run(
          _review(
            _fixture.replaceFirst('Publicatietekst', 'Nieuwe versie'),
            archive,
          ),
        ),
      );
      expect(changed['valid'], false);
      expect(_codes(changed), contains('template-text-altered'));
    },
  );

  test(
    'reports answer and consent errors without echoing submitted data',
    () async {
      const canary = 'confidential-answer-canary';
      final archive = _bundle(
        _answer(_answer(_fixture, 'aantal', canary), 'toestemming', '- [ ]'),
      );
      final result = await run(_review(_fixture, archive));
      final response = _response(result);
      expect(response['valid'], false);
      expect(
        _codes(response),
        containsAll(['bad-number', 'consent-not-given']),
      );
      expect(result.stdout, isNot(contains(canary)));
      expect(result.stdout, isNot(contains('facts')));
    },
  );

  test('reports malformed ZIP as a validation result', () async {
    final response = _response(
      await run(_review(_fixture, Uint8List.fromList([0x50, 0x4b]))),
    );
    expect(response['valid'], false);
    expect(_codes(response), contains('bad-zip'));
  });

  test('rejects malformed protocol requests without exposing input', () async {
    for (final request in [
      {..._parse(_fixture), 'protocol': 'private-unsupported-protocol'},
      {..._parse(_fixture), 'extra': 'private-extra-key'},
      _parse('é' * (32 * 1024 + 1)),
      {..._review(_fixture, Uint8List(0)), 'package_base64': 'PR=='},
    ]) {
      final result = await run(request);
      expect(result.exitCode, 64);
      expect(result.stdout, isEmpty);
      expect(result.stderr, 'Invalid validator request.\n');
    }
  });
}

Map<String, Object> _parse(String markdown) => {
  'protocol': _protocol,
  'operation': 'parse',
  'markdown': markdown,
};

Map<String, Object> _review(String markdown, Uint8List archive) => {
  'protocol': _protocol,
  'operation': 'review',
  'markdown': markdown,
  'package_base64': base64Encode(archive),
};

String _answer(String source, String field, String value) =>
    source.replaceFirst(
      '<!-- answer -->\n<!-- /field id=$field -->',
      '<!-- answer -->\n$value\n<!-- /field id=$field -->',
    );

Uint8List _bundle(String submission) => buildFormPackage(
  submission: submission,
  template: _fixture,
  spec: (parseForm(_fixture) as ParsedForm).spec,
  images: {},
  submissionId: 'aaaaaaaaaaaaaaaaaaaaaaaaaa',
  created: DateTime.utc(2026, 11, 29),
  clientRules: kFormRulesVersion,
);

Iterable<Object?> _codes(Map<String, dynamic> result) =>
    (result['diagnostics'] as List).map(
      (diagnostic) => (diagnostic as Map)['code'],
    );

Map<String, dynamic> _response(ProcessResult result) {
  expect(result.exitCode, 0, reason: result.stderr.toString());
  expect(result.stderr, isEmpty);
  final response = jsonDecode(result.stdout as String) as Map<String, dynamic>;
  expect(response['protocol'], _protocol);
  expect(response['rules_version'], kFormRulesVersion);
  return response;
}

Future<ProcessResult> _runValidator(
  String executable,
  Map<String, Object> request,
) async {
  final process = await Process.start(executable, []);
  final output = process.stdout.transform(utf8.decoder).join();
  final errors = process.stderr.transform(utf8.decoder).join();
  process.stdin.writeln(jsonEncode(request));
  await process.stdin.close();
  return ProcessResult(
    process.pid,
    await process.exitCode,
    await output,
    await errors,
  );
}
