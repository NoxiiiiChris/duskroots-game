"""The review views shared by preview_render.py (Blender) and preview_sheet.py (the sheet)."""

from __future__ import annotations

GAME_ELEVATION_DEG = 30.0
# Name -> (azimuth in degrees around Z from -Y = the model's front after glTF import, elevation, textured)
VIEWS: dict[str, tuple[float, float, bool]] = {
    "front": (0.0, 0.0, True),
    "right": (90.0, 0.0, True),
    "back": (180.0, 0.0, True),
    "left": (270.0, 0.0, True),
    "game": (45.0, GAME_ELEVATION_DEG, True),
    "game_clay": (45.0, GAME_ELEVATION_DEG, False),
}
VIEW_NAMES = tuple(VIEWS)
