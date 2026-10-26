# Source models (user attachments)

The eight **Ancients** (received 2026-09-26) have their own register:
[ancients/README.md](ancients/README.md) (Git LFS; built last in the queue).

Original 3D files the user supplied for Blender-pipeline rebuilds (attached
2026-09-25). They are the input of each asset's `build_master.py`; never edit
them in place, record every derived change (scale, shape, cleanup) in the
asset's `character.json`.

**Immutable originals** (all files, read-only, with `SHA256SUMS`):
`~/Desktop/Duskroot_Archive/source_models/2026-09-25_user_attachments/`
(the 2026-09-29 fragment mobs, with their reference images and the briefing: `…/2026-09-29_user_attachments/`)

| Original file | sha256 | Size | In the repo | Used for |
|---|---|---|---|---|
| `Slime_Modell.glb` | `e373c724aee1e53dedb3b098b8c274ccc651f63c524d2aff5b005ab16f0cb705` | 0.8 MB | `art/blender/creatures/slime/source/slime_source.glb` | Slime v3 (done 2026-09-26) |
| `Slime_Texture.glb` | `d6769b2c523197f92122614ac30ef0b64912e939da71e09688a27f026f40c871` | 3.9 MB | archive only | same faces as `Slime_Modell.glb`, plain white texture; not needed |
| `Moosling-With-Rig.glb` | `01e4da1ee425f3e5a4043f9b84911d0431cc58268748e21ffd5dfd5c6a9d1e3d` | 19.5 MB | `art/blender/creatures/moosling/source/moosling_source.glb` | Moosling rebuild (queue 2, done 2026-09-26) |
| `Fox.glb` | `ee7634889089ffb2f5b97f1c28378496224651fb6cae64f483e489d661f829a2` | 11.4 MB | `art/blender/creatures/fadenfuchs/source/fox_source.glb` | Fadenfuchs (queue 3, model gate 2026-09-26: GLB unchanged) |
| `Rocks+Bushes.glb` | `513d56dfabd2ed8c3d097374bd2a9d3f9a02c1bc1e37192f21a11b5cb23671c6` | 52 MB | archive; split per object in `art/blender/props/rocks_bushes/source/rocks_bushes_split.glb` (LFS, 57 objects, 20 k faces each) | bushes, rocks, crystal rocks (queue 4, built 2026-09-27) |
| `Meshy_AI_pixelart_relic_model_0926164928_image-to-3d-texture.glb` (2026-09-26) | `3b85258c81ddcc2763475737d9b85b189908eace036319a8ab89a0354298ee88` | 49 MB | `art/blender/props/ancient_traces/source/ancient_traces_source.glb` (LFS) | the six Ancient trace props; split per trace into `ancient_traces_split.glb` (LFS, `split_sources.py`), rendered by `tools/blender_pixel/props/world_props.py` (C+, 2026-09-27) |
| `Trees.glb` | `d452303e8ef5a6e0898d8cda525620ec8433cc856fbf69f613575e341877dfc8` | 241 MB | archive; split per object in `art/blender/props/trees/source/trees_split.glb` (LFS, 20 trees, 60 k faces each) | trees (queue 4, built 2026-09-27) |
| `Meshy_AI_Character_output-3.glb` (2026-09-29) | `977829b5de1ebe9df232718bd3be1d6d55dd284dbffb7490667422c80a5c9603` | 49 MB | `art/blender/creatures/glutkaefer/source/glutkaefer_source.glb` (LFS) | Glutkäfer (fragment mobs, `Documentation/domains/entities/fragment-mobs-brief.md`) |
| `Meshy_AI_Character_output-2.glb` (2026-09-29) | `31e9ae44fc4b22edd280a6b0f0fa365627fdf64e6d0e7ef8034fe234c2a70680` | 49 MB | `art/blender/creatures/eisschnepfe/source/eisschnepfe_source.glb` (LFS) | Eisschnepfe (fragment mobs) |
| `Meshy_AI_Character_output.glb` (2026-09-29) | `6bd1c79612ec48714e1083994911cd38f817ad6190096a6a99241490b142aa62` | 52 MB | `art/blender/creatures/kieselmolch/source/kieselmolch_source.glb` (LFS) | Kiesel-Molch (fragment mobs) |

Trees and Rocks+Bushes originals stay outside Git (Trees exceeds 100 MB). User
decision 2026-09-27: split per object, decimated, committed via Git LFS
(`tools/blender_pixel/props/split_sources.py`).

## What an inspection already showed (Blender 5.1 glTF import, 2026-09-25)

