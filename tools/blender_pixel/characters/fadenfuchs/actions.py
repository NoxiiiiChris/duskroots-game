"""Fadenfuchs Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here; export sampling (sample_frames, fps, loop, durations) lives in
character.json "animations". Binding style (user 2026-09-25/26): every exported frame
is its own key pose, keys are CONSTANT (stepped) and at least 2 timeline frames
apart at 24 fps; durations on the 10 fps grid. Exaggeration comes from the
per-animation "pose_style" (body, squash, stride), applied by stylize().

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes (build_master aligns rolls):
- COG stands on the ground (local Y = up, Z = forward, X = +X world): loc Y lifts/lowers the
  body, rot X + leans forward, scale (width, height, depth) squashes about the ground.
- Flat bones (local Z = up): HIPS points back (rot X + lifts the rump), SPINE points forward
  (rot X + lifts the chest), NECK/HEAD point forward-up (rot X + lifts the nose, rot Z turns).
- Steep bones (local Z = forward): TAIL.* (rot X + bends toward the head, rot Z swings
  sideways), EAR.* (rot X + tips forward), leg bones.
- IK_FRONT.* / IK_HIND.* own the paws (local Y = forward, Z = up): loc (0, forward, up).
Keep head + body pitch small (Moosling lesson: the face must stay visible at the 25 deg camera).
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent


def _squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def _tail(*rx: float, side: float | tuple = 0.0) -> dict:
    """TAIL.1..5 bends (deg, + = toward the head) plus a sideways swing: one value for every bone,
    or a tuple per bone (a large TAIL.1 swing lays the tail on its side; the following bends then
    curl it forward along the ground)."""
    sides = side if isinstance(side, tuple) else (side,) * 5
    return {f"TAIL.{i + 1}": {"rot": (rx[i] if i < len(rx) else 0.0, 0, sides[i] if i < len(sides) else 0.0)}
            for i in range(5)}


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                   # rest
    {"IK_FRONT.L": {"loc": (0, 0.08, 0.05)}, "IK_FRONT.R": {"loc": (0, -0.06, 0)},
     "IK_HIND.L": {"loc": (0, -0.06, 0)}, "IK_HIND.R": {"loc": (0, 0.07, 0.04)}},         # stride
    {"COG": {"loc": (0, -0.07, 0)}, "SPINE": {"rot": (-8, 0, 0)}, "HEAD": {"rot": (10, 0, 0)},
     "EAR.L": {"rot": (-15, 0, 0)}, "EAR.R": {"rot": (-15, 0, 0)}, **_tail(-20)},          # crouch, pounce ready
    {"COG": {"loc": (0, 0.05, 0)}, "SPINE": {"rot": (8, 0, 0)},
     "IK_FRONT.L": {"loc": (0, 0.07, 0.08)}, "IK_FRONT.R": {"loc": (0, 0.07, 0.08)},
     "IK_HIND.L": {"loc": (0, -0.08, 0.06)}, "IK_HIND.R": {"loc": (0, -0.08, 0.06)},
     **_tail(-25, -15)},                                                                  # airborne leap
    {"HEAD": {"rot": (-10, 15, 25)}, "EAR.L": {"rot": (0, 0, 20)}, "EAR.R": {"rot": (-20, 0, 0)}},  # head turn + ears
    _tail(side=12),                                                                       # tail wag
    _tail(0, 25, 25, 20, 15),                                                             # tail curl toward the head
    {"COG": {"loc": (0, -0.06, 0)}, "HIPS": {"rot": (-30, 0, 0)}, "SPINE": {"rot": (25, 0, 0)},
     "HEAD": {"rot": (-15, 0, 0)}, **_tail(-10)},                                          # sit
    {"IK_FRONT.L": {"loc": (0, 0.03, 0.09)}, "HEAD": {"rot": (-8, 0, 0)}},                 # front paw raised
]
STRESS_KEYS = {1 + 2 * i: pose for i, pose in enumerate(STRESS_POSES)}

PAWS = {"FL": "IK_FRONT.L", "FR": "IK_FRONT.R", "HL": "IK_HIND.L", "HR": "IK_HIND.R"}


def _p(k: float = 1.0, drop: float = 0.0, lean: float = 0.0, spine: float = 0.0, hips: float = 0.0,
       head: tuple = (0, 0, 0), ears: tuple = (0.0, 0.0), ear_side: tuple = (0.0, 0.0),
       tail: tuple = (), tail_side: float | tuple = 0.0, paws: dict | None = None) -> dict:
    """Compact Fadenfuchs pose: k = height squash/stretch about the ground (volume kept),
    drop = COG down (m, + = lower), lean = COG forward lean (deg), spine = SPINE pitch (deg, + = chest
    up), hips = HIPS pitch (deg, + = rump up), head = HEAD rot (deg: x + = nose up, z = turn),
    ears = (L, R) forward tip (deg, - = laid back), ear_side = (L, R) sideways (deg),
    tail = TAIL.1.. bends (deg, + = toward the head), tail_side = sideways swing on every tail bone
    or a tuple per bone (deg), paws = {"FL"|"FR"|"HL"|"HR": (forward m, up m)} on the paw IK controls."""
    pose = {"COG": {"scale": _squash(k), "loc": (0, -drop, 0), "rot": (lean, 0, 0)}}
    if spine:
        pose["SPINE"] = {"rot": (spine, 0, 0)}
    if hips:
        pose["HIPS"] = {"rot": (hips, 0, 0)}
    if any(head):
        pose["HEAD"] = {"rot": head}
    for i, side in enumerate("LR"):
        if ears[i] or ear_side[i]:
            pose[f"EAR.{side}"] = {"rot": (ears[i], 0, ear_side[i])}
    if tail or tail_side:
        pose.update(_tail(*tail, side=tail_side))
    for paw, (fwd, up) in (paws or {}).items():
        pose[PAWS[paw]] = {"loc": (0, fwd, up)}
    return pose


# --- IDLE: 6 held poses x 300 ms = 1.8 s. Breathing (COG squash about the ground), the head nods
# after, one ear flicks back on the full breath, the tail sways slowly.
IDLE_POSES = [
    _p(0.988, head=(1.0, 0, 0), tail_side=0),                       # settle (exhaled)
    _p(1.0, head=(0.5, 0, 0), tail_side=2),                         # rise
    _p(1.012, head=(-0.5, 0, 0), tail_side=3),                      # full breath
    _p(1.006, head=(-1.0, 0, 0), ears=(-12, 0), tail_side=2),       # hold, left ear flicks back
    _p(0.996, head=(0, 0, 0), tail_side=0),                         # fall
    _p(0.99, head=(1.0, 0, 0), tail_side=-2),                       # settle, tail past rest
]
IDLE_KEYS = {1 + 3 * i: pose for i, pose in enumerate(IDLE_POSES)}


# --- WALK: lateral-sequence walk (LH, LF, RH, RF a quarter cycle apart), 8 poses x 100 ms,
# in place (the game moves the body). A stance paw slides from +A to -A over five poses (planted
# when the playback matches ground_cycle_m), then swings forward over three lifted poses.
A = 0.045                                   # paw travel amplitude (m, master scale)
LIFT = {"F": (0.025, 0.04, 0.025), "H": (0.02, 0.035, 0.02)}
_STANCE = [A, A / 2, 0.0, -A / 2, -A]
_PHASE = {"HL": 0, "FL": 2, "HR": 4, "FR": 6}


def _walk_paw(paw: str, i: int) -> tuple[float, float]:
    j = (i - _PHASE[paw]) % 8
    if j < 5:
        return (_STANCE[j], 0.0)
    lift = LIFT[paw[0]][j - 5]
    return ((-A / 2, 0.0, A / 2)[j - 5], lift)


_BOB = [0.0, 0.006, 0.0, -0.004, 0.0, 0.006, 0.0, -0.004]     # COG drop per pose (m)
_SWAY = [0, 3, 5, 3, 0, -3, -5, -3]                             # tail sideways (deg)
WALK_POSES = [
    _p(drop=_BOB[i], head=(1.2 if _BOB[i] > 0 else -0.6, 0, 0), tail_side=_SWAY[i],
       paws={paw: _walk_paw(paw, i) for paw in PAWS})
    for i in range(8)
]
WALK_KEYS = {1 + 2 * i: pose for i, pose in enumerate(WALK_POSES)}


# --- FLEE: gallop with a flight phase, 6 poses x 100 ms, in place. The leading (L) paws land a
# little ahead of the trailing (R) ones. Ears laid back, head low, tail streaming back (limited:
# the upright tail must stay inside the 128 px frame in E/W).
_LEAD = 0.015
_GALLOP = [  # (front (fwd, up), hind (fwd, up), COG drop, SPINE pitch)
    ((-0.02, 0.05), (0.04, 0.05), -0.03, -4),    # gathered flight
    ((0.03, 0.06), (0.05, 0.0), 0.0, -2),        # hind strike
    ((0.08, 0.03), (-0.06, 0.0), -0.01, 4),      # hind push, front reaching
    ((0.09, 0.04), (-0.08, 0.04), -0.04, 5),     # extended flight
    ((0.06, 0.0), (-0.04, 0.05), 0.0, -3),       # front strike
    ((-0.05, 0.0), (0.03, 0.05), 0.01, -5),      # front push, hind swinging under
]
FLEE_POSES = [
    _p(drop=0.02 + d, spine=sp, head=(-4, 0, 0), ears=(-22, -22), tail=(-12, -8),
       paws={"FL": (f[0] + _LEAD, f[1]), "FR": f, "HL": (h[0] + _LEAD, h[1]), "HR": h})
    for f, h, d, sp in _GALLOP
]
FLEE_KEYS = {1 + 2 * i: pose for i, pose in enumerate(FLEE_POSES)}

# --- CURIOUS: 8 held poses x 200 ms = 1.6 s loop near the player (standing): sniff twice, back
# up, tilt the head (HEAD rot y = tilt), ears turn, the tail wags lightly. Nose-down pitch stays
# small so the face keeps reading at the 25 deg camera.
CURIOUS_POSES = [
    _p(head=(2, 0, 0), ears=(8, 8)),                                           # alert
    _p(lean=4, head=(-5, 0, 0), ears=(6, 6)),                                  # lean in
    _p(lean=5, spine=-3, head=(-8, 0, 0), ears=(4, 4)),                        # sniff
    _p(lean=4, spine=-2, head=(-5, 0, 4), ears=(4, 4)),                        # sniff, nose aside
    _p(head=(4, 0, 0), ears=(8, 8)),                                           # back up
    _p(head=(2, 18, 10), ears=(12, -6), tail_side=4),                          # head tilt, ears turn
    _p(head=(2, 22, 12), ears=(14, -8), ear_side=(0, -6), tail_side=-4),       # tilt hold, tail wag
    _p(head=(1, 8, 4), ears=(10, 4), tail_side=3),                             # return
]
CURIOUS_KEYS = {1 + 2 * i: pose for i, pose in enumerate(CURIOUS_POSES)}


# --- SIT: enter (4 x 100 ms) then a breathing loop (4 x 300 ms, phases in character.json). The
# rump drops (HIPS pitch -), the chest rises (SPINE +), the head counters so the face stays level;
# all four paws stay planted. TAIL.1 counters most of the hip pitch, so the upright tail stays up
# instead of tipping back out of the frame (E/W edge, N bottom).
def _sit(k: float = 1.0, **kw) -> dict:
    return _p(k, drop=0.06, hips=-30, spine=25, head=kw.pop("head", (-14, 0, 0)), tail=(22,), **kw)


SIT_POSES = [
    _p(drop=0.01, hips=-8, spine=4, head=(-2, 0, 0)),                          # weight back
    _p(drop=0.03, hips=-18, spine=12, head=(-6, 0, 0), tail=(12,)),            # rump lowering
    _p(drop=0.05, hips=-27, spine=21, head=(-11, 0, 0), tail=(19,)),           # rump down
    _sit(),                                                                    # sitting
    _sit(0.992, tail_side=2),                                                  # loop: exhale
    _sit(1.004, tail_side=3),                                                  # breathe in
    _sit(1.01, ears=(-10, 0), tail_side=2),                                    # full breath, ear flick
    _sit(1.0, tail_side=0),                                                    # settle
]
SIT_KEYS = {1 + 2 * i: pose for i, pose in enumerate(SIT_POSES)}


# --- SLEEP: lie down and curl up (6 x 200 ms), then slow breathing (4 x 400 ms). The body drops
# onto the belly (paws fold under via the IK), the head goes down and turns toward the tail. The
# tail is laid on its side (TAIL.1 swing) and its following bones bend forward, so it wraps around
# the body along the ground.
_CURL = dict(drop=0.14, head=(-16, 0, 15), ears=(-20, -20), tail=(-10, 30, 35, 30, 25), tail_side=(70, 0, 0, 0, 0),
             paws={"FL": (0.05, 0.0), "FR": (0.04, 0.0), "HL": (0.05, 0.0), "HR": (0.05, 0.0)})
SLEEP_POSES = [
    _p(drop=0.03, head=(-5, 0, 0)),                                            # lower
    _p(drop=0.07, spine=-6, head=(-8, 0, 0), tail=(-5,), tail_side=(15, 0, 0, 0, 0),
       paws={"FL": (0.03, 0.0), "FR": (0.03, 0.0)}),                           # front folds
    _p(drop=0.11, hips=-10, head=(-10, 0, 5), tail=(-8, 10, 10), tail_side=(35, 0, 0, 0, 0),
       paws={"FL": (0.04, 0.0), "FR": (0.035, 0.0), "HL": (0.03, 0.0), "HR": (0.03, 0.0)}),  # hind down
    _p(drop=0.14, head=(-12, 0, 10), tail=(-10, 20, 22, 18, 12), tail_side=(55, 0, 0, 0, 0),
       paws={"FL": (0.05, 0.0), "FR": (0.04, 0.0), "HL": (0.05, 0.0), "HR": (0.05, 0.0)}),   # lying
    _p(**{**_CURL, "ears": (-10, -10)}),                                       # curl
    _p(**_CURL),                                                               # settled, ears laid back
    _p(**{**_CURL, "k": 0.99}),                                                # loop: exhale
    _p(**{**_CURL, "k": 1.0}),                                                 # in
    _p(**{**_CURL, "k": 1.012}),                                               # full breath
    _p(**{**_CURL, "k": 1.004}),                                               # out
]
SLEEP_KEYS = {1 + 2 * i: pose for i, pose in enumerate(SLEEP_POSES)}

# Airborne clips animate in place: the game lifts the sprite per frame (character.json
# game.height_px, like the Slime and the Moosling). Tucked paws are lifted relative to the ground.
_TUCK = {"FL": (0.02, 0.07), "FR": (0.02, 0.07), "HL": (-0.02, 0.06), "HR": (-0.02, 0.06)}

# --- JUMP: 7 poses; physics drives the held phases (character.json "phases" like the player's jump).
JUMP_POSES = [
    _p(0.95, drop=0.05, head=(-3, 0, 0), ears=(-12, -12), tail=(-5,)),                     # crouch (ground)
    _p(1.06, spine=8, head=(4, 0, 0), ears=(-8, -8), tail=(-8,),
       paws={"FL": (0.05, 0.06), "FR": (0.05, 0.06), "HL": (-0.04, 0.02), "HR": (-0.04, 0.02)}),  # launch
    _p(1.03, spine=5, head=(3, 0, 0), ears=(-4, -4), tail=(-10,), paws=_TUCK),             # rise hold
    _p(1.0, ears=(6, 6), tail=(-4,), paws=_TUCK),                                          # apex hang
    _p(1.02, spine=-6, head=(-3, 0, 0), ears=(8, 8), tail=(6,),
       paws={"FL": (0.05, 0.02), "FR": (0.05, 0.02), "HL": (-0.03, 0.05), "HR": (-0.03, 0.05)}),  # fall hold
    _p(0.92, drop=0.05, head=(-4, 0, 0), ears=(-10, -10), tail=(4,),
       paws={"FL": (0.03, 0.0), "FR": (0.03, 0.0)}),                                        # impact
    _p(0.98, drop=0.01, tail=(2,)),                                                         # recovery
]
JUMP_KEYS = {1 + 2 * i: pose for i, pose in enumerate(JUMP_POSES)}

# --- FALL off a ledge: 6 poses like the player's fall (enter, hold, light and heavy landings).
FALL_POSES = [
    _p(1.02, spine=-5, ears=(8, 8), tail=(8,),
       paws={"FL": (0.04, 0.04), "FR": (0.04, 0.04), "HL": (0.0, 0.04), "HR": (0.0, 0.04)}),  # enter
    _p(1.03, ears=(12, 12), tail=(12,),
       paws={"FL": (0.06, 0.05), "FR": (0.06, 0.05), "HL": (-0.05, 0.05), "HR": (-0.05, 0.05)}),  # hold
    _p(0.95, drop=0.03, ears=(-6, -6), tail=(4,)),                                          # land light
    _p(0.99, drop=0.01, tail=(2,)),                                                         # settle light
    _p(0.88, drop=0.08, head=(-6, 0, 0), ears=(-18, -18), tail=(-6,),
       paws={"FL": (0.03, 0.0), "FR": (0.03, 0.0)}),                                        # land heavy
    _p(0.96, drop=0.03, head=(-2, 0, 0), ears=(-6, -6)),                                    # recover heavy
]
FALL_KEYS = {1 + 2 * i: pose for i, pose in enumerate(FALL_POSES)}

# --- POUNCE (mouse jump): 9 poses ~1.2 s, one-shot. Crouch, rump wiggle, launch up, arc over,
# dive nose first, land on the front paws with the rump high, pin, recover. The game lifts the
# sprite (height_px); nose-down pitch is limited so the face stays readable. While the body leans
# forward (COG lean, HIPS up) TAIL.1 bends back by about the same angle, so the upright tail stays
# up instead of flopping over the head.
POUNCE_POSES = [
    _p(0.96, drop=0.05, spine=-4, head=(2, 0, 0), ears=(10, 10), tail=(-4,)),              # stalk crouch
    _p(0.96, drop=0.05, spine=-4, hips=6, head=(2, 0, 0), ears=(10, 10), tail=(-4,), tail_side=10),   # wiggle
    _p(0.96, drop=0.05, spine=-4, hips=6, head=(2, 0, 0), ears=(10, 10), tail=(-4,), tail_side=-10),  # wiggle
    _p(1.07, lean=-8, spine=14, head=(6, 0, 0), ears=(4, 4), tail=(-10,),
       paws={"FL": (0.03, 0.08), "FR": (0.03, 0.08), "HL": (-0.05, 0.02), "HR": (-0.05, 0.02)}),  # launch up
    _p(1.03, lean=4, spine=6, head=(-4, 0, 0), ears=(8, 8), tail=(-6,), paws=_TUCK),        # arc over
    _p(1.04, lean=16, spine=-8, head=(-10, 0, 0), ears=(12, 12), tail=(-10,),
       paws={"FL": (0.08, 0.02), "FR": (0.08, 0.02), "HL": (-0.04, 0.07), "HR": (-0.04, 0.07)}),  # dive
    _p(0.95, lean=12, hips=12, head=(-10, 0, 0), ears=(10, 10), tail=(-18,),
       paws={"FL": (0.08, 0.0), "FR": (0.08, 0.0), "HL": (-0.02, 0.03), "HR": (-0.02, 0.03)}),   # land, rump high
    _p(0.94, lean=10, hips=14, head=(-12, 0, 0), ears=(6, 6), tail=(-18,), tail_side=6,
       paws={"FL": (0.07, 0.0), "FR": (0.07, 0.0)}),                                          # pin
    _p(0.99, drop=0.01, head=(2, 0, 0), ears=(8, 8), tail=(4,)),                              # recover
]
POUNCE_KEYS = {1 + 2 * i: pose for i, pose in enumerate(POUNCE_POSES)}

# --- ATTACK (companion leap-bite): 6 x 100 ms. Crouch, coil, lunge (paws forward), bite (head
# snaps down), shake, recover. Events in character.json (active/impact/recovery).
ATTACK_POSES = [
    _p(0.96, drop=0.04, head=(-2, 0, 0), ears=(-14, -14), tail=(-4,)),                     # crouch
    _p(0.94, drop=0.06, spine=-4, hips=6, head=(2, 0, 0), ears=(-18, -18), tail=(-8,)),    # coil
    _p(1.06, lean=10, spine=6, head=(4, 0, 0), ears=(-20, -20), tail=(-10,),
       paws={"FL": (0.09, 0.05), "FR": (0.09, 0.05), "HL": (-0.05, 0.0), "HR": (-0.05, 0.0)}),  # lunge
    _p(1.0, lean=14, head=(-10, 0, 0), ears=(-16, -16), tail=(-6,),
       paws={"FL": (0.1, 0.0), "FR": (0.1, 0.0), "HL": (-0.03, 0.0), "HR": (-0.03, 0.0)}),      # bite
    _p(1.0, lean=12, head=(-8, 0, 12), ears=(-12, -12), tail=(-4,), tail_side=6,
       paws={"FL": (0.08, 0.0), "FR": (0.08, 0.0)}),                                            # shake
    _p(0.98, drop=0.01, head=(0, 0, 0), ears=(-4, -4)),                                         # recover
]
ATTACK_KEYS = {1 + 2 * i: pose for i, pose in enumerate(ATTACK_POSES)}

# --- TAME: joy hop and tail wag, 7 poses 1.0 s, one-shot; the game lifts the sprite.
TAME_POSES = [
    _p(0.94, drop=0.04, head=(2, 0, 0), ears=(-10, -10)),                                  # crouch
    _p(1.06, head=(6, 0, 0), ears=(6, 6), tail=(-6,), paws=_TUCK),                         # takeoff
    _p(1.03, head=(8, 0, 0), ears=(10, 10), tail_side=15, paws=_TUCK),                     # air, wag
    _p(1.02, head=(8, 0, 0), ears=(10, 10), tail_side=-15, paws=_TUCK),                    # air, wag
    _p(0.93, drop=0.04, head=(2, 0, 0), ears=(4, 4)),                                      # land
    _p(1.0, head=(6, 0, 6), ears=(10, 10), tail_side=18),                                  # wag
    _p(1.0, head=(6, 0, -6), ears=(10, 10), tail_side=-18),                                # wag
]
TAME_KEYS = {1 + 2 * i: pose for i, pose in enumerate(TAME_POSES)}

ACTION_KEYS = {
    "FADENFUCHS_RIG_STRESS": STRESS_KEYS,
    "FADENFUCHS_IDLE": IDLE_KEYS,
    "FADENFUCHS_WALK": WALK_KEYS,
    "FADENFUCHS_FLEE": FLEE_KEYS,
    "FADENFUCHS_CURIOUS": CURIOUS_KEYS,
    "FADENFUCHS_SIT": SIT_KEYS,
    "FADENFUCHS_SLEEP": SLEEP_KEYS,
    "FADENFUCHS_JUMP": JUMP_KEYS,
    "FADENFUCHS_FALL": FALL_KEYS,
    "FADENFUCHS_POUNCE": POUNCE_KEYS,
    "FADENFUCHS_ATTACK": ATTACK_KEYS,
    "FADENFUCHS_TAME": TAME_KEYS,
}

CHANNELS = ("location", "rotation_euler", "scale")

DEFAULT_STYLE = {"body": 1.0, "squash": 1.0, "stride": 1.0}


def stylize(pose: dict, style: dict) -> dict:
    """Exaggerate a key pose: body (angles and offsets), squash (scale deviation), stride (paw offsets)."""
    if "_fixed" in pose:
        return {b: ch for b, ch in pose.items() if b != "_fixed"}
    out = {}
    for bone, ch in pose.items():
        ch = dict(ch)
        k = style["stride"] if bone.startswith("IK_") else style["body"]
        if "rot" in ch:
            ch["rot"] = tuple(a * style["body"] for a in ch["rot"])
        if "loc" in ch:
            ch["loc"] = tuple(v * k for v in ch["loc"])
        if "scale" in ch:
            ch["scale"] = tuple(min(2.2, max(0.1, 1.0 + (v - 1.0) * style["squash"])) for v in ch["scale"])
        out[bone] = ch
    return out


def _set(pb, ch):
    pb.location = ch.get("loc", (0, 0, 0))
    pb.rotation_euler = tuple(math.radians(a) for a in ch.get("rot", (0, 0, 0)))
    pb.scale = ch.get("scale", (1, 1, 1))


def _key_all(rig, frame: int, pose: dict, bones: list[str]) -> None:
    for name in bones:
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        _set(pb, pose.get(name, {}))
        for c in CHANNELS:
            pb.keyframe_insert(c, frame=frame)


def build_action(rig, name: str, spec: dict, style: dict | None = None) -> bpy.types.Action:
    style = {**DEFAULT_STYLE, **(style or {})}
    keys = {f: stylize(p, style) for f, p in ACTION_KEYS[name].items()}
    frames = sorted(keys)
    if any(b - a < 2 for a, b in zip(frames, frames[1:])):
        raise ValueError(f"{name}: keys must be at least 2 frames apart")
    unknown = {b for p in keys.values() for b in p} - {pb.name for pb in rig.pose.bones}
    if unknown:
        raise ValueError(f"{name}: unknown bones {sorted(unknown)}")
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    rig.animation_data_create()
    rig.animation_data.action = None
    # key every deform/control bone so a pose never inherits another pose's channels
    bones = sorted(pb.name for pb in rig.pose.bones if pb.name != "ROOT")
    for f in frames:
        _key_all(rig, f, keys[f], bones)
    if spec.get("loop"):
        _key_all(rig, spec["frame_end"] + 1, keys[frames[0]], bones)  # seamless loop
    action = rig.animation_data.action
    action.name = name
    for fc in _fcurves(action):  # stepped: every key snaps to the next
        for kp in fc.keyframe_points:
            kp.interpolation = "CONSTANT"
    bad = [fc.data_path for fc in _fcurves(action) if any(kp.interpolation != "CONSTANT" for kp in fc.keyframe_points)]
    if bad:  # user rule 2026-09-26: every key CONSTANT, checked per fcurve
        raise ValueError(f"{name}: non-CONSTANT keys on {bad[:3]}")
    action.use_fake_user = True
    action.frame_range = (spec["frame_start"], spec["frame_end"])
    action.use_frame_range = True
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        _set(pb, {})
    return action


def build_all(rig, style: dict | None = None) -> list[str]:
    """style overrides every animation (comparison variants); otherwise each animation
    uses its own character.json "pose_style" (absent = neutral)."""
    char = json.loads((HERE / "character.json").read_text())
    return [build_action(rig, spec["action"], spec, style if style is not None else spec.get("pose_style")).name
            for spec in char["animations"].values()]


def _fcurves(action):
    """F-curves of a (Blender 4.4+ layered or legacy) action."""
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves
