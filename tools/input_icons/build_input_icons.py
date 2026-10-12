#!/usr/bin/env python3
"""Input icons: recolours the purchased pack 'Controllers and Keyboard' by
Vryell into the two Duskroot styles and packs one atlas per style.

The originals stay outside the repository (user decision 2026-10-08), in the
dated archive folder; this tool reads them from there, checks every file
against tools/input_icons/sources.json and fails on anything unexpected:
a changed source, an empty cell or a colour that is not in the style's table.

  build_input_icons.py --archive <pack folder>   copy the pack to the archive
  build_input_icons.py                           build + review sheets (build/)
  build_input_icons.py --export                  write the runtime folder (only
                                                 after the user approved the sheets)
  build_input_icons.py --check                   verify the runtime folder; with
                                                 the archive present also rebuild
                                                 and compare pixel for pixel
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
ARCHIVE = Path(os.environ.get('DUSKROOT_INPUT_ICON_ARCHIVE', Path.home() / 'Desktop/Duskroot_Archive/2026-10-08_vryell_input_icons'))
BUILD = ROOT / 'build/input_icons'
RUNTIME = ROOT / 'game/assets/runtime/ui/input_icons/v1'
SOURCES = HERE / 'sources.json'
VERSION = 1

VARIANTS = ('normal', 'focus', 'pressed', 'locked')
# An icon is one or two source cells wide; every variant gets a two-cell slot.
SLOT_CELLS = 2
BLOCKS_PER_ROW = 2
MAX_SOURCE_SIDE = 1024

PACK = {
    'title': 'Controllers and Keyboard',
    'author': 'Vryell',
    'url': 'https://vryell.itch.io/',
    'licence': 'Purchased on itch.io. The pack ships no licence file (only Thanks.txt); commercial use confirmed by the user on 2026-10-08.',
    'credits': [
        'Input icons: Controllers and Keyboard by Vryell (vryell.itch.io), recoloured.',
        'Icon palette: Rosy 42 by PineTreePizza, with three blues from edg32.',
    ],
}

# Godot 4 key codes (@GlobalScope.Key); printable keys are their ASCII code.
KEY_SPECIAL = 0x400000
KEY_CODES = {
    'Escape': KEY_SPECIAL + 1, 'Tab': KEY_SPECIAL + 2, 'Backspace': KEY_SPECIAL + 4, 'Enter': KEY_SPECIAL + 5,
    'Insert': KEY_SPECIAL + 7, 'Delete': KEY_SPECIAL + 8, 'Home': KEY_SPECIAL + 13, 'End': KEY_SPECIAL + 14,
    'Left': KEY_SPECIAL + 15, 'Up': KEY_SPECIAL + 16, 'Right': KEY_SPECIAL + 17, 'Down': KEY_SPECIAL + 18,
    'PageUp': KEY_SPECIAL + 19, 'PageDown': KEY_SPECIAL + 20, 'Shift': KEY_SPECIAL + 21, 'Ctrl': KEY_SPECIAL + 22,
    'Alt': KEY_SPECIAL + 24, 'CapsLock': KEY_SPECIAL + 25,
    'Space': 32, 'Apostrophe': 39, 'Asterisk': 42, 'Plus': 43, 'Comma': 44, 'Minus': 45, 'Period': 46, 'Slash': 47,
    'Colon': 58, 'Less': 60, 'Equal': 61, 'Greater': 62, 'Question': 63, 'BracketLeft': 91, 'BracketRight': 93,
}
KEY_CODES.update({'F%d' % n: KEY_SPECIAL + 27 + n for n in range(1, 13)})
KEY_CODES.update({chr(code): code for code in range(ord('A'), ord('Z') + 1)})
KEY_CODES.update({chr(code): code for code in range(ord('0'), ord('9') + 1)})
MOUSE_CODES = {'Left': 1, 'Right': 2, 'Middle': 3, 'WheelUp': 4, 'WheelDown': 5}
JOY_BUTTONS = {
    'A': 0, 'B': 1, 'X': 2, 'Y': 3, 'Back': 4, 'Start': 6, 'LeftStick': 7, 'RightStick': 8,
    'LeftShoulder': 9, 'RightShoulder': 10, 'DpadUp': 11, 'DpadDown': 12, 'DpadLeft': 13, 'DpadRight': 14,
}
JOY_AXES = {'TriggerLeft': 4, 'TriggerRight': 5}
JOY_STICKS = {'Left': 'left', 'Right': 'right'}


class BuildError(Exception):
    pass


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pixels_sha256(image: Image.Image) -> str:
    rgba = image.convert('RGBA')
    return hashlib.sha256(('%dx%d:' % rgba.size).encode() + rgba.tobytes()).hexdigest()


def colour(text: str) -> tuple[int, int, int]:
    if len(text) != 7 or text[0] != '#':
        raise BuildError('Not a #rrggbb colour: %r' % text)
    return (int(text[1:3], 16), int(text[3:5], 16), int(text[5:7], 16))


def runtime_id(name: str) -> str:
    """Readable index id -> the game's binding string."""
    prefix, _, rest = name.rpartition('/')
    kind, _, key = rest.partition(':')
    tables = {'key': KEY_CODES, 'mouse': MOUSE_CODES, 'joy_button': JOY_BUTTONS, 'joy_axis': JOY_AXES, 'joy_stick': JOY_STICKS}
    if kind not in tables or key not in tables[kind]:
        raise BuildError('Unknown input in the atlas index: %s' % name)
    if (kind in ('key', 'mouse')) != (prefix == ''):
        raise BuildError('Keyboard and mouse ids take no pad prefix, pad ids need one: %s' % name)
    result = '%s:%s' % (kind, tables[kind][key])
    return '%s/%s' % (prefix, result) if prefix else result


