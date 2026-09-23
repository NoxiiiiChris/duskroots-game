# Duskroot art layout

```text
game/
├── assets/          canonical generated-asset registry, staging and approved runtime art
└── art/
    ├── 2d/          retained legacy runtime sprites, atlases and migration manifest
    ├── 3d/          retained Blender/GLB diagnostic and reference evidence
    ├── references/  protected visual sources and provenance records
    ├── crop_sheet.svg
    └── *.gdshader
```

New 2D art must enter through [`../assets/README.md`](../assets/README.md) and
the controlled pipeline in `Documentation/asset-pipeline/README.md`. Do not add
new production entries directly to `2d/duskroot_asset_manifest.json`; it is a
read-only legacy import source. Existing sprites remain in place so stable IDs,
saves and current presentation continue to work through the compatibility
loader.

Use [`references/README.md`](references/README.md) for source provenance.
Reference files are never runtime assets. Visible characters, creatures,
buildings, trees, props, terrain and effects use 2D sprites, tiles, sheets,
decals or masks by default in the binding spatial 2.5D presentation. The `3d/`
tree is retained diagnostic/reference and migration evidence, not an active
production pipeline. Node3D placement, logical height/depth, collision,
navigation, lighting, cameras and invisible proxies remain valid technical
infrastructure.
