"""Gaiathyr Blender Actions: procedural motion stepped into key poses (keying in creature_actions.py, effect
objects in creature_fx.py, free arms in creature_limbs.py).

Every clip is a function of time sampled at each key pose's start time (character.json "frame_durations_ms":
the world's 100 ms beat) and keyed CONSTANT. Planned locomotion: gaits.py; authored clips: clips_move.py,
clips_combat.py with their lengths in timeline.py; pose parts and bone axes: poses.py; effect meshes: fx.py.
The character.json clip entries are written from these modules by tools/blender_pixel/gait_specs.py.
"""
from __future__ import annotations

import json
import sys
from functools import partial
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import creature_actions as ca  # noqa: E402
import creature_fx  # noqa: E402
import creature_limbs  # noqa: E402
from clip_motion import merge  # noqa: E402
from creature_gait import KEY_GAP  # noqa: E402

# his own helpers, loaded fresh from this folder in the order they import each other (another Ancient's poses /
# fx may be cached in a live session); only the last four are used here
_, _, poses, gaits, _, _, clips, fx = ca.local_modules(
    HERE, ["fx_layout", "timeline", "poses", "gaits", "clips_move", "clips_combat", "clips", "fx"])
arms, body, feet, fists = poses.arms, poses.body, poses.feet, poses.fists

CHAR = json.loads((HERE / "character.json").read_text())
ANIMS = CHAR["animations"]
RIG_GATE = "rig_stress"
STRESS_KEY_GAP = 4
REST_TOLERANCE = 1e-3      # m the rig may differ from character.json rig_setup "measured"

# ---------------------------------------------------------------- RIG STRESS (rig gate only)
# the rest pose, the stance and the extremes the clips reach
STRESS_POSES = [
    {},
    poses.stance(),
    merge(body(rise=-0.12, pelvis=(-48, 0, 0), spine=(-12, 0, 0), head=(10, 0, 0)), feet(),
          arms(swing=-52, elbow=18)),                                                      # reared, arms hanging
    merge(body(rise=-0.1, pelvis=(-52, 0, 0), spine=(-16, 0, 0), head=(-12, 0, 0)), feet(),
          arms(swing=118, raise_=10, elbow=22)),                                           # fists overhead
    merge(body(rise=-0.1, pelvis=(-46, 0, 0), spine=(-14, 0, 0)), feet(),
          arms(swing=-10, raise_=78, elbow=24)),                                           # arms spread
    merge(body(rise=-0.22, spine=(8, 0, 0)), poses.shoulders(), fists(l=(0, 0.4, 0), r=(0, -0.3, 0)),
          feet(l=(0, -0.35, 0), r=(0, 0.3, 0))),                                           # crouch and stride
    merge(body(head=(-14, 26, 6), jaw=20), poses.shoulders(), fists(), feet()),            # head and jaw
    merge(body(sway=0.08, pelvis=(0, -8, 4), spine=(6, 22, -8)), poses.shoulders(shrug_l=10, fwd_r=12),
          fists(), feet()),                                                                # twist and lean
    merge(body(rise=-0.2, ahead=0.12, pelvis=(14, 0, 0), spine=(22, 0, 0), head=(14, 0, 0)), poses.shoulders(),
          fists(l=(0.2, 0.35, 0), r=(-0.2, 0.3, 0)), feet()),                              # slam impact
]

# animation key -> pose function of time
CLIPS = {**{name: partial(gaits.pose_at, name) for name in gaits.CLIPS}, **clips.CLIPS}


def travel(anim: str) -> list[float]:
    """Master metres the body moves forward from each key pose to the next (creature_motion.py): the planned
    limbs of a gait stay where they stand, an authored clip brings its own travel."""
    return gaits.travel(anim) if anim in gaits.CLIPS else clips.TRAVEL[anim]()


def _check_rest(rig: bpy.types.Object) -> None:
    """The pure modules plan with character.json rig_setup "measured"; it has to be this rig's rest."""
    for group in ("limb_rest", "pole_rest"):
        for name, at in CHAR["rig_setup"]["measured"][group].items():
            off = (rig.data.bones[name].head_local - Vector(at)).length
            if off > REST_TOLERANCE:
                raise ValueError(f"{name}: rig_setup.measured.{group} is {off * 1000:.1f} mm off the rig; "
                                 "measure again")


def action_keys(rig: bpy.types.Object) -> tuple[dict[str, dict[int, dict]], dict[str, dict[int, dict]]]:
    """(rig keys, FX keys) per action; arms swung free become control keys, every pose is checked for reach."""
    _check_rest(rig)
    limbs = creature_limbs.limbs(rig)

    faults: list[str] = []

    def solved(anim: str, sampled: list[dict]) -> list[dict]:
        out = []
        for i, pose in enumerate(sampled):
            try:
                out.append(creature_limbs.solve(rig, limbs, pose, f"{anim} pose {i + 1}"))
            except ValueError as fault:      # every fault of the build in one report
                faults.append(str(fault))
        return out

    rig_keys = {ANIMS[RIG_GATE]["action"]: ca.keyed(solved(RIG_GATE, STRESS_POSES), step=STRESS_KEY_GAP)}
    fx_keys = {}
    for anim, pose_at in CLIPS.items():
        spec = ANIMS[anim]
        keys = ca.keyed(solved(anim, ca.sampled(pose_at, spec["frame_durations_ms"])), step=KEY_GAP)
        rig_keys[spec["action"]], fx_keys[spec["action"]] = ca.split_fx(keys)
    if faults:
        raise ValueError(f"{len(faults)} poses cannot be keyed:\n" + "\n".join(faults))
    return rig_keys, fx_keys


def build_all(rig: bpy.types.Object, style: dict | None = None) -> list[str]:
    rig_keys, fx_keys = action_keys(rig)
    fx.build(CHAR, rig.parent)
    return ca.build_all(rig, HERE, rig_keys, style) + creature_fx.build_fx_actions(CHAR, fx_keys)
