"""The Dämmerkodex cover of 2026-10-15 (Pillow only, deterministic), used by textures.py.

User decisions 2026-10-15 (mockup rounds and the title's ChatGPT mockup):
- the leather becomes dark slate: the Rissgeflecht's approved slate
  (slate/slate_240x160.png), its tones ranked onto the black-blue slate ramp;
- stone cracks: stepped breaks along the slate's bedding (near-level runs and
  short steep steps, every segment moving on), engraved with a light upper and
  a dark lower lip, a dark teal seam and a glowing core, hot near the start;
- the emblem: the eight elements of the Ancients in a bronze wreath (radius
  wreath_r) round the refined crystal (geometry: the medallion ring, its top
  painted here, engraved), a rune circle round the crystal; cracks run from
  the rune circle to every element and on from there to the border;
- golden diamonds between the wreath and the border;
- the front margin carries the eight small element symbols instead of glyphs.
"""
from __future__ import annotations

import math

from PIL import Image

from texkit import COVER_H, COVER_W, L, PAL, REPO, noise, put

SLATE = REPO / "art/blender/ui/dusk_codex/slate/slate_dark_240x160.png"
SYMBOLS = REPO / "game/assets/runtime/ui/element_symbols/v1/element.png"
SYMBOL_LARGE = 21
SYMBOL_SMALL = 9
ELEMENTS = 8                      # the symbol sheet's order: nature, earth, water, flame, frost, sun, moon, star
# The slate's tones by rank onto the ramp, dark to light, with the share each takes.
SLATE_SHARES = [("slate_0", 0.06), ("slate_1", 0.14), ("slate_2", 0.25), ("slate_3", 0.33), ("slate_4", 0.15),
                ("slate_5", 0.07)]
SLATE_OFFSET = (37, 11)           # where the cover starts in the slate tile
CX, CY = COVER_W // 2, COVER_H // 2
WREATH_R = L["wreath_r"]
SOCKET_R = L["socket_r"]
RUNE_R = L["medallion_r"] + 6     # the rune circle round the crystal's ring
INSET = 13                        # texels between a crack's end and the cover's free edge
# Stone breaks: segment length range, how far a level run leans from the
# bedding toward the break's heading, the steps' spread, the least share of
# a segment that must move on.
SEGMENT = (4.0, 11.0)
BED_LEAN = 0.45
BED_JITTER = 16.0
STEP_SPREAD = 40.0
MOVE_ON = 0.45
STEP_TURN = 60.0
CRACK_WIDTH = 2.4
INNER_WIDTH = 2.2
OUTER_HOT = 0.45
INNER_HOT = 0.8
TWIG_LENGTH = 6.0
TWIG_SPREAD = (40.0, 65.0)
# Golden diamonds on an ellipse between the wreath and the border, between the cracks.
DIAMOND_RX, DIAMOND_RY = 68.0, 100.0
DIAMOND = ["...g...", "...g...", "..lgd..", "llgGddd", "..lgd..", "...d...", "...d..."]
DIAMOND_KEYS = {"l": "gilt_light", "g": "gilt", "G": "bronze_light", "d": "gilt_dark"}
# Engraved marks on the crystal's ring (between its inner and outer edge).
RING_MARKS = 8
# The open book's margin cracks: length, width and hot share.
MARGIN_LENGTH = 11.0
MARGIN_WIDTH = 1.4
MARGIN_HOT = 0.6


def slate(img: Image.Image) -> None:
    """Every texel of `img` in the slate's tone ranked onto the ramp."""
    tile = Image.open(SLATE).convert("RGB")
    lum = [sum(px) for px in tile.get_flattened_data()]
    total, running, tone_of = len(lum), 0, {}
    for value in sorted(set(lum)):
        count = lum.count(value)
        share = (running + count / 2) / total
        running += count
        edge, tone_of[value] = 0.0, SLATE_SHARES[-1][0]
        for name, part in SLATE_SHARES:
            edge += part
            if share <= edge:
                tone_of[value] = name
                break
    px = tile.load()
    for y in range(img.height):
        for x in range(img.width):
            put(img, x, y, tone_of[sum(px[(x + SLATE_OFFSET[0]) % tile.width, (y + SLATE_OFFSET[1]) % tile.height])])


def _inside(x: float, y: float) -> bool:
    return INSET - 1 <= x <= COVER_W - INSET and INSET - 1 <= y <= COVER_H - INSET


