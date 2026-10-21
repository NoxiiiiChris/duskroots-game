"""The element portals' models (Blender side of `portal_props.py`).

The user's design (2026-10-20, concept sheet r2 in
`~/Downloads/Inspo/ruins_monuments/element_portals_2026-10-20/`): dungeon
entrances after the alpha release, one per element. Each one is the ruins'
rune gate grown larger: two posts with glyph panels, a lintel and a raised
keystone of the ancients' blue-grey stone on a two-step plinth, about 5 m
wide and 4.5 m tall. The keystone carries the game's own element symbol
(`game/assets/runtime/ui/element_symbols/v1`, written by `portal_props.py`
into `source/tex/sigils.json`), the element grows into the stone as a
material, and the opening holds the element's veil. The Meshy portal pack of
the same day is inspiration only. Each prop stands on its pivot (0, 0),
front towards -y; at most PORTAL_TRIANGLES (the user doubled the props' 10k
for the portals, 2026-10-20).

Shaders do the element colour (user 2026-10-20, "as performant as
possible"): the posts' glyphs are drawn in the key colour (`prop_sets.KEY`,
the crystal mask the prop shader tints, like the rune gate's), and the
opening is one face in `prop_sets.VEIL_KEY`, the `_veil.png` mask the prop
shader fills with the element's animated veil, in the prop's own sprite (one
draw; a separate veil quad would add a draw and its own depth sort). The
keystone's symbol and the veins keep flat glow colours (`portal_props`
lists them as the prop's `glow`). Real light and the stepped animation come
with the placement in the game (the glow rule).
"""
from __future__ import annotations

import json
import math
import random

import prop_sets

STONE_METRES = 2.0
PANEL_METRES = 0.5
JOINT = 0.03
BEVEL = 0.025
ROUGH = 0.01
SECOND_TONE = 0.35        # share of blocks in the darker stone
# Plinth steps from the ground up: (width, depth, height) in metres.
STEPS = ((5.0, 2.5, 0.18), (4.4, 2.0, 0.18))
STEP_STONES = 4
# Posts: side, centre from the middle, base block height, top of the shaft.
POST = 1.0
POST_X = 1.85
POST_FOOT = 0.55
POST_TOP = 3.55
POST_SKIRT = 0.06         # the base block's overhang
FRAME = 0.15              # the glyph panel's stone frame
PANEL_PLATE = 0.02
# Glyphs on the posts' panels (the rune gate's triangle, ring and square at its
# size, user 2026-10-21: clean, not overlapping): circumradius of each shape,
# the outline's width, the centres' spacing and how far they stand out.
GLYPH_RADIUS = {"triangle": 0.29, "ring": 0.25, "square": 0.31}
GLYPH_SIDES = {"triangle": 3, "ring": 16, "square": 4}
GLYPH_TURN = {"triangle": 90.0, "ring": 0.0, "square": 45.0}
GLYPH_LINE = 0.08
GLYPH_PITCH = 0.75
GLYPH_RISE = 0.02
GLYPH_BAR = 0.08
# Lintel: the end blocks' overhang past the posts, their heights, the keystone.
LINTEL_OVERHANG = 0.15
LINTEL_END = 0.72
LINTEL_HAUNCH = 0.82
LINTEL_HAUNCH_X = 1.3
KEYSTONE_HALF = 0.72
KEYSTONE_TOP = 4.6
KEYSTONE_PROUD = 0.08     # how far the keystone stands out of the lintel
SIGIL_PX = 0.05           # one symbol pixel on the keystone (21 px: 1.05 m)
SIGIL_RISE = 0.025
POST_COURSES = 3          # stacked blocks of a post's shaft
DETAIL_CUTS = 2           # face subdivisions of the big blocks (the roughness reads finer)
# Veil: the opening's mask face, its thickness and the free edge to the stone.
VEIL_DEPTH = 0.04
VEIL_GAP = 0.04
PORTAL_TRIANGLES = 20000

PILOT = ("earth", "flame")
# Per element (user picks of 2026-10-20, from sheet r2): the glowing vein
# colour, the symbol's glow, the element's own stone at the feet and its
# crystals (shaded, not glowing).
LOOKS = {
    "earth": {"vein": (246, 176, 74), "sigil": (255, 212, 138), "rock": (82, 70, 64), "crystal": (226, 158, 66)},
    "flame": {"vein": (255, 130, 54), "sigil": (255, 186, 118), "rock": (44, 38, 52), "crystal": (58, 50, 70)},
}
# How much of each element is grown in.
EARTH_VEINS = 9
EARTH_CRYSTALS = (6, 4)   # per foot: outer cluster, inner cluster
FLAME_CRACKS = 12
FLAME_SHARDS = (5, 3)     # per foot: obsidian shards, outer and inner
FOOT_ROCKS = 6
RUBBLE = 3                # loose stones on the plinth per side
VEIN_STEPS = (5, 9)
VEIN_STEP = 0.16
VEIN_BAR = 0.045


