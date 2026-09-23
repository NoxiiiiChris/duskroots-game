"""Build DR_Kit_Modules.blend: the snap-together building kit."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, kit, modules as M, spec
from dr.core import Asset

R = math.radians
W, H, T = spec.MOD_W, spec.WALL_H, spec.WALL_T

s = build.Session("DR_Kit_Modules", "MOD")


def new(name, seed=None):
    return Asset(f"DR_MOD_{name}", seed=seed)


# ------------------------------------------------------------- plaster ------
a = new("WallPlaster_A")
M.wall_plaster(a)
a.collide_box((W, T, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlaster", grid=[W, T, H], tags=("wall", "plaster", "modular"),
       notes="Half-timbered plaster wall. Tiles on the 2 m grid; exterior face is -Y.")

a = new("WallPlaster_Window_A")
op = (0.0, spec.WIN_SILL, spec.WIN_W, spec.WIN_H)
M.wall_plaster(a, opening=op)
M.window_unit(a, origin=(0, 0, spec.WIN_SILL), box_flowers=False)
a.collide_box((W, T, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlaster", variant="Window", grid=[W, T, H],
       tags=("wall", "plaster", "window", "modular"))

a = new("WallPlaster_Door_A")
op = (0.0, 0.0, spec.DOOR_W, spec.DOOR_H)
M.wall_plaster(a, opening=op)
M.door_leaf(a, origin=(0, -T * 0.30, 0.0))
a.collide_box((W, T, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlaster", variant="Door", grid=[W, T, H],
       tags=("wall", "plaster", "door", "modular"))

# --------------------------------------------------------------- plank ------
a = new("WallPlank_A")
M.wall_plank(a)
a.collide_box((W, 0.22, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlank", grid=[W, 0.22, H],
       tags=("wall", "plank", "barn", "modular"),
       notes="Board-and-batten wall for barns, stables and sheds.")

a = new("WallPlank_Window_A")
M.wall_plank(a, opening=(0.0, spec.WIN_SILL, spec.WIN_W, spec.WIN_H))
M.window_unit(a, origin=(0, 0, spec.WIN_SILL), shutter_mat="Wood_Painted_Green")
a.collide_box((W, 0.22, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlank", variant="Window", grid=[W, 0.22, H],
       tags=("wall", "plank", "window", "modular"))

a = new("WallPlank_Door_A")
M.wall_plank(a, opening=(0.0, 0.0, spec.DOOR_W, spec.DOOR_H))
M.door_leaf(a, origin=(0, -0.09, 0.0))
a.collide_box((W, 0.22, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlank", variant="Door", grid=[W, 0.22, H],
       tags=("wall", "plank", "door", "modular"))

a = new("WallPlank_Red_A")
M.wall_plank(a, paint="Wood_Painted_Red", rail_mat="Wood_Dark")
a.collide_box((W, 0.22, H), loc=(0, 0, H / 2))
s.emit(a, family="WallPlank", variant="Red", grid=[W, 0.22, H],
       tags=("wall", "plank", "painted", "modular"),
       notes="Material variant of WallPlank_A; identical footprint and snapping.")

# --------------------------------------------------------------- stone ------
a = new("WallStone_A")
M.wall_stone(a)
a.collide_box((W, T, H), loc=(0, 0, H / 2))
s.emit(a, family="WallStone", grid=[W, T, H], tags=("wall", "stone", "modular"))

a = new("WallStone_Window_A")
M.wall_stone(a, opening=(0.0, spec.WIN_SILL, spec.WIN_W, spec.WIN_H))
M.window_unit(a, origin=(0, 0, spec.WIN_SILL), shutters=False)
a.collide_box((W, T, H), loc=(0, 0, H / 2))
s.emit(a, family="WallStone", variant="Window", grid=[W, T, H],
       tags=("wall", "stone", "window", "modular"))

# ---------------------------------------------------------- structure -------
a = new("CornerPost_A")
M.corner_post(a)
a.collide_box((spec.POST * 1.4, spec.POST * 1.4, H), loc=(0, 0, H / 2))
s.emit(a, family="CornerPost", grid=[0.2, 0.2, H], tags=("structure", "modular"),
       notes="Sits on a building corner; hides the seam between two wall runs.")

a = new("BeamPost_A")
M.beam_post(a)
a.collide_box((0.3, 0.3, H), loc=(0, 0, H / 2))
s.emit(a, family="BeamPost", grid=[0.16, 0.16, H], tags=("structure", "modular"))

a = new("BeamCross_A")
M.beam_cross(a)
s.emit(a, family="BeamCross", grid=[W, 0.16, 0.16], tags=("structure", "modular"),
       notes="Horizontal tie beam; pivot at the beam underside centre.")

a = new("Foundation_A")
kit.foundation(a, width=W, depth=T + 0.20, overhang_x=0.0, ends=False)
a.collide_box((W + 0.12, T + 0.32, spec.FOUND_H), loc=(0, 0, spec.FOUND_H / 2))
s.emit(a, family="Foundation", grid=[W, T + 0.2, spec.FOUND_H],
       tags=("structure", "stone", "modular"))

a = new("FoundationCorner_A")
kit.foundation(a, width=T + 0.20, depth=T + 0.20)
a.collide_box((T + 0.32, T + 0.32, spec.FOUND_H), loc=(0, 0, spec.FOUND_H / 2))
s.emit(a, family="Foundation", variant="Corner", grid=[T + 0.2, T + 0.2, spec.FOUND_H],
       tags=("structure", "stone", "modular"))

# ------------------------------------------------------------- openings -----
a = new("DoorLeaf_A")
M.door_leaf(a)
a.collide_box((spec.DOOR_W, 0.12, spec.DOOR_H), loc=(0, 0, spec.DOOR_H / 2))
s.emit(a, family="DoorLeaf", grid=[spec.DOOR_W, 0.08, spec.DOOR_H],
       tags=("door", "modular"), notes="Standalone leaf; pivot on the hinge-side ground line is at -DOOR_W/2.")

a = new("DoorBarn_A")
M.door_barn(a)
a.collide_box((2.6, 0.14, 3.0), loc=(0, 0, 1.5))
s.emit(a, family="DoorBarn", grid=[2.6, 0.1, 3.0], tags=("door", "barn", "modular"))

a = new("Window_A")
M.window_unit(a)
s.emit(a, family="Window", grid=[spec.WIN_W, 0.12, spec.WIN_H],
       pivot=spec.PIVOT_MOUNT_SILL, tags=("window", "modular"),
       notes="Pivot on the sill centre.")

a = new("Window_Flower_A")
M.window_unit(a, box_flowers=True, shutter_mat="Wood_Painted_Red")
s.emit(a, family="Window", variant="Flower", grid=[spec.WIN_W, 0.3, spec.WIN_H],
       pivot=spec.PIVOT_MOUNT_SILL, tags=("window", "decoration", "modular"),
       notes="Pivot on the sill centre; the flower box hangs below it.")

# --------------------------------------------------------------- roofing ----
for variant, cover, mat in (("Shingle", "shingle", "Roof_Shingle"),
                            ("Thatch", "thatch", "Thatch"),
                            ("Tile", "tile", "Roof_Terracotta")):
    a = new(f"Roof{variant}_A")
    M.roof_slope(a, run=2.4, cover=cover)
    s.emit(a, family="RoofSlope", variant=variant, grid=[W, 2.4, 0],
           pivot=spec.PIVOT_MOUNT_EAVE, tags=("roof", cover, "modular"),
           notes="Pivot on the eave line; slope climbs +Y and +Z at 40 deg.")

a = new("RoofRidge_A")
M.roof_ridge(a)
s.emit(a, family="RoofRidge", grid=[W, 0.36, 0.16],
       pivot=spec.PIVOT_MOUNT_RIDGE, tags=("roof", "modular"))

a = new("Gable_A")
M.gable(a, width=4.0)
s.emit(a, family="Gable", grid=[4.0, 0.16, 1.68], tags=("roof", "gable", "modular"),
       notes="Pivot on the wall-plate centre; peak height = width/2 * tan(40 deg).")

a = new("Gable_Boards_A")
M.gable(a, width=4.0, boards=True, vent=True)
s.emit(a, family="Gable", variant="Boards", grid=[4.0, 0.16, 1.68],
       tags=("roof", "gable", "barn", "modular"))

a = new("Chimney_A")
M.chimney(a)
a.collide_box((0.6, 0.6, 1.5), loc=(0, 0, 0.75))
s.emit(a, family="Chimney", grid=[0.6, 0.6, 1.95], tags=("roof", "stone", "modular"))

# ------------------------------------------------------------ platforms -----
a = new("Deck_A")
M.deck(a, depth=1.6)
a.collide_box((W, 1.6, 0.30), loc=(0, 0, 0.15))
s.emit(a, family="Deck", grid=[W, 1.6, 0.30], tags=("platform", "modular"))

a = new("Stair_A")
M.stair(a, steps=4)
a.collide_box((1.1, 1.2, 0.68), loc=(0, -0.45, 0.34))
s.emit(a, family="Stair", grid=[1.1, 1.2, 0.68], xy_tol=0.7,
       tags=("platform", "modular"),
       notes="Top tread is at Z = 0.68; matches Deck_A plus one riser.")

a = new("Awning_A")
M.awning(a)
a.collide_box((0.12, 0.12, 2.0), loc=(-W / 2 + 0.05, -1.0, 1.0))
a.collide_box((0.12, 0.12, 2.0), loc=(W / 2 - 0.05, -1.0, 1.0))
s.emit(a, family="Awning", grid=[W, 1.1, 2.3], xy_tol=0.7,
       tags=("roof", "modular"),
       notes="Mounts on a wall plane at X=0; the lean-to projects toward -Y.")

a = new("Balcony_A")
M.balcony(a)
s.emit(a, family="Balcony", grid=[W, 0.85, 0.9], pivot=spec.PIVOT_MOUNT_FLOOR,
       tags=("platform", "modular"),
       notes="Pivot on the balcony floor line; mount at storey height.")

s.save()
print(f"MODULES_OK {len(s.roots)}")
