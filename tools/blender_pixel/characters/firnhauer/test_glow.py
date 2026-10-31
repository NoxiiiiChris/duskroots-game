"""The Firnhauer's light from inside (no Blender): the post lights a numbered crystal from its painted facets and
from how deep a pixel lies inside it, the inner lines stay the darkest step, the map keeps each crystal's number,
and the game's light spec names clips that exist.

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_glow.py"
"""
from __future__ import annotations

import fnmatch
import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))
import creature_cplus  # noqa: E402


def _char(creature: str) -> dict:
    return json.loads((TOOLS / "characters" / creature / "character.json").read_text())


class InsideLightTests(unittest.TestCase):
    def setUp(self) -> None:
        self.look = creature_cplus.Look(_char("firnhauer"))
        self.ramp = [tuple(c) for c in self.look.cfg["inner_glow"]["ramp"]]
        self.size = 15

    def _lit(self, albedo: tuple, lines: dict | None = None, numbers=None) -> dict:
        n = self.size
        px = {(x, y): {"glow": False, "albedo": albedo, "depth": 1.0,
                       "glow_id": numbers(x, y) if numbers else 5} for x in range(n) for y in range(n)}
        out = {p: (1, 2, 3, 255) for p in px}
        self.look._light_from_inside(out, px, {p: 1.0 for p in px}, lines or {}, 0.1)
        return out

    def test_the_heart_is_brighter_than_the_rim(self):
        out = self._lit((90, 120, 150))
        self.assertEqual(out[0, 7][:3], self.ramp[0])
        self.assertGreater(self.ramp.index(out[7, 7][:3]), self.ramp.index(out[1, 7][:3]))

    def test_a_brighter_facet_is_a_brighter_step(self):
        dark, bright = self._lit((90, 120, 150)), self._lit((190, 225, 245))
        self.assertGreater(self.ramp.index(bright[7, 7][:3]), self.ramp.index(dark[7, 7][:3]))

    def test_an_inner_line_stays_the_darkest_step(self):
        self.assertEqual(self._lit((190, 225, 245), lines={(7, 7): 1})[7, 7][:3], self.ramp[0])

    def test_two_crystals_each_have_their_own_rim(self):
        out = self._lit((90, 120, 150), numbers=lambda x, y: 1 if x < 7 else 2)
        self.assertEqual(out[6, 7][:3], self.ramp[0])
        self.assertEqual(out[7, 7][:3], self.ramp[0])

    def test_a_figure_without_numbers_keeps_its_colours(self):
        n = self.size
        px = {(x, y): {"glow": False, "albedo": (90, 120, 150), "depth": 1.0} for x in range(n) for y in range(n)}
        out = {p: (1, 2, 3, 255) for p in px}
        self.look._light_from_inside(out, px, {p: 1.0 for p in px}, {}, 0.1)
        self.assertTrue(all(v == (1, 2, 3, 255) for v in out.values()))

    def test_the_map_keeps_the_number(self):
        px = {(1, 1): {"glow_id": 300}, (2, 1): {"glow_id": 0}, (3, 1): {}}
        img = creature_cplus.glow_id_image(px, (4, 2)).load()
        self.assertEqual(img[1, 1], (44, 1, 0, 255))
        self.assertEqual(img[2, 1][3], 0)
        self.assertEqual(img[3, 1][3], 0)


class PreviewTests(unittest.TestCase):
    def test_the_previews_disc_reaches_the_lights_range(self):
        sys.path.insert(0, str(HERE))
        import glow_preview
        char = _char("firnhauer")
        size = char["source_model"]["game_pixel_size"]
        light = char["runtime"]["glow"]["light"]
        self.assertAlmostEqual(glow_preview.reach_px(light["threat_range_m"], size) * size, 5.0)
        self.assertAlmostEqual(glow_preview.reach_px(light["calm_range_m"], size) * size, 3.0)


class SpecTests(unittest.TestCase):
    def test_the_threat_clips_exist(self):
        char = _char("firnhauer")
        for pattern in char["runtime"]["glow"]["threat_clips"]:
            self.assertTrue(fnmatch.filter(char["animations"], pattern), pattern)

    def test_the_calf_glows_without_a_light(self):
        glow = _char("firnhauer_calf")["runtime"]["glow"]
        self.assertIsNone(glow["light"])
        self.assertEqual(glow["threat_clips"], [])


if __name__ == "__main__":
    unittest.main()
