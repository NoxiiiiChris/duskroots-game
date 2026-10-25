"""Firnhauer calf master scene (runs inside Blender); the shared builder is tools/blender_pixel/creature_master.py,
wrapped by characters/firnhauer/firn_master.py (the tusks bound to the skull, the base texture packed in).

    Blender --background --factory-startup --python tools/blender_pixel/characters/firnhauer_calf/build_master.py -- --save
"""
import importlib
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "firnhauer"))
import firn_master  # noqa: E402

importlib.reload(firn_master)

if __name__ == "__main__":
    firn_master.main(HERE)
