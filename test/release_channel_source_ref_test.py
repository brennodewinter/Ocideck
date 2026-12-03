"""Verify that release builds retry unreadable refs without accepting a change."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SOURCE = 'a' * 40
TAG = 'v0.7.22'
FROZEN = f'codex/release-candidate-{TAG}-{SOURCE}'


@unittest.skipIf(os.name == 'nt', 'requires executable Unix shell fixtures')
class ReleaseSourceRefTest(unittest.TestCase):
    def build(self, *, failed_reads, remote_source=SOURCE):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            scripts = {
                'git': r'''
if [ "$1" = rev-parse ]; then
    printf '%s\n' "$LOCAL_SOURCE"
    exit 0
fi
if [ "$1" = -c ]; then shift 4; fi
[ "$1" = ls-remote ] || exit 99
count=0
if [ -f "$CALLS" ]; then read -r count < "$CALLS"; fi
count=$((count + 1))
printf '%s\n' "$count" > "$CALLS"
if [ "$count" -le "$FAILED_READS" ]; then exit 128; fi
printf '%s\t%s\n' "$REMOTE_SOURCE" "$4"
''',
                'sleep': 'exit 0',
                'make': 'echo "trusted build reached"; exit 42',
            }
            for name, script in scripts.items():
                tool = root / name
                tool.write_text('#!/bin/sh\n' + script + '\n')
                tool.chmod(0o700)
            (root / 'pubspec.yaml').write_text('version: 0.7.22+64\n')
            calls = root / 'reads'
            result = subprocess.run(
                ['bash', str(ROOT / 'scripts/build_release_channel.sh'), TAG, SOURCE, FROZEN, 'web'],
                cwd=root, capture_output=True, text=True, timeout=15,
                env=dict(os.environ, PATH=work + os.pathsep + os.environ['PATH'],
                         LOCAL_SOURCE=SOURCE, REMOTE_SOURCE=remote_source,
                         FAILED_READS=str(failed_reads), CALLS=str(calls)),
            )
            return result, int(calls.read_text())

    def test_failed_read_is_retried_before_building(self):
        result, calls = self.build(failed_reads=1)
        self.assertEqual(result.returncode, 42, result.stderr)
        self.assertEqual(calls, 2)
        self.assertIn('trusted build reached', result.stdout)

    def test_different_commit_fails_without_retry(self):
        result, calls = self.build(failed_reads=0, remote_source='b' * 40)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(calls, 1)
        self.assertIn('Kandidaatref wijkt af van bron-SHA', result.stderr)
        self.assertNotIn('trusted build reached', result.stdout)

    def test_persistent_read_failure_reports_unavailable_ref(self):
        result, calls = self.build(failed_reads=3)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(calls, 3)
        self.assertIn('Kandidaatref op Pawprint bleef onleesbaar', result.stderr)
        self.assertNotIn('trusted build reached', result.stdout)
