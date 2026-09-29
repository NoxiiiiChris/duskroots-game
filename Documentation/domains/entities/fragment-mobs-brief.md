# Fragment mobs (the splinters): Glutkäfer, Eisschnepfe, Kiesel-Molch

Source: the user's technical briefing "Fragment-Mobs (Die Splitter)" and six
reference images plus three Meshy GLB models (2026-09-29). The verbatim German
briefing and the originals are archived read-only with `SHA256SUMS` in
`~/Desktop/Duskroot_Archive/source_models/2026-09-29_user_attachments/`.
Canon: fragment creatures carry a tiny share of an Ancient's force and are
**never bosses** ([ancients.md](../narrative-and-cultures/ancients.md) §3).
Plan: [alpha-plan §8.1](../../alpha-plan.md).

## Decisions (user, 2026-09-29, two question rounds)

| Topic | Decision |
|---|---|
| Technique | **Blender pixel pipeline** like Slime, Moosling and Fadenfuchs: the Meshy GLBs are the source models, rigged and animated in Blender, rendered as C+ sprites in **eight directions** (`OctantFacing`); behaviour, values and attacks follow the briefing. Not 3D mobs in Godot (the briefing's CharacterBody3D / glTF animations / PBR 2048² do not apply) |
| When | **now, as an own package** on its own branch (like the Fadenfuchs), independent of A5; fragments come into the Alpha (supersedes "after the Playtest" of alpha-plan §14.4.5 for these three) |
| Eisschnepfe look | **the reference wins**: raptor-like bird with crystal wings and short legs (not the briefing's long-legged wader) |
| Drops | **matter + element ingredient**: material into the matter memory (basalt, ice, pebbles / stone) plus a rare element ingredient (Glimmender Splitter, Frostdaune, Sedimentkern) for fusion and resonance; no items (no-inventory rule, alpha-plan §5) |
| Glutkäfer habitat | **new ash fields**: small volcanic zones in the stone mountains (dark ground, slag, glowing cracks) as a generator extension; the beetle spawns there; style reference for this and every future biome: `art/references/inspo/biomes/fantasy_biomes_24_tiles.jpg` (closest tiles: Firelands, Obsidian Wastes, Infernal, Sulfur Barrens) |
| Status effects | **all as briefed** (damage, burn, slow, stagger, knockback): the user's explicit go for changing the player's movement through these effects; a general **buff / debuff system** is built with them (the avatars of alpha-plan §17 reuse it later) |
| AI | **state machine now** on the existing creature basis (Entity, FSM component); the move to brain B of the neuro-AI research comes with A7 |

## The three creatures (from the briefing)

| Mob | Force · Ancient | Behaviour | Ecology |
|---|---|---|---|
| **Glutkäfer** (ash runner) | flame · Pyrathos | hostile, aggressive, territorial | breaks down ash and glowing slag in volcanic zones, defends its territory |
| **Eisschnepfe** (frost-crystal flier) | frost · Iskariel | hostile, lurking, dive ambush | silent hunter on permafrost ridges, strikes when the frost silence is broken |
| **Kiesel-Molch** (granite runner) | earth · Gaiathyr | neutral, reactive-defensive | lives on scree slopes and in caves, ignores the player, defends itself by curling up and ramming |

### Glutkäfer

- Look: compact six-legged insect, segmented armour of deep-black obsidian and
  basalt, strong front pincers for digging and ramming, glowing magma cracks
  between the plates (pulsing red / orange / yellow emission). Serious,
  primeval, no cartoon. Reference: `art/blender/creatures/glutkaefer/reference/`
  (palette: near-black, dark grey, brown, red, orange, pale yellow).
- Idle / patrol: zigzag runs over ash fields, scratches the ground now and then.
- Aggro: on sight at ~8 m or loud mining noise; hisses, the glow rises.
- Attack 1, **Glutsporn**: fast pincer bite / stab (physical stab damage and a light burn over time).
- Attack 2, **Magma-Ausschüttung**: telegraphed below 50 % health; stands still
  1 s, wing cases lift a little, spits a burning slag puddle that burns 4 s and
  slows movement.
- Passive: fully immune to flame; takes +25 % damage from water and frost.
- Drops (as decided): basalt (matter), **Glimmender Splitter** (flame
  ingredient; the briefing: resonance catalyst, torches).

### Eisschnepfe

- Look (reference wins): a bird of translucent, sharp-edged ice-crystal
  feathers over pale bark-like plumage, glowing cyan eyes, a crystal gem on
  the chest, crystal claws; palette navy, taupe, sand, sky blue, ice white.
  Rime particles at the wing tips.
- Idle / perch: sits motionless on rock ledges (disguised as an icicle /
  crystal) or glides in wide silent circles over snowfields.
- Aggro: the player sprinting fast nearby, or crystals / ice blocks being smashed.
- Attack 1, **Sturzflug-Stoß**: dives in at 45° from the air; high first-strike damage that pierces.
- Attack 2, **Frostfieder-Hieb**: a close wing beat that fans out ice shards; slows the player for 2 s ("chilled").
- Retreat / reposition: after one or two attacks flies briefly out of reach to strike again.
- Needs a flight layer: altitude over the heightfield, ledge perches, dive
  and glide (the briefing: raycasts for ceiling / cliff detection).
- Drops (as decided): ice (matter), **Frostdaune** (frost ingredient).

### Kiesel-Molch

- Look: flat, sturdy four-legged newt with a broad body and a curved tail;
  back armour of layered pale granite, river pebbles and sandstone plates with
  fine moss in the joints; **no lava glow**, pure natural stone; calm lizard
  eyes (amber).
- Idle / graze: creeps slowly over rocks, grazes moss, or lies completely
  still as an "ordinary rock".
- Aggro: only after direct damage; otherwise ignores the player and other beings.
- Defence, **Kiesel-Panzer**: below 40 % health pulls in head and legs and
  becomes a closed boulder (+80 % damage resistance for 5 s; collision and
  damage multiplier change while curled).
- Attack 1, **Granit-Rammstoß**: scrapes with the front paws, sprints and
  rams with the stone skull (high impact damage and knockback).
- Attack 2, **Bodenerdbeben**: small area stomp with both front legs;
  staggers the player within 2 m.
- Drops (as decided): pebbles / stone (matter), **Sedimentkern** (earth
  ingredient; the briefing: upgrade for earth tools and Gaiathyr resonance).

## Source models

| Mob | Meshy file | In the repo |
|---|---|---|
| Glutkäfer | `Meshy_AI_Character_output-3.glb` | `art/blender/creatures/glutkaefer/source/glutkaefer_source.glb` |
| Eisschnepfe | `Meshy_AI_Character_output-2.glb` | `art/blender/creatures/eisschnepfe/source/eisschnepfe_source.glb` |
| Kiesel-Molch | `Meshy_AI_Character_output.glb` | `art/blender/creatures/kieselmolch/source/kieselmolch_source.glb` |

All three: one `Mesh0` of ~19–22 k triangles on a generic auto-rig
(`Bone_NNN`), 4096² baked textures (base colour, normal, metallic /
roughness), **no animations**, height normalised to 1.7 units (the real size
comes from the size rule). Bone setup the briefing asks for (the Blender rig
target): beetle hexapod (hip, six legs of three bones, head, two mandibles,
two wing cases); bird (torso, neck, head, beak, two legs, two wings of three
segments plus feather bones); newt (spine 1–3, tail of three bones, four legs
with IK, head). Clips the briefing names: idle, walk, attack, hurt, death,
plus the special ones above (magma spit, dive, glide, perch, curl up, ram,
stomp).

## Still to ask in the build session

Sizes beside the player (size rule, prop stage), clip list and frame counts
per clip, health / damage / speed values, spawn rates and group sizes, the
ash-field look (mockup), how the buff / debuff system shows effects in the
HUD, drop amounts, the Dämmerkodex entries (texts, hints), and co-op authority
for status effects.
