#!/usr/bin/env python3
"""Measure raster properties of a Duskroot sprite.

The script is intentionally deterministic and does not perform OCR, ML, or image repair.
It measures facts that can be proven from the raster itself.
"""

from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path
from typing import Iterable

from PIL import Image


def rgba_hex(px: tuple[int, int, int, int]) -> str:
    return "#%02X%02X%02X%02X" % px


def bbox_from_alpha(im: Image.Image):
    a = im.getchannel("A")
    box = a.getbbox()
    if box is None:
        return None
    x0, y0, x1, y1 = box
    return {"x": x0, "y": y0, "width": x1 - x0, "height": y1 - y0}


def connected_components(mask: list[list[bool]]) -> int:
    h = len(mask)
    w = len(mask[0]) if h else 0
    seen = [[False] * w for _ in range(h)]
    count = 0
    dirs = [
        (-1, -1), (0, -1), (1, -1),
        (-1, 0),            (1, 0),
        (-1, 1),  (0, 1),  (1, 1),
    ]
    for y in range(h):
        for x in range(w):
            if not mask[y][x] or seen[y][x]:
                continue
            count += 1
            q = deque([(x, y)])
            seen[y][x] = True
            while q:
                cx, cy = q.popleft()
                for dx, dy in dirs:
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and mask[ny][nx] and not seen[ny][nx]:
                        seen[ny][nx] = True
                        q.append((nx, ny))
    return count


def candidate_scales(w: int, h: int, max_scale: int = 64) -> Iterable[int]:
    upper = min(w, h, max_scale)
    for s in range(1, upper + 1):
        if w % s == 0 and h % s == 0:
            yield s


def block_purity(im: Image.Image, s: int) -> float:
    """Fraction of s×s blocks whose RGBA values are completely uniform."""
    if s == 1:
        return 1.0
    px = im.load()
    w, h = im.size
    total = 0
    uniform = 0
    for by in range(0, h, s):
        for bx in range(0, w, s):
            total += 1
            first = px[bx, by]
            ok = True
            for y in range(by, by + s):
                for x in range(bx, bx + s):
                    if px[x, y] != first:
                        ok = False
                        break
                if not ok:
                    break
            if ok:
                uniform += 1
    return uniform / total if total else 1.0


def infer_scale(im: Image.Image, threshold: float, max_scale: int = 64):
    scores = []
    for s in candidate_scales(*im.size, max_scale=max_scale):
        p = block_purity(im, s)
        scores.append({"scale": s, "purity": p})
    passing = [x for x in scores if x["purity"] >= threshold]
    inferred = max((x["scale"] for x in passing), default=1)
    inferred_purity = next((x["purity"] for x in scores if x["scale"] == inferred), 1.0)
    return inferred, inferred_purity, scores


def grid_alignment(im: Image.Image, s: int) -> float:
    """Measure whether RGBA transitions occur on scale-aligned boundaries.

    A horizontal transition between x-1 and x is aligned when x % s == 0.
    A vertical transition between y-1 and y is aligned when y % s == 0.
    """
    if s <= 1:
        return 1.0
    px = im.load()
    w, h = im.size
    transitions = 0
    aligned = 0
    for y in range(h):
        for x in range(1, w):
            if px[x - 1, y] != px[x, y]:
                transitions += 1
                if x % s == 0:
                    aligned += 1
    for y in range(1, h):
        for x in range(w):
            if px[x, y - 1] != px[x, y]:
                transitions += 1
                if y % s == 0:
                    aligned += 1
    return aligned / transitions if transitions else 1.0


def logical_bbox(bbox, scale: int):
    if bbox is None:
        return None
    values = [bbox["x"], bbox["y"], bbox["width"], bbox["height"]]
    if all(v % scale == 0 for v in values):
        return {k: v // scale for k, v in bbox.items()}
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("image", type=Path)
    ap.add_argument("--purity-threshold", type=float, default=1.0)
    ap.add_argument("--max-scale", type=int, default=64)
    ap.add_argument("--expected-scale", type=int)
    ap.add_argument("--logical-width", type=int)
    ap.add_argument("--logical-height", type=int)
    ap.add_argument("--output", type=Path)
    args = ap.parse_args()

    im = Image.open(args.image).convert("RGBA")
    w, h = im.size
    pixels = list(im.getdata())
    alpha_values = sorted({p[3] for p in pixels})
    visible = [p for p in pixels if p[3] > 0]
    palette = sorted({rgba_hex(p) for p in visible})
    mask_flat = [p[3] > 0 for p in pixels]
    mask = [mask_flat[y * w:(y + 1) * w] for y in range(h)]

    inferred, purity, scale_scores = infer_scale(im, args.purity_threshold, args.max_scale)
    alignment = grid_alignment(im, inferred)
    bbox = bbox_from_alpha(im)

    failures = []
    if any(a not in (0, 255) for a in alpha_values):
        failures.append({"code": "ALPHA_NON_BINARY", "values": alpha_values})
    if args.expected_scale is not None and inferred != args.expected_scale:
        failures.append({"code": "SCALE_MISMATCH", "measured": inferred, "expected": args.expected_scale})
    if args.logical_width is not None and w % args.logical_width != 0:
        failures.append({"code": "WIDTH_NOT_INTEGER_MULTIPLE", "output_width": w, "logical_width": args.logical_width})
    if args.logical_height is not None and h % args.logical_height != 0:
        failures.append({"code": "HEIGHT_NOT_INTEGER_MULTIPLE", "output_height": h, "logical_height": args.logical_height})
    if args.logical_width and args.logical_height:
        sx = w / args.logical_width
        sy = h / args.logical_height
        if not sx.is_integer() or not sy.is_integer() or sx != sy:
            failures.append({"code": "NON_UNIFORM_OR_FRACTIONAL_SCALE", "scale_x": sx, "scale_y": sy})

    report = {
        "schema_version": 1,
        "image_path": str(args.image),
        "raster": {
            "width": w,
            "height": h,
            "inferred_integer_scale": inferred,
            "block_purity": purity,
            "grid_alignment": alignment,
            "alpha_values": alpha_values,
            "palette_rgba": palette,
            "palette_count": len(palette),
            "nontransparent_pixels": len(visible),
            "connected_components": connected_components(mask),
            "scale_candidates": scale_scores,
        },
        "sprite": {
            "bbox_output": bbox,
            "bbox_logical_if_aligned": logical_bbox(bbox, inferred),
        },
        "hard_failures": failures,
        "status": "PASS" if not failures else "FAIL",
    }

    text = json.dumps(report, indent=2)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text + "\n", encoding="utf-8")
    else:
        print(text)
    return 0 if report["status"] == "PASS" else 2


if __name__ == "__main__":
    raise SystemExit(main())
