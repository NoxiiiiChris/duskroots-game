"""Where the Firnhauer's effects start, per key pose of its effect clips (runs inside Blender on the master, no
render): the trunk's root, its tip and the way the tip points, the tusks' lowest and foremost points, the forefeet and the top
of the crest, in the direction root's space (master metres, the figure facing south, -Y; +Z up), posed exactly
as blender_render_rig.render_character renders them (the root at rest, each clip shown from the rest pose).

    Blender --background <master.blend> --python tools/blender_pixel/characters/firnhauer/fx_anchors.py --
        --character firnhauer [--write]

Prints FX_ANCHORS <json>: {clip: {point: [[x, y, z] per key pose]}} for the clips fx_clips.ANCHORED names
for this character; --write stores it as character.json "fx_anchors" (fx_clips.py reads it, so the effects
follow the clips as built: run again after a clip changes).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(HERE))
import blender_render_rig as br  # noqa: E402
import creature_rig  # noqa: E402
import fx_clips  # noqa: E402
import tusk_weights  # noqa: E402

FULL_WEIGHT = 0.999     # a tusk vertex hangs on the tusks' bone alone (tusk_weights.py)
CREST_HALF_WIDTH = 0.6  # m master either side of the middle line where the crest's top is looked for


def _tusk_vertices(char: dict, body) -> np.ndarray:
    """Indices of the tusks' vertices: inside rig_setup.tusks "box" at rest and bound to its bone alone."""
    tusks = char["rig_setup"].get("tusks")
    if not tusks:
        return np.array([], dtype=int)
    group = body.vertex_groups[tusks["bone"]].index
    lo, hi = np.array(tusks["box"][:3]), np.array(tusks["box"][3:])
    out = []
    for v in body.data.vertices:
        co = np.array(v.co)
        if np.all(co >= lo) and np.all(co <= hi) and any(g.group == group and g.weight >= FULL_WEIGHT
                                                         for g in v.groups):
            out.append(v.index)
    return np.array(out, dtype=int)


def measure(character: str) -> dict:
    char = br.load_character(character)
    profile = br.load_profile(char["profile"])
    scene = bpy.context.scene
    root = bpy.data.objects[char["direction_root"]]
    rig = bpy.data.objects[char["rig"]]
    body = bpy.data.objects[f"{char['prefix']}_GEO_body"]
    br.set_direction(root, profile, "S")
    bpy.context.view_layer.update()
    to_root = np.array(root.matrix_world.inverted() @ body.matrix_world)
    rig_to_root = root.matrix_world.inverted() @ rig.matrix_world
    tusks = _tusk_vertices(char, body)
    pivot_x = char["rig_setup"]["plan"]["pivot"][0]
    # each tusk shell's side from the middle of its rest position (.L = +X), followed through every pose: a side
    # told from the posed position loses a tusk that swings across the middle and shifts the poses, one told per
    # vertex splits a tusk whose tip curves across it (first measures, 2026-10-29)
    shell = tusk_weights._shells(body.data)[tusks] if len(tusks) else np.array([], dtype=int)
    rest_x = np.array([body.data.vertices[int(i)].co.x for i in tusks]) if len(tusks) else np.array([])
    middle = {sh: rest_x[shell == sh].mean() for sh in np.unique(shell)}
    left = np.array([middle[sh] > pivot_x for sh in shell], dtype=bool)
    sides = {"l": tusks[left], "r": tusks[~left]}
    limbs = {limb["name"]: limb for limb in char["rig_setup"]["plan"]["limbs"]}
    fore_y = max(limbs[n]["root"][1] for n in limbs if n.startswith("F"))
    hind_y = min(limbs[n]["root"][1] for n in limbs if n.startswith("H"))
    out = {}
    for clip in fx_clips.ANCHORED[character]:
        spec = char["animations"][clip]
        creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
        br.set_direction(root, profile, "S")
        points: dict[str, list] = {}
        for frame in spec["sample_frames"]:
            scene.frame_set(frame)
            tip = rig_to_root @ rig.pose.bones["SCOOP"].tail
            base = rig_to_root @ rig.pose.bones["SCOOP"].head
            mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            co = np.array([v.co[:] for v in mesh.vertices])
            body.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
            co = co @ to_root[:3, :3].T + to_root[:3, 3]
            found = {"trunk_tip": list(tip), "trunk_dir": list((tip - base).normalized()),
                     "trunk_root": list(rig_to_root @ rig.pose.bones["TRUNK.1"].head)}
            for name, own in sides.items():
                if len(own):
                    found[f"tusk_low_{name}"] = list(co[own[np.argmin(co[own, 2])]])
                    found[f"tusk_front_{name}"] = list(co[own[np.argmin(co[own, 1])]])
                bone = rig.pose.bones.get(f"IK_LEG_F.{name.upper()}")
                if bone is not None:
                    found[f"foot_f{name}"] = list(rig_to_root @ bone.head)
            back = co[(np.abs(co[:, 0] - pivot_x) < CREST_HALF_WIDTH) & (co[:, 1] >= fore_y) & (co[:, 1] <= hind_y)]
            found["crest_top"] = list(back[np.argmax(back[:, 2])])
            for name, value in found.items():
                points.setdefault(name, []).append([round(float(c), 4) for c in value])
        out[clip] = points
    br.set_direction(root, profile, "S")
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    ap.add_argument("--write", action="store_true")
    args = ap.parse_args(argv)
    anchors = measure(args.character)
    if args.write:
        path = TOOLS / "characters" / args.character / "character.json"
        char = json.loads(path.read_text())
        char["fx_anchors"] = anchors
        path.write_text(json.dumps(char, indent=2, ensure_ascii=False) + "\n")
    print("FX_ANCHORS", json.dumps(anchors))
