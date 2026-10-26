"""Checks of the review renders' stamps (gait_preview.py) against the pose-style sheet's variant renders
(style_sheet.py), which pass through the same folders (no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_gait_preview.py"
"""
from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gait_preview  # noqa: E402
import style_sheet  # noqa: E402

CREATURE = "firnhauer"
STAMP = "123:456"
POSES = 3


class StampTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.pixel = root / "pixel"
        self.out = mock.patch.object(gait_preview, "OUT", root / "review")
        self.out.start()

    def tearDown(self) -> None:
        self.out.stop()
        self.tmp.cleanup()

    def frames(self, clip: str, poses: int = POSES) -> None:
        for d in gait_preview.DIR_NAMES:
            folder = self.pixel / clip / d
            folder.mkdir(parents=True, exist_ok=True)
            for pose in range(poses):
                (folder / f"{pose:03d}.png").write_bytes(b"")

    def test_fresh_needs_the_stamp_and_every_frame(self):
        self.frames("walk")
        self.assertTrue(gait_preview.fresh({"walk": STAMP}, "walk", STAMP, self.pixel, POSES))
        self.assertFalse(gait_preview.fresh({"walk": "other"}, "walk", STAMP, self.pixel, POSES))
        self.assertFalse(gait_preview.fresh({}, "walk", STAMP, self.pixel, POSES))
        self.assertFalse(gait_preview.fresh({"walk": STAMP}, "walk", STAMP, self.pixel, POSES + 1))

    def test_frames_removed_by_another_tool_are_not_fresh(self):
        self.frames("walk")
        for f in (self.pixel / "walk" / "N").glob("*.png"):
            f.unlink()
        self.assertFalse(gait_preview.fresh({"walk": STAMP}, "walk", STAMP, self.pixel, POSES))

    def test_forget_drops_only_the_named_clips(self):
        gait_preview.save_stamps(CREATURE, {"walk": STAMP, "amble": STAMP})
        gait_preview.forget(CREATURE, ["walk", "style_idle"])
        self.assertEqual(gait_preview.load_stamps(CREATURE), {"amble": STAMP})

    def test_the_style_sheet_forgets_before_it_renders(self):
        """gait_preview render, then style_sheet render (even one that stops at once): the review's stamps
        of those clips are gone, so the next gait_preview render renders them again."""
        self.frames("walk")
        gait_preview.save_stamps(CREATURE, {"walk": STAMP, "amble": STAMP})
        with mock.patch.object(style_sheet.build, "load", side_effect=RuntimeError("stopped")):
            with self.assertRaises(RuntimeError):
                style_sheet.render(CREATURE, "stark", ["walk"])
        stamps = gait_preview.load_stamps(CREATURE)
        self.assertNotIn("walk", stamps)
        self.assertFalse(gait_preview.fresh(stamps, "walk", STAMP, self.pixel, POSES))
        self.assertEqual(stamps, {"amble": STAMP})


if __name__ == "__main__":
    unittest.main()
