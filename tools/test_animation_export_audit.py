import hashlib
import json
from pathlib import Path
import tempfile
import unittest

from check_animation_export import audit


class ExportAuditSafety(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name).resolve()
        self.source = self.root / 'source'
        self.source.mkdir()
        self.target = self.root / 'audit'
        self.manifest = self.source / 'manifest.json'
        self.manifest.write_text('{"animations":{"idle":"idle/manifest.json"}}')
        self.hashes = {'manifest.json': hashlib.sha256(self.manifest.read_bytes()).hexdigest()}
        self.checksums()

    def tearDown(self):
        self.temp.cleanup()

    def checksums(self):
        (self.source / 'checksums.json').write_text(json.dumps(self.hashes))

    def test_changed_source_refused_before_copy(self):
        self.manifest.write_text('changed')
        with self.assertRaisesRegex(ValueError, 'hash mismatch'):
            audit(self.source, self.target)
        self.assertFalse(self.target.exists())

    def test_source_nested_destination_refused(self):
        with self.assertRaisesRegex(ValueError, 'outside the source'):
            audit(self.source, self.source / 'new')
        self.assertFalse((self.source / 'new').exists())

    def test_existing_target_preserved(self):
        self.target.mkdir()
        marker = self.target / 'keep'
        marker.write_text('existing')
        with self.assertRaises(ValueError):
            audit(self.source, self.target)
        self.assertEqual(marker.read_text(), 'existing')

    def test_checksum_traversal_refused(self):
        self.hashes['../outside'] = '0' * 64
        self.checksums()
        with self.assertRaises(ValueError):
            audit(self.source, self.target)
        self.assertFalse(self.target.exists())

    def test_animation_output_traversal_refused(self):
        self.manifest.write_text('{"animations":{"../outside":"idle/manifest.json"}}')
        self.hashes['manifest.json'] = hashlib.sha256(self.manifest.read_bytes()).hexdigest()
        self.checksums()
        with self.assertRaisesRegex(ValueError, 'animation identifiers'):
            audit(self.source, self.target)
        self.assertFalse((self.root / 'outside').exists())


if __name__ == '__main__':
    unittest.main()
