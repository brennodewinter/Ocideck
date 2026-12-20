@TestOn('vm')
@Tags(['registration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  const pad = '.forgejo/workflows/web-gate.yml';
  final yaml = loadYaml(File(pad).readAsStringSync()) as YamlMap;

  test('OciServe journey uses the same server and browsers in all gates', () {
    const path = 'tool/web-wasm-check/ociserve';
    final action = File('$path/action.yml').readAsStringSync();
    final script = File('$path/run.sh').readAsStringSync();
    final revision = RegExp(r'revision=([a-f0-9]{40})').firstMatch(script)![1];
    final checkout = File('$path/checkout.sh').readAsStringSync();
    expect(checkout, contains('revision=$revision'));
    expect(checkout, contains('StrictHostKeyChecking=yes'));
    expect(checkout, contains('[pawprint.vigilis.online]:2222 ssh-ed25519'));
    expect(checkout, contains('rev-parse FETCH_HEAD'));
    expect(checkout, contains('unset OCISERVE_READ_KEY'));
    expect(action, contains('ociserve/checkout.sh'));
    expect(action, contains('playwright install --with-deps chromium webkit'));
    expect(script, contains('for engine in chromium webkit'));
    for (final name in ['web-gate', 'release', 'release-channel']) {
      final workflow = File('.forgejo/workflows/$name.yml').readAsStringSync();
      final prefix = name == 'release-channel' ? './controller/' : './';
      expect(workflow, contains('uses: $prefix$path'));
      expect(workflow, contains('secrets.OCISERVE_READ_KEY'));
      if (name == 'web-gate') {
        expect(workflow, contains('head.repo.full_name == github.repository'));
      }
    }
  });

  test('$pad tests browser inputs automatically on PRs and main', () {
    final triggers = yaml['on'] as YamlMap;
    expect(triggers.containsKey('workflow_dispatch'), isTrue);
    for (final event in ['push', 'pull_request']) {
      expect(triggers[event]['branches'], contains('main'));
      expect(
        triggers[event]['paths'],
        containsAll([
          'lib/**',
          'web/**',
          'assets/**',
          'packages/**',
          'pubspec.yaml',
          'pubspec.lock',
          '.tool-versions',
          'Makefile',
          'tool/web-wasm-check/**',
        ]),
      );
    }
  });

  test('the full local gate runs the browser after building the bundle', () {
    final makefile = File('Makefile').readAsStringSync();
    final rule = RegExp(
      r'^check-full-locked: (.+)$',
      multiLine: true,
    ).firstMatch(makefile)!.group(1)!;
    expect(rule.split(' '), containsAll(['check-web', 'check-web-browser']));
    expect(
      makefile,
      contains('node --test tool/web-wasm-check/probe.test.cjs'),
    );
    for (final mode in ['auto', 'fallback', 'single-thread']) {
      expect(makefile, contains('probe.cjs build/web chromium $mode 1'));
    }
    expect(
      rule.indexOf('check-web-browser'),
      greaterThan(rule.indexOf('check-web ')),
    );
  });

  test('$pad draait de canonieke webpoort', () {
    final commandos = [
      for (final job in (yaml['jobs'] as YamlMap).values)
        for (final stap in (job as YamlMap)['steps'] as YamlList? ?? const [])
          ((stap as YamlMap)['run'] as String?) ?? '',
    ];
    expect(commandos.any((c) => c.trim() == 'make check-web'), isTrue);
    expect(commandos.any((c) => c.contains('make check-web-browser')), isTrue);
    final steps = yaml['jobs']['web-gate']['steps'] as YamlList;
    final evidence = steps.cast<YamlMap>().singleWhere(
      (s) => '${s['uses']}'.contains('upload-artifact'),
    );
    expect(evidence['if'], 'always()');
    expect(evidence['with']['path'], 'build/web-browser/');
  });

  test('$pad houdt de jobtijd boven de gemeten looptijd onder belasting', () {
    // #3738: de webpoort liep op de gedeelde runner tegen de 60 minuten aan
    // en viel daarna om op docker-in-docker, niet op de bundel zelf.
    expect(
      yaml['jobs']['web-gate']['timeout-minutes'] as int,
      greaterThanOrEqualTo(90),
    );
  });

  test('$pad gebruikt het gepinde CI-image', () {
    final images = [
      for (final job in (yaml['jobs'] as YamlMap).values)
        ((job as YamlMap)['container'] as YamlMap?)?['image'] as String?,
    ];
    expect(
      images,
      everyElement(
        startsWith('pawprint.vigilis.online/librekat/ocideck-ci:flutter-'),
      ),
    );
  });
}
