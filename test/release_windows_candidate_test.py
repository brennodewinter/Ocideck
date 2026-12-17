"""Native Windows evidence orchestration tests, without dispatching workflows."""
import base64
from contextlib import redirect_stderr
import copy
import hashlib
import io
import json
import os
from pathlib import Path
import stat
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tool'))
import release_windows_candidate as windows
import release_windows_recovery as recovery

SHA = 'a' * 40
TAG = 'v0.7.7'
REF = f'codex/release-candidate-{TAG}-{SHA}'


class FakeGitHub:
    def __init__(self, root):
        self.calls = []
        self.files = {'.github/workflows/' + name: (root / '.github/workflows' / name).read_bytes() for name in windows.WORKFLOWS}
        self.files['pubspec.yaml'] = b'version: 0.7.7+49\n'
        self.files['sbom/ocideck.cdx.json'] = json.dumps({'metadata': {'component': {'version': '0.7.7+49'}}}).encode()
        self.files['sbom/ocideck.spdx.json'] = json.dumps({'packages': [{'name': 'ocideck', 'versionInfo': '0.7.7+49'}]}).encode()
        self.runs = {name: [] for name in windows.WORKFLOWS}
        self.jobs = {}
        self.ref_sha = SHA
        self.artifacts = [{'id': 99, 'name': 'ocideck-windows-cohort', 'expired': False}]
        self.payloads = {'ocideck-windows-x64-0.7.7.zip': b'Windows native ZIP bytes',
                         'ocideck-windows-x64-setup-0.7.7.exe': b'Windows installer bytes'}
        self.payloads['ocideck-windows-cohort-0.7.7.json'] = json.dumps({'tag_commit': SHA, 'run_id': 20,
            'sha256': {'zip': hashlib.sha256(self.payloads['ocideck-windows-x64-0.7.7.zip']).hexdigest(),
                       'installer': hashlib.sha256(self.payloads['ocideck-windows-x64-setup-0.7.7.exe']).hexdigest()}}).encode()
        self.extra = []

    def new_run(self, workflow, operation_id=None):
        run_id = 20 if workflow == 'release.yml' else 10
        run = dict(id=run_id, head_sha=SHA, head_branch=REF, event='workflow_dispatch',
                   path='.github/workflows/' + workflow, display_title='Windows candidate ' + TAG,
                   status='completed', conclusion='success')
        if operation_id:
            run['display_title'] += ' [operation:' + operation_id + ']'
        self.runs[workflow] = [run]
        name = 'Build Windows' if workflow == 'release.yml' else 'Test (windows-2022)'
        self.jobs[run_id] = [{'name': name, 'status': 'completed', 'conclusion': 'success'}]
        if workflow == 'release.yml':
            self.jobs[run_id].append({'name': 'Tag controleren zonder nieuwe build', 'status': 'completed', 'conclusion': 'skipped'})

    def data(self, path, payload=None):
        self.calls.append((path, payload))
        if path.startswith('/git/ref/heads/'):
            return {'ref': 'refs/heads/' + REF, 'object': {'sha': self.ref_sha}}
        if path.startswith('/contents/'):
            name = path[len('/contents/'):].split('?')[0]
            return {'encoding': 'base64', 'content': base64.b64encode(self.files[name]).decode()}
        for workflow in windows.WORKFLOWS:
            prefix = '/actions/workflows/' + workflow
            if path.startswith(prefix + '/dispatches'):
                self.new_run(workflow, payload['inputs'].get('operation_id'))
                return None
            if path.startswith(prefix + '/runs?'):
                return {'workflow_runs': self.runs[workflow]}
        if path.endswith('/cancel'):
            return None
        for run_id, jobs in self.jobs.items():
            if path.startswith(f'/actions/runs/{run_id}/jobs?'):
                return {'jobs': jobs}
        if '/artifacts?' in path:
            return {'artifacts': self.artifacts}
        raise AssertionError('unexpected API call: ' + path)

    def download(self, artifact_id, output):
        assert artifact_id == 99
        with zipfile.ZipFile(output, 'w') as archive:
            for name, payload in self.payloads.items():
                archive.writestr(name, payload)
            for info, payload in self.extra:
                archive.writestr(info, payload)


