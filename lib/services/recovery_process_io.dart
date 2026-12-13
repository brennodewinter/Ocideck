import 'dart:ffi';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';

/// Checks a session owner without sending a signal or starting a subprocess.
/// A null result leaves the recovery service's heartbeat fallback in charge.
bool? recoveryProcessIsAlive(int owner, {int? creationTime}) {
  if (owner <= 0 || owner > 0x7fffffff) return null;
  if (Platform.isWindows) return _windowsProcessIsAlive(owner, creationTime);
  if (!Platform.isMacOS && !Platform.isLinux) return null;
  final errno = _errnoLocation();
  // A zero signal checks for existence and permission without delivering it.
  if (_kill(owner, 0) == 0) return true;
  const noSuchProcess = 3; // ESRCH on macOS and Linux.
  return errno.value == noSuchProcess ? false : null;
}

final _libc = DynamicLibrary.process();
final _kill = _libc
    .lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
      'kill',
      isLeaf: true,
    );
final _errnoLocation = _libc
    .lookupFunction<Pointer<Int32> Function(), Pointer<Int32> Function()>(
      Platform.isMacOS ? '__error' : '__errno_location',
      isLeaf: true,
    );

/// Windows FILETIME for the current process, used to identify recovery locks.
int? recoveryProcessCreationTime() =>
    Platform.isWindows ? _windowsCreationTime(_getCurrentProcess()) : null;

int? _windowsCreationTime(Pointer<Void> handle) => using((arena) {
  final times = arena<Uint32>(8);
  final ok = _getProcessTimes(handle, times, times + 2, times + 4, times + 6);
  return ok == 0 ? null : ((times[1] << 32) | times[0]);
});

bool? _windowsProcessIsAlive(int owner, int? creationTime) {
  const synchronize = 0x00100000;
  const queryLimitedInformation = 0x1000;
  const invalidParameter = 87;
  // Resolve and warm the FFI error reader before an API can set its error.
  // First-use initialization would otherwise overwrite that Windows error.
  _getLastError();
  final access =
      synchronize | (creationTime == null ? 0 : queryLimitedInformation);
  final handle = _openProcess(access, 0, owner);
  if (handle == nullptr) {
    return _getLastError() == invalidParameter ? false : null;
  }
  try {
    return switch (_waitForSingleObject(handle, 0)) {
      0 => false, // WAIT_OBJECT_0: the process has terminated.
      0x102 =>
        creationTime == null
            ? true
            : switch (_windowsCreationTime(handle)) {
                final actual? => actual == creationTime,
                null => null,
              },
      _ => null,
    };
  } finally {
    _closeHandle(handle);
  }
}

final _kernel32 = DynamicLibrary.open('kernel32.dll');
final _openProcess = _kernel32
    .lookupFunction<
      Pointer<Void> Function(Uint32, Int32, Uint32),
      Pointer<Void> Function(int, int, int)
    >('OpenProcess', isLeaf: true);
final _getLastError = _kernel32
    .lookupFunction<Uint32 Function(), int Function()>(
      'GetLastError',
      isLeaf: true,
    );
final _waitForSingleObject = _kernel32
    .lookupFunction<
      Uint32 Function(Pointer<Void>, Uint32),
      int Function(Pointer<Void>, int)
    >('WaitForSingleObject', isLeaf: true);
final _closeHandle = _kernel32
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      'CloseHandle',
      isLeaf: true,
    );

final _getCurrentProcess = _kernel32
    .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
      'GetCurrentProcess',
      isLeaf: true,
    );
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
