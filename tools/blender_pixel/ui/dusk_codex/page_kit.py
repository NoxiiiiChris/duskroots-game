"""Shared drawing kit for the Dämmerkodex pages (Pillow only).

Card frame and title bar, the 5x7 pixel font labels, element icons and
colours (Entity.ELEMENT_TINTS), banded portrait backdrops, creature sprites
(runtime South idle frames at 1:1, optional element tint or silhouette) and
majority-reduced thumbnails. Used by cards.py (beings) and codex_pages.py
(title, contents, elements, Ancients).
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1]))
import pixelfont  # noqa: E402
import pixelpost  # noqa: E402
from texkit import noise  # noqa: E402
from textures import GUTTER  # noqa: E402

REPO = HERE.parents[3]
SPEC = json.loads((HERE / "codex.json").read_text())
BIG = ImageFont.truetype(str(REPO / "game/art/fonts/PixelifySans.ttf"), 40)
PAGE_W, PAGE_H = SPEC["layout"]["page_w"], SPEC["layout"]["page_h"]
MARGIN_X, MARGIN_Y = len(GUTTER) + 1, 8
CARD = (MARGIN_X, MARGIN_Y, PAGE_W - MARGIN_X, PAGE_H - MARGIN_Y)
INSET = 4                  # card border to content
LINE = 10                  # text line pitch (5x7 pixel font)
TEXT_DY = 2                # glyph top below the text row
ROW = 16                   # stat bar pitch
TITLE_H = 15
PORTRAIT_H = 110
THUMB = (32, 40)
THUMB_GAP = 3
THUMBS = 4                 # one row of variants
NUMBER_W = 23             # number box in the title bar
LABEL_W = 52               # label column on the detail card
MAX_STAT = 5
HEART_STEP = 10
ICON = 7                   # element icon size
ICON_PITCH = 9

OUTLINE = (14, 16, 24)
BORDER = (52, 56, 68)
BEVEL = (96, 100, 112)
INNER = (30, 33, 42)
PANEL = (40, 44, 56)
TEXT = (232, 226, 210)
DIM = (150, 146, 136)
TRACK = (22, 24, 32)
HEART_ON, HEART_LIGHT, HEART_OFF = (214, 72, 72), (250, 150, 146), (70, 44, 54)
BARS = [("KRAFT", (232, 180, 90)), ("TEMPO", (206, 84, 72)), ("MAGIE", (63, 201, 184))]
HEART = [".XX.XX.", "XHXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]


def game_consts(path: str, name: str) -> str:
    """Source text of one const dictionary in a game script (the game stays the single source)."""
    src = (REPO / path).read_text()
    block = src[src.index(f"const {name}"):]
    return block[:block.index("}") + 1]


# Entity.ELEMENT_TINTS: five base elements then the rare three; ElementMatrix.STRONG_AGAINST.
ELEMENTS = {k: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for k, h in
            re.findall(r'"(\w+)":Color\("([0-9a-fA-F]{6})"\)', game_consts("game/scripts/entities/entity.gd", "ELEMENT_TINTS"))}
BEATS = {k: [a, b] for k, a, b in re.findall(r'"(\w+)":\["(\w+)","(\w+)"\]',
                                             game_consts("game/scripts/entities/element_matrix.gd", "STRONG_AGAINST"))}
STRONG, WEAK = (float(re.search(rf"const {n} := ([0-9.]+)", (REPO / "game/scripts/entities/element_matrix.gd").read_text())
                           .group(1)) for n in ("STRONG", "WEAK"))
if len(ELEMENTS) != 8 or len(BEATS) != 8:
    raise ValueError("element tints or matrix not found in the game scripts (format changed?)")
ELEMENT_NAMES = {"nature": "Natur", "earth": "Erde", "water": "Wasser", "flame": "Flamme", "frost": "Frost",
                 "sun": "Sonne", "moon": "Mond", "star": "Stern"}
ICONS = {  # 7x7, X = element colour, o = light
    "nature": ["...X...", "..XXX..", ".XXoXX.", ".XXoXX.", "..XoX..", "...X...", "...X..."],
    "earth": ["...X...", "..XXX..", ".XXXXX.", "XXoXXXX", "XXXXXoX", ".XXXXX.", "......."],
    "water": ["...X...", "...X...", "..XXX..", ".XXXXX.", ".XoXXX.", "..XXX..", "......."],
    "flame": ["...X...", "..XX...", "..XXX..", ".XXoXX.", ".XooXX.", "..XXX..", "......."],
    "frost": ["X..X..X", ".X.X.X.", "..XoX..", "XXoooXX", "..XoX..", ".X.X.X.", "X..X..X"],
    "sun": ["X..X..X", ".XXXXX.", ".XoooX.", "XXoooXX", ".XoooX.", ".XXXXX.", "X..X..X"],
    "moon": ["..XXX..", ".XX....", "XX.....", "XX.....", "XX.....", ".XX....", "..XXX.."],
    "star": ["...X...", "...X...", "..XoX..", "XXoooXX", "..XoX..", "...X...", "...X..."],
}
BACKDROPS = {
    "water": [(98, 150, 204), (74, 118, 176), (54, 88, 144), (38, 62, 108)],
    "nature": [(122, 176, 110), (84, 140, 92), (56, 104, 74), (36, 72, 58)],
    "flame": [(240, 160, 84), (214, 114, 64), (168, 76, 58), (112, 50, 52)],
    "frost": [(196, 222, 240), (150, 188, 222), (108, 146, 196), (74, 104, 160)],
    "earth": [(214, 170, 112), (180, 132, 86), (140, 98, 66), (98, 68, 52)],
    "unknown": [(84, 76, 110), (64, 58, 90), (48, 44, 72), (32, 30, 52)],
}
THREAD = (250, 242, 214)   # Fadenfuchs thread band (glows in the element tint in the game)
SILHOUETTE = (18, 18, 30)
ALL = list(ELEMENTS)


def label(draw, xy, text: str, colour=TEXT, width: int | None = None, runes: bool = False) -> None:
    text = pixelfont.expand(text)
    while width and pixelfont.length(text, runes) > width and len(text) > 1:
        text = text[:-1]
    pixelfont.draw(draw, (xy[0], xy[1] + TEXT_DY), text, colour, runes)


def wrap(text: str, width: int, runes: bool = False) -> list[str]:
    lines, line = [], ""
    for word in text.split():
        test = f"{line} {word}".strip()
        if pixelfont.length(test, runes) <= width:
            line = test
        else:
            if line:
                lines.append(line)
            line = word
    return lines + [line]


## The portrait: the first frame of the first of these clips (south) a creature has (the Eisschnepfe
## rests in "perch"). Before a creature's runtime export the review falls back to its pipeline build.
PORTRAIT_CLIPS = ("idle", "perch")


def _portrait(path: str) -> Path:
    for clip in PORTRAIT_CLIPS:
        runtime = REPO / "game/assets/runtime/creatures" / path / clip / "south/frame_00.png"
        if runtime.exists():
            return runtime
    creature = path.split("/")[0]
    for clip in PORTRAIT_CLIPS:
        build = REPO / "build/sprites" / creature / "exports/frames" / clip / "s" / f"{creature}_{clip}_s_000.png"
        if build.exists():
            return build
    raise FileNotFoundError(f"no portrait for {path} (runtime export or build/sprites)")


def sprite(path: str, element: str | None, silhouette: bool) -> Image.Image:
    img = Image.open(_portrait(path)).convert("RGBA")
    img = img.crop(img.getbbox())
    px = img.load()
    tint = ELEMENTS.get(element) if element else None
    slime = path.startswith("slime")
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            if silhouette:
                px[x, y] = SILHOUETTE + (255,)
            elif tint and slime:   # grey gel, tinted by the game shader; a multiply stands in here
                px[x, y] = tuple(min(255, c * t // 170) for c, t in zip((r, g, b), tint)) + (255,)
            elif tint and (r, g, b) == THREAD:
                px[x, y] = tint + (255,)
    return img


def thumbnail(img: Image.Image, box: tuple[int, int]) -> Image.Image:
    factor = 1
    while img.width / factor > box[0] - 4 or img.height / factor > box[1] - 4:
        factor += 1
    if factor == 1:
        return img
    pad = Image.new("RGBA", ((img.width + factor - 1) // factor * factor, (img.height + factor - 1) // factor * factor))
    pad.paste(img, (0, pad.height - img.height))
    return pixelpost.majority_downsample(pad, factor)


def icon(draw, x: int, y: int, element: str, lit: bool) -> None:
    colour = ELEMENTS[element] if lit else BORDER
    light = tuple(min(255, c + 60) for c in colour) if lit else BEVEL
    for j, row in enumerate(ICONS[element]):
        for i, ch in enumerate(row):
            if ch != ".":
                draw.point((x + i, y + j), fill=light if ch == "o" else colour)


def backdrop(draw, box: tuple, element: str, salt: str) -> None:
    x0, y0, x1, y1 = box
    bands = BACKDROPS[element]
    h = y1 - y0
    for k, colour in enumerate(bands):
        draw.rectangle((x0, y0 + h * k // len(bands), x1 - 1, y0 + h * (k + 1) // len(bands) - 1), fill=colour)
    for layer, colour, base in ((0, bands[2], y1 - 26), (1, bands[3], y1 - 8)):
        x = x0 - 6
        while x < x1:
            width = 10 + int(noise(x, 0, f"{salt}{layer}") * 12)
            top = base - 18 - int(noise(x + 1, 0, f"{salt}{layer}") * (28 if layer == 0 else 18))
            cx = x + width // 2
            for y in range(top, y1):
                half = min(width // 2, (y - top) // 2 + 1)
                left, right = max(x0, cx - half), min(x1 - 1, cx + half)
                if left <= right:
                    draw.line((left, y, right, y), fill=colour)
            x += width + int(noise(x + 2, 0, f"{salt}{layer}") * 6)
    draw.rectangle((x0, y1 - 6, x1 - 1, y1 - 1), fill=bands[3])


def card_frame(draw) -> None:
    x0, y0, x1, y1 = CARD
    draw.rectangle((x0 + 1, y0, x1 - 2, y1 - 1), fill=OUTLINE)
    draw.rectangle((x0, y0 + 1, x1 - 1, y1 - 2), fill=OUTLINE)
    draw.rectangle((x0 + 1, y0 + 1, x1 - 2, y1 - 2), fill=BORDER)
    draw.line((x0 + 2, y0 + 1, x1 - 3, y0 + 1), fill=BEVEL)
    draw.line((x0 + 1, y0 + 2, x0 + 1, y1 - 3), fill=BEVEL)
    draw.rectangle((x0 + 3, y0 + 3, x1 - 4, y1 - 4), fill=INNER)


def title(draw, entry: dict, text: str, runes: bool = False, number: bool = True) -> int:
    """Title bar: number box (optional), text, element mark; returns the first free row."""
    x0, y0, x1, _ = CARD
    ty = y0 + INSET
    draw.rectangle((x0 + INSET, ty, x1 - INSET - 1, ty + TITLE_H - 1), fill=BORDER)
    tx = x0 + INSET + 4
    if number:
        draw.rectangle((x0 + INSET + 1, ty + 1, x0 + INSET + NUMBER_W, ty + TITLE_H - 2), fill=OUTLINE)
        label(draw, (x0 + INSET + 3, ty + 1), f"{entry['no']:03d}", DIM)
        tx = x0 + INSET + NUMBER_W + 5
    label(draw, (tx, ty + 1), text, TEXT, x1 - tx - INSET - 14, runes)
    icon(draw, x1 - INSET - 10, ty + 4, entry["element"], not entry.get("unknown"))
    return ty + TITLE_H + 2


def new_page():
    page = Image.new("RGBA", (PAGE_W, PAGE_H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(page)
    draw.fontmode = "1"
    card_frame(draw)
    return page, draw
