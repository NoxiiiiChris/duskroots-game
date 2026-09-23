"""Build DR_Props.blend: crates, barrels, sacks, stacks, furniture, lighting."""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, kit, modules as M, spec
from dr.core import Asset

R = math.radians
TAU = math.tau
s = build.Session("DR_Props", "PROP")


def new(name, seed=None):
    return Asset(f"DR_PROP_{name}", seed=seed)


# --------------------------------------------------------------- crates ----
def crate(a, *, size=0.62, origin=(0, 0, 0), slats=4, mat_frame="Wood_Dark",
          tones=("Wood_Warm", "Wood_Light", "Wood_Weathered"), lid=True,
          open_top=False, rot=0.0):
    """Slatted crate: corner posts, slat sides and a boarded lid."""
    ox, oy, oz = origin
    p = size * 0.085
    h = size
    sub = Asset(f"_crate{size}", seed=int(size * 1000))
    for sx in (-1, 1):
        for sy in (-1, 1):
            sub.box((p, p, h), mat_frame,
                    loc=(sx * (size / 2 - p / 2), sy * (size / 2 - p / 2), h / 2),
                    bevel=0.008)
    sw = (h - p) / slats
    for i in range(slats):
        z = p * 0.5 + sw * (i + 0.5)
        t = tones[i % len(tones)]
        for sy in (-1, 1):
            sub.box((size - p * 2, p * 0.7, sw * 0.86), t,
                    loc=(0, sy * (size / 2 - p * 0.35), z), bevel=0.006)
        for sx in (-1, 1):
            sub.box((p * 0.7, size - p * 2, sw * 0.86), t,
                    loc=(sx * (size / 2 - p * 0.35), 0, z), bevel=0.006)
    sub.box((size, size, p * 0.8), mat_frame, loc=(0, 0, p * 0.4), bevel=0.008)
    if lid and not open_top:
        for i in range(3):
            sub.box((size * 0.99, size / 3 * 0.94, p * 0.9),
                    tones[i % len(tones)],
                    loc=(0, -size / 2 + size / 3 * (i + 0.5), h + p * 0.35),
                    bevel=0.008)
        kit.peg_row(sub, count=2, spacing=size * 0.6,
                    origin=(0, 0, h + p * 0.8), radius=0.011, depth=0.02,
                    rot=(0, 0, 0))
    if open_top:
        for i in range(5):
            sub.box((size * 0.72, size * 0.18, 0.05), "Hay_Gold",
                    loc=(sub.j(0.08), sub.j(0.10), h - 0.02),
                    rot=(0, sub.j(R(8)), sub.j(TAU)), bevel=0.012, detail=True)
    a.merge(sub, loc=origin, rot=(0, 0, rot))
    return h


a = new("Crate_A")
crate(a, size=0.62)
a.collide_box((0.64, 0.64, 0.68), loc=(0, 0, 0.34))
s.emit(a, family="Crate", tags=("container", "storage", "placeable"),
       notes="World prop. The 2D inventory icon for any stored item is "
             "unaffected by this mesh.")

a = new("Crate_Open_A")
crate(a, size=0.62, open_top=True)
a.collide_box((0.64, 0.64, 0.66), loc=(0, 0, 0.33))
s.emit(a, family="Crate", variant="Open", tags=("container", "storage", "placeable"))

a = new("Crate_Small_A")
crate(a, size=0.40, slats=3)
a.collide_box((0.42, 0.42, 0.44), loc=(0, 0, 0.22))
s.emit(a, family="Crate", variant="Small", tags=("container", "placeable"))

a = new("Crate_Stack_A", seed=31)
crate(a, size=0.62, origin=(0, 0, 0))
crate(a, size=0.62, origin=(0.06, -0.04, 0.685), rot=R(9))
crate(a, size=0.40, slats=3, origin=(-0.10, 0.09, 1.37), rot=R(-14))
a.collide_box((0.8, 0.8, 1.80), loc=(0, 0, 0.90))
s.emit(a, family="Crate", variant="Stack", tags=("container", "cluster"),
       notes="Pre-composed group for quick set dressing.")

