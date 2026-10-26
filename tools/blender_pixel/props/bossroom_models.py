"""The boss rooms' models (Blender side of `bossroom_props.py`, A4.8 boss
rooms BR7/BR8, Documentation/plan/boss-rooms.md): the shared kit (rune
circles, shrine, seal posts, cover pillars, the cold brazier, the pale
crystal, rubble, the empty socket's dead heap) at the sizes of
`BossRoomKit.PROPS` (game/scripts/world/boss_room_kit.gd). Each prop stands
on its pivot (0, 0), front towards -y, and sits in the ground (the seat rule,
`contour_seat.py`): parts start below the ground and are cut off at it.
Runes and crystals carry flat colours that keep their colour and glow (the
props' `glow` spec); cold runes are dark grooves. The constants are the
props' shared dimensions; the coordinates inside a builder are that one
prop's shape.
"""
from __future__ import annotations

import math

import prop_sets

# Pattern scale of the materials (m per tile; `bossroom_props` writes them).
STONE_METRES = 2.0
RUNE = (255, 206, 120)          # a lit rune (the state tint comes from the game)
CRYSTAL = (196, 220, 240)       # the pale crystal's glow
GROOVE = (40, 36, 34)           # a cold rune
ASH = (92, 88, 84)
GROUND_CUT = ((0.0, 0.0, 0.0), (0.0, 0.0, -1.0))
ROOT = 0.12
# Rune circle: a ring of flagstones round a round centre stone, a rune band
# on the ring (BossRoomKit radius 2.2 m, a flat piece).
CIRCLE_RADIUS = 2.2
CIRCLE_RING = (1.35, 2.2)       # the flagstone ring's radii
CIRCLE_STONES = 14
CIRCLE_GAP = 0.05               # joint between flagstones (m)
CIRCLE_HEIGHT = 0.04
CIRCLE_CENTRE = 1.25            # the centre stone's radius
RUNE_BAND = (1.55, 1.75)        # radii of the runes on the ring
RUNES = 12
RUNE_ARC = 0.16                 # a rune's arc (rad)
INNER_RUNES = 6
INNER_RUNE_R = (0.55, 0.75)
CRACKS = 3                      # the cold circle's broken flagstones
# Seal posts: hewn, slightly tapering pillars either side of the neck with a
# rune column on their face (BossRoomKit radius 0.3 m; earth 2.4 m, flame
# and empty 2.2 m).
POST_RADIUS = 0.3
POST_TAPER = 0.82
POST_CAP = 0.12
RUNE_COLUMN = 5
# Cover pillars: hewn drums, the low one broken off.
PILLAR_DRUM = 0.5               # a drum's height (m)
PILLAR_BASE = 0.18
# Shrine: a stepped plinth, a short shaft and a basin with a crystal in it.
SHRINE_RADIUS = 0.55
SHRINE_HEIGHT = 1.2
# Brazier: an iron bowl on three legs with cold ash (radius 0.4, 0.9 m).
BRAZIER_RADIUS = 0.4
BRAZIER_HEIGHT = 0.9
# Pale crystal: a cluster of leaning prisms (radius 0.4, 0.9 m).
CRYSTALS = ((0.0, 0.0, 0.17, 0.9, (0.04, 0.02)), (0.2, 0.08, 0.11, 0.55, (0.16, 0.05)),
            (-0.18, 0.1, 0.1, 0.5, (-0.15, 0.06)), (0.06, -0.2, 0.09, 0.4, (0.04, -0.14)),
            (-0.1, -0.12, 0.07, 0.3, (-0.08, -0.1)))
# Dead heap: cold stone lumps round a cracked core (radius 0.9, 0.6 m).
HEAP_LUMPS = 12
HEAP_RADIUS = 0.85
HEAP_RISE = 0.5


