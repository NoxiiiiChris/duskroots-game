"""Cut a creature design reference sheet into per-direction views and derive the sprite palette
(plain Python + Pillow). Shared by the fragment mobs, the Fadenfuchs and the Moosling.

    python3 tools/blender_pixel/creature_reference.py <creature> [--frame] [--palette N [--write]]

character.json "reference" (creatures without one, e.g. the Moosling, only derive the palette from their
already cut "reference_dir"):
- sheet / sheet_sha256: the sheet in the repo (checked, never edited).
- search_boxes: {direction: [x0, y0, x1, y1]} for a sheet with a transparent background (Fadenfuchs): each
  view is the tight box of the pixels with alpha >= alpha_min inside its search box; fainter fringe pixels
  become transparent. Otherwise the views are the connected parts of the region (background, region,
  layout, rows, cuts_x below).
- background: {"mode": "magenta", "min_excess": d} (magenta key incl. its anti-aliased fringe: red and
  blue both at least d above green)
  or {"mode": "flood", "min_luma": l, "max_sat": s}: the background is every pixel reachable from the
  region edge through bright, unsaturated pixels (a cloudy grey backdrop; the dark sprite outline stops it;
  max_sat is HLS saturation, which rises for near-white tints).
- region: [x0, y0, x1, y1] of the sheet holding the eight views (excludes titles and the large render).
- layout: view names in reading order (rows top to bottom, left to right); "_" skips a view
  (a sheet may repeat a direction and miss another).
- cuts_x: optional region x columns forced to background (views that touch on the sheet).
- margin: transparent px kept around each cut view.
Views go to <dir>/views/<direction name>.png with provenance.json (sha256 of every file).
--frame writes <dir>/frame<N>/<direction name>.png: each view scaled like South to the render's South
height ("frame_fit") and stood on the frame's ground row (comparison page only, not pixel-exact).
--palette N: frequency-weighted median cut over all cut views plus the reserved bands (outline, energy and
face band: rendered exactly, kept out of the quantisation; a derived colour equal to one is dropped so the
glow band stays unique); --write stores it as character.json "palette".
"""
from __future__ import annotations

import argparse
import colorsys
import hashlib
import json
import sys
from collections import deque
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
NAMES = {"N": "north", "NE": "northeast", "E": "east", "SE": "southeast",
         "S": "south", "SW": "southwest", "W": "west", "NW": "northwest"}
MIN_VIEW_AREA = 2000  # px: connected parts smaller than this are labels or specks


def _sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def _char_path(creature: str) -> Path:
    return TOOLS / "characters" / creature / "character.json"


def background_mask(img: Image.Image, spec: dict, region: list[int]) -> list[list[bool]]:
    """True = background inside region."""
    x0, y0, x1, y1 = region
    w, h = x1 - x0, y1 - y0
    px = img.load()
    bg = [[False] * w for _ in range(h)]
    if spec["mode"] == "magenta":
        # magenta key incl. its anti-aliased fringe: red and blue both clearly above green
        d = spec["min_excess"]
        for y in range(h):
            for x in range(w):
                r, g, b = px[x0 + x, y0 + y][:3]
                bg[y][x] = r - g >= d and b - g >= d
        return bg

    def passable(x: int, y: int) -> bool:
        r, g, b = (c / 255.0 for c in px[x0 + x, y0 + y][:3])
        hue, lum, sat = colorsys.rgb_to_hls(r, g, b)
        return 0.299 * r + 0.587 * g + 0.114 * b >= spec["min_luma"] and sat <= spec["max_sat"]

    queue = deque((x, y) for x in range(w) for y in (0, h - 1)) + deque((x, y) for y in range(h) for x in (0, w - 1))
    while queue:
        x, y = queue.popleft()
        if bg[y][x] or not passable(x, y):
            continue
        bg[y][x] = True
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx]:
                queue.append((nx, ny))
    return bg


def components(bg: list[list[bool]]) -> list[tuple[int, int, int, int, int]]:
    """Connected foreground parts (8-neighbourhood) as (area, x0, y0, x1, y1) in region px."""
    h, w = len(bg), len(bg[0])
    seen = [[False] * w for _ in range(h)]
    out = []
    for y in range(h):
        for x in range(w):
            if bg[y][x] or seen[y][x]:
                continue
            seen[y][x] = True
            stack, area = [(x, y)], 0
            bx0, by0, bx1, by1 = x, y, x, y
            while stack:
                cx, cy = stack.pop()
                area += 1
                bx0, by0, bx1, by1 = min(bx0, cx), min(by0, cy), max(bx1, cx), max(by1, cy)
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and not seen[ny][nx]:
                            seen[ny][nx] = True
                            stack.append((nx, ny))
            if area >= MIN_VIEW_AREA:
                out.append((area, bx0, by0, bx1 + 1, by1 + 1))
    return out


