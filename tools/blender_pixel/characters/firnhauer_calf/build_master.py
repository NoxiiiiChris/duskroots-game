"""Firnhauer calf master scene (runs inside Blender); the shared builder is tools/blender_pixel/creature_master.py.

    Blender --background --factory-startup --python tools/blender_pixel/characters/firnhauer_calf/build_master.py -- --save
"""
import importlib
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_master  # noqa: E402

importlib.reload(creature_master)  # live MCP sessions: also reloads the shared creature modules

if __name__ == "__main__":
    creature_master.main(HERE)
    if "--save" in sys.argv:
        # The generated base texture is not versioned: pack it into the saved master, so a fresh checkout
        # renders the master as it is (Codex review 2026-10-25).
        import bpy
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_mainfile(compress=True)
