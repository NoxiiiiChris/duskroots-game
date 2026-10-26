#!/usr/bin/env python3
"""Checks of the syllable cutter (voice_slice.py) on made-up envelopes and samples, no audio files.

    python3 -m unittest discover -s tools/audio -p "test_voice_slice.py"
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import voice_slice as vs  # noqa: E402

LOUD, DIP, QUIET = -10.0, -20.0, -80.0


def frames(seconds: float) -> int:
    return round(seconds / vs.HOP_S)


class Regions(unittest.TestCase):
    def test_pauses_separate_syllables(self):
        db = [QUIET] * 10 + [LOUD] * 40 + [QUIET] * 20 + [LOUD] * 40 + [QUIET] * 10
        self.assertEqual(vs.regions(db), [(10, 50), (70, 110)])

    def test_a_dip_between_two_peaks_splits(self):
        rise = [LOUD - 4, LOUD - 2, LOUD, LOUD - 2]
        db = [QUIET] * 5 + rise + [DIP, DIP] + rise + [QUIET] * 5
        parts = vs.regions(db)
        self.assertEqual(len(parts), 2, parts)
        self.assertEqual(parts[0][0], 5)
        self.assertEqual(parts[-1][1], len(db) - 5)

    def test_a_shallow_dip_keeps_one_syllable(self):
        rise = [LOUD - 4, LOUD - 2, LOUD, LOUD - 2]
        db = [QUIET] * 5 + rise + [LOUD - 3, LOUD - 3] + rise + [QUIET] * 5
        self.assertEqual(len(vs.regions(db)), 1)

    def test_sound_under_the_floor_is_no_syllable(self):
        db = [QUIET] * 10 + [LOUD] * 40 + [LOUD - vs.FLOOR_DB - 5] * 30 + [QUIET] * 10
        self.assertEqual(vs.regions(db), [(10, 50)])


class Cut(unittest.TestCase):
    def setUp(self):
        self.samples = [0.5] * int(vs.RATE * 2.0)
        self.db = [LOUD] * frames(2.0)

    def test_too_short_is_dropped(self):
        self.assertIsNone(vs.cut(self.samples, self.db, 100, 100 + frames(vs.MIN_S) - 1))

    def test_too_long_is_cut_to_the_limit(self):
        piece = vs.cut(self.samples, self.db, 100, 100 + frames(1.0))
        longest = vs.MAX_S + 2 * vs.PAD_S
        self.assertLessEqual(len(piece) / vs.RATE, longest + 1e-3)

    def test_levelled_and_faded(self):
        piece = vs.cut(self.samples, self.db, 100, 100 + frames(0.2))
        self.assertAlmostEqual(max(abs(v) for v in piece), 10 ** (vs.PEAK_DBFS / 20.0), places=3)
        self.assertEqual(piece[0], 0.0)
        self.assertLess(abs(piece[-1]), 1e-3)


if __name__ == "__main__":
    unittest.main()
