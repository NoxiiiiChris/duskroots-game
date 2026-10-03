#!/usr/bin/env python3
"""Renders the eight force runes for the promo clips (clip 05 finale).

The rune shapes are the Dämmerkodex rune script (tools/blender_pixel/ui/dusk_codex/pixelfont.py
RUNES), one per force in the order of the Ancients; the colours are the game's element tints
(game/scripts/entities/entity.gd ELEMENT_TINTS). Output: public/runes/<force>.png at one pixel per
rune texel with a one-pixel ink outline; Remotion scales them nearest-neighbour.
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "blender_pixel" / "ui" / "dusk_codex"))
from pixelfont import RUNES  # noqa: E402

OUT = Path(__file__).resolve().parents[1] / "public" / "runes"
# Force order of the Ancients (docs: narrative-and-cultures/ancients.md) and their element tints.
FORCES = {
    "nature": "#78c460", "earth": "#b08a5a", "water": "#4a9ad6", "flame": "#e8704a",
    "frost": "#9ad6ec", "sun": "#f5bc45", "moon": "#cfd0ea", "star": "#e6d2ff",
}
INK = (26, 18, 32, 255)


def render(rows: list[str], colour: str) -> Image.Image:
    width, height = len(rows[0]) + 2, len(rows) + 2
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    fill = tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    on = {(x + 1, y + 1) for y, row in enumerate(rows) for x, c in enumerate(row) if c == "X"}
    for x, y in on:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if (x + dx, y + dy) not in on:
                    image.putpixel((x + dx, y + dy), INK)
    for x, y in on:
        image.putpixel((x, y), fill)
    return image


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for index, (force, colour) in enumerate(FORCES.items()):
        render(RUNES[index % len(RUNES)], colour).save(OUT / f"{force}.png")
    print(f"{len(FORCES)} runes -> {OUT}")


if __name__ == "__main__":
    main()
