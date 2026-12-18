"""Offline fault tests for one release operation; no dispatch reaches a forge."""
from concurrent.futures import ThreadPoolExecutor
import json
import io
from pathlib import Path
import sys
import tempfile
import threading
from urllib.parse import unquote
from types import SimpleNamespace
import unittest
import zipfile
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tool'))
import release_channel_controller as control


class ExactRefResponseTest(unittest.TestCase):
    def test_real_forgejo_list_response_and_encoded_branch(self):
        api = object.__new__(control.Forgejo)
        api.request = lambda _: [{'ref': 'refs/heads/codex/base', 'object': {'sha': 'a' * 40}}]
        self.assertEqual(api.get('/git/refs/heads/codex%2Fbase')['object']['sha'], 'a' * 40)

    def test_empty_prefix_matches_and_ambiguous_response_rejected(self):
        api = object.__new__(control.Forgejo)
        exact = {'ref': 'refs/heads/main', 'object': {'sha': 'a' * 40}}
        for response in ([], [dict(exact, ref='refs/heads/main-old')], [exact, exact]):
            api.request = lambda _, value=response: value
            with self.subTest(response=response), self.assertRaises(ValueError):
                api.get('/git/refs/heads/main')


class FakeForge:
    def __init__(self, run=None):
        self.run = run
        self.posts = []
        self.branches = {}
        self.jobs = [{'name': 'build', 'status': 'success', 'started_at': 'now', 'completed_at': 'later'}]

    def get(self, path):
        if path == '':
            return {'permissions': {'push': True}}
        if path.startswith('/actions/runners?'):
            return [{'status': 'active', 'labels': ['docker']}]
        if path.startswith('/actions/secrets?'):
            return [{'name': 'GH_DISPATCH_TOKEN'}]
        if path.startswith('/git/refs/heads/codex%2F'):
            return {'object': {'sha': 'a' * 40}}
        if path == '/git/refs/heads/main':
            return {'ref': 'refs/heads/main', 'object': {'sha': 'b' * 40}}
        if path.startswith('/branches/'):
            return self.branches[unquote(path.removeprefix('/branches/'))]
        if path.startswith('/actions/runs?'):
            return {'workflow_runs': [] if self.run is None else [{'id': self.run['id']}]}
        if path.endswith('/jobs'):
            return self.jobs
        if path.endswith('/artifacts'):
            return [{'id': 7, 'name': 'windows-operation-ab12cd34', 'expired': False}]
        return self.run

    def artifact(self, _artifact_id):
        state = dict(schema=1, operation_id='ab12cd34', tag='v0.7.7', sha='a' * 40,
                     ref='codex/release-candidate-v0.7.7-' + 'a' * 40,
                     dispatch_intents=[], closed=True, forge_run_id=42,
                     controller_sha='b' * 40, selected_runs={})
        output = io.BytesIO()
        with zipfile.ZipFile(output, 'w') as archive:
            archive.writestr('windows-operation.json', json.dumps(state))
        return output.getvalue()

    def post(self, path, payload):
        self.posts.append((path, payload))
        if path.endswith('/cancel'):
            self.run['status'] = 'cancelled'
        return None

    def branch_mutation(self, path, method, payload=None, expected=201):
        if method == 'POST':
            name = payload['new_branch_name']
            if name in self.branches:
                raise ValueError('Forgejo branch HTTP 409')
            branch = {'name': name, 'commit': {'id': payload['old_ref_name']}}
            self.branches[name] = branch
            return branch
        name = unquote(path.removeprefix('/branches/'))
        del self.branches[name]
        return None


class ControllerTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.args = SimpleNamespace(state_dir=Path(self.temp.name), tag='v0.7.7', sha='a' * 40,
            controller_sha='b' * 40, channel='web', operation_id='ab12cd34')
        workflow = patch.object(control.release_channel_control, 'pinned_workflow_digest', return_value='e' * 64)
        workflow.start()
        self.addCleanup(workflow.stop)
        self.wanted = control.identity(self.args)

    def reserve_claimed(self, api):
        control.reserve(self.args)
        control.claim(self.args, api, self.wanted)

    def run_info(self, status='running', **inputs):
        values = {'operation_id': self.args.operation_id, 'tag': self.args.tag,
            'source_sha': self.args.sha, 'frozen_ref': self.wanted['frozen_ref'],
            'channel': self.args.channel}
        values.update(inputs)
        return {'id': 42, 'workflow_id': control.WORKFLOW,
            'commit_sha': self.args.controller_sha, 'prettyref': 'main',
            'trigger_event': 'workflow_dispatch',
            'event_payload': json.dumps({'inputs': values, 'ref': 'main'}),
            'status': status, 'created': '2026-11-03T08:00:00Z',
            'updated': '2026-11-03T08:01:00Z', 'started': '2026-11-03T08:00:05Z',
            'stopped': '2026-11-03T08:01:00Z', 'duration': 55}

    def test_rehearsal_or_ambiguous_mode_cannot_match_a_production_operation(self):
        for flag in (True, 'true', '', 0, 'unknown', None):
            with self.subTest(flag=flag):
                run = self.run_info('success', rehearsal=flag)
                self.assertFalse(control.run_matches(run, self.wanted))
                with self.assertRaisesRegex(ValueError, 'conflicting release identity'):
                    control.runs(FakeForge(run), self.wanted)
        for flag in (False, 'false'):
            self.assertTrue(control.run_matches(self.run_info(rehearsal=flag), self.wanted))
        self.assertTrue(control.run_matches(self.run_info(), self.wanted))

    def test_unknown_capability_never_reserves_or_dispatches(self):
        api = FakeForge()
        original = api.get
        api.get = lambda path: (_ for _ in ()).throw(ValueError('HTTP 403')) if path == '' else original(path)
        with self.assertRaisesRegex(ValueError, 'capability metadata unavailable'):
            control.start(self.args, api)
        self.assertFalse(api.posts)
        self.assertFalse(api.branches)
        self.assertFalse(control.operation_path(self.args).exists())

    def test_start_persists_identity_before_one_dispatch(self):
        api = FakeForge()
        original = api.post
        def post(path, payload):
            self.assertEqual(self.wanted, control.read_operation(self.args))
            self.assertEqual('started', control.release_journal.read(
                self.args.state_dir / self.args.tag / 'web.json')['events'][-1]['state'])
            return original(path, payload)
        api.post = post
        control.start(self.args, api)
        self.assertEqual(1, len(api.posts))
        self.assertEqual(self.args.operation_id, api.posts[0][1]['inputs']['operation_id'])
        self.assertEqual('docker', api.posts[0][1]['inputs']['verification_runner'])
        with self.assertRaisesRegex(ValueError, 'already reserved'):
            control.start(self.args, api)
        self.assertEqual(1, len(api.posts))

    def test_parallel_package_dispatch_waits_for_exact_tar_build_not_its_consumer(self):
        self.args.channel = 'linux-appimage'
        self.args.reuse_linux_bundle = True
        tar = SimpleNamespace(**dict(vars(self.args), channel='linux-tar',
                                     operation_id='tar-seed', reuse_linux_bundle=False))
        api = FakeForge(self.run_info(channel='linux-tar', operation_id='tar-seed'))
        with self.assertRaisesRegex(ValueError, 'populate'):
            control.start(self.args, api)
        control.reserve(tar)
        api.jobs = [{'name': 'build', 'status': 'running'}]
        with self.assertRaisesRegex(ValueError, 'wait for'):
            control.start(self.args, api)
        self.assertFalse(api.posts)
        self.assertFalse(control.operation_path(self.args).exists())
        api.jobs = [{'name': 'build', 'status': 'success'}, {'name': 'consumer-tar', 'status': 'running'}]
        control.start(self.args, api)
        self.assertEqual(api.posts[0][1]['inputs']['bundle_cache_only'], 'true')
        self.args.reuse_linux_bundle = False
        wanted = control.read_operation(self.args)
        self.assertTrue(control.run_matches(self.run_info(bundle_cache_only=True), wanted))
        self.assertFalse(control.run_matches(self.run_info(), wanted))

    def test_parallel_package_dispatches_split_checks_with_identical_idle_inventory(self):
        tar = SimpleNamespace(**dict(vars(self.args), channel='linux-tar', operation_id='tar-seed'))
        control.reserve(tar)
        api = FakeForge(self.run_info(channel='linux-tar', operation_id=tar.operation_id))
        original = api.get
        api.get = lambda path: ([{'status': 'idle', 'labels': ['linux-serial']},
                                 {'status': 'idle', 'labels': ['ocideck-appimage']}]
                                + original(path) if path.startswith('/actions/runners?') else original(path))
        channels = ('linux-appimage', 'linux-deb', 'linux-rpm')
        requests = [SimpleNamespace(**dict(vars(self.args), channel=name, operation_id=name,
                                           reuse_linux_bundle=True)) for name in channels]
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(lambda args: control.start(args, api), requests))
        sent = [payload['inputs'] for _, payload in api.posts]
        self.assertEqual(len(sent), 3)
        self.assertTrue(all(item['bundle_cache_only'] == 'true' for item in sent))
        self.assertEqual({item['channel']: item['verification_runner'] for item in sent},
                         {'linux-appimage': 'ocideck-appimage', 'linux-deb': 'docker', 'linux-rpm': 'docker'})

    def test_offline_appimage_runner_after_dispatch_does_not_duplicate_build(self):
        self.args.channel = 'linux-appimage'
        runner = {'status': 'idle', 'labels': ['ocideck-appimage']}
        api = FakeForge()
        original = api.get
        api.get = lambda path: ([runner] + original(path)
                                if path.startswith('/actions/runners?') else original(path))
        control.start(self.args, api)
        inputs = api.posts[0][1]['inputs']
        self.assertEqual('ocideck-appimage', inputs['verification_runner'])
        api.run = self.run_info('running', **inputs)
        api.jobs.append({'name': 'consumer-appimage', 'status': 'waiting'})
        runner['status'] = 'offline'
        observed = control.hervat(self.args, api)
        self.assertEqual([42], [run['id'] for run in observed['runs']])
        self.assertEqual('unproven', observed['build_metadata'])
        self.assertEqual(1, len(api.posts))

    def test_windows_continuation_can_use_idle_serial_runner(self):
        self.args.channel = 'windows'
        self.wanted = control.identity(self.args)
        api = FakeForge()
        self.reserve_claimed(api)
        original = api.get
        api.get = lambda path: ([{'status': 'idle', 'labels': ['linux-serial']}]
                                if path.startswith('/actions/runners?') else original(path))
        previous = {'id': 42, 'status': 'success', 'outcome': 'pending',
                    'inputs': {'verification_runner': 'docker'}}
        upstream = json.dumps({'selected_runs': {'release.yml': 6, 'windows-test-check.yml': 7}})
        with patch.object(control, 'windows_state', return_value=upstream), \
             patch.object(control, 'status', return_value={'runs': [previous]}):
            control.continue_attempt(self.args, api, {'runs': [previous]})
        inputs = api.posts[-1][1]['inputs']
        self.assertEqual('linux-serial', inputs['verification_runner'])
        self.assertEqual('42', inputs['previous_run_id'])

    def test_reservation_serializes_same_operation_before_file_exists(self):
        original = control.release_channel.immutable_write
        def overlap(path, content):
            with self.assertRaisesRegex(ValueError, 'locked'):
                control.reserve(self.args)
            return original(path, content)
        with patch.object(control.release_channel, 'immutable_write', side_effect=overlap):
            control.reserve(self.args)
        with self.assertRaisesRegex(ValueError, 'already reserved'):
            control.reserve(self.args)

    def test_resume_reuses_reservation_after_read_failure_before_claim(self):
        api = FakeForge()
        original_get = api.get

        def unavailable(path):
            if path.startswith('/actions/runs?'):
                raise TimeoutError('Pawprint read timed out')
            return original_get(path)

        with patch.object(api, 'get', side_effect=unavailable):
            with self.assertRaisesRegex(TimeoutError, 'read timed out'):
                control.start(self.args, api)
        operation = control.operation_path(self.args)
        reserved = operation.read_bytes()
        self.assertFalse(control.claim_path(self.args, 'intent').exists())
        self.assertEqual([], api.posts)
        self.assertEqual({}, api.branches)

        original_post = api.post

        def accepted(path, payload):
            self.assertEqual(self.args.operation_id, payload['inputs']['operation_id'])
            original_post(path, payload)
            api.run = self.run_info()

        with patch.object(api, 'post', side_effect=accepted):
            observed = control.hervat(self.args, api)
            self.assertEqual([42], [run['id'] for run in observed['runs']])
            control.hervat(self.args, api)
        self.assertEqual(reserved, operation.read_bytes())
        self.assertEqual(1, len(api.posts))

    def test_simultaneous_resume_cannot_make_a_second_dispatch(self):
        api = FakeForge()
        control.reserve(self.args)
        original_claim = api.branch_mutation

        def claim_with_overlap(*args, **kwargs):
            with self.assertRaisesRegex(ValueError, 'locked'):
                control.hervat(self.args, api)
            return original_claim(*args, **kwargs)

        with patch.object(api, 'branch_mutation', side_effect=claim_with_overlap):
            control.hervat(self.args, api)
        self.assertEqual(1, len(api.branches))
        self.assertEqual(1, len(api.posts))

    def test_lost_post_and_empty_listing_never_redispatch(self):
        api = FakeForge()
        def lost(*_):
            raise ValueError('lost response')
        api.post = lost
        with self.assertRaisesRegex(ValueError, 'lost response'):
            control.start(self.args, api)
        with self.assertRaisesRegex(ValueError, 'unknown'):
            control.hervat(self.args, api)
        with self.assertRaisesRegex(ValueError, 'unknown'):
            control.stop(self.args, api)

    def test_main_moved_before_dispatch_keeps_reservation_without_post(self):
        api = FakeForge()
        original = api.get
        checks = 0
        def moved(path):
            nonlocal checks
            if path == '/git/refs/heads/main':
                checks += 1
                if checks == 2:
                    return {'ref': 'refs/heads/main', 'object': {'sha': 'c' * 40}}
            return original(path)
        api.get = moved
        with self.assertRaisesRegex(ValueError, 'main moved'):
            control.start(self.args, api)
        self.assertEqual([], api.posts)
        self.assertEqual(self.wanted, control.read_operation(self.args))

    def test_two_state_directories_share_one_remote_build_claim(self):
        api = FakeForge()
        control.start(self.args, api)
        second = SimpleNamespace(**vars(self.args))
        second.state_dir = self.args.state_dir / 'other-host'
        second.operation_id = 'other-op'
        with self.assertRaisesRegex(ValueError, '409'):
            control.start(second, api)
        self.assertEqual(1, len(api.posts))
        self.assertFalse(control.claim_path(second, 'owned').exists())

    def test_unknown_create_never_dispatches_or_claims_ownership(self):
        api = FakeForge()
        original = api.branch_mutation
        def lost(path, method, payload=None, expected=201):
            result = original(path, method, payload, expected)
            if method == 'POST':
                raise ValueError('lost 201 response')
            return result
        api.branch_mutation = lost
        with self.assertRaisesRegex(ValueError, 'lost 201'):
            control.start(self.args, api)
        self.assertTrue(control.claim_path(self.args, 'intent').is_file())
        self.assertFalse(control.claim_path(self.args, 'owned').exists())
        self.assertEqual([], api.posts)

    def test_unknown_delete_never_repeats_against_recreated_claim(self):
        api = FakeForge(self.run_info('success'))
        self.reserve_claimed(api)
        original = api.branch_mutation
        def lost(path, method, payload=None, expected=201):
            result = original(path, method, payload, expected)
            if method == 'DELETE':
                raise ValueError('lost 204 response')
            return result
        api.branch_mutation = lost
        with self.assertRaisesRegex(ValueError, 'lost 204'):
            control.hervat(self.args, api)
        branch = control.claim_name(self.wanted)
        api.branches[branch] = {'name': branch, 'commit': {'id': self.args.controller_sha}}
        with self.assertRaisesRegex(ValueError, 'never repeat DELETE'):
            control.hervat(self.args, api)
        self.assertIn(branch, api.branches)

    def test_concurrent_release_claim_cannot_delete_recreated_same_sha(self):
        api = FakeForge()
        self.reserve_claimed(api)
        entered = threading.Event()
        proceed = threading.Event()
        original_get = api.get
        deletions = []
        original_mutation = api.branch_mutation
        def paused_get(path):
            if path.startswith('/branches/'):
                entered.set()
                # The test owns this barrier. Release it in finally rather
                # than racing a second thread's join timeout on slow fsync.
                proceed.wait()
            return original_get(path)
        def mutation(path, method, payload=None, expected=201):
            if method == 'DELETE':
                deletions.append(path)
            return original_mutation(path, method, payload, expected)
        api.get = paused_get
        api.branch_mutation = mutation
        outcomes = []
        def release():
            try:
                control.release_claim(self.args, api, self.wanted)
                outcomes.append('released')
            except ValueError as error:
                outcomes.append(str(error))
        first = threading.Thread(target=release)
        second = threading.Thread(target=release)
        first.start()
        try:
            self.assertTrue(entered.wait(60))
            second.start()
            second.join(60)
            self.assertFalse(second.is_alive())
        finally:
            proceed.set()
            # Finish actual filesystem writes before TemporaryDirectory
            # cleanup, including when a preceding assertion failed.
            first.join()
            if second.ident is not None:
                second.join()
        self.assertFalse(first.is_alive() or second.is_alive())
        self.assertEqual(1, len(deletions))
        self.assertTrue(any('locked' in outcome for outcome in outcomes))
        branch = control.claim_name(self.wanted)
        api.branches[branch] = {'name': branch, 'commit': {'id': self.args.controller_sha}}
        control.release_claim(self.args, api, self.wanted)
        self.assertEqual(1, len(deletions))
        self.assertIn(branch, api.branches)

    def test_exact_reconciliation_and_history(self):
        api = FakeForge(self.run_info('success'))
        self.reserve_claimed(api)
        result = control.hervat(self.args, api)
        self.assertEqual('success', result['build_metadata'])
        self.assertEqual('unverified', result['artifact_bytes'])
        self.assertEqual('2026-11-03T08:00:05Z', result['runs'][0]['started'])
        self.assertEqual(55, result['runs'][0]['duration'])
        history = control.release_journal.read(self.args.state_dir / self.args.tag / 'web.json')['events']
        self.assertEqual(['started', 'completed', 'started', 'completed'], [e['state'] for e in history])
        self.assertEqual('build', history[-1]['phase'])

    def test_failed_job_keeps_first_error_and_times_without_claiming_bytes(self):
        api = FakeForge(self.run_info('failure'))
        api.jobs = [
            {'name': 'build', 'status': 'success', 'started_at': 'first', 'completed_at': 'second'},
            {'name': 'evidence', 'status': 'failure', 'started_at': 'third', 'completed_at': 'fourth'},
        ]
        self.reserve_claimed(api)
        result = control.hervat(self.args, api)
        self.assertEqual({'job': 'evidence', 'status': 'failure',
                          'started_at': 'third', 'completed_at': 'fourth'},
                         result['runs'][0]['first_error'])
        self.assertEqual('unproven', result['build_metadata'])
        self.assertEqual('unverified', result['artifact_bytes'])
        history = control.release_journal.read(self.args.state_dir / self.args.tag / 'web.json')['events']
        self.assertEqual('failed', history[-1]['state'])
        proof = next(iter(history[-1]['evidence']))
        self.assertEqual(result['runs'][0], json.loads(Path(proof).read_text()))

    def test_skipped_other_channels_are_not_first_errors(self):
        api = FakeForge(self.run_info('success'))
        api.jobs = [{'name': 'unused consumer', 'status': 'skipped'},
                    {'name': 'evidence', 'status': 'success'}]
        control.reserve(self.args)
        result = control.status(self.args, api)
        self.assertIsNone(result['runs'][0]['first_error'])

    def test_conflicting_id_fails_closed_and_does_not_cancel(self):
        api = FakeForge(self.run_info('running', source_sha='c' * 40))
        control.reserve(self.args)
        with self.assertRaisesRegex(ValueError, 'conflicting'):
            control.stop(self.args, api)
        self.assertEqual([], api.posts)

    def test_stop_only_exact_run_and_confirms_terminal(self):
        api = FakeForge(self.run_info())
        self.reserve_claimed(api)
        result = control.stop(self.args, api)
        self.assertEqual([(control.WORKFLOW and '/actions/runs/42/cancel', {})], api.posts)
        self.assertEqual('cancelled', result['runs'][0]['status'])
        self.assertEqual('cancelled', control.release_journal.read(
            self.args.state_dir / self.args.tag / 'web.json')['events'][-1]['state'])

    def test_post_race_wrong_controller_can_only_be_stopped_by_exact_nonce(self):
        run = self.run_info()
        run['commit_sha'] = 'c' * 40
        api = FakeForge(run)
        self.reserve_claimed(api)
        with self.assertRaisesRegex(ValueError, 'different run identity'):
            control.status(self.args, api)
        result = control.stop(self.args, api)
        self.assertEqual('cancelled', result['runs'][0]['status'])
        self.assertEqual('c' * 40, result['runs'][0]['controller_sha'])
        self.assertEqual(['/actions/runs/42/cancel'], [path for path, _ in api.posts])

    def test_status_is_read_only_when_unreserved(self):
        with self.assertRaisesRegex(ValueError, 'no saved operation'):
            control.status(self.args, FakeForge())
        self.assertFalse(self.args.state_dir.joinpath(self.args.tag).exists())

    def test_status_does_not_mutate_saved_journal(self):
        control.reserve(self.args)
        api = FakeForge(self.run_info())
        journal = self.args.state_dir / self.args.tag / 'web.json'
        before = journal.read_bytes()
        result = control.status(self.args, api)
        self.assertEqual(before, journal.read_bytes())
        self.assertEqual('found', result['dispatch'])
        self.assertEqual('unverified', result['publication'])

    def test_status_rejects_wrong_or_symlinked_claim_receipt(self):
        api = FakeForge(self.run_info())
        self.reserve_claimed(api)
        owned = control.claim_path(self.args, 'owned')
        self.assertEqual('owned', control.status(self.args, api)['build_claim'])
        owned.write_text('{}')
        self.assertEqual('unknown', control.status(self.args, api)['build_claim'])
        owned.unlink()
        owned.symlink_to(control.claim_path(self.args, 'intent'))
        self.assertEqual('unknown', control.status(self.args, api)['build_claim'])

    def test_windows_status_uses_exact_remote_artifact(self):
        self.args.channel = 'windows'
        self.wanted = control.identity(self.args)
        control.reserve(self.args)
        (self.args.state_dir / self.args.tag / 'downloaded-windows-operation.json').write_text('{}')
        api = FakeForge(self.run_info('success'))
        with patch.object(control.subprocess, 'run', return_value=SimpleNamespace(
                stdout=json.dumps({'terminal': True, 'unknown': False, 'runs': []}), returncode=0)) as called:
            result = control.status(self.args, api)
        command = called.call_args.args[0]
        self.assertIn('--state', command)
        self.assertEqual(command[command.index('--forge-run-id') + 1], '42')
        self.assertEqual(command[command.index('--controller-sha') + 1], self.args.controller_sha)
        self.assertEqual([], result['github']['runs'])

    def test_windows_unknown_child_proof_keeps_remote_build_claim(self):
        self.args.channel = 'windows'
        self.wanted = control.identity(self.args)
        api = FakeForge(self.run_info('success'))
        self.reserve_claimed(api)
        with patch.object(control.subprocess, 'run', return_value=SimpleNamespace(
                stdout=json.dumps({'terminal': False, 'unknown': True, 'runs': []}), returncode=2)):
            control.hervat(self.args, api)
        self.assertIn(control.claim_name(self.wanted), api.branches)
        self.assertFalse(control.claim_path(self.args, 'release-intent').exists())

    def test_windows_reused_green_children_release_remote_build_claim(self):
        self.args.channel = 'windows'
        self.wanted = control.identity(self.args)
        api = FakeForge(self.run_info('success'))
        self.reserve_claimed(api)
        green = {'terminal': True, 'unknown': False, 'selected_verified': True,
                 'selected_runs': {'release.yml': 20, 'windows-test-check.yml': 10}, 'runs': []}
        with patch.object(control.subprocess, 'run', return_value=SimpleNamespace(
                stdout=json.dumps(green), returncode=0)):
            control.hervat(self.args, api)
        self.assertNotIn(control.claim_name(self.wanted), api.branches)
        self.assertTrue(control.claim_path(self.args, 'release-completed').is_file())

    def test_windows_publication_rejects_vacuous_terminal_result(self):
        self.args.channel = 'windows'
        self.args.run_id = 42
        self.wanted = control.identity(self.args)
        control.reserve(self.args)
        api = FakeForge(self.run_info('success'))
        with patch.object(control, 'status', return_value={
                'runs': [{'id': 42, 'status': 'success'}],
                'github': {'terminal': True, 'unknown': False, 'runs': [],
                           'selected_verified': False, 'selected_runs': {}}}):
            with self.assertRaisesRegex(ValueError, 'not proven terminal green'):
                control.publish(self.args, api)

    def test_windows_artifact_provenance_and_zip_are_strict(self):
        api = FakeForge(self.run_info('success'))
        content = control.windows_state(api, self.wanted, 42)
        self.assertEqual(42, json.loads(content)['forge_run_id'])
        with patch.object(api, 'artifact', return_value=b'not a ZIP'):
            with self.assertRaises(zipfile.BadZipFile):
                control.windows_state(api, self.wanted, 42)
        original = api.artifact
        original_get = api.get
        with patch.object(api, 'get', side_effect=lambda path: [{'id': 7, 'name': 'windows-operation-other', 'expired': False}]
                          if path.endswith('/artifacts') else original_get(path)):
            with self.assertRaisesRegex(ValueError, 'unavailable'):
                control.windows_state(api, self.wanted, 42)

    def test_windows_stop_before_gh_dispatch_uses_closed_remote_journal(self):
        self.args.channel = 'windows'
        self.wanted = control.identity(self.args)
        api = FakeForge(self.run_info())
        self.reserve_claimed(api)
        with patch.object(control.subprocess, 'run', return_value=SimpleNamespace(returncode=0)) as called:
            result = control.stop(self.args, api)
        command = called.call_args.args[0]
        self.assertIn('--state', command)
        self.assertEqual('cancelled', result['runs'][0]['status'])

    def test_publish_reuses_staged_evidence_and_preserves_lower_verdict(self):
        self.args.run_id = 42
        self.args.release_id = 'auto'
        self.args.create_release = True
        self.args.dist = self.args.state_dir / 'lost-dist'
        self.args.evidence = self.args.state_dir / 'lost-evidence'
        stage = self.args.state_dir / self.args.tag / 'web-candidate'
        (stage / 'dist').mkdir(parents=True)
        (stage / 'evidence').mkdir()
        for name in ('channel-manifest-web.json', 'SHA256SUMS.web',
                     'channel-manifest-web.json.minisig', 'SHA256SUMS.web.minisig'):
            (stage / 'evidence' / name).write_text('signed-test-evidence')
        control.reserve(self.args)
        api = FakeForge(self.run_info('success'))
        get = api.get

        def exact_reads(path):
            if path.startswith('/actions/runs?'):
                raise TimeoutError('Pawprint workflow history unavailable')
            return get(path)

        api.get = exact_reads
        with patch.object(control.subprocess, 'run', side_effect=[
                 SimpleNamespace(returncode=1), SimpleNamespace(returncode=0)]) as lower, \
             patch('release_channel_surfaces.public', return_value={'web': 'verified'}) as public, \
             patch('builtins.print'):
            self.assertEqual(1, control.publish(self.args, api))
            public.assert_not_called()
            self.assertEqual(0, control.publish(self.args, api))
            public.assert_called_once()
            website_args, website_api = public.call_args.args
            self.assertIs(api, website_api)
            self.assertEqual(dict(vars(self.args), website=True), vars(website_args))
        command = lower.call_args.args[0]
        self.assertEqual((stage / 'dist').resolve(), Path(command[command.index('--dist') + 1]))
        self.assertEqual((stage / 'evidence').resolve(), Path(command[command.index('--evidence') + 1]))
        (stage / 'evidence' / 'SHA256SUMS.web.minisig').unlink()
        with patch.object(control.subprocess, 'run') as lower:
            with self.assertRaisesRegex(ValueError, 'signed evidence missing'):
                control.publish(self.args, api)
            lower.assert_not_called()
        (stage / 'evidence' / 'SHA256SUMS.web.minisig').write_text('tampered')
        with patch.object(control.subprocess, 'run', return_value=SimpleNamespace(returncode=1)):
            self.assertEqual(1, control.publish(self.args, api))

    def test_exact_linux_publication_rejects_mismatched_or_unfinished_run(self):
        self.args.channel = 'linux-deb'
        self.args.run_id = '42'
        self.wanted = control.identity(self.args)
        control.reserve(self.args)
        success = self.run_info('success')
        cases = {
            'wrong run ID': dict(success, id=43),
            'pending run': dict(success, status='running'),
            'wrong controller': dict(success, commit_sha='c' * 40),
            'wrong workflow': dict(success, workflow_id='other.yml'),
            'wrong dispatch event': dict(success, trigger_event='push'),
            'wrong requested source': self.run_info('success', source_sha='c' * 40),
            'wrong frozen ref': self.run_info('success', frozen_ref='other-ref'),
            'wrong nonce': self.run_info('success', operation_id='other'),
            'unexpected continuation': self.run_info('success', previous_run_id='41'),
        }
        with patch.object(control.subprocess, 'run') as lower:
            for case, run in cases.items():
                with self.subTest(case=case), self.assertRaisesRegex(ValueError, 'exact operation|original Web or Linux'):
                    control.publish(self.args, FakeForge(run))
            lower.assert_not_called()


if __name__ == '__main__':
    unittest.main()
