#!/usr/bin/env python3
"""Hand-drawn-style pixel-art ground tiles, 256x256, seamless.

The pack's iso cube tops are soft and flat once un-warped. These tiles keep
the pack's colours but are drawn as real pixel art: limited palette (<= 16),
hard edges, no anti-aliasing, tone patches with a darker lower-right rim
(light from the upper left), plus biome detail stamps (grass tufts, flowers,
pebbles, sand ripples, flagstones with mortar, snow drifts, moss, magic
cracks). Every noise and Voronoi lookup wraps at 256 px, so tiles repeat
without seams. One tile covers 8 m (32 px per metre).

A second, mostly transparent 256 px overlay per biome carries larger, rarer
motifs (flower groups, clover, dirt patches with pebbles, moss, cracks,
reeds, ice sheets, crystals), kept away from the tile edge. The terrain
shader rotates, mirrors or hides it per 8 m block, so repeats stop lining up.

Output: game/assets/runtime/world/pack/terrain/<biome>_top.png and
<biome>_overlay.png
Usage: python3 tools/tile_pack/terrain_art.py
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/runtime/world/pack/terrain"
SIZE = 256

PALETTES = {
    # Grass: cooler and less glaring than the pack's lime (user 2026-09-27,
    # to sit with the C+ props' teal greens); was 2f4a1f/4c7327/66922f/80ad39/a4cc4e.
    "grass": {"outline": "263f22", "shade": "3f6530", "base": "55803a", "light": "6c9745", "high": "8cb45a",
              "flower": ["f1efd6", "f3c64a", "c77ad6"], "stone": ["5d594b", "8a8470", "b3ad96"]},
    "desert": {"outline": "8a5a2c", "shade": "b77e40", "base": "d49b55", "light": "e6b46e", "high": "f2cf93",
               "flower": ["f7e7c2"], "stone": ["6e5a44", "9b8266", "c4ad8a"]},
    "snow": {"outline": "7f93bb", "shade": "a9bbdd", "base": "cbd8ee", "light": "e2eaf8", "high": "f6f9fe",
             "flower": ["ffffff"], "stone": ["5c6478", "858ea3", "aab2c4"]},
    "stone": {"outline": "34323c", "shade": "5f5d69", "base": "7b7985", "light": "96949f", "high": "b5b3bd",
              "moss": ["4d6b2c", "6b8a3a"], "stone": ["34323c", "5f5d69", "96949f"]},
    "swamp": {"outline": "26280f", "shade": "444619", "base": "5b5d22", "light": "6f7a2c", "high": "8b9a3a",
              "wet": ["2c3d33", "3f5b4a"], "stone": ["3e3b2c", "5f5a44", "807a60"]},
    "beach": {"outline": "a07a4a", "shade": "d2b27a", "base": "e6cc96", "light": "f0dcad", "high": "f8ecc9",
              "flower": ["ffffff"], "stone": ["7a6a55", "a8977c", "d0c2a4"]},
    "magic": {"outline": "1b1233", "shade": "33265e", "base": "4a3a82", "light": "6250a3", "high": "7d6bc0",
              "glow": ["2bb8ee", "7ff4ff"], "stone": ["1b1233", "33265e", "6250a3"]},
}


def rgb(hex_colour: str) -> tuple[int, int, int]:
    return tuple(int(hex_colour[i:i + 2], 16) for i in (0, 2, 4))


def hashed(x: int, y: int, salt: int) -> float:
    """Deterministic value in [0, 1) for integer lattice points."""
    h = (x * 374761393 + y * 668265263 + salt * 144269504) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFF) / float(0x1000000)


def value_noise(x: float, y: float, cells: int, salt: int) -> float:
    """Periodic smooth value noise: `cells` lattice cells across the tile."""
    fx, fy = x / SIZE * cells, y / SIZE * cells
    x0, y0 = math.floor(fx), math.floor(fy)
    tx, ty = fx - x0, fy - y0
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)

    def at(ix: int, iy: int) -> float:
        return hashed(ix % cells, iy % cells, salt)

    top = at(x0, y0) * (1 - tx) + at(x0 + 1, y0) * tx
    bottom = at(x0, y0 + 1) * (1 - tx) + at(x0 + 1, y0 + 1) * tx
    return top * (1 - ty) + bottom * ty


def fbm(x: float, y: float, salt: int, base_cells: int = 4, octaves: int = 3) -> float:
    total, weight, norm = 0.0, 1.0, 0.0
    for octave in range(octaves):
        total += value_noise(x, y, base_cells << octave, salt + octave * 17) * weight
        norm += weight
        weight *= 0.5
    return total / norm


class Canvas:
    def __init__(self, fill: tuple[int, int, int]):
        self.px = [[fill] * SIZE for _ in range(SIZE)]

    def get(self, x: int, y: int) -> tuple[int, int, int]:
        return self.px[y % SIZE][x % SIZE]

    def set(self, x: int, y: int, colour: tuple[int, int, int]) -> None:
        self.px[y % SIZE][x % SIZE] = colour

    def image(self) -> Image.Image:
        image = Image.new("RGB", (SIZE, SIZE))
        image.putdata([c for row in self.px for c in row])
        return image


def toned(palette: dict, salt: int, scale: int = 4, bias: float = 0.0,
          cuts: tuple[float, float] = (0.42, 0.6)) -> tuple[Canvas, list[list[int]]]:
    """Tone patches (shade/base/light) with a darker lower-right rim."""
    tones = [rgb(palette["shade"]), rgb(palette["base"]), rgb(palette["light"])]
    level = [[0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            n = fbm(x, y, salt, scale) + bias
            level[y][x] = 0 if n < cuts[0] else (1 if n < cuts[1] else 2)
    canvas = Canvas(tones[1])
    for y in range(SIZE):
        for x in range(SIZE):
            own = level[y][x]
            colour = tones[own]
            # Rim: a pixel just below-right of a lighter patch takes the shade,
            # a pixel just above-left of a darker patch takes the highlight.
            if level[(y - 1) % SIZE][(x - 1) % SIZE] > own:
                colour = rgb(palette["shade"]) if own > 0 else rgb(palette["outline"])
            elif own == 2 and level[(y + 1) % SIZE][(x + 1) % SIZE] < own:
                colour = rgb(palette["high"])
            canvas.set(x, y, colour)
    return canvas, level


def stamp(canvas: Canvas, x: int, y: int, rows: list[str], colours: dict[str, tuple[int, int, int]]) -> None:
    for dy, row in enumerate(rows):
        for dx, key in enumerate(row):
            if key != ".":
                canvas.set(x + dx, y + dy, colours[key])


TUFTS = [
    ["L...L", ".L.L.", ".LSL.", "..S.."],
    ["..L..", "L.L.L", ".LSL.", "..S.."],
    [".L.L", "L.L.", ".SL.", "..S."],
    ["L..L.", ".L.L.", "..S.."],
]
PEBBLE = [".OO.", "OLBO", "OBBO", ".OO."]
FLOWER = [".O.", "OFO", ".O."]


def scatter(canvas: Canvas, count: int, salt: int, draw) -> None:
    for index in range(count):
        x = int(hashed(index, 1, salt) * SIZE)
        y = int(hashed(index, 2, salt) * SIZE)
        draw(x, y, hashed(index, 3, salt))


LEAVES = [["LL", ".S"], [".L", "LS"], ["L.", "LS"], ["LLS"]]


# Blade carpet (user 2026-09-28, iso pixel-art references): the tile is a
# dense carpet of upright blade tufts, drawn on the ground's screen-aligned
# texel grid (terrain_top.gdshader), so blades stand up on screen. Rows are
# drawn back to front, lower tufts overlap the ones above. The palette stays
# the calm Duskroot grass (user choice); tone patches decide which tones a
# tuft uses. Was: flat tone patches with sparse tuft clusters.
GRASS_STEP = (8, 5)        # clump grid (x, y) in px, jittered


def grass(palette: dict, salt: int) -> Canvas:
    canvas, level = toned(palette, salt, 3, 0.0, (0.3, 0.7))
    outline, shade, base, light, high = (rgb(palette[k]) for k in ("outline", "shade", "base", "light", "high"))
    # Per tone patch: (gap, foot, body, upper, tip); dark patches a tone lower.
    ramps = [(outline, shade, shade, base, light), (outline, shade, base, light, light),
             (shade, shade, base, light, high)]
    for y in range(SIZE):
        for x in range(SIZE):
            canvas.set(x, y, ramps[level[y][x]][0])
    step_x, step_y = GRASS_STEP
    for gy in range(0, SIZE, step_y):
        shift = (gy // step_y % 2) * step_x // 2
        for gx in range(0, SIZE, step_x):
            cx = gx + shift + int((hashed(gx, gy, salt + 22) - 0.5) * 4)
            cy = gy + int(hashed(gx, gy, salt + 23) * 3)
            _, foot, body, upper, tip = ramps[level[cy % SIZE][cx % SIZE]]
            half = 3 + int(hashed(gx, gy, salt + 24) * 2)
            tall = 6 + int(hashed(gx, gy, salt + 25) * 4)
            # A fan of blades from a rounded foot: tallest in the middle,
            # jagged tips, the sides lean out.
            for dx in range(-half, half + 1):
                side = dx / (half + 0.5)
                root = cy - round(1.5 * (1.0 - side * side))
                length = max(2, round(tall * (1.0 - 0.6 * side * side) * (0.6 + 0.4 * hashed(cx + dx, cy, salt + 26))))
                for k in range(length):
                    t = k / max(1, length - 1)
                    colour = foot if t < 0.3 else (body if t < 0.6 else (upper if t < 0.9 else tip))
                    canvas.set(cx + dx + round(side * k * 0.4), root - k, colour)
    flowers = palette["flower"]
    scatter(canvas, 14, salt + 2, lambda x, y, r: stamp(canvas, x, y, FLOWER,
            {"O": outline, "F": rgb(flowers[int(r * len(flowers))])}))
    stones = palette["stone"]
    scatter(canvas, 6, salt + 3, lambda x, y, r: stamp(canvas, x, y, PEBBLE,
            {"O": rgb(stones[0]), "B": rgb(stones[1]), "L": rgb(stones[2])}))
    return canvas


def desert(palette: dict, salt: int) -> Canvas:
    canvas, _ = toned(palette, salt, 3, 0.05)
    # Wind ripples: wavy 1 px dark lines with a light line above, periodic.
    for y in range(SIZE):
        for x in range(SIZE):
            wave = 5.0 * math.sin(2 * math.pi * x / SIZE * 2) + 3.0 * math.sin(2 * math.pi * (x + y) / SIZE * 3)
            phase = (y + wave) % 16.0
            if phase < 1.0 and fbm(x, y, salt + 9, 4, 2) > 0.38:
                canvas.set(x, y, rgb(palette["shade"]))
            elif 1.0 <= phase < 2.0 and fbm(x, y, salt + 9, 4, 2) > 0.38:
                canvas.set(x, y, rgb(palette["high"]))
    stones = palette["stone"]
    scatter(canvas, 14, salt + 3, lambda x, y, r: stamp(canvas, x, y, PEBBLE if r > 0.4 else [".O.", "OBL", ".O."],
            {"O": rgb(stones[0]), "B": rgb(stones[1]), "L": rgb(stones[2])}))
    return canvas


def snow(palette: dict, salt: int) -> Canvas:
    canvas, _ = toned(palette, salt, 3, 0.1)
    sparkle = rgb(palette["flower"][0])
    for index in range(60):
        x = int(hashed(index, 1, salt + 5) * SIZE)
        y = int(hashed(index, 2, salt + 5) * SIZE)
        canvas.set(x, y, sparkle)
        if hashed(index, 3, salt + 5) < 0.25:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                canvas.set(x + dx, y + dy, rgb(palette["light"]))
    stones = palette["stone"]
    scatter(canvas, 5, salt + 3, lambda x, y, r: stamp(canvas, x, y, [".OO.", "OBLO", ".OO."],
            {"O": rgb(stones[0]), "B": rgb(stones[1]), "L": rgb(stones[2])}))
    return canvas


def voronoi(x: int, y: int, cells: int, salt: int) -> tuple[float, float, tuple[int, int]]:
    """Periodic jittered-grid Voronoi: nearest, second nearest, owner cell."""
    size = SIZE / cells
    cx, cy = int(x // size), int(y // size)
    best, second, owner = 1e9, 1e9, (0, 0)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            gx, gy = cx + ox, cy + oy
            wx, wy = gx % cells, gy % cells
            px = (gx + 0.15 + 0.7 * hashed(wx, wy, salt)) * size
            py = (gy + 0.15 + 0.7 * hashed(wx, wy, salt + 1)) * size
            d = math.hypot(x - px, y - py)
            if d < best:
                best, second, owner = d, best, (wx, wy)
            elif d < second:
                second = d
    return best, second, owner


def flagstones(palette: dict, salt: int, cells: int, accents: list[str], glow: bool) -> Canvas:
    canvas = Canvas(rgb(palette["base"]))
    owners = [[(0, 0)] * SIZE for _ in range(SIZE)]
    mortar = [[False] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            best, second, owner = voronoi(x, y, cells, salt)
            owners[y][x] = owner
            mortar[y][x] = second - best < 2.2
    tones = [rgb(palette["shade"]), rgb(palette["base"]), rgb(palette["light"])]
    for y in range(SIZE):
        for x in range(SIZE):
            if mortar[y][x]:
                colour = rgb(palette["outline"])
                if glow and hashed(*owners[y][x], salt + 7) < 0.35:
                    colour = rgb(accents[1] if (x + y) % 7 == 0 else accents[0])
                canvas.set(x, y, colour)
                continue
            tone = tones[int(hashed(*owners[y][x], salt + 3) * 3)]
            colour = tone
            # Bevel: highlight right below/right of mortar on the upper-left,
            # shade next to mortar on the lower-right.
            if mortar[(y - 1) % SIZE][x] or mortar[y][(x - 1) % SIZE]:
                colour = rgb(palette["high"])
            elif mortar[(y + 1) % SIZE][x] or mortar[y][(x + 1) % SIZE]:
                colour = rgb(palette["shade"]) if tone != tones[0] else rgb(palette["outline"])
            elif fbm(x, y, salt + 11, 8, 2) > 0.66:
                colour = tones[max(0, tones.index(tone) - 1)] if tone in tones else tone
            canvas.set(x, y, colour)
    if not glow:
        moss = [rgb(c) for c in accents]
        for y in range(SIZE):
            for x in range(SIZE):
                n = fbm(x, y, salt + 21, 3, 3)
                if n > 0.7 and not mortar[y][x]:
                    canvas.set(x, y, moss[1] if n > 0.74 else moss[0])
    else:
        sparkle = rgb(accents[1])
        for index in range(26):
            canvas.set(int(hashed(index, 1, salt + 9) * SIZE), int(hashed(index, 2, salt + 9) * SIZE), sparkle)
    return canvas


def swamp(palette: dict, salt: int) -> Canvas:
    canvas, _ = toned(palette, salt, 5)
    wet = [rgb(c) for c in palette["wet"]]
    for y in range(SIZE):
        for x in range(SIZE):
            n = fbm(x, y, salt + 31, 6, 2)
            if n > 0.66:
                canvas.set(x, y, wet[0] if n > 0.7 else wet[1])
    colours = {"L": rgb(palette["high"]), "S": rgb(palette["outline"])}
    scatter(canvas, 150, salt + 1, lambda x, y, r: stamp(canvas, x, y, TUFTS[int(r * len(TUFTS))], colours))
    return canvas


def blob(canvas: "Overlay", cx: int, cy: int, radius: float, salt: int, fill: tuple, outline: tuple,
         high: tuple | None = None) -> None:
    """Irregular filled patch with a 1 px outline and an upper-left highlight."""
    inside = set()
    r = int(radius) + 3
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            angle = math.atan2(dy, dx)
            edge = radius * (1.0 + 0.25 * math.sin(3 * angle + salt) + 0.12 * math.sin(5 * angle + salt * 2))
            if dx * dx + dy * dy <= edge * edge:
                inside.add((dx, dy))
    for dx, dy in inside:
        colour = fill
        if any((dx + ox, dy + oy) not in inside for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            colour = outline
        elif high is not None and (dx - 1, dy - 1) not in inside:
            colour = high
        canvas.set(cx + dx, cy + dy, colour)


class Overlay(Canvas):
    """RGBA canvas; untouched pixels stay transparent."""

    def __init__(self):
        self.px = [[None] * SIZE for _ in range(SIZE)]

    def image(self) -> Image.Image:
        image = Image.new("RGBA", (SIZE, SIZE))
        image.putdata([(c + (255,)) if c else (0, 0, 0, 0) for row in self.px for c in row])
        return image


def overlay(biome: str, palette: dict, salt: int) -> Overlay:
    canvas = Overlay()
    out = rgb(palette["outline"])
    stones = [rgb(c) for c in palette["stone"]]
    # Motifs keep a margin from the tile edge: the shader rotates/mirrors the
    # overlay per 8 m block, which must never cut a motif in half.
    margin = 22
    spots = [(margin + int(hashed(i, 1, salt) * (SIZE - 2 * margin)), margin + int(hashed(i, 2, salt) * (SIZE - 2 * margin)),
              hashed(i, 3, salt)) for i in range(40)]
    pebble = {"O": stones[0], "B": stones[1], "L": stones[2]}
    if biome in ("grass", "swamp", "beach", "desert"):
        # Dirt/wet patches with pebbles.
        fill = {"grass": "7a5a36", "swamp": "2c3d33", "beach": "c9ab78", "desert": "b77e40"}[biome]
        for x, y, r in spots[:4]:
            blob(canvas, x, y, 6 + r * 6, salt + x, rgb(fill), out, None)
            for k in range(3):
                stamp(canvas, x - 4 + k * 4, y - 2 + (k % 2) * 3, PEBBLE if k == 1 else [".O.", "OBL", ".O."], pebble)
    if biome == "grass":
        flowers = [rgb(c) for c in palette["flower"]]
        for x, y, r in spots[4:12]:
            colour = flowers[int(r * len(flowers))]
            for k in range(7):
                fx = x + int((hashed(k, x, salt) - 0.5) * 24)
                fy = y + int((hashed(k, y, salt) - 0.5) * 18)
                stamp(canvas, fx, fy, FLOWER, {"O": out, "F": colour})
        for x, y, r in spots[12:16]:   # clover
            for k in range(5):
                blob(canvas, x + int((hashed(k, 7, x) - 0.5) * 14), y + int((hashed(k, 8, y) - 0.5) * 10), 2.2, k,
                     rgb(palette["high"]), rgb(palette["shade"]), None)
        for x, y, r in spots[18:23]:   # tall grass clumps (fewer, larger)
            stamp(canvas, x, y, ["L..L..L", ".L.L.L.", ".LLLLL.", "LSLSLSL", ".SSSSS."],
                  {"L": rgb(palette["light"]), "S": rgb(palette["shade"])})
    elif biome == "desert":
        for x, y, r in spots[4:10]:   # dry grass tufts
            stamp(canvas, x, y, ["Y.Y.Y", ".YYY.", "..S.."], {"Y": rgb("c9b25a"), "S": out})
        for x, y, r in spots[10:14]:  # cracks
            cx, cy = x, y
            for k in range(14):
                canvas.set(cx, cy, out)
                cx += 1
                cy += 1 if hashed(k, x, salt) < 0.4 else (-1 if hashed(k, y, salt) < 0.2 else 0)
    elif biome == "snow":
        for x, y, r in spots[:5]:     # ice sheets
            blob(canvas, x, y, 5 + r * 5, salt + y, rgb("b9dcf0"), rgb("8fb4d8"), rgb("eaf6ff"))
        for x, y, r in spots[5:10]:   # rock tips
            stamp(canvas, x, y, [".OO.", "OLBO", "OBBO"], pebble)
    elif biome == "stone":
        moss = [rgb(c) for c in palette["moss"]]
        for x, y, r in spots[:5]:
            blob(canvas, x, y, 4 + r * 4, salt + x, moss[1], moss[0], None)
        for x, y, r in spots[5:11]:
            for k in range(10):
                canvas.set(x + k, y + (k // 3), out)
    elif biome == "swamp":
        for x, y, r in spots[4:12]:   # reeds
            for k in range(4):
                h = 5 + int(hashed(k, x, salt) * 4)
                for j in range(h):
                    canvas.set(x + k * 2, y - j, rgb("8b9a3a") if j > h - 2 else rgb("4f5a22"))
    elif biome == "magic":
        glow = [rgb(c) for c in palette["glow"]]
        for x, y, r in spots[:6]:     # crystals
            stamp(canvas, x, y, ["..O..", ".OGO.", "OGHGO", ".OGO.", "..O.."], {"O": out, "G": glow[0], "H": glow[1]})
    elif biome == "beach":
        for x, y, r in spots[4:14]:   # shells
            stamp(canvas, x, y, [".OO", "OWO", ".O."], {"O": rgb("b7967a"), "W": rgb("fbf1e4")})
    return canvas


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    builders = {
        "grass": lambda p: grass(p, 101),
        "beach": lambda p: desert(p, 707),
        "desert": lambda p: desert(p, 202),
        "snow": lambda p: snow(p, 303),
        "stone": lambda p: flagstones(p, 404, 9, p["moss"], False),
        "swamp": lambda p: swamp(p, 505),
        "magic": lambda p: flagstones(p, 606, 8, p["glow"], True),
    }
    for biome, build in builders.items():
        image = build(PALETTES[biome]).image()
        colours = len(set(image.get_flattened_data()))
        image.save(OUT / f"{biome}_top.png")
        overlay(biome, PALETTES[biome], 900 + len(biome)).image().save(OUT / f"{biome}_overlay.png")
        print(f"{biome}_top.png + overlay {image.size} colours={colours}")


if __name__ == "__main__":
    main()
