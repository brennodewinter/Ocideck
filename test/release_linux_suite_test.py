"""De Linux-poort moet alle testbestanden afdekken, ook bij runneruitval."""
from contextlib import contextmanager, redirect_stdout
import hashlib
from http.client import IncompleteRead
from io import BytesIO, StringIO
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, call, patch

from scripts import linux_release_suite as suite


SHA = 'a' * 40
REF = 'refs/heads/codex/release-candidate-v0.7.33-' + SHA
FILES = [f'test/sub/{i}_test.dart' for i in range(8)]
ENTRIES = list(zip([8, 7, 6, 5, 4, 3, 2, 1], FILES))
PARTS = suite.groups(ENTRIES)
REMOTE = PARTS[2] + PARTS[3]
RECOVERY = Path('build/test-report-recovery.json')


@contextmanager
def workspace():
    previous = Path.cwd()
    with tempfile.TemporaryDirectory() as tmp:
        try:
            os.chdir(tmp)
            Path('test/sub').mkdir(parents=True)
            for name in FILES:
                Path(name).write_text('void main(){}')
            yield
        finally:
            os.chdir(previous)


def write_report(files):
    with suite.REPORT.open('w') as stream:
        for i, name in enumerate(files):
            path = str(Path(name).resolve()) if i % 2 == 0 else name
            print(json.dumps(dict(type='suite', suite=dict(path=path))), file=stream)
            print('{"type":"testDone","hidden":false}', file=stream)
        print('{"type":"done","success":true}', file=stream)


class LinuxSuiteTests(unittest.TestCase):
    def setUp(self):
        quiet = patch.object(sys, 'stdout', StringIO())
        quiet.start()
        self.addCleanup(quiet.stop)

    def test_selection_is_stable_balanced_and_complete(self):
        self.assertEqual(PARTS, [[FILES[i], FILES[7 - i]] for i in range(4)])
        tied = [(0, path) for path in FILES]
        self.assertEqual(suite.groups(tied), suite.groups(reversed(tied)))
        self.assertCountEqual(sum(suite.groups(tied), []), FILES)
        for entries in (ENTRIES[:3], ENTRIES + [(1, 'test/../other_test.dart')],
                        ENTRIES + [(1, 'test/$(id)_test.dart')]):
            with self.subTest(entries=entries), self.assertRaises(ValueError):
                suite.groups(entries)
        with patch.object(subprocess, 'check_output', return_value=SHA + '\n') as git:
            with self.assertRaises(ValueError):
                suite.selection('b' * 40)
            git.assert_called_once_with(['git', 'rev-parse', 'HEAD'], text=True)

    def test_offline_at_start_runs_every_file_once_without_waiting(self):
        execute, pause = Mock(), Mock()
        for index in range(2):
            suite.server(index, PARTS, lambda: 'local', execute, pause)
        self.assertEqual(execute.call_count, 2)
        self.assertCountEqual(sum((c.args[0] for c in execute.call_args_list), []), FILES)
        pause.assert_not_called()

    def test_active_worker_finishes_or_only_missing_files_are_recovered(self):
        for states, waits, recover in [
            (['done'], 0, False),
            (['busy', 'busy', 'done'], 1, False),
            (['busy', 'local', 'local'], 0, True),
            (['busy'] * 23, 20, True),
        ]:
            with self.subTest(states=states):
                execute, pause = Mock(), Mock()
                for index in range(2):
                    suite.server(index, PARTS, Mock(side_effect=states), execute, pause)
                calls = []
                for index in range(2):
                    calls.append(call(PARTS[index]))
                    if recover:
                        calls.append(call(PARTS[index + 2], RECOVERY))
                self.assertEqual(execute.call_args_list, calls)
                self.assertEqual(pause.call_args_list, [call(30)] * (waits * 2))

    def test_a_real_failure_is_never_retried_as_runner_loss(self):
        for states, calls in [
            (['failed'], []),
            (['busy', 'failed'], [call(PARTS[0])]),
            (['local', 'failed'], [call(PARTS[0] + PARTS[2])]),
            (['busy', 'local', 'failed'], [call(PARTS[0]), call(PARTS[2], RECOVERY)]),
            (['busy'] * 22 + ['failed'], [call(PARTS[0]), call(PARTS[2], RECOVERY)]),
        ]:
            execute = Mock()
            with self.subTest(states=states), self.assertRaises(SystemExit):
                suite.server(0, PARTS, Mock(side_effect=states), execute, Mock())
            self.assertEqual(execute.call_args_list, calls)
        with self.assertRaises(subprocess.CalledProcessError):
            suite.server(1, PARTS, lambda: 'busy',
                         Mock(side_effect=subprocess.CalledProcessError(1, 'make')), Mock())


