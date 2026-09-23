"""Export template for a custom Duskroot workshop asset.

Run inside Blender with your asset's root Empty selected, or pass the root
name. Uses the same glTF settings as the first-party kit so a custom asset
lands in Godot with identical axis, material and node conventions.

    blender myasset.blend -b --python workshop_export.py -- \
        --root DR_PROP_MyThing_A --out /path/to/output

Then verify before submitting:

    python3 workshop_check.py /path/to/output/DR_PROP_MyThing_A.glb
"""

import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

from dr import export

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--root", help="name of the asset's root Empty")
ap.add_argument("--out", default=".", help="output directory")
ap.add_argument("--lod", action="store_true", help="also export the _LOD1 mesh")
args = ap.parse_args(argv)

root = None
if args.root:
    root = bpy.data.objects.get(args.root)
    if root is None:
        sys.exit(f"no object named {args.root!r}")
else:
    sel = [o for o in bpy.context.selected_objects if o.type == "EMPTY"]
    if len(sel) != 1:
        sys.exit("select exactly one root Empty, or pass --root NAME")
    root = sel[0]

if root.type != "EMPTY":
    sys.exit("the asset root must be an Empty, not a mesh")

missing = [k for k in ("dr_asset_id", "dr_version", "dr_category", "dr_pivot",
                       "dr_author", "dr_license", "dr_units")
           if k not in root]
if missing:
    sys.exit(f"the root is missing required custom properties: {missing}. "
             f"See docs/workshop-contract.md")
if root.get("dr_asset_id") != root.name:
    sys.exit(f"dr_asset_id {root.get('dr_asset_id')!r} must equal the root "
             f"name {root.name!r}")

for ob in [root] + list(root.children_recursive):
    if (tuple(ob.location) != (0, 0, 0) or tuple(ob.rotation_euler) != (0, 0, 0)
            or tuple(round(v, 6) for v in ob.scale) != (1.0, 1.0, 1.0)):
        sys.exit(f"{ob.name} has an unapplied transform; apply rotation and "
                 f"scale (Ctrl+A) and author geometry in place")

os.makedirs(args.out, exist_ok=True)
path = export.export_asset(root, args.out)
print("EXPORTED", path)
if args.lod:
    lod = export.export_lod1(root, args.out)
    if lod:
        print("EXPORTED", lod)
