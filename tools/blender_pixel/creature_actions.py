"""Shared Blender Action building for the creature_master creatures (runs inside Blender).

A creature's actions.py only holds its key poses (ACTION_KEYS: action name -> {timeline frame: pose}); this
module keys them. Binding style (user 2026-09-25/26): every exported frame is its own key pose, keys are
CONSTANT (stepped, checked per fcurve) and at least 2 timeline frames apart at 24 fps; durations on the
10 fps grid live in character.json "animations". Exaggeration comes from the per-animation "pose_style"
(body = angles and body offsets, squash = scale deviation, stride = offsets of the IK targets, found on the rig's
IK constraints whatever their names), applied by stylize.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z) m, "scale": (x, y, z)}}; a pose with the
key "_fixed" is keyed without stylization.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy

from master_common import smoothstep

CHANNELS = ("location", "rotation_euler", "scale")
DEFAULT_STYLE = {"body": 1.0, "squash": 1.0, "stride": 1.0}
SCALE_LIMITS = (0.1, 2.2)
MIN_KEY_GAP = 2


def squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of a bone's length axis (local Y)."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def keyed(poses: list[dict], step: int = 2, start: int = 1) -> dict[int, dict]:
    """Poses on the timeline, `step` frames apart from `start`."""
    return {start + step * i: pose for i, pose in enumerate(poses)}


def sampled(pose_at, durations_ms: list[int]) -> list[dict]:
    """Procedural motion stepped into key poses: pose_at(seconds) is sampled at the start time of every key
    pose (character.json "frame_durations_ms"); a loop's pose_at repeats with the clip length."""
    starts, t = [], 0
    for d in durations_ms:
        starts.append(t / 1000.0)
        t += d
    return [pose_at(s) for s in starts]


FX_KEY = "_fx"  # a pose's effect-object part (creature_fx.py), keyed on the FX objects, not the rig


def split_fx(keys: dict[int, dict]) -> tuple[dict[int, dict], dict[int, dict]]:
    """{frame: pose} -> (rig poses, FX object poses)."""
    rig = {f: {b: ch for b, ch in p.items() if b != FX_KEY} for f, p in keys.items()}
    return rig, {f: p.get(FX_KEY, {}) for f, p in keys.items()}


def wave(t: float, period: float, lag: float = 0.0) -> float:
    """sin over `period` seconds, delayed by `lag` periods (follow-through down a chain)."""
    return math.sin(2.0 * math.pi * (t / period - lag))


