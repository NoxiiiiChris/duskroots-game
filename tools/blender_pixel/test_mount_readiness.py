"""Checks of the mount readiness data (mount_depth.py, seat_anchor_data.py; no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel -p "test_mount_readiness.py"
"""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mount_depth  # noqa: E402
import seat_anchor_data  # noqa: E402

STEP = 4.0


def _frame(opaque: list[tuple[int, int]], size: tuple[int, int] = (8, 8)) -> Image.Image:
    img = Image.new("RGBA", size)
    for p in opaque:
        img.putpixel(p, (10, 20, 30, 255))
    return img


class DepthImageTests(unittest.TestCase):
    def test_round_trip_in_whole_steps(self):
        depths = {(1, 1): 0.0, (2, 1): 8.0, (3, 1): -12.0, (4, 1): 11.0}
        img = mount_depth.encode(depths, _frame(list(depths)), STEP)
        back = mount_depth.decode(img, STEP)
        self.assertEqual(back, {(1, 1): 0.0, (2, 1): 8.0, (3, 1): -12.0, (4, 1): 12.0})   # 11 px rounds to 3 steps

    def test_transparent_pixels_stay_empty_even_with_a_depth(self):
        img = mount_depth.encode({(1, 1): 4.0, (5, 5): 4.0}, _frame([(1, 1)]), STEP)
        self.assertEqual(img.getpixel((5, 5)), mount_depth.EMPTY)
        self.assertEqual(img.getpixel((1, 1)), mount_depth.ZERO + 1)

    def test_an_outline_pixel_takes_the_nearest_neighbour(self):
        depths = {(2, 2): 4.0, (3, 2): 40.0}
        img = mount_depth.encode(depths, _frame([(2, 2), (3, 2), (2, 3)]), STEP)
        self.assertEqual(mount_depth.decode(img, STEP)[2, 3], 40.0)   # touches both: the one in front wins

    def test_an_opaque_pixel_far_from_the_figure_fails(self):
        far = (2 + mount_depth.FILL_REACH_PX + 1, 2)
        with self.assertRaises(ValueError):
            mount_depth.encode({(2, 2): 0.0}, _frame([(2, 2), far], (16, 8)), STEP)

    def test_a_depth_beyond_the_range_fails_instead_of_clipping(self):
        top = (mount_depth.TOP - mount_depth.ZERO) * STEP
        mount_depth.encode({(1, 1): top}, _frame([(1, 1)]), STEP)
        with self.assertRaises(ValueError):
            mount_depth.encode({(1, 1): top + STEP}, _frame([(1, 1)]), STEP)
        with self.assertRaises(ValueError):
            mount_depth.encode({(1, 1): -mount_depth.ZERO * STEP}, _frame([(1, 1)]), STEP)

    def test_depth_px_counts_toward_the_camera(self):
        self.assertAlmostEqual(mount_depth.depth_px(19.0, 20.0, 0.5), 2.0)
        self.assertAlmostEqual(mount_depth.depth_px(21.0, 20.0, 0.5), -2.0)


CHAR = {"profile": "p", "source_model": {"game_pixel_size": 0.0079},
        "animations": {"stance": {"sample_frames": [1]}, "walk": {"sample_frames": [1, 3]},
                       "rig_stress": {"sample_frames": [1]}, "idle_n": {"sample_frames": [1], "directions": ["N"]}},
        "mount": {"clips": ["*"], "except": ["rig_stress"], "rest_clip": "stance", "depth_step_px": STEP,
                  "seat": {"note": "neck"}}}
PROF = {"output_width": 32, "output_height": 32, "frame_anchor": [8, 12], "direction_order": ["N", "S"],
        "direction_file_tokens": {"N": "n", "S": "s"}}


class SeatAnchorTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.pixel = Path(self.tmp.name)
        self.load = mock.patch.object(seat_anchor_data, "_load", return_value=(CHAR, PROF))
        self.load.start()

    def tearDown(self) -> None:
        self.load.stop()
        self.tmp.cleanup()

    def post(self, clip: str, tok: str, poses: int, depth: bool = True) -> None:
        for i in range(poses):
            name = f"x_{clip}_{tok}_{i:03d}.png"
            folder = self.pixel / "main" / clip / tok
            folder.mkdir(parents=True, exist_ok=True)
            _frame([(x, y) for x in range(4, 12) for y in range(4, 12)], (32, 32)).save(folder / name)
            if depth:
                (self.pixel / mount_depth.DEPTH_DIR / clip / tok).mkdir(parents=True, exist_ok=True)
                Image.new("L", (32, 32)).save(self.pixel / mount_depth.DEPTH_DIR / clip / tok / name)

    def anchors(self, seat=(8.0, 5.0, 3.0)) -> dict:
        return {"clips": {"stance": {"N": [list(seat)], "S": [list(seat)]},
                          "walk": {"N": [list(seat)] * 2, "S": [list(seat)] * 2}, "idle_n": {"N": [list(seat)]}},
                "tilt": {"stance": [[0.0, 0.0]], "walk": [[1.0, -2.0], [0.5, 2.0]], "idle_n": [[0.0, 0.0]]},
                "fit_rms_m": {"stance": 0.0, "walk": 0.01, "idle_n": 0.0}}

    def test_mounted_clips_skip_the_review_clips(self):
        self.assertEqual(seat_anchor_data.mounted_clips(CHAR), ["stance", "walk", "idle_n"])

    def test_clean_anchors_pass(self):
        for tok in ("n", "s"):
            self.post("walk", tok, 2)
        self.assertEqual(seat_anchor_data.check("x", self.anchors(), self.pixel, ["walk"]), [])

    def test_faults_are_named(self):
        for tok in ("n", "s"):
            self.post("walk", tok, 2, depth=tok == "n")
        anchors = self.anchors(seat=(25.0, 25.0, 3.0))   # off the figure
        anchors["fit_rms_m"]["walk"] = seat_anchor_data.FIT_RMS_M + 0.01
        faults = seat_anchor_data.check("x", anchors, self.pixel, ["walk"])
        self.assertTrue(any("bends" in f for f in faults))
        self.assertTrue(any("off the figure" in f for f in faults))
        self.assertTrue(any("walk S pose 0: no depth image" in f for f in faults))

    def test_a_missing_or_unnamed_clip_is_a_fault(self):
        anchors = self.anchors()
        del anchors["clips"]["idle_n"]
        anchors["clips"]["rig_stress"] = {"N": [[8.0, 5.0, 3.0]]}
        faults = seat_anchor_data.check("x", anchors, self.pixel, [])
        self.assertIn("idle_n: no seat measured", faults)
        self.assertIn("rig_stress: measured but not named in character.json mount", faults)

    def test_points_are_checked_and_documented(self):
        char = {**CHAR, "mount": {**CHAR["mount"], "points": {"scoop": {"bone": "SCOOP", "end": "tail",
                                                                        "clips": ["walk"]}}}}
        for tok in ("n", "s"):
            self.post("walk", tok, 2)
        anchors = self.anchors()
        with mock.patch.object(seat_anchor_data, "_load", return_value=(char, PROF)):
            self.assertIn("scoop: walk not measured", seat_anchor_data.check("x", anchors, self.pixel, ["walk"]))
            anchors["points"] = {"scoop": {"walk": {"N": [[8.0, 6.0, 1.0], [25.0, 25.0, 1.0]],
                                                    "S": [[8.0, 6.0, 1.0]] * 2}}}
            faults = seat_anchor_data.check("x", anchors, self.pixel, ["walk"])
            self.assertEqual(faults, ["scoop walk N pose 1: (25.0, 25.0) lies off the figure"])
            doc = seat_anchor_data.document("x", "v1", anchors)
        self.assertEqual(doc["points"]["scoop"]["walk"]["south"], [[8.0, 6.0, 1.0]] * 2)

    def test_points_missing_a_direction_or_a_pose_are_faults(self):
        char = {**CHAR, "mount": {**CHAR["mount"], "points": {"scoop": {"bone": "SCOOP", "end": "tail",
                                                                        "clips": ["walk"]}}}}
        anchors = self.anchors()
        with mock.patch.object(seat_anchor_data, "_load", return_value=(char, PROF)):
            anchors["points"] = {"scoop": {"walk": {}}}
            self.assertIn("scoop walk: points for [], wanted ['N', 'S']",
                          seat_anchor_data.check("x", anchors, self.pixel, []))
            anchors["points"] = {"scoop": {"walk": {"N": [[8.0, 6.0, 1.0]], "S": [[8.0, 6.0, 1.0]] * 2}}}
            self.assertIn("scoop walk ['N']: not one point per pose (2)",
                          seat_anchor_data.check("x", anchors, self.pixel, []))

    def test_document_keys_directions_by_name_and_keeps_the_tilts(self):
        doc = seat_anchor_data.document("x", "v1", self.anchors())
        self.assertEqual(doc["clips"]["walk"]["tilt"], [[1.0, -2.0], [0.5, 2.0]])
        self.assertEqual(doc["clips"]["walk"]["north"], [[8.0, 5.0, 3.0]] * 2)
        self.assertEqual(doc["rest_tilt"], [0.0, 0.0])
        self.assertEqual(doc["depth_step_px"], STEP)
        text = seat_anchor_data.dumps(doc)
        self.assertIn("[8.0, 5.0, 3.0]", text)
        self.assertIn("[1.0, -2.0]", text)
        self.assertEqual(json.loads(text), doc)


if __name__ == "__main__":
    unittest.main()
