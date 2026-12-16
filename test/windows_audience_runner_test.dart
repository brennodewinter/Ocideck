@Tags(['registration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Win32 attaches the Flutter view before plugins cache its root HWND',
    () {
      // De Windows-proef draait op de gebouwde app. Bewaak ook op Linux/macOS
      // de volgorde waarvan desktop_multi_window bij registratie afhangt.
      final runner = File(
        'windows/runner/flutter_window.cpp',
      ).readAsStringSync();
      final onCreate = runner
          .split('bool FlutterWindow::OnCreate() {')
          .last
          .split('void FlutterWindow::OnDestroy()')
          .first
          .replaceAll(RegExp(r'//[^\n]*'), '');
      final attach = onCreate.indexOf('SetChildContent(');
      final register = onCreate.indexOf('RegisterPlugins(');
      expect(attach, isNonNegative);
      expect(
        register,
        greaterThan(attach),
        reason:
            'desktop_multi_window registreert anders het tijdelijke '
            'Flutter-venster en het verborgen beamerproces blijft onzichtbaar.',
      );
    },
  );

  test('Win32 keeps the whole monitor on a fullscreen presenter swap', () {
    // nativeapi vergelijkt het venster met rcMonitor. rcWork mist de taakbalk
    // en zorgt dat na de overgang de fullscreenbewaking de presentatie stopt.
    final wrapper = File(
      'third_party/desktop_multi_window/windows/flutter_window_wrapper.h',
    ).readAsStringSync();
    expect(wrapper, contains('const RECT bounds = monitor_info.rcMonitor;'));
  });
}
