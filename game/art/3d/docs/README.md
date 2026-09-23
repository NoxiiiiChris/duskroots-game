# Duskroot 3D kit — status and contract

The kit originated in the Claude Code 3D workstream. The explicit 2026-09-08
Codex handoff authorised generator fixes, exports, material tooling and MCP
acceptance in this tree. Generator code remains the source of truth; `.blend`
and `.glb` files are regenerated outputs, never hand-edited substitutes.

Everything below is generated and verified by the scripts in `../tools/`; the
JSON reports in this directory are the machine-readable evidence.

## What exists

| Category | Prefix | Count | Triangles | Source |
|---|---|---:|---:|---|
| Building modules | `DR_MOD_` | 29 | 35 372 | `source/DR_Kit_Modules.blend` |
| Buildings | `DR_BLD_` | 6 | 152 060 | `source/DR_Buildings.blend` |
| Fences, paths, bridges | `DR_INF_` | 17 | 14 356 | `source/DR_Infra.blend` |
| World props | `DR_PROP_` | 34 | 39 690 | `source/DR_Props.blend` |
| Farm equipment | `DR_FARM_` | 17 | 29 084 | `source/DR_Farm.blend` |
| Farm tools as world props | `DR_TOOL_` | 9 | 5 018 | `source/DR_Farm.blend` |
| Nature | `DR_NAT_` | 22 | 10 448 | `source/DR_Nature.blend` |
| Village and market | `DR_VIL_` | 8 | 19 450 | `source/DR_Village.blend` |
| **Total** | | **142** | **305 478** | |

18 assets carry an optional LOD1; 123 carry a collision hull.

Exports: 142 `.glb` plus 18 optional `_lod1.glb`, under `../export/<category>/`.
The complete index with per-asset bounds, triangle counts, materials, pivots,
tags and notes is [`asset_manifest.json`](asset_manifest.json).

## Scale, grid and pivots

- 1 Blender unit = 1 metre = 1 Godot unit. Authored +Z up, exported +Y up.
- Module grid 2.0 m; storey height 2.5 m; wall thickness 0.2 m.
- Door opening 1.00 × 2.10 m; window 0.90 × 1.00 m with a 1.10 m sill.
- Roof pitch 40°; eave overhang 0.35 m.
- Every object transform is identity: geometry is authored directly in its
  final local space, so no origin operator is involved and nothing can drift.
- The pivot *type* is recorded per asset (`dr_pivot`), which is what lets
  validation tell a modelling mistake from an intentional mounting point:
  `GROUND_CENTER`, `GROUND_ORIGIN`, `MOUNT_SILL`, `MOUNT_EAVE`,
  `MOUNT_RIDGE`, `MOUNT_FLOOR`, `SURFACE`, `HANG_TOP`.

## Naming and node layout

```
DR_<CAT>_<Family>_<Variant>          asset id and glTF root node (Node3D)
  DR_..._Mesh                        visual mesh
  DR_..._Col-colonly                 collision hull -> Godot StaticBody3D
  DR_..._LOD1                        optional reduced mesh (separate .glb)
DR_MAT_<PaletteKey>                  material, from the shared palette only
```

The `-colonly` suffix is Godot's own glTF import convention: 123 of the 142
assets produce a `StaticBody3D` + `CollisionShape3D` automatically. The 19
without one are deliberately flat or overhead (path tiles, roof slopes,
gables, ridge, balcony, tie beam, a sickle lying on the ground).

## Materials

The exported GLBs retain the shared 43-colour PBR palette (base colour,
roughness, metallic, alpha), anchored on `game/data/valley.json`. A separate
Godot-ready Duskroot surface package now provides Wood, Plank, Plaster, Stone,
Shingle, Thatch, Metal, Cloth, Foliage and Ground under `../textures/` and
`../materials/surfaces/`. Its nearest-filtered triplanar shader is validated on
the OpenGL Compatibility renderer and does not require authored UVs. Assignment
of these optional materials to production level instances remains a scene-level
art decision; the base GLB imports stay self-contained.

Metals are deliberately **not** fully metallic (0.62–0.80): a metallic value
of 1.0 with no environment reflection renders as a black void, which is how
every hinge, hoop and tool head first looked.

## The 2D/3D boundary

Per `Documentation/art-direction.md` and the master prompt, this kit contains
**only** buildings, environment and world props. It contains no characters,
NPCs, animals, crops or growth stages. Trees, bushes, foliage, rocks and
ground scatter are 3D because the art contract lists them as environment;
crop plants and harvestables are not modelled here and stay 2D.

