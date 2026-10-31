"""Firnhauer Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The stance every clip stands on, the rig gate's stress poses, the pose-style test idle (the base idle's
poses, idles.idle), the keyed clips (idles.py, combat.py, frost.py, endings.py, rest.py, herd.py), their effects (fx_clips.py on the
objects fx.py builds) and every clip in which the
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
import creature_gait  # noqa: E402

poses, idles, combat, frost, endings, rest, herd, fx_clips = ca.local_modules(
    HERE, ["poses", "idles", "combat", "frost", "endings", "rest", "herd", "fx_clips"])
CHAR = json.loads((HERE / "character.json").read_text())
PREFIX = CHAR["prefix"]
ANIMS = CHAR["animations"]
PLANNED = "plan" in CHAR["rig_setup"]
# the gaits are planned on rig_setup.plan: a rig being measured (no plan yet) builds without them
gaits = ca.local_modules(HERE, ["gaits"])[0] if PLANNED else None
GATE_CLIPS = ("stance", "rig_stress")
BASE_IDLE = "idle"   # the pose-style test idle as approved (user 2026-10-27): the same poses, exported
style_idle = idles.idle   # the pose-style test clip (never exported) keys the base idle's poses
KEYED = {BASE_IDLE: idles.idle, **idles.CLIPS, **combat.CLIPS,   # keyed clip -> its poses
         **frost.CLIPS, **endings.CLIPS, **rest.CLIPS, **herd.CLIPS}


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
    for name in fx_clips.ONLY_FX:   # a lasting mark shows its effect alone: the figure stands (and is hidden)
        if name in ANIMS:
            keys[ANIMS[name]["action"]] = ca.keyed(fixed([body.p()] * len(ANIMS[name]["frame_durations_ms"])))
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


def fx_keys(scale: float = 1.0, char: dict | None = None) -> dict[str, dict[int, dict]]:
    """Clip action -> {timeline frame: {FX object: channels}}: the effects of every clip character.json gives an
    "fx" list (fx_clips.py) on its key frames; a clip that walks on keeps its thrown pieces where they flew."""
    char = char or CHAR
    if "plan" not in char["rig_setup"]:
        return {}
    profile = json.loads((HERE.parents[1] / "profiles" / f"{char['profile']}.json").read_text())
    per_game_m = 1.0 / creature_gait.game_per_master(char, profile)
    out = {}
    for clip in fx_clips.CLIPS:
        spec = char["animations"].get(clip)
        if not spec or not spec.get("fx"):
            continue
        walked = [0.0]
        for forward, _ in (travel(clip) if spec.get("travel") else []):
            walked.append(walked[-1] + forward)
        out[spec["action"]] = ca.keyed(fx_clips.poses(char, clip, scale, per_game_m, walked))
    return out


def build_all(rig, style: dict | None = None) -> list[str]:
    if not (PLANNED and any(spec.get("fx") for spec in ANIMS.values())):
        return ca.build_all(rig, HERE, action_keys(style), None)
    import creature_fx   # Blender only: the effect objects first, then every action (sylvaroth/actions.py's order)
    fx, = ca.local_modules(HERE, ["fx"])
    fx.build(CHAR, rig.parent)
    return ca.build_all(rig, HERE, action_keys(style), None) + creature_fx.build_fx_actions(CHAR, fx_keys())
