import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../test_driver/desktop_smoke_process.dart';

void main() {
  test('Windows can reuse a PID after the app exits', () {
    final write = desktopProcessFromReport({
      'pid': 3064,
      'process_creation_time': 134000000000000001,
    }, windows: true);
    final reopen = desktopProcessFromReport({
      'pid': 3064,
      'process_creation_time': 134000000000000002,
    }, windows: true);

    final launches = {write};
    expect(launches.add(reopen), isTrue);
    expect(launches.add(write), isFalse);
  });

  test('Windows evidence requires a creation time', () {
    expect(
      () => desktopProcessFromReport({'pid': 3064}, windows: true),
      throwsStateError,
    );
    expect(desktopProcessFromReport({'pid': 3064}, windows: false), (
      pid: 3064,
      startedAt: null,
    ));
  });

  test('native Windows process creation time is positive and stable', () {
    final created = windowsCurrentProcessCreationTime();
    expect(created, greaterThan(0));
    expect(windowsCurrentProcessCreationTime(), created);
  }, skip: !Platform.isWindows);
}
