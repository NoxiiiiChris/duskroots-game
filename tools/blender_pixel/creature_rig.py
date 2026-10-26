"""Own named rig from UniRig guide joints and its weights (runs inside Blender).

build_rig: character.json "rig_setup" bones and leg IK with calibrated poles (fragment mobs, Fadenfuchs).
bind: weights mapped from the GLB's UniRig groups (fragment mobs).
"""
from __future__ import annotations

import bpy
import numpy as np
from mathutils import Vector

from master_common import (WEIGHT_EPS, assign_weights, calibrate_pole, finish_rig, inverse_distance_weights,
                           smoothstep)

CONTROL_BONE_LENGTH = 0.08  # IK and pole control bones (m)
ROOT_BONE_LENGTH = 0.2
DEFAULT_ROOT_BONE = "ROOT"
STEEP_BONE_Z = 0.7         # |direction.z| above this: a limb bone (roll local Z forward)
IDW = "_idw"  # weight_map target: share the weight among rig_setup "idw_bones" by inverse distance


# ---------------------------------------------------------------- rig
def _joint(joints: dict, ref) -> Vector:
    """A rig_setup joint: "Bone_NNN.head" / ".tail" of the UniRig guide, [x, y, z] master metres,
    {"ground": ref} (the point on z = 0 below ref) or {"mix": [ref_a, ref_b, t]}."""
    if isinstance(ref, dict):
        if "ground" in ref:
            v = _joint(joints, ref["ground"])
            return Vector((v.x, v.y, 0.0))
        a, b, t = ref["mix"]
        return _joint(joints, a).lerp(_joint(joints, b), t)
    if isinstance(ref, list):
        return Vector(ref)
    return joints[ref].copy()


def roll_bone(bone, control: bool = False) -> None:
    """The kit's roll rule: steep bones get local Z forward (-Y: rot X pitches, rot Z swings sideways), flat
    bones and controls local Z up (rot X pitches, rot Z turns)."""
    d = (bone.tail - bone.head).normalized()
    steep = abs(d.z) > STEEP_BONE_Z and not control
    bone.align_roll(Vector((0.0, -1.0, 0.0)) if steep else Vector((0.0, 0.0, 1.0)))


def build_rig(char: dict, joints: dict, col, root_obj) -> bpy.types.Object:
    """Own named rig from character.json "rig_setup": the parentless root bone ("root_bone", default ROOT),
    bones [name, head, tail, parent, deform] and legs {chain, foot, ik, pole, pole_offset} (foot IK with a
    pole at the knee + pole_offset, pole angle auto-calibrated)."""
    cfg = char["rig_setup"]
    root_name = cfg.get("root_bone", DEFAULT_ROOT_BONE)
    prefix = char["prefix"]
    arm = bpy.data.armatures.new(f"{prefix}_rig_data")
    arm.display_type = "OCTAHEDRAL"
    rig = bpy.data.objects.new(char["rig"], arm)
    col.objects.link(rig)
    rig.parent = root_obj
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    root = eb.new(root_name); root.head = (0, 0, 0); root.tail = (0, ROOT_BONE_LENGTH, 0); root.use_deform = False
    for name, head, tail, parent, deform in cfg["bones"]:
        b = eb.new(name)
        b.head, b.tail = _joint(joints, head), _joint(joints, tail)
        b.parent = eb[parent]
        b.use_deform = deform
        b.use_connect = False
    for leg in cfg.get("legs", []):
        foot = eb[leg["foot"]]
        ik = eb.new(leg["ik"])
        ik.head = foot.head.copy(); ik.tail = foot.head + Vector((0.0, -CONTROL_BONE_LENGTH, 0.0))
        ik.parent = eb[root_name]; ik.use_deform = False
        foot.parent = ik
        mid = eb[leg["chain"][1]].head if len(leg["chain"]) > 1 else eb[leg["chain"][0]].tail
        pole = eb.new(leg["pole"])
        off = Vector(leg["pole_offset"])
        pole.head = mid + off; pole.tail = mid + off + Vector((0.0, 0.0, CONTROL_BONE_LENGTH))
        pole.parent = eb[root_name]; pole.use_deform = False
    # rolls: steep bones local Z forward (-Y): rot X = pitch, rot Z = side swing;
    # flat bones local Z up: rot X = pitch, rot Z = turn; controls Z up
    controls = {leg[k] for leg in cfg.get("legs", []) for k in ("ik", "pole")}
    for b in eb:
        roll_bone(b, control=b.name in controls)
    bpy.ops.object.mode_set(mode="OBJECT")
    pb = rig.pose.bones
    for leg in cfg.get("legs", []):
        c = pb[leg["chain"][-1]].constraints.new("IK")
        c.target = rig; c.subtarget = leg["ik"]
        c.pole_target = rig; c.pole_subtarget = leg["pole"]
        c.chain_count = len(leg["chain"])
        c.pole_angle = calibrate_pole(rig, c, leg["chain"])
    finish_rig(rig)
    return rig


