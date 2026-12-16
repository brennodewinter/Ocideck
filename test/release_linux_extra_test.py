"""De extra Linux-controle mag een inhoudelijke fout niet als uitval melden."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class LinuxExtraTests(unittest.TestCase):
    def run_checks(self, *, wrong_head=False, fail=''):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            for name in ('make', 'python3'):
                command = directory / name
                command.write_text(
                    '#!/bin/sh\n'
                    f'echo "{name} $*" >> "$HOME/calls"\n'
                    f'[ "$FAIL" != "{name}" ]\n'
                )
                command.chmod(0o700)
            sha = 'a' * 40
            git = directory / 'git'
            git.write_text(
                '#!/bin/sh\n'
                'case "$*" in\n'
                '  "config --global --add safe.directory $GITHUB_WORKSPACE") exit 0 ;;\n'
                f'  "rev-parse HEAD") echo {sha} ;;\n'
                '  *) exit 2 ;;\n'
                'esac\n'
            )
            git.chmod(0o700)
            output = directory / 'outputs'
            output.touch()
            calls = directory / 'calls'
            calls.touch()
            env = dict(os.environ, HOME=tmp, PATH=tmp + os.pathsep + os.environ['PATH'],
                       GITHUB_OUTPUT=str(output), GITHUB_WORKSPACE=str(ROOT),
                       GITHUB_SHA='0' * 40 if wrong_head else sha, FAIL=fail)
            result = subprocess.run(['sh', 'scripts/check_linux_extra.sh'], cwd=ROOT,
                                    capture_output=True, text=True, env=env)
            return result.returncode, output.read_text(), calls.read_text().splitlines()

    def test_exact_source_runs_both_checks(self):
        self.assertEqual(self.run_checks(), (0, 'resultaat=groen\n', [
            'make check-release-channels',
            'python3 -m unittest discover -s test/python',
        ]))

    def test_changed_source_never_runs_checks(self):
        self.assertEqual(self.run_checks(wrong_head=True), (1, '', []))

    def test_test_failure_produces_an_explicit_verdict(self):
        for command in ('make', 'python3'):
            with self.subTest(command=command):
                code, output, _ = self.run_checks(fail=command)
                self.assertNotEqual(code, 0)
                self.assertEqual(output, 'resultaat=rood\n')
