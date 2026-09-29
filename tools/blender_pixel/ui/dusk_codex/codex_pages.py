"""Demo pages of the Dämmerkodex beyond the beings (Pillow only), used by cards.py.

User decisions 2026-09-29: the book is the "Dämmerkodex" with a table of
contents over its chapters (codex.json "chapters"); an element-matrix page
after the user's circle reference, subtly animated; important beings such as
the Ancients get more text over several pages. Pages here:
- title page and contents (ink on parchment, the book's own print);
- elements: a legend card and the animated "circle of forces": the five
  terrestrial elements on a pentagon (each beats the next two, ring and
  star lines), the celestial triangle sun -> moon -> star inside, each also
  beating one terrestrial element (dotted spokes); energy dots travel along
  every arrow, the badges shimmer in turn, the outer ring turns a step;
- an Ancient (every entry of AncientRegistry): profile, the approved
  folk-belief lines (a line not found yet stays in runes) and, where its
  entry file has them, traces and the sealed avatar bond (abilities locked).
Relations and colours come from the game scripts (page_kit).
"""
from __future__ import annotations

import math

from PIL import Image, ImageDraw

import pixelfont
from page_kit import (ALL, BEATS, BORDER, CARD, DIM, ELEMENT_NAMES, ELEMENTS, ICON, INSET, LINE, OUTLINE, PAGE_H,
                      PAGE_W, PANEL, SPEC, STRONG, TEXT, WEAK, backdrop, icon, label, new_page, title, wrap)
from textures import PAL

import codex_data

INK, INK_SOFT, INK_TEAL = PAL["ink"], PAL["ink_soft"], PAL["ink_teal"]
MATRIX_FRAMES = 8
MATRIX_MS = 200
RING_ORDER = ["flame", "frost", "nature", "water", "earth"]   # each beats the next two (ElementMatrix v2)
CELESTIAL = ["sun", "moon", "star"]
OUTER_R, INNER_R = 52, 19
BADGE_R, SMALL_R = 9, 7
DASH = 3
LINE_DIM = 0.42
ANCIENT_BORDER, ANCIENT_BEVEL = (120, 84, 44), (214, 166, 88)
HEADING = 2                # pixel-font scale of headings
TOC_TOP, TOC_PITCH = 40, 17
PORTRAIT = 86              # Ancient portrait height
VALUE_X = 52               # value column on the Ancient profile
EYE_LIFT = 90              # eyes: the force colour lifted


