"""The volcanic props' models (Blender side of `volcanic_props.py`): basalt
columns and slag at real metric size from `model_kit.py`, for the ash
fields (fragment mobs brief: basalt is the ash fields' ground material,
"basalt and slag boulders come with the props"; style reference
`art/references/inspo/biomes/fantasy_biomes_24_tiles.jpg`, shapes only).
Each prop stands on its pivot (0, 0), front towards -y, and sits in the
ground (the seat rule, `contour_seat.py`): parts start below the ground and
are cut off at it. Ember cracks, cores and vents carry the flat colour
EMBER: they keep it and glow (the props' `glow` spec). The constants are the props'
shared dimensions; the coordinates inside a builder are that one prop's
shape (its model data).
"""
from __future__ import annotations

import math
import random

import prop_sets

# Pattern scale of the materials (m per tile; `volcanic_props` writes them).
STONE_METRES = 2.0
EMBER = (255, 138, 40)
GROUND_CUT = ((0.0, 0.0, 0.0), (0.0, 0.0, -1.0))   # the ground plane for `cut`
# Basalt columns: hexagons packed side by side (a joint between them), each
# with a slightly tilted top, built from ROOT below the ground and cut off at it.
COLUMN_RADIUS = 0.24
COLUMN_JOINT = 0.025
COLUMN_BEVEL = 0.018
COLUMN_ROUGH = 0.008
COLUMN_TILT = 0.12        # top normal's lean (share of up)
COLUMN_RING_M = 0.4       # a column's sides get a ring of vertices about this often
ROOT = 0.12
SECOND_TONE = 0.4         # share of columns in the darker basalt
# Column heights (m) per ring position of a cluster: the centre, then the
# six around it, then an outer ring that is left out where the height is 0.
TALL_HEIGHTS = [2.7, 2.2, 1.9, 2.45, 1.6, 2.05, 1.75, 1.2, 0.0, 0.9, 1.35, 0.0, 0.7, 1.05, 0.0, 0.0, 0.8, 0.0, 0.6]
LOW_HEIGHTS = [0.55, 0.42, 0.7, 0.3, 0.5, 0.62, 0.36, 0.25, 0.4, 0.0, 0.32, 0.18, 0.46, 0.0, 0.28, 0.22, 0.0, 0.3, 0.2]
# A toppled column: its length, the lean from upright (degrees) and its turn,
# beside a broken stump of this height.
FALLEN = ((1.5, 90.0, 24.0, (0.35, 0.15)), (0.9, 90.0, -40.0, (-0.55, -0.25)))
STUMP_HEIGHT = 0.6
FALLEN_SINK = 0.85        # share of the column's radius it lies in the ground (its sides meet the ground upright)
# Solids (width, depth in m): a little inside the clusters and the cone.
TALL_SOLID = (1.3, 1.2)
LOW_SOLID = (1.6, 1.5)
CONE_SOLID = (1.3, 1.3)
# Slag: lumpy blobs (rough, squashed) with their centres near the ground, so
# their sides meet it upright (a boulder's lumps sink by SLAG_SINK of their
# radius); ember cores show between lumps.
SLAG_ROUGH = 0.22
SLAG_SINK = 0.45
SLAG_DETAIL = 3
CORE_SHARE = 0.86         # an ember core's radius (share of its lump's)
CORE_SQUASH = (1.0, 1.0, 0.9)
# Slag boulder: (x, y, z, radius, squash) lumps; the cold boulder has the
# same lumps in its own shapes, without the ember cracks and core.
BOULDER = [(0.0, 0.0, 0.25, 0.62, (1.0, 0.85, 0.95)), (0.42, 0.12, 0.14, 0.42, (1.0, 0.9, 0.9)),
           (-0.38, -0.05, 0.1, 0.38, (1.0, 0.95, 0.85))]
BOULDER_CORE = (0.18, -0.12, 0.16, 0.3)
# Slag heap: a low pile of small lumps round a glowing heart.
HEAP_LUMPS = 11
HEAP_RADIUS = 0.75
HEAP_LUMP = (0.16, 0.3)
HEAP_RISE = 0.6          # lump centres rise by this towards the middle (the rim's lie at the ground)
HEAP_CORE = (0.0, 0.0, 0.2, 0.3)
HEAP_CORE_SQUASH = (1.0, 1.0, 0.8)
HEAP_SPREAD = 0.3         # a lump's angle strays by this (rad) from its even place
HEAP_REACH = (0.25, 0.85)  # a lump's distance from the middle (share of HEAP_RADIUS)
HEAP_TAPER = (1.3, 0.5)   # a lump's size factor in the middle, and how much it loses towards the rim
HEAP_SQUASH = (0.7, 0.95)  # a lump's height squash
# Spatter cone (hornito): a rough cone of slag with a glowing vent.
CONE_RADIUS = 0.9
CONE_HEIGHT = 1.0
CONE_TOP = 0.34           # vent radius (m)
CONE_RINGS = 6
CONE_SIDES = 14
CONE_ROUGH = 0.07
CONE_PROFILE = 0.8        # exponent of the flank's line (below 1: bulging)
CONE_WOBBLE = 0.21        # a ring vertex's radius strays by this share
VENT_DEPTH = 0.06
VENT_INSET = 0.6          # the glowing floor's radius (share of the rim's)
# Loose lumps round the cone's foot: count, distance (share of CONE_RADIUS),
# radius (m), height of their centres (m) and squash.
CONE_LUMPS = 4
CONE_LUMP_REACH = (0.9, 1.25)
CONE_LUMP = (0.14, 0.24)
CONE_LUMP_Z = 0.06
CONE_LUMP_SQUASH = (1.0, 1.0, 0.7)


