"""The title scene's models (Blender side of `title_props.py`; user 2026-10-15:
the scene of the title's ChatGPT mockup rebuilt in Blender for depth): the
altar the codex floats over, the rune stones round it and the rock pillars
of the screen's corners. Hewn blocks from `model_kit.py` in the ruins' way
(`ruin_models.py`); the runes carry the key colour (`prop_sets.KEY`): the
glow mask the title pulses. Each model stands on its pivot (0, 0), front
towards -y; the stones float (no ground).
"""
from __future__ import annotations

import math
import random
from types import SimpleNamespace

import prop_sets

STONE_METRES = 2.0
PANEL_METRES = 0.5
JOINT = 0.03
BEVEL = 0.025
ROUGH = 0.01
SECOND_TONE = 0.35
# The altar: the rim of blocks (inner, outer radius, stones, height, the
# height's spread), the paving rings inside (inner, outer, stones), the
# centre slab, the paving's height; stones of the rim that stand higher at
# the back, and the loose blocks outside it.
ALTAR_RIM = (5.0, 6.1, 24, 0.7, 0.22)
ALTAR_RINGS = ((3.4, 4.88, 20), (1.8, 3.28, 14))
ALTAR_CENTRE = 1.68
PAVING = 0.06
TALL_RIM = {2: 1.2, 5: 1.5, 6: 1.1, 11: 1.0, 17: 1.3, 19: 1.6, 20: 1.0}
# Rim stones that are gone (gaps) and how far the others lean outward (rad).
RIM_GAPS = (9, 14)
RIM_LEAN = 0.12
RIM_BEVEL, RIM_ROUGH = 0.07, 0.045
FALLEN = ((4.2, 6.6, 0.4), (-5.8, 5.6, 0.35), (6.7, -2.0, 0.3))
# The rune inlay: rings (radius, width), the diamonds between them, the
# star in the middle, the ticks across the outer band; its height above the paving.
RUNE_RINGS = ((4.15, 0.1), (2.55, 0.1), (1.1, 0.06))
RUNE_DIAMONDS = (3.35, 8, 0.22)
RUNE_STAR = (1.0, 0.16)
RUNE_TICKS = ((2.65, 4.05), 4, 0.07)
INLAY = 0.012
# Rune stones: (width, height, depth, lean, the rune's shape) in metres; the
# shapes are rune glyphs as line segments on the stone's front (unit square).
STONES = (
    (0.9, 1.4, 0.55, 0.12, "diamond"),
    (1.5, 2.0, 0.7, -0.08, "cross"),
    (1.0, 2.0, 0.6, 0.05, "crescent"),
    (1.35, 1.8, 0.65, -0.12, "star"),
    (1.05, 1.25, 0.55, 0.1, "spiral"),
)
GLYPHS = {
    "diamond": [((0.5, 0.2), (0.75, 0.5)), ((0.75, 0.5), (0.5, 0.8)), ((0.5, 0.8), (0.25, 0.5)), ((0.25, 0.5), (0.5, 0.2))],
    "cross": [((0.5, 0.12), (0.5, 0.88)), ((0.3, 0.5), (0.7, 0.5)), ((0.38, 0.3), (0.62, 0.3))],
    "crescent": [((0.6, 0.2), (0.4, 0.35)), ((0.4, 0.35), (0.38, 0.6)), ((0.38, 0.6), (0.6, 0.8))],
    "star": [((0.5, 0.15), (0.5, 0.85)), ((0.25, 0.5), (0.75, 0.5)), ((0.35, 0.35), (0.65, 0.65))],
    "spiral": [((0.5, 0.5), (0.65, 0.5)), ((0.65, 0.5), (0.65, 0.7)), ((0.65, 0.7), (0.35, 0.7)), ((0.35, 0.7), (0.35, 0.3)),
               ((0.35, 0.3), (0.75, 0.3))],
}
GLYPH_BAR = 0.08
# Pillar clusters for the corners: (x, height, width) per shaft in metres,
# and the runes on the tallest: (shaft index, height share of the rune's middle).
CLUSTERS = {
    "pillars_left": ([(0.0, 6.4, 1.0), (1.05, 4.6, 0.85), (-1.1, 3.0, 0.9), (2.0, 2.4, 0.8), (-2.2, 1.4, 1.0), (2.9, 1.0, 0.9)],
                     [(0, 0.62), (1, 0.45)]),
    "pillars_right": ([(0.0, 7.0, 1.05), (-1.1, 4.0, 0.9), (1.0, 5.2, 0.8), (-2.1, 2.2, 0.9), (2.0, 1.8, 1.0), (-3.0, 1.0, 0.8)],
                      [(0, 0.6), (2, 0.5)]),
}
RUNE_PANEL = (0.5, 1.4)   # width, height of a pillar's rune panel (m)
PILLAR_BEVEL, PILLAR_ROUGH = 0.06, 0.05
RUBBLE = 7                # loose blocks at a cluster's foot


