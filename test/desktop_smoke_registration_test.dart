@Tags(['registration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

YamlMap workflow(String path) =>
    loadYaml(File(path).readAsStringSync()) as YamlMap;
String steps(YamlMap job) => (job['steps'] as YamlList)
    .whereType<YamlMap>()
    .map((step) => step['run'] ?? '')
    .join('\n');

void main() {
  test(
    'release jobs isolate SDK before dependencies and clean only their copy',
    () {
      final release = workflow('.forgejo/workflows/release.yml');
      for (final platform in ['gate', 'macos']) {
        final job = release['jobs'][platform] as YamlMap;
        final commands = steps(job);
        expect(commands, contains('prepare_macos_app_journey_sdk.sh'));
        expect(
          commands.indexOf('prepare_macos_app_journey_sdk.sh'),
          lessThan(commands.indexOf('flutter pub get')),
        );
        final cleanup = (job['steps'] as YamlList)
            .whereType<YamlMap>()
            .singleWhere(
              (step) => '${step['run']}'.contains(
                'Unexpected release SDK cleanup path',
              ),
            );
        expect(cleanup['if'], 'always()');
        expect('${cleanup['run']}', contains('flutter-app-journey.*'));
        expect('${cleanup['run']}', contains('APP_JOURNEY_SDK'));
      }
    },
  );

  test('one automatic short PR and nightly full journey per platform', () {
    final forge = workflow('.forgejo/workflows/app-journey.yml');
    final triggers = forge['on'] as YamlMap;
    expect(triggers['pull_request']['branches'], contains('main'));
    expect(
      triggers['pull_request']['paths'],
      contains('scripts/run_linux_wayland_session.sh'),
    );
    expect(triggers['schedule'], isNotEmpty);
    expect(triggers.containsKey('workflow_dispatch'), isTrue);
    for (final platform in ['linux', 'macos']) {
      final job = forge['jobs'][platform] as YamlMap;
      expect(job['runs-on'], platform == 'linux' ? 'docker' : 'macos');
      final commands = steps(job);
      expect(commands, contains('tool/app_journey.py'));
      expect(commands, contains('scripts/gate_lock.sh'));
      expect(commands, contains('full_arg=--full'));
      final run = (job['steps'] as YamlList).whereType<YamlMap>().singleWhere(
        (step) => '${step['run']}'.contains('tool/app_journey.py'),
      );
      expect(run['env']['FULL'], contains("github.event_name == 'schedule'"));
      expect(run['continue-on-error'], isNull);
      final artifact = (job['steps'] as YamlList)
          .whereType<YamlMap>()
          .singleWhere((step) => '${step['uses']}'.contains('upload-artifact'));
      expect(artifact['if'], 'always()');
      expect(artifact['with']['path'], 'build/app-journey/');
    }
    expect(
      steps(forge['jobs']['linux'] as YamlMap),
      contains('scripts/run_linux_wayland_session.sh'),
    );
    expect(
      File('scripts/run_linux_wayland_session.sh').readAsStringSync(),
      contains('export FLUTTER_LINUX_RENDERER=software'),
    );
    final macosSteps = steps(forge['jobs']['macos'] as YamlMap);
    expect(macosSteps, contains('prepare_macos_app_journey_sdk.sh'));
    expect(macosSteps, contains('flutter-app-journey.*'));
    final cleanup = (forge['jobs']['macos']['steps'] as YamlList)
        .whereType<YamlMap>()
        .singleWhere(
          (step) => '${step['run']}'.contains(
            'Unexpected app-journey SDK cleanup path',
          ),
        );
    expect(cleanup['if'], 'always()');
    final mirror = workflow('.github/workflows/windows-app-journey.yml');
    expect(mirror['on']['push']['branches'], contains('**'));
    expect(mirror['on']['schedule'], isNotEmpty);
    final windows = mirror['jobs']['journey'] as YamlMap;
    expect(windows['runs-on'], 'windows-2022');
    expect(steps(windows), contains('python tool/app_journey.py'));
    expect(steps(windows), contains('full_arg=--full'));
    expect(
      steps(forge['jobs']['windows'] as YamlMap),
      contains('wait_windows_app_journey.py'),
    );
  });

  test(
    'Windows journey reinstalls Flutter when its runner or setup changes',
    () {
      const path = '.github/workflows/windows-app-journey.yml';
      final windows = workflow(path)['jobs']['journey'] as YamlMap;
      final jobSteps = (windows['steps'] as YamlList)
          .whereType<YamlMap>()
          .toList();
      final runnerImage = jobSteps.singleWhere(
        (step) => step['id'] == 'compiler',
      );
      final flutter = jobSteps.singleWhere(
        (step) => '${step['uses']}'.startsWith('subosito/flutter-action@'),
      );
      expect(
        jobSteps.indexOf(runnerImage),
        lessThan(jobSteps.indexOf(flutter)),
      );
      expect(
        flutter['uses'],
        matches(RegExp(r'^subosito/flutter-action@[0-9a-f]{40}$')),
      );
      expect(flutter['with']['cache'], isTrue);
      final cacheKey = flutter['with']['cache-key'];
      expect(cacheKey, contains(r'${{ steps.compiler.outputs.image }}'));
      expect(cacheKey, contains("hashFiles('$path')"));
      expect(cacheKey, contains(':version:'));
      expect(cacheKey, contains(':hash:'));
    },
  );

  test(
    'manual baseline comparisons stay separate from the automatic journey',
    () {
      final linux = workflow('.forgejo/workflows/linux-gate.yml');
      expect(
        linux['on']['workflow_dispatch']['inputs'].containsKey('baseline_ref'),
        isTrue,
      );
      expect(
        steps(linux['jobs']['pagination-profile'] as YamlMap),
        contains('baseline'),
      );
      final windows = workflow('.github/workflows/windows-test-check.yml');
      expect(
        windows['on']['workflow_dispatch']['inputs'].containsKey(
          'baseline_ref',
        ),
        isTrue,
      );
      expect(
        steps(windows['jobs']['test'] as YamlMap),
        contains('baseline.json'),
      );
      for (final path in [
        '.forgejo/workflows/macos-gate.yml',
        '.forgejo/workflows/linux-gate.yml',
        '.github/workflows/windows-test-check.yml',
      ]) {
        expect(
          File(path).readAsStringSync(),
          isNot(contains('run_desktop_smoke.dart')),
        );
        expect(
          File(path).readAsStringSync(),
          isNot(contains('make test-desktop-roundtrip')),
        );
      }
      expect(
        File('Makefile').readAsStringSync(),
        contains(
          r'scripts/gate_lock.sh dart run tool/run_desktop_smoke.dart $(DEVICE)',
        ),
      );
    },
  );

  test(
    'the native probe keeps real exit dispatch and separates fixture state',
    () {
      final probe = File(
        'integration_test/desktop_lifecycle_test.dart',
      ).readAsStringSync();
      expect(probe, contains('configureNativeWindow()'));
      expect(probe, contains('hasWillCloseHook()'));
      final native = File(
        'lib/platform/native_window_io.dart',
      ).readAsStringSync();
      final configure = native.substring(
        native.indexOf('Future<void> configureNativeWindow()'),
      );
      expect(
        configure.indexOf('setWillCloseHook('),
        lessThan(configure.indexOf('if (window == null)')),
      );
      expect(probe, contains('desktop_smoke_paths.dart'));
      for (final bypass in [
        'debugQuitAppSkipsNative',
        'debugDefaultTargetPlatformOverride',
        'handleRequestAppExit(',
        'setMockMethodCallHandler',
      ]) {
        expect(
          probe,
          isNot(contains(bypass)),
          reason: 'Native lifecycle must not be mocked: $bypass',
        );
      }
      final objc = File('test_driver/macos_quit_probe.m').readAsStringSync();
      expect(objc, contains('performKeyEquivalent:event'));
      expect(objc, contains('NSEventModifierFlagCommand'));
      expect(objc, contains('characters:@"q"'));
      expect(objc, contains('dispatch_get_main_queue()'));
      final gtk = File('test_driver/linux_quit_probe.c').readAsStringSync();
      expect(gtk, contains('gtk_window_close('));
      expect(gtk, contains('g_idle_add('));
      expect(gtk, contains('"after-paint"'));
      expect(gtk, contains('gtk_widget_queue_draw('));
      expect(probe, contains('binding.addTimingsCallback('));
    },
  );

  test('the Linux launcher records the actual child status', () async {
    final workspace = Directory.systemTemp.createTempSync(
      'ocideck-exit-probe-',
    );
    addTearDown(() => workspace.deleteSync(recursive: true));
    final evidence = File('${workspace.path}/exit');
    for (final (command, status) in [
      (r'echo $$; exit 0', 0),
      (r'echo $$; kill -TERM "$$"', 143),
      (r'echo $$; echo raster >&2; exit 139', 139),
    ]) {
      final result = await Process.run(
        'sh',
        ['test_driver/linux_smoke_launcher.sh', '-c', command],
        environment: {
          'DESKTOP_SMOKE_LINUX_APP': '/bin/sh',
          'DESKTOP_SMOKE_LINUX_EXIT': evidence.path,
        },
      );
      expect(result.exitCode, status);
      if (status == 139) {
        expect(
          File('${evidence.path}.native.log').readAsStringSync(),
          'raster\n',
        );
      }
      final appPid = int.parse((result.stdout as String).trim());
      expect(evidence.readAsStringSync(), '$appPid $status\n');
    }
  }, skip: Platform.isWindows);
}
