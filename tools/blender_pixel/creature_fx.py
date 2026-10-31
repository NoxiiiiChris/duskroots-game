"""Environment attacks with self-modelled effects for Blender-pipeline creatures (runs inside Blender), keyed
stepped and rendered as their own layer. User decisions 2026-09-30: combat effects are modelled in Blender
from triangles (fx_meshes.py; no polygon limit since 2026-10-02, built efficiently), rigged where
the motion needs it, animated with the clip and exported as a separate FX sprite layer (own canvas, glow and
element tint in the game). Mandatory for every Ancient; for the player, mobs and animals the workflow asks.

- Models: a creature's fx.py builds FxModel geometry with fx_meshes.py and adds it here as named FX objects in
  the "<prefix>_FX" collection, parented to the direction root. A model with bones becomes an armature (the
  animated object, "<prefix>_FX_<name>") driving its mesh ("..._mesh"); each bone owns the vertices of its
  geometry part, bones sharing a part split it by inverse distance (a chain).
- Materials (fx_materials.py): the creature's own parts toon-lit on flat colours or in the exact energy band;
  what is torn out of the ground wears the ground's texture (live_parts: ground that stays in place samples
  where it is).
- Keys: a clip's pose may carry "_fx" {object: {"loc", "rot" (deg), "scale", "bones": {bone: channels}}};
  every FX object the clip names in character.json "fx" gets an action "<clip action>__<object>" with
  CONSTANT keys on the clip's key frames, scale 0 where a pose leaves it out.
- Render (blender_render_rig.render_character): the character pass hides every FX mesh; the FX pass shows
  the clip's objects on a canvas character.json "fx_canvas_scale" times the frame (same texel density, the
  character frame centred in it) with the body meshes ("<prefix>_GEO") and any extras as holdout, so the
  figure still covers what lies behind it. A clip with "ground_mask" also holds out everything below the ground.
"""
from __future__ import annotations

from contextlib import contextmanager
from dataclasses import dataclass, field

import bmesh
import bpy
import numpy as np
from mathutils import Vector

from blender_render_rig import aim_camera
from creature_actions import CHANNELS, MIN_KEY_GAP, finish_action, set_channels
from creature_rig import roll_bone
from fx_materials import GROUND_TOP_UP, LIVE_ATTR, REST_ATTR, TOP_ATTR
from fx_meshes import Geo
from master_common import assign_weights, ensure_collection, inverse_distance_weights

FX_SUFFIX = "_FX"
MESH_SUFFIX = "_mesh"
ACTION_SEPARATOR = "__"
GROUND_MASK = "GROUND_MASK"
GROUND_MASK_SIZE = 60.0        # m, larger than any canvas
GROUND_MASK_DEPTH = 0.004      # just below the soles, so planted feet never flicker
HIDDEN_SCALE = (0.0, 0.0, 0.0)
FX_IDW_POWER = 4.0             # weight falloff between the bones of one chain


@dataclass
class FxModel:
    """Triangle geometry, its materials, optional bones (name, head, tail, parent or None, geometry part or
    None for a pure control bone) and the parts whose ground texture follows their current position."""
    geo: Geo
    materials: list
    bones: list = field(default_factory=list)
    live_parts: frozenset = frozenset()


