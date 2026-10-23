"""The element portals' models (Blender side of `portal_props.py`).

The user's design (2026-10-20, concept sheet r2 in
`~/Downloads/Inspo/ruins_monuments/element_portals_2026-10-20/`): dungeon
entrances after the alpha release, one per element. Each one is the ruins'
rune gate grown larger: two posts with glyph panels, a lintel and a raised
keystone of the ancients' blue-grey stone on a two-step plinth, about 5 m
wide and 4.75 m tall. The keystone carries the game's own element symbol
(`game/assets/runtime/ui/element_symbols/v1`, pasted 1:1 by the post as a
`decal`, the detail of the title book's symbols), the element grows into the stone as a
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
KEYSTONE_TOP = 4.75
KEYSTONE_PROUD = 0.08     # how far the keystone stands out of the lintel
# The keystone's symbol is the UI's own pixel symbol, pasted 1:1 by the post
# (prop_sets `decal`, user 2026-10-21: the book's detail); the model only
# marks its centre with a small DECAL_KEY plate.
SIGIL_MARK = 0.3
SIGIL_RISE = 0.01
POST_COURSES = 3          # stacked blocks of a post's shaft
DETAIL_CUTS = 2           # face subdivisions of the big blocks (the roughness reads finer)
# Veil: the opening's mask face, its thickness and the free edge to the stone.
VEIL_DEPTH = 0.04
VEIL_GAP = 0.04
PORTAL_TRIANGLES = 20000

ELEMENTS = ("earth", "flame", "nature", "water", "frost", "sun", "moon", "star")
# No element colour may look like a shader key (prop_sets.is_key, key_edge,
# is_veil): the post would take it for a glyph or veil pixel (2026-10-21: the
# first water blue lay in key_edge's hue range and lost its drips);
# portal_props checks it before every build and test_portal_props too.
# Per element (user picks of 2026-10-20, from sheet r2): `vein` (where an
# element has them) the glowing lines, kept flat by the C+ post; the rest are
# the element's own shaded materials (its stone at the feet, crystals, roots,
# shells, snow, straw).
LOOKS = {
    "earth": {"vein": (246, 176, 74), "rock": (82, 70, 64), "crystal": (206, 132, 48)},
    "flame": {"vein": (255, 130, 54), "rock": (44, 38, 52), "crystal": (58, 50, 70)},
    "nature": {"rock": (70, 72, 62), "root": (128, 92, 62), "moss": (104, 158, 76),
               "flower": (244, 240, 222)},
    "water": {"vein": (116, 168, 248), "rock": (52, 62, 76), "shell": (236, 222, 200),
              "weed": (72, 140, 84)},
    "frost": {"rock": (88, 100, 118), "crystal": (186, 212, 240), "snow": (232, 240, 248)},
    "sun": {"vein": (244, 198, 94), "rock": (150, 132, 104), "straw": (196, 170, 96)},
    "moon": {"rock": (84, 86, 104), "vine": (112, 146, 128), "flower": (240, 234, 255)},
    "star": {"vein": (196, 156, 255), "rock": (42, 44, 48), "crystal": (172, 118, 248)},
}
# How much of each element is grown in.
EARTH_VEINS = 16
EARTH_CRYSTALS = (9, 6)   # per foot: outer cluster, inner cluster
FLAME_CRACKS = 20
FLAME_SHARDS = (8, 5)     # per foot: obsidian shards, outer and inner
FOOT_ROCKS = 8
RUBBLE = 3                # loose stones on the plinth per side
STAR_VEINS = 16
STAR_SHARDS = (8, 5)
FROST_CRYSTALS = (9, 6)
LINTEL_CLUSTER = 6        # frost and star: crystals on each lintel end
ICICLES = 14               # frost: hanging from the lintel's underside per side
SNOW_CAPS = 9
ROOTS = 5                 # nature: roots climbing each post's outer edge
MOSS_PADS = 12
FLOWERS = 30
HANGING_VINES = 3         # nature: vines down each side of the opening
MOON_VINES = 3            # moon: vines winding up each post's outer edge
MOON_FLOWERS = 30
SHELLS = 10                # water: shells per post foot
BARNACLES = 20
WEEDS = 9
DRIPS = 12                 # water: glowing drips under the lintel per side
DRIP_BAR = 0.06
ROOT_RADIUS = 0.14        # nature: a root's radius at its foot
VINE_RADIUS = 0.06        # moon
BLOSSOM = 0.075           # nature and moon: one blossom's radius
# C+ material colours a portal keeps apart: its stone tones, every own colour
# of its element and the keystone symbol (the default 6 let the stone take the
# vines' or the straw's tones, and the star's violet took the stone's light
# blotches).
# The decor's materials with a pixel pattern (user 2026-10-21: flat decor
# looked too smooth), by kind (portal_props writes them); veins stay flat for
# their glow; crystals take upright facet streaks (user 2026-10-21: the glowing
# flat earth and star crystals looked too smooth, so no crystal glows flat any
# more); blossoms and the thin sea weed are too small for one (a patterned
# weed also lost its green in the C+ clusters).
TEXTURED = {"rock": "stone", "snow": "stone", "root": "bark", "shell": "bark", "straw": "bark",
            "moss": "leaf", "vine": "leaf", "crystal": "facet"}
DECOR_METRES = 1.0
# Parts that glow flat besides the veins (none since 2026-10-21; the shader's
# real light makes the crystals shine when the portals are placed).
GLOWING: dict[str, tuple] = {}
STONE_CLUSTERS = 4        # stone, second stone, panel and the stone pattern's light blotches
SYMBOL_CLUSTERS = 1
# Median cut puts the star's light violet into one box with the light stone
# unless it gets more colours (checked on the render, 2026-10-21; more for
# every portal took the water weed's teal instead).
EXTRA_CLUSTERS = {"star": 2}
PEBBLES = 7               # earth: amber pebbles on the plinth per side
EMBERS = 8                # flame and star: glowing specks among the foot rocks per side
STRAW_TUFTS = 7           # sun: dry grass tufts per post foot
VEIN_STEPS = (5, 9)
VEIN_STEP = 0.16
VEIN_BAR = 0.045


def flat_colours() -> dict:
    """The Kit's flat colours: the shader keys plus the element tones without a
    pattern (veins, crystals, blossoms); the others are patterns (TEXTURED)."""
    flat = {"glow": prop_sets.KEY, "veil": prop_sets.VEIL_KEY, "decal": prop_sets.DECAL_KEY}
    for element, look in LOOKS.items():
        for part, colour in look.items():
            if part not in TEXTURED:
                flat[f"{element}_{part}"] = colour
    return flat


def pattern_metres() -> dict:
    """Metres per tile: the stone's own, the decor's patterns finer."""
    metres = {"panel": PANEL_METRES}
    for element, look in LOOKS.items():
        for part in look:
            if part in TEXTURED:
                metres[f"{element}_{part}"] = DECOR_METRES
    return metres


def clusters(element: str) -> int:
    """The stone tones, the element's own colours and one for the keystone symbol."""
    return STONE_CLUSTERS + len(LOOKS[element]) + SYMBOL_CLUSTERS + EXTRA_CLUSTERS.get(element, 0)


