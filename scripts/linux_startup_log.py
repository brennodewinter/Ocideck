"""Startup contract shared by both native Linux desktop session probes."""
import re

def startup_frame(log, native_log):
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
    if re.search(r'^\S+ (?:ERROR |WARN opstart: nog geen eerste frame na 10 s(?:$| ))',
                 text, re.MULTILINE):
        raise RuntimeError('OciDeck reported a startup error')
    return bool(re.search(r'^\S+ INFO opstart: eerste frame \(\+\d+ ms\)$',
                          text, re.MULTILINE))

