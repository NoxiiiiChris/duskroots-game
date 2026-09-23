#!/usr/bin/env python3
"""Validate a custom Duskroot workshop asset against the asset contract.

Pure Python - a contributor only needs a .glb and Python 3; no Blender and no
game install. The same rules the first-party kit is held to are applied here,
which is what lets a custom prop drop in without touching base models or
gameplay code.

    python3 workshop_check.py MyProp.glb [MyOther.glb ...]
    python3 workshop_check.py --json report.json MyProp.glb

Exit code 0 means the asset satisfies the contract.
"""

from __future__ import annotations

import argparse
import json
import os
import struct
import sys

CONTRACT_VERSION = "1.0.0"

CATEGORIES = {"BLD", "MOD", "PROP", "FARM", "TOOL", "NAT", "VIL", "INF"}
PIVOTS = {"GROUND_CENTER": (0.10, 0.30), "GROUND_ORIGIN": (0.10, 99.0),
          "MOUNT_SILL": (0.40, 0.30), "MOUNT_EAVE": (0.25, 99.0),
          "MOUNT_RIDGE": (0.30, 0.40), "MOUNT_FLOOR": (0.90, 99.0),
          "SURFACE": (0.60, 99.0), "HANG_TOP": (1.60, 0.30)}
TRI_BUDGET = {"BLD": 60000, "MOD": 8000, "PROP": 12000, "FARM": 12000,
              "TOOL": 3000, "NAT": 10000, "VIL": 20000, "INF": 4000}
MAX_BYTES = 8 * 1024 * 1024
# Every material is a draw call, so the budget scales with how often an asset
# is instanced: a farmhouse is placed once or twice, a crate two hundred times.
MAX_MATERIALS = {"BLD": 16, "VIL": 16, "MOD": 12, "PROP": 12, "FARM": 12,
                 "NAT": 10, "INF": 10, "TOOL": 8}
MAX_MATERIALS_DEFAULT = 12
MAX_DIM_M = 24.0
MIN_DIM_M = 0.02
REQUIRED_EXTRAS = ("dr_asset_id", "dr_version", "dr_category", "dr_pivot",
                   "dr_author", "dr_license", "dr_units")
# Optional: an author may widen the footprint tolerance for a shape that
# genuinely reaches past its pivot (cart shafts, a porch, a leaning tool).
MAX_DECLARED_XY_TOL = 3.0
COL_SUFFIX = "-colonly"


def read_glb(path):
    with open(path, "rb") as fh:
        head = fh.read(12)
        if len(head) < 12:
            raise ValueError("file is too short to be a GLB")
        magic, version, total = struct.unpack("<III", head)
        if magic != 0x46546C67:
            raise ValueError("not a binary glTF (.glb) file")
        clen, ctype = struct.unpack("<II", fh.read(8))
        if ctype != 0x4E4F534A:
            raise ValueError("first chunk is not JSON")
        js = json.loads(fh.read(clen).decode("utf-8"))
    return js, version, total


def tri_count(js, node):
    if "mesh" not in node:
        return 0
    n = 0
    for prim in js["meshes"][node["mesh"]].get("primitives", []):
        if prim.get("mode", 4) != 4:
            continue
        if "indices" in prim:
            n += js["accessors"][prim["indices"]]["count"] // 3
        else:
            n += js["accessors"][prim["attributes"]["POSITION"]]["count"] // 3
    return n


def bounds(js, nodes):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for node in nodes:
        if "mesh" not in node:
            continue
        for prim in js["meshes"][node["mesh"]].get("primitives", []):
            acc = js["accessors"][prim["attributes"]["POSITION"]]
            if "min" not in acc:
                continue
            for i in range(3):
                lo[i] = min(lo[i], acc["min"][i])
                hi[i] = max(hi[i], acc["max"][i])
    return (None, None) if lo[0] > 1e8 else (lo, hi)


