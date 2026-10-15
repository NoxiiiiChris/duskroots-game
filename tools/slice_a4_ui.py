"""Slice the user's generated A4 UI sheets (Bauten icons, rift artefacts; 2026-09-27).

    python3 tools/slice_a4_ui.py            # candidates + review sheet
    python3 tools/slice_a4_ui.py --promote  # copy reviewed candidates to runtime

Sources: the two sheets the user generated from
~/Desktop/Duskroot_GPT_UI_Assets/A4/PROMPTS_gpt-image-2.5_A4-bauten-artefakte.md
(copied to artifacts/a4-ui/source_sheet{1,2}.png). They are RGB with a baked
light checkerboard instead of transparency, drawn at ~5.8 image px per art
pixel. Every piece is
  1. freed from the checkerboard (flood fill from the crop border over
     bright, colourless pixels; the black outlines stop it),
  2. cropped, and downsampled to native art pixels with the A3 slicer's
     block-majority sampler (binary alpha) and palette limit;
  3. sheet-1 icons also get the 40/24 px detail versions like every rift-tool
     icon (RiftUiArt draws `_hd` at 20 native units).
Never paints new art. Runtime promotion (game/art/2d/ui/a4/) only after the
user's review.
"""
from pathlib import Path
from collections import deque
import hashlib
import importlib.util
import json
import shutil
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'artifacts/a4-ui'
OUT = SOURCE / 'candidate'
RUNTIME = ROOT / 'game/art/2d/ui/a4'
DESKTOP = Path.home() / 'Desktop/Duskroot_GPT_UI_Assets/A4/generiert'
SHEETS = {1: 'Meshy_AI_sheet_1_bauten_icons.png', 2: 'Meshy_AI_Duskroots_Sheet2_Rift_Artefacts.png'}
ART_PX = 5.8
HD_SCALE = 2
CELL = 256

_spec = importlib.util.spec_from_file_location('a3_slicer', ROOT / 'tools/slice_rift_tool_ui.py')
a3 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(a3)
a3.ART_PX = ART_PX

# Sheet 1: 6 x 4 cells, row by row (prompt order).
ICONS = ['bld_core', 'bld_door', 'bld_window', 'bld_fence', 'bld_chest', 'bld_plate',
         'roof_flat', 'roof_gable', 'roof_hip', 'act_rotate', 'act_cancel', 'ring_bauten',
         'mat_essence', 'plot', 'trust_on', 'trust_off', 'home', 'echo',
         'stage_1', 'stage_2', 'stage_3', 'act_upgrade', 'act_move', 'act_dissolve_core']
# Sheet 2: boxes (image px) of the pieces; several boxes of one name merge.
ARTEFACTS = {
    'core_tablet': [(34, 12, 318, 560)],
    'core_ring_3': [(360, 52, 774, 354)],
    'core_ring_2': [(428, 130, 706, 344)],
    'core_ring_1': [(498, 218, 634, 322)],
    'core_crystal_dim': [(808, 122, 934, 304)],
    'core_crystal_lit': [(956, 120, 1092, 310)],
    # The sheet's casket is no longer cut: the chest menu's is ui/chest (tools/ability_icons/chest_parts.py).
    'fusion_altar': [(344, 378, 1120, 632)],
    'channel_left': [(410, 658, 630, 764)],
    'channel_right': [(672, 658, 890, 764)],
    'button_normal': [(980, 646, 1104, 770)],
    'button_hover': [(1152, 644, 1276, 770)],
    'button_pressed': [(1328, 652, 1446, 764)],
    'segment_normal': [(156, 774, 350, 976)],
    'segment_selected': [(390, 774, 584, 976)],
    'mote_spark': [(846, 866, 892, 914)],
    'mote_diamond': [(926, 856, 978, 926)],
    'mote_bronze': [(1024, 860, 1072, 924)],
    'mote_glint': [(1112, 868, 1152, 912)],
    'mote_essence': [(1202, 866, 1246, 916)],
    'mote_ember': [(1296, 860, 1366, 932)],
}


def background(p):
    """The baked checkerboard: bright and colourless."""
    return min(p[:3]) >= 196 and max(p[:3]) - min(p[:3]) <= 10


def free(piece):
    rgba = piece.convert('RGBA')
    w, h = rgba.size
    px = rgba.load()
    seen = bytearray(w * h)
    queue = deque()
    for x in range(w):
        queue.extend([(x, 0), (x, h - 1)])
    for y in range(h):
        queue.extend([(0, y), (w - 1, y)])
    while queue:
        x, y = queue.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        seen[y * w + x] = 1
        if not background(px[x, y]):
            continue
        px[x, y] = (0, 0, 0, 0)
        queue.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
    clear_enclosed(rgba)
    return rgba


def clear_enclosed(rgba):
    """Checkerboard enclosed by a shape (inside a ring): a bright region that
    alternates white and light grey squares. Real white art (glints, shine
    lines) is one tone and stays."""
    w, h = rgba.size
    px = rgba.load()
    seen = bytearray(w * h)
    for start in range(w * h):
        x0, y0 = start % w, start // w
        if seen[start] or px[x0, y0][3] == 0 or not background(px[x0, y0]):
            continue
        region = []
        queue = deque([(x0, y0)])
        seen[start] = 1
        while queue:
            x, y = queue.popleft()
            region.append((x, y))
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and px[nx, ny][3] and background(px[nx, ny]):
                    seen[ny * w + nx] = 1
                    queue.append((nx, ny))
        white = sum(1 for x, y in region if min(px[x, y][:3]) >= 245)
        grey = sum(1 for x, y in region if max(px[x, y][:3]) <= 236)
        if len(region) >= 60 and white >= len(region) * 0.2 and grey >= len(region) * 0.2:
            for x, y in region:
                px[x, y] = (0, 0, 0, 0)


