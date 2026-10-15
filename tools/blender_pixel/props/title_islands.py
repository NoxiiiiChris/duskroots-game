"""The title scene's floating islands (user 2026-10-15: the islands of the
title's ChatGPT mockup rebuilt in Blender for depth). Blender side of
`title_props.py`, called from `title_models.build`; the tables here are
plain data, so the set tool reads the colours without Blender.

An island is a grassy slab over a hanging mass of basalt-like rock spikes,
deepest under its middle; runes glow on some front spikes. On top stand
conifers (the woodland set's conifer, scaled down), cottages with lit
windows and ruins; a waterfall pours over the front edge. The right island
carries an aqueduct out to the left on piers that hang on rock clumps of
their own. Background models in miniature metres: they stand far behind
the altar. Pivot (0, 0) is the island's middle, front towards -y.
"""
from __future__ import annotations

import math

# Colours of the non-stone parts (sRGB): grass and roof are patterns
# (title_props writes them), the rest flat. Windows and water keep theirs
# unlit (title_props: glow colours); the water's pixels are what the title
# lets flow, its light streaks running down. Needles stay off the glow edge
# hues (prop_sets.EDGE_HUE).
GRASS = (50, 44, 92)
ROOF = (46, 38, 74)
NEEDLES = ((34, 44, 78), (28, 36, 66), (48, 60, 98))
BARK = (44, 34, 46)
WINDOW = (255, 186, 96)
WATER = (156, 132, 240)
WATER_LIGHT = (206, 192, 255)
FLATS = {"needle": NEEDLES[0], "needle_b": NEEDLES[1], "needle_c": NEEDLES[2], "bark_dark": BARK,
         "window": WINDOW, "water": WATER, "water_light": WATER_LIGHT}
PATTERN_METRES = {"grass": 1.0, "roof": 0.5}

SLAB = 0.35               # the ground slab's thickness over the spikes (m)
GRASS_H = 0.05
GRASS_INSET = 0.12        # the grass stays this far inside the slab's rim
SPACING = 0.5             # hanging spikes stand this far apart
SPIKE_R = 0.62            # a spike's radius as a share of the spacing
SPIKE_SIDES = 6
# A spike's profile: (share of its length, share of its radius) per ring;
# the tip follows the last ring.
SPIKE_PROFILE = ((0.0, 1.0), (0.55, 0.8), (0.85, 0.42))
SPIKE_JITTER = 0.04
EDGE_SHARE = 0.2          # a spike at the rim hangs this share of the island's depth
INNER_REACH = 1.2         # spikes this far inside the rim hang the full depth
RIM_TOP = 0.04            # rim spikes stand this high over the ground
GLYPH_BAR = 0.06
GLYPH_RAISE = 0.025       # a glyph stands this far out of its face
GLYPH_SINK = 0.03
RUNE_SPAN = (0.12, 0.5)   # a spike rune runs over this share of the spike's length
RUNE_WIDTH = 0.34
# Conifers: the woodland set's slim conifer (height, radius, tiers, first
# bough), scaled to each tree's height.
CONIFER = (6.2, 1.0, 11, 2.1)
SHRUB = (0.14, 0.24)      # shrub radius range
SHRUBS = 7
# Cottages: wall block, roof (overhang, rise, slab), chimney, openings.
ROOF_OVER = 0.14
ROOF_RISE = 0.62
ROOF_SLAB = 0.07
CHIMNEY = 0.18
WINDOW_SIZE = (0.2, 0.24)
WINDOW_SILL = 0.38
DOOR_SIZE = (0.24, 0.5)
OPENING = 0.03            # windows and doors stand this far out of the wall
# Gates and towers: course height, arch ring, merlons, window slit.
COURSE = 0.42
ARCH_RING = 0.26
ARCH_STONES = 5
MERLON = 0.3              # share of a tower's side
SLIT = (0.1, 0.34)
# The waterfall: the sheet's thickness, how far it falls below the island
# before it breaks up, the stream on the ground behind the edge, the light
# streaks on the sheet (count, width, length range), the broken pieces and
# drops at its foot (count, the reach they scatter over).
FALL_SHEET = 0.05
FALL_BELOW = 0.9
STREAM = 0.9
STREAKS = (14, 0.06, (0.25, 0.7))
BREAKUP = (7, 1.2)
DROPS = 10
DROP = 0.06
FRAGMENT_TOP = 0.35       # a fragment's upper point as a share of its length
# The aqueduct: deck (bottom, top), parapet height and thickness, pier width,
# the deck's blocks, a pier's rock clump (spikes, radius, length range).
DECK = (-0.15, 0.12)
PARAPET = (0.12, 0.12)
PIER_W = 0.42
DECK_BLOCK = 0.9
CLUMP = (5, 0.26, (0.8, 2.0))
SPANDREL = (0.35, 0.75)   # a spandrel's reach and its foot, as shares of the arch's outer radius

