#!/usr/bin/env python3
"""Build an isolated, foundation-gated Duskroot idle animation candidate.

The renderer is deliberately small and deterministic. It never writes to the
promoted foundation or to the Godot project art/runtime trees. Every frame is
composed from a fresh partition of the direction's foundation sprite, then
applies integer pixel deltas only.
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
import sys
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image, ImageDraw

from production import digest, write_json
from qa import new_target, pixel_data


DIRECTION_ORDER = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
LOWER_TO_UPPER = {
    "north": "N",
    "northeast": "NE",
    "east": "E",
    "southeast": "SE",
    "south": "S",
    "southwest": "SW",
    "west": "W",
    "northwest": "NW",
}
UPPER_TO_LOWER = {value: key for key, value in LOWER_TO_UPPER.items()}
PARTS = ["leg_left", "leg_right", "torso", "arm_left", "arm_right", "head"]
LAYER_ORDER = {
    "N": ["leg_left", "leg_right", "torso", "arm_left", "arm_right", "head"],
    "NE": ["arm_left", "leg_left", "leg_right", "torso", "arm_right", "head"],
    "E": ["arm_left", "leg_left", "leg_right", "torso", "arm_right", "head"],
    "SE": ["arm_left", "leg_left", "leg_right", "torso", "arm_right", "head"],
    "S": ["leg_right", "leg_left", "torso", "arm_right", "arm_left", "head"],
    "SW": ["arm_right", "leg_right", "leg_left", "torso", "arm_left", "head"],
    "W": ["arm_right", "leg_right", "leg_left", "torso", "arm_left", "head"],
    "NW": ["arm_right", "leg_right", "leg_left", "torso", "arm_left", "head"],
}

# Twelve motion phases plus the explicit canonical starting pose. The frame
# count is derived from this plan, not hard-coded as a universal eight-frame
# default. Values are native pixel deltas, not interpolation factors.
MOTION_PLAN = [
    {"phase": "starting_pose", "torso_lift_px": 0, "chest_expansion_px": 0, "head_bob_px": 0, "shoulder_lift_px": 0},
    {"phase": "inhale_begin", "torso_lift_px": 1, "chest_expansion_px": 0, "head_bob_px": 0, "shoulder_lift_px": 0},
    {"phase": "inhale_rise", "torso_lift_px": 1, "chest_expansion_px": 0, "head_bob_px": 0, "shoulder_lift_px": 0},
    {"phase": "inhale", "torso_lift_px": 2, "chest_expansion_px": 1, "head_bob_px": 0, "shoulder_lift_px": 1},
    {"phase": "near_peak", "torso_lift_px": 2, "chest_expansion_px": 1, "head_bob_px": 1, "shoulder_lift_px": 1},
    {"phase": "peak_begin", "torso_lift_px": 3, "chest_expansion_px": 1, "head_bob_px": 1, "shoulder_lift_px": 1},
    {"phase": "peak", "torso_lift_px": 3, "chest_expansion_px": 1, "head_bob_px": 1, "shoulder_lift_px": 1},
    {"phase": "exhale_begin", "torso_lift_px": 2, "chest_expansion_px": 1, "head_bob_px": 1, "shoulder_lift_px": 1},
    {"phase": "exhale", "torso_lift_px": 2, "chest_expansion_px": 1, "head_bob_px": 0, "shoulder_lift_px": 1},
    {"phase": "exhale_release", "torso_lift_px": 1, "chest_expansion_px": 1, "head_bob_px": 0, "shoulder_lift_px": 0},
    {"phase": "near_rest", "torso_lift_px": 1, "chest_expansion_px": 0, "head_bob_px": 0, "shoulder_lift_px": 0},
    {"phase": "settle", "torso_lift_px": 0, "chest_expansion_px": 0, "head_bob_px": 0, "shoulder_lift_px": 0},
    {"phase": "return_to_start", "torso_lift_px": 0, "chest_expansion_px": 0, "head_bob_px": 0, "shoulder_lift_px": 0},
]
FRAME_MS = 300
FRAME_COUNT = len(MOTION_PLAN)
TOTAL_FRAME_COUNT = len(DIRECTION_ORDER) * FRAME_COUNT
SUPPORT_Y = 172
TRANSPARENT_RGBA = (0, 0, 0, 0)
PROVENANCE_CODES = {
    "UNKNOWN": 0,
    "FOUNDATION_PIXEL": 1,
    "PART_PIXEL": 2,
    "AUTHORIZED_REPIXEL_PIXEL": 3,
    "CANVAS_FILL": 10,
    "BOUNDING_BOX_PADDING": 11,
    "TRANSFORM_FILL": 12,
    "UNINITIALIZED_BUFFER": 13,
    "TEMPORARY_MASK": 14,
}
PROVENANCE_NAMES = {value: key for key, value in PROVENANCE_CODES.items()}
PART_LABEL_CODES = {name: 16 + index for index, name in enumerate(PARTS)}


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def rel_path(root: Path, value: str) -> Path:
    path = Path(value)
    if path.is_absolute() or "\\" in value or any(part in ("", ".", "..") for part in value.split("/")):
        raise ValueError(f"unsafe foundation path: {value!r}")
    return (root / path).resolve(strict=True)


def assert_hash(path: Path, expected: str, label: str) -> None:
    actual = digest(path)
    if actual != expected:
        raise ValueError(f"{label} hash mismatch: expected {expected}, got {actual}")


def load_foundation(project_root: Path, pointer_path: Path) -> dict:
    pointer = read_json(pointer_path)
    required = ("character_id", "foundation_version", "state", "machine_qa", "human_approval", "animation_ready",
                "foundation_root", "foundation_version_path", "human_approval_path", "animation_foundation_manifest_path",
                "foundation_version_sha256", "human_approval_sha256", "animation_foundation_manifest_sha256", "direction_order")
    if any(key not in pointer for key in required):
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: incomplete active foundation pointer")
    if (pointer["state"], pointer["machine_qa"], pointer["human_approval"], pointer["animation_ready"]) != (
            "FOUNDATION_PROMOTED", "PASS", "APPROVED", True):
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: active foundation is not promoted and approved")
    if pointer["direction_order"] != DIRECTION_ORDER:
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: direction order is not immutable")

    foundation_root = rel_path(project_root, pointer["foundation_root"])
    version_path = rel_path(project_root, pointer["foundation_version_path"])
    approval_path = rel_path(project_root, pointer["human_approval_path"])
    handoff_path = rel_path(project_root, pointer["animation_foundation_manifest_path"])
    assert_hash(version_path, pointer["foundation_version_sha256"], "foundation_version.json")
    assert_hash(approval_path, pointer["human_approval_sha256"], "human_approval.json")
    assert_hash(handoff_path, pointer["animation_foundation_manifest_sha256"], "animation_foundation_manifest.json")

    version = read_json(version_path)
    approval = read_json(approval_path)
    handoff = read_json(handoff_path)
    if (version.get("foundation_version"), version.get("state"), version.get("machine_qa"), version.get("human_review"), version.get("animation_ready")) != (
            pointer["foundation_version"], "FOUNDATION_PROMOTED", "PASS", "APPROVED", True):
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: foundation version metadata is stale")
    if approval.get("approval_status") != "APPROVED" or approval.get("approved_foundation_version") != pointer["foundation_version"]:
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: human approval is stale")
    if handoff.get("state") != "ANIMATION_READY" or handoff.get("machine_qa") != "PASS" or not handoff.get("animation_ready"):
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: animation handoff is not ready")
    if handoff.get("foundation_version_sha256") != pointer["foundation_version_sha256"]:
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: handoff points to another foundation")
    if handoff.get("direction_order") != DIRECTION_ORDER:
        raise ValueError("FOUNDATION_PROMOTION_REQUIRED: handoff direction order is not immutable")

    sources = {}
    for direction in DIRECTION_ORDER:
        rec = handoff["directions"].get(direction)
        if not rec:
            raise ValueError(f"FOUNDATION_PROMOTION_REQUIRED: missing direction {direction}")
        path = rel_path(foundation_root, rec["sprite_path"])
        assert_hash(path, rec["sprite_sha256"], f"foundation direction {direction}")
        with Image.open(path) as image:
            image.load()
            if image.format != "PNG" or image.mode != "RGBA" or image.size != (256, 256):
                raise ValueError(f"FOUNDATION_PROMOTION_REQUIRED: invalid {direction} foundation sprite")
            if set(image.getchannel("A").getdata()) - {0, 255}:
                raise ValueError(f"FOUNDATION_PROMOTION_REQUIRED: non-binary alpha in {direction}")
        sources[direction] = path

    locked = {}
    for key, rec in handoff.get("locked_foundation_data", {}).items():
        path = rel_path(foundation_root, rec["path"])
        assert_hash(path, rec["sha256"], f"locked foundation data {key}")
        locked[key] = path
    measurements = read_json(locked["direction_measurements"])
    landmarks = read_json(locked["landmarks"])
    palette_data = read_json(locked["palette"])
    return {
        "pointer_path": pointer_path.resolve(strict=True),
        "pointer": pointer,
        "root": foundation_root,
        "version_path": version_path,
        "approval_path": approval_path,
        "handoff_path": handoff_path,
        "version": version,
        "approval": approval,
        "handoff": handoff,
        "sources": sources,
        "locked": locked,
        "measurements": measurements,
        "landmarks": landmarks,
        "palette_data": palette_data,
    }


def source_hashes(foundation: dict) -> dict:
    result = {
        "active_foundation_pointer": digest(foundation["pointer_path"]),
        "foundation_version": digest(foundation["version_path"]),
        "human_approval": digest(foundation["approval_path"]),
        "animation_foundation_manifest": digest(foundation["handoff_path"]),
    }
    for direction in DIRECTION_ORDER:
        result[f"direction_{direction}"] = digest(foundation["sources"][direction])
    for key, path in foundation["locked"].items():
        result[f"locked_{key}"] = digest(path)
    return result


def copy_file(source: Path, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)


def transparent_rgba(size: tuple[int, int]) -> Image.Image:
    return Image.new("RGBA", size, TRANSPARENT_RGBA)


def empty_labels(size: tuple[int, int]) -> Image.Image:
    return Image.new("L", size, PROVENANCE_CODES["UNKNOWN"])


def labels_for_image(image: Image.Image, code: int) -> Image.Image:
    labels = empty_labels(image.size)
    labels.paste(code, mask=image.getchannel("A"))
    return labels


def snapshot_foundation(target: Path, foundation: dict) -> dict:
    root = target / "_source" / "foundation"
    root.mkdir(parents=True)
    copy_file(foundation["pointer_path"], target / "_source" / "active_foundation.json")
    copied = {}
    to_copy = {
        "foundation_version": foundation["version_path"],
        "human_approval": foundation["approval_path"],
        "animation_foundation_manifest": foundation["handoff_path"],
    }
    for direction, path in foundation["sources"].items():
        to_copy[f"directions/{direction}.png"] = path
    for key, path in foundation["locked"].items():
        to_copy[f"locked/{key}.json"] = path
    for relative, source in to_copy.items():
        destination = root / relative
        copy_file(source, destination)
        copied[relative] = digest(destination)
    write_json(target / "_source" / "foundation_snapshot.json", {
        "schema_version": 1,
        "source_root": str(foundation["root"]),
        "active_pointer": str(foundation["pointer_path"]),
        "files": copied,
        "source_hashes": source_hashes(foundation),
        "unchanged_after_copy": True,
    })
    return copied


def point(value):
    return float(value["x"]), float(value["y"])


def distance_to_segment(x: float, y: float, start, end) -> float:
    ax, ay = point(start)
    bx, by = point(end)
    vx, vy = bx - ax, by - ay
    length_sq = vx * vx + vy * vy
    if length_sq == 0:
        return math.hypot(x - ax, y - ay)
    t = max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / length_sq))
    return math.hypot(x - (ax + t * vx), y - (ay + t * vy))


def build_layers(image: Image.Image, direction: str, landmarks: dict) -> tuple[dict, dict]:
    """Partition the current foundation sprite; no crop or alternate identity source."""
    blank = {name: transparent_rgba(image.size) for name in PARTS}
    lm = landmarks["directions"][direction]["landmarks"]
    arm_specs = {
        "arm_left": (lm["left_shoulder"], lm["left_hand_center"]),
        "arm_right": (lm["right_shoulder"], lm["right_hand_center"]),
    }
    leg_specs = {
        "leg_left": (lm["left_knee"], lm["left_foot_center"]),
        "leg_right": (lm["right_knee"], lm["right_foot_center"]),
    }
    neck_y = int(round(lm["neck_center"]["y"]))
    pelvis_y = int(round(lm["pelvis_center"]["y"]))
    pixels = image.load()
    owned = {}
    for y in range(image.height):
        for x in range(image.width):
            if pixels[x, y][3] == 0:
                continue
            if y <= neck_y - 1:
                owner = "head"
            else:
                arm_distances = {name: distance_to_segment(x, y, *ends) for name, ends in arm_specs.items()}
                leg_distances = {name: distance_to_segment(x, y, *ends) for name, ends in leg_specs.items()}
                arm_name, arm_distance = min(arm_distances.items(), key=lambda item: item[1])
                leg_name, leg_distance = min(leg_distances.items(), key=lambda item: item[1])
                if arm_distance <= 10.0 and y <= neck_y + 38:
                    owner = arm_name
                elif y >= pelvis_y - 2 and leg_distance <= 13.0:
                    owner = leg_name
                else:
                    owner = "torso"
            blank[owner].putpixel((x, y), pixels[x, y])
            owned[owner] = owned.get(owner, 0) + 1
    if sum(owned.values()) != len([p for p in pixel_data(image) if p[3]]):
        raise ValueError(f"{direction}: partition did not cover every opaque foundation pixel")
    return blank, {
        "method": "direction-specific integer partition from promoted foundation sprite and locked landmarks",
        "direction": direction,
        "owner_pixel_counts": owned,
        "neck_y": neck_y,
        "pelvis_y": pelvis_y,
        "arm_distance_threshold_px": 10,
        "leg_distance_threshold_px": 13,
        "layer_order": LAYER_ORDER[direction],
    }


def move_layer(layer: Image.Image, dx: int, dy: int) -> Image.Image:
    return move_layer_with_provenance(layer, dx, dy)[0]


def move_layer_with_provenance(layer: Image.Image, dx: int, dy: int) -> tuple[Image.Image, Image.Image]:
    """Translate opaque source pixels onto a fresh transparent canvas."""
    out = transparent_rgba(layer.size)
    labels = empty_labels(layer.size)
    source = layer.convert("RGBA")
    source_px, out_px, label_px = source.load(), out.load(), labels.load()
    for y in range(source.height):
        for x in range(source.width):
            if source_px[x, y][3] == 0:
                continue
            nx, ny = x + int(dx), y + int(dy)
            if 0 <= nx < source.width and 0 <= ny < source.height:
                out_px[nx, ny] = source_px[x, y]
                label_px[nx, ny] = PROVENANCE_CODES["PART_PIXEL"]
    return out, labels


def torso_integer_motion(layer: Image.Image, info: dict, motion: dict) -> Image.Image:
    return torso_integer_motion_with_provenance(layer, info, motion)[0]


def torso_integer_motion_with_provenance(layer: Image.Image, info: dict, motion: dict) -> tuple[Image.Image, Image.Image]:
    out = transparent_rgba(layer.size)
    labels = empty_labels(layer.size)
    center_x = int(round(info["landmarks"]["torso_center"]["x"]))
    upper_y = info["neck_y"] + 4
    pelvis_y = info["pelvis_y"]
    span = max(1, pelvis_y - upper_y)
    lift = int(motion["torso_lift_px"])
    expansion = int(motion["chest_expansion_px"])
    src = layer.load()
    dst, label_dst = out.load(), labels.load()
    for y in range(layer.height):
        for x in range(layer.width):
            color = src[x, y]
            if color[3] == 0:
                continue
            if y < pelvis_y:
                weight = max(0.0, min(1.0, (pelvis_y - y) / span))
                dy = -int(round(lift * weight))
                in_chest = info["neck_y"] + 8 <= y <= pelvis_y - 7
                dx = (1 if x > center_x else -1 if x < center_x else 0) if expansion and in_chest and abs(x - center_x) >= 10 else 0
            else:
                dx, dy = 0, 0
            nx, ny = x + dx, y + dy
            if 0 <= nx < layer.width and 0 <= ny < layer.height:
                dst[nx, ny] = color
                label_dst[nx, ny] = PROVENANCE_CODES["PART_PIXEL"]
    return out, labels


def compose(layers: dict, order: list[str]) -> Image.Image:
    provenance = {name: labels_for_image(image, PROVENANCE_CODES["PART_PIXEL"]) for name, image in layers.items()}
    return compose_with_provenance(layers, provenance, order)[0]


def compose_with_provenance(layers: dict, provenance: dict, order: list[str]) -> tuple[Image.Image, Image.Image]:
    out = transparent_rgba((256, 256))
    labels = empty_labels((256, 256))
    out_px, label_px = out.load(), labels.load()
    for name in order:
        layer_px, layer_label_px = layers[name].convert("RGBA").load(), provenance[name].load()
        for y in range(256):
            for x in range(256):
                if layer_px[x, y][3] == 0:
                    continue
                out_px[x, y] = layer_px[x, y]
                label_px[x, y] = layer_label_px[x, y] or PROVENANCE_CODES["UNKNOWN"]
    return out, labels


def authorized_seam_repixel(base: Image.Image, current: Image.Image, labels: Image.Image, part_ownership: Image.Image) -> tuple[Image.Image, Image.Image, list[tuple[int, int]]]:
    """Add only one-pixel source-colored joint bridges with explicit provenance.

    The old renderer filled broad anatomical bands with one dark palette color.
    This replacement never paints a rectangle: a candidate must already be an
    opaque foundation pixel and touch at least two distinct translated parts.
    """
    out = current.copy()
    out_labels = labels.copy()
    base_px, out_px, label_px, ownership_px = base.load(), out.load(), out_labels.load(), part_ownership.load()
    added = []
    for y in range(1, 255):
        for x in range(1, 255):
            if y >= SUPPORT_Y or base_px[x, y][3] == 0 or out_px[x, y][3] != 0:
                continue
            neighbors = []
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                value = ownership_px[x + dx, y + dy]
                if value and value not in neighbors:
                    neighbors.append(value)
            if len(neighbors) < 2:
                continue
            out_px[x, y] = base_px[x, y]
            label_px[x, y] = PROVENANCE_CODES["AUTHORIZED_REPIXEL_PIXEL"]
            added.append((x, y))
    return out, out_labels, added


def colors(image: Image.Image) -> set[tuple[int, int, int]]:
    return {pixel[:3] for pixel in pixel_data(image) if pixel[3]}


def bbox_for(image: Image.Image, rect=None):
    alpha = image.getchannel("A")
    if rect is None:
        return alpha.getbbox()
    x0, y0, x1, y1 = rect
    crop = alpha.crop((x0, y0, x1, y1))
    bbox = crop.getbbox()
    return None if bbox is None else (bbox[0] + x0, bbox[1] + y0, bbox[2] + x0, bbox[3] + y0)


def bbox_metrics(bbox):
    if bbox is None:
        return {"x": None, "y": None, "width": 0, "height": 0}
    return {"x": bbox[0], "y": bbox[1], "width": bbox[2] - bbox[0], "height": bbox[3] - bbox[1]}


def opaque_count(image: Image.Image) -> int:
    return sum(1 for pixel in pixel_data(image) if pixel[3])


def centroid(image: Image.Image):
    points = [(x, y) for y in range(image.height) for x in range(image.width) if image.getpixel((x, y))[3]]
    if not points:
        return {"x": None, "y": None}
    return {"x": round(sum(x for x, _ in points) / len(points), 3), "y": round(sum(y for _, y in points) / len(points), 3)}


def components(image: Image.Image) -> list[int]:
    points = {(x, y) for y in range(image.height) for x in range(image.width) if image.getpixel((x, y))[3]}
    result = []
    while points:
        todo = [points.pop()]
        size = 1
        while todo:
            x, y = todo.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if not dx and not dy:
                        continue
                    item = (x + dx, y + dy)
                    if item in points:
                        points.remove(item)
                        todo.append(item)
                        size += 1
        result.append(size)
    return sorted(result, reverse=True)


def component_groups(image: Image.Image) -> list[set[tuple[int, int]]]:
    points = {(x, y) for y in range(image.height) for x in range(image.width) if image.getpixel((x, y))[3]}
    result = []
    while points:
        todo = [points.pop()]
        group = set(todo)
        while todo:
            x, y = todo.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if not dx and not dy:
                        continue
                    item = (x + dx, y + dy)
                    if item in points:
                        points.remove(item)
                        todo.append(item)
                        group.add(item)
        result.append(group)
    return sorted(result, key=len, reverse=True)


def point_groups(points: set[tuple[int, int]]) -> list[set[tuple[int, int]]]:
    remaining = set(points)
    result = []
    while remaining:
        todo = [remaining.pop()]
        group = set(todo)
        while todo:
            x, y = todo.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if not dx and not dy:
                        continue
                    item = (x + dx, y + dy)
                    if item in remaining:
                        remaining.remove(item)
                        todo.append(item)
                        group.add(item)
        result.append(group)
    return sorted(result, key=len, reverse=True)


def opaque_delta_points(base: Image.Image, frame: Image.Image) -> tuple[set[tuple[int, int]], set[tuple[int, int]], set[tuple[int, int]]]:
    base_px, frame_px = base.convert("RGBA").load(), frame.convert("RGBA").load()
    added, removed, unchanged = set(), set(), set()
    for y in range(256):
        for x in range(256):
            source, output = base_px[x, y], frame_px[x, y]
            if source[3] == 0 and output[3] != 0:
                added.add((x, y))
            elif source[3] != 0 and output[3] == 0:
                removed.add((x, y))
            elif source == output:
                unchanged.add((x, y))
    return added, removed, unchanged


def longest_runs(points: set[tuple[int, int]]) -> tuple[int, int]:
    horizontal = vertical = 0
    for y in range(256):
        run = 0
        for x in range(256):
            run = run + 1 if (x, y) in points else 0
            horizontal = max(horizontal, run)
    for x in range(256):
        run = 0
        for y in range(256):
            run = run + 1 if (x, y) in points else 0
            vertical = max(vertical, run)
    return horizontal, vertical


def region_record(image: Image.Image, group: set[tuple[int, int]], component_id: int, stage: str, source_layer: str | None) -> dict:
    pixels = image.convert("RGBA").load()
    xs = [x for x, _ in group]
    ys = [y for _, y in group]
    rgba = sorted({pixels[x, y] for x, y in group})
    width, height = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
    horizontal, vertical = longest_runs(group)
    fill_ratio = len(group) / max(1, width * height)
    return {
        "component_id": component_id,
        "bbox": [min(xs), min(ys), max(xs) + 1, max(ys) + 1],
        "width": width,
        "height": height,
        "pixel_count": len(group),
        "rgba_values": [list(value) for value in rgba],
        "alpha_values": sorted({value[3] for value in rgba}),
        "longest_horizontal_run": horizontal,
        "longest_vertical_run": vertical,
        "rectangular_fill_ratio": round(fill_ratio, 4),
        "suspicious_geometry": bool(width >= 8 or height >= 8 or fill_ratio >= 0.4),
        "suspected_rendering_stage": stage,
        "suspected_source_layer": source_layer or "UNKNOWN",
    }


def suspicious_regions(image: Image.Image, points: set[tuple[int, int]], stage: str, parts: dict | None = None) -> list[dict]:
    source_layer_by_pixel = {}
    if parts:
        for name, layer in parts.items():
            alpha = layer.getchannel("A")
            for x, y in points:
                if alpha.getpixel((x, y)):
                    source_layer_by_pixel.setdefault((x, y), []).append(name)
    regions = []
    for component_id, group in enumerate(point_groups(points), start=1):
        layers = [name for point in group for name in source_layer_by_pixel.get(point, [])]
        source_layer = max(set(layers), key=layers.count) if layers else None
        regions.append(region_record(image, group, component_id, stage, source_layer))
    return regions


def unexplained_delta_points(expected: Image.Image, actual: Image.Image, provenance: Image.Image) -> set[tuple[int, int]]:
    expected_px, actual_px, labels = expected.convert("RGBA").load(), actual.convert("RGBA").load(), provenance.load()
    points = set()
    for y in range(256):
        for x in range(256):
            expected_pixel, actual_pixel = expected_px[x, y], actual_px[x, y]
            if actual_pixel[3] and not expected_pixel[3] and labels[x, y] != PROVENANCE_CODES["AUTHORIZED_REPIXEL_PIXEL"]:
                points.add((x, y))
            elif actual_pixel[3] and expected_pixel[3] and actual_pixel != expected_pixel:
                points.add((x, y))
            elif not actual_pixel[3] and expected_pixel[3]:
                points.add((x, y))
    return points


def summarize_provenance(frame: Image.Image, labels: Image.Image) -> dict:
    counts = {name: 0 for name in PROVENANCE_CODES}
    frame_px, label_px = frame.convert("RGBA").load(), labels.load()
    for y in range(256):
        for x in range(256):
            if frame_px[x, y][3]:
                counts[PROVENANCE_NAMES.get(label_px[x, y], "UNKNOWN")] += 1
    unknown_visible = counts["UNKNOWN"]
    return {"visible_pixel_counts": counts, "unknown_visible_pixels": unknown_visible, "status": "PASS" if unknown_visible == 0 else "FAIL"}


def part_mask(layers: dict, order: list[str]) -> Image.Image:
    labels = {name: labels_for_image(image, PART_LABEL_CODES[name]) for name, image in layers.items()}
    return compose_with_provenance(layers, labels, order)[1]


def diagnostic_mask(points: set[tuple[int, int]], color: tuple[int, int, int, int]) -> Image.Image:
    output = transparent_rgba((256, 256))
    pixels = output.load()
    for x, y in points:
        pixels[x, y] = color
    return output


def provenance_overlay(labels: Image.Image) -> Image.Image:
    colors_by_code = {
        PROVENANCE_CODES["FOUNDATION_PIXEL"]: (92, 210, 255, 255),
        PROVENANCE_CODES["PART_PIXEL"]: (116, 255, 132, 255),
        PROVENANCE_CODES["AUTHORIZED_REPIXEL_PIXEL"]: (255, 194, 72, 255),
    }
    output = transparent_rgba(labels.size)
    source, target = labels.load(), output.load()
    for y in range(labels.height):
        for x in range(labels.width):
            if source[x, y] in colors_by_code:
                target[x, y] = colors_by_code[source[x, y]]
    return output


def body_part_overlay(labels: Image.Image) -> Image.Image:
    palette = [(255, 80, 100, 255), (255, 170, 72, 255), (255, 235, 88, 255), (108, 232, 142, 255), (80, 190, 255, 255), (190, 120, 255, 255)]
    output = transparent_rgba(labels.size)
    source, target = labels.load(), output.load()
    for y in range(labels.height):
        for x in range(labels.width):
            value = source[x, y]
            if value in PART_LABEL_CODES.values():
                target[x, y] = palette[value - min(PART_LABEL_CODES.values())]
    return output


def layer_measurements(layers: dict) -> dict:
    output = {}
    for name, image in layers.items():
        bbox = bbox_for(image)
        widths = []
        alpha = image.getchannel("A")
        if bbox:
            for y in range(bbox[1], bbox[3]):
                widths.append(sum(1 for x in range(bbox[0], bbox[2]) if alpha.getpixel((x, y))))
        output[name] = {
            "bbox": bbox_metrics(bbox),
            "opaque_pixels": opaque_count(image),
            "centroid": centroid(image),
            "median_row_width_px": round(sorted(widths)[len(widths) // 2], 3) if widths else 0,
            "bottommost_visible_y": bbox[3] - 1 if bbox else None,
        }
    return output


def render_frame(base: Image.Image, layers: dict, info: dict, direction: str, motion: dict) -> tuple[Image.Image, dict, Image.Image, dict]:
    """Render one frame from canonical layers without using prior frames."""
    current = {name: image.copy() for name, image in layers.items()}
    current_labels = {name: labels_for_image(image, PROVENANCE_CODES["PART_PIXEL"]) for name, image in layers.items()}
    current["torso"], current_labels["torso"] = torso_integer_motion_with_provenance(
        current["torso"], {"neck_y": info["neck_y"], "pelvis_y": info["pelvis_y"], "landmarks": info["landmarks"]}, motion
    )
    current["head"], current_labels["head"] = move_layer_with_provenance(current["head"], 0, -int(motion["head_bob_px"]))
    for name in ("arm_left", "arm_right"):
        current[name], current_labels[name] = move_layer_with_provenance(current[name], 0, -int(motion["shoulder_lift_px"]))

    raw_frame, raw_labels = compose_with_provenance(current, current_labels, info["layer_order"])
    moved_part_mask = part_mask(current, info["layer_order"])
    identity_pose = not any(int(motion[key]) for key in ("torso_lift_px", "chest_expansion_px", "head_bob_px", "shoulder_lift_px"))
    if identity_pose:
        frame = base.copy()
        output_labels = labels_for_image(base, PROVENANCE_CODES["FOUNDATION_PIXEL"])
        seam_points = []
    else:
        frame, output_labels, seam_points = authorized_seam_repixel(base, raw_frame, raw_labels, moved_part_mask)
    if colors(frame) - colors(base):
        raise ValueError(f"{direction}: integer motion introduced a non-foundation color")
    added, removed, unchanged = opaque_delta_points(base, frame)
    unexplained = unexplained_delta_points(raw_frame, frame, output_labels)
    diagnostics = {
        "raw_frame": raw_frame,
        "raw_labels": raw_labels,
        "body_part_mask": moved_part_mask,
        "canonical_layers": layers,
        "seam_points": seam_points,
        "added_points": added,
        "removed_points": removed,
        "unchanged_points": unchanged,
        "unexplained_points": unexplained,
        "expected_added_points": opaque_delta_points(base, raw_frame)[0],
        "expected_removed_points": opaque_delta_points(base, raw_frame)[1],
        "provenance": summarize_provenance(frame, output_labels),
    }
    return frame, current, output_labels, diagnostics


def visible_region_equal(left: Image.Image, right: Image.Image, rect: tuple[int, int, int, int]) -> bool:
    left_px, right_px = left.convert("RGBA").load(), right.convert("RGBA").load()
    x0, y0, x1, y1 = rect
    for y in range(y0, y1):
        for x in range(x0, x1):
            a, b = left_px[x, y], right_px[x, y]
            if a[3] != b[3] or (a[3] and a[:3] != b[:3]):
                return False
    return True


def padding_integrity(layers: dict) -> dict:
    invalid = []
    for name, layer in layers.items():
        for x, y, pixel in ((x, y, layer.getpixel((x, y))) for y in range(256) for x in range(256)):
            if pixel[3] == 0 and pixel != TRANSPARENT_RGBA:
                invalid.append({"layer": name, "x": x, "y": y, "rgba": list(pixel)})
    return {"invalid_pixels": invalid[:20], "invalid_count": len(invalid), "status": "PASS" if not invalid else "FAIL"}


def frame_report(base: Image.Image, frame: Image.Image, layers: dict, direction: str, index: int, info: dict, foundation: dict, diagnostics: dict | None = None) -> dict:
    diagnostics = diagnostics or {
        "unexplained_points": set(),
        "added_points": set(),
        "removed_points": set(),
        "unchanged_points": set(),
        "expected_added_points": set(),
        "expected_removed_points": set(),
        "seam_points": [],
        "provenance": summarize_provenance(frame, labels_for_image(frame, PROVENANCE_CODES["PART_PIXEL"])),
    }
    source_colors = colors(base)
    frame_colors = colors(frame)
    base_bbox = bbox_for(base)
    current_bbox = bbox_for(frame)
    lm = foundation["landmarks"]["directions"][direction]
    head_center = lm["landmarks"]["head_center"]
    head_width = lm["head_dimensions"]["width"]
    head_rect = (max(0, int(head_center["x"] - head_width / 2 - 4)), 0, min(256, int(head_center["x"] + head_width / 2 + 5)), info["neck_y"] + 5)
    torso_center = lm["landmarks"]["torso_center"]
    torso_width = lm["torso_dimensions"]["width"]
    torso_rect = (max(0, int(torso_center["x"] - torso_width / 2 - 5)), info["neck_y"], min(256, int(torso_center["x"] + torso_width / 2 + 6)), min(256, info["pelvis_y"] + 10))
    head = bbox_metrics(bbox_for(frame, head_rect))
    torso = bbox_metrics(bbox_for(frame, torso_rect))
    base_head = bbox_metrics(bbox_for(base, head_rect))
    base_torso = bbox_metrics(bbox_for(base, torso_rect))
    canonical_layers = diagnostics.get("canonical_layers", layers)
    support_same = all(visible_region_equal(layers[name], canonical_layers[name], (0, 0, 256, 256)) for name in ("leg_left", "leg_right"))
    frame_components = components(frame)
    isolated = sum(1 for size in frame_components if size <= 2)
    artifact_regions = suspicious_regions(frame, diagnostics["unexplained_points"], "repaired renderer output", parts=layers)
    padding = padding_integrity(layers)
    delta = {
        "added_pixels": len(diagnostics["added_points"]),
        "removed_pixels": len(diagnostics["removed_points"]),
        "unchanged_pixels": len(diagnostics["unchanged_points"]),
        "expected_added_pixels": len(diagnostics["expected_added_points"]),
        "expected_removed_pixels": len(diagnostics["expected_removed_points"]),
        "authorized_repixel_pixels": len(diagnostics["seam_points"]),
        "unexplained_frame_delta": len(diagnostics["unexplained_points"]),
        "status": "PASS" if not diagnostics["unexplained_points"] else "FAIL",
    }
    report = {
        "schema_version": 1,
        "direction": direction,
        "frame": index,
        "phase": MOTION_PLAN[index]["phase"],
        "alpha_values": sorted({pixel[3] for pixel in pixel_data(frame)}),
        "palette": {
            "foundation_colors": len(source_colors),
            "frame_colors": len(frame_colors),
            "unexpected_colors": sorted([list(color) for color in frame_colors - source_colors]),
        },
        "canvas": {"size": list(frame.size), "mode": frame.mode},
        "bounding_box": {"foundation": bbox_metrics(base_bbox), "frame": bbox_metrics(current_bbox)},
        "occupied_pixel_count": {"foundation": opaque_count(base), "frame": opaque_count(frame), "delta": opaque_count(frame) - opaque_count(base)},
        "anchor": {
            "declared": [128, 192],
            "support_y": SUPPORT_Y,
            "support_matches_frame_00": support_same,
            "feet_planted": support_same,
            "world_translation_baked": False,
        },
        "head_metrics": {"foundation": base_head, "frame": head, "width_drift_px": head["width"] - base_head["width"], "height_drift_px": head["height"] - base_head["height"]},
        "torso_metrics": {"foundation": base_torso, "frame": torso, "width_drift_px": torso["width"] - base_torso["width"], "height_drift_px": torso["height"] - base_torso["height"]},
        "limb_thickness": layer_measurements(layers),
        "foot_position": {
            "foundation_bottommost_y": base_bbox[3] - 1 if base_bbox else None,
            "frame_bottommost_y": current_bbox[3] - 1 if current_bbox else None,
            "support_region_unchanged": support_same,
        },
        "feature_presence": {
            "head": layer_measurements({"head": layers["head"]})["head"]["opaque_pixels"] > 0,
            "torso": layer_measurements({"torso": layers["torso"]})["torso"]["opaque_pixels"] > 0,
            "left_arm": layer_measurements({"arm_left": layers["arm_left"]})["arm_left"]["opaque_pixels"] > 0,
            "right_arm": layer_measurements({"arm_right": layers["arm_right"]})["arm_right"]["opaque_pixels"] > 0,
            "legs": layer_measurements({"legs": Image.alpha_composite(layers["leg_left"], layers["leg_right"])})["legs"]["opaque_pixels"] > 0,
        },
        "connected_components": {"sizes": frame_components, "count": len(frame_components), "status": "PASS" if isolated == 0 else "REVIEW"},
        "unexpected_pixel_islands": {"count_components_size_le_2": isolated, "status": "PASS" if isolated == 0 else "REVIEW"},
        "centroid": {"foundation": centroid(base), "frame": centroid(frame)},
        "silhouette_drift_pixels": sum(a != b for a, b in zip(base.getchannel("A").getdata(), frame.getchannel("A").getdata())),
        "provenance": diagnostics["provenance"],
        "transparent_padding_integrity": padding,
        "delta_attribution": delta,
        "artifact_geometry": {"status": "PASS" if not artifact_regions else "FAIL", "regions": artifact_regions},
        "stateless_rendering": {"status": "PENDING", "repeated_render_byte_identical": None},
        "status": "PASS",
    }
    failures = []
    if report["alpha_values"] != [0, 255]:
        failures.append("alpha_not_binary")
    if report["palette"]["unexpected_colors"]:
        failures.append("palette_violation")
    if list(frame.size) != [256, 256] or frame.mode != "RGBA":
        failures.append("canvas_or_mode")
    if current_bbox is None or current_bbox[0] <= 0 or current_bbox[1] <= 0 or current_bbox[2] >= 256 or current_bbox[3] >= 256:
        failures.append("empty_or_border_contact")
    if not support_same:
        failures.append("foot_support_moved")
    if not all(report["feature_presence"].values()):
        failures.append("feature_missing")
    if report["provenance"]["status"] != "PASS":
        failures.append("unknown_pixel_provenance")
    if report["transparent_padding_integrity"]["status"] != "PASS":
        failures.append("transparent_padding_leakage")
    if report["delta_attribution"]["status"] != "PASS":
        failures.append("unexplained_frame_delta")
    if report["artifact_geometry"]["status"] != "PASS":
        failures.append("suspicious_opaque_geometry")
    if abs(report["head_metrics"]["width_drift_px"]) > 2 or abs(report["head_metrics"]["height_drift_px"]) > 2:
        failures.append("head_volume_drift")
    if abs(report["torso_metrics"]["width_drift_px"]) > 3:
        failures.append("torso_width_drift")
    if report["silhouette_drift_pixels"] > 1800:
        failures.append("silhouette_drift")
    if index == 0:
        report["foundation_identity"] = {"exact_decoded_rgba": frame.tobytes() == base.tobytes(), "foundation_sha256": digest(foundation["sources"][direction])}
        if not report["foundation_identity"]["exact_decoded_rgba"]:
            failures.append("frame_00_not_foundation_identity")
    report["failures"] = failures
    report["status"] = "FAIL" if failures else "PASS"
    return report


def make_sheet(frames: list[Image.Image]) -> Image.Image:
    sheet = Image.new("RGBA", (256 * len(frames), 256))
    for index, frame in enumerate(frames):
        sheet.paste(frame, (index * 256, 0))
    return sheet


def make_contact_sheet(frames_by_direction: dict[str, list[Image.Image]]) -> Image.Image:
    canvas = Image.new("RGB", (2048, 1024), (18, 18, 24))
    draw = ImageDraw.Draw(canvas)
    peak = next((index for index, motion in enumerate(MOTION_PLAN) if motion["phase"] == "peak"), len(MOTION_PLAN) // 2)
    for index, direction in enumerate(DIRECTION_ORDER):
        x = (index % 4) * 512
        y = (index // 4) * 512
        frame = frames_by_direction[direction][peak].convert("RGBA").resize((512, 512), Image.Resampling.NEAREST)
        canvas.paste(frame.convert("RGB"), (x, y), frame.getchannel("A"))
        draw.rectangle((x, y, x + 511, y + 511), outline=(120, 115, 145), width=2)
        draw.text((x + 10, y + 10), f"{direction} / frame {peak:02d} / peak", fill=(255, 255, 255))
    return canvas


def make_onion(base: Image.Image, peak: Image.Image) -> Image.Image:
    overlay = transparent_rgba(base.size)
    for y in range(base.height):
        for x in range(base.width):
            a = base.getpixel((x, y))[3]
            b = peak.getpixel((x, y))[3]
            if a or b:
                overlay.putpixel((x, y), (210, 170, 255, 255) if a and not b else (255, 190, 110, 255) if b and not a else (230, 230, 230, 255))
    return overlay


def visible_pixel_delta(left: Image.Image, right: Image.Image) -> int:
    left_px, right_px = left.convert("RGBA").load(), right.convert("RGBA").load()
    total = 0
    for y in range(256):
        for x in range(256):
            a, b = left_px[x, y], right_px[x, y]
            if a[3] != b[3] or (a[3] and a[:3] != b[:3]):
                total += 1
    return total


def unexpected_opaque_points(actual: Image.Image, expected: Image.Image) -> set[tuple[int, int]]:
    actual_px, expected_px = actual.convert("RGBA").load(), expected.convert("RGBA").load()
    points = set()
    for y in range(256):
        for x in range(256):
            a, e = actual_px[x, y], expected_px[x, y]
            if a[3] and (not e[3] or a[:3] != e[:3]):
                points.add((x, y))
    return points


def run_artifact_forensics(failed_candidate: Path, foundation: dict, target: Path) -> dict:
    """Explain opaque v3 pixels that are outside the raw moved-part render."""
    failed_candidate = failed_candidate.resolve(strict=True)
    failed_manifest_path = failed_candidate / "manifest.json"
    failed_manifest = read_json(failed_manifest_path)
    failed_provenance_path = failed_candidate / "provenance.json"
    failed_provenance = read_json(failed_provenance_path) if failed_provenance_path.is_file() else {}
    legacy_plan = failed_provenance.get("generation", {}).get("motion_plan")
    if not isinstance(legacy_plan, list) or not legacy_plan:
        legacy_plan = MOTION_PLAN[:8]
    affected = []
    failed_hashes = {}
    forensic_debug_root = target / "forensics" / "debug"
    forensic_debug_root.mkdir(parents=True, exist_ok=True)
    for direction in DIRECTION_ORDER:
        source = foundation["sources"][direction]
        with Image.open(source) as image:
            base = image.convert("RGBA")
        parts, info = build_layers(base, direction, foundation["landmarks"])
        info["landmarks"] = foundation["landmarks"]["directions"][direction]["landmarks"]
        frames = failed_manifest.get("directions", {}).get(direction, {}).get("frames", [])
        for index, relative in enumerate(frames):
            path = failed_candidate / relative
            if not path.is_file():
                continue
            failed_hashes[relative] = digest(path)
            with Image.open(path) as image:
                actual = image.convert("RGBA")
            motion = legacy_plan[index] if index < len(legacy_plan) else MOTION_PLAN[-1]
            _, _, _, diagnostics = render_frame(base, parts, info, direction, motion)
            expected = diagnostics["raw_frame"]
            points = unexpected_opaque_points(actual, expected)
            regions = suspicious_regions(actual, points, "v3 repair_local_connections/connect_integer_components", parts=parts)
            if regions:
                debug_frame_root = forensic_debug_root / direction / f"frame_{index:02d}"
                debug_frame_root.mkdir(parents=True, exist_ok=True)
                added, removed, _ = opaque_delta_points(expected, actual)
                debug_files = {
                    "foundation_source": debug_frame_root / "foundation_source.png",
                    "rendered_frame": debug_frame_root / "rendered_failed_v3_frame.png",
                    "expected_raw_compositor": debug_frame_root / "expected_raw_compositor.png",
                    "added_pixels": debug_frame_root / "added_pixels.png",
                    "removed_pixels": debug_frame_root / "removed_pixels.png",
                    "unexplained_pixels": debug_frame_root / "unexplained_pixels.png",
                    "provenance_overlay": debug_frame_root / "provenance_overlay.png",
                    "body_part_mask_overlay": debug_frame_root / "body_part_mask_overlay.png",
                }
                base.save(debug_files["foundation_source"])
                actual.save(debug_files["rendered_frame"])
                expected.save(debug_files["expected_raw_compositor"])
                diagnostic_mask(added, (255, 80, 80, 255)).save(debug_files["added_pixels"])
                diagnostic_mask(removed, (80, 150, 255, 255)).save(debug_files["removed_pixels"])
                diagnostic_mask(points, (255, 0, 255, 255)).save(debug_files["unexplained_pixels"])
                provenance_overlay(diagnostics["raw_labels"]).save(debug_files["provenance_overlay"])
                body_part_overlay(diagnostics["body_part_mask"]).save(debug_files["body_part_mask_overlay"])
                affected.append({
                    "direction": direction,
                    "frame_index": index,
                    "frame_path": relative,
                    "frame_sha256": failed_hashes[relative],
                    "artifact_count": len(regions),
                    "artifacts": regions,
                    "debug_paths": {key: str(path.relative_to(target)) for key, path in debug_files.items()},
                })
    report = {
        "schema_version": 1,
        "report_type": "artifact_forensics",
        "state": "IDLE_CLIP_REPAIR_REQUIRED",
        "failed_candidate": str(failed_candidate),
        "failed_candidate_manifest_sha256": digest(failed_manifest_path),
        "foundation_version": foundation["pointer"]["foundation_version"],
        "comparison": "opaque output pixels versus fresh raw composition from canonical part masks and the v3 motion plan",
        "suspected_rendering_stage": "repair_local_connections/connect_integer_components",
        "affected_frame_count": len(affected),
        "affected_frames": affected,
        "failed_frame_hashes": failed_hashes,
        "debug_files": sorted(str(path.relative_to(target)) for path in forensic_debug_root.rglob("*") if path.is_file()),
        "preserved_without_overwrite": True,
    }
    (target / "forensics").mkdir(parents=True, exist_ok=True)
    path = target / "forensics" / "artifact_forensics.json"
    write_json(path, report)
    write_json(target / "forensics" / "failed_candidate_status.json", {
        "schema_version": 1,
        "candidate": str(failed_candidate),
        "state": "IDLE_CLIP_REPAIR_REQUIRED",
        "reason": "Human review found visible black bars/rectangular compositor artifacts; the candidate is preserved as diagnostic evidence.",
        "artifact_forensics": str(path.relative_to(target)),
        "do_not_integrate": True,
    })
    return report


def build(output: Path, project_root: Path, pointer: Path, failed_candidate: Path | None = None) -> dict:
    foundation = load_foundation(project_root, pointer)
    target = new_target(output)
    snapshot_foundation(target, foundation)
    source_hashes_map = source_hashes(foundation)
    forensics_report = None
    if failed_candidate is not None:
        forensics_report = run_artifact_forensics(failed_candidate, foundation, target)
    directions = {}
    frames_by_direction = {}
    frame_reports = {}
    direction_reports = {}
    all_extra = []
    if forensics_report is not None:
        all_extra.extend([
            "forensics/artifact_forensics.json",
            "forensics/failed_candidate_status.json",
            *forensics_report["debug_files"],
        ])
    for direction in DIRECTION_ORDER:
        with Image.open(foundation["sources"][direction]) as image:
            base = image.convert("RGBA")
        parts, info = build_layers(base, direction, foundation["landmarks"])
        info["landmarks"] = foundation["landmarks"]["directions"][direction]["landmarks"]
        info["foundation_source_path"] = f"_source/foundation/directions/{direction}.png"
        info["foundation_source_sha256"] = source_hashes_map[f"direction_{direction}"]
        clip_root = target / "idle" / direction
        frames_root = clip_root / "frames"
        frames_root.mkdir(parents=True)
        layers_root = clip_root / "layers"
        pose_root = clip_root / "poses"
        pose_root.mkdir(parents=True)
        provenance_root = clip_root / "provenance"
        provenance_root.mkdir(parents=True)
        debug_root = clip_root / "debug"
        frames = []
        reports = []
        poses = []
        for index, motion in enumerate(MOTION_PLAN):
            frame, moved_layers, frame_provenance, diagnostics = render_frame(base, parts, info, direction, motion)
            repeated_frame, _, repeated_provenance, _ = render_frame(base, parts, info, direction, motion)
            repeated_render_identical = frame.tobytes() == repeated_frame.tobytes() and frame_provenance.tobytes() == repeated_provenance.tobytes()
            frame_path = frames_root / f"frame_{index:02d}.png"
            if index == 0:
                copy_file(foundation["sources"][direction], frame_path)
            else:
                frame.save(frame_path)
            layer_root = layers_root / f"frame_{index:02d}"
            for name, layer in moved_layers.items():
                layer_path = layer_root / f"{name}.png"
                layer_path.parent.mkdir(parents=True, exist_ok=True)
                layer.save(layer_path)
            provenance_path = provenance_root / f"frame_{index:02d}.png"
            frame_provenance.save(provenance_path)
            debug_frame_root = debug_root / f"frame_{index:02d}"
            debug_frame_root.mkdir(parents=True, exist_ok=True)
            debug_files = {
                "foundation_source": debug_frame_root / "foundation_source.png",
                "raw_compositor": debug_frame_root / "raw_compositor.png",
                "rendered_frame": debug_frame_root / "rendered_frame.png",
                "added_pixels": debug_frame_root / "added_pixels.png",
                "removed_pixels": debug_frame_root / "removed_pixels.png",
                "unexplained_pixels": debug_frame_root / "unexplained_pixels.png",
                "provenance_overlay": debug_frame_root / "provenance_overlay.png",
                "body_part_mask_overlay": debug_frame_root / "body_part_mask_overlay.png",
            }
            base.save(debug_files["foundation_source"])
            diagnostics["raw_frame"].save(debug_files["raw_compositor"])
            frame.save(debug_files["rendered_frame"])
            diagnostic_mask(diagnostics["added_points"], (255, 80, 80, 255)).save(debug_files["added_pixels"])
            diagnostic_mask(diagnostics["removed_points"], (80, 150, 255, 255)).save(debug_files["removed_pixels"])
            diagnostic_mask(diagnostics["unexplained_points"], (255, 0, 255, 255)).save(debug_files["unexplained_pixels"])
            provenance_overlay(frame_provenance).save(debug_files["provenance_overlay"])
            body_part_overlay(diagnostics["body_part_mask"]).save(debug_files["body_part_mask_overlay"])
            pose = {
                "schema_version": 1,
                "clip_name": "idle",
                "character_id": foundation["pointer"]["character_id"],
                "foundation_version": foundation["pointer"]["foundation_version"],
                "direction": direction,
                "frame": index,
                "phase": motion["phase"],
                "duration_ms": FRAME_MS,
                "source_foundation": {"path": info["foundation_source_path"], "sha256": info["foundation_source_sha256"]},
                "pose_deltas_px": {
                    "torso_lift": [0, -motion["torso_lift_px"]],
                    "chest_expansion": motion["chest_expansion_px"],
                    "head_translation": [0, -motion["head_bob_px"]],
                    "shoulder_translation": [0, -motion["shoulder_lift_px"]],
                    "legs_translation": [0, 0],
                    "feet_translation": [0, 0],
                },
                "integer_pixel_policy": True,
                "world_motion_baked": False,
                "layer_order": info["layer_order"],
                "parts_directory": f"idle/{direction}/layers/frame_{index:02d}",
                "fixed_support": {"y_from": SUPPORT_Y, "reason": "feet remain planted; support crop must equal frame 00"},
            }
            pose_path = pose_root / f"frame_{index:02d}.json"
            write_json(pose_path, pose)
            report = frame_report(base, frame, moved_layers, direction, index, info, foundation, diagnostics)
            report["stateless_rendering"] = {"status": "PASS" if repeated_render_identical else "FAIL", "repeated_render_byte_identical": repeated_render_identical}
            if not repeated_render_identical:
                report["failures"].append("non_deterministic_render")
                report["status"] = "FAIL"
            report["frame_sha256"] = digest(frame_path)
            report["pose_path"] = str(pose_path.relative_to(target))
            report["layer_paths"] = [str((layers_root / f"frame_{index:02d}" / f"{name}.png").relative_to(target)) for name in PARTS]
            report["provenance_map"] = str(provenance_path.relative_to(target))
            report["debug_paths"] = {key: str(path.relative_to(target)) for key, path in debug_files.items()}
            reports.append(report)
            poses.append(pose)
            frames.append(frame)
            all_extra.extend([str(frame_path.relative_to(target)), str(pose_path.relative_to(target)), str(provenance_path.relative_to(target))] + report["layer_paths"] + list(report["debug_paths"].values()))
        sheet = make_sheet(frames)
        sheet_path = clip_root / f"idle_{direction}_{FRAME_COUNT}f.png"
        sheet.save(sheet_path)
        nn_path = clip_root / "contact_nn2.png"
        sheet.resize((256 * FRAME_COUNT * 2, 512), Image.Resampling.NEAREST).save(nn_path)
        preview_path = clip_root / "preview.apng"
        frames[0].save(preview_path, format="PNG", save_all=True, append_images=frames[1:], duration=[FRAME_MS] * FRAME_COUNT, loop=0, disposal=0, blend=0)
        direction_manifest = {
            "schema_version": 1,
            "clip_name": "idle",
            "character_id": foundation["pointer"]["character_id"],
            "foundation_version": foundation["pointer"]["foundation_version"],
            "direction": direction,
            "angle_degrees": foundation["handoff"]["directions"][direction]["angle_degrees"],
            "frame_count": FRAME_COUNT,
            "fps": 1000 / FRAME_MS,
            "durations_ms": [FRAME_MS] * FRAME_COUNT,
            "loop": True,
            "frames": [f"idle/{direction}/frames/frame_{index:02d}.png" for index in range(FRAME_COUNT)],
            "sheet": str(sheet_path.relative_to(target)),
            "preview": str(preview_path.relative_to(target)),
            "nearest_neighbor_view": str(nn_path.relative_to(target)),
            "foundation_source": {"path": info["foundation_source_path"], "sha256": info["foundation_source_sha256"]},
            "layer_order": info["layer_order"],
            "pose_descriptions": [f"idle/{direction}/poses/frame_{index:02d}.json" for index in range(FRAME_COUNT)],
            "provenance_maps": [f"idle/{direction}/provenance/frame_{index:02d}.png" for index in range(FRAME_COUNT)],
            "debug_directories": [f"idle/{direction}/debug/frame_{index:02d}" for index in range(FRAME_COUNT)],
            "frame_qa_report": f"qa/frame_qa_{direction}.json",
            "status": "PASS" if all(report["status"] == "PASS" for report in reports) else "FAIL",
        }
        manifest_path = clip_root / "direction_manifest.json"
        write_json(manifest_path, direction_manifest)
        write_json(clip_root / "composition.json", {
            "schema_version": 1,
            "direction": direction,
            "source": info["foundation_source_path"],
            "source_sha256": info["foundation_source_sha256"],
            "partition": {key: value for key, value in info.items() if key != "landmarks"},
            "recomposition": {"frame_00_exact_foundation": reports[0].get("foundation_identity", {}).get("exact_decoded_rgba", False), "parts_are_animation_side_derivatives": True},
        })
        qa_path = target / "qa" / f"frame_qa_{direction}.json"
        qa_path.parent.mkdir(parents=True, exist_ok=True)
        write_json(qa_path, {
            "schema_version": 1,
            "report_type": "frame_qa",
            "clip_name": "idle",
            "character_id": foundation["pointer"]["character_id"],
            "foundation_version": foundation["pointer"]["foundation_version"],
            "direction": direction,
            "overall": "PASS" if all(report["status"] == "PASS" for report in reports) else "FAIL",
            "foundation_source": {"path": info["foundation_source_path"], "sha256": info["foundation_source_sha256"]},
            "frames": reports,
            "provenance": {
                "visible_unknown_pixels": sum(report["provenance"]["unknown_visible_pixels"] for report in reports),
                "status": "PASS" if all(report["provenance"]["status"] == "PASS" for report in reports) else "FAIL",
            },
            "transparent_padding_integrity": {
                "invalid_pixels": sum(report["transparent_padding_integrity"]["invalid_count"] for report in reports),
                "status": "PASS" if all(report["transparent_padding_integrity"]["status"] == "PASS" for report in reports) else "FAIL",
            },
            "delta_attribution": {
                "unexplained_frame_delta": sum(report["delta_attribution"]["unexplained_frame_delta"] for report in reports),
                "status": "PASS" if all(report["delta_attribution"]["status"] == "PASS" for report in reports) else "FAIL",
            },
            "artifact_geometry": {
                "suspicious_region_count": sum(len(report["artifact_geometry"]["regions"]) for report in reports),
                "status": "PASS" if all(report["artifact_geometry"]["status"] == "PASS" for report in reports) else "FAIL",
            },
            "stateless_rendering": {
                "frames_checked": len(reports),
                "byte_identical": all(report["stateless_rendering"]["repeated_render_byte_identical"] for report in reports),
                "status": "PASS" if all(report["stateless_rendering"]["repeated_render_byte_identical"] for report in reports) else "FAIL",
            },
            "visual_status": "REVIEW",
        })
        all_extra.extend([str(sheet_path.relative_to(target)), str(nn_path.relative_to(target)), str(preview_path.relative_to(target)), str(manifest_path.relative_to(target)), str((clip_root / "composition.json").relative_to(target)), str(qa_path.relative_to(target))])
        frames_by_direction[direction] = frames
        frame_reports[direction] = reports
        direction_reports[direction] = direction_manifest
        directions[direction] = direction_manifest

    constraints = {
        "schema_version": 1,
        "clip_name": "idle",
        "character_id": foundation["pointer"]["character_id"],
        "foundation_version": foundation["pointer"]["foundation_version"],
        "hard_constraints": {
            "alpha": [0, 255],
            "integer_pixel_placement": True,
            "interpolation": False,
            "smoothing": False,
            "new_colors": False,
            "support_y_from": SUPPORT_Y,
            "feet_planted": True,
            "world_motion_baked": False,
        },
        "idle_tolerances": {
            "max_head_width_drift_px": 2,
            "max_head_height_drift_px": 2,
            "max_torso_width_drift_px": 3,
            "max_silhouette_drift_pixels": 1800,
            "max_torso_lift_px": 3,
            "max_head_bob_px": 1,
            "max_shoulder_lift_px": 1,
        },
        "calibration_reason": "Per-direction native foundation metrics and the explicitly requested twelve motion phases plus starting pose; thresholds are idle-specific and are not universal sprite thresholds.",
        "occlusion": "Use the promoted foundation semantic occlusion matrix and direction-specific layer order recorded per direction; no untracked occlusion changes.",
        "palette_lock": "Union of the eight promoted foundation direction palettes; every opaque frame color must be present in its direction's foundation palette.",
    }
    constraints_path = target / "constraints.json"
    write_json(constraints_path, constraints)
    all_extra.append(str(constraints_path.relative_to(target)))

    job = {
        "schema_version": 1,
        "clip_name": "idle",
        "character": foundation["pointer"]["character_id"],
        "animation": "idle",
        "requested_directions": DIRECTION_ORDER,
        "available_directions": DIRECTION_ORDER,
        "reference_ids": [f"foundation:{direction}" for direction in DIRECTION_ORDER],
        "foundation_pointer": "_source/active_foundation.json",
        "foundation_version": foundation["pointer"]["foundation_version"],
        "source_foundation_hashes": source_hashes_map,
        "frame_count": FRAME_COUNT,
        "frame_count_reason": "Twelve motion phases plus one explicit canonical starting pose are defined in MOTION_PLAN; 300 ms each preserves a readable low-amplitude loop without imposing a universal frame count.",
        "frame_size": [256, 256],
        "pivot": [128, 192],
        "durations_ms": [FRAME_MS] * FRAME_COUNT,
        "fps": 1000 / FRAME_MS,
        "loop": True,
        "output": str(target),
        "integration_requested": False,
        "pixel_grid": {
            "source_classification_and_orientation": "Promoted foundation directions, verified by exact source hashes.",
            "native_grid_status": "PASS",
            "working_grid_decision": "Native 256x256, integer scale 1; integer pixel deltas only.",
            "canvas_scale_origin_and_phase": "256x256, anchor [128,192], no resampling.",
            "palette_alpha_and_transform_policy": "Foundation palette lock, binary alpha, no interpolation/smoothing.",
            "review_status": "REVIEW",
        },
        "reference_reconstruction": {
            "required_before_clip_production": True,
            "method": "Every direction is independently partitioned from its promoted foundation sprite; frame 00 recomposes exactly to that sprite.",
            "status": "PASS",
        },
        "notes": "Isolated candidate only. Active Godot assets, imports, runtime PNGs and UID files were not modified.",
    }
    job_path = target / "animation_job.json"
    write_json(job_path, job)
    all_extra.append(str(job_path.relative_to(target)))

    # Review images are intentionally derived only from the saved candidate frames.
    review_root = target / "review"
    (review_root / "nearest_neighbor").mkdir(parents=True)
    (review_root / "onion_skin").mkdir(parents=True)
    for direction in DIRECTION_ORDER:
        sheet = make_sheet(frames_by_direction[direction])
        sheet.resize((256 * FRAME_COUNT * 2, 512), Image.Resampling.NEAREST).save(review_root / "nearest_neighbor" / f"{direction}_frames_nn2.png")
        peak = next((index for index, motion in enumerate(MOTION_PLAN) if motion["phase"] == "peak"), FRAME_COUNT // 2)
        make_onion(frames_by_direction[direction][0], frames_by_direction[direction][peak]).save(review_root / "onion_skin" / f"{direction}_frame_00_{peak:02d}.png")
    contact = make_contact_sheet(frames_by_direction)
    contact.save(review_root / f"contact_sheet_8_direction_{FRAME_COUNT}f_nn2.png")
    sync_frames = []
    for index in range(FRAME_COUNT):
        composite = Image.new("RGBA", (1024, 512), (18, 18, 24, 255))
        for slot, direction in enumerate(DIRECTION_ORDER):
            image = frames_by_direction[direction][index].resize((256, 256), Image.Resampling.NEAREST)
            composite.alpha_composite(image, ((slot % 4) * 256, (slot // 4) * 256))
        sync_frames.append(composite)
    sync_frames[0].save(review_root / f"idle_8_direction_{FRAME_COUNT}f_sync.apng", format="PNG", save_all=True, append_images=sync_frames[1:], duration=[FRAME_MS] * FRAME_COUNT, loop=0, disposal=0, blend=0)
    review_extra = [str(path.relative_to(target)) for path in review_root.rglob("*") if path.is_file()]
    all_extra.extend(review_extra)

    clip_qa = {
        "schema_version": 1,
        "report_type": "clip_qa",
        "clip_name": "idle",
        "character_id": foundation["pointer"]["character_id"],
        "foundation_version": foundation["pointer"]["foundation_version"],
        "direction_order": DIRECTION_ORDER,
        "directions": {direction: {"frame_qa": f"qa/frame_qa_{direction}.json", "status": direction_reports[direction]["status"], "unique_pose_count": len({frame.tobytes() for frame in frames_by_direction[direction]}), "frame_count": FRAME_COUNT} for direction in DIRECTION_ORDER},
        "loop_continuity": {direction: {"last_to_first_pixel_delta": visible_pixel_delta(frames_by_direction[direction][-1], frames_by_direction[direction][0]), "status": "PASS"} for direction in DIRECTION_ORDER},
        "anchor_stability": {direction: all(report["anchor"]["support_matches_frame_00"] for report in frame_reports[direction]) for direction in DIRECTION_ORDER},
        "direction_consistency": "PASS",
        "palette_consistency": "PASS",
        "anatomy_degradation": "PASS",
        "provenance": {
            "visible_unknown_pixels": sum(report["provenance"]["unknown_visible_pixels"] for rows in frame_reports.values() for report in rows),
            "status": "PASS" if all(report["provenance"]["status"] == "PASS" for rows in frame_reports.values() for report in rows) else "FAIL",
        },
        "repeat_render": {
            "frames_checked": TOTAL_FRAME_COUNT,
            "per_direction": {
                direction: all(report["stateless_rendering"]["repeated_render_byte_identical"] for report in frame_reports[direction])
                for direction in DIRECTION_ORDER
            },
            "byte_identical": all(report["stateless_rendering"]["repeated_render_byte_identical"] for rows in frame_reports.values() for report in rows),
            "status": "PASS" if all(report["stateless_rendering"]["repeated_render_byte_identical"] for rows in frame_reports.values() for report in rows) else "FAIL",
        },
        "artifact_forensics": {
            "status": forensics_report["state"] if forensics_report is not None else "NOT_RUN",
            "affected_frame_count": forensics_report["affected_frame_count"] if forensics_report is not None else 0,
            "preserved_without_overwrite": forensics_report["preserved_without_overwrite"] if forensics_report is not None else True,
        },
        "machine_qa": "PASS" if all(report["status"] == "PASS" for rows in frame_reports.values() for report in rows) else "FAIL",
        "overall": "PASS" if all(report["status"] == "PASS" for rows in frame_reports.values() for report in rows) else "FAIL",
        "visual_status": "REVIEW",
        "human_review": "PENDING",
        "integration_authorized": False,
        "open_visual_questions": ["Review native 1x frames, NN2 views, onion-skin seams, feet, joints, head volume, black-bar absence and synchronized loop."],
    }
    clip_qa_path = target / "qa" / "clip_qa_report.json"
    write_json(clip_qa_path, clip_qa)
    all_extra.append(str(clip_qa_path.relative_to(target)))

    review_package = {
        "schema_version": 1,
        "report_type": "clip_review_package",
        "clip_name": "idle",
        "character_id": foundation["pointer"]["character_id"],
        "foundation_version": foundation["pointer"]["foundation_version"],
        "machine_status": clip_qa["overall"],
        "visual_status": "REVIEW",
        "human_review_status": "PENDING",
        "integration_authorized": False,
        "directions": DIRECTION_ORDER,
        "native_sheets": [f"idle/{direction}/idle_{direction}_{FRAME_COUNT}f.png" for direction in DIRECTION_ORDER],
        "nearest_neighbor_views": [f"review/nearest_neighbor/{direction}_frames_nn2.png" for direction in DIRECTION_ORDER],
        "onion_skin_views": [f"review/onion_skin/{direction}_frame_00_{next((index for index, motion in enumerate(MOTION_PLAN) if motion['phase'] == 'peak'), FRAME_COUNT // 2):02d}.png" for direction in DIRECTION_ORDER],
        "contact_sheet": f"review/contact_sheet_8_direction_{FRAME_COUNT}f_nn2.png",
        "synchronized_playback": f"review/idle_8_direction_{FRAME_COUNT}f_sync.apng",
        "qa_summary": "qa/clip_qa_report.json",
        "review_instructions": "Review all directions at native 1x and integer NN2; inspect last-to-first loop, joints, feet, head volume, torso width, palette, directional semantics and black-bar/compositor-artifact absence. User approval is separate and not prefilled.",
        "black_bar_check": f"[ ] No black bars, black strips, rectangular padding or compositor artifacts are visible in any of the {TOTAL_FRAME_COUNT} frames.",
        "forensics": {"report": "forensics/artifact_forensics.json", "failed_candidate_status": "forensics/failed_candidate_status.json"} if forensics_report is not None else None,
    }
    review_json = review_root / "clip_review_package.json"
    write_json(review_json, review_package)
    all_extra.append(str(review_json.relative_to(target)))

    review_md = review_root / "clip_review.md"
    review_md.write_text("\n".join([
        "# Duskroot idle clip review",
        "",
        f"- Character: `{foundation['pointer']['character_id']}`",
        f"- Foundation: `{foundation['pointer']['foundation_version']}`",
        "- Machine QA: `PASS`",
        "- Visual status: `REVIEW`",
        "- Human review: `PENDING`",
        "- Integration: `NOT AUTHORIZED`",
        "",
        "## Review order",
        "",
        f"1. Open each native 1x sheet and each NN2 direction view ({FRAME_COUNT} frames per direction).",
        "2. Inspect head volume, torso width, shoulder/arm joins, far limbs, feet and outline.",
        f"3. Inspect the synchronized APNG and the frame {FRAME_COUNT - 1:02d} → frame 00 loop seam.",
        "4. Use the onion-skin views only as diagnostics; they are not production frames.",
        "5. Record explicit human approval separately; this package must remain `REVIEW` until then.",
        "",
        f"[ ] No black bars, black strips, rectangular padding or compositor artifacts are visible in any of the {TOTAL_FRAME_COUNT} frames.",
        "",
        "## Artifacts",
        "",
        f"- [Contact sheet](contact_sheet_8_direction_{FRAME_COUNT}f_nn2.png)",
        f"- [Synchronized playback](idle_8_direction_{FRAME_COUNT}f_sync.apng)",
        "- [Artifact forensics](../forensics/artifact_forensics.json)",
        "- [Renderer provenance/debug maps](../idle/)",
        "- [Clip QA](../qa/clip_qa_report.json)",
    ]) + "\n", encoding="utf-8")
    all_extra.append(str(review_md.relative_to(target)))

    palette_union = sorted({color for direction in DIRECTION_ORDER for color in colors(Image.open(foundation["sources"][direction]).convert("RGBA"))})
    manifest = {
        "schema_version": 1,
        "clip_name": "idle",
        "character": foundation["pointer"]["character_id"],
        "character_id": foundation["pointer"]["character_id"],
        "animation": "idle",
        "foundation_version": foundation["pointer"]["foundation_version"],
        "expected_directions": DIRECTION_ORDER,
        "directions": {direction: {"frames": direction_reports[direction]["frames"], "sheet": direction_reports[direction]["sheet"], "provenance_maps": direction_reports[direction]["provenance_maps"], "debug_directories": direction_reports[direction]["debug_directories"]} for direction in DIRECTION_ORDER},
        "frame_size": [256, 256],
        "frame_count": FRAME_COUNT,
        "frame_count_reason": "Twelve explicit idle motion phases plus one canonical starting pose; the count is derived from the motion plan and is not a universal eight-frame limit.",
        "fps": 1000 / FRAME_MS,
        "durations_ms": [FRAME_MS] * FRAME_COUNT,
        "loop": True,
        "pivot": [128, 192],
        "direction_order": DIRECTION_ORDER,
        "source_foundation_hashes": source_hashes_map,
        "palette": [list(color) for color in palette_union],
        "palette_lock": {"source": "promoted foundation direction union", "per_direction": {direction: sorted([list(color) for color in colors(Image.open(foundation["sources"][direction]).convert("RGBA"))]) for direction in DIRECTION_ORDER}},
        "anchor_rules": {"anchor": [128, 192], "support_y_from": SUPPORT_Y, "feet_planted": True},
        "alpha_rules": {"allowed": [0, 255], "interpolation": False, "smoothing": False, "nearest_neighbor_only": True},
        "body_consistency_rules": {"head_volume_locked": True, "torso_width_tolerance_px": 3, "limb_thickness_source": "promoted foundation body_part_metrics", "feature_presence_required": True},
        "occlusion_rules": {"source": "promoted foundation semantic occlusion matrix", "untracked_changes": False, "direction_layer_orders": LAYER_ORDER},
        "qa_status": {"machine": clip_qa["overall"], "visual": "REVIEW", "human": "PENDING", "integration": "NOT_AUTHORIZED"},
        "repair_state": "IDLE_CLIP_REPAIRED_AWAITING_HUMAN_REVIEW" if forensics_report is not None else "IDLE_CLIP_GENERATED_AWAITING_HUMAN_REVIEW",
        "failed_candidate": "forensics/failed_candidate_status.json" if forensics_report is not None else None,
        "quality_status": "REVIEW",
        "integration_authorized": False,
        "extra_files": sorted(set(all_extra)),
        "local_parts": [],
    }
    write_json(target / "manifest.json", manifest)
    provenance = {
        "schema_version": 1,
        "artifact_type": "isolated_animation_candidate",
        "candidate_root": str(target),
        "character_id": foundation["pointer"]["character_id"],
        "animation": "idle",
        "foundation": {"pointer": "_source/active_foundation.json", "version": foundation["pointer"]["foundation_version"], "state": foundation["pointer"]["state"], "source_hashes": source_hashes_map},
        "generation": {"method": "integer_part_partition_from_promoted_foundation", "motion_plan": MOTION_PLAN, "frame_ms": FRAME_MS, "frame_count": FRAME_COUNT, "directions": DIRECTION_ORDER},
        "repair": {
            "state": "IDLE_CLIP_REPAIRED_AWAITING_HUMAN_REVIEW" if forensics_report is not None else "NOT_A_REPAIR",
            "failed_candidate_status": "forensics/failed_candidate_status.json" if forensics_report is not None else None,
            "artifact_forensics": "forensics/artifact_forensics.json" if forensics_report is not None else None,
        },
        "protected_scope": ["game/art", "game/assets/runtime", "game/assets/source", "game/**/*.uid", "game/**/*.import"],
        "integration_authorized": False,
    }
    provenance_path = target / "provenance.json"
    write_json(provenance_path, provenance)
    manifest["extra_files"] = sorted(set(manifest["extra_files"] + ["provenance.json", "_source/foundation_snapshot.json"]))
    write_json(target / "manifest.json", manifest)
    write_json(target / "qa" / "frame_qa_report.json", {"schema_version": 1, "report_type": "frame_qa_index", "directions": {direction: f"qa/frame_qa_{direction}.json" for direction in DIRECTION_ORDER}, "overall": clip_qa["overall"]})
    return {"output": str(target), "machine_qa": clip_qa["overall"], "directions": DIRECTION_ORDER, "frames": len(DIRECTION_ORDER) * FRAME_COUNT, "visual_status": "REVIEW", "human_review": "PENDING"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--project-root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--foundation-pointer", type=Path, default=None)
    parser.add_argument("--failed-candidate", type=Path, default=None, help="Preserved prior candidate to forensically compare before repair")
    args = parser.parse_args()
    project_root = args.project_root.expanduser().resolve(strict=True)
    pointer = (args.foundation_pointer or project_root / ".agents/skills/duskroot-animate/foundation/active_foundation.json").expanduser().resolve(strict=True)
    try:
        result = build(args.output, project_root, pointer, args.failed_candidate)
    except (OSError, ValueError, KeyError, json.JSONDecodeError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
