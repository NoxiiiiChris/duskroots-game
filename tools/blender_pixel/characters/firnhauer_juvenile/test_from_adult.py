"""The Firnhauer juvenile is the adult at its size (no Blender): its character.json is what from_adult.py makes of the
adult's as it is now, its profile shows a master metre on SCALE times the adult's pixels with the ground centre on a
whole pixel inside the frame, its paces and what stands in game metres shrink with it, its beat stays, riding is out;
and where both stances are rendered, the picture is that size with its ground centre on the anchor.

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer_juvenile -p "test_from_adult.py"
"""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
REPO = TOOLS.parents[1]
for _path in (str(TOOLS), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import from_adult as fa  # noqa: E402

ADULT = json.loads((HERE.parent / "firnhauer" / "character.json").read_text())
ADULT_PROFILE = json.loads((TOOLS / "profiles" / f"{fa.ADULT_PROFILE}.json").read_text())
STANCE = "build/sprites/{who}/pixel/main/stance/{d}/{who}_stance_{d}_000.png"
DIRECTIONS = ("se", "s", "e", "n")


def _density(profile: dict) -> float:
    """Pixels a master metre shows on."""
    return profile["output_width"] / profile["ortho_scale"]


class GeneratedTests(unittest.TestCase):
    def test_the_files_are_what_the_adult_gives_now(self):
        self.assertEqual(json.loads((HERE / "character.json").read_text()), fa.character(ADULT),
                         "run from_adult.py: the adult's character.json changed")
        self.assertEqual(json.loads((TOOLS / "profiles" / f"{fa.PROFILE}.json").read_text()), fa.profile(ADULT_PROFILE))

    def test_the_profile_is_the_adult_at_its_size(self):
        prof = fa.profile(ADULT_PROFILE)
        self.assertAlmostEqual(_density(prof) / _density(ADULT_PROFILE), fa.SCALE, places=5)
        ax, ay = prof["frame_anchor"]
        self.assertEqual((ax, ay), (int(ax), int(ay)))
        # everything the adult's frame holds round its anchor fits round this one
        adult_x, adult_y = ADULT_PROFILE["frame_anchor"]
        self.assertGreaterEqual(ax, adult_x * fa.SCALE)
        self.assertGreaterEqual(ay, adult_y * fa.SCALE)
        self.assertGreaterEqual(prof["output_height"] - ay, (ADULT_PROFILE["output_height"] - adult_y) * fa.SCALE)

    def test_paces_and_metres_shrink_and_the_beat_stays(self):
        char = fa.character(ADULT)
        for gait, entry in char["runtime"]["gaits"].items():
            self.assertAlmostEqual(entry["speed_mps"], ADULT["runtime"]["gaits"][gait]["speed_mps"] * fa.SCALE, places=3)
        for key in fa.SCALED:
            self.assertAlmostEqual(char["runtime"][key], ADULT["runtime"][key] * fa.SCALE, places=2)
        for clip, spec in char["animations"].items():
            self.assertEqual(spec["frame_durations_ms"], ADULT["animations"][clip]["frame_durations_ms"], clip)
        self.assertLess(char["runtime"]["glow"]["light"]["calm_range_m"], ADULT["runtime"]["glow"]["light"]["calm_range_m"])

    def test_riding_is_out(self):
        char = fa.character(ADULT)
        self.assertNotIn("mount", char)
        self.assertNotIn("riding", char["load_groups"])
        for clip in fa.RIDING_CLIPS:
            self.assertIs(char["animations"][clip]["game"], False)
        self.assertIn("mount", ADULT)   # the adult is untouched


@unittest.skipUnless(all((REPO / STANCE.format(who=who, d=d)).exists() for who in ("firnhauer", fa.HERE.name)
                         for d in DIRECTIONS), "render both stances first")
class PictureTests(unittest.TestCase):
    def test_the_stance_is_its_size_on_its_anchor(self):
        from PIL import Image
        prof = fa.profile(ADULT_PROFILE)
        for d in DIRECTIONS:
            adult = Image.open(REPO / STANCE.format(who="firnhauer", d=d)).convert("RGBA").getbbox()
            own = Image.open(REPO / STANCE.format(who=fa.HERE.name, d=d)).convert("RGBA").getbbox()
            for edge, anchor, adult_anchor in ((0, prof["frame_anchor"][0], ADULT_PROFILE["frame_anchor"][0]),
                                               (1, prof["frame_anchor"][1], ADULT_PROFILE["frame_anchor"][1]),
                                               (2, prof["frame_anchor"][0], ADULT_PROFILE["frame_anchor"][0]),
                                               (3, prof["frame_anchor"][1], ADULT_PROFILE["frame_anchor"][1])):
                self.assertAlmostEqual(own[edge] - anchor, (adult[edge] - adult_anchor) * fa.SCALE, delta=1.5,
                                       msg=f"{d} edge {edge}")


if __name__ == "__main__":
    unittest.main()
