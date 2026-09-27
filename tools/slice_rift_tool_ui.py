"""Slice the user's generated rift-tool UI sheets (A3, 2026-09-26).

Sources: the three GPT-image sheets the user dropped into
~/Desktop/Duskroot_GPT_UI_Assets/generiert/ (copied to
artifacts/ui-rift-tool-v1/source_sheet{1,2,3}.png). They are RGB on a flat
navy background and drawn at ~7.5 image px per art pixel, so every piece is
  1. freed from the background (flood fill from its crop border, colour
     distance to the sampled background),
  2. cropped to its opaque bounding box,
  3. downsampled block-by-block to native art pixels (majority colour of the
     opaque pixels per block, binary alpha), and
  4. palette-limited (median cut) to keep flat pixel-art colours.
Never paints new art. Writes candidates plus a contact sheet; runtime
promotion (game/art/2d/ui/rift_tool/) is a separate copy after review.
"""
from pathlib import Path
import hashlib
import json
from collections import Counter, deque
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'artifacts/ui-rift-tool-v1'
OUT = SOURCE / 'candidate'
RUNTIME = ROOT / 'game/art/2d/ui/rift_tool'
ART_PX = 7.5          # image pixels per art pixel in the sources
ICON = 24             # native icon size (sheets 1 and 2)
# Detail icons (user 2026-09-26: "raise the quality of the small icons"):
# drawn 1:1 on screen (one texel per screen pixel at HUD scale 2), area-
# averaged from the source instead of snapped to the coarse art grid.
DETAIL = {'hd': 40, 'sm': 24}
BG_DISTANCE = 14      # colour distance that still counts as background (flat navy)
COLOURS = 24          # palette per piece

CELL = 256
SHEET1 = [  # row-major, 6 x 4 cells
    'mode_shape', 'mode_dissolve', 'mode_fight', 'mode_element', 'mode_bind', 'shape_unknown',
    'mode_shape_locked', 'mode_dissolve_locked', 'mode_fight_locked', 'mode_element_locked', 'mode_bind_locked', 'padlock',
    'tpl_free', 'tpl_stairs', 'tpl_ramp', 'tpl_level', 'tpl_wall', 'tpl_pillar',
    'style_soft', 'style_hard', 'height_up', 'height_down', 'fusion', 'radial_centre',
]
SHEET2 = [
    'mat_earth', 'mat_stone', 'mat_sand', 'mat_snow', 'mat_wood', 'mat_water',
    'mat_glass', 'mat_clay', 'mat_ice', 'mat_brick', None, None,
    'element_nature', 'element_earth', 'element_water', 'element_flame', 'element_frost', None,
]
# Sheet 4 (user 2026-09-26): the materials and elements again, on a real
# transparent background; replaces the sheet-2 icons (no background keying,
# so nothing can be cut off). Pieces are found as opaque groups, read row by
# row, left to right.
SHEET4 = ['mat_earth', 'mat_stone', 'mat_sand', 'mat_snow', 'mat_wood', 'mat_water',
          'mat_glass', 'mat_clay', 'mat_ice', 'mat_brick',
          'element_nature', 'element_earth', 'element_water', 'element_flame', 'element_frost']
# 2026-09-27: sheets 1 and 3 again on a transparent background (replace the
# keyed versions), and a library sheet (future blocks, drops, items, food).
UI_TRANSPARENT = ['slot_normal', 'slot_selected', 'slot_locked', 'panel', 'ingredient_slot', 'button_normal',
                  'button_active', 'bar_frame', 'separator', 'radial_disc', 'radial_ring', 'radial_segment']
