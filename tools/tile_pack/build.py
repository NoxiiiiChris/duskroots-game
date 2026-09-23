#!/usr/bin/env python3
"""Clean the user's Duskroot_Tiles-Props pack into runtime pixel art.

The pack sheets are soft, upscaled images (semi-transparent edges, tens of
thousands of colours). This tool rebuilds them as clean pixel art:

* props/foliage/particles: split into sprites by alpha components, box-
  downscale by FACTOR, hard alpha (0/255), <= 32 colours per sprite, closed
  dark outline, anchor bottom-centre.
* terrain: the first single iso cube of every biome sheet is un-warped into a
  square side texture (one cube = one 2 m cell). Tops are drawn by
  terrain_art.py instead.

Output: game/assets/runtime/world/pack/ plus pack_manifest.json. Only PIL is
required. Deterministic for identical input files.

Usage: python3 tools/tile_pack/build.py [--source DIR]
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/runtime/world/pack"
DEFAULT_SOURCE = Path.home() / "Desktop/Duskroot_Tiles-Props"
FACTOR = 2            # soft upscale factor removed from the terrain sheets
## One world texel density for the whole pack (matches TERRAIN_SIZE / 2 m).
PX_PER_METRE = 24
ALPHA_CUT = 128
MAX_COLOURS = 32
MIN_SPRITE_PX = 60    # opaque source pixels below this are specks
TERRAIN_SIZE = 48     # px per 2 m cell after un-warping (24 px/m)
TERRAIN_COLOURS = 24
# Terrain sheets and the biome id they provide.
TERRAIN = {
    "gras_terrain.png": "grass",
    "stone_terrain.png": "stone",
    "dessert_terrain.png": "desert",
    "snow_terrain.png": "snow",
    "swamp_terrain.png": "swamp",
    "magic_terrain.png": "magic",
    "dirt_stairs.png": "stairs_dirt",
    "sand_stairs.png": "stairs_sand",
    "stone_stairs.png": "stairs_stone",
    "wood_stairs.png": "stairs_wood",
}
# Sheet -> (kind, downscale factor). The sheets are drawn at different
# scales; each factor brings its sprites to PX_PER_METRE at plausible sizes
# (big pine ~5.3 m, big boulder ~3 m, big bush ~1.6 m).
SPRITE_SHEETS = {
    # Trees keep more of the sheet (1.25): 1.6x the size, still 24 px/m, so
    # they tower over the ~2.1 m Rifthollow (big pine ~8.4 m, oak ~6 m).
    "foliage/trees.png": ("tree", 1.25),
    "foliage/bushes_grass.png": ("bush", 6.5),
    "props/rocks.png": ("rock", 4.0),
    "foliage/particles.png": ("particle", 4.0),
}


def components(image: Image.Image, labels: list[int] | None = None) -> list[tuple[int, int, int, int, int, int]]:
    """Boxes (x0, y0, x1, y1, count, label) of 8-connected opaque regions.
    `labels`, when given (w*h ints), receives each pixel's region label."""
    w, h = image.size
    alpha = image.getchannel("A").load()
    seen = bytearray(w * h)
    boxes = []
    label = 0
    for y in range(h):
        for x in range(w):
            if seen[y * w + x] or alpha[x, y] < ALPHA_CUT:
                continue
            label += 1
            stack = [(x, y)]
            seen[y * w + x] = 1
            x0 = x1 = x
            y0 = y1 = y
            count = 0
            while stack:
                cx, cy = stack.pop()
                count += 1
                if labels is not None:
                    labels[cy * w + cx] = label
                x0, x1, y0, y1 = min(x0, cx), max(x1, cx), min(y0, cy), max(y1, cy)
                for nx in (cx - 1, cx, cx + 1):
                    for ny in (cy - 1, cy, cy + 1):
                        if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and alpha[nx, ny] >= ALPHA_CUT:
                            seen[ny * w + nx] = 1
                            stack.append((nx, ny))
            if count >= MIN_SPRITE_PX:
                boxes.append((x0, y0, x1 + 1, y1 + 1, count, label))
    # Reading order: rows of similar top edge, then left to right.
    boxes.sort(key=lambda b: (round(b[3] / 40), b[0]))
    return boxes


