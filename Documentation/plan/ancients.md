# Alpha plan — The Ancients

Decisions and specifications of §14 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §14.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 14. The Ancients (user decisions 2026-09-26)

Canon: [domains/narrative-and-cultures/ancients.md](../domains/narrative-and-cultures/ancients.md)
(eight Ancients, eight forces, resonance loop, three-tier lore, deliberately
open questions). Models: `art/blender/ancients/` (Git LFS).

### 14.1 Decisions

| Topic | Decision |
|---|---|
| Element palette v2 | **Light and Shadow removed**, **Storm becomes Water**, **Earth and Water added**. Base (terrestrial, selectable): nature, earth, water, flame, frost. Special (celestial, evolution only): sun, moon, star |
| Rarity | Sun, Moon and Star are **all extremely rare**, bound to lore (Slime spawns: 0.9 % celestial instead of 6 %) |
| Matrix | **Rebuilt** (ElementMatrix v2): each terrestrial element beats two and yields to two; sun > moon > star > sun; first pass, balanced in A6 |
| Ancients in the Alpha | **Teaser only**; the full resonance system is documented here and built after the alpha release (user 2026-09-30) |
| Moosling | Fragment of Sylvaroth; always nature (the former rare moon/star Moosling variants are gone) |
| Models | **Git LFS**; built **last** in the Blender queue, after the animals and props |

### 14.2 Done in the palette-v2 pass (branch `feature/ancients-elements`)

`Entity.BASE_ELEMENTS`/`SPECIAL_ELEMENTS`/`ELEMENT_TINTS`/`LEGACY_ELEMENTS`,
`ElementMatrix` v2, `RiftFx.STYLES` (water and earth slashes), world-menu
element choice with new texts, `ui.json`, player particle drift, Slime and
Moosling spawn elements, save migration (`SaveSchema.migrate_elements`),
`AncientRegistry` (static canon, no Entities), tests and domain docs.

### 14.3 Alpha teasers (confirmed by the user 2026-09-26, §13.12)

A3 teaser state (2026-09-26): **built** — rift remnants carry the signature
(colour + glyph) of the terrestrial Ancient of their biome; taking one shows
a lore card with the next of three approved tier-1 lines
([ancient-teaser-lines.md](../domains/narrative-and-cultures/ancient-teaser-lines.md)),
stored per player (readable collection with A7). Trace props: placement
built, art requested from the Blender pipeline
([ancient-traces-brief.md](../domains/narrative-and-cultures/ancient-traces-brief.md));
they stay invisible until the art exists.

| Phase | Teaser |
|---|---|
| A3 | Rift remnants carry the **force signature** of one Ancient (colour/glyph) and, when taken, show a **tier-1 line** (folk belief) about it; rare **trace props** as world finds (giant root, footprint in stone, frozen ruin shard, meteorite shard) |
| A6 | The element core in the energy tree names the player's force and its Ancient (tier-1 wording only) |
| A7 | The Moosling's Dämmerkodex entry hints at "something very old" in it; the Moosling reacts to Sylvaroth traces (looks up, stops) |
| A8 | A short silence/ambience cue near traces |
| Alpha release (moved from A9 with the store page, user 2026-09-30) | The store text mentions the Ancients as a mystery only |

No Ancient appears in full in the closed Playtest or the alpha release; no manifestation, no resonance
values, no dungeons.

### 14.4 After the alpha release (documented, not scheduled)

1. **Resonance manager**: per region a resonance value 0.0–1.0 per force,
   changed by player actions (restore a grove, clean a river, seal a moon
   rift), persisted in the world; authority-validated like terrain edits.
2. **Traces → observation → resonance → world reaction → manifestation →
   insight** as the loop; manifestations subtle (antler glimpse, silence).
3. **World generation** biased by resonance signatures and cross-force
   combinations (nature+water lush forest, nature+moon bioluminescence,
   earth+star crystal monoliths, flame+earth volcanic rifts, frost+water
   frozen cascades, sun+nature growth, moon+water dream waters).
4. **Dungeons** as resonance remnants (caves layer): growing root network,
   living mountain, shifting waterways, heating/cooling chambers, preserved
   ruin, night-changing rooms, non-euclidean star rooms.
