// De ene plek in de app die `chmod` aanroept.
//
// Dart heeft geen permissie-API; het alternatief is een FFI-binding naar libc, en dat is méér
// aanvalsoppervlak voor minder. Twee aanroepers hebben het nodig — de datamappen op Linux
// (`DiskTraces.restrictToOwner`, mode 700) en een bestand met een geheim erin
// (`writeSecretFile`, mode 600) — en samen hoeven ze maar één subproces, één
// SAST-uitzondering en één regel in de subprocesbewaker te kosten.
library;

import 'dart:io';

final RegExp _mode = RegExp(r'^[0-7]{3,4}$');

/// Zet de rechten van [path] op [mode] (octaal, bijvoorbeeld `'600'`). `true` als `chmod`
/// zegt dat het gelukt is. Werpt een [ProcessException] als er geen `chmod` is: de aanroeper
/// beslist of dat een stille mislukking is (een map die best effort wordt beperkt) of een
/// weigering (een geheim dat niet met wijde rechten mag blijven staan).
///
/// De octale modus en het absolute pad kunnen niet als optie worden gelezen.
/// Dit werkt ook met BSD-chmod op macOS-versies zonder de `--`-marker.
Future<bool> chmodPath(String mode, String path) async {
  if (!_mode.hasMatch(mode)) throw ArgumentError.value(mode, 'mode');
  // De SAST-regel bewaakt netwerkverkeer dat NetGuard niet ziet. `chmod` is niet
  // netwerkvaardig. De uitzondering staat bewust op déze regel en niet op dit bestand: een
  // tweede subproces hier moet wél alarm geven (zie #521).
  // nosemgrep: ocideck-subproces-buiten-de-gitlaag
  final result = await Process.run('chmod', [mode, File(path).absolute.path]);
  return result.exitCode == 0;
}