def luminance(c: tuple[int, int, int]) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def clean_sprite(crop: Image.Image, factor: float = FACTOR) -> Image.Image:
    """Downscale, hard alpha, limited palette, closed dark outline."""
    w, h = crop.size
    small = crop.resize((max(1, round(w / factor)), max(1, round(h / factor))), Image.BOX)
    sw, sh = small.size
    alpha = [255 if a >= ALPHA_CUT else 0 for a in small.getchannel("A").get_flattened_data()]
    rgb = small.convert("RGB")
    opaque = [i for i, a in enumerate(alpha) if a]
    if not opaque:
        return small
    # Palette from opaque pixels only, no dithering.
    strip = Image.new("RGB", (len(opaque), 1))
    data = list(rgb.get_flattened_data())
    strip.putdata([data[i] for i in opaque])
    palette_img = strip.quantize(colors=MAX_COLOURS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = list(palette_img.convert("RGB").get_flattened_data())
    pixels = [(0, 0, 0, 0)] * (sw * sh)
    for index, colour in zip(opaque, mapped):
        pixels[index] = colour + (255,)
    darkest = min(set(mapped), key=luminance)
    # Silhouette pixels touching transparency become the outline colour, so
    # the contour is closed and one pixel wide everywhere.
    out = list(pixels)
    for y in range(sh):
        for x in range(sw):
            i = y * sw + x
            if not alpha[i]:
                continue
            edge = any(
                not (0 <= x + dx < sw and 0 <= y + dy < sh) or not alpha[(y + dy) * sw + x + dx]
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
            )
            if edge and luminance(pixels[i][:3]) > luminance(darkest) + 40:
                out[i] = darkest + (255,)
    result = Image.new("RGBA", (sw, sh))
    result.putdata(out)
    return result


def unwarp(sheet: Image.Image, origin: tuple[float, float], u_axis: tuple[float, float],
           v_axis: tuple[float, float], size: int, inset: float,
           window: tuple[float, float, float, float] | None = None) -> Image.Image:
    """Samples the parallelogram origin + u*u_axis + v*v_axis into a square.
    `window` (u0, u1, v0, v1) restricts sampling to part of the face."""
    rgb = sheet.convert("RGB")
    out = Image.new("RGB", (size, size))
    src = rgb.load()
    dst = out.load()
    w, h = rgb.size
    u0, u1, v0, v1 = window if window else (inset, 1.0 - inset, inset, 1.0 - inset)
    span = u1 - u0
    for j in range(size):
        for i in range(size):
            u = u0 + (i + 0.5) / size * (u1 - u0)
            v = v0 + (j + 0.5) / size * (v1 - v0)
            # Box-average a 3x3 neighbourhood: removes the soft upscale noise.
            acc = [0, 0, 0]
            n = 0
            for du in (-0.3, 0.0, 0.3):
                for dv in (-0.3, 0.0, 0.3):
                    uu = u + du / size * span
                    vv = v + dv / size * span
                    x = origin[0] + uu * u_axis[0] + vv * v_axis[0]
                    y = origin[1] + uu * u_axis[1] + vv * v_axis[1]
                    p = src[min(w - 1, max(0, int(x))), min(h - 1, max(0, int(y)))]
                    acc = [acc[k] + p[k] for k in range(3)]
                    n += 1
            dst[i, j] = tuple(round(c / n) for c in acc)
    return out.quantize(colors=TERRAIN_COLOURS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")


def isolate(sheet: Image.Image, box: tuple, labels: list[int]) -> Image.Image:
    """Crop of one region only: neighbouring sprites inside the box are cleared."""
    x0, y0, x1, y1, _, label = box
    w = sheet.size[0]
    crop = sheet.crop((x0, y0, x1, y1))
    px = crop.load()
    for y in range(y1 - y0):
        for x in range(x1 - x0):
            # Keep soft edge pixels next to the region so downscaling stays smooth.
            own = labels[(y0 + y) * w + x0 + x]
            if own != label and own != 0:
                px[x, y] = (0, 0, 0, 0)
    return crop


def cube_faces(sheet: Image.Image, box: tuple) -> dict[str, Image.Image]:
    """Top and right side of a single true-isometric cube (hexagon bbox)."""
    x0, y0, x1, y1 = box[:4]
    width = x1 - x0
    half = width / 2.0
    rise = width * math.tan(math.radians(30)) / 2.0   # diamond half height
    top = (x0 + half, y0)
    left = (x0, y0 + rise)
    right = (x1, y0 + rise)
    centre = (x0 + half, y0 + 2 * rise)
    side_height = (y1 - y0) - 2 * rise
    faces = {
        # u runs top->right, v runs top->left: a square seen from above. Only
        # one inner quarter is used: the cube's outline and its 2x2 tile seams
        # would otherwise draw a grid over every terrain cell.
        "top": unwarp(sheet, top, (right[0] - top[0], right[1] - top[1]),
                      (left[0] - top[0], left[1] - top[1]), TERRAIN_SIZE, 0.0, (0.15, 0.43, 0.15, 0.43)),
        # Right face: u along the lower-right edge, v straight down.
        "side": unwarp(sheet, centre, (right[0] - centre[0], right[1] - centre[1]),
                       (0.0, side_height), TERRAIN_SIZE, 0.0, (0.05, 0.9, 0.0, 0.94)),
    }
    return faces


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    args = parser.parse_args()
    source: Path = args.source
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {"schema": 1, "px_per_metre": PX_PER_METRE, "source": str(source.name), "inputs": {},
                "terrain": {}, "sprites": []}
    for name, biome in TERRAIN.items():
        path = source / "terrain" / name
        manifest["inputs"]["terrain/" + name] = sha(path)
        sheet = Image.open(path).convert("RGBA")
        labels = [0] * (sheet.size[0] * sheet.size[1])
        boxes = components(sheet, labels)
        first = min(boxes, key=lambda b: (b[1] // 200, b[0]))
        folder = OUT / "terrain"
        folder.mkdir(exist_ok=True)
        entry = {"box": list(first[:4])}
        if not biome.startswith("stairs_"):
            for face, image in cube_faces(sheet, first).items():
                # Tops come from terrain_art.py (hand-drawn tiles); only sides here.
                if face == "top":
                    continue
                target = folder / f"{biome}_{face}.png"
                image.save(target)
                entry[face] = f"res://assets/runtime/world/pack/terrain/{target.name}"
        else:
            crop = clean_sprite(isolate(sheet, first, labels))
            target = folder / f"{biome}.png"
            crop.save(target)
            entry["sprite"] = f"res://assets/runtime/world/pack/terrain/{target.name}"
        manifest["terrain"][biome] = entry
    for rel, (kind, factor) in SPRITE_SHEETS.items():
        path = source / rel
        manifest["inputs"][rel] = sha(path)
        sheet = Image.open(path).convert("RGBA")
        folder = OUT / kind
        folder.mkdir(exist_ok=True)
        labels = [0] * (sheet.size[0] * sheet.size[1])
        for index, box in enumerate(components(sheet, labels)):
            sprite = clean_sprite(isolate(sheet, box, labels), factor)
            bbox = sprite.getchannel("A").getbbox()
            if bbox is None:
                continue
            sprite = sprite.crop(bbox)
            sid = f"{kind}_{index:02d}"
            target = folder / f"{sid}.png"
            sprite.save(target)
            manifest["sprites"].append({"id": sid, "kind": kind, "sheet": rel,
                                        "source_box": list(box[:4]), "size": list(sprite.size),
                                        "world_height_m": round(sprite.size[1] / PX_PER_METRE, 3),
                                        "texture": f"res://assets/runtime/world/pack/{kind}/{sid}.png"})
    (OUT / "pack_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"terrain biomes: {len(manifest['terrain'])}, sprites: {len(manifest['sprites'])}")


if __name__ == "__main__":
    main()
