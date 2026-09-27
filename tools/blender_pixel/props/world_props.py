"""World props from the split source GLBs (Blender pipeline queue 4).

    python3 tools/blender_pixel/props/world_props.py compare [--post-only]

Sources: `art/blender/props/<set>/source/<set>_split.glb`, made by
`split_sources.py` (one named object per prop). Static props, one view: the
game camera's elevation (35.26 deg) from the front, orthographic, 4x
supersampled; pass "albedo" (texture colour as emission) and pass "light"
(white clay under the sun), like `ancient_traces.py`.

`compare` renders a look comparison (user 2026-09-27: keep the world's
pixel-art look, hand-drawn, fitting Duskroot; compare before deciding):

- A "pack ramps": the trace method, every pixel classed into a material
  zone and drawn from the pack's stone/moss/wood ramps.
- B "hand-pixelled": the model's own colours, clustered into a few material
  colours; each gets a hard 4-step ramp (cooler, more saturated shadows,
  warmer lights), the step comes from the softened light pass (big light
  clumps), the texture only darkens crevices; lone pixels fold into their
  neighbours; the pack's navy outline.
- C "Duskroot tone": B with the base colours graded towards the Duskroot
  palette (teal-leaning, a little desaturated, deep navy shadows).

Both at the world props' 24 px per metre, next to pack sprites of the same
category. Output: `build/props/compare/compare_sheet.png`.
"""
from __future__ import annotations

import colorsys
import json
import subprocess
import sys
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
BUILD = REPO / "build/props"
BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"
PX_PER_METRE = 24
SUPERSAMPLE = 4
ELEVATION_DEG = 35.264
OUTLINE = (5, 9, 24, 255)

# Comparison picks: (set, object, category, height in metres, trace zones).
COMPARE = [
    ("trees", "trees_03", "tree", 5.5, ["moss", "wood"]),
    ("trees", "trees_07", "tree", 5.5, ["moss", "wood"]),
    ("rocks_bushes", "rocks_bushes_07", "rock", 1.2, []),
    ("rocks_bushes", "rocks_bushes_26", "rock", 1.8, []),
    ("rocks_bushes", "rocks_bushes_51", "bush", 1.0, ["moss", "wood"]),
]
PACK_REFERENCE = {"tree": ["tree_00", "tree_03"], "rock": ["rock_00", "rock_04"], "bush": ["bush_00"]}

# Variant B parameters.
CLUSTERS = 5          # material colours per prop
RAMP = 4              # tones per material colour
SHADOW_HUE = 0.62     # shadows lean towards this hue (blue violet)
LIGHT_HUE = 0.14      # lights lean towards this hue (warm yellow)
CUTS = (0.2, 0.5, 0.82)   # light quantiles between the four tones
CREVICE_SHARE = 0.12  # darkest texture share that steps one tone down
# Variant C (Duskroot grade): base colours lean teal, shadows deep navy.
DUSK_HUE = 0.47
# Variant C+ (detailed).
DETAIL_CLUSTERS = 6
DETAIL_HIGHPASS = 14      # luma difference to the 3x3 neighbours for one step
DETAIL_LINE_M = 0.12      # depth jump (metres) that draws an inner line
DUSK_SHADOW_HUE = 0.64


# --------------------------------------------------------------------------
# Blender side