def blank():
    page = Image.new("RGBA", (PAGE_W, PAGE_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(page)
    return page, d


def centred(d, y: int, text: str, colour, scale: int = 1, runes: bool = False, x0: int = CARD[0], x1: int = CARD[2]):
    w = pixelfont.length(text, runes, scale)
    pixelfont.draw(d, ((x0 + x1 - w) // 2, y), text, colour, runes, scale)


def rule(d, y: int, x0: int, x1: int) -> None:
    mid = (x0 + x1) // 2
    d.line((x0, y, mid - 5, y), fill=INK_SOFT)
    d.line((mid + 5, y, x1, y), fill=INK_SOFT)
    for dx, dy in ((0, -2), (2, 0), (0, 2), (-2, 0), (0, 0), (1, -1), (-1, 1), (1, 1), (-1, -1)):
        d.point((mid + dx, y + dy), fill=INK)


def emblem(d, cx: int, cy: int) -> None:
    """A rift crystal in ink with teal cracks, the cover's motif."""
    for k in range(6):
        a = math.radians(k * 60 + 15)
        for r in range(12, 26):
            wob = int(1.5 * math.sin(r * 0.9 + k))
            d.point((cx + int(r * math.cos(a)) + wob, cy + int(r * math.sin(a))), fill=INK_TEAL)
    pts = [(cx, cy - 13), (cx + 8, cy), (cx, cy + 13), (cx - 8, cy)]
    d.polygon(pts, outline=INK)
    d.line((cx, cy - 13, cx, cy + 13), fill=INK_SOFT)
    d.line((cx - 8, cy, cx + 8, cy), fill=INK_SOFT)


def title_page(owner: str, found: int, total: int) -> Image.Image:
    page, d = blank()
    x0, y0, x1, y1 = CARD
    rule(d, y0 + 8, x0 + 6, x1 - 6)
    centred(d, y0 + 20, "Dämmerkodex", INK, HEADING)
    centred(d, y0 + 42, "Wesen · Wissen · Welt", INK_SOFT)
    emblem(d, (x0 + x1) // 2, y0 + 92)
    centred(d, y0 + 132, "Dieses Buch gehört", INK_SOFT)
    centred(d, y0 + 144, owner, INK)
    d.line((x0 + 30, y0 + 154, x1 - 30, y0 + 154), fill=INK_SOFT)
    centred(d, y0 + 166, f"Einträge {found} / {total}", INK_SOFT)
    bx0, bx1 = x0 + 30, x1 - 30
    d.rectangle((bx0, y0 + 178, bx1, y0 + 182), outline=INK)
    if total:
        d.rectangle((bx0 + 1, y0 + 179, bx0 + 1 + (bx1 - bx0 - 2) * found // total, y0 + 181), fill=INK_TEAL)
    rule(d, y1 - 10, x0 + 6, x1 - 6)
    return page


def contents_page(start_page: list) -> Image.Image:
    """Every chapter: tab-coloured mark with the chapter icon, name, dotted leader, page
    (none for a chapter without entries yet)."""
    page, d = blank()
    x0, y0, x1, y1 = CARD
    if y0 + TOC_TOP + len(SPEC["chapters"]) * TOC_PITCH > y1:
        raise ValueError(f"{len(SPEC['chapters'])} chapters do not fit the contents page: reduce TOC_PITCH")
    centred(d, y0 + 8, "Inhalt", INK, HEADING)
    rule(d, y0 + 28, x0 + 6, x1 - 6)
    for i, chapter in enumerate(SPEC["chapters"]):
        y = y0 + TOC_TOP + i * TOC_PITCH
        d.rectangle((x0 + 4, y, x0 + 14, y + 10), fill=tuple(chapter["rgb"]), outline=OUTLINE)
        for j, row in enumerate(chapter["icon"]):
            for k, ch in enumerate(row):
                if ch == "X":
                    d.point((x0 + 6 + k, y + 2 + j), fill=PAL["tab_mark"])
        name = chapter["de"]
        pixelfont.draw(d, (x0 + 19, y + 2), name, INK)
        num = "–" if start_page[i] is None else str(start_page[i])
        nx = x1 - 4 - pixelfont.length(num)
        pixelfont.draw(d, (nx, y + 2), num, INK)
        for x in range(x0 + 21 + pixelfont.length(name), nx - 3, 3):
            d.point((x, y + 8), fill=INK_SOFT)
    return page


def element_legend(own: str) -> Image.Image:
    page, d = new_page()
    x0, _, x1, y1 = CARD
    y = title(d, {"no": 0, "element": own}, "Elemente", number=False)
    label(d, (x0 + INSET + 2, y), "Dein Element", DIM)
    icon(d, x1 - INSET - 60, y + 2, own, True)
    label(d, (x1 - INSET - 50, y), ELEMENT_NAMES[own], TEXT)
    y += LINE + 4
    label(d, (x1 - INSET - 4 - pixelfont.length("Schlägt"), y), "Schlägt", DIM)
    y += LINE
    for k, element in enumerate(ALL):
        ry = y + k * 19
        if k == len(RING_ORDER):
            d.line((x0 + INSET + 2, ry - 3, x1 - INSET - 3, ry - 3), fill=BORDER)
        d.rectangle((x0 + INSET, ry, x1 - INSET - 1, ry + 14), fill=PANEL if element == own else (34, 37, 48))
        icon(d, x0 + INSET + 3, ry + 4, element, True)
        label(d, (x0 + INSET + 14, ry + 2), ELEMENT_NAMES[element], TEXT)
        for j, target in enumerate(BEATS[element]):
            icon(d, x1 - INSET - 30 + 12 * j, ry + 4, target, True)
    factor = lambda v: f"x{v:g}".replace(".", ",")  # noqa: E731
    label(d, (x0 + INSET + 2, y1 - INSET - LINE - 2), f"Stark {factor(STRONG)} · schwach {factor(WEAK)}", DIM)
    return page


def _badge(d, c, r, element, bright: bool) -> None:
    colour = ELEMENTS[element]
    d.ellipse((c[0] - r, c[1] - r, c[0] + r, c[1] + r), fill=OUTLINE,
              outline=tuple(min(255, v + 50) for v in colour) if bright else colour)
    icon(d, c[0] - ICON // 2, c[1] - ICON // 2, element, True)


def _edge(a, b, r_a, r_b):
    """Segment between two badge rims."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy) or 1.0
    return (a[0] + dx / n * (r_a + 2), a[1] + dy / n * (r_a + 2)), (b[0] - dx / n * (r_b + 2), b[1] - dy / n * (r_b + 2))


def element_matrix(frame: int) -> Image.Image:
    page, d = new_page()
    x0, y0, x1, y1 = CARD
    y = title(d, {"no": 0, "element": "star"}, "Kreis der Kräfte", number=False)
    cx, cy = (x0 + x1) // 2, y + (y1 - y) // 2 - 6
    pos = {e: (cx + OUTER_R * math.cos(math.radians(-90 + 72 * i)), cy + OUTER_R * math.sin(math.radians(-90 + 72 * i)))
           for i, e in enumerate(RING_ORDER)}
    pos.update({e: (cx + INNER_R * math.cos(math.radians(-90 + 120 * i)), cy + INNER_R * math.sin(math.radians(-90 + 120 * i)))
                for i, e in enumerate(CELESTIAL)})
    radius = {e: (SMALL_R if e in CELESTIAL else BADGE_R) for e in ALL}
    # outer ring, turning one dash step per frame
    ring_r = OUTER_R + BADGE_R + 5
    for k in range(360):
        if (k // DASH + frame) % 2 == 0:
            a = math.radians(k)
            d.point((round(cx + ring_r * math.cos(a)), round(cy + ring_r * math.sin(a))), fill=BORDER)
    arrows = [(a, b) for a in ALL for b in BEATS[a]]
    for k, (a, b) in enumerate(arrows):
        (sx, sy), (ex, ey) = _edge(pos[a], pos[b], radius[a], radius[b])
        spoke = a in CELESTIAL and b not in CELESTIAL
        dim = tuple(int(v * LINE_DIM) for v in ELEMENTS[a])
        steps = int(math.hypot(ex - sx, ey - sy))
        for s in range(steps + 1):
            if spoke and s % 3:
                continue
            t = s / max(1, steps)
            d.point((round(sx + (ex - sx) * t), round(sy + (ey - sy) * t)), fill=dim)
        # arrow head at the target
        ang = math.atan2(ey - sy, ex - sx)
        for side in (-1, 1):
            hx, hy = ex - 3 * math.cos(ang + side * 0.5), ey - 3 * math.sin(ang + side * 0.5)
            d.line((round(ex), round(ey), round(hx), round(hy)), fill=ELEMENTS[a])
        # an energy dot travelling toward the defeated element
        t = ((frame + 3 * k) % MATRIX_FRAMES + 0.5) / MATRIX_FRAMES
        px, py = round(sx + (ex - sx) * t), round(sy + (ey - sy) * t)
        glow = tuple(min(255, v + 70) for v in ELEMENTS[a])
        d.point((px, py), fill=glow)
        d.point((px + 1, py), fill=ELEMENTS[a])
    for i, e in enumerate(RING_ORDER):
        _badge(d, (round(pos[e][0]), round(pos[e][1])), BADGE_R, e, i == frame % len(RING_ORDER))
    for i, e in enumerate(CELESTIAL):
        _badge(d, (round(pos[e][0]), round(pos[e][1])), SMALL_R, e, i == frame % len(CELESTIAL))
    label(d, (x0 + INSET + 2, y1 - INSET - LINE - 2), "Pfeil: schlägt", DIM)
    return page


def _ancient_frame(d) -> None:
    x0, y0, x1, y1 = CARD
    d.rectangle((x0 + 1, y0 + 1, x1 - 2, y1 - 2), outline=ANCIENT_BORDER)
    d.line((x0 + 2, y0 + 1, x1 - 3, y0 + 1), fill=ANCIENT_BEVEL)
    for cx, cy in ((x0 + 2, y0 + 2), (x1 - 3, y0 + 2), (x0 + 2, y1 - 3), (x1 - 3, y1 - 3)):
        d.rectangle((cx - 1, cy - 1, cx + 1, cy + 1), fill=ANCIENT_BEVEL)


def _colossus(d, box, element: str | None) -> None:
    """The unseen Ancient: a dark colossus against the forest, only its antler crown lit."""
    x0, y0, x1, y1 = box
    cx = (x0 + x1) // 2
    body = (16, 30, 26)
    d.ellipse((cx - 11, y0 + 42, cx + 11, y0 + 64), fill=body)
    d.polygon([(cx - 30, y1), (cx - 18, y0 + 62), (cx + 18, y0 + 62), (cx + 30, y1)], fill=body)
    lit = ELEMENTS[element] if element else BORDER
    for side in (-1, 1):
        x, y = cx + side * 6, y0 + 44
        for step in range(22):
            x += side * (1 if step % 3 else 0)
            y -= 1
            d.point((x, y), fill=lit)
            if step in (6, 12, 17):
                for k in range(1, 6):
                    d.point((x + side * k, y - k // 2), fill=lit)
    for dx in (-4, 3) if element else ():   # eyes only on a discovered Ancient
        d.point((cx + dx, y0 + 52), fill=tuple(min(255, c + EYE_LIFT) for c in lit))


def ancient_view(entry: dict, found: dict) -> dict:
    t = codex_data.text
    return {"id": entry["id"], "no": entry["order"], "element": entry["element"], "name": t(entry["name"]),
            "epithet": t(entry.get("epithet", "")), "unknown": not found.get("discovered", False),
            "traces": f"{found.get('traces', 0)} von {found.get('traces_total', '?')}",
            "seen": found.get("seen", 0), "resonance": found.get("resonance", 0.0),
            "fragments": [f.capitalize() for f in entry.get("fragments", [])]}


def ancient_profile(view: dict) -> Image.Image:
    page, d = new_page()
    _ancient_frame(d)
    x0, _, x1, y1 = CARD
    unknown = view["unknown"]
    y = title(d, view, view["name"], runes=unknown)
    label(d, (x0 + INSET + 2, y), "???" if unknown else view["epithet"], DIM)
    y += LINE + 2
    pbox = (x0 + INSET, y, x1 - INSET, y + PORTRAIT)
    d.rectangle((pbox[0] - 1, pbox[1] - 1, pbox[2], pbox[3]), fill=OUTLINE)
    backdrop(d, pbox, "unknown" if unknown else view["element"], view["id"])
    _colossus(d, pbox, None if unknown else view["element"])
    y = pbox[3] + 5
    rows = [("Kraft", "???" if unknown else ELEMENT_NAMES[view["element"]]), ("Gesehen", str(view["seen"] or "Nie")),
            ("Spuren", view["traces"]), ("Fragment", ", ".join(view["fragments"]) or "-")]
    for name, value in rows[:len(rows) if not unknown else 3]:
        label(d, (x0 + INSET + 2, y), name, DIM)
        label(d, (x0 + INSET + VALUE_X, y), value, TEXT)
        y += LINE
    label(d, (x0 + INSET + 2, y + 2), "Resonanz", DIM)
    bx0, bx1 = x0 + INSET + VALUE_X, x1 - INSET - 4
    d.rectangle((bx0, y + 5, bx1, y + 9), fill=OUTLINE)
    fill = round((bx1 - bx0 - 2) * min(1.0, view["resonance"]))
    if not unknown and fill:
        d.rectangle((bx0 + 1, y + 6, bx0 + fill, y + 8), fill=ELEMENTS[view["element"]])
    label(d, (x0 + INSET + 2, y1 - INSET - LINE - 2), "Uralter", DIM)
    return page


def ancient_text(view: dict, heading: str, blocks: list) -> Image.Image:
    """Long text page: blocks of (text, found); lines not found yet stay in runes."""
    page, d = new_page()
    _ancient_frame(d)
    x0, _, x1, y1 = CARD
    y = title(d, view, heading)
    width = x1 - x0 - 2 * INSET - 10
    for text, found in blocks:
        lines = wrap(text, width, runes=not found)
        box = (x0 + INSET, y + 1, x1 - INSET - 1, y + 5 + LINE * len(lines))
        if box[3] > y1 - INSET - LINE - 4:
            raise ValueError(f"{view['id']} {heading}: text does not fit the page, shorten it or add a page")
        d.rectangle(box, fill=PANEL)
        d.line((box[0], box[1], box[0], box[3]), fill=ELEMENTS[view["element"]] if found else BORDER)
        for k, line in enumerate(lines):
            label(d, (x0 + INSET + 5, box[1] + 2 + LINE * k), line, TEXT if found else DIM, runes=not found)
        y = box[3] + 5
    return page


def ancient_pages(entry: dict, found: dict, _player: dict) -> list[list[Image.Image]]:
    """Discovered: profile, folk belief (unfound lines in runes), and when the entry has them
    its traces and the avatar bond; undiscovered: profile in runes and a hint."""
    t = codex_data.text
    view = ancient_view(entry, found)
    if view["unknown"]:
        hint = SPEC["ancient_hint"].format(element=ELEMENT_NAMES[entry["element"]])
        return [[ancient_profile(view)], [ancient_text(view, "Hinweis", [(hint, True)])]]
    seen = found.get("lines_found", 0)
    lines = [(t(line), k < seen) for k, line in enumerate(entry.get("belief", []))]
    missing = len(lines) - seen
    pages = [[ancient_profile(view)],
             [ancient_text(view, "Volksglaube", lines + ([(f"Noch {missing} Zeile(n) zu finden.", True)] if missing > 0 else []))]]
    for key, heading, count in (("traces_text", "Spuren", "traces"), ("bond", "Avatar-Bund", "bond_open")):
        if entry.get(key):
            pages.append([ancient_text(view, heading, [(t(x), k < found.get(count, 0)) for k, x in enumerate(entry[key])])])
    return pages


def element_pages(_entry: dict, _found: dict, player: dict) -> list[list[Image.Image]]:
    """The elements chapter: legend (the player's element marked) and the animated circle."""
    return [[element_legend(player.get("element", "flame"))], [element_matrix(f) for f in range(MATRIX_FRAMES)]]
