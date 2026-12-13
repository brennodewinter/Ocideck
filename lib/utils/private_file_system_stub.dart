import 'dart:io';
import 'dart:typed_data';

Future<bool> chmodPath(String mode, String path) async => false;

bool isLinuxPrivateDirectory(String path) => false;

bool isLinuxOwnerWritableDirectory(String path) => false;

Future<bool> restrictLinuxDirectory(Directory directory) async => false;

void writeWindowsPrivateFile(File file, Uint8List bytes) {
  throw UnsupportedError('Private file creation requires Windows.');
}

void replaceWindowsPrivateFile(File temp, File target) {
  throw UnsupportedError('Private file replacement requires Windows.');
}
