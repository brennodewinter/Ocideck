#!/usr/bin/env python3
"""Drive the real desktop app under X11 or a private, two-output Wayland session."""

import argparse
import csv
import ctypes as C
from dataclasses import asdict, dataclass
import io
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import tempfile
import time

from PIL import Image, ImageChops, ImageFilter, ImageGrab, ImageOps, ImageStat

from linux_startup_log import startup_frame
from linux_wayland_log import close_events, cursor_state


@dataclass(frozen=True)
class Rect:
    x: int
    y: int
    width: int
    height: int

    @property
    def bounds(self):
        return self.x, self.y, self.x + self.width, self.y + self.height


def run(*argv, data=None):
    return subprocess.run(argv, input=data, capture_output=True, check=True,
                          timeout=10).stdout


def wait_for(label, action, process, seconds=40):
    # Onder runnerbelasting vielen dezelfde Wayland-proeven om op 20 s wachten,
    # terwijl een rustige run groen bleef (#3738).
    deadline = time.monotonic() + seconds
    last = None
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError(f'{label}: process exited with status {process.returncode}')
        try:
            result = action()
            if result:
                return result
        except (FileNotFoundError, subprocess.CalledProcessError) as error:
            last = error
        time.sleep(0.25)
    raise RuntimeError(f'Timed out waiting for {label}: {last}')


def stop(process):
    if process is None or process.poll() is not None:
        return
    process.terminate()
    try:
        process.wait(timeout=3)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()


class X11:
    def __init__(self, evidence):
        self.manager = subprocess.Popen(['openbox', '--sm-disable'],
                                        stdout=evidence, stderr=subprocess.STDOUT)
        try:
            wait_for('Openbox to manage the X11 display', lambda: re.search(
                rb'window id # 0x[1-9a-f][0-9a-f]*',
                run('xprop', '-root', '_NET_SUPPORTING_WM_CHECK')), self.manager)
        except (RuntimeError, subprocess.TimeoutExpired):
            stop(self.manager)
            raise

    def window(self, pid):
        ids = run('xdotool', 'search', '--onlyvisible', '--pid', str(pid)).split()
        for window in ids:
            window = window.decode()
            info = run('xwininfo', '-id', window).decode()
            fields = [re.search(rf'{key}:\s*(-?\d+)', info)
                      for key in ('Absolute upper-left X', 'Absolute upper-left Y', 'Width', 'Height')]
            if all(fields):
                rect = Rect(*(int(field[1]) for field in fields))
                if rect.width >= 950 and rect.height >= 560:
                    return window, rect
        return None

    def resize(self, window, size):
        run('xdotool', 'windowsize', window, *map(str, size))

    @staticmethod
    def capture(rect):
        return ImageGrab.grab(bbox=rect.bounds).convert('RGB')

    @staticmethod
    def motion(x, y):
        run('xdotool', 'mousemove', str(x), str(y))

    @staticmethod
    def click():
        run('xdotool', 'click', '1')

    @staticmethod
    def cursor():
        class CursorImage(C.Structure):
            _fields_ = [('x', C.c_short), ('y', C.c_short), ('width', C.c_ushort),
                        ('height', C.c_ushort), ('xhot', C.c_ushort), ('yhot', C.c_ushort),
                        ('serial', C.c_ulong), ('pixels', C.POINTER(C.c_ulong))]

        xlib = C.CDLL('libX11.so.6')
        xfixes = C.CDLL('libXfixes.so.3')
        xlib.XOpenDisplay.argtypes = [C.c_char_p]
        xlib.XOpenDisplay.restype = C.c_void_p
        xlib.XCloseDisplay.argtypes = [C.c_void_p]
        xlib.XFree.argtypes = [C.c_void_p]
        xfixes.XFixesGetCursorImage.argtypes = [C.c_void_p]
        xfixes.XFixesGetCursorImage.restype = C.POINTER(CursorImage)
        display = xlib.XOpenDisplay(None)
        if not display:
            raise RuntimeError('Could not inspect the visible X11 cursor')
        cursor = xfixes.XFixesGetCursorImage(display)
        try:
            if not cursor:
                raise RuntimeError('XFixes did not return a cursor')
            image = cursor.contents
            return image.width, image.height, tuple(image.pixels[:image.width * image.height])
        finally:
            if cursor:
                xlib.XFree(cursor)
            xlib.XCloseDisplay(display)