# Radial pieces in native HUD pixels: the disc under the template ring
# (radius RADIUS + 22 = 72), the ring whose band carries the materials
# (outer radius 118, band centred on RADIUS_OUTER 96), the segment behind the
# chosen option.
# Stored at twice that (one texel per screen pixel at HUD scale 2).
RADIAL_SIZES = {'radial_disc': 288, 'radial_ring': 472, 'radial_segment': 80}
# Library rows: (y0, y1, names) in source pixels; columns are split at the
# emptiest gaps (some items touch).
LIBRARY_ROWS = [
    (56, 204, ['block_void_obsidian', 'block_crystal_grass', 'block_dark_planks', 'block_ember_ore',
               'block_crystal_stone', 'block_birch_planks', 'block_clay_brick', 'block_stone_brick',
               'block_planks', 'block_cobblestone', 'block_sandstone']),
    (246, 396, ['drop_lava', 'drop_water', 'gem_star', 'amulet_moon', 'gem_sun', 'potion_star', 'potion_moon',
                'potion_sun']),
    (440, 580, ['door', 'chest', 'key', 'coin', 'stick', 'stone_shard', 'rope', 'coal', 'clay_lump', 'iron_ingot',
                'leather', 'seed_pouch', 'sapling', 'flour_sack']),
    (628, 765, ['wheat', 'egg', 'potato', 'tomato', 'corn', 'blueberries', 'cheese', 'milk', 'meat', 'sausage',
                'fish', 'carrot', 'turnip', 'apple']),
    (765, 909, ['bread', 'stew', 'pie', 'eggs_bacon', 'pretzel', 'honey', 'jam', 'tea', 'cookie']),
]
LIBRARY = ROOT / 'game/art/2d/ui/library'
# The user's water drop replaces the material water icon.
ALIASES = {'mat_water': 'drop_water'}
# Sheet 3: free layout; crop boxes (x0, y0, x1, y1) in source pixels.
SHEET3 = {
    'slot_normal': (120, 88, 300, 262),
    'slot_selected': (360, 66, 540, 262),
    'slot_locked': (604, 88, 790, 262),
    'ingredient_slot': (110, 318, 266, 470),
    'button_normal': (306, 330, 590, 446),
    'button_active': (626, 330, 894, 446),
    'panel': (952, 48, 1416, 478),
    'row_highlight': (56, 496, 892, 582),
    'separator': (944, 510, 1484, 566),
}


def colour_distance(a, b):
    return sum(abs(int(x) - int(y)) for x, y in zip(a[:3], b[:3]))


def free_background(piece):
    """Transparent background connected to the crop border."""
    rgba = piece.convert('RGBA')
    w, h = rgba.size
    px = rgba.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    bg = tuple(sorted(c[i] for c in corners)[1] for i in range(3))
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
        if colour_distance(px[x, y], bg) > BG_DISTANCE:
            continue
        px[x, y] = (0, 0, 0, 0)
        queue.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
    return rgba


