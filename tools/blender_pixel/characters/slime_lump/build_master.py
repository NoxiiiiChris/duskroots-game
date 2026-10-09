"""Slime lump master (runs inside Blender): the lump of gel a Slime spits, its own small figure
(user 2026-10-09: the second attack; a small figure from the master like the Eisschnepfe's shard).

    Blender --background --factory-startup --python tools/blender_pixel/characters/slime_lump/build_master.py

Opens the Slime's master and keeps its gel material, light and camera: the lump is lit and banded like the
Slime, so the game's palette ramp colours it by the Slime's element. The body and its rig go; the lump is a
ball about the frame anchor with a tail that trails behind it, on two bones (LUMP squashes it, TAIL draws
the tail out). Saved beside the Slime's master; rendered and exported by the usual tools (build.py,
creature_export.py). The look keys of its character.json must be the Slime's: checked here.
"""
import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig  # noqa: E402
import creature_actions as ca  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
SLIME = json.loads((HERE.parent / "slime" / "character.json").read_text())
LOOK_KEYS = ("bands", "palette", "style", "palette_ramp")
SLIME_BODY = "SLIME_GEO_body"
GEL = "SLIME_MAT_gel"
RADIUS = 0.085              # master m (13 px across)
SUBDIVISIONS = 4
ROOT_BONE, LUMP_BONE, TAIL_BONE = "ROOT", "LUMP", "TAIL"
TAIL_FROM = 0.15            # the tail's weight grows from this share of the radius behind the middle
# The four poses of its flight: (the lump's scale across / along / up, the tail drawn out behind it in m).
POSES = [((0.90, 1.20, 0.92), 0.050), ((1.04, 0.98, 1.02), 0.012), ((0.92, 1.16, 0.88), 0.040), ((1.08, 0.94, 1.00), 0.006)]


def build() -> dict:
    stale = [key for key in LOOK_KEYS if CHAR[key] != SLIME[key]]
    if stale:
        raise ValueError(f"character.json look keys differ from the Slime's: {stale}")
    bpy.ops.wm.open_mainfile(filepath=str(REPO / SLIME["blend"]))
    root = bpy.data.objects[SLIME["direction_root"]]
    collection = bpy.data.objects[SLIME_BODY].users_collection[0]
    material = bpy.data.materials[GEL]
    bpy.data.objects.remove(bpy.data.objects[SLIME_BODY])
    bpy.data.objects.remove(bpy.data.objects[SLIME["rig"]])
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    # the lump: a ball about the frame anchor; it flies along -Y (South at facing S), its tail behind it (+Y)
    mesh = bpy.data.meshes.new(f"{CHAR['prefix']}_mesh")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=SUBDIVISIONS, radius=RADIUS)
    bm.to_mesh(mesh)
    bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.materials.append(material)
    body = bpy.data.objects.new(f"{CHAR['prefix']}_GEO", mesh)
    collection.objects.link(body)
    arm = bpy.data.armatures.new(f"{CHAR['prefix']}_rig_data")
    rig = bpy.data.objects.new(CHAR["rig"], arm)
    collection.objects.link(rig)
    rig.parent = root
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    # the kit's actions key every bone but the parentless root
    base = arm.edit_bones.new(ROOT_BONE)
    base.head, base.tail = (0.0, 0.0, 0.0), (0.0, 0.0, RADIUS)
    base.use_deform = False
    lump = arm.edit_bones.new(LUMP_BONE)
    lump.head, lump.tail = (0.0, RADIUS, 0.0), (0.0, -RADIUS, 0.0)       # along the flight: local Y = ahead
    lump.parent = base
    tail = arm.edit_bones.new(TAIL_BONE)
    tail.head, tail.tail = (0.0, 0.0, 0.0), (0.0, RADIUS, 0.0)           # local Y = behind
    tail.parent = lump
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in (LUMP_BONE, TAIL_BONE):
        rig.pose.bones[bone].rotation_mode = "XYZ"
    body.parent = rig
    body.matrix_parent_inverse = Matrix.Identity(4)
    groups = {name: body.vertex_groups.new(name=name) for name in (LUMP_BONE, TAIL_BONE)}
    for vertex in mesh.vertices:
        behind = max(0.0, min(1.0, (vertex.co.y / RADIUS - TAIL_FROM) / (1.0 - TAIL_FROM)))
        weight = behind * behind
        groups[TAIL_BONE].add([vertex.index], weight, "REPLACE")
        groups[LUMP_BONE].add([vertex.index], 1.0 - weight, "REPLACE")
    body.modifiers.new("Armature", "ARMATURE").object = rig
    # LUMP's local axes: Y ahead, so its scale is (across, along, up) after the roll; TAIL's loc Y draws it out
    keys = {f"{CHAR['prefix']}_FLY": ca.keyed([{LUMP_BONE: {"scale": scale}, TAIL_BONE: {"loc": (0.0, out, 0.0)}}
                                               for scale, out in POSES])}
    built = ca.build_all(rig, HERE, keys)
    blender_render_rig.build_render_rig(bpy.context.scene, blender_render_rig.load_profile(CHAR["profile"]), target=root)
    bpy.ops.wm.save_as_mainfile(filepath=str(REPO / CHAR["blend"]))
    return {"vertices": len(mesh.vertices), "actions": built, "blend": CHAR["blend"]}


if __name__ == "__main__":
    print("LUMP_BUILD", json.dumps(build()))
