"""Regression fixtures for the Linux package and startup probes."""

import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT / 'scripts'


@unittest.skipUnless(importlib.util.find_spec('PIL'), 'requires Pillow')
class WindowProbeTest(unittest.TestCase):
    def test_xwayland_automatic_probes_only_drop_the_audience_assignment(self):
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        config = probe.Wayland.sway_config
        automatic = config('automatic')
        self.assertIn('xwayland enable\n', automatic)
        self.assertNotIn('assign', automatic)
        self.assertEqual(config('swapped'), automatic)
        self.assertEqual(config('fallback'), automatic)
        self.assertEqual(config('assigned'), automatic +
                         'assign [window_role="^ocideck-audience$"] output HEADLESS-2\n')

    def test_xwayland_disconnect_waits_for_the_original_presenter_alone(self):
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        driver = object.__new__(probe.Wayland)
        driver.outputs = ('HEADLESS-2', 'HEADLESS-1')
        presenter = {'name': 'HEADLESS-2', 'active': True}
        audience = {'name': 'HEADLESS-1', 'active': True}
        main = {'id': 7, 'output': 'HEADLESS-2'}
        displaced = {'id': 8, 'output': 'HEADLESS-2'}
        driver.msg = mock.Mock(side_effect=[
            [{'success': True}], [presenter, audience], [presenter], [presenter], [presenter],
        ])
        driver.windows = mock.Mock(side_effect=[[main, displaced], [displaced], [main]])
        app = mock.Mock(pid=42)
        app.poll.return_value = None
        with mock.patch.object(probe.time, 'sleep'):
            self.assertEqual(driver.disconnect_audience(app, 7), [main])
        self.assertEqual(driver.msg.call_args_list, [
            mock.call('output', 'HEADLESS-1', 'disable'),
            *[mock.call('-t', 'get_outputs')] * 4,
        ])
        self.assertEqual(driver.windows.call_args_list, [mock.call(42)] * 3)

    def test_presenter_clicks_the_button_instead_of_the_explanation(self):
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        rect = probe.Rect(10, 20, 800, 600)
        rows = [dict(text='Doorgaan', left=50, top=20, width=70, height=14),
                dict(text='offline)', left=250, top=120, width=60, height=14)]
        self.assertIsNone(probe.presentation_choices(rect, rows))
        for top in (119, 164):
            button = dict(rows[0], left=350, top=top)
            self.assertEqual(probe.presentation_choices(rect, rows + [button]),
                             ((290, 147), (395, 27 + top)))

    def test_presenter_recovers_light_button_text_only_when_needed(self):
        from PIL import Image
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        rect = probe.Rect(0, 0, 200, 80)
        frame = Image.new('L', (200, 80), 255)
        frame.paste(40, (90, 40, 190, 70))
        frame.paste(255, (120, 50, 122, 60))
        explanation = dict(text='Doorgaan', left=10, top=5, width=60, height=10)
        html = dict(explanation, text='offline)', top=50)
        button = dict(explanation, left=110, top=50)
        with mock.patch.object(probe, 'recognized',
                               side_effect=[[explanation, html], [button]]) as ocr:
            self.assertEqual(probe.presentation_buttons(rect, frame), ((40, 55), (140, 55)))
            isolated = ocr.call_args.args[0]
            self.assertLess(isolated.getpixel((120, 55)), isolated.getpixel((115, 55)))
        with mock.patch.object(probe, 'recognized', return_value=[html, button]) as ocr:
            self.assertEqual(probe.presentation_buttons(rect, frame), ((40, 55), (140, 55)))
            ocr.assert_called_once_with(frame)

    def test_xwayland_failure_keeps_unmatched_roles_and_each_headless_output(self):
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        driver = object.__new__(probe.Wayland)
        outputs = [{'name': name, 'scale': i} for i, name in enumerate(driver.outputs, 1)]
        tree = {'type': 'output', 'name': 'HEADLESS-1', 'floating_nodes': [
            {'type': 'con', 'id': 5, 'pid': 42, 'window': 77, 'rect': {}},
            {'type': 'con', 'id': 6, 'pid': None, 'window': 78, 'rect': {},
             'visible': True, 'window_properties': {'window_role': 'ocideck-audience'}},
        ]}
        driver.msg = lambda _, query: tree if query == 'get_tree' else outputs
        self.assertEqual([w['id'] for w in driver.windows(42)], [5])
        for missing in (False, True):
            with self.subTest(missing=missing), tempfile.TemporaryDirectory() as work:
                evidence = Path(work)
                frames = [subprocess.CalledProcessError(1, 'grim') if missing else b'one', b'two']
                space = mock.Mock(f_bavail=4, f_blocks=16384, f_frsize=4096)
                with mock.patch.object(probe, 'run', side_effect=frames) as capture, \
                        mock.patch.object(os, 'statvfs', return_value=space, create=True):
                    probe.xwayland_failure(driver, 42, evidence, RuntimeError('mapping failed'))
                report = json.loads((evidence / 'xwayland-failure.json').read_text())
                self.assertEqual(report['shm_bytes'], {'available': 16384, 'total': 67108864})
                self.assertEqual(report['error'], 'mapping failed')
                self.assertEqual(report['outputs'], outputs)
                self.assertEqual(report['windows'][1]['window_role'], 'ocideck-audience')
                self.assertEqual(report['windows'][1]['output'], 'HEADLESS-1')
                self.assertEqual([call.args[2] for call in capture.call_args_list], list(driver.outputs))
                if missing:
                    self.assertIn('HEADLESS-1_error', report)
                else:
                    self.assertEqual((evidence / 'xwayland-failure-HEADLESS-1.png').read_bytes(), b'one')
                self.assertEqual((evidence / 'xwayland-failure-HEADLESS-2.png').read_bytes(), b'two')

    def test_xwayland_distinguishes_mapping_placement_and_slide_pixels(self):
        from PIL import Image
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        def once(label, action, process, **kwargs):
            value = action()
            if not value:
                raise RuntimeError(label)
            return value

        driver = mock.Mock(outputs=probe.Wayland.outputs, xwayland='assigned', presenter_workspace='1')
        driver.window.return_value = (7, probe.Rect(0, 0, 16, 10), 'HEADLESS-1')
        driver.capture.return_value = Image.new('RGB', (16, 10), 'black')
        driver.msg.side_effect = lambda *args: [] if args[0] == '-t' else [{'success': True}]
        # A fullscreen presenter is never a substitute for the audience.
        main = {'id': 7, 'xid': 20, 'output': 'HEADLESS-2', 'fullscreen': 1,
                'rect': {'x': 16, 'y': 0, 'width': 14, 'height': 9}}
        audience = dict(main, id=8, xid=21)
        labels = [dict(text=label, height=35, left=0, top=0, width=8)
                  for label in ('opsommingsteken', 'commando', 'presenteren', 'dualprobe')]
        for windows, failure, last in [
            ([main], 'mapped', 'xwayland-editor'),
            ([main, dict(audience, output='HEADLESS-1')], 'fullscreen', 'first-xwayland-mapped'),
            ([main, dict(audience, fullscreen=0)], 'fullscreen', 'first-xwayland-mapped'),
            ([main, audience], 'slide pixels', 'first-xwayland-fullscreen'),
        ]:
            with (self.subTest(windows=windows), tempfile.TemporaryDirectory() as work,
                  mock.patch.object(probe, 'wait_for', once), mock.patch.object(probe, 'run'),
                  mock.patch.object(probe, 'recognized', return_value=labels)):
                driver.windows.return_value = windows
                with self.assertRaisesRegex(RuntimeError, 'first audience ' + failure):
                    probe.exercise_presentation(driver, mock.Mock(pid=42), Path(work))
                steps = json.loads((Path(work) / 'presentation-displays.json').read_text())
                self.assertEqual(steps[-1]['step'], last)

    def test_move_during_capture_uses_the_new_window_position(self):
        from PIL import Image
        with mock.patch.object(sys, 'path', [str(SCRIPTS), *sys.path]):
            import linux_window_probe as probe

        before = probe.Rect(800, 700, 1060, 700)
        after = probe.Rect(200, 125, 1060, 700)
        locate = mock.Mock(side_effect=[before, after, after, after])
        driver = mock.Mock()
        driver.capture.side_effect = [
            Image.new('RGB', (1060, 700), 'black'),
            Image.new('RGB', (1060, 700), 'white'),
        ]
        with (
            tempfile.TemporaryDirectory() as work,
            mock.patch.object(probe, 'settings_button', return_value=(40, 650)),
            mock.patch.object(probe.time, 'sleep'),
        ):
            self.assertEqual(probe.check_content(driver, locate, Path(work), 'window-0'),
                             (after, (240, 775)))
        self.assertEqual(driver.capture.call_args_list, [mock.call(before), mock.call(after)])


