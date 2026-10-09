#!/usr/bin/env python3
"""Combat symbols of the mode wheel (A4.8 part 6, user 2026-10-09): today's
attack and the four focus forms as HD pixel art without a gold rim, in the
colour of the player's element.

`symbols.json` holds one hand-editable 40 px tone map per symbol ('.' empty,
1 line, 2 to 7 dark to light, 8 glint). Every element paints the same map
with its own ramp from the element symbols' base colours; "rift" is the
tool's teal for a player without an element.

  build_combat_symbols.py            review sheet -> build/combat_symbols/
  build_combat_symbols.py --export   also writes the runtime version folder
                                     (refuses to overwrite an existing one)
  build_combat_symbols.py --check    the runtime folder matches the source

A changed symbol is a new reviewed version: raise VERSION, never export over
an approved folder.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
SOURCE = HERE / 'symbols.json'
ELEMENT_SOURCE = ROOT / 'tools/element_symbols/symbols.json'
BUILD = ROOT / 'build/combat_symbols'
VERSION = 1
RUNTIME = ROOT / f'game/assets/runtime/ui/combat_symbols/v{VERSION}'
SYMBOLS = ('strike', 'blade', 'force', 'thread', 'shard')
RIFT = 'rift'
ATLAS, INDEX = 'combat_symbols.png', 'index.json'

# The ramp from a base colour: tone 5 is the base; darker tones lean to the
# cool side, lighter ones go towards white.
LINE_COLOUR = (10, 12, 24)
DARK_FACTORS = {2: 0.30, 3: 0.46, 4: 0.68}
DARK_TINT = (0.90, 0.97, 1.10)
LIGHT_MIXES = {6: 0.26, 7: 0.52, 8: 0.90}

SHEET_GROUND, HUD_FILL = (40, 42, 54), (13, 18, 31)
SHEET_ZOOM, SHEET_PAD = 6, 12
# Texels per screen pixel as the wheel draws a symbol (HUD scale 2 and 4).
REAL_ZOOMS = (1, 2)


def fail(message: str) -> None:
    print(f'combat symbols: {message}', file=sys.stderr)
    sys.exit(1)


def load() -> dict:
    data = json.loads(SOURCE.read_text(encoding='utf-8'))
    alphabet, side = data['tones'], data['size']
    maps = {}
    for symbol in SYMBOLS:
        rows = data['symbols'][symbol]
        if len(rows) != side or any(len(row) != side for row in rows): fail(f'{symbol}: not {side} x {side}')
        if any(tone not in alphabet for row in rows for tone in row): fail(f'{symbol}: unknown tone')
        maps[symbol] = [[alphabet.index(tone) for tone in row] for row in rows]
    bases = {RIFT: data['rift_colour']}
    bases.update(json.loads(ELEMENT_SOURCE.read_text(encoding='utf-8'))['base_colours'])
    return {'data': data, 'maps': maps, 'bases': bases}


def ramp(base: str) -> dict:
    colour = tuple(int(base[i:i + 2], 16) for i in (0, 2, 4))
    tones = {1: LINE_COLOUR, 5: colour}
    for tone, factor in DARK_FACTORS.items(): tones[tone] = tuple(min(255, round(c * factor * tint)) for c, tint in zip(colour, DARK_TINT))
    for tone, mix in LIGHT_MIXES.items(): tones[tone] = tuple(round(c + (255 - c) * mix) for c in colour)
    return tones


def paint(tones: list, base: str) -> Image.Image:
    colours = ramp(base)
    side = len(tones)
    image = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    for y in range(side):
        for x in range(side):
            if tones[y][x]: image.putpixel((x, y), colours[tones[y][x]] + (255,))
    return image


def build(loaded: dict) -> dict:
    """One atlas: a row per colour (rift, then the elements), a cell per symbol."""
    side = loaded['data']['size']
    colours = list(loaded['bases'])
    atlas = Image.new('RGBA', (side * len(SYMBOLS), side * len(colours)), (0, 0, 0, 0))
    for row, colour in enumerate(colours):
        for column, symbol in enumerate(SYMBOLS):
            atlas.paste(paint(loaded['maps'][symbol], loaded['bases'][colour]), (column * side, row * side))
    return {'atlas': atlas, 'index': {'version': VERSION, 'size': side, 'symbols': list(SYMBOLS), 'colours': colours}}


def sheet(loaded: dict) -> Image.Image:
    side = loaded['data']['size']
    cell = side * SHEET_ZOOM + SHEET_PAD
    colours = list(loaded['bases'])
    strip = side + 6
    height = SHEET_PAD + cell + sum(side * zoom + SHEET_PAD for zoom in REAL_ZOOMS) + strip + SHEET_PAD
    image = Image.new('RGBA', (SHEET_PAD + cell * len(SYMBOLS), height), SHEET_GROUND + (255,))
    for column, symbol in enumerate(SYMBOLS):
        x = SHEET_PAD + column * cell
        image.paste(HUD_FILL + (255,), (x, SHEET_PAD, x + cell - SHEET_PAD, height - SHEET_PAD))
        painted = paint(loaded['maps'][symbol], loaded['bases'][RIFT])
        image.alpha_composite(painted.resize((side * SHEET_ZOOM,) * 2, Image.NEAREST), (x, SHEET_PAD))
        top = SHEET_PAD + cell
        for zoom in REAL_ZOOMS:
            image.alpha_composite(painted.resize((side * zoom,) * 2, Image.NEAREST), (x + 8, top))
            top += side * zoom + SHEET_PAD
        # The element colours, one texel per pixel.
        for slot, colour in enumerate(colours[1:6]):
            image.alpha_composite(paint(loaded['maps'][symbol], loaded['bases'][colour]), (x + 4 + slot * (side + 6), top))
    return image


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(folder: Path, built: dict) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    built['atlas'].save(folder / ATLAS)
    index = dict(built['index'], sha256={ATLAS: digest(folder / ATLAS)})
    (folder / INDEX).write_text(json.dumps(index, indent=1) + '\n', encoding='utf-8')


def check(built: dict) -> None:
    if not (RUNTIME / INDEX).exists(): fail(f'{RUNTIME} is missing')
    stored = json.loads((RUNTIME / INDEX).read_text(encoding='utf-8'))
    if {key: stored.get(key) for key in built['index']} != built['index']: fail('the runtime index differs from the source')
    current = Image.open(RUNTIME / ATLAS).convert('RGBA')
    if current.size != built['atlas'].size or current.tobytes() != built['atlas'].tobytes(): fail('the runtime atlas differs from the source')
    if stored.get('sha256', {}).get(ATLAS) != digest(RUNTIME / ATLAS): fail('the runtime atlas hash differs from its index')
    print(f'combat symbols: v{VERSION} matches the source')


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--export', action='store_true')
    parser.add_argument('--check', action='store_true')
    arguments = parser.parse_args()
    loaded = load()
    built = build(loaded)
    if arguments.check:
        check(built)
        return
    BUILD.mkdir(parents=True, exist_ok=True)
    target = BUILD / f'review_v{VERSION}.png'
    sheet(loaded).save(target)
    print(f'combat symbols: review sheet {target}')
    if arguments.export:
        if RUNTIME.exists(): fail(f'{RUNTIME} exists; raise VERSION for a changed symbol')
        write(RUNTIME, built)
        print(f'combat symbols: exported {RUNTIME}')


if __name__ == '__main__':
    main()
