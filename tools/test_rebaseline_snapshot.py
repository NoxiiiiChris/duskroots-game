"""Regression tests for non-destructive recovery of transition snapshots."""
from pathlib import Path
import json
import tempfile
import unittest
from tools import rebaseline_snapshot as snapshot


class SnapshotTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='duskroots-snapshot-test-')
        self.root = Path(self.temp.name).resolve()
        self.backup = self.root / 'backup'
        path = self.backup / 'files/game/scripts/example.gd'
        path.parent.mkdir(parents=True)
        path.write_text('extends Node\n')
        self.manifest = {'schema': 1, 'files': {'game/scripts/example.gd': snapshot.digest(path)}}
        self.write_manifest()

    def tearDown(self):
        self.temp.cleanup()

    def write_manifest(self):
        (self.backup / 'manifest.json').write_text(json.dumps(self.manifest))

    def test_round_trip(self):
        destination = self.root / 'restored'
        self.assertEqual(snapshot.restore(self.backup, destination), 1)
        self.assertEqual((destination / 'game/scripts/example.gd').read_text(), 'extends Node\n')

    def test_existing_destination_is_preserved(self):
        destination = self.root / 'existing'
        destination.mkdir()
        sentinel = destination / 'sentinel'
        sentinel.write_text('preserve')
        with self.assertRaises(ValueError):
            snapshot.restore(self.backup, destination)
        self.assertEqual(sentinel.read_text(), 'preserve')

    def test_corruption_prevents_restore(self):
        (self.backup / 'files/game/scripts/example.gd').write_text('corrupt')
        destination = self.root / 'restored'
        with self.assertRaises(ValueError):
            snapshot.restore(self.backup, destination)
        self.assertFalse(destination.exists())

    def test_traversal_is_rejected(self):
        for path in ('../escape', '/absolute', 'game/../../escape'):
            with self.subTest(path=path), self.assertRaises(ValueError):
                snapshot.safe_child(self.root, path)

    def test_symlink_is_rejected(self):
        (self.root / 'link').symlink_to(self.backup, target_is_directory=True)
        with self.assertRaises(ValueError):
            snapshot.safe_child(self.root, 'link/manifest.json')

    def test_project_restore_is_rejected(self):
        with self.assertRaises(ValueError):
            snapshot.restore(self.backup, snapshot.ROOT / 'forbidden-restore-target')


if __name__ == '__main__':
    unittest.main()
