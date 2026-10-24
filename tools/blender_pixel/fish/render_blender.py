"""Blender side of the fish review (runs inside Blender): every morph of one kind as a mesh in its flat
colours, rendered at rest in the eight directions with the pipeline's camera and light rig, each frame as
the toon render and the data pass the C+ post reads (blender_render_rig.render_raw / render_data).

    Blender --background --factory-startup --python tools/blender_pixel/fish/render_blender.py -- \
        --kind trout --out build/fish/raw [--morph slag] [--clips]

Writes <out>/<kind>/<morph>/{toon,data}/<dir>_000.png and manifest.json (the rest pose); with --clips every
clip of swim.py too, posed by bending the mesh's vertices (one key pose per frame, no armature), into
<out>/<kind>/<morph>/clips/<clip>/.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Callable

import bpy

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(HERE))
import blender_render_rig as br  # noqa: E402
import master_common as mc  # noqa: E402
from creature_material import build_material  # noqa: E402

import anatomy  # noqa: E402
import character  # noqa: E402
import duskroot  # noqa: E402
import morphs  # noqa: E402
import swim  # noqa: E402
from looks import Morph  # noqa: E402

TONE_ATTRIBUTE = "tone"
REVIEW_ROOT = TOOLS.parents[1] / "build" / "fish"   # the only place the review renders go


def _linear(rgb: tuple) -> tuple:
    return tuple(mc.srgb_to_linear(c) for c in rgb) + (1.0,)


def _tone_socket(nt: bpy.types.NodeTree) -> bpy.types.NodeSocket:
    node = nt.nodes.new("ShaderNodeAttribute")
    node.attribute_type = "GEOMETRY"
    node.attribute_name = TONE_ATTRIBUTE
    return node.outputs["Color"]


def _glow_material(char: dict) -> bpy.types.Material:
    """The glowing faces: the exact energy band colour, unlit (the game's glow source)."""
    mat, nt, emit = mc.emission_override(f"{char['prefix']}_MAT_glow")
    emit.inputs["Color"].default_value = mc.band_rgba(char["bands"], char["style"]["energy_band"])
    return mat


def build_fish(kind: duskroot.Kind, morph: Morph, char: dict, geo_col: bpy.types.Collection, root: bpy.types.Object,
               model: anatomy.Model) -> bpy.types.Object:
    profile = br.load_profile(char["profile"])
    scale = mc.master_m_per_game_m(char, profile)
    body = anatomy.Body(kind.anatomy)
    tones = [morph.tone(face, body.top_f, body.bottom_f) for face in model.faces]
    missing = sorted({f.part for f, t in zip(model.faces, tones) if t is None or t not in morph.colours})
    if missing:
        raise ValueError(f"{kind.name}/{morph.name}: parts without a tone: {missing}")
    mesh = bpy.data.meshes.new(f"{char['prefix']}_mesh")
    mesh.from_pydata([tuple(c * scale for c in v) for v in model.verts], [], [f.verts for f in model.faces])
    mesh.update()
    attr = mesh.color_attributes.new(TONE_ATTRIBUTE, "FLOAT_COLOR", "CORNER")
    glow = set(morph.glow)
    for poly, face, tone in zip(mesh.polygons, model.faces, tones):
        colour = _linear(morph.colours[tone])
        for li in poly.loop_indices:
            attr.data[li].color = colour
        poly.material_index = 1 if tone in glow else 0
        # body, fins and barbels shade smooth; eyes and growths (crystals, plates, pebbles) keep their facets
        poly.use_smooth = face.part == "body" or face.part.startswith("barbel") or "fin" in face.at
    obj = bpy.data.objects.new(f"{char['prefix']}_GEO_body", mesh)
    geo_col.objects.link(obj)
    obj.parent = root
    mesh.materials.append(build_material(char, _tone_socket))
    mesh.materials.append(_glow_material(char))
    return obj


def _render(scene: bpy.types.Scene, root: bpy.types.Object, profile: dict, out: Path, count: int,
            before_frame: Callable[[int], None]) -> dict:
    """Every frame in every direction (toon + data pass); before_frame(i) poses frame i."""
    frames, data = {}, {}
    for d in profile["direction_order"]:
        br.set_direction(root, profile, d)
        tok = profile["direction_file_tokens"][d]
        for i in range(count):
            before_frame(i)
            frames.setdefault(d, []).append(str(br.render_raw(scene, out / "toon" / f"{tok}_{i:03d}.png")))
            data.setdefault(d, []).append(str(br.render_data(scene, profile, out / "data" / f"{tok}_{i:03d}.png")))
    return {"frames": frames,
            "data": {"frames": data, "profile": profile["profile"], "light_span": br.DATA_LIGHT_SPAN,
                     "depth_near_m": profile["camera_distance"] - br.DATA_DEPTH_SPAN_M / 2,
                     "depth_span_m": br.DATA_DEPTH_SPAN_M, "flat_light": br.flat_light(scene)}}


def render_morph(kind: duskroot.Kind, morph: Morph, out: Path, with_clips: bool) -> list[Path]:
    """The rest pose (out/manifest.json) and, with_clips, every clip (out/clips/<clip>/manifest.json)."""
    char = character.character(kind.name, morph, kind.anatomy.length_m)
    scene, geo_col, _, root = mc.new_scene(char)
    profile = br.load_profile(char["profile"])
    model = anatomy.build(kind.anatomy)
    obj = build_fish(kind, morph, char, geo_col, root, model)
    br.build_render_rig(scene, profile, target=root)
    scale = mc.master_m_per_game_m(char, profile)
    rest = [c for v in model.verts for c in v]

    def set_verts(flat: list[float]) -> None:
        obj.data.vertices.foreach_set("co", [c * scale for c in flat])
        obj.data.update()

    written = []
    set_verts(rest)
    manifest = {"kind": kind.name, "morph": morph.name, **_render(scene, root, profile, out, 1, lambda i: None)}
    (out / "manifest.json").write_text(json.dumps(manifest, indent=1))
    written.append(out / "manifest.json")
    if not with_clips:
        return written
    for clip in swim.clips(kind.name):
        shapes = [[c for v in swim.posed(model, kind.name, pose) for c in v] for pose, _ in clip.poses]
        folder = out / "clips" / clip.name
        manifest = {"kind": kind.name, "morph": morph.name, "clip": clip.name, "loop": clip.loop,
                    "durations_ms": [ms for _, ms in clip.poses], "pace_bl_s": clip.pace_bl_s,
                    "phases": dict(clip.phases), "turn_deg": clip.turn_deg,
                    **_render(scene, root, profile, folder, len(shapes), lambda i: set_verts(shapes[i]))}
        (folder / "manifest.json").write_text(json.dumps(manifest, indent=1))
        written.append(folder / "manifest.json")
    set_verts(rest)
    return written


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--kind", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--morph", default=None, help="only this morph")
    ap.add_argument("--clips", action="store_true", help="also every clip of swim.py")
    a = ap.parse_args(argv)
    if a.kind not in duskroot.KINDS:
        raise SystemExit(f"unknown kind {a.kind!r}; kinds: {sorted(duskroot.KINDS)}")
    # review only: renders go under build/fish and nowhere else (never into game/)
    out = Path(a.out).resolve()
    if not out.is_relative_to(REVIEW_ROOT):
        raise SystemExit(f"--out must lie under {REVIEW_ROOT}, not {out}")
    kind = duskroot.KINDS[a.kind]
    chosen = [m for m in morphs.MORPHS[a.kind]() if not a.morph or m.name == a.morph]
    if not chosen:
        raise SystemExit(f"{a.kind} has no morph {a.morph!r}")
    for morph in chosen:
        for path in render_morph(kind, morph, out / a.kind / morph.name, a.clips):
            print("FISH_RENDERED", path)


if __name__ == "__main__":
    main()
