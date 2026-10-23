"""Checks of the portal veil mask in prop_sets (no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel/props -p "test_prop_veil.py"
"""
from __future__ import annotations

import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sets  # noqa: E402

STONE = (100, 114, 148)
PANEL = (58, 66, 96)
MAGIC_MOSS = (110, 84, 170)


def pixels(colours: dict) -> dict:
    return {p: {"albedo": c} for p, c in colours.items()}


class VeilColourTests(unittest.TestCase):
    def test_key_and_blended_edges_count(self):
        self.assertTrue(prop_sets.is_veil(prop_sets.VEIL_KEY))
        self.assertTrue(prop_sets.is_veil((150, 60, 160)))   # the key blended into stone at an edge

    def test_stone_moss_glyph_key_and_embers_do_not(self):
        for colour in (STONE, PANEL, MAGIC_MOSS, prop_sets.KEY, (255, 130, 54), (198, 64, 36), (24, 26, 34)):
            self.assertFalse(prop_sets.is_veil(colour), colour)


class TakeVeilTests(unittest.TestCase):
    def setUp(self):
        self.px = pixels({(0, 0): STONE, (1, 0): STONE, (2, 0): PANEL,
                          (0, 1): prop_sets.VEIL_KEY, (1, 1): (150, 60, 160)})

    def test_opening_takes_the_commonest_colour(self):
        veil = prop_sets.take_veil(self.px, {"veil": True})
        self.assertEqual(veil, {(0, 1), (1, 1)})
        self.assertEqual({tuple(self.px[p]["albedo"]) for p in veil}, {STONE})
        self.assertEqual(self.px[(2, 0)]["albedo"], PANEL)

    def test_without_veil_nothing_changes(self):
        before = copy.deepcopy(self.px)
        self.assertEqual(prop_sets.take_veil(self.px, {}), set())
        self.assertEqual(self.px, before)

    def test_all_veil_falls_back_to_the_fill(self):
        px = pixels({(0, 0): prop_sets.VEIL_KEY})
        prop_sets.take_veil(px, {"veil": True})
        self.assertEqual(px[(0, 0)]["albedo"], prop_sets.VEIL_FILL)


class MaskImageTests(unittest.TestCase):
    def test_crop_matches_the_sprite_box(self):
        mask = prop_sets.mask_image({(3, 4), (5, 6)}, (10, 10), (2, 3, 8, 9))
        self.assertEqual(mask.size, (6, 6))
        self.assertEqual(mask.getpixel((1, 1)), 255)
        self.assertEqual(mask.getpixel((3, 3)), 255)
        self.assertEqual(mask.getpixel((0, 0)), 0)


class DecalTests(unittest.TestCase):
    def test_marked_pixels_are_neutralised_and_the_image_centred(self):
        from PIL import Image
        px = pixels({(x, y): STONE for x in range(10) for y in range(10)})
        for p in ((4, 4), (5, 4), (4, 5), (5, 5)):
            px[p]["albedo"] = prop_sets.DECAL_KEY
        marked = prop_sets.take_decal(px, {"decal": {"image": "x.png"}})
        rim = prop_sets.DECAL_RIM
        self.assertEqual(marked, {(x, y) for x in range(4 - rim, 6 + rim) for y in range(4 - rim, 6 + rim)})
        self.assertTrue(all(px[p]["albedo"] == STONE for p in marked))
        art = Image.new("RGBA", (10, 10), STONE + (255,))
        image = Image.new("RGBA", (4, 4), (0, 0, 0, 0))
        image.putpixel((0, 0), (255, 0, 0, 255))
        image.putpixel((3, 3), (0, 255, 0, 255))
        covered = prop_sets.paste_decal(art, marked, image)
        self.assertEqual(covered, {(3, 3), (6, 6)})   # centred on the mark's box, the rim does not shift it
        self.assertEqual(art.getpixel((3, 3)), (255, 0, 0, 255))
        self.assertEqual(art.getpixel((6, 6)), (0, 255, 0, 255))

    def test_without_decal_nothing_changes(self):
        px = pixels({(0, 0): prop_sets.DECAL_KEY})
        self.assertEqual(prop_sets.take_decal(px, {}), set())
        self.assertEqual(px[(0, 0)]["albedo"], prop_sets.DECAL_KEY)


if __name__ == "__main__":
    unittest.main()
