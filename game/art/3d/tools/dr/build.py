"""Build-session helper shared by every generator script."""

from __future__ import annotations

import os
import sys

import bpy

from . import core, export, registry, spec

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "..", ".."))
ART3D = os.path.join(ROOT, "game", "art", "3d")


def rel(path):
    return os.path.relpath(path, ROOT)


class Session:
    """One .blend file worth of assets."""

    def __init__(self, blend_name, category_default="PROP"):
        self.blend_name = blend_name
        self.blend_path = os.path.join(ART3D, "source", f"{blend_name}.blend")
        self.category_default = category_default
        self.roots = []
        core.reset_scene()
        self.root_col = bpy.context.scene.collection

    def collection(self, key):
        name = spec.COLLECTIONS[key][0]
        return core.ensure_collection(name, self.root_col)

    def emit(self, asset, category=None, family=None, variant="A",
             lod1=None, tags=(), notes="", grid=None, unwrap=True,
             pivot=spec.PIVOT_GROUND_CENTER, xy_tol=None):
        """Finish, export and register one asset. Returns the root object."""
        category = category or self.category_default
        col = self.collection(category)
        mats = list(asset.mats)
        ncol = len(asset.collisions)
        root = core.finish(asset, col, lod1_ratio=lod1, unwrap=unwrap)

        mesh = bpy.data.objects[f"{asset.id}_Mesh"]
        mesh.data.calc_loop_triangles()
        tris = len(mesh.data.loop_triangles)
        bb = mesh.bound_box
        xs = [v[0] for v in bb]
        ys = [v[1] for v in bb]
        zs = [v[2] for v in bb]
        bbox = (max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))

        family = family or asset.id.split("_")[2]
        sub = spec.COLLECTIONS[category][1]
        out_dir = os.path.join(ART3D, "export", sub)

        export.stamp_metadata(root, {
            "dr_asset_id": asset.id,
            "dr_version": registry.KIT_VERSION,
            "dr_category": category,
            "dr_family": family,
            "dr_variant": variant,
            "dr_pivot": pivot,
            "dr_xy_tol": float(xy_tol) if xy_tol is not None else -1.0,
            "dr_author": registry.KIT_AUTHOR,
            "dr_license": registry.KIT_LICENSE,
            "dr_units": "m",
            "dr_tags": ",".join(tags),
            "dr_notes": notes,
            "dr_grid": ",".join(f"{v:g}" for v in (grid or [])),
            "dr_lod1_ratio": float(lod1) if lod1 else 0.0,
        })

        glb = export.export_asset(root, out_dir)
        lod_path = export.export_lod1(root, out_dir) if lod1 else None

        registry.record(
            asset.id, category, family, variant,
            blend=rel(self.blend_path), glb=rel(glb), bbox=bbox, tris=tris,
            materials=mats,
            collision=(f"{ncol} box/cyl hull(s), -colonly" if ncol else "none"),
            lod1=rel(lod_path) if lod_path else None,
            tags=tags, notes=notes, grid=grid, pivot=pivot,
        )
        self.roots.append(root)
        print(f"  [{category}] {asset.id:38s} {tris:6d} tris  "
              f"{bbox[0]:.2f}x{bbox[1]:.2f}x{bbox[2]:.2f} m  "
              f"mats={len(mats)} col={ncol}")
        return root

    def save(self):
        os.makedirs(os.path.dirname(self.blend_path), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=self.blend_path,
                                    compress=True, relative_remap=True)
        print(f"saved {rel(self.blend_path)}  ({len(self.roots)} assets)")
        return self.blend_path


def manifest_path():
    return os.path.join(ART3D, "docs", "asset_manifest.json")
