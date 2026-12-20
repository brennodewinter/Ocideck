import 'dart:ffi';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';

typedef DesktopProcess = ({int pid, int? startedAt});

DesktopProcess desktopProcessFromReport(
  Map<String, dynamic> report, {
  required bool windows,
}) {
  final pid = report['pid'];
  final startedAt = report['process_creation_time'];
  if (pid is! int || pid <= 0) throw StateError('Invalid app PID: $pid');
  if (windows && (startedAt is! int || startedAt <= 0)) {
    throw StateError('Missing Windows creation time for app process $pid');
  }
  return (pid: pid, startedAt: windows ? startedAt as int : null);
}

int windowsCurrentProcessCreationTime() =>
    _windowsProcessCreationTime(_getCurrentProcess());

int _windowsProcessCreationTime(Pointer<Void> handle) => using((arena) {
  // FILETIME contains the low and high 32-bit words in that order.
  final created = arena<Uint32>(2);
  final getError = _getLastError;
  final result = _getProcessTimes(
    handle,
    created,
    arena<Uint32>(2),
    arena<Uint32>(2),
    arena<Uint32>(2),
  );
  if (result == 0) {
    final error = getError();
    throw StateError('Cannot read Windows process creation time: $error');
  }
  return (created[1] << 32) | created[0];
});

// Observe the actual process exit before a second app is started.
Future<void> waitForDesktopExit(
  DesktopProcess process, {
  bool force = false,
}) async {
  final pid = process.pid;
  if (Platform.isWindows) {
    _waitForWindowsExit(process, force: force);
    return;
  }
  if (force && !Process.killPid(pid, ProcessSignal.sigkill)) {
    throw StateError('Could not forcibly terminate the fixture app');
  }
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (true) {
    final check = await Process.run('/bin/kill', ['-0', '$pid']);
    if (check.exitCode != 0) return;
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('App process $pid did not finish native shutdown');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// A cancelled dirty-window close can paint earlier in the same process.
/// Only frames after restoration count towards the final close.
List<String> linuxCloseEvidence(Iterable<String> lines, int pid) {
  final prefix = 'Linux close: pid=$pid ';
  final events = [
    for (final line in lines)
      if (line.startsWith(prefix)) line.substring(prefix.length),
  ];
  final raster = events.lastIndexWhere((e) => e.startsWith('requested='));
  if (raster < 0) throw StateError('Missing restored raster for $pid');
  final frame = RegExp(
    r'^requested=(\d+) raster=(\d+) raster_us=\d+ size=(\d+)(?:\.0)?x(\d+)(?:\.0)?$',
  ).firstMatch(events[raster]);
  if (frame == null || int.parse(frame[2]!) < int.parse(frame[1]!)) {
    throw StateError('Invalid restored raster for $pid');
  }
  final paint = events.indexWhere(
    (e) => e.startsWith('after-paint='),
    raster + 1,
  );
  final detach = events.indexOf('window detached');
  final shutdown = events.indexWhere(
    (e) => e.startsWith('application shutdown '),
  );
  final observed = RegExp(
    r'^application shutdown window=(live|disposed) view=(live|disposed) engine=(live|disposed)$',
  );
  if (paint < 0 ||
      !events[paint].endsWith(' size=${frame[3]}x${frame[4]}') ||
      detach <= paint ||
      shutdown <= detach ||
      !observed.hasMatch(events[shutdown])) {
    throw StateError('Incomplete Linux shutdown for $pid: $events');
  }
  return events.sublist(raster);
}

/// Linux's launch script is the app's parent and records its wait status.
Future<int> waitForLinuxExitStatus(
  DesktopProcess process, {
  bool force = false,
}) async {
  final path = Platform.environment['DESKTOP_SMOKE_LINUX_EXIT'];
  if (path == null) throw StateError('Missing Linux exit status path');
  final evidence = File(path);
  final clock = Stopwatch()..start();
  while (!evidence.existsSync()) {
    if (clock.elapsed >= const Duration(seconds: 5)) {
      throw StateError('Linux app ${process.pid} has no exit status');
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  final record = evidence.readAsStringSync().trim();
  final expectedStatus = force ? 137 : 0;
  final expected = '${process.pid} $expectedStatus';
  if (record != expected) {
    throw StateError(
      'Linux app exit record: expected "$expected", received "$record"',
    );
  }
  return expectedStatus;
}

void _waitForWindowsExit(DesktopProcess process, {required bool force}) {
  const queryLimitedInformation = 0x1000;
  const synchronize = 0x100000;
  const terminate = 0x1;
  const invalidParameter = 87;
  final access =
      queryLimitedInformation | synchronize | (force ? terminate : 0);
  // Resolve the error reader before the OS call can set the thread error.
  final getError = _getLastError;
  final handle = _openProcess(access, 0, process.pid);
  if (handle == nullptr) {
    final error = getError();
    if (!force && error == invalidParameter) return;
    throw StateError('Cannot open app process ${process.pid}: $error');
  }
  try {
    // The PID can already belong to another process after native shutdown.
    if (_windowsProcessCreationTime(handle) != process.startedAt) {
      if (!force) return;
      throw StateError('Fixture app process ${process.pid} has already exited');
    }
    if (force && _terminateProcess(handle, 1) == 0) {
      final error = getError();
      throw StateError('Could not forcibly terminate the fixture app: $error');
    }
    const waitObject = 0;
    const waitTimeout = 0x102;
    final waited = _waitForSingleObject(handle, 10000);
    if (waited == waitTimeout) {
      throw StateError(
        'App process ${process.pid} did not finish native shutdown',
      );
    }
    if (waited != waitObject) {
      final error = getError();
      throw StateError('Cannot verify app process exit: $error');
    }
  } finally {
    _closeHandle(handle);
  }
}

// Keep the POSIX probe's compilation small. These bindings load lazily on Windows.
final _kernel32 = DynamicLibrary.open('kernel32.dll');
final _getCurrentProcess = _kernel32
    .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
      'GetCurrentProcess',
      isLeaf: true,
    );
final _getLastError = _kernel32
    .lookupFunction<Uint32 Function(), int Function()>(
      'GetLastError',
      isLeaf: true,
    );
final _openProcess = _kernel32
    .lookupFunction<
      Pointer<Void> Function(Uint32, Int32, Uint32),
      Pointer<Void> Function(int, int, int)
    >('OpenProcess', isLeaf: true);
final _getProcessTimes = _kernel32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
      ),
      int Function(
        Pointer<Void>,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
      )
    >('GetProcessTimes', isLeaf: true);
final _terminateProcess = _kernel32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Uint32),
      int Function(Pointer<Void>, int)
    >('TerminateProcess', isLeaf: true);
final _waitForSingleObject = _kernel32
    .lookupFunction<
      Uint32 Function(Pointer<Void>, Uint32),
      int Function(Pointer<Void>, int)
    >('WaitForSingleObject');
final _closeHandle = _kernel32
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      'CloseHandle',
      isLeaf: true,
    );

List<String> desktopStallLines(Iterable<String> lines) {
  final marker = RegExp(r' WARN UI-isolate [0-9]+ ms onbereikbaar(?:$|[ (])');
  return lines.where(marker.hasMatch).toList();
}
