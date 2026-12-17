"""Startup contract shared by both native Linux desktop session probes."""
import re

def startup_frame(log, native_log, *, expect_misplacement=False):
    """The same fatal startup conditions apply in both native sessions."""
    native_text = native_log.read_bytes()
    if re.search(
        rb'^(?:\(.*\): )?Gdk-CRITICAL \*\*: .*'
        rb'gdk_device_get_window_at_position_double:.*GDK_SOURCE_KEYBOARD',
        native_text, re.MULTILINE,
    ):
        raise RuntimeError('OciDeck queried pointer position with a GDK keyboard device')
    if re.search(
        rb'^(?:\(.*\): )?Gtk-CRITICAL \*\*: .*'
        rb"(?:gtk_widget_show: assertion 'GTK_IS_WIDGET \(widget\)'|"
        rb"gtk_window_present_with_time: assertion 'GTK_IS_WINDOW \(window\)') failed$",
        native_text, re.MULTILINE,
    ):
        raise RuntimeError('OciDeck tried to show or activate an invalid GTK window')
    text = log.read_text()
    if expect_misplacement:
        # The XWayland negative control must hit exactly this failure once.
        # Leave any second error and all unrelated errors fatal.
        text, removed = re.subn(
            r'^\S+ ERROR FullscreenPresenter\.showDualScreen: audience window setup failed '
            r'\| PlatformException\(-1, audience not fullscreen on requested display, null, null\)$',
            '', text, count=1, flags=re.MULTILINE,
        )
        if not removed:
            raise RuntimeError('OciDeck did not report the expected audience placement error')
    if re.search(r'^\S+ (?:ERROR |WARN opstart: nog geen eerste frame na 10 s(?:$| ))',
                 text, re.MULTILINE):
        raise RuntimeError('OciDeck reported a startup error')
    return bool(re.search(r'^\S+ INFO opstart: eerste frame \(\+\d+ ms\)$',
                          text, re.MULTILINE))