# -------------------------------------------------------------- barrels ----
a = new("Barrel_A")
kit.stave_barrel(a, radius=0.27, height=0.78)
a.collide_cyl(0.31, 0.80, loc=(0, 0, 0.40))
s.emit(a, family="Barrel", tags=("container", "storage", "placeable"))

a = new("Barrel_Open_A")
kit.stave_barrel(a, radius=0.27, height=0.70, open_top=True)
a.cyl(0.245, 0.05, "Water_Trough", loc=(0, 0, 0.56), segments=16, bevel=0.006)
a.collide_cyl(0.31, 0.72, loc=(0, 0, 0.36))
s.emit(a, family="Barrel", variant="Open", tags=("container", "water", "placeable"),
       notes="Water surface is a separate translucent disc; Godot may swap it "
             "for the project's water shader material.")

a = new("Barrel_Small_A")
kit.stave_barrel(a, radius=0.19, height=0.46, staves=12,
                 hoops=(0.16, 0.84))
a.collide_cyl(0.22, 0.48, loc=(0, 0, 0.24))
s.emit(a, family="Barrel", variant="Small", tags=("container", "placeable"))

a = new("Barrel_Stack_A", seed=42)
kit.stave_barrel(a, radius=0.27, height=0.78, origin=(-0.30, 0.06, 0))
kit.stave_barrel(a, radius=0.27, height=0.78, origin=(0.30, -0.06, 0))
b = Asset("_lying", seed=9)
kit.stave_barrel(b, radius=0.27, height=0.78)
a.merge(b, loc=(0.0, 0.0, 1.06), rot=(R(90), 0, R(14)))
a.collide_box((1.2, 0.8, 1.35), loc=(0, 0, 0.68))
s.emit(a, family="Barrel", variant="Stack", tags=("container", "cluster"))

# ---------------------------------------------------------------- sacks ----
a = new("Sack_A")
kit.sack(a, radius=0.21, height=0.50)
a.collide_cyl(0.23, 0.50, loc=(0, 0, 0.25))
s.emit(a, family="Sack", tags=("container", "grain", "placeable"))

a = new("Sack_Pile_A", seed=55)
kit.sack(a, radius=0.21, height=0.48, origin=(-0.20, 0.06, 0))
kit.sack(a, radius=0.19, height=0.44, origin=(0.22, -0.08, 0))
b = Asset("_lying_sack", seed=12)
kit.sack(b, radius=0.20, height=0.46, tied=True)
a.merge(b, loc=(0.02, 0.10, 0.60), rot=(R(84), 0, R(28)))
a.collide_box((0.75, 0.62, 0.80), loc=(0, 0, 0.40))
s.emit(a, family="Sack", variant="Pile", tags=("container", "grain", "cluster"))

# ------------------------------------------------------------- firewood ----
a = new("WoodPile_A", seed=66)
for row in range(4):
    z = 0.11 + row * 0.21
    n = 6 - (row // 3)
    for i in range(n):
        y = -0.55 + 1.10 * (i + 0.5) / n
        a.cyl(0.10 + a.j(0.014), 1.35, ("Wood_Warm", "Wood_Light",
                                        "Bark_Oak", "Wood_Weathered")[(row + i) % 4],
              loc=(a.j(0.02), y + a.j(0.012), z), rot=(0, R(90), a.j(R(1.5))),
              segments=8, bevel=0.0)
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.09, 0.09, 0.98), "Wood_Dark",
              loc=(sx * 0.72, sy * 0.60, 0.49), rot=(0, sx * R(3), 0),
              bevel=0.008, detail=True)
a.collide_box((1.5, 1.3, 0.98), loc=(0, 0, 0.49))
s.emit(a, family="WoodPile", tags=("firewood", "storage", "placeable"),
       notes="Stacked cordwood between four stakes.")

