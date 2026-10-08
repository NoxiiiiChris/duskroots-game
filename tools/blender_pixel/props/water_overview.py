"""Overview picture of the water plants' placement (2026-10-08): draws the
plants that `game/tests/export_water_plants.gd` exported (the game's real
WorldWaterPlants on the natural terrain, no game start) with their sprites
on a raster of the area's ground and water, nearest painted last. The
projection is the game's approximately (x across, z away, the ground
foreshortened by the camera's elevation, no camera turn, no relief); the
water's tones, alphas and depth steps are the water shader's
(`terrain_water_surface.gdshaderinc`), so a submerged sprite is tinted per
pixel by the water over it. Light, cover and ripples are not the game's.

    python3 tools/blender_pixel/props/water_overview.py [tag,tag,...]

Reads and writes artifacts/water-plants/ (plants_<tag>.json ->
overview_<tag>.png).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import world_props as wp  # noqa: E402

FOLDER = wp.REPO / "artifacts/water-plants"
FORESHORTEN = math.sin(math.radians(wp.ELEVATION_DEG))
# Sprite rows per metre of height (an upright sprite at the camera's elevation).
ROW_PER_METRE = wp.PX_PER_METRE * math.cos(math.radians(wp.ELEVATION_DEG))
# The water shader's tones with their alphas, the depths (m) from which the
# mid and the deep tone show, and the band they blend over (4 x 4 Bayer).
TONES = (((102, 199, 209), 0.45), ((43, 133, 179), 0.68), ((20, 77, 138), 0.88))
MID_M, DEEP_M, BLEND_M = 0.4, 1.3, 0.3
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
# Raster flags of a column (export_water_plants.gd).
FROZEN, BROOK, POND, SPECIAL = 1, 2, 4, 8
# Ground per climate, a lake's bed, ice, and the film of a brook or pond (m).
GROUND = {"grass": (86, 112, 74), "grove": (104, 118, 70), "forest": (66, 98, 70), "stone": (124, 122, 132),
          "snow": (214, 220, 230), "desert": (196, 170, 118), "swamp": (84, 96, 66), "ash": (72, 68, 76),
          "magic": (74, 58, 130)}
BED = (128, 122, 100)
ICE = (190, 214, 232)
FILM_M = 0.2
LABEL_BAR = (20, 26, 36, 255)
LABEL = (235, 235, 215, 255)
LABEL_PX = 22
# Room above the area for the tallest plants and below it for the nearest (px).
HEADROOM_PX = 70
FOOTROOM_PX = 16


def through_water(colour: tuple, depth: float, x: int, y: int) -> tuple:
    """`colour` seen through `depth` metres of water at image pixel (x, y)."""
    if depth <= 0.0:
        return colour
    step = (BAYER[y % 4][x % 4] + 0.5) / 16.0
    tone = (depth - (MID_M - BLEND_M / 2)) / BLEND_M > step
    tone += (depth - (DEEP_M - BLEND_M / 2)) / BLEND_M > step
    water, alpha = TONES[tone]
    return tuple(int(round(c * (1.0 - alpha) + w * alpha)) for c, w in zip(colour, water))


def overview(tag: str) -> Path:
    data = json.loads((FOLDER / f"plants_{tag}.json").read_text())
    entries = {p["id"]: p for p in json.loads(wp.REGISTRY.read_text())["props"]}
    width_m, depth_m = data["metres"]
    column_px = data["column_m"] * wp.PX_PER_METRE
    row_px = column_px * FORESHORTEN
    width = int(width_m * wp.PX_PER_METRE)
    height = int(depth_m * wp.PX_PER_METRE * FORESHORTEN) + HEADROOM_PX + FOOTROOM_PX
    image = Image.new("RGB", (width, height), LABEL_BAR[:3])
    px = image.load()
    floor = height - FOOTROOM_PX
    wet = 0
    for row, line in enumerate(data["columns"]):
        for index, (level, water, flags, climate) in enumerate(line):
            depth = (water - level) * data["step_m"] if water is not None else (FILM_M if flags & (BROOK | POND) else 0.0)
            wet += depth > 0.0
            base = GROUND.get(climate, GROUND["grass"]) if water is None else BED
            for y in range(int(floor - (row + 1) * row_px), int(floor - row * row_px)):
                for x in range(int(index * column_px), int((index + 1) * column_px)):
                    px[x, y] = ICE if flags & FROZEN and depth > 0.0 else through_water(base, depth, x, y)
    sprites: dict = {}
    counts: dict = {}
    for plant in sorted(data["plants"], key=lambda p: -p["z"]):
        entry = entries[plant["id"]]
        counts[plant["habitat"]] = counts.get(plant["habitat"], 0) + 1
        if plant["id"] not in sprites:
            sprites[plant["id"]] = Image.open(entry["texture"].replace("res://", str(wp.REPO / "game") + "/")).convert("RGBA")
        sprite = sprites[plant["id"]]
        ax, ay = entry["anchor_px"]
        left = int(plant["x"] * wp.PX_PER_METRE - ax)
        top = int(floor - plant["z"] * wp.PX_PER_METRE * FORESHORTEN - ay)
        # A floating plant lies on the surface; the others stand on the ground under it.
        foot = 0.0 if plant["habitat"] == "afloat" else plant["depth"]
        source = sprite.load()
        for sy in range(sprite.height):
            for sx in range(sprite.width):
                r, g, b, a = source[sx, sy]
                x, y = left + sx, top + sy
                if a < 128 or not (0 <= x < width and 0 <= y < height):
                    continue
                px[x, y] = through_water((r, g, b), foot - (ay - sy) / ROW_PER_METRE, x, y)
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, width, LABEL_PX), fill=LABEL_BAR)
    area = wet * data["column_m"] ** 2
    total = sum(counts.values())
    draw.text((8, 5), f"{tag}: seed {data['seed']}, {width_m:.0f} x {depth_m:.0f} m, {total} plants ("
              + ", ".join(f"{habitat} {n}" for habitat, n in sorted(counts.items()))
              + f"), {total / max(area, 1.0) * 100.0:.0f} per 100 m2 of water", fill=LABEL)
    path = FOLDER / f"overview_{tag}.png"
    image.save(path)
    return path


def main() -> None:
    tags = sys.argv[1].split(",") if len(sys.argv) > 1 else [p.stem.removeprefix("plants_") for p in FOLDER.glob("plants_*.json")]
    for tag in tags:
        print(overview(tag))


if __name__ == "__main__":
    main()
