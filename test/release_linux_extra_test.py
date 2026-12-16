"""De extra Linux-controle mag een inhoudelijke fout niet als uitval melden."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class LinuxExtraTests(unittest.TestCase):
    def run_checks(self, *, wrong_head=False, fail='', suite='source'):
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
                       GITHUB_SHA='0' * 40 if wrong_head else sha, FAIL=fail,
                       LINUX_EXTRA_SUITE=suite)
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

    def test_unknown_suite_never_runs_another_command(self):
        self.assertEqual(self.run_checks(suite='unsupported'), (1, 'resultaat=rood\n', []))

    def test_test_failure_produces_an_explicit_verdict(self):
        for command in ('make', 'python3'):
            with self.subTest(command=command):
                code, output, _ = self.run_checks(fail=command)
                self.assertNotEqual(code, 0)
                self.assertEqual(output, 'resultaat=rood\n')


class WatchLinuxExtraTests(unittest.TestCase):
    def setUp(self):
        from scripts import watch_linux_extra
        self.watch = watch_linux_extra
        self.run = dict(id=19, workflow_id='linux-extra.yml', commit_sha='a' * 40)
        self.job = dict(id=12, run_id=19, task_id=20, attempt=1, name='controle',
                        runs_on=['ocideck-linux-extra'], status='failure')
        self.detail = dict(self.job, steps=[
            dict(name='Tests', status='failure', started='19:02:22', stopped='19:14:25'),
            dict(name=watch_linux_extra.END_STEP, status='cancelled', started=None, stopped=None),
            dict(name='Complete job', status='failure', started='19:14:25', stopped='19:14:25'),
        ])
        self.rows = {
            '/runs/19': self.run,
            '/runs/19/jobs': [self.job],
            '/jobs/12': self.detail,
        }

    def check(self):
        return self.watch.decision(19, 'a' * 40, self.rows.__getitem__)

    def test_only_interrupted_work_is_repeated(self):
        self.assertEqual(self.check(), 'retry')
        self.detail['steps'][1]['status'] = 'success'
        with self.assertRaises(ValueError):
            self.check()

    def test_incomplete_or_conflicting_evidence_does_not_trigger_a_retry(self):
        self.detail['steps'][-1]['stopped'] = '19:14:30'
        with self.assertRaises(ValueError):
            self.check()
        self.detail['steps'] = []
        with self.assertRaises(ValueError):
            self.check()

    def test_success_in_progress_and_cancellation(self):
        for status in ('running', 'waiting', 'blocked'):
            self.job['status'] = status
            self.assertEqual(self.check(), 'wait')
        self.job['status'] = 'success'
        self.assertEqual(self.check(), 'done')
        self.job['status'] = 'cancelled'
        with self.assertRaises(ValueError):
            self.check()

    def test_different_source_or_attempt_never_retried(self):
        self.detail['attempt'] += 1
        with self.assertRaises(ValueError):
            self.check()
        self.detail['attempt'] = 1
        self.run['commit_sha'] = '0' * 40
        with self.assertRaises(ValueError):
            self.check()
