"""Duskroot 3D world spec: units, grid, palette, naming.

Single source of truth for scale, module sizes, pivot rules, material
palette and the naming convention. Every generator imports from here;
nothing hardcodes a second copy of these numbers.
"""

# ---------------------------------------------------------------- units ----
# 1 Blender unit == 1 metre == 1 Godot unit. Godot's world is authored in
# metres (Documentation/architecture.md, "Assumptions"), so no import scale
# correction is ever required.
UNIT = 1.0
GRID = 1.0          # coarse placement grid for buildings and paths
SUBGRID = 0.5       # placement grid for props
MICRO = 0.25        # snap resolution for decoration

# ------------------------------------------------------- building module ----
MOD_W = 2.0         # modular wall segment width
WALL_H = 2.5        # storey height, floor to wall plate
WALL_T = 0.20       # exterior wall thickness
FOUND_H = 0.30      # stone plinth / foundation height
DOOR_W = 1.00       # door opening width
DOOR_H = 2.10       # door opening height
DOOR_T = 0.06       # door leaf thickness
WIN_W = 0.90
WIN_H = 1.00
WIN_SILL = 1.10     # sill height above floor
ROOF_PITCH = 40.0   # degrees
ROOF_OVERHANG = 0.35
BEAM = 0.16         # square timber section
POST = 0.20         # corner post section
PLANK_T = 0.035     # board thickness
PLANK_W = 0.22      # board width

# The camera is orthographic isometric at 45 deg yaw / 35.264 deg elevation.
# Silhouette detail below ~3 cm is not readable, so bevels stay >= 8 mm and
# no authored detail is finer than 2 cm.
MIN_DETAIL = 0.02
BEVEL_FINE = 0.008
BEVEL_STD = 0.014
BEVEL_BOLD = 0.025

# ------------------------------------------------------------- pivots ------
# Every asset is authored directly in its final local space, so the object
# transform is always identity and no origin operator is ever needed. The
# pivot *type* records what the origin means, which is what lets validation
# distinguish a modelling error from an intentional mounting point.
#
#   below_ok   geometry is allowed to extend under Z=0
#   xy_tol     how far the footprint centre may sit from the origin, in metres
PIVOT_GROUND_CENTER = "GROUND_CENTER"   # ground plane, footprint centred
PIVOT_GROUND_ORIGIN = "GROUND_ORIGIN"   # ground plane, geometry runs +X/+Y
PIVOT_MOUNT_SILL = "MOUNT_SILL"         # window sill centre
PIVOT_MOUNT_EAVE = "MOUNT_EAVE"         # roof eave line, slope climbs +Y
PIVOT_MOUNT_RIDGE = "MOUNT_RIDGE"       # roof ridge line
PIVOT_MOUNT_FLOOR = "MOUNT_FLOOR"       # balcony/deck floor at storey height
PIVOT_SURFACE = "SURFACE"               # walking surface, structure below
PIVOT_HANG_TOP = "HANG_TOP"             # hook at the top, hangs downward

PIVOTS = {
    PIVOT_GROUND_CENTER: {"below_ok": 0.10, "xy_tol": 0.30},
    PIVOT_GROUND_ORIGIN: {"below_ok": 0.10, "xy_tol": 99.0},
    PIVOT_MOUNT_SILL:    {"below_ok": 0.40, "xy_tol": 0.30},
    PIVOT_MOUNT_EAVE:    {"below_ok": 0.25, "xy_tol": 99.0},
    PIVOT_MOUNT_RIDGE:   {"below_ok": 0.30, "xy_tol": 0.40},
    PIVOT_MOUNT_FLOOR:   {"below_ok": 0.90, "xy_tol": 99.0},
    PIVOT_SURFACE:       {"below_ok": 0.60, "xy_tol": 99.0},
    PIVOT_HANG_TOP:      {"below_ok": 1.60, "xy_tol": 0.30},
}

# Assets whose silhouette legitimately reaches well past the pivot in XY
# (porches, shafts, descending steps) declare their own tolerance instead.

# ------------------------------------------------------------ naming -------
# <PREFIX>_<Family>_<Variant>            asset id, also the glTF root node
# <asset id>_Mesh                        visual mesh child
# <asset id>_Col-colonly                 Godot collision-only child
# <asset id>_LOD1                        optional reduced mesh
PREFIXES = {
    "MOD": "DR_MOD",      # modular building kit part
    "BLD": "DR_BLD",      # assembled building
    "PROP": "DR_PROP",    # generic world prop
    "FARM": "DR_FARM",    # farm equipment / placeable farm object
    "TOOL": "DR_TOOL",    # farm tool as a visible world prop
    "NAT": "DR_NAT",      # nature / environment
    "VIL": "DR_VIL",      # village / market
    "INF": "DR_INF",      # fences, paths, bridges, infrastructure
}
MAT_PREFIX = "DR_MAT"
COL_SUFFIX = "-colonly"   # Godot glTF import: collision-only node suffix

