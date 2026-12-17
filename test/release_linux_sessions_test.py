"""Both native Linux sessions must reject fatal startup logs."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    'linux_startup_log', Path(__file__).resolve().parents[1] / 'scripts/linux_startup_log.py')
probe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(probe)

cursor_spec = importlib.util.spec_from_file_location(
    'linux_wayland_log', Path(__file__).resolve().parents[1] / 'scripts/linux_wayland_log.py')
wayland = importlib.util.module_from_spec(cursor_spec)
cursor_spec.loader.exec_module(wayland)


class WaylandEvidenceTest(unittest.TestCase):
    def test_cursor_tracks_legacy_surface_and_modern_shape(self):
        events = [
            '[10.20]  -> wl_pointer@26.set_cursor(7, wl_surface@36, 4, 5)',
            '[10.21]  -> wl_surface@36.attach(wl_buffer@37, 0, 0)',
        ]
        self.assertEqual(wayland.cursor_state(events), ('surface', '36', '37', '4', '5'))
        events.append('[10.22] {Default Queue}  -> wp_cursor_shape_device_v1#34.set_shape(8, 1)')
        default = wayland.cursor_state(events)
        self.assertEqual(default, ('shape', '1'))
        events.append('[10.23] {Default Queue}  -> wp_cursor_shape_device_v1#34.set_shape(9, 1)')
        self.assertEqual(wayland.cursor_state(events), default)
        events.append('[10.24] {Default Queue}  -> wp_cursor_shape_device_v1#34.set_shape(10, 9)')
        self.assertEqual(wayland.cursor_state(events), ('shape', '9'))

    def test_compositor_close_is_counted_once_in_either_trace_format(self):
        for marker in '@#':
            with self.subTest(marker=marker):
                trace = (
                    f'[17.2] {{Default Queue}}  -> xdg_toplevel{marker}50.destroy()\n'
                    f'[17.3] {{Default Queue}} xdg_toplevel{marker}50.close()\n'
                )
                self.assertEqual(wayland.close_events(trace), 1)
                self.assertEqual(
                    wayland.close_events(f'[17.4]  -> xdg_toplevel{marker}50.close()'), 0)


class SessionStartupTest(unittest.TestCase):
    def test_only_the_xwayland_negative_control_requires_one_placement_failure(self):
        with tempfile.TemporaryDirectory() as work:
            log = Path(work) / 'startup.log'
            native_log = Path(work) / 'app.log'
            native_log.touch()
            frame = '2026-11-26T00:00:01 INFO opstart: eerste frame (+100 ms)\n'
            misplaced = ('2026-11-26T00:00:02 ERROR FullscreenPresenter.showDualScreen: '
                         'audience window setup failed | PlatformException(-1, '
                         'audience not fullscreen on requested display, null, null)\n')
            log.write_text(frame + misplaced)
            with self.assertRaisesRegex(RuntimeError, 'startup error'):
                probe.startup_frame(log, native_log)
            self.assertTrue(probe.startup_frame(log, native_log, expect_misplacement=True))
            for errors in ['', misplaced.replace('not fullscreen', 'cancelled'),
                           misplaced * 2, misplaced + '2026-11-26T00:00:03 ERROR Uncaught zone error\n']:
                with self.subTest(errors=errors):
                    log.write_text(frame + errors)
                    with self.assertRaises(RuntimeError):
                        probe.startup_frame(log, native_log, expect_misplacement=True)

    def test_first_frame_is_required_and_fatal_errors_win_even_after_it(self):
        with tempfile.TemporaryDirectory() as work:
            log = Path(work) / 'startup.log'
            native_log = Path(work) / 'app.log'
            native_log.touch()
            log.write_text('2026-11-26T00:00:00 INFO opstart: bootstrap\n')
            self.assertFalse(probe.startup_frame(log, native_log))
            frame = '2026-11-26T00:00:01 INFO opstart: eerste frame (+100 ms)\n'
            log.write_text(frame)
            self.assertTrue(probe.startup_frame(log, native_log))
            for message in ['ERROR Uncaught zone error',
                            'WARN opstart: nog geen eerste frame na 10 s',
                            'WARN opstart: nog geen eerste frame na 10 s (watchdog)']:
                with self.subTest(message=message):
                    log.write_text(frame + '2026-11-26T00:00:02 ' + message + '\n')
                    with self.assertRaisesRegex(RuntimeError, 'startup error'):
                        probe.startup_frame(log, native_log)

    def test_native_gdk_assertion_overrides_a_valid_dart_first_frame(self):
        with tempfile.TemporaryDirectory() as work:
            log = Path(work) / 'startup.log'
            native_log = Path(work) / 'app.log'
            log.write_text('2026-11-26T00:00:01 INFO opstart: eerste frame (+100 ms)\n')
            native_log.write_text(
                "(ocideck:42): Gdk-CRITICAL **: 16:42:57.998: gdk_device_get_window_at_position_double: "
                "assertion 'gdk_device_get_source (device) != GDK_SOURCE_KEYBOARD' failed\n"
            )
            with self.assertRaisesRegex(RuntimeError, 'GDK keyboard device'):
                probe.startup_frame(log, native_log)

    def test_native_gtk_window_assertions_override_a_valid_dart_first_frame(self):
        with tempfile.TemporaryDirectory() as work:
            log = Path(work) / 'startup.log'
            native_log = Path(work) / 'app.log'
            log.write_text('2026-11-26T00:00:01 INFO opstart: eerste frame (+100 ms)\n')
            for operation, assertion in [
                ('gtk_widget_show', 'GTK_IS_WIDGET (widget)'),
                ('gtk_window_present_with_time', 'GTK_IS_WINDOW (window)'),
            ]:
                with self.subTest(operation=operation):
                    native_log.write_text(
                        '(com.dewinter.ocideck:21914): Gtk-CRITICAL **: 21:54:24.155: '
                        f"{operation}: assertion '{assertion}' failed\n"
                    )
                    with self.assertRaisesRegex(RuntimeError, 'invalid GTK window'):
                        probe.startup_frame(log, native_log)

    def test_user_text_and_unrelated_warnings_are_not_startup_failures(self):
        with tempfile.TemporaryDirectory() as work:
            log = Path(work) / 'startup.log'
            native_log = Path(work) / 'app.log'
            native_log.write_bytes(
                b'Gdk-Message: 16:42:57.965: Unable to load  from the cursor theme\n'
                b'(ocideck:42): Gdk-CRITICAL **: 16:42:57.998: unrelated diagnostic\n'
                b'(ocideck:42): Gtk-CRITICAL **: 16:42:57.999: gtk_widget_hide: '
                b"assertion 'GTK_IS_WIDGET (widget)' failed\n"
            )
            log.write_text('2026-11-26T00:00:00 WARN optional font unavailable\n'
                           '2026-11-26T00:00:01 INFO user text: ERROR example\n'
                           '2026-11-26T00:00:02 INFO opstart: eerste frame (+120 ms)\n')
            self.assertTrue(probe.startup_frame(log, native_log))
