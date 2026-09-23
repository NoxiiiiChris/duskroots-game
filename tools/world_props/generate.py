#!/usr/bin/env python3
"""Procedural HD pixel-art world props for Duskroot (placeholder batch).

Deterministic: same code -> same PNG bytes. Palette follows the Duskroot logo
(slate-blue conifers, saturated leaf greens, warm bark, cool stone, dark
outline). Texel density 32 px per world metre. Writes PNGs under
game/assets/runtime/world/ and the world_props.json manifest.

Usage: python3 tools/world_props/generate.py [--preview out.png]
"""
from __future__ import annotations
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/runtime/world"
MANIFEST = ROOT / "game/assets/registry/world_props.json"
PPM = 32  # authoring pixels per metre of the base size
# Presentation scale: trees ~3x the Rifthollow; ~24 texels/m is ~1:1 on screen
# at the default camera zoom, so pixels stay crisp instead of shimmering.
WORLD_SCALE = 1.35
LIGHT = np.array([-0.55, -0.65, 0.52])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
DITHER = 0.28

def hexc(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

OUTLINE = hexc("140f17")
PINE = [hexc(c) for c in ("17202e", "1f2d3d", "294052", "35546a", "4a7184", "6d97a3")]
LEAF = [hexc(c) for c in ("12251a", "1a3a22", "24552a", "33712f", "4a8d33", "72ad42", "a3cc5a")]
BUSH = [hexc(c) for c in ("152b1e", "1d3f27", "2a5a31", "3b7639", "57953f", "82b44c")]
BARK = [hexc(c) for c in ("22150f", "3a2418", "553421", "74492c", "93633a")]
DEADWOOD = [hexc(c) for c in ("1d1715", "2f2522", "463834", "5f4d46", "7c6a5f", "9c8a7a")]
STONE = [hexc(c) for c in ("22232d", "34374a", "4a4f63", "656b7f", "878ea0", "adb3c1")]
MOSS = [hexc(c) for c in ("2c4a2a", "43693a", "62894a")]
GRASS = [hexc(c) for c in ("1b3222", "25452a", "305a31", "3f6f37", "5a8a41", "86ad55")]
PETAL = [hexc(c) for c in ("b9b7c4", "e4e2ea", "fbfaf5")]
GOLD = [hexc(c) for c in ("c9892b", "f0c24a")]
CAP = [hexc(c) for c in ("4a2330", "6e3342", "95485a", "bb6a76", "e0a2a6")]
STEM = [hexc(c) for c in ("8d8479", "c4bcae", "e9e2d3")]


class Canvas:
    def __init__(self, w: int, h: int):
        self.w, self.h = w, h
        self.rgba = np.zeros((h, w, 4), dtype=np.uint8)
        self.depth = np.full((h, w), -1e9)

    def put(self, mask: np.ndarray, colors: np.ndarray, depth: float | np.ndarray = 0.0):
        """Paint where mask; colors is (h,w,4). depth: higher draws on top."""
        d = np.broadcast_to(depth, mask.shape) if np.ndim(depth) == 0 else depth
        m = mask & (d >= self.depth)
        self.rgba[m] = colors[m]
        self.depth[m] = d[m]

    def alpha(self) -> np.ndarray:
        return self.rgba[..., 3] > 0

    def outline(self, color=OUTLINE, skip_bottom_rows: int = 0):
        a = self.alpha()
        n = np.zeros_like(a)
        n[1:, :] |= a[:-1, :]; n[:-1, :] |= a[1:, :]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
        edge = n & ~a
        if skip_bottom_rows:
            edge[-skip_bottom_rows:, :] = False
        self.rgba[edge] = color

    def inner_edge(self, factor=0.72):
        """Darken silhouette pixels facing away from the light (selective outline)."""
        a = self.alpha()
        right = np.zeros_like(a); right[:, :-1] = ~a[:, 1:]; right[:, -1] = True
        below = np.zeros_like(a); below[:-1, :] = ~a[1:, :]; below[-1, :] = True
        e = a & (right | below)
        self.rgba[e, :3] = (self.rgba[e, :3] * factor).astype(np.uint8)

    def save(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(self.rgba, "RGBA").save(path, optimize=True)
        write_import(path)


IMPORT_STUB = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def write_import(path: Path) -> None:
    """Pixel art must stay lossless and unfiltered even though it is used in 3D."""
    target = path.with_name(path.name + ".import")
    if not target.exists():
        target.write_text(IMPORT_STUB)


def ramp_pick(ramp, value: np.ndarray, dither: bool = True) -> np.ndarray:
    """Map light value 0..1 to ramp colours with ordered dithering at band edges."""
    h, w = value.shape
    v = value * (len(ramp) - 1)
    if dither:
        by = BAYER[np.arange(h)[:, None] % 4, np.arange(w)[None, :] % 4]
        v = v + by * DITHER * 2
    idx = np.clip(np.round(v), 0, len(ramp) - 1).astype(int)
    table = np.array(ramp, dtype=np.uint8)
    return table[idx]


def value_noise(w, h, cell, rng, tile=False):
    """Smooth lattice noise in [-1,1]; tile=True wraps seamlessly (w,h multiples of cell)."""
    gw, gh = int(math.ceil(w / cell)) + 1, int(math.ceil(h / cell)) + 1
    lat = rng.uniform(-1, 1, size=(gh, gw))
    if tile:
        lat[-1, :] = lat[0, :]; lat[:, -1] = lat[:, 0]
    y, x = np.mgrid[0:h, 0:w] / cell
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = lat[y0, x0] * (1 - sx) + lat[y0, x0 + 1] * sx
    b = lat[y0 + 1, x0] * (1 - sx) + lat[y0 + 1, x0 + 1] * sx
    return a * (1 - sy) + b * sy


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x.astype(float), y.astype(float)


def sphere_light(x, y, cx, cy, r, squash=1.0):
    nx = (x - cx) / r
    ny = (y - cy) / (r * squash)
    d2 = nx * nx + ny * ny
    nz = np.sqrt(np.clip(1 - d2, 0, 1))
    return np.clip(nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2], -1, 1), d2


def leafy_blob(x, y, cx, cy, r, rng, lobes=9, amp=0.16):
    """Disc with a noisy leafy silhouette."""
    ang = np.arctan2(y - cy, x - cx)
    phase = rng.uniform(0, math.tau, 3)
    wob = (np.sin(ang * lobes + phase[0]) * 0.6 + np.sin(ang * (lobes * 2 + 1) + phase[1]) * 0.4)
    rr = r * (1 + amp * wob)
    return np.hypot(x - cx, (y - cy) * 1.08) <= rr


# ---------------------------------------------------------------- props

def trunk(c: Canvas, x, y, cx, top, bottom, w_top, w_bottom, ramp, rng, depth=0.0, flare=True):
    t = np.clip((y - top) / max(1, bottom - top), 0, 1)
    half = w_top / 2 + (w_bottom - w_top) / 2 * t ** 1.6
    if flare:
        half = half + np.clip((t - 0.8) / 0.2, 0, 1) ** 2 * w_bottom * 0.5
    m = (np.abs(x - cx) <= half) & (y >= top) & (y <= bottom)
    u = (x - cx) / np.maximum(half, 1)
    light = 0.62 - u * 0.42 - t * 0.12
    stripes = np.sin((x - cx) * 1.7 + np.sin(y * 0.35) * 1.3) * 0.08
    grain = value_noise(c.w, c.h, 2, rng) * 0.05
    c.put(m, ramp_pick(ramp, np.clip(light + stripes + grain, 0, 1)), depth)


def canopy(c: Canvas, x, y, clumps, ramp, rng, depth_base=10.0, ao_center=None):
    """Clustered-leaf canopy: back-to-front sphere-lit clumps with separation lines."""
    for i, (cx, cy, r) in enumerate(sorted(clumps, key=lambda k: k[1])):
        m = leafy_blob(x, y, cx, cy, r, rng)
        l, d2 = sphere_light(x, y, cx, cy, r)
        v = 0.5 + 0.5 * l
        if ao_center is not None:
            ax, ay, ar = ao_center
            v = v - np.clip((y - ay) / ar, 0, 1) * 0.3 - 0.05
        # leaf clusters: 2x2 grain gives a painted-leaf texture instead of noise
        g = value_noise(c.w, c.h, 3, rng) * 0.16 + value_noise(c.w, c.h, 7, rng) * 0.08
        v = np.clip(v + g, 0, 1)
        col = ramp_pick(ramp, v)
        # rim separation: darker ring where this clump overlaps what is behind it
        rim = m & ~leafy_blob(x, y, cx - 0.6, cy - 0.9, r - 1.6, rng)
        col[rim & (c.alpha())] = np.array(ramp[1], dtype=np.uint8)
        c.put(m, col, depth_base + i * 0.01)


def tree_leaf(seed: int, height_m: float, width_m: float, name: str):
    rng = np.random.default_rng(seed)
    H = int(height_m * PPM); W = int(width_m * PPM)
    c = Canvas(W + 4, H + 4); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 3
    crown_cy = H * 0.38; crown_r = W * 0.42
    trunk(c, x, y, cx, crown_cy, base, W * 0.07, W * 0.11, BARK, rng, depth=0.0)
    # two visible branches into the crown
    for side in (-1, 1):
        bx = cx + side * W * 0.05
        m = (np.abs((x - bx) - side * (base * 0.62 - y) * 0.45) < 2.2) & (y > crown_cy) & (y < base * 0.62)
        c.put(m, ramp_pick(BARK, np.full(x.shape, 0.35 if side > 0 else 0.55)), 0.5)
    clumps = [(cx, crown_cy, crown_r * 0.62)]
    for k in range(13):
        a = rng.uniform(0, math.tau); d = rng.uniform(0.25, 0.72) * crown_r
        clumps.append((cx + math.cos(a) * d * 1.08, crown_cy + math.sin(a) * d * 0.82 + 4, crown_r * rng.uniform(0.3, 0.44)))
    canopy(c, x, y, clumps, LEAF, rng, ao_center=(cx, crown_cy, crown_r))
    c.inner_edge(); c.outline(skip_bottom_rows=2)
    return c, [int(cx), base]


def tree_pine(seed: int, height_m: float, width_m: float, name: str):
    rng = np.random.default_rng(seed)
    H = int(height_m * PPM); W = int(width_m * PPM)
    c = Canvas(W + 4, H + 4); x, y = grid(c.w, c.h)
    cx = c.w / 2 + 0.5; base = c.h - 3
    trunk(c, x, y, cx, H * 0.7, base, W * 0.07, W * 0.09, BARK, rng, depth=0.0)
    tiers = 6
    top = 3.0; bottom = H * 0.86
    for i in range(tiers):  # top tier drawn last (in front of the tier below)
        t0 = top + (bottom - top) * (i / tiers) * 0.92
        t1 = top + (bottom - top) * ((i + 1) / tiers) + 6
        half_w = (W / 2 - 2) * (0.28 + 0.72 * (i + 1) / tiers)
        tt = np.clip((y - t0) / (t1 - t0), 0, 1)
        # drooping jagged hem: branch tips every few pixels
        hem = t1 - np.abs(np.sin((x - cx) * 0.55 + i)) * 4.5 - ((x - cx) / half_w) ** 2 * 3
        halfspan = half_w * (0.12 + 0.88 * tt ** 0.85)
        m = (np.abs(x - cx) <= halfspan) & (y >= t0) & (y <= hem)
        u = (x - cx) / max(half_w, 1)
        v = 0.66 - u * 0.36 - tt * 0.34
        g = value_noise(c.w, c.h, 3, rng) * 0.12
        v = v + g + (np.sin((x - cx) * 0.9 + y * 0.45) > 0.8) * 0.08  # needle streaks
        col = ramp_pick(PINE, np.clip(v, 0, 1))
        # lit branch tips along the hem on the light side
        tip = m & (y > hem - 2.2) & (u < 0.25)
        col[tip] = np.array(PINE[4], dtype=np.uint8)
        c.put(m, col, 10 + (tiers - i))
    c.inner_edge(); c.outline(skip_bottom_rows=2)
    return c, [int(cx), base]


def tree_dead(seed: int, height_m: float, name: str):
    rng = np.random.default_rng(seed)
    H = int(height_m * PPM); W = int(H * 1.15)
    c = Canvas(W, H + 4); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 3
    trunk(c, x, y, cx, H * 0.2, base, 2, 10, DEADWOOD, rng)
    def branch(x0, y0, ang, length, width, depth):
        if length < 5 or width < 1:
            return
        x1 = x0 + math.cos(ang) * length; y1 = y0 + math.sin(ang) * length
        px, py = x - x0, y - y0; dx, dy = x1 - x0, y1 - y0
        t = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
        dist = np.hypot(px - t * dx, py - t * dy)
        m = dist <= width * (1 - 0.5 * t)
        light = 0.55 - np.cos(ang) * 0.1 + (px - t * dx) * -0.06
        c.put(m, ramp_pick(DEADWOOD, np.clip(light, 0, 1)), 1 + depth)
        for s in (-1, 1):
            if rng.random() < 0.85:
                branch(x1, y1, ang + s * rng.uniform(0.35, 0.7), length * rng.uniform(0.55, 0.72), width * 0.68, depth + 1)
    branch(cx, H * 0.5, -math.pi / 2 - 0.62, H * 0.2, 2.8, 0)
    branch(cx, H * 0.4, -math.pi / 2 + 0.55, H * 0.22, 2.6, 0)
    branch(cx, H * 0.24, -math.pi / 2 - 0.1, H * 0.16, 2.4, 0)
    c.inner_edge(); c.outline(skip_bottom_rows=2)
    return c, [int(cx), base]


def bush(seed: int, height_m: float, width_m: float, ramp=BUSH, berries=False):
    rng = np.random.default_rng(seed)
    H = int(height_m * PPM); W = int(width_m * PPM)
    c = Canvas(W + 4, H + 4); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 2
    r = min(W, H * 1.6) * 0.3
    clumps = [(cx, base - r * 0.95, r)]
    for k in range(7):
        clumps.append((cx + rng.uniform(-1, 1) * W * 0.3, base - r * rng.uniform(0.6, 1.3), r * rng.uniform(0.5, 0.75)))
    canopy(c, x, y, clumps, ramp, rng, ao_center=(cx, base - r, r * 1.2))
    if berries:
        for k in range(9):
            bx = int(cx + rng.uniform(-0.8, 0.8) * W * 0.35); by = int(base - rng.uniform(0.4, 1.6) * r)
            if 0 < bx < c.w - 1 and 0 < by < c.h - 1 and c.alpha()[by, bx]:
                c.rgba[by, bx] = hexc("b8434f"); c.rgba[by - 1, bx] = hexc("e8838a")
    c.inner_edge(); c.outline(skip_bottom_rows=1)
    return c, [int(cx), base]


def fern(seed: int, height_m: float):
    """Broad pointed leaves radiating from the base (logo foliage)."""
    rng = np.random.default_rng(seed)
    H = int(height_m * PPM); W = int(H * 1.5)
    c = Canvas(W, H + 3); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 2
    leaves = sorted([(a, rng.uniform(0.75, 1.0)) for a in np.linspace(-2.6, -0.55, 7) + rng.uniform(-0.12, 0.12, 7)],
                    key=lambda k: -abs(k[0] + math.pi / 2))
    for i, (ang, s) in enumerate(leaves):
        L = H * s; ex, ey = cx + math.cos(ang) * L * 0.95, base + math.sin(ang) * L
        dx, dy = ex - cx, ey - base
        px, py = x - cx, y - base
        t = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
        nx, ny = -dy, dx; nlen = math.hypot(nx, ny)
        side = (px * nx + py * ny) / nlen
        width = L * 0.2 * np.sin(np.pi * t) ** 0.8
        m = (np.abs(side - 0 * t) <= width) & (t > 0.03) & (t < 0.999)
        v = 0.55 + np.sign(side) * -0.18 * (1 if ang < -math.pi / 2 else -1) + (1 - t) * -0.1 + t * 0.12
        vein = np.abs(side) < 0.9
        col = ramp_pick(LEAF, np.clip(v, 0, 1))
        col[vein & m] = np.array(LEAF[5], dtype=np.uint8)
        c.put(m, col, 1 + i * 0.1)
    c.inner_edge(); c.outline(skip_bottom_rows=1)
    return c, [int(cx), base]


def rock(seed: int, width_m: float, height_m: float, mossy=False):
    rng = np.random.default_rng(seed)
    W = int(width_m * PPM); H = int(height_m * PPM)
    c = Canvas(W + 4, H + 4); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 2; cy = base - H * 0.5
    ang = np.arctan2((y - cy) / (H * 0.5), (x - cx) / (W * 0.5))
    rad = np.hypot((x - cx) / (W * 0.5), (y - cy) / (H * 0.5))
    k = rng.uniform(0, math.tau, 4)
    edge = 0.92 + 0.07 * np.sin(ang * 3 + k[0]) + 0.05 * np.sin(ang * 5 + k[1])
    m = (rad <= edge) & (y <= base)
    # facets: nearest of a few seed points, each a flat plane with its own normal
    seeds = [(cx + rng.uniform(-0.4, 0.4) * W, cy + rng.uniform(-0.35, 0.35) * H) for _ in range(6)]
    seeds.append((cx - W * 0.15, cy - H * 0.3))
    dist = np.stack([np.hypot(x - sx, (y - sy) * 1.3) for sx, sy in seeds])
    owner = dist.argmin(0)
    v = np.zeros_like(x)
    for i, (sx, sy) in enumerate(seeds):
        nx = (sx - cx) / (W * 0.5) * 0.9; ny = (sy - cy) / (H * 0.5) * 0.9 - 0.25
        nz = math.sqrt(max(0.05, 1 - nx * nx - ny * ny))
        n = np.array([nx, ny, nz]) / np.linalg.norm([nx, ny, nz])
        v = np.where(owner == i, 0.5 + 0.55 * float(n @ LIGHT), v)
    # facet seams read as thin dark cracks
    sorted_d = np.sort(dist, 0)
    seam = (sorted_d[1] - sorted_d[0]) < 1.3
    v = v - np.clip((y - cy) / (H * 0.5), 0, 1) * 0.18
    col = ramp_pick(STONE, np.clip(v, 0, 1))
    col[seam] = np.array(STONE[1], dtype=np.uint8)
    c.put(m, col)
    if mossy:
        top = m & (y < cy - H * 0.05) & (v > 0.45)
        n = value_noise(c.w, c.h, 4, rng)
        mv = 0.55 + n * 0.5
        mm = top & (n > -0.15)
        c.rgba[mm] = ramp_pick(MOSS, np.clip(mv, 0, 1))[mm]
    c.inner_edge(); c.outline(skip_bottom_rows=1)
    return c, [int(cx), base]


def stump(seed: int):
    rng = np.random.default_rng(seed)
    W = int(0.9 * PPM); H = int(0.7 * PPM)
    c = Canvas(W + 6, H + 6); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 2; top = base - H + 6
    trunk(c, x, y, cx, top, base, W * 0.78, W * 0.86, BARK, rng)
    ell = ((x - cx) / (W * 0.4)) ** 2 + ((y - top) / (W * 0.16)) ** 2
    ring = np.sqrt(np.clip(ell, 0, 1))
    wood = ramp_pick([hexc("6b4a2c"), hexc("8f6a40"), hexc("b18a55"), hexc("cfae76")],
                     np.clip(0.75 - ring * 0.35 + (np.sin(ring * 18) > 0.6) * -0.25, 0, 1), dither=False)
    c.put(ell <= 1, wood, 5)
    c.inner_edge(); c.outline(skip_bottom_rows=1)
    return c, [int(cx), base]


def grass_tuft(seed: int, height_m: float, blades: int, flowers: bool = False):
    rng = np.random.default_rng(seed)
    H = int(height_m * PPM); W = int(H * 1.3)
    c = Canvas(W, H + 2); x, y = grid(c.w, c.h)
    cx = c.w / 2; base = c.h - 1
    for i in range(blades):
        bx = cx + rng.uniform(-0.32, 0.32) * W
        lean = rng.uniform(-0.55, 0.55); L = H * rng.uniform(0.55, 1.0)
        t = np.clip((base - y) / L, 0, 1)
        center = bx + lean * L * t ** 1.6
        width = 1.6 * (1 - t) + 0.45
        m = (np.abs(x - center) <= width) & (y <= base) & (y >= base - L)
        v = 0.25 + t * 0.7 - (x - center) * 0.12
        c.put(m, ramp_pick(GRASS, np.clip(v, 0, 1)), rng.random())
    if flowers:
        for k in range(3):
            fx = int(cx + rng.uniform(-0.28, 0.28) * W); fy = int(base - H * rng.uniform(0.7, 1.0))
            for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                if 0 <= fy + dy < c.h and 0 <= fx + dx < c.w:
                    c.rgba[fy + dy, fx + dx] = PETAL[2 if dy < 0 or dx < 0 else 1]
            c.rgba[fy, fx] = GOLD[1]; c.depth[fy, fx] = 99
    c.outline(skip_bottom_rows=1)
    return c, [int(cx), base]


def mushrooms(seed: int):
    rng = np.random.default_rng(seed)
    W = int(0.7 * PPM); H = int(0.45 * PPM)
    c = Canvas(W, H + 3); x, y = grid(c.w, c.h)
    base = c.h - 2
    for i, (ox, s) in enumerate([(-0.22, 0.75), (0.12, 1.0), (0.3, 0.6)]):
        mx = c.w / 2 + ox * W; h = H * s; r = h * 0.55
        stem = (np.abs(x - mx) <= r * 0.28) & (y <= base) & (y >= base - h * 0.75)
        c.put(stem, ramp_pick(STEM, np.clip(0.8 - (x - mx) * 0.08, 0, 1)), i)
        capcy = base - h * 0.72
        cap = (((x - mx) / r) ** 2 + ((y - capcy) / (r * 0.62)) ** 2 <= 1) & (y <= capcy + r * 0.18)
        l, _ = sphere_light(x, y, mx, capcy, r, 0.62)
        col = ramp_pick(CAP, np.clip(0.5 + 0.5 * l, 0, 1))
        dots = cap & (((x * 7 + y * 3 + i) % 11) == 0)
        col[dots] = np.array(PETAL[1], dtype=np.uint8)
        c.put(cap, col, i + 5)
    c.inner_edge(); c.outline(skip_bottom_rows=1)
    return c, [int(c.w / 2), base]


def ground_tile(seed: int, metres: float = 8.0) -> Image.Image:
    """Seamless grass ground tile: soft clustered patches + painted tufts."""
    rng = np.random.default_rng(seed)
    N = int(metres * PPM / WORLD_SCALE) // 8 * 8
    v = 0.5 + value_noise(N, N, N // 4, rng, tile=True) * 0.11 + value_noise(N, N, 8, rng, tile=True) * 0.07
    img = ramp_pick(GRASS[1:5], np.clip(v, 0, 1), dither=False).copy()
    for k in range(int(N * N / 70)):
        tx, ty = int(rng.integers(0, N)), int(rng.integers(0, N))
        lit = v[ty, tx] > 0.5
        shade = GRASS[4 if lit else 3] if rng.random() < 0.65 else GRASS[1 if not lit else 2]
        pattern = ((0, 0), (-1, 1), (1, 1)) if rng.random() < 0.6 else ((0, 0), (0, 1))
        for dx, dy in pattern:
            img[(ty + dy) % N, (tx + dx) % N] = shade
    for k in range(int(N * N / 6000)):  # rare tiny daisies and pebbles
        tx, ty = int(rng.integers(0, N)), int(rng.integers(0, N))
        if rng.random() < 0.5:
            for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                img[(ty + dy) % N, (tx + dx) % N] = PETAL[1]
            img[ty, tx] = GOLD[1]
        else:
            img[ty, tx] = STONE[3]; img[ty, (tx + 1) % N] = STONE[2]; img[(ty + 1) % N, tx] = STONE[1]
    return Image.fromarray(img, "RGBA").convert("RGB")


# ---------------------------------------------------------------- batch

FOLDERS = {"tree": "trees", "rock": "rocks", "bush": "bushes", "plant": "plants", "prop": "props"}

PROPS = [
    # id, category, builder, world_height_m, collision_radius_m, weight
    ("tree_oak_a", "tree", lambda: tree_leaf(11, 5.0, 3.6, "oak_a"), 0.32, 8),
    ("tree_oak_b", "tree", lambda: tree_leaf(23, 4.2, 3.2, "oak_b"), 0.28, 6),
    ("tree_pine_a", "tree", lambda: tree_pine(31, 6.4, 3.0, "pine_a"), 0.3, 9),
    ("tree_pine_b", "tree", lambda: tree_pine(47, 4.8, 2.4, "pine_b"), 0.26, 7),
    ("tree_dead_a", "tree", lambda: tree_dead(53, 4.0, "dead_a"), 0.22, 1),
    ("bush_round_a", "bush", lambda: bush(61, 1.2, 1.7), 0.45, 7),
    ("bush_berry_a", "bush", lambda: bush(67, 1.0, 1.4, berries=True), 0.4, 3),
    ("fern_broad_a", "plant", lambda: fern(71, 0.9), 0.0, 6),
    ("rock_boulder_a", "rock", lambda: rock(83, 1.5, 1.05, mossy=True), 0.62, 3),
    ("rock_small_a", "rock", lambda: rock(89, 0.8, 0.5), 0.36, 4),
    ("rock_flat_a", "rock", lambda: rock(97, 1.2, 0.55, mossy=True), 0.5, 2),
    ("stump_a", "prop", lambda: stump(101), 0.38, 2),
    ("grass_tuft_a", "plant", lambda: grass_tuft(111, 0.5, 11), 0.0, 14),
    ("grass_tuft_flowers_a", "plant", lambda: grass_tuft(113, 0.55, 9, flowers=True), 0.0, 7),
    ("mushroom_cluster_a", "plant", lambda: mushrooms(127), 0.0, 2),
]


def main() -> None:
    entries = []
    previews = []
    for pid, category, build, radius, weight in PROPS:
        canvas, anchor = build()
        path = OUT / FOLDERS[category] / pid / f"{pid}.png"
        canvas.save(path)
        height_m = canvas.h / PPM * WORLD_SCALE
        entries.append({"id": pid, "category": category, "status": "approved",
                        "texture": "res://" + str(path.relative_to(ROOT / "game")),
                        "anchor_px": anchor, "world_height_m": round(height_m, 4),
                        "collision_radius_m": round(radius * WORLD_SCALE, 3), "weight": weight,
                        "source": "procedural:tools/world_props/generate.py"})
        previews.append(Image.fromarray(canvas.rgba, "RGBA"))
    tile_path = OUT / "terrain" / "grass_a.png"
    tile_path.parent.mkdir(parents=True, exist_ok=True)
    ground_tile(7).save(tile_path, optimize=True)
    write_import(tile_path)
    MANIFEST.write_text(json.dumps({"schema": 1, "density": 0.3, "props": entries}, indent=2) + "\n")
    if "--preview" in sys.argv:
        out = Path(sys.argv[sys.argv.index("--preview") + 1])
        tile = Image.open(tile_path)
        pad = 12
        width = sum(p.width for p in previews) + pad * (len(previews) + 1)
        height = max(p.height for p in previews) + pad * 2
        sheet = Image.new("RGBA", (width, height))
        for gx in range(0, width, tile.width):
            for gy in range(0, height, tile.height):
                sheet.paste(tile, (gx, gy))
        cursor = pad
        for p in previews:
            sheet.alpha_composite(p, (cursor, height - pad - p.height))
            cursor += p.width + pad
        sheet = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
        sheet.save(out)
    print(f"wrote {len(entries)} props + ground tile")


if __name__ == "__main__":
    main()
