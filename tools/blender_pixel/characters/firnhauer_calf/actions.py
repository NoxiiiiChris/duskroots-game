"""Firnhauer calf Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The calf has the adult's bone scheme on guide points of its own (characters/firnhauer/rig_scheme.py) and keys
the adult's poses (characters/firnhauer/poses.py) on its rig, their distances scaled by gaits.CALF_SCALE (user
2026-10-25: the adult's pose and gait modules at scale 0.42): the stance, the rig gate's stress poses, the
keyed clips (the adult's it takes over and its own, calf_clips.py), the snow shower's snow (the adult's
fx.py and fx_clips.py at its size) and every clip in which it moves, planned in
gaits.py (the adult's gait parts at the calf's paces). Every clip is keyed as it is ("_fixed"; the pose style is
the pose parts' amplitude, see characters/firnhauer/actions.py).

A rig without rig_setup.plan (the first build, before plan_measure.py has measured it, or rig_scheme.py
switching to the other rig) keys every clip on the rig's rest pose and loads no gaits:
the plan is what the stance and the gaits are made from.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402
import creature_gait  # noqa: E402

poses, idles, endings, rest, herd, fx_clips = ca.local_modules(
    HERE.parent / "firnhauer", ["poses", "idles", "endings", "rest", "herd", "fx_clips"])
calf_clips, = ca.local_modules(HERE, ["calf_clips"])
CHAR = json.loads((HERE / "character.json").read_text())
ANIMS = CHAR["animations"]
PLANNED = "plan" in CHAR["rig_setup"]
GATE_CLIPS = ("stance", "rig_stress")
# the gaits are planned on rig_setup.plan: a rig being measured (no plan yet) builds without them
gaits = ca.local_modules(HERE, ["gaits"])[0] if PLANNED else None
ADULT_CLIPS = {"idle": idles.idle, **idles.CLIPS, **endings.CLIPS, **rest.CLIPS, **herd.CLIPS}
# keyed clip -> its poses: the adult's it takes over, then its own (an own clip replaces the adult's of its name)
KEYED = {**{name: ADULT_CLIPS[name] for name in calf_clips.TAKEN}, **calf_clips.CLIPS}


def action_keys(style: dict | None = None) -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}; `style` (a variant master) sets every clip's pose-style level."""
    if not PLANNED:
        return {spec["action"]: ca.keyed([{}] * len(spec["sample_frames"])) for spec in ANIMS.values()}
    fixed = lambda poses_: [{**pose, "_fixed": True} for pose in poses_]  # noqa: E731
    keys = {ANIMS["rig_stress"]["action"]: ca.keyed(fixed(poses.stress_poses(poses.Body(CHAR, gaits.CALF_SCALE))))}
    for name, clip_poses in KEYED.items():
        if name in ANIMS:
            level = float((style or ANIMS[name].get("pose_style") or {}).get("body", 1.0))
            made = clip_poses(poses.Body(CHAR, gaits.CALF_SCALE, amp=level))
            if len(made) != len(ANIMS[name]["frame_durations_ms"]):
                raise ValueError(f"{name}: {len(made)} poses, character.json times "
                                 f"{len(ANIMS[name]['frame_durations_ms'])} (run calf_clips.py)")
            keys[ANIMS[name]["action"]] = ca.keyed(fixed(made))
    amp = float((style or {}).get("body", gaits.STYLE))
    plan = gaits.KIT if amp == gaits.STYLE else gaits.kit_for(amp)
    for name, clip in gaits.KIT.clips.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py firnhauer_calf")
        # a comparison variant's searches may find other lengths for a curve or a change: such a clip keeps
        # the chosen level's plan
        source = plan if plan.clips.get(name) and plan.clips[name].poses == clip.poses else gaits.KIT
        keys[ANIMS[name]["action"]] = ca.keyed(fixed([source.pose_at(name, t) for t in source.clips[name].starts()]))
    return keys


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames whose feet the legs must reach (checked after the build: creature_rig.ik_misses)."""
    if not PLANNED:
        return {}
    clips = [*GATE_CLIPS, *(name for name, clip in gaits.CLIPS.items() if clip.motion)]
    clips += [name for name in KEYED if name in ANIMS]
    return {ANIMS[clip]["action"]: ANIMS[clip]["sample_frames"] for clip in clips}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    feet stay where they stand (creature_motion.py -> library.json travel_m)."""
    return gaits.travel(anim)


def fx_keys() -> dict[str, dict[int, dict]]:
    """Clip action -> {timeline frame: {FX object: channels}}: the snow shower's snow at the calf's size
    (user 2026-10-29), on the clip's key frames (fx_clips.py)."""
    if not PLANNED:
        return {}
    profile = json.loads((HERE.parents[1] / "profiles" / f"{CHAR['profile']}.json").read_text())
    per_game_m = 1.0 / creature_gait.game_per_master(CHAR, profile)
    return {ANIMS[clip]["action"]: ca.keyed(fx_clips.poses(CHAR, clip, gaits.CALF_SCALE, per_game_m))
            for clip in fx_clips.CALF_CLIPS if ANIMS.get(clip, {}).get("fx")}


def build_all(rig, style: dict | None = None) -> list[str]:
    if not (PLANNED and any(spec.get("fx") for spec in ANIMS.values())):
        return ca.build_all(rig, HERE, action_keys(style), None)
    import creature_fx   # Blender only: the adult's effect objects at the calf's size, then every action
    fx, = ca.local_modules(HERE.parent / "firnhauer", ["fx"])
    fx.build(CHAR, rig.parent, gaits.CALF_SCALE, fx_clips.CALF_CLIPS)
    return ca.build_all(rig, HERE, action_keys(style), None) + creature_fx.build_fx_actions(CHAR, fx_keys())
