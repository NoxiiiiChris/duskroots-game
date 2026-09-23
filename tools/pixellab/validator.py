from __future__ import annotations

import json
import re
import struct
import zlib
from pathlib import Path
from typing import Any


DIRECTIONS = [
    "north", "north-east", "east", "south-east",
    "south", "south-west", "west", "north-west",
]
REQUIRED_CLIPS = ["idle", "walk", "run", "action"]
SAFE_ID = re.compile(r"^[a-z0-9][a-z0-9_-]{1,63}$")
REPO_ROOT = Path(__file__).resolve().parents[2]


class ValidationFailure(ValueError):
    pass


def _paeth(a: int, b: int, c: int) -> int:
    estimate = a + b - c
    pa = abs(estimate - a)
    pb = abs(estimate - b)
    pc = abs(estimate - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def png_contract(path: Path) -> dict[str, Any]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValidationFailure("not a PNG")
    offset = 8
    idat = bytearray()
    width = height = bit_depth = color_type = interlace = -1
    while offset + 12 <= len(data):
        length = struct.unpack(">I", data[offset:offset + 4])[0]
        kind = data[offset + 4:offset + 8]
        payload = data[offset + 8:offset + 8 + length]
        offset += 12 + length
        if kind == b"IHDR":
            width, height, bit_depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", payload)
        elif kind == b"IDAT":
            idat.extend(payload)
        elif kind == b"IEND":
            break
    if min(width, height) <= 0 or bit_depth != 8 or color_type != 6 or interlace != 0:
        raise ValidationFailure("PNG must be non-interlaced RGBA8")
    try:
        raw = zlib.decompress(bytes(idat))
    except zlib.error as error:
        raise ValidationFailure("damaged PNG data") from error
    stride = width * 4
    expected = (stride + 1) * height
    if len(raw) != expected:
        raise ValidationFailure("unexpected PNG scanline size")
    previous = bytearray(stride)
    alpha_values: set[int] = set()
    min_y = height
    max_y = -1
    cursor = 0
    for y in range(height):
        filter_type = raw[cursor]
        cursor += 1
        source = raw[cursor:cursor + stride]
        cursor += stride
        row = bytearray(stride)
        for x, value in enumerate(source):
            left = row[x - 4] if x >= 4 else 0
            up = previous[x]
            up_left = previous[x - 4] if x >= 4 else 0
            if filter_type == 0:
                decoded = value
            elif filter_type == 1:
                decoded = value + left
            elif filter_type == 2:
                decoded = value + up
            elif filter_type == 3:
                decoded = value + ((left + up) // 2)
            elif filter_type == 4:
                decoded = value + _paeth(left, up, up_left)
            else:
                raise ValidationFailure("unsupported PNG filter")
            row[x] = decoded & 0xFF
        for alpha in row[3::4]:
            alpha_values.add(alpha)
            if alpha:
                min_y = min(min_y, y)
                max_y = max(max_y, y)
        previous = row
    return {
        "width": width,
        "height": height,
        "alpha_values": sorted(alpha_values),
        "min_opaque_y": min_y if max_y >= 0 else None,
        "max_opaque_y": max_y if max_y >= 0 else None,
    }


def validate_candidate(candidate_dir: Path) -> dict[str, Any]:
    errors: list[str] = []
    try:
        candidate = json.loads((candidate_dir / "candidate.json").read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError) as error:
        return {"passed": False, "errors": [f"Invalid candidate.json: {type(error).__name__}"]}
    if candidate.get("schema_version") != 1:
        errors.append("Candidate schema_version must be 1")
    candidate_id = candidate.get("candidate_id")
    asset_id = candidate.get("asset_id")
    if not isinstance(candidate_id, str) or not SAFE_ID.fullmatch(candidate_id):
        errors.append("Candidate id is missing or unsafe")
    if not isinstance(asset_id, str) or not SAFE_ID.fullmatch(asset_id):
        errors.append("Asset id is missing or unsafe")
    if candidate.get("category") != "characters" or candidate.get("domain") != "player":
        errors.append("First-slice candidate must be a player character")
    if candidate.get("status") not in {"staging", "approved"}:
        errors.append("Candidate status must be staging or approved")
    if candidate.get("format") != "image_sequences":
        errors.append("Canonical candidate format must be image_sequences")
    provider = candidate.get("provider")
    if not isinstance(provider, dict):
        errors.append("Candidate must retain provider provenance")
        provider = {}
    style_id = candidate.get("style_profile")
    style_path = REPO_ROOT / "game" / "assets" / "registry" / "styles" / f"{style_id}.json"
    try:
        style = json.loads(style_path.read_text(encoding="utf-8"))
        if style.get("id") != style_id:
            raise ValueError("style id mismatch")
        required = style["character"]["required_clips"]
    except (FileNotFoundError, json.JSONDecodeError, KeyError, TypeError, ValueError):
        style = {}
        required = {}
        errors.append("Candidate must reference a valid binding style profile")
    if style:
        if candidate.get("style_profile_version") != style.get("version"):
            errors.append("Candidate style-profile version does not match the binding profile")
        presets = style.get("body_presets", {})
        preset_id = candidate.get("body_preset")
        if isinstance(presets, dict) and presets and preset_id not in presets:
            errors.append("Candidate must declare a valid binding body preset")
        reference_sets = style.get("character", {}).get("reference_sets", {})
        reference_set_id = candidate.get("reference_set")
        if reference_set_id is not None and (
            not isinstance(reference_sets, dict) or reference_set_id not in reference_sets
        ):
            errors.append("Candidate references an unknown multi-view reference set")
        operation = provider.get("operation")
        if operation in {"create-character-state", "create-character-pro-style-character"}:
            reference_set = reference_sets.get(reference_set_id, {}) if isinstance(reference_sets, dict) else {}
            if not isinstance(reference_set, dict) or set(reference_set.get("directions", {})) != set(DIRECTIONS):
                errors.append("Multi-view generation must bind all eight reference directions")
            expected_source = reference_set.get("provider_character_id") if isinstance(reference_set, dict) else None
            if not expected_source or provider.get("source_character_id") != expected_source:
                errors.append("Multi-view generation source does not match the binding reference character")
    frame = candidate.get("frame", {})
    width = frame.get("width")
    height = frame.get("height")
    anchor = frame.get("anchor", [])
    if not isinstance(width, int) or not isinstance(height, int) or not (32 <= width <= 256 and 32 <= height <= 256):
        errors.append("Frame dimensions must be integers between 32 and 256")
    if not isinstance(anchor, list) or len(anchor) != 2 or not all(isinstance(v, int) for v in anchor):
        errors.append("Frame anchor must contain two integers")
    elif isinstance(width, int) and isinstance(height, int) and not (0 <= anchor[0] < width and 0 <= anchor[1] < height):
        errors.append("Frame anchor must be inside the frame")
    directions = candidate.get("directions")
    if directions != DIRECTIONS:
        errors.append("Candidate must declare the canonical eight directions")
    clips = candidate.get("clips", {})
    if not isinstance(clips, dict):
        clips = {}
        errors.append("Candidate clips must be an object")
    inspected = 0
    for state in REQUIRED_CLIPS:
        for direction in DIRECTIONS:
            name = f"{state}_{direction}"
            clip = clips.get(name)
            if not isinstance(clip, dict):
                errors.append(f"Missing clip: {name}")
                continue
            paths = clip.get("frames")
            fps = clip.get("fps")
            if not isinstance(paths, list) or not paths or not all(isinstance(v, str) for v in paths):
                errors.append(f"Missing frame list: {name}")
                continue
            expected = required.get(state, {}) if isinstance(required, dict) else {}
            expected_count = expected.get("frame_count")
            if isinstance(expected_count, int) and len(paths) != expected_count:
                errors.append(f"Wrong frame count: {name} (expected {expected_count}, got {len(paths)})")
            if len(set(paths)) != len(paths):
                errors.append(f"Duplicate frame path: {name}")
            if not isinstance(fps, (int, float)) or not 0 < float(fps) <= 120:
                errors.append(f"Invalid FPS: {name}")
            expected_fps = expected.get("fps")
            if isinstance(expected_fps, (int, float)) and isinstance(fps, (int, float)) and float(fps) != float(expected_fps):
                errors.append(f"Wrong FPS: {name}")
            if not isinstance(clip.get("loop"), bool):
                errors.append(f"Invalid loop flag: {name}")
            elif isinstance(expected.get("loop"), bool) and clip.get("loop") != expected["loop"]:
                errors.append(f"Wrong loop flag: {name}")
            for relative in paths:
                expected_prefix = f"frames/{state}/{direction}/"
                if not relative.replace("\\", "/").startswith(expected_prefix) or not relative.lower().endswith(".png"):
                    errors.append(f"Non-canonical frame path: {relative}")
                frame_path = (candidate_dir / relative).resolve()
                if candidate_dir.resolve() not in frame_path.parents:
                    errors.append(f"Frame escapes candidate root: {relative}")
                    continue
                if not frame_path.is_file():
                    errors.append(f"Missing frame: {relative}")
                    continue
                try:
                    png = png_contract(frame_path)
                except (OSError, ValidationFailure) as error:
                    errors.append(f"Invalid frame {relative}: {error}")
                    continue
                inspected += 1
                if png["width"] != width or png["height"] != height:
                    errors.append(f"Wrong dimensions: {relative}")
                alpha = set(png["alpha_values"])
                if not {0, 255}.issubset(alpha):
                    errors.append(f"Frame needs transparent and opaque pixels: {relative}")
                if alpha - {0, 255}:
                    errors.append(f"Frame has soft alpha: {relative}")
                if len(anchor) == 2 and png["max_opaque_y"] is not None and abs(png["max_opaque_y"] - anchor[1]) > 4:
                    errors.append(f"Frame baseline differs from anchor tolerance: {relative}")
    return {
        "passed": not errors,
        "candidate_id": candidate.get("candidate_id"),
        "asset_id": candidate.get("asset_id"),
        "inspected_frames": inspected,
        "errors": errors,
    }
