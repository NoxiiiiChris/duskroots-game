#!/usr/bin/env python3
"""The title scene's parts (user 2026-10-15): the user's ChatGPT pictures of
the title mockup (`sources/`) cut to real pixel art at one art pixel per book
pixel, for the scene round the codex on the title (TitleScene).

    python3 tools/title_scene/title_scene_parts.py            # review sheet: build/title_scene/
    python3 tools/title_scene/title_scene_parts.py --export   # runtime folder (after the user's review)
    python3 tools/title_scene/title_scene_parts.py --check    # the runtime folder matches the pictures

Real pixel art (user 2026-10-15): every part is sampled at its picture's own
pixel grid or coarser (altar ~4, islands ~6 source pixels per art pixel),
never finer; an art pixel is the median of its cell's middle; one palette for
every part (weighted k-means in Lab over the body colours plus fixed ramps:
the book's rune cyan, the windows' warm light, the waterfalls' violet, the
book's outline); hard alpha, the magenta key and its fringe dropped, glows
kept to their cores, low-contrast lone specks cleaned, one outline colour
round every silhouette. Every part gets a mask (`<part>_mask.png`): red the
rune light, green the water, blue the lit windows; the title pulses the
runes and lets the water flow by it.

The export is a version folder with an index (`parts_export.write` of the
HUD parts: sizes, sha256 of the pictures and the parts, a dated backup
outside game/); a changed part is the next version.
"""
from __future__ import annotations

import colorsys
import math
import statistics
import sys
from collections import Counter
from functools import lru_cache
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/ability_icons"))
import parts_export  # noqa: E402

SOURCES = HERE / "sources"
RUNTIME = ROOT / "game/assets/runtime/ui/title_scene/v1"
REVIEW = ROOT / "build/title_scene"
ARCHIVE = parts_export.ARCHIVE
# Part -> (picture, art width): each near its picture's own grid or coarser.
SINGLE = {"altar": ("altar.png", 300), "island_left": ("island_waterfall.png", 200),
          "island_right": ("island_aqueduct.png", 220)}
# Sheets of several parts side by side: (part prefix, picture, art pixels per picture pixel).
SHEETS = (("stone", "rune_stones.png", 0.105), ("pillars", "rock_pillars.png", 0.24))
SHEET_GAP = 12            # picture columns of key between two parts of a sheet
INNER = 0.7               # a cell votes with its middle (this share of its width)
BODY_TONES = 26           # palette size of everything that does not glow
KMEANS_ROUNDS = 24
BIN_SHIFT = 2             # body colours are binned to 6 bits per channel for the palette
OUTLINE = (5, 9, 24)      # the book's outline (codex.json post.outline)
# Fixed ramps: the book's rune levels (codex.json palette rune), the windows'
# warm light, the waterfalls' violet (sampled from the island pictures).
CYAN = [(44, 150, 146), (63, 201, 184), (143, 240, 224), (214, 255, 246)]
WARM = [(196, 112, 56), (255, 176, 86), (255, 222, 150)]
WATER = [(92, 60, 180), (140, 96, 238), (196, 170, 250), (246, 232, 255)]
GLOW_SHARE = 0.2          # a cell takes its glow when glowing pixels are at least this share of it
SPECK_CONTRAST = 34       # a lone pixel this close to its surround (luma) is noise
SPECK_PASSES = 2
KEY_HIGH, KEY_LOW = 150, 110
FRINGE_HUE = (0.79, 0.92)  # the key's blend into the art: magenta hues ...
FRINGE_SAT, FRINGE_VALUE = 0.5, 0.35  # ... this saturated and bright
WATER_HUE = (0.68, 0.79)
WATER_SAT, WATER_VALUE = 0.3, 0.8
FOAM = 215                # a water streak's white: every channel above this
MASK = {"cyan": (255, 0, 0), "water": (0, 255, 0), "warm": (0, 0, 255)}
SHEET_ZOOM = 3
SHEET_WIDTH = 2000
SHEET_GROUND = (14, 12, 28, 255)
NEIGHBOURS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def hsv(c: tuple) -> tuple:
    return colorsys.rgb_to_hsv(*(v / 255.0 for v in c[:3]))


def keyed(c: tuple) -> bool:
    """The magenta key or its blend into the art (the fringe)."""
    r, g, b = c[:3]
    if r > KEY_HIGH and b > KEY_HIGH and g < KEY_LOW:
        return True
    h, s, v = hsv(c)
    return FRINGE_HUE[0] <= h <= FRINGE_HUE[1] and s > FRINGE_SAT and v > FRINGE_VALUE


def cyan(c: tuple) -> bool:
    r, g, b = c[:3]
    return g > 150 and b > 150 and r < 140


def warm(c: tuple) -> bool:
    r, g, b = c[:3]
    return r > 200 and g > 140 and b < 120


def water(c: tuple) -> bool:
    h, s, v = hsv(c)
    return (WATER_HUE[0] <= h <= WATER_HUE[1] and s > WATER_SAT and v > WATER_VALUE) or (min(c[:3]) > FOAM and c[2] >= c[1])


