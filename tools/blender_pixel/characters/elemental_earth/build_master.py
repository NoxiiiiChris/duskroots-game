"""Earth elemental master scene (runs inside Blender); the shared builder is tools/blender_pixel/creature_master.py.
Its source GLB is self-modelled: characters/elemental_earth/source_model.py.

    Blender --background --factory-startup --python tools/blender_pixel/characters/elemental_earth/build_master.py -- --save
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
