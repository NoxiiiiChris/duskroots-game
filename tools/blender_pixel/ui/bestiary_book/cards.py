"""Demo page content for the book preview: one creature card per page (Pillow only).

    python3 tools/blender_pixel/ui/bestiary_book/cards.py

User request 2026-09-29: the pages carry cards like the reference card set
(level, name, element mark, portrait on a banded element background with
tree silhouettes, hearts, three stat bars). Content is placeholder data for
the review only; the game will draw the real entries later through the
frames' UV maps. Portraits are the creatures' runtime South idle frames at
1:1 (no scaling). Writes build/book/cards/<id>.png at page size, the card
inset so both a left and a right page keep their gutter free.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from textures import noise  # noqa: E402
REPO = HERE.parents[3]
SPEC = json.loads((HERE / "book.json").read_text())
OUT = REPO / "build/book/cards"
FONT = ImageFont.truetype(str(REPO / "game/art/fonts/PixelifySans.ttf"), 10)
PAGE_W, PAGE_H = SPEC["layout"]["page_w"], SPEC["layout"]["page_h"]
CARD = (10, 8, 162, 220)          # x0, y0, x1, y1 on the page (gutter band is 9 px on either side)
TITLE_H = 15
PORTRAIT_H = 120
HEART = [".XX.XX.", "XHXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]
STAT_ROWS = 3
MAX_STAT = 5

OUTLINE = (14, 16, 24)
BORDER = (52, 56, 68)
BEVEL = (96, 100, 112)
INNER = (30, 33, 42)
TEXT = (232, 226, 210)
TRACK = (22, 24, 32)
HEART_ON, HEART_LIGHT, HEART_OFF = (214, 72, 72), (250, 150, 146), (70, 44, 54)
BARS = [(232, 180, 90), (206, 84, 72), (63, 201, 184)]
# Portrait backgrounds per element, top band to bottom band.
BACKDROPS = {
    "water": [(98, 150, 204), (74, 118, 176), (54, 88, 144), (38, 62, 108)],
    "nature": [(122, 176, 110), (84, 140, 92), (56, 104, 74), (36, 72, 58)],
    "flame": [(240, 160, 84), (214, 114, 64), (168, 76, 58), (112, 50, 52)],
    "frost": [(196, 222, 240), (150, 188, 222), (108, 146, 196), (74, 104, 160)],
    "unknown": [(84, 76, 110), (64, 58, 90), (48, 44, 72), (32, 30, 52)],
}
GEMS = {"water": (98, 170, 236), "nature": (126, 206, 110), "flame": (246, 150, 70), "frost": (210, 236, 250),
        "unknown": (120, 110, 150)}
SLIME_TINT = {"water": (96, 170, 230), "flame": (236, 132, 80)}

ENTRIES = [
    {"id": "slime_water", "name": "Schleim", "level": 2, "element": "water", "sprite": "slime/v3", "hearts": 2,
     "stats": [3, 2, 1]},
    {"id": "moosling", "name": "Moosling", "level": 4, "element": "nature", "sprite": "moosling/v3", "hearts": 3,
     "stats": [2, 3, 4]},
    {"id": "fadenfuchs", "name": "Fadenfuchs", "level": 5, "element": "flame", "sprite": "fadenfuchs/v1",
     "hearts": 3, "stats": [4, 5, 2]},
    {"id": "unknown", "name": "???", "level": 0, "element": "unknown", "sprite": "fadenfuchs/v1_juvenile",
     "hearts": 0, "stats": [0, 0, 0], "silhouette": True},
    {"id": "jungfuchs", "name": "Jungfuchs", "level": 1, "element": "frost", "sprite": "fadenfuchs/v1_juvenile",
     "hearts": 2, "stats": [2, 4, 1]},
    {"id": "slime_flame", "name": "Glutschleim", "level": 3, "element": "flame", "sprite": "slime/v3", "hearts": 2,
     "stats": [4, 1, 2]},
]
# Demo page order per slot role (book.json clips "slot_roles").
ROLES = {"left": "slime_water", "right": "moosling", "left_old": "slime_water", "right_old": "moosling",
         "left_new": "fadenfuchs", "right_new": "unknown", "between_1": "jungfuchs", "between_2": "slime_flame",
         "between_3": "jungfuchs", "between_4": "slime_flame", "between_5": "jungfuchs", "between_6": "slime_flame"}


def sprite(entry: dict) -> Image.Image:
    img = Image.open(REPO / "game/assets/runtime/creatures" / entry["sprite"] / "idle/south/frame_00.png").convert("RGBA")
    img = img.crop(img.getbbox())
    px = img.load()
    tint = SLIME_TINT.get(entry["element"]) if entry["sprite"].startswith("slime") else None
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            if entry.get("silhouette"):
                px[x, y] = (18, 18, 30, 255)
            elif tint:   # the slime is grey gel tinted by the game shader; a multiply stands in for it here
                px[x, y] = tuple(min(255, c * t // 180) for c, t in zip((r, g, b), tint)) + (255,)
    return img


def backdrop(draw: ImageDraw.ImageDraw, box: tuple, element: str, salt: str) -> None:
    x0, y0, x1, y1 = box
    bands = BACKDROPS[element]
    h = y1 - y0
    for k, colour in enumerate(bands):
        draw.rectangle((x0, y0 + h * k // len(bands), x1 - 1, y0 + h * (k + 1) // len(bands) - 1), fill=colour)
    # Two layers of stepped tree silhouettes (far: band 2, near: band 4).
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


def frame(draw: ImageDraw.ImageDraw, box: tuple) -> None:
    x0, y0, x1, y1 = box
    draw.rectangle((x0 + 1, y0, x1 - 2, y1 - 1), fill=OUTLINE)
    draw.rectangle((x0, y0 + 1, x1 - 1, y1 - 2), fill=OUTLINE)
    draw.rectangle((x0 + 1, y0 + 1, x1 - 2, y1 - 2), fill=BORDER)
    draw.line((x0 + 2, y0 + 1, x1 - 3, y0 + 1), fill=BEVEL)
    draw.line((x0 + 1, y0 + 2, x0 + 1, y1 - 3), fill=BEVEL)
    draw.rectangle((x0 + 3, y0 + 3, x1 - 4, y1 - 4), fill=INNER)


def card(entry: dict) -> Image.Image:
    page = Image.new("RGBA", (PAGE_W, PAGE_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(page)
    d.fontmode = "1"
    x0, y0, x1, y1 = CARD
    frame(d, CARD)
    # Title bar: level box, name, element gem.
    ty = y0 + 4
    d.rectangle((x0 + 4, ty, x1 - 5, ty + TITLE_H - 1), fill=BORDER)
    d.rectangle((x0 + 5, ty + 1, x0 + 17, ty + TITLE_H - 2), fill=OUTLINE)
    d.text((x0 + 8, ty + 1), str(entry["level"]) if entry["level"] else "?", font=FONT, fill=TEXT)
    d.text((x0 + 22, ty + 1), entry["name"].upper(), font=FONT, fill=TEXT)
    gx, gy = x1 - 12, ty + TITLE_H // 2
    gem = GEMS[entry["element"]]
    for r in range(4):
        d.line((gx - r, gy - 3 + r, gx + r, gy - 3 + r), fill=gem)
        d.line((gx - r, gy + 3 - r, gx + r, gy + 3 - r), fill=gem)
    d.point((gx - 1, gy - 1), fill=TEXT)
    # Portrait.
    py = ty + TITLE_H + 2
    pbox = (x0 + 4, py, x1 - 4, py + PORTRAIT_H)
    d.rectangle((pbox[0] - 1, pbox[1] - 1, pbox[2], pbox[3]), fill=OUTLINE)
    backdrop(d, pbox, entry["element"], entry["id"])
    for k in range(3):   # the reference's element pips down the left edge
        d.rectangle((pbox[0] + 3, pbox[1] + 6 + 8 * k, pbox[0] + 6, pbox[1] + 9 + 8 * k),
                    fill=gem if k < max(1, entry["level"] // 2) and entry["level"] else OUTLINE)
    art = sprite(entry)
    page.alpha_composite(art, ((pbox[0] + pbox[2] - art.width) // 2, pbox[3] - 3 - art.height))
    # Hearts.
    hy = pbox[3] + 5
    for k in range(3):
        on = k < entry["hearts"]
        hx = (x0 + x1) // 2 - 16 + 12 * k
        for j, row in enumerate(HEART):
            for i, ch in enumerate(row):
                if ch != ".":
                    colour = (HEART_LIGHT if ch == "H" else HEART_ON) if on else HEART_OFF
                    d.point((hx + i, hy + j), fill=colour)
    # Stat bars.
    by = hy + 12
    for k in range(STAT_ROWS):
        y = by + 16 * k
        value = entry["stats"][k]
        d.text((x0 + 8, y), str(value) if entry["level"] else "?", font=FONT, fill=TEXT)
        bx0, bx1 = x0 + 18, x1 - 8
        d.rectangle((bx0 - 1, y + 3, bx1 + 1, y + 9), fill=OUTLINE)
        d.rectangle((bx0, y + 4, bx1, y + 8), fill=TRACK)
        if value:
            fill_x = bx0 + (bx1 - bx0) * value // MAX_STAT
            d.rectangle((bx0, y + 4, fill_x, y + 8), fill=BARS[k])
            d.line((bx0, y + 4, fill_x, y + 4), fill=tuple(min(255, c + 40) for c in BARS[k]))
    return page


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for entry in ENTRIES:
        card(entry).save(OUT / f"{entry['id']}.png")
    (OUT / "roles.json").write_text(json.dumps(ROLES, indent=2))
    print(f"cards -> {OUT}")


if __name__ == "__main__":
    main()
