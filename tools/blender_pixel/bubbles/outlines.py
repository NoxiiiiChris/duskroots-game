"""Outlines of every bubble shape and glyph part (plain Python, no Blender).

Units are output pixels at the full grow step, x right, y up, origin at the frame centre (bubbles.json).
A part is a list of elements; an element is one of
- ("flat", name, [loop, ...]): a filled 2D outline (the first loop the outer edge, further loops holes),
  extruded and bevelled in Blender;
- ("tube", name, [point, ...], radius): a round tube along an open path;
- ("mesh", name, verts, faces): faceted geometry (x right, y up, z towards the viewer).
An element's name ends in _<n> where loop frames show elements by number (dots, Zzz).
shapes.py turns them into Blender objects; render.py places and renders them.
"""
from __future__ import annotations

import math

Point = tuple[float, float]

ARC_STEPS = 24          # points on a full circle (a glyph is ~10 px: finer adds nothing after the post)
CRACK = [(0.0, 2.45), (-0.8, 1.2), (0.7, -0.2), (-0.6, -1.6), (0.5, -2.9), (0.0, -4.4)]
CRACK_TILT_DEG = 7.0    # each half of the broken heart leans away from the crack


def circle(cx: float, cy: float, r: float, steps: int = ARC_STEPS, start: float = 0.0) -> list[Point]:
    return [(cx + r * math.cos(start + math.tau * i / steps), cy + r * math.sin(start + math.tau * i / steps))
            for i in range(steps)]


def ellipse(cx: float, cy: float, rx: float, ry: float, tilt_deg: float) -> list[Point]:
    t = math.radians(tilt_deg)
    pts = []
    for i in range(ARC_STEPS):
        a = math.tau * i / ARC_STEPS
        x, y = rx * math.cos(a), ry * math.sin(a)
        pts.append((cx + x * math.cos(t) - y * math.sin(t), cy + x * math.sin(t) + y * math.cos(t)))
    return pts


def arc(cx: float, cy: float, r: float, a0_deg: float, a1_deg: float, steps: int = 8) -> list[Point]:
    a0, a1 = math.radians(a0_deg), math.radians(a1_deg)
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / steps), cy + r * math.sin(a0 + (a1 - a0) * i / steps))
            for i in range(steps + 1)]


def rounded_rect(x0: float, y0: float, x1: float, y1: float, r: float) -> list[Point]:
    """Counter-clockwise from the bottom-left corner's end."""
    r = min(r, (x1 - x0) / 2, (y1 - y0) / 2)
    pts: list[Point] = []
    for cx, cy, a0 in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
        pts += arc(cx, cy, r, a0, a0 + 90, 4)
    return pts


def turned(pts: list[Point], deg: float, about: Point = (0.0, 0.0)) -> list[Point]:
    t = math.radians(deg)
    ax, ay = about
    return [(ax + (x - ax) * math.cos(t) - (y - ay) * math.sin(t), ay + (x - ax) * math.sin(t) + (y - ay) * math.cos(t))
            for x, y in pts]


def centroid(pts: list[Point]) -> Point:
    return sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)


# ---------------------------------------------------------------- bubbles
def bubble(body_w: float, body_h: float, top_row: int, frame_h: int, radius: float, tail: dict) -> list[Point]:
    """The body (a rounded rectangle whose top edge lies `top_row` px under the frame top) with the tail
    centred under it, one closed outline (counter-clockwise)."""
    x0, x1 = -body_w / 2, body_w / 2
    y1 = frame_h / 2 - top_row
    y0 = y1 - body_h
    top, tip, rows = tail["top"] / 2, tail["tip"] / 2, tail["rows"]
    # rounded_rect runs from the bottom edge's right end round to its left end: the tail closes the gap
    return rounded_rect(x0, y0, x1, y1, radius) + [(-top, y0), (-tip, y0 - rows), (tip, y0 - rows), (top, y0)]


# ---------------------------------------------------------------- glyph parts
def bang() -> list:
    bar = [(-1.0, -1.3), (1.0, -1.3), (1.6, 3.4), (1.3, 4.2), (0.6, 4.6), (-0.6, 4.6), (-1.3, 4.2), (-1.6, 3.4)]
    return [("flat", "bar", [bar]), ("flat", "dot", [circle(0.0, -3.6, 1.25)])]


def query() -> list:
    hook = arc(0.0, 2.0, 2.3, 160, -50, 12) + [(0.25, -0.7)]
    return [("tube", "hook", hook, 0.95), ("flat", "dot", [circle(0.25, -3.6, 1.2)])]


def dot3() -> list:
    return [("flat", f"dot_{i + 1}", [circle(x, 0.0, 1.15)]) for i, x in enumerate((-3.4, 0.0, 3.4))]


