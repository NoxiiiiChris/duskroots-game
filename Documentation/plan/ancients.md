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

| Topic | Decision |
|---|---|
| Beat | Locomotion plays at the world's **100 ms beat** like the Moosling, so it fits the style of the world and does not look like stop-motion; still pixel art |
| Scope | **Locomotion only for now**: walk, charge, the quarter turns and the new gaits. Idle, emerge and the attacks stay as approved (slower beat) until the user decides |
| New gaits | Start and stop transitions, a slow stride and a brisk march. The user approved the result on 2026-10-01 ("Die Animationen sind sehr gut geworden") and wants this quality for all other Ancients |
| Depth | He has real depth and does not look pasted on: ground contact (feet in the grass, a shadow per foot, earth on a strike) and motion in space (body bob, the world answers his steps) |
| Abilities | Abilities act on the world, also as gameplay (damage and knockback, cover and props react, terrain changes, water and lava react). For the Ancients **only on the test stage**; built complete and server-ready for later encounters |
| Promo | No promo or sequence video until the user asks; Blender frames and review images are allowed |

The shared world-contact rule behind the depth and ability decisions is in
[creatures.md](creatures.md) (§8.2). State and technical details:
[docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01).
