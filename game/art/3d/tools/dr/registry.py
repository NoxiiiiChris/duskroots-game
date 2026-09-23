"""Asset registry: the machine-readable index of everything the kit ships.

Every generator appends to this; build_all.py writes it to
game/art/3d/docs/asset_manifest.json for Godot-side integration and for the
validation report.
"""

from __future__ import annotations

import json
import os
from datetime import date

KIT_VERSION = "1.0.0"
KIT_LICENSE = "Project-internal (Duskroot). Generated original geometry."
KIT_AUTHOR = "Claude Code (Duskroot 3D workstream)"

_ENTRIES = []


def record(asset_id, category, family, variant, *, blend, glb, bbox, tris,
           materials, collision, lod1=None, tags=(), notes="", grid=None,
           pivot="GROUND_CENTER"):
    _ENTRIES.append(dict(
        asset_id=asset_id,
        version=KIT_VERSION,
        category=category,
        family=family,
        variant=variant,
        source_blend=blend,
        export_glb=glb,
        export_lod1=lod1,
        bbox_m=dict(zip(("x", "y", "z"), [round(v, 4) for v in bbox])),
        triangles=tris,
        materials=sorted(materials),
        collision=collision,
        pivot=pivot,
        grid_footprint=grid,
        tags=list(tags),
        notes=notes,
        author=KIT_AUTHOR,
        license=KIT_LICENSE,
    ))


def entries():
    return list(_ENTRIES)


def load(path):
    global _ENTRIES
    if os.path.exists(path):
        with open(path) as fh:
            _ENTRIES = json.load(fh).get("assets", [])
    return _ENTRIES


def write(path, extra=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    doc = {
        "schema_version": 1,
        "kit_version": KIT_VERSION,
        "generated": date.today().isoformat(),
        "author": KIT_AUTHOR,
        "license": KIT_LICENSE,
        "units": "metres (1 Blender unit = 1 Godot unit)",
        "up_axis_export": "+Y (glTF), authored +Z in Blender",
        "assets": sorted(_ENTRIES, key=lambda e: e["asset_id"]),
    }
    if extra:
        doc.update(extra)
    with open(path, "w") as fh:
        json.dump(doc, fh, indent=2)
    return path
