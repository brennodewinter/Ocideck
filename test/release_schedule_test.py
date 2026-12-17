"""Offline concurrency, interrupted dispatch, continuation and publication ordering."""
from pathlib import Path
import sys
import tempfile
from threading import Barrier
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tool'))
import release_schedule as schedule
import release_channel_controller as control


class ReleaseScheduleTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = SimpleNamespace(sha='a'*40, controller_sha='b'*40,
                                    tag='v1.2.3', state_dir=Path(tmp.name))
        for name in ('Forgejo', 'start', 'runs'):
            tool = patch.object(control, name)
            setattr(self, name, tool.start())
            self.addCleanup(tool.stop)
        self.runs.return_value = [dict(id=12, event_payload={'inputs': {}})]

    def save(self, args):
        value = control.identity(args)
        if args.reuse_linux_bundle:
            value['bundle_cache_only'] = True
        path = control.operation_path(args)
        path.parent.mkdir(parents=True, exist_ok=True)
        control.release_journal.atomic_write(path, value)
        receipt = dict(value, branch=control.claim_name(value))
        control.release_journal.atomic_write(control.claim_path(args, 'owned'), receipt)

    def test_windows_and_tar_do_not_wait_for_each_other_or_the_other_channels(self):
        barrier = Barrier(2)
        def start(args, api):
            barrier.wait(timeout=10)
            self.save(args)
        self.start.side_effect = start
        runs = schedule.wave(self.base, 'early')
        self.assertEqual(runs, {'windows': 12, 'linux-tar': 12})
        self.assertEqual(schedule.wave(self.base, 'early'), runs)
        self.assertEqual(self.start.call_count, 2)
        self.assertTrue(all(not call.args[0].reuse_linux_bundle for call in self.start.call_args_list))

    def test_lost_response_and_changed_source_never_start_again(self):
        args = schedule.selected(self.base, 'windows')
        self.save(args)
        self.runs.return_value = []
        with self.assertRaisesRegex(ValueError, 'unknown dispatch'):
            schedule.launch(args)
        args.sha = 'c'*40
        with self.assertRaisesRegex(ValueError, 'identity differs'):
            schedule.launch(args)
        self.start.assert_not_called()

    def test_do_not_crowd_out_early_builds_or_start_cold_packages(self):
        for phase in ('other', 'cached'):
            with self.assertRaises(ValueError):
                schedule.wave(self.base, phase)
        self.start.assert_not_called()
        self.start.side_effect = lambda args, api: self.save(args)
        with patch.object(control, 'require_linux_bundle') as check:
            self.assertEqual(set(schedule.wave(self.base, 'cached')), set(schedule.CACHED))
            check.assert_called_once()
        self.assertTrue(all(call.args[0].reuse_linux_bundle for call in self.start.call_args_list))

    def test_only_completed_native_results_permit_collection(self):
        args = schedule.selected(self.base, 'windows')
        self.save(args)
        last = dict(id=19, status='success', outcome='pending', inputs={})
        with patch.object(control, 'snapshot', return_value={'runs': [last]}), \
                patch.object(schedule.release_windows_recovery, 'ready_to_collect') as ready, \
                patch.object(control, 'save_observation'), patch.object(control, 'continue_attempt') as resume:
            ready.return_value = False
            self.assertEqual(schedule.windows_step(self.base)['state'], 'waiting')
            resume.assert_not_called()
            ready.return_value = True
            self.assertEqual(schedule.windows_step(self.base)['state'], 'collecting')
            control.attempt_path(args, 19).touch()
            with self.assertRaisesRegex(ValueError, 'never repeat'):
                schedule.windows_step(self.base)
            last['outcome'] = 'completed'
            self.assertEqual(schedule.windows_step(self.base)['state'], 'complete')
            last['outcome'] = 'failed'
            with self.assertRaisesRegex(ValueError, 'inspection'):
                schedule.windows_step(self.base)
            resume.assert_called_once()
            self.assertEqual(ready.call_count, 2)

    def test_apt_last_and_no_partial_batch(self):
        runs = {c: i for i,c in enumerate(schedule.release_channel.CHANNELS, 10)}
        publish = Mock()
        schedule.publish_assets(runs, publish)
        order = [call.args[0] for call in publish.call_args_list]
        self.assertEqual(len(order), 9)
        self.assertEqual((order[0],order[-1]), ('windows','linux-deb'))
        publish.reset_mock()
        del runs['web']
        with self.assertRaisesRegex(ValueError, 'all nine'):
            schedule.publish_assets(runs, publish)
        publish.assert_not_called()
