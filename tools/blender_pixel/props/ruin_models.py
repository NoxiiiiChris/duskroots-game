"""The ruin props' models (Blender side of `ruin_props.py`): hewn blocks at
real metric size from `model_kit.py`, after the user's style references
(`art/references/inspo/ruins_monuments/`; shapes only, nothing traced). Each
prop stands on its pivot (0, 0), front towards -y. Rune glyphs and crystals
carry the key colour (`prop_sets.KEY`): the crystal mask of the prop shader.
The constants are the dimensions the props share and `ruin_props.PROPS`
reads its colliders from; the coordinates inside a builder are that one
prop's shape (its model data, like vertices in a model file).
"""
from __future__ import annotations

import math
import random

import prop_sets

# Pattern scale of the materials (m per tile; `ruin_props` writes them).
STONE_METRES = 2.0
PANEL_METRES = 0.5
# Blocks: joint between neighbours, edge bevel and surface unevenness (m).
JOINT = 0.03
BEVEL = 0.025
ROUGH = 0.01
SECOND_TONE = 0.35        # share of blocks in the darker stone
# Pillars (reference: three heights, intact / chipped / broken / split).
SHAFT = 0.66
POST = 0.15
PANEL_INSET = 0.045
PANEL_PLATE = 0.02
PANEL_EDGE = SHAFT / 2 - PANEL_INSET      # the panel's face from the shaft's axis
BAND = 0.12
BASE = ((1.0, 0.16), (0.84, 0.14))        # (width, height) steps of the plinth
NECK = (0.8, 0.1)
CAPITAL = (0.94, 0.62)
SHAFT_HEIGHT = {"short": 1.3, "mid": 1.25, "tall": 2.25}
STATES = ("intact", "chipped", "broken", "split")
BROKEN_AT = 0.55          # share of the shaft a broken pillar keeps
SPLIT_AT = 0.8
# Arch (reference: a wide horseshoe of blocks; the player walks through).
ARCH_INNER = 1.05
ARCH_OUTER = 1.8
ARCH_LEG = 1.1
ARCH_DEPTH = 0.8
ARCH_STONES = 7
ARCH_SQUASH = 0.9
# Rune gate.
GATE_PILLAR = 0.9
GATE_HALF = 1.75          # pillar centres from the middle
GATE_HEIGHT = 3.0
GLYPH = 0.5
GLYPH_BAR = 0.075
# Plaza: paving rings (inner radius, outer radius, stones) inside a rim.
PLAZA_RIM = (3.2, 3.7, 18, 0.14)
PLAZA_RINGS = ((1.85, 3.12, 12), (0.8, 1.78, 7))
PLAZA_CENTRE = 0.72
PAVING = 0.05
# Walls: half widths, the pier's half side and where its wall stump ends.
WALL_DEPTH = 0.6
WALL_HALF = {"long": 1.6, "window": 1.5, "low": 1.3}
PIER_HALF = 0.4
PIER_WALL = 1.7
# Rubble sits in the ground (the seat rule, tools/blender_pixel/props/
# contour_seat.py): a tilted block resting on the ground line reads as
# hovering on hard ground, where the cover is too short to hide the gap.
# A block tilts by up to RUBBLE_TILT (rad) and is built RUBBLE_ROOT (m)
# deeper than its height (more than the tilt lifts a corner), the fallen
# shaft sinks until the highest point of its underside lies RUBBLE_SEAT
# under the ground (a margin for the stones' roughness, well under a sprite
# texel's 3.4 cm of height); what ends below the ground is cut off.
RUBBLE_TILT = 0.12
RUBBLE_ROOT = 0.15
RUBBLE_SEAT = 0.01
GROUND_CUT = ((0.0, 0.0, 0.0), (0.0, 0.0, -1.0))   # the ground plane for `cut`
# A fallen shaft: its length (m), its tilt from upright and its turn (degrees).
FALLEN_LENGTH = 0.95
FALLEN_TILT = 84.0
FALLEN_TURN = -18.0
# Solids of the lone blocks (width, depth): a little inside their stone.
RUBBLE_A_SOLID = (0.7, 0.55)
PEDESTAL_SOLID = (0.7, 0.6)
COURSE = 0.38
BLOCK = (0.5, 0.85)

