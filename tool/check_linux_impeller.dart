// Guards the Impeller opt-out for both Linux engines.
//
//   dart run tool/check_linux_impeller.dart   (or: make check-linux-impeller)
//
// Flutter 3.47 enables Impeller on Linux by default. Impeller's EGL-context
// conflicts with GTK3's own GL-context on Wayland (Flutter #191775):
// eglMakeCurrent fails during a redraw and GDK segfaults in
// gdk_window_end_draw_frame with rdi=0x0. The fix is a one-liner in
// my_application.cc — fl_dart_project_set_enable_impeller(project, FALSE) —
// that falls back to Skia. Apply the same opt-out to the audience engine.
//
// Nothing in `flutter test` notices that the line is missing: the Dart suite
// runs on macOS, the C++ runner is never compiled, and the crash only
// reproduces on Linux/Wayland. This gate is the smallest thing that fails if
// someone removes the opt-out (or upgrades Flutter and the API changes name).
//
// Ceiling: this checks that the call is present and passes FALSE. It cannot
// verify that Skia actually renders correctly on every Wayland compositor —
// that needs a real Linux build. Upgrade path is the post-merge Linux build
// in .forgejo/workflows/linux-build.yml.
//
// Exit codes: 0 = the opt-out is present and disables Impeller
//             1 = it is missing or does not pass FALSE (the report names the
//                 file to edit)
//             2 = the check could not run (my_application.cc not found)

import 'dart:io';

const _projects = [
  'linux/runner/my_application.cc',
  'third_party/desktop_multi_window/linux/multi_window_manager.cc',
];

void main() {
  final optOut = RegExp(
    r'fl_dart_project_set_enable_impeller\s*\(\s*project\s*,\s*(?:FALSE|0)\s*\)',
  );
  for (final path in _projects) {
    final file = File(path);
    if (!file.existsSync()) {
      stderr.writeln('$path ontbreekt.');
      exitCode = 2;
      continue;
    }
    final code = file
        .readAsLinesSync()
        .map((line) => line.split('//').first)
        .join('\n');
    if (!optOut.hasMatch(code)) {
      stderr.writeln(
        '$path moet Impeller voor zijn Linux-engine uitschakelen '
        'met fl_dart_project_set_enable_impeller(project, FALSE).',
      );
      if (exitCode == 0) exitCode = 1;
    }
  }
  if (exitCode == 0) {
    stdout.writeln('Linux gebruikt Skia voor het hoofd- en publieksvenster.');
  }
}
