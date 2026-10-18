"""Placeholder matter icons of the cave ores (plain Python + Pillow).

    python3 tools/cave_ui_icons.py   -> game/art/2d/ui/cave/mat_<id>{,_sm,_hd}.png

Like the fragment-mob placeholders (tools/fragment_ui_icons.py, whose drawing it uses): one 16 px
ore lump with the navy outline in each ore's colours, scaled with nearest neighbour to the
rift-tool icon sizes, until the user's own icons are reviewed. Copper, iron, silver and
Dämmererz (user 2026-10-10: the ores of a cave's veins, ingredients for now), and what the cave
creatures leave: glow dust and spider silk. The cave wardens' Wirbelkern, one per element (user
2026-10-16: ingredients with placeholder icons, their use open): a glowing core in a ring of its
whirl, in the element's tint (Entity.ELEMENT_TINTS) and the particle tint (ElementMatrix) as glint.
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
# What the cave creatures leave (user 2026-10-10): the Glimmfalter's glow dust (a small heap with
# motes above it) and the Hohlspinne's spider silk (a wound skein with a loose end).
DROPS = {
    "glow_dust": ({"a": (150, 128, 90), "b": (214, 190, 132), "c": (250, 236, 190), "d": (255, 255, 240)}, [
        "................",
        "......d.........",
        "..........d.....",
        "....c...........",
        "........c...d...",
        "...d............",
        "......c...c.....",
        "................",
        ".......cc.......",
        "......cddc......",
        ".....bcdccb.....",
        "....bccccccb....",
        "...abbccccbba...",
        "..aabbbbbbbbaa..",
        "...aaaaaaaaaa...",
        "................",
    ]),
    "spider_silk": ({"a": (104, 98, 86), "b": (135, 129, 114), "c": (178, 170, 150), "d": (232, 222, 196)}, [
        "................",
        "................",
        ".....cccc.......",
        "...ccddddcc.....",
        "..cddcccdddc....",
        "..cdcdddccdc....",
        ".bcddcccdddcb...",
        ".bcdcdddccdcb...",
        ".bccdcccddccb...",
        "..bccdddcccb....",
        "..abbccccbba....",
        "...aabbbbaa.d...",
        ".....aaaa..d....",
        "..........dc....",
        ".........cd.....",
        "................",
    ]),
}

# a: dark rim, b: whirl band, c: core, d: core glint (the element's colours below).
WHIRL = [
    "................",
    "......bbbb......",
    "....bb....bb....",
    "...b..aaaa..b...",
    "..b..accdca..b..",
    "..b.acccddca.b..",
    ".b..acccdcca..b.",
    ".b..accccccca.b.",
    ".b..accccccca.b.",
    ".b..aacccccaa.b.",
    "..b..aaccaa..b..",
    "..b...aaaa...b..",
    "...b........b...",
    "....bb....bb....",
    "......bbbb......",
    "................",
]
# element -> (tint, glint): Entity.ELEMENT_TINTS and ElementMatrix.PARTICLES.
ELEMENT_COLOURS = {
    "nature": ((120, 196, 96), (158, 224, 122)),
    "earth": ((176, 138, 90), (200, 160, 112)),
    "water": ((74, 154, 214), (138, 200, 248)),
    "flame": ((232, 112, 74), (255, 154, 85)),
    "frost": ((154, 214, 236), (223, 246, 255)),
    "sun": ((245, 188, 69), (255, 217, 120)),
    "moon": ((207, 208, 234), (228, 230, 255)),
    "star": ((230, 210, 255), (242, 228, 255)),
}


def _darker(colour: tuple[int, int, int], share: float) -> tuple[int, int, int]:
    return tuple(int(channel * share) for channel in colour)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    assert len(LUMP) == SIZE and all(len(row) == SIZE for row in LUMP)
    icons = {name: icon({**ROCK, **colours}, LUMP) for name, colours in ORES.items()}
    for name, (colours, rows) in DROPS.items():
        assert len(rows) == SIZE and all(len(row) == SIZE for row in rows), name
        icons[name] = icon(colours, rows)
    assert len(WHIRL) == SIZE and all(len(row) == SIZE for row in WHIRL)
    for element, (tint, glint) in ELEMENT_COLOURS.items():
        colours = {"a": _darker(tint, 0.45), "b": _darker(tint, 0.8), "c": tint, "d": glint}
        icons[f"whirl_core_{element}"] = icon(colours, WHIRL)
    for name, base in icons.items():
        for suffix, size in SCALES.items():
            base.resize((size, size), Image.NEAREST).save(OUT / f"mat_{name}{suffix}.png")
    print(sorted(path.name for path in OUT.glob("*.png")))


if __name__ == "__main__":
    main()
