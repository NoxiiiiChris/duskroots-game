from __future__ import annotations

import json
import re
import shutil
import tempfile
import zipfile
from pathlib import Path
from typing import Any

from validator import DIRECTIONS


SAFE_NAME = re.compile(r"^[a-z0-9][a-z0-9_-]{1,63}$")


class ImportFailure(ValueError):
    pass


def safe_id(value: str, label: str = "id") -> str:
    if not SAFE_NAME.fullmatch(value):
        raise ImportFailure(f"Unsafe {label}: {value!r}")
    return value


def write_json_atomic(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=path.parent, delete=False) as handle:
        json.dump(value, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
        temporary = Path(handle.name)
    temporary.replace(path)


def safe_extract_zip(zip_path: Path, destination: Path) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path) as archive:
        for info in archive.infolist():
            if info.is_dir():
                continue
            relative = Path(info.filename)
            if relative.is_absolute() or ".." in relative.parts:
                raise ImportFailure(f"ZIP member escapes destination: {info.filename}")
            if relative.suffix.lower() not in {".png", ".json"}:
                raise ImportFailure(f"Unsupported ZIP member: {info.filename}")
            target = (destination / relative).resolve()
            if destination.resolve() not in target.parents:
                raise ImportFailure(f"ZIP member escapes destination: {info.filename}")
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(info) as source, target.open("wb") as output:
                shutil.copyfileobj(source, output)


def _direction(value: str) -> str | None:
    normalized = value.lower().replace("_", "-").replace(" ", "-")
    return normalized if normalized in DIRECTIONS else None