def luma(c: tuple) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


@lru_cache(maxsize=None)
def lab(c: tuple) -> tuple:
    def lin(v: float) -> float:
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(v) for v in c[:3])
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089

    def f(t: float) -> float:
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))


def distance(a: tuple, b: tuple) -> float:
    return sum((u - v) ** 2 for u, v in zip(lab(a), lab(b)))


def nearest(c: tuple, palette: list) -> tuple:
    return min(palette, key=lambda p: distance(p, c))


def key_mask(picture: Image.Image) -> Image.Image:
    mask = Image.new("L", picture.size, 0)
    px, mp = picture.load(), mask.load()
    for y in range(picture.height):
        for x in range(picture.width):
            if not keyed(px[x, y]):
                mp[x, y] = 255
    return mask


def columns(mask: Image.Image, box: tuple) -> list:
    """The runs of columns with art in them, split by SHEET_GAP empty columns."""
    x0, y0, x1, y1 = box
    filled = [mask.crop((x, y0, x + 1, y1)).getbbox() is not None for x in range(x0, x1)]
    runs, start, empty = [], None, 0
    for i, full in enumerate(filled):
        if full:
            if start is None:
                start = i
            empty = 0
        elif start is not None:
            empty += 1
            if empty >= SHEET_GAP:
                runs.append((x0 + start, x0 + i - empty + 1))
                start, empty = None, 0
    if start is not None:
        runs.append((x0 + start, x1))
    return runs


def cells(picture: Image.Image, box: tuple, width: int) -> dict:
    """The part's art pixels: (x, y) -> (kind, colour); key cells left out."""
    part = picture.crop(box)
    height = max(1, round(part.height * width / part.width))
    sx, sy = part.width / width, part.height / height
    px = part.load()
    out = {}
    for y in range(height):
        for x in range(width):
            x0, x1, y0, y1 = x * sx, (x + 1) * sx, y * sy, (y + 1) * sy
            whole = [px[i, j] for j in range(int(y0), max(int(y0) + 1, int(y1))) for i in range(int(x0), max(int(x0) + 1, int(x1)))]
            if sum(keyed(c) for c in whole) * 2 >= len(whole):
                continue
            glows = [c for c in whole if cyan(c) or warm(c)]
            if len(glows) >= GLOW_SHARE * len(whole):
                brightest = max(glows, key=luma)
                out[x, y] = ("cyan" if cyan(brightest) else "warm", brightest)
                continue
            wet = [c for c in whole if water(c)]
            if len(wet) * 2 >= len(whole):
                out[x, y] = ("water", tuple(int(statistics.median(c[k] for c in wet)) for k in range(3)))
                continue
            mx, my = (x1 - x0) * (1 - INNER) / 2, (y1 - y0) * (1 - INNER) / 2
            middle = [px[i, j] for j in range(int(y0 + my), max(int(y0 + my) + 1, int(y1 - my)))
                      for i in range(int(x0 + mx), max(int(x0 + mx) + 1, int(x1 - mx)))]
            body = [c for c in middle if not keyed(c)] or [c for c in whole if not keyed(c)]
            out[x, y] = ("body", tuple(int(statistics.median(c[k] for c in body)) for k in range(3)))
    return {"size": (width, height), "cells": out}


