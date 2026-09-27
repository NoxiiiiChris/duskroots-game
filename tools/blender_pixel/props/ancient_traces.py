"""Ancient trace props (A3 teaser): static pixel sprites from the user's Meshy GLB.

    python3 tools/blender_pixel/props/ancient_traces.py [--render-only | --post-only]

Source: one Meshy model with all six traces side by side (user, 2026-09-26),
`art/blender/props/ancient_traces/source/ancient_traces_source.glb` (Git LFS).
Style reference: `.../source/style_reference.png` (the user's pixel mockup).

1. Blender (background): import, split the mesh by loose parts into the six
   traces by their x position, scale each to its game height (user decision
   2026-09-26), render it alone, orthographic, front view from the game
   camera's elevation (35.26 deg), 4x supersampled, transparent film.
2. Pixel post (PIL): 4x4 blocks -> one art pixel (coverage >= 50 % opaque,
   mean colour), palette per prop, one-pixel dark outline, at the world
   props' 24 px per metre. Writes runtime PNGs, provenance and the catalogue
   entries (`game/assets/registry/biome_props.json`, empty `biomes` so the
   scatter never picks them; `WorldRemnants.trace_candidate` places them).
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
SOURCE = REPO / "art/blender/props/ancient_traces/source/ancient_traces_source.glb"
BUILD = REPO / "build/props/ancient_traces"
RUNTIME = REPO / "game/assets/runtime/world/props/ancient_traces"
REGISTRY = REPO / "game/assets/registry/biome_props.json"
BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"
PX_PER_METRE = 24
SUPERSAMPLE = 4
ELEVATION_DEG = 35.264
PALETTE = 40
# Style match with the world pack (user 2026-09-26: "must fit the rest of the
# game"): every pixel is classed into a material zone, each zone draws from a
# small colour ramp (stone, moss and wood ramps taken from the pack art), the
# ramp step comes from the light band plus the texture brightness, and the
# outline is the pack's navy black.
OUTLINE = (5, 9, 24, 255)
RAMP_STEPS = 5
FIXED_RAMPS = {
    "lava": [(96, 24, 14), (160, 44, 16), (222, 94, 22), (250, 150, 40), (255, 214, 110)],
    "ice": [(46, 72, 128), (78, 122, 186), (128, 172, 226), (184, 214, 244), (232, 246, 255)],
    "violet": [(40, 22, 70), (78, 38, 124), (128, 62, 190), (178, 110, 236), (222, 176, 255)],
}
# Zones each trace may use (anything else counts as stone).
ZONES = {
    "trace_root": ["moss", "wood"],
    "trace_footprint": ["lava"],
    "trace_spiral": ["moss"],
    "trace_vent": ["lava"],
    "trace_frozen": ["ice", "moss"],
    "trace_meteor": ["violet"],
}
SHADOW_SHARE, LIGHT_SHARE = 0.3, 0.3
WOOD_GREY = 0.45
SMOOTH_PASSES = 2

# Left to right on the source model; x = split positions between them (model
# units). Heights in metres (user 2026-09-26: "Vorschlag"); all solid.
TRACES = [
    {"id": "trace_root", "height": 2.4, "ancient": "sylvaroth"},
    {"id": "trace_footprint", "height": 1.8, "ancient": "gaiathyr"},
    {"id": "trace_spiral", "height": 1.8, "ancient": "nerevyth"},
    {"id": "trace_vent", "height": 0.9, "ancient": "pyrathos"},
    {"id": "trace_frozen", "height": 2.2, "ancient": "iskariel"},
    {"id": "trace_meteor", "height": 1.0, "ancient": ""},
]
SPLITS = [-0.50, -0.205, 0.035, 0.36, 0.595]


# --------------------------------------------------------------------------
# Blender side (runs inside Blender with --python this file -- --blender)

def blender_main() -> None:
    import bpy
    import bmesh
    import math
    from mathutils import Vector
    from bpy_extras.object_utils import world_to_camera_view

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    source = [o for o in bpy.data.objects if o.type == "MESH"][0]
    # Split by loose parts, then group the parts by their centre x.
    bpy.context.view_layer.objects.active = source
    source.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0005)
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = {i: [] for i in range(len(TRACES))}
    for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
        xs = [(obj.matrix_world @ v.co).x for v in obj.data.vertices]
        centre = (min(xs) + max(xs)) / 2
        groups[sum(1 for s in SPLITS if centre > s)].append(obj)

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
    # Pass "albedo": the texture colour alone (emission); pass "light": a
    # white clay under the sun. The post recombines them in flat bands.
    material = bpy.data.materials[0]
    nodes, links = material.node_tree.nodes, material.node_tree.links
    output = [n for n in nodes if n.type == "OUTPUT_MATERIAL"][0]
    principled = [n for n in nodes if n.type == "BSDF_PRINCIPLED"][0]
    emission = nodes.new("ShaderNodeEmission")
    base = principled.inputs["Base Color"]
    if base.is_linked:
        links.new(base.links[0].from_socket, emission.inputs["Color"])
    else:
        emission.inputs["Color"].default_value = base.default_value
    clay = bpy.data.materials.new("clay")
    clay.use_nodes = True
    clay_bsdf = [n for n in clay.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    clay_bsdf.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1.0)
    clay_bsdf.inputs["Roughness"].default_value = 1.0
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 1.6
    sun.rotation_euler = (math.radians(40), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera
    up = math.tan(math.radians(ELEVATION_DEG))

    BUILD.mkdir(parents=True, exist_ok=True)
    meta = {}
    for index, trace in enumerate(TRACES):
        parts = groups[index]
        for i, group in groups.items():
            for obj in group:
                obj.hide_render = i != index
        points = [obj.matrix_world @ v.co for obj in parts for v in obj.data.vertices]
        low = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
        high = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
        scale = trace["height"] / (high.z - low.z)
        base = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
        for obj in parts:
            obj.matrix_world = obj.matrix_world.copy()
            obj.location = (obj.location - base) * scale
            obj.scale = obj.scale * scale
        bpy.context.view_layer.update()
        points = [obj.matrix_world @ v.co for obj in parts for v in obj.data.vertices]
        centre = Vector((0, 0, trace["height"] / 2))
        camera.location = centre + Vector((0, -20, 20 * up))
        camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        # Frame: the projected extent plus a margin, whole art pixels.
        inverse = camera.matrix_world.inverted()
        local = [inverse @ p for p in points]
        width = max(p.x for p in local) - min(p.x for p in local)
        height = max(p.y for p in local) - min(p.y for p in local)
        side_x = int(math.ceil((width + 0.3) * PX_PER_METRE))
        side_y = int(math.ceil((height + 0.3) * PX_PER_METRE))
        cx = (max(p.x for p in local) + min(p.x for p in local)) / 2
        cy = (max(p.y for p in local) + min(p.y for p in local)) / 2
        camera.location = camera.matrix_world @ Vector((cx, cy, 0))
        camera.data.ortho_scale = max(side_x, side_y) / PX_PER_METRE
        scene.render.resolution_x = side_x * SUPERSAMPLE
        scene.render.resolution_y = side_y * SUPERSAMPLE
        bpy.context.view_layer.update()
        ground = world_to_camera_view(scene, camera, Vector((0, 0, 0)))
        links.new(emission.outputs["Emission"], output.inputs["Surface"])
        bpy.context.view_layer.material_override = None
        scene.render.filepath = str(BUILD / f"{trace['id']}_albedo.png")
        bpy.ops.render.render(write_still=True)
        bpy.context.view_layer.material_override = clay
        scene.render.filepath = str(BUILD / f"{trace['id']}_light.png")
        bpy.ops.render.render(write_still=True)
        meta[trace["id"]] = {"size": [side_x, side_y], "anchor": [ground.x * side_x, (1 - ground.y) * side_y],
                             "footprint": [(high.x - low.x) * scale, (high.y - low.y) * scale]}
        for obj in parts:
            obj.hide_render = True
    (BUILD / "render.json").write_text(json.dumps(meta, indent=2))


# --------------------------------------------------------------------------
# Pixel post (system Python + PIL)

def post() -> None:
    from PIL import Image, ImageEnhance

    meta = json.loads((BUILD / "render.json").read_text())
    ramps = pack_ramps()
    RUNTIME.mkdir(parents=True, exist_ok=True)
    provenance = {"source": str(SOURCE.relative_to(REPO)), "source_sha256": sha256(SOURCE),
                  "tool": "tools/blender_pixel/props/ancient_traces.py", "px_per_metre": PX_PER_METRE, "assets": {}}
    entries = []
    for trace in TRACES:
        info = meta[trace["id"]]
        albedo_raw = Image.open(BUILD / f"{trace['id']}_albedo.png").convert("RGBA").load()
        light_raw = Image.open(BUILD / f"{trace['id']}_light.png").convert("RGBA").load()
        w, h = info["size"]
        n = SUPERSAMPLE
        albedo = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dst = albedo.load()
        light = {}
        for y in range(h):
            for x in range(w):
                samples, lum = [], 0.0
                for yy in range(y * n, y * n + n):
                    for xx in range(x * n, x * n + n):
                        if albedo_raw[xx, yy][3] >= 128:
                            samples.append(albedo_raw[xx, yy][:3])
                            r, g, b, _ = light_raw[xx, yy]
                            lum += (0.3 * r + 0.59 * g + 0.11 * b) / 255.0
                if len(samples) * 2 >= n * n:
                    mean = [sum(c[i] for c in samples) / len(samples) for i in range(3)]
                    best = min(samples, key=lambda c: sum((c[i] - mean[i]) ** 2 for i in range(3)))
                    dst[x, y] = best + (255,)
                    light[(x, y)] = lum / len(samples)
        art = stylise(albedo, light, ramps, ZONES[trace["id"]])
        dst = art.load()
        outlined = art.copy()
        out = outlined.load()
        for y in range(h):
            for x in range(w):
                if dst[x, y][3]:
                    continue
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and dst[nx, ny][3]:
                        out[x, y] = OUTLINE
                        break
        # Crop to the opaque box plus one pixel; the anchor follows.
        box = outlined.getbbox()
        box = (max(0, box[0] - 1), max(0, box[1] - 1), min(w, box[2] + 1), min(h, box[3] + 1))
        final = outlined.crop(box)
        path = RUNTIME / f"{trace['id']}.png"
        final.save(path)
        anchor = [round(info["anchor"][0] - box[0], 1), round(info["anchor"][1] - box[1], 1)]
        footprint = [round(min(8.0, v * 0.8), 3) for v in info["footprint"]]
        provenance["assets"][trace["id"]] = {"size": list(final.size), "sha256": sha256(path), "height_m": trace["height"]}
        entries.append({"id": trace["id"], "category": "prop", "status": "review",
                        "texture": f"res://assets/runtime/world/props/ancient_traces/{trace['id']}.png",
                        "anchor_px": anchor, "world_height_m": round(final.size[1] / PX_PER_METRE, 3),
                        "collision_radius_m": round(min(4.0, min(footprint) * 0.5), 3), "layer": "main", "wind": 0.0,
                        "biomes": {}, "source": "tools/blender_pixel/props/ancient_traces.py",
                        "collision_footprint_m": footprint, "collision_offset_m": [0.0, 0.0],
                        "ancient": trace["ancient"]})
    (RUNTIME / "provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")
    registry = json.loads(REGISTRY.read_text())
    ids = {e["id"] for e in entries}
    registry["props"] = [p for p in registry["props"] if p["id"] not in ids] + entries
    REGISTRY.write_text(json.dumps(registry, indent=2) + "\n")
    sheet = Image.new("RGBA", (sum(Image.open(RUNTIME / f"{t['id']}.png").width * 3 + 12 for t in TRACES), 200 * 3), "#6e6e6e")
    x = 0
    for t in TRACES:
        im = Image.open(RUNTIME / f"{t['id']}.png")
        big = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
        sheet.alpha_composite(big, (x, sheet.height - big.height - 6))
        x += big.width + 12
    sheet.save(BUILD / "contact_sheet.png")
    print("traces", ", ".join(f"{t['id']} {Image.open(RUNTIME / (t['id'] + '.png')).size}" for t in TRACES))


def pack_ramps() -> dict:
    """Stone, moss and wood ramps from the pack art, dark to light."""
    import colorsys
    from PIL import Image
    pools = {"stone": [], "moss": [], "wood": []}
    root = REPO / "game/assets/runtime/world/pack"
    for category in ("rock", "tree"):
        for path in sorted((root / category).glob("*.png")):
            for p in Image.open(path).convert("RGBA").getdata():
                if p[3] < 128:
                    continue
                zone = classify(p[:3], ["moss", "wood"])
                if zone == "stone" and category == "tree":
                    continue
                pools[zone].append(p[:3])
    ramps = dict(FIXED_RAMPS)
    for zone, pixels in pools.items():
        strip = Image.new("RGB", (len(pixels), 1))
        strip.putdata(pixels)
        # One extra step, then the darkest dropped: that is the pack's
        # outline/contact shadow, too dark for a body colour.
        palette = strip.quantize(colors=RAMP_STEPS + 1, method=Image.MEDIANCUT).getpalette()[:(RAMP_STEPS + 1) * 3]
        colours = [tuple(palette[i:i + 3]) for i in range(0, (RAMP_STEPS + 1) * 3, 3)]
        colours = sorted(colours, key=lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2])[1:]
        if zone == "wood":
            # Old bark, not fresh trunk: halfway to grey.
            colours = [tuple(int(c[i] * (1 - WOOD_GREY) + (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]) * WOOD_GREY) for i in range(3)) for c in colours]
        ramps[zone] = colours
    return ramps


def classify(colour, allowed) -> str:
    import colorsys
    hue, sat, value = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    if "lava" in allowed and (hue <= 0.12 or hue >= 0.95) and sat > 0.5 and value > 0.45:
        return "lava"
    if "ice" in allowed and 0.5 <= hue <= 0.7 and sat > 0.12 and value > 0.4:
        return "ice"
    if "violet" in allowed and 0.7 <= hue <= 0.92 and sat > 0.25:
        return "violet"
    if "moss" in allowed and 0.14 <= hue <= 0.45 and sat > 0.3 and value > 0.2:
        return "moss"
    if "wood" in allowed and 0.02 <= hue <= 0.13 and sat > 0.22 and value < 0.8:
        return "wood"
    return "stone"


def stylise(albedo, light, ramps, zones):
    """Material zones x ramp steps (light band + texture brightness), then a
    majority pass so single noisy pixels fold into their neighbours."""
    from PIL import Image, ImageFilter
    src = albedo.load()
    values = sorted(light.values())
    cut_low = values[int(len(values) * SHADOW_SHARE)] if values else 0.0
    cut_high = values[int(len(values) * (1.0 - LIGHT_SHARE))] if values else 1.0
    zone_of = {xy: classify(src[xy][:3], zones) for xy in light}
    # Brightness tertiles per zone.
    bright = {}
    for zone in set(zone_of.values()):
        lums = sorted(0.3 * src[xy][0] + 0.59 * src[xy][1] + 0.11 * src[xy][2] for xy, z in zone_of.items() if z == zone)
        bright[zone] = (lums[len(lums) // 3], lums[2 * len(lums) // 3])
    art = Image.new("RGBA", albedo.size, (0, 0, 0, 0))
    out = art.load()
    for xy, lum in light.items():
        zone = zone_of[xy]
        band = 0 if lum < cut_low else (2 if lum > cut_high else 1)
        value = 0.3 * src[xy][0] + 0.59 * src[xy][1] + 0.11 * src[xy][2]
        level = 0 if value < bright[zone][0] else (2 if value > bright[zone][1] else 1)
        step = max(0, min(RAMP_STEPS - 1, band + level))
        out[xy] = ramps[zone][step] + (255,)
    # Majority of the opaque 3x3 neighbourhood (transparent pixels never vote).
    # Two passes: the second folds the remaining specks (bark and moss).
    from collections import Counter
    w, h = art.size
    for _ in range(SMOOTH_PASSES):
        result = art.copy()
        res = result.load()
        for (x, y) in light:
            votes = Counter(out[nx, ny][:3] for nx in range(x - 1, x + 2) for ny in range(y - 1, y + 2)
                            if 0 <= nx < w and 0 <= ny < h and out[nx, ny][3])
            colour, count = votes.most_common(1)[0]
            if count >= 4 and votes[out[x, y][:3]] <= 2:
                res[x, y] = colour + (255,)
        art, out = result, res
    return art


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    if "--blender" in sys.argv:
        blender_main()
        return
    if "--post-only" not in sys.argv:
        subprocess.run([BLENDER, "--background", "--python", __file__, "--", "--blender"], check=True)
    if "--render-only" not in sys.argv:
        post()


if __name__ == "__main__":
    main()
