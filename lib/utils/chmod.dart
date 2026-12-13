library;

import 'dart:ffi';

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';

final RegExp _mode = RegExp(r'^[0-7]{3,4}$');

/// Set owner permissions using libc on Linux and macOS.
Future<bool> chmodPath(String mode, String path) async {
  if (!_mode.hasMatch(mode)) throw ArgumentError.value(mode, 'mode');
  if (path.contains('\u0000')) return false;
  return using(
    (arena) =>
        _chmod(
          path.toNativeUtf8(allocator: arena),
          int.parse(mode, radix: 8),
        ) ==
        0,
  );
}

// macOS mode_t is uint16_t and Linux mode_t is uint32_t.
final _chmod = switch (Abi.current()) {
  Abi.macosArm64 || Abi.macosX64 =>
    DynamicLibrary.process().lookupFunction<
      Int32 Function(Pointer<Utf8>, Uint16),
      int Function(Pointer<Utf8>, int)
    >('chmod'),
  _ =>
    DynamicLibrary.process().lookupFunction<
      Int32 Function(Pointer<Utf8>, Uint32),
      int Function(Pointer<Utf8>, int)
    >('chmod'),
};
