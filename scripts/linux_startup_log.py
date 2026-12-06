"""Startup contract shared by both native Linux desktop session probes."""
import re

def startup_frame(log, native_log):
    """The same fatal startup conditions apply in both native sessions."""
    if re.search(
        rb'^(?:\(.*\): )?Gdk-CRITICAL \*\*: .*'
        rb'gdk_device_get_window_at_position_double:.*GDK_SOURCE_KEYBOARD',
        native_log.read_bytes(), re.MULTILINE,
    ):
        raise RuntimeError('OciDeck queried pointer position with a GDK keyboard device')
    text = log.read_text()
    if re.search(r'^\S+ (?:ERROR |WARN opstart: nog geen eerste frame na 10 s(?:$| ))',
                 text, re.MULTILINE):
        raise RuntimeError('OciDeck reported a startup error')
    return bool(re.search(r'^\S+ INFO opstart: eerste frame \(\+\d+ ms\)$',
                          text, re.MULTILINE))

