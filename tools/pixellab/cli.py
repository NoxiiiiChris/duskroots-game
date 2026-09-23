#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

TOOL_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOL_DIR.parents[1]
sys.path.insert(0, str(TOOL_DIR))

from client import PixelLabClient, PixelLabError
from importer import ImportFailure, legacy_registry, normalize_character_export, safe_extract_zip, safe_id, write_json_atomic
from prompts import (
    body_preset,
    compose_character_prompt,
    compose_variant_edit_prompt,
    curated_reference_path,
    curated_reference_set,
    load_style_profile,
)
from validator import DIRECTIONS, validate_candidate
from promotion import journal_path, publish, require_no_pending, writer_lock


REGISTRY_PATH = REPO_ROOT / "game" / "assets" / "registry" / "assets.json"
STAGING_ROOT = REPO_ROOT / "game" / "assets" / "staging"
RUNTIME_ROOT = REPO_ROOT / "game" / "assets" / "runtime"
DEFAULT_STYLE = "duskroots_rifthollow_v2"
REFERENCE_STRATEGIES = ("default-8-view", "single-south", "from-scratch")
BODY_PRESETS = ("neutral", "feminine-slender", "masculine-broad")


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def candidate_path(candidate_id: str) -> Path:
    return STAGING_ROOT / safe_id(candidate_id, "candidate id")


def command_import_legacy(args: argparse.Namespace) -> int:
    with writer_lock(REGISTRY_PATH):
        require_no_pending(REGISTRY_PATH)
        return _import_legacy(args)


def _import_legacy(args: argparse.Namespace) -> int:
    manifest = REPO_ROOT / args.manifest
    registry = legacy_registry(manifest, args.style)
    if REGISTRY_PATH.exists():
        current = read_json(REGISTRY_PATH)
        for key, value in current.get("assets", {}).items():
            if value.get("status") != "legacy":
                registry["assets"][key] = value
    write_json_atomic(REGISTRY_PATH, registry)
    print(f"Imported {len(registry['assets'])} legacy entries into {REGISTRY_PATH.relative_to(REPO_ROOT)}")
    return 0


def _custom_reference(value: str) -> Path:
    path = Path(value)
    path = (REPO_ROOT / path).resolve() if not path.is_absolute() else path.resolve()
    if REPO_ROOT.resolve() not in path.parents or not path.is_file():
        raise ImportFailure("Custom reference must be a file inside the repository")
    if path.suffix.lower() not in {".png", ".jpg", ".jpeg"}:
        raise ImportFailure("Custom reference must be PNG or JPEG")
    return path


def generation_request(
    args: argparse.Namespace,
) -> tuple[dict[str, Any], dict[str, Any], Path | None, str | None]:
    if args.mode == "pro" and args.size > 168:
        raise ValueError("PixelLab Pro character size must be between 32 and 168")
    profile = load_style_profile(REPO_ROOT, args.style)
    preset_id, _preset = body_preset(profile, args.body_preset)
    prompt = compose_character_prompt(profile, args.description, preset_id)
    strategy = args.reference_strategy
    reference: Path | None = None
    source_character_id: str | None = None
    reference_record: dict[str, Any]
    variant_edit_description: str | None = None
    if strategy == "default-8-view":
        if args.reference:
            raise ImportFailure("--reference cannot override the binding default-8-view set")
        reference_set = curated_reference_set(REPO_ROOT, profile)
        source_character_id = str(reference_set["provider_character_id"])
        reference_record = {
            "strategy": strategy,
            "set_id": reference_set["id"],
            "provider_character_id": source_character_id,
            "provenance": str(reference_set["provenance"].relative_to(REPO_ROOT)),
            "directions": {
                direction: str(path.relative_to(REPO_ROOT))
                for direction, path in reference_set["directions"].items()
            },
        }
        if args.mode == "standard":
            target = profile["character"]["frame"]
            if args.size != int(target["width"]) or args.size != int(target["height"]):
                raise ValueError("Standard default-8-view variants retain the 256px source canvas")
            operation = "create-character-state"
            variant_edit_description = compose_variant_edit_prompt(profile, args.description, preset_id)
        else:
            operation = "create-character-pro-style-character"
    elif strategy == "single-south":
        reference = _custom_reference(args.reference) if args.reference else curated_reference_path(REPO_ROOT, profile)
        reference_record = {
            "strategy": strategy,
            "path": str(reference.relative_to(REPO_ROOT)),
            "warning": "Single-image reference mode rotates the supplied design; it is not a multi-view body-edit operation.",
        }
        operation = "create-character-v3-reference" if args.mode == "standard" else "create-character-pro-concept"
    elif strategy == "from-scratch":
        if args.reference:
            raise ImportFailure("--reference is valid only with --reference-strategy single-south")
        reference_record = {"strategy": strategy}
        operation = "create-character-v3-scratch" if args.mode == "standard" else "create-character-pro-scratch"
    else:
        raise ImportFailure(f"Unsupported reference strategy: {strategy}")
    request = {
        "asset_id": safe_id(args.id, "asset id"),
        "category": "characters",
        "domain": "player",
        "mode": args.mode,
        "style_profile": args.style,
        "style_profile_version": profile["version"],
        "body_preset": preset_id,
        "user_instructions": " ".join(args.description.strip().split()),
        "description": prompt,
        "variant_edit_description": variant_edit_description,
        "generation_operation": operation,
        "size": args.size,
        "seed": args.seed,
        "reference": reference_record,
        "directions": DIRECTIONS,
        "animations": profile["character"]["required_clips"],
    }
    return profile, request, reference, source_character_id