# ----------------------------------------------------------- palette -------
# Anchored on game/data/valley.json so the 3D kit and the existing Godot
# blockout palette stay in one colour family. Values are sRGB hex.
# (name, hex, roughness, metallic, alpha)
PALETTE = {
    # --- wood -------------------------------------------------------------
    "Wood_Warm":       ("7A5B45", 0.72, 0.0, 1.0),
    "Wood_Dark":       ("4E3A2C", 0.68, 0.0, 1.0),
    "Wood_Light":      ("A98159", 0.74, 0.0, 1.0),
    "Wood_Weathered":  ("8C7A66", 0.86, 0.0, 1.0),
    "Wood_Painted_Red":("9E4B39", 0.62, 0.0, 1.0),
    "Wood_Painted_Blue":("4A6C8C", 0.62, 0.0, 1.0),
    "Wood_Painted_Green":("5B7A4E", 0.62, 0.0, 1.0),
    # --- masonry ----------------------------------------------------------
    "Plaster_Cream":   ("E3D4AD", 0.88, 0.0, 1.0),
    "Plaster_Warm":    ("D8C08F", 0.88, 0.0, 1.0),
    "Stone_Grey":      ("8A8F8C", 0.82, 0.0, 1.0),
    "Stone_Warm":      ("A3937A", 0.84, 0.0, 1.0),
    "Stone_Dark":      ("5F6360", 0.80, 0.0, 1.0),
    "Brick_Terracotta":("A9603F", 0.78, 0.0, 1.0),
    # --- roofing ----------------------------------------------------------
    "Roof_Terracotta": ("B8674C", 0.70, 0.0, 1.0),
    "Roof_Slate":      ("5A5F6B", 0.60, 0.0, 1.0),
    "Roof_Shingle":    ("6E5340", 0.76, 0.0, 1.0),
    "Thatch":          ("C4A05A", 0.90, 0.0, 1.0),
    # --- metal ------------------------------------------------------------
    "Metal_Iron":      ("6B7178", 0.46, 0.62, 1.0),
    "Metal_Brass":     ("C39B47", 0.38, 0.80, 1.0),
    "Metal_Steel":     ("AFB5BB", 0.32, 0.72, 1.0),
    # --- soft goods -------------------------------------------------------
    "Cloth_Linen":     ("DCCBA6", 0.92, 0.0, 1.0),
    "Cloth_Red":       ("A8503F", 0.90, 0.0, 1.0),
    "Cloth_Teal":      ("3F7A78", 0.90, 0.0, 1.0),
    "Cloth_Cream":     ("EFE2C4", 0.92, 0.0, 1.0),
    "Burlap":          ("BBA477", 0.94, 0.0, 1.0),
    "Rope":            ("A88A5C", 0.90, 0.0, 1.0),
    # --- organics ---------------------------------------------------------
    "Leaf_Green":      ("527659", 0.86, 0.0, 1.0),
    "Leaf_Green_Light":("6B8F58", 0.86, 0.0, 1.0),
    "Leaf_Autumn":     ("B5732F", 0.86, 0.0, 1.0),
    "Foliage_Bush":    ("5E7F4E", 0.88, 0.0, 1.0),
    "Bark_Oak":        ("5C4536", 0.88, 0.0, 1.0),
    "Bark_Birch":      ("C6C0AE", 0.86, 0.0, 1.0),
    "Bark_Pine":       ("6B4A34", 0.88, 0.0, 1.0),
    "Hay_Gold":        ("C7A24C", 0.92, 0.0, 1.0),
    "Soil_Dark":       ("715444", 0.94, 0.0, 1.0),
    "Grass_Moss":      ("819669", 0.90, 0.0, 1.0),
    "Fruit_Red":       ("B33A32", 0.62, 0.0, 1.0),
    # --- special ----------------------------------------------------------
    "Glass_Warm":      ("F2D9A0", 0.14, 0.0, 0.42),
    "Water_Trough":    ("4C9696", 0.10, 0.0, 0.72),
    "Lamp_Glow":       ("FFD79A", 0.30, 0.0, 1.0),   # emissive
    "Clay_Pot":        ("B5754F", 0.80, 0.0, 1.0),
    "Paper_Notice":    ("EDE3CB", 0.94, 0.0, 1.0),
    "Chalk_White":     ("F0EDE4", 0.90, 0.0, 1.0),
}

EMISSIVE = {"Lamp_Glow": 2.4}

# Collections mirrored into the .blend files and into export/ subfolders.
COLLECTIONS = {
    "MOD": ("DR_MOD", "modules"),
    "BLD": ("DR_BLD", "buildings"),
    "PROP": ("DR_PROP", "props"),
    "FARM": ("DR_FARM", "farm"),
    "TOOL": ("DR_TOOL", "farm"),
    "NAT": ("DR_NAT", "nature"),
    "VIL": ("DR_VIL", "village"),
    "INF": ("DR_INF", "infra"),
}