@unittest.skipUnless(sys.platform.startswith('linux') and shutil.which('c++')
                     and shutil.which('pkg-config'), 'requires the Linux C++ toolchain')
class MpvRuntimeTest(unittest.TestCase):
    def test_incompatible_libass_is_reported_when_mpv_is_requested(self):
        flags = subprocess.run(['pkg-config', '--cflags', 'mpv'], capture_output=True, text=True)
        if flags.returncode:
            self.skipTest('requires libmpv development headers')
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            plugin = ROOT / 'third_party/media_kit_video_linux/linux'
            main = root / 'main.cc'
            main.write_text('#include "mpv_api.h"\n#include <iostream>\n'
                            'int main(int argc, char**) {\n'
                            '  if (argc == 1) return 0;\n'
                            '  std::cerr << mpv_api().error;\n'
                            '  return mpv_api().error.empty() ? 0 : 1;\n}\n')
            executable = root / 'probe'
            subprocess.run(['c++', '-std=c++14', '-Wall', '-Werror', '-I', str(plugin),
                            *flags.stdout.split(), str(main), str(plugin / 'mpv_api.cc'),
                            '-ldl', '-o', str(executable)], check=True)
            env = dict(os.environ)
            env.pop('LIBMPV_LIBRARY_PATH', None)
            env.pop('LD_LIBRARY_PATH', None)
            # De mpv-probe haalde onder runnerbelasting zijn eigen 15 s niet
            # meer, terwijl dezelfde toets op een rustige run slaagde (#3738).
            subprocess.run([executable, 'video'], env=env, check=True, timeout=45)

            subtitle = root / 'subtitle.c'
            subtitle.write_text('void ass_configure_prune(void) {}\n')
            libass = root / 'libass.so.9'
            shared = ['cc', '-shared', '-fPIC']
            subprocess.run([*shared, '-Wl,-soname,libass.so.9', str(subtitle),
                            '-o', str(libass)], check=True)
            mpv = root / 'mpv.c'
            mpv.write_text('extern void ass_configure_prune(void);\n'
                           'void subtitle_setup(void) { ass_configure_prune(); }\n')
            subprocess.run([*shared, str(mpv), str(libass), '-o', str(root / 'libmpv.so.2')],
                           check=True)
            subtitle.write_text('void old_libass_symbol(void) {}\n')
            subprocess.run([*shared, '-Wl,-soname,libass.so.9', str(subtitle),
                            '-o', str(libass)], check=True)

            env['LD_LIBRARY_PATH'] = work
            subprocess.run([executable], env=env, check=True, timeout=45)
            result = subprocess.run([executable, 'video'], env=env, capture_output=True,
                                    text=True, timeout=45)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertIn('undefined symbol: ass_configure_prune', result.stderr)


