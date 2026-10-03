"""Overview picture of the props' placement (forest composition, 2026-10-03):
draws the candidates that `game/tests/export_grove_scatter.gd` exported
(the game's real WorldPropScatter, no game start) with their sprites on a
plain ground, nearest first painted last. The projection is the game's
approximately (x across, z away, the ground foreshortened by the camera's
elevation); light, shadows, terrain and cover look are not the game's.

    python3 tools/blender_pixel/props/grove_overview.py [biome,biome,...]

Reads and writes artifacts/forest-composition/ (scatter_<biome>.json ->
overview_<biome>.png).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import world_props as wp  # noqa: E402

FOLDER = wp.REPO / "artifacts/forest-composition"
GROUND = (88, 128, 62, 255)
LABEL_BAR = (20, 26, 20, 255)
LABEL = (235, 235, 215, 255)
LABEL_PX = 22
FORESHORTEN = math.sin(math.radians(wp.ELEVATION_DEG))
# Room above the strip for the tallest crowns and below it for the nearest props (px).
HEADROOM_PX = 240
FOOTROOM_PX = 40


def overview(biome: str) -> Path:
    data = json.loads((FOLDER / f"scatter_{biome}.json").read_text())
    entries = {p["id"]: p for p in json.loads(wp.REGISTRY.read_text())["props"]}
    width_m, depth_m = data["metres"]
    width, height = int(width_m * wp.PX_PER_METRE), int(depth_m * wp.PX_PER_METRE * FORESHORTEN) + HEADROOM_PX + FOOTROOM_PX
    image = Image.new("RGBA", (width, height), GROUND)
    sprites: dict = {}
    for prop in sorted(data["props"], key=lambda p: -p["z"]):
        entry = entries[prop["id"]]
        key = (prop["id"], prop["flip"])
        if key not in sprites:
            sprite = Image.open(entry["texture"].replace("res://", str(wp.REPO / "game") + "/")).convert("RGBA")
            sprites[key] = sprite.transpose(Image.FLIP_LEFT_RIGHT) if prop["flip"] else sprite
        sprite = sprites[key]
        ax, ay = entry["anchor_px"]
        if prop["flip"]:
            ax = sprite.width - ax
        x = int(prop["x"] * wp.PX_PER_METRE - ax)
        y = int(height - FOOTROOM_PX - prop["z"] * wp.PX_PER_METRE * FORESHORTEN - ay)
        _paste(image, sprite, x, y)
    counts: dict = {}
    for prop in data["props"]:
        counts[prop["layer"]] = counts.get(prop["layer"], 0) + 1
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, width, LABEL_PX), fill=LABEL_BAR)
    draw.text((8, 5), f"{biome}, seed {data['seed']}, {width_m:.0f} x {depth_m:.0f} m: " +
              ", ".join(f"{layer} {n}" for layer, n in sorted(counts.items())), fill=LABEL)
    path = FOLDER / f"overview_{biome}.png"
    image.save(path)
    return path


def _paste(image: Image.Image, sprite: Image.Image, x: int, y: int) -> None:
    """Composites the part of `sprite` at (x, y) that lies on the image."""
    left, top = max(0, -x), max(0, -y)
    right, bottom = min(sprite.width, image.width - x), min(sprite.height, image.height - y)
    if right > left and bottom > top:
        image.alpha_composite(sprite.crop((left, top, right, bottom)), (x + left, y + top))


def main() -> None:
    biomes = sys.argv[1].split(",") if len(sys.argv) > 1 else [p.stem.removeprefix("scatter_") for p in FOLDER.glob("scatter_*.json")]
    for biome in biomes:
        print(overview(biome))


if __name__ == "__main__":
    main()
