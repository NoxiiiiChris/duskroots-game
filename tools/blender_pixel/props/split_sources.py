"""Split the user's merged prop GLBs into one named object per prop (queue 4).

    Blender --background --factory-startup --python tools/blender_pixel/props/split_sources.py -- <set>

Sets: `trees` (Trees.glb, 20 trees standing in a 5 x 4 grid, front -Y) and
`rocks_bushes` (Rocks+Bushes.glb, rocks, crystal rocks and bushes lying on
the ground plane), `ancient_traces` (the six Ancient traces side by side,
already in the repo; split at fixed x positions, left to right, in the order
of `ancient_traces.TRACES`). Each original is one merged mesh (user decision
2026-09-27: split per object, reduce, commit to Git LFS; the untouched
originals stay in the archive, `art/blender/SOURCE_MODELS.md`). The Meshy
kits of 2026-10-20 (`nature_relics` ... `dark_crystal`) are read from their
archive intake folder (`tools/meshy/meshy_intake.py`).

Method: every vertex is rasterised onto the layout plane (x/z for trees,
x/y for rocks), the occupancy grid is dilated (rocks only; the tree crowns
nearly touch) and its 8-connected blobs are the props; each face follows
the blob of its first vertex, specks join the nearest prop. Each blob becomes its own mesh (same
material and textures), decimated to a face budget, origin at its base
centre, named `<set>_NN` row by row (top row first, left to right). Output:
`art/blender/props/<set>/source/<set>_split.glb` (one file, shared
textures) and `<set>_split.json` (per object: faces, size, placement).
"""
from __future__ import annotations

import json
import sys
from collections import deque
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

REPO = Path(__file__).resolve().parents[3]
ARCHIVE = Path.home() / "Desktop/Duskroot_Archive/source_models/2026-09-25_user_attachments"
MESHY_INTAKE = Path.home() / "Desktop/Duskroot_Archive/source_models/2026-10-20_intake_downloads"
KIT_FACES = 10000        # kit pieces: the props' triangle cap
LANDMARK_FACES = 20000   # portals, the gateway and the forge stand as landmarks
SETS = {
    # The tree crowns nearly touch: no dilation (every vertex is rasterised).
    "trees": {"file": "Trees.glb", "plane": (0, 2), "faces": 60000, "min_cells": 200, "dilate": 0},
    "rocks_bushes": {"file": "Rocks+Bushes.glb", "plane": (0, 1), "faces": 20000, "min_cells": 12, "dilate": 3},
    # Split x positions between the traces (model units, A3 2026-09-26).
    "ancient_traces": {"path": REPO / "art/blender/props/ancient_traces/source/ancient_traces_source.glb",
                       "x_splits": [-0.50, -0.205, 0.035, 0.36, 0.595], "faces": 30000},
    # Meshy web-UI downloads of 2026-10-20 (user picks: kits split into single props, the portals as
    # rift/dungeon entrances, the dark crystal as a cave prop). Upright sheets lie in x/z, ground layouts in x/y.
    "nature_relics": {"path": MESHY_INTAKE / "Meshy_AI_Nature_Relics_Pack_1020130238_texture.glb",
                      "plane": (0, 2), "faces": KIT_FACES, "min_cells": 12, "dilate": 2},
    "arcane_workshop": {"path": MESHY_INTAKE / "Meshy_AI_Arcane_Workshop_Asset_1020125401_texture.glb",
                        "plane": (0, 2), "faces": KIT_FACES, "min_cells": 12, "dilate": 0},
    "timber_stone": {"path": MESHY_INTAKE / "Meshy_AI_Rustic_Timber_Stone_1020125347_texture.glb",
                     "plane": (0, 1), "faces": KIT_FACES, "min_cells": 12, "dilate": 1},
    "violet_dungeon": {"path": MESHY_INTAKE / "Meshy_AI_Violet_Stone_Dungeon__1020125418_texture.glb",
                       "plane": (0, 1), "faces": KIT_FACES, "min_cells": 12, "dilate": 2},
    "element_portals": {"path": MESHY_INTAKE / "Meshy_AI_Eight_Elemental_Porta_1020125134_texture.glb",
                        "plane": (0, 2), "faces": LANDMARK_FACES, "min_cells": 200, "dilate": 3},
    "arcane_gateway": {"path": MESHY_INTAKE / "Meshy_AI_The_Arcane_Gateway_1020042759_texture.glb",
                       "whole": True, "faces": LANDMARK_FACES},
    "blacksmith_forge": {"path": MESHY_INTAKE / "Meshy_AI_Blacksmith_Bench_T3_1020025139_image-to-3d-texture.glb",
                         "whole": True, "faces": LANDMARK_FACES},
    "dark_crystal": {"path": MESHY_INTAKE / "Meshy_AI__1020030842_texture.glb",
                     "whole": True, "faces": KIT_FACES},
}
CELL = 0.004   # model units per raster cell (the layouts span ~1.9 units)