@unittest.skipUnless(shutil.which('timeout'), 'requires the desktop supervisor timeout')
class StartupProbeTest(unittest.TestCase):
    def launch(self, fixture, *, session_setup='exit 0', environment=None,
               flatpak=False, additional_tools=None):
        with tempfile.TemporaryDirectory() as work:
            directory = Path(work)
            tools = {
                'xvfb-run': '''
test "$1 $2" = "-a -f" && test "$3" = "$HOME/Xauthority" || exit 1
shift 3
exec "$@"
''',
                'dbus-run-session': 'shift; exec "$@"',
                'gdbus': session_setup,
            }
            if flatpak:
                tools['findmnt'] = 'exit 1'
                tools['flatpak'] = '''
set -eu
test "$1 $2 $3" = "--system run com.dewinter.ocideck"
shift 3
if [ "${1:-}" = --webkit-smoke-test ]; then
    touch "$XDG_DATA_HOME/webkit-ready"
    exit 0
fi
test -f "$XDG_DATA_HOME/webkit-ready"
logdir="$HOME/.var/app/com.dewinter.ocideck/data/ocideck/logs"
mkdir -p "$logdir"
log="$logdir/ocideck.log"
''' + fixture
            tools.update(additional_tools or {})
            for tool, code in tools.items():
                command = directory / tool
                command.write_text('#!/bin/sh\n' + code + '\n')
                command.chmod(0o700)
            evidence = directory / 'evidence'
            command = ['bash', str(SCRIPTS / 'linux_start_probe.sh'), str(evidence)]
            if flatpak:
                command.append('--flatpak')
            else:
                command += ['bash', '-ec', '''
logdir="$XDG_DATA_HOME/com.dewinter.ocideck/logs"
mkdir -p "$logdir"
log="$logdir/ocideck.log"
''' + fixture]
            env = dict(os.environ, PATH=work + os.pathsep + os.environ['PATH'],
                       OCIDECK_PROBE_STARTUP_SECONDS='3', OCIDECK_PROBE_SETTLE_SECONDS='1')
            env.update(environment or {})
            result = subprocess.run(
                command, text=True, capture_output=True, timeout=12,
                env=env,
            )
            saved_log, = evidence.glob('start.*/ocideck.log')
            return result, saved_log.read_text()

    def test_frame_from_current_run_and_stays_alive(self):
        result, log = self.launch(
            "echo '2026-01-01T00:00:00 INFO opstart: eerste frame (+100 ms)' > \"$log\"\nsleep 7"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('eerste frame', log)

    def test_flatpak_frame_from_packaged_application_support_directory(self):
        result, log = self.launch(
            "echo '2026-01-01T00:00:00 INFO opstart: eerste frame (+100 ms)' > \"$log\"\nsleep 7",
            environment={'OCIDECK_PROBE_LOADER_SECONDS': '2'},
            flatpak=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('eerste frame', log)

    def test_flatpak_cleanup_waits_for_document_portal_unmount(self):
        result, _ = self.launch(
            '''
mkdir "$XDG_RUNTIME_DIR/doc"
touch "$XDG_RUNTIME_DIR/doc/active"
echo '2026-01-01T00:00:00 INFO opstart: eerste frame (+100 ms)' > "$log"
sleep 7
''',
            flatpak=True,
            additional_tools={
                'findmnt': '''
test "$4" = "$XDG_RUNTIME_DIR/doc" || exit 1
test -f "$4/active" || exit 1
# Model the portal unmounting after the first observation.
if [ ! -f "$4/seen" ]; then
    touch "$4/seen"
    exit 0
fi
/bin/rm "$4/active"
exit 1
''',
                'rm': '''
if [ "$3" = "$HOME" ] && [ -f "$XDG_RUNTIME_DIR/doc/active" ]; then
    echo 'Document mount still active' >&2
    exit 1
fi
exec /bin/rm "$@"
''',
            },
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_desktop_session_setup_does_not_consume_the_first_frame_budget(self):
        result, log = self.launch(
            "echo '2026-01-01T00:00:00 INFO opstart: eerste frame (+100 ms)' > \"$log\"\nsleep 7",
            session_setup='sleep 4',
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('eerste frame', log)

    def test_native_loader_can_outlast_the_application_frame_budget(self):
        with tempfile.TemporaryDirectory() as work:
            directory = Path(work)
            release, frame, hold = (directory / name for name in ('release', 'frame', 'hold'))
            for path in (release, frame, hold):
                os.mkfifo(path)
            clock = directory / 'probe-clock.sh'
            # Move the probe clock before releasing the fixture's startup log.
            clock.write_text('''
[[ "$0" == */linux_start_probe.sh ]] || return 0
sleep() {
  if (( frame_seen )); then
    SECONDS=$((SECONDS + settle_seconds + 1))
  elif (( ${loader_deadline:-0} || start_deadline )); then
    case ${test_clock_step:-0} in
      0)
        SECONDS=$((SECONDS + startup_seconds + 1))
        test_clock_step=1
        ;;
      1)
        test_clock_step=2
        printf 'start\\n' > "$PROBE_RELEASE"
        read -r _ < "$PROBE_FRAME"
        ;;
    esac
  else
    command sleep "$@"
  fi
}
''')
            result, log = self.launch('''
read -r _ < "$PROBE_RELEASE"
printf '2026-01-01T00:00:04 INFO opstart: main (+0 ms)\\n' > "$log"
printf '2026-01-01T00:00:04 INFO opstart: eerste frame (+100 ms)\\n' >> "$log"
printf 'frame\\n' > "$PROBE_FRAME"
read -r _ < "$PROBE_HOLD"
''', environment={
                'BASH_ENV': str(clock), 'PROBE_RELEASE': str(release),
                'PROBE_FRAME': str(frame), 'PROBE_HOLD': str(hold),
            })
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('opstart: eerste frame', log)

    def test_process_without_frame_fails_even_when_alive(self):
        result, _ = self.launch(
            "echo '2026-01-01T00:00:00 INFO opstart: main (+0 ms)' > \"$log\"\nsleep 7"
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('did not record a first rasterized frame', result.stderr)

    def test_watchdog_and_startup_error_are_fatal(self):
        for message in ('WARN opstart: nog geen eerste frame na 10 s',
                        'ERROR Uncaught zone error'):
            with self.subTest(message=message):
                result, log = self.launch(f"echo '2026-01-01T00:00:00 {message}' > \"$log\"\nsleep 7")
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(message, log)

    def test_frame_followed_by_an_early_exit_fails(self):
        result, _ = self.launch(
            "echo '2026-01-01T00:00:00 INFO opstart: eerste frame (+100 ms)' > \"$log\""
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('exited early', result.stderr)


@unittest.skipUnless(sys.platform.startswith('linux') and shutil.which('cc')
                     and shutil.which('readelf'), 'requires the Linux ELF toolchain')
class ElfProbeTest(unittest.TestCase):
    def test_standard_probe_uses_bundle_for_plugins_and_preserves_executable_search(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            libdir = root / 'lib'
            libdir.mkdir()
            source = root / 'fixture.c'
            source.write_text('int fixture_dependency(void) { return 0; }\n')
            soname = 'libocideck_probe_fixture.so.1'
            dependency = libdir / soname
            subprocess.run(['cc', '-shared', '-fPIC', f'-Wl,-soname,{soname}',
                            str(source), '-o', str(dependency)], check=True)
            source.write_text('extern int fixture_dependency(void);\n'
                              'int main(void) { return fixture_dependency(); }\n')
            plugin = libdir / 'plugin.so'
            subprocess.run(['cc', '-shared', '-fPIC', str(source), str(dependency),
                            '-o', str(plugin)], check=True)
            command = ['bash', str(SCRIPTS / 'check_linux_runtime_elf.sh'), str(root)]
            result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr)

            executable = root / 'standalone'
            subprocess.run(['cc', '-fPIE', '-pie', str(source), str(dependency),
                            '-o', str(executable)], check=True)
            result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 1)
            self.assertIn('standalone: unresolved runtime dependencies', result.stderr)
            self.assertNotIn('lib/plugin.so:', result.stderr)

            executable.unlink()
            dependency.unlink()
            result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 1)
            self.assertIn('lib/plugin.so: unresolved runtime dependencies', result.stderr)
            self.assertIn(f'{soname} => not found', result.stderr)

    def test_standalone_plugin_is_checked_and_bundled_dependency_can_resolve(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            libdir = root / 'AppDir' / 'lib'
            libdir.mkdir(parents=True)
            source = root / 'fixture.c'
            source.write_text('int fixture_dependency(void) { return 7; }\n')
            dependency = root / 'libocideck_probe_fixture.so.1'
            subprocess.run(['cc', '-shared', '-fPIC',
                            '-Wl,-soname,libocideck_probe_fixture.so.1',
                            str(source), '-o', str(dependency)], check=True)
            source.write_text('extern int fixture_dependency(void);\n'
                              'int plugin(void) { return fixture_dependency(); }\n')
            subprocess.run(['cc', '-shared', '-fPIC', str(source), str(dependency),
                            '-o', str(libdir / 'plugin.so')], check=True)
            shutil.copyfile(shutil.which('true') or '/usr/bin/true', libdir.parent / 'ocideck')
            command = ['bash', str(SCRIPTS / 'check_linux_runtime_elf.sh'), str(libdir.parent), 'appimage']
            result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertIn('lib/plugin.so', result.stderr)
            self.assertIn('libocideck_probe_fixture.so.1 => not found', result.stderr)

            subprocess.run(
                ['cc', '-shared', '-fPIC', str(source), str(dependency),
                 f'-Wl,-rpath,{root}', '-o', str(libdir / 'plugin.so')], check=True,
            )
            result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertIn('undeclared host dependency libocideck_probe_fixture.so.1', result.stderr)
            shutil.move(dependency, libdir / dependency.name)
            result = subprocess.run(command, check=False, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('Inspected 2 ELF objects', result.stdout)


if __name__ == '__main__':
    unittest.main()
