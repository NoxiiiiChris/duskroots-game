"""The game's terrain texture sets as the FX ground uses them (plain Python, shared by fx_materials.py inside
Blender and the pixel post): <set>_top.png on faces that faced up at rest, <set>_side.png on the others."""
from __future__ import annotations

from pathlib import Path

GROUND_PACK = Path(__file__).resolve().parents[2] / "game" / "assets" / "runtime" / "world" / "pack" / "terrain"
SIDE_FALLBACK = {"beach": "desert"}  # sets without a side texture (TerrainPresenter._side_set)


def textures(ground_set: str) -> tuple[Path, Path]:
    """(top, side) texture of a terrain set."""
    return (GROUND_PACK / f"{ground_set}_top.png",
            GROUND_PACK / f"{SIDE_FALLBACK.get(ground_set, ground_set)}_side.png")
