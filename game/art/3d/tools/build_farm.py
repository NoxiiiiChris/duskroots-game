"""Build DR_Farm.blend: carts, troughs, feeders, farm equipment and tools.

Tools here are *world props* - a hoe leaning on a wall, a scythe on a rack.
The 2D inventory icon and the in-hand tool sprite for the same tool are a
separate, untouched 2D pipeline.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, kit, modules as M, spec
from dr.core import Asset

R = math.radians
TAU = math.tau
s = build.Session("DR_Farm", "FARM")


def new(name, prefix="FARM", seed=None):
    return Asset(f"DR_{prefix}_{name}", seed=seed)


# =============================================================== vehicles ===
def cart_bed(a, *, width=1.10, length=1.70, depth=0.34, origin=(0, 0, 0),
             sides=True, tones=("Wood_Warm", "Wood_Light", "Wood_Weathered")):
    ox, oy, oz = origin
    n = 6
    for i in range(n):
        x = -width / 2 + width * (i + 0.5) / n
        a.box((width / n * 0.94, length, 0.05), tones[i % len(tones)],
              loc=(ox + x, oy, oz), bevel=0.008)
    for sy in (-1, 1):
        a.box((width + 0.06, 0.09, 0.09), "Wood_Dark",
              loc=(ox, oy + sy * (length / 2 - 0.05), oz - 0.05), bevel=0.008)
    for sx in (-1, 1):
        a.box((0.09, length, 0.09), "Wood_Dark",
              # Stagger the crossing frame rails vertically by one centimetre;
              # equal bottom planes overlap at all four bed corners.
              loc=(ox + sx * (width / 2 - 0.04), oy, oz - 0.04), bevel=0.008)
    if sides:
        for sx in (-1, 1):
            # Side boards run along the bed's length, so the panel is built in
            # its own space and merged with a quarter turn.
            side = Asset(f"_cartside{sx}", seed=int(length * 1000) + sx)
            kit.plank_panel(side, width=length, height=depth, thickness=0.045,
                            plank_w=0.20, ledger=False, tones=tones)
            a.merge(side, loc=(ox + sx * (width / 2 - 0.02), oy, oz + 0.02),
                    rot=(0, 0, R(90)))
            for i in range(3):
                a.box((0.07, 0.07, depth + 0.10), "Wood_Dark",
                      loc=(ox + sx * (width / 2 - 0.02),
                           oy - length / 2 + length * (i + 0.5) / 3,
                           oz + depth / 2), bevel=0.006, detail=True)
        for sy in (-1, 1):
            kit.plank_panel(a, width=width, height=depth * 0.92,
                            thickness=0.045, plank_w=0.20, ledger=False,
                            tones=tones,
                            # Lift end panels one centimetre so their bottom
                            # faces do not z-fight the perpendicular side boards.
                            origin=(ox, oy + sy * (length / 2 - 0.02), oz + 0.03))


a = new("Cart_A", seed=201)
cart_bed(a, width=1.05, length=1.60, depth=0.34, origin=(0, 0, 0.62))
kit.axle(a, length=1.35, radius=0.05, origin=(0, -0.10, 0.42))
for sx in (-1, 1):
    kit.wheel(a, radius=0.42, width=0.09, spokes=8,
              origin=(sx * 0.64, -0.10, 0.42), rot=(0, R(90), 0))
for sx in (-1, 1):
    a.box((0.075, 1.30, 0.075), "Wood_Dark", loc=(sx * 0.36, -1.30, 0.66),
          rot=(R(-6), 0, 0), bevel=0.008)
a.cyl(0.030, 0.76, "Wood_Light", loc=(0, -1.92, 0.60), rot=(0, R(90), 0),
      segments=8, bevel=0.006)
for sx in (-1, 1):
    a.box((0.07, 0.42, 0.07), "Wood_Dark", loc=(sx * 0.40, 0.72, 0.28),
          rot=(R(52), 0, 0), bevel=0.006, detail=True)
a.collide_box((1.35, 1.70, 1.00), loc=(0, 0, 0.50))
s.emit(a, family="Cart", xy_tol=1.10, tags=("vehicle", "farm", "placeable"),
       notes="Two-wheel hand cart. Wheels and shafts are separate nodes in the "
             "mesh but not rigged; Godot may split them for animation.")

a = new("Wagon_A", seed=202)
cart_bed(a, width=1.35, length=2.60, depth=0.46, origin=(0, 0, 0.78))
for sy, r in ((-1, 0.36), (1, 0.50)):
    kit.axle(a, length=1.62, radius=0.055, origin=(0, sy * 0.90, r))
    for sx in (-1, 1):
        kit.wheel(a, radius=r, width=0.10, spokes=10 if r > 0.4 else 8,
                  origin=(sx * 0.78, sy * 0.90, r), rot=(0, R(90), 0))
a.box((0.16, 2.90, 0.16), "Wood_Dark", loc=(0, 0, 0.62), bevel=0.010)
for sx in (-1, 1):
    a.box((0.08, 1.40, 0.08), "Wood_Dark", loc=(sx * 0.36, -2.00, 0.52),
          rot=(R(-5), 0, 0), bevel=0.008)
a.cyl(0.032, 0.78, "Wood_Light", loc=(0, -2.68, 0.46), rot=(0, R(90), 0),
      segments=8, bevel=0.006)
kit.canopy(a, width=1.45, depth=2.40, origin=(0, 0, 1.85), mat="Cloth_Linen",
           sag=0.10, ribs=6, scallop=False)
for sy in (-1, 1):
    for sx in (-1, 1):
        a.box((0.06, 0.06, 0.68), "Wood_Dark",
              loc=(sx * 0.66, sy * 1.16, 1.48), bevel=0.005, detail=True)
a.collide_box((1.62, 3.20, 1.40), loc=(0, -0.30, 0.70))
s.emit(a, family="Wagon", lod1=0.5, xy_tol=1.40, tags=("vehicle", "farm", "market"),
       notes="Four-wheel wagon with a linen tilt; doubles as a market vehicle.")

a = new("Wheelbarrow_A", seed=203)
a.box((0.62, 0.90, 0.05), "Wood_Warm", loc=(0, 0.05, 0.46), bevel=0.008)
for sx in (-1, 1):
    side = Asset(f"_wbside{sx}", seed=410 + sx)
    kit.plank_panel(side, width=0.90, height=0.30, thickness=0.04,
                    plank_w=0.18, ledger=False)
    a.merge(side, loc=(sx * 0.30, 0.05, 0.47), rot=(0, 0, R(90)))
kit.plank_panel(a, width=0.60, height=0.28, thickness=0.04, plank_w=0.18,
                ledger=False, origin=(0, 0.49, 0.47))
a.box((0.60, 0.30, 0.04), "Wood_Light", loc=(0, -0.36, 0.55), rot=(R(-38), 0, 0),
      bevel=0.008)
for sx in (-1, 1):
    a.box((0.07, 1.72, 0.07), "Wood_Dark", loc=(sx * 0.27, 0.10, 0.52),
          rot=(R(-7), 0, 0), bevel=0.008)
    # The shafts lean down around X, so their rear endpoints sit at z≈0.42.
    # Keep the grips on that endpoint and align them cleanly along Y.
    a.cyl(0.028, 0.20, "Wood_Light", loc=(sx * 0.27, 0.97, 0.43),
          rot=(R(90), 0, 0), segments=8, bevel=0.005, detail=True)
    a.box((0.06, 0.06, 0.34), "Wood_Dark", loc=(sx * 0.27, 0.44, 0.24),
          bevel=0.005, detail=True)
kit.wheel(a, radius=0.28, width=0.08, spokes=8, origin=(0, -0.78, 0.28),
          rot=(0, R(90), 0))
for sx in (-1, 1):
    a.box((0.05, 0.42, 0.05), "Metal_Iron", loc=(sx * 0.13, -0.72, 0.42),
          rot=(R(28), 0, 0), bevel=0.004, detail=True)
a.collide_box((0.66, 1.90, 0.70), loc=(0, 0.05, 0.35))
s.emit(a, family="Wheelbarrow", xy_tol=0.80, tags=("vehicle", "farm", "placeable"))

# ================================================================ animals ===
a = new("Trough_A", seed=204)
L, W, H = 1.70, 0.52, 0.38
a.box((L - 0.07, W, 0.06), "Wood_Warm", loc=(0, 0, 0.24), bevel=0.010)
for sy in (-1, 1):
    kit.plank_panel(a, width=L, height=H, thickness=0.055, plank_w=0.19,
                    ledger=False, vertical=False,
                    origin=(0, sy * (W / 2 - 0.02), 0.21))
for sx in (-1, 1):
    a.box((0.055, W, H), "Wood_Light", loc=(sx * (L / 2 - 0.03), 0, 0.21 + H / 2),
          bevel=0.008)
for sx in (-1, 1):
    a.box((0.13, W + 0.16, 0.44), "Wood_Dark", loc=(sx * (L / 2 - 0.22), 0, 0.22),
          bevel=0.010)
    a.box((0.09, W + 0.20, 0.09), "Wood_Dark", loc=(sx * (L / 2 - 0.22), 0, 0.05),
          bevel=0.006, detail=True)
for sy in (-1, 1):
    kit.bracket(a, origin=(0, sy * (W / 2 + 0.03), 0.30), size=L * 0.8)
a.box((L - 0.14, W - 0.13, 0.035), "Water_Trough", loc=(0, 0, 0.46),
      bevel=0.006)
a.collide_box((L, W + 0.2, 0.60), loc=(0, 0, 0.30))
s.emit(a, family="Trough", tags=("farm", "animals", "water", "placeable"),
       notes="Water plane is a separate translucent slab for a shader swap.")

a = new("WaterBarrel_A", seed=205)
kit.stave_barrel(a, radius=0.34, height=0.92, staves=16, open_top=True,
                 hoops=(0.10, 0.48, 0.90))
a.cyl(0.30, 0.04, "Water_Trough", loc=(0, 0, 0.78), segments=16, bevel=0.006)
a.cyl(0.030, 0.22, "Metal_Iron", loc=(0, -0.40, 0.28), rot=(R(90), 0, 0),
      segments=8, bevel=0.005)
a.box((0.10, 0.05, 0.13), "Metal_Iron", loc=(0, -0.49, 0.34), bevel=0.006,
      detail=True)
for sy in (-1, 1):
    a.box((0.09, 0.09, 0.16), "Stone_Grey", loc=(0.24, sy * 0.20, 0.02),
          bevel=0.010, detail=True)
kit.bucket(a, radius=0.13, height=0.20, origin=(0.52, -0.20, 0.0))
a.collide_cyl(0.38, 0.94, loc=(0, 0, 0.47))
s.emit(a, family="WaterBarrel", tags=("farm", "water", "placeable"),
       notes="Rain barrel with a tap and a bucket; open top, water disc inside.")

a = new("FeederHay_A", seed=206)
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.09, 0.09, 1.05), "Wood_Dark",
              loc=(sx * 0.62, sy * 0.28, 0.52), rot=(0, sx * R(4), 0),
              bevel=0.008)
for i in range(7):
    x = -0.56 + 1.12 * i / 6
    for sy in (-1, 1):
        a.box((0.05, 0.05, 0.60), "Wood_Light",
              loc=(x, sy * 0.26, 0.72), rot=(sy * R(11), 0, 0), bevel=0.005)
a.box((1.30, 0.62, 0.05), "Wood_Warm", loc=(0, 0, 0.42), bevel=0.008)
for sy in (-1, 1):
    a.box((1.30, 0.05, 0.30), "Wood_Warm", loc=(0, sy * 0.30, 0.30),
          rot=(sy * R(-14), 0, 0), bevel=0.008)
for i in range(9):
    a.box((0.20, 0.18, 0.07), "Hay_Gold",
          loc=(-0.50 + 0.125 * i, a.j(0.16), 0.98 + a.j(0.05)),
          rot=(a.j(R(20)), a.j(R(20)), a.rng.uniform(0, TAU)), bevel=0.018,
          detail=True)
a.collide_box((1.34, 0.66, 1.06), loc=(0, 0, 0.53))
s.emit(a, family="Feeder", variant="Hay", tags=("farm", "animals", "placeable"))

a = new("FeederChicken_A", seed=207)
a.lathe([(0.30, 0.0), (0.32, 0.05), (0.30, 0.14), (0.20, 0.16)], "Metal_Iron",
        segments=14, close_bottom=True)
a.lathe([(0.17, 0.14), (0.19, 0.28), (0.13, 0.46), (0.05, 0.52)], "Metal_Iron",
        segments=14, close_top=True)
for i in range(9):
    ang = TAU * a.rng.random()
    rr = a.rng.uniform(0.14, 0.27)
    a.ico(0.026, "Hay_Gold", loc=(math.cos(ang) * rr, math.sin(ang) * rr, 0.13),
          subdiv=0, detail=True)
a.collide_cyl(0.32, 0.54, loc=(0, 0, 0.27))
s.emit(a, family="Feeder", variant="Chicken", tags=("farm", "animals", "placeable"))

a = new("Coop_A", seed=208)
CW, CD, CH = 1.50, 1.10, 0.95
a.box((CW, CD, 0.10), "Wood_Dark", loc=(0, 0, 0.30), bevel=0.010)
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.09, 0.09, 0.32), "Wood_Dark",
              loc=(sx * (CW / 2 - 0.06), sy * (CD / 2 - 0.06), 0.16),
              bevel=0.008)
for sy in (-1, 1):
    kit.plank_panel(a, width=CW, height=CH, thickness=0.05, plank_w=0.22,
                    ledger=False, origin=(0, sy * (CD / 2 - 0.02), 0.35),
                    tones=("Wood_Warm", "Wood_Light", "Wood_Weathered"))
for sx in (-1, 1):
    sub = Asset(f"_coopside{sx}", seed=300 + sx)
    kit.plank_panel(sub, width=CD, height=CH, thickness=0.05, plank_w=0.22,
                    ledger=False, tones=("Wood_Light", "Wood_Warm"))
    a.merge(sub, loc=(sx * (CW / 2 - 0.02), 0, 0.35), rot=(0, 0, R(90)))
a.box((0.34, 0.06, 0.40), "Wood_Dark", loc=(-0.36, -CD / 2 - 0.02, 0.55),
      bevel=0.008)
a.box((0.30, 0.34, 0.04), "Wood_Light", loc=(-0.36, -CD / 2 - 0.30, 0.33),
      rot=(R(16), 0, 0), bevel=0.006)
for i in range(4):
    a.box((0.28, 0.03, 0.03), "Wood_Dark",
          loc=(-0.36, -CD / 2 - 0.16 - 0.07 * i, 0.35 - 0.021 * i),
          bevel=0.003, detail=True)
M.window_unit(a, origin=(0.40, -CD / 2 + 0.02, 0.72), width=0.40, height=0.32,
              shutters=False, mullions=False, depth=0.08)
for side in (-1, 1):
    sub = Asset(f"_cooproof{side}", seed=310 + side)
    M.roof_slope(sub, width=CW + 0.34, run=0.86, pitch_deg=32, cover="shingle",
                 side=side, rafters=False)
    a.merge(sub, loc=(0, -side * (CD / 2 + 0.16), 0.35 + CH))
a.collide_box((CW, CD, CH + 0.45), loc=(0, 0, (CH + 0.45) / 2))
s.emit(a, family="Coop", lod1=0.5, tags=("farm", "animals", "building", "placeable"),
       notes="Raised chicken coop with ramp. Chickens themselves remain 2D "
             "sprite actors and are not part of this mesh.")

# =========================================================== farm objects ===
a = new("Scarecrow_A", seed=209)
a.taper(0.10, 0.10, 0.08, 0.08, 2.05, "Wood_Dark", loc=(0, 0, 1.02),
        bevel=0.008)
a.box((1.42, 0.08, 0.08), "Wood_Dark", loc=(0, 0, 1.52), rot=(0, R(4), 0),
      bevel=0.008)
for sx in (-1, 1):
    kit.cloth_drape(a, width=0.30, height=0.52, folds=3, thickness=0.05,
                    origin=(sx * 0.52, 0.02, 1.06), mat="Cloth_Red")
kit.cloth_drape(a, width=0.66, height=0.80, folds=5, thickness=0.07,
                origin=(0, 0, 0.94), mat="Cloth_Linen")
a.box((0.72, 0.10, 0.10), "Rope", loc=(0, -0.05, 1.36), bevel=0.010)
a.sphere(0.19, "Burlap", loc=(0, 0, 1.92), segments=12, rings=8,
         scale=(1.0, 0.92, 1.10))
a.box((0.05, 0.05, 0.05), "Wood_Dark", loc=(-0.07, -0.16, 1.96), bevel=0.008,
      detail=True)
a.box((0.05, 0.05, 0.05), "Wood_Dark", loc=(0.07, -0.16, 1.96), bevel=0.008,
      detail=True)
a.lathe([(0.30, 2.02), (0.26, 2.06), (0.11, 2.08), (0.10, 2.20)], "Hay_Gold",
        segments=12, close_top=True)
for i in range(11):
    ang = TAU * i / 11
    a.box((0.05, 0.16, 0.05), "Hay_Gold",
          loc=(math.cos(ang) * 0.16, math.sin(ang) * 0.16, 1.74),
          rot=(a.j(R(20)), R(74), ang), bevel=0.0, detail=True)
a.collide_cyl(0.20, 2.20, loc=(0, 0, 1.10))
s.emit(a, family="Scarecrow", tags=("farm", "decoration", "placeable"),
       notes="A prop, not a character. Straw head and cloth are geometry; no "
             "2D character sprite is replaced by it.")

a = new("Beehive_A", seed=210)
a.box((0.62, 0.62, 0.06), "Stone_Grey", loc=(0, 0, 0.03), bevel=0.010)
for i in range(4):
    z = 0.09 + i * 0.19
    a.box((0.52 - i * 0.012, 0.46 - i * 0.012, 0.17),
          ("Wood_Light", "Wood_Warm")[i % 2], loc=(0, 0, z + 0.085),
          bevel=0.012)
    a.box((0.56 - i * 0.012, 0.50 - i * 0.012, 0.025), "Wood_Dark",
          loc=(0, 0, z + 0.17), bevel=0.006, detail=True)
a.box((0.26, 0.04, 0.03), "Wood_Dark", loc=(0, -0.24, 0.12), bevel=0.004,
      detail=True)
a.taper(0.60, 0.54, 0.44, 0.40, 0.10, "Roof_Shingle", loc=(0, 0, 0.90),
        bevel=0.012)
a.box((0.46, 0.42, 0.05), "Wood_Dark", loc=(0, 0, 0.97), bevel=0.008)
a.collide_box((0.62, 0.56, 1.00), loc=(0, 0, 0.50))
s.emit(a, family="Beehive", tags=("farm", "placeable"))

a = new("Compost_A", seed=211)
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.10, 0.10, 0.92), "Wood_Dark", loc=(sx * 0.60, sy * 0.52, 0.46),
              bevel=0.008)
for sy in (-1, 1):
    kit.plank_panel(a, width=1.24, height=0.82, thickness=0.05, plank_w=0.22,
                    ledger=False, vertical=False,
                    origin=(0, sy * 0.52, 0.02),
                    tones=("Wood_Weathered", "Wood_Warm"))
sub = Asset("_compside", seed=312)
kit.plank_panel(sub, width=1.08, height=0.82, thickness=0.05, plank_w=0.22,
                ledger=False, vertical=False, tones=("Wood_Weathered",))
a.merge(sub, loc=(-0.60, 0, 0.02), rot=(0, 0, R(90)))
for i in range(14):
    ang = TAU * a.rng.random()
    rr = 0.48 * math.sqrt(a.rng.random())
    a.ico(0.13 + a.j(0.03), ("Soil_Dark", "Leaf_Green", "Hay_Gold",
                             "Leaf_Autumn")[i % 4],
          loc=(math.cos(ang) * rr, math.sin(ang) * rr * 0.82, 0.62 + a.j(0.06)),
          subdiv=1, scale=(1.2, 1.2, 0.55), rot=(0, 0, a.rng.uniform(0, TAU)),
          detail=True)
a.collide_box((1.30, 1.14, 0.92), loc=(0, 0, 0.46))
s.emit(a, family="Compost", tags=("farm", "placeable"))

a = new("Trellis_A", seed=212)
for sx in (-1, 1):
    a.box((0.08, 0.08, 2.05), "Wood_Warm", loc=(sx * 0.72, 0, 1.02),
          bevel=0.008)
for i in range(6):
    a.box((1.52, 0.035, 0.035), "Wood_Light", loc=(0, 0, 0.34 + i * 0.32),
          bevel=0.004)
for i in range(5):
    a.box((0.035, 0.035, 1.80), "Wood_Light",
          loc=(-0.60 + 0.30 * i, 0.01, 1.10), bevel=0.004)
for i in range(9):
    a.ico(0.16, ("Leaf_Green", "Leaf_Green_Light")[i % 2],
          loc=(a.rng.uniform(-0.66, 0.66), a.j(0.08),
               a.rng.uniform(0.45, 1.90)), subdiv=1,
          scale=(1.1, 0.55, 1.0), rot=(0, 0, a.rng.uniform(0, TAU)),
          detail=True)
a.collide_box((1.55, 0.12, 2.05), loc=(0, 0, 1.02))
s.emit(a, family="Trellis", tags=("farm", "decoration", "placeable"),
       notes="Support frame with generic climbing foliage. Crop plants stay 2D.")

a = new("RaisedBed_A", seed=213)
a.box((1.85, 1.05, 0.34), "Soil_Dark", loc=(0, 0, 0.17), bevel=0.010)
for sy in (-1, 1):
    kit.plank_panel(a, width=1.90, height=0.38, thickness=0.06, plank_w=0.20,
                    ledger=False, vertical=False,
                    origin=(0, sy * 0.54, 0.0))
sub = Asset("_bedside", seed=313)
kit.plank_panel(sub, width=1.10, height=0.38, thickness=0.06, plank_w=0.20,
                ledger=False, vertical=False)
for sx in (-1, 1):
    a.merge(sub, loc=(sx * 0.95, 0, 0.0), rot=(0, 0, R(90)))
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.09, 0.09, 0.46), "Wood_Dark", loc=(sx * 0.94, sy * 0.53, 0.23),
              bevel=0.008)
for i in range(4):
    a.box((1.70, 0.13, 0.05), "Soil_Dark", loc=(0, -0.36 + 0.24 * i, 0.37),
          bevel=0.010, detail=True)
a.collide_box((1.95, 1.15, 0.42), loc=(0, 0, 0.21))
s.emit(a, family="RaisedBed", tags=("farm", "placeable"),
       notes="Tilled soil rows only; growth-stage crop art is 2D.")

a = new("MilkChurn_A", seed=214)
a.lathe([(0.20, 0.0), (0.22, 0.05), (0.21, 0.44), (0.13, 0.60), (0.12, 0.70)],
        "Metal_Steel", segments=14, close_bottom=True)
a.tube(0.135, 0.05, 0.018, "Metal_Iron", loc=(0, 0, 0.70), segments=14)
a.cyl(0.115, 0.06, "Metal_Iron", loc=(0, 0, 0.75), segments=14, bevel=0.008)
for h in (0.12, 0.40):
    a.tube(0.225, 0.03, 0.012, "Metal_Iron", loc=(0, 0, h), segments=14,
           detail=True)
for sx in (-1, 1):
    a.add(kit._arc_bm(0.075, 0.010, R(150), 7), "Metal_Iron",
          loc=(sx * 0.14, 0, 0.62),
          rot=(R(90), 0, 0 if sx > 0 else R(180)), detail=True)
a.collide_cyl(0.23, 0.78, loc=(0, 0, 0.39))
s.emit(a, family="MilkChurn", tags=("farm", "container", "placeable"))

a = new("Grindstone_A", seed=215)
for sx in (-1, 1):
    a.box((0.10, 0.10, 0.72), "Wood_Dark", loc=(sx * 0.26, 0, 0.36),
          bevel=0.008)
    a.box((0.09, 0.44, 0.09), "Wood_Dark", loc=(sx * 0.26, 0, 0.06),
          bevel=0.006)
a.cyl(0.30, 0.09, "Stone_Grey", loc=(0, 0, 0.70), rot=(0, R(90), 0),
      segments=18, bevel=0.010)
a.cyl(0.05, 0.62, "Metal_Iron", loc=(0, 0, 0.70), rot=(0, R(90), 0),
      segments=10, bevel=0.006)
a.box((0.05, 0.05, 0.18), "Metal_Iron", loc=(0.34, 0, 0.61), bevel=0.005,
      detail=True)
a.cyl(0.028, 0.20, "Wood_Light", loc=(0.34, -0.10, 0.52), rot=(R(90), 0, 0),
      segments=8, bevel=0.005, detail=True)
kit.bucket(a, radius=0.10, height=0.15, origin=(0, 0.22, 0.0), handle=False)
a.collide_box((0.64, 0.50, 0.80), loc=(0, 0, 0.40))
s.emit(a, family="Grindstone", tags=("farm", "station", "placeable"))

a = new("WaterPump_A", seed=216)
kit.stone_course(a, width=0.78, height=0.30, depth=0.14, origin=(0, 0, 0),
                 course_h=0.30, mat="Stone_Grey")
a.box((0.72, 0.62, 0.28), "Stone_Dark", loc=(0, 0, 0.14), bevel=0.014)
a.box((0.76, 0.66, 0.06), "Stone_Warm", loc=(0, 0, 0.30), bevel=0.012)
a.taper(0.20, 0.20, 0.14, 0.14, 0.85, "Metal_Iron", loc=(0, 0.10, 0.72),
        bevel=0.010)
a.cyl(0.055, 0.34, "Metal_Iron", loc=(0, -0.10, 1.02), rot=(R(66), 0, 0),
      segments=10, bevel=0.006)
a.box((0.07, 0.44, 0.07), "Metal_Iron", loc=(0, 0.34, 1.18), rot=(R(-18), 0, 0),
      bevel=0.006)
a.cyl(0.026, 0.18, "Wood_Light", loc=(0, 0.54, 1.12), rot=(0, R(90), 0),
      segments=8, bevel=0.005, detail=True)
kit.bucket(a, radius=0.13, height=0.20, origin=(0.0, -0.34, 0.0))
a.collide_box((0.78, 0.68, 1.30), loc=(0, 0.06, 0.65))
s.emit(a, family="WaterPump", tags=("farm", "water", "station", "placeable"))

a = new("DryingRack_A", seed=217)
for sx in (-1, 1):
    a.box((0.09, 0.09, 1.80), "Wood_Dark", loc=(sx * 0.90, 0, 0.90),
          bevel=0.008)
    a.box((0.07, 0.70, 0.07), "Wood_Dark", loc=(sx * 0.90, 0, 0.06),
          bevel=0.006)
for i, z in enumerate((0.72, 1.16, 1.60)):
    a.cyl(0.024, 1.84, "Wood_Light", loc=(0, 0, z), rot=(0, R(90), 0),
          segments=8, bevel=0.004)
for i in range(7):
    x = -0.72 + 0.24 * i
    z = (0.72, 1.16, 1.60)[i % 3]
    kit.cloth_drape(a, width=0.20, height=0.34, folds=3, thickness=0.03,
                    origin=(x, 0.0, z - 0.36),
                    mat=("Cloth_Linen", "Cloth_Teal", "Cloth_Red")[i % 3])
a.collide_box((1.90, 0.72, 1.80), loc=(0, 0, 0.90))
s.emit(a, family="DryingRack", tags=("farm", "decoration", "placeable"))

# ================================================================== tools ===
def tool_head_box(a, size, mat, loc, rot=(0, 0, 0), bevel=0.008):
    a.box(size, mat, loc=loc, rot=rot, bevel=bevel)


def leaning(a, build_fn, *, lean=R(16), yaw=0.0, base=(0, 0, 0), seed=7):
    """Stand a long-handled tool leaning back, resting on the ground.

    The head geometry (tines, blade) sits below the handle origin, so the
    rotated part is measured and lifted until its lowest point is exactly on
    the ground plane. Without this the tines sink into the terrain.
    """
    from mathutils import Matrix, Vector
    sub = Asset("_tool", seed=seed)
    build_fn(sub)
    m = (Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(lean, 4, "X"))
    min_z = min((m @ v.co).z for v in sub.bm.verts)
    a.merge(sub, loc=(base[0], base[1], base[2] - min_z), rot=(lean, 0, yaw))


def hoe(a):
    kit.handle(a, length=1.55, radius=0.022, origin=(0, 0, 0.78),
               mat="Wood_Light")
    kit.ferrule(a, radius=0.022, length=0.09, origin=(0, 0, 0.06))
    a.box((0.19, 0.035, 0.16), "Metal_Iron", loc=(0, -0.06, 0.02),
          rot=(R(72), 0, 0), bevel=0.006)


def rake(a):
    kit.handle(a, length=1.62, radius=0.022, origin=(0, 0, 0.81),
               mat="Wood_Light")
    a.box((0.44, 0.05, 0.06), "Wood_Dark", loc=(0, -0.02, 0.06), bevel=0.006)
    for i in range(7):
        x = -0.19 + 0.063 * i
        a.box((0.022, 0.022, 0.16), "Metal_Iron", loc=(x, -0.03, -0.02),
              rot=(R(10), 0, 0), bevel=0.003, detail=True)


def pitchfork(a):
    kit.handle(a, length=1.72, radius=0.023, origin=(0, 0, 0.86),
               mat="Wood_Light")
    a.box((0.13, 0.05, 0.16), "Metal_Iron", loc=(0, 0, 0.06), bevel=0.006)
    for i in range(3):
        x = (i - 1) * 0.09
        a.box((0.020, 0.020, 0.40), "Metal_Steel", loc=(x, 0, -0.18),
              rot=(0, (i - 1) * R(7), 0), bevel=0.003)
        a.prism([(-0.010, 0), (0.010, 0), (0, -0.07)], 0.020, "Metal_Steel",
                loc=(x, 0, -0.38), axis="Y", bevel=0.002, detail=True)


def shovel(a):
    kit.handle(a, length=1.20, radius=0.023, origin=(0, 0, 0.66),
               mat="Wood_Light")
    a.box((0.11, 0.04, 0.16), "Wood_Dark", loc=(0, 0, 1.30), bevel=0.008)
    a.add(kit._arc_bm(0.055, 0.014, R(180), 7), "Wood_Dark",
          loc=(0, 0, 1.30), rot=(0, R(-90), 0), detail=True)
    a.box((0.06, 0.05, 0.12), "Metal_Iron", loc=(0, 0, 0.08), bevel=0.005)
    a.taper(0.24, 0.05, 0.17, 0.05, 0.30, "Metal_Steel", loc=(0, -0.01, -0.09),
            rot=(R(6), 0, 0), bevel=0.008)


def axe(a):
    kit.handle(a, length=0.82, radius=0.021, origin=(0, 0, 0.41),
               mat="Wood_Warm", taper=1.14)
    a.box((0.055, 0.10, 0.16), "Metal_Iron", loc=(0, 0.01, 0.80), bevel=0.006)
    a.prism([(-0.05, -0.075), (0.05, -0.075), (0.13, 0.02), (0.05, 0.10),
             (-0.05, 0.10)], 0.045, "Metal_Steel", loc=(0, 0.06, 0.80),
            axis="X", bevel=0.006)


def scythe(a):
    kit.handle(a, length=1.62, radius=0.024, origin=(0, 0, 0.80), mat="Wood_Warm")
    for z, yaw in ((0.55, R(0)), (1.05, R(180))):
        a.cyl(0.017, 0.19, "Wood_Dark", loc=(math.cos(yaw) * 0.10, 0, z),
              rot=(0, R(90), yaw), segments=7, bevel=0.004, detail=True)
    prev = (0.0, 0.0, 1.60)
    for i in range(7):
        t = (i + 1) / 7
        p = (0.02 + 0.85 * math.sin(t * R(78)), -0.30 * t * t, 1.60 - 0.10 * t)
        seg = math.dist(prev, p)
        mid = tuple((prev[k] + p[k]) / 2 for k in range(3))
        a.box((seg * 1.10, 0.055 - 0.030 * t, 0.016), "Metal_Steel", loc=mid,
              rot=(0, 0, math.atan2(p[1] - prev[1], p[0] - prev[0])),
              bevel=0.004)
        prev = p


def sickle(a):
    kit.handle(a, length=0.30, radius=0.020, origin=(0, 0, 0.15),
               mat="Wood_Warm", grip=True)
    prev = (0.0, 0.0, 0.30)
    for i in range(6):
        t = (i + 1) / 6
        ang = R(20) + R(150) * t
        p = (0.26 * math.cos(ang) + 0.24, 0.0, 0.34 + 0.26 * math.sin(ang))
        seg = math.dist(prev, p)
        mid = tuple((prev[k] + p[k]) / 2 for k in range(3))
        a.box((seg * 1.14, 0.042 - 0.018 * t, 0.014), "Metal_Steel", loc=mid,
              rot=(0, -math.atan2(p[2] - prev[2], p[0] - prev[0]), 0),
              bevel=0.003)
        prev = p


for tname, fn, lean, notes in (
        ("Hoe_A", hoe, R(26), "Field tool prop"),
        ("Rake_A", rake, R(24), "Field tool prop"),
        ("Pitchfork_A", pitchfork, R(25), "Barn tool prop"),
        ("Shovel_A", shovel, R(23), "Field tool prop"),
        ("Scythe_A", scythe, R(20), "Harvest tool prop"),
):
    a = new(tname, prefix="TOOL", seed=hash(tname) % 9999)
    leaning(a, fn, lean=lean, yaw=R(-18), seed=abs(hash(tname)) % 9999)
    a.collide_cyl(0.14, 1.4, loc=(0.16, 0, 0.7))
    s.emit(a, category="TOOL", family=tname.split("_")[0], xy_tol=0.60,
           tags=("tool", "prop", "placeable"),
           notes=notes + ", authored leaning so it reads as propped against a "
                 "wall or rack. Visible world prop only - the 2D inventory "
                 "icon and in-hand sprite for this tool are unchanged.")

a = new("Axe_A", prefix="TOOL", seed=555)
a.cyl(0.30, 0.34, "Bark_Oak", loc=(0, 0, 0.17), segments=11, bevel=0.014,
      smooth=False)
a.cyl(0.275, 0.04, "Wood_Light", loc=(0, 0, 0.345), segments=11, bevel=0.010)
for i in range(4):
    a.tube(0.06 + i * 0.055, 0.012, 0.012, "Wood_Warm", loc=(0, 0, 0.362),
           segments=11, detail=True)
sub = Asset("_axe", seed=556)
axe(sub)
# Solve the placement so the head (local Z = 0.80) lands in the block's top
# face; the handle then rises out of the wood instead of into it.
_th, _ps, _hz = R(150), R(28), 0.80
_hx = _hz * math.sin(_th) * math.sin(_ps)
_hy = -_hz * math.sin(_th) * math.cos(_ps)
_hzz = _hz * math.cos(_th)
# 0.44 leaves the blade half proud of the cut face; sunk to the
# block top the head disappears into the wood entirely.
a.merge(sub, loc=(-_hx, -_hy, 0.44 - _hzz), rot=(_th, 0, _ps))
a.collide_cyl(0.30, 0.36, loc=(0, 0, 0.18))
s.emit(a, category="TOOL", family="Axe", xy_tol=0.45, tags=("tool", "prop", "placeable"),
       notes="Axe struck into a chopping block; a single placeable group.")

a = new("Sickle_A", prefix="TOOL", seed=557)
leaning(a, sickle, lean=R(88), yaw=R(30), base=(0, 0, 0.012), seed=558)
s.emit(a, category="TOOL", family="Sickle", xy_tol=0.45, tags=("tool", "prop", "placeable"),
       notes="Lying flat on the ground.")

a = new("WateringCan_A", prefix="TOOL", seed=559)
a.lathe([(0.155, 0.0), (0.165, 0.03), (0.160, 0.26), (0.135, 0.32),
         (0.105, 0.34)], "Metal_Steel", segments=14, close_bottom=True)
a.cyl(0.075, 0.05, "Metal_Iron", loc=(0, 0, 0.36), segments=12, bevel=0.006)
a.add(kit._arc_bm(0.11, 0.014, R(170), 8), "Metal_Iron", loc=(0, 0, 0.35),
      rot=(0, R(-90), 0), detail=True)
a.box((0.05, 0.14, 0.05), "Metal_Iron", loc=(0, 0.17, 0.30), rot=(R(28), 0, 0),
      bevel=0.006, detail=True)
a.cyl(0.024, 0.44, "Metal_Steel", loc=(-0.22, 0, 0.28), rot=(0, R(66), 0),
      segments=10, bevel=0.006, radius_top=0.032)
a.cyl(0.072, 0.035, "Metal_Iron", loc=(-0.42, 0, 0.19), rot=(0, R(66), 0),
      segments=12, bevel=0.005, detail=True)
a.collide_cyl(0.18, 0.40, loc=(0, 0, 0.20))
s.emit(a, category="TOOL", family="WateringCan", xy_tol=0.40, tags=("tool", "prop", "placeable"))

a = new("ToolSet_Leaning_A", prefix="TOOL", seed=560)
for i, (fn, x, yaw) in enumerate(((hoe, -0.26, R(-24)), (pitchfork, 0.0, R(6)),
                                  (rake, 0.26, R(28)))):
    leaning(a, fn, lean=R(24), yaw=yaw, base=(x, 0.05, 0.0), seed=600 + i)
a.collide_box((0.9, 0.6, 1.7), loc=(0, 0.2, 0.85))
s.emit(a, category="TOOL", family="ToolSet", xy_tol=0.60, tags=("tool", "cluster"),
       notes="Three tools leaning together; set dressing for barn and shed walls.")

s.save()
print(f"FARM_OK {len(s.roots)}")
