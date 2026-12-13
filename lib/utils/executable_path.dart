import 'dart:io';

import 'package:path/path.dart' as p;

/// Absolute search directories for executables and their subprocesses.
Iterable<String> executablePathDirectories(String path, {bool? windows}) sync* {
  final isWindows = windows ?? Platform.isWindows;
  final context = isWindows ? p.windows : p.posix;
  for (var entry in path.split(isWindows ? ';' : ':')) {
    if (isWindows &&
        entry.length >= 2 &&
        entry.startsWith('"') &&
        entry.endsWith('"')) {
      entry = entry.substring(1, entry.length - 1);
    }
    if (context.isAbsolute(entry) && !entry.contains('"')) yield entry;
  }
}
