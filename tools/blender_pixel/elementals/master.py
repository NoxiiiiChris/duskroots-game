"""An elemental's master scene (runs inside Blender): the shared creature master, then its free hands
cut out of the body mesh as objects of their own.

    Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save

User 2026-10-09: the hands move free of the body in every direction, also seeking the player. So each
hand is a render layer of its own (character.json "layers", blender_render_rig.render_character): the
body, whirl and chips are rendered without the hands and each hand alone with everything else held
out, so an authored clip composites exactly and the game can take a hand over as an actor of its own.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bmesh
import bpy

TOOLS = Path(__file__).resolve().parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import creature_master  # noqa: E402
from elementals import layout  # noqa: E402

def layer_bones(side: str) -> set[str]:
    """The rig bones of the hand on `side`: its palm and its fingers."""
    return {layout.rig_name(name + side) for name in ("hand", *layout.FINGERS)}


def layer_object(char: dict, layer: str) -> str:
    return f"{char['prefix']}_GEO_{layer}"


def _keep(obj, wanted) -> int:
    """Removes every face of `obj` whose vertices do not all follow a bone `wanted` accepts."""
    names = {group.index: group.name for group in obj.vertex_groups}
    follows = [max(vertex.groups, key=lambda g: g.weight).group for vertex in obj.data.vertices]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    drop = [face for face in bm.faces if not all(wanted(names[follows[v.index]]) for v in face.verts)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    left = len(bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return left


def split_hands(char: dict) -> dict:
    """Cuts each hand out of the body mesh into `<prefix>_GEO_hand_l/_r` (same material, same rig)."""
    body = bpy.data.objects[f"{char['prefix']}_GEO_body"]
    hands = {layer: layer_bones(side) for layer, side in layout.HAND_LAYERS.items()}
    faces = {}
    for layer, bones in hands.items():
        hand = body.copy()
        hand.data = body.data.copy()
        hand.name = hand.data.name = layer_object(char, layer)
        for collection in body.users_collection:
            collection.objects.link(hand)
        faces[layer] = _keep(hand, lambda bone, bones=bones: bone in bones)
        if not faces[layer]:
            raise ValueError(f"{hand.name}: no faces follow {sorted(bones)}")
    every = set().union(*hands.values())
    faces["body"] = _keep(body, lambda bone: bone not in every)
    return faces


def main(char_dir: Path) -> None:
    """As creature_master.main, with the hands split off before the master is saved."""
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    char = json.loads((char_dir / "character.json").read_text())
    result = creature_master.build(char_dir, save=False)
    result["layers"] = split_hands(char)
    if "--save" in argv:
        path = REPO / char["blend"]
        path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(path), relative_remap=True, compress=True)
        result["saved"] = str(path)
    print("CREATURE_BUILD", json.dumps(result))