a = new("WoodPile_B", seed=77)
for i in range(16):
    ang = TAU * a.rng.random()
    rr = 0.34 * math.sqrt(a.rng.random())
    z = 0.06 + (i // 6) * 0.11
    a.cyl(0.065 + a.j(0.014), 0.34, ("Wood_Light", "Bark_Oak", "Wood_Warm")[i % 3],
          loc=(math.cos(ang) * rr, math.sin(ang) * rr, z),
          rot=(a.j(R(14)), R(90) + a.j(R(10)), a.rng.uniform(0, TAU)),
          segments=7, bevel=0.0)
a.collide_cyl(0.44, 0.36, loc=(0, 0, 0.18))
s.emit(a, family="WoodPile", variant="Loose", tags=("firewood", "cluster"))

a = new("LogStack_A", seed=88)
for row, n in ((0, 4), (1, 3), (2, 2), (3, 1)):
    z = 0.19 + row * 0.34
    for i in range(n):
        x = -(n - 1) * 0.18 + 0.36 * i
        a.cyl(0.175, 2.10, ("Bark_Oak", "Bark_Pine", "Wood_Warm")[(row + i) % 3],
              loc=(x, a.j(0.03), z), rot=(R(90), 0, a.j(R(1.2))), segments=9,
              bevel=0.0)
        a.cyl(0.155, 0.03, "Wood_Light", loc=(x, -1.05, z), rot=(R(90), 0, 0),
              segments=9, bevel=0.0, detail=True)
a.collide_box((1.5, 2.1, 1.30), loc=(0, 0, 0.65))
s.emit(a, family="LogStack", tags=("timber", "cluster", "placeable"))

# ------------------------------------------------------------------ hay ----
a = new("HayBale_Round_A")
a.cyl(0.55, 1.05, "Hay_Gold", loc=(0, 0, 0.55), rot=(0, R(90), 0),
      segments=16, bevel=0.05)
for i in range(9):
    f = (i + 0.5) / 9
    a.tube(0.565, 0.05, 0.02, "Hay_Gold",
           loc=(-0.50 + 1.0 * f, 0, 0.55), rot=(0, R(90), 0), segments=16,
           detail=True)
for sx in (-1, 1):
    for k in range(3):
        a.tube(0.30 + k * 0.12, 0.03, 0.012, "Rope",
               loc=(sx * 0.52, 0, 0.55), rot=(0, R(90), 0), segments=14,
               detail=True)
a.collide_cyl(0.56, 1.05, loc=(0, 0, 0.55))
s.emit(a, family="HayBale", variant="Round", tags=("farm", "hay", "placeable"))

a = new("HayBale_Square_A")
a.box((0.95, 0.52, 0.48), "Hay_Gold", loc=(0, 0, 0.24), bevel=0.05,
      segments=2)
for i in range(7):
    a.box((0.96, 0.06, 0.50), "Hay_Gold",
          loc=(0, -0.22 + 0.44 * i / 6, 0.24 + a.j(0.012)), bevel=0.02,
          detail=True)
for x in (-0.26, 0.26):
    a.box((0.026, 0.545, 0.505), "Rope", loc=(x, 0, 0.24), bevel=0.008,
          detail=True)
a.collide_box((0.96, 0.54, 0.50), loc=(0, 0, 0.25))
s.emit(a, family="HayBale", variant="Square", tags=("farm", "hay", "placeable"))

a = new("HayBale_Stack_A", seed=99)
for i, (x, y, z, rz) in enumerate([(-0.50, 0, 0, 0), (0.50, 0, 0, 0),
                                   (-0.50, 0, 0.50, R(90)), (0.50, 0, 0.50, R(90)),
                                   (0.0, 0, 1.00, R(12))]):
    b = Asset(f"_bale{i}", seed=100 + i)
    b.box((0.95, 0.52, 0.48), "Hay_Gold", loc=(0, 0, 0.24), bevel=0.05,
          segments=2)
    for x2 in (-0.26, 0.26):
        b.box((0.026, 0.545, 0.505), "Rope", loc=(x2, 0, 0.24), bevel=0.008)
    a.merge(b, loc=(x, y, z), rot=(0, 0, rz))
a.collide_box((1.55, 1.10, 1.50), loc=(0, 0, 0.75))
s.emit(a, family="HayBale", variant="Stack", tags=("farm", "hay", "cluster"))

# ------------------------------------------------------------- vessels -----
a = new("Bucket_A")
kit.bucket(a, radius=0.15, height=0.24)
a.collide_cyl(0.16, 0.26, loc=(0, 0, 0.13))
s.emit(a, family="Bucket", tags=("container", "tool", "placeable"))

a = new("Basket_A")
kit.basket(a, radius=0.20, height=0.22)
a.collide_cyl(0.21, 0.24, loc=(0, 0, 0.12))
s.emit(a, family="Basket", tags=("container", "placeable"))

a = new("Basket_Produce_A", seed=111)
kit.basket(a, radius=0.22, height=0.22, handle=False)
for i in range(11):
    ang = TAU * a.rng.random()
    rr = 0.15 * math.sqrt(a.rng.random())
    a.ico(0.058 + a.j(0.010), ("Fruit_Red", "Leaf_Green_Light", "Hay_Gold")[i % 3],
          loc=(math.cos(ang) * rr, math.sin(ang) * rr, 0.23 + a.j(0.02)),
          subdiv=1, scale=(1.0, 1.0, 0.85), rot=(0, 0, a.rng.uniform(0, TAU)),
          detail=True)
a.collide_cyl(0.23, 0.26, loc=(0, 0, 0.13))
s.emit(a, family="Basket", variant="Produce", tags=("container", "market", "placeable"),
       notes="Generic produce shapes only; specific crops stay 2D sprites.")

a = new("ClayPot_A")
kit.clay_pot(a, radius=0.17, height=0.30)
a.collide_cyl(0.18, 0.30, loc=(0, 0, 0.15))
s.emit(a, family="ClayPot", tags=("container", "decoration", "placeable"))

a = new("PlanterBox_A", seed=122)
PW, PD, PH = 1.05, 0.42, 0.36
a.box((PW - 0.16, PD - 0.14, PH - 0.10), "Soil_Dark", loc=(0, 0, (PH - 0.10) / 2),
      bevel=0.010)
for sy in (-1, 1):
    kit.plank_panel(a, width=PW, height=PH, thickness=0.055, plank_w=0.115,
                    origin=(0, sy * (PD / 2), 0.0), ledger=False,
                    vertical=False, gap=0.014,
                    tones=("Wood_Warm", "Wood_Light", "Wood_Weathered"))
side = Asset("_plside", seed=123)
kit.plank_panel(side, width=PD, height=PH, thickness=0.055, plank_w=0.115,
                ledger=False, vertical=False, gap=0.014,
                tones=("Wood_Light", "Wood_Warm"))
for sx in (-1, 1):
    a.merge(side, loc=(sx * (PW / 2), 0, 0.0), rot=(0, 0, R(90)))
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.075, 0.075, PH + 0.09), "Wood_Dark",
              loc=(sx * (PW / 2 - 0.01), sy * (PD / 2 - 0.01), (PH + 0.09) / 2),
              bevel=0.008)
