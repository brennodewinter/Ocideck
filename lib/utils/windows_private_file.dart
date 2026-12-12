import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

/// Writes a new file using a protected DACL from the moment it is created.
void writeWindowsPrivateFile(File file, Uint8List bytes) {
  using((arena) {
    final descriptor = arena<Pointer<Void>>();
    // Owner Rights receives full file access. The protected DACL excludes
    // inherited entries from the directory chosen in the export picker.
    _lastError();
    if (_convert(
          'D:P(A;;FA;;;OW)'.toNativeUtf16(allocator: arena),
          1,
          descriptor,
          nullptr,
        ) ==
        0) {
      throw _fileError(file, 'Cannot create private security descriptor');
    }
    try {
      final security = arena<_SecurityAttributes>();
      security.ref
        ..length = sizeOf<_SecurityAttributes>()
        ..descriptor = descriptor.value
        ..inheritHandle = 0;
      final path = p.windows.normalize(file.absolute.path);
      final extended = path.startsWith(r'\\?\')
          ? path
          : path.startsWith(r'\\')
          ? r'\\?\UNC\' + path.substring(2)
          : r'\\?\' + path;
      const genericWrite = 0x40000000;
      const createNew = 1;
      const normalFile = 0x80;
      final handle = _createFile(
        extended.toNativeUtf16(allocator: arena),
        genericWrite,
        0,
        security,
        createNew,
        normalFile,
        nullptr,
      );
      if (handle.address == -1) {
        throw _fileError(file, 'Cannot create private key file');
      }
      var complete = false;
      try {
        final data = arena<Uint8>(bytes.length);
        data.asTypedList(bytes.length).setAll(0, bytes);
        final written = arena<Uint32>();
        if (_writeFile(handle, data, bytes.length, written, nullptr) == 0 ||
            written.value != bytes.length ||
            _flush(handle) == 0) {
          throw _fileError(file, 'Cannot write private key file');
        }
        complete = true;
      } finally {
        _close(handle);
        if (!complete) file.deleteSync();
      }
    } finally {
      _localFree(descriptor.value);
    }
  });
}

FileSystemException _fileError(File file, String reason) =>
    FileSystemException(reason, file.path, OSError('', _lastError()));

final class _SecurityAttributes extends Struct {
  @Uint32()
  external int length;
  external Pointer<Void> descriptor;
  @Int32()
  external int inheritHandle;
}

final _kernel = DynamicLibrary.open('kernel32.dll');
final _advapi = DynamicLibrary.open('advapi32.dll');
final _convert = _advapi
    .lookupFunction<
      Int32 Function(
        Pointer<Utf16>,
        Uint32,
        Pointer<Pointer<Void>>,
        Pointer<Uint32>,
      ),
      int Function(Pointer<Utf16>, int, Pointer<Pointer<Void>>, Pointer<Uint32>)
    >('ConvertStringSecurityDescriptorToSecurityDescriptorW');
final _createFile = _kernel
    .lookupFunction<
      Pointer<Void> Function(
        Pointer<Utf16>,
        Uint32,
        Uint32,
        Pointer<_SecurityAttributes>,
        Uint32,
        Uint32,
        Pointer<Void>,
      ),
      Pointer<Void> Function(
        Pointer<Utf16>,
        int,
        int,
        Pointer<_SecurityAttributes>,
        int,
        int,
        Pointer<Void>,
      )
    >('CreateFileW');
final _writeFile = _kernel
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Pointer<Uint8>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Void>,
      ),
      int Function(
        Pointer<Void>,
        Pointer<Uint8>,
        int,
        Pointer<Uint32>,
        Pointer<Void>,
      )
    >('WriteFile');
final _flush = _kernel
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      'FlushFileBuffers',
    );
final _close = _kernel
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      'CloseHandle',
    );
final _localFree = _kernel
    .lookupFunction<
      Pointer<Void> Function(Pointer<Void>),
      Pointer<Void> Function(Pointer<Void>)
    >('LocalFree');
final _lastError = _kernel.lookupFunction<Uint32 Function(), int Function()>(
  'GetLastError',
  isLeaf: true,
);
