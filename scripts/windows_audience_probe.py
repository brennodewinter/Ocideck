#!/usr/bin/env python3
"""Exercise the actual hidden Windows audience process and its Flutter window.

Run with a built ocideck.exe on an unlocked desktop for visible frame checks.
On a one-monitor runner, ask the child to cover its own display. Production
uses a distinct display, which this probe also exercises whenever available.
"""

import argparse
import ctypes as C
from ctypes import wintypes as W
from pathlib import Path
import subprocess
import sys
import time

from audience_probe import Audience, probe


def runner_window(user, pid):
    found = []

    @C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
    def visit(hwnd, _):
        owner = W.DWORD()
        user.GetWindowThreadProcessId(hwnd, C.byref(owner))
        if owner.value == pid:
            name = C.create_unicode_buffer(100)
            user.GetClassNameW(hwnd, name, len(name))
            if name.value == 'FLUTTER_RUNNER_WIN32_WINDOW':
                found.append(hwnd)
        return True

    if not user.EnumWindows(visit, 0) or len(found) != 1:
        raise RuntimeError(f'Expected one top-level runner window, found {len(found)}')
    return found[0]


def monitor_bounds(user):
    monitors = {}

    @C.WINFUNCTYPE(W.BOOL, W.HMONITOR, W.HDC, W.LPRECT, W.LPARAM)
    def visit(monitor, _, rect, data):
        box = rect.contents
        monitors[monitor] = (box.left, box.top, box.right, box.bottom)
        return True

    if not user.EnumDisplayMonitors(None, None, visit, 0) or not monitors:
        raise RuntimeError('No monitor available')
    return monitors


def check_pixels(user, bounds, rgb):
    # Sample inside the slide, clear of the title, bullets and footer.
    # No screenshot or presentation data is written to disk.
    left, top, right, bottom = bounds
    x = left + (right - left) // 2
    y = top + (bottom - top) * 2 // 3
    pixel = C.windll.gdi32.GetPixel
    pixel.argtypes = (W.HDC, C.c_int, C.c_int)
    pixel.restype = W.COLORREF
    user.GetDC.restype = W.HDC
    dc = user.GetDC(None)
    if not dc:
        raise RuntimeError('Cannot read desktop pixels')
    try:
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            color = pixel(dc, x, y)
            sample = tuple((color >> shift) & 255 for shift in (0, 8, 16))
            if color != 0xffffffff and all(abs(a - b) <= 8 for a, b in zip(sample, rgb)):
                return
            time.sleep(0.05)
        raise RuntimeError(f'Did not see expected frame color {rgb}')
    finally:
        user.ReleaseDC(None, W.HDC(dc))


def exercise(child, conn, stream, skip_pixels):
    user = C.windll.user32
    # Compare native monitor bounds and window bounds in the same DPI space.
    user.SetThreadDpiAwarenessContext(W.HANDLE(-4))
    user.GetWindowThreadProcessId.argtypes = (W.HWND, W.LPDWORD)
    user.GetClassNameW.argtypes = (W.HWND, W.LPWSTR, C.c_int)
    user.MonitorFromWindow.argtypes = (W.HWND, W.DWORD)
    user.MonitorFromWindow.restype = W.HMONITOR
    user.GetForegroundWindow.restype = W.HWND
    user.IsWindowVisible.argtypes = (W.HWND,)
    user.GetWindowRect.argtypes = (W.HWND, W.LPRECT)
    hwnd = runner_window(user, child.pid)
    if user.IsWindowVisible(hwnd):
        raise RuntimeError('Audience was visible before placement')
    if user.GetForegroundWindow() == hwnd:
        raise RuntimeError('Hidden audience took focus before placement')
    monitors = monitor_bounds(user)
    source = user.MonitorFromWindow(hwnd, 2)  # MONITOR_DEFAULTTONEAREST
    target = next((m for m in monitors if m != source), source)
    placement = {'external': target != source}
    if target != source:
        placement.update(presenterDisplay=str(source), targetDisplay=str(target))

    audience = Audience(conn, stream)
    audience.send_deck()
    if source == target:
        # A disconnected projector must never send the audience to the
        # presenter's monitor. Exercise that refusal before our local cover.
        audience.call(0, 'w', 'coverScreen', {'external': True},
                      expect_error='no other display available')
        if user.IsWindowVisible(hwnd):
            raise RuntimeError('Missing projector revealed the audience window')
    audience.call(1, 'w', 'coverScreen', placement)
    rect = W.RECT()
    if (not user.IsWindowVisible(hwnd) or user.MonitorFromWindow(hwnd, 0) != target
            or not user.GetWindowRect(hwnd, C.byref(rect))
            or (rect.left, rect.top, rect.right, rect.bottom) != monitors[target]):
        raise RuntimeError('Runner does not visibly cover the requested monitor')
    if user.GetForegroundWindow() == hwnd:
        raise RuntimeError('Audience took focus during placement')

    background = (0x30, 0x80, 0xc0)
    if not skip_pixels:
        check_pixels(user, monitors[target], background)
    for seq, (blank, color) in enumerate([(1, (0, 0, 0)), (2, (255, 255, 255)), (0, background)], 2):
        audience.call(seq, 'a', 'update', {'seq': seq, 'index': 1, 'blank': blank})
        if not skip_pixels:
            check_pixels(user, monitors[target], color)
    audience.call(5, 'w', 'hide', {})
    if user.IsWindowVisible(hwnd):
        raise RuntimeError('Runner remained visible after hide')
    audience.call(6, 'w', 'show', {})
    if not user.IsWindowVisible(hwnd):
        raise RuntimeError('Runner remained hidden after show')
    if user.GetForegroundWindow() == hwnd:
        raise RuntimeError('Audience took focus during show')
    audience.call(7, 'w', 'close', {})
    try:
        code = child.wait(timeout=5)
    except subprocess.TimeoutExpired:
        raise RuntimeError('Audience did not exit after close') from None
    if code != 0:
        raise RuntimeError(f'Audience exited with status {code}')
    print(f'Windows audience passed. Monitors={len(monitors)}, distinct target={source != target}, '
          f'pixels={"skipped" if skip_pixels else "verified"}')


def check_display_loss(child, conn, stream, skip_pixels):
    # Simulate the notification on our own window with one screen left.
    # This never changes the runner's desktop configuration.
    user = C.windll.user32
    hwnd = runner_window(user, child.pid)
    audience = Audience(conn, stream)
    audience.send_deck()
    audience.call(1, 'w', 'coverScreen', {'external': False})
    user.PostMessageW.argtypes = (W.HWND, W.UINT, W.WPARAM, W.LPARAM)
    if not user.PostMessageW(hwnd, 0x007e, 0, 0):  # WM_DISPLAYCHANGE
        raise RuntimeError('Could not send display-change notification')
    if child.wait(timeout=5) != 0:
        raise RuntimeError('Audience did not exit cleanly after losing the display')
    print('Windows audience released the last remaining screen')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('executable', type=Path)
    parser.add_argument('--skip-pixels', action='store_true',
                        help='Only check HWND, placement, protocol and exit on unattended runners')
    options = parser.parse_args()
    if sys.platform != 'win32':
        parser.error('This probe requires Windows')
    probe(options.executable, exercise, options.skip_pixels)
    if C.windll.user32.GetSystemMetrics(80) == 1:  # SM_CMONITORS
        probe(options.executable, check_display_loss, True)


if __name__ == '__main__':
    main()
