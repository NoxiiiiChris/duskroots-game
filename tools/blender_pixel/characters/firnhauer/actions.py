"""Firnhauer Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The stance every clip stands on, the rig gate's stress poses, the pose-style test idle (keyed pose by pose,
below; the base idle keys the same poses), the other keyed clips (idles.py, combat.py, frost.py, endings.py, rest.py, herd.py) and every clip in which the
mammoth moves: the gaits with their starts, stops, curves and changes and
the turns on the spot, planned in gaits.py as functions of time and sampled at the 100 ms beat (locomotion
quality rule, user 2026-10-01/02). Pose parts, bone axes, the stance and the gate's poses: poses.py (the calf
keys the same poses on its own rig, characters/firnhauer_calf/actions.py).

Pose style: the shared creature_actions.stylize scales absolute channel values, which would move this rig's
stance (the COG's drop, the squared feet). Every clip is therefore keyed as it is ("_fixed") and its
pose-style level (character.json "pose_style" "body", or the --style of a variant master) is the pose
parts' amplitude (poses.Body.amp): it scales the offsets from the stance and never the feet, so a planned
gait keeps its pace and its planted feet.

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

poses, idles, combat, frost, endings, rest, herd = ca.local_modules(
    HERE, ["poses", "idles", "combat", "frost", "endings", "rest", "herd"])
CHAR = json.loads((HERE / "character.json").read_text())
PREFIX = CHAR["prefix"]
ANIMS = CHAR["animations"]
PLANNED = "plan" in CHAR["rig_setup"]
# the gaits are planned on rig_setup.plan: a rig being measured (no plan yet) builds without them
gaits = ca.local_modules(HERE, ["gaits"])[0] if PLANNED else None
GATE_CLIPS = ("stance", "rig_stress")
BASE_IDLE = "idle"   # the pose-style test idle as approved (user 2026-10-27): the same poses, exported
KEYED = {BASE_IDLE: lambda body: style_idle(body), **idles.CLIPS, **combat.CLIPS,   # keyed clip -> its poses
         **frost.CLIPS, **endings.CLIPS, **rest.CLIPS, **herd.CLIPS}


def style_idle(body) -> list[dict]:
    """The pose-style test idle (rig gate decision: walk and idle in neutral, deutlich and stark): breathing,
    a weight shift from side to side, the trunk swinging and curling, the ears flapping, the tail swishing.
    Never exported (no game block)."""
    p = body.p
    return [
        p(),
        p(drop=0.01, withers=(1, 0, 0), head=(1, 0, 0), trunk=(3, 4), ears=(0, 4), tail=(2, 6)),
        p(drop=0.02, roll=0.8, withers=(2, 0, 0), head=(2, 0, 2), trunk=(6, 8), ear_l=(0, 10), ear_r=(0, 4),
          tail=(3, 10), tail_wave=4),
        p(drop=0.015, roll=1.0, head=(1, 0, 3), trunk=(5, 4), scoop=6, ear_l=(-2, 14), ear_r=(0, 6), tail=(2, 4),
          tail_wave=6),
        p(drop=0.005, roll=0.5, head=(0, 0, 1), trunk=(2, -2), ears=(0, 6), tail=(1, -4)),
        p(roll=-0.6, head=(-1, 0, -2), trunk=(3, -8), ear_l=(0, 4), ear_r=(-2, 12), tail=(2, -10), tail_wave=-4),
        p(drop=0.01, roll=-0.8, head=(-2, 0, -3), trunk=(6, -6), scoop=-8, ears=(0, 8), tail=(3, -6)),
        p(drop=0.01, head=(0, 0, -1), trunk=(4, -2), ears=(0, 4), tail=(2, 0)),
    ]


def _amp(style: dict | None, spec: dict, default: float = 1.0) -> float:
    """A clip's pose-style level: the variant master's --style, else the clip's own pose_style, else `default`."""
    return float((style if style is not None else spec.get("pose_style") or {}).get("body", default))


def action_keys(style: dict | None = None) -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}; `style` overrides every clip's own pose-style level."""
    if not PLANNED:
        return {spec["action"]: ca.keyed([{}] * len(spec["sample_frames"])) for spec in ANIMS.values()}
    fixed = lambda poses_: [{**pose, "_fixed": True} for pose in poses_]  # noqa: E731
    body = poses.Body(CHAR)
    keys = {ANIMS["rig_stress"]["action"]: ca.keyed(fixed(poses.stress_poses(body)))}
    if "style_idle" in ANIMS:
        keys[ANIMS["style_idle"]["action"]] = ca.keyed(fixed(style_idle(
            poses.Body(CHAR, amp=_amp(style, ANIMS["style_idle"])))))
    for name, clip_poses in KEYED.items():
        if name in ANIMS:
            made = clip_poses(poses.Body(CHAR, amp=_amp(style, ANIMS[name])))
            if len(made) != len(ANIMS[name]["frame_durations_ms"]):
                raise ValueError(f"{name}: {len(made)} poses, character.json times "
                                 f"{len(ANIMS[name]['frame_durations_ms'])}")
            keys[ANIMS[name]["action"]] = ca.keyed(fixed(made))
    amp = _amp(style, {}, gaits.STYLE)
    plan = gaits.KIT if amp == gaits.STYLE else gaits.kit_for(amp)
    for name, clip in gaits.KIT.clips.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py firnhauer")
        # a comparison variant's searches may find other lengths for a curve or a change: such a clip keeps
        # the chosen level's plan (only the loops are compared on the pose-style sheet)
        source = plan if plan.clips.get(name) and plan.clips[name].poses == clip.poses else gaits.KIT
        keys[ANIMS[name]["action"]] = ca.keyed(fixed([source.pose_at(name, t) for t in source.clips[name].starts()]))
    return keys


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames whose feet the legs must reach (checked after the build: creature_rig.ik_misses)."""
    if not PLANNED:
        return {}
    clips = [*GATE_CLIPS, *(name for name, clip in gaits.CLIPS.items() if clip.motion)]
    clips += [name for name in ("style_idle", *KEYED) if name in ANIMS]
    return {ANIMS[clip]["action"]: ANIMS[clip]["sample_frames"] for clip in clips}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    feet stay where they stand (creature_motion.py -> library.json travel_m)."""
    return gaits.travel(anim)


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(style), None)