def load_index() -> dict:
    index = json.loads((HERE / 'atlas_index.json').read_text())
    icons = []
    for column in index['columns']:
        for offset, name in enumerate(column['ids']):
            if name is not None:
                icons.append({'id': name, 'cells': [[column['sheet'], column['col'], column['row'] + offset, column['layout']]]})
    icons.extend(index['icons'])
    seen = set()
    for icon in icons:
        icon['runtime_id'] = runtime_id(icon['id'])
        if icon['runtime_id'] in seen:
            raise BuildError('Icon listed twice: %s' % icon['id'])
        seen.add(icon['runtime_id'])
        if not 1 <= len(icon['cells']) <= SLOT_CELLS:
            raise BuildError('Icon %s needs 1 to %d cells' % (icon['id'], SLOT_CELLS))
    index['all'] = icons
    return index


def load_styles() -> dict:
    styles = json.loads((HERE / 'styles.json').read_text())['styles']
    result = {}
    for name, style in styles.items():
        table = {colour(source): colour(target) for source, target in style['table'].items()}
        focus = dict(table)
        for source, target in style.get('focus', {}).items():
            if colour(source) not in table:
                raise BuildError('Style %s: focus colour %s is not in the table' % (name, source))
            focus[colour(source)] = colour(target)
        toward = colour(style['locked']['toward'])
        amount = float(style['locked']['amount'])
        locked = {source: tuple(round(value + (toward[i] - value) * amount) for i, value in enumerate(target)) for source, target in table.items()}
        result[name] = {'ground': colour(style['ground']), 'normal': table, 'pressed': table, 'focus': focus, 'locked': locked}
    return result


def load_sheets(index: dict, source: Path) -> dict:
    """Opens the pack's sheets after checking each against sources.json."""
    if not SOURCES.exists():
        raise BuildError('Missing %s: run --archive <pack folder> first.' % SOURCES.relative_to(ROOT))
    expected = {entry['file']: entry['sha256'] for entry in json.loads(SOURCES.read_text())['files']}
    sheets = {}
    for key, file_name in index['sheets'].items():
        path = source / file_name
        if file_name not in expected:
            raise BuildError('Sheet %s is not listed in sources.json' % file_name)
        if not path.is_file():
            raise BuildError('Source sheet missing: %s' % path)
        if sha256(path) != expected[file_name]:
            raise BuildError('Source sheet changed (sha256 mismatch): %s' % path)
        image = Image.open(path)
        if image.format != 'PNG' or max(image.size) > MAX_SOURCE_SIDE:
            raise BuildError('Unexpected source image: %s' % path)
        sheets[key] = image.convert('RGBA')
    return sheets


