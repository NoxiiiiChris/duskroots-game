"""Cut the Fadenfuchs design reference (8 views on one sheet) into per-direction views (plain Python + Pillow).

    python3 tools/blender_pixel/characters/fadenfuchs/reference_views.py [--frame]

The sheet (user attachment 2026-09-26, character.json "reference") holds two rows:
S SW W NW (top) and N NE E SE (bottom). It is upscaled, slightly soft pixel art without a
clean integer grid (~7 source px per art pixel, ~45-50 art px tall), so the cut views stay at
source resolution in reference/views/ (transparent background, tight box + margin), with a
provenance.json of sha256 hashes.
--frame also writes reference/frame128/<dir>.png: each view scaled to the render size of the
active build (character.json "reference" "frame_fit") and placed on the sprite frame at the
render's ground row, for the comparison page only (not a pixel-exact reference).
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
CHAR = json.loads((HERE / "character.json").read_text())
REF = CHAR["reference"]
NAMES = {"N": "north", "NE": "northeast", "E": "east", "SE": "southeast",
         "S": "south", "SW": "southwest", "W": "west", "NW": "northwest"}


def _sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def _is_fg(p) -> bool:
    return p[3] >= REF["alpha_min"]


def _bbox(img: Image.Image, box) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = box
    px = img.load()
    xs, ys = [], []
    for y in range(y0, y1):
        for x in range(x0, x1):
            if _is_fg(px[x, y]):
                xs.append(x); ys.append(y)
    return min(xs), min(ys), max(xs) + 1, max(ys) + 1


def cut() -> dict:
    src = REPO / REF["sheet"]
    assert _sha(src) == REF["sheet_sha256"], "reference sheet changed"
    sheet = Image.open(src).convert("RGBA")
    out_dir = REPO / REF["dir"] / "views"
    out_dir.mkdir(parents=True, exist_ok=True)
    m = REF["margin"]
    prov = {"sheet": REF["sheet"], "sheet_sha256": REF["sheet_sha256"], "layout": REF["layout"], "views": {}}
    for d, box in REF["search_boxes"].items():
        x0, y0, x1, y1 = _bbox(sheet, box)
        view = sheet.crop((x0 - m, y0 - m, x1 + m, y1 + m))
        # the sheet background is transparent; faint alpha fringe below alpha_min goes to 0
        px = view.load()
        for y in range(view.height):
            for x in range(view.width):
                if not _is_fg(px[x, y]):
                    px[x, y] = (0, 0, 0, 0)
        p = out_dir / f"{NAMES[d]}.png"
        view.save(p)
        prov["views"][d] = {"file": str(p.relative_to(REPO)), "sheet_box": [x0, y0, x1, y1],
                            "size": [x1 - x0, y1 - y0], "sha256": _sha(p)}
    (REPO / REF["dir"] / "provenance.json").write_text(json.dumps(prov, indent=1) + "\n")
    return prov


def frame_views(prov: dict) -> None:
    """Scale every view like South to the render's South height and stand it on the ground row."""
    fit = REF["frame_fit"]
    size, ground = fit["frame"], fit["ground_row"]
    k = fit["south_height_px"] / prov["views"]["S"]["size"][1]
    out_dir = REPO / REF["dir"] / f"frame{size}"
    out_dir.mkdir(parents=True, exist_ok=True)
    for d, v in prov["views"].items():
        img = Image.open(REPO / v["file"]).convert("RGBA")
        m = REF["margin"]
        img = img.crop((m, m, img.width - m, img.height - m))
        w, h = max(1, round(img.width * k)), max(1, round(img.height * k))
        small = img.resize((w, h), Image.BOX)
        px = small.load()
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
        frame = Image.new("RGBA", (size, size))
        frame.alpha_composite(small, ((size - w) // 2, ground - h))
        frame.save(out_dir / f"{NAMES[d]}.png")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--frame", action="store_true")
    a = ap.parse_args()
    p = cut()
    print(json.dumps({d: v["size"] for d, v in p["views"].items()}))
    if a.frame:
        frame_views(p)