ISLANDS = {
    # The waterfall island: cottage and conifers on the left, a broken arch,
    # a tower and a small gate on the right, the fall in front of the ruins.
    "island_left": {
        "outline": [(-3.5, -0.6), (-2.6, -1.4), (-0.8, -1.7), (1.2, -1.6), (2.9, -1.2), (3.6, -0.2), (3.2, 1.0),
                    (1.4, 1.6), (-0.9, 1.7), (-2.8, 1.2)],
        "hang": 4.4,
        "trees": [(-3.0, 0.3, 1.9), (-2.4, 1.0, 2.6), (-1.6, 1.3, 3.0), (-0.4, 1.3, 2.2), (-2.9, -0.6, 1.5),
                  (3.0, 0.5, 2.0), (2.3, 1.3, 1.7)],
        "cottages": [(-1.1, -0.3, 1.5, 1.1, 0.9)],
        "gates": [(0.55, 0.3, 0.9, 0.36, 1.7, "whole", "diamond"), (2.85, -0.1, 0.5, 0.26, 1.1, "broken", None)],
        "towers": [(1.75, 0.55, 0.75, 2.8)],
        "fall": (1.55, 0.28),
        "runes": [(-2.3, "cross"), (-0.6, "diamond"), (2.6, "diamond"), (0.6, "star")],
        "fragments": [(-2.6, -1.3, -2.7, 0.22, 0.6), (0.3, -1.4, -3.7, 0.18, 0.5), (2.4, -1.3, -2.9, 0.15, 0.4),
                      (-1.2, -1.5, -4.0, 0.12, 0.35)],
    },
    # The aqueduct island: two cottages, a tall broken gate behind them,
    # conifers round them, the fall where the aqueduct meets the island.
    "island_right": {
        "outline": [(-1.8, -0.9), (-0.6, -1.5), (1.2, -1.6), (2.7, -1.1), (3.2, 0.0), (2.8, 1.1), (1.2, 1.6),
                    (-0.6, 1.5), (-1.7, 0.8)],
        "hang": 3.9,
        "trees": [(2.7, 0.4, 2.4), (2.2, 1.2, 2.9), (0.2, 1.3, 2.6), (-0.9, 1.0, 2.0), (3.0, -0.5, 1.6)],
        "cottages": [(0.35, -0.3, 1.5, 1.1, 1.0), (1.95, -0.75, 1.0, 0.8, 0.7)],
        "gates": [(1.3, 0.85, 0.7, 0.36, 3.0, "tall", "cross")],
        "towers": [],
        "fall": (-0.75, 0.26),
        "runes": [(0.4, "diamond"), (2.2, "cross")],
        "fragments": [(0.9, -1.4, -3.4, 0.16, 0.45), (2.6, -1.0, -2.7, 0.2, 0.55), (-3.0, -0.4, -2.6, 0.14, 0.4)],
        # Deck from x_end to x_start at depth y (width), the piers' x and their foot.
        "aqueduct": {"x_end": -6.5, "x_start": -1.2, "y": -0.2, "width": 0.8, "piers": [-1.9, -3.3, -4.7, -6.1],
                     "foot": -1.5, "glyphs": ["diamond", "cross", "diamond", "star"]},
    },
}