def normalize_character_export(
    extracted: Path,
    candidate_dir: Path,
    *,
    candidate_id: str,
    asset_id: str,
    style_profile: str,
    style_profile_version: int = 1,
    body_preset: str = "legacy-unspecified",
    reference_set: str | None = None,
    provider: dict[str, Any],
) -> dict[str, Any]:
    frames_root = candidate_dir / "frames"
    clips: dict[str, dict[str, Any]] = {}
    frame_size: tuple[int, int] | None = None
    aliases = {"walking": "walk", "running": "run", "rift-action": "action"}

    for image in sorted(extracted.rglob("*.png")):
        parts = [part.lower() for part in image.relative_to(extracted).parts]
        direction = None
        for part in reversed(parts):
            resolved = _direction(part.removesuffix(".png"))
            if resolved is not None:
                direction = resolved
                break
        if direction is None:
            continue
        state = "idle"
        if "animations" in parts:
            index = parts.index("animations")
            if index + 1 < len(parts):
                state = re.sub(r"[^a-z0-9_-]+", "-", parts[index + 1]).strip("-")
        state = aliases.get(state, state)
        target_dir = frames_root / state / direction
        target_dir.mkdir(parents=True, exist_ok=True)
        existing = sorted(target_dir.glob("frame_*.png"))
        target = target_dir / f"frame_{len(existing):03d}.png"
        shutil.copy2(image, target)
        from validator import png_contract

        png = png_contract(target)
        size = (png["width"], png["height"])
        if frame_size is None:
            frame_size = size
        elif size != frame_size:
            raise ImportFailure("PixelLab export contains inconsistent frame dimensions")

    if frame_size is None:
        raise ImportFailure("PixelLab ZIP did not contain directional PNG frames")

    for state_dir in sorted(frames_root.iterdir()):
        if not state_dir.is_dir():
            continue
        state = state_dir.name
        for direction_dir in sorted(state_dir.iterdir()):
            direction = _direction(direction_dir.name)
            if direction is None:
                continue
            paths = sorted(direction_dir.glob("frame_*.png"))
            if not paths:
                continue
            clip_name = f"{state}_{direction}"
            clips[clip_name] = {
                "frames": [str(path.relative_to(candidate_dir)).replace("\\", "/") for path in paths],
                "fps": 1 if state == "idle" else (10 if state == "run" else 8),
                "loop": state != "action",
            }

    anchor_y = 0
    for clip in clips.values():
        for relative in clip["frames"]:
            from validator import png_contract

            png = png_contract(candidate_dir / relative)
            if png["max_opaque_y"] is not None:
                anchor_y = min(frame_size[1] - 1, max(anchor_y, png["max_opaque_y"]))
    if anchor_y == 0:
        anchor_y = frame_size[1] - 1
    candidate = {
        "schema_version": 1,
        "candidate_id": candidate_id,
        "asset_id": asset_id,
        "version": "v001",
        "category": "characters",
        "domain": "player",
        "status": "staging",
        "style_profile": style_profile,
        "style_profile_version": style_profile_version,
        "body_preset": body_preset,
        "reference_set": reference_set,
        "provider": provider,
        "format": "image_sequences",
        "frame": {"width": frame_size[0], "height": frame_size[1], "anchor": [frame_size[0] // 2, anchor_y]},
        "directions": DIRECTIONS,
        "clips": clips,
    }
    write_json_atomic(candidate_dir / "candidate.json", candidate)
    return candidate


def legacy_registry(old_manifest: Path, style_profile: str) -> dict[str, Any]:
    source = json.loads(old_manifest.read_text(encoding="utf-8"))
    assets: dict[str, Any] = {}
    asset_root = "res://art/2d/"
    for category in ("characters", "animals", "npcs", "creatures"):
        for asset_id, old in source.get(category, {}).items():
            entry: dict[str, Any] = {
                "id": asset_id,
                "category": category,
                "domain": "player" if asset_id == "duskroot_default" else category.rstrip("s"),
                "status": "legacy",
                "style_profile": "legacy_unclassified",
                "runtime_compatible": False,
                "format": old.get("format", "atlas"),
                "frame": old.get("frame", source.get("frame", {})),
                "directions": old.get("directions", []),
                "locomotion": old.get("locomotion", {}),
                "clips": {},
                "animations": old.get("animations", {}),
                "sequenceRoot": old.get("sequenceRoot", ""),
                "provenance": {
                    "provider": "legacy",
                    "manifest": "res://art/2d/duskroot_asset_manifest.json",
                    "source_id": asset_id,
                },
            }
            sheet = old.get("sheet")
            if isinstance(sheet, str):
                entry["sheet"] = asset_root + sheet
            if entry["format"] == "image_sequences":
                root = asset_root + old.get("sequenceRoot", "")
                for clip_name, clip in old.get("animations", {}).items():
                    paths: list[str] = []
                    if isinstance(clip.get("path"), str):
                        paths = [root + "/" + clip["path"]]
                    elif isinstance(clip.get("pathPattern"), str):
                        paths = [root + "/" + (clip["pathPattern"] % index) for index in range(int(clip.get("frameCount", 0)))]
                    entry["clips"][clip_name] = {
                        "frames": paths,
                        "fps": clip.get("fps", 8),
                        "loop": clip.get("loop", True),
                    }
                entry["runtime_compatible"] = bool(entry["clips"]) and all(
                    (old_manifest.parents[2] / path.removeprefix("res://")).is_file()
                    for clip in entry["clips"].values() for path in clip["frames"]
                )
            else:
                entry["columns"] = old.get("columns", 1)
                entry["rows"] = old.get("rows", 1)
                entry["clips"] = old.get("animations", {})
                if isinstance(sheet, str):
                    entry["runtime_compatible"] = (old_manifest.parent / sheet).is_file()
            assets[f"{category}:{asset_id}"] = entry

    atlas = source.get("itemAtlas", {})
    sheet_path = asset_root + atlas.get("file", "")
    for item_id, item in source.get("items", {}).items():
        assets[f"items:{item_id}"] = {
            "id": item_id,
            "category": "items",
            "domain": "inventory",
            "status": "legacy",
            "style_profile": "legacy_unclassified",
            "runtime_compatible": (old_manifest.parents[2] / sheet_path.removeprefix("res://")).is_file(),
            "format": "atlas_region",
            "sheet": sheet_path,
            "region": {
                "x": item.get("x", 0), "y": item.get("y", 0),
                "w": item.get("w", atlas.get("tile", 32)),
                "h": item.get("h", atlas.get("tile", 32)),
            },
            "provenance": {
                "provider": "legacy",
                "manifest": "res://art/2d/duskroot_asset_manifest.json",
                "source_id": item_id,
            },
        }
    return {
        "schema_version": 1,
        "active_style_profile": style_profile,
        "active_assets": {"player": "duskroot_default"},
        "legacy_source": "res://art/2d/duskroot_asset_manifest.json",
        "assets": assets,
    }