Decorative produce shapes appear inside baskets, market displays and orchard
trees as scenery. **A 3D world prop never replaces the 2D inventory icon,
in-hand tool sprite or gameplay representation of the same thing.**

**These 142 assets are not a level.** Exporting an asset is not placement, not
art acceptance and not gameplay integration. The 2D NPCs and animals currently
visible in the valley remain sprite/animation test fixtures, unchanged by this
workstream.

## Verification

Re-runnable; see [`pipeline.md`](pipeline.md).

| Check | Tool | Result |
|---|---|---|
| Blender geometry, normals, pivots, scale, materials, UVs, collections, collision, LOD, z-fighting | `tools/validate.py` | **142 assets, 0 errors, 6 warnings** |
| glTF export contract, +Y-up conversion, self-containment, metadata, tri/bbox match against source | `tools/verify_gltf.py` | **160 files, 0 errors** |
| Godot 4.5.2 headless import and scene instantiation | `art/3d/godot_import_check.gd` | **160 files, 0 errors** |
| Workshop asset contract applied to the kit itself | `tools/workshop_check.py` | **142 files, 0 errors** |
| Official Blender MCP structured inspection and renders | Blender Lab MCP 1.0.0 + server 1.0.2 | **9 named assets inspected; 5 rendered; 0 MCP failures in final pass** |

Reports: [`validation_report.json`](validation_report.json),
[`gltf_verification.json`](gltf_verification.json),
[`godot_import_report.json`](godot_import_report.json),
[`workshop_selfcheck.json`](workshop_selfcheck.json).

Preview renders are in `../previews/` (`sheet_*.png`), rendered on the game's
own orthographic isometric camera (45° yaw, 35.264° elevation) so an asset is
judged the way the player will see it.

The 2026-09-08 rotation pass corrected reusable bucket/basket/lantern arcs,
MilkChurn side loops, Cart/Wagon/Wheelbarrow wheels and axles, Shovel and
WateringCan grips, and the Grindstone disc/axle/crank at generator level. Props
and Farm sources/exports were rebuilt. MCP renders retained under
`artifacts/blender-mcp-acceptance/` visually confirm the Bucket, LanternPost,
Cart, corrected Wheelbarrow and Grindstone; all nine named targets were also
inspected through structured MCP object-detail tools.

### Open points

- Six assets keep a coplanar-surface residual between 0.004 and 0.012 m²
  (`DR_MOD_BeamPost_A`, `DR_BLD_Farmhouse_A`, `DR_PROP_PlanterBox_A`,
  `DR_FARM_Grindstone_A`, `DR_VIL_MarketDisplay_A`, `DR_VIL_NoticeBoard_A`).
  Total residual across all 142 assets is about 0.048 m², down from 6.45 m² before
  the z-fighting pass. Each remaining patch is under 0.006 m² and sub-pixel at
  the game camera distance, so they are recorded as warnings, not failures.
- The nine `DR_TOOL_` long-handled tools are authored leaning at 20–26°, on
  the assumption that they are placed against a wall, fence or rack. Standing
  free on open ground they read as balancing.
- Six buildings carry a LOD1 at 0.40–0.50 decimation; Godot's automatic LOD
  makes these optional, and they are exported as separate files so they never
  weigh down the base import.
- The ten surface materials are validated in the material lab but are not
  automatically assigned to every GLB or placed level instance.
- Visual acceptance of the art direction is a human decision and has not been
  granted. Frame-rate impact of the kit in a populated scene is unmeasured.

## Where things are

| Path | Contents |
|---|---|
| `source/*.blend` | Blender sources, one per category, plus the workshop template |
| `export/<cat>/*.glb` | The exports Godot consumes |
| `tools/` | Generators, the `dr` package, validators, preview renderer |
| `materials/` | Palette reference plus reusable Godot surface materials ([`README`](../materials/README.md), `palette.json`) |
| `textures/` | Deterministic ten-family pixel surface package and hash manifest |
| `modules/` | Kit grid, tiling and corner rules ([`README`](../modules/README.md)) |
| `previews/` | `sheet_*.png` contact sheets on the game camera |
| `docs/` | This file, the contract, the pipeline and the JSON reports |
| `godot_import_check.gd` | Godot-side import verification |

## Maintenance boundary

Change reusable causes in `tools/`, rebuild the affected source/export family,
then run geometry, glTF, Godot import and Workshop checks. Use the official
Blender MCP for structured and visual acceptance; do not hand-edit generated
source meshes or claim CLI validation as an MCP pass.
