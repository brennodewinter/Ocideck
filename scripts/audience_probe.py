"""Presenter side of the loopback protocol for native audience probes."""

import json
from pathlib import Path
import secrets
import socket
import subprocess
import time


class Audience:
    def __init__(self, conn, stream):
        self.conn = conn
        self.stream = stream
        self.ready = False

    def send(self, frame):
        self.conn.sendall((json.dumps(frame) + '\n').encode())

    def send_deck(self):
        self.send({'env': {
            'markdown': '# A\n\n- One\n\n---\n\n# B\n\n- Two\n',
            'index': 0,
            'styleProfile': {key: '#3080C0' for key in
                             ('slideBackgroundColor', 'titleBackgroundColor', 'sectionBackgroundColor')},
        }})

    def call(self, seq, channel, method, args, *, expect_error=None):
        self.send({'id': seq, 'ch': channel, 'm': method, 'args': args})
        if method == 'close':
            # A native close may terminate the child before the reply. The
            # caller verifies exit while the connection is still open.
            return
        need_ready = method == 'coverScreen' and expect_error is None
        replied = False
        deadline = time.monotonic() + 10
        while not replied or (need_ready and not self.ready):
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise TimeoutError(f'Audience did not complete {method}')
            self.conn.settimeout(remaining)
            line = self.stream.readline()
            if not line:
                raise RuntimeError(f'Audience disconnected during {method}')
            frame = json.loads(line)
            if frame.get('ch') == 'p' and frame.get('m') == 'ready':
                self.send({'id': frame['id'], 'result': True})
                self.ready = True
                continue
            if 'ch' in frame or frame.get('id') != seq:
                raise RuntimeError(f'Unexpected audience message during {method}')
            if expect_error is not None:
                if expect_error not in frame.get('error', {}).get('message', ''):
                    raise RuntimeError(f'{method} did not report {expect_error}')
            elif 'result' not in frame:
                raise RuntimeError(f'{method} failed: {frame.get("error")}')
            replied = True


def probe(exe, exercise, skip_pixels, env=None):
    """Start the packaged child, verify its handshake and clean up on failure."""
    exe = Path(exe).resolve(strict=True)
    with socket.create_server(('127.0.0.1', 0)) as server:
        server.settimeout(15)
        token = secrets.token_hex(16)
        child = subprocess.Popen(
            [str(exe), 'multi_window', 'sock', str(server.getsockname()[1]), token],
            cwd=exe.parent, env=env, stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        try:
            conn, _ = server.accept()
            with conn, conn.makefile('rb') as stream:
                conn.settimeout(5)
                if json.loads(stream.readline()).get('hello') != token:
                    raise RuntimeError('Invalid audience handshake')
                exercise(child, conn, stream, skip_pixels)
        finally:
            if child.poll() is None:
                child.kill()
                child.wait()
