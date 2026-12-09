import 'dart:ffi';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';
// ignore: depend_on_referenced_packages
import 'package:win32/win32.dart' as win32;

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
    _windowsProcessCreationTime(win32.GetCurrentProcess());

int _windowsProcessCreationTime(win32.HANDLE handle) => using((arena) {
  final created = arena<win32.FILETIME>();
  final result = win32.GetProcessTimes(
    handle,
    created,
    arena<win32.FILETIME>(),
    arena<win32.FILETIME>(),
    arena<win32.FILETIME>(),
  );
  if (!result.value) {
    throw StateError(
      'Cannot read Windows process creation time: ${result.error}',
    );
  }
  return (created.ref.dwHighDateTime << 32) | created.ref.dwLowDateTime;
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

void _waitForWindowsExit(DesktopProcess process, {required bool force}) {
  final access =
      win32.PROCESS_QUERY_LIMITED_INFORMATION |
      win32.PROCESS_SYNCHRONIZE |
      (force ? win32.PROCESS_TERMINATE : 0);
  final opened = win32.OpenProcess(access, false, process.pid);
  final handle = opened.value;
  if (handle.isNull) {
    if (!force && opened.error == win32.ERROR_INVALID_PARAMETER) return;
    throw StateError('Cannot open app process ${process.pid}: ${opened.error}');
  }
  try {
    // The PID can already belong to another process after native shutdown.
    if (_windowsProcessCreationTime(handle) != process.startedAt) {
      if (!force) return;
      throw StateError('Fixture app process ${process.pid} has already exited');
    }
    if (force) {
      final terminated = win32.TerminateProcess(handle, 1);
      if (!terminated.value) {
        throw StateError(
          'Could not forcibly terminate the fixture app: ${terminated.error}',
        );
      }
    }
    final waited = win32.WaitForSingleObject(handle, 10000);
    if (waited.value == win32.WAIT_TIMEOUT) {
      throw StateError(
        'App process ${process.pid} did not finish native shutdown',
      );
    }
    if (waited.value != win32.WAIT_OBJECT_0) {
      throw StateError('Cannot verify app process exit: ${waited.error}');
    }
  } finally {
    win32.CloseHandle(handle);
  }
}

List<String> desktopStallLines(Iterable<String> lines) {
  final marker = RegExp(r' WARN UI-isolate [0-9]+ ms onbereikbaar(?:$|[ (])');
  return lines.where(marker.hasMatch).toList();
}
