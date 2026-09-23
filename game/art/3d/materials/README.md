# Duskroot 3D material palette

43 palette PBR materials are embedded across all 142 exported assets. The single
source of truth is `PALETTE` in `../tools/dr/spec.py`;
`palette.json` here is generated from it and
`../docs/asset_manifest.json` carries the same values per asset.

Colours are anchored on `game/data/valley.json` so the kit stays in
the same family as the existing Godot blockout. The GLBs remain self-contained
and palette-based. Optional Godot `ShaderMaterial` resources under `surfaces/`
pair the ten generated texture families in `../textures/` with
`dr_world_duskroot_surface.gdshader`. They use world-space triplanar sampling,
so the current UV layer is not a runtime dependency.

Metals are deliberately not fully metallic (0.62-0.80). A metallic
value of 1.0 with no environment reflection renders as a black void,
which is how every hinge, hoop and tool head first looked.

| Material | Hex | Roughness | Metallic | Alpha | Notes |
|---|---|---:|---:|---:|---|
| `DR_MAT_Wood_Dark` | #4E3A2C | 0.68 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Wood_Light` | #A98159 | 0.74 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Wood_Painted_Blue` | #4A6C8C | 0.62 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Wood_Painted_Green` | #5B7A4E | 0.62 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Wood_Painted_Red` | #9E4B39 | 0.62 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Wood_Warm` | #7A5B45 | 0.72 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Wood_Weathered` | #8C7A66 | 0.86 | 0.0 | 1.0 | Structural timber, boards and painted joinery |
| `DR_MAT_Plaster_Cream` | #E3D4AD | 0.88 | 0.0 | 1.0 | Rendered wall infill |
| `DR_MAT_Plaster_Warm` | #D8C08F | 0.88 | 0.0 | 1.0 | Rendered wall infill |
| `DR_MAT_Stone_Dark` | #5F6360 | 0.8 | 0.0 | 1.0 | Rubble, plinths and coursing |
| `DR_MAT_Stone_Grey` | #8A8F8C | 0.82 | 0.0 | 1.0 | Rubble, plinths and coursing |
| `DR_MAT_Stone_Warm` | #A3937A | 0.84 | 0.0 | 1.0 | Rubble, plinths and coursing |
| `DR_MAT_Brick_Terracotta` | #A9603F | 0.78 | 0.0 | 1.0 | Chimney pots and fired clay |
| `DR_MAT_Roof_Shingle` | #6E5340 | 0.76 | 0.0 | 1.0 | Shingle, slate and pantile roofing |
| `DR_MAT_Roof_Slate` | #5A5F6B | 0.6 | 0.0 | 1.0 | Shingle, slate and pantile roofing |
| `DR_MAT_Roof_Terracotta` | #B8674C | 0.7 | 0.0 | 1.0 | Shingle, slate and pantile roofing |
| `DR_MAT_Thatch` | #C4A05A | 0.9 | 0.0 | 1.0 | Straw and reed roofing |
| `DR_MAT_Metal_Brass` | #C39B47 | 0.38 | 0.8 | 1.0 | Iron fittings, brass and steel blades |
| `DR_MAT_Metal_Iron` | #6B7178 | 0.46 | 0.62 | 1.0 | Iron fittings, brass and steel blades |
| `DR_MAT_Metal_Steel` | #AFB5BB | 0.32 | 0.72 | 1.0 | Iron fittings, brass and steel blades |
| `DR_MAT_Cloth_Cream` | #EFE2C4 | 0.92 | 0.0 | 1.0 | Awnings, drapes and sacking |
| `DR_MAT_Cloth_Linen` | #DCCBA6 | 0.92 | 0.0 | 1.0 | Awnings, drapes and sacking |
| `DR_MAT_Cloth_Red` | #A8503F | 0.9 | 0.0 | 1.0 | Awnings, drapes and sacking |
| `DR_MAT_Cloth_Teal` | #3F7A78 | 0.9 | 0.0 | 1.0 | Awnings, drapes and sacking |
| `DR_MAT_Burlap` | #BBA477 | 0.94 | 0.0 | 1.0 | Sacking |
| `DR_MAT_Rope` | #A88A5C | 0.9 | 0.0 | 1.0 | Cordage and basket weave |
| `DR_MAT_Leaf_Autumn` | #B5732F | 0.86 | 0.0 | 1.0 | Canopy foliage |
| `DR_MAT_Leaf_Green` | #527659 | 0.86 | 0.0 | 1.0 | Canopy foliage |
| `DR_MAT_Leaf_Green_Light` | #6B8F58 | 0.86 | 0.0 | 1.0 | Canopy foliage |
| `DR_MAT_Foliage_Bush` | #5E7F4E | 0.88 | 0.0 | 1.0 | Bush and hedge foliage |
| `DR_MAT_Bark_Birch` | #C6C0AE | 0.86 | 0.0 | 1.0 | Trunks |
| `DR_MAT_Bark_Oak` | #5C4536 | 0.88 | 0.0 | 1.0 | Trunks |
| `DR_MAT_Bark_Pine` | #6B4A34 | 0.88 | 0.0 | 1.0 | Trunks |
| `DR_MAT_Hay_Gold` | #C7A24C | 0.92 | 0.0 | 1.0 | Bales and loose straw |
| `DR_MAT_Soil_Dark` | #715444 | 0.94 | 0.0 | 1.0 | Tilled earth and path bedding |
| `DR_MAT_Grass_Moss` | #819669 | 0.9 | 0.0 | 1.0 | Ground cover and moss |
| `DR_MAT_Fruit_Red` | #B33A32 | 0.62 | 0.0 | 1.0 | Decorative produce |
| `DR_MAT_Glass_Warm` | #F2D9A0 | 0.14 | 0.0 | 0.42 | Glazing — transparent |
| `DR_MAT_Water_Trough` | #4C9696 | 0.1 | 0.0 | 0.72 | Trough and barrel water surfaces — transparent |
| `DR_MAT_Lamp_Glow` | #FFD79A | 0.3 | 0.0 | 1.0 | Emissive flame and lamplight (emissive x2.4) |
| `DR_MAT_Clay_Pot` | #B5754F | 0.8 | 0.0 | 1.0 | Pots |
| `DR_MAT_Paper_Notice` | #EDE3CB | 0.94 | 0.0 | 1.0 | Notices |
| `DR_MAT_Chalk_White` | #F0EDE4 | 0.9 | 0.0 | 1.0 | Signage |

## Swapping a material

Variants are made by passing a different palette key, not by
duplicating geometry: `DR_MOD_WallPlank_Red_A` is
`DR_MOD_WallPlank_A` with `paint="Wood_Painted_Red"` and has an
identical footprint and snapping behaviour. Seasonal and regional
sets are intended to work the same way.
