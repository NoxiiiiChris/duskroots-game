"""Build DR_Buildings.blend from the module kit."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, buildings as B, kit, modules as M, spec
from dr.core import Asset

R = math.radians
MW, WH, T = spec.MOD_W, spec.WALL_H, spec.WALL_T
DOOR = (0.0, 0.0, spec.DOOR_W, spec.DOOR_H)
WIN = (0.0, spec.WIN_SILL, spec.WIN_W, spec.WIN_H)

s = build.Session("DR_Buildings", "BLD")


def new(name, seed=None):
    return Asset(f"DR_BLD_{name}", seed=seed)


# ============================================================== farmhouse ===
a = new("Farmhouse_A", seed=101)
cx, cy = 3, 2
w, d = cx * MW, cy * MW
B.plinth(a, width=w, depth=d, height=spec.FOUND_H)
z0 = spec.FOUND_H
B.wall_ring(a, cells_x=cx, cells_y=cy, wall_fn=M.wall_plaster, z=z0,
            front=[{"opening": WIN}, {"opening": DOOR}, {"opening": WIN}],
            back=[{"opening": WIN}, None, {"opening": WIN}],
            left=[{"opening": WIN}, None],
            right=[None, {"opening": WIN}])
# Glazing and leaves go in after the shell so openings share one implementation.
for x, yaw, y in ((-MW, 0, -d / 2), (MW, 0, -d / 2),
                  (-MW, R(180), d / 2), (MW, R(180), d / 2)):
    sb = B.sub(M.window_unit, box_flowers=(yaw == 0), shutter_mat="Wood_Painted_Blue")
    a.merge(sb, loc=(x, y + (T / 2 if yaw == 0 else -T / 2), z0 + spec.WIN_SILL),
            rot=(0, 0, yaw))
span_y = d - T * 2
mwy = span_y / cy
for pos, yaw in (((-w / 2 + T / 2, -span_y / 2 + mwy * 0.5), R(-90)),
                 ((w / 2 - T / 2, -span_y / 2 + mwy * 1.5), R(90))):
    sb = B.sub(M.window_unit, shutter_mat="Wood_Painted_Blue")
    a.merge(sb, loc=(pos[0], pos[1], z0 + spec.WIN_SILL), rot=(0, 0, yaw))
sb = B.sub(M.door_leaf)
a.merge(sb, loc=(0, -d / 2 - T * 0.18, z0))
B.corners(a, width=w, depth=d, height=WH, z=z0)
ridge_z, _ = B.gable_roof(a, width=w, depth=d, wall_top=z0 + WH,
                          cover="shingle", gable_mat="Plaster_Cream")
B.hip_dormer(a, origin=(-MW * 0.55, -d / 2 - 0.10, z0 + WH + 0.05))
M.chimney(a, origin=(w / 2 - 0.75, d * 0.16, z0 + WH + 0.55), height=1.35)
B.porch(a, origin=(0, -d / 2, 0.0), width=2.3, depth=1.5, deck_h=z0)
M.balcony(a, origin=(MW * 0.5, d / 2 + 0.02, z0 + WH * 0.62), width=1.5,
          depth=0.75)
a.collide_box((w, d, WH + spec.FOUND_H), loc=(0, 0, (WH + spec.FOUND_H) / 2))
a.collide_box((2.4, 1.6, 0.35), loc=(0, -d / 2 - 0.75, 0.16))
s.emit(a, xy_tol=1.1, family="Farmhouse", lod1=0.42, grid=[w, d, ridge_z],
       tags=("building", "home", "plaster", "shingle"),
       notes="3x2 module shell on the 2 m grid. Front door faces -Y; porch, "
             "dormer, chimney and balcony are separable detail passes.")

# ================================================================== barn ====
a = new("Barn_A", seed=202)
cx, cy = 4, 3
w, d = cx * MW, cy * MW
BH = WH + 1.1
B.plinth(a, width=w, depth=d, height=0.36, mat="Stone_Grey")
z0 = 0.36
B.wall_ring(a, cells_x=cx, cells_y=cy, wall_fn=M.wall_plank, height=BH,
            thickness=0.12, z=z0,
            wall_kw={"paint": "Wood_Painted_Red", "rail_mat": "Wood_Dark"},
            front=[None, {"skip": True}, {"skip": True}, None],
            back=[None, None, {"opening": WIN}, None],
            left=[{"opening": WIN}, None, None],
            right=[None, None, {"opening": WIN}])
# Central 4 m barn opening spanning two cells.
sb = B.sub(M.wall_plank, width=MW * 2, height=BH, thickness=0.12,
           opening=(0.0, 0.0, 3.0, 3.2), paint="Wood_Painted_Red",
           rail_mat="Wood_Dark")
a.merge(sb, loc=(0.0, -d / 2 + 0.06, z0))
sb = B.sub(M.door_barn, width=2.94, height=3.16, paint="Wood_Painted_Red")
a.merge(sb, loc=(0, -d / 2 - 0.03, z0))
B.corners(a, width=w, depth=d, height=BH, z=z0, mat="Wood_Dark")
ridge_z, _ = B.gable_roof(a, width=w, depth=d, wall_top=z0 + BH, cover="shingle",
                          gable_boards=True, gable_mat="Wood_Warm",
                          overhang=0.45)
# Hayloft opening in the front gable, with the hoist beam above it.
a.box((1.5, 0.14, 1.4), "Wood_Dark", loc=(0, -d / 2 - 0.02, z0 + BH + 0.72),
      bevel=0.010)
sb = B.sub(M.door_leaf, width=1.34, height=1.28, tones=("Wood_Painted_Red",) * 3)
a.merge(sb, loc=(0, -d / 2 - 0.11, z0 + BH + 0.08))
B.hoist_beam(a, origin=(0, -d / 2 - 0.05, ridge_z - 0.55), length=1.25)
a.collide_box((w, d, BH + z0), loc=(0, 0, (BH + z0) / 2))
s.emit(a, xy_tol=1.1, family="Barn", lod1=0.40, grid=[w, d, ridge_z],
       tags=("building", "barn", "plank", "painted"),
       notes="4x3 modules, 3.6 m eaves. Central opening spans two cells; the "
             "loft door and hoist beam sit in the -Y gable.")

# ================================================================ stable ====
a = new("Stable_A", seed=303)
cx, cy = 3, 2
w, d = cx * MW, cy * MW
SH = WH - 0.2
B.plinth(a, width=w, depth=d, height=0.28, mat="Stone_Grey")
z0 = 0.28
B.wall_ring(a, cells_x=cx, cells_y=cy, wall_fn=M.wall_plank, height=SH,
            thickness=0.12, z=z0,
            wall_kw={"tones": ("Wood_Warm", "Wood_Light", "Wood_Weathered",
                               "Wood_Warm")},
            front=[{"opening": (0.0, 0.0, 1.2, 2.05)}] * 3,
            back=[None, {"opening": WIN}, None],
            left=[{"opening": WIN}, None], right=[None, {"opening": WIN}])
# Dutch (split) doors: the lower leaf shut, the upper leaf swung open.
for i in range(3):
    x = -w / 2 + MW * (i + 0.5)
    sb = B.sub(M.door_leaf, width=1.14, height=1.0, brace="none",
               hardware=True, tones=("Wood_Warm", "Wood_Light", "Wood_Warm"))
    a.merge(sb, loc=(x, -d / 2 - 0.09, z0))
    if i != 1:
        sb = B.sub(M.door_leaf, width=1.14, height=1.0, brace="none",
                   tones=("Wood_Warm", "Wood_Light", "Wood_Warm"))
        a.merge(sb, loc=(x - 0.60, -d / 2 - 0.62, z0 + 1.02),
                rot=(0, 0, R(72)))
    a.box((1.22, 0.10, 0.09), "Wood_Dark",
          loc=(x, -d / 2 - 0.10, z0 + 1.03), bevel=0.008, detail=True)
B.corners(a, width=w, depth=d, height=SH, z=z0, mat="Wood_Dark")
ridge_z, _ = B.gable_roof(a, width=w, depth=d, wall_top=z0 + SH,
                          cover="thatch", gable_boards=True,
                          gable_mat="Wood_Warm", overhang=0.42)

M.awning(a, origin=(0, -d / 2, z0 + SH - 0.35), width=w * 0.94, depth=1.25,
         height=0.35, posts=True, cover="shingle")
a.collide_box((w, d, SH + z0), loc=(0, 0, (SH + z0) / 2))
s.emit(a, xy_tol=1.1, family="Stable", lod1=0.42, grid=[w, d, ridge_z],
       tags=("building", "stable", "animals", "thatch"),
       notes="Three stall bays with split doors and a shading awning. Animal "
             "sprites remain 2D; this is the shelter shell only.")

# ============================================================== workshop ====
a = new("Workshop_A", seed=404)
cx, cy = 2, 2
w, d = cx * MW, cy * MW
B.plinth(a, width=w, depth=d, height=0.32, mat="Stone_Grey")
z0 = 0.32
# Stone to sill height, plank above: one shell, two module families.
B.wall_ring(a, cells_x=cx, cells_y=cy, wall_fn=M.wall_stone, height=1.05,
            z=z0, wall_kw={"capstone": True, "inner": False},
            front=[{"opening": (0.0, 0.0, 1.0, 1.05)}, None],
            left=[None, None], right=[None, None], back=[None, None])
B.wall_ring(a, cells_x=cx, cells_y=cy, wall_fn=M.wall_plank, height=WH - 1.05,
            thickness=0.12, z=z0 + 1.05,
            front=[{"opening": (0.0, 0.0, 1.0, 1.05)}, {"opening": (0.0, 0.05, 1.1, 0.95)}],
            back=[None, {"opening": (0.0, 0.05, 0.9, 0.95)}],
            left=[{"opening": (0.0, 0.05, 0.9, 0.95)}, None],
            right=[None, None])
sb = B.sub(M.door_leaf, height=spec.DOOR_H)
a.merge(sb, loc=(-MW / 2, -d / 2 - 0.10, z0))
B.corners(a, width=w, depth=d, height=WH, z=z0, mat="Wood_Dark")
ridge_z, _ = B.gable_roof(a, width=w, depth=d, wall_top=z0 + WH, cover="tile",
                          gable_mat="Plaster_Warm", overhang=0.40)
M.chimney(a, origin=(w / 2 - 0.55, -d * 0.20, z0 + WH + 0.30), height=1.7,
          section=0.62)
M.awning(a, origin=(0, -d / 2, z0 + WH - 0.55), width=w * 0.9, depth=1.35,
         height=0.55, posts=True)
a.collide_box((w, d, WH + z0), loc=(0, 0, (WH + z0) / 2))
s.emit(a, xy_tol=1.1, family="Workshop", lod1=0.45, grid=[w, d, ridge_z],
       tags=("building", "workshop", "crafting", "stone", "tile"),
       notes="Stone base course to 1.05 m with plank upper storey; forge "
             "chimney on +X, covered work bay on -Y.")

# =============================================================== storage ====
a = new("Storage_A", seed=505)
cx, cy = 2, 2
w, d = cx * MW, cy * MW
B.plinth(a, width=w, depth=d, height=0.34, mat="Stone_Warm")
z0 = 0.34
B.wall_ring(a, cells_x=cx, cells_y=cy, wall_fn=M.wall_plank, height=2.25,
            thickness=0.12, z=z0,
            wall_kw={"tones": ("Wood_Light", "Wood_Warm", "Wood_Light",
                               "Wood_Weathered")},
            front=[{"opening": (0.0, 0.0, 1.3, 2.05)}, {"opening": WIN}],
            back=[None, None], left=[None, {"opening": WIN}],
            right=[None, None])
sb = B.sub(M.door_barn, width=1.24, height=2.02)
a.merge(sb, loc=(-MW / 2, -d / 2 - 0.09, z0))
sb = B.sub(M.window_unit, shutter_mat="Wood_Painted_Green")
a.merge(sb, loc=(MW / 2, -d / 2 + 0.06, z0 + spec.WIN_SILL))
B.corners(a, width=w, depth=d, height=2.25, z=z0, mat="Wood_Dark")
ridge_z, _ = B.gable_roof(a, width=w, depth=d, wall_top=z0 + 2.25,
                          cover="shingle", gable_boards=True,
                          gable_mat="Wood_Warm", overhang=0.38)
M.deck(a, origin=(-MW / 2, -d / 2 - 0.85, 0.0), width=1.7, depth=1.5,
       height=z0)
M.stair(a, origin=(-MW / 2, -d / 2 - 1.62, 0.0), width=1.0, steps=2,
        rise=z0 / 2, run=0.30)
a.collide_box((w, d, 2.25 + z0), loc=(0, 0, (2.25 + z0) / 2))
a.collide_box((1.7, 1.5, 0.34), loc=(-MW / 2, -d / 2 - 0.85, 0.17))
s.emit(a, xy_tol=1.1, family="Storage", lod1=0.45, grid=[w, d, ridge_z],
       tags=("building", "storage", "seed-house", "plank"),
       notes="Seed and produce store: wide loading door, raised loading deck.")

# =============================================================== windmill ===
a = new("Windmill_A", seed=606)
rad, htow = 1.9, 5.4
for i, (r0, r1, z0_, z1) in enumerate([(rad, rad * 0.88, 0.0, 1.8),
                                       (rad * 0.88, rad * 0.76, 1.8, 3.6),
                                       (rad * 0.76, rad * 0.66, 3.6, htow)]):
    a.lathe([(r0, z0_), (r1, z1)], "Plaster_Warm", segments=12, smooth=False,
            close_bottom=(i == 0))
for i in range(18):
    ang = math.tau * i / 18
    a.box((0.30, 0.16, 1.45), ("Stone_Grey", "Stone_Warm", "Stone_Dark")[i % 3],
          loc=(math.cos(ang) * rad * 0.99, math.sin(ang) * rad * 0.99, 0.74),
          rot=(0, 0, ang + R(90)), bevel=0.016, detail=True)
a.lathe([(rad * 0.72, htow), (rad * 0.70, htow + 0.12)], "Wood_Dark",
        segments=12, smooth=False)
# Faceted ogee cap: a smooth revolve reads as a plastic dome at this size.
a.lathe([(rad * 0.82, htow + 0.10), (rad * 0.76, htow + 0.46),
         (rad * 0.58, htow + 0.78), (rad * 0.32, htow + 1.00),
         (0.06, htow + 1.14)], "Roof_Shingle", segments=12, smooth=False,
        close_top=True)
for k in range(12):
    ang_k = math.tau * k / 12 + R(15)
    a.box((0.36, 0.05, 0.30), ("Wood_Dark", "Roof_Shingle")[k % 2],
          loc=(math.cos(ang_k) * rad * 0.80, math.sin(ang_k) * rad * 0.80,
               htow + 0.26), rot=(0, 0, ang_k + R(90)), bevel=0.006,
          detail=True)
a.cyl(0.05, 0.30, "Metal_Iron", loc=(0, 0, htow + 1.26), segments=8,
      bevel=0.006, detail=True)
a.box((0.30, 0.03, 0.16), "Metal_Iron", loc=(0.14, 0, htow + 1.36),
      bevel=0.005, detail=True)
M.window_unit(a, origin=(0, -rad * 0.94, 2.1), width=0.75, height=0.9,
              shutter_mat="Wood_Painted_Blue", depth=0.18)
M.window_unit(a, origin=(0, -rad * 0.80, 3.9), width=0.65, height=0.75,
              shutters=False, depth=0.18)
sb = B.sub(M.door_leaf, width=0.95, height=2.0)
a.merge(sb, loc=(-rad * 0.90, 0, 0.014), rot=(0, 0, R(-90)))
# Sail assembly on the -Y face.
hub_y = -rad * 0.66
a.cyl(0.20, 0.75, "Wood_Dark", loc=(0, hub_y - 0.28, htow + 0.30),
      rot=(R(90), 0, 0), segments=12, bevel=0.012)
a.cyl(0.30, 0.20, "Metal_Iron", loc=(0, hub_y - 0.62, htow + 0.30),
      rot=(R(90), 0, 0), segments=14, bevel=0.010)
for i in range(4):
    ang = math.tau * i / 4 + R(22)
    L, sw = 3.15, 0.60
    cxp = math.cos(ang) * L / 2
    czp = math.sin(ang) * L / 2
    a.box((0.13, 0.13, L), "Wood_Dark",
          loc=(cxp, hub_y - 0.70, htow + 0.30 + czp), rot=(0, R(90) - ang, 0),
          bevel=0.010)
    for k in range(5):
        f = (k + 0.5) / 5
        a.box((sw, 0.05, L / 5 * 0.86), "Cloth_Linen",
              loc=(math.cos(ang) * L * f, hub_y - 0.80 - i * 0.006,
                   htow + 0.30 + math.sin(ang) * L * f),
              rot=(0, R(90) - ang, 0), bevel=0.008, detail=True)
a.collide_cyl(rad, htow, loc=(0, 0, htow / 2), segments=12)
s.emit(a, xy_tol=1.1, family="Windmill", lod1=0.40, grid=[4.2, 4.2, htow + 1.15],
       tags=("building", "landmark", "windmill"),
       notes="Village landmark. Sails are static geometry; any rotation is a "
             "Godot-side animation on the sail node, not baked here.")

s.save()
print(f"BUILDINGS_OK {len(s.roots)}")
