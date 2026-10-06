"""Fadenfuchs Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here and in gaits.py (the planned locomotion and the hop turn); export sampling (sample_frames,
fps, loop, durations) lives in character.json "animations". Binding style (user 2026-09-25/26): every exported
frame is its own key pose, keys are CONSTANT (stepped) and at least 2 timeline frames apart at 24 fps;
durations on the 10 fps grid. Exaggeration of the keyed clips comes from the per-animation "pose_style" (body,
squash, stride), applied by creature_actions.stylize.

The standing and airborne clips are keyed pose by pose (below). Every clip in which the fox moves (the gaits
with their starts, stops, changes and curves, the turns on the spot) is planned in gaits.py as a function of
time and sampled at the 100 ms beat (locomotion quality rule, user 2026-10-01/02); those poses are keyed as
they are (no pose_style: the body's travel is measured on them).
Pose parts and bone axes: poses.py.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
poses, gaits = ca.local_modules(HERE, ["poses", "gaits"])
_p, _tail = poses.p, poses.tail_bends
ANIMS = poses.CHAR["animations"]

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

# --- IDLE: 6 held poses x 300 ms = 1.8 s. Breathing (COG squash about the ground), the head nods
# after, one ear flicks back on the full breath, the tail sways slowly.
IDLE_POSES = [
    _p(0.988, head=(1.0, 0, 0)),                       # settle (exhaled)
    _p(1.0, head=(0.5, 0, 0)),                         # rise
    _p(1.012, head=(-0.5, 0, 0)),                      # full breath
    _p(1.006, head=(-1.0, 0, 0), ears=(-12, 0)),       # hold, left ear flicks back
    _p(0.996, head=(0, 0, 0)),                         # fall
    _p(0.99, head=(1.0, 0, 0)),                       # settle, tail past rest
]


# --- CURIOUS: 8 held poses x 200 ms = 1.6 s loop near the player (standing): sniff twice, back
# up, tilt the head (HEAD rot y = tilt), ears turn, the tail wags lightly. Nose-down pitch stays
# small so the face keeps reading at the 25 deg camera.
CURIOUS_POSES = [
    _p(head=(2, 0, 0), ears=(8, 8)),                                           # alert
    _p(lean=4, head=(-5, 0, 0), ears=(6, 6)),                                  # lean in
    _p(lean=5, spine=-3, head=(-8, 0, 0), ears=(4, 4)),                        # sniff
    _p(lean=4, spine=-2, head=(-5, 0, 4), ears=(4, 4)),                        # sniff, nose aside
    _p(head=(4, 0, 0), ears=(8, 8)),                                           # back up
    _p(head=(2, 18, 10), ears=(12, -6)),                          # head tilt, ears turn
    _p(head=(2, 22, 12), ears=(14, -8), ear_side=(0, -6)),       # tilt hold, tail wag
    _p(head=(1, 8, 4), ears=(10, 4)),                             # return
]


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
    _sit(0.992),                                                  # loop: exhale
    _sit(1.004),                                                  # breathe in
    _sit(1.01, ears=(-10, 0)),                                    # full breath, ear flick
    _sit(1.0),                                                    # settle
]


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

# Airborne clips animate in place: the game lifts the sprite per frame (character.json
# game.height_px, like the Slime and the Moosling). Tucked paws are lifted relative to the ground.
_TUCK = poses.TUCK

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

# --- POUNCE (mouse jump): 9 poses ~1.2 s, one-shot. Crouch, rump wiggle, launch up, arc over,
# dive nose first, land on the front paws with the rump high, pin, recover. The game lifts the
# sprite (height_px); nose-down pitch is limited so the face stays readable. While the body leans
# forward (COG lean, HIPS up) TAIL.1 bends back by about the same angle, so the upright tail stays
# up instead of flopping over the head.
POUNCE_POSES = [
    _p(0.96, drop=0.05, spine=-4, head=(2, 0, 0), ears=(10, 10), tail=(-4,)),              # stalk crouch
    _p(0.96, drop=0.05, spine=-4, hips=6, head=(2, 0, 0), ears=(10, 10), tail=(-4,)),   # wiggle
    _p(0.96, drop=0.05, spine=-4, hips=6, head=(2, 0, 0), ears=(10, 10), tail=(-4,)),  # wiggle
    _p(1.07, lean=-8, spine=14, head=(6, 0, 0), ears=(4, 4), tail=(-10,),
       paws={"FL": (0.03, 0.08), "FR": (0.03, 0.08), "HL": (-0.05, 0.02), "HR": (-0.05, 0.02)}),  # launch up
    _p(1.03, lean=4, spine=6, head=(-4, 0, 0), ears=(8, 8), tail=(-6,), paws=_TUCK),        # arc over
    _p(1.04, lean=16, spine=-8, head=(-10, 0, 0), ears=(12, 12), tail=(-10,),
       paws={"FL": (0.08, 0.02), "FR": (0.08, 0.02), "HL": (-0.04, 0.07), "HR": (-0.04, 0.07)}),  # dive
    _p(0.95, lean=12, hips=12, head=(-10, 0, 0), ears=(10, 10), tail=(-18,),
       paws={"FL": (0.08, 0.0), "FR": (0.08, 0.0), "HL": (-0.02, 0.03), "HR": (-0.02, 0.03)}),   # land, rump high
    _p(0.94, lean=10, hips=14, head=(-12, 0, 0), ears=(6, 6), tail=(-18,),
       paws={"FL": (0.07, 0.0), "FR": (0.07, 0.0)}),                                          # pin
    _p(0.99, drop=0.01, head=(2, 0, 0), ears=(8, 8), tail=(4,)),                              # recover
]

# --- ATTACK (companion leap-bite): 6 x 100 ms. Crouch, coil, lunge (paws forward), bite (head
# snaps down), shake, recover. Events in character.json (active/impact/recovery).
ATTACK_POSES = [
    _p(0.96, drop=0.04, head=(-2, 0, 0), ears=(-14, -14), tail=(-4,)),                     # crouch
    _p(0.94, drop=0.06, spine=-4, hips=6, head=(2, 0, 0), ears=(-18, -18), tail=(-8,)),    # coil
    _p(1.06, lean=10, spine=6, head=(4, 0, 0), ears=(-20, -20), tail=(-10,),
       paws={"FL": (0.09, 0.05), "FR": (0.09, 0.05), "HL": (-0.05, 0.0), "HR": (-0.05, 0.0)}),  # lunge
    _p(1.0, lean=14, head=(-10, 0, 0), ears=(-16, -16), tail=(-6,),
       paws={"FL": (0.1, 0.0), "FR": (0.1, 0.0), "HL": (-0.03, 0.0), "HR": (-0.03, 0.0)}),      # bite
    _p(1.0, lean=12, head=(-8, 0, 12), ears=(-12, -12), tail=(-4,),
       paws={"FL": (0.08, 0.0), "FR": (0.08, 0.0)}),                                            # shake
    _p(0.98, drop=0.01, head=(0, 0, 0), ears=(-4, -4)),                                         # recover
]

# --- TAME: joy hop and tail wag, 7 poses 1.0 s, one-shot; the game lifts the sprite.
TAME_POSES = [
    _p(0.94, drop=0.04, head=(2, 0, 0), ears=(-10, -10)),                                  # crouch
    _p(1.06, head=(6, 0, 0), ears=(6, 6), tail=(-6,), paws=_TUCK),                         # takeoff
    _p(1.03, head=(8, 0, 0), ears=(10, 10), paws=_TUCK),                     # air, wag
    _p(1.02, head=(8, 0, 0), ears=(10, 10), paws=_TUCK),                    # air, wag
    _p(0.93, drop=0.04, head=(2, 0, 0), ears=(4, 4)),                                      # land
    _p(1.0, head=(6, 0, 6), ears=(10, 10)),                                  # wag
    _p(1.0, head=(6, 0, -6), ears=(10, 10)),                                # wag
]

# --- THE TAIL'S WAVE (user 2026-10-04: the tail swung as one rod and looked stiff). Every keyed clip lays a
# wave over its tail bends (poses.tail_wave: the bones follow each other from the root to the tip). Per pose:
# (phase, side, pitch); at phase 0.25 the root bends one way and the tip trails the other (0.75: mirrored), so a
# wag is an S that flips and a jump's tail trails behind the body's motion.
_SWAY, _DRAG, _SNAP = 0.25, 0.25, 0.75      # the tip trails to the right / behind (down), or ahead (up)
TAIL_WAVES = {
    "IDLE": [(i / 6, 6.0, 1.5) for i in range(6)],                                   # one slow sway per breath
    "CURIOUS": [(i / 4, 4.0, 1.0) for i in range(8)],                                # two light wags per loop
    "SIT": [(_DRAG, 0, 2), (_DRAG, 0, 5), (_DRAG, 0, 6), (_DRAG, 0, 2)] + [(i / 4, 5.0, 1.5) for i in range(4)],
    "SLEEP": [None] * 6 + [(i / 4, 0.0, 1.5) for i in range(4)],                     # the tip curls with the breath
    "JUMP": [(_DRAG, 0, 4), (_DRAG, 0, 9), (_DRAG, 0, 5), None, (_SNAP, 0, 8), (_DRAG, 0, 10), (_SNAP, 0, 3)],
    "FALL": [(_SNAP, 0, 5), (_SNAP, 0, 9), (_DRAG, 0, 7), (_SNAP, 0, 2), (_DRAG, 0, 11), (_SNAP, 0, 3)],
    "POUNCE": [(_DRAG, 0, 3), (_SWAY, 9, 0), (_SWAY + 0.5, 9, 0), (_DRAG, 0, 9), (_DRAG, 0, 3), (_SNAP, 0, 9),
               (_DRAG, 0, 9), (_SWAY, 6, 0), (_SNAP, 0, 3)],
    "ATTACK": [(_DRAG, 0, 3), (_SNAP, 0, 4), (_DRAG, 0, 10), (_SNAP, 0, 7), (_SWAY, 8, 0), (_SNAP, 0, 2)],
    "TAME": [(_DRAG, 0, 3), (_DRAG, 0, 8), (_SWAY, 13, 0), (_SWAY + 0.5, 13, 0), (_DRAG, 0, 9), (_SWAY, 15, 0),
             (_SWAY + 0.5, 15, 0)],
}


def _waved(clip_poses: list[dict], waves: list) -> list[dict]:
    """The clip's poses with the tail's wave added to their tail bends."""
    out = []
    for pose, wave in zip(clip_poses, waves, strict=True):
        pose = dict(pose)
        if wave is not None:
            phase, side, pitch = wave
            for bone, ch in poses.tail_wave(phase, side=side, pitch=pitch, pitch_cycles=1.0).items():
                was = pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))
                pose[bone] = {**pose.get(bone, {}), "rot": tuple(a + b for a, b in zip(was, ch["rot"]))}
        out.append(pose)
    return out


_CLIPS = {"IDLE": IDLE_POSES, "CURIOUS": CURIOUS_POSES, "SIT": SIT_POSES, "SLEEP": SLEEP_POSES, "JUMP": JUMP_POSES,
          "FALL": FALL_POSES, "POUNCE": POUNCE_POSES, "ATTACK": ATTACK_POSES, "TAME": TAME_POSES}
KEYED = {f"FADENFUCHS_{name}": _waved(clip, TAIL_WAVES[name]) for name, clip in _CLIPS.items()}
KEY_STEP = {"FADENFUCHS_IDLE": 3}     # timeline frames between two keys (default creature_gait.KEY_GAP)


def _scaled(pose: dict, k: float) -> dict:
    """A planned pose for a master built `k` times the adult's size: every offset shrinks with the body."""
    if k == 1.0:
        return pose
    return {bone: {ch: tuple(v * k for v in value) if ch == "loc" else value for ch, value in channels.items()}
            for bone, channels in pose.items()}


