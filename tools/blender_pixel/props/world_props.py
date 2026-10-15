"""World props from the split source GLBs (Blender pipeline queue 4).

    python3 tools/blender_pixel/props/world_props.py build [--post-only] [--only trees_03,rocks_bushes_07]

Sources: `art/blender/props/<set>/source/<set>_split.glb`, made by
`split_sources.py` (one named object per prop). Static props, one view: the
game camera's elevation (35.26 deg) from the front, orthographic, 4x
supersampled. Passes per prop: albedo (texture colour as emission), light
(white clay under the sun), depth (near = white), normal (camera space, the
sprite normal map), up (world normal z, for biome caps) and, on crystal
rocks, crystal (planar prism facets). Reworked trees (tree_look.py) add
toplight (white clay under a sun from the upper left) and take their crown
look from there.

Binding look "C+" (user 2026-09-27, for ALL props, also future ones): world
pixel art at 24 px per metre that reads hand-drawn and fits Duskroot. The
model's own colours are clustered into material colours (greens lean teal),
each gets a hard five-tone ramp (line, deep shadow, shadow, base, light;
navy-leaning shadows, warm lights); the tone comes from the light pass, a
texture high-pass adds detail, a depth jump to a nearer neighbour draws a dark
inner line (clump and rock-face edges); single pixels fold into their
neighbours; the pack's navy outline. Uniform scaling only (never one axis).

Rocks sit in the ground (user 2026-10-02): a rock whose base hangs above
its lowest point is lowered onto that base and cut at the ground
(`seat_in_ground`).

Rocks get a cap per biome on upward faces (moss, swamp moss, snow, sand
dust, bare; the magic biome's violet moss on the rocks it scatters). Crystal rocks keep their prisms light grey; a mask texture lets
the prop shader tint them with the biome's element (`crystal_element`,
`WorldRemnants.BIOME_FORCE`) and make them glow.

Writes `game/assets/runtime/world/props/blender/<id>.png` (+ `_n.png` normal
map with view depth in alpha, + `_crystal.png` mask), `provenance.json`, the
catalogue entries in `game/assets/registry/biome_props.json` (status review;
`depth_m`/`depth_origin_m` turn the alpha into true depth, `--depth-only`
refreshes just those from the build passes).
The 2D pack props are gone (user 2026-09-27); the new props share the pack's
former weight sums per biome and category (PACK_WEIGHTS). Contact sheets:
`build/props/world/sheet_<category>.png`.

The Ancient traces (A3 teaser, `ancient_traces` split set) go through the
same C+ post as stone without caps and keep their ids, runtime folder
(`game/assets/runtime/world/props/ancient_traces/`), heights and `ancient`
field; `WorldRemnants.trace_candidate` places them (empty `biomes`).
"""
from __future__ import annotations

import colorsys
import hashlib
import json
import math
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    import bpy
    from mathutils import Vector

REPO = Path(__file__).resolve().parents[3]
BUILD = REPO / "build/props/world"
RUNTIME = REPO / "game/assets/runtime/world/props/blender"
RES_ROOT = "res://assets/runtime/world/props/blender"
TRACE_RUNTIME = REPO / "game/assets/runtime/world/props/ancient_traces"
TRACE_RES_ROOT = "res://assets/runtime/world/props/ancient_traces"
SETS = ("trees", "rocks_bushes", "ancient_traces")
REGISTRY = REPO / "game/assets/registry/biome_props.json"
BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"
PX_PER_METRE = 24
SUPERSAMPLE = 4
ELEVATION_DEG = 35.264
OUTLINE = (5, 9, 24, 255)

# Look C+ parameters.
CLUSTERS = 6              # material colours per prop
CUTS = (0.2, 0.5, 0.82)   # light quantiles between the four body tones
HIGHPASS = 14             # luma difference to the 4 neighbours for one tone step
LINE_M = 0.12             # depth jump (metres) that draws an inner line
LIGHT_HUE = 0.14          # lights lean warm yellow
SHADOW_HUE = 0.64         # shadows lean navy
TEAL_HUE = 0.47           # greens lean towards the pack's teal foliage

# Review 2026-09-27 ("trunks too green, rocks/crystals washed out, more
# texture and structure"): mossy bark turns bark brown, stone gets crease
# lines from the normal map and texture cracks, crystals get light facet edges.
BARK_TOP = 0.42           # share of the tree height that counts as trunk/roots
BARK_HUE = 0.07
LEAF_SAT = 0.55           # saturated greens (hanging leaves) stay leaves
BARK_WARM_SAT = 0.7       # saturated oranges low on the tree stay leaves
# The swamp tree is moss-covered by design; willow and wisteria hang their
# dull leaves down to the ground.
NO_BARK_TREES = [6, 14, 17]
TREE_CLUSTERS = 9
CREASE_DOT = 0.82         # neighbour normals below this dot form an edge
CRACK = 24                # texture luma below the 4-neighbour mean -> crack
STONE_HIGHPASS = 9
STONE_LINE_M = 0.05       # finer depth seams between rock chunks
STONE_CUTS = (0.15, 0.42, 0.72)
# Furniture (furniture_props.py): more material colours per piece (wood,
# linen, blanket, brass and glow must not merge) and only strong texture
# steps (board seams), so flat cloth and planks read clean.
FURNITURE_CLUSTERS = 10
FURNITURE_HIGHPASS = 30
# Large evenly lit furniture faces (blanket, table top) sit right on a light
# quantile; a pixel only steps up past a cut by this margin (no speckle).
FURNITURE_LIGHT_MARGIN = 0.02
CRYSTAL_PART_SHARE = 0.3  # facet share of a loose part that makes it crystal
# Tree collision is the trunk: the visible ground band (lowest 5 % of the
# height, 10-90 % of its pixel spread) and at most 45 % of the sprite width,
# so pine skirts and willow curtains stay walk-past.
TRUNK_BAND = 0.05
TRUNK_MAX_SHARE = 0.45
# Light of the light pass: the sun's rotation (XYZ euler, degrees), its energy
# and the ambient strength. A job's "top_light" (tree_look.TOP_LIGHT) adds a
# second light pass in the same format.
PROP_LIGHT = {"sun_deg": (40.0, 0.0, -35.0), "energy": 1.6, "ambient": 0.12}
# Ground contact (user 2026-09-27: props looked pasted on): pixels whose
# surface lies below FOOT_M get no outline towards the ground and one tone
# darker (contact occlusion); rock pixels below BOUNCE_M pick up the colour
# of the biome ground they stand on (terrain_art.py base tones).
FOOT_M = 0.1
BOUNCE_M = 0.3
# Seat (user 2026-10-02, "props sit in the ground"): a splinter or a leaf tip
# reaching under a rock's base lifts the whole model, so its bottom contour
# hangs centimetres up (contour_seat.py). The base is the lower quartile of
# the underside: per footprint cell the lowest vertex, cells whose lowest
# vertex lies above SEAT_REACH_M are ignored (flanks, overhangs). A base
# higher than SEAT_MIN_M is lowered SEAT_ROOT_M into the ground (a tilted base
# reaches it all round) and what ends up under the ground is cut away; a base
# above SEAT_MAX_M is no splinter under a rock and stops the build.
SEAT_CELL_M = 0.06
SEAT_REACH_M = 0.25
SEAT_SHARE = 0.25
SEAT_MIN_M = 0.02
SEAT_MAX_M = 0.15
SEAT_ROOT_M = 0.02
GROUND = {"moss": (84, 128, 58), "swamp": (91, 93, 34), "snow": (203, 216, 238),
          "sand": (212, 155, 85), "bare": (123, 121, 133), "ash": (48, 45, 58), "magic": (74, 58, 130)}

