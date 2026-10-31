"""Helpers shared by every Blender master builder (runs inside Blender): scene setup, texture I/O, colour
maths, toon ramps, IK pole calibration, rig finishing and vertex-weight assignment. Used by creature_master.py
(fragment mobs), creature_material.py, creature_rig.py and the Fadenfuchs, Moosling, Slime and Rifthollow
builders."""
from __future__ import annotations

import math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

TIMELINE_FPS = 24          # action timeline (keys >= 2 frames apart, pipeline style rule)
ROOT_DISPLAY_SIZE = 0.3    # direction-root empty, viewport only
POLE_SEARCH_TENTHS = (-1800, 1800, 5)  # pole-angle search range and step in 0.1 degrees
WEIGHT_EPS = 1e-4          # vertex weights below this are not stored


# ---------------------------------------------------------------- scene
def ensure_collection(name: str, parent=None) -> bpy.types.Collection:
    col = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    parent = parent or bpy.context.scene.collection
    if col.name not in parent.children:
        parent.children.link(col)
    return col


def move_to_collection(obj, col) -> None:
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def reset_scene() -> None:
    """Remove all scene content so the build is reproducible in a live session too."""
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.cameras,
                 bpy.data.lights, bpy.data.actions, bpy.data.images, bpy.data.worlds):
        for block in list(coll):
            coll.remove(block)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)


def new_scene(char: dict) -> tuple[bpy.types.Scene, bpy.types.Collection, bpy.types.Collection, bpy.types.Object]:
    """Empty scene with the <prefix>, _GEO and _RIG collections and the direction root (rotated per facing).
    Returns (scene, geo collection, rig collection, root)."""
    prefix = char["prefix"]
    reset_scene()
    scene = bpy.context.scene
    scene.name = prefix
    top = ensure_collection(prefix)
    geo_col = ensure_collection(f"{prefix}_GEO", top)
    rig_col = ensure_collection(f"{prefix}_RIG", top)
    root = bpy.data.objects.new(char["direction_root"], None)
    root.empty_display_type = "ARROWS"
    root.empty_display_size = ROOT_DISPLAY_SIZE
    rig_col.objects.link(root)
    return scene, geo_col, rig_col, root


def save_blend_copy(path: Path, images: list[bpy.types.Image]) -> None:
    """Save a self-contained copy (variants and checks): the textures packed, the master untouched."""
    path.parent.mkdir(parents=True, exist_ok=True)
    for img in images:
        img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=str(path), copy=True, compress=True)
    for img in images:
        img.unpack(method="REMOVE")


# ---------------------------------------------------------------- textures and colour
def luma(rgb: np.ndarray) -> np.ndarray:
    return rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114


def hsv(px: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = px[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    sat = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0.0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    safe = np.maximum(d, 1e-6)
    hue = np.where(mx == r, ((g - b) / safe) % 6.0, np.where(mx == g, (b - r) / safe + 2.0, (r - g) / safe + 4.0))
    return hue * 60.0, sat, mx


def srgb_to_linear(c: float) -> float:
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def band_rgba(bands: dict, key: str) -> tuple[float, float, float, float]:
    """Linear RGBA of a character.json sRGB 0-255 band (for node default values)."""
    r, g, b = bands[key]
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), 1.0)


def constant_ramp(nt, stops: list, x: float, y: float) -> bpy.types.Node:
    """ColorRamp node with CONSTANT steps: stops [(position, rgba), ...] from position 0."""
    node = nt.nodes.new("ShaderNodeValToRGB")
    node.location = (x, y)
    ramp = node.color_ramp
    ramp.interpolation = "CONSTANT"
    while len(ramp.elements) > 1:
        ramp.elements.remove(ramp.elements[-1])
    ramp.elements[0].position = stops[0][0]
    ramp.elements[0].color = stops[0][1]
    for pos, col in stops[1:]:
        e = ramp.elements.new(pos)
        e.color = col
    return node


def new_node(nt, kind: str, **props) -> bpy.types.Node:
    """A node of `kind` with the given attributes set."""
    n = nt.nodes.new(kind)
    for k, v in props.items():
        setattr(n, k, v)
    return n


def math_node(nt, op: str, a=None, b=None):
    """ShaderNodeMath output: numbers become input values, sockets are linked, None stays unset."""
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        elif v is not None:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def view_depth(nt, near: float, span: float):
    """Socket: the camera view depth mapped to 0..1 over near .. near + span (data passes, Raw)."""
    cam = nt.nodes.new("ShaderNodeCameraData")
    return math_node(nt, "DIVIDE", math_node(nt, "SUBTRACT", cam.outputs["View Z Depth"], near), span)