PILLARS = {f"pillar_{size}_{state}": (size, state) for size in SHAFT_HEIGHT for state in STATES}
ARCH_LEG_X = (ARCH_INNER + ARCH_OUTER) / 2


def build(pset: prop_sets.PropSet) -> None:
    """Builds every prop and exports the set's GLB with its index."""
    import bmesh
    from mathutils import Euler, Vector

    from model_kit import Kit, Piece, arc_points, blade, blob, box_points, crystal, cut, hexa, rng

    kit = Kit(pset.source / "tex", STONE_METRES, {"glow": prop_sets.KEY}, {"panel": PANEL_METRES})
    objects = []

    class Build:
        """One prop's parts before they join its Piece (so breaks can cut them)."""

        def __init__(self, name: str):
            self.name = name
            self.parts: list = []
            self.count = 0

        def rnd(self, *key) -> random.Random:
            return rng(self.name, *key)

        def tone(self) -> str:
            self.count += 1
            return "stone_b" if self.rnd("tone", self.count).random() < SECOND_TONE else "stone"

        def block(self, lo, hi, mat=None, **kw):
            return self.shape(box_points(lo, hi), mat, **kw)

        def shape(self, points, mat=None, **kw):
            self.count += 1
            kw = {"bevel": BEVEL, "rough": ROUGH, **kw}
            part = hexa(points, self.rnd("block", self.count), **kw)
            self.parts.append((part, mat or self.tone()))
            return part

        def add(self, part, mat: str):
            self.parts.append((part, mat))
            return part

        def chip(self, corner, depth: float, parts=None) -> None:
            """Knocks a corner off: `corner` is (point, outward direction)."""
            point, out = corner
            no = Vector(out).normalized()
            for part, _ in parts or self.parts:
                cut(part, Vector(point) - no * depth, no)

        def finish(self) -> None:
            piece = Piece(kit, f"ruins_{self.name}")
            for part, mat in self.parts:
                if part.faces:
                    piece.add(part, mat)
            objects.append(piece.finish())

    def turn(part, euler, about=(0.0, 0.0, 0.0)) -> None:
        bmesh.ops.rotate(part, cent=Vector(about), matrix=Euler(euler).to_matrix(), verts=part.verts[:])

    def move(part, by) -> None:
        bmesh.ops.translate(part, vec=Vector(by), verts=part.verts[:])

    def plate(b: Build, pts, y0: float, y1: float, mat: str) -> None:
        """A polygon in the x/z plane, extruded from y0 to y1."""
        part = bmesh.new()
        front = [part.verts.new((x, y0, z)) for x, z in pts]
        back = [part.verts.new((x, y1, z)) for x, z in pts]
        n = len(pts)
        part.faces.new(front)
        part.faces.new(tuple(reversed(back)))
        for i in range(n):
            part.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]))
        bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
        b.add(part, mat)

    def bar(b: Build, a, c, y0: float, y1: float, mat: str, width: float = GLYPH_BAR) -> None:
        """A straight stroke from a to c (x, z) on a face."""
        along = Vector((c[0] - a[0], c[1] - a[1]))
        across = Vector((-along.y, along.x)).normalized() * width * 0.5
        plate(b, [(a[0] - across.x, a[1] - across.y), (c[0] - across.x, c[1] - across.y),
                  (c[0] + across.x, c[1] + across.y), (a[0] + across.x, a[1] + across.y)], y0, y1, mat)

    def moss(b: Build, at, radius: float, key) -> None:
        b.add(blob(at, radius, b.rnd("moss", key), 0.2, (1.0, 1.0, 0.4)), "moss")

    def vine(b: Build, at, length: float, key, mat: str = "ivy") -> None:
        """Leaf clumps hanging down from `at`."""
        rnd = b.rnd("vine", key)
        x, y, z = at
        while z > at[2] - length:
            b.add(blob((x, y, z), rnd.uniform(0.07, 0.11), rnd, 0.25, (1.0, 0.8, 1.2), 1), mat)
            x += rnd.uniform(-0.06, 0.06)
            z -= rnd.uniform(0.12, 0.18)

    def ivy(b: Build, at, spread: float, height: float, key) -> None:
        """Ivy climbing from the ground at a block's foot."""
        rnd = b.rnd("ivy", key)
        for _ in range(int(14 * spread * height / 0.5)):
            lift = rnd.random() ** 1.6 * height
            reach = spread * (1.0 - 0.6 * lift / height)
            b.add(blob((at[0] + rnd.uniform(-reach, reach), at[1] + rnd.uniform(-0.08, 0.02), at[2] + lift),
                       rnd.uniform(0.08, 0.14), rnd, 0.25, (1.0, 0.7, 0.9), 1), "ivy")

    # --- Pillars --------------------------------------------------------------

    def shaft(b: Build, z0: float, z1: float) -> list:
        """Four corner posts and frame bands round the recessed ornament panel."""
        start = len(b.parts)
        half = SHAFT / 2
        inner = PANEL_EDGE
        b.block((-inner + PANEL_PLATE, -inner + PANEL_PLATE, z0), (inner - PANEL_PLATE, inner - PANEL_PLATE, z1),
                "stone_b", bevel=0.0, cuts=0)
        for lo, hi in (((-inner, -inner), (inner, -inner + PANEL_PLATE)), ((-inner, inner - PANEL_PLATE), (inner, inner)),
                       ((-inner, -inner), (-inner + PANEL_PLATE, inner)), ((inner - PANEL_PLATE, -inner), (inner, inner))):
            b.block((*lo, z0), (*hi, z1), "panel", bevel=0.0, rough=0.0, cuts=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                lo = (min(sx * half, sx * (half - POST)), min(sy * half, sy * (half - POST)), z0)
                hi = (max(sx * half, sx * (half - POST)), max(sy * half, sy * (half - POST)), z1)
                b.block(lo, hi, "stone", bevel=0.015, cuts=0)
        for low, high in ((z0, z0 + BAND), (z1 - BAND, z1)):
            b.block((-half, -half, low), (half, half, high), "stone", bevel=0.015, cuts=0)
        return b.parts[start:]

    def pillar(name: str, size: str, state: str) -> None:
        b = Build(name)
        rnd = b.rnd("state")
        z = 0.0
        if size != "short":
            for width, height in BASE:
                b.block((-width / 2, -width / 2, z), (width / 2, width / 2, z + height - 0.01), "stone_b")
                z += height
        top = z + SHAFT_HEIGHT[size]
        body = shaft(b, z, top)
        head = body
        if size != "short" and state in ("intact", "chipped"):
            start = len(b.parts)
            b.block((-NECK[0] / 2, -NECK[0] / 2, top), (NECK[0] / 2, NECK[0] / 2, top + NECK[1]), "stone_b", cuts=0)
            b.block((-CAPITAL[0] / 2, -CAPITAL[0] / 2, top + NECK[1]),
                    (CAPITAL[0] / 2, CAPITAL[0] / 2, top + NECK[1] + CAPITAL[1]), "stone", rough=0.015)
            top += NECK[1] + CAPITAL[1]
            head = b.parts[start:]
        reach = (CAPITAL[0] if size != "short" else SHAFT) / 2
        if state == "chipped":
            # Corners knocked off the head (the capital, or a short shaft's top).
            b.chip(((reach, -reach, top), (1.0, -1.0, 0.9)), rnd.uniform(0.16, 0.22), head)
            b.chip(((-reach, -reach, top - 0.3), (-1.0, -0.7, 0.1)), rnd.uniform(0.07, 0.1), head)
            b.chip(((-reach, reach, top), (-1.0, 0.5, 1.0)), rnd.uniform(0.1, 0.15), head)
        elif state in ("broken", "split"):
            share = BROKEN_AT if state == "broken" else SPLIT_AT
            level = z + SHAFT_HEIGHT[size] * share
            for part, mat in body:
                if state == "broken":
                    # Every post breaks at its own height: a jagged stump.
                    drop = -0.12 if mat == "panel" else rnd.uniform(-0.1, 0.22)
                    cut(part, (0.0, 0.0, level + drop), (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), 1.0))
                else:
                    # A slanting break, higher on the left, each post on its own.
                    drop = -0.08 if mat == "panel" else rnd.uniform(-0.08, 0.1)
                    cut(part, (0.0, 0.0, level + drop), (0.5 + rnd.uniform(-0.1, 0.1), rnd.uniform(-0.2, 0.3), 1.0))
        b.finish()

    # --- Rubble ----------------------------------------------------------------

    def chunk(b: Build, at, size, key, mat=None, chips: int = 2, rest: float = 0.0) -> None:
        """A tilted block of `size` above the ground at `at` (x, y), rooted
        in the ground or, with `rest`, in the blocks it lies on at that height."""
        rnd = b.rnd("chunk", key)
        assert (size[0] + size[1]) / 2 * math.sin(RUBBLE_TILT) < RUBBLE_ROOT, f"{b.name}: a tilted corner would hover"
        lo = (-size[0] / 2, -size[1] / 2, -RUBBLE_ROOT)
        hi = (size[0] / 2, size[1] / 2, size[2])
        part = b.block(lo, hi, mat, bevel=0.035, rough=0.03)
        for _ in range(chips):
            sx, sy = rnd.choice((-1, 1)), rnd.choice((-1, 1))
            no = Vector((sx * rnd.uniform(0.5, 1.0), sy * rnd.uniform(0.5, 1.0), rnd.uniform(0.4, 1.0))).normalized()
            cut(part, Vector((sx * size[0] / 2, sy * size[1] / 2, size[2])) - no * rnd.uniform(0.25, 0.4) * min(size), no)
        turn(part, (rnd.uniform(-RUBBLE_TILT, RUBBLE_TILT), rnd.uniform(-RUBBLE_TILT, RUBBLE_TILT),
                    rnd.uniform(0.0, math.pi)))
        move(part, (at[0], at[1], rest))
        cut(part, *GROUND_CUT)

    def rubble(name: str) -> None:
        b = Build(name)
        if name == "rubble_a":
            chunk(b, (0.0, 0.0), (0.75, 0.6, 0.45), 0)
        elif name == "rubble_b":
            chunk(b, (-0.08, 0.0), (0.36, 0.3, 0.22), 0)
            chunk(b, (0.22, -0.1), (0.18, 0.16, 0.12), 1, chips=1)
        elif name == "rubble_c":
            chunk(b, (-0.3, 0.1), (0.6, 0.5, 0.4), 0)
            chunk(b, (0.3, -0.05), (0.42, 0.36, 0.28), 1)
            chunk(b, (0.05, -0.35), (0.24, 0.2, 0.15), 2, chips=1)
        elif name == "rubble_d":
            # A fallen shaft piece with its ornament panel, and two chunks.
            piece = shaft(b, 0.0, 1.1)
            rnd = b.rnd("fall")
            underside = []
            for part, mat in piece:
                cut(part, (0.0, 0.0, FALLEN_LENGTH + (0.0 if mat == "panel" else rnd.uniform(-0.1, 0.12))),
                    (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), 1.0))
                # It lies on its +x side: the stone standing proud of the panel there.
                if mat == "stone":
                    underside += [v for v in part.verts if v.co.x > PANEL_EDGE]
                turn(part, (0.0, math.radians(FALLEN_TILT), 0.0))
                turn(part, (0.0, 0.0, math.radians(FALLEN_TURN)))
                move(part, (-0.5, 0.0, SHAFT / 2))
            drop = max(v.co.z for v in underside) + RUBBLE_SEAT
            for part, _ in piece:
                move(part, (0.0, 0.0, -drop))
                cut(part, *GROUND_CUT)
            chunk(b, (0.75, -0.2), (0.34, 0.3, 0.22), 0)
            chunk(b, (0.55, 0.35), (0.26, 0.22, 0.16), 1, chips=1)
        else:
            chunk(b, (-0.35, 0.05), (0.7, 0.55, 0.38), 0, chips=1)
            chunk(b, (0.38, 0.0), (0.62, 0.5, 0.36), 1, chips=1)
            chunk(b, (0.02, 0.02), (0.6, 0.46, 0.32), 2, rest=0.37)
            chunk(b, (0.2, -0.5), (0.26, 0.2, 0.16), 3, chips=1)
        b.finish()

    # --- Arch ------------------------------------------------------------------

    def arch(name: str, green: bool) -> None:
        b = Build(name)
        half = ARCH_DEPTH / 2
        for side in (-1, 1):
            x0, x1 = sorted((side * ARCH_INNER, side * ARCH_OUTER))
            b.block((x0, -half, 0.0), (x1, half, ARCH_LEG * 0.5 - JOINT))
            b.block((x0, -half, ARCH_LEG * 0.5), (x1, half, ARCH_LEG - JOINT))
        rnd = b.rnd("ring")
        gap = JOINT / ARCH_OUTER
        for i in range(ARCH_STONES):
            a0 = math.pi * i / ARCH_STONES + gap
            a1 = math.pi * (i + 1) / ARCH_STONES - gap
            outer = ARCH_OUTER + rnd.uniform(-0.04, 0.05) + (0.06 if i == ARCH_STONES // 2 else 0.0)
            points = arc_points(ARCH_INNER, outer, a0, a1, -half, half, True)
            b.shape([(x, y, ARCH_LEG + z * ARCH_SQUASH) for x, y, z in points], rough=0.015)
        crown = ARCH_LEG + ARCH_OUTER * ARCH_SQUASH
        if green:
            for k, (x, lift, radius) in enumerate(((-0.9, -0.3, 0.3), (-0.3, -0.03, 0.34), (0.5, -0.1, 0.26),
                                                   (1.25, -0.52, 0.22))):
                moss(b, (x, rnd.uniform(-0.12, 0.12), crown + lift), radius, k)
            under = ARCH_LEG + ARCH_INNER * ARCH_SQUASH
            for k, (x, drop, length) in enumerate(((-0.55, 0.14, 0.75), (0.35, 0.05, 0.5), (0.8, 0.3, 0.9))):
                vine(b, (x, -half - 0.03, under - drop + 0.25), length, k)
            vine(b, (1.45, -half - 0.03, 1.9), 0.7, 3)
            # A sprout on the crown.
            for yaw in (0.4, 2.6):
                b.add(blade((1.0, 0.0, crown - 0.3), yaw, 0.45, 0.14, 1.6, 1.4), "ivy")
            ivy(b, (-1.45, -half, 0.0), 0.4, 0.6, 0)
        b.finish()

    # --- Gate, plaza, pedestal ---------------------------------------------------

    def glyphs(b: Build, x: float, y: float, side: int) -> None:
        """Triangle, ring and square in the key colour on a pillar face."""
        y0, y1 = sorted((y, y - side * 0.02))
        h = GLYPH / 2
        for z, kind in ((2.35, "triangle"), (1.7, "ring"), (1.05, "square")):
            if kind == "triangle":
                pts = [(x - h, z - h), (x + h, z - h), (x, z + h)]
            elif kind == "square":
                pts = [(x - h, z - h), (x + h, z - h), (x + h, z + h), (x - h, z + h)]
            else:
                pts = [(x + h * math.cos(math.tau * i / 8), z + h * math.sin(math.tau * i / 8)) for i in range(8)]
            for i, a in enumerate(pts):
                bar(b, a, pts[(i + 1) % len(pts)], y0, y1, "glow")

    def gate(name: str, green: bool) -> None:
        b = Build(name)
        half = GATE_PILLAR / 2
        frame = 0.14
        for side in (-1, 1):
            cx = side * GATE_HALF
            b.block((cx - half - 0.06, -half - 0.06, 0.0), (cx + half + 0.06, half + 0.06, 0.5 - JOINT), "stone_b")
            for z0, z1 in ((0.5, 1.75), (1.75, GATE_HEIGHT)):
                b.block((cx - half, -half + 0.06, z0), (cx + half, half - 0.06, z1 - JOINT))
            for face in (-1, 1):
                y_in, y_out = face * (half - 0.06), face * half
                y0, y1 = sorted((y_in, y_out))
                for x0, x1 in ((cx - half, cx - half + frame), (cx + half - frame, cx + half)):
                    b.block((x0, y0, 0.5), (x1, y1, GATE_HEIGHT - JOINT), "stone", bevel=0.012, cuts=0)
                for z0, z1 in ((0.5, 0.5 + frame), (GATE_HEIGHT - JOINT - frame, GATE_HEIGHT - JOINT)):
                    b.block((cx - half + frame, y0, z0), (cx + half - frame, y1, z1), "stone", bevel=0.012, cuts=0)
                plate(b, [(cx - half + frame, 0.5 + frame), (cx + half - frame, 0.5 + frame),
                          (cx + half - frame, GATE_HEIGHT - frame), (cx - half + frame, GATE_HEIGHT - frame)],
                      *sorted((y_in, y_in + face * 0.02)), "panel")
                glyphs(b, cx, y_in + face * 0.04, face)
        # Lintel: end blocks on the pillars, two haunches, a raised keystone
        # with the glowing slot.
        z = GATE_HEIGHT
        ends = GATE_HALF + half + 0.15
        for side in (-1, 1):
            x0, x1 = sorted((side * ends, side * 1.25))
            b.block((x0, -half - 0.03, z), (x1, half + 0.03, z + 0.75), rough=0.015)
            x0, x1 = sorted((side * (1.25 - JOINT), side * 0.62))
            b.block((x0, -half, z), (x1, half, z + 0.85), rough=0.015)
        b.block((-0.6, -half - 0.08, z - 0.05), (0.6, half + 0.08, z + 0.95), "stone", rough=0.015)
        for face in (-1, 1):
            y = face * (half + 0.08)
            plate(b, [(-0.42, z + 0.28), (0.42, z + 0.28), (0.42, z + 0.6), (-0.42, z + 0.6)],
                  *sorted((y, y + face * 0.02)), "panel")
            plate(b, [(-0.3, z + 0.36), (0.3, z + 0.36), (0.3, z + 0.52), (-0.3, z + 0.52)],
                  *sorted((y + face * 0.02, y + face * 0.04)), "glow")
        if green:
            for k, side in enumerate((-1, 1)):
                ivy(b, (side * GATE_HALF, -half - 0.08, 0.0), 0.55, 1.0 if side < 0 else 0.7, k)
                ivy(b, (side * (GATE_HALF - half - 0.05), 0.0, 0.0), 0.3, 0.6, k + 2)
        b.finish()

    def ring(b: Build, r0: float, r1: float, stones: int, z1: float, phase: float) -> None:
        gap = JOINT * 1.4 / r1
        for i in range(stones):
            a0 = phase + math.tau * i / stones + gap
            a1 = phase + math.tau * (i + 1) / stones - gap
            b.shape(arc_points(r0, r1, a0, a1, 0.0, z1, False), bevel=0.02, rough=0.008)

    def plaza(name: str) -> None:
        b = Build(name)
        rim0, rim1, stones, height = PLAZA_RIM
        # The bed the joints show.
        b.add(_disc(rim1 - 0.03, 0.012), "panel")
        ring(b, rim0, rim1, stones, height, 0.0)
        for k, (r0, r1, count) in enumerate(PLAZA_RINGS):
            ring(b, r0, r1, count, PAVING, 0.2 + 0.31 * k)
        centre = _disc(PLAZA_CENTRE, PAVING)
        b.add(centre, "stone_b")
        b.finish()

    def _disc(radius: float, height: float, sides: int = 20):
        part = bmesh.new()
        low = [part.verts.new((radius * math.cos(math.tau * i / sides), radius * math.sin(math.tau * i / sides), 0.0))
               for i in range(sides)]
        high = [part.verts.new((v.co.x, v.co.y, height)) for v in low]
        part.faces.new(high)
        for i in range(sides):
            j = (i + 1) % sides
            part.faces.new((low[i], low[j], high[j], high[i]))
        return part

    def pedestal(name: str) -> None:
        b = Build(name)
        rnd = b.rnd("stump")
        part = b.shape([(-0.4, -0.34, 0.0), (0.4, -0.34, 0.0), (0.4, 0.34, 0.0), (-0.4, 0.34, 0.0),
                        (-0.3, -0.27, 0.52), (0.3, -0.27, 0.52), (0.3, 0.27, 0.52), (-0.3, 0.27, 0.52)],
                       "stone_b", bevel=0.04, rough=0.03)
        cut(part, (0.24, -0.2, 0.46), (0.8, -0.6, 0.7))
        cut(part, (-0.26, 0.0, 0.5), (-0.7, 0.2, 0.9))
        for base, radius, height, lean in (((0.0, 0.0, 0.42), 0.15, 0.68, (0.03, 0.0)),
                                           ((0.17, -0.06, 0.4), 0.09, 0.4, (0.12, -0.03)),
                                           ((-0.16, 0.04, 0.4), 0.08, 0.34, (-0.1, 0.02))):
            b.add(crystal(base, radius, height, rnd, lean), "glow")
        b.finish()

    # --- Walls -------------------------------------------------------------------

    def masonry(b: Build, x0: float, x1: float, y0: float, y1: float, top_at, key, hole=None) -> None:
        """Coursed blocks up to the broken top line `top_at(x)`; `hole(x, z)`
        leaves an opening."""
        rnd = b.rnd("wall", key)
        peak = max(top_at(x0 + (x1 - x0) * i / 20) for i in range(21))
        z, row = 0.0, 0
        while z < peak:
            height = COURSE * rnd.uniform(0.9, 1.1)
            x = x0 - (rnd.uniform(0.2, 0.45) if row % 2 else 0.0)
            while x < x1:
                width = rnd.uniform(*BLOCK)
                bx0, bx1 = max(x, x0), min(x + width, x1)
                middle = (bx0 + bx1) / 2
                x += width
                if bx1 - bx0 < 0.15 or z + height * 0.5 > top_at(middle) or (hole and hole(middle, z + height / 2)):
                    continue
                part = b.block((bx0 + JOINT / 2, y0, z), (bx1 - JOINT / 2, y1, z + height - JOINT), rough=0.014)
                if z + height * 1.5 > top_at(middle):
                    # The top course is broken.
                    side = rnd.choice((-1, 1))
                    no = Vector((side * rnd.uniform(0.3, 0.9), rnd.uniform(-0.4, 0.4), 1.0)).normalized()
                    corner = Vector((bx1 if side > 0 else bx0, 0.0, z + height))
                    cut(part, corner - no * rnd.uniform(0.08, 0.2), no)
            z += height
            row += 1

    def steps(points):
        """A broken top line through (x, height) points, linear between them."""
        def top_at(x: float) -> float:
            for (xa, za), (xb, zb) in zip(points, points[1:]):
                if x <= xb:
                    return za + (zb - za) * max(0.0, min(1.0, (x - xa) / (xb - xa)))
            return points[-1][1]
        return top_at

    def wall(name: str, green: bool) -> None:
        b = Build(name)
        half = WALL_DEPTH / 2
        kind = name.removeprefix("wall_").removesuffix("_green")
        if kind == "long":
            masonry(b, -WALL_HALF[kind], WALL_HALF[kind], -half, half,
                    steps([(-WALL_HALF[kind], 2.7), (-0.9, 2.5), (-0.2, 1.7), (0.6, 1.5), (WALL_HALF[kind], 0.8)]), 0)
        elif kind == "low":
            masonry(b, -WALL_HALF[kind], WALL_HALF[kind], -half, half,
                    steps([(-WALL_HALF[kind], 0.6), (-0.3, 1.0), (0.4, 0.5), (WALL_HALF[kind], 0.75)]), 0)
        elif kind == "pier":
            masonry(b, -PIER_HALF, PIER_HALF, -PIER_HALF, PIER_HALF, steps([(-PIER_HALF, 3.5), (PIER_HALF, 3.1)]), 0)
            masonry(b, PIER_HALF + JOINT, PIER_WALL, -half, half,
                    steps([(PIER_HALF, 2.1), (1.0, 1.2), (PIER_WALL, 0.5)]), 1)
        else:
            width, sill, spring = 0.8, 1.3, 2.0
            def window(x: float, z: float) -> bool:
                return abs(x) < width / 2 + 0.25 and sill - 0.1 < z < spring + width / 2 + 0.25
            masonry(b, -WALL_HALF[kind], WALL_HALF[kind], -half, half,
                    steps([(-WALL_HALF[kind], 2.6), (-0.9, 3.3), (0.5, 3.2), (0.9, 2.5), (WALL_HALF[kind], 2.9)]),
                    0, window)
            # The opening's own stones: sill, jambs and an arch of small blocks.
            b.block((-width / 2 - 0.25, -half - 0.04, sill - 0.3), (width / 2 + 0.25, half + 0.04, sill - 0.1), "stone_b")
            for side in (-1, 1):
                x0, x1 = sorted((side * width / 2, side * (width / 2 + 0.24)))
                b.block((x0, -half, sill - 0.1 + JOINT), (x1, half, spring - JOINT))
            for i in range(5):
                a0, a1 = math.pi * i / 5 + 0.03, math.pi * (i + 1) / 5 - 0.03
                b.shape(arc_points(width / 2, width / 2 + 0.26, a0, a1, -half - 0.02, half + 0.02, True,
                                   (0.0, 0.0, spring)), bevel=0.02)
        if green:
            if kind == "long":
                ivy(b, (-1.1, -half - 0.02, 0.0), 0.5, 1.3, 0)
                moss(b, (-1.2, 0.0, 2.62), 0.3, 0)
                vine(b, (0.2, -half - 0.03, 1.65), 0.8, 0)
            else:
                ivy(b, (1.0, -half - 0.02, 0.0), 0.5, 1.5, 0)
                vine(b, (-0.2, -half - 0.03, 1.25), 0.6, 0)
                moss(b, (-0.6, 0.0, 3.3), 0.28, 0)
        b.finish()

    for name, (size, state) in PILLARS.items():
        pillar(name, size, state)
    for name in ("rubble_a", "rubble_b", "rubble_c", "rubble_d", "rubble_e"):
        rubble(name)
    for green in (False, True):
        suffix = "_green" if green else ""
        arch("arch" + suffix, green)
        gate("gate" + suffix, green)
        wall("wall_long" + suffix, green)
        wall("wall_window" + suffix, green)
    wall("wall_low", False)
    wall("wall_pier", False)
    plaza("plaza")
    pedestal("pedestal")
    index = kit.export(pset.glb, pset.source / "ruins_split.json", objects)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
