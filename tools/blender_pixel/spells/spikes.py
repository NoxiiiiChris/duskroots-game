"""The earth spikes of Erdstoß (pure), Documentation/plan/spells.md §2, §5: the ground rises in front of the
caster as a cluster of faceted rock spikes, a Blender flipbook in phases like the earth elemental's rock column
(clips `spike_a`, `spike_b`, ten poses played once; the game sets several clusters over the spell's area and
may hold the standing poses). Phases: crack (pose 0: the ground cracks and dust puffs), rise (poses 1 and 2: the
spikes thrust up, chunks fly; the blow lands here), stand (poses 3 to 6: they stand while the dust settles),
crumble (poses 7 to 9: they crack apart, sink and fall to rubble in dust). Modelled about the cluster's ground
centre, the caster's facing toward -Y (the spikes lean away from the caster).
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import TAU, Mesh
from look import DARK, DUST, LIT, Y, hash01, lump

UP = geom.UP
G = effects.TEXEL_M / 0.0079          # master metres per game metre
HEIGHT = 0.9 * G                     # the tallest spike
PHASES = {"crack": [0], "rise": [1, 2], "stand": [3, 4, 5, 6], "crumble": [7, 8, 9]}
RISE = (0.0, 0.6, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.55, 0.25)   # how far the spikes are out per pose
BREAK = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.7, 1.0)    # how far they have broken apart
# per form: spikes as (angle round the centre, distance, height share, lean, radius share)
FORMS = (
    ((0.0, 0.0, 1.0, 0.1, 1.0), (1.3, 0.2, 0.7, 0.45, 0.8), (2.6, 0.22, 0.6, 0.5, 0.75), (3.9, 0.2, 0.75, 0.4, 0.8),
     (5.2, 0.24, 0.5, 0.55, 0.65)),
    ((0.4, 0.08, 0.85, 0.2, 0.95), (2.2, 0.12, 1.0, 0.25, 1.0), (3.8, 0.24, 0.55, 0.5, 0.7),
     (5.4, 0.2, 0.65, 0.45, 0.75)),
)


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    m = Mesh()
    form = effect["clips"][p["clip"]].get("form", 0)
    cluster(m, p["index"], form)
    return m


def _h(k: int, salt: float) -> float:
    return hash01(k + 1.0, salt)


def cluster(m: Mesh, i: int, form: int) -> None:
    e, b = RISE[i], BREAK[i]
    if i <= 2:
        _cracks(m, 0.45 * G * (0.6 + 0.4 * min(i, 1)), form)
    for k, (a, dist, tall, lean, width) in enumerate(FORMS[form]):
        a += form * 0.3
        radial = np.array((math.cos(a), math.sin(a), 0.0))
        axis = UP * math.cos(lean) + math.sin(lean) * radial - Y * 0.25 * lean
        base = radial * dist * G - UP * (1.0 - e) * HEIGHT * tall
        height = HEIGHT * tall
        radius = 0.15 * G * width
        if b <= 0.0:
            geom.rock_spike(m, base, axis, height, radius, 6, 100 + k + 10 * form, LIT)
        else:
            # broken: the spike's lower stump stays, its top falls off in chunks
            geom.rock_spike(m, base, axis, height * (1.0 - 0.55 * b), radius, 6, 100 + k + 10 * form, LIT)
            for j in range(3):
                off = radial * (0.1 + 0.25 * b) * G * (0.6 + 0.6 * _h(k * 3 + j, 1.0)) + Y * (j - 1) * 0.06 * G
                z = max(height * (0.75 - 0.6 * b) * (1.0 - 0.2 * j), 0.04 * G)
                geom.rock(m, base + off + UP * z, radius * (0.7 - 0.15 * j) * (1.0 - 0.3 * b), 120 + k * 3 + j, LIT,
                          matrix=geom.rot((1.0, 0.4, 0.2), b * 2.0 + j), facets=6)
    if 1 <= i <= 2:
        g = geom.rng(7 + form)
        for k in range(8):
            a = TAU * (k + g.random() * 0.5) / 8
            d = np.array((math.cos(a), math.sin(a), 0.7 + 0.6 * g.random()))
            d /= np.linalg.norm(d)
            far = (0.2 + 0.25 * i) * G * (0.7 + 0.6 * g.random())
            geom.rock(m, d * far + UP * 0.1 * G, 0.04 * G * (1.3 - 0.3 * i), 140 + k, LIT,
                      matrix=geom.rot(d, i * 1.5), facets=5)
    for k in range(6):
        if i == 0 or i >= 1 and i <= 8:
            a = TAU * k / 6 + 0.2
            grow = (0.5 + 0.12 * i) if i <= 4 else (1.0 - 0.12 * (i - 4)) * 0.9
            lump(m, np.array((math.cos(a), math.sin(a), 0.0)) * 0.36 * G + UP * 0.05 * G, 0.11 * G * grow,
                 DUST, seed=k * 1.9 + form)


def _cracks(m: Mesh, reach: float, form: int) -> None:
    """Cracks running out over the ground from the cluster's foot (flat on the ground)."""
    for k in range(7):
        a = TAU * k / 7 + 0.5 * _h(k + form, 3.0)
        pts = [np.array((math.cos(a + 0.3 * math.sin(j * 1.7 + k)) * reach * j / 4,
                         math.sin(a + 0.3 * math.sin(j * 1.7 + k)) * reach * j / 4, 0.006 * G)) for j in range(5)]
        geom.tube(m, pts, lambda u: 0.018 * G * (1.0 - 0.8 * u), 4, DARK, heat=lambda u, b: 0.0, view=0.0, lit=True,
                  cap=False)
