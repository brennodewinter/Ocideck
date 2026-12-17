@Tags(['registration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('the Linux app journey inherits the runner timeout', () {
    final workflow =
        loadYaml(File('.forgejo/workflows/app-journey.yml').readAsStringSync())
            as YamlMap;
    final linux = workflow['jobs']['linux'] as YamlMap;
    expect(linux.containsKey('timeout-minutes'), isFalse);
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
      (s) => s['run'] == 'bash scripts/prepare_linux_probe.sh desktop',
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
}
