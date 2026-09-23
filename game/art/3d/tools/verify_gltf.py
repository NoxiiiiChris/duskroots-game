#!/usr/bin/env python3
"""Verify every exported .glb against the Blender validation report.

Pure Python - no Blender needed. Checks the things that only exist on the
export side: node naming, root metadata, material naming, self-containment,
the +Y-up axis conversion, and that the exported triangle count and bounding
box actually match the source asset.

    python3 verify_gltf.py
"""

import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ART3D = os.path.abspath(os.path.join(HERE, ".."))
ROOT = os.path.abspath(os.path.join(ART3D, "..", "..", ".."))

COMPONENT = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
NTYPE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    with open(path, "rb") as fh:
        magic, ver, total = struct.unpack("<III", fh.read(12))
        if magic != 0x46546C67:
            raise ValueError("not a GLB")
        clen, ctype = struct.unpack("<II", fh.read(8))
        js = json.loads(fh.read(clen).decode("utf-8"))
    return js, ver, total


def tri_count(js):
    n = 0
    for mesh in js.get("meshes", []):
        for prim in mesh.get("primitives", []):
            mode = prim.get("mode", 4)
            if mode != 4:
                continue
            if "indices" in prim:
                n += js["accessors"][prim["indices"]]["count"] // 3
            else:
                n += js["accessors"][prim["attributes"]["POSITION"]]["count"] // 3
    return n


def mesh_bbox(js, node_filter=None):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for node in js.get("nodes", []):
        if "mesh" not in node:
            continue
        if node_filter and not node_filter(node.get("name", "")):
            continue
        for prim in js["meshes"][node["mesh"]].get("primitives", []):
            acc = js["accessors"][prim["attributes"]["POSITION"]]
            if "min" not in acc:
                continue
            for i in range(3):
                lo[i] = min(lo[i], acc["min"][i])
                hi[i] = max(hi[i], acc["max"][i])
    if lo[0] > 1e8:
        return None
    return [round(hi[i] - lo[i], 4) for i in range(3)], lo, hi


def main():
    rep_path = os.path.join(ART3D, "docs", "validation_report.json")
    blend = {a["asset_id"]: a for a in json.load(open(rep_path))["assets"]}

    errors, warnings, checked = [], [], 0
    seen = set()

    for sub in sorted(os.listdir(os.path.join(ART3D, "export"))):
        d = os.path.join(ART3D, "export", sub)
        if not os.path.isdir(d):
            continue
        for fn in sorted(os.listdir(d)):
            if not fn.endswith(".glb"):
                continue
            path = os.path.join(d, fn)
            aid = fn[:-4]
            is_lod = aid.endswith("_lod1")
            base = aid[:-5] if is_lod else aid
            rel = os.path.relpath(path, ROOT)
            checked += 1

            def err(m):
                errors.append(f"{rel}: {m}")

            def warn(m):
                warnings.append(f"{rel}: {m}")

            try:
                js, ver, total = read_glb(path)
            except Exception as e:
                err(f"unreadable ({e})")
                continue

            if js.get("asset", {}).get("version") != "2.0":
                err("not glTF 2.0")
            if os.path.getsize(path) != total:
                err("GLB length header does not match the file size")

            for b in js.get("buffers", []):
                if "uri" in b:
                    err(f"external buffer reference {b['uri']!r}")
            for im in js.get("images", []):
                if "uri" in im:
                    err(f"external image reference {im['uri']!r}")

            for m in js.get("materials", []):
                if not m.get("name", "").startswith("DR_MAT_"):
                    err(f"material {m.get('name')!r} is outside the DR_MAT namespace")

            names = [n.get("name", "") for n in js.get("nodes", [])]
            if is_lod:
                if names != [f"{base}_LOD1"]:
                    err(f"unexpected LOD node names {names}")
                seen.add(aid)
                continue

            seen.add(aid)
            roots = [n for n in js["nodes"] if n.get("name") == base]
            if not roots:
                err(f"no root node named {base}")
                continue
            root = roots[0]
            if "mesh" in root:
                err("root node carries mesh data; it must be an empty transform")
            ex = root.get("extras") or {}
            for key in ("dr_asset_id", "dr_version", "dr_category", "dr_pivot",
                        "dr_license", "dr_author", "dr_units"):
                if key not in ex:
                    err(f"root node is missing metadata {key}")
            if ex.get("dr_asset_id") != base:
                err(f"metadata asset id {ex.get('dr_asset_id')!r} != filename")
            if ex.get("dr_units") != "m":
                err("metadata does not declare metre units")

            if f"{base}_Mesh" not in names:
                err("no <id>_Mesh node")
            if any(n.endswith("_LOD1") for n in names):
                err("LOD mesh leaked into the base export")

            src = blend.get(base)
            if src is None:
                warn("no entry in the Blender validation report")
            else:
                exp_tris = tri_count(js)
                col_nodes = [n for n in names if n.endswith("-colonly")]
                if len(col_nodes) != src.get("collision_hulls", 0):
                    err(f"{len(col_nodes)} collision nodes exported, "
                        f"{src.get('collision_hulls')} authored")
                bb = mesh_bbox(js, lambda n: n.endswith("_Mesh"))
                if bb is None:
                    err("no positional data")
                else:
                    size, lo, hi = bb
                    b = src["bbox_m"]
                    # Blender +Z up -> glTF +Y up: (x, z, y).
                    want = [round(b["x"], 4), round(b["z"], 4), round(b["y"], 4)]
                    if max(abs(size[i] - want[i]) for i in range(3)) > 0.02:
                        err(f"bbox {size} does not match the source {want} "
                            f"under the +Y-up conversion")
                    if lo[1] < -0.001 and src.get("min_z", 0) >= -0.001:
                        err("export dips below the ground plane but the source does not")
                    mesh_tris = exp_tris - sum(
                        tri_count_of(js, n) for n in js["nodes"]
                        if n.get("name", "").endswith("-colonly"))
                    if abs(mesh_tris - src.get("tris", 0)) > 2:
                        err(f"{mesh_tris} exported triangles vs {src.get('tris')} authored")

    for aid, rec in blend.items():
        if aid not in seen:
            errors.append(f"{aid}: authored but never exported")

    print(f"checked {checked} glTF files against {len(blend)} authored assets")
    print(f"ERRORS   {len(errors)}")
    print(f"WARNINGS {len(warnings)}")
    for e in errors:
        print(f"  ERROR  {e}")
    for w in warnings[:20]:
        print(f"  WARN   {w}")
    out = os.path.join(ART3D, "docs", "gltf_verification.json")
    with open(out, "w") as fh:
        json.dump({"checked": checked, "errors": errors,
                   "warnings": warnings}, fh, indent=2)
    print("GLTF_VERIFY_DONE")
    return 1 if errors else 0


def tri_count_of(js, node):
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


if __name__ == "__main__":
    sys.exit(main())