def envelope(t: float, keys: list[tuple[float, float]]) -> float:
    """Eased (smoothstep) curve through [(seconds, value), ...]; held before the first and after the last key."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * float(smoothstep(t0, t1, t))
    return keys[-1][1]


def ring(t: float, t0: float, amp: float, freq: float, decay: float) -> float:
    """Damped spring answer to an impulse at t0 (overshoot of dangling parts after an impact)."""
    if t < t0:
        return 0.0
    dt = t - t0
    return amp * math.exp(-decay * dt) * math.sin(2.0 * math.pi * freq * dt)


def stylize(pose: dict, style: dict, stride_bones: frozenset[str] = frozenset()) -> dict:
    """Exaggerates a pose (stride_bones = the IK targets, scaled by "stride"); "_add" {bone: {"loc": ...}} is
    added afterwards unscaled (e.g. a flight lift that the game compensates exactly)."""
    add = pose.get("_add", {})
    pose = {b: ch for b, ch in pose.items() if b != "_add"}
    out = _stylize(pose, style, stride_bones)
    for bone, ch in add.items():
        base = out.setdefault(bone, {})
        base["loc"] = tuple(a + b for a, b in zip(base.get("loc", (0, 0, 0)), ch["loc"]))
    return out


def _stylize(pose: dict, style: dict, stride_bones: frozenset[str]) -> dict:
    if "_fixed" in pose:
        return {b: ch for b, ch in pose.items() if b != "_fixed"}
    out = {}
    for bone, ch in pose.items():
        ch = dict(ch)
        k = style["stride"] if bone in stride_bones else style["body"]
        if "rot" in ch:
            ch["rot"] = tuple(a * style["body"] for a in ch["rot"])
        if "loc" in ch:
            ch["loc"] = tuple(v * k for v in ch["loc"])
        if "scale" in ch:
            ch["scale"] = tuple(min(SCALE_LIMITS[1], max(SCALE_LIMITS[0], 1.0 + (v - 1.0) * style["squash"]))
                                for v in ch["scale"])
        out[bone] = ch
    return out


def set_channels(target, ch: dict) -> None:
    """A pose bone (or object) from channels: "loc" m, "rot" degrees (XYZ), "scale"; missing = rest."""
    target.location = ch.get("loc", (0, 0, 0))
    target.rotation_euler = tuple(math.radians(a) for a in ch.get("rot", (0, 0, 0)))
    target.scale = ch.get("scale", (1, 1, 1))


def _key_all(rig, frame: int, pose: dict, bones: list[str]) -> None:
    for name in bones:
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        set_channels(pb, pose.get(name, {}))
        for c in CHANNELS:
            pb.keyframe_insert(c, frame=frame)


def fcurves(action):
    """F-curves of a (Blender 4.4+ layered or legacy) action."""
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves


def finish_action(action, name: str, spec: dict):
    """Name a freshly keyed action, make every key CONSTANT (checked), keep it (fake user) and set the clip's
    frame range."""
    action.name = name
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "CONSTANT"
    bad = [fc.data_path for fc in fcurves(action) if any(kp.interpolation != "CONSTANT" for kp in fc.keyframe_points)]
    if bad:
        raise ValueError(f"{name}: non-CONSTANT keys on {bad[:3]}")
    action.use_fake_user = True
    action.frame_range = (spec["frame_start"], spec["frame_end"])
    action.use_frame_range = True
    return action


def local_modules(here: Path, names: list[str]) -> list:
    """Import a character's own helper modules (e.g. poses, fx) fresh from its folder: a live session or a
    multi-character build may hold another character's module of the same name, or a stale copy."""
    import importlib
    import sys
    if str(here) not in sys.path:
        sys.path.insert(0, str(here))
    mods = []
    for name in names:
        cached = sys.modules.get(name)
        if cached is not None and Path(getattr(cached, "__file__", "") or "").parent != here:
            del sys.modules[name]
        mods.append(importlib.reload(importlib.import_module(name)))
    return mods


def build_action(rig, name: str, keys: dict[int, dict], spec: dict, style: dict | None = None) -> bpy.types.Action:
    style = {**DEFAULT_STYLE, **(style or {})}
    ik_targets = frozenset(c.subtarget for pb in rig.pose.bones for c in pb.constraints if c.type == "IK")
    keys = {f: stylize(p, style, ik_targets) for f, p in keys.items()}
    frames = sorted(keys)
    if any(b - a < MIN_KEY_GAP for a, b in zip(frames, frames[1:])):
        raise ValueError(f"{name}: keys must be at least {MIN_KEY_GAP} frames apart")
    unknown = {b for p in keys.values() for b in p} - {pb.name for pb in rig.pose.bones}
    if unknown:
        raise ValueError(f"{name}: unknown bones {sorted(unknown)}")
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    rig.animation_data_create()
    rig.animation_data.action = None
    # key every bone so a pose never inherits another pose's channels
    bones = sorted(pb.name for pb in rig.pose.bones if pb.parent is not None)  # all but the root bone
    for f in frames:
        _key_all(rig, f, keys[f], bones)
    if spec.get("loop"):
        _key_all(rig, spec["frame_end"] + 1, keys[frames[0]], bones)  # seamless loop
    action = finish_action(rig.animation_data.action, name, spec)
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        set_channels(pb, {})
    return action


def build_all(rig, char_dir: Path, action_keys: dict[str, dict[int, dict]], style: dict | None = None) -> list[str]:
    """Every animation of character.json; `style` overrides each animation's own "pose_style" (comparison
    variants), absent = neutral."""
    char = json.loads((char_dir / "character.json").read_text())
    return [build_action(rig, spec["action"], action_keys[spec["action"]], spec,
                         style if style is not None else spec.get("pose_style")).name
            for spec in char["animations"].values()]
