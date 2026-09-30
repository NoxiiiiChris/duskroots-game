"""Frames -> direction strips -> sprite sheet + metadata (Pillow only)."""
from __future__ import annotations

import hashlib
import base64
import json
from pathlib import Path

from PIL import Image


def colour_mask(img: Image.Image, colour: tuple[int, int, int]) -> Image.Image:
    """White where the frame has exactly `colour`, transparent elsewhere (e.g. energy-line glow mask)."""
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    src, dst = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            p = src[x, y]
            if p[3] and p[:3] == colour:
                dst[x, y] = (255, 255, 255, 255)
    return out


def build_strip(frames: list[Image.Image]) -> Image.Image:
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * w, 0))
    return strip


def build_sprite_sheet(frames: dict[str, list[Image.Image]], direction_order: list[str],
                       layout: str = "directions_as_rows") -> Image.Image:
    """Rows = directions (canonical order), columns = animation frames. Size derived, never hardcoded."""
    if layout != "directions_as_rows":
        raise ValueError(f"unsupported layout {layout}")
    counts = {len(frames[d]) for d in direction_order}
    if len(counts) != 1:
        raise ValueError(f"inconsistent frame counts per direction: {counts}")
    n = counts.pop()
    w, h = frames[direction_order[0]][0].size
    sheet = Image.new("RGBA", (w * n, h * len(direction_order)), (0, 0, 0, 0))
    for r, d in enumerate(direction_order):
        for c, f in enumerate(frames[d]):
            sheet.paste(f, (c * w, r * h))
    return sheet


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sheet_metadata(character: str, animation: str, spec: dict, profile: dict, directions: list[str],
                   frames_per_direction: int, palette: list, sheet_path: Path, source_blend: str) -> dict:
    fw, fh = profile["output_width"], profile["output_height"]
    return {
        "schema_version": 1,
        "character": character,
        "animation": animation,
        "action": spec.get("action"),
        "profile": profile["profile"],
        "layout": profile["sheet_layout"],
        "directions": directions,
        "frame_size": [fw, fh],
        "logical_render_size": [profile["logical_width"], profile["logical_height"]],
        "integer_scale": profile["integer_scale"],
        "frames_per_direction": frames_per_direction,
        "rows": len(directions),
        "columns": frames_per_direction,
        "sheet_size": [fw * frames_per_direction, fh * len(directions)],
        "sample_frames": spec.get("sample_frames"),
        "frame_durations_ms": spec.get("frame_durations_ms"),
        "frame_semantics": spec.get("frame_semantics"),
        "phases": spec.get("phases"),
        "ground_cycle_m": spec.get("ground_cycle_m"),
        "loop": spec.get("loop", False),
        "fps": spec.get("fps"),
        "anchor": profile["frame_anchor"],
        "camera_elevation_deg": profile["camera_elevation_deg"],
        "direction_angles_deg": {d: profile["direction_angles_deg"][d] for d in directions},
        "palette": [list(c) for c in palette],
        "source_blend": source_blend,
        "sheet": sheet_path.name,
        "sheet_sha256": sha256(sheet_path),
    }


def load_animation_metas(exports: Path, prefix: str = "") -> list[dict]:
    """Every exported animation below `exports` (metadata/*.json without the
    QA reports): {"meta", "sheet_path", "qa_ok"}, sorted by file name."""
    out = []
    for meta_path in sorted((exports / "metadata").glob(f"{prefix}*.json")):
        if meta_path.stem.endswith("_qa"):
            continue
        meta = json.loads(meta_path.read_text())
        qa_path = meta_path.with_name(meta_path.stem + "_qa.json")
        qa_ok = json.loads(qa_path.read_text())["ok"] if qa_path.exists() else True
        out.append({"meta": meta, "sheet_path": exports / "sheets" / meta["sheet"], "qa_ok": qa_ok})
    return out


def data_uri(png: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(png.read_bytes()).decode()


def write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + "\n")