def blender_main(jobs: list[dict], out: Path) -> None:
    import math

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
    clay = bpy.data.materials.new("clay")
    clay.use_nodes = True
    clay_bsdf = [n for n in clay.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    clay_bsdf.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1.0)
    clay_bsdf.inputs["Roughness"].default_value = 1.0
    depth = bpy.data.materials.new("depth")
    depth.use_nodes = True
    dn, dl = depth.node_tree.nodes, depth.node_tree.links
    dn.clear()
    camera_data = dn.new("ShaderNodeCameraData")
    depth_range = dn.new("ShaderNodeMapRange")
    depth_range.name = "range"
    depth_range.inputs["To Min"].default_value = 1.0
    depth_range.inputs["To Max"].default_value = 0.0
    depth_emission = dn.new("ShaderNodeEmission")
    depth_out = dn.new("ShaderNodeOutputMaterial")
    dl.new(camera_data.outputs["View Z Depth"], depth_range.inputs["Value"])
    dl.new(depth_range.outputs["Result"], depth_emission.inputs["Color"])
    dl.new(depth_emission.outputs["Emission"], depth_out.inputs["Surface"])
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 1.6
    sun.rotation_euler = (math.radians(40), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera
    up = math.tan(math.radians(ELEVATION_DEG))

    loaded: dict[str, list] = {}
    meta = {}
    for job in jobs:
        if job["set"] not in loaded:
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=str(REPO / f"art/blender/props/{job['set']}/source/{job['set']}_split.glb"))
            loaded[job["set"]] = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
            # Emission albedo pass: the base colour texture drives an emission shader.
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
        target = None
        for objs in loaded.values():
            for obj in objs:
                obj.hide_render = obj.name != job["object"]
                if obj.name == job["object"]:
                    target = obj
        bpy.context.view_layer.update()
        points = [target.matrix_world @ v.co for v in target.data.vertices]
        low_z = min(p.z for p in points)
        high_z = max(p.z for p in points)
        scale = job["height"] / (high_z - low_z)
        base = Vector(((min(p.x for p in points) + max(p.x for p in points)) / 2,
                       (min(p.y for p in points) + max(p.y for p in points)) / 2, low_z))
        target.location = (target.location - base) * scale
        target.scale = target.scale * scale
        bpy.context.view_layer.update()
        points = [target.matrix_world @ v.co for v in target.data.vertices]
        centre = Vector((0, 0, job["height"] / 2))
        camera.location = centre + Vector((0, -20, 20 * up))
        camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        inverse = camera.matrix_world.inverted()
        local = [inverse @ p for p in points]
        xs, ys = [p.x for p in local], [p.y for p in local]
        side_x = int(math.ceil((max(xs) - min(xs) + 0.3) * PX_PER_METRE))
        side_y = int(math.ceil((max(ys) - min(ys) + 0.3) * PX_PER_METRE))
        camera.location = camera.matrix_world @ Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
        camera.data.ortho_scale = max(side_x, side_y) / PX_PER_METRE
        side = max(side_x, side_y)
        scene.render.resolution_x = side * SUPERSAMPLE
        scene.render.resolution_y = side * SUPERSAMPLE
        bpy.context.view_layer.update()
        ground = world_to_camera_view(scene, camera, Vector((0, 0, 0)))
        for material in target.data.materials:
            nodes, links = material.node_tree.nodes, material.node_tree.links
            output = [n for n in nodes if n.type == "OUTPUT_MATERIAL"][0]
            links.new(nodes["albedo"].outputs["Emission"], output.inputs["Surface"])
        bpy.context.view_layer.material_override = None
        scene.render.filepath = str(out / f"{job['object']}_albedo.png")
        bpy.ops.render.render(write_still=True)
        bpy.context.view_layer.material_override = clay
        scene.render.filepath = str(out / f"{job['object']}_light.png")
        bpy.ops.render.render(write_still=True)
        # Pass "depth": camera distance, near = white, over the prop's depth range.
        near = min(-p.z for p in local)
        far = max(-p.z for p in local)
        depth_nodes = depth.node_tree.nodes
        depth_nodes["range"].inputs["From Min"].default_value = near
        depth_nodes["range"].inputs["From Max"].default_value = far
        bpy.context.view_layer.material_override = depth
        scene.view_settings.view_transform = "Raw"
        scene.render.filepath = str(out / f"{job['object']}_depth.png")
        bpy.ops.render.render(write_still=True)
        scene.view_settings.view_transform = "Standard"
        bpy.context.view_layer.material_override = None
        xs_w = [p.x for p in points]
        ys_w = [p.y for p in points]
        meta[job["object"]] = {"size": [side, side], "anchor": [ground.x * side, (1 - ground.y) * side],
                               "depth_m": far - near,
                               "footprint": [max(xs_w) - min(xs_w), max(ys_w) - min(ys_w)]}
        target.hide_render = True
    (out / "render.json").write_text(json.dumps(meta, indent=2))


