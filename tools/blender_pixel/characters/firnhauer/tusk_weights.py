"""Bind the Firnhauer's ice tusks rigidly to its skull (runs inside Blender, after creature_master.build).

Both tusk pairs pass the trunk 2 to 5 cm apart, closer than any weight box can part them, and the trunk bends
a lot (scooping, trumpeting, the helicopter). The Meshy model is a few thousand loose shells, and a shell is
either tusk or not: a shell whose mean base colour is ice (blue minus red at least rig_setup.tusks
"blue_over_red", sRGB 0-1, on the GLB's own base colour) and whose middle lies in rig_setup.tusks "box"
(master m) goes to the tusks' bone alone. The crystal crest is ice too but lies outside the box.
"""
from __future__ import annotations

import numpy as np

import master_common


def _shells(mesh) -> np.ndarray:
    """Per vertex the index of its loose shell (connected by edges)."""
    parent = np.arange(len(mesh.vertices))

    def root(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    edges = np.empty(len(mesh.edges) * 2, dtype=np.int64)
    mesh.edges.foreach_get("vertices", edges)
    for a, b in edges.reshape(-1, 2):
        ra, rb = root(int(a)), root(int(b))
        if ra != rb:
            parent[ra] = rb
    return np.array([root(i) for i in range(len(parent))])


def _base_image(body):
    images = [n.image for n in body.data.materials[0].node_tree.nodes
              if n.type == "TEX_IMAGE" and n.image is not None and n.image.name.endswith("_base.png")]
    if len(images) != 1:
        raise ValueError(f"{body.name}: expected one base colour image, found {[i.name for i in images]}")
    return images[0]


def tusk_vertices(char: dict, body) -> list[int]:
    """The vertices of every tusk shell (rig_setup.tusks: ice-coloured shells in the box)."""
    cfg = char["rig_setup"]["tusks"]
    mesh = body.data
    n = len(mesh.vertices)
    img = _base_image(body)
    w, h = img.size
    px = master_common.image_pixels(img)
    uv = np.empty(len(mesh.loops) * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    loop_vertex = np.empty(len(mesh.loops), dtype=np.int64)
    mesh.loops.foreach_get("vertex_index", loop_vertex)
    col = px[np.clip(((uv[:, 1] % 1.0) * h).astype(int), 0, h - 1),
             np.clip(((uv[:, 0] % 1.0) * w).astype(int), 0, w - 1), :3]
    shell = _shells(mesh)
    loop_shell = shell[loop_vertex]
    count = np.maximum(np.bincount(loop_shell, minlength=n), 1)
    ice = (np.bincount(loop_shell, col[:, 2], n) - np.bincount(loop_shell, col[:, 0], n)) / count
    co = np.empty(n * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    vcount = np.maximum(np.bincount(shell, minlength=n), 1)
    middle = np.stack([np.bincount(shell, co[:, k], n) / vcount for k in range(3)], 1)
    lo, hi = np.array(cfg["box"][:3]), np.array(cfg["box"][3:])
    tusk_shell = (ice >= cfg["blue_over_red"]) & np.all((middle >= lo) & (middle <= hi), axis=1)
    return np.nonzero(tusk_shell[shell])[0].tolist()


def apply(char: dict, body, rig) -> dict:
    cfg = char["rig_setup"]["tusks"]
    index = tusk_vertices(char, body)
    shell = _shells(body.data)
    for group in body.vertex_groups:
        group.remove(index)
    body.vertex_groups[cfg["bone"]].add(index, 1.0, "REPLACE")
    return {"tusk_vertices": len(index), "tusk_shells": int(np.unique(shell[index]).size)}
