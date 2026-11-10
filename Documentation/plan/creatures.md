# Alpha plan — Creatures

Decisions and specifications of §8 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §8.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 8. Creatures

- Catching like **Pokémon Ranger, plus element**: draw loops around a creature
  with the tool; it attacks the energy line and touching breaks it; enough
  loops bind it; the player's element changes difficulty/effects.
- Caught creatures: **companion** (one active), **field abilities** (help
  building/exploring), **base residents** (later production), **collection**
  (the Dämmerkodex "Wesen" chapter, §15.2; discovery XP).
- The Moosling is canonically a **fragment of Sylvaroth** (`AncientRegistry`,
  always nature). The flame, frost and earth fragments (Glutkäfer,
  Eisschnepfe, Kiesel-Molch) are built (§8.1, 2026-09-30); the others (water,
  sun, moon, star) come after the alpha release with the avatars (§14.4;
  decided as "after the Playtest", moved on 2026-09-30).
- Slime is the **combat test** for the tool's fight mode (no priority on
  broad mob content). Moosling is the natural first catchable companion.
- **Fadenfuchs** (user 2026-09-26/27): in the game as a rare wild animal
  (element per individual, 30 % juveniles). Catching arrives with the A7
  mechanic, then its companion behaviour (follow, attack against slimes; clips
  exist). Catching a second animal swaps the active companion; the previous one
  is **not released** but stored, later parked in the base. Juveniles are
  catchable and grow up later. Details: `docs/pipeline/README.md` "Fadenfuchs".
- **Taming, companions, residents, combat and variants** (user 2026-10-17,
  concept workshop): catching, companions and residents in
  [taming.md](taming.md); guards, night forms and fights in
  [combat.md](combat.md); the rare variants in §8.3.

### 8.1 Fragment mobs (user 2026-09-29)

Three fragment creatures come into the Alpha **now, as an own package** on
their own branch (like the Fadenfuchs): **Glutkäfer** (flame · Pyrathos,
hostile, new ash fields in the stone mountains), **Eisschnepfe** (frost ·
Iskariel, hostile flier, dive ambush on snow ridges) and **Kiesel-Molch**
(earth · Gaiathyr, neutral, curls up and rams). Biome style reference (ash fields and
every future biome): `art/references/inspo/biomes/`. Blender pixel pipeline from
the user's Meshy models (eight directions, C+), state machine now (brain B
with A7), drops as matter plus a rare element ingredient, status effects as
briefed with a general **buff / debuff system**. Brief, decisions and open
points: [domains/entities/fragment-mobs-brief.md](../domains/entities/fragment-mobs-brief.md).
Build-session decisions (2026-09-29, branch `feature/fragment-mobs`): medium
sizes, the complete clip list, the "härter" values, scarce drops (2–5 matter,
8 % ingredient), a new buildable material **Basalt**, the three ingredients
stored in the matter memory with one fusion recipe each, three ash-field
mockup variants, effect icons + figure feedback in the HUD, Eisklang becomes
the Eisschnepfe's codex entry, effects host-authoritative **and saved**.

Status (2026-09-30): WP1–WP8 are built on `feature/fragment-mobs` (shared
creature builder, all 29 clips, buff/debuff system, ash fields, AIs and
spawner, Basalt and ingredients, v1 runtime export, individual sizes, and the
lava as a second liquid of the A4.7 stream system, approved by the user) and
merged into `main` on 2026-09-30 (`8ae9bd6d`). Build state, verification and
open points: [progress/fragment-mobs.md](../progress/fragment-mobs.md).

### 8.1a Cave creatures and elementals (user 2026-10-09)

