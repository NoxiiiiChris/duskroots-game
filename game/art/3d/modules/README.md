# Modular building kit

The 29 snap-together kit pieces are exported to
[`../export/modules/`](../export/modules/); their Blender source is
`../source/DR_Kit_Modules.blend`. This directory holds the kit's own notes —
the geometry itself is not duplicated here.

## Grid

| Quantity | Value |
|---|---|
| Module width | 2.00 m |
| Storey height | 2.50 m |
| Wall thickness | 0.20 m |
| Foundation height | 0.30 m |
| Door opening | 1.00 × 2.10 m |
| Window opening | 0.90 × 1.00 m, sill at 1.10 m |
| Roof pitch | 40° |
| Eave overhang | 0.35 m |

## Tiling rules

A module occupies exactly its 2 m cell. Where a detail would straddle a joint
it is emitted on the **left seam only**, so a tiled run produces exactly one
of it per joint and never a doubled, z-fighting pair:

- board-and-batten battens on `WallPlank_*`
- rafters under `RoofShingle/Thatch/Tile`
- fence posts on `FenceWood_*`, `FenceRail_A`, `FencePicket_A`

Foundations use `overhang_x=0` so a run stays flush end to end.

## Corners

Front and back walls own the corners and run the full building width; side
walls are shortened by one wall thickness at each end so their end faces
finish *inside* the front/back walls. `DR_MOD_CornerPost_A` covers the joint.
Both walls reaching the same exterior plane is what made every building corner
z-fight before this rule was applied.

## Wall families

`WallPlaster` (half-timbered infill), `WallPlank` (board-and-batten) and
`WallStone` (coursed rubble) all accept the same `opening=(centre_x, sill_z,
width, height)` argument and the same `width`/`height`/`thickness`, so a shell
can change material family without changing its layout. `DR_BLD_Workshop_A`
uses `WallStone` to 1.05 m and `WallPlank` above it in one shell.

## Composition

`../tools/dr/buildings.py` instantiates these same module functions into a
temporary asset and merges them under a transform. A building therefore never
re-implements a wall, and a fix to a module reaches every building that uses
it.
