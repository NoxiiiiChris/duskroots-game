"""Placeholder matter icons of the cave ores (plain Python + Pillow).

    python3 tools/cave_ui_icons.py   -> game/art/2d/ui/cave/mat_<id>{,_sm,_hd}.png

Like the fragment-mob placeholders (tools/fragment_ui_icons.py, whose drawing it uses): one 16 px
ore lump with the navy outline in each ore's colours, scaled with nearest neighbour to the
rift-tool icon sizes, until the user's own icons are reviewed. Copper, iron, silver and
Dämmererz (user 2026-10-10: the ores of a cave's veins, ingredients for now).
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

from fragment_ui_icons import SCALES, SIZE, icon

OUT = Path(__file__).resolve().parents[1] / "game" / "art" / "2d" / "ui" / "cave"
# a: rock shadow, b: rock, c: ore, d: ore glint.
ROCK = {"a": (52, 54, 64), "b": (92, 96, 108)}
ORES = {
    "copper": {"c": (200, 116, 58), "d": (246, 192, 138)},
    "iron": {"c": (138, 106, 94), "d": (200, 188, 180)},
    "silver": {"c": (180, 192, 210), "d": (244, 248, 255)},
    "dusk_ore": {"c": (138, 92, 216), "d": (232, 216, 255)},
}
LUMP = [
    "................",
    "................",
    ".....bbbb.......",
    "...bbbcdbbb.....",
    "..bbbccccbbbb...",
    "..bbbbccbbdcbb..",
    ".bbcbbbbbbccbb..",
    ".bcdcbbbbbbcbbb.",
    ".bbccbbcdbbbbba.",
    ".bbbbbbcccbbbaa.",
    ".abbbbbbccbbaaa.",
    ".aabbcbbbbbaaaa.",
    "..aacdcbbaaaaa..",
    "...aaccaaaaaa...",
    ".....aaaaaa.....",
    "................",
]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    assert len(LUMP) == SIZE and all(len(row) == SIZE for row in LUMP)
    for name, colours in ORES.items():
        base = icon({**ROCK, **colours}, LUMP)
        for suffix, size in SCALES.items():
            base.resize((size, size), Image.NEAREST).save(OUT / f"mat_{name}{suffix}.png")
    print(sorted(path.name for path in OUT.glob("*.png")))


if __name__ == "__main__":
    main()
