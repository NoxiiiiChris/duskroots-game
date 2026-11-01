"""Smoke and dust clouds of the feel pass 2 (pure), Documentation/plan/spells.md §2, §5 (user 2026-10-18).

- `rift_smoke` / `burst` (eleven poses, played once): where the thick rift lightning of the Rissentladung strikes
  the end of its line. The ground flashes in the rift's light and sparks fly; a thick cloud billows up and out,
  its lower lobes lit cyan by the strike, its body the rift's dark teal smoke; it rises into a column, the glow
  goes out, rift motes drift up, the cloud thins to a checkerboard and is gone. It leans along the strike.
- `break_dust` / `burst_a`, `burst_b` (eight poses, played once): where Bruchwelle's rim breaks the ground: a
  crack bursts, stones fly out, a plume of dust rises leaning outward (away from the circle's middle), rolls out
  low, thins and settles.

Each lobe is hottest (or lit) in its own middle and parted from a nearer one by a line (billow.py), after the
user's references (Rappenem's explosions with smoke and debris). Modelled about the ground point, the strike's or
the outward way toward -Y.
"""
from __future__ import annotations

import math

import numpy as np

import billow
import effects
import geom
from geom import TAU, Mesh
from look import CLOUD, CLOUD_THIN, FIRE, FUME, FUME_THIN, GLOW, ROCK, Y, hash01

UP = geom.UP
G = effects.TEXEL_M / 0.0079          # master metres per game metre
FWD = -Y


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    clip = p["clip"]
    if effect["kind"] == "smoke":
        return rift(p["index"], np.asarray(view, dtype=float))
    return dust(p["index"], effect["clips"][clip].get("form", 0))


def _h(k: float, salt: float) -> float:
    return hash01(k + 1.0, salt)