def inside(point: tuple, outline: list) -> bool:
    x, y = point
    hit = False
    for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            hit = not hit
    return hit


def to_edge(point: tuple, outline: list) -> float:
    """The distance from a point to the outline."""
    best = math.inf
    px, py = point
    for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
        dx, dy = x1 - x0, y1 - y0
        t = max(0.0, min(1.0, ((px - x0) * dx + (py - y0) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(px - x0 - t * dx, py - y0 - t * dy))
    return best


def front_y(x: float, outline: list) -> float:
    """The outline's front (lowest y) at x."""
    ys = [y0 + (x - x0) * (y1 - y0) / (x1 - x0)
          for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]) if (x0 <= x < x1) or (x1 <= x < x0)]
    return min(ys)


def build(ctx) -> None:
    """Builds every island into `ctx.Build` models (ctx: Build, turn,
    flat_poly, glyphs from `title_models.build`)."""
    import bmesh
    from mathutils import Vector

    import model_kit as mk
    import tree_models

    Build, turn, flat_poly, glyphs = ctx.Build, ctx.turn, ctx.flat_poly, ctx.glyphs

    class Placed:
        """Hands a builder's parts to a Build, scaled and moved to a spot."""

        def __init__(self, b, at: tuple, scale: float):
            self.b, self.at, self.scale = b, Vector(at), scale

        def add(self, part, mat: str) -> None:
            for v in part.verts:
                v.co = v.co * self.scale + self.at
            self.b.add(part, mat)

    def spike(b, cx: float, cy: float, top: float, length: float, radius: float, spin: float | None = None,
              jitter: float = SPIKE_JITTER):
        rnd = b.rnd("spike", round(cx, 2), round(cy, 2), round(top, 2))
        spin = rnd.uniform(0.0, math.tau / SPIKE_SIDES) if spin is None else spin
        part = bmesh.new()
        rings = []
        for share, scale in SPIKE_PROFILE:
            z = top - length * share
            j = jitter if share else 0.0
            rings.append([part.verts.new((cx + radius * scale * math.cos(spin + math.tau * i / SPIKE_SIDES) + rnd.uniform(-j, j),
                                          cy + radius * scale * math.sin(spin + math.tau * i / SPIKE_SIDES) + rnd.uniform(-j, j),
                                          z + rnd.uniform(-j, j)))
                          for i in range(SPIKE_SIDES)])
        tip = part.verts.new((cx + rnd.uniform(-0.05, 0.05), cy + rnd.uniform(-0.05, 0.05), top - length))
        part.faces.new(rings[0])
        for low, high in zip(rings[1:], rings):
            for i in range(SPIKE_SIDES):
                j = (i + 1) % SPIKE_SIDES
                part.faces.new((high[i], high[j], low[j], low[i]))
        for i in range(SPIKE_SIDES):
            part.faces.new((rings[-1][i], rings[-1][(i + 1) % SPIKE_SIDES], tip))
        bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
        b.add(part, b.tone())
        return part

    def glyph(b, name: str, cx: float, z_top: float, width: float, height: float, face_y) -> None:
        """A rune's strokes standing out of a face; face_y(z) is the face's y at z."""
        for k, ((ax, ay), (qx, qy)) in enumerate(glyphs[name]):
            p = (cx - width / 2 + ax * width, z_top - ay * height)
            q = (cx - width / 2 + qx * width, z_top - qy * height)
            dx, dz = q[0] - p[0], q[1] - p[1]
            length = math.hypot(dx, dz) or 1.0
            nx, nz = -dz / length * GLYPH_BAR / 2, dx / length * GLYPH_BAR / 2
            corners = [(p[0] + nx, p[1] + nz), (q[0] + nx, q[1] + nz), (q[0] - nx, q[1] - nz), (p[0] - nx, p[1] - nz)]
            front = [(x, face_y(z) - GLYPH_RAISE, z) for x, z in corners]
            back = [(x, face_y(z) + GLYPH_SINK, z) for x, z in corners]
            b.add(mk.hexa(front + back, b.rnd("glyph", name, k), bevel=0.0, rough=0.0, cuts=0), "glow")

    def block(b, lo: tuple, hi: tuple, mat=None, bevel: float = 0.03, rough: float = 0.015):
        return b.shape(mk.box_points(lo, hi), mat, bevel=bevel, rough=rough)

    def courses(b, x: float, y: float, half_x: float, half_y: float, z0: float, z1: float) -> None:
        z = z0
        while z < z1 - 0.05:
            top = min(z1, z + COURSE)
            block(b, (x - half_x, y - half_y, z), (x + half_x, y + half_y, top - 0.02))
            z = top

    def ground(b, outline: list, hang: float) -> list:
        """The slab, the grass and the spikes under them; returns the rim spikes' spots."""
        b.add(flat_poly(outline, -SLAB, 0.0), "stone_b")
        cx = sum(x for x, _ in outline) / len(outline)
        cy = sum(y for _, y in outline) / len(outline)
        grass = []
        for x, y in outline:
            d = math.hypot(x - cx, y - cy) or 1.0
            grass.append((x - (x - cx) / d * GRASS_INSET, y - (y - cy) / d * GRASS_INSET))
        b.add(flat_poly(grass, -0.01, GRASS_H), "grass")
        rnd = b.rnd("grid")
        xs = [x for x, _ in outline]
        ys = [y for _, y in outline]
        row, y = 0, min(ys)
        while y <= max(ys):
            x = min(xs) + (SPACING / 2 if row % 2 else 0.0)
            while x <= max(xs):
                spot = (x + rnd.uniform(-0.12, 0.12) * SPACING, y + rnd.uniform(-0.12, 0.12) * SPACING)
                if inside(spot, outline) and to_edge(spot, outline) > SPACING * 0.5:
                    depth = min(1.0, to_edge(spot, outline) / INNER_REACH)
                    length = hang * (EDGE_SHARE + (1.0 - EDGE_SHARE) * depth) * rnd.uniform(0.75, 1.12)
                    spike(b, spot[0], spot[1], -SLAB + 0.05, length, SPACING * SPIKE_R * rnd.uniform(0.85, 1.1))
                x += SPACING
            y += SPACING * 0.87
            row += 1
        rim = []
        for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
            steps = max(1, round(math.hypot(x1 - x0, y1 - y0) / (SPACING * 0.9)))
            rim += [(x0 + (x1 - x0) * k / steps, y0 + (y1 - y0) * k / steps) for k in range(steps)]
        return rim

    def rim_spikes(b, rim: list, hang: float, skip) -> None:
        rnd = b.rnd("rim")
        for x, y in rim:
            if skip(x):
                continue
            length = hang * EDGE_SHARE * rnd.uniform(0.6, 1.5) + SLAB
            spike(b, x, y, RIM_TOP * rnd.uniform(0.0, 1.0), length, SPACING * SPIKE_R * rnd.uniform(0.9, 1.15))

    def runes(b, outline: list, hang: float, marks: list) -> None:
        """Glyph spikes just inside the front rim, whose front face looks at the camera."""
        for k, (x, name) in enumerate(marks):
            y = front_y(x, outline) + SPACING * 0.35
            length = hang * (EDGE_SHARE + 0.35) * b.rnd("rune", k).uniform(0.9, 1.1)
            radius = SPACING * SPIKE_R * 1.15
            top = -SLAB + 0.05
            spike(b, x, y, top, length, radius, spin=0.0, jitter=0.0)
            mid_share, mid_scale = SPIKE_PROFILE[1]

            def face_y(z: float, y=y, top=top, length=length, radius=radius) -> float:
                t = min(1.0, (top - z) / (length * mid_share))
                return y - math.cos(math.pi / SPIKE_SIDES) * radius * (1.0 - t * (1.0 - mid_scale))
            z0 = top - length * RUNE_SPAN[0]
            glyph(b, name, x, z0, RUNE_WIDTH, length * (RUNE_SPAN[1] - RUNE_SPAN[0]), face_y)

    def conifer(b, k: int, x: float, y: float, height: float) -> None:
        tree_models.conifer(Placed(b, (x, y, 0.0), height / CONIFER[0]), mk.rng(b.name, "tree", k), *CONIFER,
                            ("needle", "needle_b", "needle_c"))

    def shrubs(b, outline: list) -> None:
        rnd = b.rnd("shrubs")
        xs = [x for x, _ in outline]
        ys = [y for _, y in outline]
        placed = 0
        while placed < SHRUBS:
            spot = (rnd.uniform(min(xs), max(xs)), rnd.uniform(min(ys), max(ys)))
            if inside(spot, outline) and to_edge(spot, outline) > 0.25:
                r = rnd.uniform(*SHRUB)
                b.add(mk.blob((spot[0], spot[1], r * 0.4), r, rnd, rough=0.2, squash=(1.0, 1.0, 0.6), detail=1),
                      rnd.choice(("needle", "needle_b")))
                placed += 1

    def roof_slab(b, x0: float, x1: float, ya: float, za: float, yb: float, zb: float) -> None:
        dy, dz = yb - ya, zb - za
        length = math.hypot(dy, dz)
        ny, nz = (-dz / length, dy / length) if dy > 0 else (dz / length, -dy / length)
        low = [(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)]
        b.add(mk.hexa(low + [(x, y + ny * ROOF_SLAB, z + nz * ROOF_SLAB) for x, y, z in low], b.rnd("roof", x0, ya),
                      bevel=0.01, rough=0.01, cuts=1), "roof")

    def gable(b, x0: float, x1: float, y0: float, y1: float, z0: float, rise: float) -> None:
        part = flat_poly([(y0, z0), (y1, z0), ((y0 + y1) / 2, z0 + rise)], x0, x1)
        for v in part.verts:
            v.co = Vector((v.co.z, v.co.x, v.co.y))
        bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
        b.add(part, "stone_b")

    def cottage(b, x: float, y: float, width: float, depth: float, wall: float) -> None:
        x0, x1, y0, y1 = x - width / 2, x + width / 2, y - depth / 2, y + depth / 2
        block(b, (x0, y0, 0.0), (x1, y1, wall), "stone_b", bevel=0.02, rough=0.01)
        gable(b, x0 + 0.01, x1 - 0.01, y0, y1, wall, ROOF_RISE * depth / 1.1)
        ridge = wall + ROOF_RISE * depth / 1.1
        roof_slab(b, x0 - ROOF_OVER, x1 + ROOF_OVER, y0 - ROOF_OVER, wall - 0.05, y, ridge)
        roof_slab(b, x0 - ROOF_OVER, x1 + ROOF_OVER, y1 + ROOF_OVER, wall - 0.05, y, ridge)
        cx = x0 + width * 0.72
        block(b, (cx - CHIMNEY / 2, y + 0.05, wall), (cx + CHIMNEY / 2, y + 0.05 + CHIMNEY, ridge + 0.22), "stone")
        ww, wh = WINDOW_SIZE
        for wx in (x - width * 0.3, x + width * 0.3):
            block(b, (wx - ww / 2, y0 - OPENING, WINDOW_SILL), (wx + ww / 2, y0 + 0.01, WINDOW_SILL + wh), "window", 0.0, 0.0)
        dw, dh = DOOR_SIZE
        block(b, (x - dw / 2, y0 - OPENING, 0.0), (x + dw / 2, y0 + 0.01, dh), "window", 0.0, 0.0)
        block(b, (x1 - 0.01, y - ww / 2, WINDOW_SILL), (x1 + OPENING, y + ww / 2, WINDOW_SILL + wh), "window", 0.0, 0.0)

    def gate(b, x: float, y: float, span: float, leg: float, height: float, state: str, mark) -> None:
        for side in (-1, 1):
            lx = x + side * (span / 2 + leg / 2)
            top = height + (0.9 if state == "tall" and side < 0 else 0.0)
            courses(b, lx, y, leg / 2, leg / 2, 0.0, top)
        rnd = b.rnd("gate", x)
        last = ARCH_STONES - (2 if state == "broken" else 0)
        for i in range(last):
            a0 = math.pi * i / ARCH_STONES + 0.01
            a1 = math.pi * (i + 1) / ARCH_STONES - 0.01
            outer = span / 2 + ARCH_RING + rnd.uniform(-0.02, 0.03)
            b.shape(mk.arc_points(span / 2, outer, a0, a1, y - leg / 2, y + leg / 2, True, (x, 0.0, height)), rough=0.012)
        if state == "broken":
            mk.cut(b.parts[-1][0], (x + span * 0.2, y, height + span * 0.4), (0.8, 0.0, 0.6))
        if mark:
            lx = x - (span / 2 + leg / 2)
            glyph(b, mark, lx, height * 0.62, leg * 0.7, height * 0.3, lambda z, y=y: y - leg / 2)

    def tower(b, x: float, y: float, size: float, height: float) -> None:
        courses(b, x, y, size / 2, size / 2, 0.0, height)
        m = size * MERLON
        for sx in (-1, 1):
            for sy in (-1, 1):
                mx, my = x + sx * (size - m) / 2, y + sy * (size - m) / 2
                block(b, (mx - m / 2, my - m / 2, height), (mx + m / 2, my + m / 2, height + m))
        sw, sh = SLIT
        block(b, (x - sw / 2, y - size / 2 - 0.02, height * 0.62), (x + sw / 2, y - size / 2 + 0.01, height * 0.62 + sh),
              "panel", 0.0, 0.0)

    def fall(b, outline: list, hang: float, x: float, width: float) -> None:
        edge = front_y(x, outline)
        b.add(flat_poly([(x - width / 2, edge - 0.05), (x + width / 2, edge - 0.05), (x + width / 2, edge + STREAM),
                         (x - width / 2, edge + STREAM)], 0.0, GRASS_H + 0.015), "water")
        bottom = -(hang + FALL_BELOW)
        front = edge - 0.2 - FALL_SHEET
        block(b, (x - width / 2, front, bottom), (x + width / 2, edge - 0.2, GRASS_H + 0.01), "water", 0.0, 0.0)
        block(b, (x - width / 2, edge - 0.2, GRASS_H - 0.03), (x + width / 2, edge - 0.04, GRASS_H + 0.01), "water", 0.0, 0.0)
        rnd = b.rnd("fall")
        count, streak, (shortest, longest) = STREAKS
        for _ in range(count):
            sx, length = rnd.uniform(x - width / 2, x + width / 2 - streak), rnd.uniform(shortest, longest)
            top = rnd.uniform(bottom + length, GRASS_H)
            block(b, (sx, front - 0.012, top - length), (sx + streak, front + 0.005, top), "water_light", 0.0, 0.0)
        pieces, reach = BREAKUP
        for k in range(pieces):
            share = (k + 1) / (pieces + 1)
            z = bottom - share * reach
            length = (1.0 - share) * 0.35 + 0.05
            w = width * (1.0 - share * 0.6) * rnd.uniform(0.4, 0.8)
            px = x + rnd.uniform(-width / 2, width / 2 - w)
            block(b, (px, front, z - length), (px + w, edge - 0.2, z), rnd.choice(("water", "water_light")), 0.0, 0.0)
        for _ in range(DROPS):
            dx, dz = rnd.uniform(-width * 0.8, width * 0.8), bottom - rnd.uniform(0.2, reach * 1.3)
            block(b, (x + dx, front, dz), (x + dx + DROP, front + DROP, dz + DROP * 1.5),
                  rnd.choice(("water", "water_light")), 0.0, 0.0)

    def fragments(b, items: list) -> None:
        """Loose rocks under the island: a spike down, a shorter point up."""
        for x, y, z, radius, length in items:
            spike(b, x, y, z, length, radius)
            spike(b, x, y, z, -length * FRAGMENT_TOP, radius)

    def aqueduct(b, spec: dict) -> None:
        x_end, x_start, y, width = spec["x_end"], spec["x_start"], spec["y"], spec["width"]
        y0, y1 = y - width / 2, y + width / 2
        bottom, top = DECK
        count = max(1, math.ceil((x_start - x_end) / DECK_BLOCK))
        size = (x_start - x_end) / count
        for i in range(count):
            part = block(b, (x_end + i * size, y0, bottom), (x_end + (i + 1) * size - 0.02, y1, top))
            if i == 0:
                mk.cut(part, (x_end + size * 0.35, y, top), (-0.7, 0.15, 0.7))
        ph, pt = PARAPET
        for edge in (y0, y1 - pt):
            for i in range(1, count):
                block(b, (x_end + i * size + 0.03, edge, top), (x_end + (i + 1) * size - 0.05, edge + pt, top + ph))
        piers, foot = spec["piers"], spec["foot"]
        half = width / 2 * 1.04
        for k, px in enumerate(piers):
            courses(b, px, y, PIER_W / 2, half, foot, bottom)
            block(b, (px - PIER_W * 0.75, y - half * 1.15, foot - 0.18), (px + PIER_W * 0.75, y + half * 1.15, foot + 0.02))
            rnd = b.rnd("clump", k)
            count_c, radius, (shortest, longest) = CLUMP
            for c in range(count_c):
                a = math.tau * c / count_c + rnd.uniform(-0.4, 0.4)
                spike(b, px + math.cos(a) * radius * 0.9, y + math.sin(a) * radius * 0.9, foot - 0.1,
                      rnd.uniform(shortest, longest), radius * rnd.uniform(0.8, 1.1))
            spike(b, px, y, foot - 0.1, longest * 1.15, radius * 1.2)
            mark = spec["glyphs"][k]
            glyph(b, mark, px, foot + (bottom - foot) * 0.78, PIER_W * 0.7, (bottom - foot) * 0.5, lambda z, y=y: y - half)
        for right, left in zip(piers, piers[1:]):
            mid = (right + left) / 2
            inner = (right - left - PIER_W) / 2
            outer = inner + ARCH_RING
            spring = bottom - outer
            for i in range(ARCH_STONES):
                a0 = math.pi * i / ARCH_STONES + 0.01
                a1 = math.pi * (i + 1) / ARCH_STONES - 0.01
                b.shape(mk.arc_points(inner, outer, a0, a1, y0, y1, True, (mid, 0.0, spring)), rough=0.012)
            # The spandrels: from each pier's face inwards, over the ring's back.
            reach = outer * SPANDREL[0]
            for side in (-1, 1):
                face = mid + side * inner
                block(b, (min(face, face - side * reach), y0 + 0.02, spring + outer * SPANDREL[1]),
                      (max(face, face - side * reach), y1 - 0.02, bottom - 0.01))

    for name, spec in ISLANDS.items():
        b = Build(name)
        outline, hang = spec["outline"], spec["hang"]
        rim = ground(b, outline, hang)
        fx, fw = spec["fall"]
        rim_spikes(b, rim, hang, lambda x: abs(x - fx) < fw / 2 + 0.15)
        runes(b, outline, hang, spec["runes"])
        for k, (x, y, height) in enumerate(spec["trees"]):
            conifer(b, k, x, y, height)
        shrubs(b, outline)
        for item in spec["cottages"]:
            cottage(b, *item)
        for item in spec["gates"]:
            gate(b, *item)
        for item in spec["towers"]:
            tower(b, *item)
        fall(b, outline, hang, fx, fw)
        fragments(b, spec["fragments"])
        if "aqueduct" in spec:
            aqueduct(b, spec["aqueduct"])
        b.finish()
