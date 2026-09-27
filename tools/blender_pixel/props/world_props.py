"""World props from the split source GLBs (Blender pipeline queue 4).

    python3 tools/blender_pixel/props/world_props.py build [--post-only] [--only trees_03,rocks_bushes_07]

Sources: `art/blender/props/<set>/source/<set>_split.glb`, made by
`split_sources.py` (one named object per prop). Static props, one view: the
game camera's elevation (35.26 deg) from the front, orthographic, 4x
supersampled. Passes per prop: albedo (texture colour as emission), light
(white clay under the sun), depth (near = white), normal (camera space, the
sprite normal map), up (world normal z, for biome caps) and, on crystal
rocks, crystal (planar prism facets).

Binding look "C+" (user 2026-09-27, for ALL props, also future ones): world
pixel art at 24 px per metre that reads hand-drawn and fits Duskroot. The
model's own colours are clustered into material colours (greens lean teal),
each gets a hard five-tone ramp (line, deep shadow, shadow, base, light;
navy-leaning shadows, warm lights); the tone comes from the light pass, a
texture high-pass adds detail, a depth jump to a nearer neighbour draws a dark
inner line (clump and rock-face edges); single pixels fold into their
neighbours; the pack's navy outline. Uniform scaling only (never one axis).

Rocks get a cap per biome on upward faces (moss, swamp moss, snow, sand
dust, bare). Crystal rocks keep their prisms light grey; a mask texture lets
the prop shader tint them with the biome's element (`crystal_element`,
`WorldRemnants.BIOME_FORCE`) and make them glow.

Writes `game/assets/runtime/world/props/blender/<id>.png` (+ `_n.png` normal
map with height in alpha, + `_crystal.png` mask), `provenance.json`, the
catalogue entries in `game/assets/registry/biome_props.json` (status review)
and replaces the pack's trees, rocks and bushes there (their biome weights
move to the new props per biome and category, kept in the provenance for a
revert). Contact sheets: `build/props/world/sheet_<category>.png`.
"""
from __future__ import annotations

import colorsys
import hashlib
import json
import math
import subprocess
import sys
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
BUILD = REPO / "build/props/world"
RUNTIME = REPO / "game/assets/runtime/world/props/blender"
RES_ROOT = "res://assets/runtime/world/props/blender"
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

# Biome caps on rocks: colour, share of up-facing pixels and the biomes.
CAP_UP = 0.62             # world normal z above which a face counts as "up"
CAPS = {
    "moss": {"colour": (92, 132, 70), "cover": 0.75, "biomes": ["grass", "forest"]},
    "swamp": {"colour": (66, 98, 62), "cover": 0.85, "biomes": ["swamp"]},
    "snow": {"colour": (226, 236, 246), "cover": 0.95, "biomes": ["snow"]},
    "sand": {"colour": (206, 180, 124), "cover": 0.45, "biomes": ["desert"]},
    "bare": {"colour": None, "cover": 0.0, "biomes": ["stone", "magic"]},
}
CRYSTAL_GREYS = [(58, 62, 78), (104, 110, 128), (158, 166, 184), (206, 214, 228), (240, 244, 252)]
BIOME_FORCE = {"grass": "nature", "grove": "nature", "forest": "nature", "swamp": "nature", "magic": "nature",
               "stone": "earth", "beach": "water", "desert": "flame", "snow": "frost"}

