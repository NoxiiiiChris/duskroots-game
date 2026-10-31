"""The Firnhauer's and the calf's master build (runs inside Blender): the shared creature_master.build, then the
weights smoothed along the mesh (weight_smooth.py, where rig_setup asks for it), the tusks bound to the skull
(tusk_weights.py), the crystals numbered for the light from inside (cplus "inner_glow"), then saved with the
generated base texture packed in.

    Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save
        [--save-copy=<path>] [--style=<json pose_style for every clip>]
"""
from __future__ import annotations

import importlib
import json
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig  # noqa: E402
import creature_master  # noqa: E402
import creature_material  # noqa: E402
import master_common  # noqa: E402

importlib.reload(creature_master)  # live MCP sessions: also reloads the shared creature modules
CENTRE_EPS = 1e-3   # GLB units the source's ground centre may differ from the one the weight boxes were written for


def main(char_dir: Path) -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    style = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--style=")), None)
    copy = next((Path(a.split("=", 1)[1]) for a in argv if a.startswith("--save-copy=")), None)
    result = creature_master.build(char_dir, pose_style=style)
    char = json.loads((char_dir / "character.json").read_text())
    setup = char.get("rig_setup")
    if setup:
        built = result["body"]["ground_centre_source"]
        if max(abs(a - b) for a, b in zip(built, setup["source_ground_centre"])) > CENTRE_EPS:
            raise ValueError(f"the source's ground centre is {built}, the weight boxes were written for "
                             f"{setup['source_ground_centre']}: run characters/firnhauer/rig_scheme.py again")
        sys.path.insert(0, str(HERE))
        tusk_weights = importlib.reload(importlib.import_module("tusk_weights"))
        weight_smooth = importlib.reload(importlib.import_module("weight_smooth"))
        body = bpy.data.objects[f"{char['prefix']}_GEO_body"]
        result.update(weight_smooth.smooth(char, body))
        result["tusks"] = tusk_weights.apply(char, body, bpy.data.objects[char["rig"]])
        inner = char["cplus"].get("inner_glow")
        if inner:   # lit from inside (user 2026-10-31): which crystal each vertex belongs to, for the "_glowid" pass
            px = master_common.image_pixels(tusk_weights._base_image(body))
            ids = creature_material.inner_glow_ids(body, px, inner["blue_over_red"])
            attr = body.data.attributes.new(blender_render_rig.GLOW_ID_ATTR, "FLOAT", "POINT")
            attr.data.foreach_set("value", ids.astype(np.float32))
            result["glow_crystals"] = int(ids.max())
    if copy is not None:
        master_common.save_blend_copy(copy, [img for img in bpy.data.images if img.filepath])
        result["saved_copy"] = str(copy)
    if "--save" in argv:
        # the generated base texture is not versioned: packed into the master, a fresh checkout renders it as it is
        bpy.ops.file.pack_all()
        path = creature_master.REPO / char["blend"]
        bpy.ops.wm.save_as_mainfile(filepath=str(path), relative_remap=True, compress=True)
        result["saved"] = str(path)
    print("CREATURE_BUILD", json.dumps(result))
