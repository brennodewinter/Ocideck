import 'dart:ffi';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';

import 'chmod.dart';

/// Confirms the directory itself belongs to the caller and has mode 0700.
bool isLinuxPrivateDirectory(String path) {
  if (!Platform.isLinux) return false;
  try {
    return using((arena) {
      final buffer = arena<Uint32>(64);
      const atFdcwd = -100;
      const noFollow = 0x100;
      const uidAndMode = 0x0001 | 0x0002 | 0x0008;
      if (_statx(
                atFdcwd,
                path.toNativeUtf8(allocator: arena),
                noFollow,
                uidAndMode,
                buffer,
              ) !=
              0 ||
          buffer[0] & uidAndMode != uidAndMode) {
        return false;
      }
      // Linux statx UAPI offsets: stx_uid is at byte 20, stx_mode at 28.
      return buffer[5] == _uid() && buffer.cast<Uint16>()[14] == 0x41c0;
    });
  } on ArgumentError {
    return false;
  }
}

/// Keep existing private directories usable on mounts that reject chmod.
Future<bool> restrictLinuxDirectory(Directory directory) async {
  if (isLinuxPrivateDirectory(directory.path)) return true;
  if (await FileSystemEntity.type(directory.path, followLinks: false) !=
      FileSystemEntityType.directory) {
    return false;
  }
  return chmodPath('700', directory.path);
}

final _libc = DynamicLibrary.process();
final _uid = _libc.lookupFunction<Uint32 Function(), int Function()>('geteuid');
final _statx = _libc
    .lookupFunction<
      Int32 Function(Int32, Pointer<Utf8>, Int32, Uint32, Pointer<Uint32>),
      int Function(int, Pointer<Utf8>, int, int, Pointer<Uint32>)
    >('statx');
