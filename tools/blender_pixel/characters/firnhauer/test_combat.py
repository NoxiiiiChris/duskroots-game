"""Checks of the fight clips' pose parts (combat.py; no Blender).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_combat.py"
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import combat  # noqa: E402


class MirrorTests(unittest.TestCase):
    def test_sideways_parts_turn_and_the_ears_swap(self):
        parts = dict(drop=0.04, roll=2, withers=(1, 2, -6), head=(4, 0, -14), trunk=(6, -14), tail=(4, 8),
                     tail_wave=5, ear_l=(-4, 28), ears=(0, 6))
        out = combat.mirrored(parts)
        self.assertEqual(out["drop"], 0.04)
        self.assertEqual(out["roll"], -2)
        self.assertEqual(out["withers"], (1, -2, 6))
        self.assertEqual(out["head"], (4, 0, 14))
        self.assertEqual(out["trunk"], (6, 14))
        self.assertEqual(out["tail"], (4, -8))
        self.assertEqual(out["tail_wave"], -5)
        self.assertEqual(out["ear_r"], (-4, 28))
        self.assertNotIn("ear_l", out)          # the left ear falls back to "ears", as the right one did
        self.assertEqual(out["ears"], (0, 6))

    def test_mirroring_twice_gives_the_pose_back_and_leaves_the_source(self):
        for parts in combat.SWING_L:
            before = dict(parts)
            self.assertEqual(combat.mirrored(combat.mirrored(parts)), parts)
            self.assertEqual(parts, before)

    def test_the_swing_ends_on_the_stance_and_the_hit_fits_the_stop(self):
        self.assertEqual(combat.SWING_L[-1], {})
        self.assertEqual(combat.CHARGE_HIT[-1], {})
        self.assertLess(combat.CHARGE_HIT_IMPACT_POSE, len(combat.CHARGE_HIT))


if __name__ == "__main__":
    unittest.main()
