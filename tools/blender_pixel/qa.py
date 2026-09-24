"""Practical automated QA for exported sprites (brief section 63). Visual QA stays manual via contact sheets."""
from __future__ import annotations

import json
import re
from pathlib import Path

from PIL import Image


def _feet_row(img: Image.Image) -> int | None:
    bbox = img.getchannel("A").getbbox()
    return bbox[3] if bbox else None


def validate_export(export_dir: Path, character: str, animation: str) -> dict:
    """Checks one animation export. Returns {"ok": bool, "errors": [...], "stats": {...}}."""
    meta = json.loads((export_dir / "metadata" / f"{character}_{animation}.json").read_text())
    errors: list[str] = []
    fw, fh = meta["frame_size"]
    n = meta["frames_per_direction"]
    scale = meta["integer_scale"]
    lw, lh = meta["logical_render_size"]
    if (lw * scale, lh * scale) != (fw, fh):
        errors.append(f"not an integer upscale: logical {lw}x{lh} x{scale} != {fw}x{fh}")
    pattern = re.compile(rf"^{character}_{animation}_[a-z]+_\d{{3}}\.png$")
    stats = {"palette": set(), "bbox_bottom": {}, "bbox": {}}
    for d in meta["directions"]:
        tok = d.lower()
        fdir = export_dir / "frames" / animation / tok
        files = sorted(fdir.glob("*.png"))
        if len(files) != n:
            errors.append(f"{d}: {len(files)} frames, expected {n}")
        for f in files:
            if not pattern.match(f.name):
                errors.append(f"bad name {f.name}")
            img = Image.open(f)
            if img.mode != "RGBA":
                errors.append(f"{f.name}: mode {img.mode}")
                img = img.convert("RGBA")
            if img.size != (fw, fh):
                errors.append(f"{f.name}: size {img.size}")
            alpha = set(img.getchannel("A").get_flattened_data())
            if not alpha - {0}:
                errors.append(f"{f.name}: empty frame")
            if alpha - {0, 255}:
                errors.append(f"{f.name}: non-binary alpha {sorted(alpha - {0, 255})[:5]}")
            bbox = img.getchannel("A").getbbox()
            if bbox and (bbox[0] == 0 or bbox[1] == 0 or bbox[2] == fw or bbox[3] == fh):
                errors.append(f"{f.name}: touches canvas edge (crop) {bbox}")
            # NN integer upscale: every scale x scale block uniform
            px = img.load()
            for y in range(0, fh, scale):
                for x in range(0, fw, scale):
                    c = px[x, y]
                    if any(px[x + i, y + j] != c for i in range(scale) for j in range(scale)):
                        errors.append(f"{f.name}: non-uniform {scale}x{scale} block at {x},{y}")
                        break
                else:
                    continue
                break
            for p in img.get_flattened_data():
                if p[3]:
                    stats["palette"].add(p[:3])
            stats["bbox"].setdefault(d, []).append(bbox)
            stats["bbox_bottom"].setdefault(d, []).append(_feet_row(img))
        strip = export_dir / "strips" / f"{character}_{animation}_{tok}_strip.png"
        if not strip.exists() or Image.open(strip).size != (fw * n, fh):
            errors.append(f"{d}: strip missing or wrong size")
    sheet = export_dir / "sheets" / meta["sheet"]
    if not sheet.exists():
        errors.append("sheet missing")
    elif Image.open(sheet).size != tuple(meta["sheet_size"]):
        errors.append(f"sheet size {Image.open(sheet).size} != {meta['sheet_size']}")
    drift = {d: (max(v) - min(v)) if all(v) else None for d, v in stats["bbox_bottom"].items()}
    return {
        "ok": not errors,
        "errors": errors[:40],
        "stats": {"palette_colours": len(stats["palette"]), "foot_row_drift_px": drift},
    }