a.box((PW - 0.14, PD - 0.12, 0.05), "Soil_Dark", loc=(0, 0, PH - 0.045),
      bevel=0.010)
for i in range(3):
    a.box((PW - 0.26, 0.09, 0.045), "Soil_Dark",
          loc=(0, -0.10 + 0.10 * i, PH - 0.015), bevel=0.012, detail=True)
a.collide_box((PW + 0.02, PD + 0.02, PH), loc=(0, 0, PH / 2))
s.emit(a, family="PlanterBox", tags=("farm", "decoration", "placeable"),
       notes="Boarded planter with tilled soil rows. Any planted crop remains "
             "a 2D sprite placed by the Godot side.")

# ------------------------------------------------------------ furniture ----
a = new("BenchWood_A")
for i in range(2):
    a.box((1.55, 0.19, 0.055), ("Wood_Warm", "Wood_Light")[i],
          loc=(0, -0.10 + 0.21 * i, 0.44), bevel=0.008)
for sx in (-1, 1):
    a.box((0.09, 0.42, 0.42), "Wood_Dark", loc=(sx * 0.62, 0, 0.21),
          bevel=0.010)
    a.box((0.07, 0.34, 0.07), "Wood_Dark", loc=(sx * 0.62, 0, 0.16),
          bevel=0.006, detail=True)
