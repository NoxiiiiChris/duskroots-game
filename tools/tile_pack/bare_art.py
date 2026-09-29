#!/usr/bin/env python3
"""Natural rock ground and bare ground tiles (A4.7, alpha-plan §3.2).

Same rules as terrain_art.py (256 px seamless pixel art over 8 m, limited
palette, hard edges, light from the upper left): what lies under the cover.

  rock      mountain ground instead of the pack's cobbles (terrain_art.py
            writes it as stone_top.png): calm tone patches of one rock mass,
            soft broken cracks, moss along some of them, loose stones
  scree     loose rock and gravel (stone bare ground: edges, trails)
  earth     bare soil under grass: tone patches, pebbles, root threads,
            a few stray blades
  forest    forest floor: dark soil with leaf drifts, needles, twigs, moss
            and roots
  snowrock  the rock ground showing through a thin snow cover (snow bare
            ground)
  mud       swamp bare ground: dark wet soil, puddles with glints, straws
  hardpan   desert bare ground: cracked dry crust with curled plate lips

The bare tiles (not rock) are built on natural variation (user 2026-09-29):
periodic Perlin fBm with a domain warp for the tone field, cut at exact area
shares with an ordered (Bayer) dither across the cuts, fine relief lit from
the upper left, and Gaussian sizes and clusters for stones, leaves and
needles.

The rock ground is written by terrain_art.py (stone_top.png).
Usage: python3 tools/tile_pack/bare_art.py [out_dir | --runtime]  (default:
artifacts/bare-ground/ for review; --runtime writes <name>_bare.png into the
terrain pack for TerrainPresenter's bare atlas)
"""
from __future__ import annotations

import bisect
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from terrain_art import PALETTES, PEBBLE, SIZE, Canvas, fbm, hashed, rgb, scatter, stamp, voronoi  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
RUNTIME = ROOT / "game/assets/runtime/world/pack/terrain"

BARE_PALETTES = {
    # Mountain rock: the cliff rock's cool greys (TerrainCliffRelief stone set).
    "rock": {"outline": "32303c", "shade": "625f6c", "base": "8a8794", "light": "adaab6", "high": "d3d0d8",
             "moss": ["4d6b2c", "6b8a3a"],
             "stones": [["32303c", "625f6c", "8a8794", "adaab6", "d3d0d8"],
                        ["35302c", "6b6259", "918675", "b5aa97", "d6cdbb"]]},
    "earth": {"outline": "3b2a1c", "shade": "5e4430", "base": "7a5a3c", "light": "94714c", "high": "b08c62",
              "stones": [["3b2a1c", "5d594b", "8a8470", "b3ad96", "d2ccb4"]], "root": ["4a3322", "6e5238"]},
    "forest": {"outline": "251a12", "shade": "3a2a1d", "base": "4e3a28", "light": "654c34", "high": "80623f",
               "leaves": [["5e3a1c", "8c5a2a", "b07a36"], ["8a4a1a", "c07428", "e0a048"],
                          ["4a5424", "6b7a32", "93a048"], ["6e2a1e", "a3452e", "c8644a"]],
               "root": ["2e2016", "5a4028", "7a5a3a"], "moss": ["2c3a1e", "3a4d27", "4d6232"],
               "needle": ["6e4a26", "9a6c3a"]},
    "snowrock": {"outline": "5c6478", "shade": "858ea3", "base": "aab2c4", "light": "cbd8ee", "high": "f6f9fe"},
    "mud": {"outline": "1d1f0e", "shade": "2f3318", "base": "414421", "light": "565a2c", "high": "6f7a3a",
            "wet": ["2c3d33", "3f5b4a", "8fb0a6"], "straw": ["7a763e", "a8a25a"]},
    "hardpan": {"outline": "8a5a2c", "shade": "a8743e", "base": "c08a4e", "light": "d4a265", "high": "e6bd84",
                "stones": [["7a4e26", "8a7a64", "a89880", "c8b89c", "e2d4b8"]]},
}
# The five-tone ramp every ground and stone uses, dark to light.
TONES = ("outline", "shade", "base", "light", "high")
# How far (px) a smooth noise bends the rock cracks (organic, not cells); share
# of the rock ground's crack network that shows; its tone patch cuts (few dark
# patches).
WARP = 14.0
ROCK_CRACK_SHARE = 0.45
ROCK_TONE_CUTS = (0.26, 0.66)
# Bare ground tone field: lattice cells of its first octave, octaves, fBm
# gain, domain warp (px) and the warp's own lattice; dither width across a
# tone cut (field standard deviations); share of pixels the fine relief
# lightens or darkens, and its lattice.
GROUND_CELLS = 3
GROUND_OCTAVES = 5
GAIN = 0.5
GROUND_WARP = 18.0
WARP_CELLS = 3
DITHER = 0.18
RELIEF = 0.07
RELIEF_CELLS = 12
# 4x4 ordered dither matrix.
BAYER = (0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5)
# Stone shading against the light from the upper left (unit vector, screen
# y down, z up): lit share cuts for high, light and base, else shade.
LIGHT = (-0.5774, -0.5774, 0.5774)
STONE_CUTS = (0.85, 0.6, 0.25)


