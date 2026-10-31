"""The calf's keyed clips: the adult's clips at three quarters of their time on the 100 ms beat, their events
at the same places, and every spec in character.json matching its poses (no Blender: the pose parts are pure).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer_calf -p "test_calf_clips.py"
"""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ADULT = HERE.parent / "firnhauer"
for _path in (str(HERE.parents[1]), str(ADULT), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import calf_clips  # noqa: E402


class TimingTests(unittest.TestCase):
    def test_three_quarters_on_the_beat(self):
        self.assertEqual(calf_clips.calf_timing([200, 200, 200, 200]), [200, 100, 200, 100])
        self.assertEqual(calf_clips.calf_timing([500, 500, 500, 500]), [400, 400, 300, 400])
        self.assertEqual(calf_clips.calf_timing([300] * 8), [200, 300, 200, 200, 200, 300, 200, 200])

    def test_a_pose_keeps_a_beat(self):
        self.assertEqual(calf_clips.calf_timing([100] * 6), [100] * 6)

    def test_events_stay_on_their_poses(self):
        adult = [200, 200, 200, 100, 200, 100]
        calf = calf_clips.calf_timing(adult)
        starts = [sum(calf[:k]) for k in range(len(calf))]
        self.assertEqual(calf_clips.map_ms([600, 700], adult, calf), [starts[3], starts[4]])
        self.assertEqual(calf_clips.map_ms(1000, adult, calf), sum(calf))      # the clip's end
        self.assertEqual(calf_clips.map_ms(100, adult, calf), calf[0] // 2)    # inside a pose: its share


class SpecTests(unittest.TestCase):
    def setUp(self) -> None:
        self.char = json.loads((HERE / "character.json").read_text())
        self.adult = json.loads((ADULT / "character.json").read_text())

    def test_character_json_is_current(self):
        made = calf_clips.specs(self.adult["animations"], self.char["prefix"])
        for name, spec in made.items():
            stored = {k: v for k, v in self.char["animations"].get(name, {}).items() if k not in calf_clips.FX_KEYS}
            self.assertEqual(stored, spec, f"{name}: run calf_clips.py")

    def test_poses_match_their_times(self):
        import poses
        body = poses.Body(self.char, 0.42, amp=calf_clips.POSE_STYLE)
        adult_clips = {"idle": __import__("idles").idle, **__import__("idles").CLIPS,
                       **__import__("endings").CLIPS, **__import__("rest").CLIPS, **__import__("herd").CLIPS}
        for name in calf_clips.TAKEN:
            self.assertEqual(len(adult_clips[name](body)), len(self.char["animations"][name]["frame_durations_ms"]))
        for name, clip in calf_clips.CLIPS.items():
            self.assertEqual(len(clip(body)), len(self.char["animations"][name]["frame_durations_ms"]), name)

    def test_own_clips_end_where_the_next_begins(self):
        import poses
        body = poses.Body(self.char, 0.42, amp=calf_clips.POSE_STYLE)
        stance = body.p()
        for name in ("alarm", "hide_out", "suckle_out", "play_buck", "stand_up"):
            self.assertEqual(calf_clips.CLIPS[name](body)[-1], stance, name)
        self.assertEqual(calf_clips.lie_down(body)[-1], __import__("rest").lying(body)[0])
        self.assertEqual(calf_clips.hide_in(body)[-1], calf_clips.hide(body)[0])


if __name__ == "__main__":
    unittest.main()
