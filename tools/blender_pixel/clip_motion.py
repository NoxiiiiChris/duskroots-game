"""Clips as functions of time: the curves, pose parts and effect motions the characters' clip modules share.
Pure Python, no Blender, so a character's clips can be planned, checked and written into its character.json
outside Blender.

Pose = {bone: {"rot": (x, y, z) degrees, "loc": (x, y, z) m, "scale": (x, y, z)}}; its effect part sits under
FX_KEY: {object: {"loc", "rot" (deg), "scale", "bones": {bone: channels}}} in direction-root space (-Y = the
facing, +Z up), keyed on the FX objects by creature_fx.py. An effect object left out of a pose is hidden.
Limbs swung free of their ground controls sit under FK_KEY (creature_limbs.py turns them into control keys).
"""
from __future__ import annotations

import keyword
import math

from creature_gait import smooth

FX_KEY = "_fx"       # a pose's effect-object part (creature_fx.py), keyed on the FX objects, not the rig
FK_KEY = "_fk"       # a pose's free limbs {ik control: joint angles}, resolved into control keys (creature_limbs.py)
JOINED_KEYS = (FX_KEY, FK_KEY)   # pose parts that merge() joins entry by entry
GRAVITY = 4.4        # m/s^2 in master metres at the Ancients' density (9.81 real / ~2.25 real m per master m)
VISIBLE = 0.01       # an effect object scaled or raised below this share is left out of the pose (hidden)
SIDE_TAILS = ("_l", "_r")


# ---------------------------------------------------------------- curves
def wave(t: float, period: float, lag: float = 0.0) -> float:
    """sin over `period` seconds, delayed by `lag` periods (follow-through down a chain)."""
    return math.sin(2.0 * math.pi * (t / period - lag))


