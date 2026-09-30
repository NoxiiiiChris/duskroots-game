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

# his own helpers, loaded fresh from this folder (another Ancient's poses / fx may be cached in a live session)
poses, fx, move, combat = ca.local_modules(HERE, ["poses", "fx", "clips_move", "clips_combat"])
antlers, arms, body, feet, merge, moss = poses.antlers, poses.arms, poses.body, poses.feet, poses.merge, poses.moss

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


# animation key -> pose function of time (loops get their clip length as the period)
CLIPS = {
    "stance": move.stance_at,
    "idle_ambient": partial(move.idle_at, T=_seconds("idle_ambient")),
    "walk_heavy": partial(move.walk_at, T=_seconds("walk_heavy")),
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
