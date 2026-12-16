#!/usr/bin/env python3
"""Test the macOS audience helper on an unlocked desktop, with one or more screens.

Run python3 scripts/macos_audience_probe.py /path/to/OciDeck.app.
Only the probe may cover its own display after testing single-screen refusal.
"""

import argparse
from functools import partial
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import time

from audience_probe import Audience, probe


def exercise(observer, child, conn, stream, skip_pixels):
    audience = Audience(conn, stream)

    def check_window(target=None, rgb=None):
        deadline = time.monotonic() + 5
        command = [observer, str(child.pid)]
        if rgb and not skip_pixels:
            command.append('--pixels')
        while time.monotonic() < deadline:
            if child.poll() is not None:
                raise RuntimeError('Audience terminated before close')
            state = json.loads(subprocess.check_output(command, timeout=5))
            if target is None and not state['visible']:
                return state['screens']
            if target is not None and state.get('covered') == target:
                sample = state.get('rgb', [])
                if skip_pixels or (len(sample) == 3 and
                                   all(abs(a - b) <= 8 for a, b in zip(sample, rgb))):
                    return
            time.sleep(0.05)
        raise RuntimeError(f'Expected display={target}, RGB={rgb}, observed {state}')

    screens = check_window()
    if not screens:
        raise RuntimeError('No display available')
    audience.send_deck()
    if len(screens) == 1:
        audience.call(1, 'w', 'coverScreen', {'external': True},
                      expect_error='no other display available')
        check_window()
        target = screens[0]
        placement = {'external': False}
    else:
        target = screens[1]
        placement = {'external': True, 'presenterDisplay': str(screens[0]),
                     'targetDisplay': str(target)}
    background = (0x30, 0x80, 0xc0)
    audience.call(2, 'w', 'coverScreen', placement)
    check_window(target, background)
    for seq, (blank, color) in enumerate([(1, (0, 0, 0)), (2, (255, 255, 255)), (0, background)], 3):
        audience.call(seq, 'a', 'update', {'seq': seq, 'index': 1, 'blank': blank})
        check_window(target, color)
    audience.call(6, 'w', 'hide', {})
    check_window()
    audience.call(7, 'w', 'coverScreen', placement)
    check_window(target, background)
    audience.call(8, 'w', 'close', {})
    try:
        code = child.wait(timeout=5)
    except subprocess.TimeoutExpired:
        raise RuntimeError('Audience did not exit after close') from None
    if code != 0:
        raise RuntimeError(f'Audience exited with status {code}')
    print(f'macOS audience passed. Displays={len(screens)}, distinct target={len(screens) > 1}, '
          f'pixels={"skipped" if skip_pixels else "verified"}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app', type=Path)
    parser.add_argument('--skip-pixels', action='store_true',
                        help='Only verify protocol, window geometry and lifecycle without Screen Recording access')
    options = parser.parse_args()
    contents = options.app / 'Contents'
    info = plistlib.loads((contents / 'Info.plist').read_bytes())
    with tempfile.TemporaryDirectory() as home:
        for name in ('Caches', 'Application Support', 'Preferences'):
            (Path(home) / 'Library' / name).mkdir(parents=True)
        observer = Path(home) / 'observer'
        source = Path(__file__).with_name('macos_audience_window.swift')
        subprocess.run(['swiftc', source, '-o', observer], check=True)
        probe(contents / 'MacOS' / info['CFBundleExecutable'], partial(exercise, observer),
              options.skip_pixels, env={**os.environ, 'HOME': home, 'CFFIXED_USER_HOME': home})


if __name__ == '__main__':
    main()
