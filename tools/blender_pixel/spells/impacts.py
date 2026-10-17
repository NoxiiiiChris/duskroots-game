"""The impacts of the bolts (pure), Documentation/plan/spells.md §5: where a bolt breaks, its element erupts from
the ground in phases like the earth elemental's rock column (crack, rise, stand, crumble) after the concept's
sheet B (~/Downloads/Inspo/spells/2026-10-16_codex_spells_B_r1_c1.png), eight poses played once (clip `hit`).

Pose 0 is the flash where the bolt broke (at its flight height over the ground, the element's own flash) with
the ground catching; poses 1 and 2 the eruption rising to its peak while the spark crown (the element's own
shards, never the elementals' pulse ring) flies out; poses 3 to 5 it stands and flickers; poses 6 and 7 it
crumbles into what the element leaves (smoke, shattered ice and mist, drops, rubble and dust, wilting leaves,
fading light, moon mist, star dust). Modelled about the ground centre under the break, the bolt's heading
toward -Y (the eruption leans and sprays along it); the ground mark under it is its own clip (marks.py).
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
import launches
from geom import TAU, Mesh
from look import DARK, DUST, GLOW, LEAF, LIT, SMOKE, Y, burst, crescent2d, glint, hash01, lump, mist, streak

UP = geom.UP
G = effects.TEXEL_M / 0.0079          # master metres per game metre (the creature exports' scale)
HIT_Z = 0.7 * G                      # the bolt's flight height over the ground: its hand height (hands.json)
HEIGHT = 0.85 * G                    # the eruption's peak height
FLASH_R = 0.3 * G                    # the flash's size at the break
RISE = (0.15, 0.7, 1.0, 0.95, 0.9, 0.72, 0.42, 0.18)      # the eruption's size per pose
HEAT = (1.1, 1.05, 1.0, 0.93, 0.86, 0.76, 0.6, 0.45)      # its heat per pose (the element cools)
FLASH = (1.0, 0.42, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)          # the flash's size per pose
CROWN = (0.0, 0.3, 0.6, 0.85, 1.0, 1.0, 1.0, 1.0)          # how far the spark crown has flown per pose


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    i = p["index"]
    v = np.asarray(view, dtype=float)
    m = Mesh()
    if FLASH[i] > 0.0:
        flash = Mesh()
        launches.BUILDERS[effect["element"]]["flash"](flash, FLASH_R * FLASH[i], v, 0)
        geom.blob(flash, (0.0, 0.0, 0.0), FLASH_R * 0.35 * FLASH[i], 2, GLOW, heat=lambda u: 1.15, view=0.3)
        m.extend(flash.transformed(np.eye(3), (0.0, 0.0, HIT_Z)))
    BUILDERS[effect["element"]](m, i, v)
    return m


def _h(k: int, salt: float) -> float:
    return hash01(k + 1.0, salt)


def _crown(m: Mesh, i: int, count: int, maker, seed: int, cone: float = 1.1, reach=(0.15, 0.62),
           start_z: float = 0.15) -> None:
    """The spark crown: `count` pieces flung up and out from low over the ground, falling as they fly."""
    s = CROWN[i]
    if s <= 0.0 or s >= 1.0 and i >= 7:
        return
    g = geom.rng(seed)
    for k in range(count):
        tilt = cone * (0.55 + 0.45 * g.random())
        spin = TAU * (k + 0.4 * g.random()) / count
        d = UP * math.cos(tilt) + math.sin(tilt) * np.array((math.cos(spin), math.sin(spin) * 1.0, 0.0))
        d = d + Y * -0.25 * (g.random())
        far = (reach[0] + (reach[1] - reach[0]) * s * (0.8 + 0.4 * g.random())) * G
        at = d * far + UP * (start_z * G - 0.55 * G * s * s)
        if at[2] > 0.0:
            maker(m, at, d - UP * s, 1.0 - 0.5 * s, s, k)


def _ground_glow(m: Mesh, i: int, radius: float, heat: float) -> None:
    """The ground catching where the bolt struck: a low glowing pad, flat on the ground."""
    if i > 2:
        return
    geom.blob(m, (0.0, 0.0, 0.0), (radius * G, radius * G, 0.04 * G), 2, GLOW, heat=lambda u: heat, view=0.0)


# ---------------------------------------------------------------- flame
def flame(m: Mesh, i: int, view: np.ndarray) -> None:
    """A pillar of flame bursting from the ground: tongues rising from a ring and a hot core column, curling
    and flickering pose by pose, embers spitting out, dying to low licks and smoke."""
    e, h = RISE[i], HEAT[i]
    _ground_glow(m, i, 0.32, 0.9)
    for k in range(8):
        a = TAU * k / 8 + 0.3 * math.sin(k * 1.9)
        radial, across = np.array((math.cos(a), math.sin(a), 0.0)), np.array((-math.sin(a), math.cos(a), 0.0))
        tall = HEIGHT * e * (0.55 + 0.45 * _h(k, 1.0)) * (1.0 + 0.12 * math.sin(i * 2.1 + k))
        base = radial * 0.16 * G
        path = []
        for j in range(10):
            u = j / 9
            wave = 0.06 * G * math.sin(TAU * (1.3 * u - i / 4.0) + k * 1.4) * u
            path.append(base + radial * 0.12 * G * u * (1.0 + 0.6 * u) + across * wave - Y * 0.08 * G * u
                        + UP * tall * u)
        geom.tube(m, path, lambda u, w=0.09 * G * (0.7 + 0.5 * e): w * (1.0 - u) ** 0.7, 7, GLOW,
                  heat=lambda u, a2: h * (1.08 - 0.7 * u ** 0.9), view=0.6, flat=lambda u, a2: 0.6, cap=False)
    core = [UP * HEIGHT * e * 0.9 * u for u in np.linspace(0.0, 1.0, 8)]
    geom.tube(m, core, lambda u: 0.13 * G * e * (1.0 - u) ** 0.6, 8, GLOW, heat=lambda u, a2: h * (1.15 - 0.5 * u),
              view=0.8, cap=False)
    _crown(m, i, 10, lambda m, at, d, k, s, j: streak(m, at, d, 0.1 * G * k, 0.028 * G, 1.05 - 0.4 * s), seed=41)
    if i >= 5:
        # smoke curling off the dying flames: small separate puffs drifting up and apart
        w = (i - 5) / 2.0
        for k in range(4):
            a = TAU * (k / 4.0 + 0.1)
            at = np.array((math.cos(a) * (0.1 + 0.12 * w), math.sin(a) * 0.08, 0.0)) * G \
                + UP * HEIGHT * (0.35 + 0.3 * w + 0.12 * _h(k, 7.0))
            lump(m, at, 0.06 * G * (0.8 + 0.5 * w) * (0.7 + 0.5 * _h(k, 8.0)), SMOKE, seed=k + 3.0 + i,
                 stretch=(1.3, 1.0, 0.8))


# ---------------------------------------------------------------- frost
def frost(m: Mesh, i: int, view: np.ndarray) -> None:
    """A bouquet of ice crystals bursting out of the ground and leaning out, glints flashing on them, shards
    flying; then the crystals shatter into falling shards and cold mist."""
    e = RISE[i]
    _ground_glow(m, i, 0.26, 0.8)
    shatter = i >= 6
    for k in range(9):
        a = TAU * k / 9 + 0.4 * _h(k, 2.0)
        lean = 0.0 if k == 0 else 0.35 + 0.45 * _h(k, 3.0)
        d = UP * math.cos(lean) + math.sin(lean) * np.array((math.cos(a), math.sin(a), 0.0)) - Y * 0.12
        length = HEIGHT * (1.0 if k == 0 else 0.45 + 0.4 * _h(k, 4.0)) * e
        if shatter:
            length *= 0.6
        geom.bipyramid(m, np.array((math.cos(a), math.sin(a), 0.0)) * 0.06 * G * (k > 0) - UP * 0.04 * G, d, length,
                       0.06 * G * (1.4 if k == 0 else 0.8 + 0.4 * _h(k, 5.0)) * (0.5 + 0.5 * e), 6 if k == 0 else 4,
                       LIT, back=0.1, turn=k)
    if 1 <= i <= 4:
        glint(m, UP * HEIGHT * e * 0.95 + view * 0.1 * G, 0.12 * G * (1.0 - 0.15 * i), view)
        glint(m, np.array((0.15, -0.05, 0.45)) * G * e + view * 0.1 * G, 0.08 * G, view)
    _crown(m, i, 9, lambda m, at, d, k, s, j: geom.bipyramid(m, at, d, 0.1 * G * k, 0.03 * G * k, 4, GLOW,
                                                              heat=0.95 - 0.3 * s, back=0.4, turn=j, view=0.3,
                                                              lit=False, tip_heat=0.7), seed=42)
    if shatter:
        w = (i - 6) / 1.0
        burst(m, 0.5 * G, 0.4 + 0.5 * w, 10, lambda m, at, d, k, s, j: geom.bipyramid(
            m, at + UP * 0.4 * G * (1.0 - w) - UP * 0.3 * G * w, d, 0.07 * G * k, 0.025 * G, 4, GLOW, heat=0.9,
            back=0.4, turn=j, view=0.3, lit=False, tip_heat=0.7), seed=43, cone=math.pi * 0.8, axis=(0.0, 0.0, 1.0))
        mist(m, UP * 0.25 * G, 0.28 * G, 7.0, 0.6, count=5)


# ---------------------------------------------------------------- water
def water(m: Mesh, i: int, view: np.ndarray) -> None:
    """A splash: a crown of water rising round the strike with drops on its points and a column shooting up in
    its middle, spray flying; then it falls back into drops and spreading foam."""
    e = RISE[i]
    spread = 0.18 + 0.2 * min(1.0, i / 3.0)
    for k in range(11):
        a = TAU * k / 11
        radial = np.array((math.cos(a), math.sin(a), 0.0))
        tall = HEIGHT * 0.5 * e * (0.7 + 0.5 * _h(k, 6.0))
        base = radial * spread * G
        path = [base, base + radial * 0.06 * G + UP * tall * 0.6, base + radial * 0.12 * G + UP * tall]
        geom.tube(m, path, lambda u: 0.05 * G * (1.0 - 0.6 * u), 5, GLOW, heat=lambda u, a2: 0.75 + 0.25 * u,
                  view=0.5, cap=False)
        if 1 <= i <= 5:
            geom.blob(m, base + radial * 0.14 * G + UP * (tall + 0.04 * G), 0.035 * G, 1, GLOW, heat=lambda u: 0.95,
                      view=0.8)
    if i <= 5:
        col = HIT_Z * 1.05 * e
        geom.tube(m, [UP * 0.0, UP * col * 0.5, UP * col], lambda u: 0.1 * G * (1.0 - 0.75 * u), 7, GLOW,
                  heat=lambda u, a2: 0.8 + 0.2 * u, view=0.7, cap=False)
        geom.blob(m, UP * col, 0.06 * G * e, 1, GLOW, heat=lambda u: 0.95, view=0.8)
    geom.blob(m, (0.0, 0.0, 0.0), ((spread + 0.12) * G, (spread + 0.12) * G, 0.035 * G), 2, GLOW,
              heat=lambda u: 0.62, view=0.4)
    _crown(m, i, 12, lambda m, at, d, k, s, j: geom.blob(m, at, 0.035 * G * k, 1, GLOW, heat=lambda u: 0.92,
                                                          view=0.8), seed=44)
    if i >= 6:
        for k in range(8):
            a = TAU * _h(k, 7.0)
            geom.blob(m, np.array((math.cos(a), math.sin(a), 0.0)) * (0.2 + 0.25 * _h(k, 8.0)) * G
                      + UP * 0.25 * G * (7 - i) * _h(k, 9.0), 0.03 * G, 1, GLOW, heat=lambda u: 0.9, view=0.8)


# ---------------------------------------------------------------- earth
def earth(m: Mesh, i: int, view: np.ndarray) -> None:
    """Rocks thrust up out of the ground in a heap, leaning out, dust rolling round their feet, chunks flying;
    then the heap crumbles and sinks into rubble and dust."""
    e = RISE[i]
    sink = max(0.0, (i - 4) / 3.0)
    for k in range(7):
        a = TAU * k / 7 + 0.5 * _h(k, 1.0)
        out = 0.0 if k == 0 else 0.16 + 0.1 * _h(k, 2.0)
        size = (0.24 if k == 0 else 0.12 + 0.08 * _h(k, 3.0)) * G
        lift = max((HEIGHT * 0.45 if k == 0 else HEIGHT * 0.22 * (0.6 + 0.6 * _h(k, 4.0))) * e - sink * 0.12 * G,
                   size * 0.25)
        at = np.array((math.cos(a), math.sin(a), 0.0)) * out * G + UP * lift
        lean = geom.rot(np.array((-math.sin(a), math.cos(a), 0.0)), 0.5 * (k > 0)) @ geom.rot(UP, a)
        geom.rock(m, at, size * max(0.4 + 0.6 * e, 0.55), 70 + k, LIT, matrix=lean, stretch=(0.85, 0.85, 1.5),
                  level=1, facets=7)
    for k in range(5):
        if 1 <= i <= 6:
            a = TAU * k / 5 + 0.3
            lump(m, np.array((math.cos(a), math.sin(a), 0.0)) * 0.3 * G + UP * 0.06 * G,
                 0.1 * G * (0.6 + 0.3 * min(i, 4)), DUST, seed=k * 1.7)
    _crown(m, i, 9, lambda m, at, d, k, s, j: geom.rock(m, at, 0.05 * G * k, 80 + j, LIT, facets=5,
                                                         matrix=geom.rot(d, TAU * s)), seed=45)


# ---------------------------------------------------------------- nature
def nature(m: Mesh, i: int, view: np.ndarray) -> None:
    """Vines whipping up out of the ground in curves, leaves on them, a burst of leaves flying out; then the
    vines droop and sink and the leaves fall."""
    e = RISE[i]
    droop = max(0.0, (i - 4) / 3.0)
    for k in range(5):
        a = TAU * k / 5 + 0.4
        radial, across = np.array((math.cos(a), math.sin(a), 0.0)), np.array((-math.sin(a), math.cos(a), 0.0))
        tall = HEIGHT * e * (0.6 + 0.4 * _h(k, 1.0))
        path = []
        for j in range(14):
            u = j / 13
            curl = 0.12 * G * math.sin(math.pi * 1.3 * u + k + i * 0.5) * u
            path.append(radial * (0.08 * G + 0.18 * G * u) + across * curl
                        + UP * tall * u * (1.0 - 0.5 * droop * u) + radial * 0.25 * G * droop * u * u)
        geom.tube(m, path, lambda u: 0.035 * G * (1.0 - 0.7 * u), 6, LIT, lit=True, cap=False)
        for j in (6, 10):
            p = path[j]
            geom.leaf(m, p, radial + UP * 0.6 + across * 0.3, 0.12 * G * e, 0.05 * G, LEAF, curl=0.3,
                      twist=k + j, steps=5)
    _crown(m, i, 8, lambda m, at, d, k, s, j: geom.leaf(m, at, d, 0.1 * G * k, 0.045 * G * k, LEAF, curl=0.3,
                                                         twist=j + TAU * s, steps=5), seed=46)
    if i <= 3:
        burst(m, 0.4 * G, 0.3 + 0.2 * i, 6, lambda m, at, d, k, s, j: geom.blob(
            m, at + UP * 0.3 * G, 0.02 * G, 0, GLOW, heat=lambda u: 1.0, view=0.0, smooth=False), seed=47,
            cone=math.pi * 0.7, axis=(0.0, 0.0, 1.0))


# ---------------------------------------------------------------- sun
def sun(m: Mesh, i: int, view: np.ndarray) -> None:
    """A burst of sunlight from the ground: a white-hot pillar and a fan of rays, cubes of light flung out; then
    the rays shorten and the light fades in sparks."""
    e, h = RISE[i], HEAT[i]
    _ground_glow(m, i, 0.3, 1.0)
    if i <= 5:
        geom.tube(m, [UP * 0.0, UP * HEIGHT * e * 0.5, UP * HEIGHT * e], lambda u: 0.11 * G * (1.0 - 0.8 * u), 8,
                  GLOW, heat=lambda u, a2: h * (1.15 - 0.3 * u), view=0.8, cap=False)
    for k in range(9):
        a = TAU * k / 9
        tilt = 0.45 + 0.5 * _h(k, 2.0)
        d = UP * math.cos(tilt) + math.sin(tilt) * np.array((math.cos(a), math.sin(a), 0.0))
        length = HEIGHT * 0.75 * e * (0.6 + 0.4 * _h(k, 3.0))
        geom.tube(m, [d * 0.05 * G, d * length * 0.6, d * length], lambda u: 0.05 * G * (1.0 - u), 5, GLOW,
                  heat=lambda u, a2: h * (1.0 - 0.5 * u), view=0.3, cap=False)
    _crown(m, i, 8, lambda m, at, d, k, s, j: geom.box(m, at, 0.06 * G * k, GLOW, heat=1.0 - 0.4 * s,
                                                        matrix=geom.rot(d, TAU * s)), seed=48)
    if i >= 4:
        for k in range(5):
            glow = max(0.0, math.sin(math.pi * min(1.0, max(0.0, (i - 4) / 3.0 * 1.3 - 0.2 * k + 0.3))))
            glint(m, np.array(((_h(k, 4.0) - 0.5) * 0.5, (_h(k, 5.0) - 0.5) * 0.3, 0.15 + 0.6 * _h(k, 6.0))) * G,
                  0.07 * G * glow, view, cls=GLOW)


# ---------------------------------------------------------------- moon
def moon(m: Mesh, i: int, view: np.ndarray) -> None:
    """Crescent blades spiralling up round the strike, dark moon motes and pale mist swirling with them, glints
    flung out; then it all thins into mist and star dust."""
    e = RISE[i]
    for k in range(3):
        z = HEIGHT * e * (0.25 + 0.3 * k)
        a = TAU * (k / 3.0 + i * 0.09)
        at = np.array((math.cos(a), math.sin(a), 0.0)) * 0.12 * G + UP * z
        crescent2d(m, at, 0.16 * G * (0.6 + 0.5 * e) * (1.0 - 0.15 * k), 0.5, a + math.pi * 0.5, view,
                   1.0 - 0.1 * k - 0.25 * max(0.0, i - 4) / 3.0, span=1.15)
    for k in range(6):
        a = TAU * (k / 6.0 + i * 0.07)
        at = np.array((math.cos(a), math.sin(a), 0.0)) * (0.25 + 0.1 * _h(k, 1.0)) * G + UP * HEIGHT * e * _h(k, 2.0)
        geom.blob(m, at, 0.04 * G, 1, DARK, lit=True, view=0.0, smooth=False)
    if i >= 3:
        mist(m, UP * 0.2 * G, 0.3 * G * (0.7 + 0.15 * (i - 3)), 11.0 + i * 0.0, 0.55, count=5)
    _crown(m, i, 7, lambda m, at, d, k, s, j: glint(m, at, 0.07 * G * k, view), seed=49)


# ---------------------------------------------------------------- star
def star(m: Mesh, i: int, view: np.ndarray) -> None:
    """A starburst: a great sparkle over the strike with violet crystals breaking out at its foot, sparkles of
    every size bursting out; then the crystals shrink and the sparkles twinkle out."""
    e = RISE[i]
    for k in range(7):
        a = TAU * k / 7 + 0.3 * _h(k, 1.0)
        lean = 0.0 if k == 0 else 0.4 + 0.4 * _h(k, 2.0)
        d = UP * math.cos(lean) + math.sin(lean) * np.array((math.cos(a), math.sin(a), 0.0))
        geom.bipyramid(m, np.array((math.cos(a), math.sin(a), 0.0)) * 0.05 * G * (k > 0) - UP * 0.03 * G, d,
                       HEIGHT * 0.4 * e * (1.0 if k == 0 else 0.5 + 0.4 * _h(k, 3.0)),
                       0.05 * G * (0.5 + 0.5 * e), 4, LIT, back=0.1, turn=k)
    if 1 <= i <= 5:
        twinkle = 1.0 + 0.15 * math.sin(i * 2.3)
        geom.star4(m, UP * HEIGHT * 0.65, 0.42 * G * e * twinkle, 0.3 * G * e / twinkle, 0.06 * G, GLOW,
                   heat_core=1.1, heat_tip=0.5, facing=view, turn=math.pi / 2, waist=0.12)
    _crown(m, i, 9, lambda m, at, d, k, s, j: geom.star4(m, at, 0.09 * G * k, 0.06 * G * k, 0.02 * G, GLOW,
                                                          heat_core=1.05, heat_tip=0.5, facing=view), seed=50)
    if i >= 5:
        for k in range(6):
            glow = max(0.0, math.sin(math.pi * min(1.0, max(0.0, (i - 5) / 2.0 * 1.2 - 0.15 * k + 0.3))))
            glint(m, np.array(((_h(k, 4.0) - 0.5) * 0.6, (_h(k, 5.0) - 0.5) * 0.3, 0.1 + 0.6 * _h(k, 6.0))) * G,
                  0.06 * G * glow, view)


BUILDERS = {"flame": flame, "frost": frost, "water": water, "earth": earth, "nature": nature, "sun": sun,
            "moon": moon, "star": star}