def largest_only(rgba):
    """Keeps the largest opaque group (a stage arc cropped with the smaller
    arcs inside its bounding box)."""
    w, h = rgba.size
    px = rgba.load()
    seen = bytearray(w * h)
    groups = []
    for start in range(w * h):
        x0, y0 = start % w, start // w
        if seen[start] or px[x0, y0][3] == 0:
            continue
        members = []
        queue = deque([(x0, y0)])
        seen[start] = 1
        while queue:
            x, y = queue.popleft()
            members.append((x, y))
            for nx in (x - 1, x, x + 1):
                for ny in (y - 1, y, y + 1):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and px[nx, ny][3]:
                        seen[ny * w + nx] = 1
                        queue.append((nx, ny))
        groups.append(members)
    groups.sort(key=len, reverse=True)
    for members in groups[1:]:
        for x, y in members:
            px[x, y] = (0, 0, 0, 0)
    return rgba


def native(rgba):
    box = rgba.getbbox()
    if box is None:
        return None
    rgba = rgba.crop(box)
    size = (max(1, round(rgba.width / ART_PX)), max(1, round(rgba.height / ART_PX)))
    return a3.limit_palette(a3.downsample(rgba, size))


def high(rgba, native_size):
    """HD version (user 2026-09-27: "higher scaling"): HD_SCALE x the native
    size, area-averaged from the source (premultiplied, binary alpha), drawn
    one texel per screen pixel at HUD scale HD_SCALE."""
    box = rgba.getbbox()
    rgba = rgba.crop(box)
    size = (native_size[0] * HD_SCALE, native_size[1] * HD_SCALE)
    premultiplied = Image.new('RGBA', rgba.size)
    src, dst = rgba.load(), premultiplied.load()
    for y in range(rgba.height):
        for x in range(rgba.width):
            r, g, b, a = src[x, y]
            dst[x, y] = (r * a // 255, g * a // 255, b * a // 255, a)
    small = premultiplied.resize(size, Image.BOX)
    px = small.load()
    for y in range(size[1]):
        for x in range(size[0]):
            r, g, b, a = px[x, y]
            px[x, y] = (0, 0, 0, 0) if a < 110 else (min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), 255)
    return small


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {'art_px': ART_PX, 'sources': {}, 'assets': {}}
    sheets = {}
    for number, name in SHEETS.items():
        target = SOURCE / f'source_sheet{number}.png'
        if not target.exists() or sha(target) != sha(DESKTOP / name):
            shutil.copyfile(DESKTOP / name, target)
        manifest['sources'][target.name] = {'from': str(DESKTOP / name), 'sha256': sha(target)}
        sheets[number] = Image.open(target).convert('RGB')
    pieces = {}
    for index, name in enumerate(ICONS):
        cx, cy = index % 6, index // 6
        cell = sheets[1].crop((cx * CELL, cy * CELL, cx * CELL + CELL, cy * CELL + CELL))
        freed = a3.drop_border_fragments(free(cell))
        box = freed.getbbox()
        if box is None:
            print('empty cell', name)
            continue
        a3.icon_versions(pieces, name, freed, box)
    for name, boxes in ARTEFACTS.items():
        left = min(b[0] for b in boxes) - 4
        top = min(b[1] for b in boxes) - 4
        right = max(b[2] for b in boxes) + 4
        bottom = max(b[3] for b in boxes) + 4
        freed = free(sheets[2].crop((left, top, right, bottom)))
        if name.startswith('core_ring_'):
            freed = largest_only(freed)
        piece = native(freed)
        if piece is not None:
            pieces[name] = piece
            pieces[name + '_hd'] = high(freed, piece.size)
    for name, image in pieces.items():
        path = OUT / f'{name}.png'
        image.save(path)
        manifest['assets'][name] = {'size': list(image.size), 'sha256': sha(path)}
    (OUT / 'manifest.json').write_text(json.dumps(manifest, indent=1, sort_keys=True))
    review(pieces)
    print(f'{len(pieces)} pieces -> {OUT}')


def review(pieces):
    """Contact sheet: every piece at 4x nearest on the game's dark UI tone."""
    scale = 2
    # The HD versions, as the game draws them (plus 2x for the review).
    names = [n for n in pieces if n.endswith('_hd')]
    tiles = [(n, pieces[n].resize((pieces[n].width * scale, pieces[n].height * scale), Image.NEAREST)) for n in names]
    width = 1800
    x = y = 16
    row = 0
    placed = []
    for name, tile in tiles:
        if x + tile.width + 16 > width:
            x = 16
            y += row + 16
            row = 0
        placed.append((name, tile, x, y))
        x += tile.width + 16
        row = max(row, tile.height)
    sheet = Image.new('RGBA', (width, y + row + 16), (16, 18, 26, 255))
    for name, tile, px, py in placed:
        sheet.alpha_composite(tile, (px, py))
    sheet.save(SOURCE / 'review_a4_ui.png')


def promote():
    RUNTIME.mkdir(parents=True, exist_ok=True)
    for path in OUT.glob('*.png'):
        shutil.copyfile(path, RUNTIME / path.name)
    shutil.copyfile(OUT / 'manifest.json', RUNTIME / 'manifest.json')
    print('promoted', len(list(OUT.glob('*.png'))), 'pieces to', RUNTIME)


if __name__ == '__main__':
    promote() if '--promote' in sys.argv else main()