# Biome caps on rocks: colour, share of up-facing pixels and the biomes.
CAP_UP = 0.62             # world normal z above which a face counts as "up"
CAPS = {
    "moss": {"colour": (92, 132, 70), "cover": 0.75, "biomes": ["grass", "forest"]},
    "swamp": {"colour": (66, 98, 62), "cover": 0.85, "biomes": ["swamp"]},
    "snow": {"colour": (226, 236, 246), "cover": 0.95, "biomes": ["snow"]},
    "sand": {"colour": (206, 180, 124), "cover": 0.45, "biomes": ["desert"]},
    "bare": {"colour": None, "cover": 0.0, "biomes": ["stone"]},
    # Ash dust: ruins and the volcanic set only (prop_sets.py, their biomes
    # from the registry's biome table). The magic biome's violet moss: the
    # ruins, and the rocks that biome scatters (MAGIC_ROCKS and the crystal
    # rocks; user 2026-10-04: the ruins' stone with violet moss there too).
    "ash": {"colour": (74, 70, 84), "cover": 0.6},
    "magic": {"colour": (98, 80, 163), "cover": 0.75, "biomes": ["magic"]},
}
ROCK_CAPS = ["moss", "swamp", "snow", "sand", "bare"]
CRYSTAL_CAPS = ["bare", "snow", "magic"]
MAGIC_CAP = "magic"
# The ruins' blue-grey stone (ruin_props.STONE takes it from here). Under
# these caps the rocks' stone takes its hue and saturation too (user
# 2026-10-04 on a mockup: the full ruin tone where the ruins are blue-grey),
# so rocks and ruins read as one stone; under sand and bare both keep the
# game's stone tones.
RUIN_STONE = (100, 114, 148)
RUIN_STONE_CAPS = ("moss", "swamp", "snow", MAGIC_CAP)
CRYSTAL_GREYS = [(58, 62, 78), (104, 110, 128), (158, 166, 184), (206, 214, 228), (240, 244, 252)]
BIOME_FORCE = {"grass": "nature", "grove": "nature", "forest": "nature", "swamp": "nature", "magic": "nature",
               "stone": "earth", "beach": "water", "desert": "flame", "snow": "frost", "ash": "flame"}

# User decisions 2026-09-27: tree heights like the pack, tree biomes. Trees
# 5, 15, 16 and bush 44 left on 2026-10-02 for self-modelled ones (the birch,
# the bare trees, the berry bush of tree_props.py).
TREES = {
    0: (8.0, ["forest", "stone"]), 1: (6.5, ["forest", "stone", "snow"]), 2: (7.0, ["snow"]),
    3: (6.0, ["grass", "forest"]), 4: (6.0, ["grass", "forest"]),
    6: (6.0, ["swamp"]), 7: (5.5, ["grove"]), 8: (5.0, ["grass"]), 9: (5.0, ["grass"]),
    10: (5.5, ["grove"]), 11: (5.5, ["grove"]), 12: (5.5, ["grove"]), 13: (5.5, ["grove"]),
    14: (6.5, ["magic"]), 17: (6.5, ["swamp"]), 18: (6.5, ["magic"]), 19: (6.0, ["magic"]),
}
# rocks_bushes: bushes, crystal rocks, rock + plant groups (moss/swamp only).
# Bushes: (height in metres like the pack's 1-3 m bushes, biomes).
BUSHES = {45: (1.4, ["grass", "grove", "magic"]),
          51: (1.3, ["grass", "grove", "magic"]), 53: (1.1, ["forest", "swamp"]), 55: (1.6, ["grass", "grove"]),
          56: (0.9, ["forest", "swamp", "snow"])}
CRYSTALS = [0, 14, 18, 26, 31, 36, 37, 39, 46, 50]
# Models of the rocks-and-bushes source that left the game (bush 44, replaced
# by the berry bush on 2026-10-02): no job, or they would build as rocks.
RETIRED = [44]
GROUPS = [3, 35, 42, 49, 52]
# The rocks the magic biome scatters (its subset since the pack weights were
# frozen): only they get a sprite under the magic cap.
MAGIC_ROCKS = [2, 20, 25]
ROCK_SCALE = 11.0         # model units -> metres, one factor for all rocks
CRYSTAL_SHARE = {"stone": 0.05, "snow": 0.05, "magic": 0.4}
WIND = {"tree": 1.0, "bush": 0.6, "rock": 0.0, "trace": 0.0}
DEPTH_STRENGTH = {"tree": 0.7, "bush": 0.8, "rock": 1.0, "trace": 1.0}
# Ancient traces, left to right on the source (A3 2026-09-26): id, height in
# metres (user "Vorschlag"), Ancient.
TRACES = [("trace_root", 2.4, "sylvaroth"), ("trace_footprint", 1.8, "gaiathyr"), ("trace_spiral", 1.8, "nerevyth"),
          ("trace_vent", 0.9, "pyrathos"), ("trace_frozen", 2.2, "iskariel"), ("trace_meteor", 1.0, "")]
# The traces' glowing veins keep fixed bright ramps (A3 look), untouched by
# cracks and creases: trace id -> zone.
GLOW = {"trace_footprint": "lava", "trace_vent": "lava", "trace_meteor": "violet"}
GLOW_RAMPS = {
    "lava": [(96, 24, 14), (160, 44, 16), (222, 94, 22), (250, 150, 40), (255, 214, 110)],
    "violet": [(40, 22, 70), (78, 38, 124), (128, 62, 190), (178, 110, 236), (222, 176, 255)],
    # Furniture (furniture_props.py): the rift crystal and warm lamp light.
    "rift": [(20, 84, 88), (34, 140, 138), (63, 201, 184), (130, 236, 222), (214, 255, 248)],
    "warm": [(150, 82, 30), (214, 132, 50), (246, 186, 96), (255, 220, 150), (255, 244, 214)],
}


def glow_zone(colour, zone: str) -> bool:
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    if zone == "lava":
        return (h <= 0.12 or h >= 0.95) and s > 0.5 and v > 0.45
    if zone == "rift":
        return 0.42 <= h <= 0.52 and s > 0.4 and v > 0.7
    if zone == "warm":
        return 0.05 <= h <= 0.16 and s > 0.3 and v > 0.9
    return 0.7 <= h <= 0.92 and s > 0.25
# Weight sums per biome and category of the removed 2D pack trees, rocks and
# bushes (frozen 2026-09-27 when the pack props were deleted; backup
# ~/Desktop/Duskroot_Archive/2026-09-27_pack_2d_props.zip): the new props
# share them, so each biome keeps its tree/rock/bush mix.
PACK_WEIGHTS = {
    "desert": {"rock": 58, "tree": 23}, "forest": {"bush": 21, "rock": 82, "tree": 46},
    "grass": {"bush": 51, "rock": 66, "tree": 55}, "grove": {"bush": 23, "tree": 38},
    "magic": {"bush": 6, "rock": 6, "tree": 24}, "snow": {"bush": 6, "rock": 42, "tree": 62},
    "stone": {"bush": 3, "rock": 166, "tree": 22}, "swamp": {"bush": 24, "rock": 18, "tree": 27},
}

# Biomes without pack props that take another biome's rocks and crystals at the same weights, no plants
# (the ash fields of the fragment mobs, user 2026-09-29).
ROCKS_LIKE = {"ash": "stone"}
# Categories whose main-layer props share a biome's pack weight sum across every tool that builds them.
SHARED = ("tree", "bush")
TURN_SUFFIX = re.compile(r"_r\d+$")
WEIGHT_MAX = 100          # WorldPropCatalog's limit for a scatter weight
# Catalogue fields a partial build (--only) takes over from the existing
# entry, unless the build holds every prop of the entry's category (then its
# weights are complete and fresh).
PARTIAL_KEEPS = ("biomes", "crystal_elements")


def split_index(name: str) -> int:
    return int(name.rsplit("_", 1)[1])