def _lobed_heart(tip: float, lobe_x: float, lobe_y: float, lobe_r: float) -> tuple[list[Point], Point, Point]:
    """A heart from two lobes and a tip: the outline counter-clockwise from the tip, its notch and tip."""
    notch_y = lobe_y + math.sqrt(max(0.0, lobe_r * lobe_r - lobe_x * lobe_x))   # the lobes cross on the axis
    towards_tip = math.degrees(math.atan2(tip - lobe_y, -lobe_x))
    touch = towards_tip + math.degrees(math.acos(lobe_r / math.hypot(lobe_x, lobe_y - tip)))   # flank's tangent
    top = math.degrees(math.atan2(notch_y - lobe_y, -lobe_x))
    right = arc(lobe_x, lobe_y, lobe_r, touch, top, 12)            # ends at the notch
    left = [(-x, y) for x, y in right[::-1]][1:]                     # from just past the notch
    return [(0.0, tip)] + right + left, right[-1], (0.0, tip)


def heart() -> list:
    return [("flat", "heart", [HEART[0]])]


def _heart_half(left: bool) -> list[Point]:
    outline, notch, tip = HEART
    i = outline.index(notch)
    if left:   # notch -> left lobe -> tip, then the crack back up
        side = outline[i:] + [tip]
        out = side + CRACK[::-1][1:-1]
    else:      # tip -> right lobe -> notch, then the crack back down
        side = outline[:i + 1]
        out = side + CRACK[1:-1]
    tilt = CRACK_TILT_DEG if left else -CRACK_TILT_DEG
    return turned(out, tilt, centroid(out))


def heart_left() -> list:
    return [("flat", "half", [_heart_half(True)])]


def heart_right() -> list:
    return [("flat", "half", [_heart_half(False)])]


HEART = _lobed_heart(-4.4, 2.3, 1.5, 2.5)


def vein() -> list:
    """The anger mark: four arcs, one per quadrant, each bulging towards the centre."""
    out = []
    for i, (sx, sy) in enumerate(((-1, 1), (1, 1), (-1, -1), (1, -1))):
        cx, cy = sx * 3.9, sy * 3.9
        facing = math.degrees(math.atan2(-sy, -sx))
        out.append(("tube", f"arc_{i + 1}", arc(cx, cy, 2.4, facing - 48, facing + 48, 6), 0.85))
    return out


def drop() -> list:
    cy, r, apex = -1.6, 2.7, 4.6
    edge = math.degrees(math.asin(r / (apex - cy)))   # tangent points of the lines from the apex
    lo = arc(0.0, cy, r, edge, -180 - edge, 16)
    return [("flat", "drop", [[(0.0, apex)] + lo])]


def cells(rows: list[str], x0: float, y0: float) -> list[Point]:
    """The outline (counter-clockwise) of a pixel figure: `rows` top to bottom, '#' a filled pixel, the
    bottom row's lower-left corner at (x0, y0). For letters under 6 px, where only whole pixels keep the
    counters open; the figure must be edge-connected without holes or corner-only contacts."""
    filled = {(i, len(rows) - 1 - j) for j, row in enumerate(rows) for i, ch in enumerate(row) if ch == "#"}
    nxt: dict[tuple, tuple] = {}
    for cx, cy in filled:
        for (dx, dy), edge in (((0, -1), ((cx, cy), (cx + 1, cy))), ((1, 0), ((cx + 1, cy), (cx + 1, cy + 1))),
                               ((0, 1), ((cx + 1, cy + 1), (cx, cy + 1))), ((-1, 0), ((cx, cy + 1), (cx, cy)))):
            if (cx + dx, cy + dy) not in filled:
                if edge[0] in nxt:
                    raise ValueError("cells: a corner-only contact or a hole")
                nxt[edge[0]] = edge[1]
    start = min(nxt)
    loop, at = [start], nxt[start]
    while at != start:
        loop.append(at)
        at = nxt[at]
    # drop points in the middle of a straight run
    keep = [p for i, p in enumerate(loop)
            if (loop[i - 1][0] - p[0]) * (loop[(i + 1) % len(loop)][1] - p[1])
            != (loop[i - 1][1] - p[1]) * (loop[(i + 1) % len(loop)][0] - p[0])]
    return [(x0 + x, y0 + y) for x, y in keep]


Z_SMALL = ["####", ".##.", "##..", "####"]
Z_BIG = ["#####", "..##.", ".##..", "##...", "#####"]


def zzz() -> list:
    """A small z low on the left and a big Z high on the right, a clear gap between them (three letters
    run together at this size)."""
    return [("flat", "z_1", [cells(Z_SMALL, -5.0, -5.0)]), ("flat", "z_2", [cells(Z_BIG, 0.0, 0.0)])]