def action_keys(scale: float = 1.0) -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned locomotion (gaits.py). `scale`:
    the master is built that many times the adult's size (the juvenile, build_master --target): the planned
    clips' offsets shrink with it, so its paws stay planted on its smaller steps; the keyed clips keep their
    offsets (as approved)."""
    keys = {name: ca.keyed(clip, KEY_STEP.get(name, gaits.KEY_GAP)) for name, clip in KEYED.items()}
    keys["FADENFUCHS_RIG_STRESS"] = ca.keyed(STRESS_POSES)
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py fadenfuchs")
        keys[ANIMS[name]["action"]] = ca.keyed([{**_scaled(gaits.pose_at(name, t), scale if clip.motion else 1.0),
                                                 "_fixed": True}
                                                for t in clip.starts()])
    return keys


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames of the planned clips (the legs' reach is checked on them after the build)."""
    return {ANIMS[name]["action"]: ANIMS[name]["sample_frames"] for name, clip in gaits.CLIPS.items() if clip.motion}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    paws stay where they stand (creature_motion.py -> library.json travel_m)."""
    return gaits.travel(anim)


def build_all(rig, style: dict | None = None, scale: float = 1.0) -> list[str]:
    """style overrides every keyed animation (comparison variants); otherwise each animation
    uses its own character.json "pose_style" (absent = neutral). scale: see action_keys."""
    return ca.build_all(rig, HERE, action_keys(scale), style)