def source_cell(index: dict, sheets: dict, icon: dict, part: list, variant: str) -> Image.Image:
    sheet_name, col, row, layout_name = part
    cell = index['cell']
    # The locked variant is the normal cell under the locked colour table.
    shift = index['layouts'][layout_name]['normal' if variant == 'locked' else variant]
    sheet = sheets[sheet_name]
    left, top = (col + shift[0]) * cell, (row + shift[1]) * cell
    if left + cell > sheet.width or top + cell > sheet.height:
        raise BuildError('Icon %s: cell outside sheet %s' % (icon['id'], sheet_name))
    tile = sheet.crop((left, top, left + cell, top + cell))
    if tile.getchannel('A').getextrema()[1] == 0:
        raise BuildError('Icon %s: empty cell %s (%d, %d) for %s' % (icon['id'], sheet_name, col + shift[0], row + shift[1], variant))
    return tile


def recolour(tile: Image.Image, table: dict, where: str) -> Image.Image:
    out = Image.new('RGBA', tile.size, (0, 0, 0, 0))
    source, target = tile.load(), out.load()
    for y in range(tile.height):
        for x in range(tile.width):
            r, g, b, a = source[x, y]
            if a == 0:
                continue
            if a != 255:
                raise BuildError('%s: half-transparent pixel at (%d, %d)' % (where, x, y))
            if (r, g, b) not in table:
                raise BuildError('%s: unknown colour #%02x%02x%02x at (%d, %d)' % (where, r, g, b, x, y))
            target[x, y] = table[(r, g, b)] + (255,)
    return out


