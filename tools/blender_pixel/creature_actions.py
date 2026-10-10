"""Shared Blender Action building for the creature_master creatures (runs inside Blender).

A creature's actions.py only holds its key poses (ACTION_KEYS: action name -> {timeline frame: pose}); this
module keys them. Binding style (user 2026-09-25/26): every exported frame is its own key pose, keys are
CONSTANT (stepped, checked per fcurve) and at least 2 timeline frames apart at 24 fps; durations on the
10 fps grid live in character.json "animations". Exaggeration comes from the per-animation "pose_style"
(body = angles and body offsets, squash = scale deviation, stride = offsets of the IK targets, found on the rig's
IK constraints whatever their names), applied by stylize.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z) m, "scale": (x, y, z)}}; a pose with the
key "_fixed" is keyed without stylization. A creature with character.json rig_setup.ground_guards gets every
pose fitted to the ground as it is keyed (see guarded), but for poses with the key "_off_ground".
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy
from mathutils import Vector

from clip_motion import FX_KEY
from creature_gait import KEY_GAP
from creature_reach import OFF_GROUND

CHANNELS = ("location", "rotation_euler", "scale")
DEFAULT_STYLE = {"body": 1.0, "squash": 1.0, "stride": 1.0}
SCALE_LIMITS = (0.1, 2.2)
MIN_KEY_GAP = KEY_GAP
GUARD_STEPS = 14    # halvings of a ground guard's search (its `max_deg` / 2^14: far below a pixel)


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


def split_fx(keys: dict[int, dict]) -> tuple[dict[int, dict], dict[int, dict]]:
    """{frame: pose} -> (rig poses, FX object poses)."""
    rig = {f: {b: ch for b, ch in p.items() if b != FX_KEY} for f, p in keys.items()}
    return rig, {f: p.get(FX_KEY, {}) for f, p in keys.items()}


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


def _pose_all(rig: bpy.types.Object, pose: dict, bones: list[str]) -> None:
    for name in bones:
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        set_channels(pb, pose.get(name, {}))


def _key_all(rig, frame: int, pose: dict, bones: list[str]) -> None:
    _pose_all(rig, pose, bones)
    for name in bones:
        for c in CHANNELS:
            rig.pose.bones[name].keyframe_insert(c, frame=frame)


def _guard_clearance(rig: bpy.types.Object, points: list[tuple]) -> float:
    """How far the lowest guarded point is above its floor (negative: below it)."""
    bpy.context.view_layer.update()
    return min((rig.pose.bones[bone].matrix @ rest).z - floor for bone, rest, floor in points)


def guarded(rig: bpy.types.Object, pose: dict, bones: list[str], guards: list[dict], what: str) -> dict:
    """The pose with its ground guards applied (character.json rig_setup.ground_guards). A part that hangs out
    in front of or behind the body (a beetle's mandibles) dips below the ground as soon as the body leans, and
    a sprite has no ground to hide it. Each guard turns its `bones` about `axis` (0, 1, 2 = local x, y, z;
    `sign` 1 or -1 = the way that lifts) by the least angle that keeps its `points` (each riding on its bone,
    `at` in the rig's rest space) `floor` m above the ground (a point may name its own `floor`), up to
    `max_deg`; a pose it cannot lift that far is an error. The guards work in their listed order (a head before
    the jaws that hang on it). Call it with no action on the rig: the pose is set on the bones and measured."""
    _pose_all(rig, pose, bones)
    out = dict(pose)
    for guard in guards:
        points = [(p["bone"], rig.pose.bones[p["bone"]].bone.matrix_local.inverted() @ Vector(p["at"]),
                   p.get("floor", guard["floor"])) for p in guard["points"]]
        if _guard_clearance(rig, points) >= 0.0:
            continue
        axis, sign = guard["axis"], guard["sign"]
        base = {name: rig.pose.bones[name].rotation_euler[axis] for name in guard["bones"]}

        def lifted(deg: float) -> float:
            for name, angle in base.items():
                rig.pose.bones[name].rotation_euler[axis] = angle + sign * math.radians(deg)
            return _guard_clearance(rig, points)

        low, high = 0.0, float(guard["max_deg"])
        if lifted(high) < 0.0:
            raise ValueError(f"{what}: the ground guard of {guard['bones']} cannot lift its points above "
                             f"their floor within {high:g} degrees")
        for _ in range(GUARD_STEPS):
            mid = (low + high) / 2
            low, high = (mid, high) if lifted(mid) < 0.0 else (low, mid)
        lifted(high)
        for name in guard["bones"]:
            channels = dict(out.get(name, {}))
            rot = list(channels.get("rot", (0.0, 0.0, 0.0)))
            rot[axis] = round(rot[axis] + sign * high, 3)
            out[name] = {**channels, "rot": tuple(rot)}
    return out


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


def build_action(rig, name: str, keys: dict[int, dict], spec: dict, style: dict | None = None,
                 guards: list[dict] | None = None) -> bpy.types.Action:
    style = {**DEFAULT_STYLE, **(style or {})}
    ik_targets = frozenset(c.subtarget for pb in rig.pose.bones for c in pb.constraints if c.type == "IK")
    off_ground = {f for f, p in keys.items() if OFF_GROUND in p}
    keys = {f: stylize({b: ch for b, ch in p.items() if b != OFF_GROUND}, style, ik_targets) for f, p in keys.items()}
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
    if guards:
        keys = {f: keys[f] if f in off_ground else guarded(rig, keys[f], bones, guards, f"{name} frame {f}")
                for f in frames}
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
    guards = char.get("rig_setup", {}).get("ground_guards")
    return [build_action(rig, spec["action"], action_keys[spec["action"]], spec,
                         style if style is not None else spec.get("pose_style"), guards).name
            for spec in char["animations"].values()]