# ---------------------------------------------------------------- rift smoke
# per pose: the cloud's size (game m), how high its middle has risen, the glow of its lower lobes, the share of
# lobes drawn thin, the share left, the ground flash
RIFT_SIZE = (0.16, 0.3, 0.4, 0.47, 0.52, 0.56, 0.59, 0.61, 0.62, 0.62, 0.6)
RIFT_RISE = (0.05, 0.14, 0.24, 0.34, 0.44, 0.54, 0.63, 0.71, 0.78, 0.84, 0.9)
RIFT_GLOW = (1.2, 1.1, 0.95, 0.8, 0.62, 0.45, 0.3, 0.0, 0.0, 0.0, 0.0)
RIFT_THIN = (0.0, 0.0, 0.0, 0.0, 0.1, 0.2, 0.35, 0.55, 0.75, 1.0, 1.0)
RIFT_LEFT = (1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.95, 0.85, 0.7, 0.55, 0.35)
RIFT_FLASH = (1.0, 0.55, 0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
RIFT_LOBES = 13
RIFT_SEED = 61.0


def rift(i: int, view: np.ndarray) -> Mesh:
    m = Mesh()
    size = RIFT_SIZE[i] * G
    centre = UP * RIFT_RISE[i] * G + FWD * 0.12 * G * min(1.0, i / 4.0)
    if RIFT_FLASH[i] > 0.0:
        # the strike's light: a jagged star of rift light flat on the ground, a short column standing up out of it
        f = RIFT_FLASH[i]
        for k in range(9):
            a = TAU * (k + 0.4 * _h(k, 10.0)) / 9
            d = np.array((math.cos(a), math.sin(a), 0.0))
            length = (0.3 + 0.25 * _h(k, 11.0)) * G * f
            geom.tube(m, [UP * 0.01 * G, d * length * 0.5 + UP * 0.012 * G, d * length + UP * 0.01 * G],
                      lambda u: 0.035 * G * f * (1.0 - u), 4, GLOW, heat=lambda u, b: 1.15 - 0.5 * u, view=0.0)
        geom.tube(m, [UP * 0.0, UP * 0.5 * G * f], lambda u: 0.06 * G * f * (1.0 - 0.7 * u), 6, GLOW,
                  heat=lambda u, b: 1.25 - 0.3 * u, view=0.6)
        billow.lobe(m, UP * 0.08 * G * f, 0.13 * G * f, GLOW, 1.25, 3.0, view=0.7)
    # the spark crown: shards of rift light flung up and out, falling as they cool
    if 0 <= i <= 4:
        billow.spray(m, 9, RIFT_SEED, (i + 0.5) / 5.0, UP * 0.05 * G, 0.75 * G, 0.014 * G, 1.2, axis=(0.0, -0.3, 1.0),
                     cone=1.25, fall=0.45, cool=0.55)
    parts = billow.lobes(RIFT_SEED, RIFT_LOBES, rise=0.15)
    for k, (d, dist, share) in enumerate(parts):
        if _h(k, 1.0) > RIFT_LEFT[i]:
            continue
        # the cloud spreads wide and low first, then rises into a column (lobes pulled in toward the axis)
        spread = np.array((1.0 + 0.4 * (1.0 - i / 10.0), 1.0 + 0.4 * (1.0 - i / 10.0), 0.8 + 0.5 * i / 10.0))
        at = centre + d * dist * size * spread
        r = size * share * (1.0 + 0.15 * _h(k, 2.0))
        low = d[2] < 0.15 or k == 0 and i < 4
        if low and RIFT_GLOW[i] > 0.0:
            billow.lobe(m, at, r, FIRE, RIFT_GLOW[i] * (0.9 + 0.2 * _h(k, 3.0)), RIFT_SEED + k, view=0.95)
        else:
            thin = _h(k, 4.0) < RIFT_THIN[i]
            billow.lobe(m, at, r, FUME_THIN if thin else FUME, 0.5, RIFT_SEED + k, view=0.0, lit=True, noise=0.0)
    # a ring of low smoke rolling out over the ground from the strike
    if 1 <= i <= 7:
        roll = (0.25 + 0.5 * min(1.0, (i - 1) / 5.0)) * G
        for k in range(8):
            if _h(k, 5.0) > RIFT_LEFT[i] + 0.1:
                continue
            a = TAU * (k + 0.4 * _h(k, 6.0)) / 8
            at = np.array((math.cos(a), math.sin(a), 0.0)) * roll + UP * 0.05 * G
            thin = i >= 5 or _h(k, 7.0) < RIFT_THIN[i] + 0.2
            billow.lobe(m, at, np.array((1.3, 1.3, 0.8)) * 0.09 * G * (1.0 - 0.06 * i), FUME_THIN if thin else FUME, 0.5,
                        k * 1.7, view=0.0, lit=True, noise=0.0, level=1)
    # rift motes drifting up out of the cloud once its glow is out
    if 5 <= i <= 10:
        for k in range(5):
            s = (i - 5) / 6.0 + _h(k, 8.0) * 0.15
            a = TAU * _h(k, 9.0)
            at = centre + np.array((math.cos(a), math.sin(a), 0.0)) * size * 0.7 + UP * size * (0.4 + 1.1 * s)
            billow.ember(m, at, UP, 0.012 * G * (1.0 - 0.5 * s), 1.05 - 0.4 * s, smear=0.0)
    return m


# ---------------------------------------------------------------- break dust
# per pose: the plume's height (game m), its width, its lean outward, the share drawn thin, the share left, the
# stones' share of their flight
DUST_H = (0.08, 0.26, 0.42, 0.52, 0.58, 0.6, 0.6, 0.58)
DUST_W = (0.1, 0.16, 0.21, 0.25, 0.28, 0.3, 0.31, 0.32)
DUST_LEAN = (0.0, 0.08, 0.14, 0.19, 0.22, 0.24, 0.25, 0.26)
DUST_THINNED = (0.0, 0.0, 0.1, 0.3, 0.55, 0.8, 1.0, 1.0)
DUST_KEPT = (1.0, 1.0, 1.0, 1.0, 0.9, 0.75, 0.55, 0.35)
DUST_STONES = (0.0, 0.25, 0.5, 0.75, 1.0, 1.0, 1.0, 1.0)
# per form: lobes, seed, stones, height and width shares (a: a broad low burst, b: a taller plume)
DUST_FORMS = ((13, 5.0, 4, 0.85, 1.15), (14, 23.0, 3, 1.2, 0.9))


def dust(i: int, form: int) -> Mesh:
    count, seed, stones, tall, wide = DUST_FORMS[form]
    m = Mesh()
    h = DUST_H[i] * G * tall
    w = DUST_W[i] * G * wide
    lean = FWD * DUST_LEAN[i] * G
    for k in range(count):
        if _h(k + seed, 1.0) > DUST_KEPT[i]:
            continue
        u = k / max(count - 1, 1)
        # lobes stacked up the plume, wider low, leaning outward as they rise
        a = TAU * _h(k + seed, 2.0)
        ring = np.array((math.cos(a), math.sin(a), 0.0)) * w * (0.75 - 0.35 * u) * (0.6 + 0.6 * _h(k + seed, 3.0))
        at = ring + UP * h * (0.15 + 0.8 * u) + lean * u
        r = w * (0.5 - 0.18 * u) * (0.8 + 0.4 * _h(k + seed, 4.0))
        thin = _h(k + seed, 5.0) < DUST_THINNED[i] * (0.6 + 0.6 * u)
        billow.lobe(m, at, r, CLOUD_THIN if thin else CLOUD, 0.5, seed + k * 1.3, view=0.0, lit=True, noise=0.0)
    # dust rolling out low over the ground
    if i >= 2:
        for k in range(5):
            if _h(k + seed, 6.0) > DUST_KEPT[i]:
                continue
            a = TAU * (k + 0.5 * _h(k + seed, 7.0)) / 5
            at = np.array((math.cos(a), math.sin(a), 0.0)) * w * 1.3 + UP * 0.03 * G + lean * 0.4
            thin = i >= 5 or _h(k + seed, 8.0) < DUST_THINNED[i]
            billow.lobe(m, at, np.array((1.3, 1.3, 0.8)) * w * 0.4, CLOUD_THIN if thin else CLOUD, 0.5, seed + k,
                        view=0.0, lit=True, noise=0.0, level=1)
    # stones flung out of the crack, falling back and lying
    s = DUST_STONES[i]
    if s > 0.0:
        for k in range(stones):
            a = TAU * (k + 0.5 * _h(k + seed, 9.0)) / stones
            d = np.array((math.cos(a) * 0.7, math.sin(a) * 0.7 - 0.6, 0.0))
            far = (0.22 + 0.2 * _h(k + seed, 10.0)) * G
            peak = (0.25 + 0.2 * _h(k + seed, 11.0)) * G
            size = (0.03 + 0.02 * _h(k + seed, 12.0)) * G
            at = d * far * s + UP * (size * 0.45 + 4.0 * peak * s * (1.0 - s))
            v, f = geom.faceted_rock(size, 1, 400 + k + int(seed), (1.0, 0.85, 0.75), 6)
            v = v @ geom.rot((1.0, 0.4, 0.25), 2.5 * s + k).T
            base = len(m.verts)
            for p in v:
                m.vert(at + p, 0.0, 0.1)
            for a2, b2, c2 in f:
                m.tri(base + a2, base + b2, base + c2, ROCK, 0.0, True, smooth=False)
    return m