5. **Fragment creatures** for further forces (never mini-bosses); Glutkäfer,
   Eisschnepfe and Kiesel-Molch moved into the Alpha (user 2026-09-29, §8.1).
6. **Consequences**: supporting one force can harm another (floods, blocked
   paths); no morality system.
7. **Three-tier lore** content; tier 3 stays open.
8. The **eight Ancient models** through the Blender pipeline (last in the queue).
9. **Avatars**: the player's temporary resonance form of an Ancient (costume,
   crack colour, aura, signature skill), §17.

### 14.5 Sylvaroth locomotion and world presence (user 2026-10-01)

Decisions for the test-stage Ancients (promo/dev only; §14.3 stays: no Ancient
in normal play):

The other seven Ancients are built to the same locomotion quality and world
contact from their first version (user 2026-10-02; AGENTS.md, both rules).

| Topic | Decision |
|---|---|
| Beat | Locomotion plays at the world's **100 ms beat** like the Moosling, so it fits the style of the world and does not look like stop-motion; still pixel art |
| Scope | **Locomotion only for now**: walk, charge, the quarter turns and the new gaits. Idle, emerge and the attacks stay as approved (slower beat) until his fight is designed; they move to the 100 ms beat with it, in one pass with a new render and review (user 2026-10-02) |
| New gaits | Start and stop transitions, a slow stride and a brisk march. The user approved the result on 2026-10-01 ("Die Animationen sind sehr gut geworden") and wants this quality for all other Ancients |
| Depth | He has real depth and does not look pasted on: ground contact (feet in the grass, a shadow per foot, earth on a strike) and motion in space (body bob, the world answers his steps) |
| Abilities | Abilities act on the world, also as gameplay (damage and knockback, cover and props react, terrain changes, water and lava react). For the Ancients **only on the test stage**; built complete and server-ready for later encounters |
| Hits | An Ancient's blows hit the player and every mob in reach, **on the test stage only**; he reacts to hits (flinch, stagger) but has **no health**; hit mobs and the player fly back visibly by the blow's force |
| World answer | Only heavy blows (Ancients, future big mobs) dent the terrain, permanently like rift edits, and plots with a rift core stay protected; what small mobs leave regenerates with time (flattened cover, prints). Props only rock (nothing breaks), trees shed leaves; water and lava answer (splash, sparks) |
| Test values | All blow numbers (reach, damage, push, dents) are **test values**; his fight is designed with the encounter |
| Promo | No promo or sequence video until the user asks; Blender frames and review images are allowed |

Built (WP3, 2026-10-01; reviewed and committed on branch
`feature/actor-world-contact` 2026-10-02, merged into main 2026-10-02): on the test
stage his clips deal blows through `WorldImpacts` (dealt by `AncientBlows`)
(test values): the slam (reach 5 m, damage 50, push 11, stagger 1.2 s, a dent
of radius 2.4 m x 2 steps, props rock within 16 m), the swipe combo (two arcs
of 150 deg, reach 3.2 m, damage 30, push 8), the root spikes (a stomp, then
five spikes along 2.0 to 7.4 m ahead, damage 35, push 7, each a small dent),
the thorn volley (three bands out to 7.3 m in a 70 deg fan, damage 18), the
roar (reach 8 m, no damage, push 7, stagger 1 s, props rock within 20 m), the
charge (a ram arc at each foot strike, damage 40, push 12), and emerge and
submerge, which shake the ground and props. Standing, he plays `hit_react` to
a hit, or `stagger` from 30 damage; walking or in the middle of a clip he does
not react (nor does a held pose, a capture still); he takes no damage. A
creature his blow hits flinches and goes on with what it was doing (user
2026-10-02); the player is thrown back by a hard blow, which all of his blows
are (7 to 12 m/s, from 5 m/s up). A plot with a rift core is never dented, the
player's own included. For steady captures `AncientStage.steady(app)` switches
the view tremor off and takes the player out of the blows (`--steady`).

