"""Build DR_Nature.blend: trees, rocks, stumps, bushes and ground cover.

Trees, rocks and foliage are explicitly 3D under the project art contract
(Documentation/art-direction.md: "terrain, paths, water, rocks, trees, foliage
and environmental landmarks" are 3D). Crops, growth stages and harvestable
plants are NOT in this file - they remain 2D sprite assets.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from dr import build, kit, spec
from dr.core import Asset

R = math.radians
TAU = math.tau
s = build.Session("DR_Nature", "NAT")


def new(name, seed=None):
    return Asset(f"DR_NAT_{name}", seed=seed)


def moss(a, *, origin, radius, count=4, mat="Grass_Moss"):
    """Flat moss patches skirting the base of a rock or trunk.

    Placed on a ring just outside the form's own radius: inside it they are
    swallowed by the stone and only show as coloured specks poking through.
    """
    ox, oy, oz = origin
    for i in range(count):
        ang = TAU * (i + a.rng.random() * 0.6) / count
        rr = radius * a.rng.uniform(0.92, 1.12)
        br = radius * a.rng.uniform(0.24, 0.38)
        a.ico(br, mat,
              loc=(ox + math.cos(ang) * rr, oy + math.sin(ang) * rr,
                   br * 0.22),
              subdiv=1, scale=(1.5, 1.5, 0.26),
              rot=(0, 0, a.rng.uniform(0, TAU)), detail=True)


def broadleaf(a, *, height=5.2, trunk_r=0.24, canopy_r=1.9, mats=None,
              bark="Bark_Oak", branches=4, fruit=None, lean=0.0):
    mats = mats or ("Leaf_Green", "Leaf_Green_Light")
    top = kit.trunk(a, radius=trunk_r, height=height * 0.56, mat=bark,
                    flare=1.6, segments=9, taper=0.52)
    tips = []
    for i in range(branches):
        yaw = TAU * i / branches + a.j(0.5)
        base_z = height * (0.34 + 0.11 * (i % 3))
        p = kit.branch(a, start=(a.j(0.05), a.j(0.05), base_z),
                       length=height * a.rng.uniform(0.24, 0.34), yaw=yaw,
                       pitch=R(a.rng.uniform(38, 62)),
                       radius=trunk_r * a.rng.uniform(0.34, 0.46), mat=bark)
        p = kit.branch(a, start=p, length=height * 0.16, yaw=yaw + a.j(0.6),
                       pitch=R(a.rng.uniform(46, 70)), radius=trunk_r * 0.20,
                       mat=bark, taper=0.4)
        tips.append(p)
    crown_z = height * 0.74
    kit.foliage_mass(a, radius=canopy_r, origin=(0, 0, crown_z), blobs=5,
                     spread=0.62, flatten=0.70, mats=mats, subdiv=1)
    for p in tips:
        kit.foliage_mass(a, radius=canopy_r * 0.52, origin=p, blobs=2,
                         spread=0.5, flatten=0.78, mats=mats, subdiv=1,
                         detail=True)
    if fruit:
        for i in range(12):
            ang = TAU * i / 12 + a.j(0.4)
            rr = canopy_r * a.rng.uniform(0.52, 0.80)
            a.ico(0.105, fruit,
                  loc=(math.cos(ang) * rr, math.sin(ang) * rr,
                       crown_z - canopy_r * a.rng.uniform(0.30, 0.52)),
                  subdiv=1, detail=True)
    return top


# ---------------------------------------------------------------- trees ----
a = new("TreeOak_A", seed=901)
broadleaf(a, height=5.4, trunk_r=0.26, canopy_r=2.0, branches=4)
moss(a, origin=(0, 0, 0.03), radius=0.55, count=5)
a.collide_cyl(0.34, 5.4, loc=(0, 0, 2.7), segments=8)
s.emit(a, family="TreeOak", lod1=0.35, xy_tol=0.8,
       tags=("nature", "tree", "foliage"),
       notes="Faceted canopy blobs read as painted leaf clusters under the "
             "game's directional key light.")

a = new("TreeOak_B", seed=902)
broadleaf(a, height=4.1, trunk_r=0.21, canopy_r=1.6, branches=3,
          mats=("Leaf_Green_Light", "Leaf_Green"))
moss(a, origin=(0, 0, 0.03), radius=0.44, count=4)
a.collide_cyl(0.28, 4.1, loc=(0, 0, 2.05), segments=8)
s.emit(a, family="TreeOak", variant="B", lod1=0.35, xy_tol=0.8,
       tags=("nature", "tree", "foliage"), notes="Smaller silhouette variant.")

a = new("TreeApple_A", seed=903)
broadleaf(a, height=3.6, trunk_r=0.19, canopy_r=1.55, branches=4,
          mats=("Leaf_Green_Light", "Leaf_Green"), fruit="Fruit_Red")
moss(a, origin=(0, 0, 0.03), radius=0.40, count=3)
a.collide_cyl(0.26, 3.6, loc=(0, 0, 1.8), segments=8)
s.emit(a, family="TreeApple", lod1=0.35, xy_tol=0.8,
       tags=("nature", "tree", "orchard"),
       notes="Orchard tree. The fruit spheres are scenery; any harvestable "
             "crop or pickup remains a 2D sprite.")

a = new("TreeAutumn_A", seed=904)
broadleaf(a, height=4.6, trunk_r=0.23, canopy_r=1.75, branches=4,
          mats=("Leaf_Autumn", "Clay_Pot"))
moss(a, origin=(0, 0, 0.03), radius=0.46, count=3)
a.collide_cyl(0.30, 4.6, loc=(0, 0, 2.3), segments=8)
s.emit(a, family="TreeAutumn", lod1=0.35, xy_tol=0.8,
       tags=("nature", "tree", "seasonal"),
       notes="Season variant: same construction, autumn palette only.")

a = new("TreePine_A", seed=905)
kit.trunk(a, radius=0.20, height=5.6, mat="Bark_Pine", flare=1.7, segments=9,
          taper=0.24)
for i, (z, r, h) in enumerate([(1.15, 1.55, 1.35), (2.15, 1.30, 1.25),
                               (3.05, 1.02, 1.10), (3.85, 0.74, 0.95),
                               (4.55, 0.44, 0.80)]):
    a.lathe([(r, z), (r * 0.62, z + h * 0.45), (0.05, z + h)],
            ("Leaf_Green", "Leaf_Green_Light")[i % 2], segments=9,
            smooth=False, close_bottom=True, rot=(0, 0, a.rng.uniform(0, TAU)))
moss(a, origin=(0, 0, 0.03), radius=0.42, count=4)
a.collide_cyl(0.30, 5.6, loc=(0, 0, 2.8), segments=8)
s.emit(a, family="TreePine", lod1=0.4, xy_tol=0.8,
       tags=("nature", "tree", "conifer"))

a = new("TreeBirch_A", seed=906)
kit.trunk(a, radius=0.185, height=5.0, mat="Bark_Birch", flare=1.4,
          segments=9, taper=0.52)
for i in range(11):
    z = 0.35 + i * 0.42
    r = 0.185 * (1.0 - 0.42 * z / 5.0)
    ang = a.rng.uniform(0, TAU)
    a.box((0.17, 0.05, 0.075), "Wood_Dark",
          loc=(math.cos(ang) * r * 0.92, math.sin(ang) * r * 0.92, z),
          rot=(0, 0, ang + R(90)), bevel=0.008, detail=True)
tips = []
for i in range(3):
    yaw = TAU * i / 3 + a.j(0.4)
    p = kit.branch(a, start=(0, 0, 2.85 + 0.28 * i), length=0.72, yaw=yaw,
                   pitch=R(52), radius=0.062, mat="Bark_Birch")
    tips.append(p)
kit.foliage_mass(a, radius=1.45, origin=(0, 0, 4.20), blobs=6, spread=0.42,
                 flatten=0.82, mats=("Leaf_Green_Light", "Leaf_Green"),
                 subdiv=1)
for p in tips:
    kit.foliage_mass(a, radius=0.78, origin=p, blobs=2, spread=0.34,
                     mats=("Leaf_Green_Light",), subdiv=1, detail=True)
a.collide_cyl(0.22, 5.0, loc=(0, 0, 2.5), segments=8)
s.emit(a, family="TreeBirch", lod1=0.4, xy_tol=0.8,
       tags=("nature", "tree", "foliage"))

a = new("TreeDead_A", seed=907)
kit.trunk(a, radius=0.22, height=3.9, mat="Wood_Weathered", flare=1.7,
          segments=8, taper=0.30)
for i in range(5):
    yaw = TAU * i / 5 + a.j(0.7)
    p = kit.branch(a, start=(a.j(0.06), a.j(0.06), 1.35 + 0.46 * i),
                   length=a.rng.uniform(1.30, 1.95), yaw=yaw,
                   pitch=R(a.rng.uniform(18, 46)), radius=0.085,
                   mat="Wood_Weathered", taper=0.40)
    p2 = kit.branch(a, start=p, length=a.rng.uniform(0.70, 1.05),
                    yaw=yaw + a.j(0.9), pitch=R(a.rng.uniform(22, 62)),
                    radius=0.042, mat="Wood_Weathered", taper=0.30)
    if i % 2 == 0:
        kit.branch(a, start=p2, length=0.48, yaw=yaw + a.j(1.3),
                   pitch=R(a.rng.uniform(30, 70)), radius=0.022,
                   mat="Wood_Weathered", taper=0.25)
a.collide_cyl(0.28, 3.9, loc=(0, 0, 1.95), segments=8)
s.emit(a, family="TreeDead", xy_tol=0.9, tags=("nature", "tree", "landmark"))

a = new("Sapling_A", seed=908)
kit.trunk(a, radius=0.055, height=1.35, mat="Bark_Oak", flare=1.5, segments=7,
          taper=0.5)
kit.foliage_mass(a, radius=0.52, origin=(0, 0, 1.30), blobs=3, spread=0.5,
                 flatten=0.76, mats=("Leaf_Green_Light", "Leaf_Green"),
                 subdiv=1)
for sx in (-1, 1):
    a.box((0.035, 0.035, 1.05), "Wood_Light", loc=(sx * 0.16, 0, 0.52),
          bevel=0.005, detail=True)
    kit.rope_line(a, start=(sx * 0.16, 0, 0.92), end=(0, 0, 0.86),
                  radius=0.010)
a.collide_cyl(0.20, 1.60, loc=(0, 0, 0.80), segments=8)
s.emit(a, family="Sapling", tags=("nature", "tree", "placeable"))

# ----------------------------------------------------------- deadwood ------
a = new("Stump_A", seed=910)
kit.trunk(a, radius=0.32, height=0.46, mat="Bark_Oak", flare=1.55, segments=11,
          taper=0.92)
a.cyl(0.30, 0.05, "Wood_Light", loc=(0, 0, 0.46), segments=11, bevel=0.012)
for i in range(5):
    rr = 0.05 + i * 0.055
    a.tube(rr, 0.012, 0.012, "Wood_Warm", loc=(0, 0, 0.485), segments=11,
           detail=True)
moss(a, origin=(0, 0, 0.05), radius=0.42, count=4)
a.collide_cyl(0.34, 0.50, loc=(0, 0, 0.25), segments=10)
s.emit(a, family="Stump", tags=("nature", "deadwood", "placeable"))

a = new("Stump_Roots_A", seed=911)
kit.trunk(a, radius=0.28, height=0.62, mat="Bark_Oak", flare=1.7, segments=11,
          taper=0.85)
a.cyl(0.25, 0.05, "Wood_Light", loc=(0, 0, 0.62), segments=11, bevel=0.012)
for i in range(6):
    ang = TAU * i / 6 + a.j(0.3)
    kit.branch(a, start=(math.cos(ang) * 0.20, math.sin(ang) * 0.20, 0.16),
               length=a.rng.uniform(0.34, 0.52), yaw=ang, pitch=R(-22),
               radius=0.075, mat="Bark_Oak", taper=0.35)
moss(a, origin=(0, 0, 0.05), radius=0.52, count=5)
a.collide_cyl(0.34, 0.66, loc=(0, 0, 0.33), segments=10)
s.emit(a, family="Stump", variant="Roots", xy_tol=0.4,
       tags=("nature", "deadwood", "placeable"))

a = new("Log_A", seed=912)
a.cyl(0.24, 2.30, "Bark_Oak", loc=(0, 0, 0.24), rot=(R(90), 0, R(6)),
      segments=9, bevel=0.0, smooth=False)
for i in range(9):
    ang = TAU * i / 9
    a.box((0.10, 2.10, 0.05), ("Bark_Oak", "Wood_Weathered", "Wood_Dark")[i % 3],
          loc=(math.cos(ang) * 0.23 - 0.02, a.j(0.06),
               0.24 + math.sin(ang) * 0.23),
          rot=(0, 0, R(6)), bevel=0.010, detail=True)
for sy in (-1, 1):
    a.cyl(0.215, 0.04, "Wood_Light", loc=(sy * -0.12, sy * 1.14, 0.24),
          rot=(R(90), 0, R(6)), segments=11, bevel=0.010, detail=True)
kit.branch(a, start=(0.05, 0.35, 0.34), length=0.55, yaw=R(64), pitch=R(16),
           radius=0.055, mat="Bark_Oak", taper=0.3)
moss(a, origin=(0, 0.20, 0.40), radius=0.34, count=5)
a.collide_box((0.50, 2.30, 0.48), loc=(0, 0, 0.24), rot=(0, 0, R(6)))
s.emit(a, family="Log", xy_tol=0.4, tags=("nature", "deadwood", "placeable"))

# ---------------------------------------------------------------- rocks ----
for variant, radius, seed in (("A", 0.42, 920), ("B", 0.68, 921),
                              ("C", 1.05, 922)):
    a = new(f"Rock_{variant}", seed=seed)
    kit.rock_form(a, radius=radius, origin=(0, 0, 0),
                  mat="Stone_Grey", subdiv=2, squash=0.72, seedy=0.30)
    kit.rock_form(a, radius=radius * 0.44,
                  origin=(radius * 0.55, -radius * 0.35, 0),
                  mat="Stone_Warm", subdiv=1, squash=0.70, seedy=0.34)
    moss(a, origin=(0, 0, radius * 0.30), radius=radius * 0.9, count=4)
    a.collide_cyl(radius * 0.95, radius * 0.75, loc=(0, 0, radius * 0.36),
                  segments=8)
    s.emit(a, family="Rock", variant=variant, xy_tol=0.5,
           tags=("nature", "rock", "placeable"))

a = new("RockCluster_A", seed=923)
for i, (x, y, r) in enumerate([(-0.55, 0.20, 0.52), (0.45, -0.15, 0.72),
                               (0.15, 0.60, 0.34), (-0.20, -0.55, 0.28)]):
    kit.rock_form(a, radius=r, origin=(x, y, 0.0),
                  mat=("Stone_Grey", "Stone_Warm", "Stone_Dark")[i % 3],
                  subdiv=2 if r > 0.4 else 1, squash=0.70, seedy=0.30)
moss(a, origin=(0, 0, 0.10), radius=1.1, count=7)
a.collide_box((1.9, 1.7, 0.85), loc=(0, 0, 0.42))
s.emit(a, family="Rock", variant="Cluster", xy_tol=0.6,
       tags=("nature", "rock", "cluster"))

a = new("Boulder_A", seed=924)
kit.rock_form(a, radius=1.75, origin=(0, 0, 0.0), mat="Stone_Dark",
              subdiv=2, squash=0.68, seedy=0.26)
kit.rock_form(a, radius=0.62, origin=(1.15, -0.55, 0.0), mat="Stone_Grey",
              subdiv=2, squash=0.70, seedy=0.30)
moss(a, origin=(0, 0, 0.70), radius=1.6, count=8)
a.collide_cyl(1.55, 1.55, loc=(0, 0, 0.78), segments=10)
s.emit(a, family="Boulder", lod1=0.45, xy_tol=0.8,
       tags=("nature", "rock", "landmark"))

# -------------------------------------------------------------- foliage ----
a = new("Bush_A", seed=930)
for i in range(4):
    ang = TAU * i / 4
    kit.branch(a, start=(0, 0, 0.04), length=0.34, yaw=ang, pitch=R(66),
               radius=0.030, mat="Bark_Oak", taper=0.4)
kit.foliage_mass(a, radius=0.72, origin=(0, 0, 0.44), blobs=5, spread=0.58,
                 flatten=0.74, mats=("Foliage_Bush", "Leaf_Green_Light"),
                 subdiv=1)
a.collide_cyl(0.52, 0.80, loc=(0, 0, 0.40), segments=8)
s.emit(a, family="Bush", tags=("nature", "foliage", "placeable"))

a = new("Bush_Berry_A", seed=931)
for i in range(4):
    ang = TAU * i / 4
    kit.branch(a, start=(0, 0, 0.04), length=0.30, yaw=ang, pitch=R(68),
               radius=0.028, mat="Bark_Oak", taper=0.4)
kit.foliage_mass(a, radius=0.62, origin=(0, 0, 0.40), blobs=5, spread=0.56,
                 flatten=0.78, mats=("Foliage_Bush", "Leaf_Green"), subdiv=1)
for i in range(12):
    ang = TAU * a.rng.random()
    rr = 0.42 * math.sqrt(a.rng.random())
    a.ico(0.045, "Fruit_Red",
          loc=(math.cos(ang) * rr, math.sin(ang) * rr,
               0.40 + a.rng.uniform(-0.18, 0.22)), subdiv=1, detail=True)
a.collide_cyl(0.46, 0.72, loc=(0, 0, 0.36), segments=8)
s.emit(a, family="Bush", variant="Berry", tags=("nature", "foliage", "placeable"),
       notes="Decorative berries only; foraging pickups stay 2D sprites.")

a = new("Hedge_A", seed=932)
a.box((spec.MOD_W, 0.62, 0.98), "Foliage_Bush", loc=(0, 0, 0.49), bevel=0.16,
      segments=2)
for sy in (-1, 1):
    for i in range(7):
        x = -spec.MOD_W / 2 + spec.MOD_W * (i + 0.5) / 7
        x = max(-spec.MOD_W / 2 + 0.30, min(spec.MOD_W / 2 - 0.30, x))
        for k in range(2):
            a.ico(0.26 + a.j(0.04),
                  ("Foliage_Bush", "Leaf_Green", "Leaf_Green_Light")[(i + k) % 3],
                  loc=(x + a.j(0.07), sy * (0.30 + a.j(0.03)),
                       0.30 + k * 0.42 + a.j(0.06)),
                  subdiv=1, scale=(1.05, 0.85, 1.0),
                  rot=(0, 0, a.rng.uniform(0, TAU)), detail=True)
# Crown blobs stay inside the 2 m cell so a hedge run tiles without clashing.
for i in range(10):
    x = -spec.MOD_W / 2 + spec.MOD_W * (i + 0.5) / 10
    x = max(-spec.MOD_W / 2 + 0.34, min(spec.MOD_W / 2 - 0.34, x))
    a.ico(0.28, ("Foliage_Bush", "Leaf_Green_Light", "Leaf_Green")[i % 3],
          loc=(x, a.j(0.08), 0.98 + a.j(0.05)), subdiv=1,
          scale=(1.10, 1.10, 0.60), rot=(0, 0, a.rng.uniform(0, TAU)),
          detail=True)
a.collide_box((spec.MOD_W, 0.74, 1.08), loc=(0, 0, 0.54))
s.emit(a, family="Hedge", tags=("nature", "foliage", "modular"),
       notes="Tiles on the 2 m grid like the fence modules.")

a = new("GrassTuft_A", seed=933)
for i in range(3):
    kit.grass_tuft(a, origin=(a.j(0.18), a.j(0.18), 0.0), blades=7,
                   height=0.26, spread=0.11)
s.emit(a, family="GrassTuft", tags=("nature", "ground", "decoration"),
       notes="Ground scatter. Crops and harvestable plants remain 2D.")

a = new("Reeds_A", seed=934)
for i in range(14):
    ang = TAU * a.rng.random()
    rr = 0.30 * math.sqrt(a.rng.random())
    h = a.rng.uniform(0.85, 1.45)
    a.box((0.042, 0.016, h), ("Leaf_Green", "Hay_Gold", "Leaf_Green_Light")[i % 3],
          loc=(math.cos(ang) * rr, math.sin(ang) * rr, h / 2),
          rot=(a.j(R(11)), a.j(R(11)), ang), bevel=0.0)
    if i % 3 == 0:
        a.box((0.038, 0.038, 0.16), "Bark_Oak",
              loc=(math.cos(ang) * rr, math.sin(ang) * rr, h * 0.94),
              rot=(0, 0, ang), bevel=0.010, detail=True)
a.collide_cyl(0.32, 1.20, loc=(0, 0, 0.60), segments=8)
s.emit(a, family="Reeds", tags=("nature", "water", "foliage"))

a = new("FlowerPatch_A", seed=935)
for i in range(3):
    kit.grass_tuft(a, origin=(a.j(0.22), a.j(0.22), 0.0), blades=6,
                   height=0.20, spread=0.12)
for i in range(9):
    ang = TAU * a.rng.random()
    rr = 0.28 * math.sqrt(a.rng.random())
    h = a.rng.uniform(0.16, 0.28)
    x, y = math.cos(ang) * rr, math.sin(ang) * rr
    a.box((0.022, 0.022, h), "Leaf_Green", loc=(x, y, h / 2), bevel=0.0)
    a.ico(0.055, ("Fruit_Red", "Lamp_Glow", "Cloth_Teal")[i % 3],
          loc=(x, y, h + 0.02), subdiv=1, scale=(1.0, 1.0, 0.6), detail=True)
s.emit(a, family="FlowerPatch", tags=("nature", "ground", "decoration"),
       notes="Decorative ground scatter, not a crop. Growable plants are 2D.")

s.save()
print(f"NATURE_OK {len(s.roots)}")
