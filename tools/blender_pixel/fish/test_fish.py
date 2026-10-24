"""Checks of the fish palette's data and geometry (no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel/fish -p "test_fish.py"
"""
from __future__ import annotations

import math
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import anatomy  # noqa: E402
import character  # noqa: E402
import duskroot  # noqa: E402
import morphs  # noqa: E402
import swim  # noqa: E402

BEAT_GRID_MS = 100     # every pose lasts a whole number of the world's beats (100 ms)
MID_BODY = (0.2, 0.8)  # body positions where every face must point away from the axis


def _normal(a: tuple, b: tuple, c: tuple) -> tuple:
    u = [b[i] - a[i] for i in range(3)]
    v = [c[i] - a[i] for i in range(3)]
    return (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])


def _centroid(points: list) -> list:
    return [sum(p[i] for p in points) / len(points) for i in range(3)]


MODELS = {name: anatomy.build(kind.anatomy) for name, kind in duskroot.KINDS.items()}


class FishDataTests(unittest.TestCase):
    def test_every_kind_has_morphs_and_clips(self):
        self.assertEqual(set(morphs.MORPHS), set(duskroot.KINDS))
        for name in duskroot.KINDS:
            self.assertGreaterEqual(len(morphs.MORPHS[name]()), 2, name)
            self.assertTrue(swim.clips(name), name)

    def test_every_face_of_every_morph_has_a_colour(self):
        for name, kind in duskroot.KINDS.items():
            body = anatomy.Body(kind.anatomy)
            for morph in morphs.MORPHS[name]():
                tones = {morph.tone(face, body.top_f, body.bottom_f) for face in MODELS[name].faces}
                missing = sorted(str(t) for t in tones if t not in morph.colours)
                self.assertEqual(missing, [], f"{name}/{morph.name}")

    def test_glow_is_the_one_tone_named_glow(self):
        for name, kind in duskroot.KINDS.items():
            for morph in morphs.MORPHS[name]():
                char = character.character(name, morph, kind.anatomy.length_m)
                if morph.glow:
                    self.assertEqual(tuple(char["bands"]["glow"]), tuple(morph.colours["glow"]), morph.name)

    def test_poses_are_finite_and_the_null_pose_is_the_rest(self):
        for name, model in MODELS.items():
            self.assertEqual(swim.posed(model, name, swim.Pose()), [tuple(v) for v in model.verts], name)
            for clip in swim.clips(name):
                for pose, _ in clip.poses:
                    verts = swim.posed(model, name, pose)
                    self.assertEqual(len(verts), len(model.verts))
                    self.assertTrue(all(math.isfinite(c) for v in verts for c in v), f"{name}/{clip.name}")

    def test_clip_durations_sit_on_the_beat(self):
        for name in duskroot.KINDS:
            for clip in swim.clips(name):
                for _, ms in clip.poses:
                    self.assertEqual(ms % BEAT_GRID_MS, 0, f"{name}/{clip.name}")

    def test_body_and_eyes_face_outward(self):
        for name, model in MODELS.items():
            eyes: dict = {}
            for face in model.faces:
                pts = [model.verts[i] for i in face.verts]
                n = _normal(*pts[:3])
                c = _centroid(pts)
                if face.part == "body" and MID_BODY[0] <= face.at["s"] <= MID_BODY[1]:
                    # away from the body's axis (x = 0; its height: the face's own height minus its offset)
                    axis_z = c[2] - face.at["z"]
                    self.assertGreater(n[0] * c[0] + n[2] * (c[2] - axis_z), 0.0, f"{name} body at s={face.at['s']:.2f}")
                elif face.part == "eye":
                    eyes.setdefault(face.at["side"], []).append((n, c, face.verts))
            for side, faces in eyes.items():
                centre = _centroid([model.verts[i] for _, _, verts in faces for i in verts])
                inward = sum(1 for n, c, _ in faces if sum(n[i] * (c[i] - centre[i]) for i in range(3)) < 0)
                self.assertEqual(inward, 0, f"{name} eye on side {side}")


class ReviewPostTests(unittest.TestCase):
    """review.py post with one rendered morph (render_blender --morph): it posts that one and only that one."""

    def _post(self, raw: Path, *args: str) -> list[str]:
        import review
        posted: list[str] = []
        with mock.patch.object(review, "RAW", raw), \
                mock.patch.object(review, "post_morph", lambda kind, morph: posted.append(f"{kind}/{morph.name}")), \
                mock.patch.object(sys, "argv", ["review.py", "post", *args]), mock.patch("builtins.print"):
            review.main()
        return posted

    def test_one_rendered_morph_is_posted_alone(self):
        with tempfile.TemporaryDirectory() as tmp:
            raw = Path(tmp)
            (raw / "trout" / "spark").mkdir(parents=True)
            (raw / "trout" / "spark" / "manifest.json").write_text("{}")
            self.assertEqual(self._post(raw, "trout", "--morph", "spark"), ["trout/spark"])
            # without the filter the unrendered morphs fail closed instead of posting a partial kind
            with self.assertRaises(SystemExit):
                self._post(raw, "trout")
            with self.assertRaises(SystemExit):
                self._post(raw, "trout", "--morph", "nope")


if __name__ == "__main__":
    unittest.main()