def build(pset: prop_sets.PropSet) -> None:
    """Builds every prop and exports the set's GLB with its index."""
    import bmesh
    from mathutils import Euler, Vector

    from model_kit import SHARP_ANGLE, Kit, Piece, blob, cut, rng

    kit = Kit(pset.source / "tex", STONE_METRES, {"ember": EMBER})
    objects = []

    def column(rnd: random.Random, x: float, y: float, height: float) -> bmesh.types.BMesh:
        """A hexagonal basalt column from the ground to `height`, its top cut
        at a slight tilt, its own edges bevelled."""
        bm = bmesh.new()
        spin = math.pi / 6
        low, high = [], []
        for i in range(6):
            angle = spin + math.pi / 3 * i
            point = (x + (COLUMN_RADIUS - COLUMN_JOINT / 2) * math.cos(angle),
                     y + (COLUMN_RADIUS - COLUMN_JOINT / 2) * math.sin(angle))
            low.append(bm.verts.new((*point, -ROOT)))
            high.append(bm.verts.new((*point, height + COLUMN_RADIUS)))
        for i in range(6):
            j = (i + 1) % 6
            bm.faces.new((low[i], low[j], high[j], high[i]))
        bm.faces.new(tuple(reversed(low)))
        bm.faces.new(tuple(high))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        lean = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.0)) * COLUMN_TILT
        cut(bm, (x, y, height), Vector((0.0, 0.0, 1.0)) + lean)
        # Long sides get rings, so the roughness bends them a little.
        tall = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > COLUMN_RING_M]
        if tall:
            bmesh.ops.subdivide_edges(bm, edges=tall, cuts=max(1, round(height / COLUMN_RING_M)), use_grid_fill=False)
        bm.normal_update()
        sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP_ANGLE]
        for v in bm.verts:
            v.co += Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * COLUMN_ROUGH
        if sharp:
            bmesh.ops.bevel(bm, geom=sharp, offset=COLUMN_BEVEL, segments=1, affect="EDGES", profile=0.5,
                            clamp_overlap=True)
        cut(bm, *GROUND_CUT)
        return bm

    def ring_positions(count: int) -> list[tuple]:
        """Centres of a hexagonal cluster: the middle, then rings outward."""
        step = COLUMN_RADIUS * math.sqrt(3)
        result = [(0.0, 0.0)]
        ring = 1
        while len(result) < count:
            for side in range(6):
                corner = math.pi / 3 * side
                nxt = math.pi / 3 * (side + 2)
                for k in range(ring):
                    x = ring * step * math.cos(corner) + k * step * math.cos(nxt)
                    y = ring * step * math.sin(corner) + k * step * math.sin(nxt)
                    result.append((x, y))
            ring += 1
        return result[:count]

    def columns(name: str, heights: list[float]) -> None:
        piece = Piece(kit, f"volcanic_{name}")
        for k, ((x, y), height) in enumerate(zip(ring_positions(len(heights)), heights)):
            if height <= 0.0:
                continue
            rnd = rng(name, k)
            tone = "basalt_b" if rnd.random() < SECOND_TONE else "basalt"
            piece.add(column(rnd, x, y, height), tone)
        objects.append(piece.finish())

    def fallen(name: str) -> None:
        piece = Piece(kit, f"volcanic_{name}")
        piece.add(column(rng(name, "stump"), 0.0, 0.0, STUMP_HEIGHT), "basalt")
        for k, (length, lean, turn, (x, y)) in enumerate(FALLEN):
            part = column(rng(name, k), 0.0, 0.0, length)
            bmesh.ops.rotate(part, verts=part.verts, cent=(0.0, 0.0, 0.0),
                             matrix=Euler((math.radians(lean), 0.0, math.radians(turn))).to_matrix())
            low = min(v.co.z for v in part.verts)
            bmesh.ops.translate(part, verts=part.verts, vec=(x, y, -low - COLUMN_RADIUS * FALLEN_SINK))
            cut(part, *GROUND_CUT)
            piece.add(part, "basalt_b" if k else "basalt")
        objects.append(piece.finish())

    def lump(name: str, k: int, x: float, y: float, z: float, radius: float, squash: tuple) -> bmesh.types.BMesh:
        part = blob((x, y, z), radius, rng(name, "lump", k), rough=SLAG_ROUGH, squash=squash, detail=SLAG_DETAIL)
        cut(part, *GROUND_CUT)
        return part

    def boulder(name: str, embers: bool) -> None:
        piece = Piece(kit, f"volcanic_{name}")
        for k, (x, y, z, radius, squash) in enumerate(BOULDER):
            material = ("slag_ember" if embers else "slag") if k == 0 else "slag_b"
            piece.add(lump(name, k, x, y, z - radius * SLAG_SINK, radius, squash), material)
        if embers:
            x, y, z, radius = BOULDER_CORE
            piece.add(lump(name, len(BOULDER), x, y, z, radius * CORE_SHARE, CORE_SQUASH), "ember")
        objects.append(piece.finish())

    def heap(name: str) -> None:
        piece = Piece(kit, f"volcanic_{name}")
        rnd = rng(name, "heap")
        for k in range(HEAP_LUMPS):
            angle = 2 * math.pi * k / HEAP_LUMPS + rnd.uniform(-HEAP_SPREAD, HEAP_SPREAD)
            reach = HEAP_RADIUS * rnd.uniform(*HEAP_REACH)
            radius = rnd.uniform(*HEAP_LUMP) * (HEAP_TAPER[0] - reach / HEAP_RADIUS * HEAP_TAPER[1])
            z = (1.0 - reach / HEAP_RADIUS) * HEAP_RISE - radius * SLAG_SINK
            piece.add(lump(name, k, reach * math.cos(angle), reach * math.sin(angle), z, radius,
                           (1.0, 1.0, rnd.uniform(*HEAP_SQUASH))), ("slag", "slag_ember", "slag_b")[k % 3])
        x, y, z, radius = HEAP_CORE
        piece.add(lump(name, HEAP_LUMPS, x, y, z, radius, HEAP_CORE_SQUASH), "ember")
        objects.append(piece.finish())

    def cone(name: str) -> None:
        """A spatter cone: rings of rough slag narrowing to a vent, the
        vent's floor glowing."""
        rnd = rng(name, "cone")
        bm = bmesh.new()
        rings = []
        for r in range(CONE_RINGS + 1):
            share = r / CONE_RINGS
            radius = CONE_RADIUS + (CONE_TOP - CONE_RADIUS) * share ** CONE_PROFILE
            z = -ROOT + (CONE_HEIGHT + ROOT) * share
            ring = []
            for s in range(CONE_SIDES):
                angle = 2 * math.pi * s / CONE_SIDES
                wobble = 1.0 + rnd.uniform(-1, 1) * CONE_WOBBLE
                ring.append(bm.verts.new((radius * wobble * math.cos(angle), radius * wobble * math.sin(angle),
                                          z + rnd.uniform(-1, 1) * CONE_ROUGH)))
            rings.append(ring)
        for low, high in zip(rings, rings[1:]):
            for s in range(CONE_SIDES):
                t = (s + 1) % CONE_SIDES
                bm.faces.new((low[s], low[t], high[t], high[s]))
        bm.faces.new(tuple(reversed(rings[0])))
        # The vent: the rim folds inwards and down to the glowing floor.
        floor = [bm.verts.new((v.co.x * VENT_INSET, v.co.y * VENT_INSET, v.co.z - VENT_DEPTH)) for v in rings[-1]]
        for s in range(CONE_SIDES):
            t = (s + 1) % CONE_SIDES
            bm.faces.new((rings[-1][s], rings[-1][t], floor[t], floor[s]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        cut(bm, *GROUND_CUT)
        vent = bmesh.new()
        vent.faces.new([vent.verts.new(v.co) for v in floor])
        piece = Piece(kit, f"volcanic_{name}")
        piece.add(bm, "slag")
        piece.add(vent, "ember")
        for k in range(CONE_LUMPS):
            angle = 2 * math.pi * (k + rnd.random()) / CONE_LUMPS
            reach = CONE_RADIUS * rnd.uniform(*CONE_LUMP_REACH)
            piece.add(lump(name, k, reach * math.cos(angle), reach * math.sin(angle), CONE_LUMP_Z,
                           rnd.uniform(*CONE_LUMP), CONE_LUMP_SQUASH), "slag_b")
        objects.append(piece.finish())

    columns("basalt_tall", TALL_HEIGHTS)
    columns("basalt_low", LOW_HEIGHTS)
    fallen("basalt_fallen")
    boulder("slag_boulder", True)
    boulder("slag_boulder_cold", False)
    heap("slag_heap")
    cone("slag_cone")
    index = kit.export(pset.glb, pset.source / "volcanic_split.json", objects)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
