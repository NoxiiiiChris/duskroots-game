#!/usr/bin/env python3
"""Ground decals under world props: the ground where a prop stands.

User 2026-09-27: props must look really connected to the ground (they read
pasted on). Every main prop gets a flat decal on the terrain under its foot,
drawn like the ground tiles (terrain_art.py palettes, stamps and rim rule,
32 px per metre, hard alpha): a hollow of darker ground whose upper-left
edge takes the outline tone (light from the upper left, like the tiles),
a broken rim of shade-tone pixel clumps that fades into the tile, and per
kind the ground a prop makes: dirt and pebbles at rocks, dark earth and
fallen leaves under trees, leaves under bushes; snow drifts, sand drifts,
mud, gravel and moss per texture set. The game tints them like the terrain
(TerrainPresenter.SURFACES), so grove and forest reuse the grass set.

Each set also exports its fringe style (tones, blades/drift/gravel, sizes
in metres): the game grows the ground up every prop's own bottom contour
from it (PropGroundFringe, user 2026-09-28: the fringe must wrap the prop
naturally, computed per prop, usable for future props).

Output: game/assets/runtime/world/props/ground/ground_decals_<set>.png (one
atlas per texture set: rows rock/tree/bush, columns size x variant) and
ground_decals.json (regions in px, metres per size, fringe style per set).
Usage: python3 tools/tile_pack/ground_decals.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image

from terrain_art import LEAVES, PALETTES, PEBBLE, TUFTS, hashed, rgb

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/runtime/world/props/ground"
PX_PER_METRE = 32
SIZES_M = [1.0, 1.6, 2.4, 3.4]
VARIANTS = 2
KINDS = ["rock", "tree", "bush"]
SETS = ["grass", "stone", "snow", "desert", "swamp", "magic"]
PAD = 2
# Radii (share of the decal radius): the hollow (the ground the prop made)
# inside a calm ring of the tile's shade tone.
HOLLOW = 0.5
RING_LEAN = 0.12
# Hollow tones per set and kind: (main, clump); None = the set's own tones.
HOLLOWS = {
    ("swamp", "rock"): ("2c3d33", "26332b"), ("swamp", "tree"): ("2c3d33", "26332b"),
    ("desert", "rock"): ("b77e40", "9c6a36"), ("desert", "tree"): ("b77e40", "9c6a36"),
}


def noise(x: float, y: float, cells: float, salt: int) -> float:
    """Smooth value noise on an unbounded lattice (`cells` px per cell)."""
    fx, fy = x / cells, y / cells
    x0, y0 = math.floor(fx), math.floor(fy)
    tx, ty = fx - x0, fy - y0
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a, b = hashed(x0, y0, salt), hashed(x0 + 1, y0, salt)
    c, d = hashed(x0, y0 + 1, salt), hashed(x0 + 1, y0 + 1, salt)
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def decal(name: str, kind: str, size: int, variant: int) -> Image.Image:
    palette = PALETTES[name]
    salt = 1000 * SETS.index(name) + 100 * KINDS.index(kind) + 10 * variant + size
    radius = size / 2 - 1
    centre = (size - 1) / 2
    shade, outline, light, high = (rgb(palette[k]) for k in ("shade", "outline", "light", "high"))
    tones = HOLLOWS.get((name, kind))
    main, clump = (rgb(tones[0]), rgb(tones[1])) if tones else (shade, outline)
    if kind == "bush" and not tones:
        main, clump = shade, outline
    # Zone per pixel: 1 shade ring, 2 hollow; the edges wander (low noise).
    # The ring leans to the lower right (the shade side, light from the upper
    # left) and wanders strongly, so it never reads as a disc.
    zone = {}
    lean = RING_LEAN * radius
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - centre, y - centre) / radius
            ring = math.hypot(x - centre - lean, y - centre - lean) / radius
            t = ring / (0.62 + 0.38 * noise(x, y, max(5.0, size / 3.5), salt))
            if d < HOLLOW * (0.85 + 0.3 * noise(x, y, max(4.0, size / 8), salt + 3)):
                zone[(x, y)] = 2
            elif t < 0.92 and (name != "stone" or noise(x, y, 5.0, salt + 19) > 0.5):
                zone[(x, y)] = 1
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = image.load()
    for (x, y), z in zone.items():
        if z == 1:
            px[x, y] = shade + (255,)
            continue
        # Hollow: one tone with a few clumps; its upper-left edge takes the
        # outline (light from the upper left, as on the tiles).
        colour = clump if noise(x, y, 4.0, salt + 11) > 0.64 else main
        if zone.get((x - 1, y - 1), 0) < 2:
            colour = outline if tones or name != "grass" else clump
        px[x, y] = colour + (255,)

    def put(sx: int, sy: int, rows: list[str], colours: dict) -> None:
        for dy, row in enumerate(rows):
            for dx, key in enumerate(row):
                if key != "." and zone.get((sx + dx, sy + dy), 0) > 0:
                    px[sx + dx, sy + dy] = colours[key] + (255,)

    def spots(count: int, lo: float, hi: float, extra: int):
        for i in range(count):
            angle = hashed(i, 1, salt + extra) * math.tau
            r = (lo + (hi - lo) * hashed(i, 2, salt + extra)) * radius
            yield int(centre + math.cos(angle) * r), int(centre + math.sin(angle) * r), hashed(i, 3, salt + extra)

    stones = [rgb(c) for c in palette["stone"]]
    pebble = {"O": stones[0], "B": stones[1], "L": stones[2]}
    per = max(1, size // 16)
    if kind == "rock" or name in ("stone", "magic"):
        for x, y, r in spots(per * (3 if name == "stone" else 2), 0.35, 0.95, 21):
            put(x - 2, y - 2, PEBBLE if r < 0.4 else [".O.", "OBL", ".O."], pebble)
    if name == "snow":
        # Drift: a bright crest on the upper-left of the hollow, blue shade below-right.
        for (x, y), z in zone.items():
            if z == 2 and zone.get((x + 2, y + 2), 0) == 2 and zone.get((x - 2, y - 2), 0) < 2:
                px[x, y] = high + (255,)
    if name == "stone":
        moss = [rgb(c) for c in palette["moss"]]
        for (x, y), z in zone.items():
            if z == 1 and noise(x, y, 6.0, salt + 13) > 0.62:
                px[x, y] = moss[0 if noise(x, y, 6.0, salt + 17) < 0.5 else 1] + (255,)
    if name == "magic":
        glow = [rgb(c) for c in palette["glow"]]
        for x, y, r in spots(per, 0.2, 0.8, 31):
            if zone.get((x, y), 0) == 2:
                px[x, y] = glow[int(r * 2)] + (255,)
    if name in ("grass", "swamp") and kind in ("tree", "bush"):
        leaf = {"L": light, "S": shade}
        for x, y, r in spots(per * (4 if kind == "tree" else 2), 0.3, 1.0, 41):
            put(x, y, LEAVES[int(r * len(LEAVES))], leaf)
    if name in ("grass", "swamp"):
        # Tufts on the rim: the fringe where the prop's ground meets the field.
        blades = {"L": light, "S": shade}
        for x, y, r in spots(per * 3, 0.7, 0.95, 51):
            put(x - 2, y - 3, TUFTS[int(r * len(TUFTS))], blades)
    return image


# Taller tufts for the fringe (the ground's own TUFTS stamps come first):
# L light blade, S shade root.
TALL_TUFTS = [
    ["L...L.", ".L..L.", ".L.L..", "..LSL.", "..SS.."],
    ["..L...", "L.L..L", ".LL.L.", ".LSLL.", "..SS.."],
    ["L..L..", ".L.L.L", ".L.LL.", "..LSL.", "..SL..", "..S..."],
    [".L...L", "..L.L.", "L.L.L.", ".LLSL.", ".LSS..", "..S..."],
]


def fringe_style(name: str) -> dict:
    """How the ground grows up the foot of a prop in this set. The game draws
    it per prop along the sprite's own bottom contour (PropGroundFringe), in
    the sprite's pixel grid; sizes are metres so every prop scales alike."""
    palette = PALETTES[name]
    tones = {k: palette[k] for k in ("outline", "shade", "base", "light", "high")}
    mode = {"grass": "blades", "swamp": "blades", "magic": "blades", "snow": "drift", "desert": "drift"}.get(name, "gravel")
    style = {"mode": mode, "tones": tones, "stones": palette["stone"],
             # Blade or drift height, how far above the ground the contour may
             # rise and still be hugged, and the ragged edge onto the ground.
             "height_m": {"swamp": 0.38, "snow": 0.2, "desert": 0.18, "stone": 0.12}.get(name, 0.3),
             "reach_m": 0.22, "drop_m": 0.12,
             "density": {"magic": 0.6, "swamp": 0.7}.get(name, 0.8),
             "mass": palette["wet"][0] if name == "swamp" else palette["shade"],
             "tip": palette.get("glow", [palette["high"]])[0] if name == "magic" else palette["high"],
             "tip_share": 0.18 if name == "magic" else 0.35}
    if mode == "blades":
        style["tufts"] = sorted(TUFTS + TALL_TUFTS, key=len)
    if name == "stone":
        style["moss"] = palette["moss"]
    return style


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    cells = [(round(m * PX_PER_METRE), v) for m in SIZES_M for v in range(VARIANTS)]
    width = sum(s + 2 * PAD for s, _ in cells)
    row = max(s for s, _ in cells) + 2 * PAD
    index = {"px_per_metre": PX_PER_METRE, "sizes_m": SIZES_M, "variants": VARIANTS, "sets": {}}
    for name in SETS:
        atlas = Image.new("RGBA", (width, row * len(KINDS)), (0, 0, 0, 0))
        regions = {}
        for k, kind in enumerate(KINDS):
            x = 0
            for size, variant in cells:
                atlas.alpha_composite(decal(name, kind, size, variant), (x + PAD, k * row + PAD))
                regions[f"{kind}_{size}_{variant}"] = [x + PAD, k * row + PAD, size, size]
                x += size + 2 * PAD
        atlas.save(OUT / f"ground_decals_{name}.png")
        index["sets"][name] = {"texture": f"res://assets/runtime/world/props/ground/ground_decals_{name}.png",
                               "size": list(atlas.size), "regions": regions, "fringe": fringe_style(name)}
        print(f"ground_decals_{name}.png {atlas.size}")
    (OUT / "ground_decals.json").write_text(json.dumps(index, indent=2) + "\n")


if __name__ == "__main__":
    main()