class WorkerResultTests(unittest.TestCase):
    def setUp(self):
        self.execution = dict(id=45, index_in_repo=16, workflow_id='linux-worker.yml',
                              commit_sha=SHA, repository=dict(id=4, full_name='LibreKAT/Ocideck'),
                              trigger_event='push', prettyref=REF.removeprefix('refs/heads/'),
                              is_ref_deleted=False, event_payload=json.dumps(dict(ref=REF, after=SHA)),
                              status='success')
        self.job = dict(id=19, run_id=45, task_id=88, attempt=2, repo_id=4, name='linux-worker',
                        runs_on=['ocideck-linux-release'], status='success')
        self.steps = [dict(number=i, name=name, status='success') for i, name in enumerate([
            'Runner controleren', 'Linux-tests', 'Testfout bevestigd', 'Testrapport bewaren',
            'Resultaat bevestigen', 'Einde op de runner'], 2)]
        self.steps[2]['status'] = 'skipped'
        self.detail = dict(self.job, steps=self.steps)
        self.proof = dict(source=SHA, run=45, files=suite.digest(REMOTE), tests=4, report='c' * 64)
        self.lines = [suite.PREFIX + json.dumps(self.proof)]
        self.runs_path = f'/runs?workflow_id=linux-worker.yml&head_sha={SHA}&limit=5'
        self.rows = {
            self.runs_path: dict(workflow_runs=[self.execution]),
            '/runs/45/jobs': [self.job],
            '/jobs/19': self.detail,
        }

    def read(self, path, logs=False):
        if logs:
            self.assertEqual(path, '/jobs/19/logs?attempt=2&step=6&format=ndjson')
            return self.lines
        self.assertIn(path, self.rows)
        return self.rows[path]

    def status(self, read=None):
        with redirect_stdout(StringIO()):
            return suite.status(SHA, REF, REMOTE, read or self.read)

    def test_offline_pending_running_and_interrupted_worker(self):
        self.assertEqual(self.status(Mock(side_effect=TimeoutError)), 'local')
        self.assertEqual(self.status(Mock(side_effect=IncompleteRead(b'partial'))), 'local')
        self.assertEqual(self.status(lambda path: {'workflow_runs': []}), 'local')
        for status, expected in [('waiting', 'local'), ('running', 'busy'), ('failure', 'local')]:
            self.execution['status'] = self.job['status'] = self.detail['status'] = status
            self.assertEqual(self.status(), expected)
        self.steps[1]['status'] = 'failure'
        self.steps[-1]['status'] = 'cancelled'
        self.assertEqual(self.status(), 'local')
        self.steps[-1]['status'] = 'success'
        self.assertEqual(self.status(), 'local')
        self.steps[2]['status'] = 'failure'
        self.assertEqual(self.status(), 'local')
        self.steps[2]['status'] = 'success'
        self.assertEqual(self.status(), 'failed')
        # Ook tijdens de upload en bij verlies van de runner na de bevestiging.
        self.execution['status'] = self.job['status'] = self.detail['status'] = 'running'
        self.steps[-1]['status'] = 'waiting'
        self.assertEqual(self.status(), 'failed')
        self.execution['status'] = self.job['status'] = self.detail['status'] = 'failure'
        self.steps[-1]['status'] = 'cancelled'
        self.assertEqual(self.status(), 'failed')

    def test_wrong_candidate_job_or_attempt_cannot_pass(self):
        self.assertEqual(self.status(), 'done')
        self.assertEqual(suite.status(SHA, 'refs/heads/main', REMOTE, self.read), 'local')
        for row, changes in [
            (self.execution, dict(commit_sha='b' * 40, workflow_id='other.yml', prettyref='main',
                                  trigger_event='pull_request', is_ref_deleted=True,
                                  event_payload=json.dumps(dict(ref=REF, after='b' * 40)))),
            (self.execution['repository'], dict(full_name='Other/Ocideck')),
            (self.job, dict(name='other', run_id=46, repo_id=5, runs_on=['docker'], task_id=0, attempt=0)),
            (self.detail, dict(id=20, task_id=87, attempt=1, status='running')),
        ]:
            for field, value in changes.items():
                with self.subTest(field=field), patch.dict(row, {field: value}):
                    self.assertEqual(self.status(), 'local')
        with patch.dict(self.rows, {self.runs_path: {'workflow_runs': [self.execution] * 2}}):
            self.assertEqual(self.status(), 'local')
        self.rows['/runs/45/jobs'].append(self.job)
        self.assertEqual(self.status(), 'local')

    def test_missing_ambiguous_or_mismatched_confirmation_forces_local_work(self):
        for step in self.steps[:2] + self.steps[3:5]:
            with self.subTest(step=step['name']), patch.dict(step, status='skipped'):
                self.assertEqual(self.status(), 'local')
        for lines in ([], self.lines * 2, [suite.PREFIX + '{'], ['unknown']):
            self.lines = lines
            self.assertEqual(self.status(), 'local')
        for field, value in [('source', 'b' * 40), ('run', 46), ('files', suite.digest(PARTS[2])),
                             ('tests', 0), ('tests', True), ('tests', 0.5), ('report', 'geen sha256')]:
            with self.subTest(field=field, value=value):
                self.lines = [suite.PREFIX + json.dumps({**self.proof, field: value})]
                self.assertEqual(self.status(), 'local')

    def test_only_explicitly_excluded_files_may_be_absent_from_a_green_report(self):
        with workspace(), redirect_stdout(StringIO()), patch.object(
                subprocess, 'run', side_effect=lambda *a, **kw: write_report(REMOTE[:-1])):
            with self.assertRaises(ValueError):
                suite.run_tests(REMOTE)
            for marker in ("@TestOn('vm')", "@Tags(['registration'])"):
                with self.subTest(marker=marker), self.assertRaises(ValueError):
                    Path(REMOTE[-1]).write_text(marker + '\nlibrary;\nvoid main(){}')
                    suite.run_tests(REMOTE)
            for marker in ("@TestOn('browser')", "@Tags(['golden'])", "@Tags(['codec-matrix'])",
                           "@Tags(['benchmark'])"):
                with self.subTest(marker=marker):
                    Path(REMOTE[-1]).write_text(marker + '\nlibrary;\nvoid main(){}')
                    self.assertEqual(suite.run_tests(REMOTE)['tests'], len(REMOTE) - 1)

    def test_unplanned_or_external_suites_in_a_green_report_are_rejected(self):
        with workspace(), redirect_stdout(StringIO()):
            for name in (PARTS[0][0], str(Path.cwd().parent / 'another_test.dart')):
                with self.subTest(name=name), patch.object(subprocess, 'run',
                        side_effect=lambda *a, **kw: write_report(REMOTE + [name])), self.assertRaises(ValueError):
                    suite.run_tests(REMOTE)

    def test_only_a_reported_test_failure_can_mark_a_failed_worker_as_red(self):
        with workspace():
            suite.REPORT.parent.mkdir()
            for event in ({'type': 'error', 'isFailure': True},
                          {'type': 'testDone', 'result': 'failure'}, {'type': 'testDone', 'result': 'error'}):
                with self.subTest(event=event):
                    suite.REPORT.write_text(json.dumps(event) + '\n{')
                    suite.confirm_failure()
                    with self.assertRaisesRegex(ValueError, 'testfout'):
                        suite.report_result(REMOTE, suite.REPORT)
            for report in ('', '{', '{"type":"done","success":false}', '{"type":"testDone","result":"success"}'):
                suite.REPORT.write_text(report)
                with self.subTest(report=report), self.assertRaises(SystemExit):
                    suite.confirm_failure()

    def test_confirmation_rechecks_report_and_identity_after_upload(self):
        with workspace(), patch.dict(os.environ, GITHUB_RUN_ID='45'), \
                patch.object(subprocess, 'run', side_effect=lambda *a, **kw: write_report(REMOTE)), \
                redirect_stdout(StringIO()) as output:
            suite.worker(REMOTE, SHA)
            output.seek(0)
            output.truncate()
            with self.assertRaises(ValueError):
                suite.confirm(REMOTE, 'b' * 40)
            # Het aantal tests, de bestandslijst en het eindoordeel blijven gelijk.
            suite.REPORT.write_bytes(b' ' + suite.REPORT.read_bytes())
            with self.assertRaisesRegex(ValueError, 'gewijzigd'):
                suite.confirm(REMOTE, SHA)
            self.assertEqual(output.getvalue(), '')

    def test_incomplete_or_stale_reports_cannot_produce_a_receipt(self):
        test = '{"type":"testDone","hidden":false}\n'
        done = '{"type":"done","success":true}\n'
        with workspace(), redirect_stdout(StringIO()):
            report = suite.REPORT
            loaded = ''.join(json.dumps(dict(type='suite', suite=dict(path=path))) + '\n' for path in REMOTE)
            for data in ('', test, done, test.replace('false', 'true') + done,
                         test + done.replace('true', 'false'), test + '{'):
                data = loaded + data if data else ''
                with self.subTest(data=data), patch.object(subprocess, 'run',
                        side_effect=lambda *a, **kw: report.write_text(data)), self.assertRaises(ValueError):
                    suite.run_tests(REMOTE, report)
            write_report(REMOTE)
            with patch.object(subprocess, 'run'), self.assertRaises(FileNotFoundError):
                suite.run_tests(REMOTE, report)

    def test_worker_confirmation_and_both_server_jobs_cover_git_tree_exactly_once(self):
        tree = ''.join(f'100644 blob {SHA}   {size}\t{name}\0' for size, name in
                       ENTRIES + [(12, 'test/helper.dart'), (3, 'test/example_test.py')])
        calls = []

        def make(command, check):
            self.assertTrue(check)
            self.assertEqual(command[:2], ['make', 'test-unit-suite'])
            self.assertIn('TEST_JOBS=4', command)
            flags, = [arg for arg in command if arg.startswith('TEST_SHARD_FLAGS=')]
            files = flags.split()[1:]
            calls.append(files)
            write_report(files)

        def fetch(url, timeout):
            path = url.removeprefix(suite.API)
            if '/logs?' in path:
                return BytesIO('\n'.join(json.dumps(dict(content=line))
                                         for line in self.read(path, logs=True)).encode())
            return BytesIO(json.dumps(self.read(path)).encode())

        with workspace(), \
                patch.dict(os.environ, GITHUB_SHA=SHA, GITHUB_REF=REF, GITHUB_RUN_ID='45'), \
                patch.object(subprocess, 'check_output', side_effect=[SHA, tree] * 4), \
                patch.object(subprocess, 'run', side_effect=make), patch.object(suite, 'urlopen', fetch):
            for part in ('worker', 'confirm', 'suite-0', 'suite-1'):
                with patch.object(sys, 'argv', ['suite', part]), redirect_stdout(StringIO()) as output:
                    suite.main()
                if part == 'confirm':
                    self.lines = output.getvalue().splitlines()
                    expected = dict(self.proof, report=hashlib.sha256(suite.REPORT.read_bytes()).hexdigest())
                    line, = self.lines
                    self.assertTrue(line.startswith(suite.PREFIX))
                    self.assertEqual(json.loads(line.removeprefix(suite.PREFIX)), expected)
        self.assertEqual(calls, [sorted(REMOTE), sorted(PARTS[0]), sorted(PARTS[1])])
        self.assertCountEqual(sum(calls, []), FILES)