class Wayland:
    outputs = ('HEADLESS-1', 'HEADLESS-2')

    @staticmethod
    def sway_config(xwayland):
        # The assigned run isolates rendering and reuse from placement. Both
        # automatic runs leave the choice of audience output to OciDeck.
        audience_assignment = (
            'assign [window_role="^ocideck-audience$"] output HEADLESS-2\n'
            if xwayland == 'assigned' else ''
        )
        return (
            'output HEADLESS-1 mode --custom 1600x1000 position 0 0 scale 1\n'
            'output HEADLESS-2 mode --custom 2880x1800 position 1600 0 scale 2\n'
            'default_border none\nworkspace 1 output HEADLESS-1\nworkspace 2 output HEADLESS-2\n'
            f'seat seat0 fallback true\nxwayland {"enable" if xwayland else "disable"}\n'
            + audience_assignment
        )

    def __init__(self, profile, evidence, trace, *, xwayland=None):
        self.trace = trace
        self.xwayland = xwayland
        self.presenter_workspace = '2' if xwayland == 'swapped' else '1'
        runtime = Path(os.environ['XDG_RUNTIME_DIR'])
        config = profile / 'sway.conf'
        config.write_text(self.sway_config(xwayland))
        env = dict(os.environ, WLR_BACKENDS='headless', WLR_HEADLESS_OUTPUTS='2',
                   WLR_RENDERER='pixman', WLR_LIBINPUT_NO_DEVICES='1')
        self.manager = subprocess.Popen(['sway', '-c', str(config)], env=env,
                                        stdout=evidence, stderr=subprocess.STDOUT)
        try:
            socket = wait_for('Sway IPC socket', lambda: next(runtime.glob('sway-ipc.*.sock'), None),
                              self.manager)
            display = wait_for('Wayland display', lambda: next(
                (entry for entry in runtime.glob('wayland-*') if entry.is_socket()), None
            ), self.manager)
            os.environ.update(SWAYSOCK=str(socket), WAYLAND_DISPLAY=display.name, GDK_BACKEND='wayland')

            def outputs_ready():
                outputs = {item['name']: item for item in self.msg('-t', 'get_outputs')}
                for name, scale, size in zip(self.outputs, (1, 2), ((1600, 1000), (1440, 900))):
                    output = outputs.get(name)
                    if not output or output['scale'] != scale:
                        return False
                    if (output['rect']['width'], output['rect']['height']) != size:
                        return False
                return True

            wait_for('Sway outputs at the requested sizes and scales', outputs_ready, self.manager)
            # Keep the physical layout fixed. The rest of the probe expects
            # outputs in presenter, audience order.
            if xwayland == 'swapped':
                self.outputs = self.outputs[::-1]
            self.msg('workspace', self.presenter_workspace)
            if xwayland:
                marker = profile / 'xwayland-display'
                command = f'printf "%s" "$DISPLAY" > {shlex.quote(str(marker))}'
                self.msg('exec', shlex.join(['sh', '-c', command]))
                display = wait_for('private XWayland display', marker.read_text, self.manager)
                os.environ.update(GDK_BACKEND='x11', DISPLAY=display.strip())
            self.pointer = subprocess.Popen([os.environ['OCIDECK_WAYLAND_POINTER']],
                                            stdout=evidence, stderr=subprocess.STDOUT)
            try:
                wait_for('virtual Wayland pointer', self.pointer_attached, self.pointer)
            except BaseException:
                stop(self.pointer)
                raise
        except BaseException:
            stop(self.manager)
            raise

    def pointer_attached(self):
        return any(seat.get('capabilities', 0) & 1 for seat in self.msg('-t', 'get_seats'))

    @staticmethod
    def msg(*command):
        return json.loads(run('swaymsg', '-r', *command))

    def window(self, pid):
        def visit(node, output=None):
            if node['type'] == 'output':
                output = node['name']
            app_window = (node.get('window') if self.xwayland
                          else node.get('app_id') == 'com.dewinter.ocideck')
            if node.get('pid') == pid and app_window:
                return node['id'], Rect(**node['rect']), output
            for child in node.get('nodes', []) + node.get('floating_nodes', []):
                result = visit(child, output)
                if result:
                    return result
            return None
        return visit(self.msg('-t', 'get_tree'))

    def resize(self, window, output):
        self.msg(f'[con_id={window}]', 'move', 'container', 'to', 'output', output)
        self.msg(f'[con_id={window}]', 'focus')

    def windows(self, pid):
        def visit(node, output=None):
            if node['type'] == 'output':
                output = node['name']
            # On failure include X11 windows whose PID could not be resolved
            # by Sway. Only the probe's private compositor is queried.
            matches = node.get('window') if pid is None else node.get('pid') == pid
            if matches and output in self.outputs:
                yield {'id': node['id'], 'output': output, 'rect': node['rect'],
                       'fullscreen': node.get('fullscreen_mode', 0),
                       'pid': node.get('pid'), 'visible': node.get('visible'),
                       'window_role': (node.get('window_properties') or {}).get('window_role'),
                       'xid': node.get('window')}
            for child in node.get('nodes', []) + node.get('floating_nodes', []):
                yield from visit(child, output)
        return list(visit(self.msg('-t', 'get_tree')))

    def disconnect_audience(self, app, main):
        presenter, audience = self.outputs
        replies = self.msg('output', audience, 'disable')
        if not replies or not all(reply.get('success') for reply in replies):
            raise RuntimeError(f'Sway could not disable the audience output: {replies}')

        def presenter_only():
            active = [o['name'] for o in self.msg('-t', 'get_outputs') if o['active']]
            if active != [presenter]:
                return None
            windows = self.windows(app.pid)
            if (len(windows) == 1 and windows[0]['id'] == main and
                    windows[0]['output'] == presenter):
                return windows
            return None

        # Wait for the app to hide the displaced window before pressing
        # Escape. Otherwise simply ending the presentation could mask it.
        return wait_for('only the presenter after disconnect', presenter_only, app)

    @staticmethod
    def capture(rect):
        geometry = f'{rect.x},{rect.y} {rect.width}x{rect.height}'
        return Image.open(io.BytesIO(run('grim', '-g', geometry, '-s', '1', '-'))).convert('RGB')

    def motion(self, x, y):
        self.msg('seat', 'seat0', 'cursor', 'set', str(x), str(y))

    def click(self):
        self.msg('seat', 'seat0', 'cursor', 'press', 'button1')
        self.msg('seat', 'seat0', 'cursor', 'release', 'button1')

    def cursor(self):
        # Screencopy need not composite the cursor on a headless output.
        with self.trace.open() as stream:
            return cursor_state(stream)


