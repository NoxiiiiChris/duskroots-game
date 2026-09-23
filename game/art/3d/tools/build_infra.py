"""Build DR_Infra.blend: fences, gates, paths, bridges and steps.

Linear pieces are authored on the 2 m grid with their post on the left seam
only, so a tiled run yields exactly one post per joint.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, kit, modules as M, spec
from dr.core import Asset

R = math.radians
MW = spec.MOD_W
s = build.Session("DR_Infra", "INF")


def new(name, seed=None):
    return Asset(f"DR_INF_{name}", seed=seed)


def fence_post(a, *, x=0.0, y=0.0, height=1.05, section=0.11, mat="Wood_Warm",
               cap=True, stone=True, lean=0.02):
    a.taper(section, section, section * 0.86, section * 0.86, height, mat,
            loc=(x, y, height / 2), rot=(a.j(lean), a.j(lean), 0),
            bevel=0.010)
    if cap:
        a.taper(section * 1.16, section * 1.16, section * 0.5, section * 0.5,
                0.06, "Wood_Dark", loc=(x, y, height + 0.02), bevel=0.008,
                detail=True)
    if stone:
        a.box((section * 1.5, section * 1.5, 0.06), "Stone_Grey",
              loc=(x, y, 0.03), rot=(0, 0, a.j(R(8))), bevel=0.010, detail=True)


def rails(a, *, length=MW, heights=(0.42, 0.86), width=0.13, thickness=0.035,
          tones=("Wood_Warm", "Wood_Light", "Wood_Weathered"), y=0.0,
          nails=True):
    for i, h in enumerate(heights):
        a.box((length * 1.005, thickness, width), tones[i % len(tones)],
              loc=(0, y + a.j(0.008), h + a.j(0.010)),
              rot=(a.j(R(0.8)), 0, 0), bevel=0.008)
        if nails:
            kit.peg_row(a, count=2, spacing=length * 0.94,
                        origin=(0, y - thickness * 0.9, h), radius=0.010,
                        depth=0.02, mat="Metal_Iron")


# ------------------------------------------------------------- fences ------
a = new("FenceWood_A")
fence_post(a, x=-MW / 2)
rails(a)
a.collide_box((MW, 0.14, 1.05), loc=(0, 0, 0.52))
s.emit(a, family="FenceWood", grid=[MW, 0.2, 1.1], tags=("fence", "modular"),
       notes="Post sits on the left seam; tiling at 2 m gives one post per joint.")

a = new("FenceWood_Post_A")
fence_post(a, height=1.12, section=0.13)
a.collide_box((0.2, 0.2, 1.12), loc=(0, 0, 0.56))
s.emit(a, family="FenceWood", variant="Post", grid=[0.2, 0.2, 1.18],
       tags=("fence", "modular"), notes="End cap / run terminator.")

a = new("FenceWood_Corner_A")
fence_post(a, height=1.12, section=0.14)
for yaw in (0.0, R(90)):
    sub = Asset("_r", seed=7)
    rails(sub, length=0.45, nails=False)
    a.merge(sub, loc=(0.225 * math.cos(yaw), 0.225 * math.sin(yaw), 0),
            rot=(0, 0, yaw))
a.collide_box((0.24, 0.24, 1.12), loc=(0, 0, 0.56))
s.emit(a, family="FenceWood", variant="Corner", grid=[0.7, 0.7, 1.18],
       tags=("fence", "modular"))

a = new("FenceGate_A")
for sx in (-1, 1):
    fence_post(a, x=sx * (MW / 2 - 0.02), height=1.30, section=0.15)
gw = MW - 0.34
kit.plank_panel(a, width=gw, height=1.00, thickness=0.045, plank_w=0.17,
                origin=(0.02, 0, 0.16), ledger=False,
                tones=("Wood_Light", "Wood_Warm", "Wood_Weathered"))
for zf in (0.20, 0.86):
    a.box((gw * 0.97, 0.05, 0.09), "Wood_Dark",
          loc=(0.02, -0.045, 0.16 + 1.00 * zf), bevel=0.008)
dlen = math.hypot(gw * 0.92, 0.72)
a.box((dlen, 0.045, 0.085), "Wood_Dark", loc=(0.02, -0.045, 0.66),
      rot=(0, -math.atan2(0.72, gw * 0.92), 0), bevel=0.008)
for zf in (0.24, 0.82):
    kit.hinge(a, origin=(-gw / 2 + 0.02, -0.09, 0.16 + zf), length=0.26)
kit.latch(a, origin=(gw / 2 - 0.10, -0.10, 0.70))
a.collide_box((MW, 0.16, 1.30), loc=(0, 0, 0.65))
s.emit(a, family="FenceGate", grid=[MW, 0.2, 1.36], tags=("fence", "gate", "modular"),
       notes="Closed leaf. Godot may re-parent the leaf node to animate opening.")

a = new("FenceRail_A")
fence_post(a, x=-MW / 2, height=1.24, section=0.15, mat="Wood_Weathered")
rails(a, heights=(0.52, 0.98), width=0.17, thickness=0.055,
      tones=("Wood_Weathered", "Wood_Warm"))
a.collide_box((MW, 0.16, 1.24), loc=(0, 0, 0.62))
s.emit(a, family="FenceRail", grid=[MW, 0.2, 1.30], tags=("fence", "paddock", "modular"),
       notes="Heavier paddock rail for animal enclosures.")

a = new("FencePicket_A")
fence_post(a, x=-MW / 2, height=0.82, section=0.10, mat="Wood_Light")
rails(a, heights=(0.28, 0.62), width=0.09, thickness=0.03,
      tones=("Wood_Light",), nails=False)
n = 9
for i in range(n):
    x = -MW / 2 + MW * (i + 0.5) / n
    h = 0.78 + a.j(0.02)
    a.box((0.075, 0.026, h), "Wood_Light", loc=(x, 0.03, h / 2),
          rot=(0, 0, a.j(R(1.5))), bevel=0.006)
    a.prism([(-0.038, 0), (0.038, 0), (0, 0.07)], 0.026, "Wood_Light",
            loc=(x, 0.03, h), axis="Y", bevel=0.005, detail=True)
a.collide_box((MW, 0.12, 0.85), loc=(0, 0, 0.42))
s.emit(a, family="FencePicket", grid=[MW, 0.14, 0.9],
       tags=("fence", "garden", "modular"))

a = new("FenceStone_A")
kit.stone_course(a, width=MW, height=0.92, depth=0.34, origin=(0, 0, 0),
                 course_h=0.30, mat="Stone_Grey")
a.box((MW, 0.30, 0.86), "Stone_Dark", loc=(0, 0, 0.43), bevel=0.014)
for i in range(int(MW / 0.42)):
    x = -MW / 2 + 0.42 * (i + 0.5)
    a.box((0.40, 0.42, 0.10), "Stone_Warm", loc=(x, 0, 0.94),
          rot=(0, 0, a.j(R(3))), bevel=0.016)
a.collide_box((MW, 0.42, 1.0), loc=(0, 0, 0.5))
s.emit(a, family="FenceStone", grid=[MW, 0.42, 1.0], tags=("fence", "stone", "modular"))

# --------------------------------------------------------------- paths -----
def flagstones(a, *, size=MW, arms=("N", "S", "E", "W"), mat="Stone_Warm",
               tones=None):
    """Irregular flagstone tile. Stones sit just proud of the ground plane."""
    tones = tones or ("Stone_Warm", "Stone_Grey", "Stone_Dark", "Stone_Warm")
    # Packed-earth bed, kept thin and inset so neighbouring tiles blend.
    a.box((size * 0.995, size * 0.995, 0.07), "Soil_Dark", loc=(0, 0, -0.045),
          bevel=0.0)
    half = size / 2
    n = max(2, round(size / 0.34))       # exact fit: the grid fills the cell
    step = size / n
    band = half * 0.80                   # arm half-width
    for iy in range(n):
        for ix in range(n):
            cx = -half + step * (ix + 0.5)
            cy = -half + step * (iy + 0.5)
            keep = abs(cx) < band * 0.62 and abs(cy) < band * 0.62
            if "N" in arms and cy > 0 and abs(cx) < band:
                keep = True
            if "S" in arms and cy < 0 and abs(cx) < band:
                keep = True
            if "E" in arms and cx > 0 and abs(cy) < band:
                keep = True
            if "W" in arms and cx < 0 and abs(cy) < band:
                keep = True
            if not keep:
                continue
            w = step * a.rng.uniform(0.74, 0.96)
            d = step * a.rng.uniform(0.74, 0.96)
            a.box((w, d, 0.075 + a.j(0.012)),
                  tones[(ix * 3 + iy * 5) % len(tones)],
                  loc=(cx + a.j(step * 0.10), cy + a.j(step * 0.10),
                       a.j(0.006)),
                  rot=(0, 0, a.j(R(7))), bevel=0.012)


for name, arms in (("PathStraight", ("N", "S")), ("PathCorner", ("N", "E")),
                   ("PathCross", ("N", "S", "E", "W")), ("PathEnd", ("N",)),
                   ("PathTee", ("N", "S", "E"))):
    a = new(f"{name}_A", seed=hash(name) % 9999)
    flagstones(a, arms=arms)
    s.emit(a, family=name, grid=[MW, MW, 0.1], pivot=spec.PIVOT_SURFACE,
           tags=("path", "ground", "modular"),
           notes="Ground pivot at the walking surface; stones stand ~4 cm proud. "
                 "Arms point +Y (N), -Y (S), +X (E), -X (W).")

# ------------------------------------------------------------- bridges -----
a = new("BridgeDeck_A")
BW = 1.8
for i in range(9):
    y = -MW / 2 + MW * (i + 0.5) / 9
    a.box((BW, MW / 9 * 0.90, 0.06),
          ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3],
          loc=(0, y, -0.03), rot=(0, a.j(R(0.6)), 0), bevel=0.008)
for sx in (-1, 1):
    a.box((0.13, MW, 0.20), "Wood_Dark",
          loc=(sx * (BW / 2 - 0.08), 0, -0.16), bevel=0.010)
a.box((BW - 0.30, 0.16, 0.16), "Wood_Dark", loc=(0, -MW / 2 + 0.14, -0.14),
      bevel=0.010, detail=True)
a.collide_box((BW, MW, 0.10), loc=(0, 0, -0.05))
s.emit(a, family="BridgeDeck", grid=[BW, MW, 0.26], pivot=spec.PIVOT_SURFACE,
       tags=("bridge", "modular"),
       notes="Walking surface at Z=0; structure hangs below so decks tile flush.")

a = new("BridgeRail_A")
for sx in (-1, 1):
    for i in (0, 1):
        y = -MW / 2 + MW * i
        a.taper(0.10, 0.10, 0.085, 0.085, 0.92, "Wood_Dark",
                loc=(sx * (BW / 2 - 0.06), y, 0.46), bevel=0.008)
    a.box((0.07, MW, 0.09), "Wood_Warm",
          loc=(sx * (BW / 2 - 0.06), 0, 0.88), bevel=0.008)
    a.box((0.055, MW, 0.07), "Wood_Light",
          loc=(sx * (BW / 2 - 0.06), 0, 0.52), bevel=0.006)
    for i in range(4):
        y = -MW / 2 + MW * (i + 0.5) / 4
        a.box((0.045, 0.045, 0.34), "Wood_Warm",
              loc=(sx * (BW / 2 - 0.06), y, 0.70), bevel=0.005, detail=True)
a.collide_box((0.12, MW, 0.92), loc=(-(BW / 2 - 0.06), 0, 0.46))
a.collide_box((0.12, MW, 0.92), loc=(BW / 2 - 0.06, 0, 0.46))
s.emit(a, family="BridgeRail", grid=[BW, MW, 0.95], pivot=spec.PIVOT_SURFACE,
       tags=("bridge", "modular"),
       notes="Pairs with BridgeDeck_A at the same origin.")

a = new("BridgeRamp_A")
for i in range(7):
    f = (i + 0.5) / 7
    a.box((BW, 1.4 / 7 * 1.02, 0.07),
          ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3],
          loc=(0, -0.7 + 1.4 * f, -0.035 - 0.26 * (1 - f)),
          rot=(math.atan2(0.26, 1.4), 0, 0), bevel=0.008)
for sx in (-1, 1):
    a.box((0.13, 1.45, 0.20), "Wood_Dark",
          loc=(sx * (BW / 2 - 0.08), 0, -0.30),
          rot=(math.atan2(0.26, 1.4), 0, 0), bevel=0.010)
a.collide_box((BW, 1.45, 0.12), loc=(0, 0, -0.16),
              rot=(math.atan2(0.26, 1.4), 0, 0))
s.emit(a, family="BridgeRamp", grid=[BW, 1.4, 0.4], pivot=spec.PIVOT_SURFACE,
       tags=("bridge", "modular"),
       notes="Bank approach: rises from -0.26 m at -Y to 0 m at +Y.")

a = new("StepsStone_A")
for i in range(4):
    w = 1.55 - i * 0.05
    a.box((w, 0.36, 0.17), ("Stone_Warm", "Stone_Grey")[i % 2],
          loc=(0, -0.36 * i, 0.085 + 0.17 * (3 - i)), rot=(0, 0, a.j(R(1.5))),
          bevel=0.018)
    kit.stone_course(a, width=w, height=0.16, depth=0.10,
                     origin=(0, -0.36 * i - 0.18, 0.17 * (3 - i)),
                     course_h=0.16, mat="Stone_Grey")
a.collide_box((1.55, 1.45, 0.70), loc=(0, -0.54, 0.35))
s.emit(a, family="StepsStone", grid=[1.6, 1.5, 0.7], xy_tol=0.7,
       tags=("path", "stone"),
       notes="Four risers, total 0.68 m: matches Deck_A + Foundation_A heights.")

# ---------------------------------------------------------------- gate -----
a = new("GateArch_A", seed=808)
for sx in (-1, 1):
    a.box((0.26, 0.26, 2.55), "Wood_Dark", loc=(sx * 1.55, 0, 1.28),
          bevel=0.014)
    kit.stone_course(a, width=0.42, height=0.42, depth=0.13,
                     origin=(sx * 1.55, 0, 0.0), course_h=0.22, mat="Stone_Grey")
    a.box((0.44, 0.44, 0.14), "Stone_Warm", loc=(sx * 1.55, 0, 0.42),
          bevel=0.014)
    a.box((0.20, 0.24, 0.55), "Wood_Dark", loc=(sx * 1.24, 0, 2.22),
          rot=(0, sx * R(45), 0), bevel=0.010, detail=True)
a.box((3.44, 0.22, 0.24), "Wood_Dark", loc=(0, 0, 2.62), bevel=0.014)
a.box((3.10, 0.18, 0.12), "Wood_Warm", loc=(0, -0.02, 2.44), bevel=0.010)
kit.sign_board(a, width=1.55, height=0.52, origin=(0, -0.10, 2.02),
               planks=2, mat="Wood_Light", frame_mat="Wood_Dark")
for sx in (-1, 1):
    kit.rope_line(a, start=(sx * 0.72, -0.06, 2.34),
                  end=(sx * 0.30, -0.10, 2.24), radius=0.014)
kit.lantern_head(a, origin=(-1.55, -0.22, 2.30), size=0.14)
a.collide_box((0.3, 0.3, 2.55), loc=(-1.55, 0, 1.28))
a.collide_box((0.3, 0.3, 2.55), loc=(1.55, 0, 1.28))
s.emit(a, family="GateArch", grid=[3.5, 0.4, 2.75], tags=("gate", "landmark"),
       notes="Farm entrance. Sign face is blank geometry; Godot may project a "
             "2D label texture onto it without changing this mesh.")

s.save()
print(f"INFRA_OK {len(s.roots)}")