def source_label(spec: dict) -> str:
    """The source as recorded in the index: repo-relative, or archive folder and file name."""
    if "path" not in spec:
        return f"{ARCHIVE.name}/{spec['file']}"
    path = spec["path"]
    return str(path.relative_to(REPO)) if path.is_relative_to(REPO) else f"{path.parent.name}/{path.name}"


def label_grid(occupied: np.ndarray, dilate: int) -> tuple[np.ndarray, int]:
    """8-connected blobs of the occupancy grid grown by `dilate` cells."""
    grown = occupied.copy()
    for _ in range(dilate):
        g = grown.copy()
        g[1:, :] |= grown[:-1, :]
        g[:-1, :] |= grown[1:, :]
        g[:, 1:] |= grown[:, :-1]
        g[:, :-1] |= grown[:, 1:]
        grown = g
    labels = np.full(occupied.shape, -1, dtype=np.int32)
    count = 0
    h, w = occupied.shape
    for sy, sx in zip(*np.nonzero(grown)):
        if labels[sy, sx] >= 0:
            continue
        labels[sy, sx] = count
        queue = deque([(sy, sx)])
        while queue:
            y, x = queue.popleft()
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1),
                           (y + 1, x + 1), (y - 1, x - 1), (y + 1, x - 1), (y - 1, x + 1)):
                if 0 <= ny < h and 0 <= nx < w and grown[ny, nx] and labels[ny, nx] < 0:
                    labels[ny, nx] = count
                    queue.append((ny, nx))
        count += 1
    return labels, count


def main() -> None:
    name = sys.argv[sys.argv.index("--") + 1]
    spec = SETS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    source_path = spec.get("path") or ARCHIVE / spec["file"]
    bpy.ops.import_scene.gltf(filepath=str(source_path))
    source = [o for o in bpy.data.objects if o.type == "MESH"][0]
    mesh = source.data
    matrix = np.array(source.matrix_world)

    n_verts, n_polys, n_loops = len(mesh.vertices), len(mesh.polygons), len(mesh.loops)
    co = np.empty(n_verts * 3, dtype=np.float64)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3) @ matrix[:3, :3].T + matrix[:3, 3]
    loop_start = np.empty(n_polys, dtype=np.int64)
    loop_total = np.empty(n_polys, dtype=np.int64)
    mesh.polygons.foreach_get("loop_start", loop_start)
    mesh.polygons.foreach_get("loop_total", loop_total)
    loop_vert = np.empty(n_loops, dtype=np.int64)
    mesh.loops.foreach_get("vertex_index", loop_vert)
    uv = np.empty(n_loops * 2, dtype=np.float64)
    mesh.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)

    if spec.get("whole"):
        # One model per file: no split, only the reduction and the base-centre origin.
        write_parts(name, spec, source, co, loop_start, loop_total, loop_vert, uv, [np.arange(n_polys)], 0)
        return
    if "x_splits" in spec:
        split_by_x(name, spec, source, co, loop_start, loop_total, loop_vert, uv)
        return
    # Every vertex marks its cell; a face belongs to the blob of its first vertex.
    a, b = spec["plane"]
    low = co[:, [a, b]].min(axis=0)
    vcell = np.floor((co[:, [a, b]] - low) / CELL).astype(np.int64)
    occupied = np.zeros((int(vcell[:, 1].max()) + 1, int(vcell[:, 0].max()) + 1), dtype=bool)
    occupied[vcell[:, 1], vcell[:, 0]] = True
    labels, count = label_grid(occupied, spec["dilate"])
    cells = vcell[loop_vert[loop_start]]
    face_label = labels[cells[:, 1], cells[:, 0]]
    sizes = np.bincount(labels[occupied], minlength=count)
    keep = [i for i in range(count) if sizes[i] >= spec["min_cells"]]
    # Specks below min_cells are merged into the nearest kept blob.
    centres = {i: np.array(np.nonzero(labels == i)).mean(axis=1) for i in range(count)}
    dropped = count - len(keep)
    for i in range(count):
        if i not in keep:
            near = min(keep, key=lambda k: float(np.sum((centres[k] - centres[i]) ** 2)))
            face_label[face_label == i] = near

    # Row-major order: rows by the blob's top (layout "up" = +b), then x.
    boxes = {}
    for i in keep:
        ys, xs = np.nonzero(labels == i)
        boxes[i] = (xs.min(), xs.max(), ys.min(), ys.max())
    row_height = np.median([bx[3] - bx[2] for bx in boxes.values()])
    order = sorted(keep, key=lambda i: (-round(boxes[i][3] / max(row_height, 1.0)), boxes[i][0]))

    parts = [np.nonzero(face_label == i)[0] for i in order]
    write_parts(name, spec, source, co, loop_start, loop_total, loop_vert, uv, parts, dropped)


