"""Render the raw passes of every bubble piece (runs inside Blender; no .blend is kept or needed).

    Blender --background --factory-startup --python tools/blender_pixel/bubbles/render.py -- \
        --out build/bubbles/raw [--only alert heart]

Pieces: every glyph's grow steps (<glyph>__grow<i>) and loop frames (<glyph>__loop<j>), the emote bubble
(emote_bubble) and the 9-slice template (nine_template). Each is built from outlines.py, rendered
supersampled through the shared render rig twice: id_<piece>.png (every material in its flat id colour,
Standard view) and data_<piece>.png (the shared data pass: R = the toon light / DATA_LIGHT_SPAN).
<out>/manifest.json names each piece's frame and the light of a face looking straight at the camera,
the base-tone reference of post.py.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE))
import blender_render_rig as br  # noqa: E402
from creature_material import TOON_ALBEDO  # noqa: E402
from master_common import emission_override, ensure_collection, reset_scene, srgb_to_linear  # noqa: E402
import outlines  # noqa: E402
import shapes  # noqa: E402

SPEC = json.loads((HERE / "bubbles.json").read_text())
CAMERA = "BUBBLE_CAMERA"
PIECES = "BUBBLE_PIECE"
# Flat UI shapes read by their normals alone; cast shadows of a 0.01 m relief only add shadow-map noise.
CAST_SHADOWS = False
# The sprite rig's key comes mostly from the front, so a flat face and its rim read alike. The HUD's parts
# are lit from the upper left: the bubble scene turns the shared key that way (rim facing up or left ->
# highlight, down or right -> shadow, the face itself the base tone) and leaves the back rim light out.
KEY_ROTATION_DEG = (50.0, 0.0, -58.0)
FACING_CAMERA = Vector((0.0, -1.0, 0.0))


def profile_for(width: int, height: int) -> dict:
    """The render rig's profile keys for one frame: origin at the frame centre, px_m per output pixel."""
    return {
        "logical_width": width, "logical_height": height, "output_width": width, "output_height": height,
        "supersample": SPEC["supersample"], "render_engine": "BLENDER_EEVEE", "samples": 1,
        "film_filter_size": 0.0, "view_transform": "Standard", "motion_blur": False, "film_transparent": True,
        "camera_name": CAMERA, "camera_elevation_deg": SPEC["camera_elevation_deg"],
        "camera_distance": SPEC["camera_distance"], "ortho_scale": max(width, height) * SPEC["px_m"],
        "frame_anchor": [width / 2, height / 2],
    }


def front_light(scene) -> float:
    """The toon light input of a face looking straight at the camera (br.flat_light's sum for that normal)."""
    bpy.context.view_layer.update()
    total = 0.0
    for ob in scene.objects:
        if ob.type != "LIGHT" or ob.hide_render or ob.data.type != "SUN":
            continue
        travel = ob.matrix_world.to_3x3() @ Vector((0.0, 0.0, -1.0))
        total += TOON_ALBEDO * ob.data.energy * ob.data.diffuse_factor / math.pi * max(0.0, -travel.dot(FACING_CAMERA))
    return total


def id_materials() -> dict:
    mats = {}
    for key, mat in SPEC["materials"].items():
        made, _nt, emit = emission_override(f"BUBBLE_ID_{key}")
        emit.inputs["Color"].default_value = (*(srgb_to_linear(c) for c in mat["id"]), 1.0)
        emit.inputs["Strength"].default_value = 1.0
        mats[key] = made
    return mats


def pieces() -> list[dict]:
    out = []
    for name, glyph in SPEC["glyphs"].items():
        frame = SPEC["glyph_frame"]
        for i, scale in enumerate(SPEC["grow_scales"]):
            out.append({"name": f"{name}__grow{i}", "frame": frame, "glyph": name, "scale": scale, "loop": None})
        for j, loop in enumerate(glyph.get("loop", [])):
            out.append({"name": f"{name}__loop{j}", "frame": frame, "glyph": name, "scale": 1.0, "loop": loop})
    for key in ("emote", "nine"):
        out.append({"name": f"{key}_bubble" if key == "emote" else "nine_template",
                    "frame": SPEC["bubbles"][key]["frame"], "bubble": key})
    return out


def _empty(name: str, col, parent=None) -> bpy.types.Object:
    ob = bpy.data.objects.new(name, None)
    col.objects.link(ob)
    ob.parent = parent
    return ob