# --- BR8: the earth room (menhir ring, concept E2) ---------------------------
AMBER = (255, 172, 60)          # amber's glow
MENHIRS = {"menhir_a": (0.55, 2.0), "menhir_b": (0.45, 1.85), "menhir_c": (0.65, 2.15)}
MENHIR_TAPER = 0.62             # the top's width (share of the foot's)
MENHIR_LEAN = 0.08              # the top's shift (m)
MENHIR_DEPTH = 0.62             # its thickness (share of its width): a slab, not a post
MENHIR_MARKS = 3                # carved grooves on its face
FALLEN_LENGTH = 2.2             # the fallen menhir (BossRoomKit LYING: 4 x 2 radius 0.55)
FALLEN_WIDTH = 0.9
FALLEN_HEIGHT = 0.7
HEAD_WIDTH = 2.6                # the stone head (radius 1.6, 2.2 m)
HEAD_DEPTH = 2.0
HEAD_HEIGHT = 2.2
HEAD_SINK = 0.35                # how deep it sits in the ground (m)
AMBER_NUGGETS = ((0.0, 0.0, 0.32, 0.75), (0.26, 0.1, 0.2, 0.5), (-0.24, 0.06, 0.18, 0.42),
                 (0.08, -0.24, 0.16, 0.36), (-0.12, -0.2, 0.12, 0.28))
STUBS = {"stalactite_stub_a": (0.35, 0.6), "stalactite_stub_b": (0.3, 0.9)}
SCREE = {"scree_a": (0.6, 0.2, 9), "scree_b": (0.85, 0.25, 14)}
# --- BR8: the flame room (basalt over the lava channel, concept F2) ---------
EMBER = (255, 138, 40)
OBSIDIAN = (34, 28, 44)
COLUMNS = {"basalt_column_a": (0.55, 2.0), "basalt_column_b": (0.45, 1.85), "basalt_column_c": (0.65, 2.1)}
COLUMN_RADIUS = 0.2
COLUMN_JOINT = 0.022
DAIS_RADIUS = 2.6
DAIS_HEIGHT = 0.3
SHARDS = {"obsidian_shard_a": (0.35, 0.8), "obsidian_shard_b": (0.3, 1.1)}
CRUSTS = {"lava_crust_a": (0.6, 0.15), "lava_crust_b": (0.9, 0.12)}
VENT_RADIUS = 0.5
VENT_HEIGHT = 0.4


