"""glTF 2.0 export + on-disk manifest for the Duskroot 3D kit.

One .glb per asset, plus one kit sheet per family. Export settings are fixed
here so every file lands in Godot with the same axis convention, material
handling and node naming.
"""

from __future__ import annotations

import json
import os

import bpy

from . import spec

# Godot 4 reads glTF with +Y up. Blender's exporter converts from +Z up when
# export_yup is on, which is the default and is kept explicit here.
GLTF_SETTINGS = dict(
    export_format="GLB",
    export_yup=True,
    export_apply=True,          # bake modifiers (LOD decimate, none else)
    export_texcoords=True,
    export_normals=True,
    export_tangents=False,
    export_materials="EXPORT",
    export_image_format="AUTO",
    export_cameras=False,
    export_lights=False,
    export_animations=False,
    export_skins=False,
    export_morph=False,
    export_extras=True,         # carries the custom asset metadata
    export_hierarchy_flatten_objs=False,
    use_selection=True,
    export_attributes=False,
)


def _select(objects):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    real = []
    for o in objects:
        o.select_set(True)
        real.append(o)
    if real:
        bpy.context.view_layer.objects.active = real[0]
    return real


def _tree(root):
    out = [root]
    for c in root.children_recursive:
        out.append(c)
    return out


def export_asset(root, out_dir, include_lod=False):
    """Export one asset root (and its children) to <out_dir>/<id>.glb."""
    os.makedirs(out_dir, exist_ok=True)
    objs = [o for o in _tree(root)
            if include_lod or not o.name.endswith("_LOD1")]
    _select(objs)
    path = os.path.join(out_dir, f"{root.name}.glb")
    bpy.ops.export_scene.gltf(filepath=path, **GLTF_SETTINGS)
    return path


def export_lod1(root, out_dir):
    lods = [o for o in root.children_recursive if o.name.endswith("_LOD1")]
    if not lods:
        return None
    os.makedirs(out_dir, exist_ok=True)
    _select(lods)
    path = os.path.join(out_dir, f"{root.name}_lod1.glb")
    bpy.ops.export_scene.gltf(filepath=path, **GLTF_SETTINGS)
    return path


def export_kit(roots, out_dir, kit_name):
    """Export a whole family as one kit sheet for quick browsing in Godot."""
    os.makedirs(out_dir, exist_ok=True)
    objs = []
    for r in roots:
        objs.extend(o for o in _tree(r) if not o.name.endswith("_LOD1"))
    _select(objs)
    path = os.path.join(out_dir, f"{kit_name}.glb")
    bpy.ops.export_scene.gltf(filepath=path, **GLTF_SETTINGS)
    return path


def stamp_metadata(root, meta):
    """Write the workshop asset contract fields onto the glTF root node.

    These survive into Godot as node metadata via export_extras.
    """
    for k, v in meta.items():
        root[k] = v
