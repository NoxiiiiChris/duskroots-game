"""Drawing kit of the energy tree mockups (Pillow only), on the Dämmerkodex page kit.

Root wheel (core, rotating ring, rings of nodes, seams, the Ancients' sealed
sockets), roots as cracks (grown) or dotted leads (not grown yet), and the
large icon tiles of a branch page. Looks: "card" (the navy card of the
beings), "rift" (a dark rift torn into the parchment) and "ink" (ink on
parchment); grown roots take the player's element colour through its C+ ramp.
"""
from __future__ import annotations

import math
import sys

from PIL import Image, ImageDraw

import tree_model as tm
from tree_model import DORMANT, OPEN, TAKEN

sys.path.insert(0, str(tm.HERE.parents[1] / "props"))
import world_props  # noqa: E402
from codex_pages import CELESTIAL  # noqa: E402
from page_kit import ALL, BEVEL, BORDER, DIM, ELEMENTS, ICON, ICONS, INNER, OUTLINE, TEXT, TRACK, icon  # noqa: E402
from texkit import PAL, noise  # noqa: E402

RIFT_BG = (16, 19, 32)
DOT_STEP = 3               # dotted leads and guides: one pixel every DOT_STEP
CRACK_WANDER = 2.0         # largest sideways step of a crack's middle (px)
SOCKET_R = 5               # the Ancients' sockets on the wheel
LENS_R = 2
TILE = 10                  # half size of a node tile on a branch page (21 px)
KEYSTONE_GROW = 2
SEAM_HALF = 13
ICON_BIG = 13
PIP_W, PIP_H, PIP_GAP = 3, 2, 1
ANCIENT_START = 22.5       # eight sockets, none on the spine's vertical
CORE_RIM = 2               # roots leave the core this far outside the ring
WEDGE_LIFT, GUIDE_LIFT = 9, 16   # lens sector and guide dots: lifted from the background
LEAD = (78, 82, 98)        # a lead no root can take yet (dark looks)
ICON_OFF = {"X": (84, 88, 100), "o": (112, 116, 128), "d": BORDER}   # icon of a dormant node
SELECT_GAP, SELECT_ARM = 3, 4    # selection brackets round a tile
DEEP, SHADOW, BASE, LIGHT = 1, 2, 3, 4   # tones of a C+ ramp (world_props.ramp)


def ramp(element: str) -> list:
    return world_props.ramp(ELEMENTS[element])


def style(look: str, element: str) -> dict:
    _, deep, shadow, base, light = ramp(element)
    s = {"element": element, "rim": deep, "bronze": PAL["bronze"], "bronze_dark": PAL["bronze_dark"],
         "bronze_light": PAL["bronze_light"]}
    if look == "ink":
        return {**s, "wedge": PAL["paper_aged"], "guide": PAL["ink_soft"], "lead": PAL["ink_soft"],
                "node": PAL["ink"], "fill": PAL["paper"], "open": shadow, "grown": shadow, "glow": base,
                "glyph": PAL["ink"], "socket": PAL["paper_edge"], "sealed": PAL["ink_soft"]}
    bg = INNER if look == "card" else RIFT_BG
    return {**s, "wedge": tuple(c + WEDGE_LIFT for c in bg), "guide": tuple(c + GUIDE_LIFT for c in bg), "lead": LEAD,
            "node": BEVEL, "fill": OUTLINE, "open": shadow, "grown": base, "glow": light, "glyph": DIM,
            "socket": OUTLINE, "sealed": BORDER}


def stamp(d, x: int, y: int, pattern: list[str], colours: dict) -> None:
    for j, row in enumerate(pattern):
        for i, ch in enumerate(row):
            if ch in colours:
                d.point((x + i, y + j), fill=colours[ch])


