"""Eisschnepfe shard master (runs inside Blender): one crystal feather of the Eisschnepfe as its own small
figure, the shard it flings in its Eissplitter-Salve (user 2026-10-09: a real crystal feather from the model).

    Blender --background --factory-startup --python tools/blender_pixel/characters/eisschnepfe_shard/build_master.py

Opens the Eisschnepfe's master, keeps the geometry of one wing-tip feather group (with its material, light
and camera: the shard is lit and coloured like the bird), lays it along the flight direction about the
frame anchor at SHARD_LENGTH and hangs it on one bone that spins it about its length. Saved beside the bird's
master; rendered and exported by the usual tools (build.py, creature_export.py). The look keys of its
character.json (light, bands, style, palette) must be the bird's: checked here.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig  # noqa: E402
import creature_actions as ca  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
BIRD = json.loads((HERE.parent / "eisschnepfe" / "character.json").read_text())
LOOK_KEYS = ("light", "bands", "style", "palette")
FEATHER_BONES = ("FEATHER_TIP.L", "FEATHER_TIP_END.L")      # the feather group cut out, root to tip
BODY = "EISSCHNEPFE_GEO_body"
MIN_WEIGHT = 0.5            # a vertex belongs to the feather from this summed weight
SHARD_LENGTH = 0.3          # master m (the feather group is about 0.9 m on the bird)
SHARD_GIRTH = 1.6           # its cross-section is thickened by this, so it reads at a few pixels' width
NOSE_DOWN = 12.0            # deg the tip points below level: it flies down at its prey
ROOT_BONE = "ROOT"
SPIN_BONE = "SPIN"
SPIN_STEP = 90.0            # deg it turns about its length from pose to pose


def build() -> dict:
    stale = [key for key in LOOK_KEYS if CHAR[key] != BIRD[key]]
    if stale:
        raise ValueError(f"character.json look keys differ from the Eisschnepfe's: {stale}")
    bpy.ops.wm.open_mainfile(filepath=str(REPO / BIRD["blend"]))
    body, bird_rig, root = bpy.data.objects[BODY], bpy.data.objects[BIRD["rig"]], bpy.data.objects[BIRD["direction_root"]]
    bones = bird_rig.data.bones
    # everything in the direction root's space: the mesh and the rig each carry their own transform
    to_root = root.matrix_world.inverted()
    rig_space = to_root @ bird_rig.matrix_world
    start, end = rig_space @ bones[FEATHER_BONES[0]].head_local, rig_space @ bones[FEATHER_BONES[-1]].tail_local
    mesh_space = to_root @ body.matrix_world
    groups = [body.vertex_groups[name].index for name in FEATHER_BONES]
    keep = {v.index for v in body.data.vertices
            if sum(g.weight for g in v.groups if g.group in groups) >= MIN_WEIGHT}
    for modifier in list(body.modifiers):
        body.modifiers.remove(modifier)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context="VERTS")
    # along the flight direction (-Y, the tip ahead and a little down), about the frame anchor, at its length
    axis = (end - start).normalized()
    turn = Vector((0.0, -1.0, 0.0)).rotation_difference(axis).inverted().to_matrix().to_4x4()
    girth = Matrix.Diagonal((SHARD_GIRTH, 1.0, SHARD_GIRTH, 1.0))
    fit = (Matrix.Rotation(math.radians(NOSE_DOWN), 4, "X") @ girth @ Matrix.Scale(SHARD_LENGTH / (end - start).length, 4)
           @ turn @ Matrix.Translation(-(start + end) / 2.0))
    bmesh.ops.transform(bm, matrix=fit @ mesh_space, verts=bm.verts)
    bm.to_mesh(body.data)
    bm.free()
    body.parent = None
    body.matrix_world = Matrix.Identity(4)
    body.vertex_groups.clear()
    body.name = f"{CHAR['prefix']}_GEO"
    bpy.data.objects.remove(bird_rig)
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    # one bone along the shard: it spins about its length
    arm = bpy.data.armatures.new(f"{CHAR['prefix']}_rig_data")
    rig = bpy.data.objects.new(CHAR["rig"], arm)
    root.users_collection[0].objects.link(rig)
    rig.parent = root
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    # the kit's actions key every bone but the parentless root
    base = arm.edit_bones.new(ROOT_BONE)
    base.head, base.tail = (0.0, 0.0, 0.0), (0.0, SHARD_LENGTH, 0.0)
    base.use_deform = False
    bone = arm.edit_bones.new(SPIN_BONE)
    half = Matrix.Rotation(math.radians(NOSE_DOWN), 3, "X") @ Vector((0.0, -SHARD_LENGTH / 2.0, 0.0))
    bone.head, bone.tail = -half, half
    bone.parent = base
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.pose.bones[SPIN_BONE].rotation_mode = "XYZ"
    body.parent = rig
    body.matrix_parent_inverse = Matrix.Identity(4)
    body.vertex_groups.new(name=SPIN_BONE).add(range(len(body.data.vertices)), 1.0, "REPLACE")
    body.modifiers.new("Armature", "ARMATURE").object = rig
    count = len(CHAR["animations"]["fly"]["sample_frames"])
    keys = {f"{CHAR['prefix']}_FLY": ca.keyed([{SPIN_BONE: {"rot": (0.0, SPIN_STEP * i, 0.0)}} for i in range(count)])}
    built = ca.build_all(rig, HERE, keys)
    # the bird's light, its camera framed for the shard's own small canvas
    blender_render_rig.build_render_rig(bpy.context.scene, blender_render_rig.load_profile(CHAR["profile"]), target=root)
    bpy.ops.wm.save_as_mainfile(filepath=str(REPO / CHAR["blend"]))
    return {"vertices": len(body.data.vertices), "actions": built, "blend": CHAR["blend"]}


if __name__ == "__main__":
    print("SHARD_BUILD", json.dumps(build()))
