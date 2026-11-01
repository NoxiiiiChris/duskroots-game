# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "pillow"]
# ///
"""Coded pages of a layered export (coded_sheets.py): a page rebuilds every cell of its strips pixel for pixel, one
byte holds a lit pixel's tone and its crystal's flicker group, cells with the same pixels are stored once, the load
groups sort the clips, a tampered page is found, a released export is not refreshed in place.

    uv run tools/blender_pixel/test_coded_sheets.py
"""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import coded_sheets as cs  # noqa: E402

RAMP = [[62, 118, 190], [92, 156, 222], [134, 198, 240]]
FUR = (200, 200, 210, 255)
LINE = (10, 8, 10, 255)
DIRECTION = "south"


def _strip(root: Path, rel: str, frames: list[np.ndarray]) -> list:
    """Frames side by side as a strip file; returns their cells (each drawn whole at its own place)."""
    w = sum(f.shape[1] for f in frames)
    h = max(f.shape[0] for f in frames)
    strip = np.zeros((h, w, 4), dtype=np.uint8)
    cells, x = [], 0
    for f in frames:
        strip[0:f.shape[0], x:x + f.shape[1]] = f
        cells.append([x, 3, 5, f.shape[1], f.shape[0]])
        x += f.shape[1]
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(strip, "RGBA").save(path)
    return cells


def _body(tone: int = 1) -> tuple[np.ndarray, np.ndarray]:
    """A small frame with an outline, fur and two crystals in the ramp, and its numbers."""
    frame = np.zeros((6, 8, 4), dtype=np.uint8)
    numbers = np.zeros((6, 8, 4), dtype=np.uint8)
    frame[1:5, 1:7] = FUR
    frame[0, 2:6] = LINE
    frame[2:4, 1:3] = [*RAMP[tone], 255]
    numbers[2:4, 1:3] = [5, 0, 0, 255]
    frame[2:4, 4:6] = [*RAMP[2], 255]
    numbers[2:4, 4:6] = [44, 1, 0, 255]      # number 300
    return frame, numbers


class CodedPageTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.strips = Path(self.tmp.name) / "strips"
        self.out = Path(self.tmp.name) / "out"
        self.out.mkdir()
        a, a_ids = _body(0)
        b, b_ids = _body(1)
        self.library = {"character": "test", "version": "v1", "frame_size": [64, 64], "directions": [DIRECTION],
                        "body": {"walk": {DIRECTION: _strip(self.strips, f"walk/{DIRECTION}.png", [a, b, a])}},
                        "glow_id": {"walk": {DIRECTION: _strip(self.strips, f"glow_id/walk/{DIRECTION}.png", [a_ids, b_ids, a_ids])}},
                        "fx": {"default_ground": "snow", "clips": {}}}
        self.cells = cs.units(self.library, {"walk": cs.BASE_UNIT})[cs.BASE_UNIT]

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def _pack(self) -> dict:
        return cs.pack_unit(self.strips, self.out, self.library, cs.BASE_UNIT, self.cells, RAMP)

    def test_a_page_is_one_byte_and_rebuilds_every_cell(self):
        table = self._pack()
        with Image.open(self.out / table["pages"][0]["file"]) as page:
            self.assertEqual(page.mode, "L")
        self.assertEqual(cs.unit_faults(self.strips, self.out, table, self.cells), [])

    def test_a_lit_pixel_holds_its_tone_and_group(self):
        table = self._pack()
        page = np.asarray(Image.open(self.out / table["pages"][0]["file"]))
        _, x, y, *_ = table["cells"][f"walk/{DIRECTION}.png"]["0"]
        first = int(page[y + 2, x + 1])
        self.assertEqual(first, cs.GLOW_FIRST + cs.GROUP_STEP * ((5 - 1) % cs.GLOW_GROUPS) + 0)
        second = int(page[y + 2, x + 4])
        self.assertEqual(second, cs.GLOW_FIRST + cs.GROUP_STEP * ((300 - 1) % cs.GLOW_GROUPS) + 2)
        self.assertLess(int(page[y + 1, x + 1]), cs.GLOW_FIRST)      # the fur is a plain colour

    def test_the_same_cell_is_stored_once(self):
        table = self._pack()
        cells = table["cells"][f"walk/{DIRECTION}.png"]
        self.assertEqual(table["source"]["unique_cells"], 2)
        self.assertEqual(cells["0"][:3], cells[str(2 * 8)][:3])

    def test_a_tampered_page_is_found(self):
        table = self._pack()
        path = self.out / table["pages"][0]["file"]
        page = np.array(Image.open(path))
        _, x, y, *_ = table["cells"][f"walk/{DIRECTION}.png"]["0"]
        page[y + 1, x + 1] = 0
        Image.fromarray(page, "L").save(path)
        self.assertTrue(cs.unit_faults(self.strips, self.out, table, self.cells))

    def test_too_many_colours_fail(self):
        many = np.zeros((1, cs.GLOW_FIRST + 2, 4), dtype=np.uint8)
        many[0, :, 0] = np.arange(many.shape[1])
        many[0, :, 3] = 255
        self.library["body"]["walk"][DIRECTION] = _strip(self.strips, f"walk/{DIRECTION}.png", [many])
        self.library["glow_id"] = {}
        cells = cs.units(self.library, {"walk": cs.BASE_UNIT})[cs.BASE_UNIT]
        with self.assertRaises(SystemExit):
            cs.pack_unit(self.strips, self.out, self.library, cs.BASE_UNIT, cells, RAMP)

    def test_an_effect_has_pages_of_its_own_with_every_code_for_colours(self):
        many = np.zeros((1, 200, 4), dtype=np.uint8)
        many[0, :, 1] = np.arange(200)
        many[0, :, 3] = 255
        self.library["fx"]["clips"] = {"walk": {"ground": False, "frames": {"own": {
            DIRECTION: _strip(self.strips, f"fx/walk/own/{DIRECTION}.png", [many])}}}}
        cells = cs.units(self.library, {"walk": cs.BASE_UNIT})[cs.BASE_UNIT]
        table = cs.pack_unit(self.strips, self.out, self.library, cs.BASE_UNIT, cells, RAMP)
        self.assertEqual([page["lit"] for page in table["pages"]], [True, False])
        self.assertEqual(len(table["pages"][1]["palette"]), 201)
        self.assertEqual(cs.unit_faults(self.strips, self.out, table, cells), [])

    def test_depth_keeps_its_values(self):
        depth = np.zeros((3, 3, 4), dtype=np.uint8)
        depth[1, 1] = [200, 200, 200, 255]
        self.library["depth"] = {"walk": {DIRECTION: _strip(self.strips, f"depth/walk/{DIRECTION}.png", [depth])}}
        plan = cs.units(self.library, {"walk": cs.BASE_UNIT})
        table = cs.pack_unit(self.strips, self.out, self.library, cs.DEPTH_UNIT, plan[cs.DEPTH_UNIT], RAMP)
        self.assertEqual(table["coding"], "raw")
        page = np.asarray(Image.open(self.out / table["pages"][0]["file"]))
        self.assertIn(200, page)


class GroupTests(unittest.TestCase):
    def test_groups_sort_the_clips_and_the_rest_is_the_base(self):
        char = {"load_groups": {"note": "x", "fight": ["charge*", "stomp"], "riding": ["mount_up"]}}
        units = cs.unit_of_clip(char, ["walk", "charge", "charge_start", "stomp", "mount_up"])
        self.assertEqual(units["walk"], cs.BASE_UNIT)
        self.assertEqual(units["charge_start"], "group:fight")
        self.assertEqual(units["mount_up"], "group:riding")

    def test_a_pattern_without_a_clip_fails(self):
        with self.assertRaises(SystemExit):
            cs.unit_of_clip({"load_groups": {"fight": ["nothing*"]}}, ["walk"])

    def test_a_clip_in_two_groups_fails(self):
        with self.assertRaises(SystemExit):
            cs.unit_of_clip({"load_groups": {"a": ["walk"], "b": ["wal*"]}}, ["walk"])


class ReleasedTests(unittest.TestCase):
    def test_a_released_export_is_not_refreshed(self):
        path = cs.GAME / "assets" / "runtime" / "creatures" / "firnhauer" / "v1" / "library.json"
        before = path.read_bytes()
        with self.assertRaises(SystemExit):
            cs.refresh_runtime("firnhauer", "v1")
        self.assertEqual(path.read_bytes(), before)


if __name__ == "__main__":
    unittest.main()
