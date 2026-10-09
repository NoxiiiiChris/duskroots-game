#!/usr/bin/env python3
"""Element symbols: one hand-placed tone map per element (the five base and
the three special ones) and size
(tools/element_symbols/symbols.json), painted in the two styles the UI uses
and packed into one atlas per style.

  element   the element's own colour ramp, for the HUD, the energy tree and
            every dark ground
  ink       a pen drawing for codex pages: the contour in ink, the inner
            lines and the white-hot spots as accents in the element's
            colour, the parchment shows through

One shape serves every place: both styles come from the same tone map. The
tool fails on a wrong row length or an unknown tone.

  build_element_symbols.py            build + review sheet (build/element_symbols/)
  build_element_symbols.py --export   write the runtime folder (only after the
                                      user approved the sheet); an existing
                                      folder is never overwritten
  build_element_symbols.py --check    rebuild and compare the runtime folder
                                      pixel for pixel
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
SOURCE = HERE / 'symbols.json'
BUILD = ROOT / 'build/element_symbols'
VERSION = 1
RUNTIME = ROOT / f'game/assets/runtime/ui/element_symbols/v{VERSION}'

ELEMENTS = ('nature', 'earth', 'water', 'flame', 'frost', 'sun', 'moon', 'star')
SIZES = ('large', 'small')
STYLES = ('element', 'ink')
EMPTY, LINE, DEEP, SHADOW, BASE, LIGHT, HOT = range(7)
NEIGHBOURS = ((1, 0), (-1, 0), (0, 1), (0, -1))

# The element ramp from the base colour (ElementMatrix 'hud'): factors towards
# black for the dark tones, towards white for the light ones.
LINE_COLOUR = (10, 12, 24)
DEEP_FACTOR, SHADOW_FACTOR = 0.38, 0.62
LIGHT_MIX, HOT_MIX = 0.4, 0.85
# Ink: CodexPage.INK_DARK for the contour; the accents are the element's
# colour, darkened so the light elements still read on parchment.
INK_CONTOUR = (78, 47, 24)
INK_ACCENT_FACTOR = 0.66

SHEET_GROUND, PARCHMENT, NAVY = (40, 42, 54), (226, 205, 160), (19, 23, 43)
SHEET_ZOOM, SHEET_SMALL_ZOOM, SHEET_PAD = 8, 4, 12


def fail(message: str) -> None:
    sys.exit(f'element symbols: {message}')


def load() -> dict:
    data = json.loads(SOURCE.read_text())
    tones = data['tones']
    if tones != '.123456': fail('the tone alphabet changed')
    if tuple(data['symbols']) != ELEMENTS: fail('symbols must be exactly ' + ', '.join(ELEMENTS))
    maps = {}
    for element in ELEMENTS:
        if len(data['base_colours'][element]) != 6: fail(f'{element}: the base colour is not rrggbb')
        for size in SIZES:
            side = data['sizes'][size]
            rows = data['symbols'][element][size]
            if len(rows) != side or any(len(row) != side for row in rows): fail(f'{element} {size}: not {side} x {side}')
            unknown = sorted({tone for row in rows for tone in row} - set(tones))
            if unknown: fail(f'{element} {size}: unknown tone {unknown}')
            maps[element, size] = [[tones.index(tone) for tone in row] for row in rows]
    return {'data': data, 'maps': maps}


def ramp(base: str) -> list:
    colour = tuple(int(base[i:i + 2], 16) for i in (0, 2, 4))
    dark = lambda factor: tuple(round(c * factor) for c in colour)
    light = lambda mix: tuple(round(c + (255 - c) * mix) for c in colour)
    return [None, LINE_COLOUR, dark(DEEP_FACTOR), dark(SHADOW_FACTOR), colour, light(LIGHT_MIX), light(HOT_MIX)]


def paint_element(tones: list, base: str) -> Image.Image:
    colours = ramp(base)
    side = len(tones)
    image = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    for y in range(side):
        for x in range(side):
            if tones[y][x] != EMPTY: image.putpixel((x, y), colours[tones[y][x]] + (255,))
    return image


def paint_ink(tones: list, base: str) -> Image.Image:
    """The pen drawing: the body's own edge as the contour in ink, the deep
    lines and the white-hot spots as accents in the element's colour. The
    outer line tone is left out, so the drawing is as large as the body."""
    accent = tuple(round(int(base[i:i + 2], 16) * INK_ACCENT_FACTOR) for i in (0, 2, 4))
    side = len(tones)
    at = lambda x, y: tones[y][x] if 0 <= x < side and 0 <= y < side else EMPTY
    body = lambda x, y: at(x, y) >= DEEP
    image = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    for y in range(side):
        for x in range(side):
            if not body(x, y): continue
            if at(x, y) in (DEEP, HOT):
                image.putpixel((x, y), accent + (255,))
            elif any(not body(x + dx, y + dy) for dx, dy in NEIGHBOURS):
                image.putpixel((x, y), INK_CONTOUR + (255,))
    return image


def build(loaded: dict) -> dict:
    """One atlas per style: a row of large cells, a row of small cells below."""
    data, maps = loaded['data'], loaded['maps']
    large, small = data['sizes']['large'], data['sizes']['small']
    atlases = {style: Image.new('RGBA', (large * len(ELEMENTS), large + small), (0, 0, 0, 0)) for style in STYLES}
    index = {'version': VERSION, 'styles': list(STYLES), 'sizes': {'large': large, 'small': small}, 'symbols': {}}
    for column, element in enumerate(ELEMENTS):
        index['symbols'][element] = {}
        for size, side, top in (('large', large, 0), ('small', small, large)):
            cell = (column * large, top)
            index['symbols'][element][size] = [cell[0], cell[1], side, side]
            atlases['element'].paste(paint_element(maps[element, size], data['base_colours'][element]), cell)
            atlases['ink'].paste(paint_ink(maps[element, size], data['base_colours'][element]), cell)
    return {'atlases': atlases, 'index': index}


def sheet(loaded: dict, built: dict) -> Image.Image:
    """Review sheet: per element the ink drawing on parchment and the element
    colour on navy, enlarged, with the true sizes beside them; below, the row
    of five as the element page shows it (true page pixels, enlarged)."""
    large, small = loaded['data']['sizes']['large'], loaded['data']['sizes']['small']
    cell = large * SHEET_ZOOM + 2 * SHEET_PAD
    small_cell = small * SHEET_SMALL_ZOOM + 2 * SHEET_PAD
    width = SHEET_PAD + len(ELEMENTS) * (cell + SHEET_PAD)
    row_strip = (large + 4) * len(ELEMENTS) * 4 + 2 * SHEET_PAD
    height = SHEET_PAD + 2 * (cell + SHEET_PAD) + small_cell + SHEET_PAD + (large + 8) * 4 * 2 + 3 * SHEET_PAD
    image = Image.new('RGBA', (max(width, row_strip + 2 * SHEET_PAD), height), SHEET_GROUND + (255,))
    draw = ImageDraw.Draw(image)

    def crop(style: str, element: str, size: str) -> Image.Image:
        x, y, w, h = built['index']['symbols'][element][size]
        return built['atlases'][style].crop((x, y, x + w, y + h))

    def put(symbol: Image.Image, at: tuple, zoom: int) -> None:
        image.alpha_composite(symbol.resize((symbol.width * zoom, symbol.height * zoom), Image.NEAREST), at)

    for column, element in enumerate(ELEMENTS):
        x = SHEET_PAD + column * (cell + SHEET_PAD)
        for row, (style, ground) in enumerate((('ink', PARCHMENT), ('element', NAVY))):
            y = SHEET_PAD + row * (cell + SHEET_PAD)
            draw.rectangle((x, y, x + cell - 1, y + cell - 1), fill=ground)
            put(crop(style, element, 'large'), (x + SHEET_PAD, y + SHEET_PAD), SHEET_ZOOM)
            put(crop(style, element, 'large'), (x + cell - large - 3, y + 3), 1)
            put(crop(style, element, 'small'), (x + 3, y + 3), 1)
        y = SHEET_PAD + 2 * (cell + SHEET_PAD)
        half = cell // 2 - 3
        draw.rectangle((x, y, x + half, y + small_cell - 1), fill=PARCHMENT)
        put(crop('ink', element, 'small'), (x + SHEET_PAD, y + SHEET_PAD), SHEET_SMALL_ZOOM)
        draw.rectangle((x + cell - half - 1, y, x + cell - 1, y + small_cell - 1), fill=NAVY)
        put(crop('element', element, 'small'), (x + cell - half - 1 + SHEET_PAD, y + SHEET_PAD), SHEET_SMALL_ZOOM)
    # The row of five: ink on parchment with the chosen one in colour, and the colour row on navy.
    y = SHEET_PAD + 2 * (cell + SHEET_PAD) + small_cell + SHEET_PAD
    for row, (ground, chosen) in enumerate(((PARCHMENT, 'flame'), (NAVY, ''))):
        top = y + row * ((large + 8) * 4 + SHEET_PAD)
        draw.rectangle((SHEET_PAD, top, SHEET_PAD + row_strip - 1, top + (large + 8) * 4 - 1), fill=ground)
        for column, element in enumerate(ELEMENTS):
            style = 'ink' if ground == PARCHMENT and element != chosen else 'element'
            put(crop(style, element, 'large'), (2 * SHEET_PAD + column * (large + 4) * 4, top + 16), 4)
    return image


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(folder: Path, built: dict) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    for style, atlas in built['atlases'].items(): atlas.save(folder / f'{style}.png')
    (folder / 'index.json').write_text(json.dumps(built['index'], indent=1) + '\n')
    provenance = {
        'made_by': 'tools/element_symbols/build_element_symbols.py',
        'source': 'tools/element_symbols/symbols.json',
        'source_sha256': digest(SOURCE),
        'files': {name: digest(folder / name) for name in [f'{style}.png' for style in STYLES] + ['index.json']},
    }
    (folder / 'provenance.json').write_text(json.dumps(provenance, indent=1) + '\n')


def check(built: dict) -> None:
    if not RUNTIME.is_dir(): fail(f'{RUNTIME} is missing')
    provenance = json.loads((RUNTIME / 'provenance.json').read_text())
    if provenance['source_sha256'] != digest(SOURCE): fail('symbols.json changed since the export: its review is void')
    for name, expected in provenance['files'].items():
        if digest(RUNTIME / name) != expected: fail(f'{name} does not match its provenance hash')
    for style, atlas in built['atlases'].items():
        if Image.open(RUNTIME / f'{style}.png').convert('RGBA').tobytes() != atlas.tobytes():
            fail(f'{style}.png differs from a fresh build')
    if json.loads((RUNTIME / 'index.json').read_text()) != built['index']: fail('index.json differs from a fresh build')
    print('element symbols: runtime folder verified')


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
    if arguments.export:
        if RUNTIME.exists(): fail(f'{RUNTIME} exists: an approved version is never overwritten, raise VERSION')
        write(RUNTIME, built)
        print(f'element symbols: exported to {RUNTIME}')
        return
    write(BUILD, built)
    sheet(loaded, built).save(BUILD / 'review_sheet.png')
    print(f'element symbols: built, review sheet at {BUILD / "review_sheet.png"}')


if __name__ == '__main__':
    main()
