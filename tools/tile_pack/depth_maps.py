#!/usr/bin/env python3
"""Volume for flat prop sprites: ground footprint + normal/height maps.

Called by catalog.py for every placed pack prop. Pure PIL (no numpy).

Footprint: the opaque width of the sprite's ground band (rocks, bushes and
wood: the lowest quarter of the opaque rows; trees: the trunk rows just above
the anchor), in pixels plus the band centre. The catalog turns it into a
collision box/cylinder that matches what the player sees.

Depth map (<id>_n.png in pack/depth/): a height field built per role from a
chamfer distance transform of the alpha outline
    rock  - rounded dome, flattened top
    bush  - sphere
    tree  - sphere for the crown, horizontal cylinder profile for the trunk
    wood  - soft dome
plus a luminance high-pass (bright = raised, dark cracks = recessed). Sobel
gives the tangent-space normal (RGB, OpenGL +Y up); alpha stores the height
as 1..255 inside the sprite and exactly 0 outside, so the map is transparent
exactly where the colour sprite is. Colour sprites are never modified.
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image

IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
compress/normal_map=2
mipmaps/generate=false
process/fix_alpha_border=false
process/premult_alpha=false
detect_3d/compress_to=0
"""


def _mask(image: Image.Image) -> list[list[bool]]:
    alpha = image.getchannel("A")
    w, h = image.size
    data = list(alpha.getdata())
    return [[data[y * w + x] > 127 for x in range(w)] for y in range(h)]


def _distance(mask: list[list[bool]]) -> list[list[float]]:
    """Chamfer 3-4 distance (in pixels) from each opaque pixel to the outside."""
    h, w = len(mask), len(mask[0])
    big = 10 ** 6
    d = [[big if mask[y][x] else 0 for x in range(w)] for y in range(h)]

    def get(x: int, y: int) -> int:
        return d[y][x] if 0 <= x < w and 0 <= y < h else 0

    for y in range(h):
        for x in range(w):
            if d[y][x]:
                d[y][x] = min(d[y][x], get(x - 1, y) + 3, get(x, y - 1) + 3, get(x - 1, y - 1) + 4, get(x + 1, y - 1) + 4)
    for y in range(h - 1, -1, -1):
        for x in range(w - 1, -1, -1):
            if d[y][x]:
                d[y][x] = min(d[y][x], get(x + 1, y) + 3, get(x, y + 1) + 3, get(x + 1, y + 1) + 4, get(x - 1, y + 1) + 4)
    return [[v / 3.0 for v in row] for row in d]


def _rows(mask: list[list[bool]]) -> list[tuple[int, int, int]]:
    """(y, first_x, last_x) for every row with opaque pixels, top to bottom."""
    result = []
    for y, row in enumerate(mask):
        xs = [x for x, v in enumerate(row) if v]
        if xs:
            result.append((y, xs[0], xs[-1]))
    return result


def trunk_rows(rows: list[tuple[int, int, int]]) -> list[tuple[int, int, int]]:
    """Narrow rows at the bottom of a tree (below the crown)."""
    widest = max(r[2] - r[1] + 1 for r in rows)
    trunk = []
    for row in reversed(rows):
        if row[2] - row[1] + 1 > 0.4 * widest:
            break
        trunk.append(row)
    return trunk


def footprint(image: Image.Image, role: str) -> dict:
    """Ground band width/centre in pixels."""
    rows = _rows(_mask(image))
    if not rows:
        return {"width_px": 0.0, "center_px": image.size[0] / 2}
    if role == "tree":
        band = trunk_rows(rows)
        # Roots flare in the lowest rows; the trunk above them is the body.
        band = band[2:8] if len(band) > 4 else band[:6]
        if not band:
            band = rows[-3:]
    else:
        count = max(2, len(rows) // 4)
        band = rows[-count:]
    widths = sorted(r[2] - r[1] + 1 for r in band)
    lefts = sorted(r[1] for r in band)
    rights = sorted(r[2] for r in band)
    # Trees: median trunk width; others: the widest ground row (what you bump into).
    width = widths[len(widths) // 2] if role == "tree" else widths[-1]
    left = lefts[len(lefts) // 2] if role == "tree" else lefts[0]
    right = rights[len(rights) // 2] if role == "tree" else rights[-1]
    return {"width_px": float(width), "center_px": (left + right + 1) / 2}


def height_field(image: Image.Image, role: str) -> list[list[float]]:
    mask = _mask(image)
    w, h = image.size
    dist = _distance(mask)
    dmax = max(max(row) for row in dist) or 1.0
    rows = _rows(mask)
    trunk = {r[0]: r for r in trunk_rows(rows)} if role == "tree" and rows else {}
    field = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            t = min(1.0, dist[y][x] / dmax)
            if y in trunk:
                _, first, last = trunk[y]
                half = max(1.0, (last - first + 1) / 2)
                u = (x - (first + last) / 2) / half
                v = math.sqrt(max(0.0, 1.0 - u * u)) * 0.6
            elif role in ("bush", "tree"):
                v = math.sqrt(max(0.0, 1.0 - (1.0 - t) ** 2))
            elif role == "rock":
                v = min(t ** 0.5, 0.85) / 0.85
            else:
                v = t ** 0.6
            field[y][x] = v
    # Luminance high-pass (5x5 box) adds cracks, facets and leaf clusters.
    rgb = image.convert("RGB")
    lum = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b = rgb.getpixel((x, y))
            lum[y][x] = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            total, count = 0.0, 0
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and 0 <= yy < h and mask[yy][xx]:
                        total += lum[yy][xx]
                        count += 1
            field[y][x] = min(1.0, max(0.0, field[y][x] + 0.25 * (lum[y][x] - total / count) * 2.0))
    return field


def normal_image(image: Image.Image, role: str, relief_px: float = 6.0) -> Image.Image:
    mask = _mask(image)
    w, h = image.size
    field = height_field(image, role)
    dist_scale = max(4.0, min(w, h) / 4.0)
    out = Image.new("RGBA", (w, h), (128, 128, 255, 0))
    pixels = out.load()

    def at(x: int, y: int) -> float:
        x = min(w - 1, max(0, x))
        y = min(h - 1, max(0, y))
        return field[y][x]

    scale = relief_px * dist_scale / 8.0
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            gx = (at(x + 1, y - 1) + 2 * at(x + 1, y) + at(x + 1, y + 1)) - (at(x - 1, y - 1) + 2 * at(x - 1, y) + at(x - 1, y + 1))
            gy = (at(x - 1, y + 1) + 2 * at(x, y + 1) + at(x + 1, y + 1)) - (at(x - 1, y - 1) + 2 * at(x, y - 1) + at(x + 1, y - 1))
            # Image y points down; the map uses OpenGL +Y up.
            nx, ny, nz = -gx * scale / 8.0, gy * scale / 8.0, 1.0
            length = math.sqrt(nx * nx + ny * ny + nz * nz)
            nx, ny, nz = nx / length, ny / length, nz / length
            height = max(1, min(255, int(round(field[y][x] * 255))))
            pixels[x, y] = (int(round((nx * 0.5 + 0.5) * 255)), int(round((ny * 0.5 + 0.5) * 255)),
                            int(round((nz * 0.5 + 0.5) * 255)), height)
    return out


def write_normal(image: Image.Image, role: str, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    normal_image(image, role).save(path)
    import_path = path.with_name(path.name + ".import")
    if not import_path.exists():
        import_path.write_text(IMPORT_TEMPLATE)