def drop_border_fragments(rgba):
    """Small opaque pixel groups touching the cell border are overflow from a
    neighbouring cell; the icon itself (large, or not at the border) stays."""
    w, h = rgba.size
    px = rgba.load()
    label = [0] * (w * h)
    groups = []
    for start in range(w * h):
        if label[start] or px[start % w, start // w][3] == 0:
            continue
        members, border = [], False
        queue = deque([start])
        label[start] = len(groups) + 1
        while queue:
            i = queue.popleft()
            x, y = i % w, i // w
            members.append(i)
            if x in (0, w - 1) or y in (0, h - 1):
                border = True
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    j = ny * w + nx
                    if not label[j] and px[nx, ny][3] > 0:
                        label[j] = len(groups) + 1
                        queue.append(j)
        groups.append((members, border))
    largest = max((len(m) for m, _ in groups), default=0)
    for members, border in groups:
        if border and len(members) < largest * 0.25:
            for i in members:
                px[i % w, i // w] = (0, 0, 0, 0)
    return rgba


def downsample(rgba, size):
    """Majority colour per block, binary alpha."""
    w, h = rgba.size
    out = Image.new('RGBA', size, (0, 0, 0, 0))
    src = rgba.load()
    dst = out.load()
    for ty in range(size[1]):
        for tx in range(size[0]):
            x0, x1 = int(tx * w / size[0]), max(int(tx * w / size[0]) + 1, int((tx + 1) * w / size[0]))
            y0, y1 = int(ty * h / size[1]), max(int(ty * h / size[1]) + 1, int((ty + 1) * h / size[1]))
            # Sample the block's centre two thirds: edges bleed between art pixels.
            mx, my = max(0, (x1 - x0) // 6), max(0, (y1 - y0) // 6)
            votes = Counter()
            total = 0
            for y in range(y0 + my, y1 - my):
                for x in range(x0 + mx, x1 - mx):
                    total += 1
                    r, g, b, a = src[x, y]
                    if a >= 128:
                        votes[(r // 8 * 8, g // 8 * 8, b // 8 * 8)] += 1
            if total and sum(votes.values()) * 2 >= total:
                colour = votes.most_common(1)[0][0]
                dst[tx, ty] = colour + (255,)
    return out


def detail(crop, size, fill):
    """Area-averaged icon of `size` px; `fill` = share of the square used."""
    inner = max(1, round(size * fill))
    # Premultiply so transparent pixels do not darken the edges.
    rgba = crop.convert('RGBA')
    premultiplied = Image.new('RGBA', rgba.size)
    src, dst = rgba.load(), premultiplied.load()
    for y in range(rgba.height):
        for x in range(rgba.width):
            r, g, b, a = src[x, y]
            dst[x, y] = (r * a // 255, g * a // 255, b * a // 255, a)
    small = premultiplied.resize((inner, inner), Image.BOX)
    px = small.load()
    for y in range(inner):
        for x in range(inner):
            r, g, b, a = px[x, y]
            if a < 110:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), 255)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(small, ((size - inner) // 2, (size - inner) // 2))
    return canvas


def alpha_pieces(sheet, gap=24):
    """Bounding boxes of the opaque groups of an RGBA sheet; boxes closer than
    `gap` px merge (an element gem and its leaf/flame belong together)."""
    alpha = sheet.getchannel('A').point(lambda v: 255 if v >= 128 else 0)
    small = alpha.resize((alpha.width // 4, alpha.height // 4), Image.BOX).point(lambda v: 255 if v > 0 else 0)
    w, h = small.size
    px = small.load()
    seen = bytearray(w * h)
    boxes = []
    for start in range(w * h):
        x0, y0 = start % w, start // w
        if seen[start] or px[x0, y0] == 0:
            continue
        queue = deque([(x0, y0)])
        seen[start] = 1
        box = [x0, y0, x0, y0]
        count = 0
        while queue:
            x, y = queue.popleft()
            count += 1
            box = [min(box[0], x), min(box[1], y), max(box[2], x), max(box[3], y)]
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and px[nx, ny]:
                    seen[ny * w + nx] = 1
                    queue.append((nx, ny))
        if count >= 12:
            boxes.append([box[0] * 4, box[1] * 4, box[2] * 4 + 4, box[3] * 4 + 4])
    merged = True
    while merged:
        merged = False
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                if a[0] - gap <= b[2] and b[0] - gap <= a[2] and a[1] - gap <= b[3] and b[1] - gap <= a[3]:
                    boxes[i] = [min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3])]
                    boxes.pop(j)
                    merged = True
                    break
            if merged:
                break
    # Rows: sort by centre y, cluster, then x.
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows, current = [], []
    for box in boxes:
        if current and (box[1] + box[3]) / 2 - (current[-1][1] + current[-1][3]) / 2 > 80:
            rows.append(current)
            current = []
        current.append(box)
    rows.append(current)
    return [box for row in rows for box in sorted(row, key=lambda b: b[0])]


def icon_versions(pieces, name, freed, box):
    """Pixel icon (ICON x ICON) plus the detail sizes from a freed RGBA crop."""
    span = round(max(box[2] - box[0], box[3] - box[1]) * 1.08 + 2 * ART_PX)
    side = min(ICON, max(8, round(span / ART_PX)))
    square = (box[0] + box[2]) // 2 - span // 2, (box[1] + box[3]) // 2 - span // 2
    crop = freed.crop((square[0], square[1], square[0] + span, square[1] + span))
    icon = limit_palette(downsample(crop, (side, side)))
    canvas = Image.new('RGBA', (ICON, ICON), (0, 0, 0, 0))
    canvas.alpha_composite(icon, ((ICON - side) // 2, (ICON - side) // 2))
    pieces[name] = canvas
    for suffix, size in DETAIL.items():
        pieces[f'{name}_{suffix}'] = detail(crop, size, side / ICON)


def split_columns(alpha, y0, y1, count):
    """x ranges of `count` items in a row band: runs of non-empty columns,
    merged runs split at their emptiest column until the count fits."""
    w = alpha.width
    px = alpha.load()
    profile = [sum(1 for y in range(y0, y1) if px[x, y]) for x in range(w)]
    runs, start = [], None
    for x in range(w + 1):
        filled = x < w and profile[x] > 0
        if filled and start is None:
            start = x
        elif not filled and start is not None:
            if x - start >= 6:
                runs.append([start, x])
            start = None
    while len(runs) < count:
        widest = max(range(len(runs)), key=lambda i: runs[i][1] - runs[i][0])
        a, b = runs[widest]
        inner = range(a + (b - a) // 4, b - (b - a) // 4)
        cut = min(inner, key=lambda x: profile[x])
        runs[widest:widest + 1] = [[a, cut], [cut, b]]
    while len(runs) > count:
        # Drop the smallest stray run (a spark, a crumb).
        runs.pop(min(range(len(runs)), key=lambda i: sum(profile[runs[i][0]:runs[i][1]])))
    return runs


def open_transparent(path):
    sheet = Image.open(path).convert('RGBA')
    sheet.putalpha(sheet.getchannel('A').point(lambda v: 255 if v >= 128 else 0))
    return sheet


def limit_palette(image):
    alpha = image.getchannel('A')
    rgb = image.convert('RGB').quantize(colors=COLOURS, method=Image.MEDIANCUT).convert('RGB')
    rgb.putalpha(alpha.point(lambda v: 255 if v >= 128 else 0))
    return rgb


def slice_piece(piece, target=None):
    rgba = free_background(piece)
    box = rgba.getbbox()
    if box is None:
        return None
    rgba = rgba.crop(box)
    if target is None:
        target = (max(1, round(rgba.width / ART_PX)), max(1, round(rgba.height / ART_PX)))
    return limit_palette(downsample(rgba, target))


def main():
    sources = {n: SOURCE / f'source_sheet{n}.png' for n in (1, 2, 3)}
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {'art_px': ART_PX, 'sources': {}, 'assets': {}}
    pieces = {}
    for n, path in sources.items():
        manifest['sources'][f'sheet{n}'] = hashlib.sha256(path.read_bytes()).hexdigest()
        sheet = Image.open(path).convert('RGB')
        if n in (1, 2):
            names = SHEET1 if n == 1 else SHEET2
            for index, name in enumerate(names):
                if name is None:
                    continue
                x, y = (index % 6) * CELL, (index // 6) * CELL
                piece = sheet.crop((x, y, x + CELL, y + CELL))
                # Icons keep their proportions inside ICON x ICON.
                freed = drop_border_fragments(free_background(piece))
                # A little transparent margin: outline/shadow pixels at the
                # very edge must not be lost when the blocks are resampled.
                icon_versions(pieces, name, freed, freed.getbbox())
        else:
            for name, box in SHEET3.items():
                pieces[name] = slice_piece(sheet.crop(box))
    transparent = SOURCE / 'source_materials_transparent.png'
    if transparent.exists():
        manifest['sources']['materials_transparent'] = hashlib.sha256(transparent.read_bytes()).hexdigest()
        sheet = Image.open(transparent).convert('RGBA')
        # Clean alpha: the soft glow around the pieces is dropped.
        sheet.putalpha(sheet.getchannel('A').point(lambda v: 255 if v >= 128 else 0))
        boxes = alpha_pieces(sheet)
        if len(boxes) != len(SHEET4):
            raise SystemExit(f'materials sheet: {len(boxes)} pieces, expected {len(SHEET4)}')
        for name, box in zip(SHEET4, boxes):
            icon_versions(pieces, name, sheet, box)
    icons = SOURCE / 'source_icons_transparent.png'
    if icons.exists():
        manifest['sources']['icons_transparent'] = hashlib.sha256(icons.read_bytes()).hexdigest()
        sheet = open_transparent(icons)
        for index, name in enumerate(SHEET1):
            x, y = (index % 6) * CELL, (index // 6) * CELL
            freed = drop_border_fragments(sheet.crop((x, y, x + CELL, y + CELL)))
            icon_versions(pieces, name, freed, freed.getbbox())
    ui = SOURCE / 'source_ui_transparent.png'
    if ui.exists():
        manifest['sources']['ui_transparent'] = hashlib.sha256(ui.read_bytes()).hexdigest()
        sheet = open_transparent(ui)
        boxes = [b for b in alpha_pieces(sheet, 2) if (b[2] - b[0]) * (b[3] - b[1]) > 1500]
        if len(boxes) != len(UI_TRANSPARENT):
            raise SystemExit(f'ui sheet: {len(boxes)} pieces, expected {len(UI_TRANSPARENT)}')
        for name, box in zip(UI_TRANSPARENT, boxes):
            crop = sheet.crop(box)
            crop = crop.crop(crop.getbbox())
            if name in RADIAL_SIZES:
                # Drawn 1:1 in native HUD pixels at the radial's radii.
                side = max(crop.size)
                square = Image.new('RGBA', (side, side), (0, 0, 0, 0))
                square.alpha_composite(crop, ((side - crop.width) // 2, (side - crop.height) // 2))
                pieces[name] = detail(square, RADIAL_SIZES[name], 1.0)
                continue
            pieces[name] = limit_palette(downsample(crop, (max(1, round(crop.width / ART_PX)), max(1, round(crop.height / ART_PX)))))
    library = SOURCE / 'source_library.png'
    if library.exists():
        manifest['sources']['library'] = hashlib.sha256(library.read_bytes()).hexdigest()
        sheet = open_transparent(library)
        alpha = sheet.getchannel('A')
        for y0, y1, names in LIBRARY_ROWS:
            for name, (x0, x1) in zip(names, split_columns(alpha, y0, y1, len(names))):
                band = Image.new('RGBA', sheet.size, (0, 0, 0, 0))
                band.alpha_composite(drop_border_fragments(sheet.crop((x0, y0, x1, y1))), (x0, y0))
                icon_versions(pieces, name, band, band.getbbox())
        for alias, name in ALIASES.items():
            for suffix in ('', '_hd', '_sm'):
                pieces[alias + suffix] = pieces[name + suffix]
    library_names = {name for _, _, names in LIBRARY_ROWS for name in names}
    for name, image in pieces.items():
        path = OUT / f'{name}.png'
        image.save(path)
        manifest['assets'][name] = {'size': list(image.size), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
    (OUT / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    # Contact sheet at 4x on the HUD panel colour.
    columns = 8
    tile = 30 * 4
    rows = (len(pieces) + columns - 1) // columns
    sheet = Image.new('RGBA', (columns * (tile + 90), rows * (tile + 24)), '#10182A')
    pen = ImageDraw.Draw(sheet)
    for index, (name, image) in enumerate(pieces.items()):
        x, y = (index % columns) * (tile + 90), (index // columns) * (tile + 24)
        big = image.resize((image.width * 4, image.height * 4), Image.NEAREST)
        if big.width > tile + 80:
            big = image.resize((image.width * 2, image.height * 2), Image.NEAREST)
        sheet.alpha_composite(big, (x + 4, y + 4))
        pen.text((x + 4, y + tile + 6), name, fill='#E1C682')
    sheet.save(SOURCE / 'contact_sheet.png')
    print('pieces', len(pieces))


if __name__ == '__main__':
    main()
