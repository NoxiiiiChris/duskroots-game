"""Checks of the herd clips and the trunk lift's rider phases (herd.py, rider_proof.placements; no Blender).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_herd.py"
"""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import herd  # noqa: E402
import rider_proof  # noqa: E402


class _Body:
    """Pose parts handed back as they are (the counts and the phases need no rig)."""

    @staticmethod
    def p(**parts) -> dict:
        return parts


class RiderPhaseTests(unittest.TestCase):
    def test_every_pose_of_a_mount_clip_names_where_the_rider_is(self):
        char = json.loads((HERE / "character.json").read_text())
        for clip in ("mount_up", "dismount"):
            poses = herd.CLIPS[clip](_Body())
            self.assertEqual(len(herd.RIDER[clip]), len(poses), clip)
            self.assertEqual(char["animations"][clip]["game"]["rider"], herd.RIDER[clip], clip)
            self.assertEqual(len(char["animations"][clip]["frame_durations_ms"]), len(poses), clip)
            self.assertLessEqual(set(herd.RIDER[clip]), set(herd.RIDER_PHASES))
            self.assertEqual(set(herd.RIDER[clip]), set(rider_proof.PHASES), clip)   # the proof places every phase

    def test_mounting_runs_ground_step_seat_and_back(self):
        self.assertEqual(herd.RIDER["mount_up"][0], "ground")
        self.assertEqual(herd.RIDER["mount_up"][-1], "seat")
        self.assertEqual(herd.RIDER["dismount"][0], "seat")
        self.assertEqual(herd.RIDER["dismount"][-1], "ground")
        self.assertEqual(herd.mount_up(_Body())[-1], {})
        self.assertEqual(herd.dismount(_Body())[-1], {})


class PlacementTests(unittest.TestCase):
    MAN = {"seat": {"S": [5, 5, 0], "N": [6, 6, 0]},
           "contact": {name: {"S": [9, 9, 0], "N": [8, 8, 0], "E": [7, 7, 0]} for name in ("stand", "step", "lift", "climb")}}

    @staticmethod
    def turned(deg: float) -> str:
        return {0: "S", 90: "E", 180: "N"}[deg % 360]

    def test_every_phase_gets_its_picture_anchor_and_facing(self):
        spec = {"game": {"rider": ["ground", "step", "lift", "climb", "settle", "seat"]}}
        seats = [[0, 0, 0], [1, 1, 1], [2, 2, 2], [3, 3, 3], [4, 4, 4], [5, 5, 5]]
        scoop = [[10, 0, 0], [11, 0, 0], [12, 0, 0], [13, 0, 0], [14, 0, 0], [15, 0, 0]]
        place = rider_proof.placements(spec, seats, scoop, self.MAN, self.turned)
        self.assertEqual(place(0, "k", 0), ("stand", [11, 0, 0], [8, 8, 0], "N"))   # at the step's spot, facing the mount
        self.assertEqual(place(1, "k", 0), ("step", [11, 0, 0], [8, 8, 0], "N"))
        self.assertEqual(place(2, "k", 0), ("lift", [12, 0, 0], [8, 8, 0], "N"))
        self.assertEqual(place(3, "k", 0), ("climb", [13, 0, 0], [7, 7, 0], "E"))   # turned aside
        self.assertEqual(place(4, "k", 0), (rider_proof.SETTLE_CLASS, [4, 4, 4], [5, 5, 0], "S"))
        self.assertEqual(place(5, "lean1_sway0_bob0", 180), ("lean1_sway0_bob0", [5, 5, 5], [6, 6, 0], "N"))

    def test_a_clip_without_phases_keeps_the_rider_seated(self):
        place = rider_proof.placements({}, [[1, 2, 3]], None, self.MAN, self.turned)
        self.assertEqual(place(0, "k", 0), ("k", [1, 2, 3], [5, 5, 0], "S"))


if __name__ == "__main__":
    unittest.main()
