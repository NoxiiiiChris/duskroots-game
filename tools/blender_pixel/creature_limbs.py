"""Limbs on IK controls that a clip may also swing free (runs inside Blender).

A figure whose hands stand on the ground like feet (a knuckle-walker, a quadruped that rears) keeps every limb
on its IK control, so a planted limb holds its spot while the body moves. A limb swung free is authored as
joint angles, the way a hanging arm is thought of; solve() poses the rig with them, reads where the limb's end
is and writes that as the control's and the pole's keys. The keyed clip then only holds control keys, and the
IK shows the authored pose.

A pose's free limbs sit under clip_motion.FK_KEY:
    {ik control: {"angles": {chain bone: (x, y, z) degrees}, "end": (x, y, z) degrees of the end bone against
                  the last chain bone, "pin": 0..1, "at": {"loc", "rot"}}}
"pin" pulls the result toward the control channels "at" (1 = planted there), so a limb leaves the ground and
lands on it without a jump.

The pole of a solved limb stands in the limb's bend plane, the rest distance from its middle joint; the rig's
rest pole must be built the same way (character.json rig_setup legs "pole_offset" along the middle joint's
offset from the line between the limb's ends), which solve() checks by comparing the IK result with the
authored pose. Every pose is also checked for reach: a control further from its limb's root than the limb is
long would tear the end off the limb.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import bpy
from mathutils import Euler, Matrix, Vector

from clip_motion import FK_KEY
from creature_actions import set_channels

REACH_LIMIT = 0.999        # a control may be this share of the limb's length away from the limb's root
SOLVE_TOLERANCE = 0.005    # m the IK result of a solved limb may differ from the authored pose
STRAIGHT_EPS = 1e-4        # m: a limb's middle joint this close to the line between its ends is straight
EULER = "XYZ"


@dataclass
class Limb:
    control: bpy.types.PoseBone
    pole: bpy.types.PoseBone
    upper: bpy.types.PoseBone
    lower: bpy.types.PoseBone
    end: bpy.types.PoseBone
    constraint: bpy.types.Constraint
    length: float
    pole_distance: float
    rest_bend: Vector          # the bend direction in the upper bone's rest space (for a straight limb)


def limbs(rig: bpy.types.Object) -> dict[str, Limb]:
    """The rig's two-bone IK limbs by control name."""
    out = {}
    for lower in rig.pose.bones:
        for con in lower.constraints:
            if con.type != "IK" or con.chain_count != 2:
                continue
            upper = lower.parent
            control, pole = rig.pose.bones[con.subtarget], rig.pose.bones[con.pole_subtarget]
            end = next(pb for pb in rig.pose.bones if pb.parent and pb.parent.name == control.name)
            joint = lower.bone.head_local
            bend = pole.bone.head_local - joint
            out[control.name] = Limb(control, pole, upper, lower, end, con, upper.bone.length + lower.bone.length,
                                     bend.length, upper.bone.matrix_local.to_3x3().inverted() @ bend.normalized())
    return out


def _apply(rig: bpy.types.Object, pose: dict) -> None:
    for pb in rig.pose.bones:
        set_channels(pb, pose.get(pb.name, {}))


def _local(pb: bpy.types.PoseBone, pose_matrix: Matrix) -> Matrix:
    """The channel matrix that puts a bone at an armature-space pose matrix."""
    if pb.parent is None:
        return pb.bone.matrix_local.inverted() @ pose_matrix
    rest = pb.parent.bone.matrix_local.inverted() @ pb.bone.matrix_local
    return rest.inverted() @ (pb.parent.matrix.inverted() @ pose_matrix)


def _channels(ch: dict) -> tuple[Vector, Euler]:
    return (Vector(ch.get("loc", (0, 0, 0))),
            Euler([math.radians(a) for a in ch.get("rot", (0, 0, 0))], EULER))


def solve(rig: bpy.types.Object, rig_limbs: dict[str, Limb], pose: dict, label: str) -> dict:
    """The pose with its free limbs (FK_KEY) turned into control and pole channels, checked (see the module
    notes). `label` names the pose in an error."""
    free = pose.get(FK_KEY, {})
    out = {bone: ch for bone, ch in pose.items() if bone != FK_KEY}
    authored = {}
    if free:
        _apply(rig, out)
        for name, spec in free.items():
            limb = rig_limbs[name]
            limb.constraint.mute = True
            for bone, angles in spec["angles"].items():
                set_channels(rig.pose.bones[bone], {"rot": angles})
        bpy.context.view_layer.update()
        for name, spec in free.items():
            limb = rig_limbs[name]
            root, joint, tip = limb.upper.head.copy(), limb.lower.head.copy(), limb.lower.tail.copy()
            # the end bone as if it hung on the limb, then the control that holds it there
            hang = limb.lower.bone.matrix_local.inverted() @ limb.end.bone.matrix_local
            end = limb.lower.matrix @ hang @ _channels({"rot": spec.get("end", (0, 0, 0))})[1].to_matrix().to_4x4()
            held = limb.control.bone.matrix_local.inverted() @ limb.end.bone.matrix_local
            local = _local(limb.control, end @ held.inverted())
            bend = joint - (root + tip) / 2.0
            if bend.length < STRAIGHT_EPS:
                bend = limb.upper.matrix.to_3x3() @ limb.rest_bend
            pole = _local(limb.pole, Matrix.Translation(joint + bend.normalized() * limb.pole_distance)
                          @ limb.pole.bone.matrix_local.to_3x3().to_4x4()).to_translation()
            pin = spec.get("pin", 0.0)
            at_loc, at_rot = _channels(spec.get("at", {}))
            loc = local.to_translation().lerp(at_loc, pin)
            rot = local.to_quaternion().slerp(at_rot.to_quaternion(), pin).to_euler(EULER)
            pole = pole.lerp(Vector(out.get(limb.pole.name, {}).get("loc", (0, 0, 0))), pin)
            out[name] = {"loc": tuple(loc), "rot": tuple(math.degrees(a) for a in rot)}
            out[limb.pole.name] = {"loc": tuple(pole)}
            if pin == 0.0:
                authored[name] = (joint, tip)
            limb.constraint.mute = False
    _apply(rig, out)
    bpy.context.view_layer.update()
    for name, (joint, tip) in authored.items():
        limb = rig_limbs[name]
        off = max((limb.lower.head - joint).length, (limb.lower.tail - tip).length)
        if off > SOLVE_TOLERANCE:
            raise ValueError(f"{label}: the IK shows {name} {off * 1000:.0f} mm off the authored arm pose")
    for name, limb in rig_limbs.items():
        reach = (limb.control.head - limb.upper.head).length / limb.length
        if reach > REACH_LIMIT:
            raise ValueError(f"{label}: {name} is {reach:.3f} of its limb's length away from the limb's root "
                             "(overstretched: the end would tear off)")
    return out
