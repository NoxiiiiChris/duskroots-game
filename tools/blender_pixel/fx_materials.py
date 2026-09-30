"""Materials of the self-modelled effects (runs inside Blender), used by creature_fx.py.

- flat_material: the creature's toon light on one flat character.json "fx_bands" colour (its own parts).
- glow_material: unlit, the exact energy band colour (the game's glow source).
- ground_material (user 2026-09-30: attack props torn from the ground wear the texture of the ground they
  happen on, sensibly and correctly): the game's terrain textures, <set>_top.png on faces that faced up at rest
  and <set>_side.png on the others, sampled like the terrain shader (terrain_texel.gdshaderinc: 32 texels per
  game metre on a screen-aligned grid, the depth squashed) and toon-lit like the body. Torn-out chunks sample in
  their own object space (the texture sticks to the chunk as it tips or flies; a per-object offset varies it),
  ground surface that stays in place (a widening crack ring, a heaving mound: FxModel.live_parts) samples where
  it is. set_ground() switches the set (character.json "fx_ground"); in the game the real ground under the
  attack is sampled instead (sprite phase).
"""
from __future__ import annotations

import bpy

from blender_render_rig import REPO, load_profile
from creature_material import build_material
from master_common import band_rgba, master_m_per_game_m

REST_ATTR = "fx_rest"          # a vertex's rest position (object space)
TOP_ATTR = "fx_ground_top"     # 1 on faces that faced up at rest (the ground's top texture), 0 on the others
LIVE_ATTR = "fx_ground_live"   # 1 on faces that sample the ground where they are (FxModel.live_parts)
GROUND_TOP_UP = 0.5            # rest normal z above this: a top face
GROUND_PACK = REPO / "game" / "assets" / "runtime" / "world" / "pack" / "terrain"
GROUND_TEXELS_PER_M = 32.0     # terrain_texel.gdshaderinc TERRAIN_TEXELS (per game metre)
GROUND_SQUASH = 0.70710678     # TERRAIN_SQUASH: screen-aligned texels, the depth squashed
GROUND_TILE = 256.0            # texels of one <set>_top.png tile (8 m)
SIDE_TEXELS_PER_M = 24.0       # <set>_side.png: 48 px per 2 m (the game's ramps)
SIDE_TILE = 48.0
SIDE_FALLBACK = {"beach": "desert"}  # sets without a side texture (TerrainPresenter._side_set)
GROUND_TOP_NODE, GROUND_SIDE_NODE = "fx_ground_top_texture", "fx_ground_side_texture"
PATCH_SPREAD = 0.618           # a chunk's random patch offset runs diagonally over the tile (golden ratio)


def flat_material(char: dict, band: str) -> bpy.types.Material:
    """The creature's toon light on one flat "fx_bands" colour."""
    name = f"{char['prefix']}_FXMAT_{band}"
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = build_material(char, char["fx_bands"][band])
        mat.name = name
    return mat


def glow_material(char: dict) -> bpy.types.Material:
    """Unlit, the exact energy band colour (the game's glow source)."""
    name = f"{char['prefix']}_FXMAT_glow"
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = band_rgba(char["bands"], char["style"]["energy_band"])
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    return mat


def game_m_per_master_m(char: dict) -> float:
    return 1.0 / master_m_per_game_m(char, load_profile(char["profile"]))


def _math(nt, op: str, a, b=None):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def _node(nt, kind: str, **props):
    n = nt.nodes.new(kind)
    for k, v in props.items():
        setattr(n, k, v)
    return n


def _uv(nt, u, v):
    n = _node(nt, "ShaderNodeCombineXYZ")
    nt.links.new(u, n.inputs[0])
    nt.links.new(v, n.inputs[1])
    return n.outputs[0]


def _mix(nt, data_type: str, factor, a, b):
    """ShaderNodeMix: factor 0 = a, 1 = b (RGBA sockets 6 / 7 -> output 2, VECTOR 4 / 5 -> output 1)."""
    a_in, b_in, out = {"RGBA": (6, 7, 2), "VECTOR": (4, 5, 1)}[data_type]
    n = _node(nt, "ShaderNodeMix", data_type=data_type)
    nt.links.new(factor, n.inputs[0])
    nt.links.new(a, n.inputs[a_in])
    nt.links.new(b, n.inputs[b_in])
    return n.outputs[out]