def _job_id(response: dict[str, Any]) -> str:
    value = response.get("background_job_id") or response.get("job_id")
    if not isinstance(value, str) or not value:
        raise PixelLabError("PixelLab response did not contain a job id")
    return value


def command_generate_character(args: argparse.Namespace) -> int:
    profile, request, reference, source_character_id = generation_request(args)
    client = PixelLabClient(timeout=args.http_timeout) if args.live else None
    stamp = time.strftime("%Y%m%d-%H%M%S", time.gmtime())
    candidate_id = safe_id(f"{args.id}-{stamp}", "candidate id")
    destination = candidate_path(candidate_id)
    destination.mkdir(parents=True, exist_ok=False)
    write_json_atomic(destination / "request.json", {**request, "live": bool(args.live)})
    if not args.live:
        print(json.dumps(request, indent=2, ensure_ascii=False))
        print(f"Dry run saved to {destination.relative_to(REPO_ROOT)}; no PixelLab request was sent.")
        return 0

    assert client is not None
    balance = client.balance()
    write_json_atomic(destination / "balance-before.json", balance)
    print("PixelLab balance before generation:")
    print(json.dumps(balance, indent=2, ensure_ascii=False))
    if request["generation_operation"] == "create-character-state":
        assert source_character_id is not None
        response = client.create_character_variant(
            source_character_id=source_character_id,
            state_name=args.id,
            edit_description=str(request["variant_edit_description"]),
            seed=args.seed,
        )
    else:
        response = client.create_character(
            mode=args.mode,
            name=args.id,
            description=request["description"],
            size=args.size,
            seed=args.seed,
            reference=reference,
            style_description=profile["character"]["style_description"],
            style_character_id=source_character_id,
        )
    creation_job_id = _job_id(response)
    creation_job = client.wait_job(creation_job_id, interval=args.poll_interval, timeout=args.job_timeout)
    last = creation_job.get("last_response") or {}
    character_id = last.get("character_id") or response.get("character_id")
    if not isinstance(character_id, str) or not character_id:
        raise PixelLabError("Completed character job did not contain character_id")
    job_record: dict[str, Any] = {
        "creation": {"request_response": response, "job": creation_job},
        "animations": {},
        "character_id": character_id,
    }
    for state, settings in profile["character"]["required_clips"].items():
        if state == "idle":
            continue
        animation = client.animate_character(
            character_id=character_id,
            animation_name=state,
            description=settings["description"],
            directions=DIRECTIONS,
            frame_count=int(settings["frame_count"]),
            mode=args.animation_mode,
        )
        completed = []
        for job_id in animation.get("background_job_ids", []):
            completed.append(client.wait_job(job_id, interval=args.poll_interval, timeout=args.job_timeout))
        job_record["animations"][state] = {"response": animation, "jobs": completed}
    write_json_atomic(destination / "jobs.json", job_record)
    zip_path = destination / "pixellab-export.zip"
    zip_path.write_bytes(client.download_character_zip(character_id))
    extracted = destination / "export"
    safe_extract_zip(zip_path, extracted)
    normalize_character_export(
        extracted,
        destination,
        candidate_id=candidate_id,
        asset_id=args.id,
        style_profile=args.style,
        style_profile_version=int(profile["version"]),
        body_preset=str(request["body_preset"]),
        reference_set=request["reference"].get("set_id"),
        provider={
            "name": "pixellab",
            "mode": args.mode,
            "operation": request["generation_operation"],
            "character_id": character_id,
            "source_character_id": source_character_id,
            "job_id": creation_job_id,
        },
    )
    report = validate_candidate(destination)
    write_json_atomic(destination / "validation.json", report)
    print(json.dumps(report, indent=2))
    print(f"Candidate remains in staging: {destination.relative_to(REPO_ROOT)}")
    return 0 if report["passed"] else 2


