"""Static mockups of the energy tree inside the Dämmerkodex (user 2026-10-01: mockups first).

    python3 tools/blender_pixel/ui/dusk_codex/build.py --clips static_open   # once: the open book
    python3 tools/blender_pixel/ui/energy_tree/mockups.py

Overview spreads (the root wheel) in three looks and one branch spread in
two looks, each drawn as codex pages (page kit, pixel font) and mapped into
the open book through its UV map and tone table, the way the game will draw
pages. Output (git-ignored): build/energy_tree/mockups/. Content is example
content (tree.json).
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import tree_draw as td
import tree_model as tm
from tree_model import TREE

import cards  # noqa: E402  (the dusk_codex kit: tree_model puts it on the path)
import codex_data  # noqa: E402
from codex_data import text  # noqa: E402
import codex_pages  # noqa: E402
import pixelfont  # noqa: E402
from codes import SLOT_BITS  # noqa: E402
from codex_pages import CELESTIAL  # noqa: E402
from page_kit import (ALL, BORDER, CARD, DIM, ELEMENTS, INSET, LABEL_W, LINE, PAGE_H, PAGE_W, PANEL, REPO, TEXT,  # noqa: E402
                      icon, label, new_page, title, wrap)
from texkit import PAL, noise  # noqa: E402

BOOK_FRAME = REPO / "build/codex/frames/static_open"
OUT = REPO / "build/energy_tree/mockups"
ELEMENT = codex_data.progress()["_player"]["element"]
BOOK_ZOOM, FLAT_ZOOM = 3, 4
ROW_FILL = (34, 37, 48)
HEADING_Y, RULE_Y = 10, 30
HEADING_CLEAR = 8          # heading band inset from the card edges (keeps the corner ornaments)
BRANCH_ROW = 17            # branch list pitch on the overview
LEGEND_COLUMN = 72
# Wheel on one page and across the spread (radii in px).
PAGE_WHEEL = {"ring": 12, "radii": [23, 35, 47], "glyph": 57, "ancients": 66, "node": 2}
SPREAD_WHEEL = {"ring": 14, "radii": [31, 48, 65], "glyph": 79, "ancients": 93, "node": 3}
SPREAD_ROTATION = 30       # no branch axis on the spine
RIFT_R, RIFT_JAG, RIFT_POINTS = 93, 4, 90
RIFT_RIM = [(3, "ink_soft"), (2, "ink"), (1, "leather_burn")]
# Branch page: the sector unrolled, the core at the bottom.
BRANCH_BASE_Y, BRANCH_PITCH, BRANCH_X_PER_DEG = 198, 40, 2
BRANCH_CORE_RING = 10      # the core's ring at the foot of a branch page
STUB_HALF = 4
ELEMENT_PITCH = 13         # the imprint strip on the detail page
RIFT_LABEL = 9             # branch names this far outside the rift
RIFT_SIDE = 20             # a branch axis this close to the horizontal gets its name beside the rift
INFO_DROP = 10             # core and points lines below the side names
TABS_LEFT = 6              # tabs shown on the left block (the tree's place in the book is an open question)
SHEET_PAD, SHEET_HEAD, SHEET_FONT = 30, 50, 30
SHEET_BG, SHEET_TEXT = (13, 16, 32, 255), (225, 198, 130)
ROMAN = ["I", "II", "III", "IV", "V", "VI"]


def ui(key: str, **fields) -> str:
    return text(TREE["strings"][key]).format(**fields)


def colours(look: str) -> dict:
    ramp = td.ramp(ELEMENT)
    if look == "ink":
        return {"text": PAL["ink"], "dim": PAL["ink_soft"], "panel": None, "accent": ramp[td.SHADOW]}
    return {"text": TEXT, "dim": DIM, "panel": PANEL, "accent": ramp[td.BASE]}


def page(look: str, heading: str):
    """A page in the look with its heading; returns image, draw and the first free row."""
    if look == "ink":
        img, d = codex_pages.blank()
        # plain paper under the heading: the page's corner marks sit in this band
        d.rectangle((CARD[0] + HEADING_CLEAR, HEADING_Y - 2, CARD[2] - HEADING_CLEAR, HEADING_Y + 16), fill=PAL["paper"])
        codex_pages.centred(d, HEADING_Y, heading, PAL["ink"], codex_pages.HEADING)
        codex_pages.rule(d, RULE_Y, CARD[0] + 6, CARD[2] - 6)
        return img, d, RULE_Y + 6
    img, d = new_page()
    return img, d, title(d, {"element": ELEMENT}, heading, number=False)


def spent() -> int:
    return sum(tm.PROGRESS["taken"].values())


# ---- overview ----------------------------------------------------------------------------------

def core_rank() -> str:
    return ui("CORE_RANK", element=codex_data.element_name(ELEMENT), rank=ROMAN[tm.PROGRESS["core_rank"] - 1])


def overview_wheel(look: str) -> Image.Image:
    img, _, top = page(look, text(TREE["title"]))
    cy = (top + CARD[3] - INSET) // 2
    td.wheel(img, (PAGE_W // 2, cy), PAGE_WHEEL, td.style(look, ELEMENT))
    return img


def overview_info(look: str) -> Image.Image:
    img, d, y = page(look, ui("CORE_PAGE"))
    c = colours(look)
    x0, x1 = CARD[0] + INSET + 2, CARD[2] - INSET - 3
    lenses = [b for b in tm.lens_branches() if b is not None]
    for key, value in (("CORE", core_rank()), ("POINTS", ui("POINTS_FREE", free=tm.PROGRESS["free_points"])),
                       ("SPENT", str(spent())), ("RING", ui("LENSES", count=len(lenses)))):
        label(d, (x0, y), ui(key), c["dim"])
        label(d, (x0 + LABEL_W, y), value, c["text"])
        y += LINE
    y += 5
    for bi, branch in enumerate(tm.BRANCHES):
        mine = [n for n in tm.NODES.values() if n.get("branch") == bi]
        if c["panel"]:
            d.rectangle((CARD[0] + INSET, y, CARD[2] - INSET - 1, y + 14), fill=PANEL if bi in lenses else ROW_FILL)
        td.stamp(d, x0 + 1, y + 4, branch["icon"], {"X": c["accent"] if bi in lenses else c["dim"]})
        label(d, (x0 + 12, y + 2), text(branch), c["text"])
        px = x0 + 68
        for n in mine:
            d.rectangle((px, y + 6, px + 2, y + 8), fill=c["accent"] if tm.rank(n["id"]) else BORDER if c["panel"] else c["dim"])
            px += 5
        num = ui("PAGE", page=tm.PROGRESS["first_page"] + 2 * bi)
        label(d, (x1 - pixelfont.length(num), y + 2), num, c["dim"])
        y += BRANCH_ROW
    y += 4
    s = td.style(look, ELEMENT)
    for k, kind in enumerate(("node", "keystone", "seam", "seal")):
        lx, ly = x0 + (k // 2) * LEGEND_COLUMN, y + (k % 2) * LINE
        if kind == "seal":
            d.ellipse((lx + 1, ly + 2, lx + 7, ly + 8), fill=s["socket"], outline=s["bronze_dark"])
        else:
            td.pip(d, (lx + 4, ly + 5), kind, tm.DORMANT, s, PAGE_WHEEL["node"])
        label(d, (lx + 13, ly), ui(f"LEGEND_{kind}"), c["dim"])
    return img


def overview_rift() -> tuple[Image.Image, Image.Image]:
    """The wheel across the spread: a dark rift torn into the parchment, the core on the spine."""
    spread = Image.new("RGBA", (2 * PAGE_W, PAGE_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(spread)
    centre = (PAGE_W, PAGE_H // 2)
    jag = [(noise(k, 0, "rift") - 0.5) * RIFT_JAG for k in range(RIFT_POINTS)]

    def outline(grow: int) -> list:
        return [tm.polar(centre, RIFT_R + grow + jag[k], k * 360 / RIFT_POINTS) for k in range(RIFT_POINTS)]

    for k in range(0, RIFT_POINTS, 5):   # short cracks running out into the paper
        a = k * 360 / RIFT_POINTS + noise(k, 1, "rift") * 12
        reach = 6 + int(noise(k, 2, "rift") * 10)
        td.crack(d, tm.polar(centre, RIFT_R, a), tm.polar(centre, RIFT_R + reach, a + 3), f"rift{k}", PAL["ink_teal"])
    for grow, name in RIFT_RIM:
        d.polygon(outline(grow), fill=PAL[name])
    d.polygon(outline(0), fill=td.RIFT_BG)
    s = td.style("rift", ELEMENT)
    td.wheel(spread, centre, SPREAD_WHEEL, s, SPREAD_ROTATION)
    ink, soft = PAL["ink"], PAL["ink_soft"]
    for bi, branch in enumerate(tm.BRANCHES):
        angle = SPREAD_ROTATION + bi * tm.SECTOR
        x, y = tm.polar(centre, RIFT_R + RIFT_LABEL, angle)
        name = text(branch)
        right, low, side = x > centre[0], y > centre[1], abs(y - centre[1]) < RIFT_SIDE
        tx = x + 2 if right else x - 2 - pixelfont.length(name)
        ty = y - 3 if side else (y + 1 if low else y - 9)
        pixelfont.draw(d, (tx, ty), name, ink)
    pixelfont.draw(d, (CARD[0] + 4, PAGE_H // 2 + INFO_DROP), core_rank(), soft)
    free = ui("POINTS_FREE", free=tm.PROGRESS["free_points"])
    pixelfont.draw(d, (2 * PAGE_W - CARD[0] - 4 - pixelfont.length(free), PAGE_H // 2 + INFO_DROP), free, soft)
    return spread.crop((0, 0, PAGE_W, PAGE_H)), spread.crop((PAGE_W, 0, 2 * PAGE_W, PAGE_H))


# ---- branch spread -----------------------------------------------------------------------------

def branch_tiers(look: str, bi: int) -> Image.Image:
    """Left page of a branch: its sector unrolled, tiers growing up from the core."""
    branch = tm.BRANCHES[bi]
    img, d, top = page(look, text(branch))
    s, c = td.style(look, ELEMENT), colours(look)
    cx = PAGE_W // 2
    nodes = tm.NODES

    def at(node: dict) -> tuple[int, int]:
        local = node["angle"] - bi * tm.SECTOR
        local = (local + 180) % 360 - 180
        return cx + round(local * BRANCH_X_PER_DEG), BRANCH_BASE_Y - round(node["ring"] * BRANCH_PITCH)

    mine = [n for n in nodes.values() if n.get("branch") == bi or bi in n.get("branches", ())]
    ids = {n["id"] for n in mine}
    core = (cx, BRANCH_BASE_Y)
    for ring in range(1, TREE["rings"] + 1):
        y = BRANCH_BASE_Y - ring * BRANCH_PITCH
        td.dotted(d, (CARD[0] + INSET + 12, y), (CARD[2] - INSET - 3, y), s["guide"])
        pixelfont.draw(d, (CARD[0] + INSET + 1, y - 3), ROMAN[ring - 1], c["dim"])
    sealed = BRANCH_BASE_Y - (TREE["rings"] + 1) * BRANCH_PITCH
    pixelfont.draw(d, (CARD[0] + INSET + 1, sealed - 3), ROMAN[TREE["rings"]], c["dim"])
    for n in mine:   # the next ring, still sealed: stubs above the outer nodes
        if n["ring"] == TREE["rings"]:
            x = at(n)[0]
            td.dotted(d, (x, at(n)[1]), (x, sealed), s["lead"])
            d.rectangle((x - STUB_HALF, sealed - STUB_HALF, x + STUB_HALF, sealed + STUB_HALF), fill=s["fill"], outline=s["lead"])
            pixelfont.draw(d, (x - 2, sealed - 3), "?", s["lead"])
    for n in mine:
        for parent in n["from"]:
            if parent != tm.CORE and parent not in ids:
                continue
            a = core if parent == tm.CORE else at(nodes[parent])
            if tm.grown(n, parent):
                td.crack(d, a, at(n), n["id"], s["glow"] if look != "ink" else ELEMENTS[ELEMENT], rim=s["rim"])
            else:
                td.dotted(d, a, at(n), td.lead_colour(n, parent, s))
    td.ring_and_core(d, core, {"ring": BRANCH_CORE_RING}, s, -bi * tm.SECTOR)
    for n in mine:
        # a seam wears the mark of the branch it joins this one with
        joined = tm.BRANCHES[next(b for b in n["branches"] if b != bi)]["icon"] if n["kind"] == "seam" else None
        td.tile(img, at(n), n, s, selected=n["id"] == tm.PROGRESS["selected"], glyph=joined)
    return img


def branch_detail(look: str, nid: str) -> Image.Image:
    """Right page of a branch: the selected node (the example node: a branch node with base and imprint texts)."""
    node = tm.NODES[nid]
    branch = tm.BRANCHES[node["branch"]]
    img, d, y = page(look, text(node["name"]))
    s, c = td.style(look, ELEMENT), colours(look)
    x0, x1 = CARD[0] + INSET + 2, CARD[2] - INSET - 3
    half = td.TILE + (td.KEYSTONE_GROW if node["kind"] == "keystone" else 0)
    big = Image.new("RGBA", (2 * half + 1,) * 2, (0, 0, 0, 0))
    td.tile(big, (big.width // 2, big.height // 2), node, s, pips=False)
    big = big.resize((big.width * 2, big.height * 2), Image.NEAREST)
    img.alpha_composite(big, (x0, y + 2))
    tx = x0 + big.width + 6
    rank = ui("RANK", rank=tm.rank(nid), ranks=node["ranks"])
    label(d, (tx, y + 4), ui(f"LEGEND_{node['kind']}"), c["accent"])
    label(d, (tx, y + 4 + LINE), ui("RING_OF", ring=ROMAN[node["ring"] - 1], branch=text(branch)), c["dim"])
    label(d, (tx, y + 4 + 2 * LINE), rank, c["text"])
    td.rank_pips(d, (tx + pixelfont.length(rank) + 4 + 3 * td.PIP_W, y + 4 + 2 * LINE + 5), node, s)
    label(d, (tx, y + 4 + 3 * LINE), ui("COST"), c["dim"])
    y += big.height + 6
    width = x1 - x0 - 6
    for head, body, accent in ((ui("BASE"), text(node["base"]), False),
                               (ui("IMPRINT", element=codex_data.element_name(ELEMENT)), text(node["imprint"][ELEMENT]), True)):
        lines = wrap(body, width)
        if accent:
            icon(d, x0, y + 2, ELEMENT, True)
        label(d, (x0 + (10 if accent else 0), y), head, c["accent"] if accent else c["dim"])
        y += LINE + 1
        box = (CARD[0] + INSET, y, CARD[2] - INSET - 1, y + 4 + LINE * len(lines))
        if c["panel"]:
            d.rectangle(box, fill=c["panel"])
        if accent:
            d.rectangle((box[0], box[1], box[0] + 1, box[3]), fill=c["accent"])
        for k, line in enumerate(lines):
            label(d, (x0 + 3, y + 2 + LINE * k), line, c["text"])
        y = box[3] + 4
    y += 2
    for k, element in enumerate(ALL):
        ex = x0 + 2 + k * ELEMENT_PITCH
        if element == ELEMENT:
            d.rectangle((ex - 3, y - 2, ex + 9, y + 9), outline=c["accent"])
        if element not in CELESTIAL:
            td.element_icon(d, (ex + 3, y + 3), element, td.ramp(element)[td.BASE if element == ELEMENT else td.SHADOW],
                            ELEMENTS[element])
        else:
            pixelfont.draw(d, (ex + 1, y), "?", c["dim"])
    y += 13
    if node["branch"] in tm.lens_branches():
        label(d, (x0, y), ui("LENS_ON"), c["accent"])
        y += LINE
    parents = ", ".join(ui("CORE") if p == tm.CORE else text(tm.NODES[p]["name"]) for p in node["from"])
    label(d, (x0, y), ui("GROWS_FROM", parents=parents), c["dim"])
    return img


# ---- book --------------------------------------------------------------------------------------

def on_book(left: Image.Image, right: Image.Image) -> Image.Image:
    """The spread in the open book: every page pixel takes its texel through the frame's UV map and
    tone (review.py composite()); chapter tabs show on one side each, TABS_LEFT of them on the left."""
    if json.loads((BOOK_FRAME / "clip.json").read_text())["slot_roles"] != {"0": "left", "1": "right"}:
        raise SystemExit("static_open no longer maps slot 0 / 1 to the left / right page")
    frame = Image.open(BOOK_FRAME / "frame_000.png").convert("RGBA")
    uv = Image.open(BOOK_FRAME / "uv_000.png").convert("RGBA")
    tabs = Image.open(BOOK_FRAME / "tabs_000.png").convert("RGBA").load()
    chapters = len(codex_data.SPEC["chapters"])
    shade = cards.shade_table([left, right])
    out, upx, pages = frame.load(), uv.load(), (left.load(), right.load())
    for y in range(frame.height):
        for x in range(frame.width):
            tab = tabs[x, y][0] - 1   # right block 0..N-1, left block N..2N-1
            shown = tab - chapters < TABS_LEFT if tab >= chapters else tab >= TABS_LEFT
            if tab >= 0 and not shown:
                out[x, y] = (0, 0, 0, 0)
            u, v, code, alpha = upx[x, y]
            if not alpha:
                continue
            r, g, b, a = pages[code & ((1 << SLOT_BITS) - 1)][u, v]
            if a >= 128:
                out[x, y] = tuple(shade["%d,%d,%d" % (r, g, b)][(code >> SLOT_BITS) - 1]) + (255,)
    return frame.crop(frame.getbbox())


def flat(left: Image.Image, right: Image.Image) -> Image.Image:
    sheet = Image.new("RGBA", (2 * PAGE_W, PAGE_H), PAL["paper"] + (255,))
    sheet.alpha_composite(left, (0, 0))
    sheet.alpha_composite(right, (PAGE_W, 0))
    return sheet


def zoomed(img: Image.Image, factor: int) -> Image.Image:
    return img.resize((img.width * factor, img.height * factor), Image.NEAREST)


def sheet(items: list[tuple[str, Image.Image]], path: Path) -> None:
    """Mockups side by side with their captions."""
    font = ImageFont.truetype(str(REPO / "game/art/fonts/PixelifySans.ttf"), SHEET_FONT)
    pad, head = SHEET_PAD, SHEET_HEAD
    w = sum(i.width for _, i in items) + pad * (len(items) + 1)
    out = Image.new("RGBA", (w, max(i.height for _, i in items) + head + 2 * pad), SHEET_BG)
    d = ImageDraw.Draw(out)
    x = pad
    for caption, img in items:
        d.text((x, pad // 2), caption, font=font, fill=SHEET_TEXT)
        out.alpha_composite(img, (x, head + pad))
        x += img.width + pad
    out.save(path)


def main() -> None:
    if not (BOOK_FRAME / "uv_000.png").exists():
        raise SystemExit("open book missing: run tools/blender_pixel/ui/dusk_codex/build.py --clips static_open first")
    OUT.mkdir(parents=True, exist_ok=True)
    selected = tm.PROGRESS["selected"]
    bi = tm.NODES[selected]["branch"]
    mockups = {
        "overview": [("A Karte", (overview_wheel("card"), overview_info("card"))),
                     ("B Riss", overview_rift()),
                     ("C Tinte", (overview_wheel("ink"), overview_info("ink")))],
        "branch": [("1 Karte", (branch_tiers("card", bi), branch_detail("card", selected))),
                   ("2 Pergament", (branch_tiers("ink", bi), branch_detail("ink", selected)))],
    }
    for group, variants in mockups.items():
        books = []
        for caption, (left, right) in variants:
            name = f"{group}_{caption.split()[0]}"
            book = zoomed(on_book(left, right), BOOK_ZOOM)
            book.save(OUT / f"{name}_book.png")
            zoomed(flat(left, right), FLAT_ZOOM).save(OUT / f"{name}_flat.png")
            books.append((caption, book))
        sheet(books, OUT / f"sheet_{group}.png")
    print(f"mockups -> {OUT}")


if __name__ == "__main__":
    main()