def body_palette(parts: dict) -> list:
    """k-means in Lab over the binned body colours, each bin weighted by the
    square root of its count (rare highlights keep a tone of their own),
    started from a median cut."""
    bins = Counter(tuple(v >> BIN_SHIFT for v in c) for part in parts.values()
                   for kind, c in part["cells"].values() if kind == "body")
    half = 1 << (BIN_SHIFT - 1)
    points = [(tuple((v << BIN_SHIFT) + half for v in key), math.sqrt(n)) for key, n in sorted(bins.items())]
    labs = [lab(c) for c, _ in points]
    strip = Image.new("RGB", (len(points), 1))
    strip.putdata([c for c, _ in points])
    quant = strip.quantize(colors=BODY_TONES, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    flat = quant.getpalette()[:BODY_TONES * 3]
    centres = [lab(tuple(flat[i:i + 3])) for i in range(0, len(flat), 3)]
    groups: dict = {}
    for _ in range(KMEANS_ROUNDS):
        groups = {}
        for (c, w), at in zip(points, labs):
            k = min(range(len(centres)), key=lambda i: sum((u - v) ** 2 for u, v in zip(centres[i], at)))
            groups.setdefault(k, []).append((c, w, at))
        centres = [tuple(sum(w * at[j] for _, w, at in members) / sum(w for _, w, _ in members) for j in range(3))
                   for _, members in sorted(groups.items())]
    palette = []
    for _, members in sorted(groups.items()):
        weight = sum(w for _, w, _ in members)
        palette.append(tuple(int(round(sum(w * c[j] for c, w, _ in members) / weight)) for j in range(3)))
    return sorted(set(palette), key=luma)


def render(part: dict, body: list) -> tuple[Image.Image, Image.Image]:
    """The part's art and its mask on the shared palette, cleaned."""
    w, h = part["size"]
    art = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mask = Image.new("RGB", (w, h), (0, 0, 0))
    ramps = {"cyan": CYAN, "warm": WARM, "water": WATER}
    glow = set()
    for (x, y), (kind, c) in part["cells"].items():
        art.putpixel((x, y), nearest(c, ramps.get(kind, body)) + (255,))
        if kind in ramps:
            glow.add((x, y))
            mask.putpixel((x, y), MASK[kind])
    clean(art, glow)
    alpha = art.getchannel("A")
    # Opaque RGBA: the parts' check compares every image as RGBA.
    return art, Image.composite(mask, Image.new("RGB", (w, h)), alpha).convert("RGBA")


def clean(art: Image.Image, glow: set) -> None:
    w, h = art.size
    px = art.load()
    # Low-contrast specks: a lone pixel whose 4 neighbours mostly share a colour close to it.
    for _ in range(SPECK_PASSES):
        changes = {}
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = px[x, y]
                if not c[3] or (x, y) in glow:
                    continue
                near = [px[x + dx, y + dy] for dx, dy in NEIGHBOURS]
                if any(n == c for n in near) or not all(n[3] for n in near):
                    continue
                top = max(set(near), key=near.count)
                if near.count(top) >= 3 and abs(luma(top) - luma(c)) < SPECK_CONTRAST:
                    changes[x, y] = top
        for at, c in changes.items():
            px[at] = c
    # Alpha specks: a lone opaque pixel goes.
    for y in range(h):
        for x in range(w):
            near = [px[x + dx, y + dy][3] if 0 <= x + dx < w and 0 <= y + dy < h else 0 for dx, dy in NEIGHBOURS]
            if px[x, y][3] and not any(near) and (x, y) not in glow:
                px[x, y] = (0, 0, 0, 0)
    # One outline colour on every silhouette pixel that does not glow.
    edge = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] and (x, y) not in glow
            and any(not (0 <= x + dx < w and 0 <= y + dy < h) or not px[x + dx, y + dy][3] for dx, dy in NEIGHBOURS)]
    for at in edge:
        px[at] = OUTLINE + (255,)


def pictures() -> list[Path]:
    names = [file for file, _ in SINGLE.values()] + [file for _, file, _ in SHEETS]
    paths = [SOURCES / name for name in names]
    missing = [p.name for p in paths if not p.is_file()]
    if missing:
        parts_export.fail("missing pictures in tools/title_scene/sources: " + ", ".join(missing))
    return paths


def build() -> dict[str, Image.Image]:
    """Every part and its mask, name -> image."""
    parts = {}
    for name, (file, width) in SINGLE.items():
        picture = Image.open(SOURCES / file).convert("RGB")
        parts[name] = cells(picture, key_mask(picture).getbbox(), width)
    for prefix, file, scale in SHEETS:
        picture = Image.open(SOURCES / file).convert("RGB")
        mask = key_mask(picture)
        box = mask.getbbox()
        for k, (a, b) in enumerate(columns(mask, box)):
            sub = mask.crop((a, box[1], b, box[3])).getbbox()
            part_box = (a + sub[0], box[1] + sub[1], a + sub[2], box[1] + sub[3])
            parts[f"{prefix}_{k}"] = cells(picture, part_box, max(4, round((part_box[2] - part_box[0]) * scale)))
    body = body_palette(parts)
    built = {}
    for name, part in parts.items():
        built[name], built[f"{name}_mask"] = render(part, body)
    return built


def review(built: dict[str, Image.Image]) -> Path:
    REVIEW.mkdir(parents=True, exist_ok=True)
    arts = [image for name, image in built.items() if not name.endswith("_mask")]
    tiles = [a.resize((a.width * SHEET_ZOOM, a.height * SHEET_ZOOM), Image.Resampling.NEAREST) for a in arts]
    sheet = Image.new("RGBA", (SHEET_WIDTH, sum(t.height for t in tiles) + 10 * len(tiles)), SHEET_GROUND)
    x, y, row = 10, 10, 0
    for tile in tiles:
        if x + tile.width > SHEET_WIDTH:
            x, y, row = 10, y + row + 10, 0
        sheet.alpha_composite(tile, (x, y))
        x += tile.width + 10
        row = max(row, tile.height)
    path = REVIEW / "title_parts_3x.png"
    sheet.crop((0, 0, SHEET_WIDTH, y + row + 10)).convert("RGB").save(path)
    return path


def main() -> None:
    sources = pictures()
    built = build()
    if "--check" in sys.argv:
        parts_export.check(RUNTIME, sources[0], built, tuple(sources[1:]))
        return
    if "--export" in sys.argv:
        parts_export.write(RUNTIME, sources[0], built, ARCHIVE, "title_scene", tuple(sources[1:]))
        return
    print("title scene: review", review(built).relative_to(ROOT))


if __name__ == "__main__":
    main()