def build_piece(piece: dict, col, mats: dict) -> list:
    """The piece's objects under a root that faces the camera (local x right, y up, z to the viewer)."""
    root = _empty("BUBBLE_ROOT", col)
    root.rotation_euler = (math.pi / 2, 0.0, 0.0)
    made = []
    if "bubble" in piece:
        b = SPEC["bubbles"]
        shape = b[piece["bubble"]]
        root.scale = (SPEC["px_m"],) * 3
        loop = outlines.bubble(shape["body"][0], shape["body"][1], shape["top_row"], shape["frame"][1],
                               shape["radius"], b["tail"])
        made += [(ob, "body") for ob in [shapes.flat("body", [loop], b["extrude"], b["bevel"], root)]]
    else:
        glyph = SPEC["glyphs"][piece["glyph"]]
        root.scale = (SPEC["px_m"] * piece["scale"],) * 3
        turn = _empty("BUBBLE_TURN", col, root)
        degrees, lift, shown = float(glyph.get("turn_deg", 0.0)), 0.0, None
        if piece["loop"] is not None:
            if glyph["loop_kind"] == "turn":
                degrees += float(piece["loop"][0])
                lift = float(piece["loop"][1])
            else:
                shown = set(piece["loop"])
        turn.rotation_euler = (0.0, 0.0, math.radians(degrees))
        turn.location = (0.0, lift, 0.0)
        for index, (kind, material, offset, scale) in enumerate(glyph["parts"]):
            part = _empty(f"BUBBLE_PART_{index}", col, turn)
            part.location = (offset[0], offset[1], 0.0)
            part.scale = (scale,) * 3
            elements = [e for e in outlines.PARTS[kind]()
                        if shown is None or outlines.element_index(e[1]) is None or outlines.element_index(e[1]) in shown]
            for ob, name in shapes.build(elements, SPEC["glyph_extrude"], SPEC["glyph_bevel"], part):
                made.append((ob, name.split("@")[1] if "@" in name else material))
    for ob, key in made:
        ob.data.materials.clear()
        ob.data.materials.append(mats[key])
    return [ob for ob, _ in made]


def clear_piece(col) -> None:
    for ob in list(col.objects):
        data = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if isinstance(data, bpy.types.Curve):
            bpy.data.curves.remove(data)
        elif isinstance(data, bpy.types.Mesh):
            bpy.data.meshes.remove(data)


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True)
    parser.add_argument("--only", nargs="*", default=[])
    args = parser.parse_args(argv)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    reset_scene()
    scene = bpy.context.scene
    first = pieces()[0]
    br.build_render_rig(scene, profile_for(*first["frame"]))
    for name in ("DUSKROOT_KEY", "DUSKROOT_RIM"):
        bpy.data.lights[name].use_shadow = CAST_SHADOWS
    bpy.data.objects["DUSKROOT_KEY"].rotation_euler = tuple(math.radians(a) for a in KEY_ROTATION_DEG)
    bpy.data.objects["DUSKROOT_RIM"].hide_render = True
    mats = id_materials()
    col = ensure_collection(PIECES)
    old = out / "manifest.json"
    kept = json.loads(old.read_text()).get("pieces", {}) if args.only and old.exists() else {}
    manifest = {"supersample": SPEC["supersample"], "front_light": front_light(scene),
                "data_light_span": br.DATA_LIGHT_SPAN, "pieces": kept}
    for piece in pieces():
        stem = piece.get("glyph", piece["name"])
        # a partial build renders the two bubble shapes every time: post.py cuts the sheet from them
        if args.only and stem not in args.only and piece["name"] not in args.only and "bubble" not in piece:
            continue
        profile = profile_for(*piece["frame"])
        br.apply_render_settings(scene, profile)
        br.aim_camera(scene.camera.data, profile)
        build_piece(piece, col, mats)
        br.render_raw(scene, out / f"id_{piece['name']}.png")
        br.render_data(scene, profile, out / f"data_{piece['name']}.png")
        clear_piece(col)
        manifest["pieces"][piece["name"]] = {"frame": piece["frame"]}
        print(f"bubbles: rendered {piece['name']}")
    (out / "manifest.json").write_text(json.dumps(manifest, indent=1))


if __name__ == "__main__":
    main()
