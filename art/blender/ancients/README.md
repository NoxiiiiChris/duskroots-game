# Ancients — source models

User-supplied rigged + textured models of the eight Ancients (Desktop folder
`Duskroot_Models/Ancients`, received 2026-09-26). Lore:
[Documentation/domains/narrative-and-cultures/ancients.md](../../../Documentation/domains/narrative-and-cultures/ancients.md).

They are **inputs** for a later Blender-pipeline rebuild
(`duskroot-blender-sprites` skill, `docs/pipeline/`) into the Duskroot style;
nothing here is runtime art. **Build order**: scheduled last on 2026-09-26; since
the Sylvaroth pilot (user 2026-09-30) the Ancients are rebuilt one after another
in the order of the table below, each in its own session (state and pattern:
`docs/pipeline/README.md` "Ancients: order and production pattern", plan
`Documentation/plan/ancients.md` §14.6). Never edit the sources in place; record derived changes
in each asset's `character.json`.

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
normal). Sylvaroth is opened and rebuilt. Gaiathyr is opened and rebuilt
(2026-10-02 to 2026-10-04): it
faces -Y, is 1.70 GLB units tall to the crystal tip, 1.56 wide and 1.22 deep, has
one stray object (`Icosphere`) and is **not four-armed**: a colossus on fists and
feet with two huge arms, two short pillar legs and no lower utility arms.
Nerevyth is next (phase 1 in its own session since 2026-10-04). The
other six are not yet opened in Blender (orientation, scale, stray objects
unknown).

## Rebuilds

**Sylvaroth: complete (2026-10-02).** Rebuilt first as the pilot (user decision 2026-09-30): an own rig
after the user's Ancients briefing (`docs/pipeline/ancients_briefing.md`), procedural-then-stepped clips on a
natural stance (movement, combat, calming; 29 with the gaits of 2026-10-01) with self-modelled environment
effects as their own FX layer, master `sylvaroth/sylvaroth_master.blend`, built by
`tools/blender_pixel/characters/sylvaroth/build_master.py`. Its frames are posted into Duskroot pixel sprites
(user 2026-09-30): the FX layer in the binding prop look C+, the body in C+ too (the user's pick from three
looks). In the game he plays on the promo/dev test stage only (runtime `game/assets/runtime/ancients/sylvaroth/v2/`,
`AncientActor`, 17 sounds, locomotion and world contact). Details: `docs/pipeline/README.md` ("Ancients
pilot", "Sylvaroth in the game", "Environment attacks").

**Gaiathyr: complete (2026-10-04).** Rebuilt second (phase 1 built 2026-10-02 and approved by the user
2026-10-03, phase 2 built and merged 2026-10-04): Blender master `gaiathyr/gaiathyr_master.blend` + `textures/`, built by
`tools/blender_pixel/characters/gaiathyr/build_master.py`; its own rig after the briefing's hierarchy, all four limbs
(fists and feet) on IK, 39 clips at the world's 100 ms beat (gaits planned with `creature_gait.py`), the FX layer,
the C+ look and the review page. The model stays two-armed as delivered (user 2026-10-02): the briefing's
four-armed rig does not apply to it. In the game he plays on the promo/dev test stage only
(`--stage=ancient --ancient=gaiathyr`): runtime `game/assets/runtime/ancients/gaiathyr/v1/` (968 palette strips,
127 MB), `AncientActor` with four ground contacts, blows with test values, 24 sounds. Open: his fight (designed with
the encounter), heavy-step variants per surface, the export's size in git. Details: `docs/pipeline/README.md`
"Gaiathyr", plan `Documentation/plan/ancients.md` §14.7.

**Nerevyth: next** (phase 1 handed to a fresh session on 2026-10-04; see "Known fixes before the rebuild").

Then Pyrathos, Iskariel, Aurelion, Selunara and Astravae, each by the same pattern
(`docs/pipeline/README.md` "Ancients: order and production pattern"). User decisions 2026-09-30: the briefing's
rigs apply to every Ancient (Gaiathyr is the exception, above); every Ancient gets combat clips with
environment attacks and FX; boss fights end in calming, never death.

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
