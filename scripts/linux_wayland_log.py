"""Read cursor and close evidence from old and new WAYLAND_DEBUG traces."""
import re


_CURSOR_SHAPE = re.compile(r'wp_cursor_shape_device_v1[@#]\d+\.set_shape\(\d+, (\d+)\)')
_CURSOR_SURFACE = re.compile(
    r'wl_pointer[@#]\d+\.set_cursor\(\d+, wl_surface[@#](\d+), (-?\d+), (-?\d+)\)')
_SURFACE_BUFFER = re.compile(r'wl_surface[@#](\d+)\.attach\(wl_buffer[@#](\d+),')
_CLOSE_EVENT = re.compile(r'(?<!-> )xdg_toplevel[@#]\d+\.close\(\)')


def cursor_state(lines):
    """Track the cursor shape or the submitted surface, buffer and hotspot."""
    cursor = None
    buffers = {}
    for line in lines:
        if match := _CURSOR_SHAPE.search(line):
            cursor = ('shape', match[1])
        elif match := _CURSOR_SURFACE.search(line):
            cursor = ('surface', *match.groups())
        elif match := _SURFACE_BUFFER.search(line):
            surface, buffer = match.groups()
            buffers[surface] = buffer
    if cursor and cursor[0] == 'surface':
        _, surface, x, y = cursor
        return ('surface', surface, buffers.get(surface), x, y)
    return cursor


def close_events(trace):
    return len(_CLOSE_EVENT.findall(trace))
