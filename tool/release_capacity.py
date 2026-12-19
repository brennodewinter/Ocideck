#!/usr/bin/env python3
"""Read-only release admission check and local four-plus-one Docker trial (#3697)."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
import select
import threading
from pathlib import Path
import subprocess
import time

from release_channel_controller import Forgejo
from release_macos_candidate import admission

POOL = 'ocideck-release-pool'


def assess(inventory, cache, source, *, fifth=False):
    if not isinstance(inventory, list) or len(inventory) >= 100:
        raise ValueError('incomplete runner inventory')
    free = set()
    for runner in inventory:
        if not isinstance(runner, dict):
            raise ValueError('invalid runner inventory')
        labels = runner.get('labels')
        if (runner.get('status') == 'idle' and type(runner.get('id')) is int
                and runner['id'] > 0
                and isinstance(labels, list) and len(labels) == 1
                and isinstance(labels[0], str)
                and (labels[0] == POOL or labels[0].startswith(POOL + ':docker://'))):
            free.add(runner['id'])
    blockers = []
    required = 1 if fifth else 4
    if len(free) < required:
        blockers.append(f'need {required} idle dedicated Docker registration(s)')
    try:
        if (not cache.is_dir() or cache.is_symlink() or cache.stat().st_uid != os.getuid()
                or cache.stat().st_mode & 0o077):
            raise ValueError('run on the signing Mac with its candidate cache')
        admission(cache, cache / source)
    except (ValueError, OSError) as exc:
        blockers.append(str(exc))
    return dict(source=source, idle_pool_ids=sorted(free), blockers=blockers)


def docker(context, *args):
    return subprocess.run(['docker', '--context', context, *args],
                          stdout=subprocess.PIPE, timeout=120, check=True).stdout.strip()


def trial(primary, extra, image):
    """Measure common runtime from the host clock. No checkout or credentials in containers."""
    if docker(primary, 'info', '-f', '{{.ID}}') == docker(extra, 'info', '-f', '{{.ID}}'):
        raise ValueError('the fifth slot must use a separate Docker daemon')
    def image_id(context):
        return docker(context, 'image', 'inspect', '-f', '{{.Id}}', image).decode()
    digest = image_id(primary)
    if digest != image_id(extra):
        raise ValueError('Docker images differ')
    script = """
        read quota period </sys/fs/cgroup/cpu.max
        test "$quota" = "$((period * 2))"
        test "$(cat /sys/fs/cgroup/memory.max)" = 8589934592
        echo ready
        read start
        test "$start" = start
        head -c 268435456 /dev/zero | sha256sum
    """
    expected = hashlib.sha256()
    for _ in range(256):
        expected.update(bytes(1024 * 1024))

    ready = threading.Barrier(5, timeout=60)

    def probe(context):
        command = ['docker', '--context', context, 'run', '-i', '--pull=never', '--rm',
                   '--network=none', '--read-only', '--cap-drop=ALL', '--security-opt=no-new-privileges',
                   '--user=65534:65534', '--cpus=2', '--memory=8g', '--pids-limit=64',
                   digest, 'sh', '-ec', script]
        with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
            try:
                if (not select.select([process.stdout], [], [], 60)[0]
                        or process.stdout.readline().strip() != b'ready'):
                    raise ValueError('container failed readiness or quota check')
                ready.wait()
                start = time.monotonic()
                result, _ = process.communicate(b'start\n', timeout=120)
                if process.returncode or result.split()[:1] != [expected.hexdigest().encode()]:
                    raise ValueError('incomplete test workload')
                return start, time.monotonic()
            except BaseException:
                ready.abort()
                if process.poll() is None:
                    process.kill()
                raise

    with ThreadPoolExecutor(max_workers=5) as workers:
        samples = list(workers.map(probe, [primary] * 4 + [extra]))
    overlap = min(end for _, end in samples) - max(start for start, _ in samples)
    if overlap <= 0:
        raise ValueError('Docker requests did not overlap')
    return dict(image=digest, seconds=[round(end-start, 3) for start, end in samples],
                overlapping_request_seconds=round(overlap, 3))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--fifth', action='store_true',
                      help='check the single extra slot for web and desktop gates')
    mode.add_argument('--trial', nargs=3, metavar=('PRIMARY', 'EXTRA', 'IMAGE'))
    args = parser.parse_args()
    if args.trial:
        print(json.dumps(trial(*args.trial)))
        return 0
    source = subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()
    report = assess(Forgejo().get('/actions/runners?visible=true&limit=100&page=1'),
                    Path.home() / 'Library/Caches/OciDeck-macos-candidates', source, fifth=args.fifth)
    print(json.dumps(report))
    return int(bool(report['blockers']))


if __name__ == '__main__':
    raise SystemExit(main())
