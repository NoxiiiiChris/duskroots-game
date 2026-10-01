"""Sylvaroth pose parts: body, arms (on top of the natural stance), antlers, moss, feet, FX objects.

Bone axes (measured on the rig, creature_rig.py aligns rolls; _L = +X = the model's left):
- Hips, Spine_01..03, Chest, Neck, Head point up, local Z forward: rot X + bends forward, rot Y + turns to
  its left (+X, counter-clockwise from above), rot Z + leans to its right (-X). Hips loc Y lifts the body,
  loc X shifts it to +X, loc Z moves it back.
- Shoulder: rot X + raises the arm out and up (both sides); rot Z swings it, forward is - on _L and + on _R.
  Elbow: rot Z bends the forearm forward (same signs as the shoulder swing). Clavicle rot X + shrugs.
- Antler chains: rot X + folds a tine inward (both sides); rot Z sweeps it back on _L, forward on _R.
- Dangle_Cape_L/R hang down, local Z forward: rot X - flares the cape away from the back, rot Z + swings
  it to +X. Dangle_Tabard_01/02: rot X + flicks the front moss forward, rot Z + to +X.
- Root_Foot_L/R (foot IK, local X = world -X, Y = forward, Z = up): loc m; rot X + lifts the toes, rot Z +
  turns the foot counter-clockwise.

The rig's rest pose is the model's A-pose (arms spread for rigging). Every clip stands on STANCE instead:
arms() adds it, so arm values are offsets from the natural hanging arms.
"""
from __future__ import annotations

import math

from creature_actions import FX_KEY

SPINE = ("Spine_01", "Spine_02", "Spine_03", "Chest")
SPINE_SHARE = (0.2, 0.25, 0.25, 0.3)       # how a spine bend spreads from the hips to the chest
ANTLER_LAG = 0.12                          # follow-through delay per antler segment (periods)
CAPE_HANG = 0.8                            # share of the chest's forward bend the cape gives back (it hangs)
SIDES = ("L", "R")
# natural stance on top of the A-pose rest (degrees): arms hang beside the body, elbows a little forward,
# the heavy hands half closed
STANCE = {"raise_": -38.0, "swing": 4.0, "elbow": 22.0, "fingers": 12.0, "shrug": -4.0}
FOOT_REST: dict[str, tuple[float, float]] = {}  # (x, y) master m of each foot IK control, set from the rig


def body(rise: float = 0.0, shift: float = 0.0, back: float = 0.0, hips: tuple = (0, 0, 0),
         spine: tuple = (0, 0, 0), neck: tuple = (0, 0, 0), head: tuple = (0, 0, 0)) -> dict:
    """rise / shift / back = Hips loc up / to +X / backwards (m); hips = Hips rot; spine = total (bend, turn,
    lean) spread over Spine_01..Chest; neck / head = rot (bend, turn, lean) degrees."""
    pose = {"Hips": {"loc": (shift, rise, back), "rot": hips}}
    for bone, share in zip(SPINE, SPINE_SHARE):
        pose[bone] = {"rot": tuple(a * share for a in spine)}
    pose["Neck"] = {"rot": neck}
    pose["Head"] = {"rot": head}
    return pose


def arm(side: str, shrug: float = 0.0, raise_: float = 0.0, swing: float = 0.0, twist: float = 0.0,
        elbow: float = 0.0, wrist: float = 0.0, fingers: float = 0.0) -> dict:
    """One arm as offsets from STANCE: raise_ = out and up, swing = forward (+) / back (-), elbow = forearm
    bent forward, wrist = hand lift, fingers = curl (degrees)."""
    fwd = -1.0 if side == "L" else 1.0
    s = STANCE
    return {f"Clavicle_{side}": {"rot": (shrug + s["shrug"], 0, 0)},
            f"Shoulder_{side}": {"rot": (raise_ + s["raise_"], twist, (swing + s["swing"]) * fwd)},
            f"Elbow_{side}": {"rot": (0, 0, (elbow + s["elbow"]) * fwd)},
            f"Wrist_{side}": {"rot": (wrist, 0, 0)},
            f"Fingers_{side}": {"rot": (fingers + s["fingers"], 0, 0)}}


def arms(**kw) -> dict:
    """Both arms alike; a key ending in _l / _r only applies to that side (e.g. swing_l=20)."""
    pose = {}
    for side in SIDES:
        own = {k[:-2] + ("_" if k.startswith("raise_") else ""): v
               for k, v in kw.items() if k.endswith("_" + side.lower())}  # raise_l -> raise_
        common = {k: v for k, v in kw.items() if not k.endswith(("_l", "_r"))}
        pose.update(arm(side, **{**common, **own}))
    return pose


def antlers(fold: list[float], sweep: list[float], sway: list[float]) -> dict:
    """Per segment 1-3: fold inward, sweep back, sway to +X (degrees)."""
    pose = {}
    for side in SIDES:
        s = 1.0 if side == "L" else -1.0
        for i in range(3):
            pose[f"Antler_{side}_0{i + 1}"] = {"rot": (fold[i] - s * sway[i], 0, s * sweep[i])}
    return pose


def still_antlers() -> dict:
    return antlers([0, 0, 0], [0, 0, 0], [0, 0, 0])


