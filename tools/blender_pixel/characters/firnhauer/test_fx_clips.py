"""The Firnhauer's effects per key pose (no Blender): every effect clip lists the objects it keys, the frost
breath's hold closes on itself and its out picks up where the hold leaves off, the thrown pieces of a charge hit
stay where they flew while the body charges on, and the post tells the FX marker bands apart from the snow.

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_fx_clips.py"
"""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
for _path in (str(TOOLS), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import fx_clips as fc  # noqa: E402

PER_GAME_M = 1.0 / 0.5925   # master m per game m of both masters (creature_gait.game_per_master)


def _rounded(part: dict) -> dict:
    """Effect entries with their numbers rounded (a loop's end and its start differ in the last float digits)."""
    def r(v):
        return tuple(round(x, 6) for x in v) if isinstance(v, tuple) else round(v, 6)
    return {n: {k: r(v) for k, v in ch.items()} for n, ch in part.items()}


def _char(creature: str = "firnhauer") -> dict:
    return json.loads((TOOLS / "characters" / creature / "character.json").read_text())


class SpecTests(unittest.TestCase):
    def test_every_effect_clip_is_declared(self):
        char = _char()
        for clip, (_, objects, ground, mask) in fc.CLIPS.items():
            spec = char["animations"][clip]
            self.assertEqual(spec.get("fx"), objects, clip)
            self.assertEqual(spec.get("fx_ground"), ground, clip)
            self.assertEqual(spec.get("ground_mask"), mask, clip)
        for clip in fc.ONLY_FX:
            self.assertTrue(char["animations"][clip]["only_fx"])
            self.assertIn(clip, char["mount"]["except"])

    def test_every_anchor_has_one_point_per_pose(self):
        for creature in ("firnhauer", "firnhauer_calf"):
            char = _char(creature)
            for clip, points in char.get("fx_anchors", {}).items():
                poses = len(char["animations"][clip]["frame_durations_ms"])
                for name, values in points.items():
                    self.assertEqual(len(values), poses, f"{creature} {clip} {name}")

    def test_the_breath_period_is_the_holds_length(self):
        self.assertEqual(sum(_char()["animations"]["frost_breath"]["frame_durations_ms"]), fc.BREATH_PERIOD * 1000)


@unittest.skipUnless("fx_anchors" in _char(), "measure first: fx_anchors.py --character firnhauer --write")
class PoseTests(unittest.TestCase):
    def setUp(self) -> None:
        self.char = _char()

    def test_only_listed_objects_are_keyed(self):
        for clip in fc.CLIPS:
            listed = set(self.char["animations"][clip]["fx"])
            for k, pose in enumerate(fc.poses(self.char, clip, 1.0, PER_GAME_M)):
                self.assertLessEqual(set(pose), listed, f"{clip} pose {k}")

    def test_every_effect_clip_shows_something(self):
        for clip in fc.CLIPS:
            self.assertTrue(any(fc.poses(self.char, clip, 1.0, PER_GAME_M)), clip)

    def test_the_breath_hold_closes_and_hands_over(self):
        hold = fc.ctx(self.char, "frost_breath", 1.0, PER_GAME_M)
        start = fc._stream(hold, 0.0, hold.total, 0)
        self.assertEqual(_rounded(fc._stream(hold, hold.total, hold.total, 0)), _rounded(start))
        out = fc.ctx(self.char, "frost_breath_out", 1.0, PER_GAME_M)
        handed = fc.frost_breath_out(out, 0)
        self.assertEqual(set(handed), set(start))

    def test_a_charge_hit_leaves_its_pieces_behind(self):
        walked = [0.5 * k for k in range(12)]
        still = fc.poses(self.char, "charge_hit_l", 1.0, PER_GAME_M)
        moving = fc.poses(self.char, "charge_hit_l", 1.0, PER_GAME_M, walked)
        hit = fc.ctx(self.char, "charge_hit_l", 1.0, PER_GAME_M).pose_at(fc.ctx(
            self.char, "charge_hit_l", 1.0, PER_GAME_M).event("impact_ms"))
        for k in range(hit, len(still)):
            for name, ch in still[k].items():
                self.assertAlmostEqual(moving[k][name]["loc"][1] - ch["loc"][1], walked[k] - walked[hit])


class LookTests(unittest.TestCase):
    def test_marker_bands_wear_their_look_and_soft_ones_stay_soft(self):
        try:
            import creature_cplus
        except ImportError as missing:   # Pillow and the props look
            self.skipTest(str(missing))
        char = _char()
        look = creature_cplus.Look(char, "snow")
        for band, colour in fc.FX_BANDS.items():
            if band in ("note", "dust"):
                continue
            base, kind = look.fx_base(tuple(colour))
            self.assertEqual(kind, creature_cplus.FX_DUST if band in fc.FX_SOFT else creature_cplus.FX_OWN, band)
        self.assertEqual(look.fx_base(tuple(fc.FX_BANDS["dust"]))[1], creature_cplus.FX_DUST)


if __name__ == "__main__":
    unittest.main()