def build(source: Path) -> dict:
    """Atlases, index and review sheets, all in memory."""
    index = load_index()
    styles = load_styles()
    sheets = load_sheets(index, source)
    cell = index['cell']
    slot = cell * SLOT_CELLS
    block = slot * len(VARIANTS)
    rows = -(-len(index['all']) // BLOCKS_PER_ROW)
    atlases = {name: Image.new('RGBA', (block * BLOCKS_PER_ROW, rows * cell), (0, 0, 0, 0)) for name in styles}
    icons = {}
    for number, icon in enumerate(index['all']):
        x0, y0 = (number % BLOCKS_PER_ROW) * block, (number // BLOCKS_PER_ROW) * cell
        icons[icon['runtime_id']] = {'x': x0, 'y': y0, 'w': cell * len(icon['cells']), 'name': icon['id']}
        for style_name, style in styles.items():
            for v, variant in enumerate(VARIANTS):
                for p, part in enumerate(icon['cells']):
                    tile = source_cell(index, sheets, icon, part, variant)
                    where = '%s / %s / %s' % (style_name, icon['id'], variant)
                    atlases[style_name].alpha_composite(recolour(tile, style[variant], where), (x0 + v * slot + p * cell, y0))
    runtime_index = {
        'version': VERSION, 'cell': cell, 'slot': slot, 'variants': list(VARIANTS),
        'styles': {name: {'atlas': name + '.png'} for name in styles}, 'icons': icons,
    }
    reviews = {name: review_sheet(name, styles[name]['ground'], atlases[name], index, icons, slot) for name in styles}
    return {'atlases': atlases, 'index': runtime_index, 'reviews': reviews}


REVIEW_SCALE = 3
REVIEW_GROUPS = (('Keyboard', 'key:'), ('Mouse', 'mouse:'), ('Xbox', 'xbox/'), ('PlayStation', 'ps/'), ('Switch', 'switch/'), ('Sticks', 'pad/'))


def review_sheet(style_name: str, ground: tuple, atlas: Image.Image, index: dict, icons: dict, slot: int) -> Image.Image:
    """Every icon in its four variants: nearest-neighbour x3 with its id, and
    below all normal icons once at original size."""
    cell = index['cell']
    text = (236, 236, 226, 255) if sum(ground) < 380 else (60, 36, 18, 255)
    entry_w, entry_h, per_row, margin = 124 + 4 * (slot * REVIEW_SCALE + 4), cell * REVIEW_SCALE + 8, 3, 16
    groups = [(title, [icon for icon in index['all'] if icon['id'].startswith(prefix)]) for title, prefix in REVIEW_GROUPS]
    height = margin + 20
    for _title, members in groups:
        height += 22 + (-(-len(members) // per_row)) * entry_h + 8
    strip_rows = -(-len(index['all']) // 40)
    height += 30 + strip_rows * (cell + 4) + margin
    sheet = Image.new('RGBA', (margin * 2 + per_row * entry_w, height), ground + (255,))
    draw = ImageDraw.Draw(sheet)
    draw.text((margin, margin - 6), 'Input icons, style %s: normal / focus / pressed / locked, x%d nearest' % (style_name, REVIEW_SCALE), fill=text)
    y = margin + 20
    for title, members in groups:
        draw.text((margin, y), title, fill=text)
        y += 22
        for n, icon in enumerate(members):
            x = margin + (n % per_row) * entry_w
            row_y = y + (n // per_row) * entry_h
            draw.text((x, row_y + cell * REVIEW_SCALE // 2 - 6), icon['id'].split('/')[-1][:19], fill=text)
            region = icons[icon['runtime_id']]
            for v in range(len(VARIANTS)):
                tile = atlas.crop((region['x'] + v * slot, region['y'], region['x'] + v * slot + region['w'], region['y'] + cell))
                tile = tile.resize((tile.width * REVIEW_SCALE, tile.height * REVIEW_SCALE), Image.NEAREST)
                sheet.alpha_composite(tile, (x + 124 + v * (slot * REVIEW_SCALE + 4), row_y))
        y += (-(-len(members) // per_row)) * entry_h + 8
    draw.text((margin, y + 4), 'Original size (normal):', fill=text)
    y += 30
    for n, icon in enumerate(index['all']):
        region = icons[icon['runtime_id']]
        tile = atlas.crop((region['x'], region['y'], region['x'] + region['w'], region['y'] + cell))
        sheet.alpha_composite(tile, (margin + (n % 40) * (slot + 2), y + (n // 40) * (cell + 4)))
    return sheet


def write_outputs(result: dict, folder: Path, with_reviews: bool) -> dict:
    folder.mkdir(parents=True, exist_ok=True)
    outputs = {}
    for name, atlas in result['atlases'].items():
        path = folder / (name + '.png')
        atlas.save(path, optimize=False, compress_level=9)
        outputs[path.name] = {'sha256': sha256(path), 'pixels_sha256': pixels_sha256(atlas), 'size': list(atlas.size)}
    index_path = folder / 'index.json'
    index_path.write_text(json.dumps(result['index'], indent=1, sort_keys=True) + '\n')
    outputs[index_path.name] = {'sha256': sha256(index_path)}
    if with_reviews:
        for name, sheet in result['reviews'].items():
            sheet.save(folder / ('review_%s.png' % name))
    return outputs


def provenance(outputs: dict) -> dict:
    return {
        'version': VERSION, 'pack': PACK,
        'sources': json.loads(SOURCES.read_text())['files'],
        'tool': 'tools/input_icons/build_input_icons.py',
        'inputs': {name: sha256(HERE / name) for name in ('atlas_index.json', 'styles.json')},
        'outputs': outputs,
    }


def command_archive(pack: Path) -> None:
    files = sorted(path for path in pack.rglob('*') if path.is_file() and path.name != '.DS_Store')
    if not files:
        raise BuildError('No files in %s' % pack)
    listed = [{'file': str(path.relative_to(pack)), 'sha256': sha256(path), 'bytes': path.stat().st_size} for path in files]
    if SOURCES.exists() and json.loads(SOURCES.read_text())['files'] != listed:
        raise BuildError('The pack differs from tools/input_icons/sources.json; a changed pack is a new version, not an overwrite.')
    original = ARCHIVE / 'original'
    if original.exists():
        for entry in listed:
            target = original / entry['file']
            if not target.is_file() or sha256(target) != entry['sha256']:
                raise BuildError('The archive already exists and differs: %s (never overwritten)' % target)
    else:
        for path in files:
            target = original / path.relative_to(pack)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, target)
        (ARCHIVE / 'provenance.json').write_text(json.dumps({'pack': PACK, 'archived': '2026-10-08', 'files': listed}, indent=1) + '\n')
    SOURCES.write_text(json.dumps({'pack': PACK['title'], 'files': listed}, indent=1) + '\n')
    print('INPUT ICONS: archive verified at %s (%d files)' % (ARCHIVE, len(listed)))


def command_check() -> None:
    """Runtime folder against its provenance; with the archive, a fresh build too."""
    if not RUNTIME.exists():
        raise BuildError('Runtime folder missing: %s' % RUNTIME.relative_to(ROOT))
    record = json.loads((RUNTIME / 'provenance.json').read_text())
    for name, entry in record['outputs'].items():
        path = RUNTIME / name
        if not path.is_file() or sha256(path) != entry['sha256']:
            raise BuildError('Runtime file changed or missing: %s' % name)
    listed = set(record['outputs']) | {'provenance.json'}
    extra = sorted(path.name for path in RUNTIME.iterdir() if path.is_file() and path.suffix in ('.png', '.json') and path.name not in listed)
    if extra:
        raise BuildError('Files in the runtime folder that the provenance does not list: %s' % ', '.join(extra))
    if record['sources'] != json.loads(SOURCES.read_text())['files']:
        raise BuildError('provenance.json and sources.json disagree about the pack.')
    for name, digest in record['inputs'].items():
        if sha256(HERE / name) != digest:
            raise BuildError('%s changed after the export: the icons need a new reviewed export.' % name)
    rebuilt = 'archive not present, rebuild skipped'
    if (ARCHIVE / 'original').is_dir():
        result = build(ARCHIVE / 'original')
        for name, atlas in result['atlases'].items():
            if pixels_sha256(atlas) != record['outputs'][name + '.png']['pixels_sha256']:
                raise BuildError('Rebuild of %s.png differs from the exported atlas.' % name)
        if json.loads((RUNTIME / 'index.json').read_text()) != json.loads(json.dumps(result['index'])):
            raise BuildError('Rebuild of index.json differs from the exported index.')
        rebuilt = 'rebuild from the archive is pixel-identical'
    print('INPUT ICONS: %d icons, %d styles verified; %s.' % (len(json.loads((RUNTIME / 'index.json').read_text())['icons']), len(record['outputs']) - 1, rebuilt))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--archive', type=Path, help='copy the purchased pack to the archive and record its hashes')
    parser.add_argument('--export', action='store_true', help='write the runtime folder (after the user approved the review sheets)')
    parser.add_argument('--check', action='store_true', help='verify the runtime folder')
    args = parser.parse_args()
    try:
        if args.archive:
            command_archive(args.archive)
        elif args.check:
            command_check()
        else:
            result = build(ARCHIVE / 'original')
            if args.export:
                outputs = write_outputs(result, RUNTIME, False)
                (RUNTIME / 'provenance.json').write_text(json.dumps(provenance(outputs), indent=1, sort_keys=True) + '\n')
                print('INPUT ICONS: exported %d icons to %s' % (len(result['index']['icons']), RUNTIME.relative_to(ROOT)))
            else:
                write_outputs(result, BUILD, True)
                print('INPUT ICONS: built %d icons; review sheets in %s' % (len(result['index']['icons']), BUILD.relative_to(ROOT)))
    except BuildError as error:
        print('INPUT ICONS FAILED: %s' % error, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