def command_job_status(args: argparse.Namespace) -> int:
    print(json.dumps(PixelLabClient().job(args.job_id), indent=2, ensure_ascii=False))
    return 0


def command_validate(args: argparse.Namespace) -> int:
    destination = candidate_path(args.candidate_id)
    report = validate_candidate(destination)
    write_json_atomic(destination / "validation.json", report)
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0 if report["passed"] else 2


def command_preview(args: argparse.Namespace) -> int:
    candidate = candidate_path(args.candidate_id)
    if not (candidate / "candidate.json").is_file():
        raise ImportFailure("Candidate does not have candidate.json")
    print("Preview in the Godot Asset Lab:")
    print(f"tools/godot.sh res://scenes/asset_lab.tscn -- --candidate={args.candidate_id}")
    return 0


def _registry_asset(candidate: dict[str, Any], runtime_dir: Path) -> dict[str, Any]:
    entry = dict(candidate)
    entry.pop("candidate_id", None)
    entry["status"] = "approved"
    entry["runtime_compatible"] = True
    rewritten: dict[str, Any] = {}
    for name, clip in candidate["clips"].items():
        copy = dict(clip)
        copy["frames"] = [
            "res://" + str((runtime_dir / Path(path).relative_to("frames")).relative_to(REPO_ROOT / "game")).replace("\\", "/")
            for path in clip["frames"]
        ]
        rewritten[name] = copy
    entry["clips"] = rewritten
    return entry


def promotion_review(candidate: dict[str, Any], args: argparse.Namespace) -> dict[str, Any]:
    review = {
        "reviewed_by": args.approved_by,
        "reviewed_at": datetime.now(timezone.utc).isoformat(),
    }
    if candidate.get("category") == "characters":
        if not args.rear_head_reviewed or not args.body_preset_reviewed:
            raise ImportFailure(
                "Character promotion requires explicit rear-head and all-view body-preset review"
            )
        review["rear_head_smooth_dome"] = True
        review["body_preset_all_views"] = True
    return review


def command_promote(args: argparse.Namespace) -> int:
    with writer_lock(REGISTRY_PATH):
        return _promote(args)


def _promote(args: argparse.Namespace) -> int:
    source = candidate_path(args.candidate_id)
    report = validate_candidate(source)
    write_json_atomic(source / "validation.json", report)
    if not report["passed"]:
        raise ImportFailure("Candidate failed validation and cannot be promoted")
    candidate = read_json(source / "candidate.json")
    visual_review = promotion_review(candidate, args)
    asset_id = safe_id(candidate["asset_id"], "asset id")
    version = safe_id(candidate.get("version", "v001"), "version")
    runtime_dir = RUNTIME_ROOT / "characters" / asset_id / version
    registry = read_json(REGISTRY_PATH)
    if (not args.activate and registry.get("active_assets", {}).get("player") == asset_id
            and not journal_path(REGISTRY_PATH).exists()
            and not (source / "promotion-receipt.json").exists()):
        raise ImportFailure("Replacing the active asset ID requires explicit --activate")
    registry["assets"][f"characters:{asset_id}"] = _registry_asset(candidate, runtime_dir)
    registry.setdefault("active_assets", {})["player"] = asset_id if args.activate else registry.get("active_assets", {}).get("player", "duskroot_default")
    candidate["status"] = "approved"
    candidate["approved_by"] = args.approved_by
    candidate["visual_review"] = visual_review
    candidate["activated"] = bool(args.activate)
    request = {"candidate_id": args.candidate_id, "approved_by": args.approved_by,
               "rear_head_reviewed": bool(args.rear_head_reviewed),
               "body_preset_reviewed": bool(args.body_preset_reviewed),
               "activate": bool(args.activate)}
    publish(REGISTRY_PATH, source, runtime_dir, request, registry, candidate)
    print(f"Promoted {asset_id} {version}; activate={bool(args.activate)}")
    return 0


