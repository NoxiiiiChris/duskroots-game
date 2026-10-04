"""Sylvaroth Blender Actions: procedural motion stepped into key poses (keying in creature_actions.py, effect
objects in creature_fx.py).

Every clip is a function of time (harmonic loops, eased phase envelopes, lagged follow-through down the
antler / moss chains, damped springs after impacts, ballistic FX), sampled at each key pose's start time from
character.json "frame_durations_ms" and keyed CONSTANT (the pipeline's stepped style). Pose parts and bone
axes: poses.py; clips: clips_move.py, clips_combat.py; effect meshes: fx.py.
"""
from __future__ import annotations

import json
import sys
from functools import partial
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402
import creature_fx  # noqa: E402
from clip_motion import merge  # noqa: E402

# his own helpers, loaded fresh from this folder (another Ancient's poses / fx may be cached in a live session)
poses, fx, move, combat = ca.local_modules(HERE, ["poses", "fx", "clips_move", "clips_combat"])
antlers, arms, body, feet, moss = poses.antlers, poses.arms, poses.body, poses.feet, poses.moss

CHAR = json.loads((HERE / "character.json").read_text())
ANIMS = CHAR["animations"]
RIG_GATE = "rig_stress"

# ---------------------------------------------------------------- RIG STRESS (rig gate only)
# pose 0 is the rig's A-pose rest; arm poses are offsets from the stance (arms() adds it), the first two chosen
# so the arms reach their A-pose-relative extremes (out and up 70 deg, slam impact)
STRESS_POSES = [
    {},
    arms(raise_=108, elbow=0),                                                            # arms out and up
    merge(arms(swing=80, elbow=30), body(spine=(10, 0, 0))),                              # both arms forward
    merge(body(rise=-0.22, spine=(25, 0, 0)), feet(l=(0.3, 0.0, 0.0), r=(-0.25, 0.0, 0.0))),  # crouch + stride
    body(neck=(-10, 20, 0), head=(-20, 25, 0)),                                          # look up, turn left
    antlers(fold=[15, 10, 10], sweep=[20, 15, 10], sway=[0, 0, 0]),                      # antlers fold + sweep
    moss(cape=25, tabard=(25, 20)),                                                     # cape + tabard flare
    merge(body(spine=(0, 25, 12), hips=(0, -8, 0)), arms(swing_l=40, swing_r=-40)),      # twist + lean
    merge(body(rise=-0.2, spine=(35, 0, 0), head=(10, 0, 0)), arms(swing=55, raise_=28, elbow=-17),
          feet(l=(0.1, 0, 0), r=(-0.05, 0, 0))),                                         # slam impact
]


def _seconds(anim: str) -> float:
    return sum(ANIMS[anim]["frame_durations_ms"]) / 1000.0


GAIT_CLIPS = {"walk_heavy": move.WALK, "walk_slow": move.SLOW, "march": move.MARCH}
STRIKES = {"l": 0.0, "r": 0.5}   # cycle phase of each foot's strike (a stop clip starts on one)


def _gait_clips() -> dict:
    """Every gait's loop, its start out of the stance and its stop after either foot's strike; the clip lengths
    in character.json must be the motion's own (period, start and stop seconds)."""
    clips = {}
    for key, gait in GAIT_CLIPS.items():
        clips[key] = partial(move.walk_at, g=gait)
        clips[f"{key}_start"] = partial(move.gait_start_at, g=gait)
        lengths = {key: gait.period, f"{key}_start": move.gait_start_seconds(gait)}
        for side, strike in STRIKES.items():
            clips[f"{key}_stop_{side}"] = partial(move.gait_stop_at, g=gait, strike=strike)
            lengths[f"{key}_stop_{side}"] = move.gait_stop_seconds(gait)
        for clip, seconds in lengths.items():
            if abs(_seconds(clip) - seconds) > 1e-6:
                raise ValueError(f"{clip}: character.json lasts {_seconds(clip)} s, the motion {seconds} s")
    return clips


# animation key -> pose function of time (loops get their clip length as the period)
CLIPS = {
    "stance": move.stance_at,
    "idle_ambient": partial(move.idle_at, T=_seconds("idle_ambient")),
    **_gait_clips(),
    "charge": partial(move.charge_at, T=_seconds("charge")),
    "turn_left_90": partial(move.turn_at, direction=1.0),
    "turn_right_90": partial(move.turn_at, direction=-1.0),
    "emerge": move.emerge_at,
    "submerge": move.submerge_at,
    "stagger": move.stagger_at,
    "calm": move.calm_at,
    "resonance_awaken": combat.awaken_at,
    "attack_primordial": combat.attack_at,
    "swipe_combo": combat.swipe_at,
    "root_spikes": combat.spikes_at,
    "thorn_volley": combat.thorns_at,
    "roar": combat.roar_at,
    "hit_react": combat.hit_at,
}


FOOT_CONTROLS = ("Root_Foot_L", "Root_Foot_R")
PLANTED_M = 1e-4   # a foot control this close to the ground stands on it (m master)


def travel(anim: str) -> list[float]:
    """Master metres the body moves forward from each key pose to the next (the last one: to the pose at the
    clip's end, a loop's first), so that the planted foot stays where it stands; the game moves the Ancient by
    it at each pose change. While no foot stands (the charge's flight) the body keeps the mean pace of the
    clip's planted poses (0 for a clip in which no foot ever stands)."""
    spec = ANIMS[anim]
    if spec.get("pose_style", {}).get("stride", 1.0) != 1.0:
        raise ValueError(f"{anim}: travel is measured on the unstyled stride")
    durations = spec["frame_durations_ms"]
    starts = [sum(durations[:i]) / 1000.0 for i in range(len(durations) + 1)]
    feet_at = [[CLIPS[anim](t)[bone]["loc"] for bone in FOOT_CONTROLS] for t in starts]   # (x, forward, up)
    steps: list[float | None] = []
    for now, then in zip(feet_at, feet_at[1:]):
        slid = [a[1] - b[1] for a, b in zip(now, then) if a[2] <= PLANTED_M and b[2] <= PLANTED_M]
        steps.append(sum(slid) / len(slid) if slid else None)
    known = [(s, d) for s, d in zip(steps, durations) if s is not None]
    pace = sum(s for s, _ in known) / max(sum(d for _, d in known), 1)   # m per ms while a foot stands
    return [round(s if s is not None else pace * d, 5) for s, d in zip(steps, durations)]


def action_keys(rig) -> tuple[dict[str, dict[int, dict]], dict[str, dict[int, dict]]]:
    """(rig keys, FX keys) per action. The foot controls' rest positions come from the rig (the turns)."""
    for side in ("L", "R"):
        head = rig.data.bones[f"Root_Foot_{side}"].head_local
        poses.FOOT_REST[side] = (head.x, head.y)
    rig_keys, fx_keys = {ANIMS[RIG_GATE]["action"]: ca.keyed(STRESS_POSES, step=4)}, {}
    for anim, pose_at in CLIPS.items():
        keys = ca.keyed(ca.sampled(pose_at, ANIMS[anim]["frame_durations_ms"]), step=4)
        rig_keys[ANIMS[anim]["action"]], fx_keys[ANIMS[anim]["action"]] = ca.split_fx(keys)
    return rig_keys, fx_keys


def build_all(rig, style: dict | None = None) -> list[str]:
    rig_keys, fx_keys = action_keys(rig)
    fx.build(CHAR, rig.parent)
    return ca.build_all(rig, HERE, rig_keys, style) + creature_fx.build_fx_actions(CHAR, fx_keys)
