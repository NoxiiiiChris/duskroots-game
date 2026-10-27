"""Checks of the proof's compositing (rider_proof.composite; no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_rider_proof.py"
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rider_proof  # noqa: E402
import mount_depth  # noqa: E402

STEP = 4.0
MOUNT_RGBA, RIDER_RGBA = (200, 200, 200, 255), (10, 10, 10, 255)


def _layer(pixels: dict[tuple[int, int], float], rgba: tuple, size: tuple[int, int]) -> tuple[Image.Image, Image.Image]:
    img = Image.new("RGBA", size)
    for p in pixels:
        img.putpixel(p, rgba)
    return img, mount_depth.encode(pixels, img, STEP)


class CompositeTests(unittest.TestCase):
    def setUp(self) -> None:
        # the mount: a row at depth 0 with a part 40 px nearer at x 6; the rider: one column at its contact depth
        self.mount, self.mount_depth = _layer({(x, 5): (40.0 if x == 6 else 0.0) for x in range(2, 10)},
                                              MOUNT_RGBA, (12, 12))
        self.rider, self.rider_depth = _layer({(1, y): 0.0 for y in range(0, 4)}, RIDER_RGBA, (4, 4))

    def run_at(self, seat_x: float, seat_depth: float) -> tuple[Image.Image, Image.Image]:
        # the rider's contact (1, 2) at depth 0 laid on the seat: its column spans y 3 to 6, crossing the row
        return rider_proof.composite(self.mount, self.mount_depth, self.rider, self.rider_depth,
                                     [seat_x, 5.0, seat_depth], [1.0, 2.0, 0.0], STEP)

    def test_the_rider_in_front_covers_the_mount(self):
        out, mask = self.run_at(4.0, 20.0)
        self.assertEqual(out.getpixel((4, 5)), RIDER_RGBA)
        self.assertEqual(out.getpixel((4, 3)), RIDER_RGBA)       # where the mount is empty
        self.assertEqual(out.getpixel((3, 5)), MOUNT_RGBA)
        self.assertEqual(mask.getchannel("A").getbbox(), None)

    def test_a_nearer_part_of_the_mount_covers_the_rider_and_is_masked(self):
        out, mask = self.run_at(6.0, 20.0)
        self.assertEqual(out.getpixel((6, 5)), MOUNT_RGBA)
        self.assertEqual(out.getpixel((6, 4)), RIDER_RGBA)
        self.assertEqual(mask.getpixel((6, 5)), rider_proof.COVER_RGBA)
        self.assertEqual(mask.getchannel("A").getbbox(), (6, 5, 7, 6))

    def test_a_rider_behind_the_mount_is_hidden_where_they_overlap(self):
        out, _ = self.run_at(4.0, -20.0)
        self.assertEqual(out.getpixel((4, 5)), MOUNT_RGBA)
        self.assertEqual(out.getpixel((4, 4)), RIDER_RGBA)

    def test_equal_depth_goes_to_the_rider(self):
        out, _ = self.run_at(4.0, 0.0)
        self.assertEqual(out.getpixel((4, 5)), RIDER_RGBA)


class RiderClassTests(unittest.TestCase):
    def test_steps_follow_the_seat_and_stop_at_the_outermost_class(self):
        walk_rolls = [-1.6, -1.1, -0.7, -0.2, 0.3, 0.7, 1.2, 1.6]
        self.assertEqual([rider_proof._steps(r, rider_proof.ROLL_UNIT_DEG, 2) for r in walk_rolls],
                         [-2, -1, -1, 0, 0, 1, 2, 2])
        self.assertEqual(rider_proof._steps(-0.5 * rider_proof.ROLL_UNIT_DEG, rider_proof.ROLL_UNIT_DEG, 2), -1)

    def test_a_dipping_front_leans_forward_and_a_rising_seat_sinks_in(self):
        self.assertEqual(rider_proof.rider_class(-9.0, 0.0, 0.004, 0), "lean2_sway0_bob1")
        self.assertEqual(rider_proof.rider_class(3.0, 0.0, -0.004, 0), "lean-1_sway0_bob-1")

    def test_a_turned_rider_feels_the_tilt_in_its_own_facing(self):
        # facing back: pitch and roll both reverse
        self.assertEqual(rider_proof.rider_class(-3.0, 1.6, 0.0, 180), "lean-1_sway-2_bob0")
        # facing the mount's right: the mount's dipping front lifts the rider's right side (the mount's back)
        self.assertEqual(rider_proof.rider_class(-3.0, 0.0, 0.0, -90), "lean0_sway2_bob0")
        # facing the mount's left: the mount's right side up dips the rider's front
        self.assertEqual(rider_proof.rider_class(0.0, 3.0, 0.0, 90), "lean1_sway0_bob0")


class StaleInputTests(unittest.TestCase):
    """The page refuses inputs that do not belong together (Codex review 2026-10-27: new mount frames with
    seat anchors of an older master)."""

    def run_with(self, anchors: dict, rider: dict, fresh: bool = True) -> list[str]:
        char = {"animations": {c: {"frame_durations_ms": [100]} for c in rider_proof.PROOF_CLIPS}, "mount": {}}
        stamp = lambda c: "rider-master" if c.get("rider") else "mount-master"  # noqa: E731
        with mock.patch.object(rider_proof.gait_preview, "master_stamp", side_effect=stamp), \
                mock.patch.object(rider_proof.gait_preview, "load_stamps", return_value={}), \
                mock.patch.object(rider_proof.gait_preview, "fresh", return_value=fresh), \
                mock.patch.object(rider_proof, "_load_rider", return_value=({"rider": True}, {})):
            return rider_proof.stale_inputs(char, anchors, rider)

    def test_matching_inputs_pass(self):
        rider = {"master": "rider-master", "profile": rider_proof.RIDER_PROFILE}
        self.assertEqual(self.run_with({"master": "mount-master"}, rider), [])

    def test_new_mount_frames_with_old_seat_anchors_are_refused(self):
        rider = {"master": "rider-master", "profile": rider_proof.RIDER_PROFILE}
        self.assertEqual(self.run_with({"master": "older"}, rider), ["the seat anchors were measured on another master"])
        self.assertEqual(self.run_with({}, rider), ["the seat anchors were measured on another master"])

    def test_stale_frames_and_an_old_rider_are_refused(self):
        faults = self.run_with({"master": "mount-master"}, {"master": "older", "profile": rider_proof.RIDER_PROFILE},
                               fresh=False)
        self.assertEqual(len(faults), 2)
        self.assertIn("not rendered from the master as it is now", faults[0])
        self.assertIn("stand-in rider", faults[1])


if __name__ == "__main__":
    unittest.main()