def build(pset: prop_sets.PropSet) -> None:
    import bmesh
    from mathutils import Matrix

    from model_kit import Kit, Piece, arc_points, blob, box_points, crystal, cut, hexa, lathe, limb, rng

    kit = Kit(pset.source / "tex", STONE_METRES, {"rune": RUNE, "crystal": CRYSTAL, "groove": GROOVE, "ash": ASH,
                                                     "amber": AMBER, "ember": EMBER, "obsidian": OBSIDIAN})
    objects = []

    def seated(part):
        cut(part, *GROUND_CUT)
        return part

    def circle(name: str, lit: bool) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        step = math.tau / CIRCLE_STONES
        broken = set(rnd.sample(range(CIRCLE_STONES), CRACKS)) if not lit else set()
        for k in range(CIRCLE_STONES):
            a0, a1 = k * step + CIRCLE_GAP / CIRCLE_RING[1], (k + 1) * step - CIRCLE_GAP / CIRCLE_RING[1]
            top = CIRCLE_HEIGHT * (0.4 if k in broken else 1.0)
            tone = "stone_b" if k % 3 == 0 else "stone"
            piece.add(seated(hexa(arc_points(*CIRCLE_RING, a0, a1, -ROOT, top, False), rng(name, k),
                                  bevel=0.015, rough=0.01)), tone)
        piece.add(seated(lathe((0.0, 0.0, -ROOT), [(CIRCLE_CENTRE, 0.0), (CIRCLE_CENTRE, ROOT + CIRCLE_HEIGHT),
                                                   (0.0, ROOT + CIRCLE_HEIGHT)], sides=20)), "stone_b")
        mark = "rune" if lit else "groove"
        z0, z1 = CIRCLE_HEIGHT - 0.01, CIRCLE_HEIGHT + 0.012
        for k in range(RUNES):
            if not lit and k in broken:
                continue
            a = (k + 0.5) * math.tau / RUNES
            piece.add(hexa(arc_points(*RUNE_BAND, a - RUNE_ARC / 2, a + RUNE_ARC / 2, z0, z1, False),
                           rng(name, "rune", k), bevel=0.0, rough=0.0, cuts=0), mark)
        for k in range(INNER_RUNES):
            a = k * math.tau / INNER_RUNES
            piece.add(hexa(arc_points(*INNER_RUNE_R, a - RUNE_ARC, a + RUNE_ARC, z0, z1, False),
                           rng(name, "inner", k), bevel=0.0, rough=0.0, cuts=0), mark)
        objects.append(piece.finish())

    def post(name: str, height: float, stone: str, mark: str, rough: float) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        r, t = POST_RADIUS, POST_RADIUS * POST_TAPER
        shaft = height - POST_CAP
        piece.add(seated(hexa([(-r, -r, -ROOT), (r, -r, -ROOT), (r, r, -ROOT), (-r, r, -ROOT),
                               (-t, -t, shaft), (t, -t, shaft), (t, t, shaft), (-t, t, shaft)],
                              rng(name), bevel=0.03, rough=rough, cuts=2)), stone)
        c = t * 1.15
        piece.add(hexa(box_points((-c, -c, shaft - 0.02), (c, c, height)), rng(name, "cap"), bevel=0.025), stone)
        # A rune column on every face, so each turn shows one.
        for side in range(4):
            for k in range(RUNE_COLUMN):
                z = 0.45 + k * (shaft - 0.7) / (RUNE_COLUMN - 1)
                w = 0.07 if (k + side) % 2 else 0.1
                depth = -(r - (r - t) * z / shaft) - 0.012
                part = hexa(box_points((-w, depth - 0.01, z - 0.06), (w, depth + 0.03, z + 0.06)),
                            rng(name, "rune", side, k), bevel=0.0, rough=0.0, cuts=0)
                bmesh.ops.rotate(part, verts=part.verts, cent=(0.0, 0.0, 0.0),
                                 matrix=Matrix.Rotation(side * math.pi / 2, 3, "Z"))
                piece.add(part, mark)
        objects.append(piece.finish())

    def pillar(name: str, height: float, radius: float, broken: bool) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        piece.add(seated(hexa(box_points((-radius * 1.1, -radius * 1.1, -ROOT), (radius * 1.1, radius * 1.1, PILLAR_BASE)),
                              rng(name, "base"), bevel=0.03)), "stone_b")
        z = PILLAR_BASE
        k = 0
        while z < height - 0.05:
            top = min(height, z + PILLAR_DRUM)
            shrink = radius * (0.9 if k % 2 else 0.94)
            part = lathe((rnd.uniform(-0.02, 0.02), rnd.uniform(-0.02, 0.02), z),
                         [(shrink, 0.0), (shrink * 0.97, top - z - 0.02)], sides=8, spin=rnd.uniform(0, 0.4))
            if broken and top >= height:
                cut(part, (0.0, 0.0, top - 0.15), (0.35, 0.2, 1.0))
            piece.add(part, "stone" if k % 2 else "stone_b")
            z = top
            k += 1
        objects.append(piece.finish())

    def shrine(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        r = SHRINE_RADIUS
        piece.add(seated(hexa(box_points((-r, -r, -ROOT), (r, r, 0.16)), rng(name, 0), bevel=0.03)), "stone_b")
        q = r * 0.78
        piece.add(hexa(box_points((-q, -q, 0.14), (q, q, 0.3)), rng(name, 1), bevel=0.025), "stone")
        piece.add(lathe((0.0, 0.0, 0.3), [(0.22, 0.0), (0.18, 0.5), (0.24, 0.55)], sides=8), "stone_b")
        piece.add(lathe((0.0, 0.0, 0.85), [(0.24, 0.0), (0.42, 0.14), (0.44, 0.2), (0.34, 0.2), (0.2, 0.08)],
                        sides=12), "stone")
        piece.add(crystal((0.0, 0.0, 0.88), 0.09, SHRINE_HEIGHT - 0.88, rng(name, "crystal"), sides=5), "rune")
        objects.append(piece.finish())

    def brazier(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        for k in range(3):
            a = k * math.tau / 3 + 0.3
            foot = (BRAZIER_RADIUS * 0.8 * math.cos(a), BRAZIER_RADIUS * 0.8 * math.sin(a), -0.05)
            piece.add(seated(limb([foot, (foot[0] * 0.4, foot[1] * 0.4, 0.62)], [0.035, 0.03], rnd, sides=4, rough=0.0)),
                      "iron")
        piece.add(lathe((0.0, 0.0, 0.55), [(0.08, 0.0), (0.3, 0.12), (BRAZIER_RADIUS, 0.3), (BRAZIER_RADIUS * 0.92, 0.35),
                                           (0.28, 0.22)], sides=10), "iron")
        piece.add(blob((0.0, 0.0, 0.78), 0.27, rnd, rough=0.15, squash=(1.0, 1.0, 0.35)), "ash")
        objects.append(piece.finish())

    def pale_crystal(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        piece.add(seated(blob((0.0, 0.0, -0.05), 0.3, rng(name, "foot"), rough=0.2, squash=(1.2, 1.0, 0.5))), "stone_b")
        for k, (x, y, radius, height, lean) in enumerate(CRYSTALS):
            piece.add(crystal((x, y, -0.05), radius, height, rng(name, k), lean=lean), "crystal")
        objects.append(piece.finish())

    def rubble(name: str, count: int, spread: float, size: tuple) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        for k in range(count):
            a, d = rnd.uniform(0, math.tau), rnd.uniform(0, spread)
            x, y = d * math.cos(a), d * math.sin(a)
            s = rnd.uniform(*size)
            h = s * rnd.uniform(0.6, 1.1)
            piece.add(seated(hexa(box_points((x - s, y - s * 0.8, -0.05), (x + s, y + s * 0.8, h)), rng(name, k),
                                  bevel=0.02, rough=s * 0.25)), "stone" if k % 2 else "stone_b")
        objects.append(piece.finish())

    def dead_heap(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        for k in range(HEAP_LUMPS):
            a = math.tau * k / HEAP_LUMPS + rnd.uniform(-0.3, 0.3)
            reach = HEAP_RADIUS * rnd.uniform(0.2, 0.9)
            radius = rnd.uniform(0.16, 0.3) * (1.3 - reach / HEAP_RADIUS * 0.5)
            z = (1.0 - reach / HEAP_RADIUS) * HEAP_RISE - radius * 0.45
            piece.add(seated(blob((reach * math.cos(a), reach * math.sin(a), z), radius, rng(name, k), rough=0.22,
                                  squash=(1.0, 1.0, rnd.uniform(0.7, 0.95)), detail=2)),
                      ("stone", "stone_b", "ash")[k % 3])
        objects.append(piece.finish())

    # --- BR8 earth ------------------------------------------------------------
    def menhir(name: str, radius: float, height: float) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        w, d = radius, radius * MENHIR_DEPTH
        tw, td = w * MENHIR_TAPER, d * MENHIR_TAPER
        lx, ly = rnd.uniform(-1, 1) * MENHIR_LEAN, rnd.uniform(-1, 1) * MENHIR_LEAN
        body = hexa([(-w, -d, -ROOT), (w, -d, -ROOT), (w, d, -ROOT), (-w, d, -ROOT),
                     (lx - tw, ly - td, height), (lx + tw, ly - td, height), (lx + tw, ly + td, height),
                     (lx - tw, ly + td, height)], rnd, bevel=0.05, rough=0.04, cuts=3)
        cut(body, (lx, ly, height - 0.25), (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.3, 0.3), 1.0))
        piece.add(seated(body), "stone" if radius != 0.45 else "stone_b")
        for side in (-1.0, 1.0):
            for k in range(MENHIR_MARKS):
                z = height * (0.3 + 0.18 * k)
                half = (w - (w - tw) * z / height) * 0.45
                y = side * (d - (d - td) * z / height + 0.012)
                part = hexa(box_points((-half, y - 0.02, z - 0.03), (half, y + 0.02, z + 0.03)),
                            rng(name, side, k), bevel=0.0, rough=0.0, cuts=0)
                piece.add(part, "groove")
        objects.append(piece.finish())

    def menhir_fallen(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        L, W, H = FALLEN_LENGTH / 2, FALLEN_WIDTH / 2, FALLEN_HEIGHT
        body = hexa([(-L, -W, -ROOT), (L, -W * 0.8, -ROOT), (L, W * 0.8, -ROOT), (-L, W, -ROOT),
                     (-L, -W * 0.8, H), (L * 0.95, -W * 0.6, H * 0.8), (L * 0.95, W * 0.6, H * 0.8), (-L, W * 0.8, H)],
                    rnd, bevel=0.05, rough=0.04, cuts=3)
        cut(body, (L - 0.2, 0.0, 0.0), (1.0, rnd.uniform(-0.4, 0.4), 0.2))
        piece.add(seated(body), "stone")
        objects.append(piece.finish())

    def stone_head(name: str) -> None:
        """A huge carved face half sunk in the ground, looking out of the
        room's far side: brow, nose, cheeks, sockets and a mouth slot."""
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        w, d, h = HEAD_WIDTH / 2, HEAD_DEPTH / 2, HEAD_HEIGHT
        skull = hexa([(-w, -d, -HEAD_SINK), (w, -d, -HEAD_SINK), (w, d, -HEAD_SINK), (-w, d, -HEAD_SINK),
                      (-w * 0.82, -d * 0.7, h), (w * 0.82, -d * 0.7, h), (w * 0.85, d * 0.9, h * 0.94),
                      (-w * 0.85, d * 0.9, h * 0.94)], rnd, bevel=0.08, rough=0.05, cuts=3)
        piece.add(seated(skull), "stone")
        fy = -d
        piece.add(hexa(box_points((-w * 0.75, fy - 0.22, h * 0.66), (w * 0.75, fy + 0.2, h * 0.8)),
                       rng(name, "brow"), bevel=0.05, rough=0.03), "stone_b")
        for x in (-0.48, 0.48):
            piece.add(hexa(box_points((x - 0.26, fy - 0.08, h * 0.5), (x + 0.26, fy + 0.02, h * 0.64)),
                           rng(name, "eye", x), bevel=0.0, rough=0.0, cuts=0), "groove")
            piece.add(hexa(box_points((x * 1.25 - 0.3, fy - 0.15, h * 0.22), (x * 1.25 + 0.3, fy + 0.2, h * 0.46)),
                           rng(name, "cheek", x), bevel=0.06, rough=0.03), "stone")
        nose = hexa([(-0.2, fy - 0.42, h * 0.3), (0.2, fy - 0.42, h * 0.3), (0.24, fy + 0.1, h * 0.3), (-0.24, fy + 0.1, h * 0.3),
                     (-0.1, fy - 0.2, h * 0.68), (0.1, fy - 0.2, h * 0.68), (0.12, fy + 0.1, h * 0.68), (-0.12, fy + 0.1, h * 0.68)],
                    rng(name, "nose"), bevel=0.04, rough=0.02)
        piece.add(nose, "stone_b")
        piece.add(hexa(box_points((-0.45, fy - 0.06, h * 0.1), (0.45, fy + 0.02, h * 0.17)),
                       rng(name, "mouth"), bevel=0.0, rough=0.0, cuts=0), "groove")
        for k in range(5):
            a = rnd.uniform(0, math.tau)
            piece.add(seated(blob((math.cos(a) * w * 1.05, math.sin(a) * d * 1.05, 0.0), rnd.uniform(0.15, 0.28),
                                  rng(name, "lump", k), rough=0.2, squash=(1.0, 1.0, 0.6))), "stone_b")
        objects.append(piece.finish())

    def amber_cluster(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        piece.add(seated(blob((0.0, 0.0, -0.08), 0.42, rng(name, "foot"), rough=0.22, squash=(1.2, 1.0, 0.55))), "stone_b")
        for k, (x, y, radius, height) in enumerate(AMBER_NUGGETS):
            piece.add(crystal((x, y, 0.0), radius * 0.6, height * 1.3, rng(name, k), sides=5, tip=0.45,
                              lean=(x * 0.4, y * 0.4)), "amber")
        objects.append(piece.finish())

    def stub(name: str, radius: float, height: float) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        piece.add(seated(lathe((0.0, 0.0, -ROOT), [(radius, 0.0), (radius * 0.75, ROOT + height * 0.4),
                                                   (radius * 0.4, ROOT + height * 0.8), (0.06, ROOT + height)],
                               sides=7, spin=rnd.uniform(0, 1))), "stone")
        piece.add(seated(blob((radius * 0.9, -radius * 0.3, 0.0), radius * 0.4, rng(name, "b"), rough=0.2,
                              squash=(1.0, 1.0, 0.7))), "stone_b")
        objects.append(piece.finish())

    def scree(name: str, radius: float, height: float, count: int) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        for k in range(count):
            a, r = rnd.uniform(0, math.tau), radius * math.sqrt(rnd.random()) * 0.85
            s = rnd.uniform(0.06, 0.15)
            hgt = height * (1.0 - r / radius) * rnd.uniform(0.6, 1.0) + 0.04
            x, y = r * math.cos(a), r * math.sin(a)
            piece.add(seated(hexa(box_points((x - s, y - s, -0.05), (x + s, y + s * 0.8, hgt)), rng(name, k),
                                  bevel=0.015, rough=s * 0.3)), "stone" if k % 3 else "stone_b")
        objects.append(piece.finish())

    # --- BR8 flame ------------------------------------------------------------
    def hex_column(rnd, x: float, y: float, height: float, radius: float = COLUMN_RADIUS):
        bm = lathe((x, y, -ROOT), [(radius - COLUMN_JOINT / 2, 0.0), (radius - COLUMN_JOINT / 2, ROOT + height + 0.3)],
                   sides=6, spin=math.pi / 6)
        cut(bm, (x, y, height), (rnd.uniform(-0.12, 0.12), rnd.uniform(-0.12, 0.12), 1.0))
        return seated(bm)

    def hex_ring(count: int, step: float) -> list:
        result, ring = [(0.0, 0.0)], 1
        while len(result) < count:
            for side in range(6):
                c, n = math.pi / 3 * side, math.pi / 3 * (side + 2)
                for k in range(ring):
                    result.append((ring * step * math.cos(c) + k * step * math.cos(n),
                                   ring * step * math.sin(c) + k * step * math.sin(n)))
            ring += 1
        return result[:count]

    def basalt_column(name: str, radius: float, height: float) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        step = COLUMN_RADIUS * math.sqrt(3)
        spots = [p for p in hex_ring(19, step) if math.hypot(*p) <= radius - COLUMN_RADIUS * 0.4]
        for k, (x, y) in enumerate(spots):
            fall = math.hypot(x, y) / max(radius, 0.01)
            hgt = height * (1.0 - 0.3 * fall) * rnd.uniform(0.72, 1.0) if k else height * 0.97
            piece.add(hex_column(rng(name, k), x, y, hgt), "basalt" if rnd.random() > 0.35 else "basalt_b")
        objects.append(piece.finish())

    def basalt_dais(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        step = COLUMN_RADIUS * 1.6 * math.sqrt(3)
        for k, (x, y) in enumerate(hex_ring(61, step)):
            r = math.hypot(x, y)
            if r > DAIS_RADIUS - COLUMN_RADIUS * 1.6:
                continue
            hgt = DAIS_HEIGHT * (1.0 - 0.35 * (r / DAIS_RADIUS) ** 2) * rnd.uniform(0.85, 1.0)
            piece.add(hex_column(rng(name, k), x, y, hgt, COLUMN_RADIUS * 1.6), "basalt" if k % 4 else "basalt_b")
        objects.append(piece.finish())

    def shard(name: str, radius: float, height: float) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        piece.add(seated(crystal((0.0, 0.0, -ROOT), radius * 0.55, height + ROOT, rnd, sides=4, tip=0.5,
                                 lean=(0.08, 0.04))), "obsidian")
        for k in range(2):
            a = rnd.uniform(0, math.tau)
            piece.add(seated(crystal((math.cos(a) * radius * 0.6, math.sin(a) * radius * 0.6, -ROOT), radius * 0.3,
                                     height * 0.45 + ROOT, rng(name, k), sides=4, tip=0.5,
                                     lean=(math.cos(a) * 0.15, math.sin(a) * 0.15))), "obsidian")
        objects.append(piece.finish())

    def crust(name: str, radius: float, height: float) -> None:
        """Cooled lava plates with glowing seams between them."""
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        piece.add(seated(lathe((0.0, 0.0, -0.05), [(radius * 0.92, 0.0), (radius * 0.9, height * 0.6), (0.0, height * 0.6)], sides=10)),
                  "ember")
        plates = 6 if radius < 0.7 else 9
        for k in range(plates):
            a0 = k * math.tau / plates + 0.1
            a1 = (k + 1) * math.tau / plates - 0.1
            inner = rnd.uniform(0.1, 0.2)
            piece.add(seated(hexa(arc_points(inner, radius * rnd.uniform(0.85, 1.0), a0, a1, -0.05,
                                             height * rnd.uniform(0.7, 1.0), False), rng(name, k),
                                  bevel=0.015, rough=0.012)), "basalt_b" if k % 2 else "basalt")
        objects.append(piece.finish())

    def lava_vent(name: str) -> None:
        piece = Piece(kit, f"bossroom_{name}")
        rnd = rng(name)
        rim = lathe((0.0, 0.0, -ROOT), [(VENT_RADIUS, 0.0), (VENT_RADIUS * 0.9, ROOT + VENT_HEIGHT * 0.7),
                                        (VENT_RADIUS * 0.78, ROOT + VENT_HEIGHT), (VENT_RADIUS * 0.66, ROOT + VENT_HEIGHT * 0.9)],
                    sides=12, spin=rnd.uniform(0, 1))
        for v in rim.verts:
            v.co.x *= 1.0 + rnd.uniform(-0.12, 0.12)
            v.co.y *= 1.0 + rnd.uniform(-0.12, 0.12)
        piece.add(seated(rim), "basalt")
        piece.add(lathe((0.0, 0.0, VENT_HEIGHT * 0.86), [(VENT_RADIUS * 0.68, 0.0), (0.0, 0.03)], sides=12), "ember")
        for k in range(4):
            a = rnd.uniform(0, math.tau)
            piece.add(seated(blob((math.cos(a) * VENT_RADIUS * 1.05, math.sin(a) * VENT_RADIUS * 1.05, 0.0),
                                  rnd.uniform(0.08, 0.14), rng(name, k), rough=0.2, squash=(1, 1, 0.7))), "basalt_b")
        objects.append(piece.finish())

    circle("rune_circle", True)
    circle("rune_circle_cold", False)
    post("seal_earth", 2.4, "stone", "rune", 0.02)
    post("seal_flame", 2.2, "basalt", "rune", 0.01)
    post("seal_empty", 2.2, "stone_b", "groove", 0.025)
    pillar("stone_pillar_a", 2.0, 0.5, False)
    pillar("stone_pillar_b", 1.5, 0.55, True)
    shrine("shrine")
    brazier("brazier_cold")
    pale_crystal("pale_crystal")
    rubble("rubble_a", 3, 0.15, (0.08, 0.13))
    rubble("rubble_b", 6, 0.35, (0.05, 0.11))
    dead_heap("dead_heap")
    for name, (radius, height) in MENHIRS.items():
        menhir(name, radius, height)
    menhir_fallen("menhir_fallen")
    stone_head("stone_head")
    amber_cluster("amber_cluster")
    for name, (radius, height) in STUBS.items():
        stub(name, radius, height)
    for name, (radius, height, count) in SCREE.items():
        scree(name, radius, height, count)
    for name, (radius, height) in COLUMNS.items():
        basalt_column(name, radius, height)
    basalt_dais("basalt_dais")
    for name, (radius, height) in SHARDS.items():
        shard(name, radius, height)
    for name, (radius, height) in CRUSTS.items():
        crust(name, radius, height)
    lava_vent("lava_vent")
    index = kit.export(pset.glb, pset.source / "bossroom_split.json", objects)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
