#!/usr/bin/env python3
"""Checks of the voice shipper (voice_ship.py) and the shipped palette, no encoding.

    python3 -m unittest discover -s tools/audio -p "test_voice_ship.py"
"""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import voice_ship as ship  # noqa: E402


class Ship(unittest.TestCase):
    def test_an_existing_version_is_never_overwritten(self):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "v1").mkdir()
            with mock.patch.object(ship, "VOICES_DIR", Path(tmp)), self.assertRaises(SystemExit) as stop:
                ship.ship(1)
        self.assertIn("never overwritten", str(stop.exception))

    def test_the_cute_pilot_is_the_bright_voice(self):
        self.assertEqual(ship.VOICES["bright"], ("base", "cute"))
        self.assertEqual([v for v, (kind, _) in ship.VOICES.items() if kind == "base"], ["bright", "soft", "low", "raspy"])
        self.assertEqual(ship.BEDS["narrator"][0], "mystic")


class Shipped(unittest.TestCase):
    def test_every_file_of_the_palette_is_there_and_registered(self):
        palette = json.loads(ship.PALETTE.read_text())
        register = json.loads(ship.PROVENANCE.read_text())
        files = [f for voice in palette["voices"].values() for f in voice["syllables"] + ([voice["bed"]] if "bed" in voice else [])]
        self.assertEqual(sorted(palette["voices"]), sorted(ship.VOICES))
        for res in files:
            path = ship.GAME / res.removeprefix("res://")
            self.assertTrue(path.exists(), res)
            self.assertEqual(register[res]["game_sha256"], ship.sha256(path), res)
            self.assertTrue(register[res]["prompt"], res)


if __name__ == "__main__":
    unittest.main()