a.box((1.30, 0.06, 0.07), "Wood_Dark", loc=(0, 0, 0.16), bevel=0.006)
a.collide_box((1.56, 0.44, 0.48), loc=(0, 0, 0.24))
s.emit(a, family="Bench", tags=("furniture", "placeable"))

a = new("TableWood_A")
for i in range(4):
    a.box((1.42, 0.28, 0.055), ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3],
          loc=(0, -0.435 + 0.29 * i, 0.75), bevel=0.008)
a.box((1.46, 1.22, 0.06), "Wood_Dark", loc=(0, 0, 0.70), bevel=0.008)
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.10, 0.10, 0.70), "Wood_Dark",
              loc=(sx * 0.62, sy * 0.50, 0.35), bevel=0.010)
for sx in (-1, 1):
    a.box((0.07, 0.94, 0.07), "Wood_Dark", loc=(sx * 0.62, 0, 0.20),
          bevel=0.006, detail=True)
a.collide_box((1.46, 1.24, 0.79), loc=(0, 0, 0.40))
s.emit(a, family="Table", tags=("furniture", "placeable"))

a = new("Stool_A")
a.cyl(0.17, 0.055, "Wood_Warm", loc=(0, 0, 0.44), segments=12, bevel=0.010)
for i in range(3):
    ang = TAU * i / 3
    a.cyl(0.028, 0.44, "Wood_Dark",
          loc=(math.cos(ang) * 0.11, math.sin(ang) * 0.11, 0.22),
          rot=(math.cos(ang + R(90)) * R(7), math.sin(ang) * R(7), 0),
          segments=8, bevel=0.005)
a.collide_cyl(0.18, 0.46, loc=(0, 0, 0.23))
s.emit(a, family="Stool", tags=("furniture", "placeable"))

a = new("Shelf_A", seed=133)
for sx in (-1, 1):
    a.box((0.07, 0.34, 1.62), "Wood_Dark", loc=(sx * 0.52, 0, 0.81),
          bevel=0.008)
for i in range(4):
    z = 0.24 + i * 0.42
    a.box((1.04, 0.34, 0.045), ("Wood_Warm", "Wood_Light")[i % 2],
          loc=(0, 0, z), bevel=0.008)
    a.box((1.04, 0.035, 0.07), "Wood_Dark", loc=(0, -0.17, z - 0.02),
          bevel=0.005, detail=True)
kit.plank_panel(a, width=1.04, height=1.60, thickness=0.03, plank_w=0.26,
                origin=(0, 0.16, 0.02), ledger=False)
for i, (x, z) in enumerate([(-0.30, 0.30), (0.10, 0.30), (0.34, 0.72),
                            (-0.34, 1.14), (0.02, 1.14)]):
    if i % 2:
        kit.clay_pot(a, radius=0.075, height=0.14, origin=(x, 0.02, z))
    else:
        a.box((0.15, 0.15, 0.15), ("Wood_Light", "Burlap")[i % 2],
              loc=(x, 0.02, z + 0.075), rot=(0, 0, a.j(R(12))), bevel=0.010,
              detail=True)
a.collide_box((1.10, 0.36, 1.64), loc=(0, 0, 0.82))
s.emit(a, family="Shelf", tags=("furniture", "storage", "placeable"))

a = new("Workbench_A", seed=144)
a.box((1.79, 0.72, 0.09), "Wood_Warm", loc=(0, 0, 0.855), bevel=0.010)
for i in range(3):
    a.box((1.85, 0.23, 0.09), ("Wood_Light", "Wood_Warm", "Wood_Weathered")[i],
          loc=(0, -0.24 + 0.24 * i, 0.865), bevel=0.008)
