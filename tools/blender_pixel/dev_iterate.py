"""Authoring loop for Blender MCP sessions: rebuild master, render static sprites + clay review.

Inside Blender (MCP):  runpy.run_path(".../dev_iterate.py", init_globals={"OUT": "/tmp/x"})
Then outside:          python3 tools/blender_pixel/preview_static.py /tmp/x /tmp/x/turn.png
"""
import importlib
import runpy
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import blender_render_rig as br  # noqa: E402

importlib.reload(br)
import bpy  # noqa: E402

OUT = Path(globals().get("OUT", "/tmp/duskroot_dev"))
CHARACTER = globals().get("CHARACTER", "rifthollow")
info = runpy.run_path(str(TOOLS / "characters" / CHARACTER / "build_master.py"), run_name="dev")["build"](save=False)
br.render_character(CHARACTER, None, OUT)
root = bpy.data.objects[br.load_character(CHARACTER)["direction_root"]]
info["clay"] = br.render_clay_review(root, OUT)