def _ground_graph(char: dict):
    """Node graph: the sampling point (a chunk's own rest point plus its per-object offset, or where a live part
    is) -> the game's terrain texel -> top texture, or the side texture on faces that did not face up at rest."""
    per_m = game_m_per_master_m(char)
    texels = GROUND_TEXELS_PER_M * per_m
    side = SIDE_TEXELS_PER_M * per_m / SIDE_TILE
    tile_m = GROUND_TILE / texels  # master metres of one top tile

    def graph(nt):
        rest = _node(nt, "ShaderNodeAttribute", attribute_type="GEOMETRY", attribute_name=REST_ATTR)
        info = _node(nt, "ShaderNodeObjectInfo")
        offset = _node(nt, "ShaderNodeVectorMath", operation="SCALE")  # every chunk shows another patch
        offset.inputs[0].default_value = (tile_m, tile_m * PATCH_SPREAD, 0.0)
        nt.links.new(info.outputs["Random"], offset.inputs["Scale"])
        own = _node(nt, "ShaderNodeVectorMath", operation="ADD")
        nt.links.new(rest.outputs["Vector"], own.inputs[0])
        nt.links.new(offset.outputs[0], own.inputs[1])
        here = _node(nt, "ShaderNodeNewGeometry")  # the deformed world position
        live = _node(nt, "ShaderNodeAttribute", attribute_type="GEOMETRY", attribute_name=LIVE_ATTR)
        point = _mix(nt, "VECTOR", live.outputs["Fac"], own.outputs[0], here.outputs["Position"])
        xyz = _node(nt, "ShaderNodeSeparateXYZ")
        nt.links.new(point, xyz.inputs[0])
        x, y, z = xyz.outputs["X"], xyz.outputs["Y"], xyz.outputs["Z"]
        u = _math(nt, "DIVIDE", _math(nt, "ADD", _math(nt, "FLOOR", _math(nt, "MULTIPLY", x, texels)), 0.5), GROUND_TILE)
        depth = _math(nt, "MULTIPLY", y, -GROUND_SQUASH * texels)  # down the screen = toward the camera (-Y)
        v = _math(nt, "SUBTRACT", 1.0,
                  _math(nt, "DIVIDE", _math(nt, "ADD", _math(nt, "FLOOR", depth), 0.5), GROUND_TILE))
        top = _node(nt, "ShaderNodeTexImage", name=GROUND_TOP_NODE, interpolation="Closest", extension="REPEAT")
        nt.links.new(_uv(nt, u, v), top.inputs["Vector"])
        side_tex = _node(nt, "ShaderNodeTexImage", name=GROUND_SIDE_NODE, interpolation="Closest", extension="REPEAT")
        nt.links.new(_uv(nt, _math(nt, "MULTIPLY", _math(nt, "ADD", x, y), side), _math(nt, "MULTIPLY", z, side)),
                     side_tex.inputs["Vector"])
        flag = _node(nt, "ShaderNodeAttribute", attribute_type="GEOMETRY", attribute_name=TOP_ATTR)
        return _mix(nt, "RGBA", flag.outputs["Fac"], side_tex.outputs[0], top.outputs[0])
    return graph


def ground_material(char: dict) -> bpy.types.Material:
    """The creature's toon light on the ground texture (see the module notes), set to the default set."""
    name = f"{char['prefix']}_FXMAT_ground"
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = build_material(char, _ground_graph(char))
        mat.name = name
        set_ground(char, char["fx_ground"]["default"])
    return mat


def set_ground(char: dict, ground_set: str) -> None:
    """Dress every ground part in one of the game's terrain sets (grass, stone, snow, desert, swamp, ...)."""
    mat = bpy.data.materials.get(f"{char['prefix']}_FXMAT_ground")
    if mat is None:
        raise ValueError(f"{char['prefix']}: no FX ground material (character.json fx_ground without ground parts?)")
    nodes = mat.node_tree.nodes
    for node, path in ((GROUND_TOP_NODE, GROUND_PACK / f"{ground_set}_top.png"),
                       (GROUND_SIDE_NODE, GROUND_PACK / f"{SIDE_FALLBACK.get(ground_set, ground_set)}_side.png")):
        img = bpy.data.images.load(str(path), check_existing=True)
        img.colorspace_settings.name = "sRGB"
        nodes[node].image = img