def check(path):
    errors, warnings, info = [], [], {}
    name = os.path.basename(path)

    size = os.path.getsize(path)
    info["bytes"] = size
    if size > MAX_BYTES:
        errors.append(f"file is {size / 1e6:.1f} MB; the limit is "
                      f"{MAX_BYTES / 1e6:.0f} MB")
    try:
        js, version, total = read_glb(path)
    except Exception as exc:
        return {"file": name, "errors": [str(exc)], "warnings": [], "info": info}

    if js.get("asset", {}).get("version") != "2.0":
        errors.append("glTF version must be 2.0")
    if total != size:
        errors.append("the GLB length header does not match the file size")

    for buf in js.get("buffers", []):
        if "uri" in buf:
            errors.append(f"external buffer {buf['uri']!r}: the asset must be "
                          f"self-contained")
    for img in js.get("images", []):
        if "uri" in img:
            errors.append(f"external image {img['uri']!r}: embed textures in "
                          f"the .glb")

    nodes = js.get("nodes", [])
    if not nodes:
        errors.append("the file contains no nodes")
        return {"file": name, "errors": errors, "warnings": warnings, "info": info}

    scenes = js.get("scenes", [])
    roots = scenes[js.get("scene", 0)].get("nodes", []) if scenes else []
    if len(roots) != 1:
        errors.append(f"expected exactly one root node, found {len(roots)}")
        return {"file": name, "errors": errors, "warnings": warnings, "info": info}
    root = nodes[roots[0]]
    info["root"] = root.get("name")

    if "mesh" in root:
        errors.append("the root node must be an empty transform, not a mesh")
    for key in ("translation", "rotation", "scale"):
        if key in root:
            v = root[key]
            ident = [0, 0, 0] if key != "scale" else [1, 1, 1]
            if key == "rotation":
                ident = [0, 0, 0, 1]
            if any(abs(a - b) > 1e-4 for a, b in zip(v, ident)):
                errors.append(f"the root node has a non-identity {key}; apply "
                              f"transforms before exporting")

    extras = root.get("extras") or {}
    for key in REQUIRED_EXTRAS:
        if key not in extras:
            errors.append(f"the root node is missing custom property {key!r}")
    info["extras"] = extras

    aid = extras.get("dr_asset_id")
    if aid and aid != os.path.splitext(name)[0]:
        errors.append(f"dr_asset_id {aid!r} does not match the filename")
    cat = extras.get("dr_category")
    if cat and cat not in CATEGORIES:
        errors.append(f"dr_category {cat!r} is not one of {sorted(CATEGORIES)}")
    if extras.get("dr_units") not in (None, "m"):
        errors.append("dr_units must be 'm'; author in metres")
    if not str(extras.get("dr_license", "")).strip():
        errors.append("dr_license must state the licence of the submitted work")
    if not str(extras.get("dr_author", "")).strip():
        errors.append("dr_author must name the author")
    pivot = extras.get("dr_pivot", "GROUND_CENTER")
    if pivot not in PIVOTS:
        errors.append(f"dr_pivot {pivot!r} is not one of {sorted(PIVOTS)}")
        pivot = "GROUND_CENTER"

    def descend(idx, acc):
        acc.append(nodes[idx])
        for c in nodes[idx].get("children", []):
            descend(c, acc)

    tree = []
    descend(roots[0], tree)
    names = [n.get("name", "") for n in tree]
    info["nodes"] = len(tree)

    visual = [n for n in tree
              if "mesh" in n and not n.get("name", "").endswith(COL_SUFFIX)
              and not n.get("name", "").endswith("_LOD1")]
    collision = [n for n in tree if n.get("name", "").endswith(COL_SUFFIX)]
    lods = [n for n in tree if n.get("name", "").endswith("_LOD1")]
    if not visual:
        errors.append("no visual mesh node found")
    info["visual_meshes"] = len(visual)
    info["collision_nodes"] = len(collision)
    info["lod_nodes"] = len(lods)

    tris = sum(tri_count(js, n) for n in visual)
    info["triangles"] = tris
    budget = TRI_BUDGET.get(cat, 12000)
    if tris > budget:
        errors.append(f"{tris} triangles exceeds the {budget} budget for {cat}")

    mats = [m.get("name", "") for m in js.get("materials", [])]
    info["materials"] = mats
    mat_budget = MAX_MATERIALS.get(cat, MAX_MATERIALS_DEFAULT)
    if len(mats) > mat_budget:
        errors.append(f"{len(mats)} materials exceeds the {mat_budget} "
                      f"draw-call budget for {cat}")
    if any(not m.strip() for m in mats):
        errors.append("every material must be named")

    lo, hi = bounds(js, visual)
    if lo is None:
        errors.append("the visual mesh has no positional data")
    else:
        # glTF is +Y up: Y is height, X and Z are the footprint.
        size_m = [round(hi[i] - lo[i], 4) for i in range(3)]
        info["size_m_xyz_yup"] = size_m
        info["min_y"] = round(lo[1], 4)
        for axis, v in zip("xyz", size_m):
            if v < MIN_DIM_M:
                errors.append(f"degenerate size on {axis}: {v} m")
            if v > MAX_DIM_M:
                errors.append(f"size on {axis} is {v} m; the limit is "
                              f"{MAX_DIM_M} m")
        below, xy_tol = PIVOTS[pivot]
        declared = extras.get("dr_xy_tol")
        if isinstance(declared, (int, float)) and declared > 0:
            if declared > MAX_DECLARED_XY_TOL:
                errors.append(f"dr_xy_tol {declared} exceeds the "
                              f"{MAX_DECLARED_XY_TOL} m maximum")
            else:
                xy_tol = max(xy_tol, float(declared))
        if lo[1] < -below:
            errors.append(f"geometry reaches {lo[1]:.3f} m below the origin; "
                          f"{pivot} allows {-below:.2f} m")
        if lo[1] > 0.10:
            errors.append(f"geometry floats {lo[1]:.3f} m above the origin")
        off = ((lo[0] + hi[0]) / 2) ** 2 + ((lo[2] + hi[2]) / 2) ** 2
        off = off ** 0.5
        info["footprint_offset_m"] = round(off, 4)
        if off > xy_tol:
            errors.append(f"the footprint centre is {off:.2f} m from the "
                          f"origin; {pivot} allows {xy_tol:.2f} m")

    if not collision and lo is not None and (hi[1] - lo[1]) > 0.35 \
            and pivot != "HANG_TOP":
        warnings.append("no '-colonly' collision node on a knee-height or "
                        "taller asset; Godot will fall back to no collision")
    for n in collision:
        if "mesh" not in n:
            errors.append(f"{n.get('name')} is marked -colonly but has no mesh")

    return {"file": name, "errors": errors, "warnings": warnings, "info": info}


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+", help=".glb files to check")
    ap.add_argument("--json", help="write a machine-readable report here")
    args = ap.parse_args()

    results = [check(p) for p in args.files]
    bad = 0
    print(f"Duskroot workshop asset contract {CONTRACT_VERSION}")
    for r in results:
        n_e, n_w = len(r["errors"]), len(r["warnings"])
        bad += n_e
        status = "PASS" if not n_e else "FAIL"
        print(f"\n[{status}] {r['file']}")
        for k in ("root", "triangles", "materials", "size_m_xyz_yup",
                  "collision_nodes", "lod_nodes"):
            if k in r["info"]:
                v = r["info"][k]
                if k == "materials":
                    v = len(v)
                print(f"    {k}: {v}")
        for e in r["errors"]:
            print(f"    ERROR   {e}")
        for w in r["warnings"]:
            print(f"    WARNING {w}")
    if args.json:
        with open(args.json, "w") as fh:
            json.dump({"contract_version": CONTRACT_VERSION,
                       "results": results}, fh, indent=2)
    print(f"\n{len(results)} file(s), {bad} error(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