For the caves of A4.8 the user picked four creatures: the **Hohlspinne** (lurks on a thread from above and on
walls, hunts in the dark and backs off from light; its crescent wears the rift's element), the
**Glimmfalter** (a peaceful glowing swarm that wanders from find to find; single moths are vulnerable), the
**Erzknacker** (an armoured beetle that carries its vein's ore and defends the vein) and the **Kiesel-Molch**
with cave spawns. On the same day the user added **elementals**: floating figures after the user's image for
all eight elements, each with its lower body in a whirl of its element. They are the caves' **mini bosses**:
one per element for now (the mage is dropped for the time being), 1.90 m, resting as a heap that puts itself
together when the player enters its chamber. They are built in their own sessions; look, clip list, the
fist's behaviour, values, names, drops and the chamber rule were decided on 2026-10-10 (the brief's third table). Since
the concept workshop of 2026-10-17 ([dungeons-and-bosses.md](dungeons-and-bosses.md)) only earth and flame come
into the Alpha, and an elemental calms and comes back after some game days (replacing "it does not come back").

None of them has a Meshy model: they are **self-modelled in Blender** through the pixel pipeline, with no
triangle limit and at the highest quality. Every decision (looks, sizes, behaviour, clip lists, paces, the
model gate with the rebuilt Glimmfalter) is in
[domains/entities/cave-creatures-brief.md](../domains/entities/cave-creatures-brief.md); how the models are
built is in `docs/pipeline/README.md` "Self-modelled creatures". State 2026-10-09: the three models, their
rigs and all clips are approved and exported as runtime v1 (with the web lump and the rock splinters as small
figures; `docs/pipeline/README.md` "Cave creatures: rigs, gaits and clips"); the game side is built (2026-10-10:
actors, minds, the key-ramp swap, cave spawns; brief, "The game package as built"; the user's play test is open).
The cave space and the spawn sites belong to the cave package. The spawn sites were decided and built on
2026-10-16 (plan/world.md §3.2 row "Caves: creature spawn sites"; brief, "Spawn sites"): the warden's chamber
in the deepest hall of a medium and a hard cave (protected placeholder pillars; an element whose warden is not
built leaves it empty), the arrival hall as a shelter, light keeping the Hohlspinne's sites empty, the Erzknacker
moving to another vein, and slimes of the rift's element in every cave (always there, their level by the rift).

The wardens' boss rooms (A4.8, user 2026-10-24/25, built 2026-10-24 to 26; [boss-rooms.md](boss-rooms.md), plan/world.md
§3.2 row "Caves: boss rooms") put earth and flame into rooms of their own in caves of layout version 2: the warden
keeps to its hall and is woken at the seal, the hall is a shelter, the nearest player in it is its target; at zero
health it **calms** for 3 game days and comes back (`CaveResidents.calm`; an old-rule slain warden reads as calmed).
`WardenEncounter` holds the fight on the host (co-op health, participants, each one's drop, the first victory per
element and player in the `findings` block). The fight runs from the library's data where nothing is drawn
(`ElementalExport.fights_from`, the shared `MobProjectile` flies unseen), and a late joiner receives the warden's
whole state (`ElementalState`); no new attacks, clips or art.

### 8.1b Twelve new wild creatures (user 2026-10-16)

From a research on elemental toy creatures (generic animal archetypes only, never a toy's design) the user picked
twelve new creatures for water, sun, moon and the biomes without an animal of their own: Firnhauer, Fächerluchs,
Felsunke, Furchenassel, Ruinenkrebs, Schlickschnapper, Knollenkeiler, Regenstelzer, Schlackwühler, Glasstachler,
Dämmermaki and Rankenschlund. All except the rooted Rankenschlund are catchable; caught hostile creatures become
normal companions; of the Firnhauer only the calf is catchable, grows up and is planned as a mount. Of the twelve only
the Firnhauer is built (pilot, `feature/firnhauer-pilot`, 2026-11): adult, juvenile and calf with every clip, their
effects and their light, in the game on a test stage alone (`--stage=firnhauer --play`; no mind, herd, drops or spawn
before A7); looks, distance rules, Codex mockups and the open points are in
[domains/entities/new-creatures-brief.md](../domains/entities/new-creatures-brief.md).
Their raw models come from Meshy (user 2026-10-20: image to 3D from the Codex mockups, `tools/meshy/`, skill
`duskroot-meshy`), turned into the Duskroot look by the Blender pixel pipeline; the Firnhauer is the pilot. The cave
creatures and the elementals stay self-modelled.

### 8.1c Fish: living water (user 2026-10-23/24)

Thirteen Duskroot fish kinds, each a real species stylised with one element built into the body: Glutforelle
(flame), Schieferbarsch (earth), Frosthecht (frost), Moosrücken (nature), Nebelwels (water), Sonnensegel (sun),
Mohnfeder (nature), Mondsteinstör (moon), Kieselgroppe (earth), Kristallsalmler (frost, caves), Tropfsteinschmerle
(earth, caves), Mondschleier (moon, magic) and Sternlaterne (star, magic); 30 colour morphs, self-modelled by
code (`tools/blender_pixel/fish/`, [pipeline README](../../docs/pipeline/README.md) "Fish palette"), with the
approved clips swim, sprint, hover, start, stop, 45-degree turns and snap, a jump for three kinds and a rest on
the bed for four. Sizes are the player's density; the small kinds are 35 cm, the large ones up to 1.5 m.

Decided for the game (user 2026-10-24):
- **Two stages.** Stage 1 "living water" is its own track once creature package 7 (the `Creature` base,
  `CreatureLook`, the sheet system) is in main: runtime export with 6s sheets, a swimming body, spawning, minds,
  schools, presentation and status. Stage 2 (catching fish, fishing with the rift thread, fish as food, rare
  element deviants) follows [taming.md](taming.md): fishing and fish as food after the alpha release (§1.4);
  whether fish join the alpha's catchable kinds is asked when A7 starts.
- **Status.** Peaceful and hittable: health with the mob bar after the first hit; a defeated fish drops its
  element's fish material (names asked when built). Catchable only in stage 2.
- **Predators.** The Frosthecht and the Nebelwels hunt small fish and schools with their snap; they never attack
  the player.
- **Schools.** Mohnfeder, Kristallsalmler and Sternlaterne swim in real schools of 6 to 12 (separation,
  alignment, cohesion on the host, mapped onto 45-degree facing and the clips): they turn together, burst apart
  at danger and gather again.
- **Habitat and density.** One to three groups per water by its size (a pond one, a lake up to three), large
  predators alone and rare, planned per chunk from the seed; never in frozen water or lava. The cave kinds live in
  cave waters only; Mondschleier and Sternlaterne live in the special waters (mountain lakes, flooded craters and
  sinkholes) until the magic biome is generated (A4.9), then there too.
- **Reactions.** To the player wading, swimming or running at the bank; to blows into the water and rift work at
  the bank (a draining pond sends them to the water left, else they vanish); to the time of day (glowing kinds
  more active at night, bottom fish resting by day, jumpers jumping at dusk) and to rain (more jumps).
- **Look under water.** A sprite shader tints a fish towards the water's colour by its depth and hides it with a
  hard edge below a limit (no screen filter, no raster); jumpers break the surface with spray and rings.
- **Wild fish are not saved;** they are rebuilt from the seed like every wild creature.
- **F1 runtime export (built 2026-10-25, in `main` since 2026-10-25; user answers 2026-10-24):** the morphs are forms of one kind (the Slime's pattern): `game/assets/runtime/creatures/fish_<kind>/v1/` is the first morph, `v1_<morph>/` each other, the plain `library.json` (schema 2) names them in `forms` (label, element, plain, glow colour of a glowing element); the pivot is the body's middle (the axis over the fish's lowest point, `anatomy.Model.axis_z`); `runtime.swim` holds the length, the paces in m/s, the turns, the loops, a jumper's phases and whether a bottom fish rests; the strength and reach of a glowing kind's real light are decided with the depth look (F5). 30 folders, 7,496 frames byte-identical to the approved review export, each packed into 6s sheets (one page each, imports pinned); the sheets are released (F2b, user 2026-10-25, all 13 kinds) after the window comparison `capture_sheet_compare.gd --kind=fish_<kind>` (every form, 336 shots by day and night, sheets/frames/sheets identical), each folder's row in `sheet_release.json`. Tool `tools/blender_pixel/fish/export_fish.py`; tests `test_fish_libraries.gd`, `test_fish.py`.
- **F2 the swimming body (built 2026-10-25 on `claude/fish-f2`; user answers 2026-10-25):** `Fish` (a
  `Creature`, `game/scripts/entities/fish/`) with `FishSwim`. It glides at the pace of the clip it shows while its
  poses change at the 100 ms beat, on `BeatLoops`, the beat `FragmentFlight` now shares (hover, swim, sprint, rest
  for the four bottom fish; start and stop between hover and the strokes; a 45-degree turn clip per octant); it swims
  where it faces. **Depth bands** after the real models, a third of the water column each (surface: Mohnfeder,
  Sonnensegel, Sternlaterne; middle: Glutforelle, Schieferbarsch, Frosthecht, Kristallsalmler, Mondschleier; bottom:
  Moosrücken, Nebelwels, Mondsteinstör, Kieselgroppe, Tropfsteinschmerle; `game/data/creatures/fish.json`, written by
  `tools/blender_pixel/fish/fish_table.py` with each kind's back and belly over its axis from its anatomy). **Wading
  water** is allowed while the belly clears the bed (5 cm; a hard rule, the body is lifted over a rising bed at
  once); there its back breaks the surface with a ripple on each beat it moves; it takes no stroke on to where the
  water ends, its belly would touch the bed or lava begins, looking as far ahead as it needs to stop (its snout,
  its braking distance and one tick), and its snout never glides past the water's edge. **No shove:** within its
  own length past another body's edge (the player, every mob) it dives under it, 10 cm under its feet, where the
  water under that body allows, else it turns away first (none of its way toward the body) and closes on it no
  further than its snout at the body's edge; its body collides only with walls, rocks and pieces. **Jump** (Glutforelle, Sonnensegel, Mondschleier): a
  ballistic arc under the world's gravity (24 m/s^2), its belly one body length over the surface at the top (about
  0.4 s in the air), forward at its jump clip's pace, the takeoff pose bringing it up to the surface, the rise and
  fall poses held, the top for its own pose, a splash leaving and entering; it leaps only where its whole leap
  (takeoff, arc and entry at the jump pace, a tick more for each) comes down in water and ends with its snout in
  it, and in the water its snout keeps to it; when it jumps is F4's. Fixes of 2026-10-29 (user picks after an
  audit, verified and checked by Codex; `FishLeap`): water under its whole way (read every 5 cm), no body within its
  reach of its way, in the air too it closes on no body past its edge; each tick in the air moves at the tick's mean
  speed (the first tick rose without gravity: the top was 18 % too high); where the water is gone under it in
  flight it falls to the ground and lies there stranded (it dived into the air and hung). On dry ground it is
  stranded (noted once). Ponds join with F3 (a world-level pond surface; today the water model, the courses and
  filled pits). Checked by `game/tests/test_fish_swim.gd` (50 checks: a sprinting Frosthecht at the bank, head-on at a mob on a
  shelf and a leap at a flat bank among them) and the table tests in `test_fish.py`.
- **F3 habitat and spawning (built 2026-10-26 on `claude/fish-f2`; user answers 2026-10-25):** `FishHabitat`
  plans a chunk's fish from its world's generator alone (natural water: nothing spawns in water the player dug or
  filled, though a fish may swim in where it joins its water; wild fish are not saved): per 16 m chunk 0 to 3 groups
  by its share of water (3 cells at least). A group's kind fits its anchor cell's water (brooks above the lakes'
  level, rivers that flow, still lakes, special waters: craters, sinkholes, mountain lakes; a cave's lakes and
  brooks), the climate round it and, for the rare ones (Frosthecht, Nebelwels, Mondsteinstör: alone), deep water;
  never ice, a frozen brook or lava. **The waters table** (user 2026-10-25): brooks and rivers Glutforelle (stone,
  grove, ash) 2-3, Sonnensegel (grass, grove, desert) 2-4, Kieselgroppe (stone, grove, forest) 1-2; lakes and rivers
  Mohnfeder school 6-12 (grass, grove, swamp), Schieferbarsch 3-5 (stone, grass, grove), Moosrücken 2-3 (grass,
  forest, swamp); deep lakes Frosthecht (stone, snow, forest), Nebelwels (swamp, forest, grass), Mondsteinstör (every
  climate but desert); caves only Kristallsalmler school 6-12, Tropfsteinschmerle 1-3; special waters Sternlaterne
  school 6-12, Mondschleier 1-2. One form a group, the kind's first about half the time, the others sharing the rest;
  each fish its own size within 15 % of its kind's (body, sprite and paces). **Natural ponds stay without fish** (user
  2026-10-25: a pond is a 1.5 cm film on flat ground, no basin). The table lives in `game/data/creatures/fish.json`
  (schema 2: waters, climates, group, deep, rare, school and the export's forms, written by `fish_table.py`).
  `FishSpawner`, a part of `MobDirector`, brings a group into a resident chunk once its form's library is loaded (the
  chunk plan, so the ring ahead loads it too; a cave's fish are asked for at its mounting and hold the director's
  readiness, so the passage opens with them), places each fish at its spot inside its group's chunk and settles it
  into its band before its first tick (a spot the water no longer takes, or over ground with no collision yet, stays
  empty: a bed is never made up) and frees them with the chunk. Checked by
  `game/tests/test_fish_habitat.gd` (over 2,304 chunks of one seed: 1,563 groups, all eleven overworld kinds, lakes,
  rivers, brooks and special waters, the first form 0.49; a cave's lake holds only the cave kinds and its libraries
  hold the readiness of a loader on threads; the spawner on the swim stage, no fish over unbuilt ground) and
  `test_fish.py`.
- **F4 minds and schools (built 2026-10-26 on `claude/fish-f2`; user answers 2026-10-26):** `FishBrain` (a
  RefCounted mind per fish, ticked before its body, its rolls from a generator seeded by its spawn id, looking round
  every 0.1 s) only sets the fish's wishes, its leaps and snaps. **Free roaming** (no home): a heading kept 3-8 s or
  turned up to 90 degrees, at once away from what blocks it; it hovers a quarter of its turns, a glowing kind by day
  more than half. **Shy, coming back:** it flees at a sprint for 2.5 s from the player in the water within 3 m, the
  player running (faster than 3 m/s) on the bank within 5 m, a blow into the water or digging within 6 m and a
  hunting predator within 3 m; then it keeps still 3-6 s and swims back to where it fled from (12 s at most) and
  roams on. **Rest:** the four bottom fish that rest lie on the bed by day (the creatures' day parts,
  `SlimeHabitat.part_of_day`). **Leaps:** a jumper's chance is about one a minute by day, six times that at dusk,
  three times in rain (`DuskrootWorld.state.weather`); a leap wished for rises out of the band toward the surface.
  **Schools** (`FishSchool`): one heading for the school, its members steered by separation (1.5 body lengths),
  alignment and cohesion; a member that flees leaves it (the school bursts) and is drawn back once calm.
  **Predators** (Frosthecht, Nebelwels; `predator` in fish.json): hungry every 40-90 s, they hunt the nearest fish
  of at most half their length within 6 m at a sprint and at its height, snap near it (the body's snap clip, its bite
  at the second pose) and **eat** what the bite reaches (gone until its chunk is planned again); they never attack the
  player. A fish left on dry ground (its water drained) vanishes after 1 s. Fish roam out of their spawn chunk, so
  `FishSpawner` frees a fish with the chunk it swims in (one that swam on into a resident chunk stays, and its own
  chunk's next visit does not bring it twice). `MobDirector.noise` (digging) and `WorldImpacts.landed` reach the
  fish through their spawner. A school lives while any member does (members roam into other chunks) and its
  members spawned again join it; a prey is eaten once however many bites reach it in a frame; a snap's lunge keeps
  clear of every body as swimming does, and a flight stops a snap. No shove, sharpened: a fish closes on a body it
  can dive under no further than the body's edge until it is under it (a sprint or a snap outruns its dive).
  Checked by `game/tests/test_fish_mind.gd` (52 checks: roaming, the same spawn id roaming alike, fleeing and coming back, the bank, rest by day, leaps, a
  school's shape, burst and gathering, a school kept across an eviction, a Frosthecht eating one of a school, two
  bites on one prey, a snap toward a body on the shelf and one floating over deep water, a stranded fish
  vanishing, the fish cap).
- **F5 the look under water (built 2026-10-26 on `claude/fish-f2`; user picks 2026-10-26 on the pictures of
  `game/tests/capture_fish_depth.gd`):** `FishLook` (presentation only) tints a fish toward the water's colour by
  its depth, a tenth of it just under the surface and 60 % at 1.2 m, and draws none of its pixels below 1.2 m: a
  hard edge, no raster (`depth_cut` in `dr_creature_water.gdshaderinc`, honoured by the crack glow and halo shaders
  the fish wear; far below and so off for every other creature). Picked from four variants (0.8 m/50 %, 1.2 m/60 %,
  1.8 m/70 %, the whole fish hidden): B with the cut line. **Glow colour (user 2026-10-29, on
  `artifacts/fish-glow/glow_bank_night.png`):** a glowing form's glow and halo take its glow colour
  (`element_tint` on its passes, `Fish._ready`), as its cracks and its light do; they were white. **Light:** a glowing form carries a real light in its
  glow colour, energy 1.2 and 3 m reach, dimmed by the same share and dark below the limit, shown within 24 m of
  the point the camera looks at, through the one budget of every creature's effect lights (`EffectLights`, at most
  six shown); a school has one light (its first member's, reaching further per member). In
  open water it lights nothing visible (the surface takes no light, the bed is hidden), at the bank little; its
  effect under water is tuned with the visual finish (A8.5, user 2026-10-26). **Surface:** a leap leaving and
  entering the water splashes with a wave (`Footfalls.splash`), a fish wading with its back out ripples
  (`Footfalls.ripple`). Checked by `test_fish_swim.gd` (41 checks, the look and the light budget among them).
- **F6 status and drops (built 2026-10-27 on `claude/fish-f2`; user answers 2026-10-26/27):** `FishVitals` (a
  RefCounted part of `Fish`, its `Entity` record) gives a fish health by its kind's size class, by the kind's body
  length: small under 0.5 m 12 (Kieselgroppe, Tropfsteinschmerle, Kristallsalmler, Sonnensegel, Sternlaterne,
  Schieferbarsch, Mohnfeder, Glutforelle, Mondschleier), middle under 1 m 25 (Moosrücken), large 50 (Frosthecht,
  Mondsteinstör, Nebelwels), times its own size. Blows find it through `WorldImpacts.QUARRY_GROUP`: `strike` hits it
  like a creature (its edge half its length round it, the same level), and the aim, a projectile's flight and the
  lightning beast find it like another animal (`WorldImpacts.targets`; user 2026-10-27), but it is no world actor,
  so it never holds a creature's blow (`BlowHold`), draws a probe or changes how fish keep clear of bodies. Hit, it flees as from a
  fright, whoever dealt the blow, and its health shows from then on (`MobBars`, its kind named: Ember Trout /
  Glutforelle, Slate Perch, Frost Pike, Mossback, Mist Catfish, Sunsail, Poppyfin, Moonstone Sturgeon, Pebble
  Sculpin, Crystal Tetra, Dripstone Loach, Moonveil, Star Lantern; registered at its first hit, not at its spawn);
  defeated, it vanishes at once in a water ring and bubbles (`FishLook.vanish`,
  `Footfalls.bubbles`, the particle preset `bubbles`) and is gone until its chunk is planned again, as an eaten one.
  Its fall leaves one Gräte (a large fish one or two) and, with 30 %, the scale of its kind's element, credited to
  the player's matter memory like a fragment mob's drops (`MobDirector.credited_actor`; the scale with the
  ingredient drop's sound); the roll is seeded by its spawn id and its count of falls. The materials are appended to
  `MaterialRegistry.IDS` (`fish_bone`, `scale_<element>` in `Entity`'s order; ingredients whose use is decided
  later), named Gräten, Moos-, Erd-, Nebel-, Glut-, Frost-, Sonnen-, Mond- and Sternschuppe (Fish Bones; Moss, Earth,
  Mist, Ember, Frost, Sun, Moon, Star Scale). Their icons (eight individually painted scales and the bones, user
  2026-10-27) are in ability icons v8 (`ability-icons.md`). Checked by `game/tests/test_fish_vitals.gd`.
- **F7 the fish stage (built 2026-10-27 on `claude/fish-f2`; user answers 2026-10-27):** `--stage=fish --play` (or a
  script setting `app.developer_stage = FishStage.ID` before `open_world(null)`) opens the world of seed 1 on the shore of the nearest lake with a deep
  part (`FishStage.find_lake`: FishHabitat's still water, 60 cells at least, 8 of them deep, under 900 so the sea is
  passed; seed 1's is 744 cells, 177 deep, found in about 2.5 s at the start), on open ground beside its deep cell
  nearest the spawn (`GeneratedWorld.spawn_pick`, `TerrainSpots.near` with any climate). The mobs and the wild fish
  stay off; every form of every kind (30) swims as a group of its kind's natural size (the middle of its range; a
  school as a school, the rare ones alone) within 30 m of the start, so the chunks round the player hold them, the
  deep kinds on deep cells, groups 4 m apart (`FishHabitat.members_round`, shared with the world's plan). Its
  predators are fed (they never hunt here). A group comes once its chunk is resident and comes back with it. Checked
  by `game/tests/test_fish_stage.gd` (the lake, the shore, the plan, the real app as the stage: every form comes).
- **Fish performance (user 2026-10-26: the frame rate dropped visibly near fish):** measured with
  `game/tests/bench_fish.gd` (the real game, seed 1, by the nearest river: 120 fish in 13 chunks; windowed, in a
  measuring window, the two runs back to back): before 30.5 fps with the fish and 50.3 without, their bodies 9.7 ms a
  physics tick, their minds 1.1 ms, their looks 0.4 ms; after 38.6 and 50.0 fps, 3.9, 0.4 and 0.3 ms (a pair earlier
  that day on a quieter machine: 25.6 -> 56.8 fps with the fish, 60.3 and 57.8 without). What changed, the picture unchanged: a fish
  reads the water's surface over a 0.5 m terrain column again only after 6 ticks (`FishSwim.COLUMN_TICKS`), the bed
  always by a ray at the point itself (an edge under water can lie inside a terrain column, Codex 2026-10-26; the
  bodies 4.0 ms then; regression in `test_fish_swim.gd`), under a fish holding its place every 6 ticks; holding its
  place it does not look ahead, the actors are
  gathered once a physics frame for every fish, its headings are worked out once per facing; the alarm asks only the
  predators; its look sets a shader parameter only when it changed and its light every 0.25 s.
- **Fish cap (user 2026-10-27, after 3 fps in a world of many lakes: 486 fish loaded round the player):** at most
  `FishSpawner.MAX_FISH` (120) fish swim at once, the nearest groups first, as Minecraft's mob cap. A planned group
  comes only whole and only while it fits under the cap, else it waits with its chunk (`FishSpawner.waiting`); every
  `BALANCE_S` (1 s) the nearest waiting group comes when it fits, else takes the place of the farthest swimming group
  when it lies `SWAP_MARGIN_M` (16 m) nearer the player and fits once that group has left (one group a turn; the
  margin keeps a group at the edge from coming and going); else the nearest waiting group that fits takes the free
  places (user 2026-10-29: no group leaves for one that cannot come, no free places behind a group too big for
  them). A group released for room waits at its planned spots, its school made anew when it comes back;
  a fish eaten, defeated or stranded stays gone until its chunk is planned again, also across a swap. A chunk
  leaving takes its waiting groups with it. `--no-fish-cap` (`FishSpawner.OFF_SWITCH`) leaves the cap out for a
  reading's comparison. Checked by `test_fish_mind.gd` (a cap of 6 and two groups of 4: the second waits whole,
  the nearer takes the farther's place both ways, an eaten fish stays gone, a small group takes free places a big
  one cannot, no swap for a group that would not fit). A school's light and burst are its first living member's
  (`FishSchool.first`, 2026-10-29). Readings in `performance.md` §10.

Pulled ahead (user 2026-10-24), independent of package 7: **W0 "reactive water"**: rings round standing figures,
a waterline foam rim, a wave field on the one water surface, drift plants bobbing on it and a pile-up wave and
wake in streams, built into `LiquidWake`, the water surface include and the prop shaders (no parallel system).
The fish push their waves into the same field.

### 8.2 World contact and locomotion quality for every actor (user 2026-10-01)

The Sylvaroth locomotion review (gaits with start and stop transitions, the
100 ms beat, per-foot ground contact) was approved on 2026-10-01 ("Die
Animationen sind sehr gut geworden"). The user wants this quality for all
other Ancients and for all mobs and characters.

**The locomotion quality is a binding rule** (user 2026-10-01, CLAUDE.md
"Locomotion quality rule"): everything that walks moves at the 100 ms beat
with start and stop transitions, planted feet and per-foot ground contact.
Every future mob, character and Ancient is built to it from its first version,
like the world contact rule. The Rifthollow and the existing mobs (Slime,
Moosling, Fadenfuchs, Glutkäfer, Eisschnepfe, Kiesel-Molch) did not meet it;
the package that brings them to it is worked figure by figure, each figure in
its own session with its own questions, review and approval (user 2026-10-02;
state and decisions in "Locomotion rework package" at the end of this section).
Done and approved: Moosling, Rifthollow, Fadenfuchs, Kiesel-Molch and, since
2026-10-08, the Glutkäfer (tripod walk and scuttle, quick step turns instead
of a hop, a natural stance, an extended rig, four idle variants; details in
`docs/pipeline/README.md` "Glutkäfer (runtime v2)"), the Eisschnepfe
(2026-10-09) and, as the last figure, the Slime (2026-10-09): the package is
complete.

**One world-contact rule for all actors** (player, every mob, Ancients, future
ones):

- ground following, including rift edits;
- collision;
- edit occupancy by the real body radius;
- step sound by surface plus dust, snow or splash;
- water (wading) and lava by one rule;
- steps and falls are animated, no teleporting; companions teleport only at a
  really far distance;
- drawn between the physics ticks (30 Hz with Godot's physics interpolation
  since 2026-10-27, `PhysicsRate`, `performance.md` §10): every creature is
  switched on as it enters (`ActorContact.enter`), a walker's pose step is
  drawn at once (`ActorContact.stepped`, user 2026-10-27: the step stays
  hard, the planted foot never slides), a teleport too (`ActorContact.reset`);
  a middle-tier creature is drawn where its tick left it and eased by
  `SimTiers`. What follows a creature each frame (bars, bubbles, the cover's
  push) reads where it is drawn (`get_global_transform_interpolated`).

**Abilities act on the world, also as gameplay:** damage and knockback, cover
and props react, terrain changes, water and lava react. Ancients only on the
test stage (alpha-plan §14.3 stays), built complete and server-ready for later
encounters.

Work packages (WP1 to WP3, branch `feature/actor-world-contact`, are merged
into main 2026-10-02; the rework is its own package, decided 2026-10-02):

| Package | Content |
|---|---|
| WP1 | Committed on branch `feature/actor-world-contact` (`5c11aed1`, merged into main 2026-10-02): Sylvaroth locomotion, `ActorFeet`, `Footfalls`, `CameraTremor`; see [docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01) |
| WP2 | Committed on the same branch (`949b9180`, 2026-10-01, merged into main 2026-10-02; `main` with the Rifthollow movement batch is merged into the branch, `31414518`): `ActorContact`, the shared world contact of every mob (ground following, steps hopped and drops fallen, wading, trudging and lava by the player's rules, edit occupancy by the real body radius, surface sound and particles for every stride and landing, the companion jumping to the player only beyond 30 m); the Ancient stands in it too (no hops) and is stopped by what stops a mob; facts below, implementation in [docs/pipeline/README.md](../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01) |
| WP3 | Built on top of WP2 on the same branch (2026-10-01); built, reviewed and committed on branch `feature/actor-world-contact` (2026-10-02), merged into main 2026-10-02: `WorldImpacts`, abilities acting on the world as gameplay (every ability is a blow: damage and knockback for the player and the creatures in reach, cover and props react, heavy blows dent the terrain, water and lava answer), Ancients on the stage only; the four user decisions of 2026-10-02 (hard blow throws, light blow nudges; `BlowHold`; flinch and go on; steady shots); facts below, implementation in [docs/pipeline/README.md](../../docs/pipeline/README.md#abilities-act-on-the-world-worldimpacts-user-2026-10-01) |
| Then | The same locomotion quality (100 ms beat, start and stop transitions, feet data, per-foot contact) for the other seven Ancients and for all mobs and characters; the Rifthollow and the six existing mobs form the locomotion rework package, worked figure by figure, each in its own session (shared foundation + Moosling done and approved 2026-10-02, Rifthollow done and approved 2026-10-03 (branch `claude/practical-vaughan-4f0ada`, merge into main pending the user's OK), then Fadenfuchs, Kiesel-Molch, Glutkäfer, Eisschnepfe, Slime; see the subsection at the end of §8.2) |

WP2 as built:

- **`ActorContact`** (`game/scripts/entities/contact/actor_contact.gd`, new,
  shared, simulation only): one per mob body. It keeps the body on the ground
  under it every physics step, also when a rift edit moves that ground.
  Walking toward a rise of 0.4 m or more that `MobFooting` lets it climb
  (about 1 m without a plate overhead) the body gathers 0.1 s and hops (the
  sprite flies an arc, `lift()`), but only where the way is free (`test_move`:
  a step that is part of a cliff, or has a rock on it, is a wall: no hop); a
  drop of 0.4 m or more is fallen with gravity (a body killed in the air comes
  down); smaller steps are eased by the sprite at 1.5 m/s (below the ground
  cover's landing speed, so an eased step presses no crater; a rise that was
  not hopped is eased over at most 0.4 m). An attack's own movement (a
  fragment mob's bite lunge or ram) does not break off for a hop. `pace()` is
  the player's rule (`WorldGait`, since `main` is merged in: wading at a lake
  shore 0.55, a pond or lava 0.7, trudging through snow and swamp 0.85);
  `in_lava()` and `lava_ahead()` use `WorldRoot.lava_at` and
  `GeneratedWorld.lava_cell`; the signals are `touched_down(drop, hopped)` and
  `entered_water`. Every body joins the group `world_actors` with its radius in
  the meta `body_radius`; `WorldRoot.of(node)` finds the world.
- **Mobs on it:** Moosling; Fadenfuchs (its former private hop and fall code
  became the shared rule, it keeps its jump and fall clip frames); the fragment
  mobs; the Slime (`SlimeBrain` owns the contact); the Ancient (the same
  `ActorContact`, without hops; `AncientActor` tests each stride with
  `test_move` against cliffs, solid props, pieces and deep-water lids, ends the
  walk through the gait's stop and emits `blocked(at)` before `arrived`).
- **Lava:** fragment mobs as before (burn by their flame factor, stop at the
  edge unless immune); the Slime now burns (`DuskrootWorld.LAVA_DPS`) and keeps
  out of lava (a flame slime is at home in it since 2026-10-09: it neither
  burns nor stops); Moosling and Fadenfuchs keep out of lava but take no
  damage (they have no hurt or death path).
- **Deep water** (movement package II, user 2026-10-23/24/25; `ActorWater`,
  `game/scripts/entities/contact/actor_water.gd`, one per contact, built
  2026-10-25): deep water's lids (`PhysicsLayers.DEEP_WATER`) hold every mob;
  only a water form (at home in `WATER`: the water Slime) passes them, floats
  with 15 % of its height under the surface and hops there as on land, steered
  by its own mind. Any other body a shove carries in floats sunk (two thirds
  of its height under, head and back out) and paddles to the nearest bank at
  0.6 m/s with its walk clip whatever its mind wants (`ActorContact.steer`):
  Moosling and Fadenfuchs with their walk, the fragment mobs with their
  slowest gait in a state of their own (`paddle`: a recoil plays its hurt
  clip to its end first; ashore it takes up its fight with the player, else
  what it did, as after a flinch), the Slime hopping (its hops and lunges go
  through the same steering, `SlimeMotion._move`); at a bank it can climb it
  hops out. The bank
  is looked for in rings round the body in a fixed order, one whose way
  through the water is free; a bank it comes no 0.1 m nearer within 2 s is
  given up for the next (noted in the log); a flier aloft passes over deep
  water. By itself no body that is no water
  form steps into water deeper than it stands in (a filled pit has no lids).
  Under water its sprite is tinted like the swimming player: every creature
  shader includes `dr_creature_water.gdshaderinc` and `CreatureLook` sets its
  water line from the contact (the albedo half toward the player's water
  colour, glows dimmed). Every mob also walks over a gap narrower than its
  body (`MobFooting.bridged`, the player's rule since 2026-10-23). Not yet:
  Ancients and Elementals float but neither paddle nor are tinted (their
  `LayeredFigure` holds no contact); own swim clips may come with A7. Checked
  by `game/tests/test_mob_water.gd` and `game/tests/test_mob_footing.gd`.
- **Companion** (tamed Moosling): jumps to the player only beyond 30 m (was
  22 m, and also whenever it was stuck for 1.2 s or the player stood on
  another level); blocked by a cliff or wall it now waits 2 s and tries again.
- **Seen and heard:** every creature stride also reports a footfall (the
  surface's step sound 6 dB under the creature's own, a small puff in the
  ground's colours or a splash); a landing after a hop or fall plays the
  surface sound 4 dB louder with a puff that grows with the drop; stepping into
  lake water plays `sfx_wx_splash_enter` with a splash; the Slime's landing
  after each hop reports a footfall. Since `main` is merged in, `Footfalls`
  also carries the gait presentation for everyone (gait step sounds, wading
  splashes and water rings, the trudge kick-up) and `FootstepDust` reports the
  player's strides through it with main's values. Footfall weights (1 is the
  Rifthollow): Moosling 0.4, Fadenfuchs 0.3 (scaled by its variant), Slime 0.5
  x its size class, fragment mobs by kind x their size (Kiesel-Molch 0.8,
  Eisschnepfe 0.3, Glutkäfer 0.4), Sylvaroth 8.
- **Terrain edits:** the occupants are the player (0.32 m) and every body in
  the group `world_actors` with its real body radius (before: 0.35 m for every
  body, and the Ancient was not counted).
- **Checked:** the prop stage "creatures", day and night, is pixel-identical to
  the baseline before the package (all nine creature entries standing). A
  scratch run with the real game: Kiesel-Molch and Glutkäfer hop a 0.5 m step
  (phases WINDUP, JUMP, landing reported); all six mob kinds run 4 s with
  their AI without errors; pace 1.0 on dry ground and 0.7 in a pond; the
  occupants list carries the real radii; the Ancient marching into the forest
  is blocked, takes the stop clip and emits `arrived`.
- **Open (known limits):** ponds slow a body but do not count as water for the
  splash (the same as for the player); Moosling and Fadenfuchs cannot burn;
  `MobFooting.HEADROOM` (1.0 m) still assumes mobs no taller than the large
  slime (the 6 m Ancient would pass under a plate); mobs do not collide with
  each other; mobs without jump clips hop with their walk clip.

WP3 as built (2026-10-01, on the same branch; built, reviewed and committed on
branch `feature/actor-world-contact` (2026-10-02), merged into main 2026-10-02;
implementation and numbers in
[docs/pipeline/README.md](../../docs/pipeline/README.md#abilities-act-on-the-world-worldimpacts-user-2026-10-01)):

- **Decisions (user 2026-10-01, binding):** abilities act on the world also as
  gameplay. *Terrain:* only heavy blows (Ancients, future big mobs) dent the
  terrain, permanently like rift edits, and plots with a rift core stay
  protected; what small mobs leave are marks that regenerate with time
  (flattened cover, prints). *Props:* they only rock (nothing breaks); trees
  shed leaves. *Hits:* an Ancient's blows hit the player and every mob in
  reach (test stage only); the Ancient reacts to hits (flinch, stagger) but
  has no health; mob attacks can hit other mobs, but mobs avoid striking each
  other; hit mobs and the player fly back visibly by the blow's force. Water
  and lava answer (splash, sparks).
- **Decisions (user 2026-10-02, binding):**
  1. *Only a hard blow throws the player back.* A push of 5 m/s or more
     (`WorldImpacts.THROW_MIN_PUSH`) applies the status effect "knockback" for
     0.3 s (`ActorContact.PUSH_SECONDS`) with the knockback clip; a lighter
     blow applies the new quiet status effect "nudge" for 0.15 s
     (`WorldImpacts.NUDGE_SECONDS`): a small step of about 0.2 m, the hurt
     gesture stays, no knockback clip, no cue, no dust (`StatusEffects.DEFS`
     flag "quiet", `StatusEffects.quiet(id)`, `push_velocity(thrown_only)`,
     `PlayerStatusBody.read`, `StatusFeedback`). Hard today: the Kiesel-Molch's
     ram (its own knockback effect, 15 m/s), the Eisschnepfe's dive (5.8 m/s
     at size 1), all of Sylvaroth's blows (7 to 12 m/s). Light: a slime's
     touch (3 m/s times its reach), the Glutkäfer's bite (3.6), the wing beat
     (2.6), the Kiesel-Molch's stomp (2.0, plus its stagger).
  2. *Mobs do not strike each other on purpose, but nobody blocks for good.*
     `BlowHold` (`game/scripts/entities/contact/blow_hold.gd`, new): a
     creature holds its blow while another stands in it, waits
     `BlowHold.WAIT_SECONDS` (0.6 s), then circles its target to the side away
     from whoever stands in the way until the blow is clear.
     `FragmentMob.strike_clear(reach, arc_cos, delta)` and
     `circle_player(speed, delta, clip)` do it for the Glutkäfer bite, the
     Eisschnepfe wing beat and the Kiesel-Molch stomp; `SlimeBrain` holds its
     lunge by a narrow lane (an arc, `LANE_ARC_COS` 0.94, `LANE_NEAR` 2 body
     radii, built with `WorldImpacts.area`) and hops round. This ends the
     former limits "two mobs can hold their blows for each other until one
     moves" and "a bystander shields the player".
  3. *A creature hit by anyone but the player flinches and goes on.* Another
     creature's blow or an Ancient's makes it flinch (hurt clip, thrown back)
     and then continue with what it was doing (`FragmentMob._flinch`, the
     per-creature table `flinch_resume`: state -> the state resumed; an attack
     it was in the middle of resumes in the pursuit state; "" = it does not
     flinch there, the curled Kiesel-Molch). Only the player's blow turns a
     creature on the player (`_on_hurt`): the Molch curls and turns hostile
     only by the player's blows, the Eisschnepfe's hunt is woken only by them.
     A slime keeps its state as before. Fighting back against the attacker was
     offered and not chosen (it would be its own package).
  4. *Steady shots for captures.* `AncientStage.steady(app)` switches the view
     tremor off (`CameraTremor.enabled`) and takes the player out of the blows
     (`WorldImpacts.player = null`); dust, scars and rocking props stay.
     `capture_ancient_stage.gd` takes `--steady`. In the game and on the stage
     tremor and knockback stay on.
- **`WorldImpacts`** (`game/scripts/entities/contact/world_impacts.gd`, new,
  shared, a node under the world, `WorldImpacts.of(node)`): every ability is a
  blow, plain data (where, reach, arc, damage and element, status effects on a
  player, knockback, weight, whether it strikes the ground, how far props
  rock, a terrain dent). `strike(blow)` runs on the host: damage, status
  effects and the push (knockback or nudge, decision 1) for the player through
  the `DuskrootWorld` authority; the creatures' own `take_hit` (since
  2026-10-15 the peaceful Moosling and Fadenfuchs too: hurt, thrown back and
  startled, never defeated, `EnduringVitals`; a body whose `spared_by(source)`
  is true stays out, a tamed companion and its player); a dent submitted to
  the terrain authority; then
  `landed(blow, report)` with the report `{hit, player}`. `area(source, reach,
  forward, arc_cos, near)` builds a blow's area; `dealing(node)` is `of(node)`
  with a one-time warning when the scene has no `WorldImpacts`. Dead creatures
  leave the group `world_actors` (`ActorContact.leave`, called by
  `FragmentMob._die` and `SlimeBrain._die`): blows pass over a corpse, the
  slash plays no hit sound on one, no mob holds its blow for one; hidden bodies
  (a stage's switched-off fauna) are skipped by blows and by the terrain-edit
  occupancy.
- **Terrain dents and plots:** the world actor touches no column on any
  rift-core plot, the player's own included (`StructureAuthority.terrain_locked`);
  props and structures stay protected. Water a dent lets in follows the
  water model of A4.8 (`TerrainWater`: it runs where the ground leads it,
  onto a plot too where the plot's own ground lies lower; user 2026-10-04:
  the water follows the terrain, a plot's edge does not hold it).
  `TerrainEditAuthority.WORLD_ACTOR`
  ("world"): `TerrainEditAuthority.submit` refuses the actor name "world"
  (reason `unknown_actor`); only host code edits as the world, through
  `submit_as_world` (only op "set" with fit "cut", no props), reached by
  `GeneratedWorld.submit_world_edit(intent)`. World intents cost and yield
  nothing and reach from their own centre; a dent is a bowl (deepest in the
  middle), saved with the world like any edit; `WorldSounds` ignores
  world-actor edits.
- **Knockback:** `ActorContact.knock(from, push)` is the one place a blow
  throws a body (every creature uses it); `ActorContact.launch(velocity)`: a
  shove fading over 0.3 s, which keeps the height of a body already in the
  air; from 3 m/s the body leaves the ground in a low arc and lands with a
  footfall. `ActorContact.occupants(tree, player)` gives the terrain-edit
  occupants (moved out of app.gd). The player is thrown back or nudged
  (decision 1).
- **Mob attacks** run through it: `FragmentMob.strike(...)` (the old `struck`
  signal and the spawner's `_on_struck` are gone; `FragmentMob.strike(...,
  {"spare_player": true})` deals a blow without the player) for the Glutkäfer
  bite and its slag puddle, the Eisschnepfe dive and wing beat and the
  Kiesel-Molch ram and stomp; the Kiesel-Molch's stomp and the Eisschnepfe's
  dive strike the ground (tremor, scar, rocking props) whether or not they
  meet the player; the Slime's lunge contact. `FragmentMob.blocks_edits()` is
  now `grounded()`.
- **The rift tool's slash** is a blow too, in `RiftToolFight`
  (`game/scripts/gameplay/rift_tool_fight.gd`, new, split out of `RiftTool`,
  reached as `RiftTool.fight`): reach 1.94 m, arc cosine 0.34, near 0.4 m,
  damage 22, push 4.5 m/s, weight 1.0, every creature in reach (animals
  hurt but never defeated, a tamed companion spared; 2026-10-15), the cover in the arc swept. It hits only bodies on the player's level
  (within `MobFooting.CLIMB`), slimes included; `MobDirector.hit_arc` no
  longer exists.
- **Mobs avoid each other, without blocking for good:** decision 2 above;
  remaining limit: with a bystander right beside the player a circle blow
  (stomp, wing beat) finds no free side and the creature keeps circling.
- **Sylvaroth (test stage only):** his abilities come from character.json
  `abilities` (`tools/blender_pixel/creature_export.py` validates them: a
  positive `reach_m` per blow, clip names must exist): slam (reach 5 m, damage
  50, push 11, a dent of 2.4 m x 2 steps, props rock within 16 m), swipe combo,
  root spikes (five dents), thorn volley, roar, charge, emerge and submerge.
  `AncientBlows` (`game/scripts/entities/ancients/ancient_blows.gd`, new,
  split out of `AncientActor`) deals them, volleys included. Standing, he plays
  hit_react to a hit, or stagger from 30 damage; walking or in the middle of a
  clip he does not react; a held pose (a capture still) does not react either;
  he takes no damage. The signal `AncientActor.hit` was removed (no listener);
  `struck(blow, report)` stays. All numbers are test values; his fight is
  designed with the encounter.
- **Seen and heard** (`Footfalls.watch`): a light blow sweeps the cover it
  covers flat for a moment with a puff; from weight 3 it scars the cover (it
  stands up again over 40 s; snow and sand take a round print), a ring of
  earth puffs (splash in water, sparks in lava), the surface thud and a
  tremor; props within the blow's shake radius rock for 1.2 s and the nearest
  six tree crowns shed a handful of leaves. Prop shakes end with the world
  (`Footfalls._exit_tree` -> `WorldPropScatter.shake_clear()`); the prop wind
  shader clamps a row's shift to the quad's spare texels (wind plus shake).
  Stepping or striking in lava throws sparks (also for the player's strides).
  A light blow's nudge has no sound or dust of its own.
- **Checked (2026-10-02):** a stage check with 64 assertions passes: all
  changed scripts load; a forged world intent is refused; a dent lowers free
  ground; no column of a plot changes while the ground beside it does; a light
  blow nudges 0.20 m, a hard one throws 1.30 m; slimes side by side attack, a
  slime in line blocks, waits and sidesteps; a corpse is no bystander; a
  Glutkäfer with a Moosling in its bite waits, circles about 2 s and bites; a
  Kiesel-Molch flinches and resumes after a stranger's blow and turns hostile
  after the player's, its missed stomp still strikes the ground; Sylvaroth
  flinches, a walk with a one-shot clip after a flinch finishes, a held pose
  stays, the slash makes him flinch, his slam dents and hurts; shakes clear;
  the steady switch. The prop-stage images of four presets (creatures, world,
  furniture, ancients), day and night, are pixel-identical to before. The
  capture `tests/capture_ancient_stage.gd -- blows` (a strip of stills per
  clip) runs for all eight clips with blows.
- **Open (known limits):** a creature hurt by another creature does not fight
  back (mobs only know the player as a target); with a bystander right beside
  the player a circle blow (stomp, wing beat) finds no free side and the
  creature keeps circling; the slag puddle still affects only the player; ponds
  do not splash; no knockback clip for mobs (they fly in their current pose;
  the fox shows its fall frames from its clip's `min_height`); the Ancient does
  not react to hits while walking; Sylvaroth's blow values are test values until
  his encounter is designed; water has no ripple shader for blows (particles
  only); `CameraTremor` has no settings entry; the locomotion rework package
  for the Rifthollow and the existing mobs is in progress, figure by figure
  (see "Locomotion rework package" below; shared foundation and Moosling done,
  user 2026-10-02; Rifthollow done, approved 2026-10-03; Fadenfuchs done, approved 2026-10-04; Kiesel-Molch done, approved 2026-10-06; Glutkäfer done, approved 2026-10-08; Eisschnepfe done, approved 2026-10-09); the new sounds of the blows come later with the audio
  package (user 2026-10-02).

#### Locomotion rework package (user 2026-10-02)

State and order: the package (Rifthollow, Slime, Moosling, Fadenfuchs,
Glutkäfer, Eisschnepfe, Kiesel-Molch brought to the locomotion quality rule) is
worked figure by figure, each figure in its own session with its own questions,
review and approval (user 2026-10-02). Order: the shared foundation plus the
Moosling (done, approved 2026-10-02), the Rifthollow (done, approved
2026-10-03), the Fadenfuchs (done, approved 2026-10-04, branch
`claude/great-mclaren-a7a115`, in main since 2026-10-06), the Kiesel-Molch
(done, approved 2026-10-06, branch `claude/relaxed-wright-e276c2`: walk 8
poses, the ram sprint a planned bound run along the eight directions, a heavy
hop turn in a fight, pace by size, one pivot; `FragmentStride` leads a fragment
mob whose export brings gaits), the Glutkäfer (done, approved 2026-10-08,
branch `claude/peaceful-stonebraker-60b8a2`: a tripod walk of 6 poses and a
scuttle of 4 for the chase, quick step turns in a fight instead of a hop, a
natural stance for every clip, an extended rig, a reworked idle with four
variants and their sounds, the bite standing, pace by size, one pivot), the
Eisschnepfe (done, approved 2026-10-09, branch `claude/bold-greider-c32efc`:
the rule read for a bird: a planned hop of 6 poses and hop turns on the
ground; in the air its body flies on smoothly and its wing poses change at the
100 ms beat (`FragmentFlight`: flap, glide, hover, climb, sink, banked curves,
an octant per clip), the takeoff and landing clips carry the height at the
ground, an attack starts on a beat facing its prey; wings of 10 bones, stance
B, four perch variants, three versions of the wing beat and two of the dive, a
third attack (the Eissplitter-Salve with `IceShard`, the first flying object,
test values), pace by size also in the air, one pivot, 13 new sounds), and
last the Slime (done, approved 2026-10-09, branch
`feature/slime-locomotion-variety`: the rule read for a body without feet: the
way lies in the air alone, the base stands on the ground and the body steps
on with each pose of a flight; a calm hop of 8 poses as before and a chain of
6 poses for the chase (0.95 and 1.27 m/s), starts, stops, curves at the
takeoff, changes, a small hop per octant on the spot and one high hop to its
foe in a fight; the lunge keeps its poses, timing and events, its way lies in
its flight and its length follows the size class's reach; a class's hops
follow its body; two more looks of the lunge, four idle variants, two kinds
of swing-after bones, a second attack (the gel spit with `GelLump`, test
values; `MobProjectile` is the shared base with `IceShard`), sounds pitched by
the size). **The package is complete (2026-10-09).** Per figure the user was
asked how the rule reads for it (Slime hops, Eisschnepfe flies and hops,
Fadenfuchs runs and jumps, Kiesel-Molch rams).

**Slime forms (user 2026-10-09, with the Slime's rework):** a Slime wears a
form by its element, so the element reads from the silhouette. One table
(`tools/blender_pixel/characters/slime/character.json` `forms`, exported with
the plain Slime and read by `SlimeForm`) says how a form is built and what the
game shows of it. Built: the leaf sprout (nature), the magma cracks (flame; the
glow runs through the cracks by a shader and lights the ground), the puddle
body (water), the halo (sun; a ring of light and a real light). Element effects
as test values: frost chills by touch and spit, a flame Slime's lunge leaves
embers, the puddle form runs flat under some of the player's blows. Built in
the second batch (user 2026-10-09, picked on a test sheet): ice spikes (frost,
picked over a crown), a stone cap (earth), a glowing core (star; it glows
through the gel from every side, with a real light) and a crystal shell
(moon). Every element has its form. Put back: the drop shape (its build plan
stays in `character.json` `forms_later`); later the animal ears with a tail,
the antennae with wings and the propeller; event slimes (the pumpkin face, the
layered one) later still. Details:
`docs/pipeline/README.md` "Slime (runtime v4, approved 2026-10-09)".

**Slime spawn behaviour and habitat (user 2026-10-09, built the same day;
rules in `SlimeHabitat`, lived by `SlimeBrain`, spawned by `MobDirector`).**
Each point was asked with options:
- **Habitat by biome, weighted:** a chunk holds slimes with 30 % as before.
  At the planned spot the surface biome decides: 60 % carry the home element
  (grass, grove and forest nature; stone and desert earth; swamp water; ash
  flame; snow frost; a lake and its bank water, its ice frost), the other
  four base elements 10 % each.
- **Small groups:** one slime in 40 %, two in 40 %, three in 20 % of the
  spawns, one element and one level, sizes mixed, at most one large. The
  group answers together: what one sees or feels, all of them chase.
- **The celestial elements by the time of day:** 0.9 % as before, always
  alone; sun 07:00 to 17:00, star 05:00 to 07:00 and 17:00 to 19:00, moon
  19:00 to 05:00 (test values). Out of its time and out of a fight a slime
  melts away (no defeat, no essence) and rises again in its time.
- **Home ground:** a slime keeps to the biome it was born in, whatever its
  element (shores, lakes and ice are everybody's): it wanders there alone,
  follows its foe about 5 m beyond the border, then comes home and gives no
  chase by itself for 6 s. The 14 m leash stays.
- **A life of their own:** water does not slow a water slime and it likes to
  wander to a shore; lava neither burns nor slows nor stops a flame slime;
  snow does not slow a frost slime and it does not sink into it; the leaf
  slime sleeps at night (clips `sleep_start`, `sleep`, `sleep_stop`, eyes
  shut) and is woken by a blow, its foe within 2.5 m, a rift-tool noise
  within 12 m, a waking mate or the morning.
- **Caves and dungeons (user 2026-10-09):** once the caves and the dungeons
  exist (A4.8 and after), slimes get spawns of their own there, so the forms
  can be used underground too; rules and forms for it are asked then.
Note for the build: wild slimes come from the seed, so new spawn rules change
which slime stands where in existing worlds; saves are not touched (defeats
are kept by spawn id).

Binding decisions for every figure (user 2026-10-02): every gait gets a start
out of the stance, a stop after the left and the right strike, gait-change
clips and curve clips to both sides; standing turns go in 45 degree steps; in
motion the facing changes only at a foot's strike, at most 45 degrees per step;
the body of a mob steps on with each pose (no gliding between poses); a walking
figure stands on one pivot in every direction where the user decides so for it (decided for the Moosling, asked again per figure, user 2026-10-02) (the per-direction pivot made a
foot jump up to 4 px at each turn); the review is a browser compare page (old
beside new, original size, eight directions, 100 ms playback) plus stride
strips from the game; open choices are built switchable, the user picks and the
losers are deleted; the step sound of small mobs is decided per figure; for the
Rifthollow the variants were built behind developer switches and
the user picked in the game (2026-10-03/04, see below), while physics and input
stay untouched.

Foundation (built and code-reviewed, branch `claude/charming-yalow-d31da3`,
commit `76d1353b`): a step planner (`tools/blender_pixel/creature_gait.py`:
gaits as functions of time, planted feet by construction, with self-checks), the
gait specs and the schema 2 export of motion data for creatures with travel
clips, and in the game `GaitMotion`, `GaitWalker` (the gait table at the 100 ms
beat) and `ActorFeet` extended for small mobs, plus a browser review page (the
Animation Lab and its tab "Gangarten" were removed on 2026-10-13, user). Details:
[docs/pipeline/README.md](../../docs/pipeline/README.md) "Planned locomotion".

Moosling (runtime `game/assets/runtime/creatures/moosling/v4/`, approved
2026-10-02): speeds stay (waddle 0.58, trot 1.1, flee 1.65, sprint 4.4 m/s),
four gaits; the waddle has 6 poses per cycle (picked over a 4-pose variant); its
own step sound is heard every 0.3 m of the way, not at every foot (prints, dust
and splashes fall with every foot); one pivot; on the spot it turns in steps
when calm and with a hop when in a hurry (trot, flee, sprint); the companion
sets out beyond 3.2 m, trots up to 2.0 m and sprints beyond 4.5 m until back
within 3.2 m (before: speed scaled with distance), distances approved as built;
no new sounds for the hop turn and the sprint (the footfalls suffice). Known
limits: a gait pair without its own change clip goes through stop and start
(Moosling: trot to flee); a way less than about 30 degrees off the facing does
not curve (octant hysteresis); the mobs not reworked yet keep their
per-direction pivot until their turn.

Rifthollow (runtime `game/assets/runtime/characters/rifthollow/v6/` since 2026-10-16, which adds the spells' cast clips and
the planned hold walk `cast_hold_walk` (1.0 m/s, the hold pose's arms, changes with the walk only) to v5, v5 the two rift
clips to v4; approved
2026-10-03/04, merged into main 2026-10-04): paces stay (walk 1.9, run 3.9 m/s; physics, movement and input
untouched). The legs are short, so every planned gait strikes at most 0.125
master m ahead of the rest spot and the hips drop until each leg reaches its
foot (no stretched leg; consequence: no true walk at 1.9 m/s, a float between
two steps). Picked in the game (user 2026-10-04, after the 4-pose gaits of
2026-10-03 read as jerky): walk, run and trudge 6 poses a cycle at the 100 ms
beat (trudge follows the walk), wade 6 poses; the figure is drawn on the body
and moves on with it between two poses (glide: the earlier pick "the figure
steps with each pose" is withdrawn for the player, because the camera follows
the body and a figure standing still per pose read as a camera that jumps; a
planted foot slides on the screen by the pose's way within a pose, up to 19 cm
walking and 39 cm running, which the user accepted; the feet's ground contact
still falls on the planned spots); turns of 90 degrees or more are a hop (picked over step turns). Stops
out of every loop pose and turns by an octant out of every loop pose (the way
turns at once, the body yaw follows until the next strike); 24 gait-change
clips (all ordered pairs of walk, run, wade, trudge); the approved sprint skids
`run_stop` and `run_turn` stay as they were. A step sound at every foot's
strike, each foot with its own print, dust and splash (`ActorFeet` on the
player); `PlayerStride` advances the poses by the body's way (the player is
physics-driven, no `GaitWalker`). Known limits: trudging on snow and the swim
gait's rest were not seen deliberately in the game. Details:
[docs/pipeline/README.md](../../docs/pipeline/README.md) "Rifthollow (runtime v4".

Fadenfuchs (runtime `game/assets/runtime/creatures/fadenfuchs/v2/` and
`v2_juvenile/`, approved by the user 2026-10-04, branch
`claude/great-mclaren-a7a115`, in main since 2026-10-06): walk 0.3 m/s (8
poses; the curious approach walks at it too, before 0.24), a new trot of 1.0
m/s (4 poses; wander legs of 3 m or more, later the companion's follow) and the
gallop of the flight at 2.6 m/s (6 poses); 40 planned clips, 173 poses, all
at 100 ms (starts, stops after either exit strike, curves, gait changes,
45 degree step turns, a hop turn in a hurry); one pivot for every direction;
its own step sound every 0.3 m of the way, a print, dust or splash with every
paw (`GaitWalker`, `ActorContact`, `ActorFeet`); the juvenile walks the same
clips at 70 % of the pace (before 85 %); the pounce clip stays and the game
moves the body pose by pose in its three air poses (0.9 m), never toward lava.
The tail runs a wave from root to tip (5 bones; 8 showed no difference) in
every gait and in the nine keyed clips, which were re-rendered and approved
again. No Godot window in this package (user 2026-10-04); open for the user's
play test: the walk in the generated world, the trot on wander legs, the
pounce's stepped leap, the hop turn out of a rest, landings on steps, the one
pivot against the old standing position. Open question (audio, asked, not
decided): own sounds for the hop turn and the gallop. Details:
[docs/pipeline/README.md](../../docs/pipeline/README.md) "Fadenfuchs (runtime v2".

### 8.3 Rare variants (user 2026-10-17)

Decided in the concept workshop's question rounds (with a sketch of the
shimmer looks) and checked by Codex (`gpt-6.1-sol`) before they were written
down. Values are start values. Night forms ([combat.md](combat.md)) follow
their own rules beside these variants: only wild fighting kinds turn at
night, tamed creatures never ([taming.md](taming.md)).

| Topic | Decision |
|---|---|
| Kinds in the Alpha | **All four**: leaders (elders for solitary kinds), shimmer variants, size outliers and element deviants. **Bosses have none**: elementals and Ancients stay unique |
| Leaders and elders | A larger, stronger animal leads a group: one level higher, a mark (mane, crown, scars) and better loot; caught, it is a special companion. **Every kind** has them: solitary kinds get an **elder** with the same advantages. The fragment mobs' old animal (5 %, size up to 1.3, fragment-mobs-brief.md) **becomes their elder** and keeps its size effects |
| Shimmer | **An own palette** with a few sparkle pixels (sketch A), look only, recoloured through the tone maps. The user (2026-10-17): "Ein Mix aus beidem. Frostmamut kann beispielsweise auch schwarz/dunkel sein - wie Shiny formen bei Pokemon": the body's palette may leave the element's colours (a dark Firnhauer), while the element stays readable on its element-bound parts (ice tusks, magma cracks, glowing veins) and the symbol at the bar |
| Size outliers | Rare **giants and tiny ones** widen the size range (beyond 1.3, below 0.85) with the size effects the fragment mobs already have (reach, damage, health, loot); tiny ones are quicker too |
| Element deviants | An animal carries **another element** than its kind or its place gives it, with that element's colours. In the Alpha: the **cave creatures** (an element other than their rift's; today Hohlspinne and Glimmfalter always follow the rift), after the alpha release the new creatures (new-creatures-brief.md). Never the Moosling or the fragment creatures (their element is their Ancient's), and not the slimes and the Fadenfuchs, whose element varies already (their forms, the celestial share and its time windows stay) |
| Effect | **Look plus small advantages**: leaders and elders one level higher with better loot, deviants fight with their element, giants have more health and tiny ones are quicker, shimmer is look only. Catching needs **one loop more per variant** (a double variant two); a caught creature keeps its variants |
| Rarity | **Noticeably rare**: a leader in about every tenth group, an elder in about every twentieth solitary animal, size outliers 3 %, element deviants 2 %, shimmer 1 in 400 |
| Combination | Variants **can combine**; double variants are extremely rare finds |
| Groups | Slime groups keep "one element, one level, at most one large", but **a variant may break it for itself**: the leader is the group's one large slime and one level higher, and a deviant may stand in a group of another element |
| Noticing | **A quiet sign**: every rare animal gives a short sound and a sparkle when it first comes into view (per player, not saved); the Dämmerkodex enters a variant of a kind the first time in a row of its own |
| Event slimes | **After the alpha release**, in a package of their own with a small event system (seasons or holidays); the forms put back on 2026-10-09 (pumpkin face, layered) wait for it |

Binding for the build: a variant belongs to an individual's identity and is
rolled from that identity (the spawn and its generation) in a random stream
of its own, so each kind's existing draws (seed, count, order) do not move
([creature-architecture.md](creature-architecture.md) §5) and an individual
that refills a spawn place rolls anew, while the same individual keeps its
variants on every revisit; a caught creature keeps them in its saved record
([taming.md](taming.md) §2). Every variant's effect is host state, independent
of sprites and clips. Marks, deviant colours and shimmer palettes are art per
kind under the art gate. Seen variants are personal Dämmerkodex findings
(the save's schema change is asked when it is built).