PLAN_EPS = 1.5e-3      # m the built rig may differ from rig_setup.plan (the plan is rounded to 0.1 mm)
REACH_EPS = 1.5e-3     # m a leg's tip may stay away from its foot control in a planned pose
POLE_CLEAR = 0.1       # share of a leg's length its pole stays off the line root -> foot in a planned pose


def plan_faults(rig, setup: dict) -> list[str]:
    """The rig points a creature's planned locomotion works with (character.json rig_setup.plan: per limb in
    the order of `legs` its foot control, the root of its chain, the chain's stretched length, its pole and
    the girdle bone it hangs on; the girdles' pivot, the COG's foot, the tail bones' lengths) against the rig
    as built. Returns what differs: a plan measured on another rig would put the feet where no leg reaches."""
    plan, bones = setup["plan"], rig.data.bones
    faults = []

    def differs(what: str, built, planned) -> None:
        if (Vector(built) - Vector(planned)).length > PLAN_EPS:
            faults.append(f"{what}: built {[round(v, 4) for v in built]}, plan {[round(v, 4) for v in planned]}")

    for limb, leg in zip(plan["limbs"], setup["legs"], strict=True):
        differs(f"{limb['name']} paw", bones[leg["ik"]].head_local, limb["paw"])
        differs(f"{limb['name']} root", bones[leg["chain"][0]].head_local, limb["root"])
        differs(f"{limb['name']} pole", bones[leg["pole"]].head_local, limb["pole"])
        differs(f"{limb['name']} girdle", bones[limb["girdle"]].head_local, plan["pivot"])
        if bones[leg["chain"][0]].parent.name != limb["girdle"]:
            faults.append(f"{limb['name']}: hangs on {bones[leg['chain'][0]].parent.name}, plan {limb['girdle']}")
        length = sum(bones[b].length for b in leg["chain"])
        if abs(length - limb["length"]) > PLAN_EPS:
            faults.append(f"{limb['name']} length: built {length:.4f}, plan {limb['length']:.4f}")
    differs("cog", bones["COG"].head_local, plan["cog"])
    tail = sorted(b.name for b in bones if b.name.startswith("TAIL."))
    if len(tail) != len(plan["tail"]) or any(abs(bones[n].length - l) > PLAN_EPS for n, l in zip(tail, plan["tail"])):
        faults.append(f"tail: built {[round(bones[n].length, 4) for n in tail]}, plan {plan['tail']}")
    return faults


def show_action(rig: bpy.types.Object, action: bpy.types.Action) -> None:
    """The rig reset to its rest pose and playing `action`: an action that does not key every bone must not
    inherit the clip shown before (a turned or lying root)."""
    for bone in rig.pose.bones:
        bone.location, bone.rotation_euler, bone.scale = (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)
    rig.animation_data_create()
    rig.animation_data.action = action
    if hasattr(rig.animation_data, "action_slot") and action.slots:
        rig.animation_data.action_slot = action.slots[0]


def ik_misses(rig, legs: list[dict], frames: dict[str, list[int]], tolerance: float) -> list[str]:
    """Key poses in which a leg does not reach its paw: per action (name -> key frames) and leg, how far the
    chain's tip stays from its IK control (m, beyond `tolerance`). A planned gait puts the paws where the
    ground has them; a leg too short for it would show the paw sliding."""
    scene = bpy.context.scene
    frame_before = scene.frame_current
    misses = []
    rig.animation_data_create()
    for name, keys in frames.items():
        action = bpy.data.actions[name]
        rig.animation_data.action = action
        if hasattr(rig.animation_data, "action_slot") and action.slots:
            rig.animation_data.action_slot = action.slots[0]
        for frame in keys:
            scene.frame_set(frame)
            for leg in legs:
                off = (rig.pose.bones[leg["chain"][-1]].tail - rig.pose.bones[leg["ik"]].head).length
                if off > tolerance:
                    misses.append(f"{name} frame {frame}: {leg['ik']} is {off * 1000:.1f} mm out of its leg's reach")
    # leave the rig as it was found: no action, the rest pose, the frame
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.location, bone.rotation_euler, bone.scale = (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)
    scene.frame_set(frame_before)
    return misses