# --------------------------------------------------------------------------
# Pixel post (system Python + PIL)

def luma(c) -> float:
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def downsample(out: Path, name: str, size: list[int]):
    """4x4 blocks -> one art pixel (coverage >= 50 %); the most typical
    colour of the block and the mean light."""
    from PIL import Image
    albedo_raw = Image.open(out / f"{name}_albedo.png").convert("RGBA").load()
    light_raw = Image.open(out / f"{name}_light.png").convert("RGBA").load()
    depth_path = out / f"{name}_depth.png"
    depth_raw = Image.open(depth_path).convert("RGBA").load() if depth_path.exists() else None
    depth = {}
    w, h = size
    n = SUPERSAMPLE
    albedo = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dst = albedo.load()
    light = {}
    for y in range(h):
        for x in range(w):
            samples, lum, near = [], 0.0, 0.0
            for yy in range(y * n, y * n + n):
                for xx in range(x * n, x * n + n):
                    if albedo_raw[xx, yy][3] >= 128:
                        samples.append(albedo_raw[xx, yy][:3])
                        lum += luma(light_raw[xx, yy]) / 255.0
                        if depth_raw:
                            near = max(near, depth_raw[xx, yy][0] / 255.0)
            if len(samples) * 2 >= n * n:
                mean = [sum(c[i] for c in samples) / len(samples) for i in range(3)]
                best = min(samples, key=lambda c: sum((c[i] - mean[i]) ** 2 for i in range(3)))
                dst[x, y] = best + (255,)
                light[(x, y)] = lum / len(samples)
                depth[(x, y)] = near
    return albedo, light, depth


def outline(art):
    w, h = art.size
    src = art.load()
    result = art.copy()
    out = result.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]:
                    out[x, y] = OUTLINE
                    break
    box = result.getbbox()
    return result.crop((max(0, box[0] - 1), max(0, box[1] - 1), min(w, box[2] + 1), min(h, box[3] + 1)))


def shift(colour, hue_to, amount, value_mul, sat_add):
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    delta = ((hue_to - h + 0.5) % 1.0) - 0.5
    h = (h + delta * amount) % 1.0
    s = min(1.0, max(0.0, s + sat_add))
    v = min(1.0, max(0.0, v * value_mul))
    return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h, s, v))


def hand_ramp(colour, deep: bool = False) -> list[tuple]:
    """Dark to light: deep shadow, shadow, base, light (hue-shifted)."""
    hue = DUSK_SHADOW_HUE if deep else SHADOW_HUE
    return [shift(colour, hue, 0.3 if deep else 0.2, 0.45 if deep else 0.52, 0.12),
            shift(colour, hue, 0.12, 0.74, 0.06), tuple(colour), shift(colour, LIGHT_HUE, 0.12, 1.2, -0.08)]


def fold_lone(art, pixels, passes=2, min_same=2):
    w, h = art.size
    for _ in range(passes):
        src = art.copy()
        s = src.load()
        o = art.load()
        for (x, y) in pixels:
            c = s[x, y][:3]
            votes = Counter(s[nx, ny][:3] for nx in range(x - 1, x + 2) for ny in range(y - 1, y + 2)
                            if (nx, ny) != (x, y) and 0 <= nx < w and 0 <= ny < h and s[nx, ny][3])
            if votes and votes[c] < min_same:
                o[x, y] = votes.most_common(1)[0][0] + (255,)
    return art