def command_reject(args: argparse.Namespace) -> int:
    with writer_lock(REGISTRY_PATH):
        require_no_pending(REGISTRY_PATH)
        return _reject(args)


def _reject(args: argparse.Namespace) -> int:
    path = candidate_path(args.candidate_id) / "candidate.json"
    candidate = read_json(path)
    if candidate.get("status") not in {"staging", "planned"}:
        raise ImportFailure("Only staging or planned candidates can be rejected")
    candidate["status"] = "rejected"
    candidate["rejection_reason"] = args.reason
    candidate["reviewed_by"] = args.reviewed_by
    candidate["reviewed_at"] = datetime.now(timezone.utc).isoformat()
    write_json_atomic(path, candidate)
    print(f"Rejected {args.candidate_id}; files were retained.")
    return 0


def parser() -> argparse.ArgumentParser:
    root = argparse.ArgumentParser(description="Controlled Duskroots PixelLab asset pipeline")
    groups = root.add_subparsers(dest="group", required=True)

    generate = groups.add_parser("generate")
    generate_types = generate.add_subparsers(dest="asset_type", required=True)
    character = generate_types.add_parser("character")
    character.add_argument("--id", required=True)
    character.add_argument("--description", required=True)
    character.add_argument("--style", default=DEFAULT_STYLE)
    character.add_argument("--body-preset", choices=BODY_PRESETS)
    character.add_argument("--reference-strategy", choices=REFERENCE_STRATEGIES, default="default-8-view")
    character.add_argument("--mode", choices=["standard", "pro"], default="standard")
    character.add_argument("--animation-mode", choices=["v3", "pro"], default="v3")
    character.add_argument("--size", type=int, choices=range(32, 257), default=256)
    character.add_argument("--seed", type=int)
    character.add_argument("--reference")
    character.add_argument("--live", action="store_true")
    character.add_argument("--poll-interval", type=float, default=6.0)
    character.add_argument("--job-timeout", type=float, default=900.0)
    character.add_argument("--http-timeout", type=float, default=45.0)
    character.set_defaults(run=command_generate_character)

    jobs = groups.add_parser("jobs")
    job_types = jobs.add_subparsers(dest="job_action", required=True)
    status = job_types.add_parser("status")
    status.add_argument("job_id")
    status.set_defaults(run=command_job_status)

    candidate = groups.add_parser("candidate")
    candidate_types = candidate.add_subparsers(dest="candidate_action", required=True)
    validate = candidate_types.add_parser("validate")
    validate.add_argument("candidate_id")
    validate.set_defaults(run=command_validate)
    preview = candidate_types.add_parser("preview")
    preview.add_argument("candidate_id")
    preview.set_defaults(run=command_preview)
    promote = candidate_types.add_parser("promote")
    promote.add_argument("candidate_id")
    promote.add_argument("--approved-by", required=True)
    promote.add_argument("--rear-head-reviewed", action="store_true")
    promote.add_argument("--body-preset-reviewed", action="store_true")
    promote.add_argument("--activate", action="store_true")
    promote.set_defaults(run=command_promote)
    reject = candidate_types.add_parser("reject")
    reject.add_argument("candidate_id")
    reject.add_argument("--reason", required=True)
    reject.add_argument("--reviewed-by", default="human-review")
    reject.set_defaults(run=command_reject)

    registry = groups.add_parser("registry")
    registry_types = registry.add_subparsers(dest="registry_action", required=True)
    legacy = registry_types.add_parser("import-legacy")
    legacy.add_argument("--manifest", default="game/art/2d/duskroot_asset_manifest.json")
    legacy.add_argument("--style", default=DEFAULT_STYLE)
    legacy.set_defaults(run=command_import_legacy)
    return root


def main() -> int:
    args = parser().parse_args()
    try:
        return int(args.run(args))
    except (ImportFailure, PixelLabError, ValueError, OSError, json.JSONDecodeError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
