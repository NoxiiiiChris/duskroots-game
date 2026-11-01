"""Erdstoß's earth spikes, version 2 (pure), Documentation/plan/spells.md §2, §5 (feel pass 2, user 2026-10-18: new
spikes with weight round them, after the user's references).

The ground rises in front of the caster as a cluster of faceted stone spikes (clips `spike_a`, `spike_b`, `spike_c`,
ten poses played once; the game sets several clusters over the spell's area and may hold the standing poses),
each cluster on its own ground mark (clip `cracks`). The phases keep package 3's contract: crack (pose 0: the
ground bulges, tips break through, dust puffs from the cracks), rise (poses 1 and 2: the spikes thrust up past
their height and settle, stones fly, dust bursts out; the blow lands at rise[0]), stand (poses 3 to 6: they stand
while the dust rolls out and thins and the stones lie), crumble (poses 7 to 9: they crack apart, their tops fall
in chunks and dust, rubble stays).

The stone after the references (Rappenem's layered flame carried over to stone): toon-lit faces banded into the
earth ramp with its dark ground tone in the shadows (look.ROCK), darker at a spike's foot where the dirt clings,
strata running across the faces, one stone of a cluster darker than the others, veins of earth light running up
the spikes that flare as they rise and fade as they stand (`glow`, the user's pick of 2026-10-18). The mark: cracks running out
from the cluster's foot, dark in their depth with a lit and a shaded lip, upturned plates of ground; it holds
while the spikes stand and closes up in steps. Modelled about the cluster's ground centre, the caster's facing
toward -Y (the spikes lean away from the caster).
"""
from __future__ import annotations

import math

import numpy as np

import billow
import effects
import geom
from geom import TAU, Mesh
from look import CLOUD, CLOUD_THIN, DARK, GLOW, ROCK, Y, hash01

UP = geom.UP
G = effects.TEXEL_M / 0.0079          # master metres per game metre
HEIGHT = 0.9 * G                     # the tallest spike
PHASES = {"crack": [0], "rise": [1, 2], "stand": [3, 4, 5, 6], "crumble": [7, 8, 9]}
RISE = (0.1, 0.72, 1.06, 1.0, 1.0, 1.0, 1.0, 0.86, 0.58, 0.3)   # how far the spikes are out per pose (overshoot)
BREAK = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.7, 1.0)      # how far they have broken apart
VEIN = (0.0, 1.1, 1.05, 0.92, 0.78, 0.64, 0.5, 0.3, 0.0, 0.0)    # the glow of the veins (the `glow` candidate)
# per form: spikes as (angle round the centre, distance, height share, lean, radius share, darker)
FORMS = (
    ((0.0, 0.0, 1.0, 0.08, 1.0, 0.0), (1.3, 0.2, 0.62, 0.45, 0.78, 0.12), (2.6, 0.22, 0.48, 0.55, 0.7, 0.0),
     (3.9, 0.2, 0.72, 0.38, 0.8, 0.0), (5.2, 0.24, 0.4, 0.6, 0.62, 0.2)),
    ((0.4, 0.09, 0.86, 0.18, 0.95, 0.0), (2.3, 0.12, 1.0, 0.22, 1.0, 0.1), (3.9, 0.25, 0.5, 0.52, 0.7, 0.22),
     (5.4, 0.21, 0.6, 0.45, 0.74, 0.0)),
    ((0.9, 0.06, 0.74, 0.25, 1.15, 0.05), (3.0, 0.2, 0.44, 0.58, 0.8, 0.0), (4.6, 0.18, 0.3, 0.5, 0.9, 0.22)),
)
STONES = 5
# the dust round the foot per pose: ring radius (game m), lobe size, lift, the share drawn thin, the share left
DUST_R = (0.12, 0.26, 0.38, 0.45, 0.5, 0.53, 0.55, 0.2, 0.32, 0.42)
DUST_SIZE = (0.06, 0.09, 0.12, 0.135, 0.14, 0.13, 0.11, 0.1, 0.13, 0.12)
DUST_LIFT = (0.02, 0.05, 0.09, 0.13, 0.16, 0.18, 0.2, 0.05, 0.1, 0.15)
DUST_THIN = (0.0, 0.0, 0.25, 0.5, 0.75, 1.0, 1.0, 0.0, 0.5, 1.0)
DUST_LEFT = (1.0, 1.0, 1.0, 1.0, 0.9, 0.7, 0.45, 1.0, 0.9, 0.6)
DUST_LOBES = 9


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    spec = effect["clips"][p["clip"]]
    m = Mesh()
    if p["clip"] == "cracks":
        cracks(m, p["index"])
    else:
        cluster(m, p["index"], spec.get("form", 0), effect.get("glow", False))
    return m