for sx in (-1, 1):
    for sy in (-1, 1):
        a.box((0.12, 0.12, 0.82), "Wood_Dark",
              loc=(sx * 0.82, sy * 0.28, 0.41), bevel=0.010)
    a.box((0.09, 0.62, 0.09), "Wood_Dark", loc=(sx * 0.82, 0, 0.24),
          bevel=0.006)
a.box((1.60, 0.09, 0.09), "Wood_Dark", loc=(0, 0, 0.24), bevel=0.006)
a.box((0.34, 0.20, 0.20), "Metal_Iron", loc=(0.70, -0.40, 0.80), bevel=0.012)
a.cyl(0.030, 0.34, "Metal_Steel", loc=(0.70, -0.52, 0.80), rot=(R(90), 0, 0),
      segments=8, bevel=0.005)
a.box((0.10, 0.10, 0.10), "Wood_Dark", loc=(0.70, -0.70, 0.80), bevel=0.008)
for i in range(5):
    a.box((0.05, 0.05, 0.20), "Wood_Light",
          loc=(-0.70 + 0.07 * i, 0.26, 1.00), rot=(a.j(R(8)), a.j(R(8)), 0),
          bevel=0.004, detail=True)
a.collide_box((1.86, 0.76, 0.92), loc=(0, 0, 0.46))
s.emit(a, family="Workbench", tags=("station", "crafting", "placeable"),
       notes="Visual station only; crafting logic and its UI stay 2D/GDScript.")

a = new("Anvil_A")
a.box((0.62, 0.30, 0.11), "Metal_Iron", loc=(0, 0, 0.62), bevel=0.014)
a.taper(0.34, 0.24, 0.20, 0.16, 0.16, "Metal_Iron", loc=(0, 0, 0.50),
        bevel=0.012)
a.taper(0.26, 0.20, 0.40, 0.28, 0.14, "Metal_Iron", loc=(0, 0, 0.39),
        bevel=0.012)
a.prism([(0.0, -0.09), (0.30, -0.03), (0.30, 0.03), (0.0, 0.09)], 0.10,
        "Metal_Iron", loc=(0.24, 0, 0.612), axis="Z", bevel=0.010)
for i in range(3):
    a.cyl(0.30 - i * 0.02, 0.11, "Wood_Dark", loc=(0, 0, 0.055 + i * 0.11),
          segments=10, bevel=0.010)
a.collide_box((0.76, 0.34, 0.68), loc=(0.06, 0, 0.34))
s.emit(a, family="Anvil", tags=("station", "crafting", "placeable"))

a = new("Ladder_A")
for sx in (-1, 1):
    a.box((0.07, 0.05, 2.55), "Wood_Warm", loc=(sx * 0.21, 0, 1.27),
          bevel=0.008)
for i in range(8):
    a.cyl(0.026, 0.42, "Wood_Light", loc=(0, 0, 0.22 + i * 0.30),
          rot=(0, R(90), 0), segments=8, bevel=0.005)
a.collide_box((0.50, 0.10, 2.55), loc=(0, 0, 1.27))
s.emit(a, family="Ladder", tags=("prop", "placeable"))

# -------------------------------------------------------------- lighting ---
a = new("LanternPost_A")
a.box((0.30, 0.30, 0.10), "Stone_Grey", loc=(0, 0, 0.05), bevel=0.014)
a.taper(0.14, 0.14, 0.10, 0.10, 2.15, "Wood_Dark", loc=(0, 0, 1.13),
        bevel=0.010)
a.box((0.07, 0.34, 0.07), "Metal_Iron", loc=(0, -0.17, 2.14), bevel=0.006)
a.box((0.06, 0.20, 0.20), "Metal_Iron", loc=(0, -0.09, 2.02),
      rot=(R(45), 0, 0), bevel=0.005, detail=True)
kit.lantern_head(a, origin=(0, -0.30, 1.72), size=0.15)
a.collide_cyl(0.10, 2.20, loc=(0, 0, 1.10))
s.emit(a, family="Lantern", variant="Post", tags=("lighting", "placeable"),
       notes="Emissive DR_MAT_Lamp_Glow marks the flame; Godot should add its "
             "own OmniLight3D rather than relying on emission alone.")