def emission_override(name: str) -> tuple[bpy.types.Material, bpy.types.NodeTree, bpy.types.Node]:
    """A new material whose surface is one Emission node (data passes rendered with the Raw view transform)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat, nt, emit


def save_png(pixels: np.ndarray, path: Path, non_color: bool) -> bpy.types.Image:
    h, w = pixels.shape[:2]
    img = bpy.data.images.new(path.stem, w, h, alpha=True)
    img.pixels.foreach_set(pixels.astype(np.float32).ravel())
    path.parent.mkdir(parents=True, exist_ok=True)
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    out = bpy.data.images.load(str(path), check_existing=False)
    out.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return out


def image_pixels(img: bpy.types.Image) -> np.ndarray:
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)  # stored (sRGB-encoded) values, rows bottom-up
    return px.reshape(h, w, 4)


def base_texture(char: dict, src: bpy.types.Image) -> np.ndarray:
    """The GLB base colour at source_model "texture_size", opaque (rows bottom-up like the image)."""
    size = char["source_model"]["texture_size"]
    img = src.copy()
    img.scale(size, size)
    px = image_pixels(img)
    bpy.data.images.remove(img)
    px[..., 3] = 1.0
    return px


def drop_glb_images(source_tex: bpy.types.Image) -> None:
    """Remove the GLB's source base colour and its unused metallic/roughness and normal maps."""
    bpy.data.images.remove(source_tex)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)


# ---------------------------------------------------------------- rig and weights
def smoothstep(a: float, b: float, x: np.ndarray | float) -> np.ndarray | np.float64:
    """Smoothstep from 0 at a to 1 at b."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def master_m_per_game_m(char: dict, profile: dict) -> float:
    """Master metres per game metre: the profile's master metres per pixel over the game's pixel size."""
    return (profile["ortho_scale"] / profile["logical_width"]) / char["source_model"]["game_pixel_size"]


def loose_shells(mesh) -> np.ndarray:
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


def shell_blue_over_red(mesh, px: np.ndarray, shell: np.ndarray) -> np.ndarray:
    """Per shell index the mean of blue minus red (sRGB 0-1) of the base texture `px` under its UVs."""
    n = len(mesh.vertices)
    h, w = px.shape[:2]
    uv = np.empty(len(mesh.loops) * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    loop_vertex = np.empty(len(mesh.loops), dtype=np.int64)
    mesh.loops.foreach_get("vertex_index", loop_vertex)
    col = px[np.clip(((uv[:, 1] % 1.0) * h).astype(int), 0, h - 1),
             np.clip(((uv[:, 0] % 1.0) * w).astype(int), 0, w - 1), :3]
    loop_shell = shell[loop_vertex]
    count = np.maximum(np.bincount(loop_shell, minlength=n), 1)
    return (np.bincount(loop_shell, col[:, 2], n) - np.bincount(loop_shell, col[:, 0], n)) / count


def inverse_distance_weights(co: np.ndarray, segments: dict[str, tuple], power: float) -> dict[str, np.ndarray]:
    """Per bone name the share of every point, 1 / distance to its segment (head, tail) ^ power, normalised
    over the given bones (the shares sum to 1 per point)."""
    inv = {name: 1.0 / np.maximum(segment_distance(co, head, tail), WEIGHT_EPS) ** power
           for name, (head, tail) in segments.items()}
    total = sum(inv.values())
    return {name: w / total for name, w in inv.items()}


def segment_distance(co: np.ndarray, a: Vector, b: Vector) -> np.ndarray:
    a, b = np.array(a), np.array(b)
    ab = b - a
    t = np.clip(((co - a) @ ab) / max(ab @ ab, 1e-12), 0.0, 1.0)
    return np.linalg.norm(co - (a + t[:, None] * ab), axis=1)


def calibrate_pole(rig, con, chain: list[str]) -> float:
    """Pole angle that keeps the rest pose unchanged (searched, so it holds for any proportions)."""
    best = (0.0, 1e9)
    for tenth in range(*POLE_SEARCH_TENTHS):
        con.pole_angle = math.radians(tenth / 10)
        bpy.context.view_layer.update()
        err = 0.0
        for n in chain:
            q = rig.pose.bones[n].matrix.to_quaternion()
            err += q.rotation_difference(rig.data.bones[n].matrix_local.to_quaternion()).angle
        if err < best[1]:
            best = (con.pole_angle, err)
    return best[0]


def finish_rig(rig) -> None:
    """Euler XYZ on every pose bone (the actions key rotation_euler) and the CONTROLS / DEFORM bone
    collections."""
    for p in rig.pose.bones:
        p.rotation_mode = "XYZ"
    arm = rig.data
    ctrl = arm.collections.new("CONTROLS")
    dfm = arm.collections.new("DEFORM")
    for b in arm.bones:
        (dfm if b.use_deform else ctrl).assign(b)


def assign_weights(body, rig, weights: dict[str, np.ndarray], eps: float = WEIGHT_EPS) -> dict:
    """Replace the vertex groups by `weights` (bone -> per-vertex weight, weights <= eps dropped; 0.0 keeps every
    positive weight) and deform the body with the rig. Returns the vertex count per bone."""
    body.vertex_groups.clear()
    stats = {}
    for name, w in weights.items():
        vg = body.vertex_groups.new(name=name)
        idx = np.nonzero(w > eps)[0]
        for i in idx:
            vg.add([int(i)], float(w[i]), "REPLACE")
        stats[name] = int(len(idx))
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    return stats
