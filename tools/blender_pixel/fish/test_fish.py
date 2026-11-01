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


class ExportTests(unittest.TestCase):
    """export_fish.py (F1): the pivot at the body's axis, the swim table, the forms and a fail-closed export."""

    REVIEW = {"pivot": [64, 112], "pixel_size": character.GAME_PIXEL_SIZE,
              "pace_bl_s": {"swim": 1.0, "sprint": 3.0, "hover": 0.0}, "turn_deg": {"turn_left": 45.0},
              "loop": {"swim": True, "sprint": True, "hover": True, "snap": False},
              "timing_ms": {"swim": [100] * 6, "hover": [200] * 4}, "phases": {"jump": {"takeoff": 0}}}

    def test_the_pivot_is_the_body_axis(self):
        import export_fish
        for name, kind in duskroot.KINDS.items():
            lift = round(MODELS[name].axis_z * math.cos(math.radians(export_fish.CAMERA_ELEVATION_DEG))
                         / character.GAME_PIXEL_SIZE)
            self.assertGreater(lift, 0, name)
            self.assertEqual(export_fish.pivot(kind, self.REVIEW), [64, 112 - lift], name)

    def test_the_swim_table_is_in_metres(self):
        import export_fish
        kind = duskroot.KINDS["trout"]
        table = export_fish.swim_table(kind, self.REVIEW)
        self.assertEqual(table["paces_m_s"], {"swim": round(kind.anatomy.length_m, 4), "sprint": round(3 * kind.anatomy.length_m, 4)})
        self.assertEqual(table["loops"], ["swim", "sprint", "hover"])
        self.assertEqual(table["jump"], {"takeoff": 0})
        self.assertFalse(table["rests"])

    def test_one_plain_form_and_glow_only_where_the_element_glows(self):
        import export_fish
        for name, kind in duskroot.KINDS.items():
            table = export_fish.forms_table(kind, morphs.MORPHS[name]())
            self.assertEqual(sum(1 for row in table.values() if row["plain"]), 1, name)
            glows = kind.element in morphs.GLOW
            self.assertTrue(all(("glow" in row) == glows for row in table.values()), name)

    def test_an_existing_export_is_never_written_over(self):
        import export_fish
        with tempfile.TemporaryDirectory() as tmp:
            under = Path(tmp)
            export_fish.folder("trout", "v1", None, under).mkdir(parents=True)
            kind = duskroot.KINDS["trout"]
            morph = morphs.MORPHS["trout"]()[0]
            source = under / "source"
            (source / "trout" / morph.name).mkdir(parents=True)
            (source / "trout" / morph.name / "library.json").write_text(
                '{"schema_version": "fish-review-1", "character": "fish_trout"}')
            with self.assertRaises(SystemExit):
                export_fish.export_morph(kind, morph, source, "v1", True, {}, under)

    def test_a_short_source_path_is_named_and_a_failed_export_leaves_nothing(self):
        # Regression (Codex 2026-10-25): a short --source broke the provenance after the frames were written,
        # and the half folder then refused every next try.
        import export_fish
        self.assertEqual(export_fish.source_label(export_fish.REPO / "build" / "fish" / "export"), "build/fish/export")
        with mock.patch("pathlib.Path.cwd", return_value=export_fish.REPO):
            self.assertEqual(export_fish.source_label(export_fish.REPO / "review"), "review")
        with tempfile.TemporaryDirectory() as tmp:
            under = Path(tmp)
            self.assertEqual(export_fish.source_label(under / "fish-review"), str((under / "fish-review").resolve()))
            kind = duskroot.KINDS["trout"]
            morph = morphs.MORPHS["trout"]()[0]
            source = under / "source"
            (source / "trout" / morph.name).mkdir(parents=True)
            # A review library that names a frame the folder lacks: the export fails half way, after its
            # first frame is written.
            (source / "trout" / morph.name / "library.json").write_text(
                '{"schema_version": "fish-review-1", "character": "fish_trout", "timing_ms": {"swim": [100, 100]}, '
                '"directions": ["south"]}')
            (source / "trout" / morph.name / "swim" / "south").mkdir(parents=True)
            (source / "trout" / morph.name / "swim" / "south" / "frame_00.png").write_bytes(b"png")
            # A folder the export did not make survives it, whatever its name (Codex 2026-10-25).
            other = export_fish.folder("trout", "v1", None, under).with_name("v1.partial")
            other.mkdir(parents=True)
            (other / "keep.txt").write_text("kept")
            with self.assertRaises(SystemExit):
                export_fish.export_morph(kind, morph, source, "v1", True, {}, under)
            self.assertFalse(export_fish.folder("trout", "v1", None, under).exists())
            self.assertTrue((other / "keep.txt").is_file())
            self.assertEqual(sorted(p.name for p in other.parent.iterdir()), ["v1.partial"])
            with self.assertRaises(SystemExit):
                export_fish.export_morph(kind, morph, source, "v1.partial", True, {}, under)


class FishTableTests(unittest.TestCase):
    """The game's fish table (fish F2, F3): every kind has its band, its body's reach and its waters, the file is
    current."""

    def test_every_kind_has_a_band_and_a_body(self) -> None:
        import fish_table
        data = fish_table.table()
        self.assertEqual(set(data["kinds"]), {f"fish_{name}" for name in duskroot.KINDS})
        for name, row in data["kinds"].items():
            self.assertIn(row["band"], data["bands"], name)
            self.assertGreater(row["back_m"], 0.0, name)
            self.assertGreater(row["belly_m"], 0.0, name)

    def test_bands_split_the_column_in_order(self) -> None:
        import fish_table
        bands = fish_table.BANDS
        self.assertEqual(bands["surface"][0], 0.0)
        self.assertEqual(bands["surface"][1], bands["middle"][0])
        self.assertEqual(bands["middle"][1], bands["bottom"][0])
        self.assertEqual(bands["bottom"][1], 1.0)

    def test_every_kind_has_its_waters(self) -> None:
        """The waters table (fish F3, user 2026-10-25): cave kinds only in caves, special kinds only in special
        waters, schools of 6 to 12, the rare ones alone in deep water, every form of the export named."""
        import fish_table
        data = fish_table.table()
        waters = {fish_table.STREAM, fish_table.RIVER, fish_table.LAKE, fish_table.SPECIAL, fish_table.CAVE}
        for name, row in data["kinds"].items():
            self.assertTrue(row["waters"] and set(row["waters"]) <= waters, name)
            self.assertTrue(set(row["climates"]) <= set(fish_table.CLIMATES), name)
            least, most = row["group"]
            self.assertTrue(1 <= least <= most, name)
            self.assertEqual(row["school"], (least, most) == (6, 12), name)
            if row["rare"]:
                self.assertEqual((least, most, row["deep"]), (1, 1, True), name)
            self.assertGreaterEqual(len(row["forms"]), 2, name)
            only_cave = name in ("fish_cave_tetra", "fish_cave_loach")
            self.assertEqual(row["waters"] == [fish_table.CAVE], only_cave, name)
            self.assertEqual(fish_table.CAVE in row["waters"], only_cave, name)
            self.assertEqual(fish_table.SPECIAL in row["waters"], name in ("fish_lantern", "fish_veil"), name)
            self.assertEqual(row["predator"], name in ("fish_pike", "fish_wels"), name)

    def test_written_table_is_current(self) -> None:
        import fish_table
        self.assertEqual(fish_table.TABLE.read_text(), fish_table.text(fish_table.table()))


if __name__ == "__main__":
    unittest.main()
