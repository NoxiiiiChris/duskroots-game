"""Travelling chapter tabs of the Dämmerkodex (pure Python, no Blender).

User 2026-09-29: a tab whose chapter a turn or flip crosses travels with the
page, the front half's tabs travel with the cover while the book opens or
closes, and both in true perspective. The tab is a flat rectangle in 3D, so
the orthographic camera shows it as a parallelogram: per frame this module
gives its screen origin (the first visible column at the tab's front edge) and the two
edge vectors (along the tab, across it) plus the tone step its face takes
under the book's key light. The player fills the parallelogram from the tab
atlas (nearest texel, chamfered free end, navy outline), so a carried tab
tilts, foreshortens and mirrors like the page it rides.

- Page tabs sit in the page plane at the outer edge of the carrying sheet;
  while the page lies flat they hang to the board level of the resting tabs
  (scaled by the face's upness), so the first and last frames match them.
- Front-half tabs are the resting left tab geometry turned with the cover and
  slid with the book, exactly.
"""
from __future__ import annotations

import math

import geometry as g

L = g.L
# A resting tab's first columns sit inside the board and under the book outline, so a
# carried tab is drawn from its first visible column (atlas column TEX0) outward.
TEX0 = L["tab_root"] + 1
TAB_ROOT = g.COVER_W - L["tab_root"] + TEX0     # first visible column of a resting tab, from the spine
TAB_LEN = L["tab_root"] + L["tab_out"] - TEX0
TAB_TOP = g.TC                                  # a resting tab's top face (the atlas side), flush with the board
THICK = L["tab_thick"]                          # its front shows as a band this thick
HALF = L["tab_h"] / 2 / g.SIN
REACH = TAB_ROOT - g.PAGE_W                     # from the page edge to a resting tab root
HANG = g.ZT - TAB_TOP                           # resting tabs lie this far below the page top
CUTS = g.SPEC["light"]["cuts"]
AMBIENT = g.SPEC["light"]["ambient"]
DECIMALS = 2
FORMAT = 2                                      # clip.json "tab_format": quads per frame (the player checks it)


def _key_light() -> tuple:
    """Unit vector toward the key sun (render rig light turned by codex.json key_rotation_deg)."""
    ax, _, az = (math.radians(a) for a in g.SPEC["light"]["key_rotation_deg"])
    x, y, z = 0.0, math.sin(ax), -math.cos(ax)          # (0, 0, -1) turned about X
    x, y = x * math.cos(az) - y * math.sin(az), x * math.sin(az) + y * math.cos(az)
    return (-x, -y, -z)


LIGHT = _key_light()
VIEW = (0.0, -g.COS, g.SIN)                             # toward the camera
FLAT = AMBIENT + LIGHT[2]


def _tone(n) -> int:
    """Tone index (0 deep .. 3 light) of a face with normal n, lit two-sided like the clay pass."""
    if sum(a * b for a, b in zip(n, VIEW)) < 0:
        n = tuple(-c for c in n)
    ratio = (AMBIENT + max(0.0, sum(a * b for a, b in zip(n, LIGHT)))) / FLAT
    step = -2 if ratio < CUTS[0] else -1 if ratio < CUTS[1] else 0 if ratio < CUTS[2] else 1
    return step + 2


def _unit(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return [c / n for c in v]


def _cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def _quad(origin, along, across, normal, depth) -> dict:
    """Screen parallelograms of the tab's top (origin + s * along + t * across) and of its
    front edge (origin + s * along + t * depth), with the tone of each face."""
    o = g.screen(origin)

    def vec(d):
        p = g.screen([a + b for a, b in zip(origin, d)])
        return [round(p[0] - o[0], DECIMALS), round(p[1] - o[1], DECIMALS)]
    front = [-c for c in _unit(across)]
    return {"o": [round(o[0], DECIMALS), round(o[1], DECIMALS)], "u": vec(along), "v": vec(across), "w": vec(depth),
            "tone": _tone(normal), "tone_side": _tone(front)}


def page_quads(verts, sheet: str) -> list[dict]:
    """The chapter tab rectangles a sheet would carry, one per chapter row."""
    r = g.MESH.parts[f"sheet_{sheet}"]
    out = []
    for i in range(g.CHAPTERS):
        j = min(g.NV - 1e-6, max(0.0, (g.tab_y(i) + g.DP / 2) / g.DP * g.NV))
        j0, f = int(j), j - int(j)

        def point(col, row):
            return verts[r.start + row * (g.NS + 1) + col]

        def at(col):   # sheet point at the tab's fractional row
            return [p + (q - p) * f for p, q in zip(point(col, j0), point(col, j0 + 1))]
        edge = at(g.NS)
        t = _unit([a - b for a, b in zip(edge, at(g.NS - 1))])
        across = _unit([a - b for a, b in zip(point(g.NS, j0 + 1), point(g.NS, j0))])
        n = _unit(_cross(t, across))
        hang = [-c * n[2] * HANG for c in n]          # full at rest, none while the page stands
        up = n if n[2] >= 0 else [-c for c in n]
        root = [e + c * REACH + h - a * HALF for e, c, h, a in zip(edge, t, hang, across)]
        out.append(_quad(root, [c * TAB_LEN for c in t], [c * 2 * HALF for c in across], n, [-c * THICK for c in up]))
    return out


def front_quads(degrees: float) -> list[dict]:
    """The front half's resting left tabs, turned with the cover and slid with the book."""
    dx = g.root_x(degrees)

    def place(p):
        x, y, z = g.hinge(p, degrees)
        return [x + dx, y, z]
    out = []
    for i in range(g.CHAPTERS):
        y = g.tab_y(i)
        root = place((-TAB_ROOT, y - HALF, TAB_TOP))
        tip = place((-TAB_ROOT - TAB_LEN, y - HALF, TAB_TOP))
        back = place((-TAB_ROOT, y + HALF, TAB_TOP))
        low = place((-TAB_ROOT, y - HALF, TAB_TOP - THICK))
        up = [a - b for a, b in zip(place((0.0, 0.0, 1.0)), place((0.0, 0.0, 0.0)))]
        out.append(_quad(root, [a - b for a, b in zip(tip, root)], [a - b for a, b in zip(back, root)], up,
                         [a - b for a, b in zip(low, root)]))
    return out


def tab_paths(name: str) -> list[dict]:
    """Per frame: the carried tab rectangles of every sheet in use and, in clips that
    turn the cover, of the front half ("front"). Where the page or cover lies at rest
    the entry is {"rest": side} instead: the rendered tab of that side is exact there."""
    clip = g.SPEC["clips"][name]
    shapes = g.SPEC["shapes"][clip.get("shapes", "sanft")]
    forward = clip.get("turn") != "back"
    hinged = any("hinge" in f for f in clip["frames"])
    out = []
    for frame, verts in zip(clip["frames"], g.clip_frames(name)):
        entry = {}
        for sheet, shape_name in frame.get("sheets", {}).items():
            shape = shapes[shape_name]
            angle = shape.get("angle", 0)
            if not shape.get("bend", 0) and angle in (0, 180):
                entry[sheet] = {"rest": "right" if (angle == 0) == forward else "left"}
            else:
                entry[sheet] = page_quads(verts, sheet)
        if hinged:
            degrees = frame.get("hinge", 0.0)
            entry["front"] = {"rest": "left"} if not degrees else front_quads(degrees)
        out.append(entry)
    return out
