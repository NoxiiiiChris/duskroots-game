#!/usr/bin/env python3
"""The element discs: each element's approved symbol on a disc of its own ramp.

Beside the 48 px material discs an element stands as a disc of the same size
(user 2026-10-11, mockup B): its symbol of
game/assets/runtime/ui/element_symbols/v1, two disc pixels per texel, centred
on the two ground tones of the element's ramp. The result is a plain sheet of
snapped pictures like a generated one, which tone_slots.py turns into masters
(icons.json, sheet E1, colour "own").

Usage:
    python3 tools/ability_icons/element_discs.py OUT.png
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

from tone_slots import ELEMENTS, SLOTS, load_icons, load_ramps

ROOT = Path(__file__).resolve().parents[2]
SYMBOLS = ROOT / "game/assets/runtime/ui/element_symbols/v1"
SYMBOL_ATLAS, SYMBOL_INDEX, SYMBOL_SIZE = "element.png", "index.json", "large"
ZOOM = 2                    # disc pixels per symbol texel
COLS = 4                    # pictures across the sheet
RIM = 3                     # width of the disc's rim in its lighter ground tone
SOLID = 128                 # alpha from which a symbol texel is drawn
GROUND, RIM_TONE = SLOTS.index("ground_0"), SLOTS.index("ground_1")


def disc_of(symbol: Image.Image, ramp: list[tuple[int, int, int]], art: int) -> Image.Image:
    """`symbol` enlarged and centred on a ground disc of `ramp`, art x art."""
    picture = Image.new("RGB", (art, art), ramp[GROUND])
    put = picture.load()
    for y in range(art):
        for x in range(art):
            if ((x + 0.5 - art / 2) ** 2 + (y + 0.5 - art / 2) ** 2) ** 0.5 > art / 2 - RIM: put[x, y] = ramp[RIM_TONE]
    large = symbol.resize((symbol.width * ZOOM, symbol.height * ZOOM), Image.NEAREST)
    left, top = (art - large.width) // 2, (art - large.height) // 2
    for y in range(large.height):
        for x in range(large.width):
            r, g, b, a = large.getpixel((x, y))
            if a >= SOLID: put[left + x, top + y] = (r, g, b)
    return picture


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    art, ramps = load_icons()["art"], load_ramps()
    index = json.loads((SYMBOLS / SYMBOL_INDEX).read_text(encoding="utf-8"))
    atlas = Image.open(SYMBOLS / SYMBOL_ATLAS).convert("RGBA")
    elements = [element for element in ELEMENTS if element in index["symbols"]]
    sheet = Image.new("RGB", (COLS * art, -(-len(elements) // COLS) * art))
    for place, element in enumerate(elements):
        x, y, w, h = index["symbols"][element][SYMBOL_SIZE]
        picture = disc_of(atlas.crop((x, y, x + w, y + h)), ramps[element], art)
        colours = len(picture.getcolors(art * art))
        if colours > len(SLOTS): raise SystemExit(f"{element}: {colours} colours, a master holds {len(SLOTS)}")
        sheet.paste(picture, (place % COLS * art, place // COLS * art))
        print(f"{place + 1} {element}: {colours} colours")
    args.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out)
    print(args.out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
