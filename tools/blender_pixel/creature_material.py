"""Toon material and glow mask of the Blender-pipeline creatures (runs inside Blender).

build_material: flat toon light steps on the baked base colour, glow texels in the exact energy band colour.
glow_mask: character.json "glow" rules (fragment mobs); the Fadenfuchs threads and Moosling cracks bring
their own masks.
"""
from __future__ import annotations

import bpy
import numpy as np

from master_common import band_rgba, constant_ramp, hsv, loose_shells, shell_blue_over_red, srgb_to_linear

LIGHT_MAX = 1.25  # ramp colours hold multiplier / LIGHT_MAX (a ramp stop cannot exceed 1)
UV_EDGE_TOLERANCE = 0.05   # barycentric slack so glow texels along UV seams are not lost
TOON_ALBEDO = 0.8          # grey of the toon light's diffuse (the Diffuse BSDF default the light steps were tuned on)


# ---------------------------------------------------------------- glow mask
def _group_weight(body, names: list[str]) -> np.ndarray:
    """Per-vertex sum of the GLB's UniRig weights of the listed groups."""
    n = len(body.data.vertices)
    wanted = set(names)
    idx = {g.index for g in body.vertex_groups if g.name in wanted}
    w = np.zeros(n)
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in idx:
                w[v.index] += g.weight
    return w


def _uv_area(body, vertex_ok: np.ndarray, size: int) -> np.ndarray:
    """Texels covered (in UV space) by the triangles whose three vertices are all vertex_ok."""
    mesh = body.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    area = np.zeros((size, size), dtype=bool)
    for t in mesh.loop_triangles:
        if not all(vertex_ok[v] for v in t.vertices):
            continue
        T = np.array([uv[l].uv for l in t.loops]) * size
        x0, y0 = np.floor(T.min(0)).astype(int)
        x1, y1 = np.ceil(T.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(max(0, x0), min(size, x1 + 1)), np.arange(max(0, y0), min(size, y1 + 1)))
        q = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], 1)
        v0, v1 = T[1] - T[0], T[2] - T[0]
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-12:
            continue
        w = q - T[0]
        b1 = (w[:, 0] * v1[1] - v1[0] * w[:, 1]) / den
        b2 = (v0[0] * w[:, 1] - w[:, 0] * v0[1]) / den
        tol = UV_EDGE_TOLERANCE
        inside = (b1 >= -tol) & (b2 >= -tol) & (b1 + b2 <= 1.0 + tol)
        pts = q[inside].astype(int)
        area[pts[:, 1], pts[:, 0]] = True
    return area


def glow_mask(char: dict, body, px: np.ndarray) -> tuple[np.ndarray, dict]:
    """character.json "glow" "rules" (OR-ed): colour limits on the base texture (hue [lo, hi] degrees,
    min_sat, max_sat, min_value), optionally only on the body parts whose GLB UniRig weight over
    "bones" reaches "min_weight" and never where "exclude_bones" reach it. Returns the texel mask
    (rows bottom-up like the image) and the texel count per rule."""
    cfg = char.get("glow")
    size = px.shape[0]
    mask = np.zeros((size, size), dtype=bool)
    stats = {}
    if not cfg:
        return mask, stats
    hue, sat, val = hsv(px)
    for rule in cfg["rules"]:
        lo, hi = rule.get("hue", [0.0, 360.0])
        colour = ((hue >= lo) & (hue <= hi) if lo <= hi else (hue >= lo) | (hue <= hi))
        colour &= (sat >= rule.get("min_sat", 0.0)) & (sat <= rule.get("max_sat", 1.0))
        colour &= val >= rule.get("min_value", 0.0)
        if "bones" in rule:
            colour &= _uv_area(body, _group_weight(body, rule["bones"]) >= rule.get("min_weight", 0.5), size)
        if "exclude_bones" in rule:
            colour &= ~_uv_area(body, _group_weight(body, rule["exclude_bones"]) >= rule.get("min_weight", 0.5), size)
        stats[rule["name"]] = int(colour.sum())
        mask |= colour
    return mask, stats


def inner_glow_ids(body, px: np.ndarray, blue_over_red: float) -> np.ndarray:
    """Per vertex the number of its crystal (1, 2, ...; 0 on everything else) for a figure lit from inside
    (character.json cplus "inner_glow"): every loose shell whose mean base colour has at least `blue_over_red`
    blue over red is one crystal, so the post lights it as one and the game can step it on its own."""
    shell = loose_shells(body.data)
    ice = shell_blue_over_red(body.data, px, shell) >= blue_over_red
    number = np.zeros(len(shell), dtype=np.int64)
    glowing = np.unique(shell[ice[shell]])
    number[glowing] = np.arange(1, len(glowing) + 1)
    return number[shell]


