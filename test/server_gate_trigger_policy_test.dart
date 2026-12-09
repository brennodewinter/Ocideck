import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  const runtimeWorkflows = {
    'app-journey': ['windows/**', 'tool/app_journey.py'],
    'linux-start-smoke': ['linux/**', 'scripts/run_linux_window_probe.sh'],
    'macos-gate': ['macos/**', 'test/golden/**'],
    'web-gate': ['web/**', 'tool/web-wasm-check/**', 'sbom/**'],
  };

  for (final entry in runtimeWorkflows.entries) {
    test('${entry.key} selecteert app-invoer en slaat Markdown-docs over', () {
      final workflow =
          loadYaml(
                File('.forgejo/workflows/${entry.key}.yml').readAsStringSync(),
              )
              as YamlMap;
      final triggers = workflow['on'] as YamlMap;
      final pr = triggers['pull_request'] as YamlMap;
      expect(pr['branches'], ['main']);
      expect(
        pr['paths'],
        containsAll([
          'lib/**',
          'packages/**',
          'third_party/**',
          'pubspec.lock',
          '.tool-versions',
          '.forgejo/workflows/${entry.key}.yml',
          ...entry.value,
        ]),
      );
      expect(
        pr['paths'],
        containsAllInOrder([
          'assets/**',
          '!**/*.md',
          'assets/templates/**',
          'assets/document_templates/**',
          'assets/improvement/**',
        ]),
      );
      expect(triggers.containsKey('workflow_dispatch'), isTrue);
      if (entry.key == 'app-journey') {
        expect(
          triggers.keys,
          unorderedEquals(['pull_request', 'schedule', 'workflow_dispatch']),
        );
      } else {
        final push = triggers['push'] as YamlMap;
        expect(push['branches'], ['main']);
        expect(push['paths'], pr['paths']);
        final concurrency = workflow['concurrency'] as YamlMap;
        expect(concurrency['group'], contains('github.event_name'));
        expect(concurrency['group'], contains('github.ref'));
        expect(
          concurrency['cancel-in-progress'],
          r"${{ github.event_name == 'push' || github.event_name == 'pull_request' }}",
        );
      }
    });
  }

  for (final name in ['debian13-build', 'linux-build', 'macos-build']) {
    test('$name sluit Markdown uit na de relevante bouwpaden', () {
      final workflow =
          loadYaml(File('.forgejo/workflows/$name.yml').readAsStringSync())
              as YamlMap;
      final paths = workflow['on']['push']['paths'] as YamlList;
      expect(paths, contains('pubspec.lock'));
      expect(paths.last, '!**/*.md');
    });
  }

  // The browser gate is automatic under #3212; web_gate_triggers_test guards it.
  const lokaleDoublures = ['.forgejo/workflows/static-gate.yml'];

  for (final pad in lokaleDoublures) {
    test('$pad draait alleen bewust op afroep', () {
      final yaml = loadYaml(File(pad).readAsStringSync()) as YamlMap;
      final trekkers = yaml['on'] as YamlMap;

      expect(trekkers.keys, equals(['workflow_dispatch']));
    });
  }

  test(
    'PR-geheimenscan draait vertrouwde code uit main en leest git-objecten',
    () {
      final yaml =
          loadYaml(File('.forgejo/workflows/scans.yml').readAsStringSync())
              as YamlMap;
      final triggers = yaml['on'] as YamlMap;
      expect(
        triggers.keys,
        unorderedEquals(['workflow_dispatch', 'pull_request_target']),
      );
      expect((triggers['pull_request_target'] as YamlMap)['branches'], [
        'main',
      ]);

      final steps =
          ((yaml['jobs'] as YamlMap)['scans'] as YamlMap)['steps'] as YamlList;
      final checkout = steps.cast<YamlMap>().singleWhere(
        (step) => step.containsKey('uses'),
      );
      expect(checkout['with'], {
        'fetch-depth': 0,
        'persist-credentials': false,
      });

      final scan = steps.cast<YamlMap>().singleWhere(
        (step) =>
            (step['run'] as String?)?.contains('scripts/scan_pr_secrets.sh') ??
            false,
      );
      expect(
        scan['if'],
        contains("github.event_name == 'pull_request_target'"),
      );
      expect(scan['run'], contains('unset FORGEJO_TOKEN GITHUB_TOKEN'));
      expect(scan['run'], contains(r'refs/pull/$PR_NUMBER/head'));
      expect(
        scan['run'],
        contains(r'test "$(git rev-parse FETCH_HEAD)" = "$PR_HEAD"'),
      );
      for (final step in steps.cast<YamlMap>()) {
        if ((step['run'] as String?)?.startsWith('make ') ?? false) {
          expect(
            step['if'],
            contains("github.event_name == 'workflow_dispatch'"),
          );
        }
      }
    },
  );

  test('de Linux-poort draait de tests niet als root', () {
    final workflow = File(
      '.forgejo/workflows/linux-gate.yml',
    ).readAsStringSync();

    expect(workflow, contains('PUB_CACHE: /home/ubuntu/.pub-cache'));
    expect(workflow, contains('chown -R ubuntu:ubuntu'));
    expect(
      workflow,
      contains('/opt/flutter/packages/flutter_tools/.dart_tool'),
    );
    expect(workflow, contains('runuser --user ubuntu'));
    expect(
      workflow,
      contains(r'key: dartcv-linux-${{ steps.dartcv.outputs.versie }}-uid1000'),
    );
  });
}
