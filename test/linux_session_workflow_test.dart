@Tags(['registration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void expectPreparedJob(YamlMap job, String profile) {
  final receipt =
      jsonDecode(
            File('.forgejo/ci-image/linux-desktop.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  final images = receipt['images'] as Map<String, dynamic>;
  expect(job['container']['image'], images[profile]);
  final commands = (job['steps'] as YamlList)
      .cast<YamlMap>()
      .map((step) => step['run'] ?? '')
      .join('\n');
  expect(commands, contains('bash scripts/verify_linux_ci_image.sh $profile'));
  expect(commands, isNot(contains('apt-get')));
}

void main() {
  test('the Linux app journey inherits the runner timeout', () {
    final workflow =
        loadYaml(File('.forgejo/workflows/app-journey.yml').readAsStringSync())
            as YamlMap;
    final linux = workflow['jobs']['linux'] as YamlMap;
    expect(linux.containsKey('timeout-minutes'), isFalse);
    expectPreparedJob(linux, 'build');
  });

  test('both Linux sessions always exercise the same built release', () {
    final workflow =
        loadYaml(
              File(
                '.forgejo/workflows/linux-start-smoke.yml',
              ).readAsStringSync(),
            )
            as YamlMap;
    final on = workflow['on'] as YamlMap;
    expect(on['push']['branches'], contains('main'));
    expect(on['pull_request']['branches'], contains('main'));
    final jobs = workflow['jobs'] as YamlMap;
    final build = jobs['linux-start'] as YamlMap;
    final session = jobs['desktop-session'] as YamlMap;
    expectPreparedJob(build, 'build');
    expectPreparedJob(session, 'session');
    expect(build.containsKey('timeout-minutes'), isFalse);
    expect(session.containsKey('timeout-minutes'), isFalse);
    expect(session.containsKey('if'), isFalse);
    expect(session['needs'], 'linux-start');
    expect(session['strategy']['matrix']['backend'], ['x11', 'wayland']);
    expect(session['strategy']['fail-fast'], isFalse);
    expect(session['container']['options'], contains('--shm-size=256m'));
    final buildSteps = (build['steps'] as YamlList).cast<YamlMap>();
    final steps = (session['steps'] as YamlList).cast<YamlMap>();
    final diagnosticTools = buildSteps.singleWhere(
      (s) => s['run'] == 'bash scripts/verify_linux_ci_image.sh diagnostics',
    );
    expect(diagnosticTools['if'], contains('inputs.wayland_regression'));
    expect(diagnosticTools['if'], contains('inputs.startup_regression'));
    final buildBundle = buildSteps.singleWhere(
      (s) =>
          '${s['run']}'.contains('flutter build linux --release --no-pub') &&
          !s.containsKey('if'),
    );
    expect(
      buildSteps.indexOf(diagnosticTools),
      greaterThan(buildSteps.indexOf(buildBundle)),
    );
    final uploaded = buildSteps.singleWhere(
      (s) =>
          '${s['uses']}'.contains('upload-artifact') &&
          s['with']['name'] == 'linux-desktop-bundle',
    );
    final downloaded = steps.singleWhere(
      (s) => '${s['uses']}'.contains('download-artifact'),
    );
    expect(downloaded['with']['name'], uploaded['with']['name']);
    final probes = steps.where(
      (s) => '${s['run']}'.contains('run_linux_window_probe.sh'),
    );
    final probe = probes.singleWhere((s) => !s.containsKey('if'));
    expect(probe.containsKey('if'), isFalse);
    expect(probe['run'], contains(r"'${{ matrix.backend }}'"));
    expect(probe['run'], contains('desktop-bundle/bundle/ocideck'));
    final presentationProbes = probes.where((s) => s.containsKey('if'));
    const flags = [
      '--wayland-presentation-fallback',
      '--xwayland-audience',
      '--xwayland-automatic',
      '--xwayland-swapped',
      '--xwayland-fallback',
    ];
    expect(presentationProbes, hasLength(flags.length));
    for (final flag in flags) {
      final presentation = presentationProbes.singleWhere(
        (s) => (s['run'] as String).contains(flag),
      );
      expect(presentation['if'], r"${{ matrix.backend == 'wayland' }}");
      expect(
        presentation['run'],
        contains('wayland desktop-bundle/bundle/ocideck '),
      );
      if (flag.startsWith('--xwayland-')) {
        expect(
          presentation['run'],
          endsWith('probe-evidence/wayland/${flag.substring(2)} $flag'),
        );
      }
    }
    final evidence = steps.singleWhere(
      (s) => '${s['uses']}'.contains('upload-artifact'),
    );
    expect(evidence['if'], 'always()');
    expect(evidence['with']['name'], contains(r'${{ matrix.backend }}'));
    expect(evidence['with']['path'], contains(r'${{ matrix.backend }}'));
  });

  test('Linux probes keep enough wait budget for a busy runner', () {
    // #3738: onder runnerbelasting vielen dezelfde proeven om op 20 s wachten
    // en 15 s mpv-timeout, terwijl een rustige run groen bleef. De vloer
    // bewaakt dat die budgetten niet stil terugzakken.
    final probe = File('scripts/linux_window_probe.py').readAsStringSync();
    final wait = RegExp(r'def wait_for\([^)]*seconds=(\d+)').firstMatch(probe);
    expect(wait, isNotNull);
    expect(int.parse(wait!.group(1)!), greaterThanOrEqualTo(40));

    final mpv = File('test/linux_probes_test.py').readAsStringSync();
    final body = mpv.split('class MpvRuntimeTest').last.split('class ').first;
    final timeouts = RegExp(r'timeout=(\d+)').allMatches(body).toList();
    expect(timeouts, isNotEmpty);
    for (final match in timeouts) {
      expect(int.parse(match.group(1)!), greaterThanOrEqualTo(45));
    }
  });
}
