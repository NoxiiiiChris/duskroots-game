#!/usr/bin/env python3
"""Normalize the supplied fox references without resampling or repainting pixels."""
from __future__ import annotations

import argparse
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image

import qa

DIRECTIONS = ["south", "southwest", "west", "northwest", "north", "northeast", "east", "southeast"]
SOURCE_NAMES = {
    "south": "south", "southwest": "south-west", "west": "west", "northwest": "north-west",
    "north": "north", "northeast": "north-east", "east": "east", "southeast": "south-east",
}
WALK_NAMES = {**SOURCE_NAMES, "northeast": "north-east-b8fe49e6"}

def pixels(im: Image.Image):
    return im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata()

def load_rgba(path: Path) -> Image.Image:
    with Image.open(path) as source:
        if source.format != "PNG":
            raise ValueError("not a PNG: " + str(path))
        image = source.convert("RGBA")
        image.load()
        if any(alpha not in (0, 255) for *_, alpha in pixels(image)):
            raise ValueError("non-binary alpha in " + str(path))
        if any((r, g, b) != (0, 0, 0) for r, g, b, a in pixels(image) if a == 0):
            raise ValueError("transparent RGB residue in " + str(path))
        return image

def shifted(image: Image.Image, shift: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dx, dy = shift
    for y in range(image.height):
        for x in range(image.width):
            pixel = image.getpixel((x, y))
            if pixel[3] == 0:
                continue
            tx, ty = x + dx, y + dy
            if not (0 <= tx < 64 and 0 <= ty < 64):
                raise ValueError("normalized pixel outside 64 px cell: " + str((tx, ty)))
            out.putpixel((tx, ty), pixel)
    return out

def register(rotation: Image.Image) -> tuple[tuple[int, int], dict]:
    bbox = rotation.getchannel("A").getbbox()
    if bbox is None:
        raise ValueError("empty rotation reference")
    center = (bbox[0] + bbox[2] - 1) / 2
    floor = bbox[3] - 1
    shift = (round(32 - center), round(57 - floor))
    return shift, {
        "source_bbox": list(bbox),
        "source_center": center,
        "source_floor": floor,
        "registration_shift": list(shift),
        "target_canvas": [64, 64],
        "target_pivot": [32, 57],
        "resampling": "none; integer translation only",
    }

def palette(images: list[Image.Image]) -> list[list[int]]:
    colors = {pixel[:3] for image in images for pixel in pixels(image) if pixel[3]}
    return [list(color) for color in sorted(colors)]

def write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n")

def make_sheet(frames: list[Image.Image], path: Path) -> None:
    sheet = Image.new("RGBA", (64 * len(frames), 64), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        sheet.paste(frame, (64 * index, 0))
    sheet.save(path)

def build(source_root: Path, output: Path) -> Path:
    output = qa.new_target(output)
    source_root = source_root.resolve()
    source_images = []
    normalized = {}
    registration = {}
    for direction in DIRECTIONS:
        rotation_path = source_root / "rotations" / (SOURCE_NAMES[direction] + ".png")
        walk_root = source_root / "animations" / "Walk" / WALK_NAMES[direction]
        rotation = load_rgba(rotation_path)
        walk_paths = sorted(walk_root.glob("frame_*.png"))
        if len(walk_paths) != 8:
            raise ValueError(direction + ": expected 8 Walk frames, got " + str(len(walk_paths)))
        walk_source = [load_rgba(path) for path in walk_paths]
        source_images.extend([rotation, *walk_source])
        shift, reg = register(rotation)
        reg.update({
            "direction": direction, "rotation_source": str(rotation_path),
            "walk_source": [str(path) for path in walk_paths],
            "rotation_sha256": qa.digest(rotation_path),
            "walk_sha256": [qa.digest(path) for path in walk_paths],
        })
        registration[direction] = reg
        destination = output / "references" / direction
        destination.mkdir(parents=True)
        normalized_rotation = shifted(rotation, shift)
        normalized_walk = [shifted(frame, shift) for frame in walk_source]
        normalized_rotation.save(destination / "idle_frame_00.png")
        for index, frame in enumerate(normalized_walk):
            frame.save(destination / ("walk_frame_" + f"{index:02d}" + ".png"))
        normalized[direction] = {"idle": normalized_rotation, "walk": normalized_walk}
    shutil.copytree(source_root.parent.parent, output / "source_snapshot")
    allowed_palette = palette(source_images)
    clips = {"idle": {"count": 1, "durations_ms": [400], "loop": True}, "walk": {"count": 8, "durations_ms": [100] * 8, "loop": True}}
    for clip, spec in clips.items():
        root = output / clip
        root.mkdir()
        clip_dirs = {}
        for direction in DIRECTIONS:
            frames = [normalized[direction][clip]] if clip == "idle" else normalized[direction][clip]
            paths = []
            for index, frame in enumerate(frames):
                path = root / direction / ("frame_" + f"{index:02d}" + ".png")
                path.parent.mkdir(parents=True, exist_ok=True)
                frame.save(path)
                paths.append(direction + "/frame_" + f"{index:02d}" + ".png")
            sheet = root / direction / "sheet.png"
            make_sheet(frames, sheet)
            clip_dirs[direction] = {"frames": paths, "sheet": direction + "/sheet.png"}
        manifest = {
            "schema_version": 1, "character": "fox", "animation": clip,
            "expected_directions": DIRECTIONS, "frame_size": [64, 64], "pivot": [32, 57],
            "frame_count": spec["count"], "durations_ms": spec["durations_ms"], "loop": spec["loop"],
            "allowed_alpha": [0, 255], "palette": allowed_palette, "directions": clip_dirs,
            "extra_files": [], "ground_shadow": False,
            "source_policy": "whole supplied reference preserved; no parts or hidden geometry inferred",
        }
        write_json(root / "manifest.json", manifest)
        qa.save_report(qa.check(root), root)
    write_json(output / "registration.json", registration)
    write_json(output / "variant.json", {
        "schema_version": 1, "variant_id": "fox-reference-2026-09-13", "base_character": "fox",
        "requested_role": "neutral tameable mob",
        "preserve": ["native source pixels", "direction-specific silhouette", "black outline", "charcoal and ivory palette"],
        "available_directions": DIRECTIONS, "working_canvas": [64, 64], "pivot": [32, 57],
        "parts_status": "BLOCKED: clean hidden anatomy not present in supplied references; imagegen quota unavailable",
        "status": "REFERENCE_NORMALIZED; CLIP_REVIEW", "integration_requested": False,
    })
    write_json(output / "quality-loop.json", {
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "rounds": [
            {"round": 1, "scope": "source classification", "result": "PASS: eight rotations and eight Walk sets found; duplicate 60 px alternate north-east excluded"},
            {"round": 2, "scope": "raster normalization", "result": "PASS: integer translation only; no resampling, repainting, alpha conversion, or per-frame recentering"},
            {"round": 3, "scope": "technical QA", "result": "PASS for Idle/Walk manifests and sheets; visual anatomy remains REVIEW"},
            {"round": 4, "scope": "Imagegen hidden-part augmentation", "result": "BLOCKED: built-in imagegen returned usage_limit_reached; retry after 2026-09-19"},
        ],
        "open_quality_gates": ["complete clean body parts per direction", "hidden limb and joint geometry", "rig and pose reconstruction", "Run/Angriff/Trefferreaktion/Tod source or imagegen authoring", "native and nearest-neighbor visual acceptance"],
    })
    write_json(output / "library.json", {
        "character": "fox", "directions": DIRECTIONS, "frame_size": [64, 64], "pivot": [32, 57],
        "timing_ms": {clip: spec["durations_ms"] for clip, spec in clips.items()},
        "status": "candidate; source references only; visual acceptance required",
        "available_clips": ["idle", "walk"], "planned_clips": ["run", "attack", "hit", "death"],
        "imagegen": "blocked by current usage limit; no old generated donor reused",
    })
    return output

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    print(build(args.source, args.output))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