| File | Content |
|---|---|
| `Slime_Modell.glb` | `Mesh_0`, 35,134 faces, no rig, no UV |
| `Moosling-With-Rig.glb` | `Mesh0` (28,729 verts, 24,899 faces, 1 UV, 16 vertex groups) parented to `UniRigArmature` (16 bones `Bone_000`..`Bone_015`, auto-rigged, generic names); material `BakedMaterial` (base colour 2048², metallic/roughness 4096², normal 2048²); plus a stray `Icosphere` (42 verts, no material) to delete on import |
| `Fox.glb` | `Mesh0` (13,215 verts, 17,462 faces, 1 UV, 40 vertex groups, 497 loose shells) on `UniRigArmature` (40 bones: legs usable, ears/tail/pelvis deform badly), same `BakedMaterial` layout, same stray `Icosphere`; faces -Y (South), verified 2026-09-26 |
| `Rocks+Bushes.glb` | one merged `Mesh_0` (1.5 M faces, 3 × 2048² JPEG textures), 57 props lying on the ground plane |
| `Trees.glb` | one merged `Mesh_0` (7.7 M faces, 3 × 2048² JPEG textures), 20 trees standing in a 5 × 4 grid facing -Y |

Both creature GLBs face their front along glTF +Z (Blender -Y after import, South in
the pipeline) like the slime; verify on the first clay turnaround.

## Self-modelled prop sets (no external original)

World props batch 1 (user 2026-10-01/02) is modelled in Blender from
primitives, so there is no original file in the archive and no Meshy credits
were spent. The GLBs are in Git LFS, each with `<set>_split.json` and pattern
textures in `source/tex/`; a rebuild writes them again from the tools below.

| GLB | sha256 | Size | Objects | Built by | Used for |
|---|---|---|---|---|---|
| `art/blender/props/ruins/source/ruins_split.glb` | `277fa704278018e45f8b694070fedc49d1904f0745e016501074176726556766` | 2.9 MB | 29 (at most 4,858 triangles each) | `tools/blender_pixel/props/ruin_props.py` with `ruin_models.py` | pillar kit, rubble, arch, rune gate, plaza, pedestal and wall pieces (`ruin_*` props) |
| `art/blender/props/flora/source/flora_split.glb` | `8d4947c7c22464d4de431cc307e47a353e787898a457b9a661397de9bc922926` | 1.7 MB | 29 (at most 3,360 triangles each) | `tools/blender_pixel/props/flora_props.py` with `flora_bare.py` | flower clumps, ferns, leafy plants and round bushes, and the plants of the bare biomes stone, snow, desert and ash (`flora_*` props) |
| `art/blender/props/portals/source/portals_split.glb` | `6b97c79045d06538193081de95a02c655d5dd5482ea211098cb63ea2da00f3ef` | 6.1 MB | 8 (at most 11,176 triangles each) | `tools/blender_pixel/props/portal_props.py` with `portal_models.py` | the eight element portals (2026-10-21, approved, not placed; the Meshy portal pack below was inspiration only) |

The furniture GLB (`art/blender/props/furniture/source/furniture_split.glb`) is
built the same way, with the shared modelling kit
`tools/blender_pixel/props/model_kit.py`.

The user's four reference images for this batch (third-party style and shape
references only: nothing copied, traced or shipped) are archived read-only in
`~/Desktop/Duskroot_Archive/source_models/2026-10-01_world_props_references/`
with a `SHA256SUMS` file.

## Meshy downloads of 2026-10-20 (web UI, the user's paid plan)

Made by the user in the Meshy web UI on a paid plan (the user owns them).
Read as data and archived unchanged by `tools/meshy/meshy_intake.py` into
`~/Desktop/Duskroot_Archive/source_models/2026-10-20_intake_downloads/`
(`intake.json`, `SHA256SUMS`, preview sheets in `preview/`, one sheet per split piece in
`preview/split_v2` and `split_v3`). **The props, building pieces, portals and nature relics are
inspiration only** (user 2026-10-20). Their materials, colours and generic fantasy look do not fit
Duskroot, so the Duskroot versions are self-modelled in Blender like the ruins, and the element
portals come first. `tools/blender_pixel/props/split_sources.py` keeps their split specs, so a split
can be repeated from the archive at any time; the split GLBs are not kept in the repo. The creature
rows are candidates whose role is still open.

