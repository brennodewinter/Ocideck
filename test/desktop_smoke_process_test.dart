import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../test_driver/desktop_smoke_process.dart';

void main() {
  test('Linux close requires the final paint, detach and observed shutdown', () {
    const earlier = 'Linux close: pid=7 after-paint=2 size=1280x720';
    const raster =
        'Linux close: pid=7 requested=26 raster=27 raster_us=100 size=1596.0x926.0';
    const paint = 'Linux close: pid=7 after-paint=15 size=1596x926';
    const detach = 'Linux close: pid=7 window detached';
    const shutdown =
        'Linux close: pid=7 application shutdown window=live view=live engine=live';
    expect(
      linuxCloseEvidence([earlier, raster, paint, detach, shutdown], 7),
      hasLength(4),
    );
    for (final lines in [
      [raster, paint, detach, 'Linux close: pid=7 application shutdown '],
      [earlier, raster, detach, shutdown],
      [raster, earlier, detach, shutdown],
      [raster.replaceFirst('raster=27', 'raster=25'), paint, detach, shutdown],
      [raster, paint, shutdown, detach],
      [
        raster,
        paint,
        detach,
        shutdown.replaceFirst('engine=live', 'engine=unknown'),
      ],
      [raster, paint, detach, shutdown.replaceFirst('pid=7', 'pid=8')],
    ]) {
      expect(() => linuxCloseEvidence(lines, 7), throwsStateError);
    }
  });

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