def moss(cape: float = 0.0, cape_side: float = 0.0, tabard: tuple = (0.0, 0.0), tabard_side: float = 0.0,
         bend: float = 0.0) -> dict:
    """cape = flare away from the back, tabard = (upper, lower) forward flick, *_side = swing to +X (deg);
    bend = the chest's forward bend (spine total), which the cape mostly gives back so it keeps hanging."""
    cape_x = -cape + CAPE_HANG * bend
    return {"Dangle_Cape_L": {"rot": (cape_x, 0, cape_side)},
            "Dangle_Cape_R": {"rot": (cape_x, 0, cape_side)},
            "Dangle_Tabard_01": {"rot": (tabard[0], 0, tabard_side)},
            "Dangle_Tabard_02": {"rot": (tabard[1], 0, tabard_side * 1.3)}}


def feet(**offsets) -> dict:
    """l / r = (forward, up, toe lift deg[, outward m[, turn deg]]) of the foot IK controls."""
    unknown = set(offsets) - {"l", "r"}
    if unknown:
        raise ValueError(f"feet(): unknown sides {sorted(unknown)}")
    pose = {}
    for side in SIDES:
        fwd, up, toe, out, turn = (*offsets.get(side.lower(), ()), 0.0, 0.0, 0.0, 0.0, 0.0)[:5]
        x = -out if side == "L" else out  # local X = world -X; outward is +X on the left foot
        pose[f"Root_Foot_{side}"] = {"loc": (x, fwd, up), "rot": (toe, 0, turn)}
    return pose


def turned_foot(side: str, angle: float, up: float = 0.0, toe: float = 0.0) -> tuple:
    """Foot offsets (forward, up, toe, outward, turn) that put a foot where the rest foot lands after the whole
    body turned `angle` degrees counter-clockwise about the ground centre."""
    x, y = FOOT_REST[side]
    a = math.radians(angle)
    nx, ny = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
    dx, dy = nx - x, ny - y
    out = dx if side == "L" else -dx
    return (-dy, up, toe, out, angle)


def fx(**objects) -> dict:
    """FX object transforms for this pose: name = {"loc", "rot" (deg), "scale"} in direction-root space
    (-Y = facing). Objects left out stay hidden (scale 0)."""
    return {FX_KEY: objects}


def merge(*parts: dict) -> dict:
    out = {}
    for p in parts:
        for k, v in p.items():
            out[k] = {**out.get(k, {}), **v} if k == FX_KEY else v
    return out


# ---------------------------------------------------------------- FX motion (pure functions of time)
GRAVITY = 4.4        # m/s^2 in master metres (9.81 real / ~2.25 real m per master m)


def burst(names: list[str], t: float, t0: float, centre: tuple, speed: float, lift: float, life: float,
          spread: float = 360.0, heading: float = 0.0, spin: float = 360.0) -> dict:
    """Chunks thrown from `centre` at t0: fanned over `spread` degrees around `heading` (0 = forward, -Y),
    ballistic under GRAVITY, spinning; each hides again after `life` s or when it falls below the ground."""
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
        z = centre[2] + lift * (0.8 + 0.4 * (i % 2)) * dt - 0.5 * GRAVITY * dt * dt
        if z < 0 and dt > 0:
            continue
        out[name] = {"loc": (x, y, z), "rot": (spin * dt, spin * 0.6 * dt + 40 * i, 17 * i)}
    return out


def swirl(names: list[str], t: float, t0: float, life: float, radius: tuple, height: tuple,
          turns: float = 1.0, centre: tuple = (0.0, 0.0), scale: float = 1.0) -> dict:
    """Leaves circling the body from t0 for `life` s: radius and height move from (start, end); they tumble
    and shrink away in the last fifth."""
    out = {}
    u = (t - t0) / life
    if u < 0 or u > 1:
        return out
    n = len(names)
    fade = min(1.0, (1.0 - u) * 5.0)
    for i, name in enumerate(names):
        a = 2 * math.pi * (i / n + turns * u)
        r = radius[0] + (radius[1] - radius[0]) * u * (0.8 + 0.4 * (i % 3) / 2)
        z = height[0] + (height[1] - height[0]) * u + 0.15 * math.sin(3 * a)
        out[name] = {"loc": (centre[0] + r * math.cos(a), centre[1] + r * math.sin(a), z),
                     "rot": (40 + 90 * u * (1 + i % 2), 25 * i, math.degrees(a) + 90), "scale": scale * fade}
    return out


def fall(names: list[str], t: float, t0: float, life: float, top: float, spread: float = 0.8) -> dict:
    """Leaves drifting down from `top` around the body (a quiet settle)."""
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


FLUTTER_AMP = 28.0   # degrees a leaf's stem and tip bones curl back and forth
FLUTTER_RATE = 3.0   # flutters per second


def flutter(entries: dict, t: float, bones: tuple[str, str]) -> dict:
    """Rigged leaves flutter: the stem and tip bones curl back and forth, every leaf out of phase."""
    out = {}
    for i, (name, ch) in enumerate(entries.items()):
        a = FLUTTER_AMP * math.sin(2 * math.pi * (FLUTTER_RATE * t + 0.37 * i))
        out[name] = {**ch, "bones": {bones[0]: {"rot": (a, 0, 0)}, bones[1]: {"rot": (1.4 * a, 0, 0)}}}
    return out