| Original file | sha256 | Size | Split (pieces) | Role |
|---|---|---|---|---|
| `Meshy_AI_Nature_Relics_Pack_1020130238_texture.glb` | `f13fe655a6a528f1bab851284c0976532e6d8d1e9233902dde1a0227acc800fe` | 56 MB | `nature_relics` (65) | inspiration: small nature props: mushrooms, stones, bones, fossils, flowers, ferns, moss, twigs |
| `Meshy_AI_Arcane_Workshop_Asset_1020125401_texture.glb` | `18676f3500b99f9a7bdfed6c91d582312be1863638b32639050a0fc25a932284` | 71 MB | `arcane_workshop` (72) | inspiration: interior and craft: lanterns, torches, barrels, crates, pillars, doors, machines |
| `Meshy_AI_Rustic_Timber_Stone_1020125347_texture.glb` | `6b30eb4d6748a39f0b78565fa0d3fbe70604e903d2dbbf12f2521ea25f52ed4d` | 57 MB | `timber_stone` (45) | inspiration: village and house kit: fences, palisades, crates, barrels, wells, posts, plants |
| `Meshy_AI_Violet_Stone_Dungeon__1020125418_texture.glb` | `78345acf8ab29c7d89ea6a5a69fcf8a57f02b1b39e776a2fcd8550a708f6578d` | 51 MB | `violet_dungeon` (17) | inspiration: boss rooms and dungeons: arch, pillars, obelisk, altar, throne, chest, well, walls |
| `Meshy_AI_Eight_Elemental_Porta_1020125134_texture.glb` | `5a621b401d981c6096b051a7ce47abc461c2942c7d0a41a8a3e69a5852607e1e` | 32 MB | `element_portals` (8) | inspiration: rift and dungeon entrances, one per element (what a portal does is the user's later decision) |
| `Meshy_AI_The_Arcane_Gateway_1020042759_texture.glb` | `c7c4fb50334d29dcbd683614006a0878535fc93ef11d296f7c866c4358f2f887` | 83 MB | `arcane_gateway` (1) | inspiration: rift and dungeon entrance |
| `Meshy_AI_Blacksmith_Bench_T3_1020025139_image-to-3d-texture.glb` | `61e2979ce91b6025026996a4aff949917d65878ea04bd37843e1a1268e7950c8` | 66 MB | `blacksmith_forge` (1) | inspiration: workshop or forge landmark |
| `Meshy_AI__1020030842_texture.glb` | `b3070da898e0e3f2aac708ade3eb87b9adc0e51d9a55b2ceabad811bd195fedc` | 23 MB | `dark_crystal` (1) | inspiration: cave or find prop (dark crystal cluster) |
| `Meshy_AI_Glacial_Fury_1020125100_texture.glb` | `6a3b5d312c28d8721e48b555dd5e8efb1efbeefc616d22fae9754b05a7c60a58` | 8 MB | archive only | creature candidate: frost lizard (11k triangles) |
| `Meshy_AI_ruby_stone_scuttler_3_1018122808_image-to-3d-texture.glb` | `fcaabc80f8233e446e64f144400fb2e47d515758b1abd794b2554fa198ea30a2` | 51 MB | archive only | creature candidate: ruby crystal crab, cave mob (not a replacement for the Erzknacker) |
| `Pig.glb` | `ce7bc60360f7f81ff95f4bba7be5ea9ffd66c4bbb0e0370be636b26519d0166b` | 13 MB | archive only | creature candidate, rigged (28 joints); very cute, needs a style rework (never chibi) |
| `Milo_Dog.glb` | `c65130a864e030f073f968b83d980fcf6de76783560bb0fe7ab4866968b8c9ef` | 15 MB | archive only | creature candidate, rigged (37 joints); same note |
| `Monkey_Boss.glb` | `0c9d7a73691c225962074f912a2a2807920f9efd6ecdd90e459cda432f145336` | 15 MB | archive only | creature candidate, rigged (66 joints); same note |

Still downloading at intake time (not archived yet): `Meshy_AI_Norway_Spruce_1_1020130350_texture.glb`
(4.5 M triangles, a tree) and `Meshy_AI_Verdant_Sentinel_1019164025_texture.glb` (1.9 M triangles).

## Meshy API: the Firnhauer pilot (2026-10-25)

The first raw models made through `tools/meshy/meshy_generate.py`, on the user's paid plan (the user owns
them). The plan is `Documentation/prompts/meshy/firnhauer_pilot.json`. The inputs are the approved Codex
references in `art/blender/creatures/firnhauer/reference/`. The steps were image to 3D mesh only (two adult
variants, one calf), then the user's pick (adult variant 1, the calf), then a retexture of the pick from
the same reference. That cost 80 credits in total (the manifest's `consumed_credits`).

Every original (all variants, thumbnails, `manifest.json`, `SHA256SUMS`) is in
`~/Desktop/Duskroot_Archive/source_models/2026-10-20_meshy_firnhauer_pilot/`. The archive folder carries the
plan's date; the run itself was on 2026-10-25.

| Repo file (LFS) | sha256 | Meshy tasks (mesh, texture) | Use |
|---|---|---|---|
| `art/blender/creatures/firnhauer/source/firnhauer_adult_source.glb` | `1ba3955652ad240622163ea90fb1f76500f7ff14da94c4579e544ec8b0fb5eb9` | `01a1739d-52d8-74e0-8f1f-ab1dea6b731f`, `01a173a7-4c46-72db-8d84-ee48cd07e35a` | Firnhauer adult (2.6 m at the shoulder), the master pilot |
| `art/blender/creatures/firnhauer/source/firnhauer_calf_source.glb` | `755babb9c71140c7ad8ff10c79203703f210f899655b7664143cbb6b4e31c63b` | `01a173a0-f518-7133-93fd-4f4e35320e50`, `01a173a8-6b61-7417-809d-a88a7dd9dc78` | Firnhauer calf (1.1 m at the shoulder) |

Both files hold one unnamed mesh (about 31k triangles, a 2k base-colour JPEG) and no armature. Each is 2 GLB
units long along glTF Z; which end faces front is checked on the first clay turnaround. The pipeline builds its
own rig from guide points (Meshy rigs bipeds only).

**Smart rigs (2026-10-26).** The user ran Meshy's smart rigging on our own GLB exports of the two masters
(rest pose, real metres, no rig). The results are the rig base since 2026-10-26; the guide-point rig is kept as
the fallback (`rig_scheme.py --rig guide`). Meshy scaled each to 1.7 units high; every vertex is a vertex of
the raw source above, scaled and lifted (matched to 0.01 mm). Originals with `SHA256SUMS` in
`~/Desktop/Duskroot_Archive/source_models/2026-10-26_meshy_firnhauer_smartrig/`.

| Repo file (LFS) | sha256 | Download | Use |
|---|---|---|---|
| `art/blender/creatures/firnhauer/source/firnhauer_adult_smartrig_source.glb` | `44692408f9131f03ced6f24130f07f14485d7913b981ba1988e9054c2e3e35f9` | `Meshy_AI_Character_output.glb` | adult: 34 bones (spine, shoulders, legs, tail, one head + trunk chain), x 1.21767, + 0.85 up |
| `art/blender/creatures/firnhauer/source/firnhauer_calf_smartrig_source.glb` | `8489f3995d99f3b5b0c852db805e9be72ef892dbe0a7614b246b5f15fcfb3bb0` | `Meshy_AI_Character_output-2.glb` | calf: 40 bones (as the adult plus ears and a 4-bone trunk), x 1.18885, + 0.85 up |

Blender's glTF importer adds an `Icosphere` (its bone display shape) beside the armature; the builder drops it and the armature (`drop_objects`).

## Fish references of 2026-10-23 (CC0, reference only)

Fetched for the fish palette (user 2026-10-23: "fetch fitting models from the internet"; downloads approved
in the question round, CC0/CC-BY base meshes allowed). Both are low-poly game fish, so they served only as a
reference for proportions and swim timing; every fish is self-modelled by code
(`tools/blender_pixel/fish/`, see `docs/pipeline/README.md` "Fish palette"). Nothing of them is in the
repository or the game.

**Immutable originals** (read-only, with `SHA256SUMS`):
`~/Desktop/Duskroot_Archive/source_models/2026-10-23_fish_references/`

| Original file | Source | License | sha256 | Size | Content |
|---|---|---|---|---|---|
| `Animated Fish Pack by @Quaternius.zip` | Quaternius, opengameart.org/content/animated-fish | CC0 1.0 (`License.txt` in the zip) | `c56a4bf3468e900ed9d881037334152dc203f93b656373347c8a7fc3dedb1855` | 1.0 MB | seven animated low-poly sea animals (three generic fish, dolphin, manta ray, shark, whale) as Blend, FBX and OBJ; the Blend files were never opened |
| `catfish_obj.zip` | gfroad, opengameart.org/content/3d-low-poly-catfish | CC0 1.0 | `e806ffd9f5eaa5731ed93ce4fe9abb9685ad870abd408cc7333217f815e90ea5` | 6 KB | a 284-polygon catfish (OBJ, no rig) |
| `catfish.png` | same | CC0 1.0 | `93eadacd983fe8013e4d050d259e1f312c39d468a4ffe4a3331690073e689f62` | 0.8 MB | its 1024² texture |
