"""Glutatem's fire breath (pure), Documentation/plan/spells.md §2, §5 (user 2026-10-18: Blender flipbooks the game
composes into a stream along the 3 m, 60 degree cone that follows the aim).

Two kinds of clip after the user's references (Rappenem's pixel flame and fire-breath plume):

- `tongue` (six poses, a loop): the flame at the hand, a white-hot jet that bursts into licking tongues spread
  over the cone's first stretch, layered like the reference flame (base, three glow layers, the darker shade at
  its tips), sparks spitting forward. Its anchor is the hand.
- `ball_a`, `ball_b`, `ball_c` (played once): a fire ball the game sets at the hand every beat and moves out along
  the cone; in its clip it grows from a white-hot knot over yellow and orange billows to red, its top lobes
  cooling first into dark red smoke that rises and goes thin, sparks and embers flying off. Each lobe is hottest
  in its own middle, so the post bands it into its own layers (billow.py, look.FIRE). The three differ by their
  lobes, size and sparks.

Modelled about the hand (the tongue) or the ball's middle where it was set (the balls), the breath's way toward
-Y; every clip renders in the eight directions (the tongue and the balls' licks lie along the way).
"""
from __future__ import annotations

import math

import numpy as np

import billow
import effects
import geom
from geom import TAU, Mesh
from look import FIRE, FUME, FUME_THIN, GLOW, Y, hash01

UP = geom.UP
G = effects.TEXEL_M / 0.0079          # master metres per game metre (the creature exports' scale)
FWD = -Y

# ---------------------------------------------------------------- tongue
TONGUE_LEN = 1.25 * G                # how far the jet and its billows reach from the hand
TONGUE_SPREAD = 0.4                  # their spread off the aim (radians; the cone's half angle is 0.52)
TONGUE_LICKS = 8
TONGUE_SPARKS = 6


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    spec = effect["clips"][p["clip"]]
    if p["clip"] == "tongue":
        return tongue(p["phase"])
    return ball(p["index"], spec.get("form", 0), np.asarray(view, dtype=float))


def tongue(phase: float) -> Mesh:
    """The jet at the hand: a cone of fire widening from the hand, white-hot along its middle and red at its
    edge, bulging by whole periods of the loop; short licks tear off its sides and curl up, a knot of billows
    rides out where it bursts, sparks spit forward."""
    m = Mesh()
    body = TONGUE_LEN * 0.7
    path = [FWD * body * s + UP * 0.05 * G * s * s for s in np.linspace(0.0, 1.0, 12)]
    geom.tube(m, path, lambda u: (0.025 + 0.14 * u ** 0.8) * G * (1.0 + 0.12 * math.sin(TAU * (2.0 * u - phase))),
              10, GLOW, heat=lambda u, a: 1.18 - 0.3 * u, view=0.95, flat=lambda u, a: 0.8)
    for k in range(TONGUE_LICKS):
        a = TAU * (k + 0.3 * hash01(k, 9.0)) / TONGUE_LICKS
        # round the cone, more of them upward than down (fire rises)
        radial = np.array((math.cos(a), 0.0, 0.75 * math.sin(a) + 0.35))
        radial /= np.linalg.norm(radial)
        u = 0.35 + 0.55 * hash01(k, 1.0)
        flicker = 0.5 + 0.5 * math.sin(TAU * (phase * (1 + k % 2)) + k * 1.9)
        root = FWD * body * u + radial * (0.025 + 0.12 * u) * G
        d = FWD * 0.75 + radial * 0.55 + UP * 0.25
        length = (0.18 + 0.16 * hash01(k, 2.0)) * G * (0.75 + 0.45 * flicker)
        billow.tongue(m, root, d, length, (0.055 + 0.025 * hash01(k, 3.0)) * G, 0.95 - 0.25 * u, k * 1.3, phase,
                      cls=GLOW, wave=0.2, curl=0.35, cool=0.8, waves=1.0 + k % 2, flat=0.55)
    # where the jet bursts: billows riding out from its end, three in turn (the loop closes on whole thirds)
    for j in range(3):
        s = (phase + j / 3.0) % 1.0
        at = FWD * body * (0.85 + 0.38 * s) + UP * (0.05 + 0.08 * s) * G \
            + np.array((0.05 * G * math.sin(j * 2.4), 0.0, 0.0))
        billow.lobe(m, at, (0.09 + 0.07 * s) * G, FIRE, 1.0 - 0.35 * s, j * 3.1 + 7.0, view=0.95)
    for k in range(TONGUE_SPARKS):
        s = (phase + k / TONGUE_SPARKS) % 1.0
        a = TAU * hash01(k, 4.0)
        d = FWD * 0.8 + np.array((math.cos(a) * 0.5, 0.0, 0.35 + 0.45 * hash01(k, 5.0)))
        d /= np.linalg.norm(d)
        at = FWD * 0.15 * G + d * TONGUE_LEN * (0.2 + 0.8 * s) - UP * 0.08 * G * s * s
        billow.ember(m, at, d, 0.011 * G * (1.0 - 0.4 * s), 1.1 - 0.5 * s, smear=2.0 * (1.0 - 0.7 * s))
    return m


