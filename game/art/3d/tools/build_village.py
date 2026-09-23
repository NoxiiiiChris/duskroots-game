"""Build DR_Village.blend: market stalls, the well, boards and village dressing."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, kit, modules as M, spec
from dr.core import Asset

R = math.radians
TAU = math.tau
s = build.Session("DR_Village", "VIL")


def new(name, seed=None):
    return Asset(f"DR_VIL_{name}", seed=seed)


def stall(a, *, width=2.60, depth=1.60, cloth="Cloth_Red",
          accent="Cloth_Cream", post_mat="Wood_Warm", goods="crates"):
    """Market stall: counter, four posts, sagging awning and a valance."""
    ph = 2.30
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.box((0.11, 0.11, ph - 0.03), post_mat,
                  loc=(sx * (width / 2 - 0.06), sy * (depth / 2 - 0.06),
                       0.03 + (ph - 0.03) / 2), bevel=0.010)
            a.box((0.09, 0.09, 0.08), "Stone_Grey",
                  loc=(sx * (width / 2 - 0.06), sy * (depth / 2 - 0.06), 0.04),
                  bevel=0.010, detail=True)
    for sy in (-1, 1):
        a.box((width, 0.09, 0.09), "Wood_Dark",
              loc=(0, sy * (depth / 2 - 0.06), ph - 0.05), bevel=0.008)
    for sx in (-1, 1):
        a.box((0.09, depth, 0.09), "Wood_Dark",
              loc=(sx * (width / 2 - 0.06), 0, ph - 0.05), bevel=0.008)
    # counter
    ch = 0.92
    for i in range(5):
        a.box((width - 0.20, depth / 5 * 0.94, 0.055),
              ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3],
              loc=(0, -depth / 2 + depth * (i + 0.5) / 5, ch), bevel=0.008)
    a.box((width - 0.16, 0.06, 0.11), "Wood_Dark",
          loc=(0, -depth / 2 + 0.05, ch - 0.06), bevel=0.008)
    for sx in (-1, 1):
        a.box((0.09, depth - 0.14, 0.09), "Wood_Dark",
              loc=(sx * (width / 2 - 0.12), 0, ch - 0.06), bevel=0.008)
        a.box((0.09, 0.09, ch - 0.10), "Wood_Dark",
              loc=(sx * (width / 2 - 0.12), -depth / 2 + 0.14, (ch - 0.10) / 2),
              bevel=0.008)
    kit.cloth_drape(a, width=width - 0.22, height=ch - 0.14, folds=7,
                    thickness=0.03, origin=(0, -depth / 2 + 0.085, 0.02),
                    mat=accent)
    # awning
    kit.canopy(a, width=width + 0.30, depth=depth + 0.34,
               origin=(0, 0.06, ph + 0.16), mat=cloth, sag=0.11, ribs=7,
               scallop=True, scallop_mat=accent)
    a.box((width + 0.34, 0.07, 0.07), "Wood_Dark",
          loc=(0, -depth / 2 - 0.14, ph + 0.06), bevel=0.006)
    if goods == "crates":
        for i, (x, y, z, r) in enumerate([(-0.72, 0.10, ch + 0.03, R(6)),
                                          (0.10, 0.16, ch + 0.03, R(-11)),
                                          (0.86, 0.06, ch + 0.03, R(14))]):
            sub = Asset(f"_g{i}", seed=700 + i)
            kit.basket(sub, radius=0.20, height=0.19, handle=False)
            for k in range(7):
                ang = TAU * sub.rng.random()
                rr = 0.13 * math.sqrt(sub.rng.random())
                sub.ico(0.052, ("Fruit_Red", "Leaf_Green_Light", "Hay_Gold")[k % 3],
                        loc=(math.cos(ang) * rr, math.sin(ang) * rr, 0.20),
                        subdiv=1, scale=(1.0, 1.0, 0.85))
            a.merge(sub, loc=(x, y, z), rot=(0, 0, r), detail=True)
    elif goods == "sacks":
        for i, (x, r) in enumerate([(-0.78, R(10)), (0.02, R(-18)), (0.80, R(4))]):
            sub = Asset(f"_s{i}", seed=720 + i)
            kit.sack(sub, radius=0.16, height=0.36)
            a.merge(sub, loc=(x, 0.12, ch + 0.03), rot=(0, 0, r), detail=True)
    return ph


a = new("MarketStall_A", seed=801)
h = stall(a, cloth="Cloth_Red", accent="Cloth_Cream", goods="crates")
kit.lantern_head(a, origin=(-1.24, -0.86, 2.02), size=0.13)
kit.sign_board(a, width=0.80, height=0.34, origin=(0.90, -0.92, 2.06),
               planks=2, mat="Wood_Light")
a.collide_box((2.60, 1.60, 2.30), loc=(0, 0, 1.15))
s.emit(a, family="MarketStall", lod1=0.5, xy_tol=0.6,
       tags=("village", "market", "placeable"),
       notes="Awning sags on seven ribs with a scalloped valance. Traders and "
             "customers remain 2D sprite actors.")

a = new("MarketStall_B", seed=802)
stall(a, width=2.20, depth=1.45, cloth="Cloth_Teal", accent="Cloth_Linen",
      post_mat="Wood_Light", goods="sacks")
kit.rope_coil(a, radius=0.12, turns=3, origin=(0.72, 0.42, 0.95))
a.collide_box((2.20, 1.45, 2.30), loc=(0, 0, 1.15))
s.emit(a, family="MarketStall", variant="B", lod1=0.5, xy_tol=0.6,
       tags=("village", "market", "placeable"),
       notes="Narrower grain stall; same construction, different cloth and goods.")

a = new("MarketDisplay_A", seed=803)
for sx in (-1, 1):
    a.box((0.10, 0.10, 0.96), "Wood_Dark", loc=(sx * 0.62, 0.30, 0.48),
          bevel=0.008)
    a.box((0.10, 0.10, 0.44), "Wood_Dark", loc=(sx * 0.62, -0.32, 0.22),
          bevel=0.008)
for i in range(3):
    z = 0.28 + i * 0.28
    y = 0.20 - i * 0.22
    a.box((1.34, 0.38, 0.05), ("Wood_Warm", "Wood_Light")[i % 2],
          loc=(0, y, z), rot=(R(-16), 0, 0), bevel=0.008)
    a.box((1.34, 0.05, 0.13), "Wood_Dark", loc=(0, y - 0.18, z + 0.03),
          bevel=0.006)
    for k in range(5):
        a.ico(0.070, ("Fruit_Red", "Leaf_Green_Light", "Hay_Gold",
                      "Leaf_Autumn")[(i + k) % 4],
              loc=(-0.52 + 0.26 * k, y - 0.04 + a.j(0.04), z + 0.11),
              subdiv=1, scale=(1.0, 1.0, 0.86),
              rot=(0, 0, a.rng.uniform(0, TAU)), detail=True)
a.collide_box((1.36, 0.80, 1.00), loc=(0, 0, 0.50))
s.emit(a, family="MarketDisplay", xy_tol=0.4,
       tags=("village", "market", "placeable"),
       notes="Tiered produce rack. Generic produce shapes only - item icons "
             "and pickups stay 2D.")

a = new("Well_A", seed=804)
rad = 0.78
# stone_course lays a straight run, so the ring is built explicitly below from
# individual blocks wrapped around the shaft.
a.lathe([(rad, 0.0), (rad, 0.86)], "Stone_Dark", segments=18, smooth=False)
a.lathe([(rad - 0.20, 0.0), (rad - 0.20, 0.86)], "Stone_Dark", segments=18,
        smooth=False, close_bottom=False)
for row in range(3):
    z = 0.145 + row * 0.29
    n = 14
    for i in range(n):
        ang = TAU * i / n + (TAU / (2 * n) if row % 2 else 0.0)
        a.box((0.30, 0.16, 0.25),
              ("Stone_Grey", "Stone_Warm", "Stone_Dark")[(row + i) % 3],
              loc=(math.cos(ang) * rad, math.sin(ang) * rad, z),
              rot=(0, 0, ang + R(90)), bevel=0.014)
a.lathe([(rad - 0.24, 0.86), (rad + 0.07, 0.86), (rad + 0.07, 0.96),
         (rad - 0.24, 0.96)], "Stone_Warm", segments=18, smooth=False,
        close_bottom=False)
a.cyl(rad - 0.22, 0.03, "Water_Trough", loc=(0, 0, 0.40), segments=16,
      bevel=0.0)
for sx in (-1, 1):
    a.box((0.13, 0.13, 1.62), "Wood_Dark", loc=(sx * (rad - 0.10), 0, 1.72),
          bevel=0.010)
    a.box((0.10, 0.34, 0.34), "Wood_Dark", loc=(sx * (rad - 0.10), 0, 2.34),
          rot=(R(45), 0, 0), bevel=0.008, detail=True)
a.cyl(0.11, 1.34, "Wood_Light", loc=(0, 0, 2.28), rot=(0, R(90), 0),
      segments=12, bevel=0.008)
for i in range(6):
    ang = TAU * i / 6
    a.box((1.36, 0.04, 0.04), "Wood_Dark",
          loc=(0, math.sin(ang) * 0.115, 2.28 + math.cos(ang) * 0.115),
          bevel=0.004, detail=True)
a.cyl(0.030, 0.24, "Metal_Iron", loc=(rad + 0.05, 0, 2.28), rot=(0, R(90), 0),
      segments=8, bevel=0.005, detail=True)
a.box((0.05, 0.05, 0.20), "Wood_Light", loc=(rad + 0.16, 0, 2.20), bevel=0.006,
      detail=True)
kit.rope_line(a, start=(0, 0, 2.17), end=(0, 0, 1.32), radius=0.014)
kit.bucket(a, radius=0.14, height=0.22, origin=(0, 0, 1.10))
for side in (-1, 1):
    sub = Asset(f"_wellroof{side}", seed=810 + side)
    M.roof_slope(sub, width=2.10, run=0.95, pitch_deg=34, cover="shingle",
                 side=side, rafters=False)
    a.merge(sub, loc=(0, -side * 0.78, 2.42))
M.roof_ridge(a, origin=(0, 0, 2.95), width=2.10, height=0.14)
a.collide_cyl(rad + 0.10, 0.98, loc=(0, 0, 0.49), segments=12)
s.emit(a, family="Well", lod1=0.5, tags=("village", "landmark", "water"),
       notes="Village well: coursed ring, winch, rope and bucket, shingled "
             "roof from the same roof module used by the buildings.")

a = new("NoticeBoard_A", seed=805)
for sx in (-1, 1):
    a.box((0.13, 0.13, 2.05), "Wood_Dark", loc=(sx * 0.82, 0, 1.02),
          bevel=0.010)
    kit.stone_course(a, width=0.32, height=0.26, depth=0.12,
                     origin=(sx * 0.82, 0, 0.0), course_h=0.26, mat="Stone_Grey")
kit.plank_panel(a, width=1.66, height=1.05, thickness=0.055, plank_w=0.24,
                origin=(0, 0.02, 0.86), ledger=False,
                tones=("Wood_Warm", "Wood_Light", "Wood_Weathered"))
for zf in (0.06, 0.96):
    a.box((1.74, 0.06, 0.09), "Wood_Dark", loc=(0, -0.04, 0.86 + 1.05 * zf),
          bevel=0.008)
for side in (-1, 1):
    sub = Asset(f"_nbroof{side}", seed=820 + side)
    M.roof_slope(sub, width=1.95, run=0.52, pitch_deg=30, cover="shingle",
                 side=side, rafters=False)
    a.merge(sub, loc=(0, -side * 0.42, 2.02))
for i, (x, z, w, hgt, rz) in enumerate([(-0.50, 1.55, 0.34, 0.42, R(3)),
                                        (0.06, 1.42, 0.30, 0.36, R(-5)),
                                        (0.56, 1.62, 0.26, 0.32, R(7)),
                                        (-0.10, 1.06, 0.32, 0.26, R(2))]):
    a.box((w, 0.012, hgt), "Paper_Notice", loc=(x, -0.05, z), rot=(0, 0, rz),
          bevel=0.004, detail=True)
    a.cyl(0.011, 0.02, "Metal_Iron", loc=(x, -0.062, z + hgt / 2 - 0.03),
          rot=(R(90), 0, 0), segments=6, bevel=0.0, detail=True)
a.collide_box((1.80, 0.22, 2.05), loc=(0, 0, 1.02))
s.emit(a, family="NoticeBoard", xy_tol=0.4, tags=("village", "signage"),
       notes="Blank paper geometry; quest text is Godot-side 2D UI, not baked "
             "into this mesh.")

a = new("VillageSign_A", seed=806)
a.box((0.36, 0.36, 0.12), "Stone_Grey", loc=(0, 0, 0.06), bevel=0.014)
a.taper(0.15, 0.15, 0.12, 0.12, 2.35, "Wood_Dark", loc=(0, 0, 1.22),
        bevel=0.010)
for i, (z, yaw, w) in enumerate([(2.02, R(0), 0.92), (1.68, R(128), 0.80),
                                 (1.34, R(-104), 0.86)]):
    sub = Asset(f"_arm{i}", seed=830 + i)
    sub.box((w, 0.075, 0.30), ("Wood_Light", "Wood_Warm")[i % 2],
            loc=(w / 2 + 0.05, 0, 0), bevel=0.012)
    sub.prism([(-0.16, -0.15), (0.0, 0.0), (-0.16, 0.15)], 0.083, "Wood_Light",
              loc=(w + 0.05, 0, 0), axis="Y", bevel=0.010)
    sub.box((0.07, 0.10, 0.36), "Wood_Dark", loc=(0.10, 0, 0), bevel=0.008)
    a.merge(sub, loc=(0, 0, z), rot=(0, 0, yaw))
a.taper(0.20, 0.20, 0.09, 0.09, 0.16, "Wood_Dark", loc=(0, 0, 2.45),
        bevel=0.010, detail=True)
a.collide_cyl(0.11, 2.40, loc=(0, 0, 1.20), segments=8)
s.emit(a, family="VillageSign", xy_tol=0.6, tags=("village", "signage"),
       notes="Three directional arms; faces are blank for Godot-side labels.")

a = new("Bunting_A", seed=807)
span = 4.0
for sx in (-1, 1):
    a.taper(0.13, 0.13, 0.10, 0.10, 2.55, "Wood_Warm",
            loc=(sx * span / 2, 0, 1.28), bevel=0.010)
    a.box((0.30, 0.30, 0.10), "Stone_Grey", loc=(sx * span / 2, 0, 0.05),
          bevel=0.012, detail=True)
segs = 12
pts = []
for i in range(segs + 1):
    t = i / segs
    pts.append((-span / 2 + span * t, 0.0,
                2.48 - math.sin(math.pi * t) * 0.42))
for i in range(segs):
    kit.rope_line(a, start=pts[i], end=pts[i + 1], radius=0.012)
for i in range(segs):
    mx = (pts[i][0] + pts[i + 1][0]) / 2
    mz = (pts[i][2] + pts[i + 1][2]) / 2
    a.prism([(-0.11, 0.0), (0.11, 0.0), (0.0, -0.26)], 0.012,
            ("Cloth_Red", "Cloth_Teal", "Cloth_Cream", "Lamp_Glow")[i % 4],
            loc=(mx, 0.0, mz - 0.02), axis="Y", bevel=0.006, detail=True)
a.collide_cyl(0.10, 2.55, loc=(-span / 2, 0, 1.28), segments=8)
a.collide_cyl(0.10, 2.55, loc=(span / 2, 0, 1.28), segments=8)
s.emit(a, family="Bunting", xy_tol=0.4, tags=("village", "decoration", "festival"),
       notes="Two posts with a sagging pennant line; spans 4 m on the grid.")

a = new("Brazier_A", seed=809)
for i in range(3):
    ang = TAU * i / 3
    a.box((0.075, 0.075, 0.82), "Metal_Iron",
          loc=(math.cos(ang) * 0.20, math.sin(ang) * 0.20, 0.41),
          rot=(math.sin(ang) * R(9), -math.cos(ang) * R(9), 0), bevel=0.008)
a.lathe([(0.30, 0.80), (0.36, 0.98), (0.34, 1.06)], "Metal_Iron", segments=14,
        smooth=False, close_bottom=True)
for i in range(14):
    ang = TAU * i / 14
    a.box((0.045, 0.045, 0.26), "Metal_Iron",
          loc=(math.cos(ang) * 0.345, math.sin(ang) * 0.345, 0.94),
          rot=(math.sin(ang) * R(-11), math.cos(ang) * R(11), 0), bevel=0.006,
          detail=True)
for i in range(7):
    ang = TAU * a.rng.random()
    rr = 0.20 * math.sqrt(a.rng.random())
    a.cyl(0.045, 0.30, "Wood_Dark",
          loc=(math.cos(ang) * rr, math.sin(ang) * rr, 0.96),
          rot=(a.j(R(30)), R(74), ang), segments=6, bevel=0.0, detail=True)
for i in range(5):
    a.ico(0.10 - i * 0.012, "Lamp_Glow",
          loc=(a.j(0.10), a.j(0.10), 1.02 + i * 0.07), subdiv=1,
          scale=(1.0, 1.0, 1.5), rot=(0, 0, a.rng.uniform(0, TAU)), detail=True)
a.collide_cyl(0.30, 1.06, loc=(0, 0, 0.53), segments=8)
s.emit(a, family="Brazier", tags=("village", "lighting", "placeable"),
       notes="Emissive flame geometry marks the light source; Godot should add "
             "its own OmniLight3D and particles.")

s.save()
print(f"VILLAGE_OK {len(s.roots)}")