class WindowsRecoveryTest(unittest.TestCase):
    """Simulate a pending worker receipt and GitHub's hosted-runner diagnostics."""
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.args = SimpleNamespace(state_dir=Path(self.temp.name), tag=TAG, sha=SHA, channel='windows',
                                    controller_sha='b' * 40, operation_id='op-test')
        control = recovery.controller
        wanted = control.identity(self.args)
        path = control.operation_path(self.args)
        path.parent.mkdir()
        path.write_text(json.dumps(wanted))
        branch = control.claim_name(wanted)
        self.claim = control.claim_path(self.args, 'owned')
        self.claim.write_text(json.dumps(dict(wanted, branch=branch)))
        self.intent = path.parent / 'windows-rerun-10.json'
        self.remote = {'name': branch, 'commit': {'id': self.args.controller_sha}}
        self.forge = SimpleNamespace(get=lambda path: self.remote)
        self.receipt = dict(schema=1, tag=TAG, operation_id=self.args.operation_id, closed=False,
                            outcome='pending', selected_runs={'release.yml': 20, 'windows-test-check.yml': 10})
        self.api = FakeGitHub(ROOT)
        for workflow in windows.WORKFLOWS:
            self.api.new_run(workflow, self.args.operation_id)
        self.suite = self.api.runs['windows-test-check.yml'][0]
        self.suite.update(conclusion='failure', run_attempt=1)
        self.current = self.suite
        self.build = self.api.runs['release.yml'][0]
        self.job = dict(id=45, run_id=10, run_attempt=1, head_sha=SHA, name='Test (windows-2022, shard 2)',
                        check_run_url=f'https://api.github.com/repos/{windows.REPO}/check-runs/45',
                        status='completed', conclusion='failure',
                        steps=[dict(status='completed', conclusion='success'),
                               dict(status='in_progress', conclusion=None),
                               dict(status='pending', conclusion=None)])
        self.api.jobs[10].append(self.job)
        self.annotation = dict(path='.github', annotation_level='failure', message=recovery.DISCONNECT)
        self.annotations = [self.annotation]
        self.posts = []
        self.lost_response = False
        original = self.api.data

        def data(path, payload=None):
            if payload is not None:
                self.posts.append((path, payload))
                self.assertEqual(json.loads(self.intent.read_text())['job_id'], 45)
                if self.lost_response:
                    raise TimeoutError('request outcome unknown')
                return None
            if path == '/actions/runs/10':
                return self.current
            if path == '/check-runs/45/annotations?per_page=100':
                return self.annotations
            return original(path)
        self.api.data = data

    def check(self):
        with patch.object(windows, 'GitHub', return_value=self.api), \
             patch.object(recovery.controller, 'windows_state', return_value=json.dumps(self.receipt)):
            return recovery.ready_to_collect(self.args, self.forge, 123)

    def test_only_disconnected_job_retries_then_collect_waits_for_both_runs(self):
        self.build.update(status='in_progress', conclusion=None)
        self.assertFalse(self.check())
        self.assertFalse(self.check())  # Retry not yet visible.
        self.suite.update(status='queued', conclusion=None, run_attempt=2)
        self.assertFalse(self.check())
        self.suite.update(status='completed', conclusion='success')
        self.job.update(status='completed', conclusion='success')
        self.assertFalse(self.check())
        self.build.update(status='completed', conclusion='success')
        self.assertTrue(self.check())
        self.assertEqual(self.posts, [('/actions/jobs/45/rerun', {})])

    def test_lost_response_never_repeats_a_post_even_across_restarts(self):
        self.lost_response = True
        with self.assertRaises(TimeoutError):
            self.check()
        self.assertFalse(self.check())
        with patch.object(recovery.time, 'time', return_value=self.intent.stat().st_mtime + 121):
            with self.assertRaisesRegex(ValueError, 'outcome unknown'):
                self.check()
        self.suite['run_attempt'] = 2
        with self.assertRaisesRegex(ValueError, 'already retried'):
            self.check()
        self.assertEqual(self.posts, [('/actions/jobs/45/rerun', {})])

    def test_unknown_or_ambiguous_annotation_cannot_trigger_retry(self):
        for value in ([], [dict(self.annotation, path='test/file.dart')], [dict(self.annotation, message='failure')],
                      [dict(self.annotation, annotation_level='warning')], [self.annotation, self.annotation]):
            self.annotations = value
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, 'disconnect'):
                self.check()
        self.assertFalse(self.posts)

    def test_unknown_failed_foreign_or_repeated_work_is_not_retried(self):
        for target, changes in (
                (self.receipt, {'selected_runs': {'release.yml': 20}}),
                (self.receipt, {'closed': True}),
                (self.suite, {'head_sha': 'f' * 40}),
                (self.suite, {'run_attempt': 2}),
                (self.suite, {'conclusion': 'cancelled'}),
                (self.suite, {'display_title': 'other [operation:foreign]'}),
                (self.build, {'conclusion': 'failure'}),
                (self.build, {'status': None}),
                (self.job, {'run_id': 9}),
                (self.job, {'head_sha': 'c' * 40}),
                (self.job, {'run_attempt': 2}),
                (self.job, {'check_run_url': 'https://other.invalid/check-runs/45'}),
                (self.job, {'name': 'Build Windows'}),
                (self.job['steps'][0], {'conclusion': 'failure'}),
                (self.job['steps'][0], {'conclusion': None}),
                (self.job['steps'][1], {'status': 'completed', 'conclusion': 'failure'}),
                (self.remote['commit'], {'id': 'd' * 40})):
            with self.subTest(changes=changes), patch.dict(target, changes), self.assertRaises(ValueError):
                self.check()
        self.assertFalse(self.posts)
        self.assertFalse(self.intent.exists())

    def test_concurrent_recovery_or_released_claim_blocks_retry(self):
        self.current = dict(self.suite, run_attempt=2)
        with self.assertRaisesRegex(ValueError, 'changed before retry'):
            self.check()
        self.claim.unlink()
        with self.assertRaisesRegex(ValueError, 'active Windows operation'):
            self.check()
        self.assertFalse(self.posts)

    def test_multiple_failed_jobs_need_investigation(self):
        self.api.jobs[10].append(dict(self.job, id=46))
        with self.assertRaisesRegex(ValueError, 'ambiguous'):
            self.check()
        self.assertFalse(self.posts)


class WindowsCandidateTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.dist = Path(self.temp.name).resolve() / 'dist'
        self.api = FakeGitHub(ROOT)
        # These unit tests collect tiny synthetic ZIPs. Use controlled
        # capacity so the real filesystem does not short-circuit the fixture.
        free = windows.MAX_ARCHIVE + 32 * 1024 * 1024
        space = patch.object(windows.shutil, 'disk_usage',
                             return_value=SimpleNamespace(free=free))
        space.start()
        self.addCleanup(space.stop)

    def fetch(self):
        return windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test', Path(self.temp.name) / 'operation.json')

    def test_dispatches_only_selected_windows_workflows_and_seals_exact_bytes(self):
        result = self.fetch()
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, result)
        posts = [(path, body) for path, body in self.api.calls if body is not None]
        self.assertEqual(2, len(posts))
        self.assertEqual({'ref': REF, 'inputs': {'mode': 'candidate', 'version': TAG, 'commit_sha': SHA, 'operation_id': 'op-test'}}, posts[1][1])
        self.assertFalse(any('linux' in path or 'macos' in path for path, _ in self.api.calls))
        self.assertEqual(5, len(list(self.dist.iterdir())))
        self.assertEqual(self.api.files['sbom/ocideck.cdx.json'], (self.dist / 'ocideck-0.7.7.cdx.json').read_bytes())
        self.assertEqual(result, windows.verify(self.api, ROOT, self.dist, TAG, SHA, REF))

    def assert_storage_pending_and_collectable(self, result):
        self.assertEqual('pending', result['status'])
        self.assertFalse(self.dist.exists())
        saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        self.assertFalse(saved['closed'])
        self.assertEqual('pending', saved['outcome'])
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, saved['selected_runs'])
        self.assertFalse(any(path.endswith('/cancel') for path, _ in self.api.calls))
        self.api.calls.clear()
        result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
            Path(self.temp.name) / 'operation.json', collect=True)
        self.assertEqual(saved['selected_runs'], result)
        self.assertFalse(any(payload is not None for _, payload in self.api.calls))
        self.assertEqual(result, windows.verify(self.api, ROOT, self.dist, TAG, SHA, REF))

    def test_space_admission_stops_before_download_and_preserves_selected_ids(self):
        import release_channel_capabilities as capabilities
        with patch.object(capabilities.shutil, 'disk_usage', return_value=SimpleNamespace(free=0)), \
             patch.object(self.api, 'download', wraps=self.api.download) as download:
            result = self.fetch()
        download.assert_not_called()
        self.assert_storage_pending_and_collectable(result)

    def test_output_space_admission_stops_before_copy_and_preserves_selected_ids(self):
        import release_channel_capabilities as capabilities
        original = capabilities.require_space
        def admission(path, size):
            if Path(path) == self.dist:
                raise ValueError('insufficient staging space: injected destination')
            return original(path, size)
        with patch.object(capabilities, 'require_space', side_effect=admission), \
             patch.object(windows.shutil, 'copyfile') as copy:
            result = self.fetch()
        copy.assert_not_called()
        self.assert_storage_pending_and_collectable(result)

    def test_partial_copy_disk_full_and_interruption_leave_no_dist_and_can_collect(self):
        import errno
        for failure in (OSError(errno.ENOSPC, 'injected disk full'), KeyboardInterrupt()):
            with self.subTest(failure=type(failure).__name__):
                def interrupted(source, target):
                    Path(target).write_bytes(b'partial')
                    raise failure
                with patch.object(windows.shutil, 'copyfile', side_effect=interrupted):
                    result = self.fetch()
                self.assertFalse(list(self.dist.parent.glob('.windows-output-*')))
                self.assert_storage_pending_and_collectable(result)
                import shutil
                shutil.rmtree(self.dist)
                (Path(self.temp.name) / 'operation.json').unlink()
                self.api = FakeGitHub(ROOT)

    def test_output_collision_and_concurrent_writer_fail_closed(self):
        from release_journal import locked
        with locked(self.dist):
            with self.assertRaisesRegex(ValueError, 'already locked'):
                self.fetch()
        self.assertFalse(self.dist.exists())
        saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        self.assertEqual('failed', saved['outcome'])
        self.assertTrue(saved['closed'])
        self.assertFalse(list(self.dist.parent.glob('.windows-output-*')))

    def test_integrity_failure_still_closes_operation_without_publishing_dist(self):
        self.api.payloads['ocideck-windows-x64-0.7.7.zip'] = b'corrupt archive'
        with self.assertRaisesRegex(ValueError, 'cohort bytes differ'):
            self.fetch()
        saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        self.assertTrue(saved['closed'])
        self.assertEqual('failed', saved['outcome'])
        self.assertFalse(self.dist.exists())

    def test_existing_dist_and_dangling_symlink_remain_untouched(self):
        self.dist.mkdir()
        sentinel = self.dist / 'owner-file'
        sentinel.write_bytes(b'preserve')
        with self.assertRaisesRegex(ValueError, 'dist must not exist'):
            self.fetch()
        self.assertEqual(b'preserve', sentinel.read_bytes())
        sentinel.unlink(); self.dist.rmdir()
        self.dist.symlink_to(self.dist.parent / 'absent')
        with self.assertRaisesRegex(ValueError, 'dist must not exist'):
            self.fetch()
        self.assertTrue(self.dist.is_symlink())

    def test_pending_newer_suite_is_not_replaced_by_old_success(self):
        self.fetch()
        newer = dict(self.api.runs['windows-test-check.yml'][0], id=30, status='in_progress', conclusion=None)
        self.api.runs['windows-test-check.yml'].append(newer)
        with self.assertRaisesRegex(ValueError, 'terminal success'):
            windows.verify(self.api, ROOT, self.dist, TAG, SHA, REF)

    def test_changed_workflow_or_mirror_ref_blocks_before_dispatch(self):
        self.api.files['.github/workflows/release.yml'] = b'jobs: skipped'
        with self.assertRaisesRegex(ValueError, 'changed trusted'):
            self.fetch()
        self.assertFalse(any(body is not None for _, body in self.api.calls))
        self.assertFalse(self.dist.exists())
        self.api = FakeGitHub(ROOT)
        self.api.ref_sha = 'b' * 40
        with self.assertRaisesRegex(ValueError, 'frozen ref differs'):
            self.fetch()

    def test_failed_existing_run_is_not_automatically_redispatched(self):
        self.api.new_run('windows-test-check.yml', 'op-test')
        self.api.runs['windows-test-check.yml'][0]['conclusion'] = 'failure'
        with self.assertRaisesRegex(ValueError, 'existing Windows candidate failed'):
            self.fetch()
        self.assertFalse(any(body is not None for _, body in self.api.calls))

    def test_interrupted_job_preserves_both_runs_and_collects_after_manual_rerun(self):
        state = Path(self.temp.name) / 'operation.json'
        self.api.new_run('release.yml', 'op-test')
        self.api.runs['release.yml'][0].update(status='in_progress', conclusion=None)
        self.api.new_run('windows-test-check.yml', 'op-test')
        suite = self.api.runs['windows-test-check.yml'][0]
        suite['conclusion'] = 'failure'
        shard = {'id': 42, 'name': 'Test (windows-2022, shard 2)',
                 'status': 'completed', 'conclusion': 'failure',
                 'steps': [{'status': 'completed', 'conclusion': 'success'},
                           {'status': 'in_progress', 'conclusion': None}]}
        self.api.jobs[10].append(shard)
        diagnostics = io.StringIO()
        with redirect_stderr(diagnostics):
            result = self.fetch()
        selected = {'release.yml': 20, 'windows-test-check.yml': 10}
        self.assertEqual({'status': 'pending', 'selected_runs': selected}, result)
        self.assertEqual('pending', json.loads(state.read_text())['outcome'])
        self.assertIn('/actions/runs/10/job/42', diagnostics.getvalue())
        self.assertFalse(self.dist.exists())
        self.assertFalse(any(path.endswith(('/dispatches', '/cancel')) for path, _ in self.api.calls))

        # A separate, explicit GitHub job rerun updates only the failing shard.
        suite['conclusion'] = 'success'
        shard['conclusion'] = 'success'
        self.api.runs['release.yml'][0].update(status='completed', conclusion='success')
        self.api.calls.clear()
        self.assertEqual(selected, windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                                                  state, collect=True))
        self.assertFalse(any(path.endswith(('/dispatches', '/cancel')) for path, _ in self.api.calls))
        self.assertEqual(selected, windows.verify(self.api, ROOT, self.dist, TAG, SHA, REF))

    def test_completed_step_failure_blocks_even_with_another_interrupted_job(self):
        self.api.new_run('release.yml', 'op-test')
        self.api.new_run('windows-test-check.yml', 'op-test')
        self.api.runs['windows-test-check.yml'][0]['conclusion'] = 'failure'
        for job_id, status, conclusion in [(42, 'in_progress', None), (43, 'completed', 'failure')]:
            self.api.jobs[10].append({'id': job_id, 'status': 'completed', 'conclusion': 'failure',
                                      'steps': [{'status': status, 'conclusion': conclusion}]})
        with self.assertRaisesRegex(ValueError, 'Windows candidate failed: .*/job/43'):
            self.fetch()
        self.assertFalse(self.dist.exists())
        state = Path(self.temp.name) / 'operation.json'
        self.assertEqual('failed', json.loads(state.read_text())['outcome'])
        self.assertFalse(any(path.endswith('/dispatches') for path, _ in self.api.calls))

    def test_interrupted_build_still_requires_build_artifact_reconciliation(self):
        self.api.new_run('release.yml', 'op-test')
        self.api.new_run('windows-test-check.yml', 'op-test')
        self.api.runs['release.yml'][0]['conclusion'] = 'failure'
        self.api.jobs[20][0].update(id=42, conclusion='failure',
                                    steps=[{'status': 'in_progress', 'conclusion': None}])
        with self.assertRaisesRegex(ValueError, 'Windows candidate build failed: .*/runs/20'):
            self.fetch()
        self.assertFalse(self.dist.exists())
        state = Path(self.temp.name) / 'operation.json'
        self.assertEqual('failed', json.loads(state.read_text())['outcome'])

    def test_forged_run_identity_is_refused(self):
        for field, value in [('head_sha', 'b' * 40), ('head_branch', 'main'), ('event', 'push'),
                             ('path', '.github/workflows/other.yml'), ('display_title', 'Windows release v0.7.7 [operation:op-test]')]:
            with self.subTest(field=field):
                self.api = FakeGitHub(ROOT)
                (Path(self.temp.name) / 'operation.json').unlink(missing_ok=True)
                self.api.new_run('release.yml', 'op-test')
                self.api.runs['release.yml'][0][field] = value
                with self.assertRaisesRegex(ValueError, 'identity differs|not a candidate'):
                    self.fetch()

    def test_missing_or_skipped_native_job_is_not_evidence(self):
        self.fetch()
        self.api.jobs[20][0]['conclusion'] = 'skipped'
        with self.assertRaisesRegex(ValueError, 'native/build/suite'):
            windows.verify(self.api, ROOT, self.dist, TAG, SHA, REF)

    def test_every_windows_suite_shard_must_be_terminal_success(self):
        self.api.new_run('windows-test-check.yml')
        run = self.api.runs['windows-test-check.yml'][0]
        self.api.jobs[10].extend(
            {'name': f'Test (windows-2022, shard {index})',
             'status': 'completed', 'conclusion': 'success'}
            for index in range(1, 4))
        windows.successful(self.api, run)
        for index in range(4):
            for status, conclusion in [('in_progress', None), ('completed', 'failure'),
                                       ('completed', 'skipped'), ('completed', 'cancelled')]:
                with self.subTest(shard=index, status=status, conclusion=conclusion):
                    job = self.api.jobs[10][index]
                    job.update(status=status, conclusion=conclusion)
                    with self.assertRaisesRegex(ValueError, 'native/build/suite'):
                        windows.successful(self.api, run)
                    job.update(status='completed', conclusion='success')

    def test_cohort_bytes_and_source_sbom_cannot_drift(self):
        self.api.payloads['ocideck-windows-x64-setup-0.7.7.exe'] = b'tampered'
        with self.assertRaisesRegex(ValueError, 'cohort bytes'):
            self.fetch()
        self.assertFalse(self.dist.exists())
        self.api = FakeGitHub(ROOT)
        (Path(self.temp.name) / 'operation.json').unlink(missing_ok=True)
        self.fetch()
        (self.dist / 'ocideck-0.7.7.cdx.json').write_bytes(b'tampered')
        with self.assertRaisesRegex(ValueError, 'SBOM bytes'):
            windows.verify(self.api, ROOT, self.dist, TAG, SHA, REF)

    def test_unsafe_extra_zip_member_is_refused(self):
        self.api.extra = [('../escape.exe', b'evil')]
        with self.assertRaisesRegex(ValueError, 'unsafe Windows artifact'):
            self.fetch()
        self.assertFalse(self.dist.exists())

    def test_expired_artifact_and_wrong_sbom_version_are_refused(self):
        self.api.artifacts[0]['expired'] = True
        with self.assertRaisesRegex(ValueError, 'missing or ambiguous'):
            self.fetch()
        self.api = FakeGitHub(ROOT)
        self.api.files['sbom/ocideck.cdx.json'] = b'{"metadata":{"component":{"version":"old"}}}'
        with self.assertRaisesRegex(ValueError, 'SBOM version'):
            self.fetch()

    def test_interruption_cancels_only_own_nonce_not_foreign_pending_suite(self):
        self.api.new_run('windows-test-check.yml')
        foreign = self.api.runs['windows-test-check.yml'][0]
        foreign.update(id=1, status='in_progress', conclusion=None)
        original = self.api.data
        def pending(path, payload=None):
            result = original(path, payload)
            if payload is not None and path.endswith('/dispatches'):
                for values in self.api.runs.values():
                    for run in values:
                        if windows.owned_run(run, 'op-test'):
                            run.update(status='in_progress', conclusion=None)
                if 'windows-test-check.yml/dispatches' in path:
                    self.api.runs['windows-test-check.yml'].append(foreign)
                else:
                    # Interrupt after both POSTs, before either ID is bound.
                    raise KeyboardInterrupt
            return result
        with patch.object(self.api, 'data', side_effect=pending):
            with self.assertRaises(KeyboardInterrupt):
                self.fetch()
        cancellations = [path for path, _ in self.api.calls if path.endswith('/cancel')]
        self.assertEqual(['/actions/runs/10/cancel', '/actions/runs/20/cancel'], cancellations)
        self.assertEqual('in_progress', foreign['status'])
        self.assertIn(foreign, self.api.runs['windows-test-check.yml'])

    def test_cancel_wait_confirms_terminal_owned_runs_only(self):
        self.api.new_run('release.yml', 'op-test')
        self.api.new_run('windows-test-check.yml', 'someone-else')
        for runs in self.api.runs.values():
            runs[0]['status'], runs[0]['conclusion'] = 'in_progress', None
        original = self.api.data
        def cancel(path, payload=None):
            result = original(path, payload)
            if path == '/actions/runs/20/cancel':
                self.api.runs['release.yml'][0]['status'] = 'completed'
                self.api.runs['release.yml'][0]['conclusion'] = 'cancelled'
            return result
        state = Path(self.temp.name) / 'closed.json'
        state.write_text(json.dumps(dict(schema=1, operation_id='op-test', tag=TAG, sha=SHA, ref=REF, dispatch_intents=['release.yml'], closed=True, forge_run_id=123, controller_sha=SHA, selected_runs={})))
        with patch.object(self.api, 'data', side_effect=cancel):
            result = windows.cancel_owned(self.api, SHA, REF, 'op-test', wait=True, state=state, forge_run_id=123, controller_sha=SHA)
        self.assertTrue(result['terminal'])
        self.assertEqual([20], [run['id'] for run in result['runs']])
        self.assertFalse(any(path == '/actions/runs/10/cancel' for path, _ in self.api.calls))
        self.assertEqual('in_progress', self.api.runs['windows-test-check.yml'][0]['status'])

    def test_dispatch_intent_survives_lost_response_and_prevents_second_post(self):
        original = self.api.data
        posts = []
        def lost(path, payload=None):
            if payload is not None and path.endswith('/dispatches'):
                saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
                self.assertIn('windows-test-check.yml', saved['dispatch_intents'])
                posts.append(path)
                raise ValueError('lost dispatch response')
            return original(path, payload)
        with patch.object(self.api, 'data', side_effect=lost):
            with self.assertRaisesRegex(ValueError, 'lost dispatch response'):
                self.fetch()
            with self.assertRaisesRegex(ValueError, 'closed'):
                self.fetch()
        self.assertEqual(1, len(posts))

    def test_empty_or_incomplete_registration_never_proves_stop(self):
        self.assertTrue(windows.owned_status(self.api, SHA, REF, 'op-test')['unknown'])
        self.api.new_run('release.yml', 'op-test')
        self.assertFalse(windows.cancel_owned(self.api, SHA, REF, 'op-test')['terminal'])
        state = Path(self.temp.name) / 'closed.json'
        saved = dict(schema=1, operation_id='op-test', tag=TAG, sha=SHA, ref=REF, dispatch_intents=[], closed=False, forge_run_id=123, controller_sha=SHA, selected_runs={})
        state.write_text(json.dumps(saved))
        self.assertTrue(windows.owned_status(self.api, SHA, REF, 'op-test', state, 123, SHA)['unknown'])
        saved['closed'] = True
        state.write_text(json.dumps(saved))
        self.assertTrue(windows.owned_status(self.api, SHA, REF, 'op-test', state, 123, SHA)['terminal'])
        saved['sha'] = 'b' * 40
        state.write_text(json.dumps(saved))
        with self.assertRaisesRegex(ValueError, 'identity differs'):
            windows.owned_status(self.api, SHA, REF, 'op-test', state, 123, SHA)

    def test_closed_journal_proves_reused_green_runs_without_owned_dispatch(self):
        for workflow in windows.WORKFLOWS:
            self.api.new_run(workflow)
        state = Path(self.temp.name) / 'closed.json'
        state.write_text(json.dumps(dict(schema=1, operation_id='op-test', tag=TAG,
            sha=SHA, ref=REF, dispatch_intents=[], closed=True, forge_run_id=123,
            controller_sha=SHA, selected_runs={'release.yml': 20, 'windows-test-check.yml': 10})))
        result = windows.owned_status(self.api, SHA, REF, 'op-test', state, 123, SHA)
        self.assertTrue(result['terminal'])
        self.assertFalse(result['unknown'])
        self.assertTrue(result['selected_verified'])
        self.assertEqual([], result['runs'])

    def foreign_history(self, suite_status='completed', suite_conclusion='success'):
        foreign = {}
        for number, workflow in enumerate(windows.WORKFLOWS, 1):
            self.api.new_run(workflow, 'previous-operation')
            run = self.api.runs[workflow][0]
            run['id'] = number
            if workflow == 'windows-test-check.yml':
                run.update(status=suite_status, conclusion=suite_conclusion)
            foreign[workflow] = copy.deepcopy(run)
        original = self.api.data
        def preserve(path, payload=None):
            result = original(path, payload)
            if payload is not None and path.endswith('/dispatches'):
                for workflow in windows.WORKFLOWS:
                    if '/' + workflow + '/dispatches' in path:
                        self.api.runs[workflow].append(copy.deepcopy(foreign[workflow]))
            return result
        self.api.data = preserve
        return foreign

    def assert_foreign_history_unchanged(self, foreign):
        for workflow, original in foreign.items():
            self.assertEqual([original], [run for run in self.api.runs[workflow] if run['id'] == original['id']])
        self.assertFalse(any(path.endswith('/cancel') for path, _ in self.api.calls))

    def test_new_operation_ignores_another_operations_cancelled_suite_and_green_build(self):
        foreign = self.foreign_history(suite_conclusion='cancelled')
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, self.fetch())
        posts = [(path, body) for path, body in self.api.calls if body is not None]
        self.assertEqual(2, len(posts))
        self.assertTrue(all(body['inputs']['operation_id'] == 'op-test' for _, body in posts))
        self.assert_foreign_history_unchanged(foreign)

    def test_new_operation_never_silently_adopts_another_operations_green_children(self):
        foreign = self.foreign_history()
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, self.fetch())
        self.assertEqual(2, sum(body is not None for _, body in self.api.calls))
        self.assert_foreign_history_unchanged(foreign)

    def test_new_operation_does_not_wait_for_another_operations_pending_child(self):
        foreign = self.foreign_history('in_progress', None)
        with patch.object(windows.time, 'sleep', side_effect=AssertionError('waited for a foreign child')):
            self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, self.fetch())
        self.assert_foreign_history_unchanged(foreign)

    def test_existing_operation_keeps_exact_selected_ids_despite_newer_same_marker_runs(self):
        for workflow in windows.WORKFLOWS:
            self.api.new_run(workflow, 'op-test')
            self.api.runs[workflow].append(dict(self.api.runs[workflow][0], id=self.api.runs[workflow][0]['id'] + 100))
        state = Path(self.temp.name) / 'operation.json'
        state.write_text(json.dumps(dict(schema=1, operation_id='op-test', tag=TAG, sha=SHA,
            ref=REF, dispatch_intents=list(windows.WORKFLOWS), closed=False, outcome='pending',
            forge_run_id=123, controller_sha=SHA, selected_runs={'release.yml': 20, 'windows-test-check.yml': 10})))
        result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test', state, 123, SHA)
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, result)
        self.assertFalse(any(body is not None for _, body in self.api.calls))

    def test_ambiguous_current_operation_never_chooses_latest_or_dispatches(self):
        self.api.new_run('windows-test-check.yml', 'op-test')
        self.api.runs['windows-test-check.yml'].append(dict(self.api.runs['windows-test-check.yml'][0], id=11))
        with self.assertRaisesRegex(ValueError, 'unavailable or ambiguous'):
            self.fetch()
        self.assertFalse(any(body is not None for _, body in self.api.calls))

    def test_foreign_history_cannot_resolve_a_current_operations_unknown_dispatch_intent(self):
        foreign = self.foreign_history()
        state = Path(self.temp.name) / 'operation.json'
        state.write_text(json.dumps(dict(schema=1, operation_id='op-test', tag=TAG, sha=SHA,
            ref=REF, dispatch_intents=['windows-test-check.yml'], closed=False, outcome='pending',
            forge_run_id=123, controller_sha=SHA, selected_runs={})))
        with self.assertRaisesRegex(ValueError, 'dispatch outcome unknown'):
            windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test', state, 123, SHA)
        self.assertFalse(any(body is not None for _, body in self.api.calls))
        self.assert_foreign_history_unchanged(foreign)

    def test_cancel_deadline_bounds_slow_api_and_never_claims_terminal(self):
        clock = [0.0]
        calls = []
        def slow_data(path, payload=None):
            remaining = self.api.deadline - clock[0]
            calls.append((path, remaining))
            clock[0] += min(250, remaining)
            if remaining < 250:
                raise TimeoutError('request reached deadline')
            return {'workflow_runs': []}
        with patch.object(windows.time, 'monotonic', side_effect=lambda: clock[0]), \
             patch.object(windows.time, 'sleep', side_effect=lambda seconds: clock.__setitem__(0, clock[0] + seconds)), \
             patch.object(self.api, 'data', side_effect=slow_data):
            result = windows.cancel_owned(self.api, SHA, REF, 'op-test', wait=True)
        self.assertEqual(900, clock[0])
        self.assertFalse(result['terminal'])
        self.assertTrue(result['unknown'])
        self.assertTrue(calls)
        self.assertFalse(hasattr(self.api, 'deadline'))

    def pending_fetch(self):
        original = self.api.data
        def pending(path, payload=None):
            result = original(path, payload)
            if payload is not None and path.endswith('/dispatches'):
                for values in self.api.runs.values():
                    for run in values:
                        run.update(status='in_progress', conclusion=None)
            return result
        with patch.object(self.api, 'data', side_effect=pending), \
             patch.object(windows.time, 'sleep', side_effect=AssertionError('held runner after binding IDs')):
            result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                Path(self.temp.name) / 'operation.json', 123, SHA)
        return result

    def test_immediate_handoff_preserves_pending_ids_without_cancel_or_close(self):
        self.assertEqual('pending', self.pending_fetch()['status'])
        saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        self.assertFalse(saved['closed'])
        self.assertEqual('pending', saved['outcome'])
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, saved['selected_runs'])
        self.assertFalse(self.dist.exists())
        self.assertFalse(any(path.endswith('/cancel') for path, _ in self.api.calls))
        proof = windows.owned_status(self.api, SHA, REF, 'op-test', Path(self.temp.name) / 'operation.json', 123, SHA)
        self.assertFalse(proof['unknown'])
        self.assertFalse(proof['terminal'])
        self.assertFalse(proof['selected_verified'])

    def test_restarting_after_handoff_only_observes_the_same_native_runs(self):
        first = self.pending_fetch()
        self.api.calls.clear()
        self.assertEqual(first, self.pending_fetch())
        self.assertFalse(any(body is not None for _, body in self.api.calls))

    def test_newly_dispatched_run_may_be_missing_from_first_listing(self):
        original = self.api.data
        missing = [False]
        clock = [0.0]
        def delayed(path, payload=None):
            result = original(path, payload)
            if payload is not None and path.endswith('/dispatches'):
                for values in self.api.runs.values():
                    for run in values:
                        run.update(status='in_progress', conclusion=None)
            dispatched = sum(body is not None and name.endswith('/dispatches') for name, body in self.api.calls)
            if dispatched == 2 and '/runs?' in path and not missing[0]:
                missing[0] = True
                return {'workflow_runs': []}
            return result
        def visible_after_wait(seconds):
            clock[0] += seconds
            saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
            self.assertFalse(saved['closed'])
            self.assertEqual(['windows-test-check.yml', 'release.yml'], saved['dispatch_intents'])
            for values in self.api.runs.values():
                for run in values:
                    run.update(status='completed', conclusion='success')
        with patch.object(self.api, 'data', side_effect=delayed), \
             patch.object(windows.time, 'monotonic', side_effect=lambda: clock[0]), \
             patch.object(windows.time, 'sleep', side_effect=visible_after_wait):
            result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                Path(self.temp.name) / 'operation.json', 123, SHA)
        self.assertTrue(missing[0])
        self.assertEqual(30, clock[0])
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, result)
        self.assertEqual(2, sum(body is not None and path.endswith('/dispatches') for path, body in self.api.calls))
        self.assertFalse(any(path.endswith('/cancel') for path, _ in self.api.calls))

    def test_missing_visibility_reaches_pending_without_losing_known_run_ids(self):
        original = self.api.data
        clock = [0.0]
        def invisible(path, payload=None):
            result = original(path, payload)
            dispatched = sum(body is not None and name.endswith('/dispatches') for name, body in self.api.calls)
            if dispatched == 2 and '/runs?' in path and 'windows-test-check.yml' in path:
                return {'workflow_runs': []}
            if payload is not None and path.endswith('/dispatches'):
                for values in self.api.runs.values():
                    for run in values:
                        run.update(status='in_progress', conclusion=None)
            return result
        with patch.object(self.api, 'data', side_effect=invisible), \
             patch.object(windows.time, 'monotonic', side_effect=lambda: clock[0]), \
             patch.object(windows.time, 'sleep', side_effect=lambda seconds: clock.__setitem__(0, clock[0] + seconds)):
            result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                Path(self.temp.name) / 'operation.json', 123, SHA)
        self.assertEqual('pending', result['status'])
        saved = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        self.assertFalse(saved['closed'])
        self.assertEqual({'release.yml': 20}, saved['selected_runs'])
        self.assertEqual(20 * 60, clock[0])
        self.assertFalse(any(path.endswith('/cancel') for path, _ in self.api.calls))

    def test_ambiguous_or_wrong_identity_is_not_missing_visibility(self):
        for invalid in ('duplicate', 'wrong_sha'):
            self.api = FakeGitHub(ROOT)
            self.api.new_run('release.yml', 'op-test')
            if invalid == 'duplicate':
                self.api.runs['release.yml'].append(dict(self.api.runs['release.yml'][0], id=21))
            else:
                self.api.runs['release.yml'][0]['head_sha'] = 'b' * 40
            saved = dict(operation_id='op-test', tag=TAG, selected_runs={})
            with self.subTest(invalid=invalid), self.assertRaisesRegex(ValueError, 'unavailable or ambiguous|identity differs'):
                windows.selected_runs(self.api, SHA, REF, saved, allow_missing=True)

    def test_collect_preserves_bound_ids_when_a_listing_temporarily_loses_one(self):
        self.pending_fetch()
        previous = (Path(self.temp.name) / 'operation.json').read_bytes()
        self.api.calls.clear()
        original = self.api.data
        clock = [0.0]
        def invisible(path, payload=None):
            result = original(path, payload)
            return {'workflow_runs': []} if 'release.yml/runs?' in path else result
        import release_channel_controller as control
        with patch.object(control, 'Forgejo'), patch.object(control, 'continuation_state', return_value=previous), \
             patch.object(self.api, 'data', side_effect=invisible), \
             patch.object(windows.time, 'monotonic', side_effect=lambda: clock[0]), \
             patch.object(windows.time, 'sleep', side_effect=lambda seconds: clock.__setitem__(0, clock[0] + seconds)):
            result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                Path(self.temp.name) / 'continuation.json', 124, SHA, True, 123, 'attempt-1')
        self.assertEqual('pending', result['status'])
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, result['selected_runs'])
        self.assertFalse(any(payload is not None for _, payload in self.api.calls))

    def test_collect_uses_original_ids_after_pending_without_any_mutation(self):
        self.pending_fetch()
        original = (Path(self.temp.name) / 'operation.json').read_bytes()
        for values in self.api.runs.values():
            values[0].update(status='completed', conclusion='success')
            values.append(dict(values[0], id=values[0]['id'] + 100, status='in_progress', conclusion=None))
        self.api.calls.clear()
        import release_channel_controller as control
        with patch.object(control, 'Forgejo'), patch.object(control, 'continuation_state', return_value=original) as proof:
            result = windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                Path(self.temp.name) / 'continuation.json', 124, SHA, True, 123, 'attempt-1')
        self.assertEqual({'release.yml': 20, 'windows-test-check.yml': 10}, result)
        self.assertEqual((123, 124, 'attempt-1'), proof.call_args.args[-3:])
        self.assertFalse(any(payload is not None for _, payload in self.api.calls))
        saved = json.loads((Path(self.temp.name) / 'continuation.json').read_text())
        self.assertEqual(124, saved['forge_run_id'])
        self.assertEqual('completed', saved['outcome'])

    def test_collect_unknown_dispatch_never_posts(self):
        self.pending_fetch()
        original = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        original['selected_runs'].pop('release.yml')
        self.api.calls.clear()
        import release_channel_controller as control
        with patch.object(control, 'Forgejo'), patch.object(control, 'continuation_state', return_value=json.dumps(original).encode()):
            with self.assertRaisesRegex(ValueError, 'dispatch remains unknown'):
                windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                    Path(self.temp.name) / 'continuation.json', 124, SHA, True, 123, 'attempt-1')
        self.assertFalse(any(payload is not None for _, payload in self.api.calls))

    def test_cli_collect_reaches_readonly_continuation_not_verify(self):
        arguments = ['release_windows_candidate.py', 'collect', '--tag', TAG, '--sha', SHA, '--ref', REF,
            '--root', str(ROOT), '--dist', str(self.dist), '--state', str(Path(self.temp.name) / 'state.json'),
            '--operation-id', 'op-test', '--forge-run-id', '124', '--controller-sha', SHA,
            '--previous-run-id', '123', '--attempt-id', 'attempt-1']
        with patch.object(sys, 'argv', arguments), patch.object(windows, 'GitHub', return_value=self.api), \
             patch.object(windows, 'fetch', return_value={'status': 'pending'}) as fetch, \
             patch.object(windows, 'verify') as verify:
            self.assertEqual(0, windows.main())
        self.assertEqual((True, 123, 'attempt-1'), fetch.call_args.args[-3:])
        verify.assert_not_called()

    def test_changed_persisted_identity_is_refused_before_collect_mutation(self):
        self.pending_fetch()
        original = json.loads((Path(self.temp.name) / 'operation.json').read_text())
        original['sha'] = 'b' * 40
        self.api.calls.clear()
        import release_channel_controller as control
        with patch.object(control, 'Forgejo'), patch.object(control, 'continuation_state', return_value=json.dumps(original).encode()):
            with self.assertRaisesRegex(ValueError, 'journal identity differs'):
                windows.fetch(self.api, ROOT, self.dist, TAG, SHA, REF, 'op-test',
                    Path(self.temp.name) / 'continuation.json', 124, SHA, True, 123, 'attempt-1')
        self.assertFalse(any(payload is not None for _, payload in self.api.calls))

    def test_transport_keeps_credentials_and_signed_urls_out_of_arguments(self):
        secret = 'token-private'
        signed_url = 'https://production.blob.core.windows.net/archive?credential=private'
        seen = []
        def curl(command, **kwargs):
            seen.append((command, kwargs['input']))
            self.assertNotIn(secret, ' '.join(command))
            self.assertNotIn(signed_url, ' '.join(command))
            output = Path(command[command.index('--output') + 1])
            output.write_bytes(b'archive')
            if '--dump-header' in command:
                Path(command[command.index('--dump-header') + 1]).write_text('HTTP/2 302\nLocation: ' + signed_url + '\n')
                return SimpleNamespace(returncode=0, stdout=b'302')
            return SimpleNamespace(returncode=0, stdout=b'200')
        with patch.dict(os.environ, {'GH_DISPATCH_TOKEN': secret}), patch.object(windows.subprocess, 'run', side_effect=curl):
            api = windows.GitHub()
            api.download(99, Path(self.temp.name) / 'artifact.zip')
        self.assertIn(secret.encode(), seen[0][1])
        self.assertNotIn(secret.encode(), seen[1][1])
        self.assertIn(signed_url.encode(), seen[1][1])


if __name__ == '__main__':
    unittest.main()