def normalised(colour) -> tuple:
    """Brightness compressed, not dropped: brown (dark orange) and orange
    stay apart, light levels of one material mostly fall together."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h, s, 0.3 + 0.5 * v))


def dusk_grade(colour) -> tuple:
    """Greens lean teal (the pack's foliage), every colour a little muted."""
    h, _, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    lean = 0.35 if 0.17 <= h <= 0.5 else 0.0
    return shift(colour, DUSK_HUE, lean, 0.92, -0.08)


def hand_pixelled(albedo, light, dusk: bool = False):
    """Variant B (dusk=False) and C (dusk=True: the base colours are graded
    towards the Duskroot palette, a little desaturated and teal-leaning,
    shadows deeper navy).

    The ramp step comes from the light pass, blurred over the 3x3 art-pixel
    neighbourhood so light falls in big clumps; the texture only darkens
    crevices (its darkest share steps one tone down)."""
    from PIL import Image
    src = albedo.load()
    pixels = list(light)
    # Cluster by hue and saturation only (every colour at one brightness), so
    # a cluster is a material colour and not a light level.
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata([normalised(src[p][:3]) for p in pixels])
    quant = strip.quantize(colors=CLUSTERS, method=Image.MEDIANCUT)
    index = list(quant.get_flattened_data() if hasattr(quant, "get_flattened_data") else quant.getdata())
    bases = {}
    for i in set(index):
        members = sorted((src[p][:3] for p, k in zip(pixels, index) if k == i), key=luma)
        base = members[len(members) // 2]
        if dusk:
            base = dusk_grade(base)
        bases[i] = base
    soft = {}
    for (x, y) in pixels:
        near = [light[(nx, ny)] for nx in range(x - 1, x + 2) for ny in range(y - 1, y + 2) if (nx, ny) in light]
        soft[(x, y)] = sum(near) / len(near)
    values = sorted(soft.values())
    cut = [values[int(len(values) * q)] for q in CUTS]
    lums = sorted(luma(src[p]) for p in pixels)
    crevice = lums[int(len(lums) * CREVICE_SHARE)]
    art = Image.new("RGBA", albedo.size, (0, 0, 0, 0))
    out = art.load()
    for p, k in zip(pixels, index):
        step = sum(1 for c in cut if soft[p] > c)
        if luma(src[p]) < crevice:
            step -= 1
        ramp = hand_ramp(bases[k], deep=dusk)
        out[p] = ramp[max(0, min(RAMP - 1, step))] + (255,)
    return fold_lone(art, pixels, passes=3, min_same=3)


def detailed(albedo, light, depth, depth_m: float):
    """Variant C+ (user 2026-09-27: C, but more detailed, C looked washed
    out): C's Duskroot grade with more contrast and less muting, the light
    step without blur, texture detail as a high-pass (a pixel clearly
    brighter/darker than its 3x3 neighbourhood steps one tone), lighter
    clean-up, and dark inner lines where a clump or rock face overlaps the
    part behind it (depth jump to a nearer neighbour above or beside)."""
    from PIL import Image
    src = albedo.load()
    pixels = list(light)
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata([normalised(src[p][:3]) for p in pixels])
    quant = strip.quantize(colors=DETAIL_CLUSTERS, method=Image.MEDIANCUT)
    index = list(quant.get_flattened_data() if hasattr(quant, "get_flattened_data") else quant.getdata())
    bases = {}
    for i in set(index):
        members = sorted((src[p][:3] for p, k in zip(pixels, index) if k == i), key=luma)
        h, _, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in members[len(members) // 2]))
        lean = 0.3 if 0.17 <= h <= 0.5 else 0.0
        bases[i] = shift(members[len(members) // 2], DUSK_HUE, lean, 0.96, -0.02)
    values = sorted(light.values())
    cut = [values[int(len(values) * q)] for q in CUTS]
    lum = {p: luma(src[p]) for p in pixels}
    art = Image.new("RGBA", albedo.size, (0, 0, 0, 0))
    out = art.load()
    ramps = {}
    for p, k in zip(pixels, index):
        x, y = p
        step = sum(1 for c in cut if light[p] > c)
        near = [lum[q] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if q in lum]
        local = sum(near) / len(near) if near else lum[p]
        if lum[p] > local + DETAIL_HIGHPASS:
            step += 1
        elif lum[p] < local - DETAIL_HIGHPASS:
            step -= 1
        ramps[p] = ramps_for(bases[k])
        out[p] = ramps[p][max(1, min(4, step + 1))] + (255,)  # tone 0 is the line
    art = fold_lone(art, pixels, passes=1, min_same=1)
    out = art.load()
    # Inner lines: the pixel sits behind a nearer neighbour (up, left, right).
    jump = DETAIL_LINE_M / max(depth_m, 0.01)
    for p in pixels:
        x, y = p
        for q in ((x, y - 1), (x - 1, y), (x + 1, y)):
            if q in depth and depth[q] - depth[p] > jump:
                out[p] = ramps[p][0] + (255,)
                break
    return art


def ramps_for(colour) -> list[tuple]:
    """Five tones, dark to light: line, deep shadow, shadow, base, light."""
    return [shift(colour, DUSK_SHADOW_HUE, 0.22, 0.3, 0.12), shift(colour, DUSK_SHADOW_HUE, 0.16, 0.5, 0.1),
            shift(colour, DUSK_SHADOW_HUE, 0.07, 0.74, 0.05), tuple(colour),
            shift(colour, LIGHT_HUE, 0.14, 1.25, -0.06)]


def post_compare(out: Path) -> None:
    from PIL import Image, ImageDraw
    sys.path.insert(0, str(Path(__file__).parent))
    import ancient_traces as traces

    meta = json.loads((out / "render.json").read_text())
    ramps = traces.pack_ramps()
    rows = {"Pack (heute)": [], "C Duskroot-Ton": [], "C+ detaillierter": []}
    pack_root = REPO / "game/assets/runtime/world/pack"
    for category, names in PACK_REFERENCE.items():
        for name in names:
            rows["Pack (heute)"].append((name, Image.open(pack_root / category / f"{name}.png").convert("RGBA")))
    for set_name, obj, category, height, zones in COMPARE:
        albedo, light, depth = downsample(out, obj, meta[obj]["size"])
        c = outline(hand_pixelled(albedo, light, dusk=True))
        d = outline(detailed(albedo, light, depth, meta[obj]["depth_m"]))
        for tag, im in (("C", c), ("Cplus", d)):
            im.save(out / f"{obj}_{tag}.png")
        rows["C Duskroot-Ton"].append((obj, c))
        rows["C+ detaillierter"].append((obj, d))
    scale, pad = 3, 16
    heights = {k: max(im.height for _, im in v) * scale + 40 for k, v in rows.items()}
    width = max(sum(im.width * scale + pad for _, im in v) for v in rows.values()) + 180
    sheet = Image.new("RGBA", (width, sum(heights.values())), (86, 112, 74, 255))
    draw = ImageDraw.Draw(sheet)
    y = 0
    for label, items in rows.items():
        draw.text((8, y + 8), label, fill="white")
        x = 170
        for name, im in items:
            big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
            sheet.alpha_composite(big, (x, y + heights[label] - big.height - 8))
            draw.text((x, y + 8), name.replace("rocks_bushes_", "rb_"), fill=(230, 230, 210))
            x += big.width + pad
        y += heights[label]
    sheet.save(out / "compare_sheet.png")
    print("sheet", out / "compare_sheet.png", sheet.size)


def main() -> None:
    if "--blender" in sys.argv:
        args = sys.argv[sys.argv.index("--") + 1:]
        jobs = json.loads(args[1])
        blender_main(jobs, Path(args[2]))
        return
    mode = sys.argv[1]
    if mode != "compare":
        raise SystemExit("usage: world_props.py compare [--post-only]")
    out = BUILD / "compare"
    out.mkdir(parents=True, exist_ok=True)
    if "--post-only" not in sys.argv:
        jobs = [{"set": s, "object": o, "height": h} for s, o, _, h, _ in COMPARE]
        subprocess.run([BLENDER, "--background", "--factory-startup", "--python", __file__, "--", "--blender",
                        json.dumps(jobs), str(out)], check=True)
    post_compare(out)


if __name__ == "__main__":
    main()
