# Ancients — source models

User-supplied rigged + textured models of the eight Ancients (Desktop folder
`Duskroot_Models/Ancients`, received 2026-09-26). Lore:
[Documentation/domains/narrative-and-cultures/ancients.md](../../../Documentation/domains/narrative-and-cultures/ancients.md).

They are **inputs** for a later Blender-pipeline rebuild
(`duskroot-blender-sprites` skill, `docs/pipeline/`) into the Duskroot style;
nothing here is runtime art. **Build order (user decision 2026-09-26): the
Ancients are rebuilt last**, after the other animals and props in the
pipeline queue (Moosling, fox, trees/bushes/rocks/crystals) stand; see
`docs/pipeline/README.md` and alpha-plan §14. Never edit the sources in place; record derived changes
in each asset's future `character.json`.

**Immutable originals** (read-only, `SHA256SUMS`):
`~/Desktop/Duskroot_Archive/source_models/2026-09-26_ancients/`

The `source/*.glb` files are versioned with **Git LFS** (user decision
2026-09-26; pattern in the root `.gitattributes`, LFS OID = the sha256 below;
~330 MB in total). Run `git lfs install` once per clone; restore a missing GLB
from the archive and check its hash.

| Ancient | Force | Original file | In the repo | sha256 (GLB) | Joints | Verts |
|---|---|---|---|---|---|---|
| Sylvaroth | Nature | `Sylvaroth Nature Ancient.glb` (21.3 MB, no PNG) | `sylvaroth/source/sylvaroth_source.glb` | `a122c83acb3f7ac24d19a453fce6af86aa48ac263282cf12c71cd0e9a44374c9` | 34 | 24,739 |
| Gaiathyr | Earth | `Gaiathyr Earth Ancient.glb` (59.8 MB) + `.png` | `gaiathyr/source/gaiathyr_source.glb`, `gaiathyr_reference.png` | `83ed03a47b55de4a9ec447573cca284d7e9ca9c5a32e4fdd0572cc00b61ac020` | 25 | 19,528 |
| Nerevyth | Water (file says "Storm/Water") | `Storm:Water Ancient.glb` (46.7 MB, no PNG) | `nerevyth/source/nerevyth_source.glb` | `67adf25762e9ec07b35b1f7703598874b6c68aee24a5e11c46b8293dd965f686` | 15 | 24,336 |
| Pyrathos | Fire | `Pyrathos Fire Ancient.glb` (53.6 MB) + `.png` | `pyrathos/source/pyrathos_source.glb`, `pyrathos_reference.png` | `ad86358b848e6a492c6c03c4fdc95c85a3f992702ef637e1ade681812051eac1` | 94 | 20,633 |
| Iskariel | Ice | `Iskariel Ice Ancient.glb` (46.6 MB) + `.png` | `iskariel/source/iskariel_source.glb`, `iskariel_reference.png` | `f60a2c81e930429f61bbe19f935e24e3e74a94550e6d540c36239aa4d6a367ed` | 57 | 27,690 |
| Aurelion | Sun | `Aurelion Sun Ancient.glb` (39.8 MB) + `.png` | `aurelion/source/aurelion_source.glb`, `aurelion_reference.png` | `e1184269fa24b58d9d1b304dcba32b773eb063274e98ce8517c6d29a930b0385` | 26 | 24,359 |
| Selunara | Moon | `Selunara Moon Ancient.glb` (40.5 MB) + `.png` | `selunara/source/selunara_source.glb`, `selunara_reference.png` | `590f96b9d4b29b18cc8d953b233723a5094d5b86eda6b0b247ca64fc27a850eb` | 49 | 22,150 |
| Astravae | Star | `Star_Ancient.glb` (22.0 MB, no PNG) | `astravae/source/astravae_source.glb` | `00b19b2adb2a10f801c36b8e9e8d95809f86a9518452875e6bfc3ca138ae52ba` | 74 | 26,759 |

Header inspection (glTF JSON, 2026-09-26): each file has one mesh, one skin
(auto-rig with generic `Bone_NNN` names, like Moosling/Fox), no animations and
one `BakedMaterial` with three images (base colour, metallic/roughness,
normal). Not yet opened in Blender (orientation, scale, stray objects unknown).

## Pilot rebuild: Sylvaroth (2026-09-30, branch `feature/ancients-pilot`)

Sylvaroth is rebuilt first as the pilot (user decision 2026-09-30): an own rig after the user's Ancients
briefing, 17 procedural-then-stepped clips on a natural stance (movement, combat, calming) with
self-modelled environment effects as their own FX layer, master `sylvaroth/sylvaroth_master.blend`, built
by `tools/blender_pixel/characters/sylvaroth/build_master.py`. Its frames are posted into Duskroot pixel
sprites (user 2026-09-30): the FX layer in the binding prop look C+, the body in C+ too (the user's pick from
three looks); no game integration yet; the other seven follow after the user's review. Details: `docs/pipeline/README.md`
("Ancients pilot", "Environment attacks"). User decisions 2026-09-30: the briefing's rigs apply to every
Ancient (Gaiathyr is a golem with the four-armed rig); every Ancient gets combat clips with environment
attacks and FX; boss fights end in calming, never death.

## Known fixes before the rebuild

- **Nerevyth: the back side is too flat** (user note 2026-09-26) — must be
  reshaped before or during the rebuild.
- Nerevyth has only 15 joints for a serpent body; likely too few for a
  flowing spine — check in Blender.
- Sylvaroth, Nerevyth and Astravae have no reference PNG.

## Runtime rule for the later sprites

Ancient sprites must follow the binding world-sprite lighting rule (merge
`ba99f42b`, 2026-09-26): lit like the ground they stand on, via
`game/art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc`
(`DR_SPRITE_WORLD_VERTEX` + `DR_SPRITE_WORLD_NORMAL`) or
`WorldSpriteLight.attach(sprite)`; never `SpriteBase3D.shaded = true`.