# User decisions 2026-09-27: tree heights like the pack, tree biomes.
TREES = {
    0: (8.0, ["forest", "stone"]), 1: (6.5, ["forest", "stone", "snow"]), 2: (7.0, ["snow"]),
    3: (6.0, ["grass", "forest"]), 4: (6.0, ["grass", "forest"]), 5: (6.5, ["grass", "forest"]),
    6: (6.0, ["swamp"]), 7: (5.5, ["grove"]), 8: (5.0, ["grass"]), 9: (5.0, ["grass"]),
    10: (5.5, ["grove"]), 11: (5.5, ["grove"]), 12: (5.5, ["grove"]), 13: (5.5, ["grove"]),
    14: (6.5, ["magic"]), 15: (5.0, ["stone", "desert", "swamp"]), 16: (5.0, ["desert"]),
    17: (6.5, ["swamp"]), 18: (6.5, ["magic"]), 19: (6.0, ["magic"]),
}
# rocks_bushes: bushes, crystal rocks, rock + plant groups (moss/swamp only).
# Bushes: (height in metres like the pack's 1-3 m bushes, biomes).
BUSHES = {44: (1.0, ["grass", "forest", "swamp", "stone"]), 45: (1.4, ["grass", "grove", "magic"]),
          51: (1.3, ["grass", "grove", "magic"]), 53: (1.1, ["forest", "swamp"]), 55: (1.6, ["grass", "grove"]),
          56: (0.9, ["forest", "swamp", "snow"])}
CRYSTALS = [0, 14, 18, 26, 31, 36, 37, 39, 46, 50]
GROUPS = [3, 35, 42, 49, 52]
ROCK_SCALE = 11.0         # model units -> metres, one factor for all rocks
CRYSTAL_SHARE = {"stone": 0.05, "snow": 0.05, "magic": 0.4}
WIND = {"tree": 1.0, "bush": 0.6, "rock": 0.0}
DEPTH_STRENGTH = {"tree": 0.7, "bush": 0.8, "rock": 1.0}
REPLACED = ["tree", "rock", "bush"]


def split_index(name: str) -> int:
    return int(name.rsplit("_", 1)[1])


def jobs_from_sources() -> list[dict]:
    jobs = []
    for i, (height, _) in TREES.items():
        jobs.append({"set": "trees", "object": f"trees_{i:02d}", "category": "tree", "height": height})
    index = json.loads((REPO / "art/blender/props/rocks_bushes/source/rocks_bushes_split.json").read_text())
    for entry in index["objects"]:
        i = split_index(entry["id"])
        model_height = entry["size"][2]
        if i in BUSHES:
            jobs.append({"set": "rocks_bushes", "object": entry["id"], "category": "bush", "height": BUSHES[i][0]})
        else:
            jobs.append({"set": "rocks_bushes", "object": entry["id"], "category": "rock",
                         "height": round(model_height * ROCK_SCALE, 3), "crystal": i in CRYSTALS})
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
    seeds = [r for r in z_range if (z_range[r][1] - z_range[r][0]) / max(math.sqrt(areas[r]), 1e-9) > 1.3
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
        reach = 0.04 * size
        for r in z_range:
            if r not in chosen and sum(1 for co in verts[r] if tree.find(co)[2] < reach) > 0.6 * len(verts[r]):
                chosen.add(r)
    values = [1.0 if region[i] in chosen else 0.0 for i in range(len(bm.faces))]
    bm.free()
    return values


def blender_main(jobs: list[dict], out: Path) -> None:
    import bpy
    from bpy_extras.object_utils import world_to_camera_view
    from mathutils import Vector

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
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.12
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
    crystal, cn, cl, ce = data_material("crystal")
    attribute = cn.new("ShaderNodeAttribute")
    attribute.attribute_name = "crystal"
    attribute.attribute_type = "GEOMETRY"
    cl.new(attribute.outputs["Fac"], ce.inputs["Color"])

    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 1.6
    sun.rotation_euler = (math.radians(40), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera
    rise = math.tan(math.radians(ELEVATION_DEG))

    loaded: dict[str, list] = {}
    meta = {}

    def render(name: str, override, raw: bool) -> None:
        bpy.context.view_layer.material_override = override
        scene.view_settings.view_transform = "Raw" if raw else "Standard"
        scene.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)

    for job in jobs:
        if job["set"] not in loaded:
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=str(REPO / f"art/blender/props/{job['set']}/source/{job['set']}_split.glb"))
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
        # Uniform scale to the prop height, base centre on the origin.
        points = [target.matrix_world @ v.co for v in target.data.vertices]
        low_z, high_z = min(p.z for p in points), max(p.z for p in points)
        scale = job["height"] / (high_z - low_z)
        base = Vector(((min(p.x for p in points) + max(p.x for p in points)) / 2,
                       (min(p.y for p in points) + max(p.y for p in points)) / 2, low_z))
        target.location = (target.location - base) * scale
        target.scale = target.scale * scale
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
        name = job["object"]
        render(f"{name}_albedo", None, False)
        render(f"{name}_light", clay, False)
        render(f"{name}_depth", depth, True)
        render(f"{name}_normal", normal, True)
        render(f"{name}_up", up, True)
        if job.get("crystal"):
            values = facet_mask(target)
            attr = target.data.attributes.get("crystal") or target.data.attributes.new("crystal", "FLOAT", "FACE")
            attr.data.foreach_set("value", values)
            render(f"{name}_crystal", crystal, True)
        bpy.context.view_layer.material_override = None
        scene.view_settings.view_transform = "Standard"
        # Trunk footprint for trees: the lowest 15 % of the model.
        low = [p for p in points if p.z < 0.15 * job["height"]] if job["category"] == "tree" else points
        meta[name] = {"size": side, "anchor": [ground.x * side, (1 - ground.y) * side], "depth_m": far - near,
                      "footprint": [max(p.x for p in low) - min(p.x for p in low),
                                    max(p.y for p in low) - min(p.y for p in low)]}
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


