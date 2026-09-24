"""Rifthollow marking texture (white cracks, eyes, mouth) as deterministic source.

The texture is a "paper doll" atlas matching the planar UV layout written by
build_master.py: left half = front view (character faces -Y / South), right
half = back view (seen from behind, i.e. mirrored X). Coordinates are authored
in character rest space (metres, x right, z up) so they stay stable across all
directions and deform with the mesh through the UVs.

Runs in plain Python (PIL) or inside Blender (pure-Python writer fallback).
"""
from __future__ import annotations

import json
import struct
import zlib
from pathlib import Path

# 256x128: two 128x128 halves. Larger than the 128 default on purpose: at
# 0.0072 m/texel it gives ~2.8 texels per logical render pixel, enough for
# eyes and 1-px cracks to survive every direction without shimmering.
TEX_W = 256
TEX_H = 128
# Global Rifthollow design scale (single source; build_master imports it).
# Calibrated so the South render matches the reference height (118 of 256 px).
CHAR_SCALE = 1.19
# Character-space extent covered by each half of the atlas (scaled metres).
X_MIN, X_MAX = -0.48, 0.48
Z_MIN, Z_MAX = 0.0, 1.40

CRACK_BRUSH = 3  # texels
WHITE = (246, 246, 246, 255)
EYE = (246, 246, 246, 255)

# Polylines in character space (x, z). Front = seen from the South camera.
FRONT_CRACKS = [
    # torso star (reference: bright "X" crack centred on the belly)
    [(-0.075, 0.500), (-0.020, 0.440), (0.045, 0.505)],
    [(-0.020, 0.440), (-0.060, 0.385), (-0.090, 0.350)],
    [(-0.020, 0.440), (0.030, 0.395), (0.060, 0.345)],
    [(-0.020, 0.440), (-0.005, 0.470)],
    # left leg (character left = screen left on South view)
    [(-0.090, 0.350), (-0.105, 0.290), (-0.125, 0.230)],
    # right leg streak
    [(0.095, 0.260), (0.115, 0.190), (0.140, 0.120)],
    [(0.125, 0.160), (0.155, 0.175)],
    # right upper arm
    [(0.185, 0.520), (0.205, 0.470), (0.212, 0.430)],
    # left forearm
    [(-0.207, 0.440), (-0.218, 0.395), (-0.222, 0.355)],
]
FRONT_EYES = [(-0.100, 0.875), (0.100, 0.875)]  # eye blocks (EYE_W x EYE_H texels)
EYE_W, EYE_H = 6, 10
FRONT_MOUTH = [(-0.028, 0.815), (0.028, 0.815)]

# Back view (x as seen from behind: +x = character's right side on screen-left).
BACK_CRACKS = [
    # skull crack (reference north view: branching crack over the back of the head)
    [(-0.200, 0.915), (-0.080, 0.870), (0.020, 0.905), (0.120, 0.845)],
    [(0.020, 0.905), (0.060, 0.985)],
    [(-0.080, 0.870), (-0.110, 0.790)],
    # back torso crack
    [(-0.040, 0.560), (0.000, 0.480), (0.060, 0.430)],
    [(0.000, 0.480), (-0.060, 0.410)],
    [(0.120, 0.300), (0.140, 0.220)],
]


def _to_px(x: float, z: float, back: bool) -> tuple[float, float]:
    x, z = x * CHAR_SCALE, z * CHAR_SCALE
    half = TEX_W // 2
    u = (x - X_MIN) / (X_MAX - X_MIN) * half
    if back:
        u += half
    v = (Z_MAX - z) / (Z_MAX - Z_MIN) * TEX_H  # image rows top-down
    return u, v


def _line(px, a, b):
    (x0, y0), (x1, y1) = a, b
    steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
    for i in range(steps + 1):
        t = i / steps
        px.add((int(x0 + (x1 - x0) * t), int(y0 + (y1 - y0) * t)))


def rasterize() -> list[list[tuple[int, int, int, int]]]:
    img = [[(0, 0, 0, 0) for _ in range(TEX_W)] for _ in range(TEX_H)]
    pts: set[tuple[int, int]] = set()
    for back, cracks in ((False, FRONT_CRACKS), (True, BACK_CRACKS)):
        for poly in cracks:
            p = [_to_px(x, z, back) for x, z in poly]
            for a, b in zip(p, p[1:]):
                _line(pts, a, b)
    # brush ~1 logical render pixel wide so cracks neither vanish nor flicker
    for x, y in pts:
        for dx in range(-1, CRACK_BRUSH - 1):
            for dy in range(-1, CRACK_BRUSH - 1):
                if 0 <= x + dx < TEX_W and 0 <= y + dy < TEX_H:
                    img[y + dy][x + dx] = WHITE
    for (x, z) in FRONT_EYES:
        u, v = _to_px(x, z, False)
        for dx in range(EYE_W):
            for dy in range(EYE_H):
                img[int(v) - EYE_H // 2 + dy][int(u) - EYE_W // 2 + dx] = EYE
    a, b = (_to_px(x, z, False) for x, z in FRONT_MOUTH)
    for u in range(int(a[0]), int(b[0]) + 1):
        for dy in (0, 1):
            img[int(a[1]) + dy][u] = EYE
    return img


def write_png(path: Path, img) -> None:
    raw = b"".join(b"\x00" + b"".join(bytes(p) for p in row) for row in img)
    h, w = len(img), len(img[0])

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def build(out: Path) -> Path:
    out.parent.mkdir(parents=True, exist_ok=True)
    write_png(out, rasterize())
    return out


LAYOUT = {"tex_size": [TEX_W, TEX_H], "x_range": [X_MIN, X_MAX], "z_range": [Z_MIN, Z_MAX]}

if __name__ == "__main__":
    import sys
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).with_name("rifthollow_marks.png")
    print(build(target), json.dumps(LAYOUT))
