"""Regression tests for the foundation-gated idle candidate contract."""

import json
from pathlib import Path
import unittest

from PIL import Image

import idle
from production import digest


ROOT = Path(__file__).resolve().parents[2]
POINTER = ROOT / ".agents/skills/duskroot-animate/foundation/active_foundation.json"
FAILED_CANDIDATE = ROOT / "artifacts/animation-candidates/duskroot-default-idle-20260913-v3"
CANDIDATE = ROOT / "artifacts/animation-candidates/duskroot-default-idle-20260913-v4-r6"
SCHEMAS = ROOT / "docs/animation-pipeline/schemas"


class IdleArchitectureContract(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.foundation = idle.load_foundation(ROOT, POINTER)
        cls.manifest = json.loads((CANDIDATE / "manifest.json").read_text(encoding="utf-8"))

    def test_foundation_gate_is_promoted_and_hashed(self):
        pointer = self.foundation["pointer"]
        self.assertEqual(pointer["state"], "FOUNDATION_PROMOTED")
        self.assertEqual(pointer["foundation_version"], "1.0.0")
        self.assertEqual(pointer["human_approval"], "APPROVED")
        self.assertTrue(pointer["animation_ready"])
        self.assertEqual(digest(POINTER), self.manifest["source_foundation_hashes"]["active_foundation_pointer"])

    def test_clip_contract_and_review_boundary(self):
        self.assertEqual(self.manifest["character_id"], "duskroot_default")
        self.assertEqual(self.manifest["foundation_version"], "1.0.0")
        self.assertEqual(self.manifest["direction_order"], idle.DIRECTION_ORDER)
        self.assertEqual(self.manifest["frame_count"], 13)
        self.assertEqual(self.manifest["frame_count"], idle.FRAME_COUNT)
        self.assertEqual(self.manifest["durations_ms"], [300] * 13)
        self.assertIn("Twelve explicit idle motion phases", self.manifest["frame_count_reason"])
        self.assertEqual(self.manifest["repair_state"], "IDLE_CLIP_REPAIRED_AWAITING_HUMAN_REVIEW")
        self.assertTrue(self.manifest["loop"])
        self.assertEqual(self.manifest["qa_status"], {
            "machine": "PASS",
            "visual": "REVIEW",
            "human": "PENDING",
            "integration": "NOT_AUTHORIZED",
        })

        clip_qa = json.loads((CANDIDATE / "qa/clip_qa_report.json").read_text(encoding="utf-8"))
        self.assertEqual(clip_qa["overall"], "PASS")
        self.assertEqual(clip_qa["visual_status"], "REVIEW")
        self.assertEqual(clip_qa["human_review"], "PENDING")
        self.assertFalse(clip_qa["integration_authorized"])
        self.assertEqual(clip_qa["repeat_render"]["frames_checked"], 104)
        self.assertTrue(clip_qa["repeat_render"]["byte_identical"])
        self.assertEqual(clip_qa["repeat_render"]["status"], "PASS")
        self.assertEqual(clip_qa["provenance"]["visible_unknown_pixels"], 0)
        self.assertEqual(clip_qa["provenance"]["status"], "PASS")
        self.assertEqual(clip_qa["artifact_forensics"]["status"], "IDLE_CLIP_REPAIR_REQUIRED")
        self.assertEqual(clip_qa["artifact_forensics"]["affected_frame_count"], 56)
        for direction in idle.DIRECTION_ORDER:
            direction_qa = json.loads((CANDIDATE / f"qa/frame_qa_{direction}.json").read_text(encoding="utf-8"))
            self.assertEqual(direction_qa["provenance"]["status"], "PASS")
            self.assertEqual(direction_qa["transparent_padding_integrity"]["status"], "PASS")
            self.assertEqual(direction_qa["delta_attribution"]["status"], "PASS")
            self.assertEqual(direction_qa["artifact_geometry"]["status"], "PASS")
            self.assertEqual(direction_qa["stateless_rendering"]["status"], "PASS")

    def test_all_frames_are_native_binary_alpha_and_frame_zero_is_identity(self):
        for direction in idle.DIRECTION_ORDER:
            frame_paths = self.manifest["directions"][direction]["frames"]
            self.assertEqual(len(frame_paths), 13)
            foundation_path = self.foundation["sources"][direction]
            with Image.open(foundation_path) as foundation_image:
                foundation_bytes = foundation_image.convert("RGBA").tobytes()
            for index, relative in enumerate(frame_paths):
                path = CANDIDATE / relative
                self.assertTrue(path.is_file(), relative)
                with Image.open(path) as image:
                    self.assertEqual(image.format, "PNG")
                    self.assertEqual(image.mode, "RGBA")
                    self.assertEqual(image.size, (256, 256))
                    self.assertFalse(set(image.getchannel("A").getdata()) - {0, 255})
                    alpha = image.getchannel("A").copy()
                    if index == 0:
                        self.assertEqual(image.convert("RGBA").tobytes(), foundation_bytes, direction)
                        self.assertEqual(digest(path), digest(foundation_path))
                provenance_path = CANDIDATE / self.manifest["directions"][direction]["provenance_maps"][index]
                with Image.open(provenance_path) as provenance:
                    self.assertEqual(provenance.mode, "L")
                    visible_labels = {
                        label
                        for label, pixel in zip(provenance.getdata(), alpha.getdata())
                        if pixel
                    }
                    self.assertTrue(visible_labels <= {1, 2, 3})
                    self.assertNotIn(0, visible_labels)

    def test_required_schemas_are_valid_json(self):
        schema_names = (
            "clip-manifest.schema.json",
            "direction-manifest.schema.json",
            "frame-pose.schema.json",
            "motion-constraints.schema.json",
            "frame-qa-report.schema.json",
            "clip-qa-report.schema.json",
            "clip-review-package.schema.json",
        )
        for name in schema_names:
            schema = json.loads((SCHEMAS / name).read_text(encoding="utf-8"))
            self.assertEqual(schema["$schema"], "https://json-schema.org/draft/2020-12/schema")
            self.assertIn("$id", schema)

    def test_candidate_contains_no_godot_sidecars(self):
        sidecars = list(CANDIDATE.rglob("*.uid")) + list(CANDIDATE.rglob("*.import"))
        self.assertEqual(sidecars, [])

    def test_failed_v3_is_preserved_and_explicitly_rejected_for_repair(self):
        forensics = json.loads((CANDIDATE / "forensics/artifact_forensics.json").read_text(encoding="utf-8"))
        failed_status = json.loads((CANDIDATE / "forensics/failed_candidate_status.json").read_text(encoding="utf-8"))
        self.assertEqual(forensics["state"], "IDLE_CLIP_REPAIR_REQUIRED")
        self.assertEqual(forensics["affected_frame_count"], 56)
        self.assertTrue(forensics["preserved_without_overwrite"])
        self.assertEqual(len(forensics["debug_files"]), 56 * 8)
        self.assertTrue(all(len(record["debug_paths"]) == 8 for record in forensics["affected_frames"]))
        self.assertTrue(failed_status["do_not_integrate"])
        self.assertEqual(forensics["failed_candidate_manifest_sha256"], digest(FAILED_CANDIDATE / "manifest.json"))
        for relative, expected_hash in forensics["failed_frame_hashes"].items():
            self.assertEqual(digest(FAILED_CANDIDATE / relative), expected_hash)

    def test_transparent_padding_does_not_erase_black_source_pixels(self):
        source = idle.transparent_rgba((8, 8))
        source.putpixel((3, 3), (0, 0, 0, 255))
        moved, labels = idle.move_layer_with_provenance(source, 1, 0)
        self.assertEqual(moved.getpixel((4, 3)), (0, 0, 0, 255))
        self.assertEqual(moved.getpixel((0, 0)), idle.TRANSPARENT_RGBA)
        self.assertEqual(labels.getpixel((4, 3)), idle.PROVENANCE_CODES["PART_PIXEL"])

    def test_integer_translation_is_exact_in_all_directions(self):
        source = idle.transparent_rgba((256, 256))
        source.putpixel((20, 30), (8, 9, 10, 255))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            moved, _ = idle.move_layer_with_provenance(source, dx, dy)
            self.assertEqual(moved.getpixel((20 + dx, 30 + dy)), (8, 9, 10, 255))

    def test_front_layer_wins_with_part_provenance_on_overlap(self):
        back = idle.transparent_rgba((256, 256))
        front = idle.transparent_rgba((256, 256))
        back.putpixel((40, 40), (1, 2, 3, 255))
        front.putpixel((40, 40), (4, 5, 6, 255))
        output, labels = idle.compose_with_provenance(
            {"back": back, "front": front},
            {"back": idle.labels_for_image(back, 17), "front": idle.labels_for_image(front, 18)},
            ["back", "front"],
        )
        self.assertEqual(output.getpixel((40, 40)), (4, 5, 6, 255))
        self.assertEqual(labels.getpixel((40, 40)), 18)

    def test_fresh_frame_has_no_stale_memory_and_is_deterministic(self):
        base = Image.open(self.foundation["sources"]["N"]).convert("RGBA")
        parts, info = idle.build_layers(base, "N", self.foundation["landmarks"])
        info["landmarks"] = self.foundation["landmarks"]["directions"]["N"]["landmarks"]
        motion = idle.MOTION_PLAN[6]
        first = idle.render_frame(base, parts, info, "N", motion)
        second = idle.render_frame(base, parts, info, "N", motion)
        self.assertEqual(first[0].tobytes(), second[0].tobytes())
        self.assertEqual(first[2].tobytes(), second[2].tobytes())
        identity = idle.render_frame(base, parts, info, "N", idle.MOTION_PLAN[0])
        self.assertEqual(identity[0].tobytes(), base.tobytes())
        self.assertEqual(identity[3]["provenance"]["unknown_visible_pixels"], 0)

    def test_rectangular_opaque_delta_is_detected(self):
        expected = idle.transparent_rgba((256, 256))
        actual = expected.copy()
        for y in range(80, 84):
            for x in range(60, 75):
                actual.putpixel((x, y), (0, 0, 0, 255))
        points = idle.unexpected_opaque_points(actual, expected)
        regions = idle.suspicious_regions(actual, points, "regression test")
        self.assertEqual(len(points), 60)
        self.assertEqual(regions[0]["bbox"], [60, 80, 75, 84])
        self.assertTrue(regions[0]["suspicious_geometry"])


if __name__ == "__main__":
    unittest.main()
