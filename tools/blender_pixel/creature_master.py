"""Shared master-scene builder for Blender-pipeline creatures from a rigged Meshy GLB (runs inside Blender).

Used by the fragment mobs (Glutkaefer, Eisschnepfe, Kiesel-Molch); the toon material and glow mask live in
creature_material.py, the rig and weights in creature_rig.py, the helpers every master builder shares in
master_common.py. The Fadenfuchs and Moosling builders keep their own body import, texture masks and weights
(approved assets) but use those modules. Everything creature-specific comes from
characters/<id>/character.json and the creature's actions.py:

- "source_model": the GLB (sha256 checked) without its UniRig armature and stray objects (drop_objects,
  checked), scaled from the real size (real_scale = metres per GLB unit) to master metres at the game's
  texel density (game_pixel_size) and centred on its ground contact ("centre": "body" = on its plan
  bounding box instead, for long creatures). The UniRig joints stay available as a guide for our own rig.
- "light": flat toon light steps on the baked base colour; pixelpost snaps the render to the palette.
- "glow" (optional): texel rules (colour limits, optionally limited to body parts by UniRig weight) whose
  texels render in the exact glow band colour, the game's glow source (dr_creature_crack_glow).
- "rig_setup" (optional until the rig gate): our own named bones from UniRig joints and "guide_points"
  (extra joints in GLB world units, for parts the UniRig guide lacks), leg IK with poles, weights mapped
  from the UniRig groups (weight_map), see build_rig / bind.

    Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save
"""
from __future__ import annotations

import hashlib
import importlib
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig  # noqa: E402
import clip_motion  # noqa: E402
import creature_actions  # noqa: E402
import creature_fx  # noqa: E402
import creature_gait  # noqa: E402
import creature_limbs  # noqa: E402
import creature_material  # noqa: E402
import creature_reach  # noqa: E402
import creature_rig  # noqa: E402
import fx_materials  # noqa: E402
import fx_meshes  # noqa: E402
import master_common  # noqa: E402

# live MCP sessions keep modules cached between runs (dependencies first: the later ones import from them)
for _module in (blender_render_rig, master_common, creature_material, creature_rig, creature_gait, creature_reach,
                clip_motion, creature_actions, creature_limbs, fx_meshes, fx_materials, creature_fx):
    importlib.reload(_module)
from creature_material import build_material, glow_mask  # noqa: E402
from creature_rig import bind, build_rig  # noqa: E402
from master_common import (TIMELINE_FPS, base_texture, drop_glb_images, master_m_per_game_m,  # noqa: E402
                           move_to_collection, new_scene, save_blend_copy, save_png)


# ---------------------------------------------------------------- import
def master_scale(char: dict, profile: dict) -> float:
    """Master metres per GLB unit: real size x (profile metres per px / game pixel size), so a game sprite
    at game_pixel_size shows the creature at its real size."""
    return char["source_model"]["real_scale"] * master_m_per_game_m(char, profile)


def import_body(char: dict, col, profile: dict) -> tuple[bpy.types.Object, bpy.types.Image, dict, dict]:
    """Returns (body, base colour image, UniRig joints in master metres, info)."""
    src = char["source_model"]
    prefix = char["prefix"]
    path = REPO / src["file"]
    if hashlib.sha256(path.read_bytes()).hexdigest() != src["sha256"]:
        raise ValueError(f"source model changed: {src['file']}")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    body = next(o for o in new if o.name == src["object"])
    dropped = sorted(o.name for o in new if o is not body)
    if dropped != sorted(src["drop_objects"]):
        raise ValueError(f"unexpected GLB objects {dropped}, expected {sorted(src['drop_objects'])}")
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    joints_src = {}
    if arm is not None:
        for b in arm.data.bones:
            joints_src[b.name + ".head"] = arm.matrix_world @ b.head_local
            joints_src[b.name + ".tail"] = arm.matrix_world @ b.tail_local
    mw = body.matrix_world.copy()
    body.parent = None
    for o in new:
        if o is not body:
            bpy.data.objects.remove(o)
    for m in list(body.modifiers):
        body.modifiers.remove(m)
    mesh = body.data
    body.name = f"{prefix}_GEO_body"
    mesh.name = f"{prefix}_body_mesh"
    move_to_collection(body, col)
    mesh.transform(mw)
    body.matrix_world = Matrix.Identity(4)
    tex = next(n.image for m in mesh.materials if m and m.node_tree for n in m.node_tree.nodes
               if n.type == "TEX_IMAGE" and any(l.to_socket.name == "Base Color" for o in n.outputs for l in o.links))
    tex.name = f"{prefix}_source_base"
    mesh.materials.clear()
    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)

    s = master_scale(char, profile)
    co = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    z0 = co[:, 2].min()
    # the pivot: the centre of the ground contact (feet), of the whole body for long creatures whose feet
    # sit far off their middle (source_model "centre": "body"), or the mean of UniRig joints
    # ({"joints": [...]}, e.g. a bird whose tail tip touches the ground behind it)
    centre = src.get("centre")
    if isinstance(centre, dict):
        pts = [joints_src[j] for j in centre["joints"]]
        cx, cy = sum(p.x for p in pts) / len(pts), sum(p.y for p in pts) / len(pts)
    else:
        base = co if centre == "body" else co[co[:, 2] <= z0 + src["ground_band"] * (co[:, 2].max() - z0)]
        cx, cy = (base[:, 0].max() + base[:, 0].min()) / 2, (base[:, 1].max() + base[:, 1].min()) / 2
    off = Vector((cx, cy, z0))
    to_master = Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-off)
    mesh.transform(to_master)
    # rig_setup "guide_points": extra named rig joints in GLB world units, for parts the UniRig guide lacks
    # (added after the pivot, so "centre" cannot use them)
    guide = char.get("rig_setup", {}).get("guide_points", {})
    clash = sorted(set(guide) & set(joints_src))
    if clash:
        raise ValueError(f"guide_points shadow UniRig joints: {clash}")
    joints_src.update({k: Vector(v) for k, v in guide.items()})
    joints = {k: to_master @ v for k, v in joints_src.items()}
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    dims = [round(d, 4) for d in body.dimensions]
    real = [round(d * src["real_scale"] / s, 3) for d in body.dimensions]
    info = {"master_scale": round(s, 5), "dimensions_master_m": dims, "dimensions_real_m": real,
            "faces": len(mesh.polygons), "dropped": dropped,
            "ground_centre_source": [round(v, 4) for v in off]}
    return body, tex, joints, info