def pole_faults(rig, legs: list[dict], frames: dict[str, list[int]], min_share: float) -> list[str]:
    """Key poses in which a leg's IK pole comes closer than `min_share` of the leg's length to the line from
    the leg's root to its tip: the plane the knee bends in is barely defined there and flips sideways as the
    foot passes the pole (Firnhauer 2026-10-26: a pole left at the knee of the model's half step lay on the
    way of the right fore foot's stride, and the knee flicked out in the walk)."""
    scene = bpy.context.scene
    frame_before = scene.frame_current
    bones = rig.data.bones
    length = {leg["ik"]: sum(bones[b].length for b in leg["chain"]) for leg in legs}
    faults = []
    rig.animation_data_create()
    for name, keys in frames.items():
        action = bpy.data.actions[name]
        rig.animation_data.action = action
        if hasattr(rig.animation_data, "action_slot") and action.slots:
            rig.animation_data.action_slot = action.slots[0]
        for frame in keys:
            scene.frame_set(frame)
            for leg in legs:
                pb = rig.pose.bones
                root, tip, pole = pb[leg["chain"][0]].head, pb[leg["chain"][-1]].tail, pb[leg["pole"]].head
                line = (tip - root).normalized()
                off = pole - root
                share = (off - line * off.dot(line)).length / length[leg["ik"]]
                if share < min_share:
                    faults.append(f"{name} frame {frame}: the pole of {leg['ik']} lies {share * 100:.0f} % of the "
                                  "leg from the line root -> foot")
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.location, bone.rotation_euler, bone.scale = (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)
    scene.frame_set(frame_before)
    return faults


# ---------------------------------------------------------------- weights
def _smooth_box(co: np.ndarray, box: list[float], falloff: float) -> np.ndarray:
    """1 inside the box, smoothstep to 0 within `falloff` outside it."""
    lo, hi = np.array(box[:3]), np.array(box[3:])
    outside = np.maximum(np.maximum(lo - co, co - hi), 0.0)
    return smoothstep(0.0, 1.0, 1.0 - np.linalg.norm(outside, axis=1) / max(falloff, 1e-6))


def bind(char: dict, body, rig) -> dict:
    """Weights from the GLB's UniRig groups (rig_setup "weight_map": UniRig bone -> own bone or "_idw"; every
    unmapped group and every vertex without UniRig weight goes to "weight_default"). "_idw" shares go to
    "idw_bones" by inverse distance to the bone segments (power "idw_power"): the UniRig body bones rarely
    match our body split, and a smooth function of position keeps the Meshy mesh's loose shells together.
    "weight_regions" [{bone, box [x0,y0,z0,x1,y1,z1] master m, falloff m}] then hand the vertices inside a
    box to one bone (e.g. wing cases without a UniRig bone), or with "bones" [...] instead of "bone" share them
    among those bones by inverse distance (a chain such as an antler; needs "idw_power"); "from" [...] takes
    only those bones' weights inside the box (a body bone split in two: the legs and shells there keep
    theirs). Weights below WEIGHT_EPS are dropped and the rest renormalised per vertex."""
    cfg = char["rig_setup"]
    wmap, default = cfg["weight_map"], cfg["weight_default"]
    deform = {b.name for b in rig.data.bones if b.use_deform}
    regions = cfg.get("weight_regions", [])
    for region in regions:
        if ("bone" in region) == ("bones" in region):
            raise ValueError(f"weight region {region.get('box')}: give exactly one of 'bone' / 'bones'")
    named = {*wmap.values(), default, *cfg.get("idw_bones", []),
             *(b for r in regions for b in [*r.get("bones", [r.get("bone")]), *r.get("from", [])])}
    unknown = sorted(named - deform - {IDW})
    if unknown:
        raise ValueError(f"rig_setup names no deform bone: {unknown}")
    mesh = body.data
    n = len(mesh.vertices)
    co = np.empty(n * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    groups = {g.index: g.name for g in body.vertex_groups}
    out: dict[str, np.ndarray] = {default: np.zeros(n)}
    for v in mesh.vertices:
        for g in v.groups:
            own = wmap.get(groups[g.group], default)
            out.setdefault(own, np.zeros(n))[v.index] += g.weight
    out[default][sum(out.values()) < WEIGHT_EPS] = 1.0
    bones = {b.name: b for b in rig.data.bones}

    def idw_split(share: np.ndarray, names: list[str]) -> None:
        shares = inverse_distance_weights(co, {m: (bones[m].head_local, bones[m].tail_local) for m in names},
                                          cfg["idw_power"])
        for name, w in shares.items():
            out.setdefault(name, np.zeros(n))[:] += share * w

    if IDW in out:
        idw_split(out.pop(IDW), cfg["idw_bones"])
    for region in regions:
        k = _smooth_box(co, region["box"], region["falloff"])
        sources = [name for name in region.get("from", out) if name in out]
        total = sum(out[name] for name in sources)
        for name in sources:
            out[name] *= 1.0 - k
        if "bones" in region:
            idw_split(k * total, region["bones"])
        else:
            out.setdefault(region["bone"], np.zeros(n))[:] += k * total
    for w in out.values():
        w[w < WEIGHT_EPS] = 0.0
    total = np.maximum(sum(out.values()), WEIGHT_EPS)
    # already thresholded before the renormalisation: keep every remaining weight
    return assign_weights(body, rig, {name: w / total for name, w in out.items()}, eps=0.0)
