# Duskroot custom asset contract v1.0.0

For later Steam-Workshop-style custom 3D props. **This is the contract only —
no online workshop, upload path, download path or moderation exists yet.**
What exists today is the format, the template, the export path and the
checker, so that a custom model can later be added *without editing base
models or gameplay code*.

The first-party kit is held to this same contract:
`tools/workshop_check.py` passes on all 142 shipped assets.

## 1. Format

- One **glTF 2.0 binary (`.glb`)** per asset. Self-contained: no external
  buffer, no external image, no absolute path.
- Maximum 8 MB per file.
- Authored in **metres**, exported **+Y up** (Blender's default glTF setting).

## 2. Identity and metadata

The root node carries these custom properties (Blender: Object Properties →
Custom Properties; they export as glTF `extras`):

| Key | Required | Meaning |
|---|---|---|
| `dr_asset_id` | yes | Must equal the root node name *and* the filename stem |
| `dr_version` | yes | Semantic version of *this asset*, e.g. `1.0.0` |
| `dr_category` | yes | `BLD`, `MOD`, `PROP`, `FARM`, `TOOL`, `NAT`, `VIL`, `INF` |
| `dr_pivot` | yes | One of the pivot types in §4 |
| `dr_author` | yes | Author name or handle |
| `dr_license` | yes | Licence of the submitted work, e.g. `CC-BY-4.0` |
| `dr_units` | yes | Must be `m` |
| `dr_family` / `dr_variant` | no | Grouping for the browser |
| `dr_tags` | no | Comma-separated search tags |
| `dr_notes` | no | Free text shown to the player |
| `dr_xy_tol` | no | Widened footprint tolerance, ≤ 3.0 m, with a reason in `dr_notes` |
| `dr_lod1_ratio` | no | Decimation ratio used for the optional LOD |

Asset ids should be namespaced so two authors cannot collide — use your own
prefix instead of `DR_`, for example `ACME_PROP_LampPost_A`.

## 3. Node layout

```
<asset_id>                 root, an empty transform (no mesh), identity TRS
  <asset_id>_Mesh          the visual mesh
  <asset_id>_Col-colonly   optional collision hull(s)
  <asset_id>_LOD1          optional reduced mesh (exported to a separate file)
```

Exactly one root. Every node must have an applied (identity) transform —
author geometry in place rather than moving objects. Godot converts the
`-colonly` suffix into a `StaticBody3D` with a `CollisionShape3D`; without one
the asset has no collision.

## 4. Pivot rules

The origin is the placement anchor. `dr_pivot` says what it means and how far
geometry may sit below or off it:

| Pivot | Geometry below origin | Footprint offset | Use |
|---|---:|---:|---|
| `GROUND_CENTER` | 0.10 m | 0.30 m | Default: stands on the ground, centred |
| `GROUND_ORIGIN` | 0.10 m | free | Runs out from a corner |
| `MOUNT_SILL` | 0.40 m | 0.30 m | Window unit, anchored on the sill |
| `MOUNT_EAVE` | 0.25 m | free | Roof slope, anchored on the eave line |
| `MOUNT_RIDGE` | 0.30 m | 0.40 m | Ridge cap |
| `MOUNT_FLOOR` | 0.90 m | free | Balcony/deck at storey height |
| `SURFACE` | 0.60 m | free | Walking surface with structure below |
| `HANG_TOP` | 1.60 m | 0.30 m | Hangs from a hook at the origin |

## 5. Scale and grid

Match the kit or the asset will not sit with it: module grid 2.0 m, storey
height 2.5 m, wall thickness 0.2 m, door 1.00 × 2.10 m, window 0.90 × 1.00 m
with a 1.10 m sill, roof pitch 40°.

No dimension above 24 m or below 0.02 m. Detail finer than about 2 cm is not
readable from the game's orthographic camera and only costs triangles.

## 6. Budgets

| Category | Triangles | Materials (draw calls) |
|---|---:|---:|
| `BLD` buildings | 60 000 | 16 |
| `VIL` village | 20 000 | 16 |
| `PROP` / `FARM` | 12 000 | 12 |
| `NAT` nature | 10 000 | 10 |
| `MOD` modules | 8 000 | 12 |
| `INF` infrastructure | 4 000 | 10 |
| `TOOL` tools | 3 000 | 8 |

Each material is a draw call, so the budget scales with how often the asset is
instanced.

## 7. Materials and textures

Prefer the shared `DR_MAT_*` palette in the template — it is what keeps a
custom prop in the same colour family as the rest of the valley. Custom
materials are allowed but must be named and must embed any texture in the
`.glb`. Every material needs a name.

## 8. Submitting

1. Start from `source/DR_Workshop_Template.blend` (palette, collections, scale
   references and one worked example).
2. Model your asset, apply all transforms, set the custom properties.
3. Export:
   ```
   blender yourfile.blend -b --python tools/workshop_export.py -- \
       --root ACME_PROP_LampPost_A --out ./out
   ```
4. Check before submitting:
   ```
   python3 tools/workshop_check.py ./out/ACME_PROP_LampPost_A.glb
   ```
   Exit code 0 means the asset satisfies the contract.

## 9. What the contract does not cover yet

Upload, download, versioning across game updates, dependency resolution,
moderation, signing, malicious-content scanning, per-asset licence display in
game, and the in-game placement UI. Those are separate decisions with their
own acceptance criteria. A passing check means the *file* is valid, not that
the asset is approved, safe or placed.