# ---------------------------------------------------------------- main
def build(char_dir: Path, save: bool = False, pose_style: dict | None = None, save_copy: Path | None = None) -> dict:
    char = json.loads((char_dir / "character.json").read_text())
    scene, geo_col, rig_col, root = new_scene(char)
    profile = blender_render_rig.load_profile(char["profile"])
    body, source_tex, joints, info = import_body(char, geo_col, profile)
    body.parent = root
    blender_render_rig.build_render_rig(scene, profile, target=root)
    scene.render.fps = TIMELINE_FPS

    tex_dir = (REPO / char["blend"]).parent / "textures"
    px = base_texture(char, source_tex)
    base = save_png(px, tex_dir / f"{char['character']}_base.png", non_color=False)
    glow_img = None
    if char.get("glow"):
        mask, info["glow_texels"] = glow_mask(char, body, px)
        gpx = np.zeros(px.shape, dtype=np.float32)
        gpx[..., 0] = mask
        gpx[..., 3] = 1.0
        glow_img = save_png(gpx, tex_dir / f"{char['character']}_glow.png", non_color=True)
    body.data.materials.append(build_material(char, base, glow_img))
    drop_glb_images(source_tex)

    if "rig_setup" in char:
        rig = build_rig(char, joints, rig_col, root)
        info["weights"] = bind(char, body, rig)
        info["bones"] = [b.name for b in rig.data.bones]
        sys.path.insert(0, str(char_dir))
        actions = importlib.import_module("actions")
        importlib.reload(actions)
        # planned locomotion (gaits.py): the plan's rig points must be the built rig's, and every leg must
        # reach its foot in every planned pose
        if "plan" in char["rig_setup"]:
            faults = creature_rig.plan_faults(rig, char["rig_setup"])
            if faults:
                raise ValueError("rig_setup.plan does not match the built rig:\n" + "\n".join(faults))
        info["actions"] = actions.build_all(rig, pose_style)
        if hasattr(actions, "planned_frames"):
            misses = creature_rig.ik_misses(rig, char["rig_setup"]["legs"], actions.planned_frames(),
                                            creature_rig.REACH_EPS)
            if misses:
                raise ValueError("planned poses out of a leg's reach:\n" + "\n".join(misses[:20]))
            flips = creature_rig.pole_faults(rig, char["rig_setup"]["legs"], actions.planned_frames(),
                                             creature_rig.POLE_CLEAR)
            if flips:
                raise ValueError("planned poses whose knee may flip sideways:\n" + "\n".join(flips[:20]))
    else:
        info["joints"] = {k: [round(c, 4) for c in v] for k, v in sorted(joints.items())}

    result = {"objects": sorted(o.name for o in bpy.data.objects), "body": info}
    if save_copy is not None:  # a variant (e.g. a pose-style comparison) with its textures packed in
        save_blend_copy(Path(save_copy), [img for img in bpy.data.images if img.filepath])
        result["saved_copy"] = str(save_copy)
    if save:
        path = REPO / char["blend"]
        path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(path), relative_remap=True, compress=True)
        result["saved"] = str(path)
    return result


def main(char_dir: Path) -> None:
    """--save (the master), --save-copy=<path> (a variant blend), --style=<json pose_style for every clip>."""
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    style = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--style=")), None)
    copy = next((Path(a.split("=", 1)[1]) for a in argv if a.startswith("--save-copy=")), None)
    print("CREATURE_BUILD", json.dumps(build(char_dir, save="--save" in argv, pose_style=style, save_copy=copy)))
