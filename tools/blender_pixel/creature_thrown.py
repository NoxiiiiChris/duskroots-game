"""A creature's small thrown object as its own figure (runs inside Blender): the lump of thread the Hohlspinne
flings, a rock splinter of the Erzknacker's ground slam. Like the Eisschnepfe's shard (characters/
eisschnepfe_shard, which is cut from the bird's model) it is rendered and exported by the usual tools
(build.py, creature_export.py) on a small profile; this one is modelled from triangles (fx_meshes.py).

A characters/<id>/build_master.py holds the model and its key poses and calls build():

- character.json: "parent" (the creature it belongs to: its look keys light, bands, style, palette and ramps
  must be the parent's, checked here, so the object is lit and coloured like its creature), "fx_bands" (name
  -> one tone of the parent's ramps: the flat colours its materials are lit on; a ramp tone renders on its
  own ramp, ramp_palette.py), and the usual "profile", "blend", "rig", "direction_root", "prefix",
  "animations".
- model: a creature_fx.FxModel in master metres about the frame anchor, flying toward -Y; `materials` are
  fx_bands names by material index, `bones` (name, head, tail, parent or None, geometry part) hang under a
  parentless ROOT bone that build() adds.
- clips: action name -> key poses ({bone: channels}), keyed like every creature's (creature_actions).

    Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy
import numpy as np

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig  # noqa: E402
import creature_actions as ca  # noqa: E402
import creature_fx  # noqa: E402
import fx_materials  # noqa: E402
from creature_rig import roll_bone  # noqa: E402
from master_common import TIMELINE_FPS, assign_weights, new_scene  # noqa: E402

LOOK_KEYS = ("light", "bands", "style", "palette", "ramps")
ROOT_BONE = "ROOT"
ROOT_LENGTH = 0.1       # m: a control bone, never rendered


def build(char_dir: Path, model: creature_fx.FxModel, clips: dict[str, list[dict]]) -> dict:
    char = json.loads((char_dir / "character.json").read_text())
    parent = json.loads((char_dir.parent / char["parent"] / "character.json").read_text())
    stale = [key for key in LOOK_KEYS if char[key] != parent[key]]
    if stale:
        raise ValueError(f"character.json look keys differ from {char['parent']}'s: {stale}")
    tones = {tuple(tone) for ramp in char["ramps"].values() for tone in ramp}
    off = sorted(band for band, colour in char["fx_bands"].items() if tuple(colour) not in tones)
    if off:
        raise ValueError(f"fx_bands {off} are no tones of the ramps: their light would leave the palette's ramps")
    scene, geo_col, rig_col, root = new_scene(char)
    blender_render_rig.build_render_rig(scene, blender_render_rig.load_profile(char["profile"]), target=root)
    scene.render.fps = TIMELINE_FPS
    prefix = char["prefix"]
    mesh = creature_fx.to_mesh(f"{prefix}_GEO", model.geo, [fx_materials.flat_material(char, band)
                                                             for band in model.materials])
    body = bpy.data.objects.new(f"{prefix}_GEO", mesh)
    geo_col.objects.link(body)
    arm = bpy.data.armatures.new(f"{prefix}_rig_data")
    rig = bpy.data.objects.new(char["rig"], arm)
    rig_col.objects.link(rig)
    rig.parent = root
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    # the kit's actions key every bone but the parentless root
    base = arm.edit_bones.new(ROOT_BONE)
    base.head, base.tail = (0.0, 0.0, 0.0), (0.0, ROOT_LENGTH, 0.0)
    base.use_deform = False
    for name, head, tail, parent_bone, _ in model.bones:
        bone = arm.edit_bones.new(name)
        bone.head, bone.tail = head, tail
        bone.parent = arm.edit_bones[parent_bone or ROOT_BONE]
        bone.use_connect = False
        roll_bone(bone)
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    parts = np.array(model.geo.parts)
    owners = {part: name for name, _, _, _, part in model.bones if part is not None}
    orphan = sorted(set(parts.tolist()) - set(owners))
    if orphan:
        raise ValueError(f"geometry parts {orphan} have no bone")
    assign_weights(body, rig, {name: (parts == part).astype(float) for part, name in owners.items()})
    built = ca.build_all(rig, char_dir, {action: ca.keyed(poses) for action, poses in clips.items()})
    path = REPO / char["blend"]
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)
    return {"triangles": model.geo.triangles, "actions": built, "blend": char["blend"]}