def note() -> list:
    head = ellipse(-1.5, -3.0, 2.0, 1.45, 25)
    stem = [(0.0, -3.0), (1.1, -3.0), (1.1, 4.6), (0.0, 4.6)]
    flag = [(1.1, 4.6), (1.1, 3.0), (3.4, 1.4), (3.6, 2.6)]
    return [("flat", "head", [head]), ("flat", "stem", [stem]), ("flat", "flag", [flag])]


def crystal() -> list:
    ring, top, bottom, r = 0.8, 4.9, -4.6, 3.0
    verts = [(r * math.cos(math.radians(60 * k + 15)), ring, r * math.sin(math.radians(60 * k + 15))) for k in range(6)]
    verts += [(0.0, top, 0.0), (0.0, bottom, 0.0)]
    faces = [(k, (k + 1) % 6, 6) for k in range(6)] + [((k + 1) % 6, k, 7) for k in range(6)]
    return [("mesh", "crystal", verts, faces)]


def _star(cx: float, cy: float, size: float) -> list[Point]:
    pts = []
    for k in range(8):
        rad = size if k % 2 == 0 else size * 0.35
        a = math.radians(90 + 45 * k)
        pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return pts


def sparkles() -> list:
    return [("flat", "spark_1", [_star(3.9, 3.4, 1.5)]), ("flat", "spark_2", [_star(-3.8, 2.0, 1.1)])]


def thumb() -> list:
    """A fist seen from the side with the thumb up: four curled fingers stacked on the right, the hand's
    back, the thumb rising from the top, and a teal cuff (the element's override)."""
    fingers = [("flat", f"finger_{i + 1}", [rounded_rect(-1.6, y, 3.4, y + 1.45, 0.7)])
               for i, y in enumerate((-4.4, -2.95, -1.5, -0.05))]
    back = ("flat", "back", [rounded_rect(-3.6, -4.4, -1.0, 1.4, 0.8)])
    up = ("flat", "thumb", [rounded_rect(-2.7, 0.6, -0.5, 4.7, 1.0)])
    cuff = ("flat", "cuff@teal", [rounded_rect(-4.9, -4.7, -3.3, 1.0, 0.4)])
    return fingers + [back, up, cuff]


def sun() -> list:
    out = [("flat", "disc", [circle(0.0, 0.0, 2.7, 20)])]
    for k in range(8):
        a = math.radians(45 * k)
        tip = 5.4 if k % 2 == 0 else 4.8
        side = math.radians(90)
        base = [(3.2 * math.cos(a) + 0.85 * math.cos(a + side) * s, 3.2 * math.sin(a) + 0.85 * math.sin(a + side) * s)
                for s in (-1, 1)]
        out.append(("flat", f"ray_{k + 1}", [[base[0], base[1], (tip * math.cos(a), tip * math.sin(a))]]))
    return out


def moon() -> list:
    r1, c2, r2 = 4.4, (1.9, 1.3), 3.6
    d = math.hypot(*c2)
    toward = math.degrees(math.atan2(c2[1], c2[0]))
    # the circles cross at toward +/- half seen from the origin and at back +/- half2 seen from c2 (law of
    # cosines); the crescent runs the long way round circle 1, then back inside it along circle 2
    half = math.degrees(math.acos((r1 * r1 + d * d - r2 * r2) / (2 * r1 * d)))
    half2 = math.degrees(math.acos((r2 * r2 + d * d - r1 * r1) / (2 * r2 * d)))
    back = toward + 180.0
    outer = arc(0.0, 0.0, r1, toward + half, toward + 360.0 - half, 20)
    end = outer[-1]
    ends = [arc(c2[0], c2[1], r2, back + s * half2, back - s * half2, 14) for s in (1, -1)]
    inner = min(ends, key=lambda a: math.dist(a[0], end))
    return [("flat", "crescent", [outer + inner[1:-1]]), ("flat", "star", [_star(3.3, 3.7, 1.3)])]


PARTS = {"bang": bang, "query": query, "dot3": dot3, "heart": heart, "heart_left": heart_left,
         "heart_right": heart_right, "vein": vein, "drop": drop, "zzz": zzz, "note": note, "crystal": crystal,
         "sparkles": sparkles, "thumb": thumb, "sun": sun, "moon": moon}


def element_index(name: str) -> int | None:
    """The number a loop frame shows an element by (dot_2 -> 2), None for an element always shown."""
    base = name.split("@")[0]
    tail = base.rsplit("_", 1)
    return int(tail[1]) if len(tail) == 2 and tail[1].isdigit() else None