def recognized(image, scale=1, faint=False):
    data = io.BytesIO()
    text_image = image.convert('L')
    if faint:
        text_image = text_image.point(lambda value: 255 if value >= 218 else 0)
    else:
        text_image = ImageOps.autocontrast(text_image)
    if scale > 1:
        text_image = text_image.resize((image.width * scale, image.height * scale), Image.Resampling.LANCZOS)
    text_image.save(data, 'PNG')
    table = run('tesseract', 'stdin', 'stdout', '--psm', '11', 'tsv', data=data.getvalue()).decode()
    rows = list(csv.DictReader(io.StringIO(table), delimiter='\t'))
    if scale > 1:
        for row in rows:
            for field in ('left', 'top', 'width', 'height'):
                row[field] = str(int(row[field]) // scale)
    return rows


def settings_button(image):
    footer = image.crop((0, image.height - 100, image.width, image.height))
    for row in recognized(footer):
        if row['text'].strip().lower() in ('settings', 'instellingen'):
            return (
                int(row['left']) + int(row['width']) // 2,
                image.height - 100 + int(row['top']) + int(row['height']) // 2,
            )
    return None


def settings_search(image):
    left = image.width // 2
    header = image.crop((left, 0, 9 * image.width // 10, image.height // 3))
    rows = recognized(header, scale=3, faint=True)
    starts = {(row['block_num'], row['par_num'], row['line_num'])
              for row in rows if row['text'].lower() in ('search', 'zoek')}
    for row in rows:
        line = row['block_num'], row['par_num'], row['line_num']
        if line in starts and row['text'].lower() in ('setting', 'instelling'):
            return (left + int(row['left']) + int(row['width']) // 2,
                    int(row['top']) + int(row['height']) // 2)
    return None


def capture_window(driver, locate):
    rect = locate()
    if rect is None:
        return None
    image = driver.capture(rect)
    if locate() != rect:
        return None
    return rect, image


def check_content(driver, locate, evidence, label):
    # The window manager may move the window after reporting the new size.
    # Read its position around each capture so a crop never uses stale bounds.
    deadline = time.monotonic() + 12
    reason = 'Window geometry did not settle during capture'
    last_rect = None
    while time.monotonic() < deadline:
        captured = capture_window(driver, locate)
        if captured is None:
            time.sleep(0.35)
            continue
        rect, image = captured
        last_rect = rect
        image.save(evidence / f'{label}.png')
        width, height = image.size
        probes = (
            (width - 48, height // 2, width - 28, height // 2 + 20),
            (width // 2, height - 48, width // 2 + 20, height - 28),
        )
        if all(ImageStat.Stat(image.crop(area).convert('L')).median[0] >= 50 for area in probes):
            reason = 'Settings is not visible in the Flutter footer'
            button = settings_button(image)
            if button:
                return rect, (rect.x + button[0], rect.y + button[1])
        else:
            reason = 'Flutter content stops before a window edge'
        time.sleep(0.35)
    raise RuntimeError(f'{label}: {reason} (last captured bounds: {last_rect})')


def presentation_deck(profile):
    fixture = profile / 'dualprobe.md'
    fixture.write_text('---\nmarp: true\ntitle: Dualprobe\n---\n\n'
                       '# Dualprobe\n\n- Presenter and audience\n\n---\n\n'
                       '# Freshprobe\n\n- Second slide\n')
    return fixture


def xwayland_failure(driver, pid, evidence, error):
    # Do not let a failed IPC query or a missing output conceal the original
    # failure. Capture each output by name even if no window passed the filter.
    report = {'error': str(error), 'pid': pid}
    try:
        shm = os.statvfs('/dev/shm')
        report['shm_bytes'] = {'available': shm.f_bavail * shm.f_frsize,
                               'total': shm.f_blocks * shm.f_frsize}
    except OSError as exc:
        report['shm_error'] = str(exc)
    for key, query in [('windows', lambda: driver.windows(None)),
                       ('outputs', lambda: driver.msg('-t', 'get_outputs'))]:
        try:
            report[key] = query()
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
            report[key + '_error'] = str(exc)
    for output in driver.outputs:
        try:
            image = run('grim', '-o', output, '-s', '1', '-')
            (evidence / f'xwayland-failure-{output}.png').write_bytes(image)
        except (OSError, subprocess.SubprocessError) as exc:
            report[output + '_error'] = str(exc)
    try:
        (evidence / 'xwayland-failure.json').write_text(json.dumps(report, indent=2) + '\n')
    except OSError as exc:
        print(f'Failed to save XWayland failure details: {exc}')


def presentation_choices(rect, rows):
    # The explanation also mentions Doorgaan. Only the button sits beside
    # the HTML action or below it if the actions wrap onto separate lines.
    def positions(name):
        for row in rows:
            if name in re.findall(r'[a-z0-9]+', row['text'].casefold()):
                yield (rect.x + int(row['left']) + int(row['width']) // 2,
                       rect.y + int(row['top']) + int(row['height']) // 2)

    for html in positions('offline'):
        for proceed in positions('doorgaan'):
            if proceed[1] >= html[1] - 8:
                return html, proceed
    return None


def presentation_buttons(rect, frame):
    words = recognized(frame)
    buttons = presentation_choices(rect, words)
    if buttons:
        return buttons
    # Tesseract can read the explanation but miss the light text on the
    # filled action. Subtract the local background to isolate light strokes.
    gray = frame.convert('L')
    background = gray.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))
    light_text = ImageOps.invert(ImageChops.subtract(gray, background))
    return presentation_choices(rect, words + recognized(light_text))


def exercise_presentation(driver, app, evidence):
    xwayland = driver.xwayland
    rows = []
    report = evidence / 'presentation-displays.json'

    def note(step, windows):
        outputs = [
            {key: output[key] for key in ('name', 'scale', 'rect', 'current_mode')}
            for output in driver.msg('-t', 'get_outputs') if output['active']
        ]
        rows.append({'step': step, 'windows': windows, 'outputs': outputs})
        report.write_text(json.dumps(rows, indent=2) + '\n')

    def text_position(rect, name, min_height=0):
        frame = driver.capture(rect)
        frame.save(evidence / 'presentation-latest.png')
        # Tesseract keeps punctuation on words such as the command hint
        # 'commando…' and the opened tab's 'dualprobe.md' label.
        for row in recognized(frame):
            if (int(row['height']) >= min_height and
                    name in re.findall(r'[a-z0-9]+', row['text'].casefold())):
                return (rect.x + int(row['left']) + int(row['width']) // 2,
                        rect.y + int(row['top']) + int(row['height']) // 2)
        return None

    def open_deck():
        state = driver.window(app.pid)
        # The title appears in both the slide and the editor. This label is editor-only.
        if state and state[2] == driver.outputs[0] and text_position(state[1], 'opsommingsteken'):
            return state
        return None

    main, rect, _ = wait_for(f'opened deck on {driver.outputs[0]}', open_deck, app, seconds=60)
    if xwayland:
        editor = driver.windows(app.pid)
        note('xwayland-editor', editor)

    def focus_presenter(workspace=None):
        if xwayland:
            driver.msg('workspace', workspace or driver.presenter_workspace)
        replies = driver.msg(f'[con_id={main}]', 'focus')
        if not replies or not all(reply.get('success') for reply in replies):
            raise RuntimeError(f'Sway could not focus the presenter: {replies}')

    def press_keys(*keys):
        # GTK must bind the new keyboard before the first event and retain it
        # through release. Each wtype process creates a keyboard on this seat.
        run('wtype', '-s', '700', *keys, '-s', '350')

    def start(choice):
        focus_presenter()
        # Keep the pointer from obscuring the command label in the OCR image.
        driver.motion(rect.x + 25, rect.y + 80)
        press_keys('-M', 'ctrl', '-k', 'k', '-m', 'ctrl')
        wait_for('command palette', lambda: text_position(rect, 'commando'), app)
        command = wait_for('Presenteren command',
                           lambda: text_position(rect, 'presenteren'), app)
        driver.motion(*command)
        driver.click()
        driver.motion(rect.x + 25, rect.y + 80)
        if xwayland:
            return

        def choices():
            frame = driver.capture(rect)
            frame.save(evidence / f'choices-{len(rows)}.png')
            return presentation_buttons(rect, frame)

        html, proceed = wait_for('offline HTML and Doorgaan buttons', choices, app)
        windows = driver.windows(app.pid)
        note('display-choice', windows)
        if len(windows) != 1 or windows[0]['id'] != main:
            raise RuntimeError(f'Expected only the main editor at the display choice: {windows}')
        driver.motion(*(html if choice == 'html' else proceed))
        driver.click()

    def current_window(*, fullscreen=False):
        windows = driver.windows(app.pid)
        if len(windows) != 1:
            return None
        window = windows[0]
        if (window['id'] != main or window['output'] != driver.outputs[0] or
                bool(window['fullscreen']) != fullscreen or Rect(**window['rect']) != rect):
            return None
        return windows

    def wait_for_placement(step, title):
        def single_audience():
            windows = current_window(fullscreen=xwayland == 'fallback')
            # Titles in the editor and underneath a modal are much smaller.
            if windows and text_position(rect, title, min_height=36):
                return windows
            return None

        windows = wait_for(f'{step}: slide painted in the original window', single_audience, app)
        note(step, windows)
        driver.capture(rect).save(evidence / f'{step}.png')

    def verify_editor(failure_step):
        try:
            def editor_ready():
                return open_deck() if current_window() else None

            wait_for('editor repaints in the original window', editor_ready, app)
        except RuntimeError:
            note(failure_step, driver.windows(app.pid))
            driver.capture(rect).save(evidence / f'{failure_step}.png')
            raise

    def close_toplevel(window_id):
        # Send the compositor's native close request and let the app handle it.
        replies = driver.msg(f'[con_id={window_id}]', 'kill')
        if not replies or not all(reply.get('success') for reply in replies):
            raise RuntimeError(f'Sway could not close window {window_id}: {replies}')

    def select_slide(title):
        # Restrict OCR to the slide thumbnails in the left editor pane.
        sidebar = Rect(rect.x, rect.y + 150, 320, 520)
        position = wait_for(f'{title} editor thumbnail',
                            lambda: text_position(sidebar, title), app)
        driver.motion(*position)
        driver.click()

    if xwayland:
        def audience_for(title=None, *, placed=True):
            for window in driver.windows(app.pid):
                if window['id'] == main or not window['xid']:
                    continue
                if placed and (window['output'] != driver.outputs[1] or not window['fullscreen']):
                    continue
                if title is None or text_position(Rect(**window['rect']), title, min_height=36):
                    return window
            return None

        def wait_for_slide(step, title):
            # GTK can return success before Sway has mapped the window.
            # Separate mapping, actual placement and painted slide evidence.
            wait_for(f'{step} audience mapped', lambda: audience_for(placed=False), app)
            note(f'{step}-xwayland-mapped', driver.windows(app.pid))
            wait_for(f'{step} audience fullscreen on {driver.outputs[1]}', audience_for, app)
            note(f'{step}-xwayland-fullscreen', driver.windows(app.pid))
            return wait_for(f'{step} audience slide pixels', lambda: audience_for(title), app)

        start('dual')
        if xwayland == 'fallback':
            wait_for('audience mapped on the wrong output',
                     lambda: (window := audience_for(placed=False)) and
                     window['output'] == driver.outputs[0], app)
            note('xwayland-misplaced', driver.windows(app.pid))
            wait_for_placement('xwayland-single', 'dualprobe')
            focus_presenter()
            press_keys('-k', 'Escape')
            verify_editor('xwayland-editor-missing-after-fallback')
            note('xwayland-editor-after-fallback', driver.windows(app.pid))
            driver.capture(rect).save(evidence / 'editor-after-fallback.png')
            return

        first = wait_for_slide('first', 'dualprobe')
        note('first-xwayland-audience', driver.windows(app.pid))
        driver.capture(Rect(**first['rect'])).save(evidence / 'audience-first.png')
        # A correct first slide can still disappear when the presenter
        # regains focus (#3688). Check both directions in the live session.
        for key, title in [('Right', 'freshprobe'), ('Left', 'dualprobe')]:
            focus_presenter()
            press_keys('-k', key)
            slide = wait_for(f'live audience after {key}', lambda: audience_for(title), app)
            if slide['xid'] != first['xid']:
                raise RuntimeError(f'Navigation with {key} replaced the audience window')
            note(f'live-{key}', driver.windows(app.pid))
            driver.capture(Rect(**slide['rect'])).save(evidence / f'audience-{key}.png')
        if xwayland == 'automatic':
            # Sway can assign new container IDs on remap. Follow the two
            # original X11 windows across both live display swaps (#3689).
            presenter_xid = next(w['xid'] for w in editor if w['id'] == main)

            def switched(outputs):
                windows = {w['xid']: w for w in driver.windows(app.pid)}
                presenter, audience = windows.get(presenter_xid), windows.get(first['xid'])
                if (presenter and audience and
                        (presenter['output'], audience['output']) == outputs and
                        all(w['fullscreen'] and w['visible'] for w in (presenter, audience)) and
                        text_position(Rect(**audience['rect']), 'dualprobe', min_height=36)):
                    return presenter, audience
                return None

            for step, workspace, targets in [('swap', '1', driver.outputs[::-1]),
                                             ('restore', '2', driver.outputs)]:
                focus_presenter(workspace)
                press_keys('-k', 's')
                presenter, slide = wait_for(f'live {step} to {targets}', lambda: switched(targets), app)
                main = presenter['id']
                note(f'live-{step}', [presenter, slide])
                driver.capture(Rect(**slide['rect'])).save(evidence / f'audience-{step}.png')
        close_toplevel(slide['id'])
        time.sleep(0.5)  # Let the X11 client handle the asynchronous close event.
        wait_for('audience survives a window-manager close request',
                 lambda: (window := audience_for('dualprobe')) and
                 window['xid'] == first['xid'], app)
        note('xwayland-audience-survived-close', driver.windows(app.pid))
        focus_presenter()
        press_keys('-k', 'Escape')
        verify_editor('xwayland-editor-after-parking')
        wait_for('audience is hidden', lambda: len(driver.windows(app.pid)) == 1, app)
        note('xwayland-parked', driver.windows(app.pid))
        select_slide('freshprobe')
        start('dual')
        second = wait_for_slide('fresh', 'freshprobe')
        if second['xid'] != first['xid']:
            raise RuntimeError('The second presentation created a new audience window')
        note('reused-xwayland-audience', driver.windows(app.pid))
        driver.capture(Rect(**second['rect'])).save(evidence / 'audience-reused.png')
        if xwayland != 'assigned':
            remaining = driver.disconnect_audience(app, main)
            note('xwayland-output-disabled', remaining)
            # Removing the left output can shift the surviving output's origin.
            rect = Rect(**remaining[0]['rect'])
            focus_presenter()
            press_keys('-k', 'Escape')
            verify_editor('xwayland-editor-missing-after-disconnect')
            note('xwayland-editor-after-disconnect', driver.windows(app.pid))
            driver.capture(rect).save(evidence / 'editor-after-disconnect.png')
        return

    start('html')
    driver.motion(rect.x + 25, rect.y + 80)
    wait_for('canonical export dialog shows multiple formats',
             lambda: text_position(rect, 'powerpoint'), app)
    driver.capture(rect).save(evidence / 'export-dialog.png')
    note('html-choice-opened-export-dialog', driver.windows(app.pid))
    close_export = wait_for('export Sluiten button',
                            lambda: text_position(rect, 'sluiten'), app)
    driver.motion(*close_export)
    driver.click()
    wait_for('canonical export dialog closed',
             lambda: not text_position(rect, 'powerpoint'), app)
    verify_editor('export-dialog-did-not-close')
    note('editor-after-export-dialog', driver.windows(app.pid))

    cycles = (('initial', 'dualprobe'), ('repeat', 'freshprobe'))
    for cycle, title in cycles:
        if cycle != 'initial':
            select_slide(title)
        start('single')
        wait_for_placement(f'{cycle}-presentation', title)
        focus_presenter()
        press_keys('-k', 'Escape')
        verify_editor(f'{cycle}-editor-failed')
        note(f'{cycle}-editor', driver.windows(app.pid))
        driver.capture(rect).save(evidence / f'{cycle}-editor.png')

    close_toplevel(main)
    try:
        exit_status = app.wait(timeout=20)
    except subprocess.TimeoutExpired as error:
        driver.capture(rect).save(evidence / 'application-quit-failed.png')
        raise RuntimeError('Main window close did not quit the application') from error
    if exit_status != 0:
        raise RuntimeError(f'The application quit with status {exit_status}')
    note('application-quit-normally', driver.windows(app.pid))
    app_log = (evidence / 'app.log').read_text(errors='replace')
    fence_warnings = app_log.count('Failed to create fence')
    shell_closes = close_events(app_log)
    (evidence / 'presentation-completion.json').write_text(json.dumps({
        'exit_status': exit_status,
        'egl_fence_warnings': fence_warnings,
        'xdg_toplevel_close_events': shell_closes,
    }, indent=2) + '\n')
    if shell_closes != 1:
        raise RuntimeError(f'Expected a single Wayland close event, saw {shell_closes}')
    if fence_warnings:
        raise RuntimeError(f'The application emitted {fence_warnings} EGL fence warnings')


def exercise(args, profile):
    args.evidence.mkdir(parents=True, exist_ok=True)
    data = profile / 'data' / 'com.dewinter.ocideck'
    data.mkdir(parents=True)
    preferences = {'flutter.app_consent_accepted': True}
    presentation = args.wayland_presentation_fallback or args.xwayland_audience
    if presentation:
        preferences['flutter.languageCode'] = 'nl'
    (data / 'shared_preferences.json').write_text(json.dumps(preferences))
    runtime = profile / 'runtime'
    runtime.mkdir(mode=0o700)
    (profile / 'cache').mkdir(mode=0o700)
    os.environ.update(HOME=str(profile), XDG_DATA_HOME=str(profile / 'data'),
                      XDG_CONFIG_HOME=str(profile / 'config'), XDG_CACHE_HOME=str(profile / 'cache'),
                      XDG_RUNTIME_DIR=str(runtime), LANG='C.UTF-8', LC_ALL='C.UTF-8',
                      LIBGL_ALWAYS_SOFTWARE='1', OMP_THREAD_LIMIT='1',
                      XCURSOR_THEME='Adwaita', XCURSOR_SIZE='24')
    x11_display = os.environ.get('DISPLAY')
    os.environ['XDG_SESSION_TYPE'] = args.backend
    for key in ('DISPLAY', 'WAYLAND_DISPLAY', 'SWAYSOCK'):
        os.environ.pop(key, None)
    # dbus-run-session starts before the app profile exists. Give activated
    # services the same private home and runtime directory as OciDeck.
    run('dbus-update-activation-environment', 'HOME', 'XDG_DATA_HOME',
        'XDG_CONFIG_HOME', 'XDG_CACHE_HOME', 'XDG_RUNTIME_DIR')
    run('gdbus', 'call', '--session', '--timeout', '5', '--dest', 'org.freedesktop.secrets',
        '--object-path', '/org/freedesktop/secrets', '--method', 'org.freedesktop.DBus.Peer.Ping')
    native_log = args.evidence / 'app.log'
    with (args.evidence / 'compositor.log').open('w') as compositor, native_log.open('w') as app_log:
        if args.backend == 'x11':
            if not x11_display:
                raise RuntimeError('X11 probe requires its private Xvfb display')
            os.environ.update(DISPLAY=x11_display, GDK_BACKEND='x11')
            driver = X11(compositor)
        else:
            driver = Wayland(profile, compositor, native_log, xwayland=args.xwayland_audience)
        app = None
        try:
            session = {
                'backend': 'xwayland' if args.xwayland_audience else args.backend,
                'compositor': 'sway-headless' if args.backend == 'wayland' else 'openbox-xvfb',
                'source_commit': os.environ.get('OCIDECK_PROBE_SOURCE_COMMIT'),
                'executable_sha256': hashlib.sha256(args.executable.read_bytes()).hexdigest(),
                'gdk_backend': os.environ['GDK_BACKEND'],
                'display': os.environ.get('DISPLAY'),
                'wayland_display': os.environ.get('WAYLAND_DISPLAY'),
            }
            app_env = dict(os.environ)
            if args.xwayland_audience in ('assigned', 'fallback'):
                # Isolate the role assignment from automatic recovery. The
                # probe retains its own connection to the compositor.
                app_env.pop('SWAYSOCK')
            if args.xwayland_audience:
                session.update(xwayland_mode=args.xwayland_audience,
                               app_swaysock='SWAYSOCK' in app_env,
                               presenter_output=driver.outputs[0], audience_output=driver.outputs[1])
            (args.evidence / 'session.json').write_text(json.dumps(session, indent=2) + '\n')
            if args.backend == 'wayland':
                app_env['WAYLAND_DEBUG'] = 'client'
            launch_args = [args.executable]
            if presentation:
                launch_args.append(presentation_deck(profile))
            app = subprocess.Popen(launch_args, env=app_env, stdout=app_log,
                                   stderr=subprocess.STDOUT)
            log = data / 'logs' / 'ocideck.log'
            # Allow GTK and the software renderer to initialize on a busy runner.
            launch_timeout = 90
            wait_for('first rasterized frame', lambda: startup_frame(log, native_log), app,
                seconds=launch_timeout)
            time.sleep(3)
            if app.poll() is not None or not startup_frame(log, native_log):
                raise RuntimeError('OciDeck did not stay running after its first frame')
            session.update(first_frame=True, stayed_running=True)
            (args.evidence / 'session.json').write_text(json.dumps(session, indent=2) + '\n')
            if presentation:
                try:
                    exercise_presentation(driver, app, args.evidence)
                    startup_frame(log, native_log,
                                  expect_misplacement=args.xwayland_audience == 'fallback')
                except Exception as error:
                    if args.xwayland_audience:
                        xwayland_failure(driver, app.pid, args.evidence, error)
                    raise
                return
            try:
                window = wait_for('visible native window', lambda: driver.window(app.pid), app,
                                  seconds=launch_timeout)
            except RuntimeError:
                if args.backend == 'x11':
                    with (args.evidence / 'x11-window-tree.log').open('w') as tree:
                        subprocess.run(['timeout', '5s', 'xwininfo', '-root', '-tree'],
                                       stdout=tree, stderr=subprocess.STDOUT, check=False)
                raise
            if args.backend == 'x11':
                # The second launcher must restore the existing editor.
                run('xdotool', 'windowminimize', '--sync', window[0])
                subprocess.run(launch_args, env=app_env, stdout=app_log,
                               stderr=subprocess.STDOUT, check=True, timeout=30)
                wait_for('the original window after a second launch',
                         lambda: run('xdotool', 'getactivewindow').decode().strip() == window[0],
                         app)
                startup_frame(log, native_log)
                session['activated_by_second_launch'] = True
                # Skipping the Linux window_manager handle must not drop the
                # 1000x650 minimum that configureNativeWindow used to apply.
                driver.resize(window[0], (800, 500))

                def minimum_size_preserved():
                    state = driver.window(app.pid)
                    if not state:
                        return None
                    rect = state[1]
                    return rect if rect.width >= 1000 and rect.height >= 650 else None

                minimum = wait_for('GTK minimum window size 1000x650',
                                   minimum_size_preserved, app)
                session['minimum_window_size'] = {
                    'width': minimum.width, 'height': minimum.height,
                }
                (args.evidence / 'session.json').write_text(json.dumps(session, indent=2) + '\n')
                # Leave room for the wide test size on the private Xvfb screen.
                run('xdotool', 'windowmove', window[0], '32', '32')
            sizes = ((1060, 700), (1420, 900), (1060, 700))
            targets = sizes if args.backend == 'x11' else ('HEADLESS-1', 'HEADLESS-2', 'HEADLESS-1')
            results = []
            for index, target in enumerate(targets):
                driver.resize(window[0], target)

                def configured():
                    state = driver.window(app.pid)
                    if not state:
                        return None
                    rect = state[1]
                    if args.backend == 'x11':
                        return rect if (rect.width, rect.height) == target else None
                    expected = (1600, 1000) if target == 'HEADLESS-1' else (1440, 900)
                    if state[2] == target and (rect.width, rect.height) == expected:
                        return rect
                    return None

                startup_frame(log, native_log)
                wait_for(f'logical geometry {target}', configured, app)
                time.sleep(0.75)
                rect, point = check_content(driver, configured, args.evidence, f'window-{index}')
                results.append({'target': target, 'scale': (2 if target == 'HEADLESS-2' else 1), **asdict(rect)})
                print(f'{args.backend} {target}: {rect.width}x{rect.height} with visible Flutter content', flush=True)
                if index != 1:
                    continue
                print(f'{args.backend}: clicking Settings at {point}', flush=True)
                driver.motion(*point)
                time.sleep(0.2)
                driver.click()

                def search_after_click():
                    captured = capture_window(driver, configured)
                    if captured is None:
                        return None
                    current, image = captured
                    image.save(args.evidence / 'settings-after-click.png')
                    search = settings_search(image)
                    if search:
                        return current.x + search[0], current.y + search[1]
                    return None

                search_point = wait_for('Settings search after a native mouse click',
                                        search_after_click, app)
                empty = search_point[0], search_point[1] - 35
                driver.motion(*empty)
                time.sleep(0.30)
                cursor_before = wait_for('initial native cursor', driver.cursor, app)
                driver.motion(*search_point)

                def cursor_changed():
                    observed = driver.cursor()
                    return observed is not None and observed != cursor_before

                cursor_after = wait_for('a changed native cursor over Settings search', cursor_changed, app)
                results[-1].update(cursor_changed=cursor_after, clicked=True)
                if args.backend == 'x11':
                    run('xdotool', 'key', 'Escape')
                else:
                    # Closing the popup by clicking outside keeps input native.
                    driver.motion(rect.x + 25, rect.y + 90)
                    driver.click()
                def welcome_again():
                    captured = capture_window(driver, configured)
                    if captured is None:
                        return None
                    _, image = captured
                    return settings_button(image) if not settings_search(image) else None

                wait_for('welcome screen after Settings closes', welcome_again, app)
            startup_frame(log, native_log)
            (args.evidence / 'result.json').write_text(json.dumps(results, indent=2) + '\n')
        finally:
            log = data / 'logs' / 'ocideck.log'
            if log.exists():
                (args.evidence / 'startup.log').write_bytes(log.read_bytes())
            stop(app)
            if args.backend == 'wayland':
                stop(driver.pointer)
            stop(driver.manager)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('backend', choices=('x11', 'wayland'))
    parser.add_argument('executable', type=lambda value: Path(value).resolve(strict=True))
    parser.add_argument('evidence', type=Path)
    presentation = parser.add_mutually_exclusive_group()
    presentation.add_argument('--wayland-presentation-fallback', action='store_true')
    presentation.add_argument('--xwayland-audience', action='store_const', const='assigned')
    presentation.add_argument('--xwayland-automatic', dest='xwayland_audience',
                              action='store_const', const='automatic')
    presentation.add_argument('--xwayland-swapped', dest='xwayland_audience',
                              action='store_const', const='swapped')
    presentation.add_argument('--xwayland-fallback', dest='xwayland_audience',
                              action='store_const', const='fallback')
    args = parser.parse_args()
    if (args.wayland_presentation_fallback or args.xwayland_audience) and args.backend != 'wayland':
        parser.error('presentation probes require the Wayland compositor')
    with tempfile.TemporaryDirectory(prefix='ocideck-window-') as workspace:
        exercise(args, Path(workspace))