def jobs_from_sources() -> list[dict]:
    import tree_look
    jobs = []
    for i, (height, _) in TREES.items():
        job = {"set": "trees", "object": f"trees_{i:02d}", "category": "tree", "height": height}
        if tree_look.look_of(i):
            job["top_light"] = tree_look.TOP_LIGHT
        jobs.append(job)
    index = json.loads((REPO / "art/blender/props/rocks_bushes/source/rocks_bushes_split.json").read_text())
    for entry in index["objects"]:
        i = split_index(entry["id"])
        if i in RETIRED:
            continue
        model_height = entry["size"][2]
        if i in BUSHES:
            jobs.append({"set": "rocks_bushes", "object": entry["id"], "category": "bush", "height": BUSHES[i][0]})
        else:
            jobs.append({"set": "rocks_bushes", "object": entry["id"], "category": "rock",
                         "height": round(model_height * ROCK_SCALE, 3), "crystal": i in CRYSTALS, "seat": True})
    for i, (trace, height, ancient) in enumerate(TRACES):
        jobs.append({"set": "ancient_traces", "object": f"ancient_traces_{i:02d}", "category": "trace",
                     "height": height, "id": trace, "ancient": ancient})
    return jobs


# --------------------------------------------------------------------------
# Blender side

def facet_mask(obj) -> list[float]:
    """Crystal prism facets: large planar regions that are tall and narrow
    and not facing up (prism sides) seed the mask; other large planar
    regions whose vertices lie next to a seed (tips, end faces) join."""
    import bmesh
    from collections import deque
    from mathutils.kdtree import KDTree

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # World space throughout: the object is already scaled to its game height.
    bm.transform(obj.matrix_world)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    region = [-1] * len(bm.faces)
    areas, normals = [], []
    for face in bm.faces:
        if region[face.index] >= 0:
            continue
        rid = len(areas)
        region[face.index] = rid
        queue, n0, area = deque([face]), face.normal.copy(), 0.0
        while queue:
            f = queue.popleft()
            area += f.calc_area()
            for edge in f.edges:
                for g in edge.link_faces:
                    if region[g.index] < 0 and g.normal.dot(n0) > 0.985:
                        region[g.index] = rid
                        queue.append(g)
        areas.append(area)
        normals.append(n0)
    size = max(obj.dimensions)
    threshold = (0.12 * size) ** 2
    z_range, verts = {}, {}
    for face in bm.faces:
        r = region[face.index]
        if areas[r] <= threshold:
            continue
        for v in face.verts:
            low, high = z_range.get(r, (1e9, -1e9))
            z_range[r] = (min(low, v.co.z), max(high, v.co.z))
            verts.setdefault(r, []).append(v.co.copy())
    seeds = [r for r in z_range if (z_range[r][1] - z_range[r][0]) / max(math.sqrt(areas[r]), 1e-9) > 1.2
             and abs(normals[r].z) < 0.5]
    chosen = set(seeds)
    if seeds:
        tree = KDTree(sum(len(verts[r]) for r in seeds))
        k = 0
        for r in seeds:
            for co in verts[r]:
                tree.insert(co, k)
                k += 1
        tree.balance()
        reach = 0.07 * size
        for r in z_range:
            if r not in chosen and sum(1 for co in verts[r] if tree.find(co)[2] < reach) > 0.45 * len(verts[r]):
                chosen.add(r)
    # Whole loose parts: a prism shell with enough facet area is crystal
    # entirely (its small bevels and tips too); rock shells stay rock.
    part = [-1] * len(bm.faces)
    parts = 0
    for face in bm.faces:
        if part[face.index] >= 0:
            continue
        part[face.index] = parts
        queue = deque([face])
        while queue:
            f = queue.popleft()
            for edge in f.edges:
                for g in edge.link_faces:
                    if part[g.index] < 0:
                        part[g.index] = parts
                        queue.append(g)
        parts += 1
    total, facet = [0.0] * parts, [0.0] * parts
    for face in bm.faces:
        a = face.calc_area()
        total[part[face.index]] += a
        if region[face.index] in chosen:
            facet[part[face.index]] += a
    crystal_parts = {k for k in range(parts) if total[k] > 0 and facet[k] / total[k] > CRYSTAL_PART_SHARE}
    values = [1.0 if part[i] in crystal_parts else 0.0 for i in range(len(bm.faces))]
    bm.free()
    return values


def base_height(points: list[Vector]) -> float:
    """Height (m) of the base a scaled model stands on, above its lowest point."""
    cells: dict[tuple[int, int], float] = {}
    for point in points:
        cell = (math.floor(point.x / SEAT_CELL_M), math.floor(point.y / SEAT_CELL_M))
        cells[cell] = min(cells.get(cell, point.z), point.z)
    under = sorted(z for z in cells.values() if z < SEAT_REACH_M)
    return under[int(len(under) * SEAT_SHARE)] if under else 0.0