The shared world-contact rule behind the depth and ability decisions is in
[creatures.md](creatures.md) (§8.2). State and technical details:
[docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01)
and the blows
([Abilities act on the world](../../docs/pipeline/README.md#abilities-act-on-the-world-worldimpacts-user-2026-10-01)).

### 14.6 Order and pattern of the eight Ancients (user 2026-09-30, 2026-10-02)

Decisions for building the Ancients (test stage only; §14.3 stays):

| Topic | Decision |
|---|---|
| Order | One after another in the order of `AncientRegistry`: Sylvaroth, Gaiathyr, Nerevyth, Pyrathos, Iskariel, Aurelion, Selunara, Astravae (user 2026-09-30). This replaces "built last in the Blender queue" of §14.1 |
| Sessions | When an Ancient is completely finished it is documented, and the next one is handed to a fresh session with the same pattern (user 2026-09-30, repeated 2026-10-02) |
| Pattern | Sylvaroth's: the Blender master with the briefing's rig, a natural stance, movement and combat clips with environment attacks and effects, the Duskroot pixel look C+, the user's review and the merge; then the game integration on the test stage with its sounds; then documentation and handover. Steps and references: [docs/pipeline/README.md](../../docs/pipeline/README.md#ancients-order-and-production-pattern-user-2026-09-30-2026-10-02) |
| Rigs | The briefing's archetype per Ancient ([docs/pipeline/ancients_briefing.md](../../docs/pipeline/ancients_briefing.md)); Gaiathyr is a golem colossus on fists and feet: its source is two-armed and stays so, the briefing's four-armed rig does not apply (user 2026-10-02, replaces the four-armed rig of 2026-09-30; §14.7) |
| Quality | Every Ancient meets the locomotion quality rule and the world contact rule from its first version (§14.5, user 2026-10-02) |
| Per Ancient | Size, clip list, gaits, effects, glow, sounds and the blows' test values are asked for each Ancient, not carried over from Sylvaroth |

State: **Sylvaroth complete** (2026-10-02; open: idle, emerge and the attacks
move to the 100 ms beat with his fight design, §14.5). **Gaiathyr complete** (2026-10-04,
§14.7: phase 1 approved by the user 2026-10-03, phase 2 built and merged into
main 2026-10-04, phase 3 documentation the same day; open: his fight, the blows
are test values; heavy-step variants per surface; the export's 127 MB in git).
**Nerevyth is next**: phase 1 is handed to a fresh session (2026-10-04); known
source notes: its back is too flat and its source has only 15 joints
(`art/blender/ancients/README.md`). The other five are queued.

### 14.7 Gaiathyr (user 2026-10-02 to 2026-10-04; complete)

Decisions of the Gaiathyr build session (phase 1: the Blender master, clips,
FX layer, pixel look and the review page; approved by the user 2026-10-03):

| Topic | Decision |
|---|---|
| Anatomy | The source model is **not four-armed**: a colossus on fists and feet (gorilla-like), two huge arms, two short pillar legs, no lower utility arms. It stays **two-armed as delivered**; the briefing's four-armed rig does not apply (replaces the four-armed rig of 2026-09-30) |
| Size | **6 m** to the crystal tip in the knuckle stance (about 5.5 m wide, 4.3 m deep) |
| Stance and gaits | **Knuckle-walker on fists and feet, four ground contacts.** A **four-beat** footfall (left foot, left fist, right foot, right fist; three limbs always stand) for the slow stride, the walk and the march; the charge is a **gallop** (both fists, then both feet). Paces: slow 0.45, walk 0.9, march 1.8, charge 4.2 m/s (cycles 4.0 / 3.2 / 2.0 / 1.0 s). Every gait has a start and stops, the charge too; on the spot he turns in steps of 45 degrees with the limbs in diagonal pairs. The locomotion quality rule (§14.5) holds from the first version |
| Start and stop lengths | They follow from the planted limbs, not from a free choice: a limb that stands through a start must end where the loop has it, so the body has to cover the gait's reach meanwhile. Starts: slow 2.4 s, walk 1.8 s, march 1.0 s, charge 0.8 s; stops: slow 2.4 s, walk 1.8 s, march 1.2 s, charge 1.2 s. The 1.0 to 1.5 s first proposed is not reachable for the slow stride and the walk; **kept as built** (user 2026-10-03) |
| Glow | The amber mineral veins, the chest core and the crystals. The baked texture has no bright chest core, so the glow rules take the orange seams of the chest front and the face as the core (kept so, user 2026-10-03) |
| Beat | **Every clip at the world's 100 ms beat from the start**, idle and attacks too (Sylvaroth's idle, emerge and attacks keep their approved slower beats, §14.5) |
| Clips | 39 clips (882 poses): stance; idle_ambient 4.0 s loop; walk_slow, walk_heavy, march and charge, each with `_start`, `_stop_l`, `_stop_r`; turn_left/right_45 (0.8 s) and turn_left/right_90 (1.6 s); emerge 4.0 s; submerge 3.2 s; stagger 1.6 s; hit_react 0.6 s; calm 4.4 s; rock_shell_close 1.2 s, rock_shell_hold 1.6 s loop, rock_shell_open 1.4 s; tectonic_leap 3.0 s (travels about 4 m); resonance_awaken 5.0 s; attack_primordial 4.0 s (two-fist slam, tectonic shockwave); fist_combo 3.0 s; basalt_pillars 3.6 s; boulder_throw 3.6 s; crystal_volley 3.2 s; roar 3.5 s (with a quake); chest_drum 3.0 s |
| Effects and dust | The FX layer (mandatory for every Ancient, [docs/pipeline/README.md](../../docs/pipeline/README.md#environment-attacks-with-self-modelled-effects-fx-layer-user-2026-09-30)): ground-torn parts wear the ground (debris, the shockwave's slabs and cracked ring, the mound, crack stars, the boulder, the slabs of the rock shell, rubble at the columns' feet); his own matter: hexagonal basalt columns with glowing seams, amber crystal shards, stone chips, the amber light ring; **modelled angular dust clouds** on the heavy impacts **in the ground's colours** |
| Ground sets | The review shows the ground-torn parts on grass (default), stone, snow, desert and swamp |
| Look | Body look **C+** like Sylvaroth and the props; FX layer C+ (the binding prop look) |
| Density | Sprite density `game_pixel_size` **0.030** like Sylvaroth |
| FX polygon limit | **Lifted:** the Blender-rendered effects have no polygon limit, but are built efficiently (replaces the 5-10k triangles per effect group of 2026-09-30 for new work; Sylvaroth keeps his approved budget). Gaiathyr's effects total about 25k triangles |

Built (phase 1, 2026-10-02) and approved by the user (2026-10-03: the clips,
the look, the start and stop lengths and the chest core above); in main.
Phase 2 (the runtime export, `AncientActor` on the test stage, ground contact,
blows with test values and the sounds) was built on 2026-10-04 on branch
`claude/peaceful-shaw-dea9e4` and merged into main (2026-10-04); phase 3
(documentation and the handover of Nerevyth) closed him the same day. Decisions
of phase 2 (user 2026-10-04):

| Topic | Decision |
|---|---|
| Blows | The session's proposal for the **test values** of all blows is accepted; his fight is designed with the encounter. Dents in the terrain only for the two-fist slam, the leap and the boulder throw (not the columns, not the fist combo); the rock shell and the chest drum both act (a push without damage) |
| Limb weights | Footfall weight: fists 10, feet 7 |
| Glow and light | The chest glow and the amber light are right as captured ("passt so") |
| Stage glade | The test stage's prop-free glade depends on the Ancient it is laid out for: `AncientStage.CLEARINGS_M` gives Gaiathyr 11 m (his column line and boulder reach 10 m), every other Ancient keeps `CLEARING_M` 6.5 m. `App.developer_ancient` names that Ancient (`--ancient=<id>` at launch, or a script sets it before `open_world(null)`; `capture_ancient_stage.gd` does). Checked headless: he walks 9 m east without a stop |
| Sounds | Character "stone with a deep voice": grinding rock, rumbling earth, a deep mineral hum and low crystal ring; roar and breath with a deep throaty animal voice. Variations: steps 4, voice (breath in and out, roar, hurt, calm) 5, the rest 3. 24 events `sfx_cr_gaia_*`, 84 takes, all signed off |

Left open (user 2026-10-04): the runtime export weighs 127 MB in git (Sylvaroth
47 MB) and stays as it is for now, the question returns when more Ancients
arrive; the capture tools (`capture_ancient_stage.gd`: the stride cut at 160
poses, the contact cell) are still sized for Sylvaroth and are adapted with
Nerevyth; heavy-step variants per surface come later with the audio package
(not decided); his fight is designed with the encounter.

State and technical details:
[docs/pipeline/README.md](../../docs/pipeline/README.md#gaiathyr-ancient-2-complete-2026-10-04).
