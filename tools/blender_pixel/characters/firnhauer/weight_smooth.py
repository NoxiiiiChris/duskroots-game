"""Even out a Firnhauer master's weights inside the mesh's small shells (runs inside Blender, after
creature_master.build and before the tusks are made rigid).

The smart rig's groups, the spine's inverse distance and our boxes meet in seams where a vertex's bones jump
from one to the next; the Meshy model is some 3000 small shells (fur cards, crystal faces), and an edge inside a
shell whose two ends ride different bones is drawn out when the bones turn apart (rig_check.py measures it).
rig_setup.weight_smooth: the shells longer than "min_extent" (master m: the skin of trunk, tail, face and
legs) are smoothed along their edges, "iterations" passes each moving a vertex "factor" of the way toward its
neighbours' mean. The small shells (fur cards, crystal faces) keep their weights: smoothed, or riding as one
piece, they parted from the skin under them and drew some 30 % more lines inside the figure in look C+. Only
the small shells whose middle lies in one of "rigid_boxes" (master m) ride as one piece on their vertices' mean
weights (a fur card that the smart rig hung across two bones, torn in the stance).
"""
from __future__ import annotations

import numpy as np

from master_common import WEIGHT_EPS


def smooth(char: dict, body) -> dict:
    cfg = char["rig_setup"].get("weight_smooth")
    if not cfg:
        return {}
    tusk_weights = __import__("tusk_weights")
    mesh = body.data
    n, groups = len(mesh.vertices), list(body.vertex_groups)
    w = np.zeros((n, len(groups)))
    for v in mesh.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    co = np.empty(n * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    shell = tusk_weights._shells(mesh)
    ids, inverse = np.unique(shell, return_inverse=True)
    lo = np.full((len(ids), 3), np.inf)
    hi = np.full((len(ids), 3), -np.inf)
    np.minimum.at(lo, inverse, co)
    np.maximum.at(hi, inverse, co)
    small_shell = np.linalg.norm(hi - lo, axis=1) <= cfg["min_extent"]
    small = small_shell[inverse]
    middle = (lo + hi) / 2
    boxed = np.zeros(len(ids), dtype=bool)
    for box in cfg.get("rigid_boxes", []):
        boxed |= np.all((middle >= np.array(box[:3])) & (middle <= np.array(box[3:])), axis=1)
    rigid = (small_shell & boxed)[inverse]
    if rigid.any():
        mean = np.zeros((len(ids), len(groups)))
        np.add.at(mean, inverse, w)
        mean /= np.bincount(inverse)[:, None]
        w[rigid] = mean[inverse[rigid]]
    edges = np.empty(len(mesh.edges) * 2, dtype=np.int64)
    mesh.edges.foreach_get("vertices", edges)
    a, b = edges[0::2], edges[1::2]
    keep = ~small[a]                                  # an edge's two ends lie in one shell
    a, b = a[keep], b[keep]
    degree = np.bincount(a, minlength=n) + np.bincount(b, minlength=n)
    soft = degree > 0
    for _ in range(cfg["iterations"]):
        total = np.zeros_like(w)
        np.add.at(total, a, w[b])
        np.add.at(total, b, w[a])
        w[soft] = (1.0 - cfg["factor"]) * w[soft] + cfg["factor"] * total[soft] / degree[soft, None]
    w[w < WEIGHT_EPS] = 0.0
    w /= np.maximum(w.sum(axis=1, keepdims=True), WEIGHT_EPS)
    for k, group in enumerate(groups):
        group.remove(list(range(n)))
        for i in np.nonzero(w[:, k] > 0.0)[0]:
            group.add([int(i)], float(w[i, k]), "REPLACE")
    return {"smoothed_vertices": int((~small).sum()), "rigid_vertices": int(rigid.sum()), "shells": len(ids)}