a = new("Lantern_Hanging_A")
a.cyl(0.020, 0.42, "Metal_Iron", loc=(0, 0, 0.79), segments=8, bevel=0.0)
kit.lantern_head(a, origin=(0, 0, 0.10), size=0.15)
s.emit(a, family="Lantern", variant="Hanging", tags=("lighting", "placeable"),
       pivot=spec.PIVOT_HANG_TOP,
       notes="Pivot at the hook top; the lantern hangs below its mount.")

a = new("Lantern_Table_A")
kit.lantern_head(a, origin=(0, 0, 0.02), size=0.12)
a.collide_cyl(0.07, 0.32, loc=(0, 0, 0.16))
s.emit(a, family="Lantern", variant="Table", tags=("lighting", "placeable"))

# ---------------------------------------------------------------- signs ----
a = new("SignPost_A")
a.box((0.30, 0.30, 0.10), "Stone_Grey", loc=(0, 0, 0.05), bevel=0.014)
a.taper(0.13, 0.13, 0.11, 0.11, 1.75, "Wood_Dark", loc=(0, 0, 0.92),
        bevel=0.010)
kit.sign_board(a, width=0.95, height=0.44, origin=(0, -0.05, 1.52), planks=2)
a.box((0.99, 0.05, 0.06), "Wood_Dark", loc=(0, -0.05, 1.76), bevel=0.006)
for sx in (-1, 1):
    a.box((0.30, 0.05, 0.06), "Wood_Dark", loc=(sx * 0.18, -0.05, 1.24),
          rot=(0, sx * R(38), 0), bevel=0.005, detail=True)
a.collide_cyl(0.09, 1.80, loc=(0, 0, 0.90))
s.emit(a, family="Sign", variant="Post", xy_tol=0.4, tags=("signage", "placeable"),
       notes="Blank board face for a Godot-side 2D label or decal.")

a = new("Sign_Hanging_A")
a.box((0.10, 0.10, 2.30), "Wood_Dark", loc=(0, 0, 1.15), bevel=0.010)
a.box((0.08, 0.72, 0.10), "Wood_Dark", loc=(0, -0.34, 2.24), bevel=0.008)
a.box((0.07, 0.26, 0.26), "Wood_Dark", loc=(0, -0.15, 2.08),
      rot=(R(45), 0, 0), bevel=0.006, detail=True)
for sx in (-1, 1):
    kit.rope_line(a, start=(0, -0.34 + sx * 0.22, 2.18),
                  end=(0, -0.34 + sx * 0.22, 1.94), radius=0.011)
kit.sign_board(a, width=0.70, height=0.46, origin=(0, -0.34, 1.70), planks=2,
               mat="Wood_Light")
a.collide_cyl(0.08, 2.30, loc=(0, 0, 1.15))
s.emit(a, family="Sign", variant="Hanging", xy_tol=0.4,
       tags=("signage", "placeable"),
       notes="Post at the origin; the board projects toward -Y.")

a = new("Rack_Tool_A", seed=155)
for sx in (-1, 1):
    a.box((0.08, 0.16, 1.55), "Wood_Dark", loc=(sx * 0.60, 0, 0.78),
          bevel=0.008)
for z in (0.42, 1.42):
    a.box((1.16, 0.09, 0.09), "Wood_Warm", loc=(0, 0, z), bevel=0.008)
for i in range(5):
    x = -0.48 + 0.24 * i
    a.cyl(0.020, 0.20, "Wood_Light", loc=(x, -0.10, 1.30), rot=(R(90), 0, 0),
          segments=7, bevel=0.004, detail=True)
a.collide_box((1.30, 0.20, 1.58), loc=(0, 0, 0.79))
s.emit(a, family="Rack", variant="Tool", tags=("storage", "station", "placeable"),
       notes="Pairs with the DR_TOOL props; hooks are at Z=1.30.")

s.save()
print(f"PROPS_OK {len(s.roots)}")
