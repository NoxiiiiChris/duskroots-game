# Source models (user attachments)

The eight **Ancients** (received 2026-09-26) have their own register:
[ancients/README.md](ancients/README.md) (Git LFS; built last in the queue).

Original 3D files the user supplied for Blender-pipeline rebuilds (attached
2026-09-25). They are the input of each asset's `build_master.py`; never edit
them in place, record every derived change (scale, shape, cleanup) in the
asset's `character.json`.

**Immutable originals** (all files, read-only, with `SHA256SUMS`):
`~/Desktop/Duskroot_Archive/source_models/2026-09-25_user_attachments/`

| Original file | sha256 | Size | In the repo | Used for |
|---|---|---|---|---|
| `Slime_Modell.glb` | `e373c724aee1e53dedb3b098b8c274ccc651f63c524d2aff5b005ab16f0cb705` | 0.8 MB | `art/blender/creatures/slime/source/slime_source.glb` | Slime v3 (done 2026-09-26) |
| `Slime_Texture.glb` | `d6769b2c523197f92122614ac30ef0b64912e939da71e09688a27f026f40c871` | 3.9 MB | archive only | same faces as `Slime_Modell.glb`, plain white texture; not needed |
| `Moosling-With-Rig.glb` | `01e4da1ee425f3e5a4043f9b84911d0431cc58268748e21ffd5dfd5c6a9d1e3d` | 19.5 MB | `art/blender/creatures/moosling/source/moosling_source.glb` | Moosling rebuild (queue 2, done 2026-09-26) |
| `Fox.glb` | `ee7634889089ffb2f5b97f1c28378496224651fb6cae64f483e489d661f829a2` | 11.4 MB | `art/blender/creatures/fadenfuchs/source/fox_source.glb` | Fadenfuchs (queue 3, model gate 2026-09-26: GLB unchanged) |
| `Rocks+Bushes.glb` | `513d56dfabd2ed8c3d097374bd2a9d3f9a02c1bc1e37192f21a11b5cb23671c6` | 52 MB | archive only | bushes, rocks, crystal rocks (queue 4, static) |
| `Meshy_AI_pixelart_relic_model_0926164928_image-to-3d-texture.glb` (2026-09-26) | `3b85258c81ddcc2763475737d9b85b189908eace036319a8ab89a0354298ee88` | 49 MB | `art/blender/props/ancient_traces/source/ancient_traces_source.glb` (LFS) | the six Ancient trace props (`tools/blender_pixel/props/ancient_traces.py`) |
| `Trees.glb` | `d452303e8ef5a6e0898d8cda525620ec8433cc856fbf69f613575e341877dfc8` | 241 MB | archive only | trees (queue 4, static) |

Trees and Rocks+Bushes stay outside Git: Trees exceeds the 100 MB per-file limit of
common Git hosts and Git LFS is not set up. When queue item 4 starts, ask the user:
reference them from the archive path in `character.json`, or commit reduced
(decimated/split per object) sources.

## What an inspection already showed (Blender 5.1 glTF import, 2026-09-25)

| File | Content |
|---|---|
| `Slime_Modell.glb` | `Mesh_0`, 35,134 faces, no rig, no UV |
| `Moosling-With-Rig.glb` | `Mesh0` (28,729 verts, 24,899 faces, 1 UV, 16 vertex groups) parented to `UniRigArmature` (16 bones `Bone_000`..`Bone_015`, auto-rigged, generic names); material `BakedMaterial` (base colour 2048², metallic/roughness 4096², normal 2048²); plus a stray `Icosphere` (42 verts, no material) to delete on import |
| `Fox.glb` | `Mesh0` (13,215 verts, 17,462 faces, 1 UV, 40 vertex groups, 497 loose shells) on `UniRigArmature` (40 bones: legs usable, ears/tail/pelvis deform badly), same `BakedMaterial` layout, same stray `Icosphere`; faces -Y (South), verified 2026-09-26 |
| `Rocks+Bushes.glb`, `Trees.glb` | not inspected yet |

Both creature GLBs face their front along glTF +Z (Blender -Y after import, South in
the pipeline) like the slime; verify on the first clay turnaround.
