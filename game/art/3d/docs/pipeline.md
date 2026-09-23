# Rebuilding and verifying the Duskroot 3D kit

Everything is generated from scripts, so the whole kit can be rebuilt from
source at any time and the result is byte-stable (all randomness is seeded).

## Requirements

Blender 5.1.1 at `/Applications/Blender.app/Contents/MacOS/Blender` and
Python 3. No add-ons, no pip packages. Godot 4.5.2 (the project's own
`.tools/Godot.app`) only for the import check.

## Build

Each generator writes one `.blend` under `source/` and one `.glb` per asset
under `export/<category>/`.

```bash
cd game/art/3d/tools
B=/Applications/Blender.app/Contents/MacOS/Blender
for f in build_modules build_buildings build_infra build_props \
         build_farm build_nature build_village; do
  $B -b --factory-startup --python $f.py
done
```

## Verify

```bash
# Blender-side: geometry, normals, pivots, scale, materials, UVs,
# collections, collision, LOD, z-fighting. Also regenerates
# docs/asset_manifest.json from the saved scenes.
$B -b --factory-startup --python validate.py

# Export-side: glTF contract, +Y-up conversion, self-containment, metadata,
# and triangle/bbox agreement with the Blender sources.
python3 verify_gltf.py

# Engine-side: every .glb loads and instantiates in Godot 4.5.2.
cd ../../../.. && .tools/Godot.app/Contents/MacOS/Godot --headless \
    --path game -s res://art/3d/godot_import_check.gd

# The kit against the public custom-asset contract.
cd game/art/3d/tools
python3 workshop_check.py $(find ../export -name '*.glb' ! -name '*_lod1.glb')
```

## Preview renders

`./render_all.sh` writes `previews/sheet_*.png` using the game's own
orthographic isometric camera (45° yaw, 35.264° elevation), so assets are
judged in the projection the player sees. Single plates:

```bash
$B -b --factory-startup --python preview_sheet.py -- \
    DR_Props out.png --only DR_PROP_Barrel_A --res 900x760
```

## Surface package

```bash
python3 game/art/3d/tools/generate_textures.py
```

This regenerates ten albedo/normal/ORM pixel families, their SHA-256 manifest
and matching Godot material resources. `python3 tools/check.py` verifies hashes,
dimensions, naming and Compatibility imports. A graphical material-lab capture
can be refreshed with:

```bash
.tools/Godot.app/Contents/MacOS/Godot --path game --resolution 1280x720 \
  --script res://tests/capture_material_lab.gd
```

## Code layout

| File | Role |
|---|---|
| `dr/spec.py` | Units, grid, pivot types, palette, naming — the single source of truth |
| `dr/core.py` | bmesh primitives, the `Asset` accumulator, object/LOD/collision creation |
| `dr/kit.py` | Reusable sub-assemblies: boards, frames, shingles, staves, wheels, foliage |
| `dr/modules.py` | Parametric building modules (walls, doors, windows, roofs, stairs) |
| `dr/buildings.py` | Shell, roof and porch composition from those modules |
| `dr/export.py` | Fixed glTF settings and metadata stamping |
| `dr/preview.py` | Isometric camera, three-point rig, contact-sheet staging |
| `dr/build.py` | Build session: finish, export, register, save |
| `dr/registry.py` | Kit version, author, licence |

A building never re-implements a wall: `build_buildings.py` instantiates the
same `dr.modules.wall_*` functions that `build_modules.py` exports as
standalone kit pieces, so a fix to a module reaches every building that uses
it.

## Adding an asset

1. Write the geometry in the relevant `build_*.py` using `dr.kit` and
   `dr.modules` helpers.
2. Call `s.emit(asset, family=..., tags=..., notes=..., pivot=...)` — that
   finishes, exports and registers it in one step.
3. Re-run the build, `validate.py` and `verify_gltf.py`.