def normalised(colour) -> tuple:
    """Brightness compressed, not dropped: brown (dark orange) and orange
    stay apart, light levels of one material mostly fall together."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h, s, 0.3 + 0.5 * v))


def noise(x: int, y: int, salt: str) -> float:
    """Stable per-pixel noise in 2x2 blocks (hand-placed clumps, not dither)."""
    digest = hashlib.blake2b(f"{salt}:{x // 2},{y // 2}".encode(), digest_size=4).digest()
    return int.from_bytes(digest, "little") / 0xFFFFFFFF


def load_passes(name: str, size: int):
    """4x4 blocks -> one art pixel (coverage >= 50 %): the most typical
    albedo colour and the mean of every data pass."""
    from PIL import Image
    raw = {}
    for key in ("albedo", "light", "depth", "normal", "up", "crystal"):
        path = BUILD / f"{name}_{key}.png"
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
                    "depth": max(raw["depth"][s][0] for s in samples) / 255.0,
                    "normal": tuple(sum(raw["normal"][s][i] for s in samples) / k / 255.0 * 2 - 1 for i in range(3)),
                    "up": sum(raw["up"][s][0] for s in samples) / k / 255.0,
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


def stylise(px: dict, size: int, depth_m: float, cap: str | None, salt: str):
    """Look C+ plus the optional biome cap. Returns (art, crystal pixels)."""
    from PIL import Image
    pixels = list(px)
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata([normalised(px[p]["albedo"]) for p in pixels])
    quant = strip.quantize(colors=CLUSTERS, method=Image.MEDIANCUT)
    index = list(quant.get_flattened_data() if hasattr(quant, "get_flattened_data") else quant.getdata())
    bases = {}
    for i in set(index):
        members = sorted((px[p]["albedo"] for p, k in zip(pixels, index) if k == i), key=luma)
        base = members[len(members) // 2]
        h, _, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in base))
        bases[i] = shift(base, TEAL_HUE, 0.3 if 0.17 <= h <= 0.5 else 0.0, 0.96, -0.02)
    ramps = {k: ramp(c) for k, c in bases.items()}
    values = sorted(px[p]["light"] for p in pixels)
    cut = [values[int(len(values) * q)] for q in CUTS]
    lum = {p: luma(px[p]["albedo"]) for p in pixels}
    crystal = {p for p in pixels if px[p]["crystal"]}
    cap_spec = CAPS.get(cap) if cap else None
    cap_ramp = ramp(cap_spec["colour"]) if cap_spec and cap_spec["colour"] else None
    art = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out = art.load()
    tone_ramp = {}
    for p, k in zip(pixels, index):
        x, y = p
        step = sum(1 for c in cut if px[p]["light"] > c)
        near = [lum[q] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if q in lum]
        local = sum(near) / len(near) if near else lum[p]
        if lum[p] > local + HIGHPASS:
            step += 1
        elif lum[p] < local - HIGHPASS:
            step -= 1
        tone = max(1, min(4, step + 1))
        tones = ramps[k]
        if p in crystal:
            tones = CRYSTAL_GREYS
        elif cap_ramp and grey(px[p]["albedo"]) and px[p]["up"] > CAP_UP \
                and noise(x, y, salt) < cap_spec["cover"] * min(1.0, (px[p]["up"] - CAP_UP) / 0.2 + 0.4):
            tones = cap_ramp
            tone = max(2, tone)
        tone_ramp[p] = tones
        out[p] = tones[tone] + (255,)
    art = fold_lone(art, pixels)
    out = art.load()
    jump = LINE_M / max(depth_m, 0.01)
    for p in pixels:
        x, y = p
        for q in ((x, y - 1), (x - 1, y), (x + 1, y)):
            if q in px and px[q]["depth"] - px[p]["depth"] > jump:
                out[p] = tone_ramp[p][0] + (255,)
                break
    return art, crystal


def grey(colour) -> bool:
    """Stone texture (capable of a cap), not plant or crystal glint."""
    _, s, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return s < 0.25


def outline_and_crop(art, px, crystal):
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
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]:
                    out[x, y] = OUTLINE
                    nrm[x, y] = nrm[nx, ny]
                    break
    box = result.getbbox()
    box = (max(0, box[0] - 1), max(0, box[1] - 1), min(w, box[2] + 1), min(h, box[3] + 1))
    mask = None
    if crystal:
        mask = Image.new("L", art.size, 0)
        for p in crystal:
            mask.putpixel(p, 255)
        mask = mask.crop(box)
    return result.crop(box), normal.crop(box), mask, box


def post(jobs: list[dict]) -> None:
    from PIL import Image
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
    for job in jobs:
        name = job["object"]
        info = meta[name]
        px = load_passes(name, info["size"])
        i = split_index(name)
        category = job["category"]
        if category == "rock":
            caps = ["moss", "swamp"] if i in GROUPS else (["bare", "snow"] if job.get("crystal") else list(CAPS))
        else:
            caps = [None]
        for cap in caps:
            art, crystal = stylise(px, info["size"], info["depth_m"], cap, name)
            final, normal, mask, box = outline_and_crop(art, px, crystal)
            prefix = {"tree": "bp_tree", "bush": "bp_bush", "rock": "bp_crystal" if job.get("crystal") else "bp_rock"}[category]
            stem = f"{prefix}_{i:02d}" + (f"_{cap}" if cap else "")
            final.save(RUNTIME / f"{stem}.png")
            normal.save(RUNTIME / f"{stem}_n.png")
            if mask is not None:
                mask.save(RUNTIME / f"{stem}_crystal.png")
            anchor = [round(info["anchor"][0] - box[0], 1), round(info["anchor"][1] - box[1], 1)]
            footprint = [round(max(0.25, min(8.0, v * 0.8)), 3) for v in info["footprint"]]
            built[stem] = {"job": job, "cap": cap, "size": final.size, "anchor": anchor, "footprint": footprint,
                           "mask": mask is not None}
            provenance["assets"][stem] = {"object": name, "size": list(final.size), "sha256": sha256(RUNTIME / f"{stem}.png"),
                                          "height_m": job["height"]}
        print("built", name, category, len(caps))
    entries = catalogue_entries(built, registry)
    replaced = {}
    for prop in registry["props"]:
        if prop["category"] in REPLACED and not prop["id"].startswith("bp_") and prop.get("biomes"):
            replaced[prop["id"]] = prop["biomes"]
            prop["biomes"] = {}
    if replaced:
        provenance["replaced_pack_biomes"] = replaced
    ids = {e["id"] for e in entries}
    registry["props"] = [p for p in registry["props"] if p["id"] not in ids] + entries
    REGISTRY.write_text(json.dumps(registry, indent=2) + "\n")
    provenance_path.write_text(json.dumps(provenance, indent=2) + "\n")
    sheets(built)


def catalogue_entries(built: dict, registry: dict) -> list[dict]:
    """Biome weights: per biome and category the new props share the pack's
    weight sum (so the tree/rock/bush mix per biome stays); rocks use a
    subset per biome sized to that sum; crystal rocks take CRYSTAL_SHARE of
    the rock weight in their biomes."""
    sums: dict = {}
    source = json.loads((RUNTIME / "provenance.json").read_text()).get("replaced_pack_biomes") \
        if (RUNTIME / "provenance.json").exists() else None
    if not source:
        source = {p["id"]: p.get("biomes", {}) for p in registry["props"]
                  if p["category"] in REPLACED and not p["id"].startswith("bp_")}
    category_of = {p["id"]: p["category"] for p in registry["props"]}
    for pid, biomes in source.items():
        for biome, weight in biomes.items():
            sums.setdefault(biome, Counter())[category_of[pid]] += weight
    members: dict = {}   # (biome, category) -> [stem]
    for stem, b in built.items():
        job, cap = b["job"], b["cap"]
        i = split_index(job["object"])
        if job["category"] == "tree":
            biomes = TREES[i][1]
        elif job["category"] == "bush":
            biomes = BUSHES[i][1]
        elif job.get("crystal"):
            biomes = ["stone", "magic"] if cap == "bare" else ["snow"]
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
        if key == "rock":
            # A stable subset per biome, about two weight units per rock.
            count = max(3, min(len(stems), round(total / 2)))
            stems = sorted(stems, key=lambda s: hashlib.sha1(f"{biome}:{s}".encode()).hexdigest())[:count]
        each = max(1, min(100, round(total / len(stems))))
        for stem in stems:
            weights[stem][biome] = each
    entries = []
    for stem, b in sorted(built.items()):
        job = b["job"]
        category = job["category"]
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
            entry["crystal_elements"] = {biome: BIOME_FORCE[biome] for biome in weights[stem]}
        entries.append(entry)
    return entries


def sheets(built: dict) -> None:
    from PIL import Image, ImageDraw
    groups: dict = {}
    for stem in sorted(built):
        groups.setdefault(stem.split("_")[1], []).append(stem)
    for group, stems in groups.items():
        images = [(s, Image.open(RUNTIME / f"{s}.png")) for s in stems]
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
        raise SystemExit("usage: world_props.py build [--post-only] [--only a,b]")
    jobs = jobs_from_sources()
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
        jobs = [j for j in jobs if j["object"] in only]
    BUILD.mkdir(parents=True, exist_ok=True)
    if "--post-only" not in sys.argv:
        job_file = BUILD / "jobs.json"
        job_file.write_text(json.dumps(jobs))
        for set_name in ("trees", "rocks_bushes"):
            subset = [j for j in jobs if j["set"] == set_name]
            if not subset:
                continue
            part = BUILD / f"jobs_{set_name}.json"
            part.write_text(json.dumps(subset))
            subprocess.run([BLENDER, "--background", "--factory-startup", "--python", __file__, "--", "--blender",
                            str(part), str(BUILD)], check=True)
            (BUILD / f"render_{set_name}.json").write_text((BUILD / "render.json").read_text())
        merged = {}
        for set_name in ("trees", "rocks_bushes"):
            path = BUILD / f"render_{set_name}.json"
            if path.exists():
                merged.update(json.loads(path.read_text()))
        (BUILD / "render.json").write_text(json.dumps(merged, indent=2))
    post(jobs)


if __name__ == "__main__":
    main()