# ---------------------------------------------------------------- material
def toon_light(nt, x: float, y: float):
    """The light the toon steps read: TOON_ALBEDO grey diffuse -> Shader to RGB -> luminance (the data pass reads
    the same)."""
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse"); diff.location = (x, y)
    diff.inputs["Color"].default_value = (TOON_ALBEDO, TOON_ALBEDO, TOON_ALBEDO, 1.0)
    d2rgb = nt.nodes.new("ShaderNodeShaderToRGB"); d2rgb.location = (x + 200, y)
    nt.links.new(diff.outputs[0], d2rgb.inputs[0])
    bw = nt.nodes.new("ShaderNodeRGBToBW"); bw.location = (x + 380, y)
    nt.links.new(d2rgb.outputs["Color"], bw.inputs[0])
    return bw.outputs[0]


def build_material(char: dict, base, glow: bpy.types.Image | None = None) -> bpy.types.Material:
    """Flat toon light: diffuse -> Shader to RGB -> constant ramp of multipliers on the base colour: an image
    texture, one flat sRGB 0-255 colour (an FX mesh) or base(node_tree) -> colour socket (a node graph, e.g. the
    FX ground texture). Glow texels (the mask's red channel: glow rules, Fadenfuchs threads, Moosling cracks)
    are emitted in the exact style "energy_band" colour (the game's glow source)."""
    prefix = char["prefix"]
    mat = bpy.data.materials.new(f"{prefix}_MAT_toon")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (1200, 0)
    uv = None
    if isinstance(base, bpy.types.Image) or glow is not None:  # texture lookups need the UV map
        uv = nt.nodes.new("ShaderNodeUVMap"); uv.location = (-900, 200)
        uv.uv_map = char.get("uv_map", "UVMap")
    if isinstance(base, bpy.types.Image):
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-650, 250)
        tex.image = base; tex.interpolation = "Linear"; tex.name = f"{prefix}_base"
        L(uv.outputs[0], tex.inputs["Vector"])
        colour = tex.outputs[0]
    elif callable(base):
        colour = base(nt)
    else:
        tex = nt.nodes.new("ShaderNodeRGB"); tex.location = (-650, 250)
        tex.outputs[0].default_value = tuple(srgb_to_linear(c) for c in base) + (1.0,)
        colour = tex.outputs[0]
    light = toon_light(nt, -900, -100)
    grey = [(pos, (mult / LIGHT_MAX,) * 3 + (1.0,)) for pos, mult in char["light"]["steps"]]
    ramp_node = constant_ramp(nt, grey, -340, -100)
    ramp_node.name = f"{prefix}_light_steps"
    L(light, ramp_node.inputs[0])
    sep = nt.nodes.new("ShaderNodeRGBToBW"); sep.location = (-60, -100)
    L(ramp_node.outputs["Color"], sep.inputs[0])
    gain = nt.nodes.new("ShaderNodeMath"); gain.location = (120, -100)
    gain.operation = "MULTIPLY"; gain.inputs[1].default_value = LIGHT_MAX
    L(sep.outputs[0], gain.inputs[0])
    lit = nt.nodes.new("ShaderNodeVectorMath"); lit.location = (320, 150)
    lit.operation = "SCALE"
    L(colour, lit.inputs[0])
    L(gain.outputs[0], lit.inputs["Scale"])
    colour_out = lit.outputs[0]
    if glow is not None:
        gtex = nt.nodes.new("ShaderNodeTexImage"); gtex.location = (-650, -400)
        gtex.image = glow; gtex.interpolation = "Closest"; gtex.name = f"{prefix}_glow"
        L(uv.outputs[0], gtex.inputs["Vector"])
        gsep = nt.nodes.new("ShaderNodeSeparateColor"); gsep.location = (-350, -400)
        L(gtex.outputs["Color"], gsep.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix"); mix.location = (620, 100)
        mix.data_type = "RGBA"; mix.name = f"{prefix}_glow_mix"
        L(gsep.outputs["Red"], mix.inputs["Factor"])
        L(lit.outputs[0], mix.inputs[6])
        mix.inputs[7].default_value = band_rgba(char["bands"], char["style"]["energy_band"])
        colour_out = mix.outputs[2]
    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (900, 0)
    L(colour_out, emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat
