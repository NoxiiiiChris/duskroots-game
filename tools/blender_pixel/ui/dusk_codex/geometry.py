"""Dämmerkodex geometry and poses (pure Python, no Blender).

The whole book is one mesh; every exported frame is one pose (a shape key
in the master). Coordinates are px units (1 unit = 1 output px across,
codex.json "px_m" metres in Blender): x right (spine at 0), y away from the
viewer, z up (table at 0). Rest pose = the open spread.

Rigid parts of the front half turn about the hinge (the spine at page
height); the spine arcs round the hinge; the turning sheets follow an
analytic curl (codex.json "shapes"); strap and ribbon follow polylines.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPEC = json.loads((HERE / "codex.json").read_text())
PROFILE = json.loads((HERE.parents[1] / "profiles" / f"{SPEC['profile']}.json").read_text())
L = SPEC["layout"]
EL = math.radians(PROFILE["camera_elevation_deg"])
SIN, COS = math.sin(EL), math.cos(EL)

PAGE_W, PAGE_H = L["page_w"], L["page_h"]
ROUND = L["fore_round"]
BLOCK_W = PAGE_W + ROUND
COVER_W = BLOCK_W + L["cover_over_x"]
TC = L["cover_band"] / COS                 # cover board thickness
TP = L["block_band"] / COS                 # page block height above the board
ZT = TC + TP                               # page top = hinge height
DP = PAGE_H / SIN                          # page depth
COVER_ROWS = PAGE_H + 2 * L["cover_over_y"]   # board texture rows = screen rows
DC = COVER_ROWS / SIN
ROUND_SEGMENTS = 4
DISC_SEGMENTS = 24
SPINE_SEGMENTS = 8
STRAP_SEGMENTS = 8
RIBBON_SEGMENTS = 12
SHEETS = SPEC["slots"]["sheets"]
NS, NV = L["sheet_segments"]
LANDED_DEG = 90.0                          # a sheet past the spine lies on the left stack
STRETCH_SAMPLE = 8                         # every n-th sheet column in the stretch check
HIDE = (BLOCK_W / 2, 0.0, ZT - TP / 2)     # unused sheets collapse inside the right block
STRAP_Z = TC / 2
CLOSED_TOP = 2 * ZT

MATERIALS = ["leather_in", "leather_out", "leather_edge", "page_right", "page_left", "page_edge_front",
             "page_edge_fore", "bronze", "crystal", "sheet", "strap", "clasp", "ribbon", "tabs"]
FRONT_HALF = ("board_l", "block_l", "caps_l", "rivets_l", "tabs_l", "medallion", "crystal", "prongs", "shards", "stud")
OPEN_ONLY = ("tabs_l",)                    # the front half's tabs exist only while the book lies open
CHAPTERS = len(SPEC["chapters"])
TAB_SLOT1 = 33                              # uv pass slot1 codes of tabs: 33 + tab (right 0.., left CHAPTERS..)
TAB_CHAMFER = 2.0
MARKS_PATH = HERE.parents[3] / SPEC["textures"] / "cover_marks.json"
SHARD_STRETCH = 1.6                        # crystal shards stand taller than wide


class Mesh:
    def __init__(self) -> None:
        self.verts: list[tuple] = []
        self.faces: list[tuple] = []
        self.uvs: list[list[tuple]] = []
        self.mats: list[int] = []
        self.slot1: list[int] = []   # page slot + 1 per face (0 = no page)
        self.back: list[int] = []    # 1 on sheets: the back side is slot + 1
        self.parts: dict[str, range] = {}
        self._start = 0
        self._part = ""

    def begin(self, name: str) -> None:
        self._part, self._start = name, len(self.verts)

    def end(self) -> None:
        self.parts[self._part] = range(self._start, len(self.verts))

    def vert(self, p) -> int:
        self.verts.append(tuple(float(c) for c in p))
        return len(self.verts) - 1

    def face(self, idx, uvs, mat: str, outward=None, slot1: int = 0, back: int = 0) -> None:
        """outward: expected normal direction; the winding is flipped to match."""
        idx, uvs = list(idx), list(uvs)
        if outward is not None and dot(newell([self.verts[i] for i in idx]), outward) < 0:
            idx.reverse()
            uvs.reverse()
        self.faces.append(tuple(idx))
        self.uvs.append(uvs)
        self.mats.append(MATERIALS.index(mat))
        self.slot1.append(slot1)
        self.back.append(back)


def dot(a, b) -> float:
    return sum(x * y for x, y in zip(a, b))


def newell(pts) -> tuple:
    n = [0.0, 0.0, 0.0]
    for i, a in enumerate(pts):
        b = pts[(i + 1) % len(pts)]
        n[0] += (a[1] - b[1]) * (a[2] + b[2])
        n[1] += (a[2] - b[2]) * (a[0] + b[0])
        n[2] += (a[0] - b[0]) * (a[1] + b[1])
    return tuple(n)


def hinge(p, degrees: float) -> tuple:
    """Turn a point of the front half about the spine at page height:
    0 = open (lying left), 180 = closed (on top of the back half)."""
    t = math.radians(degrees)
    xr, zr = p[0], p[2] - ZT
    return (xr * math.cos(t) + zr * math.sin(t), p[1], ZT - xr * math.sin(t) + zr * math.cos(t))


def root_x(degrees: float) -> int:
    """Closed book centred, open spread centred; whole pixels keep texels aligned."""
    return round(-(COVER_W - ZT) / 2 * (1 - math.cos(math.radians(degrees))) / 2)


# ---------------------------------------------------------------- rest parts

def box(m: Mesh, x0, x1, y0, y1, z0, z1, mats: dict, uv_top=None, uv_bottom=None, uv_front=None) -> None:
    """Axis box; mats per side (top, bottom, front, back, left, right)."""
    v = {(i, j, k): m.vert((x, y, z)) for i, x in enumerate((x0, x1)) for j, y in enumerate((y0, y1))
         for k, z in enumerate((z0, z1))}
    zero = [(0.0, 0.0)] * 4
    sides = {
        "top": ([v[0, 0, 1], v[1, 0, 1], v[1, 1, 1], v[0, 1, 1]], (0, 0, 1), uv_top),
        "bottom": ([v[0, 0, 0], v[1, 0, 0], v[1, 1, 0], v[0, 1, 0]], (0, 0, -1), uv_bottom),
        "front": ([v[0, 0, 0], v[1, 0, 0], v[1, 0, 1], v[0, 0, 1]], (0, -1, 0), uv_front),
        "back": ([v[0, 1, 0], v[1, 1, 0], v[1, 1, 1], v[0, 1, 1]], (0, 1, 0), None),
        "left": ([v[0, 0, 0], v[0, 1, 0], v[0, 1, 1], v[0, 0, 1]], (-1, 0, 0), None),
        "right": ([v[1, 0, 0], v[1, 1, 0], v[1, 1, 1], v[1, 0, 1]], (1, 0, 0), None),
    }
    for name, (idx, out, uv) in sides.items():
        m.face(idx, uv or zero, mats.get(name, mats["default"]), out)


def board(m: Mesh, side: int) -> None:
    """Cover board; u runs from the spine (0) to the fore-edge (1) on both boards."""
    x0, x1 = sorted((0.0, side * COVER_W))
    y0, y1 = -DC / 2, DC / 2

    def u(x):
        return abs(x) / COVER_W

    top = [(u(x0), 0.0), (u(x1), 0.0), (u(x1), 1.0), (u(x0), 1.0)]
    front = [(u(x0), 0.0), (u(x1), 0.0), (u(x1), 1.0), (u(x0), 1.0)]
    m.begin("board_r" if side > 0 else "board_l")
    box(m, x0, x1, y0, y1, 0.0, TC,
        {"default": "leather_edge", "top": "leather_in", "bottom": "leather_out" if side < 0 else "leather_in"},
        uv_top=top, uv_bottom=top, uv_front=front)
    m.end()


def block(m: Mesh, side: int) -> None:
    """Page block with a rounded fore-edge; its top is the page (slot 0 left, 1 right)."""
    profile = [(0.0, TC), (0.0, ZT), (float(PAGE_W), ZT)]
    for k in range(1, ROUND_SEGMENTS + 1):
        t = math.pi / 2 * k / ROUND_SEGMENTS
        profile.append((PAGE_W + ROUND * math.sin(t), ZT - ROUND + ROUND * math.cos(t)))
    profile.append((float(BLOCK_W), TC))
    m.begin("block_r" if side > 0 else "block_l")
    ring = {}
    for j, y in enumerate((-DP / 2, DP / 2)):
        for i, (x, z) in enumerate(profile):
            ring[i, j] = m.vert((side * x, y, z))
    n = len(profile)
    page = "page_right" if side > 0 else "page_left"
    for i in range(n - 1):
        a, b = profile[i], profile[i + 1]
        idx = [ring[i, 0], ring[i + 1, 0], ring[i + 1, 1], ring[i, 1]]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if i == 0:      # gutter face
            m.face(idx, [(0.0, 0.0)] * 4, "page_edge_front", (-side, 0, 0))
        elif i == 1:    # the page
            u0, u1 = (0.0, 1.0) if side > 0 else (1.0, 0.0)
            m.face(idx, [(u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0)], page, (0, 0, 1), slot1=2 if side > 0 else 1)
        elif i <= ROUND_SEGMENTS + 1:   # fore-edge rounding, u from the page side outward
            u0, u1 = (i - 2) / ROUND_SEGMENTS, (i - 1) / ROUND_SEGMENTS
            normal = (side * (mid[0] - PAGE_W), 0.0, mid[1] - (ZT - ROUND))
            m.face(idx, [(u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0)], "page_edge_fore", normal)
        else:           # fore-edge below the rounding
            m.face(idx, [(0.0, 0.0)] * 4, "page_edge_front", (side, 0, 0))
    m.face([ring[n - 1, 0], ring[n - 1, 1], ring[0, 1], ring[0, 0]], [(0.0, 0.0)] * 4, "page_edge_front", (0, 0, -1))
    for j, out in ((0, (0, -1, 0)), (1, (0, 1, 0))):
        idx = [ring[i, j] for i in range(n)]
        uvs = [(x / BLOCK_W, (z - TC) / TP) for x, z in profile]
        m.face(idx, uvs, "page_edge_front", out)
    m.end()


def prism(m: Mesh, outline, z0, z1, mat: str) -> None:
    """Vertical prism over a convex xy outline."""
    lo = [m.vert((x, y, z0)) for x, y in outline]
    hi = [m.vert((x, y, z1)) for x, y in outline]
    zero = [(0.0, 0.0)] * len(outline)
    m.face(hi, zero, mat, (0, 0, 1))
    m.face(lo, zero, mat, (0, 0, -1))
    cx, cy = sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline)
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        mx, my = (outline[i][0] + outline[j][0]) / 2, (outline[i][1] + outline[j][1]) / 2
        m.face([lo[i], lo[j], hi[j], hi[i]], [(0.0, 0.0)] * 4, mat, (mx - cx, my - cy, 0))


def caps(m: Mesh, side: int) -> None:
    """Bronze corner caps on both fore-edge corners of a board."""
    e, leg = L["cap_proud"], L["corner_cap"]
    m.begin("caps_r" if side > 0 else "caps_l")
    for sy in (-1, 1):
        cx, cy = side * (COVER_W + e), sy * (DC / 2 + e / SIN)
        prism(m, [(cx, cy), (cx - side * leg, cy), (cx, cy - sy * leg / SIN)], -e, TC + e, "bronze")
    m.end()


def rivets(m: Mesh, side: int) -> None:
    """A rivet on both faces of every corner cap (at the cap triangle's centroid)."""
    e, leg, r = L["cap_proud"], L["corner_cap"], L["rivet"] / 2
    m.begin("rivets_r" if side > 0 else "rivets_l")
    for sy in (-1, 1):
        cx = side * (COVER_W + e - leg / 3)
        cy = sy * (DC / 2 + e / SIN - leg / 3 / SIN)
        for z0, z1 in ((TC + e, TC + e + 0.8), (-e - 0.8, -e)):
            box(m, cx - r, cx + r, cy - r / SIN, cy + r / SIN, z0, z1, {"default": "bronze"})
    m.end()


def tab_y(i: int) -> float:
    """World y of chapter tab i's centre (codex.json "tab_notes")."""
    row = L["tab_first_row"] + i * L["tab_pitch"] + (L["tab_split_gap"] if i >= CHAPTERS // 2 else 0)
    return DP / 2 - (row + L["tab_h"] / 2) / SIN


def tabs(m: Mesh, side: int) -> None:
    """Chapter tabs: thin leather tongues in the board's thickness past the cover edge
    (never over the book on screen), chamfered at the free end; their top samples the
    tab atlas row of the chapter."""
    x0, x1 = COVER_W - L["tab_root"], COVER_W + L["tab_out"]
    z0, z1 = L["tab_z"]
    half = L["tab_h"] / 2 / SIN
    c = TAB_CHAMFER
    m.begin("tabs_r" if side > 0 else "tabs_l")
    for i in range(CHAPTERS):
        yc = tab_y(i)
        outline = [(x0, yc - half), (x1 - c, yc - half), (x1, yc - half + c / SIN), (x1, yc + half - c / SIN),
                   (x1 - c, yc + half), (x0, yc + half)]
        pts = [(side * x, y) for x, y in outline]
        lo = [m.vert((x, y, z0)) for x, y in pts]
        hi = [m.vert((x, y, z1)) for x, y in pts]
        v0, v1 = 1 - (i + 1) / CHAPTERS, 1 - i / CHAPTERS
        uvs = [((x - x0) / (x1 - x0), v0 + (y - yc + half) / (2 * half) * (v1 - v0)) for x, y in outline]
        code = TAB_SLOT1 + i + (0 if side > 0 else CHAPTERS)
        m.face(hi, uvs, "tabs", (0, 0, 1), slot1=code)
        m.face(lo, uvs, "tabs", (0, 0, -1), slot1=code)
        n = len(pts)
        for k in range(n):
            j = (k + 1) % n
            mx, my = (pts[k][0] + pts[j][0]) / 2, (pts[k][1] + pts[j][1]) / 2
            m.face([lo[k], lo[j], hi[j], hi[k]], [(0.0, 0.0)] * 4, "tabs", (mx - side * x0, my - yc, 0), slot1=code)
    m.end()


def octahedron(m: Mesh, centre, rx: float, ry: float, rz: float, mat: str) -> None:
    cx, cy, cz = centre
    v = [m.vert((cx, cy, cz + rz)), m.vert((cx + rx, cy, cz)), m.vert((cx, cy - ry, cz)),
         m.vert((cx - rx, cy, cz)), m.vert((cx, cy + ry, cz)), m.vert((cx, cy, cz - rz))]
    for a, b in ((1, 2), (2, 3), (3, 4), (4, 1)):
        m.face([v[0], v[a], v[b]], [(0.0, 0.0)] * 3, mat, None)
        m.face([v[5], v[b], v[a]], [(0.0, 0.0)] * 3, mat, None)


def marks() -> dict:
    """Cover marks written by textures.py (run it first): crack ends and starts."""
    if not MARKS_PATH.exists():
        raise FileNotFoundError(f"{MARKS_PATH} missing: run textures.py first")
    return json.loads(MARKS_PATH.read_text())


def shards(m: Mesh) -> None:
    """Crystal shards on the front cover's rift crack ends (textures.py cover_marks.json)."""
    m.begin("shards")
    r = L["shard_r"]
    for x, row in marks()["front_shards"]:
        u, v = x + 0.5, DC / 2 - (row + 0.5) * DC / COVER_ROWS
        octahedron(m, outside(u, v, r * 0.3), r, r / SIN, -r * SHARD_STRETCH, "crystal")
    m.end()


def outside(u: float, v: float, w: float) -> tuple:
    """Front cover outside (u from the spine, w up from the leather when closed) in open-rest space."""
    return (-u, v, -w)


def medallion(m: Mesh) -> None:
    r, ri, h = L["medallion_r"], L["medallion_inner_r"], L["medallion_h"]
    cu = COVER_W / 2
    m.begin("medallion")

    def ring(radius, w):
        return [m.vert(outside(cu + radius * math.cos(a), radius / SIN * math.sin(a), w))
                for a in (2 * math.pi * k / DISC_SEGMENTS for k in range(DISC_SEGMENTS))]
    bevel = L["medallion_bevel"]
    # sloped outer rim and a sunk inner edge, so the light pass draws the relief
    base, rim, inner, floor = ring(r, 0.0), ring(r - bevel, h), ring(ri + bevel / 2, h), ring(ri - bevel / 2, h - 0.8 - bevel / 2)
    centre = m.vert(outside(cu, 0.0, h - 0.8 - bevel / 2))
    zero = [(0.0, 0.0)] * 4
    for k in range(DISC_SEGMENTS):
        n = (k + 1) % DISC_SEGMENTS
        a = 2 * math.pi * (k + 0.5) / DISC_SEGMENTS
        radial = (-math.cos(a), math.sin(a), 0.0)
        m.face([base[k], base[n], rim[n], rim[k]], zero, "bronze", radial)
        m.face([rim[k], rim[n], inner[n], inner[k]], zero, "bronze", (0, 0, -1))
        m.face([inner[k], inner[n], floor[n], floor[k]], zero, "bronze", (-radial[0], -radial[1], 0.0))
        m.face([floor[k], floor[n], centre], [(0.0, 0.0)] * 3, "bronze", (0, 0, -1))
    m.end()
    m.begin("crystal")
    hw, hd, top = L["crystal_half_w"], L["crystal_half_d"] / SIN, h - 0.8 + L["crystal_h"]
    eq = [m.vert(outside(cu + dx, dy, h - 0.3)) for dx, dy in ((hw, 0), (0, hd), (-hw, 0), (0, -hd))]
    apex, keel = m.vert(outside(cu, 0.0, top)), m.vert(outside(cu, 0.0, h - 2.0))
    for k in range(4):
        n = (k + 1) % 4
        m.face([eq[k], eq[n], apex], [(0.0, 0.0)] * 3, "crystal", (0, 0, -1))
        m.face([eq[n], eq[k], keel], [(0.0, 0.0)] * 3, "crystal", (0, 0, 1))
    m.end()
    m.begin("prongs")
    p = L["prong"] / 2
    for du, dv in ((hw + 0.5, 0.0), (-hw - 0.5, 0.0), (0.0, hd + 0.5 / SIN), (0.0, -hd - 0.5 / SIN)):
        u0, v0 = cu + du, dv
        a, b = outside(u0 - p, v0 - p / SIN, h - 0.8), outside(u0 + p, v0 + p / SIN, h + 1.8)
        box(m, min(a[0], b[0]), max(a[0], b[0]), min(a[1], b[1]), max(a[1], b[1]), min(a[2], b[2]), max(a[2], b[2]),
            {"default": "bronze"})
    m.end()
    m.begin("stud")
    su = COVER_W - L["stud_inset"]
    box(m, -su - 3, -su + 3, -4 / SIN, 4 / SIN, -2.0, 0.0, {"default": "bronze"})
    m.end()


def strip(m: Mesh, name: str, n_along: int, n_across: int, mat: str) -> None:
    """Grid of (n_along + 1) x (n_across + 1) vertices, laid out later by a pose."""
    m.begin(name)
    base = len(m.verts)
    for i in range(n_along + 1):
        for j in range(n_across + 1):
            m.vert(HIDE)
    for i in range(n_along):
        for j in range(n_across):
            a = base + i * (n_across + 1) + j
            m.face([a, a + n_across + 1, a + n_across + 2, a + 1],
                   [(i / n_along, j / n_across), ((i + 1) / n_along, j / n_across),
                    ((i + 1) / n_along, (j + 1) / n_across), (i / n_along, (j + 1) / n_across)], mat)
    m.end()


def sheets(m: Mesh) -> None:
    for k, name in enumerate(SHEETS):
        m.begin(f"sheet_{name}")
        base = len(m.verts)
        for j in range(NV + 1):
            for i in range(NS + 1):
                m.vert(HIDE)
        for j in range(NV):
            for i in range(NS):
                a = base + j * (NS + 1) + i
                # winding: front (normal +z) faces up while the sheet lies on the right
                m.face([a, a + 1, a + NS + 2, a + NS + 1],
                       [(i / NS, j / NV), ((i + 1) / NS, j / NV), ((i + 1) / NS, (j + 1) / NV), (i / NS, (j + 1) / NV)],
                       "sheet", slot1=3 + 2 * k, back=1)
        m.end()


def bead(m: Mesh) -> None:
    m.begin("bead")
    base = len(m.verts)
    for _ in range(6):   # octahedron: top, four around, bottom (laid out by pose_ribbon)
        m.vert(HIDE)
    for a, b in ((1, 2), (2, 3), (3, 4), (4, 1)):
        m.face([base, base + a, base + b], [(0.0, 0.0)] * 3, "crystal")
        m.face([base + 5, base + b, base + a], [(0.0, 0.0)] * 3, "crystal")
    m.end()


def build() -> Mesh:
    m = Mesh()
    for side in (1, -1):
        board(m, side)
        block(m, side)
        caps(m, side)
        rivets(m, side)
        tabs(m, side)
    medallion(m)
    shards(m)
    strip(m, "spine", SPINE_SEGMENTS, 1, "leather_edge")
    strip(m, "strap", STRAP_SEGMENTS, 1, "strap")
    strip(m, "clasp", 2, 1, "clasp")
    strip(m, "ribbon", RIBBON_SEGMENTS, 1, "ribbon")
    bead(m)
    sheets(m)
    return m


# ---------------------------------------------------------------- poses

def resample(points: list[tuple], n: int) -> list[tuple]:
    """n + 1 points evenly spaced by arc length along a polyline."""
    seg = [math.dist(a, b) for a, b in zip(points, points[1:])]
    total = sum(seg) or 1.0
    out = []
    for k in range(n + 1):
        d = total * k / n
        for a, b, s in zip(points, points[1:], seg):
            if d <= s or b is points[-1]:
                t = 0.0 if s == 0 else min(1.0, d / s)
                out.append(tuple(pa + (pb - pa) * t for pa, pb in zip(a, b)))
                break
            d -= s
    return out


def strap_path(state: str) -> list[tuple]:
    """(x, z) centreline from the back board's fore-edge; the last clasp_len is the clasp."""
    x0, run = float(COVER_W), L["strap_len"] + L["clasp_len"]
    lid = CLOSED_TOP + 0.8
    paths = {
        "flat": [(x0, STRAP_Z), (x0 + 3, 0.8), (x0 + run, 0.8)],
        "latched": [(x0, STRAP_Z), (x0 + 1.4, STRAP_Z), (x0 + 1.4, lid), (x0 - 15, lid)],
        "lifted": [(x0, STRAP_Z), (x0 + 1.4, STRAP_Z), (x0 + 1.4, lid), (x0 - 13, lid + 8)],
        "swing": [(x0, STRAP_Z), (x0 + 4, CLOSED_TOP * 0.55), (x0 + 13, CLOSED_TOP + 3), (x0 + 24, CLOSED_TOP - 2)],
    }
    return paths[state]


def pose_strap(verts: list, m: Mesh, state: str) -> None:
    path = strap_path(state)
    seg = [math.dist(a, b) for a, b in zip(path, path[1:])]
    total = sum(seg)
    cut = total - L["clasp_len"]
    # split the path at `cut`: strap before, clasp after
    before, after, walked = [path[0]], [], 0.0
    for a, b, s in zip(path, path[1:], seg):
        if walked + s <= cut:
            before.append(b)
        else:
            if not after:
                t = (cut - walked) / s
                mid = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                before.append(mid)
                after.append(mid)
            after.append(b)
        walked += s
    half = L["strap_w"] / 2 / SIN
    for name, pts, n in (("strap", before, STRAP_SEGMENTS), ("clasp", after, 2)):
        r = m.parts[name]
        for i, (x, z) in enumerate(resample(pts, n)):
            for j, y in enumerate((-half, half)):
                verts[r.start + i * 2 + j] = (x, y, z)


def pose_ribbon(verts: list, m: Mesh, sway: float) -> None:
    x0, x1 = L["ribbon_x"], L["ribbon_x"] + L["ribbon_w"]
    front, lip = -DP / 2 - 0.4, -DC / 2 - 0.4
    hang = L["ribbon_hang"]
    path = [(front, ZT), (front, TC + 0.4), (lip, TC + 0.4), (lip, -0.4), (lip - 4, -hang)]
    pts = resample(path, RIBBON_SEGMENTS)
    r = m.parts["ribbon"]
    for i, (y, z) in enumerate(pts):
        dx = sway * max(0.0, -z) / hang
        for j, x in enumerate((x0, x1)):
            verts[r.start + i * 2 + j] = (x + dx, y, z)
    ty, tz = pts[-1]
    cx, rad = (x0 + x1) / 2 + sway, L["bead_r"]
    b = m.parts["bead"].start
    for k, (dx, dy, dz) in enumerate(((0, 0, 1), (1, 0, 0), (0, -1, 0), (-1, 0, 0), (0, 1, 0), (0, 0, -1))):
        verts[b + k] = (cx + dx * rad, ty - 1 + dy * rad / SIN, tz - rad + dz * rad * 1.3)


def pose_spine(verts: list, m: Mesh, degrees: float) -> None:
    r = m.parts["spine"]
    for i in range(SPINE_SEGMENTS + 1):
        for j, y in enumerate((-DC / 2, DC / 2)):
            verts[r.start + i * 2 + j] = hinge((0.0, y, 0.0), degrees * i / SPINE_SEGMENTS)


def sheet_rows(shape: dict, direction: int, z0: float) -> list[tuple]:
    """Grid positions (row-major, NV + 1 rows of NS + 1) of a curled sheet."""
    angle, bend = shape.get("angle", 0.0), shape.get("bend", 0.0)
    lead, power = shape.get("lead", 0.0), shape.get("power", 1.0)
    out = []
    step = PAGE_W / NS
    for j in range(NV + 1):
        v = j / NV
        b = bend * (1 + lead * (1 - 2 * v))
        x = z = 0.0
        row = [(0.0, z0)]
        for i in range(NS):
            t = (i + 0.5) / NS
            phi = math.radians(min(180.0, max(0.0, angle + b * t ** power)))
            x += math.cos(phi) * step
            z += math.sin(phi) * step
            row.append((x, z0 + z))
        y = -DP / 2 + v * DP
        out += [(direction * px, y, pz) for px, pz in row]
    return out


def pose(frame: dict, shapes: dict, direction: int) -> list[tuple]:
    """Vertex positions of one clip frame (codex.json frame spec)."""
    m = MESH
    verts = list(m.verts)
    degrees = frame.get("hinge", 0.0)
    for part in FRONT_HALF:
        for i in m.parts[part]:
            verts[i] = HIDE if degrees and part in OPEN_ONLY else hinge(verts[i], degrees)
    pose_spine(verts, m, degrees)
    pose_strap(verts, m, frame.get("strap", "flat"))
    pose_ribbon(verts, m, frame.get("ribbon", 0.0))
    used = frame.get("sheets", {})
    for k, name in enumerate(SHEETS):
        if name not in used:
            continue
        shape = shapes[used[name]]
        landed = shape.get("angle", 0.0) > LANDED_DEG
        level = (k + 1) if landed else (len(SHEETS) - k) if len(used) > 1 else 1
        r = m.parts[f"sheet_{name}"]
        for i, p in zip(r, sheet_rows(shape, direction, ZT + L["sheet_gap"] * level)):
            verts[i] = p
    dx = root_x(degrees)
    return [(x + dx, y, z) for x, y, z in verts]


def clip_frames(name: str) -> list[list[tuple]]:
    clip = SPEC["clips"][name]
    shapes = SPEC["shapes"][clip.get("shapes", "sanft")]
    direction = -1 if clip.get("turn") == "back" else 1
    return [pose(f, shapes, direction) for f in clip["frames"]]


MESH = build()


def screen(p) -> tuple[float, float]:
    """Output pixel position of a world point (profile camera, anchor = world origin)."""
    ax, ay = PROFILE["frame_anchor"]
    return ax + p[0], ay - (p[1] * SIN + p[2] * COS)


def tab_paths(name: str) -> list[dict]:
    """Per frame and used sheet: for every chapter row, the screen offset of the sheet's
    outer edge from its rest on the side it is on now, and that side. A chapter tab the
    page carries across the spine is drawn at its rest sprite plus this offset.
    Clips that turn the cover also get "front": the same for the front half's tabs."""
    clip = SPEC["clips"][name]
    rows = [min(NV - 1e-6, max(0.0, (tab_y(i) + DP / 2) / DP * NV)) for i in range(CHAPTERS)]   # fractional sheet row
    reach = COVER_W - PAGE_W   # a resting tab's root sits on the cover edge, this far past the page edge
    rest = {side: [screen((side * COVER_W, -DP / 2 + j / NV * DP, ZT)) for j in rows] for side in (1, -1)}
    hinged = any("hinge" in f for f in clip["frames"])
    out = []
    for frame, verts in zip(clip["frames"], clip_frames(name)):
        entry = {}
        for sheet in frame.get("sheets", {}):
            r = MESH.parts[f"sheet_{sheet}"]
            path = []
            for k, j in enumerate(rows):
                j0, f = int(j), j - int(j)

                def at(col):   # sheet point at this fractional row, column col
                    a, b = verts[r.start + j0 * (NS + 1) + col], verts[r.start + (j0 + 1) * (NS + 1) + col]
                    return [u + (v - u) * f for u, v in zip(a, b)]
                edge, inner = at(NS), at(NS - 1)
                t = [a - b for a, b in zip(edge, inner)]
                n = math.sqrt(sum(c * c for c in t)) or 1.0
                p = [e + c / n * reach for e, c in zip(edge, t)]   # the tab root follows the page direction
                side = 1 if p[0] >= 0 else -1
                sx, sy = screen(p)
                path.append([round(sx - rest[side][k][0]), round(sy - rest[side][k][1]), "right" if side > 0 else "left"])
            entry[sheet] = path
        if hinged:
            entry["front"] = front_tab_path(frame.get("hinge", 0.0))
        out.append(entry)
    return out


def front_tab_path(degrees: float) -> list:
    """Offsets of the front half's tab roots (turning with the cover, sliding with the
    book) from their rest on the side they are on: the open left board, or the right
    edge once the root has crossed the spine line."""
    z = sum(L["tab_z"]) / 2
    path = []
    for i in range(CHAPTERS):
        x, y, zz = hinge((-COVER_W, tab_y(i), z), degrees)
        x += root_x(degrees)
        side = 1 if x >= 0 else -1
        sx, sy = screen((x, y, zz))
        rx, ry = screen((side * COVER_W, tab_y(i), z))
        path.append([round(sx - rx), round(sy - ry), "right" if side > 0 else "left"])
    return path


def stretch_report(name: str) -> float:
    """Largest relative change of sheet edge lengths over a clip (curl sanity)."""
    worst = 0.0
    for verts in clip_frames(name):
        for s in SHEETS:
            r = MESH.parts[f"sheet_{s}"]
            if verts[r.start] == verts[r.start + 1]:
                continue
            for j in range(NV):
                for i in range(0, NS + 1, STRETCH_SAMPLE):
                    a, b = r.start + j * (NS + 1) + i, r.start + (j + 1) * (NS + 1) + i
                    worst = max(worst, abs(math.dist(verts[a], verts[b]) / (DP / NV) - 1))
    return worst


if __name__ == "__main__":
    print(f"verts {len(MESH.verts)} faces {len(MESH.faces)} parts {list(MESH.parts)}")
    print(f"ZT {ZT:.3f} DP {DP:.2f} DC {DC:.2f} closed root {root_x(180)}")
    for clip in SPEC["clips"]:
        print(f"{clip:22s} frames {len(SPEC['clips'][clip]['frames'])} max stretch {stretch_report(clip):.3f}")