def build(pset: prop_sets.PropSet) -> None:
    """Builds every model and exports the set's GLB with its index."""
    import bmesh
    from mathutils import Euler, Vector

    from model_kit import Kit, Piece, arc_points, box_points, cut, hexa, rng

    import title_islands

    kit = Kit(pset.source / "tex", STONE_METRES, {"glow": prop_sets.KEY, **title_islands.FLATS},
              {"panel": PANEL_METRES, **title_islands.PATTERN_METRES})
    objects = []

    class Build:
        def __init__(self, name: str):
            self.name = name
            self.parts: list = []
            self.count = 0

        def rnd(self, *key) -> random.Random:
            return rng(self.name, *key)

        def tone(self) -> str:
            self.count += 1
            return "stone_b" if self.rnd("tone", self.count).random() < SECOND_TONE else "stone"

        def shape(self, points, mat=None, **kw):
            self.count += 1
            kw = {"bevel": BEVEL, "rough": ROUGH, **kw}
            part = hexa(points, self.rnd("block", self.count), **kw)
            self.parts.append((part, mat or self.tone()))
            return part

        def add(self, part, mat: str):
            self.parts.append((part, mat))
            return part

        def finish(self) -> None:
            piece = Piece(kit, f"title_{self.name}")
            for part, mat in self.parts:
                if part.faces:
                    piece.add(part, mat)
            objects.append(piece.finish())

    def turn(part, euler, about=(0.0, 0.0, 0.0)) -> None:
        bmesh.ops.rotate(part, cent=Vector(about), matrix=Euler(euler).to_matrix(), verts=part.verts[:])

    def disc(radius: float, z0: float, z1: float, sides: int = 32):
        part = bmesh.new()
        low = [part.verts.new((radius * math.cos(math.tau * i / sides), radius * math.sin(math.tau * i / sides), z0))
               for i in range(sides)]
        high = [part.verts.new((v.co.x, v.co.y, z1)) for v in low]
        part.faces.new(high)
        part.faces.new(tuple(reversed(low)))
        for i in range(sides):
            j = (i + 1) % sides
            part.faces.new((low[i], low[j], high[j], high[i]))
        return part

    def band(r0: float, r1: float, z0: float, z1: float, a0: float = 0.0, a1: float = math.tau, sides: int = 64):
        """A flat annulus (or a stretch of one) from r0 to r1."""
        part = bmesh.new()
        n = max(2, int(sides * (a1 - a0) / math.tau))
        rings = []
        for r in (r0, r1):
            for z in (z0, z1):
                rings.append([part.verts.new((r * math.cos(a0 + (a1 - a0) * i / n), r * math.sin(a0 + (a1 - a0) * i / n), z))
                              for i in range(n + 1)])
        inner_lo, inner_hi, outer_lo, outer_hi = rings
        for i in range(n):
            part.faces.new((inner_hi[i], outer_hi[i], outer_hi[i + 1], inner_hi[i + 1]))
            part.faces.new((outer_lo[i], outer_lo[i + 1], outer_hi[i + 1], outer_hi[i]))
            part.faces.new((inner_lo[i + 1], inner_lo[i], inner_hi[i], inner_hi[i + 1]))
        return part

    def flat_poly(points, z0: float, z1: float):
        part = bmesh.new()
        low = [part.verts.new((x, y, z0)) for x, y in points]
        high = [part.verts.new((x, y, z1)) for x, y in points]
        part.faces.new(high)
        n = len(points)
        for i in range(n):
            j = (i + 1) % n
            part.faces.new((low[i], low[j], high[j], high[i]))
        return part

    def bar(a, b, width: float, z0: float, z1: float):
        """A straight inlay strip from point a to b (x, y)."""
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length * width / 2, dx / length * width / 2
        return flat_poly([(a[0] + nx, a[1] + ny), (b[0] + nx, b[1] + ny), (b[0] - nx, b[1] - ny), (a[0] - nx, a[1] - ny)], z0, z1)

    def ring(b: Build, r0: float, r1: float, stones: int, z1: float, phase: float, tall=None, spread: float = 0.0,
             gaps=(), lean: float = 0.0, bevel: float = 0.03, rough: float = 0.012) -> None:
        gap = JOINT * 1.4 / r1
        for i in range(stones):
            if i in gaps:
                continue
            a0 = phase + math.tau * i / stones + gap
            a1 = phase + math.tau * (i + 1) / stones - gap
            rnd = b.rnd("rim", i)
            top = (tall or {}).get(i, z1 + (rnd.random() - 0.5) * 2 * spread)
            part = b.shape(arc_points(r0, r1, a0, a1, 0.0, top, False), bevel=bevel, rough=rough)
            if lean:
                mid = (a0 + a1) / 2
                tilt = rnd.uniform(-lean, lean)
                turn(part, (-math.sin(mid) * tilt, math.cos(mid) * tilt, 0.0), (r1 * math.cos(mid), r1 * math.sin(mid), 0.0))

    def altar(name: str) -> None:
        b = Build(name)
        rim0, rim1, stones, height, spread = ALTAR_RIM
        b.add(disc(rim1 - 0.03, 0.0, 0.012), "panel")
        ring(b, rim0, rim1, stones, height, 0.1, TALL_RIM, spread, RIM_GAPS, RIM_LEAN, RIM_BEVEL, RIM_ROUGH)
        for k, (r0, r1, count) in enumerate(ALTAR_RINGS):
            ring(b, r0, r1, count, PAVING, 0.2 + 0.31 * k)
        b.add(disc(ALTAR_CENTRE, 0.0, PAVING), "stone_b")
        z0, z1 = PAVING - 0.002, PAVING + INLAY
        for radius, width in RUNE_RINGS:
            b.add(band(radius - width / 2, radius + width / 2, z0, z1), "glow")
        r, count, size = RUNE_DIAMONDS
        for i in range(count):
            a = math.tau * i / count + math.tau / (2 * count)
            cx, cy = r * math.cos(a), r * math.sin(a)
            b.add(flat_poly([(cx + size, cy), (cx, cy + size), (cx - size, cy), (cx, cy - size)], z0, z1), "glow")
        reach, waist = RUNE_STAR
        star = []
        for i in range(8):
            a = math.tau * i / 8
            rr = reach if i % 2 == 0 else waist
            star.append((rr * math.cos(a), rr * math.sin(a)))
        b.add(flat_poly(star, z0, z1), "glow")
        (t0, t1), ticks, width = RUNE_TICKS
        for i in range(ticks):
            a = math.tau * i / ticks
            b.add(bar((t0 * math.cos(a), t0 * math.sin(a)), (t1 * math.cos(a), t1 * math.sin(a)), width, z0, z1), "glow")
        for k, (x, y, size) in enumerate(FALLEN):
            rnd = b.rnd("fallen", k)
            part = b.shape(box_points((x - size, y - size * 0.8, -0.05), (x + size, y + size * 0.8, size * 1.1)),
                           bevel=0.04, rough=0.02)
            turn(part, (rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), rnd.uniform(0, math.pi)), (x, y, 0.0))
        b.finish()

    def stone(name: str, spec: tuple) -> None:
        width, height, depth, lean, glyph = spec
        b = Build(name)
        rnd = b.rnd("shape")
        w, h, d = width / 2, height, depth / 2
        # A rough fragment: a narrower top and bottom, the corners jittered.
        points = [(-w * 0.7, -d, 0.0), (w * 0.6, -d, 0.0), (w * 0.6, d, 0.0), (-w * 0.7, d, 0.0),
                  (-w, -d, h * 0.55), (w, -d, h * 0.5), (w, d, h * 0.5), (-w, d, h * 0.55)]
        body = b.shape([(x + rnd.uniform(-0.06, 0.06), y, z) for x, y, z in points], "stone_b", bevel=0.06, rough=0.03)
        top = b.shape([(-w, -d, h * 0.55), (w, -d, h * 0.5), (w, d, h * 0.5), (-w, d, h * 0.55),
                       (-w * 0.3, -d * 0.8, h), (w * 0.35, -d * 0.8, h * 0.95), (w * 0.35, d * 0.8, h * 0.95), (-w * 0.3, d * 0.8, h)],
                      "stone_b", bevel=0.06, rough=0.03)
        cut(top, (w * 0.5, 0.0, h * 0.8), (0.7, -0.2, 0.7))
        for a, c in GLYPHS[glyph]:
            ax, az = -w * 0.55 + a[0] * w * 1.1, h * 0.12 + (1 - a[1]) * h * 0.76
            cx, cz = -w * 0.55 + c[0] * w * 1.1, h * 0.12 + (1 - c[1]) * h * 0.76
            strip = bar((ax, az), (cx, cz), GLYPH_BAR, 0.0, 0.03)
            # Stand the strip on the front face (x/z plane at y = -d).
            for v in strip.verts:
                x, y, z = v.co.x, v.co.y, v.co.z
                v.co = Vector((x, -d - z, y))
            b.add(strip, "glow")
        for part, _ in b.parts:
            turn(part, (0.0, lean, 0.0), (0.0, 0.0, h / 2))
        b.finish()

    def pillars(name: str, shafts: list, runes: list) -> None:
        """Rugged rock columns: courses that shift and narrow, broken slanted
        tops, rubble at the foot."""
        b = Build(name)
        for k, (x, height, width) in enumerate(shafts):
            rnd = b.rnd("shaft", k)
            z, shift = 0.0, 0.0
            while z < height - 0.05:
                course = min(height - z, rnd.uniform(0.7, 1.4))
                w = width * rnd.uniform(0.82, 1.0) * (1.0 - 0.18 * z / max(height, 1.0))
                shift += rnd.uniform(-0.07, 0.07)
                part = b.shape(box_points((x + shift - w / 2, -w / 2, z), (x + shift + w / 2, w / 2, z + course)),
                               bevel=PILLAR_BEVEL, rough=PILLAR_ROUGH)
                turn(part, (rnd.uniform(-0.04, 0.04), rnd.uniform(-0.05, 0.05), rnd.uniform(-0.12, 0.12)), (x + shift, 0.0, z))
                z += course + 0.03
            top = b.parts[-1][0]
            cut(top, (x + rnd.uniform(-0.2, 0.2), 0.0, height - rnd.uniform(0.3, 0.7)), (rnd.uniform(-0.9, 0.9), rnd.uniform(-0.3, 0.3), 1.0))
        rnd = b.rnd("rubble")
        left = min(x - w / 2 for x, _, w in shafts) - 0.4
        right = max(x + w / 2 for x, _, w in shafts) + 0.4
        for k in range(RUBBLE):
            cx, size = rnd.uniform(left, right), rnd.uniform(0.25, 0.55)
            part = b.shape(box_points((cx - size, -size - 0.6, -0.05), (cx + size, size - 0.6, size * 1.2)), bevel=0.06, rough=0.04)
            turn(part, (rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2), rnd.uniform(0, math.pi)), (cx, -0.6, 0.0))
        for k, share in runes:
            x, height, width = shafts[k]
            pw, ph = RUNE_PANEL
            zc = height * share
            for a, c in GLYPHS["cross" if k == 0 else "diamond"]:
                ax, az = x - pw / 2 + a[0] * pw, zc - ph / 2 + (1 - a[1]) * ph
                cx, cz = x - pw / 2 + c[0] * pw, zc - ph / 2 + (1 - c[1]) * ph
                strip = bar((ax, az), (cx, cz), GLYPH_BAR * 1.3, 0.0, 0.03)
                for v in strip.verts:
                    vx, vy, vz = v.co.x, v.co.y, v.co.z
                    v.co = Vector((vx, -width / 2 - vz, vy))
                b.add(strip, "glow")
        b.finish()

    altar("altar")
    for k, spec in enumerate(STONES):
        stone(f"stone_{k}", spec)
    for name, (shafts, runes) in CLUSTERS.items():
        pillars(name, shafts, runes)
    title_islands.build(SimpleNamespace(Build=Build, turn=turn, flat_poly=flat_poly, glyphs=GLYPHS))
    # No triangle limit for the title (user 2026-10-15: no polygon limit for the scene's rebuild).
    kit.export(pset.glb, pset.source / "title_split.json", objects, max_triangles=None)