def seat_in_ground(obj: bpy.types.Object, sink: float) -> None:
    """Lowers the model by `sink` metres and cuts away what lies under the ground."""
    import bmesh
    import bpy
    obj.location.z -= sink
    bpy.context.view_layer.update()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # The ground plane in the mesh's own space; its normal is the matrix's third row.
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                           plane_co=obj.matrix_world.inverted().translation,
                           plane_no=obj.matrix_world.row[2].to_3d().normalized(), clear_inner=True)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def blender_main(jobs: list[dict], out: Path) -> None:
    import bpy
    from bpy_extras.object_utils import world_to_camera_view
    from mathutils import Matrix, Vector

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("ambient")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    ambient = world.node_tree.nodes["Background"].inputs["Strength"]
    scene.world = world

    def data_material(name: str):
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        material.node_tree.nodes.clear()
        emission = material.node_tree.nodes.new("ShaderNodeEmission")
        output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
        material.node_tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])
        return material, material.node_tree.nodes, material.node_tree.links, emission

    clay = bpy.data.materials.new("clay")
    clay.use_nodes = True
    clay_bsdf = [n for n in clay.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    clay_bsdf.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1.0)
    clay_bsdf.inputs["Roughness"].default_value = 1.0
    depth, dn, dl, de = data_material("depth")
    camera_data = dn.new("ShaderNodeCameraData")
    depth_range = dn.new("ShaderNodeMapRange")
    depth_range.name = "range"
    depth_range.inputs["To Min"].default_value = 1.0
    depth_range.inputs["To Max"].default_value = 0.0
    dl.new(camera_data.outputs["View Z Depth"], depth_range.inputs["Value"])
    dl.new(depth_range.outputs["Result"], de.inputs["Color"])
    normal, nn, nl, ne = data_material("normal")
    geometry = nn.new("ShaderNodeNewGeometry")
    to_camera = nn.new("ShaderNodeVectorTransform")
    to_camera.vector_type = "NORMAL"
    to_camera.convert_from = "WORLD"
    to_camera.convert_to = "CAMERA"
    pack = nn.new("ShaderNodeVectorMath")
    pack.operation = "MULTIPLY_ADD"
    pack.inputs[1].default_value = (0.5, 0.5, 0.5)
    pack.inputs[2].default_value = (0.5, 0.5, 0.5)
    nl.new(geometry.outputs["Normal"], to_camera.inputs["Vector"])
    nl.new(to_camera.outputs["Vector"], pack.inputs[0])
    nl.new(pack.outputs["Vector"], ne.inputs["Color"])
    up, un, ul, ue = data_material("up")
    geometry = un.new("ShaderNodeNewGeometry")
    split = un.new("ShaderNodeSeparateXYZ")
    ul.new(geometry.outputs["Normal"], split.inputs["Vector"])
    ul.new(split.outputs["Z"], ue.inputs["Color"])
    height, hn, hl, he = data_material("height")
    geometry = hn.new("ShaderNodeNewGeometry")
    split = hn.new("ShaderNodeSeparateXYZ")
    height_range = hn.new("ShaderNodeMapRange")
    height_range.name = "range"
    hl.new(geometry.outputs["Position"], split.inputs["Vector"])
    hl.new(split.outputs["Z"], height_range.inputs["Value"])
    hl.new(height_range.outputs["Result"], he.inputs["Color"])
    crystal, cn, cl, ce = data_material("crystal")
    attribute = cn.new("ShaderNodeAttribute")
    attribute.attribute_name = "crystal"
    attribute.attribute_type = "GEOMETRY"
    cl.new(attribute.outputs["Fac"], ce.inputs["Color"])

    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera
    rise = math.tan(math.radians(ELEVATION_DEG))

    loaded: dict[str, list] = {}
    meta = {}

    def shine(light: dict) -> None:
        sun.rotation_euler = [math.radians(angle) for angle in light["sun_deg"]]
        sun.data.energy = light["energy"]
        ambient.default_value = light["ambient"]

    def render(name: str, override, raw: bool) -> None:
        bpy.context.view_layer.material_override = override
        scene.view_settings.view_transform = "Raw" if raw else "Standard"
        scene.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)

    for job in jobs:
        if job["set"] not in loaded:
            before = set(bpy.data.objects)
            source = job.get("source", f"art/blender/props/{job['set']}/source/{job['set']}_split.glb")
            bpy.ops.import_scene.gltf(filepath=str(REPO / source))
            loaded[job["set"]] = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
            for material in {m for o in loaded[job["set"]] for m in o.data.materials}:
                nodes, links = material.node_tree.nodes, material.node_tree.links
                principled = [n for n in nodes if n.type == "BSDF_PRINCIPLED"][0]
                emission = nodes.new("ShaderNodeEmission")
                emission.name = "albedo"
                base = principled.inputs["Base Color"]
                if base.is_linked:
                    links.new(base.links[0].from_socket, emission.inputs["Color"])
                else:
                    emission.inputs["Color"].default_value = base.default_value
                output = [n for n in nodes if n.type == "OUTPUT_MATERIAL"][0]
                links.new(emission.outputs["Emission"], output.inputs["Surface"])
            for obj in loaded[job["set"]]:
                obj.hide_render = True
        target = bpy.data.objects[job["object"]]
        target.hide_render = False
        shine(PROP_LIGHT)
        hang = sink = 0.0
        if "yaw_deg" in job:
            # Metric model (furniture_props.py): its pivot on the origin, turned
            # to one of its placement rotations as the game camera sees it.
            pivot = job["pivot"]
            target.matrix_world = Matrix.Rotation(math.radians(job["yaw_deg"]), 4, "Z") @ \
                Matrix.Translation((-pivot[0], -pivot[1], 0.0))
        else:
            # Uniform scale to the prop height, base centre on the origin.
            points = [target.matrix_world @ v.co for v in target.data.vertices]
            low_z, high_z = min(p.z for p in points), max(p.z for p in points)
            scale = job["height"] / (high_z - low_z)
            base = Vector(((min(p.x for p in points) + max(p.x for p in points)) / 2,
                           (min(p.y for p in points) + max(p.y for p in points)) / 2, low_z))
            target.location = (target.location - base) * scale
            target.scale = target.scale * scale
            if job.get("seat"):
                hang = base_height([(p - base) * scale for p in points])
        bpy.context.view_layer.update()
        if job.get("crystal"):
            # Judged on the whole model, before a seat cuts it: the cut splits loose parts.
            attr = target.data.attributes.get("crystal") or target.data.attributes.new("crystal", "FLOAT", "FACE")
            attr.data.foreach_set("value", facet_mask(target))
        if hang > SEAT_MAX_M:
            raise SystemExit(f"{job['object']}: base {hang:.3f} m above its lowest point, look at the model")
        if hang > SEAT_MIN_M:
            sink = round(hang + SEAT_ROOT_M, 3)
            seat_in_ground(target, sink)
            print(f"seat {job['object']}: base {hang:.3f} m up, lowered {sink:.3f} m")
            bpy.context.view_layer.update()
        points = [target.matrix_world @ v.co for v in target.data.vertices]
        centre = Vector((0, 0, job["height"] / 2))
        camera.location = centre + Vector((0, -20, 20 * rise))
        camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        inverse = camera.matrix_world.inverted()
        local = [inverse @ p for p in points]
        xs, ys = [p.x for p in local], [p.y for p in local]
        side = int(math.ceil((max(max(xs) - min(xs), max(ys) - min(ys)) + 0.3) * PX_PER_METRE))
        camera.location = camera.matrix_world @ Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
        camera.data.ortho_scale = side / PX_PER_METRE
        scene.render.resolution_x = scene.render.resolution_y = side * SUPERSAMPLE
        bpy.context.view_layer.update()
        ground = world_to_camera_view(scene, camera, Vector((0, 0, 0)))
        near, far = min(-p.z for p in local), max(-p.z for p in local)
        depth_range.inputs["From Min"].default_value = near
        depth_range.inputs["From Max"].default_value = far
        name = job.get("render_name", job["object"])
        render(f"{name}_albedo", None, False)
        render(f"{name}_light", clay, False)
        if "top_light" in job:
            shine(job["top_light"])
            render(f"{name}_toplight", clay, False)
        render(f"{name}_depth", depth, True)
        render(f"{name}_normal", normal, True)
        render(f"{name}_up", up, True)
        height_range.inputs["From Min"].default_value = 0.0
        height_range.inputs["From Max"].default_value = job["height"]
        render(f"{name}_height", height, True)
        if job.get("crystal"):
            render(f"{name}_crystal", crystal, True)
        bpy.context.view_layer.material_override = None
        scene.view_settings.view_transform = "Standard"
        # Trunk footprint for trees: the lowest 15 % of the model.
        low = [p for p in points if p.z < 0.15 * job["height"]] if job["category"] == "tree" else points
        meta[name] = {"size": side, "anchor": [ground.x * side, (1 - ground.y) * side], "depth_m": far - near,
                      "footprint": [max(p.x for p in low) - min(p.x for p in low),
                                    max(p.y for p in low) - min(p.y for p in low)]}
        if sink > 0.0:
            meta[name]["seat_sink_m"] = sink
        target.hide_render = True
    (out / "render.json").write_text(json.dumps(meta, indent=2))


# --------------------------------------------------------------------------
# Pixel post (system Python + PIL)

def luma(c) -> float:
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def shift(colour, hue_to, amount, value_mul, sat_add):
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    delta = ((hue_to - h + 0.5) % 1.0) - 0.5
    h = (h + delta * amount) % 1.0
    s = min(1.0, max(0.0, s + sat_add))
    v = min(1.0, max(0.0, v * value_mul))
    return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h, s, v))


def ramp(colour) -> list[tuple]:
    """Five tones, dark to light: line, deep shadow, shadow, base, light."""
    return [shift(colour, SHADOW_HUE, 0.22, 0.3, 0.12), shift(colour, SHADOW_HUE, 0.16, 0.5, 0.1),
            shift(colour, SHADOW_HUE, 0.07, 0.74, 0.05), tuple(colour), shift(colour, LIGHT_HUE, 0.14, 1.25, -0.06)]


def stone_ramp(colour) -> list[tuple]:
    """Stone: the same five tones with more contrast (cool blue-grey shadows,
    warm light), so rock faces read as hand-drawn planes."""
    return [shift(colour, SHADOW_HUE, 0.3, 0.26, 0.18), shift(colour, SHADOW_HUE, 0.25, 0.48, 0.14),
            shift(colour, SHADOW_HUE, 0.12, 0.74, 0.08), tuple(colour), shift(colour, LIGHT_HUE, 0.2, 1.32, 0.02)]