def glow_colours(element: str) -> list:
    """The flat colours that glow: the veins and the element's GLOWING parts."""
    look = LOOKS[element]
    return [list(look[part]) for part in ("vein", *GLOWING.get(element, ())) if part in look]


def build(pset: prop_sets.PropSet) -> None:
    """Builds the eight portals and exports the set's GLB with its index."""
    from mathutils import Vector

    from model_kit import Kit, Piece, blade, blob, box_points, crystal, hexa, lathe, limb, rng, slab

    kit = Kit(pset.source / "tex", STONE_METRES, flat_colours(), pattern_metres())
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

    def sigil(b: Build) -> None:
        """The symbol's mark on both keystone faces (the post pastes the symbol there)."""
        centre_z = (POST_TOP + KEYSTONE_TOP) / 2
        half = POST / 2 + KEYSTONE_PROUD
        m = SIGIL_MARK / 2
        for face in (-1, 1):
            b.plate([(-m, centre_z - m), (m, centre_z - m), (m, centre_z + m), (-m, centre_z + m)],
                    face * half, face * (half + SIGIL_RISE), "decal")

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

    def scatter(b: Build, element: str, base: float, count: int, size: tuple, mat: str, key: str) -> None:
        """Small pieces on the upper step in front of the posts (pebbles, embers, specks)."""
        for side in (-1, 1):
            rnd = b.rnd(key, side)
            for _ in range(count):
                at = (side * (POST_X + rnd.uniform(-0.9, 0.9)), -STEPS[1][1] / 2 + rnd.uniform(0.05, 0.35), base)
                b.piece.add(blob(at, rnd.uniform(*size), rnd, 0.25, (1.0, 1.0, 0.7), 1), f"{element}_{mat}")

    def earth(b: Build, base: float) -> None:
        scatter(b, "earth", base, PEBBLES, (0.04, 0.07), "crystal", "pebbles")
        veins(b, "earth", base, EARTH_VEINS)
        feet(b, "earth", base, EARTH_CRYSTALS, (0.06, 0.09, 0.45, 0.9), 5)
        foot_rocks(b, "earth", base)

    def flame(b: Build, base: float) -> None:
        scatter(b, "flame", base, EMBERS, (0.03, 0.055), "vein", "embers")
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

    def edge_path(side: int, z0: float, z1: float, wander: float, rnd: random.Random, steps: int = 7) -> list:
        """Points up a post's outer front edge (roots and vines hug it, off the panel)."""
        x = side * (POST_X + POST / 2)
        y = -POST / 2
        return [(x + rnd.uniform(-wander, wander), y + rnd.uniform(-0.04, 0.02), z0 + (z1 - z0) * i / (steps - 1))
                for i in range(steps)]

    def nature(b: Build, base: float) -> None:
        for side in (-1, 1):
            for k in range(ROOTS):
                rnd = b.rnd("root", side, k)
                top = rnd.uniform(POST_TOP * 0.6, POST_TOP + LINTEL_END)
                path = edge_path(side, 0.0, top, 0.08 + 0.05 * k, rnd)
                radii = [ROOT_RADIUS * (1.0 - 0.7 * i / (len(path) - 1)) for i in range(len(path))]
                b.piece.add(limb(path, radii, rnd, 6, 0.08), "nature_root")
            # Hanging vines down the opening's sides (the veil stays free in the middle).
            for k in range(HANGING_VINES):
                rnd = b.rnd("hang", side, k)
                x = side * (POST_X - POST / 2 - 0.05 - 0.12 * k)
                z = POST_TOP - 0.02
                while z > POST_TOP - rnd.uniform(1.0, 1.8):
                    b.piece.add(blob((x + rnd.uniform(-0.04, 0.04), -POST / 2 - 0.04, z), rnd.uniform(0.08, 0.12), rnd, 0.25,
                                     (1.0, 0.7, 1.2), 1), "nature_moss")
                    z -= rnd.uniform(0.11, 0.16)
        rnd = b.rnd("moss")
        ends = POST_X + POST / 2 + LINTEL_OVERHANG
        for _ in range(MOSS_PADS):
            x = rnd.choice((-1, 1)) * rnd.uniform(KEYSTONE_HALF + 0.1, ends - 0.1)
            b.piece.add(blob((x, rnd.uniform(-0.3, 0.2), POST_TOP + LINTEL_END), rnd.uniform(0.18, 0.3), rnd, 0.2,
                             (1.3, 1.0, 0.35), 2), "nature_moss")
        for _ in range(FLOWERS):
            x = rnd.choice((-1, 1)) * rnd.uniform(KEYSTONE_HALF + 0.1, ends - 0.1)
            z = POST_TOP + LINTEL_END + 0.06 if rnd.random() < 0.6 else base + 0.05
            b.piece.add(blob((x, -POST / 2 - rnd.uniform(0.0, 0.3), z), BLOSSOM, rnd, 0.1, (1.0, 1.0, 0.6), 1), "nature_flower")
        foot_rocks(b, "nature", base)

    def water(b: Build, base: float) -> None:
        for side in (-1, 1):
            rnd = b.rnd("shells", side)
            for _ in range(SHELLS):
                x = side * (POST_X + rnd.uniform(-0.7, 0.8))
                r = rnd.uniform(0.1, 0.17)
                b.piece.add(lathe((x, -STEPS[1][1] / 2 + rnd.uniform(0.0, 0.3), base),
                                  [(r, 0.0), (r * 0.8, r * 0.5), (r * 0.4, r * 0.9), (0.0, r * 1.2)], 7, 0.25),
                            "water_shell")
            for _ in range(BARNACLES):
                x = side * (POST_X + rnd.uniform(-0.55, 0.55))
                z = rnd.uniform(base, base + POST_FOOT + 0.4)
                b.piece.add(blob((x, -POST / 2 - POST_SKIRT, z), rnd.uniform(0.03, 0.05), rnd, 0.2, (1.0, 0.6, 1.0), 1),
                            "water_shell")
            for k in range(WEEDS):
                at = (side * (POST_X + rnd.uniform(-0.8, 0.8)), -STEPS[1][1] / 2 + rnd.uniform(-0.1, 0.2), base)
                b.piece.add(blade(at, math.pi / 2 + rnd.uniform(-0.6, 0.6), rnd.uniform(0.5, 0.85), 0.1, 4.0, 1.5),
                            "water_weed")
            # Glowing drips under the lintel and down the frame stripe.
            for k in range(DRIPS):
                x = side * rnd.uniform(POST_X - POST / 2 + 0.05, POST_X + POST / 2 + LINTEL_OVERHANG - 0.05)
                if abs(x - side * POST_X) < POST / 2 - FRAME:
                    x = side * (POST_X + POST / 2 - FRAME / 2)
                top = POST_TOP - 0.01
                b.bar((x, top), (x, top - rnd.uniform(0.3, 0.75)), -POST / 2 - 0.035, -POST / 2 - 0.015, "water_vein",
                      DRIP_BAR)
        foot_rocks(b, "water", base)

    def icicle(b: Build, x: float, z: float, length: float, radius: float) -> None:
        b.piece.add(lathe((x, -POST / 2 - 0.02, z), [(0.0, -length), (radius, 0.0)], 5), "frost_crystal")

    def frost(b: Build, base: float) -> None:
        feet(b, "frost", base, FROST_CRYSTALS, (0.07, 0.11, 0.5, 1.0), 6)
        ends = POST_X + POST / 2 + LINTEL_OVERHANG
        for side in (-1, 1):
            cluster(b, "frost", (side * (ends - 0.35), 0.0, POST_TOP + LINTEL_END), LINTEL_CLUSTER,
                    (0.06, 0.1, 0.35, 0.7), (side, "lintel"), 6, 0.25)
            rnd = b.rnd("icicles", side)
            for _ in range(ICICLES):
                x = side * rnd.uniform(KEYSTONE_HALF + 0.05, ends - 0.05)
                icicle(b, x, POST_TOP, rnd.uniform(0.25, 0.6), rnd.uniform(0.05, 0.08))
        rnd = b.rnd("snow")
        for _ in range(SNOW_CAPS):
            x = rnd.choice((-1, 1)) * rnd.uniform(0.3, ends - 0.2)
            b.piece.add(blob((x, rnd.uniform(-0.3, 0.2), POST_TOP + LINTEL_END), rnd.uniform(0.2, 0.32), rnd, 0.15,
                             (1.4, 1.0, 0.3), 2), "frost_snow")
        foot_rocks(b, "frost", base)

    def sun(b: Build, base: float) -> None:
        # Gold inlay: straight lines framing each panel and along the lintel.
        half = POST / 2
        y = -half - 0.001
        for side in (-1, 1):
            cx = side * POST_X
            x0, x1 = cx - half + FRAME / 2, cx + half - FRAME / 2
            z0, z1 = base + POST_FOOT + FRAME / 2, POST_TOP - FRAME / 2
            for a, c in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
                b.bar(a, c, y - 0.012, y + 0.006, "sun_vein", VEIN_BAR)
            ends = POST_X + half + LINTEL_OVERHANG
            zl = POST_TOP + LINTEL_END / 2
            b.bar((side * (KEYSTONE_HALF + 0.08), zl), (side * (ends - 0.08), zl), -half - 0.042, -half - 0.024, "sun_vein",
                  VEIN_BAR)
            rnd = b.rnd("straw", side)
            for k in range(STRAW_TUFTS):
                at = (side * (POST_X + rnd.uniform(-0.8, 0.8)), -STEPS[1][1] / 2 + rnd.uniform(-0.1, 0.2), base)
                for _ in range(5):
                    b.piece.add(blade(at, rnd.uniform(0.0, math.tau), rnd.uniform(0.2, 0.35), 0.04, 3.0, 1.2), "sun_straw")
        foot_rocks(b, "sun", base)

    def moon(b: Build, base: float) -> None:
        for side in (-1, 1):
            for k in range(MOON_VINES):
                rnd = b.rnd("vine", side, k)
                path = edge_path(side, base, POST_TOP + LINTEL_END * 0.8, 0.06 + 0.04 * k, rnd, 9)
                b.piece.add(limb(path, [VINE_RADIUS] * len(path), rnd, 5, 0.1), "moon_vine")
                for _ in range(MOON_FLOWERS // MOON_VINES):
                    x, y, z = path[rnd.randrange(1, len(path))]
                    b.piece.add(blob((x, y - 0.05, z), BLOSSOM, rnd, 0.1, (1.0, 0.6, 1.0), 1), "moon_flower")
        foot_rocks(b, "moon", base)

    def star(b: Build, base: float) -> None:
        scatter(b, "star", base, EMBERS, (0.025, 0.045), "vein", "specks")
        veins(b, "star", base, STAR_VEINS)
        feet(b, "star", base, STAR_SHARDS, (0.07, 0.11, 0.4, 0.85), 4)
        ends = POST_X + POST / 2 + LINTEL_OVERHANG
        for side in (-1, 1):
            cluster(b, "star", (side * (ends - 0.3), 0.0, POST_TOP + LINTEL_END), LINTEL_CLUSTER,
                    (0.05, 0.09, 0.3, 0.6), (side, "lintel"), 4, 0.2)
        foot_rocks(b, "star", base)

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

    looks = {"earth": earth, "flame": flame, "nature": nature, "water": water, "frost": frost, "sun": sun,
             "moon": moon, "star": star}
    for element in ELEMENTS:
        b = Build(element)
        base = plinth(b)
        for side in (-1, 1):
            post(b, side, base, element)
        lintel(b)
        sigil(b)
        veil(b, base)
        looks[element](b, base)
        objects.append(b.piece.finish())
    index = kit.export(pset.glb, pset.source / "portals_split.json", objects, PORTAL_TRIANGLES)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
