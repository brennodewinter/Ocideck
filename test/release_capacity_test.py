"""Release capacity must be checked before admitting a new candidate."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tool'))
import release_capacity as subject


class ReleaseCapacityTest(unittest.TestCase):
    def setUp(self):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.cache = Path(cache.name)
        self.inventory = [dict(id=i, status='idle', labels=[subject.POOL + ':docker://pinned'])
                          for i in range(1, 5)]
        self.source = 'a' * 40

    def assess(self):
        with patch('release_macos_candidate.shutil.disk_usage', return_value=type('Disk', (), {'free': 64 << 30})):
            return subject.assess(self.inventory, self.cache, self.source)

    def test_idle_only_and_distinct(self):
        self.inventory[0]['labels'] = [subject.POOL]
        self.assertEqual(self.assess()['blockers'], [])
        for change in (dict(id=2), dict(id=True), dict(id=0), dict(status='active'),
                       dict(status='offline'), dict(labels=[subject.POOL, 'docker']),
                       dict(labels=[subject.POOL + ':host']), dict(labels=['docker'])):
            with self.subTest(change=change):
                self.inventory[0] = dict(id=1, status='idle', labels=[subject.POOL]) | change
                self.assertEqual(len(self.assess()['idle_pool_ids']), 3)
                self.assertTrue(self.assess()['blockers'])

    def test_fifth_is_explicit_and_needs_its_own_idle_slot(self):
        with patch.object(subject, 'admission'):
            one = self.inventory[:1]
            self.assertTrue(subject.assess(one, self.cache, self.source)['blockers'])
            self.assertFalse(subject.assess(one, self.cache, self.source, fifth=True)['blockers'])
            one[0]['status'] = 'active'
            self.assertTrue(subject.assess(one, self.cache, self.source, fifth=True)['blockers'])

    def test_incomplete_inventory_never_admits(self):
        for inventory in (None, [None], self.inventory * 25):
            with self.assertRaises(ValueError):
                subject.assess(inventory, self.cache, self.source)

    def test_keeps_existing_evidence_and_permits_resume(self):
        for letter in 'bc':
            (self.cache / (letter * 40)).mkdir()
        self.assertTrue(self.assess()['blockers'])
        self.assertEqual(len(list(self.cache.iterdir())), 2)
        self.source = 'b' * 40
        self.assertFalse(self.assess()['blockers'])
        self.cache.chmod(0o755)
        self.assertTrue(self.assess()['blockers'])

    def test_rejects_shared_daemon_or_mismatched_images_before_start(self):
        for outputs in ([b'one', b'one'], [b'one', b'two', b'a', b'b']):
            with patch.object(subject, 'docker', side_effect=outputs), self.assertRaises(ValueError):
                subject.trial('first', 'second', 'image')