def _h(k: float, salt: float) -> float:
    return hash01(k + 1.0, salt)


def spike(m: Mesh, base, axis, height: float, radius: float, seed: int, darker: float, sides: int = 7,
          rings: int = 7) -> list[np.ndarray]:
    """A faceted stone spike from `base` along `axis`, bending a little further out as it rises, narrowing in
    uneven steps with a shoulder halfway, to a chipped point. Each vertex carries its shade: dirt at the foot,
    strata across the faces, `darker` for the whole stone. Returns its rows' centres (for the veins)."""
    ax, n, b = geom.basis(axis)
    out = np.array((ax[0], ax[1], 0.0))
    out = out / max(np.linalg.norm(out), 1e-9) if np.linalg.norm(out) > 1e-6 else n
    c0 = np.asarray(base, dtype=float)
    turn = TAU * _h(seed, 1.0)
    strata = 7.0 + 5.0 * _h(seed, 2.0)
    rows, centres = [], []
    for r in range(rings):
        u = r / rings
        shoulder = 0.86 if u >= 0.45 else 1.0
        rr = radius * (1.0 - u) ** 0.78 * shoulder * (0.9 + 0.2 * _h(seed * 7 + r, 3.0))
        centre = c0 + ax * height * u + out * 0.12 * height * u * u
        centres.append(centre)
        row = []
        for k in range(sides):
            a = turn + TAU * k / sides + 0.22 * (_h(seed * 11 + r * 7 + k, 4.0) - 0.5)
            p = centre + rr * (math.cos(a) * n + math.sin(a) * b)
            dirt = 0.5 * (1.0 - geom.smoothstep(0.0, 0.24, u))
            band = 0.13 if math.sin(strata * u * TAU + seed) > 0.62 else 0.0
            row.append(m.vert(p, 0.0, min(0.85, dirt + band + darker)))
        rows.append(row)
    tip = c0 + ax * height + out * 0.12 * height + (n * (_h(seed, 5.0) - 0.5) + b * (_h(seed, 6.0) - 0.5)) * radius * 0.35
    tip_i = m.vert(tip, 0.0, darker * 0.5)
    for r in range(rings - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            m.quad(rows[r][k], rows[r][k2], rows[r + 1][k2], rows[r + 1][k], ROCK, 0.0, True, smooth=False)
    # the chipped point: one corner of the last ring raised into a second, lower point
    for k in range(sides):
        m.tri(rows[-1][k], rows[-1][(k + 1) % sides], tip_i, ROCK, 0.0, True, smooth=False)
    centres.append(tip)
    return centres


def stone(m: Mesh, at, size: float, seed: int, turn: float, darker: float = 0.0) -> None:
    """A faceted stone (flat faces, toon-lit in the stone's tones), turned by `turn` about a stable axis."""
    v, f = geom.faceted_rock(size, 1, seed, (1.0, 0.85, 0.75), 6)
    v = v @ geom.rot((1.0, 0.4, 0.25), turn).T
    base = len(m.verts)
    for p in v:
        m.vert(np.asarray(at) + p, 0.0, darker)
    for a, b, c in f:
        m.tri(base + a, base + b, base + c, ROCK, 0.0, True, smooth=False)


def _vein(m: Mesh, centres: list, radius: float, seed: int, heat: float, reach: float) -> None:
    """A vein of earth light running up a spike's face, zigzagging, just proud of the stone."""
    if heat <= 0.0:
        return
    a = TAU * _h(seed, 8.0)
    pts = []
    count = max(2, int(len(centres) * reach))
    for r in range(count):
        u = r / (len(centres) - 1)
        side = np.array((math.cos(a + 0.5 * math.sin(r * 2.3 + seed)), math.sin(a + 0.5 * math.sin(r * 2.3 + seed)),
                         0.0))
        pts.append(centres[r] + side * radius * (1.02 - u) ** 0.78 * 0.95)
    geom.tube(m, pts, lambda u: 0.02 * G * (1.0 - 0.5 * u), 4, GLOW, heat=lambda u, b: heat * (1.0 - 0.25 * u),
              view=0.0, tip=False)


def cluster(m: Mesh, i: int, form: int, glow: bool) -> None:
    e, b = RISE[i], BREAK[i]
    for k, (a, dist, tall, lean, width, darker) in enumerate(FORMS[form]):
        a += form * 0.3
        radial = np.array((math.cos(a), math.sin(a), 0.0))
        axis = UP * math.cos(lean) + math.sin(lean) * radial - Y * 0.25 * lean
        height = HEIGHT * tall
        base = radial * dist * G - UP * (1.0 - e) * height
        radius = 0.19 * G * width
        seed = 100 + k + 10 * form
        if b <= 0.0:
            centres = spike(m, base, axis, height, radius, seed, darker)
            if glow:
                _vein(m, centres, radius, seed, VEIN[i], 0.75)
                if tall > 0.6:
                    _vein(m, centres, radius, seed + 50, VEIN[i] * 0.9, 0.55)
        else:
            # broken: the lower stump stays, its top falls off in chunks that tumble down beside it
            spike(m, base, axis, height * (1.0 - 0.55 * b), radius, seed, darker)
            for j in range(3):
                off = radial * (0.1 + 0.28 * b) * G * (0.6 + 0.6 * _h(k * 3 + j, 1.0)) + Y * (j - 1) * 0.07 * G
                z = max(height * (0.75 - 0.62 * b) * (1.0 - 0.2 * j), 0.035 * G)
                stone(m, base + off + UP * z, radius * (0.75 - 0.15 * j) * (1.0 - 0.25 * b), 120 + k * 3 + j,
                      b * 2.2 + j, darker)
    _stones(m, i, form)
    _dust(m, i, form)


def _stones(m: Mesh, i: int, form: int) -> None:
    """Stones thrown from the cluster's foot as it rises: out and up, falling back, lying where they land."""
    for k in range(STONES):
        a = TAU * (k + 0.5 * _h(k + form, 9.0)) / STONES + form
        d = np.array((math.cos(a), math.sin(a), 0.0))
        far = (0.32 + 0.3 * _h(k + form, 10.0)) * G
        peak = (0.28 + 0.25 * _h(k + form, 11.0)) * G
        size = (0.035 + 0.025 * _h(k + form, 12.0)) * G
        if i == 0 or i >= 9:
            continue
        s = min(1.0, i / 4.0)
        at = d * (0.12 * G + far * s) + UP * (0.03 * G + 4.0 * peak * s * (1.0 - s))
        if s >= 1.0:
            at = d * (0.12 * G + far) + UP * size * 0.45
        stone(m, at, size, 140 + k + 7 * form, 2.5 * s + k, 0.08)


def _dust(m: Mesh, i: int, form: int) -> None:
    """The dust round the foot: it puffs from the cracks, bursts out as the spikes rise, rolls out low and thins;
    when they crumble, new dust rises from their stumps. Each puff is a small billow of lobes; a thin one has no
    edge, only its checkerboard."""
    r = DUST_R[i] * G
    for k in range(DUST_LOBES):
        if _h(k + form * 13, 14.0) > DUST_LEFT[i]:
            continue
        a = TAU * (k + 0.4 * _h(k + form, 15.0)) / DUST_LOBES
        d = np.array((math.cos(a), math.sin(a) * 1.0, 0.0))
        at = d * r * (0.85 + 0.3 * _h(k + form, 16.0)) + UP * (DUST_LIFT[i] * G + 0.03 * G * _h(k, 17.0))
        size = DUST_SIZE[i] * G * (0.75 + 0.5 * _h(k + form, 18.0))
        thin = _h(k + form * 5, 19.0) < DUST_THIN[i]
        for j, (u, dist, share) in enumerate(billow.lobes(k * 3.1 + form, 4, rise=0.2)):
            billow.lobe(m, at + u * dist * size * np.array((1.4, 1.4, 0.8)), size * share * 1.5 * np.array((1.2, 1.2, 0.85)),
                        CLOUD_THIN if thin else CLOUD, 0.5, k * 2.3 + j + form, view=0.0, lit=True, noise=0.0, level=1)


def _crack_path(k: int, reach: float) -> list[np.ndarray]:
    a = TAU * (k + 0.45 * _h(k, 21.0)) / 8
    pts = []
    for j in range(7):
        u = j / 6
        wob = 0.32 * math.sin(j * 1.9 + k * 2.7) * u
        pts.append(np.array((math.cos(a + wob), math.sin(a + wob), 0.0)) * reach * u * (0.75 + 0.5 * _h(k, 22.0)))
    return pts


CRACK_REACH = (0.5, 1.0, 1.0, 0.8, 0.55, 0.3)   # how far the cracks run per pose of the mark
CRACK_KEEP = (1.0, 1.0, 1.0, 0.75, 0.5, 0.25)    # the share of plates left
CRACK_LIFT = 0.006 * G


def _strip(m: Mesh, pts: list, width, cls: int, shade: float, z: float, tilt: float = 0.0) -> None:
    """A flat strip along `pts` on the ground, `width(u)` wide; `tilt` raises its one edge (a lip that catches
    or turns from the light)."""
    left, right = [], []
    for j, p in enumerate(pts):
        u = j / (len(pts) - 1)
        t = pts[min(j + 1, len(pts) - 1)] - pts[max(j - 1, 0)]
        t = t / max(np.linalg.norm(t), 1e-9)
        n = np.array((-t[1], t[0], 0.0))
        w = width(u)
        left.append(m.vert(p - n * w + UP * z, 0.0, shade))
        right.append(m.vert(p + n * w + UP * (z + tilt * w), 0.0, shade))
    for j in range(len(pts) - 1):
        m.quad(left[j], right[j], right[j + 1], left[j + 1], cls, 0.0, True, smooth=False)
        m.quad(left[j], left[j + 1], right[j + 1], right[j], cls, 0.0, True, smooth=False)


def cracks(m: Mesh, i: int) -> None:
    """The cluster's ground mark: a dark pit at its foot and six cracks running out from it with a branch each,
    dark in their depth with a narrow lit lip; a few plates of ground turned up round the foot. It holds, then
    closes up in steps."""
    reach = 0.55 * G * CRACK_REACH[i]
    geom.blob(m, UP * CRACK_LIFT, (0.11 * G * min(1.0, CRACK_REACH[i] * 1.3),) * 2 + (0.004 * G,), 2, DARK, lit=True,
              view=0.0)
    for k in range(6):
        pts = _crack_path(k, reach)
        _strip(m, pts, lambda u: (0.03 * (1.0 - u) ** 1.2 + 0.006) * G, DARK, 0.95, CRACK_LIFT * 1.5)
        lip = [p + np.array((-p[1], p[0], 0.0)) / max(np.linalg.norm(p), 1e-6) * 0.02 * G * (1.0 - j / 6)
               for j, p in enumerate(pts)]
        _strip(m, lip, lambda u: (0.012 * (1.0 - u) + 0.004) * G, ROCK, 0.1, CRACK_LIFT, tilt=0.6)
        j = 3
        a = math.atan2(pts[j][1], pts[j][0]) + (0.7 if k % 2 else -0.7)
        branch = [pts[j] + np.array((math.cos(a), math.sin(a), 0.0)) * reach * 0.32 * t for t in (0.0, 0.5, 1.0)]
        _strip(m, branch, lambda u: (0.016 * (1.0 - u) + 0.005) * G, DARK, 0.95, CRACK_LIFT * 1.5)
    for k in range(4):
        if _h(k, 23.0) > CRACK_KEEP[i]:
            continue
        a = TAU * (k + 0.5 * _h(k, 24.0)) / 4 + 0.4
        at = np.array((math.cos(a), math.sin(a), 0.0)) * (0.14 + 0.1 * _h(k, 25.0)) * G * min(1.0, CRACK_REACH[i] * 1.4)
        size = (0.04 + 0.025 * _h(k, 26.0)) * G
        v, f = geom.faceted_rock(size, 1, 300 + k, (1.0, 0.8, 0.3), 6)
        v = v @ geom.rot((math.sin(a), -math.cos(a), 0.0), 0.55).T
        base = len(m.verts)
        for p in v:
            m.vert(at + p + UP * size * 0.12, 0.0, 0.1)
        for a2, b2, c2 in f:
            m.tri(base + a2, base + b2, base + c2, ROCK, 0.0, True, smooth=False)
