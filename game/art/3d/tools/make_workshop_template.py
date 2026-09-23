"""Build source/DR_Workshop_Template.blend - the starting point for a custom asset.

    blender -b --factory-startup --python make_workshop_template.py

The template ships the full material palette, the collection layout, scale
references and one worked example asset with the exact hierarchy, naming and
custom properties the contract requires.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

from dr import build, core, kit, registry, spec
from dr.core import Asset

R = math.radians
ART3D = build.ART3D
OUT = os.path.join(ART3D, "source", "DR_Workshop_Template.blend")

core.reset_scene()
scene = bpy.context.scene

# Every palette material, pre-made so a contributor picks rather than invents.
pal = core.ensure_collection("DR_PALETTE", scene.collection)
for i, key in enumerate(sorted(spec.PALETTE)):
    mat = core.ensure_material(key)
    bm = core.box(0.24, 0.24, 0.24, bevel=0.02)
    me = bpy.data.meshes.new(f"DR_SWATCH_{key}")
    bm.to_mesh(me); bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(f"DR_SWATCH_{key}", me)
    ob.location = ((i % 8) * 0.32 - 4.0, -(i // 8) * 0.32 - 1.6, 0.12)
    pal.objects.link(ob)
pal.hide_render = True

# Scale references: the 2 m wall module, a 2.1 m door and a 1.75 m figure box.
ref = core.ensure_collection("DR_REFERENCE", scene.collection)
for name, size, loc, mat in (
        ("DR_REF_Module_2m", (spec.MOD_W, spec.WALL_T, spec.WALL_H),
         (0, 3.0, spec.WALL_H / 2), "Plaster_Cream"),
        ("DR_REF_Door_1x2.1m", (spec.DOOR_W, 0.06, spec.DOOR_H),
         (2.6, 3.0, spec.DOOR_H / 2), "Wood_Dark"),
        ("DR_REF_Figure_1.75m", (0.45, 0.28, 1.75), (4.0, 3.0, 0.875),
         "Cloth_Teal")):
    bm = core.box(*size, bevel=0.01)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    me.materials.append(core.ensure_material(mat))
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    ob.display_type = "WIRE"
    ob.hide_render = True
    ref.objects.link(ob)

# The category collections a submission may use.
for key in spec.COLLECTIONS:
    core.ensure_collection(spec.COLLECTIONS[key][0], scene.collection)

# One worked example, built exactly the way the first-party kit is built.
a = Asset("DR_PROP_ExampleCrate_A", seed=4242)
size = 0.55
p = size * 0.09
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((p, p, size), "Wood_Dark",
              loc=(sx * (size / 2 - p / 2), sy * (size / 2 - p / 2), size / 2),
              bevel=0.008)
for i in range(3):
    z = p * 0.5 + (size - p) / 3 * (i + 0.5)
    tone = ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3]
    for sy in (-1, 1):
        a.box((size - p * 2, p * 0.7, (size - p) / 3 * 0.86), tone,
              loc=(0, sy * (size / 2 - p * 0.35), z), bevel=0.006)
    for sx in (-1, 1):
        a.box((p * 0.7, size - p * 2, (size - p) / 3 * 0.86), tone,
              loc=(sx * (size / 2 - p * 0.35), 0, z), bevel=0.006)
a.box((size, size, p * 0.8), "Wood_Dark", loc=(0, 0, p * 0.4), bevel=0.008)
a.box((size * 0.99, size * 0.99, p * 0.9), "Wood_Light",
      loc=(0, 0, size + p * 0.3), bevel=0.008)
kit.peg_row(a, count=2, spacing=size * 0.6, origin=(0, 0, size + p * 0.75),
            radius=0.010, depth=0.018, rot=(0, 0, 0))
a.collide_box((size + 0.02, size + 0.02, size + p), loc=(0, 0, (size + p) / 2))

col = core.ensure_collection(spec.COLLECTIONS["PROP"][0], scene.collection)
root = core.finish(a, col)
for k, v in {
        "dr_asset_id": "DR_PROP_ExampleCrate_A",
        "dr_version": "1.0.0",
        "dr_category": "PROP",
        "dr_family": "ExampleCrate",
        "dr_variant": "A",
        "dr_pivot": spec.PIVOT_GROUND_CENTER,
        "dr_author": "Your name here",
        "dr_license": "CC-BY-4.0 (replace with your licence)",
        "dr_units": "m",
        "dr_tags": "container,placeable,example",
        "dr_notes": "Template example. Replace the geometry, keep the contract.",
        "dr_grid": "0.55,0.55,0.6",
        "dr_lod1_ratio": 0.0,
}.items():
    root[k] = v

scene.unit_settings.system = "METRIC"
scene.unit_settings.length_unit = "METERS"
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True, relative_remap=True)
print(f"TEMPLATE_OK {os.path.relpath(OUT, build.ROOT)}")
