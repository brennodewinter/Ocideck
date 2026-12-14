@Tags(['registration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('physical display access stays behind the shared snapshot (#3216)', () {
    const adapters = {
      'lib/widgets/presentation/display_info.dart',
      'lib/widgets/presentation/display_info_io.dart',
      'lib/widgets/presentation/display_info_web.dart',
    };
    // Wie `.coverScreen(` mag aanroepen. `coverAudienceDisplay` in
    // display_info beslist welk scherm — met identiteiten uit één snapshot —
    // en is de enige die dát mag. De controllerlaag voert die beslissing
    // alleen door naar de pluginlaag, en de kindzijde in main voert hem uit
    // op zijn eigen HWND (#3648): geen van beide kiest zelf een scherm en
    // geen van beide ziet een schermindex.
    const placementCallers = {
      'lib/widgets/presentation/display_info.dart',
      'lib/platform/audience_window_controller.dart',
      'lib/main.dart',
    };
    final offenders = <String>[];
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll(r'\', '/');
      final code = file.readAsStringSync();
      if (!adapters.contains(path) &&
          RegExp(
            r'\b(getAllDisplays|getCurrentWindowCenter)\s*\(',
          ).hasMatch(code)) {
        offenders.add('$path: raw enumeration/center access');
      }
      if (path != 'lib/widgets/presentation/display_info_io.dart' &&
          RegExp(r'\bDisplayManager\s*\.').hasMatch(code)) {
        offenders.add('$path: independent native enumeration');
      }
      if (!adapters.contains(path) &&
          path != 'lib/platform/presenter_fullscreen_io.dart' &&
          RegExp(r'\.moveToDisplay\s*\(').hasMatch(code)) {
        offenders.add('$path: native movement bypasses snapshot identity');
      }
      if (RegExp(r'\bpresenterScreen\s*:').hasMatch(code)) {
        offenders.add('$path: a display index crosses the native boundary');
      }
      if (!placementCallers.contains(path) &&
          RegExp(r'\.coverScreen\s*\(').hasMatch(code)) {
        offenders.add('$path: audience placement bypasses snapshot identity');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'Use captureDisplaySnapshot/coverAudienceDisplay.',
    );
  });
}
