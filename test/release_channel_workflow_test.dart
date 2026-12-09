import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  // Windows zoekt System32 (WSL) vóór PATH bij een kale executable-naam.
  final bash = Platform.isWindows
      ? '${Platform.environment['ProgramFiles']}\\Git\\bin\\bash.exe'
      : 'bash';
  test(
    'channel workflow is manual and publishes only consumer-checked bytes',
    () {
      final workflow = File(
        '.forgejo/workflows/release-channel.yml',
      ).readAsStringSync();
      expect(workflow, contains('workflow_dispatch:'));
      expect(workflow, isNot(contains('timeout-minutes:')));
      final legacy = File('.forgejo/workflows/release.yml').readAsStringSync();
      expect(legacy, isNot(contains('  push:')));
      expect(legacy, contains('workflow_dispatch:'));
      expect(workflow, isNot(contains('push:')));
      expect(workflow, isNot(contains('runs-on: macos')));
      expect(workflow, contains('name: channel-candidate-'));
      for (final channel in [
        'deb',
        'debian13',
        'rpm',
        'appimage',
        'flatpak',
        'tar',
      ]) {
        expect(
          workflow,
          contains("needs.consumer-$channel.result == 'success'"),
        );
        if (channel != 'flatpak') {
          expect(
            workflow,
            contains(
              'bash controller/scripts/probe_linux_package.sh $channel ',
            ),
          );
        }
      }
      expect(
        workflow,
        contains(
          'flatpak --system install -y --noninteractive --no-deps --no-related --bundle',
        ),
      );
      expect(workflow, isNot(contains('make package-linux')));
      expect(workflow, contains("github.ref == 'refs/heads/main'"));
      expect(workflow, contains('retention-days: 90'));
      expect(workflow, contains('channel-native-linux-x64-'));
      for (final input in [
        'source/.tool-versions',
        'source/pubspec.lock',
        'source/third_party/**',
        'controller/.forgejo/workflows/release-channel.yml',
      ]) {
        expect(workflow, contains(input));
      }
      expect(
        workflow.indexOf('Vaste bron controleren'),
        lessThan(workflow.indexOf('path: source')),
      );
      expect(
        workflow,
        contains('bash ../controller/scripts/build_release_channel.sh'),
      );
      expect(workflow, contains('ref: \${{ github.sha }}'));
    },
  );

  test('native Linux audio dependencies are prepared before the build', () {
    final workflow = loadYaml(
      File('.forgejo/workflows/release-channel.yml').readAsStringSync(),
    );
    final steps = (workflow['jobs']['build']['steps'] as YamlList)
        .cast<YamlMap>();
    final setupIndex = steps.indexWhere(
      (step) => step['name'] == 'Bouwgereedschap voor het gekozen kanaal',
    );
    final buildIndex = steps.indexWhere(
      (step) => step['name'] == 'Gekozen kanaal bouwen en bron controleren',
    );
    expect(setupIndex, greaterThanOrEqualTo(0));
    expect(buildIndex, greaterThan(setupIndex));
    final flatpakPreflight = steps.indexWhere(
      (step) =>
          step['run'] ==
          'bash controller/scripts/package_linux.sh --check-flatpak-sources',
    );
    expect(flatpakPreflight, inInclusiveRange(setupIndex + 1, buildIndex - 1));
    expect(steps[flatpakPreflight]['if'], contains("'linux-flatpak'"));
    final image = workflow['jobs']['build']['container']['image'] as String;
    final cpuGuard = steps.firstWhere(
      (step) => step['run'] == 'node controller/tool/enforce_release_cpu.cjs',
    );
    expect(
      image,
      matches(RegExp(r'/ocideck-release-linux@sha256:[a-f0-9]{64}')),
    );
    expect(cpuGuard['env']['EXPECTED_IMAGE'], image);
    final setup = steps[setupIndex]['run'] as String;
    for (final dependency in [
      'libpulse-dev',
      'libgstreamer1.0-dev',
      'gstreamer1.0-plugins-base',
      'gstreamer1.0-plugins-good',
      'gstreamer1.0-libav',
    ]) {
      expect(setup, contains(dependency));
    }
    expect(
      setup,
      contains(
        'pkg-config --print-errors --exists gstreamer-1.0 libpulse libpulse-simple',
      ),
    );
  });

  test('only formats with the same Linux bundle share their build queue', () {
    final workflow = loadYaml(
      File('.forgejo/workflows/release-channel.yml').readAsStringSync(),
    );
    final concurrency = workflow['concurrency'] as YamlMap;
    final group = concurrency['group'] as String;
    final shared = RegExp(r"fromJSON\('([^']+)'\)").firstMatch(group);
    expect(shared, isNotNull);
    expect(loadYaml(shared!.group(1)!), [
      'linux-tar',
      'linux-deb',
      'linux-rpm',
      'linux-appimage',
    ]);
    expect(group, contains("'linux-packages' || inputs.channel"));
    expect(concurrency['cancel-in-progress'], isFalse);
  });

  test('invalid source identity stops before any build command', () async {
    final result = await Process.run(bash, [
      'scripts/build_release_channel.sh',
      'v0.7.7',
      'main',
      'codex/release-candidate-v0.7.7-main',
      'web',
    ]);
    expect(result.exitCode, isNot(0));
    expect(result.stderr.toString(), contains('full lowercase commit SHA'));
  });
}