def _put(img: Image.Image, x: float, y: float, name: str, bounded: bool = True) -> None:
    """A texel; `bounded` keeps it inside the cover's inset (the margins' cracks start on the edge)."""
    if not bounded or _inside(x, y):
        put(img, round(x), round(y), name)


def _disc(img: Image.Image, x: float, y: float, r: float, name: str, bounded: bool = True) -> None:
    for dy in range(-math.ceil(r), math.ceil(r) + 1):
        for dx in range(-math.ceil(r), math.ceil(r) + 1):
            if dx * dx + dy * dy <= r * r + 0.25:
                _put(img, x + dx, y + dy, name, bounded)


def _resample(points: list, step: float = 0.5) -> list:
    out = [points[0]]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / step))
        out += [(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n) for k in range(1, n + 1)]
    return out


def _stroke(img: Image.Image, path: list, widths: list, hot: float, bounded: bool = True) -> None:
    """An engraved crack: the light upper and dark lower lip, a dark rim, a dark
    teal seam and the glowing core (bright near its start)."""
    for (x, y), w in zip(path, widths):
        _put(img, x, y - w / 2 - 1, "slate_5", bounded)
        _put(img, x, y + w / 2 + 1, "slate_0", bounded)
    for (x, y), w in zip(path, widths):
        _disc(img, x, y, w / 2 + 0.6, "slate_0", bounded)
    for (x, y), w in zip(path, widths):
        _disc(img, x, y, max(0.0, w / 2 - 0.3), "ribbon", bounded)
    for i, (x, y) in enumerate(path):
        _put(img, x, y, "rune_bright" if i < hot * len(path) else "rune", bounded)


def _reach(x: float, y: float, angle: float) -> float:
    """Texels from (x, y) along `angle` to the border, less the inset."""
    dx, dy = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    limits = []
    if dx < 0: limits.append((INSET - x) / dx)
    if dx > 0: limits.append((COVER_W - INSET - x) / dx)
    if dy < 0: limits.append((INSET - y) / dy)
    if dy > 0: limits.append((COVER_H - INSET - y) / dy)
    return max(0.0, min(limits)) if limits else 0.0


def stone_break(img: Image.Image, x: float, y: float, angle: float, length: float, salt: str, width: float, hot: float,
                twigs: int = 1, bounded: bool = True) -> tuple:
    """One stepped stone break from (x, y) along `angle` (image degrees, 0 right,
    90 down) for `length` texels; returns its end."""
    points, run, level, step = [(x, y)], 0.0, True, 0
    bed = 0.0 if math.cos(math.radians(angle)) >= 0 else 180.0
    while run < length:
        seg = min(length - run, SEGMENT[0] + noise(step, 1, salt) * (SEGMENT[1] - SEGMENT[0]))
        if level:
            heading = bed + (angle - bed) * BED_LEAN + (noise(step, 2, salt) - 0.5) * BED_JITTER
        else:
            heading = angle + (noise(step, 3, salt) - 0.5) * STEP_SPREAD
        if math.cos(math.radians(heading - angle)) < MOVE_ON:
            heading = angle + math.copysign(STEP_TURN, (heading - angle + 540.0) % 360.0 - 180.0)
        x += seg * math.cos(math.radians(heading))
        y += seg * math.sin(math.radians(heading))
        points.append((x, y))
        run += seg
        level = not level
        step += 1
    path = _resample(points)
    _stroke(img, path, [max(1.0, width * (1 - i / len(path)) + 1.0) for i in range(len(path))], hot, bounded)
    for j in range(twigs):
        bx, by = path[int(len(path) * (0.4 + 0.25 * j))]
        side = 1 if noise(j, 9, salt) < 0.5 else -1
        turn = angle + side * (TWIG_SPREAD[0] + noise(j, 8, salt) * (TWIG_SPREAD[1] - TWIG_SPREAD[0]))
        twig = _resample([(bx, by), (bx + TWIG_LENGTH * math.cos(math.radians(turn)), by + TWIG_LENGTH * math.sin(math.radians(turn)))])
        _stroke(img, twig, [1.0] * len(twig), 0.0, bounded)
    return path[-1]


def _symbol(img: Image.Image, index: int, x: int, y: int, size: int) -> None:
    """Element symbol `index` (large or small) with its top left at (x, y)."""
    sheet = Image.open(SYMBOLS).convert("RGBA")
    row = 0 if size == SYMBOL_LARGE else SYMBOL_LARGE
    icon = sheet.crop((index * SYMBOL_LARGE, row, index * SYMBOL_LARGE + size, row + size))
    img.alpha_composite(icon, (x, y))