def _reading_order(parts: list, rows: int) -> list:
    """Rows by the views' bottom edges (the ground line; centres of tall and flat views interleave),
    split at the largest vertical gaps; left to right inside a row."""
    parts = sorted(parts, key=lambda p: p[4])
    gaps = sorted(range(1, len(parts)), key=lambda i: parts[i][4] - parts[i - 1][4], reverse=True)[:rows - 1]
    bounds = [0, *sorted(gaps), len(parts)]
    ordered = []
    for a, b in zip(bounds, bounds[1:]):
        ordered += sorted(parts[a:b], key=lambda p: p[1])
    return ordered


def _box_views(sheet: Image.Image, ref: dict) -> dict[str, tuple[Image.Image, list[int]]]:
    """Views of a transparent sheet: the alpha >= alpha_min box inside each search box, plus margin."""
    px = sheet.load()
    m, alpha_min = ref["margin"], ref["alpha_min"]
    views = {}
    for d, (sx0, sy0, sx1, sy1) in ref["search_boxes"].items():
        pts = [(x, y) for y in range(sy0, sy1) for x in range(sx0, sx1) if px[x, y][3] >= alpha_min]
        if not pts:
            raise SystemExit(f"search box {d}: no pixel with alpha >= {alpha_min}")
        x0, y0 = min(x for x, _ in pts), min(y for _, y in pts)
        x1, y1 = max(x for x, _ in pts) + 1, max(y for _, y in pts) + 1
        view = sheet.crop((x0 - m, y0 - m, x1 + m, y1 + m))
        vp = view.load()
        for y in range(view.height):
            for x in range(view.width):
                if vp[x, y][3] < alpha_min:
                    vp[x, y] = (0, 0, 0, 0)
        views[d] = (view, [x0, y0, x1, y1])
    return views


def _part_views(creature: str, sheet: Image.Image, ref: dict) -> dict[str, tuple[Image.Image, list[int]]]:
    """Views of a sheet with a backdrop: the connected foreground parts of the region in layout order."""
    region = ref["region"]
    bg = background_mask(sheet, ref["background"], region)
    for x in ref.get("cuts_x", []):  # separates views that touch on the sheet (region px)
        for row in bg:
            row[x] = True
    layout = ref["layout"]
    parts = components(bg)
    if len(parts) != len(layout):  # a split view or a stray part would mislabel the directions
        raise SystemExit(f"{creature}: found {len(parts)} parts >= {MIN_VIEW_AREA} px, layout needs "
                         f"{len(layout)}: {sorted(parts, reverse=True)}")
    parts = _reading_order(parts, ref["rows"])
    m = ref["margin"]
    views = {}
    for d, (_area, bx0, by0, bx1, by1) in zip(layout, parts):
        if d == "_":
            continue
        view = Image.new("RGBA", (bx1 - bx0 + 2 * m, by1 - by0 + 2 * m))
        sp, vp = sheet.load(), view.load()
        for y in range(by0, by1):
            for x in range(bx0, bx1):
                if not bg[y][x]:
                    vp[x - bx0 + m, y - by0 + m] = sp[region[0] + x, region[1] + y]
        views[d] = (view, [region[0] + bx0, region[1] + by0, region[0] + bx1, region[1] + by1])
    return views


def cut(creature: str) -> dict:
    char = json.loads(_char_path(creature).read_text())
    ref = char["reference"]
    src = REPO / ref["sheet"]
    if _sha(src) != ref["sheet_sha256"]:
        raise SystemExit("reference sheet changed: " + ref["sheet"])
    sheet = Image.open(src).convert("RGBA")
    views = _box_views(sheet, ref) if "search_boxes" in ref else _part_views(creature, sheet, ref)
    out_dir = REPO / ref["dir"] / "views"
    out_dir.mkdir(parents=True, exist_ok=True)
    prov = {"sheet": ref["sheet"], "sheet_sha256": ref["sheet_sha256"], "layout": ref.get("layout"), "views": {}}
    for d, (view, (x0, y0, x1, y1)) in views.items():
        p = out_dir / f"{NAMES[d]}.png"
        view.save(p)
        prov["views"][d] = {"file": str(p.relative_to(REPO)), "sheet_box": [x0, y0, x1, y1],
                            "size": [x1 - x0, y1 - y0], "sha256": _sha(p)}
    (REPO / ref["dir"] / "provenance.json").write_text(json.dumps(prov, indent=1) + "\n")
    return prov


