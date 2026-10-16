"""Flame elemental master scene (runs inside Blender); the elementals' builder is
tools/blender_pixel/elementals/master.py (the shared creature master, then the hands as layers).
Its source GLB is self-modelled: characters/elemental_flame/source_model.py.

    Blender --background --factory-startup --python tools/blender_pixel/characters/elemental_flame/build_master.py -- --save
"""
import importlib
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_master  # noqa: E402
from elementals import master  # noqa: E402

importlib.reload(creature_master)  # live MCP sessions: also reloads the shared creature modules
importlib.reload(master)

if __name__ == "__main__":
    master.main(HERE)