# --- noise -----------------------------------------------------------------

def perlin(x: float, y: float, cells: int, salt: int) -> float:
    """Periodic Perlin gradient noise in [0, 1]: `cells` lattice cells across
    the tile, quintic fade."""
    fx, fy = x / SIZE * cells, y / SIZE * cells
    x0, y0 = math.floor(fx), math.floor(fy)
    tx, ty = fx - x0, fy - y0

    def dot(ix: int, iy: int, dx: float, dy: float) -> float:
        angle = hashed(ix % cells, iy % cells, salt) * math.tau
        return math.cos(angle) * dx + math.sin(angle) * dy

    u = tx * tx * tx * (tx * (tx * 6 - 15) + 10)
    v = ty * ty * ty * (ty * (ty * 6 - 15) + 10)
    top = dot(x0, y0, tx, ty) + (dot(x0 + 1, y0, tx - 1, ty) - dot(x0, y0, tx, ty)) * u
    bottom = dot(x0, y0 + 1, tx, ty - 1) + (dot(x0 + 1, y0 + 1, tx - 1, ty - 1) - dot(x0, y0 + 1, tx, ty - 1)) * u
    return 0.5 + (top + (bottom - top) * v) * math.sqrt(0.5)


def field(salt: int, cells: int, octaves: int, warp: float = 0.0) -> list[list[float]]:
    """Perlin fBm over the tile, optionally domain-warped by `warp` px."""
    grid = [[0.0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            wx, wy = float(x), float(y)
            if warp:
                wx += (perlin(x, y, WARP_CELLS, salt + 91) - 0.5) * 2.0 * warp
                wy += (perlin(x, y, WARP_CELLS, salt + 97) - 0.5) * 2.0 * warp
            total, weight, norm = 0.0, 1.0, 0.0
            for octave in range(octaves):
                total += perlin(wx, wy, cells << octave, salt + octave * 17) * weight
                norm += weight
                weight *= GAIN
            grid[y][x] = total / norm
    return grid


def cuts(grid: list[list[float]], shares: tuple[float, ...]) -> list[float]:
    """Field values that split the tile into the given area shares."""
    flat = sorted(v for row in grid for v in row)
    out, total = [], 0.0
    for share in shares[:-1]:
        total += share
        out.append(flat[min(int(total * len(flat)), len(flat) - 1)])
    return out


def levels(grid: list[list[float]], shares: tuple[float, ...], dither: float) -> list[list[int]]:
    """Level index per pixel with exact area shares; an ordered dither of
    `dither` standard deviations breaks each cut into a pixel transition."""
    values = [v for row in grid for v in row]
    mean = sum(values) / len(values)
    spread = math.sqrt(sum((v - mean) ** 2 for v in values) / len(values)) * dither
    bounds = cuts(grid, shares)
    first = next(i for i, share in enumerate(shares) if share > 0.0)
    out = [[0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            offset = ((BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16.0 - 0.5) * spread
            out[y][x] = max(first, bisect.bisect(bounds, grid[y][x] + offset))
    return out


def gauss(index: int, key: int, salt: int) -> float:
    """Deterministic standard normal value (Box-Muller)."""
    u1 = max(hashed(index, key, salt), 1e-6)
    u2 = hashed(index, key + 7919, salt)
    return math.sqrt(-2.0 * math.log(u1)) * math.cos(math.tau * u2)


def clustered(count: int, salt: int, clusters: int, spread: float) -> list[tuple[int, int, int]]:
    """`count` points (x, y, index): around `clusters` centres at a Gaussian
    spread (px); with no clusters, uniform."""
    points = []
    for index in range(count):
        if clusters:
            owner = int(hashed(index, 5, salt) * clusters)
            x = hashed(owner, 1, salt + 1) * SIZE + gauss(index, 1, salt) * spread
            y = hashed(owner, 2, salt + 1) * SIZE + gauss(index, 2, salt) * spread
        else:
            x, y = hashed(index, 1, salt) * SIZE, hashed(index, 2, salt) * SIZE
        points.append((int(x) % SIZE, int(y) % SIZE, index))
    return points


def drift(count: int, salt: int, density: list[list[float]], share: float) -> list[tuple[int, int, int]]:
    """Uniform candidates kept where the density field lies in its top
    `share`, thinning out toward the cut: drifts, not an even sprinkle."""
    cut = cuts(density, (1.0 - share, share))[0]
    top = max(v for row in density for v in row)
    points = []
    for x, y, index in clustered(count, salt, 0, 0.0):
        weight = (density[y][x] - cut) / max(top - cut, 1e-6)
        if weight > hashed(index, 9, salt): points.append((x, y, index))
    return points


# --- drawing ---------------------------------------------------------------

def ground(palette: dict, salt: int, shares: tuple[float, float, float, float, float]) -> Canvas:
    """Soil ground: a warped Perlin tone field in the five palette tones at
    exact area shares with dithered transitions, and fine relief (lighter
    where it faces the upper-left light, darker where it turns away)."""
    ramp = [rgb(palette[k]) for k in TONES]
    level = levels(field(salt, GROUND_CELLS, GROUND_OCTAVES, GROUND_WARP), shares, DITHER)
    bump = field(salt + 41, RELIEF_CELLS, 2)
    slope = [[bump[y][x] - bump[(y - 1) % SIZE][(x - 1) % SIZE] for x in range(SIZE)] for y in range(SIZE)]
    low, high = cuts(slope, (RELIEF, 1.0 - 2.0 * RELIEF, RELIEF))
    canvas = Canvas(ramp[2])
    for y in range(SIZE):
        for x in range(SIZE):
            own = level[y][x]
            if slope[y][x] >= high: own = min(own + 1, len(ramp) - 1)
            elif slope[y][x] < low: own = max(own - 1, 0)
            canvas.set(x, y, ramp[own])
    return canvas


def stone(canvas: Canvas, cx: int, cy: int, rx: float, ry: float, ramp: list, shadow: tuple | None) -> None:
    """One stone: an ellipse shaded by its surface normal against the light,
    an outline along its lower-right rim and a 1 px cast shadow."""
    reach = int(max(rx, ry)) + 1

    def inside(dx: int, dy: int) -> bool:
        return (dx / rx) ** 2 + (dy / ry) ** 2 <= 1.0

    if shadow is not None:
        for dy in range(-reach, reach + 2):
            for dx in range(-reach, reach + 2):
                if inside(dx - 1, dy - 1) and not inside(dx, dy): canvas.set(cx + dx, cy + dy, shadow)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            if not inside(dx, dy): continue
            nx, ny = dx / max(rx, 1.0), dy / max(ry, 1.0)
            nz = math.sqrt(max(0.0, 1.0 - nx * nx - ny * ny))
            lit = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
            tone = 4 if lit > STONE_CUTS[0] else (3 if lit > STONE_CUTS[1] else (2 if lit > STONE_CUTS[2] else 1))
            if not inside(dx + 1, dy + 1): tone = 0
            canvas.set(cx + dx, cy + dy, ramp[tone])


def stones(canvas: Canvas, palette: dict, points: list, mean: float, spread: float, limits: tuple[float, float],
           salt: int) -> None:
    """Stones at `points` with Gaussian radii (px), flattened by chance,
    drawn back to front so lower stones overlap the ones above."""
    ramps = [[rgb(c) for c in r] for r in palette["stones"]]
    shadow = rgb(palette["outline"])
    for x, y, index in sorted(points, key=lambda p: p[1]):
        rx = min(max(mean + gauss(index, 3, salt) * spread, limits[0]), limits[1])
        ry = rx * (0.55 + 0.35 * hashed(index, 4, salt))
        stone(canvas, x, y, rx, max(ry, limits[0]), ramps[int(hashed(index, 6, salt) * len(ramps))], shadow)


def roots(canvas: Canvas, palette: dict, salt: int, count: int, thick: bool = False) -> None:
    """Root threads: wandering lines of Gaussian length with a light upper
    edge; they dive under the soil where a noise says so. Thick roots get a
    dark lower edge."""
    tones = [rgb(c) for c in palette["root"]]
    for index in range(count):
        x, y = hashed(index, 1, salt) * SIZE, hashed(index, 2, salt) * SIZE
        angle = hashed(index, 3, salt) * math.tau
        length = int(min(max(22 + gauss(index, 4, salt) * 10, 8), 48))
        for k in range(length):
            if perlin(x, y, 32, salt + 3) > 0.38:
                if thick:
                    canvas.set(int(x), int(y) - 1, tones[2])
                    canvas.set(int(x), int(y), tones[1])
                    canvas.set(int(x), int(y) + 1, tones[0])
                else:
                    canvas.set(int(x), int(y) - 1, tones[1])
                    canvas.set(int(x), int(y), tones[0])
            angle += (hashed(index, k, salt + 1) - 0.5) * 0.7
            x += math.cos(angle)
            y += math.sin(angle) * 0.6


def strokes(canvas: Canvas, points: list, colours: list, length: tuple[int, int], salt: int,
            shadow: tuple | None = None) -> None:
    """Short straight strokes (needles, straws, twigs): random direction,
    random length, one colour each, optional 1 px cast shadow."""
    for x, y, index in points:
        angle = hashed(index, 7, salt) * math.pi
        steps = length[0] + int(hashed(index, 8, salt) * (length[1] - length[0] + 1))
        colour = colours[int(hashed(index, 9, salt) * len(colours))]
        pixels = [(int(round(x + math.cos(angle) * k)), int(round(y + math.sin(angle) * k * 0.6))) for k in range(steps)]
        if shadow is not None:
            for px, py in pixels: canvas.set(px + 1, py + 1, shadow)
        for px, py in pixels: canvas.set(px, py, colour)


# --- tiles -----------------------------------------------------------------

def flat_patches(palette: dict, salt: int, tone_cuts: tuple[float, float]) -> Canvas:
    """Rock ground base: three calm tone patches with a darker lower-right
    rim (the look approved for the rock ground; bare ground uses ground())."""
    tones = [rgb(palette["shade"]), rgb(palette["base"]), rgb(palette["light"])]
    canvas = Canvas(tones[1])
    level = [[0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            n = fbm(x, y, salt, 5, 3)
            level[y][x] = 0 if n < tone_cuts[0] else (1 if n < tone_cuts[1] else 2)
    for y in range(SIZE):
        for x in range(SIZE):
            own = level[y][x]
            colour = tones[own]
            if level[(y - 1) % SIZE][(x - 1) % SIZE] > own: colour = rgb(palette["outline"]) if own == 0 else tones[0]
            elif own == 2 and level[(y + 1) % SIZE][(x + 1) % SIZE] < own: colour = rgb(palette["high"])
            canvas.set(x, y, colour)
    return canvas


def rock(palette: dict, salt: int) -> Canvas:
    """Mountain rock ground after the user's rock-top reference: calm tone
    patches of one rock mass, a few soft cracks (a shade line with a light
    line below it, broken, never closed plates), moss along some cracks,
    loose stones."""
    canvas = flat_patches(palette, salt, ROCK_TONE_CUTS)
    shade, light = rgb(palette["shade"]), rgb(palette["high"])
    moss = [rgb(c) for c in palette["moss"]]
    crack = [[False] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            wx = x + (fbm(x, y, salt + 51, 3, 2) - 0.5) * 2.0 * WARP
            wy = y + (fbm(x, y, salt + 53, 3, 2) - 0.5) * 2.0 * WARP
            best, second, _ = voronoi(wx % SIZE, wy % SIZE, 4, salt)
            crack[y][x] = second - best < 1.0 and fbm(x, y, salt + 5, 6, 2) < ROCK_CRACK_SHARE
    for y in range(SIZE):
        for x in range(SIZE):
            if crack[y][x]:
                canvas.set(x, y, shade)
            elif crack[(y - 1) % SIZE][x] and not crack[(y + 1) % SIZE][x]:
                canvas.set(x, y, light)
    # Moss clings to the cracks in places.
    for y in range(SIZE):
        for x in range(SIZE):
            near = crack[y][x] or crack[(y + 1) % SIZE][x] or crack[y][(x + 1) % SIZE] or crack[(y - 2) % SIZE][x]
            if near and fbm(x, y, salt + 31, 4, 2) > 0.62:
                canvas.set(x, y, moss[1] if hashed(x, y, salt) < 0.4 else moss[0])
    pebbles = [rgb(palette["outline"]), rgb(palette["shade"]), rgb(palette["light"])]
    scatter(canvas, 18, salt + 7, lambda x, y, r: stamp(canvas, x, y, PEBBLE if r > 0.5 else [".O.", "OBL", ".O."],
            {"O": pebbles[0], "B": pebbles[1], "L": pebbles[2]}))
    return canvas


def scree(palette: dict, salt: int) -> Canvas:
    """Loose rock and gravel: dark grit, stones of Gaussian size packed in
    drifts, lower stones overlapping the upper ones."""
    canvas = ground(palette, salt, (0.1, 0.52, 0.29, 0.08, 0.01))
    density = field(salt + 5, 3, 3, GROUND_WARP)
    stones(canvas, palette, drift(1100, salt + 7, density, 0.75), 3.0, 1.4, (1.0, 7.5), salt + 7)
    # Fine gravel between the stones.
    stones(canvas, palette, clustered(700, salt + 9, 0, 0.0), 1.0, 0.4, (0.7, 1.6), salt + 9)
    return canvas


def earth(palette: dict, salt: int) -> Canvas:
    canvas = ground(palette, salt, (0.03, 0.26, 0.43, 0.22, 0.06))
    roots(canvas, palette, salt + 5, 16)
    stones(canvas, palette, clustered(70, salt + 3, 9, 12.0), 1.5, 0.6, (0.8, 3.6), salt + 3)
    stones(canvas, palette, clustered(24, salt + 4, 0, 0.0), 1.2, 0.5, (0.8, 2.6), salt + 4)
    # Stray blades of the grass around the patch, in small tufts.
    grass = PALETTES["grass"]
    blades = {"L": rgb(grass["light"]), "S": rgb(grass["shade"])}
    for x, y, index in clustered(40, salt + 11, 10, 5.0):
        stamp(canvas, x, y, ["L.L", ".L.", ".S."] if hashed(index, 3, salt) > 0.5 else [".L", "LS"], blades)
    return canvas


LEAF_SHAPES = [
    ["..LL..", ".LMMM.", "LMMMMD", ".MMMD.", "..DD.."],
    ["LL....", "LMM...", ".MMMM.", "..MMDD", "...DD."],
    ["....LM", "..LMMD", ".LMMD.", "LMMD..", ".DD..."],
    [".LM..", "LMMM.", "MMMMD", ".MMDD", "..DD.", "...D."],
    [".LLM.", "LMMMD", ".MMD.", "..D.."],
]


def forest(palette: dict, salt: int) -> Canvas:
    """Forest floor: dark soil, moss clumps, thick roots, twigs, leaf drifts
    (three-tone leaves with a cast shadow, lower ones on top) and needle
    clusters."""
    canvas = ground(palette, salt, (0.06, 0.34, 0.38, 0.18, 0.04))
    outline = rgb(palette["outline"])
    moss = [rgb(c) for c in palette["moss"]]
    moss_level = levels(field(salt + 61, 8, 3, GROUND_WARP), (0.955, 0.025, 0.015, 0.005), DITHER)
    for y in range(SIZE):
        for x in range(SIZE):
            if moss_level[y][x]: canvas.set(x, y, moss[moss_level[y][x] - 1])
    roots(canvas, palette, salt + 5, 12, thick=True)
    twigs = [rgb(palette["root"][1]), rgb(palette["root"][2])]
    strokes(canvas, clustered(18, salt + 13, 0, 0.0), twigs, (7, 16), salt + 13, outline)
    leaves = [[rgb(c) for c in r] for r in palette["leaves"]]
    density = field(salt + 71, 4, 3, GROUND_WARP)
    for x, y, index in sorted(drift(700, salt + 21, density, 0.6), key=lambda p: p[1]):
        tones = leaves[int(hashed(index, 3, salt + 21) * len(leaves))]
        rows = LEAF_SHAPES[int(hashed(index, 4, salt + 21) * len(LEAF_SHAPES))]
        stamp(canvas, x + 1, y + 1, [row.replace("L", "O").replace("M", "O").replace("D", "O") for row in rows],
              {"O": outline})
        stamp(canvas, x, y, rows, {"L": tones[2], "M": tones[1], "D": tones[0]})
    needles = [rgb(c) for c in palette["needle"]]
    strokes(canvas, clustered(260, salt + 23, 30, 4.0), needles, (3, 4), salt + 23)
    return canvas


def snowrock(palette: dict, salt: int) -> Canvas:
    """The rock ground under a thin, drifting snow cover: snow in dithered
    tones, a shade side and a cast shadow below-right, a lit lip above-left."""
    rock_canvas = rock(BARE_PALETTES["rock"], salt)
    snow_palette = PALETTES["snow"]
    tones = [rgb(snow_palette["shade"]), rgb(snow_palette["base"]), rgb(snow_palette["light"])]
    lip, cast = rgb(snow_palette["high"]), rgb(BARE_PALETTES["rock"]["shade"])
    cover = levels(field(salt + 3, 3, 4, GROUND_WARP), (0.5, 0.5), DITHER * 0.5)
    tone = levels(field(salt + 9, 4, 3, GROUND_WARP), (0.3, 0.5, 0.2), DITHER)
    canvas = Canvas(tones[1])
    for y in range(SIZE):
        for x in range(SIZE):
            if not cover[y][x]:
                upper_left = cover[(y - 1) % SIZE][x] or cover[y][(x - 1) % SIZE]
                canvas.set(x, y, cast if upper_left else rock_canvas.get(x, y))
                continue
            colour = tones[tone[y][x]]
            if not cover[(y + 1) % SIZE][x] or not cover[y][(x + 1) % SIZE]: colour = tones[0]
            elif not cover[(y - 1) % SIZE][x] or not cover[y][(x - 1) % SIZE]: colour = lip
            canvas.set(x, y, colour)
    return canvas


def mud(palette: dict, salt: int) -> Canvas:
    """Wet swamp soil with puddles: deep and shallow water, a dark bank on
    the upper left, a wet sheen below-right, sky glints; dry straws."""
    canvas = ground(palette, salt, (0.06, 0.32, 0.38, 0.2, 0.04))
    wet = [rgb(c) for c in palette["wet"]]
    outline, sheen = rgb(palette["outline"]), rgb(palette["high"])
    water = levels(field(salt + 31, 5, 4, GROUND_WARP), (0.82, 0.1, 0.08), DITHER * 0.5)
    for y in range(SIZE):
        for x in range(SIZE):
            depth = water[y][x]
            if depth:
                bank = not water[(y - 1) % SIZE][x] or not water[y][(x - 1) % SIZE]
                canvas.set(x, y, outline if bank else wet[2 - depth])
            elif water[(y - 1) % SIZE][x] or water[y][(x - 1) % SIZE]:
                canvas.set(x, y, sheen)
    # Glints: short horizontal streaks of sky on open water.
    for x, y, index in clustered(900, salt + 33, 0, 0.0):
        run = 2 + int(hashed(index, 3, salt + 33) * 3)
        if all(water[y][(x + k) % SIZE] and water[(y - 1) % SIZE][(x + k) % SIZE] for k in range(run)) \
                and hashed(index, 4, salt + 33) < 0.25:
            for k in range(run): canvas.set(x + k, y, wet[2])
    straws = [rgb(c) for c in palette["straw"]]
    points = [p for p in clustered(90, salt + 37, 12, 9.0) if not water[p[1]][p[0]]]
    strokes(canvas, points, straws, (3, 7), salt + 37, outline)
    return canvas


def hardpan(palette: dict, salt: int) -> Canvas:
    """Dry crust: plates of warped Voronoi cells with cracks of varying width,
    finer hairline cracks in places, curled plate lips (lit above-left,
    shaded below-right), wind-blown sand filling some cracks, few stones."""
    canvas = ground(palette, salt, (0.0, 0.18, 0.46, 0.29, 0.07))
    outline, shade, light, high = (rgb(palette[k]) for k in ("outline", "shade", "light", "high"))
    width = field(salt + 5, 6, 2)
    sand = levels(field(salt + 13, 4, 3, GROUND_WARP), (0.85, 0.15), DITHER)
    crack = [[False] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            wx = x + (perlin(x, y, 4, salt + 51) - 0.5) * 2.0 * WARP * 0.6
            wy = y + (perlin(x, y, 4, salt + 53) - 0.5) * 2.0 * WARP * 0.6
            best, second, _ = voronoi(wx % SIZE, wy % SIZE, 7, salt + 7)
            fine_best, fine_second, _ = voronoi(wx % SIZE, wy % SIZE, 16, salt + 11)
            crack[y][x] = second - best < 0.6 + 1.6 * width[y][x] or \
                (fine_second - fine_best < 0.9 and perlin(x, y, 5, salt + 9) < 0.42)
    for y in range(SIZE):
        for x in range(SIZE):
            if crack[y][x]:
                canvas.set(x, y, light if sand[y][x] else outline)
            elif crack[(y - 1) % SIZE][(x - 1) % SIZE] or crack[(y - 1) % SIZE][x]:
                canvas.set(x, y, high)
            elif crack[(y + 1) % SIZE][(x + 1) % SIZE]:
                canvas.set(x, y, shade)
    stones(canvas, palette, clustered(16, salt + 17, 0, 0.0), 1.6, 0.6, (0.8, 3.0), salt + 17)
    return canvas


BUILDERS = {
    "scree": lambda: scree(BARE_PALETTES["rock"], 823),
    "earth": lambda: earth(BARE_PALETTES["earth"], 837),
    "forest": lambda: forest(BARE_PALETTES["forest"], 851),
    "snowrock": lambda: snowrock(BARE_PALETTES["snowrock"], 863),
    "mud": lambda: mud(BARE_PALETTES["mud"], 877),
    "hardpan": lambda: hardpan(BARE_PALETTES["hardpan"], 889),
}


def main() -> None:
    runtime = len(sys.argv) > 1 and sys.argv[1] == "--runtime"
    out = RUNTIME if runtime else (Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "artifacts/bare-ground")
    out.mkdir(parents=True, exist_ok=True)
    only = sys.argv[2:]  # optional tile names, for quick iteration
    for name, build in BUILDERS.items():
        if only and name not in only: continue
        image = build().image()
        image.save(out / (f"{name}_bare.png" if runtime else f"{name}.png"))
        print(f"{name}.png colours={len(set(image.get_flattened_data()))}")


if __name__ == "__main__":
    main()
