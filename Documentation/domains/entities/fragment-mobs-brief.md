# Fragment mobs (the splinters): Glutkäfer, Eisschnepfe, Kiesel-Molch

Source: the user's technical briefing "Fragment-Mobs (Die Splitter)" and six
reference images plus three Meshy GLB models (2026-09-29). The verbatim German
briefing and the originals are archived read-only with `SHA256SUMS` in
`~/Desktop/Duskroot_Archive/source_models/2026-09-29_user_attachments/`.
Canon: fragment creatures carry a tiny share of an Ancient's force and are
**never bosses** ([ancients.md](../narrative-and-cultures/ancients.md) §3).
Plan: [plan/creatures.md §8.1](../../plan/creatures.md#81-fragment-mobs-user-2026-09-29).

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

## Build-session decisions (user, 2026-09-29, question rounds 3 and 4)

Asked at the start of the build session (branch `feature/fragment-mobs`).
Reference values for the numbers: player 100 health, walk 1.9 / run 3.9 m/s,
rift slash 22 damage; slime 60 health, 12 contact damage.

| Topic | Decision |
|---|---|
| Sizes | **Medium**: Glutkäfer 0.5 m high / 0.9 m long; Eisschnepfe 0.6 m perched / 1.4 m wingspan; Kiesel-Molch 0.45 m high / 1.3 m long. Checked on the prop stage like fox and moosling |
| Clips | **Complete list** (frame counts from the motion phases; style level per clip chosen later on neutral / deutlich / stark renders). Glutkäfer (8): idle 6, walk 8 (tripod gait), scratch 6, hiss 4, glutsporn 7, magma_spit 10 (1 s telegraph + spit), hurt 3, death 8. Eisschnepfe (10): perch 6 (icicle disguise), hop 6 (ground), takeoff 6, flap 6 (loop), glide 4 (loop), dive 7 (45° dive + strike), frostfieder 8, land 5, hurt 3, death 8. Kiesel-Molch (10): idle 6, walk 8, graze 6, still (rock pose), curl 5 + curled 2 (loop; uncurl = curl backwards), ram_windup 4 (scrape), ram 4 (sprint loop), stomp 8, hurt 3, death 8 |
| Values | **"Härter"**: health and damage +30 % over the balanced proposal, chase speeds near the player's run. Glutkäfer 104 health, patrol 1.2, chase 3.4 m/s; Glutsporn 18 + burn 4/s for 3 s; magma puddle (below 50 % health) 4 s, 6.5/s, slows 40 %; immune to flame, +25 % damage from water and frost. Eisschnepfe 72 health, glide 3.0, dive 10 m/s; Sturzflug-Stoß 29 (not interruptible); Frostfieder-Hieb 13 + chilled (−35 % speed, 2 s); retreats after 1–2 attacks for 4 s out of reach. Kiesel-Molch 156 health, walk 0.5, ram 4.5 m/s; Granit-Rammstoß 26 + 3 m knockback; Bodenerdbeben 10 + stagger 0.8 s within 2 m; Kiesel-Panzer below 40 % health: −80 % damage for 5 s |
| Spawns | **As proposed**: Glutkäfer only in ash fields, 60 % of the ash chunks, groups of 2–3; Eisschnepfe on snow ridges, 10 % of the snow chunks, single or a pair; Kiesel-Molch in the stone biome (caves later), 15 % of the stone chunks, single. Respawn like the slime (defeated cooldown) |
| Drops | **Scarce**: 2–5 units of the material and an 8 % chance of 1 element ingredient |
| Basalt | **New material Basalt** (buildable, dark grey columnar look, pixel icon, C hybrid look like the other materials); also the ground material of the ash fields |
| Ingredients | **Stored + one recipe each**: Glimmender Splitter, Frostdaune and Sedimentkern are stored in the matter memory (HUD, fusion list). Discoverable recipes (2 → 1 rule, free trying, +XP): Splitter + Basalt → Obsidian; Frostdaune + Water → Crystal stone; Sedimentkern + Sand → Sandstone. One ingredient yields 4 results (they are rare). Resonance use comes later |
| Ash fields | **All three variants as a mockup** first: obsidian ash (dark ash, black slag, fine slowly pulsing cracks), ember field (small lava pools, sparks, strong red cracks), cooled (grey ash dunes, cracks glow only at night); the user picks. Style reference `art/references/inspo/biomes/fantasy_biomes_24_tiles.jpg` |
| Effect HUD | **Icons + figure**: small pixel icons in HUD artefact style below the bars with a stepped duration ring, plus feedback on the player figure itself (embers while burning, rime while chilled, a sway while staggered). No screen filter (post-processing rule) |
| Dämmerkodex | **Eisklang = Eisschnepfe**: the existing teaser `eisklang` becomes the Eisschnepfe's entry (rune name until discovered). Claude drafts all three cards (kind, home, nature, lore, hint) in German, the user reviews them. Since the merge of `main` (2026-09-30) the entry is `eisschnepfe.json` (the teasers left `main`), every text in German and English |
| Co-op authority | **Host + saved**: effects live on the host in the world authority next to the vitals (serialisable, in snapshots); the client shows a slow at once and the host corrects it. Running effects are **saved** with the game (save-schema change), which the long avatar buffs (§17) need later |
| Ash fields (mockup round) | **Mix of A and B** (`artifacts/ash-mockup/ash_fields_mockup.png`): the dark obsidian-ash ground of A, near the lava lakes more glowing cracks and sparks like B |
| Lava lakes (user addition) | The ash fields get **lava lakes** rendered by a **shader**. Lava **hurts players and mobs** unless they resist (element, buff): inside a lake **25 damage/s plus burn** that lingers; a flame-element player takes 50 % less; a fire-ward buff (the buff system, later the avatars) protects fully; the Glutkäfer is immune. Walking in is allowed but costly |
| Creature texel density | Rendered at the current creature density (as fox and moosling); A7 re-renders all creatures at the player's density (size rule, 2026-09-29) |

## Review decisions (user, 2026-09-29, clip review and code check)

| Topic | Decision |
|---|---|
| Looks and glow | Glutkäfer look C (contrast, clear outer outline like the reference), Eisschnepfe and Kiesel-Molch look A; glow: beetle magma cracks + eyes, bird eyes + chest crystal + wing tips, molch eyes (subtle) |
| Pose style | **Neutral for all 29 clips** (all three levels rendered side by side in one preview page, `compare.py --creatures`) |
| Eisschnepfe feet | Flight feet follow the flight lift and move: tucked and lagging the beat in flap and glide, pressed back in the stoop and striking forward in the dive; the death poses lie flat on the ground and are not exaggerated |
| Walk speeds | The walk clips were too short for the brief's speeds. **Strides doubled**; walks play at most 12 fps, sprints are coupled to the speed (like the player's walk and run). Glutkäfer patrol **0.3 m/s**, chase **0.43 m/s** (the player walks away from it); Kiesel-Molch walk 0.5 m/s, ram **2 m/s** (was 4.5). The values row above is superseded for these speeds |
| Stagger | Blocks moving, jumping **and attacking** (fist and rift-tool slash) |
| Natural plates | Ledges and arches wear the **tone of their biome** in all biomes (dark in the ash fields; grove and forest slightly warmer/greener) |
| Old worlds | No generator version bump: old worlds get ash fields (they are deleted later anyway) |
| Code-check consequences | Hostile fragments keep out of plots and 4 m around lights (the A4.5 slime rule); a flier aloft is out of reach of fists and the rift tool; reach and the slag puddle count only on the same level; lava removed by an edit or covered by a floor does not burn; drops are seeded per individual |
| Sizes (checked) | Prop stage `-- fragments`: all three read on the projection of the chosen metric sizes (beetle 0.54 m high / 0.84 m long, bird 0.55 m perched, molch 1.3 m long) |
| Ash look (in-game review) | The stone set's moss is greyed to ash; fine glowing cracks lie **spread evenly** over the whole ash ground (terrain_top shader, cellular edges warped by noise, patches pulsing in steps); a dense glowing net only right at the lava edge (about 1 m, with the lava rebuild). Basalt and slag boulders come with the props queue |
| Lava (in-game review) | The round lava decals look unnatural. Wanted (user 2026-09-29/30): **real lava in the terrain**, lakes in **sunk basins** with rock banks, **lava streams** that fall down terrace walls, **uneven ash ground** (mounds and hollows), a **liquid, darker and calmer** surface (red/orange melt, yellow only in thin veins and the shore seam, some drifting crust plates); small steps inside a stream are fine. **Built on the water system of the A4.7 terrain branch** (streams, waterfalls, plunge pools and basins) as a second liquid, after that branch is merged into main (user 2026-09-30); a first lava-cell prototype on the old mesher is kept as a patch for reference. Until then the calmer decal pools stay. Lava keeps hurting at the surface only; creatures that burn keep out of it |
| Individual size | **Every creature its own size**, fixed by its entity id (the same on every host, new after a respawn): 0.85–1.2 weighted to the middle, an old animal (5 %) up to 1.3. It scales sprite and body, attack reach, damage and the strength of burns and knockbacks (linear), health (size^1.5, like the slime classes) and the drops (matter amount and ingredient chance). Speeds stay; walks play slower so the feet stay planted (`FragmentMob.individual_size`) |
| Lava rebuild (2026-09-30) | Built on the A4.7 water system and **approved**: lava springs in the ash fields, lava traces on inner ash (a cracked ash rim all round), every trace ending in a rounded lava lake, falls with a glowing curtain and embers, plunge pools, lava beds 2 steps deep, uneven ash ground. Frequency **as built** (nearly every ash field has a lava stream with a lake); **no lava within 48 m of the spawn**; water streams **end before the ash in a small basin** |