def flat_colours() -> dict:
    """The Kit's flat colours: the two shader keys plus every element's own tones."""
    flat = {"glow": prop_sets.KEY, "veil": prop_sets.VEIL_KEY}
    for element, look in LOOKS.items():
        for part, colour in look.items():
            flat[f"{element}_{part}"] = colour
    return flat


def glow_colours(element: str) -> list:
    look = LOOKS[element]
    return [list(look["vein"]), list(look["sigil"])]


def build(pset: prop_sets.PropSet) -> None:
    """Builds the pilot portals and exports the set's GLB with its index."""
    from mathutils import Vector

    from model_kit import Kit, Piece, blob, box_points, crystal, hexa, rng, slab

    kit = Kit(pset.source / "tex", STONE_METRES, flat_colours(), {"panel": PANEL_METRES})
    sigils = json.loads((pset.source / "tex" / "sigils.json").read_text())
    objects = []

    class Build:
        def __init__(self, name: str):
            self.name = name
            self.piece = Piece(kit, f"portals_{name}")
            self.count = 0

        def rnd(self, *key) -> random.Random:
            return rng(self.name, *key)

        def tone(self) -> str:
            self.count += 1
            return "stone_b" if self.rnd("tone", self.count).random() < SECOND_TONE else "stone"

        def block(self, lo, hi, mat=None, **kw) -> None:
            self.count += 1
            kw = {"bevel": BEVEL, "rough": ROUGH, **kw}
            self.piece.add(hexa(box_points(lo, hi), self.rnd("block", self.count), **kw), mat or self.tone())

        def plate(self, pts, y0: float, y1: float, mat: str) -> None:
            self.piece.add(slab(pts, *sorted((y0, y1))), mat)

        def bar(self, a, c, y0: float, y1: float, mat: str, width: float = GLYPH_BAR) -> None:
            """A straight stroke from a to c (x, z) on a face."""
            along = Vector((c[0] - a[0], c[1] - a[1]))
            if along.length < 1e-6:
                return
            across = Vector((-along.y, along.x)).normalized() * width * 0.5
            self.plate([(a[0] - across.x, a[1] - across.y), (c[0] - across.x, c[1] - across.y),
                        (c[0] + across.x, c[1] + across.y), (a[0] + across.x, a[1] + across.y)], y0, y1, mat)

    def plinth(b: Build) -> float:
        z = 0.0
        for k, (width, depth, height) in enumerate(STEPS):
            edges = [-width / 2 + width * i / STEP_STONES for i in range(STEP_STONES + 1)]
            for x0, x1 in zip(edges, edges[1:]):
                b.block((x0 + JOINT / 2, -depth / 2, z), (x1 - JOINT / 2, depth / 2, z + height - JOINT / 2),
                        "stone_b" if k == 0 else None, rough=0.008, cuts=DETAIL_CUTS)
            z += height
        return z

    def outline(b: Build, centre, radius: float, sides: int, turn: float, y0: float, y1: float, mat: str) -> None:
        """A regular polygon's outline as mitred quads (no overlapping strokes)."""
        inner = radius * (1.0 - GLYPH_LINE / (radius * math.cos(math.pi / sides)))
        ring = [math.radians(turn) + math.tau * i / sides for i in range(sides)]
        out = [(centre[0] + radius * math.cos(a), centre[1] + radius * math.sin(a)) for a in ring]
        inn = [(centre[0] + inner * math.cos(a), centre[1] + inner * math.sin(a)) for a in ring]
        for i in range(sides):
            j = (i + 1) % sides
            b.plate([out[i], out[j], inn[j], inn[i]], y0, y1, mat)

    def glyphs(b: Build, x: float, y: float, face: int, low: float, mat: str) -> None:
        """Triangle, ring and square on a post's panel, centred with clear gaps."""
        middle = (low + POST_TOP - FRAME) / 2
        for k, kind in enumerate(("triangle", "ring", "square")):
            z = middle + (1 - k) * GLYPH_PITCH
            outline(b, (x, z), GLYPH_RADIUS[kind], GLYPH_SIDES[kind], GLYPH_TURN[kind], y, y - face * GLYPH_RISE, mat)

    def post(b: Build, side: int, base: float, element: str) -> None:
        cx = side * POST_X
        half = POST / 2
        foot = base + POST_FOOT
        b.block((cx - half - POST_SKIRT, -half - POST_SKIRT, base), (cx + half + POST_SKIRT, half + POST_SKIRT, foot - JOINT),
                "stone_b")
        levels = [foot + (POST_TOP - foot) * i / POST_COURSES for i in range(POST_COURSES + 1)]
        for z0, z1 in zip(levels, levels[1:]):
            b.block((cx - half, -half + 0.06, z0), (cx + half, half - 0.06, z1 - JOINT), cuts=DETAIL_CUTS)
        for face in (-1, 1):
            y_in, y_out = face * (half - 0.06), face * half
            y0, y1 = sorted((y_in, y_out))
            for x0, x1 in ((cx - half, cx - half + FRAME), (cx + half - FRAME, cx + half)):
                b.block((x0, y0, foot), (x1, y1, POST_TOP - JOINT), "stone", bevel=0.012, cuts=0)
            for z0, z1 in ((foot, foot + FRAME), (POST_TOP - JOINT - FRAME, POST_TOP - JOINT)):
                b.block((cx - half + FRAME, y0, z0), (cx + half - FRAME, y1, z1), "stone", bevel=0.012, cuts=0)
            b.plate([(cx - half + FRAME, foot + FRAME), (cx + half - FRAME, foot + FRAME),
                     (cx + half - FRAME, POST_TOP - FRAME), (cx - half + FRAME, POST_TOP - FRAME)],
                    y_in, y_in + face * PANEL_PLATE, "panel")
            glyphs(b, cx, y_in + face * 0.04, face, foot + FRAME, "glow")

    def lintel(b: Build) -> None:
        half = POST / 2
        z = POST_TOP
        ends = POST_X + half + LINTEL_OVERHANG
        for side in (-1, 1):
            x0, x1 = sorted((side * ends, side * LINTEL_HAUNCH_X))
            b.block((x0, -half - 0.03, z), (x1, half + 0.03, z + LINTEL_END), rough=0.015, cuts=DETAIL_CUTS)
            x0, x1 = sorted((side * (LINTEL_HAUNCH_X - JOINT), side * KEYSTONE_HALF))
            b.block((x0, -half, z), (x1, half, z + LINTEL_HAUNCH), rough=0.015, cuts=DETAIL_CUTS)
        b.block((-KEYSTONE_HALF, -half - KEYSTONE_PROUD, z - 0.05), (KEYSTONE_HALF, half + KEYSTONE_PROUD, KEYSTONE_TOP),
                "stone", rough=0.015, cuts=DETAIL_CUTS)

    def sigil(b: Build, element: str) -> None:
        """The element symbol in raised pixels on both keystone faces."""
        rows = sigils[element]["rows"]
        size = sigils[element]["size"]
        centre_z = (POST_TOP + KEYSTONE_TOP) / 2 + 0.05
        half = POST / 2 + KEYSTONE_PROUD
        for face in (-1, 1):
            y = face * half
            for row, x0, x1, lit in rows:
                left = (x0 - size / 2) * SIGIL_PX
                right = (x1 + 1 - size / 2) * SIGIL_PX
                top = centre_z + (size / 2 - row) * SIGIL_PX
                # Lit pixels stand out and glow; the contour is a shallow carved line.
                rise = SIGIL_RISE if lit else SIGIL_RISE * 0.4
                b.plate([(left, top - SIGIL_PX), (right, top - SIGIL_PX), (right, top), (left, top)],
                        y, y + face * rise, f"{element}_sigil" if lit else "panel")

    def opening(base: float) -> tuple:
        inner = POST_X - POST / 2 - VEIL_GAP
        return -inner, inner, base + 0.02, POST_TOP - VEIL_GAP

    def veil(b: Build, base: float) -> None:
        """The opening as one face in the veil key: the shader draws the veil."""
        x0, x1, z0, z1 = opening(base)
        b.plate([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], -VEIL_DEPTH / 2, VEIL_DEPTH / 2, "veil")

    def cluster(b: Build, element: str, centre, count: int, size: tuple, key, sides: int = 5, spread: float = 0.15) -> None:
        crnd = b.rnd("cluster", *key)
        for _ in range(count):
            lean = (crnd.uniform(-0.25, 0.25), crnd.uniform(-0.2, 0.0))
            b.piece.add(crystal((centre[0] + crnd.uniform(-spread, spread), centre[1] + crnd.uniform(-0.1, 0.1), centre[2]),
                                crnd.uniform(*size[:2]), crnd.uniform(*size[2:]), crnd, lean, sides, 0.4),
                        f"{element}_crystal")

    def feet(b: Build, element: str, base: float, counts: tuple, size: tuple, sides: int) -> None:
        for side in (-1, 1):
            cx = side * POST_X
            for k, (count, at) in enumerate(zip(counts, (side * (POST / 2 + 0.25), -side * (POST / 2 - 0.1)))):
                cluster(b, element, (cx + at, -POST / 2 - 0.2, base), count, size, (side, k), sides)

    def earth(b: Build, base: float) -> None:
        veins(b, "earth", base, EARTH_VEINS)
        feet(b, "earth", base, EARTH_CRYSTALS, (0.06, 0.09, 0.45, 0.9), 5)
        foot_rocks(b, "earth", base)

    def flame(b: Build, base: float) -> None:
        veins(b, "flame", base, FLAME_CRACKS)
        feet(b, "flame", base, FLAME_SHARDS, (0.07, 0.11, 0.3, 0.65), 4)
        foot_rocks(b, "flame", base)

    def vein_fields(base: float) -> list:
        """Where veins may run (x0, x1, z0, z1, face y): the posts' outer frame
        stripes, the lintel's end blocks and the upper step, never the glyph
        panels or the keystone's symbol."""
        half = POST / 2
        fields = []
        for side in (-1, 1):
            outer = side * (POST_X + half)
            x0, x1 = sorted((outer, outer - side * FRAME))
            fields.append((x0 + 0.02, x1 - 0.02, base + POST_FOOT, POST_TOP - 0.05, -half - 0.001))
            x0, x1 = sorted((side * (POST_X + half + LINTEL_OVERHANG), side * LINTEL_HAUNCH_X))
            fields.append((x0 + 0.05, x1 - 0.05, POST_TOP + 0.08, POST_TOP + LINTEL_END - 0.08, -half - 0.031))
        fields.append((-STEPS[1][0] / 2 + 0.1, STEPS[1][0] / 2 - 0.1, base - STEPS[1][2] + 0.03, base - 0.03,
                       -STEPS[1][1] / 2 - 0.001))
        return fields

    def veins(b: Build, element: str, base: float, count: int) -> None:
        """Glowing veins wandering inside their fields (vein_fields)."""
        rnd = b.rnd("veins")
        fields = vein_fields(base)
        for k in range(count):
            x0, x1, z0, z1, y = fields[k % len(fields)]
            x, z = rnd.uniform(x0, x1), rnd.uniform(z0, z1)
            points = [(x, z)]
            for _ in range(rnd.randint(*VEIN_STEPS)):
                angle = rnd.uniform(0.0, math.tau)
                x = min(x1, max(x0, x + math.cos(angle) * VEIN_STEP * 0.6))
                z = min(z1, max(z0, z + math.sin(angle) * VEIN_STEP))
                points.append((x, z))
            for a, c in zip(points, points[1:]):
                b.bar(a, c, y - 0.012, y + 0.006, f"{element}_vein", VEIN_BAR)

    def foot_rocks(b: Build, element: str, base: float) -> None:
        for side in (-1, 1):
            rnd = b.rnd("rocks", side)
            for i in range(FOOT_ROCKS):
                x = side * (POST_X + rnd.uniform(-0.9, 0.9))
                y = -STEPS[1][1] / 2 + rnd.uniform(-0.15, 0.25)
                radius = rnd.uniform(0.14, 0.26)
                b.piece.add(blob((x, y, base + radius * 0.3), radius, rnd, 0.22, (1.1, 0.9, 0.7), 2), f"{element}_rock")
            for i in range(RUBBLE):
                x = side * rnd.uniform(POST_X - 0.6, POST_X + 0.9)
                y = -STEPS[1][1] / 2 - rnd.uniform(0.05, 0.25)
                s = rnd.uniform(0.12, 0.2)
                b.block((x - s, y - s, 0.0), (x + s, y + s, s * 1.2), "stone_b", rough=0.02)

    for element in PILOT:
        b = Build(element)
        base = plinth(b)
        for side in (-1, 1):
            post(b, side, base, element)
        lintel(b)
        sigil(b, element)
        veil(b, base)
        (earth if element == "earth" else flame)(b, base)
        objects.append(b.piece.finish())
    index = kit.export(pset.glb, pset.source / "portals_split.json", objects, PORTAL_TRIANGLES)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