def envelope(t: float, keys: list[tuple[float, float]]) -> float:
    """Eased (smoothstep) curve through [(seconds, value), ...]; held before the first and after the last key."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * smooth((t - t0) / (t1 - t0))
    return keys[-1][1]


def ring(t: float, t0: float, amp: float, freq: float, decay: float) -> float:
    """Damped spring answer to an impulse at t0 (overshoot of dangling parts after an impact)."""
    if t < t0:
        return 0.0
    dt = t - t0
    return amp * math.exp(-decay * dt) * math.sin(2.0 * math.pi * freq * dt)


# ---------------------------------------------------------------- pose parts
def fx_pose(**objects) -> dict:
    """FX object transforms for this pose: name = {"loc", "rot" (deg), "scale"} in direction-root space
    (-Y = facing). Objects left out stay hidden (scale 0)."""
    return {FX_KEY: objects}


def shown(name: str, scale: float | tuple, **channels) -> dict:
    """An FX entry {name: {"scale", ...}} when the object is visible at all (a tuple: by its first axis)."""
    size = scale[0] if isinstance(scale, tuple) else scale
    return {name: {"scale": scale, **channels}} if size > VISIBLE else {}


def per_side(values: dict, side: str) -> dict:
    """Keyword values for one side ("L" / "R") out of values for both: a key ending in _l / _r only applies
    to that side (swing_l=20 -> swing; raise_l -> raise_, the parameter name Python's keyword forces)."""
    tail = "_" + side.lower()
    out = {k: v for k, v in values.items() if not k.endswith(SIDE_TAILS)}
    for k, v in values.items():
        if k.endswith(tail):
            name = k[:-len(tail)]
            out[name + "_" if keyword.iskeyword(name) else name] = v
    return out


def merge(*parts: dict) -> dict:
    """Pose parts joined into one pose (a later part's bone wins; the FX parts are joined object by object,
    the free limbs limb by limb)."""
    out = {}
    for p in parts:
        for k, v in p.items():
            out[k] = {**out.get(k, {}), **v} if k in JOINED_KEYS else v
    return out


# ---------------------------------------------------------------- FX motion
def varied(i: int) -> float:
    """0.8, 1.0 or 1.2 by turns: every piece of a group a little different."""
    return 0.8 + 0.4 * (i % 3) / 2


def burst(names: list[str], t: float, t0: float, centre: tuple, speed: float, lift: float, life: float,
          spread: float = 360.0, heading: float = 0.0, spin: float = 360.0, gravity: float = GRAVITY) -> dict:
    """Chunks thrown from `centre` at t0: fanned over `spread` degrees around `heading` (0 = forward, -Y),
    ballistic under `gravity` (master m/s^2; GRAVITY at the Ancients' density), spinning; each hides again after
    `life` s or when it falls below the ground."""
    out = {}
    dt = t - t0
    if dt < 0 or dt > life:
        return out
    n = len(names)
    for i, name in enumerate(names):
        a = math.radians(heading - spread / 2 + spread * (i + 0.5) / n)
        v = speed * (0.75 + 0.5 * ((i * 7) % n) / max(n - 1, 1))
        x = centre[0] + math.sin(a) * v * dt
        y = centre[1] - math.cos(a) * v * dt
        z = centre[2] + lift * (0.8 + 0.4 * (i % 2)) * dt - 0.5 * gravity * dt * dt
        if z < 0 and dt > 0:
            continue
        out[name] = {"loc": (x, y, z), "rot": (spin * dt, spin * 0.6 * dt + 40 * i, 17 * i)}
    return out


def swirl(names: list[str], t: float, t0: float, life: float, radius: tuple, height: tuple,
          turns: float = 1.0, centre: tuple = (0.0, 0.0), scale: float = 1.0) -> dict:
    """Light pieces circling the body from t0 for `life` s: radius and height move from (start, end); they
    tumble and shrink away in the last fifth."""
    out = {}
    u = (t - t0) / life
    if u < 0 or u > 1:
        return out
    n = len(names)
    fade = min(1.0, (1.0 - u) * 5.0)
    for i, name in enumerate(names):
        a = 2 * math.pi * (i / n + turns * u)
        r = radius[0] + (radius[1] - radius[0]) * u * varied(i)
        z = height[0] + (height[1] - height[0]) * u + 0.15 * math.sin(3 * a)
        out[name] = {"loc": (centre[0] + r * math.cos(a), centre[1] + r * math.sin(a), z),
                     "rot": (40 + 90 * u * (1 + i % 2), 25 * i, math.degrees(a) + 90), "scale": scale * fade}
    return out


def fall(names: list[str], t: float, t0: float, life: float, top: float, spread: float = 0.8) -> dict:
    """Light pieces drifting down from `top` around the body (a quiet settle)."""
    out = {}
    u = (t - t0) / life
    if u < 0 or u > 1:
        return out
    for i, name in enumerate(names):
        a = 2.4 * i
        sway = 0.15 * math.sin(2 * math.pi * (u * 1.5 + i * 0.3))
        out[name] = {"loc": (spread * math.cos(a) + sway, spread * math.sin(a) * 0.6, top * (1 - u) + 0.05),
                     "rot": (30 + 80 * u, 30 * i, 50 * i + 120 * u)}
    return out


SLAB_LIFT = 0.18          # how high a shockwave's ground slabs burst up (m master)
SLAB_TILT = 34.0          # and how far they tip outward (deg)
SLAB_POP_SPEED = 1.6      # the slabs burst up within the first 1 / SLAB_POP_SPEED of the wave's life


def shockwave(name: str, ring_bone: str, slab_bones: list[str], rest_radius: float, t: float, t0: float,
              radius: float, life: float, centre: tuple) -> dict:
    """A rigged shockwave (fx_meshes.shock_ring) from t0 for `life` s: the ring bone widens the cracked ground
    ring from `rest_radius` to `radius`, the slab bones carry the slabs outward, burst them up and tip them
    outward, then let them settle."""
    u = (t - t0) / life
    if u < 0.0 or u > 1.0:
        return {}
    r = rest_radius + (radius - rest_radius) * (1.0 - (1.0 - u) ** 2)
    s = r / rest_radius
    pop = math.sin(math.pi * min(u * SLAB_POP_SPEED, 1.0))
    bones = {ring_bone: {"scale": (s, 1.0, s)}}
    for k, bone in enumerate(slab_bones):
        jitter = 0.7 + 0.3 * ((k * 5) % 7) / 6          # every slab a little different
        # a slab bone points outward with local Z up: rot X - lifts its inner edge and tips its top outward
        bones[bone] = {"loc": (0.0, r - rest_radius, SLAB_LIFT * pop * jitter),
                       "rot": (-SLAB_TILT * pop * jitter, 0, 0)}
    return {name: {"loc": centre, "bones": bones}}


PUFF_GROW = (0.35, 1.0)   # a dust cloud's scale as it appears and at its largest
PUFF_FADE = 0.35          # it shrinks away over this last share of its life


def puffs(names: list[str], t: float, t0: float, centre: tuple, spread: float, life: float, rise: float = 0.35,
          drift: float = 0.4, size: float = 1.0) -> dict:
    """Dust clouds (fx_meshes.dust_puff) thrown up round `centre` at t0: they stand `spread` m from it in a
    ring, swell, rise by `rise` and drift outward by `drift` over `life` s, then shrink away."""
    out = {}
    u = (t - t0) / life
    if u < 0.0 or u > 1.0:
        return out
    n = len(names)
    swell = PUFF_GROW[0] + (PUFF_GROW[1] - PUFF_GROW[0]) * smooth(u / (1.0 - PUFF_FADE))
    fade = min(1.0, (1.0 - u) / PUFF_FADE)
    for i, name in enumerate(names):
        a = 2.0 * math.pi * (i + 0.37 * (i % 2)) / n
        r = spread + drift * u * varied(i)
        out[name] = {"loc": (centre[0] + r * math.cos(a), centre[1] + r * math.sin(a), centre[2] + rise * u),
                     "rot": (0, 0, 57.0 * i + 25.0 * u), "scale": size * swell * fade * (0.85 + 0.3 * (i % 2))}
    return out


def step(t: float, window: tuple[float, float], a: tuple, b: tuple, lift: float) -> tuple:
    """A limb control's offsets (to its right, forward, up) on one step: at `a` until the window opens, at `b`
    once it has closed, in between swung over with an arc `lift` high (a limb never slides on the ground)."""
    u = (t - window[0]) / (window[1] - window[0])
    if u <= 0.0:
        return (a[0], a[1], a[2])
    if u >= 1.0:
        return (b[0], b[1], b[2])
    w = smooth(u)
    return (a[0] + (b[0] - a[0]) * w, a[1] + (b[1] - a[1]) * w, a[2] + (b[2] - a[2]) * w + lift * math.sin(math.pi * u))