# Blue-grey stone: the stone ramp's light tone turns towards yellow through
# teal on blue, so its light tone is the colour itself, COOL_LIGHT lighter
# and mixed WARM_SHARE towards a warm white.
COOL_LIGHT = 1.3
LIGHT_TONE = 4            # index of the light tone in a five-tone ramp
WARM_WHITE = (255, 236, 200)
WARM_SHARE = 0.18


def cool_stone_ramp(colour: tuple[int, int, int]) -> list[tuple]:
    """The stone ramp with a light tone that keeps a blue-grey's cool hue
    (the ruins' hewn stone, prop_sets.hewn_ramp, and the rocks beside them)."""
    tones = stone_ramp(colour)
    tones[LIGHT_TONE] = tuple(int(round(min(255.0, c * COOL_LIGHT) * (1.0 - WARM_SHARE) + w * WARM_SHARE))
                              for c, w in zip(colour, WARM_WHITE))
    return tones


def ruin_stone_ramp(colour: tuple[int, int, int]) -> list[tuple]:
    """A rock's ramp in the ruins' stone: a grey material keeps its
    brightness (luma: a blue of the same value would read darker; up to the
    luma that hue reaches at full value) and takes RUIN_STONE's hue and
    saturation; plants and crystal glints keep the stone ramp of their own
    colour."""
    if not grey(colour):
        return stone_ramp(colour)
    hue, sat, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in RUIN_STONE))
    unit = luma(colorsys.hsv_to_rgb(hue, sat, 1.0))
    value = min(1.0, luma(colour) / 255.0 / unit)
    return cool_stone_ramp(tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(hue, sat, value)))


def material_base(colour) -> tuple:
    """A material cluster's median colour as its ramp base: greens lean towards the pack's teal foliage, every
    material a touch darker and less saturated."""
    h, _, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return shift(colour, TEAL_HUE, 0.3 if 0.17 <= h <= 0.5 else 0.0, 0.96, -0.02)


def normalised(colour) -> tuple:
    """Brightness compressed, not dropped: brown (dark orange) and orange
    stay apart, light levels of one material mostly fall together."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h, s, 0.3 + 0.5 * v))


def noise(x: int, y: int, salt: str) -> float:
    """Stable per-pixel noise in 2x2 blocks (hand-placed clumps, not dither)."""
    digest = hashlib.blake2b(f"{salt}:{x // 2},{y // 2}".encode(), digest_size=4).digest()
    return int.from_bytes(digest, "little") / 0xFFFFFFFF


def load_passes(name: str, size: int, folder: Path = BUILD):
    """4x4 blocks -> one art pixel (coverage >= 50 %): the most typical
    albedo colour and the mean of every data pass."""
    from PIL import Image
    raw = {}
    for key in ("albedo", "light", "toplight", "depth", "normal", "up", "height", "crystal"):
        path = folder / f"{name}_{key}.png"
        raw[key] = Image.open(path).convert("RGBA").load() if path.exists() else None
    n = SUPERSAMPLE
    px = {}
    for y in range(size):
        for x in range(size):
            samples = [(xx, yy) for yy in range(y * n, y * n + n) for xx in range(x * n, x * n + n)
                       if raw["albedo"][xx, yy][3] >= 128]
            if len(samples) * 2 < n * n:
                continue
            colours = [raw["albedo"][s][:3] for s in samples]
            mean = [sum(c[i] for c in colours) / len(colours) for i in range(3)]
            best = min(colours, key=lambda c: sum((c[i] - mean[i]) ** 2 for i in range(3)))
            k = len(samples)
            info = {"albedo": best,
                    "light": sum(luma(raw["light"][s]) for s in samples) / k / 255.0,
                    "toplight": sum(luma(raw["toplight"][s]) for s in samples) / k / 255.0 if raw["toplight"] else None,
                    "depth": max(raw["depth"][s][0] for s in samples) / 255.0,
                    "normal": tuple(sum(raw["normal"][s][i] for s in samples) / k / 255.0 * 2 - 1 for i in range(3)),
                    "up": sum(raw["up"][s][0] for s in samples) / k / 255.0,
                    "height": sum(raw["height"][s][0] for s in samples) / k / 255.0 if raw["height"] else 1.0,
                    "crystal": raw["crystal"] is not None and sum(raw["crystal"][s][0] > 127 for s in samples) * 2 > k}
            px[(x, y)] = info
    return px


def fold_lone(art, pixels, locked=frozenset()):
    """Pixels without an equal 8-neighbour take their neighbours' majority."""
    w, h = art.size
    src = art.copy().load()
    out = art.load()
    for (x, y) in pixels:
        if (x, y) in locked:
            continue
        votes = Counter(src[nx, ny][:3] for nx in range(x - 1, x + 2) for ny in range(y - 1, y + 2)
                        if (nx, ny) != (x, y) and 0 <= nx < w and 0 <= ny < h and src[nx, ny][3])
        if votes and votes[src[x, y][:3]] < 1:
            out[x, y] = votes.most_common(1)[0][0] + (255,)
    return art


def fold_lone_steps(step: dict, material: dict) -> dict:
    """Animated C+ (Dämmerkodex, creature_cplus): a tone step no 8-neighbour of the same material shares takes
    their majority, so single tone pixels fold in while material details stay."""
    folded = dict(step)
    for (x, y), st in step.items():
        near = [step[q] for q in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy)
                if q in step and material[q] == material[x, y]]
        if near and st not in near:
            folded[x, y] = Counter(near).most_common(1)[0][0]
    return folded


def inner_lines(depth: dict, line: float, deep: float, skip=None) -> dict:
    """Animated C+ inner lines: {pixel: 0 (line) or 1 (deep shadow)} for pixels under or beside a nearer
    surface (the pixel above, left or right is nearer by more than `line`; by more than `deep`: the line tone).
    skip(p, q) excludes a neighbour."""
    lines = {}
    for (x, y), d in depth.items():
        for q in ((x, y - 1), (x - 1, y), (x + 1, y)):
            if q in depth and not (skip and skip((x, y), q)) and d - depth[q] > line:
                lines[x, y] = 0 if d - depth[q] > deep else 1
                break
    return lines


def bark(px: dict) -> None:
    """Dull greens on the lower trunk and roots become bark brown; the warm
    bark tones there share one hue, so the trunk clusters apart from olive
    leaves."""
    for info in px.values():
        if info["height"] >= BARK_TOP:
            continue
        h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in info["albedo"]))
        if 0.13 <= h <= 0.5 and s < LEAF_SAT:
            info["albedo"] = tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(BARK_HUE, min(0.5, max(0.3, s)), v * 0.9))
        elif (h < 0.13 or h > 0.95) and s < BARK_WARM_SAT:
            info["albedo"] = tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(BARK_HUE, s, v))


def crystal_cleanup(px: dict) -> set:
    """Mask closing in pixel space (a pixel with 3+ masked 4-neighbours joins,
    then lone masked pixels leave) and components under 4 px are dropped."""
    mask = {p for p, info in px.items() if info["crystal"]}
    four = lambda p: ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1))
    for _ in range(2):
        mask |= {p for p in px if p not in mask and sum(q in mask for q in four(p)) >= 3}
    mask = {p for p in mask if sum(q in mask for q in four(p)) >= 1}
    seen, keep = set(), set()
    for start in mask:
        if start in seen:
            continue
        part, stack = [], [start]
        seen.add(start)
        while stack:
            p = stack.pop()
            part.append(p)
            for q in four(p):
                if q in mask and q not in seen:
                    seen.add(q)
                    stack.append(q)
        if len(part) >= 4:
            keep.update(part)
    return keep


