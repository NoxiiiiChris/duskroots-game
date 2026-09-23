from __future__ import annotations

import hashlib
import json
import os
import shutil
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

TOOL_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOL_DIR.parents[1]
sys.path.insert(0, str(TOOL_DIR))

from cli import generation_request, parser, promotion_review
from importer import ImportFailure, legacy_registry, normalize_character_export, safe_extract_zip
from client import PixelLabClient, PixelLabError
from prompts import StyleProfileError, compose_character_prompt, compose_variant_edit_prompt, curated_reference_set, load_style_profile
from validator import DIRECTIONS, REQUIRED_CLIPS, png_contract, validate_candidate


class PixelLabPipelineTests(unittest.TestCase):
    def test_style_profile_is_binding_and_reference_exists(self) -> None:
        profile = load_style_profile(REPO_ROOT, "duskroots_rifthollow_v2")
        prompt = compose_character_prompt(profile, "quiet field keeper", "feminine-slender")
        self.assertIn("Duskroots Rifthollow character", prompt)
        self.assertIn("distinctly narrower waist", prompt)
        self.assertIn("buttock-like split", prompt)
        self.assertIn("Avoid:", prompt)
        edit_prompt = compose_variant_edit_prompt(profile, "quiet field keeper", "feminine-slender")
        self.assertIn("all eight rotations", edit_prompt)
        self.assertIn("rear is a smooth single dome", edit_prompt)
        self.assertLessEqual(len(edit_prompt), 1000)
        self.assertLessEqual(len(compose_variant_edit_prompt(profile, "x" * 280, "feminine-slender")), 1000)
        with self.assertRaises(StyleProfileError):
            compose_variant_edit_prompt(profile, "x" * 281, "feminine-slender")

        reference_set = curated_reference_set(REPO_ROOT, profile)
        self.assertEqual(DIRECTIONS, list(reference_set["directions"]))
        self.assertEqual("6117c1c7-e9b3-43dc-8ca7-33f601b056bc", reference_set["provider_character_id"])
        provenance = json.loads(reference_set["provenance"].read_text(encoding="utf-8"))
        for direction in DIRECTIONS:
            record = provenance["directions"][direction]
            source = REPO_ROOT / record["source"]
            controlled = reference_set["directions"][direction]
            self.assertTrue(source.is_file())
            self.assertEqual(record["sha256"], hashlib.sha256(controlled.read_bytes()).hexdigest())
            self.assertEqual(record["sha256"], hashlib.sha256(source.read_bytes()).hexdigest())

    def test_default_generation_request_binds_all_views_and_body_preset(self) -> None:
        args = parser().parse_args([
            "generate", "character", "--id", "fixture-female",
            "--description", "A quiet field keeper with a crescent rift accent",
            "--body-preset", "feminine-slender",
        ])
        _profile, request, reference, source_character_id = generation_request(args)
        self.assertIsNone(reference)
        self.assertEqual("create-character-state", request["generation_operation"])
        self.assertEqual("default-8-view", request["reference"]["set_id"])
        self.assertEqual(DIRECTIONS, list(request["reference"]["directions"]))
        self.assertEqual("feminine-slender", request["body_preset"])
        self.assertEqual(source_character_id, request["reference"]["provider_character_id"])
        self.assertIn("narrower waist", request["variant_edit_description"])

        incomplete_review = parser().parse_args([
            "candidate", "promote", "fixture-candidate", "--approved-by", "reviewer",
        ])
        with self.assertRaisesRegex(ImportFailure, "rear-head and all-view body-preset"):
            promotion_review({"category": "characters"}, incomplete_review)
        complete_review = parser().parse_args([
            "candidate", "promote", "fixture-candidate", "--approved-by", "reviewer",
            "--rear-head-reviewed", "--body-preset-reviewed",
        ])
        review = promotion_review({"category": "characters"}, complete_review)
        self.assertTrue(review["rear_head_smooth_dome"])
        self.assertTrue(review["body_preset_all_views"])

    def test_legacy_manifest_normalizes_without_losing_entries(self) -> None:
        manifest = REPO_ROOT / "game" / "art" / "2d" / "duskroot_asset_manifest.json"
        registry = legacy_registry(manifest, "duskroots_rifthollow_v2")
        self.assertEqual(95, len(registry["assets"]))
        player = registry["assets"]["characters:duskroot_default"]
        self.assertTrue(player["runtime_compatible"])
        self.assertEqual(DIRECTIONS, player["directions"])
        self.assertEqual(9, len(player["clips"]["walk_south"]["frames"]))

    def test_zip_import_rejects_path_traversal(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            archive = root / "bad.zip"
            with zipfile.ZipFile(archive, "w") as output:
                output.writestr("../escape.png", b"not an image")
            with self.assertRaises(ImportFailure):
                safe_extract_zip(archive, root / "output")

    def test_existing_rifthollow_frame_has_expected_pixel_contract(self) -> None:
        path = REPO_ROOT / "game" / "art" / "2d" / "characters" / "player" / "duskroot" / "variants" / "default" / "idle" / "south.png"
        contract = png_contract(path)
        self.assertEqual((256, 256), (contract["width"], contract["height"]))
        self.assertEqual({0, 255}, set(contract["alpha_values"]))

    def test_complete_offline_candidate_validates(self) -> None:
        references = REPO_ROOT / "game" / "assets" / "references" / "style" / "rifthollow_default_8view_v1"
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            extracted = root / "export"
            for direction in DIRECTIONS:
                source = references / f"{direction}.png"
                rotation = extracted / "Idle" / "rotations" / f"{direction}.png"
                rotation.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source, rotation)
                for state in ("walk", "run", "action"):
                    for index in range(8):
                        frame = extracted / "Idle" / "animations" / state / direction / f"frame_{index:03d}.png"
                        frame.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copy2(source, frame)
            candidate_dir = root / "candidate"
            candidate = normalize_character_export(
                extracted,
                candidate_dir,
                candidate_id="fixture-candidate",
                asset_id="fixture-player",
                style_profile="duskroots_rifthollow_v2",
                style_profile_version=2,
                body_preset="feminine-slender",
                reference_set="default-8-view",
                provider={
                    "name": "offline-fixture",
                    "operation": "create-character-state",
                    "source_character_id": "6117c1c7-e9b3-43dc-8ca7-33f601b056bc",
                },
            )
            report = validate_candidate(candidate_dir)
            self.assertTrue(report["passed"], report["errors"])
            self.assertEqual(200, report["inspected_frames"])
            self.assertEqual(32, len(candidate["clips"]))

            candidate["clips"]["walk_south"]["frames"].pop()
            (candidate_dir / "candidate.json").write_text(json.dumps(candidate), encoding="utf-8")
            report = validate_candidate(candidate_dir)
            self.assertFalse(report["passed"])
            self.assertTrue(any("Wrong frame count: walk_south" in error for error in report["errors"]))

    def test_animation_payload_respects_v3_and_pro_contracts(self) -> None:
        client = PixelLabClient(token="test-token")
        payloads = []
        client._request = lambda method, path, payload: payloads.append(payload) or {"background_job_ids": []}  # type: ignore[method-assign]
        client.animate_character(
            character_id="character", animation_name="walk", description="walking",
            directions=DIRECTIONS, frame_count=8, mode="v3",
        )
        client.animate_character(
            character_id="character", animation_name="walk", description="walking",
            directions=DIRECTIONS, frame_count=8, mode="pro",
        )
        self.assertEqual(8, payloads[0]["frame_count"])
        self.assertFalse(payloads[0]["keep_first_frame"])
        self.assertNotIn("frame_count", payloads[1])
        self.assertNotIn("keep_first_frame", payloads[1])

    def test_multi_view_character_payloads_use_server_character(self) -> None:
        client = PixelLabClient(token="test-token")
        calls = []
        client._request = lambda method, path, payload=None, expect_bytes=False: calls.append((method, path, payload)) or {"background_job_id": "job"}  # type: ignore[method-assign]
        client.create_character_variant(
            source_character_id="source-eight-view",
            state_name="slender-variant",
            edit_description="change the complete silhouette",
            seed=42,
        )
        client.create_character(
            mode="pro",
            name="styled-variant",
            description="description",
            size=168,
            seed=None,
            reference=None,
            style_description="binding style",
            style_character_id="source-eight-view",
        )
        self.assertEqual("/create-character-state", calls[0][1])
        self.assertEqual("source-eight-view", calls[0][2]["character_id"])
        self.assertTrue(calls[0][2]["use_color_palette_from_reference"])
        self.assertEqual("/create-character-pro", calls[1][1])
        self.assertEqual("source-eight-view", calls[1][2]["style_character_id"])
        self.assertEqual("create_with_style", calls[1][2]["method"])
        self.assertNotIn("concept_image", calls[1][2])

    def test_client_requires_token_and_job_states_fail_closed(self) -> None:
        with patch.dict(os.environ, {}, clear=True):
            with self.assertRaisesRegex(PixelLabError, "PIXELLAB_API_TOKEN"):
                PixelLabClient()
        client = PixelLabClient(token="test-token")
        client.job = lambda _job_id: {"status": "failed"}  # type: ignore[method-assign]
        with self.assertRaisesRegex(PixelLabError, "job failed"):
            client.wait_job("job-id", interval=0, timeout=0)
        client.job = lambda _job_id: {"status": "processing"}  # type: ignore[method-assign]
        with self.assertRaisesRegex(PixelLabError, "timed out"):
            client.wait_job("job-id", interval=0, timeout=0)
        client.job = lambda _job_id: {"status": "surprise"}  # type: ignore[method-assign]
        with self.assertRaisesRegex(PixelLabError, "unknown status"):
            client.wait_job("job-id", interval=0, timeout=0)


if __name__ == "__main__":
    unittest.main()