def split_by_x(name, spec, source, co, loop_start, loop_total, loop_vert, uv) -> None:
    """Side-by-side layouts: a face belongs to the slot of its first vertex's x."""
    xs = co[loop_vert[loop_start], 0]
    slot = np.searchsorted(np.array(spec["x_splits"]), xs)
    parts = [np.nonzero(slot == i)[0] for i in range(len(spec["x_splits"]) + 1)]
    write_parts(name, spec, source, co, loop_start, loop_total, loop_vert, uv, parts, 0)


def write_parts(name, spec, source, co, loop_start, loop_total, loop_vert, uv, parts, dropped) -> None:
    """One decimated object per face list, origin at its base centre, then
    the GLB and the index JSON."""
    material = source.data.materials[0]
    objects, index = [], []
    for n, polys in enumerate(parts):
        totals = loop_total[polys]
        loops = np.concatenate([np.arange(s, s + t) for s, t in zip(loop_start[polys], totals)])
        verts, remap = np.unique(loop_vert[loops], return_inverse=True)
        part = bpy.data.meshes.new(f"{name}_{n:02d}")
        part.vertices.add(len(verts))
        part.vertices.foreach_set("co", co[verts].ravel())
        part.loops.add(len(loops))
        part.loops.foreach_set("vertex_index", remap.astype(np.int32))
        part.polygons.add(len(polys))
        starts = np.concatenate([[0], np.cumsum(totals)[:-1]])
        part.polygons.foreach_set("loop_start", starts.astype(np.int32))
        part.uv_layers.new(name="UVMap").data.foreach_set("uv", uv[loops].ravel())
        part.update()
        part.validate()
        part.materials.append(material)
        obj = bpy.data.objects.new(part.name, part)
        bpy.context.scene.collection.objects.link(obj)
        # Origin at the base centre (lowest z, centre of x/y).
        pts = co[verts]
        base = np.array([(pts[:, 0].min() + pts[:, 0].max()) / 2, (pts[:, 1].min() + pts[:, 1].max()) / 2, pts[:, 2].min()])
        part.transform(Matrix.Translation(-Vector(base)))
        obj.location = base
        faces_in = len(polys)
        if faces_in > spec["faces"]:
            mod = obj.modifiers.new("decimate", "DECIMATE")
            mod.ratio = spec["faces"] / faces_in
            bpy.context.view_layer.objects.active = obj
            with bpy.context.temp_override(object=obj, active_object=obj):
                bpy.ops.object.modifier_apply(modifier=mod.name)
        objects.append(obj)
        size = pts.max(axis=0) - pts.min(axis=0)
        index.append({"id": obj.name, "faces_source": int(faces_in), "faces": len(obj.data.polygons),
                      "size": [round(float(v), 4) for v in size], "base": [round(float(v), 4) for v in base]})
        print(f"PART {obj.name} faces {faces_in} -> {len(obj.data.polygons)} size {[round(float(v), 3) for v in size]}")

    bpy.data.objects.remove(source)
    out = REPO / f"art/blender/props/{name}/source"
    out.mkdir(parents=True, exist_ok=True)
    glb = out / f"{name}_split.glb"
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True,
                              export_image_format="AUTO", export_yup=True)
    (out / f"{name}_split.json").write_text(json.dumps(
        {"source": source_label(spec), "tool": "tools/blender_pixel/props/split_sources.py",
         "cell": CELL, "dilate": spec.get("dilate"), "x_splits": spec.get("x_splits"), "merged_specks": dropped, "objects": index}, indent=2) + "\n")
    print(f"DONE {name}: {len(objects)} objects, {dropped} specks merged -> {glb}")


main()
