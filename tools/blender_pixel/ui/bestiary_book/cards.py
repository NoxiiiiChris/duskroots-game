"""Demo page content for the book preview: bestiary cards (Pillow only).

    python3 tools/blender_pixel/ui/bestiary_book/cards.py

User requests 2026-09-29: the pages carry cards like the reference card set,
filling the pages, detailed like a "Pokédex" (the being, its variants,
kinds, elements, ...). Every being gets a spread: the left page is its
profile card (number, name, portrait, the eight elements with the possible
ones lit, hearts, level, labelled stat bars, kind), the right page its
detail card (variants, home, size, nature, element rule, lore, sightings).
Unknown beings show a hint instead (discovery book, alpha-plan §15).
All data is placeholder for the review; the game draws real entries later
through the frames' UV maps. Portraits are the runtime South idle frames at
1:1; variant thumbnails are majority-reduced from them (final icons would be
rendered by the pipeline at thumbnail size).

Writes build/book/cards/<id>.png (page size, card inset so either page
keeps its gutter free), pages.json (the book's page order) and shade.json
(every card colour through the book's C+ ramp: deep, shadow, base, light),
used by the review page to shade cards on turning pages.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1]))
sys.path.insert(0, str(HERE.parents[1] / "props"))
import pixelfont  # noqa: E402
import pixelpost  # noqa: E402
import world_props  # noqa: E402
from post import BASE_TONE, TONE_INDEX  # noqa: E402
from textures import GUTTER, noise  # noqa: E402

REPO = HERE.parents[3]
SPEC = json.loads((HERE / "book.json").read_text())
OUT = REPO / "build/book/cards"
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
# Entity.ELEMENT_TINTS (game/scripts/entities/entity.gd), five base elements then the rare three.
ELEMENTS = {"nature": (120, 196, 96), "earth": (176, 138, 90), "water": (74, 154, 214), "flame": (232, 112, 74),
            "frost": (154, 214, 236), "sun": (245, 188, 69), "moon": (207, 208, 234), "star": (230, 210, 255)}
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

ENTRIES = [
    {"id": "slime", "no": 1, "name": "Schleim", "kind": "Gallertwesen · Gegner", "level": 2, "element": "water",
     "elements": ALL, "sprite": "slime/v3", "hearts": 2, "stats": [3, 2, 1],
     "variants": [("slime/v3", e, False) for e in ("nature", "water", "flame", "sun")],
     "home": "Überall", "size": "0,5 - 1,0 m", "nature": "Hüpft, beißt",
     "rule": "Zufällig",
     "lore": "Gallert aus Rissmaterie. Jeder trägt das Element des Bodens in sich, auf dem er entstand.",
     "seen": 23, "caught": 0, "defeated": 7},
    {"id": "moosling", "no": 2, "name": "Moosling", "kind": "Gefährte · Fragment", "level": 4, "element": "nature",
     "elements": ["nature"], "sprite": "moosling/v3", "hearts": 3, "stats": [2, 3, 4],
     "variants": [("moosling/v3", "nature", False), ("moosling/v3", None, True)],
     "home": "Hain, Wald", "size": "0,9 m", "nature": "Neugierig", "rule": "Immer Natur",
     "lore": "Ein Splitter Sylvaroths. Er hebt den Kopf und hält inne, wenn uralte Spuren nahe sind.",
     "seen": 4, "caught": 1},
    {"id": "fadenfuchs", "no": 3, "name": "Fadenfuchs", "kind": "Wildtier · selten", "level": 5, "element": "flame",
     "elements": ALL, "sprite": "fadenfuchs/v1", "hearts": 3, "stats": [4, 5, 2],
     "variants": [("fadenfuchs/v1", "flame", False), ("fadenfuchs/v1", "water", False),
                  ("fadenfuchs/v1_juvenile", "frost", False), ("fadenfuchs/v1", None, True)],
     "home": "Wald, Wiese", "size": "0,9 · jung 0,6 m", "nature": "Scheu, jagt",
     "rule": "Zufällig",
     "lore": "Seine hellen Fäden glühen in der Farbe seines Elements. Wer ihn fangen will, braucht Geduld.",
     "seen": 2, "caught": 0},
    {"id": "unknown_frost", "no": 4, "unknown": True, "element": "frost",
     "rune_name": "Eisklang", "guess": "Frost?", "hint": "Man hört es nur bei Frost, hoch oben zwischen den Felsen. Ein Klirren, dann Stille."},
    {"id": "unknown_earth", "no": 5, "unknown": True, "element": "earth",
     "rune_name": "Sandecho", "guess": "Erde?", "hint": "Wo der Boden warm ist, bewegt sich etwas unter dem Sand. Es folgt dem Echo."},
]


def label(draw, xy, text: str, colour=TEXT, width: int | None = None, runes: bool = False) -> None:
    text = pixelfont.expand(text)
    while width and pixelfont.length(text, runes) > width and len(text) > 1:
        text = text[:-1]
    pixelfont.draw(draw, (xy[0], xy[1] + TEXT_DY), text, colour, runes)


def wrap(text: str, width: int) -> list[str]:
    lines, line = [], ""
    for word in text.split():
        test = f"{line} {word}".strip()
        if pixelfont.length(test) <= width:
            line = test
        else:
            lines.append(line)
            line = word
    return lines + [line]


def sprite(path: str, element: str | None, silhouette: bool) -> Image.Image:
    img = Image.open(REPO / "game/assets/runtime/creatures" / path / "idle/south/frame_00.png").convert("RGBA")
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


def title(draw, entry: dict, text: str, runes: bool = False) -> int:
    x0, y0, x1, _ = CARD
    ty = y0 + INSET
    draw.rectangle((x0 + INSET, ty, x1 - INSET - 1, ty + TITLE_H - 1), fill=BORDER)
    draw.rectangle((x0 + INSET + 1, ty + 1, x0 + INSET + NUMBER_W, ty + TITLE_H - 2), fill=OUTLINE)
    label(draw, (x0 + INSET + 3, ty + 1), f"{entry['no']:03d}", DIM)
    label(draw, (x0 + INSET + NUMBER_W + 5, ty + 1), text, TEXT, x1 - x0 - 2 * INSET - NUMBER_W - 18, runes)
    icon(draw, x1 - INSET - 10, ty + 4, entry["element"], not entry.get("unknown"))
    return ty + TITLE_H + 2


def new_page():
    page = Image.new("RGBA", (PAGE_W, PAGE_H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(page)
    draw.fontmode = "1"
    card_frame(draw)
    return page, draw


def profile_card(entry: dict) -> Image.Image:
    page, d = new_page()
    x0, _, x1, _ = CARD
    unknown = entry.get("unknown", False)
    py = title(d, entry, entry["rune_name"] if unknown else entry["name"], runes=unknown)
    pbox = (x0 + INSET, py, x1 - INSET, py + PORTRAIT_H)
    d.rectangle((pbox[0] - 1, pbox[1] - 1, pbox[2], pbox[3]), fill=OUTLINE)
    backdrop(d, pbox, "unknown" if unknown else entry["element"], entry["id"])
    if unknown:
        w = BIG.getlength("?")
        d.text(((pbox[0] + pbox[2] - w) // 2, pbox[1] + 30), "?", font=BIG, fill=BACKDROPS["unknown"][0])
    else:
        art = sprite(entry["sprite"], entry["element"], False)
        page.alpha_composite(art, ((pbox[0] + pbox[2] - art.width) // 2 + 4, pbox[3] - 3 - art.height))
    # The eight elements down the portrait's left edge; the possible ones lit.
    d.rectangle((pbox[0], pbox[1], pbox[0] + ICON + 3, pbox[1] + 3 + ICON_PITCH * len(ALL)), fill=OUTLINE)
    for k, element in enumerate(ALL):
        icon(d, pbox[0] + 2, pbox[1] + 2 + ICON_PITCH * k, element, not unknown and element in entry["elements"])
    hy = pbox[3] + 4
    for k in range(3):
        on = not unknown and k < entry["hearts"]
        for j, row in enumerate(HEART):
            for i, ch in enumerate(row):
                if ch != ".":
                    d.point((x0 + INSET + 2 + HEART_STEP * k + i, hy + j),
                            fill=(HEART_LIGHT if ch == "H" else HEART_ON) if on else HEART_OFF)
    level = "STUFE ?" if unknown else f"STUFE {entry['level']}"
    label(d, (x1 - INSET - 2 - pixelfont.length(level), hy - 2), level, DIM)
    by = hy + LINE
    for k, (name, colour) in enumerate(BARS):
        y = by + ROW * k
        value = 0 if unknown else entry["stats"][k]
        label(d, (x0 + INSET + 2, y), name, DIM)
        bx0, bx1 = x0 + INSET + 40, x1 - INSET - 14
        d.rectangle((bx0 - 1, y + 3, bx1 + 1, y + 9), fill=OUTLINE)
        d.rectangle((bx0, y + 4, bx1, y + 8), fill=TRACK)
        if value:
            fill_x = bx0 + (bx1 - bx0) * value // MAX_STAT
            d.rectangle((bx0, y + 4, fill_x, y + 8), fill=colour)
            d.line((bx0, y + 4, fill_x, y + 4), fill=tuple(min(255, c + 40) for c in colour))
        label(d, (bx1 + 4, y), str(value) if value else "?", TEXT)
    label(d, (x0 + INSET + 2, by + ROW * len(BARS)), "Noch nicht entdeckt" if unknown else entry["kind"], DIM,
          x1 - x0 - 2 * INSET - 4)
    return page


def variants(page, d, items: list, y: int) -> int:
    """One row of variant boxes (framed in the variant's element); returns the next free row."""
    x0 = CARD[0]
    label(d, (x0 + INSET + 2, y), "Varianten", DIM)
    y += LINE
    for k, (path, element, hidden) in enumerate(items[:THUMBS]):
        bx = x0 + INSET + k * (THUMB[0] + THUMB_GAP) + 1
        edge = ELEMENTS[element] if element and not hidden else BORDER
        d.rectangle((bx, y, bx + THUMB[0] - 1, y + THUMB[1] - 1), fill=edge)
        d.rectangle((bx + 1, y + 1, bx + THUMB[0] - 2, y + THUMB[1] - 2), fill=PANEL)
        if path:
            art = thumbnail(sprite(path, element, hidden), THUMB)
            page.alpha_composite(art, (bx + (THUMB[0] - art.width) // 2, y + THUMB[1] - 2 - art.height))
        if hidden:
            label(d, (bx + THUMB[0] // 2 - 2, y + 2), "?", DIM)
    return y + THUMB[1] + THUMB_GAP + 2


def detail_card(entry: dict) -> Image.Image:
    page, d = new_page()
    x0, _, x1, y1 = CARD
    unknown = entry.get("unknown", False)
    y = title(d, entry, "Hinweis" if unknown else "Arten & Wissen")
    lx = x0 + INSET + 2
    width = x1 - x0 - 2 * INSET - 4
    if unknown:
        lines = wrap(entry["hint"], width - 6)
        box = (x0 + INSET, y + 2, x1 - INSET - 1, y + 7 + LINE * len(lines))
        d.rectangle(box, fill=PANEL)
        for k, line in enumerate(lines):
            label(d, (lx + 2, box[1] + 3 + LINE * k), line, TEXT)
        y = box[3] + 6
        label(d, (lx, y), "Vermutung", DIM)
        gx = lx + pixelfont.length("VERMUTUNG") + 5
        icon(d, gx, y + 2, entry["element"], True)
        label(d, (gx + ICON + 4, y), entry["guess"], TEXT)
        y = variants(page, d, [(None, None, True)] * THUMBS, y + LINE + 4)
        label(d, (lx, y), "Spuren gefunden: 1", DIM)
        label(d, (lx, y + LINE), "Gesichtet: nie", DIM)
        return page
    y = variants(page, d, entry["variants"], y)
    for name, value in (("Heimat", entry["home"]), ("Größe", entry["size"]), ("Wesen", entry["nature"]),
                        ("Element", entry["rule"])):
        label(d, (lx, y), name, DIM)
        label(d, (lx + LABEL_W, y), value, TEXT, width - LABEL_W)
        y += LINE
    tally_y = y1 - INSET - LINE - 2
    lines = wrap(entry["lore"], width - 6)[:max(1, (tally_y - y - 8) // LINE)]
    box = (x0 + INSET, y + 2, x1 - INSET - 1, y + 5 + LINE * len(lines))
    d.rectangle(box, fill=PANEL)
    for k, line in enumerate(lines):
        label(d, (lx + 2, box[1] + 2 + LINE * k), line, TEXT)
    tally = f"Gesichtet {entry['seen']}  " + (f"Besiegt {entry['defeated']}" if "defeated" in entry
                                               else f"Gefangen {entry['caught']}")
    label(d, (lx, tally_y), tally, DIM, width)
    return page


def shade_table(pages: list[Image.Image]) -> dict:
    colours = {c[:3] for p in pages for c in p.get_flattened_data() if c[3] >= 128}
    low = BASE_TONE + min(TONE_INDEX)   # the deepest tone a page pixel can take
    return {"%d,%d,%d" % c: [list(t) for t in world_props.ramp(c)[low:low + len(TONE_INDEX)]] for c in sorted(colours)}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()
    order, images = [], []
    for entry in ENTRIES:
        for side, make in (("profile", profile_card), ("detail", detail_card)):
            name = f"{entry['id']}_{side}"
            img = make(entry)
            img.save(OUT / f"{name}.png")
            order.append(name)
            images.append(img)
    (OUT / "pages.json").write_text(json.dumps(order, indent=2))
    (OUT / "shade.json").write_text(json.dumps(shade_table(images)))
    print(f"cards -> {OUT} ({len(order)} pages)")


if __name__ == "__main__":
    main()