# ---------------------------------------------------------------- balls
# per pose of a ball (ten poses at the world's 100 ms beat): its radius (game m), the heat of its fire, the share of
# its lobes already turned to smoke (top lobes first), how far it has risen (game m), how much it is still drawn
# out along its way (fast when new), its trailing licks
BALL_R = (0.11, 0.16, 0.21, 0.26, 0.3, 0.34, 0.37, 0.39, 0.41, 0.42)
BALL_HEAT = (1.16, 1.1, 1.02, 0.94, 0.86, 0.76, 0.64, 0.5, 0.36, 0.2)
BALL_SMOKE = (0.0, 0.0, 0.0, 0.0, 0.12, 0.3, 0.5, 0.75, 1.0, 1.0)
BALL_RISE = (0.0, 0.0, 0.01, 0.03, 0.05, 0.08, 0.12, 0.17, 0.23, 0.3)
BALL_DRAW = (1.6, 1.45, 1.3, 1.18, 1.08, 1.02, 1.0, 1.0, 1.0, 1.0)
BALL_LICKS = (1.0, 1.0, 0.85, 0.65, 0.4, 0.2, 0.0, 0.0, 0.0, 0.0)
BALL_THIN = 7                        # from this pose on the smoke goes thin (a checkerboard)
# the smoke's lobes per pose: their size against the fire's, how far they have drifted apart, the share left
SMOKE_SIZE = (1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.95, 0.82, 0.62)
SMOKE_APART = (1.0, 1.0, 1.0, 1.0, 1.0, 1.05, 1.1, 1.18, 1.3, 1.45)
SMOKE_LEFT = (1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.6, 0.4)
# per form: size, lobe count, lobe seed, sparks
BALL_FORMS = ((1.0, 9, 3.0, 4), (1.14, 11, 17.0, 3), (0.86, 8, 29.0, 6))


def ball(i: int, form: int, view: np.ndarray) -> Mesh:
    size, count, seed, sparks = BALL_FORMS[form]
    r = BALL_R[i] * size * G
    heat = BALL_HEAT[i]
    centre = UP * BALL_RISE[i] * G
    draw = BALL_DRAW[i]
    m = Mesh()
    parts = billow.lobes(seed, count, rise=0.3)
    # the order lobes turn to smoke in: highest and hindmost first (smoke rises and drags behind)
    order = sorted(range(1, count), key=lambda k: -(parts[k][0][2] + 0.4 * parts[k][0][1]))
    smoked = set(order[: round(BALL_SMOKE[i] * (count - 1))])
    if BALL_SMOKE[i] >= 1.0:
        smoked.add(0)
    for k, (d, dist, share) in enumerate(parts):
        off = d * dist * r
        off = off * np.array((1.0, draw, 1.0))
        at = centre + off
        lr = r * share
        if k in smoked:
            # smoke: lifts above the fire, lit from above, drifts apart and breaks up; thin from BALL_THIN on
            if hash01(seed, k, 8.0) > SMOKE_LEFT[i]:
                continue
            lift = UP * r * 0.35 * (BALL_SMOKE[i] + 0.2)
            thin = i >= BALL_THIN
            billow.lobe(m, centre + off * SMOKE_APART[i] + lift, lr * 1.12 * SMOKE_SIZE[i],
                        FUME_THIN if thin else FUME, 0.5, seed + k * 1.7, view=0.0, lit=True, noise=0.0)
        else:
            front = max(0.0, -d[1]) * 0.08 - max(0.0, d[2]) * 0.1
            billow.lobe(m, at, lr * np.array((1.0, draw, 1.0)), FIRE, heat * (1.0 + front) * (1.0 if k else 1.05),
                        seed + k * 1.7, view=0.95)
    # the last fire glowing through the smoke on the side the viewer sees, low in the cloud
    if 0.5 <= BALL_SMOKE[i] <= 1.0 and i < 9:
        flat_view = np.array((view[0], view[1], 0.0)) / max(math.hypot(view[0], view[1]), 1e-6)
        for k in range(3):
            side = np.array((-flat_view[1], flat_view[0], 0.0)) * (k - 1) * 0.35 * r
            at = centre + flat_view * 0.55 * r + side - UP * (0.2 - 0.08 * k) * r
            billow.lobe(m, at, r * (0.26 - 0.05 * k) * (1.0 - 0.35 * (i - 6) / 3), FIRE,
                        0.7 - 0.1 * (i - 6), seed + 40.0 + k, view=0.9)
    # trailing licks: fire drawn back toward the hand while the ball is fast
    if BALL_LICKS[i] > 0.0:
        for k in range(3):
            a = TAU * (k / 3.0 + hash01(seed, k, 5.0) * 0.2)
            radial = np.array((math.cos(a), 0.0, math.sin(a) * 0.8 + 0.2))
            root = centre + (radial * 0.4 + Y * 0.55 * draw) * r
            billow.tongue(m, root, Y * 0.85 + radial * 0.4 + UP * 0.2, r * (0.8 + 0.5 * hash01(seed, k, 6.0))
                          * BALL_LICKS[i], r * 0.3, heat * 0.95, seed + k, 0.0, cls=GLOW, wave=0.18, curl=0.25,
                          cool=0.6)
    # licks rising from its top while it burns
    if 2 <= i <= 6:
        for k in range(2):
            a = TAU * hash01(seed, k, 7.0)
            root = centre + np.array((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.55)) * r
            billow.tongue(m, root, UP + np.array((math.cos(a), math.sin(a), 0.0)) * 0.3, r * 0.75,
                          r * 0.22, heat * 0.85, seed + 10.0 + k, i / 5.0, cls=GLOW, wave=0.25, curl=0.0, cool=0.7)
    # sparks and embers flung off it as it burns, cooling and dropping
    if 2 <= i <= 8:
        s = (i - 1) / 8.0
        billow.spray(m, sparks, seed + 50.0, s, centre, r * 2.4 + 0.1 * G, 0.012 * G, 1.15,
                     axis=(0.0, -0.4, 1.0), cone=1.3, fall=0.25, cool=0.6)
    return m