def _circle(img: Image.Image, r: float, name: str) -> None:
    for d in range(int(8 * r)):
        a = 2 * math.pi * d / int(8 * r)
        _put(img, CX + r * math.cos(a), CY + r * math.sin(a), name)


def front(img: Image.Image) -> dict:
    """The wreath, the crystal ring's top, the rune circle, the cracks and the diamonds."""
    # Cracks first: the wreath and its sockets lie over their ends.
    for k in range(ELEMENTS):
        angle = 45 * k - 90
        a = math.radians(angle)
        start = RUNE_R + 2
        stone_break(img, CX + start * math.cos(a), CY + start * math.sin(a), angle, WREATH_R - SOCKET_R - start - 1,
                    f"in{k}", INNER_WIDTH, INNER_HOT, twigs=0)
        out = WREATH_R + SOCKET_R + 1
        x, y = CX + out * math.cos(a), CY + out * math.sin(a)
        heading = angle + (noise(k, 4, "out") - 0.5) * 20
        if _inside(x, y) and _reach(x, y, heading) > 4:
            stone_break(img, x, y, heading, _reach(x, y, heading) * 0.95, f"out{k}", CRACK_WIDTH, OUTER_HOT)
    for r, name in ((WREATH_R - 1, "bronze_dark"), (WREATH_R, "bronze"), (WREATH_R + 1, "gilt_light")):
        _circle(img, r, name)
    _circle(img, RUNE_R, "rune")
    # The crystal's ring (raised in the geometry, its top painted here): bronze,
    # engraved; inside it the dark ground the crystal sits on.
    ring_in, ring_out = L["medallion_inner_r"], L["medallion_r"]
    for dy in range(-ring_out - 1, ring_out + 2):
        for dx in range(-ring_out - 1, ring_out + 2):
            d = math.hypot(dx + 0.5, dy + 0.5)
            if d < ring_in - 2:
                _put(img, CX + dx, CY + dy, "slate_0")
            elif ring_in - 2 <= d <= ring_out:
                lit = -(dx + dy) / (abs(dx) + abs(dy) + 1e-6)
                _put(img, CX + dx, CY + dy, "gilt_light" if lit > 0.55 else "bronze_dark" if lit < -0.55 else "bronze")
    middle = (ring_in + ring_out) / 2
    for k in range(RING_MARKS):
        a = math.radians(360 / RING_MARKS * k + 180 / RING_MARKS)
        for t in (-0.7, 0.0, 0.7):
            _put(img, CX + middle * math.cos(a + t / middle), CY + middle * math.sin(a + t / middle),
                 "bronze_dark" if t == 0.0 else "gilt_dark")
    # The eight elements in their sockets on the wreath.
    for k in range(ELEMENTS):
        a = math.radians(45 * k - 90)
        x, y = CX + WREATH_R * math.cos(a), CY + WREATH_R * math.sin(a)
        _disc(img, x, y, SOCKET_R, "tab_seam")
        _disc(img, x, y, SOCKET_R - 1, "bronze_dark")
        _disc(img, x, y, SOCKET_R - 2, "slate_0")
        _symbol(img, k, round(x) - SYMBOL_LARGE // 2, round(y) - SYMBOL_LARGE // 2, SYMBOL_LARGE)
    for k in range(ELEMENTS):
        a = math.radians(45 * k - 90 + 22.5)
        x, y = round(CX + DIAMOND_RX * math.cos(a)), round(CY + DIAMOND_RY * math.sin(a))
        for j, row in enumerate(DIAMOND):
            for i, ch in enumerate(row):
                if ch in DIAMOND_KEYS:
                    _put(img, x - 3 + i, y - 3 + j, DIAMOND_KEYS[ch])
    return {"front_shards": []}


def front_margin_symbols(img: Image.Image, xs: list, row: int) -> None:
    """The eight small element symbols in the front margin (x of each, top row)."""
    for k, x in enumerate(xs[:ELEMENTS]):
        _symbol(img, k, x - SYMBOL_SMALL // 2 + 1, row, SYMBOL_SMALL)


def margin(img: Image.Image, starts: list) -> dict:
    """Short stone breaks running in from the free edges of the open book's margins."""
    for k, (x, y, angle) in enumerate(starts):
        stone_break(img, x, y, angle, MARGIN_LENGTH, f"margin{k}", MARGIN_WIDTH, MARGIN_HOT, twigs=0, bounded=False)
    return {"margin_cracks": [(x, y) for x, y, _ in starts]}