def stylise(px: dict, size: int, depth_m: float, cap: str | None, salt: str, category: str = "rock",
             glow: str | None = None, height_m: float = 1.0, look: dict | None = None):
    """Look C+ plus the optional biome cap. Returns (art, crystal pixels).
    `look` adapts it to hewn stone (prop_sets.HEWN_LOOK): "ramp_of" (colour ->
    five tones) replaces the category's ramp, "light_cuts" (three light
    values) the light quantiles, "line_m" the depth jump of a fine seam; a
    pixel's "capable" flag replaces the grey test for caps."""
    look = look or {}
    from PIL import Image
    pixels = list(px)
    stone = category in ("rock", "trace")
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata([normalised(px[p]["albedo"]) for p in pixels])
    clusters = look.get("clusters") or {"tree": TREE_CLUSTERS, "furniture": FURNITURE_CLUSTERS}.get(category, CLUSTERS)
    quant = strip.quantize(colors=clusters, method=Image.MEDIANCUT)
    index = list(quant.get_flattened_data() if hasattr(quant, "get_flattened_data") else quant.getdata())
    bases = {}
    for i in set(index):
        members = sorted((px[p]["albedo"] for p, k in zip(pixels, index) if k == i), key=luma)
        bases[i] = material_base(members[len(members) // 2])
    ramps = {k: look.get("ramp_of", stone_ramp if stone else ramp)(c) for k, c in bases.items()}
    values = sorted(px[p]["light"] for p in pixels)
    cut = look.get("light_cuts") or [values[int(len(values) * q)] for q in (STONE_CUTS if stone else CUTS)]
    lum = {p: luma(px[p]["albedo"]) for p in pixels}
    crystal = crystal_cleanup(px) if category == "rock" else set()
    glowing = {p for p in pixels if glow and glow_zone(px[p]["albedo"], glow)}
    cap_spec = CAPS.get(cap) if cap else None
    cap_ramp = ramp(cap_spec["colour"]) if cap_spec and cap_spec["colour"] else None
    art = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out = art.load()
    tone_ramp = {}
    margin = FURNITURE_LIGHT_MARGIN if category == "furniture" else 0.0
    for p, k in zip(pixels, index):
        x, y = p
        step = sum(1 for c in cut if px[p]["light"] > c + margin)
        near = [lum[q] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if q in lum]
        local = sum(near) / len(near) if near else lum[p]
        highpass = STONE_HIGHPASS if stone else FURNITURE_HIGHPASS if category == "furniture" else HIGHPASS
        if lum[p] > local + highpass:
            step += 1
        elif lum[p] < local - highpass:
            step -= 1
        tone = max(1, min(4, step + 1))
        if stone and lum[p] < local - CRACK and p not in glowing:
            tone = 1
        tones = ramps[k]
        if p in glowing:
            tones = GLOW_RAMPS[glow]
            tone = max(2, tone)
        elif p in crystal:
            tones = CRYSTAL_GREYS
        elif cap_ramp and px[p].get("capable", grey(px[p]["albedo"])) and px[p]["up"] > CAP_UP \
                and noise(x, y, salt) < cap_spec["cover"] * min(1.0, (px[p]["up"] - CAP_UP) / 0.2 + 0.4):
            tones = cap_ramp
            tone = max(2, tone)
        tone_ramp[p] = tones
        out[p] = tones[tone] + (255,)
    art = fold_lone(art, pixels, glowing)
    out = art.load()
    jump = look.get("line_m", STONE_LINE_M if stone else LINE_M) / max(depth_m, 0.01)
    deep = LINE_M / max(depth_m, 0.01)
    for p in pixels:
        x, y = p
        if p in glowing:
            continue
        for q in ((x, y - 1), (x - 1, y), (x + 1, y)):
            if q in px and px[q]["depth"] - px[p]["depth"] > jump:
                # Fine stone seams draw in the deep shadow tone, real gaps in line.
                out[p] = tone_ramp[p][0 if px[q]["depth"] - px[p]["depth"] > deep else 1] + (255,)
                break
    if stone:
        # Creases from the normal map: on stone the less lit side of a sharp
        # bend gets a dark seam; inside a crystal the lit side gets a glint.
        for p in pixels:
            x, y = p
            n = px[p]["normal"]
            for q in ((x + 1, y), (x, y + 1)):
                if q not in px:
                    continue
                m = px[q]["normal"]
                if sum(a * b for a, b in zip(n, m)) / ((math.sqrt(sum(a * a for a in n)) * math.sqrt(sum(b * b for b in m))) or 1.0) >= CREASE_DOT:
                    continue
                dark, lit = (p, q) if px[p]["light"] < px[q]["light"] else (q, p)
                if dark in crystal and lit in crystal:
                    out[lit] = CRYSTAL_GREYS[4] + (255,)
                elif dark not in crystal and dark not in glowing:
                    out[dark] = tone_ramp[dark][1] + (255,)
    # Ground contact: rock bases take the biome ground colour, every base gets
    # one tone darker at the very bottom.
    for p in pixels:
        if p in crystal or p in glowing:
            continue
        h = px[p]["height"] * height_m
        if stone and cap in GROUND and h < BOUNCE_M:
            share = 0.35 if h < BOUNCE_M * 0.4 else 0.18
            c, g = out[p][:3], GROUND[cap]
            out[p] = tuple(int(round(a + (b - a) * share)) for a, b in zip(c, g)) + (255,)
        if h < FOOT_M:
            ramp_now = tone_ramp[p]
            if out[p][:3] in ramp_now:
                out[p] = ramp_now[max(1, ramp_now.index(out[p][:3]) - 1)] + (255,)
            else:
                out[p] = tuple(int(c * 0.78) for c in out[p][:3]) + (255,)
    return art, crystal


def trunk_footprint(px: dict, measured: list, sprite_width_m: float) -> list:
    xs = sorted(x for (x, _), info in px.items() if info["height"] < TRUNK_BAND)
    if len(xs) < 4:
        return measured
    width = (xs[int(len(xs) * 0.9)] - xs[int(len(xs) * 0.1)] + 1) / PX_PER_METRE
    width = min(width, measured[0], TRUNK_MAX_SHARE * sprite_width_m)
    return [width, min(measured[1], width)]


def grey(colour) -> bool:
    """Stone texture (capable of a cap), not plant or crystal glint."""
    _, s, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return s < 0.25


def outline_and_crop(art, px, crystal, foot=frozenset()):
    """Navy outline, crop to the opaque box + 1 px; the normal map (height in
    alpha) and the crystal mask share the crop."""
    from PIL import Image
    w, h = art.size
    src = art.load()
    result = art.copy()
    out = result.load()
    normal = Image.new("RGBA", art.size, (0, 0, 0, 0))
    nrm = normal.load()
    for (x, y), info in px.items():
        # Shader camera space looks along +Z; the sprite convention has z
        # toward the viewer (world_prop_wind.gdshader).
        n = (info["normal"][0], info["normal"][1], -info["normal"][2])
        length = math.sqrt(sum(c * c for c in n)) or 1.0
        nrm[x, y] = tuple(int(round((c / length * 0.5 + 0.5) * 255)) for c in n) + (max(1, int(info["depth"] * 255)),)
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            touching = [(nx, ny) for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
                        if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]]
            # Open foot: no outline where the prop meets the ground.
            if touching and not all(q in foot for q in touching):
                out[x, y] = OUTLINE
                nrm[x, y] = nrm[touching[0]]
    box = result.getbbox()
    box = (max(0, box[0] - 1), max(0, box[1] - 1), min(w, box[2] + 1), min(h, box[3] + 1))
    mask = None
    if crystal:
        mask = Image.new("L", art.size, 0)
        for p in crystal:
            mask.putpixel(p, 255)
        mask = mask.crop(box)
    return result.crop(box), normal.crop(box), mask, box


def depth_fields(px: dict, info: dict, height_m: float) -> dict:
    """The normal map's alpha is each pixel's view depth over the object's
    depth range (near = 1). With the range and the ground origin's view
    distance behind the nearest point, world_prop_wind.gdshader rebuilds
    every pixel's true 3D point (roots and bottom edges lying on the ground
    sort against the grass by their real depth). Every pixel gives the
    origin's distance from its depth, true height and screen row; the median
    is robust against edge pixels."""
    e = math.radians(ELEVATION_DEG)
    estimates = sorted((1.0 - v["depth"]) * info["depth_m"] + v["height"] * height_m / math.sin(e)
                       - (info["anchor"][1] - y - 0.5) / PX_PER_METRE / math.tan(e) for (x, y), v in px.items())
    return {"depth_m": round(info["depth_m"], 3), "depth_origin_m": round(estimates[len(estimates) // 2], 3)}


def refresh_depth(jobs: list[dict]) -> None:
    """--depth-only: writes depth_fields into the catalogue entries from the
    build passes, without touching any image."""
    meta = json.loads((BUILD / "render.json").read_text())
    registry = json.loads(REGISTRY.read_text())
    fields = {}
    for job in jobs:
        px = load_passes(job["object"], meta[job["object"]]["size"])
        fields[job["object"]] = depth_fields(px, meta[job["object"]], job["height"])
    objects = {}
    for path in (RUNTIME / "provenance.json", TRACE_RUNTIME / "provenance.json"):
        if path.exists():
            objects.update({stem: record["object"] for stem, record in json.loads(path.read_text())["assets"].items()})
    count = 0
    for entry in registry["props"]:
        name = objects.get(entry["id"])
        if name in fields:
            entry.update(fields[name])
            count += 1
    REGISTRY.write_text(json.dumps(registry, indent=2) + "\n")
    print("depth fields for", count, "props")


def post(jobs: list[dict], partial: bool = False) -> None:
    """`partial` (--only): the built props cannot share out the biome weights among
    themselves, so their catalogue entries keep the weights and the place they have
    (a prop the catalogue does not know yet needs a full build for its weights),
    unless the build holds every prop of the entry's category: then its weights
    are complete and fresh (PARTIAL_KEEPS)."""
    import tree_look
    meta = json.loads((BUILD / "render.json").read_text())
    RUNTIME.mkdir(parents=True, exist_ok=True)
    registry = json.loads(REGISTRY.read_text())
    provenance_path = RUNTIME / "provenance.json"
    provenance = json.loads(provenance_path.read_text()) if provenance_path.exists() else {"assets": {}}
    provenance.update({"tool": "tools/blender_pixel/props/world_props.py", "look": "C+ (user 2026-09-27)",
                       "px_per_metre": PX_PER_METRE,
                       "sources": {s: {"path": f"art/blender/props/{s}/source/{s}_split.glb",
                                       "sha256": sha256(REPO / f"art/blender/props/{s}/source/{s}_split.glb")}
                                   for s in ("trees", "rocks_bushes")}})
    built = {}
    trace_provenance = {"tool": "tools/blender_pixel/props/world_props.py", "look": "C+ (user 2026-09-27)",
                        "px_per_metre": PX_PER_METRE,
                        "source": "art/blender/props/ancient_traces/source/ancient_traces_split.glb",
                        "source_sha256": sha256(REPO / "art/blender/props/ancient_traces/source/ancient_traces_split.glb"),
                        "assets": {}}
    for job in jobs:
        name = job["object"]
        info = meta[name]
        px = load_passes(name, info["size"])
        i = split_index(name)
        category = job["category"]
        look = tree_look.look_of(i) if category == "tree" else None
        if category == "tree" and i not in NO_BARK_TREES and (look or {}).get("bark", True):
            bark(px)
        depth = depth_fields(px, info, job["height"])
        if category == "rock":
            if i in GROUPS:
                caps = ["moss", "swamp"]
            elif job.get("crystal"):
                caps = CRYSTAL_CAPS
            else:
                caps = ROCK_CAPS + ([MAGIC_CAP] if i in MAGIC_ROCKS else [])
        else:
            caps = [None]
        for cap in caps:
            if look:
                art, crystal = tree_look.stylise(px, info["size"], info["depth_m"], job["height"], look), set()
            else:
                ruin_stone = category == "rock" and cap in RUIN_STONE_CAPS
                art, crystal = stylise(px, info["size"], info["depth_m"], cap, name, category, GLOW.get(job.get("id")),
                                       job["height"], {"ramp_of": ruin_stone_ramp} if ruin_stone else None)
            foot = {p for p, v in px.items() if v["height"] * job["height"] < FOOT_M}
            final, normal, mask, box = outline_and_crop(art, px, crystal, foot)
            if category == "trace":
                stem, folder = job["id"], TRACE_RUNTIME
            else:
                prefix = {"tree": "bp_tree", "bush": "bp_bush", "rock": "bp_crystal" if job.get("crystal") else "bp_rock"}[category]
                stem, folder = f"{prefix}_{i:02d}" + (f"_{cap}" if cap else ""), RUNTIME
            final.save(folder / f"{stem}.png")
            normal.save(folder / f"{stem}_n.png")
            if mask is not None:
                mask.save(folder / f"{stem}_crystal.png")
            anchor = [round(info["anchor"][0] - box[0], 1), round(info["anchor"][1] - box[1], 1)]
            measured = info["footprint"]
            if category == "tree":
                measured = trunk_footprint(px, measured, final.size[0] / PX_PER_METRE)
            footprint = [round(max(0.25, min(8.0, v * 0.8)), 3) for v in measured]
            built[stem] = {"job": job, "cap": cap, "size": final.size, "anchor": anchor, "footprint": footprint,
                           "mask": mask is not None, "path": folder / f"{stem}.png", "depth": depth}
            record = {"object": name, "size": list(final.size), "sha256": sha256(folder / f"{stem}.png"),
                      "height_m": job["height"]}
            if "seat_sink_m" in info:
                record["seat_sink_m"] = info["seat_sink_m"]
            (trace_provenance if category == "trace" else provenance)["assets"][stem] = record
        print("built", name, category, len(caps))
    entries = catalogue_entries(built)
    provenance.pop("replaced_pack_biomes", None)
    if partial:
        known = {p["id"]: p for p in registry["props"]}
        built_jobs = Counter(job["category"] for job in jobs)
        whole = {category for category, count in Counter(j["category"] for j in jobs_from_sources()).items()
                 if built_jobs[category] == count}
        for entry in entries:
            if entry["category"] in whole:
                continue
            for key in PARTIAL_KEEPS:
                if key in known.get(entry["id"], {}):
                    entry[key] = known[entry["id"]][key]
        fresh = {e["id"]: e for e in entries}
        registry["props"] = [fresh.pop(p["id"], p) for p in registry["props"]] + list(fresh.values())
    else:
        ids = {e["id"] for e in entries}
        registry["props"] = [p for p in registry["props"] if p["id"] not in ids] + entries
    share_pack_weights(registry["props"])
    REGISTRY.write_text(json.dumps(registry, indent=2) + "\n")
    provenance_path.write_text(json.dumps(provenance, indent=2) + "\n")
    if trace_provenance["assets"]:
        path = TRACE_RUNTIME / "provenance.json"
        if path.exists():
            trace_provenance["assets"] = {**json.loads(path.read_text()).get("assets", {}), **trace_provenance["assets"]}
        path.write_text(json.dumps(trace_provenance, indent=2) + "\n")
    sheets(built)


def share_pack_weights(props: list[dict]) -> None:
    """Every main-layer tree and bush of a biome, whichever tool built it,
    shares the pack's weight sum of its category there: equal per model, a
    model's share split over its turns (ids ending in `_r<k>`), whole
    numbers by largest remainder, at least 1 (so more sprites than the sum
    holds exceed it). A prop is in a biome when its `biomes` gives it a
    weight above 0; a biome without a pack sum keeps the weights it was given."""
    for biome, sums in PACK_WEIGHTS.items():
        for category in SHARED:
            members = [p for p in props if p["category"] == category and p.get("layer", "main") == "main"
                       and p["biomes"].get(biome)]
            if not members or not sums.get(category):
                continue
            turns = Counter(TURN_SUFFIX.sub("", p["id"]) for p in members)
            ideal = {p["id"]: sums[category] / len(turns) / turns[TURN_SUFFIX.sub("", p["id"])] for p in members}
            weight = {stem: max(1, int(share)) for stem, share in ideal.items()}
            # A share below 1 is already rounded up: it takes none of the remainder.
            ranked = sorted((stem for stem in ideal if ideal[stem] >= 1.0),
                            key=lambda stem: (int(ideal[stem]) - ideal[stem],
                                              hashlib.sha1(f"{biome}:{stem}".encode()).hexdigest()))
            for stem in ranked[:max(0, sums[category] - sum(weight.values()))]:
                weight[stem] += 1
            for p in members:
                p["biomes"] = {**p["biomes"], biome: min(WEIGHT_MAX, weight[p["id"]])}


def catalogue_entries(built: dict) -> list[dict]:
    """Biome weights: rocks share the pack's weight sum (PACK_WEIGHTS) in a
    subset per biome sized to that sum; crystal rocks take CRYSTAL_SHARE of
    the rock weight in their biomes; trees and bushes only name their biomes
    (weight 1), share_pack_weights sets their weights."""
    sums = {biome: Counter(weights) for biome, weights in PACK_WEIGHTS.items()}
    members: dict = {}   # (biome, category) -> [stem]
    for stem, b in built.items():
        job, cap = b["job"], b["cap"]
        i = split_index(job["object"])
        if job["category"] == "trace":
            continue
        if job["category"] == "tree":
            biomes = TREES[i][1]
        elif job["category"] == "bush":
            biomes = BUSHES[i][1]
        else:
            biomes = CAPS[cap]["biomes"]
        for biome in biomes:
            key = "crystal" if job.get("crystal") else job["category"]
            members.setdefault((biome, key), []).append(stem)
    weights: dict = {stem: {} for stem in built}
    for (biome, key), stems in members.items():
        total = sums.get(biome, Counter())["rock" if key == "crystal" else key]
        if key == "crystal":
            total = max(len(stems), round(total * CRYSTAL_SHARE.get(biome, 0.0)))
        if total <= 0:
            continue
        if key in SHARED:
            for stem in stems:
                weights[stem][biome] = 1
            continue
        if key == "rock":
            # A stable subset per biome, about two weight units per rock.
            count = max(3, min(len(stems), round(total / 2)))
            stems = sorted(stems, key=lambda s: hashlib.sha1(f"{biome}:{s}".encode()).hexdigest())[:count]
        each = max(1, min(WEIGHT_MAX, round(total / len(stems))))
        for stem in stems:
            weights[stem][biome] = each
    for stem, b in built.items():
        if b["job"]["category"] == "rock":
            for biome, source in ROCKS_LIKE.items():
                if source in weights[stem]:
                    weights[stem][biome] = weights[stem][source]
    entries = []
    for stem, b in sorted(built.items()):
        job = b["job"]
        category = job["category"]
        if category == "trace":
            entries.append({"id": stem, "category": "prop", "status": "review",
                            "texture": f"{TRACE_RES_ROOT}/{stem}.png", "anchor_px": b["anchor"],
                            "world_height_m": round(b["size"][1] / PX_PER_METRE, 3),
                            "collision_radius_m": round(min(4.0, min(b["footprint"]) * 0.5), 3),
                            "layer": "main", "wind": 0.0, "biomes": {},
                            "source": "tools/blender_pixel/props/world_props.py",
                            "collision_footprint_m": b["footprint"], "collision_offset_m": [0.0, 0.0],
                            "normal_texture": f"{TRACE_RES_ROOT}/{stem}_n.png",
                            "depth_strength": DEPTH_STRENGTH[category], "ancient": job["ancient"], **b["depth"]})
            continue
        entry = {"id": stem, "category": category, "status": "review",
                 "texture": f"{RES_ROOT}/{stem}.png", "anchor_px": b["anchor"],
                 "world_height_m": round(b["size"][1] / PX_PER_METRE, 3),
                 "collision_radius_m": round(min(4.0, min(b["footprint"]) * 0.5), 3),
                 "layer": "main", "wind": WIND[category], "biomes": weights[stem],
                 "source": "tools/blender_pixel/props/world_props.py",
                 "collision_footprint_m": b["footprint"], "collision_offset_m": [0.0, 0.0],
                 "normal_texture": f"{RES_ROOT}/{stem}_n.png", "depth_strength": DEPTH_STRENGTH[category]}
        if b["mask"]:
            entry["crystal_mask"] = f"{RES_ROOT}/{stem}_crystal.png"
            entry["crystal_elements"] = {biome: BIOME_FORCE[biome] for biome in weights[stem] if biome in BIOME_FORCE}
        entry.update(b["depth"])
        entries.append(entry)
    return entries


def sheets(built: dict) -> None:
    from PIL import Image, ImageDraw
    groups: dict = {}
    for stem in sorted(built):
        groups.setdefault("trace" if stem.startswith("trace_") else stem.split("_")[1], []).append(stem)
    for group, stems in groups.items():
        images = [(s, Image.open(built[s]["path"])) for s in stems]
        scale = 2 if group == "tree" else 3
        cols = 10 if group == "tree" else 15
        cell_w = max(im.width for _, im in images) * scale + 10
        cell_h = max(im.height for _, im in images) * scale + 22
        rows = (len(images) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (86, 112, 74, 255))
        draw = ImageDraw.Draw(sheet)
        for n, (stem, im) in enumerate(images):
            x, y = (n % cols) * cell_w, (n // cols) * cell_h
            big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
            sheet.alpha_composite(big, (x + 4, y + cell_h - big.height - 4))
            draw.text((x + 4, y + 2), stem.replace("bp_", ""), fill=(235, 235, 215))
        sheet.save(BUILD / f"sheet_{group}.png")
        print("sheet", BUILD / f"sheet_{group}.png")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    if "--blender" in sys.argv:
        args = sys.argv[sys.argv.index("--") + 1:]
        blender_main(json.loads(Path(args[1]).read_text()), Path(args[2]))
        return
    if len(sys.argv) < 2 or sys.argv[1] != "build":
        raise SystemExit("usage: world_props.py build [--post-only | --depth-only] [--only a,b]")
    jobs = jobs_from_sources()
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
        jobs = [j for j in jobs if j["object"] in only]
    BUILD.mkdir(parents=True, exist_ok=True)
    if "--depth-only" in sys.argv:
        refresh_depth(jobs)
        return
    if "--post-only" not in sys.argv:
        job_file = BUILD / "jobs.json"
        job_file.write_text(json.dumps(jobs))
        for set_name in SETS:
            subset = [j for j in jobs if j["set"] == set_name]
            if not subset:
                continue
            part = BUILD / f"jobs_{set_name}.json"
            part.write_text(json.dumps(subset))
            subprocess.run([BLENDER, "--background", "--factory-startup", "--python", __file__, "--", "--blender",
                            str(part), str(BUILD)], check=True)
            (BUILD / f"render_{set_name}.json").write_text((BUILD / "render.json").read_text())
        merged = {}
        for set_name in SETS:
            path = BUILD / f"render_{set_name}.json"
            if path.exists():
                merged.update(json.loads(path.read_text()))
        (BUILD / "render.json").write_text(json.dumps(merged, indent=2))
    post(jobs, partial="--only" in sys.argv)


if __name__ == "__main__":
    main()
