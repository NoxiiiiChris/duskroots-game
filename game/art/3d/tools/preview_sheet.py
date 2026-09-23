"""Render a contact sheet (or single plates) for one source .blend.

Usage (after Blender's `--`):
    preview_sheet.py <blend-name> <out-png> [--cols N] [--pad M] [--res WxH]
                     [--samples N] [--single OUTDIR] [--only NAME,...]
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
from mathutils import Vector

from dr import build, preview

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
blend, out_png = argv[0], argv[1]
opts = {}
i = 2
while i < len(argv):
    if argv[i].startswith("--"):
        opts[argv[i][2:]] = argv[i + 1]
        i += 2
    else:
        i += 1

cols = int(opts.get("cols", 0))
pad = float(opts.get("pad", 0.9))
res = tuple(int(v) for v in opts.get("res", "1800x1200").split("x"))
samples = int(opts.get("samples", 72))
only = set(opts.get("only", "").split(",")) if opts.get("only") else None
sl = opts.get("slice")          # "start:end" over the name-sorted roots

bpy.ops.wm.open_mainfile(filepath=os.path.join(build.ART3D, "source", f"{blend}.blend"))

roots = [o for o in bpy.data.objects
         if o.type == "EMPTY" and o.name.startswith("DR_")
         and (only is None or o.name in only)]
roots.sort(key=lambda o: o.name)
if sl:
    a, b = sl.split(":")
    roots = roots[int(a) if a else None:int(b) if b else None]
keep = set()
for r in roots:
    keep.add(r.name)
    keep.update(c.name for c in r.children_recursive)
for ob in bpy.data.objects:
    hide = (ob.name not in keep
            or ob.name.endswith("-colonly") or ob.name.endswith("_LOD1"))
    ob.hide_render = hide
    ob.hide_viewport = hide


def footprint(root):
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for ob in [root] + list(root.children_recursive):
        if ob.type != "MESH" or ob.hide_render:
            continue
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    return lo, hi


if opts.get("single"):
    outdir = os.path.join(build.ART3D, "previews", opts["single"])
    for r in roots:
        for o in bpy.data.objects:
            if o.type == "EMPTY":
                o.hide_render = o.name != r.name
                for c in o.children_recursive:
                    c.hide_render = (o.name != r.name) or \
                        c.name.endswith("-colonly") or c.name.endswith("_LOD1")
        vis = [c for c in r.children_recursive
               if c.type == "MESH" and not c.hide_render]
        preview.setup("CYCLES", samples=samples, res=(560, 480))
        lo, hi = preview.bounds(vis)
        preview.ground(max(hi.x - lo.x, hi.y - lo.y) + 8.0)
        preview.iso_camera(lo, hi, margin=1.22)
        preview.render_to(os.path.join(outdir, f"{r.name}.png"))
    print(f"SINGLES_OK {len(roots)}")
    sys.exit(0)

boxes = [(r,) + footprint(r) for r in roots]
maxw = max(max(hi.x - lo.x, hi.y - lo.y) for _, lo, hi in boxes)
cell = maxw + pad
n = len(boxes)
cols = cols or max(1, int(round(math.sqrt(n * res[0] / res[1]))))
rows = math.ceil(n / cols)

for k, (r, lo, hi) in enumerate(boxes):
    cx = (k % cols) * cell - (cols - 1) * cell / 2
    cy = -((k // cols) * cell - (rows - 1) * cell / 2)
    mid = (lo + hi) / 2
    r.location = (cx - mid.x + r.location.x, cy - mid.y + r.location.y,
                  r.location.z - lo.z)

vis = [o for o in bpy.data.objects
       if o.type == "MESH" and not o.hide_render and not o.name.startswith("DR_Preview")]
preview.setup("CYCLES", samples=samples, res=res)
lo, hi = preview.bounds(vis)
preview.ground(max(hi.x - lo.x, hi.y - lo.y) + 12.0)
preview.iso_camera(lo, hi, margin=1.06)
preview.render_to(os.path.join(build.ART3D, "previews", out_png))
print(f"SHEET_OK {n} assets, {cols}x{rows}")