# ---------------------------------------------------------------- objects
def to_mesh(name: str, geo: Geo, materials: list, live_parts: frozenset = frozenset()) -> bpy.types.Mesh:
    """A Blender mesh of the triangles with their materials and shading, normals made consistent, and the
    ground attributes (rest position, top flag, live flag)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata(geo.verts, [], geo.tris)
    for m in materials:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", geo.mats)
    me.polygons.foreach_set("use_smooth", geo.smooth)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()
    rest = me.attributes.new(REST_ATTR, "FLOAT_VECTOR", "POINT")
    rest.data.foreach_set("vector", [c for v in me.vertices for c in v.co])
    top = me.attributes.new(TOP_ATTR, "FLOAT", "FACE")
    top.data.foreach_set("value", [1.0 if p.normal.z > GROUND_TOP_UP else 0.0 for p in me.polygons])
    live = me.attributes.new(LIVE_ATTR, "FLOAT", "FACE")
    live.data.foreach_set("value", [1.0 if geo.parts[p.vertices[0]] in live_parts else 0.0 for p in me.polygons])
    return me


def fx_collection(char: dict) -> bpy.types.Collection:
    return ensure_collection(char["prefix"] + FX_SUFFIX, bpy.data.collections[char["prefix"]])


def _rig(char: dict, name: str, model: FxModel, root) -> bpy.types.Object:
    arm = bpy.data.armatures.new(f"{char['prefix']}{FX_SUFFIX}_{name}_rig")
    obj = bpy.data.objects.new(f"{char['prefix']}{FX_SUFFIX}_{name}", arm)
    fx_collection(char).objects.link(obj)
    obj.parent = root
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    for bone, head, tail, parent, _ in model.bones:
        b = eb.new(bone)
        b.head, b.tail = Vector(head), Vector(tail)
        if parent:
            b.parent = eb[parent]
            b.use_connect = False
        roll_bone(b)
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in obj.pose.bones:
        pb.rotation_mode = "XYZ"
    return obj


def _weights(name: str, model: FxModel) -> dict[str, np.ndarray]:
    """Each bone owns its geometry part; bones sharing a part split it by inverse distance (a chain)."""
    co = np.array(model.geo.verts)
    parts = np.array(model.geo.parts)
    by_part: dict[int, dict] = {}
    for bone, head, tail, _, part in model.bones:
        if part is not None:
            by_part.setdefault(part, {})[bone] = (head, tail)
    orphan = sorted(set(parts.tolist()) - set(by_part))
    if orphan:
        raise ValueError(f"FX {name}: geometry parts {orphan} have no bone")
    out = {}
    for part, segments in by_part.items():
        mask = parts == part
        shares = inverse_distance_weights(co, segments, FX_IDW_POWER) if len(segments) > 1 else {
            next(iter(segments)): np.ones(len(co))}
        for bone, w in shares.items():
            out[bone] = np.where(mask, w, 0.0)
    return out


def add_object(char: dict, name: str, model: FxModel, root) -> bpy.types.Object:
    """An FX object <prefix>_FX_<name> (a mesh, or an armature driving <prefix>_FX_<name>_mesh), parented
    to the direction root, hidden until a clip shows it."""
    mesh = to_mesh(f"{char['prefix']}{FX_SUFFIX}_{name}", model.geo, model.materials, model.live_parts)
    if model.bones:
        obj = _rig(char, name, model, root)
        body = bpy.data.objects.new(f"{char['prefix']}{FX_SUFFIX}_{name}{MESH_SUFFIX}", mesh)
        fx_collection(char).objects.link(body)
        assign_weights(body, obj, _weights(name, model))
    else:
        obj = bpy.data.objects.new(f"{char['prefix']}{FX_SUFFIX}_{name}", mesh)
        fx_collection(char).objects.link(obj)
        obj.parent = root
    obj.rotation_mode = "XYZ"
    obj.scale = HIDDEN_SCALE
    for m in _meshes(obj):
        m.hide_render = True
    return obj


def add_ground_mask(char: dict) -> bpy.types.Object:
    """A large holdout plane just below the ground: hides whatever of the body or the FX is under the soil."""
    geo = Geo()
    h = GROUND_MASK_SIZE / 2
    geo.quad(*(geo.vert(v) for v in ((-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0))))
    obj = bpy.data.objects.new(f"{char['prefix']}{FX_SUFFIX}_{GROUND_MASK}", to_mesh(GROUND_MASK, geo, []))
    fx_collection(char).objects.link(obj)
    obj.location.z = -GROUND_MASK_DEPTH
    obj.is_holdout = True
    obj.hide_render = True
    return obj


def _meshes(obj) -> list:
    """The rendered meshes of an FX object (itself, or the meshes its rig drives)."""
    return [obj] if obj.type == "MESH" else [c for c in obj.children if c.type == "MESH"]


def fx_objects(char: dict) -> dict[str, bpy.types.Object]:
    """Short name -> animated FX object (the ground mask and rigged meshes excluded)."""
    pre = f"{char['prefix']}{FX_SUFFIX}_"
    col = bpy.data.collections.get(char["prefix"] + FX_SUFFIX)
    return {o.name[len(pre):]: o for o in (col.objects if col else [])
            if o.parent is not None and o.parent.name == char["direction_root"]}


def check_budget(char: dict, groups: dict[str, list[FxModel]]) -> dict[str, int]:
    """Triangles per effect group. Effects have no polygon limit (user 2026-10-02: none, but work efficiently);
    a character that keeps a budget in character.json "fx_triangles" "per_group" [min, max] (Sylvaroth's
    approved 5-10k) is still checked against it."""
    counts = {g: sum(m.geo.triangles for m in models) for g, models in groups.items()}
    if "fx_triangles" not in char:
        return counts
    lo, hi = char["fx_triangles"]["per_group"]
    missed = {g: n for g, n in counts.items() if not lo <= n <= hi}
    if missed:
        raise ValueError(f"FX triangle budget {lo}-{hi} per effect group missed: {missed}")
    return counts


# ---------------------------------------------------------------- keys
def _set(obj, ch: dict | None) -> None:
    """An FX object from its pose entry (None = hidden: scale 0, bones at rest)."""
    bones = (ch or {}).get("bones", {})
    if obj.type != "ARMATURE" and bones:
        raise ValueError(f"{obj.name}: bone keys on an unrigged FX object")
    if ch is None:
        set_channels(obj, {"scale": HIDDEN_SCALE})
    else:
        s = ch.get("scale", 1.0)
        set_channels(obj, {**ch, "scale": (s, s, s) if isinstance(s, (int, float)) else s})
    if obj.type == "ARMATURE":
        unknown = sorted(set(bones) - set(obj.pose.bones.keys()))
        if unknown:
            raise ValueError(f"{obj.name}: unknown FX bones {unknown}")
        for pb in obj.pose.bones:
            set_channels(pb, bones.get(pb.name, {}))


def _key(obj, frame: int) -> None:
    for c in CHANNELS:
        obj.keyframe_insert(c, frame=frame)
    if obj.type == "ARMATURE":
        for pb in obj.pose.bones:
            for c in CHANNELS:
                pb.keyframe_insert(c, frame=frame)


def action_name(clip_action: str, obj_name: str) -> str:
    return f"{clip_action}{ACTION_SEPARATOR}{obj_name}"


def build_fx_actions(char: dict, fx_keys: dict[str, dict[int, dict]]) -> list[str]:
    """fx_keys: clip action -> {timeline frame: {object: channels}} (the clips' "_fx" parts). Every object named
    in the clip's character.json "fx" list gets its own stepped action; unknown names fail."""
    objs = fx_objects(char)
    made = []
    for spec in char["animations"].values():
        names = spec.get("fx", [])
        missing = sorted(set(names) - set(objs))
        if missing:
            raise ValueError(f"{spec['action']}: unknown FX objects {missing}")
        keys = fx_keys.get(spec["action"], {})
        used = {n for pose in keys.values() for n in pose}
        stray = sorted(used - set(names))
        if stray:
            raise ValueError(f"{spec['action']}: FX {stray} keyed but not listed in character.json \"fx\"")
        frames = sorted(keys)
        if any(b - a < MIN_KEY_GAP for a, b in zip(frames, frames[1:])):
            raise ValueError(f"{spec['action']}: FX keys must be at least {MIN_KEY_GAP} frames apart")
        for name in names:
            obj = objs[name]
            act_name = action_name(spec["action"], name)
            old = bpy.data.actions.get(act_name)
            if old:
                bpy.data.actions.remove(old)
            obj.animation_data_create()
            obj.animation_data.action = None
            ends = [(f, keys[f].get(name)) for f in frames]
            if spec.get("loop") and frames:
                ends.append((spec["frame_end"] + 1, keys[frames[0]].get(name)))
            for f, ch in ends:
                _set(obj, ch)
                _key(obj, f)
            finish_action(obj.animation_data.action, act_name, spec)
            obj.animation_data.action = None
            _set(obj, None)
            made.append(act_name)
    return made


# ---------------------------------------------------------------- render passes
def attach(char: dict, spec: dict) -> list[bpy.types.Object]:
    """Assign the clip's FX actions; returns the clip's FX objects (all hidden until the FX pass)."""
    objs = fx_objects(char)
    used = []
    for name in spec.get("fx", []):
        obj = objs[name]
        act = bpy.data.actions[action_name(spec["action"], name)]
        obj.animation_data_create()
        obj.animation_data.action = act
        if hasattr(obj.animation_data, "action_slot") and act.slots:
            obj.animation_data.action_slot = act.slots[0]
        used.append(obj)
    for obj in objs.values():
        for m in _meshes(obj):
            m.hide_render = True
    mask = bpy.data.objects.get(f"{char['prefix']}{FX_SUFFIX}_{GROUND_MASK}")
    if mask:
        mask.hide_render = not spec.get("ground_mask", False)
    return used


def detach(char: dict) -> None:
    for obj in fx_objects(char).values():
        if obj.animation_data:
            obj.animation_data.action = None
        _set(obj, None)
        for m in _meshes(obj):
            m.hide_render = True
    mask = bpy.data.objects.get(f"{char['prefix']}{FX_SUFFIX}_{GROUND_MASK}")
    if mask:
        mask.hide_render = True


@contextmanager
def fx_pass(scene, char: dict, used: list, profile: dict, extras: list = (), alone: bool = False):
    """Only the FX objects on the enlarged FX canvas, the body meshes and extras held out; restores the
    character pass after. alone: a clip that shows its effect without the figure ("only_fx": a mark the game
    lays on the ground by itself) hides the body meshes instead, so the figure standing at the origin covers
    nothing of it."""
    body = [o for o in bpy.data.collections[f"{char['prefix']}_GEO"].all_objects if o.type == "MESH"]
    held = ([] if alone else body) + list(extras)
    hidden = [o for o in body if alone and not o.hide_render]
    shown = [m for obj in used for m in _meshes(obj)]
    k = char.get("fx_canvas_scale", 1)
    r = scene.render
    saved = (r.resolution_x, r.resolution_y)
    for o in held:
        o.is_holdout = True
    for o in hidden:
        o.hide_render = True
    for m in shown:
        m.hide_render = False
    r.resolution_x, r.resolution_y = saved[0] * k, saved[1] * k
    aim_camera(scene.camera.data, profile, k)
    try:
        yield
    finally:
        for o in held:
            o.is_holdout = False
        for o in hidden:
            o.hide_render = False
        for m in shown:
            m.hide_render = True
        r.resolution_x, r.resolution_y = saved
        aim_camera(scene.camera.data, profile, 1)


def fx_canvas_offset(profile: dict, k: int) -> tuple[int, int]:
    """Top-left of the character frame inside the FX canvas (logical px): the frame sits centred."""
    return ((k - 1) * profile["output_width"] // 2, (k - 1) * profile["output_height"] // 2)