def dotted(d, a: tuple, b: tuple, colour) -> None:
    n = max(1, int(math.dist(a, b) // DOT_STEP))
    for k in range(n + 1):
        d.point((round(a[0] + (b[0] - a[0]) * k / n), round(a[1] + (b[1] - a[1]) * k / n)), fill=colour)


def crack(d, a: tuple, b: tuple, salt: str, colour, rim=None) -> None:
    """A grown root: a line whose middle wanders sideways; a rim makes it three pixels wide."""
    length = math.dist(a, b) or 1
    step = (noise(a[0] + b[0], a[1] + b[1], salt) - 0.5) * 2 * min(CRACK_WANDER, length / 8)
    mid = (round((a[0] + b[0]) / 2 - (b[1] - a[1]) / length * step), round((a[1] + b[1]) / 2 + (b[0] - a[0]) / length * step))
    pts = [a, mid, b]
    if rim:
        d.line(pts, fill=rim, width=3)
    d.line(pts, fill=colour, width=1)


def pip(d, c: tuple, kind: str, state: str, s: dict, half: int) -> None:
    """A node on the wheel: square, keystone (larger, cut corners) or seam (diamond)."""
    edge = {TAKEN: s["grown"], OPEN: s["open"], DORMANT: s["node"]}[state]
    fill = s["grown"] if state == TAKEN else s["fill"]
    x, y = c
    if kind == "seam":
        h = half + 1
        d.polygon([(x, y - h), (x + h, y), (x, y + h), (x - h, y)], fill=fill, outline=edge)
    elif kind == "keystone":
        h, cut = half + 1, 1
        d.polygon([(x - h + cut, y - h), (x + h - cut, y - h), (x + h, y - h + cut), (x + h, y + h - cut),
                   (x + h - cut, y + h), (x - h + cut, y + h), (x - h, y + h - cut), (x - h, y - h + cut)],
                  fill=fill, outline=edge)
    else:
        d.rectangle((x - half, y - half, x + half, y + half), fill=fill, outline=edge)
    if state != DORMANT:
        d.point(c, fill=s["glow"] if state == TAKEN else s["open"])


def element_icon(d, c: tuple, element: str, colour, light) -> None:
    stamp(d, c[0] - ICON // 2, c[1] - ICON // 2, ICONS[element], {"X": colour, "o": light})


def wheel(img: Image.Image, centre: tuple, geo: dict, s: dict, rotation: float = 0.0) -> None:
    """The whole tree as a root wheel. geo: ring, radii (one per ring), glyph, ancients (radii), node (half size)."""
    d = ImageDraw.Draw(img)
    nodes, radii = tm.NODES, geo["radii"]

    def at(node: dict) -> tuple[int, int]:
        return tm.polar(centre, tm.ring_radius(radii, node["ring"]), rotation + node["angle"])

    def start(node: dict, parent: str) -> tuple[int, int]:
        if parent == tm.CORE:
            return tm.polar(centre, geo["ring"] + CORE_RIM, rotation + node["branch"] * tm.SECTOR)
        return at(nodes[parent])

    lit = {b for b in tm.lens_branches() if b is not None}
    reach = geo["glyph"] + ICON // 2 + 2
    for bi in lit:   # the sectors the ring's lenses point at
        mid = rotation + bi * tm.SECTOR - 90
        box = (centre[0] - reach, centre[1] - reach, centre[0] + reach, centre[1] + reach)
        d.pieslice(box, mid - tm.SECTOR / 2, mid + tm.SECTOR / 2, fill=s["wedge"])
        d.arc(box, mid - tm.SECTOR / 2, mid + tm.SECTOR / 2, fill=s["open"])
    for r in radii:
        dots = int(2 * math.pi * r / DOT_STEP)
        for k in range(dots):
            d.point(tm.polar(centre, r, k * 360 / dots), fill=s["guide"])
    for bi in range(len(tm.BRANCHES)):
        border = rotation + (bi + 0.5) * tm.SECTOR
        dotted(d, tm.polar(centre, geo["ring"] + 2 * CORE_RIM, border), tm.polar(centre, reach, border), s["guide"])
    edges = [(node, parent) for node in nodes.values() for parent in node["from"]]
    for node, parent in edges:   # leads first, grown roots over them
        if not tm.grown(node, parent):
            dotted(d, start(node, parent), at(node), lead_colour(node, parent, s))
    for node, parent in edges:
        if tm.grown(node, parent):
            crack(d, start(node, parent), at(node), node["id"], s["grown"])
    for node in nodes.values():
        pip(d, at(node), node["kind"], tm.state(node), s, geo["node"])
    for bi, branch in enumerate(tm.BRANCHES):
        gx, gy = tm.polar(centre, geo["glyph"], rotation + bi * tm.SECTOR)
        stamp(d, gx - ICON // 2, gy - ICON // 2, branch["icon"], {"X": s["grown"] if bi in lit else s["glyph"]})
    ring_and_core(d, centre, geo, s, rotation)
    ancients(d, centre, geo["ancients"], s, rotation)


def lead_colour(node: dict, parent: str, s: dict):
    """A lead the next point can follow shows in the element's colour."""
    return s["open"] if tm.state(node) == OPEN and tm.rank(parent) else s["lead"]


def ring_and_core(d, centre: tuple, geo: dict, s: dict, rotation: float) -> None:
    cx, cy = centre
    r = geo["ring"]
    d.ellipse((cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1), fill=s["bronze_dark"])
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=s["bronze"])
    d.ellipse((cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2), fill=s["bronze_dark"])
    d.ellipse((cx - r + 3, cy - r + 3, cx + r - 3, cy + r - 3), fill=OUTLINE, outline=s["rim"])
    turn = tm.PROGRESS["ring_turn"]
    for k in range(len(tm.BRANCHES)):   # notches between the lens seats
        d.point(tm.polar(centre, r - 1, rotation + (k + turn + 0.5) * tm.SECTOR), fill=s["bronze_dark"])
    for lens, branch in zip(tm.TREE["ring_lenses"], tm.lens_branches()):
        seat = tm.TREE["ring_lens_gap"] if lens is None else lens
        x, y = tm.polar(centre, r + 1, rotation + (seat + turn) * tm.SECTOR)
        d.ellipse((x - LENS_R, y - LENS_R, x + LENS_R, y + LENS_R), fill=OUTLINE if branch is None else s["glow"],
                  outline=s["bronze_dark"] if branch is None else s["bronze_light"])
    icon(d, cx - ICON // 2, cy - ICON // 2, s["element"], True)


def ancients(d, centre: tuple, r: float, s: dict, rotation: float) -> None:
    """Eight sealed resonance sockets; an open bond shows its force, celestial ones stay unknown."""
    open_bonds = tm.PROGRESS["bonds_open"]
    for k, element in enumerate(ALL):
        x, y = tm.polar(centre, r, ANCIENT_START + k * 360 / len(ALL))
        bond = element in open_bonds
        shadow = ramp(element)[SHADOW]
        d.ellipse((x - SOCKET_R, y - SOCKET_R, x + SOCKET_R, y + SOCKET_R), fill=s["socket"],
                  outline=shadow if bond else s["bronze_dark"])
        if element not in CELESTIAL or bond:
            element_icon(d, (x, y), element, shadow if bond else s["sealed"], ELEMENTS[element] if bond else s["sealed"])
        else:
            d.point((x, y), fill=s["sealed"])


def icon_colours(state: str, s: dict) -> dict:
    if state == TAKEN:
        return {"X": ELEMENTS[s["element"]], "o": ramp(s["element"])[LIGHT], "d": s["open"]}
    if state == OPEN:
        return {"X": s["open"], "o": ELEMENTS[s["element"]], "d": s["rim"]}
    return ICON_OFF


def tile(img: Image.Image, c: tuple, node: dict, s: dict, selected: bool = False, pips: bool = True,
         glyph: list[str] | None = None) -> None:
    """A node on a branch page: framed icon, rank pips below; keystones wear bronze corners, seams are
    diamonds (glyph: the 7x7 mark of the branch a seam joins, in place of its icon)."""
    d = ImageDraw.Draw(img)
    x, y = c
    state = tm.state(node)
    element = ELEMENTS[s["element"]]
    frame = {TAKEN: element, OPEN: s["open"], DORMANT: BORDER}[state]
    bevel = {TAKEN: ramp(s["element"])[LIGHT], OPEN: element, DORMANT: BEVEL}[state]
    half = TILE
    if node["kind"] == "seam":
        half = SEAM_HALF
        for h, colour in ((half, OUTLINE), (half - 1, frame), (half - 3, TRACK)):
            d.polygon([(x, y - h), (x + h, y), (x, y + h), (x - h, y)], fill=colour)
        d.line((x - half + 2, y - 1, x - 1, y - half + 2), fill=bevel)
    else:
        if node["kind"] == "keystone":
            half = TILE + KEYSTONE_GROW
            d.rectangle((x - half, y - half, x + half, y + half), fill=OUTLINE)
            d.rectangle((x - half + 1, y - half + 1, x + half - 1, y + half - 1), outline=s["bronze"])
            for sx in (-1, 1):
                for sy in (-1, 1):
                    px, py = x + sx * (half - 1), y + sy * (half - 1)
                    d.rectangle((min(px, px - sx * 2), min(py, py - sy * 2), max(px, px - sx * 2), max(py, py - sy * 2)),
                                fill=s["bronze_light"])
        d.rectangle((x - TILE, y - TILE, x + TILE, y + TILE), fill=OUTLINE)
        d.rectangle((x - TILE + 1, y - TILE + 1, x + TILE - 1, y + TILE - 1), fill=frame)
        d.line((x - TILE + 1, y - TILE + 1, x + TILE - 2, y - TILE + 1), fill=bevel)
        d.line((x - TILE + 1, y - TILE + 1, x - TILE + 1, y + TILE - 2), fill=bevel)
        d.rectangle((x - TILE + 3, y - TILE + 3, x + TILE - 3, y + TILE - 3), fill=TRACK)
    if glyph:
        stamp(d, x - ICON // 2, y - ICON // 2, glyph, icon_colours(state, s))
    else:
        stamp(d, x - ICON_BIG // 2, y - ICON_BIG // 2, tm.TREE["icons"][node["icon"]], icon_colours(state, s))
    if selected:
        h = half + SELECT_GAP
        for sx in (-1, 1):
            for sy in (-1, 1):
                d.line((x + sx * h, y + sy * h, x + sx * (h - SELECT_ARM), y + sy * h), fill=TEXT)
                d.line((x + sx * h, y + sy * h, x + sx * h, y + sy * (h - SELECT_ARM)), fill=TEXT)
    if pips:
        rank_pips(d, (x, y + half + 3), node, s)


def rank_pips(d, c: tuple, node: dict, s: dict) -> None:
    """Rank pips centred on c (top row)."""
    n = node["ranks"]
    x = c[0] - (n * PIP_W + (n - 1) * PIP_GAP) // 2
    for k in range(n):
        d.rectangle((x, c[1], x + PIP_W - 1, c[1] + PIP_H - 1),
                    fill=ELEMENTS[s["element"]] if k < tm.rank(node["id"]) else BORDER)
        x += PIP_W + PIP_GAP