def frame_views(creature: str, prov: dict) -> None:
    """Scale every view like South to the render's South height and stand it on the ground row."""
    char = json.loads(_char_path(creature).read_text())
    ref = char["reference"]
    fit = ref["frame_fit"]
    size, ground = fit["frame"], fit["ground_row"]
    k = fit["south_height_px"] / prov["views"]["S"]["size"][1]
    out_dir = REPO / ref["dir"] / f"frame{size}"
    out_dir.mkdir(parents=True, exist_ok=True)
    m = ref["margin"]
    for d, v in prov["views"].items():
        img = Image.open(REPO / v["file"]).convert("RGBA")
        img = img.crop((m, m, img.width - m, img.height - m))
        w, h = max(1, round(img.width * k)), max(1, round(img.height * k))
        small = img.resize((w, h), Image.BOX)
        px = small.load()
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
        if w > size or h > size:  # alpha_composite needs a non-negative destination
            small = small.crop((max(0, (w - size) // 2), max(0, h - size), max(0, (w - size) // 2) + min(w, size), h))
            w, h = small.size
        frame = Image.new("RGBA", (size, size))
        frame.alpha_composite(small, ((size - w) // 2, max(0, ground - h)))
        frame.save(out_dir / f"{NAMES[d]}.png")


def derive_palette(creature: str, colours: int) -> list[list[int]]:
    """Frequency-weighted median cut of the cut views (reference "dir"/views, else "reference_dir"), so the
    dominant body colours keep several steps; reserved bands appended unchanged."""
    char = json.loads(_char_path(creature).read_text())
    views = REPO / char["reference"]["dir"] / "views" if "reference" in char else REPO / char["reference_dir"]
    pixels = []
    for view in sorted(views.glob("*.png")):
        pixels += [p[:3] for p in Image.open(view).convert("RGBA").get_flattened_data() if p[3] >= 128]
    return palette_from_pixels(char, pixels, colours)


def palette_from_pixels(char: dict, pixels: list[tuple[int, int, int]], colours: int) -> list[list[int]]:
    """Frequency-weighted median cut of the pixels plus the reserved bands (outline, energy, face) unchanged;
    a derived colour equal to a band is dropped, so the bands stay unique."""
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata(pixels)
    q = strip.quantize(colors=colours, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = q.getpalette()[: colours * 3]
    derived = sorted({tuple(pal[i:i + 3]) for i in range(0, len(pal), 3)})
    style = char["style"]
    reserved = [tuple(char["bands"][style[k]]) for k in ("outline_band", "energy_band", "face_band")]
    return [list(c) for c in derived if c not in reserved] + [list(c) for c in dict.fromkeys(reserved)]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--frame", action="store_true")
    ap.add_argument("--palette", type=int)
    ap.add_argument("--write", action="store_true")
    a = ap.parse_args()
    if "reference" in json.loads(_char_path(a.creature).read_text()):
        prov = cut(a.creature)
        print(json.dumps({d: v["size"] for d, v in prov["views"].items()}))
        if a.frame:
            frame_views(a.creature, prov)
    elif a.frame:
        raise SystemExit(f"{a.creature}: --frame needs a character.json \"reference\" sheet")
    if a.palette:
        palette = derive_palette(a.creature, a.palette)
        print(json.dumps(palette))
        if a.write:
            path = _char_path(a.creature)
            raw = path.read_text()
            char = json.loads(raw)
            char["palette"] = palette
            char["palette_note"] = (f"creature_reference.py --palette {a.palette}: frequency-weighted median cut of "
                                    "the cut reference views + the reserved bands")
            # keep the file's own encoding style (escaped or literal non-ASCII) so a rewrite stays a small diff
            path.write_text(json.dumps(char, indent=1, ensure_ascii=raw.isascii()) + "\n")


if __name__ == "__main__":
    sys.exit(main())
