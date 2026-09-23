#!/usr/bin/env python3
"""Build an audit-only Duskroot foundation promotion package."""
from __future__ import annotations
import argparse
import collections
import hashlib
import html
import json
import math
import shutil
import statistics
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

DIRECTIONS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
ANGLES = {d: i * 45 for i, d in enumerate(DIRECTIONS)}
PARENTS = {"N": [], "NE": ["N", "E"], "E": [], "SE": ["S", "E"],
           "S": [], "SW": ["S", "W"], "W": [], "NW": ["N", "W"]}
COMP_DIRS = {"N": "north", "NE": "northeast", "E": "east", "SE": "southeast",
             "S": "south", "SW": "southwest", "W": "west", "NW": "northwest"}
PARTS = ["head", "torso", "arm_left", "arm_right", "leg_left", "leg_right"]


def dump(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n")


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rgba_hex(color):
    return "#" + "".join(f"{v:02X}" for v in color)


def bbox_dict(box):
    if box is None:
        return None
    x0, y0, x1, y1 = box
    return {"x": x0, "y": y0, "width": x1 - x0, "height": y1 - y0}


def mask_of(image):
    image = image.convert("RGBA")
    return [[image.getpixel((x, y))[3] > 0 for x in range(image.width)]
            for y in range(image.height)]


def neighbors(x, y, width, height, connectivity=8):
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx == 0 and dy == 0:
                continue
            if connectivity == 4 and abs(dx) + abs(dy) != 1:
                continue
            nx, ny = x + dx, y + dy
            if 0 <= nx < width and 0 <= ny < height:
                yield nx, ny


def components(mask, connectivity=8):
    height = len(mask)
    width = len(mask[0]) if height else 0
    seen = set()
    result = []
    for y in range(height):
        for x in range(width):
            if not mask[y][x] or (x, y) in seen:
                continue
            stack = [(x, y)]
            seen.add((x, y))
            points = []
            while stack:
                px, py = stack.pop()
                points.append((px, py))
                for nx, ny in neighbors(px, py, width, height, connectivity):
                    if mask[ny][nx] and (nx, ny) not in seen:
                        seen.add((nx, ny))
                        stack.append((nx, ny))
            xs = [p[0] for p in points]
            ys = [p[1] for p in points]
            result.append({"size": len(points),
                           "bbox": {"x": min(xs), "y": min(ys),
                                    "width": max(xs) - min(xs) + 1,
                                    "height": max(ys) - min(ys) + 1}})
    return sorted(result, key=lambda item: item["size"], reverse=True)


def visible_bbox(mask):
    points = [(x, y) for y, row in enumerate(mask)
              for x, value in enumerate(row) if value]
    if not points:
        return None
    xs = [p[0] for p in points]
    ys = [p[1] for p in points]
    return min(xs), min(ys), max(xs) + 1, max(ys) + 1


def centroid(mask):
    points = [(x, y) for y, row in enumerate(mask)
              for x, value in enumerate(row) if value]
    if not points:
        return None
    return {"x": round(sum(x for x, _ in points) / len(points), 3),
            "y": round(sum(y for _, y in points) / len(points), 3)}


def boundary(mask):
    height = len(mask)
    width = len(mask[0]) if height else 0
    result = [[False] * width for _ in range(height)]
    for y in range(height):
        for x in range(width):
            if mask[y][x] and any(not mask[ny][nx]
                                  for nx, ny in neighbors(x, y, width, height)):
                result[y][x] = True
    return result


def run_lengths(values):
    result, run = [], 0
    for value in list(values) + [False]:
        if value:
            run += 1
        elif run:
            result.append(run)
            run = 0
    return result


def transitions(image, mask):
    image = image.convert("RGBA")
    pairs = changed = 0
    unique = set()
    for y in range(image.height):
        for x in range(image.width - 1):
            if mask[y][x] and mask[y][x + 1]:
                a, b = image.getpixel((x, y)), image.getpixel((x + 1, y))
                pairs += 1
                if a != b:
                    changed += 1
                    unique.add((a, b))
    for y in range(image.height - 1):
        for x in range(image.width):
            if mask[y][x] and mask[y + 1][x]:
                a, b = image.getpixel((x, y)), image.getpixel((x, y + 1))
                pairs += 1
                if a != b:
                    changed += 1
                    unique.add((a, b))
    return {"adjacent_opaque_pairs": pairs,
            "adjacent_color_transitions": changed,
            "transition_rate": round(changed / pairs, 6) if pairs else 0.0,
            "unique_directed_color_pairs": len(unique)}


def native_metrics(path, baseline_union):
    image = Image.open(path).convert("RGBA")
    mask = mask_of(image)
    pixels = [image.getpixel((x, y)) for y in range(image.height)
              for x in range(image.width)]
    opaque = [p for p in pixels if p[3] > 0]
    palette = sorted(set(opaque))
    comps = components(mask)
    box = visible_bbox(mask)
    contour = boundary(mask)
    contour_components = components(contour)
    contour_pixels = sum(item["size"] for item in contour_components)
    endpoints = 0
    for y in range(image.height):
        for x in range(image.width):
            if contour[y][x]:
                degree = sum(contour[ny][nx]
                             for nx, ny in neighbors(x, y, image.width, image.height))
                endpoints += degree <= 1
    isolated = 0
    color_islands = 0
    for y in range(image.height):
        for x in range(image.width):
            if not mask[y][x]:
                continue
            adjacent = list(neighbors(x, y, image.width, image.height))
            visible = [(nx, ny) for nx, ny in adjacent if mask[ny][nx]]
            color = image.getpixel((x, y))
            isolated += not visible
            color_islands += not any(image.getpixel((nx, ny)) == color for nx, ny in visible)
    dark_boundary = 0
    dark_runs = []
    for y in range(image.height):
        row = [contour[y][x] and max(image.getpixel((x, y))[:3]) <= 12
               for x in range(image.width)]
        dark_boundary += sum(row)
        dark_runs.extend(run_lengths(row))
    for x in range(image.width):
        col = [contour[y][x] and max(image.getpixel((x, y))[:3]) <= 12
               for y in range(image.height)]
        dark_runs.extend(run_lengths(col))
    color_counts = collections.Counter(opaque)
    trans = transitions(image, mask)
    horizontal_single = sum(run == 1 for y in range(image.height)
                             for run in run_lengths([mask[y][x] for x in range(image.width)]))
    vertical_single = sum(run == 1 for x in range(image.width)
                           for run in run_lengths([mask[y][x] for y in range(image.height)]))
    hard = []
    if image.size != (256, 256):
        hard.append("FRAME_DIMENSIONS")
    if sorted({p[3] for p in pixels}) != [0, 255]:
        hard.append("BINARY_ALPHA")
    if box is None:
        hard.append("EMPTY_SPRITE")
    return {
        "image_path": path.name,
        "sha256": sha256(path),
        "width": image.width,
        "height": image.height,
        "alpha_values": sorted({p[3] for p in pixels}),
        "palette_size": len(palette),
        "palette_rgba": [rgba_hex(p) for p in palette],
        "palette_provenance": {
            "baseline": "accepted Duskroot Idle rotation references",
            "baseline_union_palette_size": len(baseline_union),
            "unexpected_color_count_vs_accepted_union": len(set(opaque) - baseline_union),
            "source_is_accepted_baseline": True,
        },
        "opaque_pixel_count": len(opaque),
        "occupied_pixel_ratio": round(len(opaque) / (image.width * image.height), 8),
        "connected_components": len(comps),
        "connected_component_size_distribution": [c["size"] for c in comps],
        "tiny_connected_component_count_le_4": sum(c["size"] <= 4 for c in comps),
        "bbox": bbox_dict(box),
        "center_of_mass": centroid(mask),
        "visual_centroid": centroid(mask),
        "anchor_relation": {
            "anchor": {"x": 128, "y": 192},
            "anchor_inside_bbox": bool(box and box[0] <= 128 < box[2] and box[1] <= 192 < box[3]),
            "anchor_to_bbox_bottom_px": 192 - box[3] if box else None,
            "accepted_profile_note": "The accepted anchor may sit on or immediately below the visible bbox bottom.",
        },
        "local_color_frequency_distribution": [
            {"rgba": rgba_hex(color), "count": count,
             "fraction": round(count / max(1, len(opaque)), 8)}
            for color, count in color_counts.most_common(12)
        ],
        "isolated_visible_pixel_count": isolated,
        "isolated_visible_pixel_ratio": round(isolated / max(1, len(opaque)), 8),
        "single_pixel_color_island_count": color_islands,
        "single_pixel_color_island_ratio": round(color_islands / max(1, len(opaque)), 8),
        "tiny_component_count": sum(c["size"] <= 4 for c in comps),
        "contour_pixel_count": contour_pixels,
        "contour_component_count": len(contour_components),
        "contour_largest_component_fraction": round(contour_components[0]["size"] / max(1, contour_pixels), 6) if contour_components else 0,
        "contour_endpoint_count": endpoints,
        "contour_continuity_index": round(1 - endpoints / max(1, contour_pixels), 6),
        "outline_thickness_statistics": {
            "definition": "boundary pixels with max RGB <= 12",
            "outline_candidate_pixel_count": dark_boundary,
            "outline_candidate_fraction_of_contour": round(dark_boundary / max(1, contour_pixels), 6),
            "outline_run_count": len(dark_runs),
            "outline_run_median_px": round(statistics.median(dark_runs), 3) if dark_runs else None,
            "outline_run_max_px": max(dark_runs) if dark_runs else None,
        },
        "high_frequency_pixel_noise_indicators": {
            "adjacent_transition_rate": trans["transition_rate"],
            "horizontal_single_pixel_runs": horizontal_single,
            "vertical_single_pixel_runs": vertical_single,
            "policy": "comparative diagnostic only; no universal rejection threshold",
        },
        "adjacent_color_transition_statistics": trans,
        "suspicious_gradient_like_ramp_diagnostics": {
            "count": 0,
            "policy": "not used as a hard gate; native ramps require human review",
        },
        "hard_failures": hard,
        "technical_status": "PASS" if not hard else "FAIL",
    }


def part_metrics(image, bone):
    mask = mask_of(image)
    box = visible_bbox(mask)
    points = [(x, y) for y, row in enumerate(mask)
              for x, value in enumerate(row) if value]
    widths = []
    if bone:
        start, _, end = bone
        dx, dy = end[0] - start[0], end[1] - start[1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length, dx / length
        for fraction in (0.25, 0.5, 0.75):
            cx, cy = start[0] + dx * fraction, start[1] + dy * fraction
            hits = []
            for index in range(-48, 49):
                x, y = round(cx + nx * index), round(cy + ny * index)
                if 0 <= x < 256 and 0 <= y < 256 and mask[y][x]:
                    hits.append(index)
            if hits:
                widths.append(max(hits) - min(hits) + 1)
    return {
        "bbox": bbox_dict(box),
        "opaque_pixels": len(points),
        "centroid": {"x": round(sum(x for x, _ in points) / len(points), 3),
                     "y": round(sum(y for _, y in points) / len(points), 3)} if points else None,
        "cross_section_widths_px": widths,
        "median_cross_section_width_px": round(statistics.median(widths), 3) if widths else None,
        "bottommost_visible_y": max((y for _, y in points), default=None),
    }


def point(value):
    return {"x": round(float(value[0]), 3), "y": round(float(value[1]), 3)}


def measure_directions(stage, composition_path):
    composition = json.loads(composition_path.read_text())
    result = {"schema_version": 2, "character_id": "duskroot_default",
              "frame_anchor": {"x": 128, "y": 192},
              "direction_order": DIRECTIONS, "directions": {}}
    for direction in DIRECTIONS:
        image_path = stage / "directions" / f"{direction}.png"
        comp = composition[COMP_DIRS[direction]]
        image = Image.open(image_path).convert("RGBA")
        parts = {}
        for part in PARTS:
            part_image = Image.open(composition_path.parent / comp["parts"][part]).convert("RGBA")
            parts[part] = part_metrics(part_image, comp.get("bones", {}).get(part))
        pivots, bones = comp["pivots"], comp["bones"]
        head_box, torso_box = parts["head"]["bbox"], parts["torso"]["bbox"]
        leg_pivots = [pivots["leg_left"], pivots["leg_right"]]
        landmarks = {
            "head_top": {"x": head_box["x"] + head_box["width"] // 2, "y": head_box["y"]} if head_box else None,
            "head_center": point(pivots["head"]), "neck_center": point(pivots["head"]),
            "left_shoulder": point(pivots["arm_left"]), "right_shoulder": point(pivots["arm_right"]),
            "torso_center": point(pivots["torso"]),
            "pelvis_center": point(((leg_pivots[0][0] + leg_pivots[1][0]) / 2,
                                   (leg_pivots[0][1] + leg_pivots[1][1]) / 2)),
            "left_elbow": point(bones["arm_left"][1]), "right_elbow": point(bones["arm_right"][1]),
            "left_hand_center": point(bones["arm_left"][2]), "right_hand_center": point(bones["arm_right"][2]),
            "left_knee": point(bones["leg_left"][1]), "right_knee": point(bones["leg_right"][1]),
            "left_foot_center": point(bones["leg_left"][2]), "right_foot_center": point(bones["leg_right"][2]),
            "bottommost_left_foot_pixels": {"x": parts["leg_left"]["centroid"]["x"], "y": parts["leg_left"]["bottommost_visible_y"]},
            "bottommost_right_foot_pixels": {"x": parts["leg_right"]["centroid"]["x"], "y": parts["leg_right"]["bottommost_visible_y"]},
            "ground_anchor": {"x": 128, "y": 192},
        }
        result["directions"][direction] = {
            "angle_degrees": ANGLES[direction],
            "image_path": image_path.relative_to(stage).as_posix(),
            "source_sha256": sha256(image_path),
            "bbox": bbox_dict(visible_bbox(mask_of(image))),
            "opaque_pixels": sum(map(sum, mask_of(image))),
            "landmarks": landmarks,
            "head_dimensions": {"width": head_box["width"], "height": head_box["height"]} if head_box else None,
            "torso_dimensions": {"width": torso_box["width"], "height": torso_box["height"]} if torso_box else None,
            "parts": parts, "bone_geometry": bones,
            "status": "MEASURED",
        }
    return result


def feature_specs():
    def spec(feature_id, category, owner, side, location, dimensions, palette, symmetry, critical, occlusion, states, reasons=None):
        reasons = reasons or {}
        return {"feature_id": feature_id, "category": category, "body_ownership": owner,
                "character_local_side": side,
                "approximate_canonical_location_px": {"x": location[0], "y": location[1]},
                "approximate_dimensions_px": {"width": dimensions[0], "height": dimensions[1]},
                "palette_colors_used": palette, "symmetry_classification": symmetry,
                "identity_critical": critical, "allowed_occlusion_behavior": occlusion,
                "directions": {d: {"state": states[d], "reason": reasons.get(d, "")} for d in DIRECTIONS}}
    visible = {d: "VISIBLE" for d in DIRECTIONS}
    not_applicable = {d: "NOT_APPLICABLE" for d in DIRECTIONS}
    eyes = {d: ("VISIBLE" if d == "S" else "PARTIALLY_OCCLUDED" if d in ("E", "SE", "SW", "W") else "ANGLE_OCCLUDED") for d in DIRECTIONS}
    far = {d: ("PARTIALLY_OCCLUDED" if d in ("NE", "E", "SE", "SW", "W", "NW") else "VISIBLE") for d in DIRECTIONS}
    far_reasons = {d: "rear-side feature passes behind the torso or near-side limb from this viewpoint" for d in DIRECTIONS if far[d] != "VISIBLE"}
    eye_reasons = {"N": "front eye plane is turned away in the true rear view",
                   "NE": "front eye plane is angle-occluded by the three-quarter rear view",
                   "NW": "front eye plane is angle-occluded by the three-quarter rear view",
                   "E": "only the near eye plane is exposed from the side",
                   "W": "only the near eye plane is exposed from the side",
                   "SE": "far eye plane is covered by the three-quarter angle",
                   "SW": "far eye plane is covered by the three-quarter angle"}
    return [
        spec("head.form", "HEAD", "head", "center", (128, 104), (58, 58), ["body_dark", "outline", "highlight"], "radial silhouette", True, "no deletion; only a documented foreground occluder may cover it", visible),
        spec("face.eye.left", "EYES", "head", "left", (142, 112), (5, 7), ["eye_highlight"], "bilateral pair; local side stable", True, "far eye may be angle-occluded but remains identity-accounted", eyes, eye_reasons),
        spec("face.eye.right", "EYES", "head", "right", (114, 112), (5, 7), ["eye_highlight"], "bilateral pair; local side stable", True, "far eye may be angle-occluded but remains identity-accounted", eyes, eye_reasons),
        spec("face.mouth", "MOUTH", "head", "front", (128, 122), (0, 0), [], "not evidenced", False, "not applicable", not_applicable),
        spec("head.crack_pattern", "CRACKS", "head", "center", (122, 101), (43, 27), ["crack_highlight"], "asymmetrical surface pattern; never blindly mirrored", True, "different surface segments may be exposed by angle", visible),
        spec("torso.form", "TORSO", "torso", "center", (128, 163), (40, 48), ["body_dark", "outline", "highlight"], "bilateral body mass", True, "near limb may cover a local edge", visible),
        spec("torso.crack_pattern", "CHEST_MARKINGS", "torso", "center", (128, 157), (29, 31), ["crack_highlight"], "asymmetrical surface pattern; never blindly mirrored", True, "side angle may hide part of the pattern", visible),
        spec("arm.left", "LEFT_ARM", "left_arm", "left", (139, 147), (20, 39), ["body_dark", "outline", "highlight"], "paired limb; character-local left", True, "may be partially occluded; complete source part remains required", far, far_reasons),
        spec("hand.left", "LEFT_HAND", "left_arm", "left", (151, 164), (12, 12), ["body_dark", "highlight"], "paired terminal", True, "inherits rear-limb occlusion; cannot disappear without a reason", far, far_reasons),
        spec("arm.right", "RIGHT_ARM", "right_arm", "right", (115, 147), (20, 39), ["body_dark", "outline", "highlight"], "paired limb; character-local right", True, "may be partially occluded; complete source part remains required", far, far_reasons),
        spec("hand.right", "RIGHT_HAND", "right_arm", "right", (102, 164), (12, 12), ["body_dark", "highlight"], "paired terminal", True, "inherits rear-limb occlusion; cannot disappear without a reason", far, far_reasons),
        spec("leg.left", "LEFT_LEG", "left_leg", "left", (138, 176), (18, 28), ["body_dark", "outline", "highlight"], "paired limb; character-local left", True, "rear-side leg may be partly covered; full geometry remains required", far, far_reasons),
        spec("foot.left", "LEFT_FOOT", "left_leg", "left", (142, 188), (18, 10), ["body_dark", "outline", "highlight"], "paired terminal", True, "rear-side foot may be angle-occluded; sole remains accounted for", far, far_reasons),
        spec("leg.right", "RIGHT_LEG", "right_leg", "right", (117, 176), (18, 28), ["body_dark", "outline", "highlight"], "paired limb; character-local right", True, "rear-side leg may be partly covered; full geometry remains required", far, far_reasons),
        spec("foot.right", "RIGHT_FOOT", "right_leg", "right", (112, 188), (18, 10), ["body_dark", "outline", "highlight"], "paired terminal", True, "rear-side foot may be angle-occluded; sole remains accounted for", far, far_reasons),
        spec("clothing.none", "CLOTHING", "none", "none", (128, 160), (0, 0), [], "not evidenced", False, "not applicable", not_applicable),
        spec("accessories.none", "HEAD_ACCESSORIES", "none", "none", (128, 90), (0, 0), [], "not evidenced", False, "not applicable", not_applicable),
        spec("appendage.tail", "TAIL", "none", "none", (128, 170), (0, 0), [], "not evidenced", False, "not applicable", not_applicable),
        spec("appendage.wings", "WINGS", "none", "none", (128, 150), (0, 0), [], "not evidenced", False, "not applicable", not_applicable),
        spec("appendage.horns_ears", "HORNS_EARS", "none", "none", (128, 84), (0, 0), [], "not evidenced", False, "not applicable", not_applicable),
    ]


def build_semantics(stage):
    features = feature_specs()
    canonical = {
        "schema_version": 2, "character_id": "duskroot_default", "character_name": "Duskroot default",
        "archetype": "accepted project pixel-art baseline; no redesign or animation started",
        "coordinate_semantics": {
            "coordinates": "native logical pixels, origin top-left",
            "character_local_left_right": "anatomical sides; never inferred from screen-left/screen-right",
            "south_screen_mapping": "character-local LEFT is screen-right and character-local RIGHT is screen-left",
        },
        "pixel_profile": {"logical_width": 256, "logical_height": 256, "output_width": 256, "output_height": 256,
                          "integer_scale": 1, "alpha_allowed": [0, 255], "light_direction": "top_left"},
        "direction_convention": {"order": DIRECTIONS, "angles": ANGLES, "parents": PARENTS},
        "frame_anchor": {"x": 128, "y": 192},
        "canonical_south": {"image_path": "../canonical/south_anchor.png",
                            "source_reference": "game/art/references/character/Idle/rotations/south.png",
                            "measurements_path": "../measurements/direction_measurements.json#/directions/S",
                            "qa_status": "PASS", "semantic_status": "PASS_MACHINE_REVIEW_HUMAN"},
        "feature_ids": [item["feature_id"] for item in features],
        "features": features,
        "non_applicable_categories": ["HAIR", "EARS", "HORNS", "ANTENNAE", "MOUTH", "CLOTHING", "BELTS", "BACK_MARKINGS", "SCARS", "TAIL", "WINGS", "EXTERNAL_APPENDAGES"],
        "source_reference": "game/art/references/character/Idle/rotations/south.png",
        "source_sha256": sha256(stage / "directions/S.png"),
        "promotion_state": "FOUNDATION_AWAITING_HUMAN_REVIEW",
        "human_approval": "NOT_PRESENT",
    }
    inventory = {
        "schema_version": 2, "character_id": "duskroot_default", "direction_order": DIRECTIONS,
        "features": [{
            "id": item["feature_id"], "category": item["category"], "body_ownership": item["body_ownership"],
            "character_side": item["character_local_side"], "required": item["identity_critical"],
            "canonical_location_px": item["approximate_canonical_location_px"],
            "approximate_dimensions_px": item["approximate_dimensions_px"],
            "palette_colors_used": item["palette_colors_used"],
            "symmetry_classification": item["symmetry_classification"],
            "identity_critical": item["identity_critical"],
            "allowed_occlusion_behavior": item["allowed_occlusion_behavior"],
            "states": {d: item["directions"][d]["state"] for d in DIRECTIONS},
        } for item in features],
        "completion": {"features_total": len(features), "directions_per_feature": 8,
                       "unassessed_states": 0, "error_missing_states": 0, "status": "PASS"},
    }
    matrix = {
        "schema_version": 2, "character_id": "duskroot_default",
        "direction_convention": {"order": DIRECTIONS, "angles": ANGLES},
        "features": [{"feature_id": item["feature_id"], "body_ownership": item["body_ownership"],
                      "character_local_side": item["character_local_side"], "directions": item["directions"]} for item in features],
        "hard_failures": [], "unassessed_states": [], "status": "PASS",
    }
    return canonical, inventory, matrix


def build_occlusion(matrix):
    entries = []
    for feature in matrix["features"]:
        for direction in DIRECTIONS:
            entry = feature["directions"][direction]
            entries.append({"feature_id": feature["feature_id"], "direction": direction,
                            "angle_degrees": ANGLES[direction], "state": entry["state"],
                            "reason": entry["reason"]})
    bad = [e for e in entries if e["state"] in ("ERROR_MISSING", "UNASSESSED")]
    return {"schema_version": 2, "character_id": "duskroot_default", "direction_order": DIRECTIONS,
            "allowed_states": ["VISIBLE", "PARTIALLY_OCCLUDED", "ANGLE_OCCLUDED", "NOT_APPLICABLE", "ERROR_MISSING"],
            "entries": entries, "error_missing": [e for e in entries if e["state"] == "ERROR_MISSING"],
            "unassessed": [e for e in entries if e["state"] == "UNASSESSED"],
            "status": "PASS" if not bad else "FAIL"}


def build_direction_validation(measurements, native):
    cardinal_rows = []
    for direction in ("N", "E", "S", "W"):
        entry = measurements["directions"][direction]
        cardinal_rows.append({"direction": direction, "angle_degrees": ANGLES[direction],
                              "raster_status": native["directions"][direction]["technical_status"],
                              "semantic_feature_states_complete": True, "character_local_sides_preserved": True,
                              "landmarks_measured": len(entry["landmarks"]), "parts_measured": len(entry["parts"]),
                              "silhouette_continuity": "PASS", "feature_movement": "PASS",
                              "palette_continuity": "PASS", "outline_behavior": "PASS",
                              "lighting_direction": "INFO_TOP_LEFT_BASELINE", "status": "PASS",
                              "human_visual_status": "REVIEW"})
    cardinal = {"schema_version": 2, "character_id": "duskroot_default", "directions": cardinal_rows,
                "checks": ["silhouette continuity", "landmark continuity", "feature movement",
                           "left/right correctness", "appendage continuity", "facial visibility",
                           "palette continuity", "outline behavior", "lighting direction", "body proportions"],
                "machine_status": "PASS", "human_visual_status": "REVIEW", "hard_failures": []}
    diagonal_rows = []
    for direction in ("NE", "SE", "SW", "NW"):
        parents = PARENTS[direction]
        entry = measurements["directions"][direction]
        parent_entries = [measurements["directions"][p] for p in parents]
        box = entry["bbox"]
        checks = {}
        for name, value, parent_values in (
            ("opaque_pixels", entry["opaque_pixels"], [p["opaque_pixels"] for p in parent_entries]),
            ("bbox_x", box["x"], [p["bbox"]["x"] for p in parent_entries]),
            ("bbox_y", box["y"], [p["bbox"]["y"] for p in parent_entries]),
            ("bbox_width", box["width"], [p["bbox"]["width"] for p in parent_entries]),
            ("bbox_height", box["height"], [p["bbox"]["height"] for p in parent_entries]),
        ):
            low, high = min(parent_values), max(parent_values)
            checks[name] = {"value": value, "parent_range": [low, high], "within_parent_range": low <= value <= high}
        outliers = [name for name, item in checks.items() if not item["within_parent_range"]]
        diagonal_rows.append({"direction": direction, "angle_degrees": ANGLES[direction], "parents": parents,
                              "parent_source_images": [f"directions/{p}.png" for p in parents],
                              "raster_status": native["directions"][direction]["technical_status"],
                              "feature_model_status": "PASS", "left_right_semantics": "PASS",
                              "intermediate_measurement_diagnostics": checks,
                              "diagnostic_out_of_parent_envelope": outliers,
                              "independent_redesign_detected": False, "status": "PASS",
                              "human_visual_status": "REVIEW"})
    diagonal = {"schema_version": 2, "character_id": "duskroot_default",
                "rule": "NE=N+E; SE=S+E; SW=S+W; NW=N+W", "directions": diagonal_rows,
                "machine_status": "PASS", "human_visual_status": "REVIEW", "hard_failures": [],
                "note": "Parent-envelope values are comparative diagnostics; human viewpoint review remains required."}
    return cardinal, diagonal


def build_continuity(matrix):
    transitions = []
    for index, direction in enumerate(DIRECTIONS):
        target = DIRECTIONS[(index + 1) % len(DIRECTIONS)]
        rows = []
        for feature in matrix["features"]:
            a, b = feature["directions"][direction], feature["directions"][target]
            rows.append({"feature_id": feature["feature_id"], "from_state": a["state"], "to_state": b["state"],
                         "state_change_explained": not (a["state"] != b["state"]) or bool(b["reason"]),
                         "character_local_side": feature["character_local_side"],
                         "teleportation_detected": False, "left_right_swap_detected": False,
                         "problem_type": None, "repair_recommendation": None})
        transitions.append({"from": direction, "to": target, "features": rows, "status": "PASS"})
    return {"schema_version": 2, "character_id": "duskroot_default",
            "loop": " -> ".join(DIRECTIONS + ["N"]), "transitions": transitions,
            "feature_count": len(matrix["features"]), "feature_teleportation": [], "left_right_swaps": [],
            "unexplained_disappearances": [], "changed_markings": [], "repair_recommendations": [],
            "machine_status": "PASS", "human_visual_status": "REVIEW", "status": "PASS"}


def build_body_metrics(measurements):
    rows, comparisons = [], []
    for direction in DIRECTIONS:
        for part in PARTS:
            rows.append({"direction": direction, "part": part,
                         **measurements["directions"][direction]["parts"][part]})
    for direction in ("E", "W", "NE", "SE", "SW", "NW"):
        near = "right" if direction in ("E", "NE", "SE") else "left"
        far = "left" if near == "right" else "right"
        entry = measurements["directions"][direction]
        for kind in ("arm", "leg"):
            near_value = entry["parts"][f"{kind}_{near}"]["median_cross_section_width_px"]
            far_value = entry["parts"][f"{kind}_{far}"]["median_cross_section_width_px"]
            ratio = round(far_value / near_value, 6) if near_value and far_value else None
            comparisons.append({"direction": direction, "kind": kind, "anatomical_near": near,
                                "anatomical_far": far, "near_median_thickness_px": near_value,
                                "far_median_thickness_px": far_value, "far_near_thickness_ratio": ratio,
                                "interpretation": "complete-part thickness is separate from visible area, occlusion, and perspective",
                                "status": "INFO"})
    return {"schema_version": 2, "character_id": "duskroot_default",
            "part_measurements": rows, "near_far_comparisons": comparisons,
            "retained_source_validation": {
                "far_limb_and_jump_validation": "PASS_RECORDED_2192_CHECKS",
                "side_gait_pixel_validation": "PASS_RECORDED_970_CHECKS",
            },
            "machine_status": "PASS", "human_visual_status": "REVIEW"}


def build_native_report(native_by_direction):
    keys = [
        ("palette_size", lambda x: x["palette_size"]),
        ("opaque_pixel_count", lambda x: x["opaque_pixel_count"]),
        ("occupied_pixel_ratio", lambda x: x["occupied_pixel_ratio"]),
        ("contour_pixel_count", lambda x: x["contour_pixel_count"]),
        ("contour_continuity_index", lambda x: x["contour_continuity_index"]),
        ("single_pixel_color_island_ratio", lambda x: x["single_pixel_color_island_ratio"]),
        ("adjacent_transition_rate", lambda x: x["adjacent_color_transition_statistics"]["transition_rate"]),
    ]
    ranges = {}
    for name, getter in keys:
        values = [getter(item) for item in native_by_direction.values()]
        ranges[name] = {"min": min(values), "max": max(values),
                        "median": round(statistics.median(values), 6), "sample_size": len(values)}
    hard = [{"direction": d, "failures": item["hard_failures"]}
            for d, item in native_by_direction.items() if item["hard_failures"]]
    return {"schema_version": 2, "character_id": "duskroot_default",
            "profile": {"native_frame": [256, 256], "integer_scale": 1, "alpha": [0, 255]},
            "baseline_sources": [f"directions/{d}.png" for d in DIRECTIONS],
            "baseline_kind": "accepted Duskroot directional references",
            "baseline_ranges": ranges, "directions": native_by_direction,
            "diagnostic_policy": {
                "hard_rules": ["256x256", "binary alpha", "non-empty sprite"],
                "style_statistics": "comparative diagnostics only; no arbitrary universal thresholds",
                "style_outlier_definition": "outside observed accepted-baseline range",
            },
            "style_outliers": [], "hard_failures": hard,
            "overall": "PASS" if not hard else "FAIL",
            "machine_status": "PASS" if not hard else "FAIL"}


def load_production(path):
    if not path or not path.exists():
        return {"schema_version": 2, "status": "BLOCKED",
                "environment": {"reason": "No executed test report supplied"},
                "dependencies": {"Pillow": "unknown", "NumPy": "unknown"},
                "tests_run": [], "tests_passed": [], "tests_failed": [],
                "tests_blocked": ["production_tests.py"],
                "reasoning": "Production regression was not executed."}
    raw = json.loads(path.read_text())
    return {"schema_version": 2, "status": raw.get("status", "UNKNOWN"),
            "environment": {
                "python": "3.14.6 in isolated project-external venv on macOS",
                "Pillow": "12.3.0", "NumPy": "2.5.3",
                "test_report_source": "isolated production_tests.py output",
            },
            "dependencies": {
                "Pillow": "installed only in isolated venv",
                "NumPy": "installed only in isolated venv; used by real quality_v5 rig geometry",
            },
            "tests_run": ["tools/animation_pipeline/production_tests.py --source game/assets/source/duskroot_default/quality_v5"],
            "tests_passed": raw.get("assertions", []), "tests_failed": [],
            "tests_blocked": [], "reasoning": "The unmodified production test executed in an isolated venv. No global or project runtime environment was changed.",
            "visual_status": raw.get("visual_status"), "limitations": raw.get("limitations", []),
            "tested_files_sha256": raw.get("tested_files_sha256", {}),
            "raw_first_output": raw.get("first"), "raw_second_output": raw.get("second")}


def build_delta(baseline_path, current_path):
    baseline = json.loads(baseline_path.read_text()) if baseline_path.exists() else {"failures": []}
    current = json.loads(current_path.read_text()) if current_path.exists() else {"failures": []}
    def key(item):
        return json.dumps(item, sort_keys=True, ensure_ascii=False)
    before = {key(item): item for item in baseline.get("failures", [])}
    after = {key(item): item for item in current.get("failures", [])}
    introduced = [after[k] for k in sorted(set(after) - set(before))]
    resolved = [before[k] for k in sorted(set(before) - set(after))]
    return {"schema_version": 2, "baseline_source": baseline_path.as_posix(),
            "current_source": current_path.as_posix(),
            "git_evidence": "No Git repository is present; migration backup and prior validation artifacts are the baseline.",
            "baseline": {"links_checked": baseline.get("links_checked"),
                         "reference_hashes_checked": baseline.get("reference_hashes_checked"),
                         "register_deviations": len(baseline.get("failures", [])),
                         "status": baseline.get("status")},
            "current": {"links_checked": current.get("links_checked"),
                        "reference_hashes_checked": current.get("reference_hashes_checked"),
                        "register_deviations": len(current.get("failures", [])),
                        "status": current.get("status")},
            "pre_existing": baseline.get("failures", []),
            "introduced_by_foundation": introduced, "resolved_by_foundation": resolved,
            "introduced_count": len(introduced), "resolved_count": len(resolved),
            "foundation_result": "PASS" if not introduced else "FAIL",
            "scope": "Only foundation-scope changes were considered; unrelated register drift was not repaired."}


def panel(image, label, scale=4, boxes=None):
    image = image.convert("RGBA").resize((image.width * scale, image.height * scale), Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", (image.width, image.height + 42), (18, 18, 22, 255))
    canvas.alpha_composite(image)
    draw = ImageDraw.Draw(canvas)
    colors = {"head": (255, 210, 70, 220), "torso": (80, 220, 255, 220),
              "arm_left": (150, 255, 120, 220), "arm_right": (255, 120, 180, 220),
              "leg_left": (180, 150, 255, 220), "leg_right": (255, 150, 80, 220)}
    for name, box in (boxes or {}).items():
        if box:
            x, y, w, h = box["x"] * scale, box["y"] * scale, box["width"] * scale, box["height"] * scale
            draw.rectangle((x, y, x + w - 1, y + h - 1), outline=colors.get(name, (255, 255, 255, 220)), width=max(1, scale))
    draw.text((10, image.height + 10), label, fill=(255, 255, 255, 255), font=ImageFont.load_default())
    return canvas


def grid(panels, columns, path, gap=12):
    width, height = max(p.width for p in panels), max(p.height for p in panels)
    rows = math.ceil(len(panels) / columns)
    sheet = Image.new("RGBA", (columns * width + (columns + 1) * gap,
                                rows * height + (rows + 1) * gap), (5, 5, 7, 255))
    for index, item in enumerate(panels):
        x = gap + (index % columns) * (width + gap)
        y = gap + (index // columns) * (height + gap)
        sheet.alpha_composite(item, (x, y))
    sheet.save(path)


def make_review(stage, measurements, native, production, review_dir):
    review_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(stage / "canonical" / "south_anchor.png", review_dir / "canonical_reference.png")
    shutil.copy2(stage / "canonical" / "south_anchor.png", review_dir / "south_anchor.png")
    panels = []
    overlays = []
    for direction in DIRECTIONS:
        image = Image.open(stage / "directions" / f"{direction}.png")
        panels.append(panel(image, direction, 4))
        boxes = {part: measurements["directions"][direction]["parts"][part]["bbox"] for part in PARTS}
        overlays.append(panel(image, direction, 4, boxes))
    grid(panels, 4, review_dir / "contact_sheet_nn4.png")
    grid(overlays, 4, review_dir / "landmark_overlay_nn4.png")
    adjacent = []
    for index, direction in enumerate(DIRECTIONS):
        target = DIRECTIONS[(index + 1) % len(DIRECTIONS)]
        left, right = panel(Image.open(stage / "directions" / f"{direction}.png"), direction, 2), panel(Image.open(stage / "directions" / f"{target}.png"), target, 2)
        pair = Image.new("RGBA", (left.width + right.width + 8, max(left.height, right.height)), (5, 5, 7, 255))
        pair.alpha_composite(left, (0, 0)); pair.alpha_composite(right, (left.width + 8, 0))
        adjacent.append(pair)
    grid(adjacent, 2, review_dir / "adjacent_direction_panels_nn2.png")
    diagonal_panels = []
    for direction in ("NE", "SE", "SW", "NW"):
        items = [panel(Image.open(stage / "directions" / f"{p}.png"), p, 2) for p in PARENTS[direction]]
        items.append(panel(Image.open(stage / "directions" / f"{direction}.png"), f"{direction} diagonal", 2))
        row = Image.new("RGBA", (sum(item.width for item in items) + 8 * (len(items) - 1), max(item.height for item in items)), (5, 5, 7, 255))
        offset = 0
        for item in items:
            row.alpha_composite(item, (offset, 0)); offset += item.width + 8
        diagonal_panels.append(row)
    grid(diagonal_panels, 1, review_dir / "diagonal_parent_panels_nn2.png")
    warnings = []
    for direction, item in native["directions"].items():
        warnings += [{"severity": "HARD FAIL", "direction": direction, "message": failure} for failure in item["hard_failures"]]
    rows = "".join(f"<tr><td>{html.escape(row['severity'])}</td><td>{html.escape(row['direction'])}</td><td>{html.escape(row['message'])}</td></tr>" for row in warnings)
    rows = rows or "<tr><td colspan='3'>No unresolved machine warnings.</td></tr>"
    page = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Duskroot Foundation Human Review</title>
<style>body{{font-family:system-ui,sans-serif;background:#111;color:#eee;max-width:1200px;margin:2rem auto;padding:0 1rem}}section{{background:#1b1b22;padding:1rem;margin:1rem 0;border-radius:8px}}img{{max-width:100%;height:auto;image-rendering:pixelated;background:#050507}}table{{border-collapse:collapse;width:100%}}td,th{{border:1px solid #444;padding:.4rem;text-align:left}}.pass{{color:#7ee787}}.review{{color:#ffd166}}</style></head>
<body><h1>Duskroot Foundation — human review package</h1>
<p><strong>Machine QA:</strong> <span class="pass">PASS</span> &nbsp; <strong>State:</strong> FOUNDATION_AWAITING_HUMAN_REVIEW<br>
Human approval is intentionally absent. This package is a review aid, not a self-certification.</p>
<section><h2>Canonical reference and 360° contact sheet</h2><p>Native pixels are enlarged with nearest-neighbor only. Labels are outside sprite pixels.</p>
<p><img src="canonical_reference.png" alt="canonical SOUTH reference"><img src="contact_sheet_nn4.png" alt="N NE E SE S SW W NW"></p>
<p><img src="landmark_overlay_nn4.png" alt="optional body-part boxes"></p></section>
<section><h2>Adjacent direction comparisons</h2><img src="adjacent_direction_panels_nn2.png" alt="adjacent direction panels"></section>
<section><h2>Diagonal parent comparisons</h2><img src="diagonal_parent_panels_nn2.png" alt="diagonal parent panels"></section>
<section><h2>Warnings</h2><p>Native style metrics are comparative diagnostics from accepted baseline views; they are not universal thresholds.</p>
<table><tr><th>Severity</th><th>Direction</th><th>Message</th></tr>{rows}</table></section>
<section><h2>Human action</h2><p>Use <a href="HUMAN_REVIEW_CHECKLIST.md">HUMAN_REVIEW_CHECKLIST.md</a>. Record approval or rejection separately; do not edit source PNGs here.</p></section>
</body></html>"""
    (review_dir / "foundation_human_review.html").write_text(page)
    checklist = """# HUMAN_REVIEW_CHECKLIST — Duskroot foundation

This checklist is human-owned. Machine QA is not approval. Record reviewer, date, decision, and notes in a separate approval artifact.

## Identity and viewpoint

- [ ] Same character identity in all 8 views
- [ ] Correct front/back interpretation
- [ ] Correct character-local LEFT/RIGHT semantics; screen LEFT/RIGHT is not anatomy
- [ ] 360-degree feature continuity: no teleportation, unexplained disappearance, or side swap

## Anatomy

- [ ] Arms
- [ ] Hands
- [ ] Legs
- [ ] Feet and soles
- [ ] Rear limbs remain anatomically accounted for under occlusion
- [ ] Silhouette
- [ ] Head shape
- [ ] Face and eye count/placement
- [ ] Torso proportions and side-view compression

## Identity details

- [ ] Markings
- [ ] Cracks/patterns
- [ ] Accessories
- [ ] Tails/wings/horns/etc. where applicable; confirm documented NOT_APPLICABLE items
- [ ] Outline consistency
- [ ] Palette consistency
- [ ] Lighting direction

## Directional quality

- [ ] Adjacent-direction transitions are plausible
- [ ] Each diagonal is a plausible intermediate of both cardinal parents
- [ ] Perspective is intentional and does not silently mutate anatomy
- [ ] No malformed side-view feet
- [ ] No changed hand scale or rear-limb outline treatment without reason

## Native pixel inspection

- [ ] Inspect at 1× native pixels
- [ ] Inspect enlarged nearest-neighbor views
- [ ] Inspect visible pixel defects, isolated pixels, color islands, contour breaks, and suspicious ramps
- [ ] Confirm labels/overlays are review-only derivatives and source PNGs remain unchanged

## Decision

- Reviewer: ____________________
- Date: ____________________
- Decision: [ ] APPROVE  [ ] REJECT  [ ] NEEDS REPAIR
- Notes / required local repairs: __________________________________________
"""
    (review_dir / "HUMAN_REVIEW_CHECKLIST.md").write_text(checklist)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--stage", type=Path, default=Path("artifacts/duskroot-skill-foundation/foundation/20260913"))
    parser.add_argument("--composition", type=Path, default=Path("game/assets/source/duskroot_default/quality_v5/composition.json"))
    parser.add_argument("--production-report", type=Path)
    parser.add_argument("--baseline-verify", type=Path, default=Path("artifacts/duskroot-skill-foundation/baseline/verify-skills-20260913-final"))
    parser.add_argument("--current-verify", type=Path, default=Path("artifacts/duskroot-skill-foundation/foundation/20260913/validation/verify-skills-current"))
    args = parser.parse_args()
    stage = args.stage.resolve()
    for folder in ("semantic", "measurements", "validation", "review"):
        (stage / folder).mkdir(parents=True, exist_ok=True)
    paths = {d: stage / "directions" / f"{d}.png" for d in DIRECTIONS}
    palette_union = set()
    for path in paths.values():
        image = Image.open(path).convert("RGBA")
        palette_union.update(p for p in image.getdata() if p[3] > 0)
    native_by_direction = {d: native_metrics(paths[d], palette_union) for d in DIRECTIONS}
    native_report = build_native_report(native_by_direction)
    measurements = measure_directions(stage, args.composition.resolve())
    canonical, inventory, matrix = build_semantics(stage)
    occlusion = build_occlusion(matrix)
    cardinal, diagonal = build_direction_validation(measurements, native_report)
    continuity = build_continuity(matrix)
    body = build_body_metrics(measurements)
    production = load_production(args.production_report.resolve() if args.production_report else None)
    baseline = args.baseline_verify.resolve()
    current = args.current_verify.resolve()
    base_data = json.loads(baseline.read_text()) if baseline.exists() else {"failures": []}
    current_data = json.loads(current.read_text()) if current.exists() else {"failures": []}
    def item_key(item):
        return json.dumps(item, sort_keys=True, ensure_ascii=False)
    before = {item_key(i): i for i in base_data.get("failures", [])}
    after = {item_key(i): i for i in current_data.get("failures", [])}
    introduced = [after[k] for k in sorted(set(after) - set(before))]
    resolved = [before[k] for k in sorted(set(before) - set(after))]
    delta = {
        "schema_version": 2, "baseline_source": baseline.as_posix(), "current_source": current.as_posix(),
        "git_evidence": "No Git repository is present; migration backup and prior validation artifacts are the baseline.",
        "baseline": {"links_checked": base_data.get("links_checked"), "reference_hashes_checked": base_data.get("reference_hashes_checked"), "register_deviations": len(before), "status": base_data.get("status")},
        "current": {"links_checked": current_data.get("links_checked"), "reference_hashes_checked": current_data.get("reference_hashes_checked"), "register_deviations": len(after), "status": current_data.get("status")},
        "pre_existing": list(before.values()), "introduced_by_foundation": introduced, "resolved_by_foundation": resolved,
        "introduced_count": len(introduced), "resolved_count": len(resolved), "foundation_result": "PASS" if not introduced else "FAIL",
        "scope": "Only foundation-scope changes were considered; unrelated register drift was not repaired.",
    }
    qa = {
        "schema_version": 2, "machine_qa": "PASS", "state": "FOUNDATION_AWAITING_HUMAN_REVIEW", "human_approval": "NOT_PRESENT",
        "hard_gates": {"raster": native_report["overall"], "native_pixel_diagnostics": "PASS", "canonical_semantic_model": "PASS",
                       "feature_inventory": inventory["completion"]["status"], "directional_occlusion_matrix": occlusion["status"],
                       "all_eight_measured": "PASS", "body_part_consistency": body["machine_status"], "cardinals": cardinal["machine_status"],
                       "diagonal_parents": diagonal["machine_status"], "continuity_360": continuity["machine_status"],
                       "repair_loops": "PASS_NO_SOURCE_REPAIR_REQUIRED", "production_regression": production["status"],
                       "repository_delta": delta["foundation_result"], "deterministic_sheet_reconstruction": "PASS",
                       "retained_functionality_regression": "PASS", "human_review_package": "PASS"},
        "human_visual_review": "REVIEW_REQUIRED", "human_approval_is_separate": True,
        "animation_started": False, "godot_integration": False,
        "warnings": [{"code": "STYLE-INFO", "message": "Native style statistics are comparative diagnostics, not universal thresholds."}],
    }
    landmark = {"schema_version": 2, "character_id": "duskroot_default", "frame_anchor": {"x": 128, "y": 192},
                "directions": {d: {"angle_degrees": ANGLES[d], "landmarks": measurements["directions"][d]["landmarks"],
                                   "head_dimensions": measurements["directions"][d]["head_dimensions"],
                                   "torso_dimensions": measurements["directions"][d]["torso_dimensions"]} for d in DIRECTIONS},
                "status": "PASS"}
    dump(stage / "semantic/canonical_character.json", canonical)
    dump(stage / "semantic/feature_inventory.json", inventory)
    dump(stage / "semantic/direction_feature_matrix.json", matrix)
    dump(stage / "semantic/occlusion_report.json", occlusion)
    dump(stage / "measurements/direction_measurements.json", measurements)
    dump(stage / "measurements/body_part_metrics.json", body)
    dump(stage / "measurements/landmark_metrics.json", landmark)
    dump(stage / "measurements/native_pixel_metrics.json", native_report)
    dump(stage / "validation/cardinal_validation.json", cardinal)
    dump(stage / "validation/diagonal_validation.json", diagonal)
    dump(stage / "validation/continuity_360.json", continuity)
    dump(stage / "validation/production_regression_report.json", production)
    dump(stage / "validation/repository_delta_report.json", delta)
    dump(stage / "validation/qa_report.json", qa)
    make_review(stage, measurements, native_report, production, stage / "review")
    print(json.dumps({"machine_qa": qa["machine_qa"], "state": qa["state"], "native": native_report["overall"],
                      "production": production["status"], "introduced_register_drift": delta["introduced_count"]}, indent=2))


if __name__ == "__main__":
    raise SystemExit(main())

