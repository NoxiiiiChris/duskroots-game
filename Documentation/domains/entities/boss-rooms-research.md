# Boss rooms: research for the wardens and the Ancients

Research of 2026-10-18, asked by the user on the warden chamber captures:
"Die Bosseräume sollen später jedoch deutlich dekorierter und angepasst sein.
Nicht so kleine Miniräume. Recherchiere mit Sonnet, Haiku und Codex schon zu
Designs und Props, welche man dort verwenden könnte (auch für spätere und
bisherige Bosse/Elementals)". Sources: a Haiku inventory of the repo, a Sonnet
design pass (reference games from its own knowledge, not checked online), a
Codex technical read of the cave code (`codex exec -m gpt-6.1-sol`, read-only),
the inspiration folders `~/Downloads/Inspo/dungeons_caves` and
`ruins_monuments`, checked by the main session in the code where it says so.

**Nothing here is built.** The user's answers stand in "Decisions"; what is
marked *proposal* below and not named there stays open (each warden's concept
is picked on pictures later). Tags: *repo* = read in
the code or docs; *derived* = arithmetic on repo constants; *proposal* = a
recommendation.

## Decisions (user)

Asked in three rounds on 2026-10-18; every recommendation was taken. The
concept picks, the scope and the design of 2026-10-24 continue in
[plan/boss-rooms.md](../../plan/boss-rooms.md).

| Topic | Decision |
|---|---|
| Size | Warden rooms **22–26 m** across, through a **boss footprint in the cave layout** (2 × 2 slots reserved with their clearance before the neighbours); the whole room fits the screen at every zoom |
| Which caves | **Caves never entered** (no `caves/<rift id>/` save yet) get the new room; entered caves keep their layout. A cave layout version is saved when a cave is first entered; missing metadata never means "newest" |
| How made | **Procedural hall + a hand-authored kit per warden**: a template of prop placements scaled to the hall, 3–4 hero props of its own plus the shared kit |
| Entry | An **anteroom with a shrine and a seal** that starts the fight and **never traps**: it opens when the warden falls or the player leaves |
| Wake | The warden wakes when the player **crosses the seal** into the room (the room can be seen from the anteroom first), not at the room's radius |
| Tall decoration | A **higher cave cut inside the boss room only** (for example 4–5 m, as the tunnel view has its own), so statues, arches and pillars show whole |
| Destructibility | **The cover pillars stay protected** (the decision of 2026-10-16); rubble, jars, crystals and small decoration break or wobble when hit |
| Light | **A few light islands** of real lights (braziers, crystals, a light shaft) plus the warden's own glow, within the engine's 8 lights per object, nothing dimmed |
| Ancients | **Their own rift dungeons** after the canon (remnants of a resonance), each with an arena of 36–42 m and a fight zoom; overworld sanctums show the traces first. Aurelion's dungeon line is still open |
| Concepts | Each warden's concept is picked **on concept pictures or mockups of its options** before its room is built, not from the table below |
| When | **A package of its own after the cave waters and the global build rework** (A4.8 order, user 2026-10-18: cave waters, build rework, boss rooms, phase end; the chamber's pools planned with it), earth and flame first |
| Chamber water | User 2026-10-18 (asked by the cave-waters session): the warden chamber's water comes **with the boss-room package**, not with the cave waters. Until then the cave waters leave the deepest hall of a medium and a hard cave (and the arrival hall) **completely dry**, guarded by a test; the boss-room package plans pools, dry lanes, pillars and props together |

## 1. What stands today (repo)

| Topic | Fact |
|---|---|
| Chamber | The deepest hall of a medium and a hard cave (`CaveChamber.of`), the rock unchanged, so as large as its hall: `CaveLayout.HALL_RADIUS` 5–8 m, i.e. **10–16 m across**, outline wobble 16 %, 3–6 lobes. 4–6 protected placeholder pillars (r 0.45 m, 2.4 m high), 1.5 m from finds, 1.0 m from walls, 2 m apart. Only the warden spawns there; its heap stays for good (`warden@<rift id>` in the chamber chunk's removed set) |
| Warden | 1.9 m high, floats, keeps to its level (a step of 0.4 m is a wall). Earth and flame are built: 640 health, two phases (below half the whirl widens, element attacks come every second time). Reaches: rush 6 m/s over 7 m, splinters/fireballs 12 m, earth columns 5–7 × 1.4 m, flame ring at about 3 m round the player, ember rain within 3 m. Pillars stop splinters and fists; the rush ends at a pillar |
| Camera | Orthographic, true isometry (`app.gd`: offset (22,22,22), size 21, range 14.5–24). *Derived* (16:9, Godot's keep-height): about **37 m** of ground across the screen at the default zoom (26 m nearest, 43 m farthest); a round floor of D m appears D wide and 0.58·D high. A room up to about **25 m fits at every zoom**; 36–42 m needs a zoom of 20–24 |
| Chunks | 16 m (`ChunkRuntimeCoordinator.CHUNK_METRES`), active radius 2, unload radius 3. A 30 m room touches 4–9 chunks. The warden is freed when its **centre chunk** leaves (`cave_residents.gd` `on_evicted`) |
| Cave layout | Slots of 24 × 24 m (12 cells of 2 m); slots constrain placement, not carving (a larger disc reaches past its slot). Storeys share one heightfield, passages interpolate between room rims. **There is no cave layout version**: entering a cave builds `CaveLayout.create` again from seed and rift id and applies the saved edits (`world_spaces.gd` `enter`) |
| Props in caves | Caves bypass the overworld scatter: `WorldPropField.place` places cave finds and the chamber's pillars (chunk jobs, removed set, protected columns). `WorldPropCatalog` / `WorldPropScatter.build` carry approved sprites, footprints, colliders, reactions and element tints. The pillars use the terrain's cave cut; ordinary prop sprites use foot-based depth and tunnel dithering instead |
| Wake | The warden wakes when the player comes within the chamber's radius (leash +1 m, within 3 m of height): a larger room wakes it from farther away unless the range is set apart from the size |
| Cave cut | In a cave everything more than **1.5 m** above the player's floor is hidden, with no band (`DepthCutaway.CAVE_CUT_METRES`). Tall statues, arches and wall dressing are cut off at that height today; a room's decoration reads on the floor and low at the walls |
| Existing props | The ruin set (`tools/blender_pixel/props/ruin_props.py`): pillars short/mid/tall (shafts 1.3/1.25/2.25 m) × intact/chipped/broken/split, rubble a–e, arch (1.8 m), gate (3.0 m), plaza, pedestal, walls long/window/low/pier, biome variants in `biome_props.json`; the Ancient trace props (root, footprint, spiral, vent, frozen, meteor; overworld only). Props: look C+, 24 px per metre, real metric size checked on the prop stage, at most 10,000 triangles |
| Dungeons | None at runtime. Natural caves are unique and persistent; built dungeons (brick halls, doors, chests, traps; one-time runs whose rift closes) follow later as a second type (`alpha-plan.md`, caves and dungeons) |
| Light | `EffectLights.MAX_LIGHTS` 6 for creature effects (the engine keeps 8 omni lights per object); static cave-find lights are outside that budget. What glows gets a real light (user rule) |
| Collision | Soft props are walked through and react, solid props react to bumps (`PropTouches`); mobs collide with solid props, so a dense room changes the fight |
| Ancients | Presences without health, never entities (`AncientRegistry`); none appears in full before the alpha release. Sylvaroth about 6 m; Gaiathyr 6 m high, 5.5 m wide, reaches up to 10 m (boulder). Canon: boss fights end in **calming, never death**; dungeons are **remnants of a resonance**, not "temple of element X" (Sylvaroth: roots that grow while played; Gaiathyr: caves inside a living mountain; Nerevyth: shifting waterways; Pyrathos: rooms changing with heat; Iskariel: a preserved ruin; Selunara: rooms that work differently by night/moon; Astravae: geometry stops applying; Aurelion: no line yet). `AncientStage` exists for tests and is unsaved |
| Rules that touch rooms | Approved assets through the art gates, Blender pixel pipeline only; props walk-through and react where sensible; no screen filter for mood; the roar ring belongs to the earth warden and Gaiathyr; never reroll a cave's topology on revisit; saves never silently migrated |

## 2. Principles (proposal)

1. **Size follows the attacks, not the body.** Floor ≈ far reach + a dodge ring: for the wardens 12 m splinters + rush lanes give **22–26 m**; for the Ancients (reach 10 m, 6 m bodies) **36–42 m**.
2. **A warden room fits the screen.** Up to about 25 m the whole room, the warden and every telegraph stay in view at any zoom; larger rooms need a fight zoom.
3. **Cover answers an attack.** Pillars stop splinters and fists (repo); keep them few, spaced and low enough not to hide the figure in the iso view.
4. **Ground telegraphs ≥ 0.8 s** (the ember mark's time), one colour language per element.
5. **Phases change the room** (seams glow, a ring of braziers flares, a pool rises, light shifts), kept as simulation state for co-op, never presentation-only.
6. **Threshold, not trap.** An anteroom with a shrine and a seal that starts the fight and opens when the warden falls or the player leaves (today's rule: it fights until the player leaves the chamber).
7. **The heap is the reward spot** (its Wirbelkern glows in it); after the kill the room cools down and stays so for good.
8. **Light islands.** Dark walls, a few real lights on the floor (braziers, crystals, a ceiling shaft), the warden's own glow; decoration in the walls and rim, the fighting floor clear.
9. **Eight rooms, not one room in eight colours**: a shared kit plus 3–4 hero props per warden.

References (Sonnet, from memory): Hollow Knight (gated arenas, clear floors, decoration at the rim); Zelda dungeon bosses (floor features as tools); Tunic (iso pits and pillars read clearly); Hades (the room closes, the reward is offered in it); Death's Door (value contrast, light pools); Dark Souls (fog gate, rest spot before it); Core Keeper (an offering item wakes the boss); Hyper Light Drifter (colour-coded telegraphs).

## 3. Size and how a larger room comes about (Codex, checked in the code)

| Option | Size | How | Risk |
|---|---|---|---|
| A. Keep the hall | 10–16 m | decorate the deepest hall as it is | the "mini room" the user does not want |
| B. Larger deepest hall | about 20 m | a radius override for the boss hall | above ~20 m crowds neighbouring slots and storeys; passages get steep |
| C. Boss footprint | 22–36 m | the layout reserves 2 × 2 slots (48 m) and their clearance for the boss hall before its neighbours | a layout change: needs a version |
| D. Arena of its own | any | a separate space attached to the cave (or a rift dungeon) | travel and persistence support; entering another space underground is refused today |

Any change to the rock needs a **cave layout version** that does not exist yet:
the old generation path kept unchanged, the version saved with a cave when it
is first entered, missing metadata never meaning "newest". Caves already
entered (they have a `caves/<rift id>/` save) must keep their layout.

## 4. The shared boss room kit (proposal)

Built once through the Blender pixel pipeline and the art gates, element
variants by tint and glyph (`Entity.ELEMENT_TINTS`), architecture by material:

| Prop | Use |
|---|---|
| Seal gate | rune-bound grating or root/ice/sand curtain at the anteroom; never locks the player in |
| Threshold band | floor inlay that lights on entry |
| Rune circle | three sizes, element glyph; the warden's rest spot (heap or ember bed on it) |
| Anteroom shrine / offering altar | announces the warden; optional wake point |
| Brazier / crystal lamp | real light, sheet animation; at most a few per room |
| Pillar set | standing stone, column, root trunk, ice pillar, obelisk (replaces the 2.4 m placeholder; keeps the cover role). The ruin set's pillars in their four states, arch, gate, plaza, pedestal and walls are the first candidates in a cave variant |
| Broken guardian statue | three variants, element glyph |
| Rubble and bones | small, rock when hit; element-neutral |
| Banner / veil | cloth on a pole, element colour |
| Floor seams and decals | lines the telegraphs run along |
| Light shaft | a ceiling crack for sun, moon and star rooms |
| Reward cradle | a plinth or hollow where the heap and its core rest |

Inspiration (user folders): a blue-lit dungeon with a rune circle and a plinth
in its central room; a ruined column set from whole to broken with rubble; a
rune portal arch on a round stone plaza with crystals on stumps; overgrown
ruins with a water niche; a mossy arch.

## 5. The wardens (Sonnet's options, proposal)

Each: concept options, hero props (on top of the kit), floor and hazards that
serve its fight, size.

| Warden | Concept options | Hero props | Floor and hazards | Size |
|---|---|---|---|---|
| **Geröllwächter** (earth, built) | quarry vault (rails, timber frames); menhir ring (the pillars become standing stones); a split basalt hall (must not repeat Gaiathyr's sanctum) | standing stones, ore cart on rails, timber frames, mineable ore nodes, stalactites, amber floor seams, a broken stone head, chain lanterns, scree | the column row's path glows 0.8 s before it breaks out; scree that slows only the player | 22–24 m |
| **Flammenwächter** (flame, built) | smelter gallery (slag runnels, bellows); basalt stepping stones over lava; a charred shrine in ash drifts | iron braziers, bellows, anvil, ingot stacks, slag runnels, lava vents, charred posts, obsidian shards, cracked heat glass, a broken iron gate | stepping stones as safe lanes; its ember bed on the rune circle; slag puddles stay where they fall | 24–26 m |
| **Firnwächter** (frost) | icefall hall behind a frozen waterfall; ice crypt with sealed sarcophagi (not Iskariel's ruin); a glacier mirror | ice pillars, the icefall curtain, creatures frozen in ice, rime bones, icicle fields, snow drifts, blue crystal clusters (light), a frozen lantern | the breath cone leaves slowing frost; the icicle fan rises from floor seams; phase two cracks ice into holes | 22–24 m |
| **Flutwächter** (water) | flooded cistern, knee-deep; spring temple with a basin and stepping stones; tidal grotto whose level changes with the phases | sunken columns, stone basins, channels, pier stones, drowned statues, a stranded boat, a broken fountain, bubble vents, cave-fish pools | the wave's lane shows as rippled water; its pull; the tide as the phase change (the warden's doing, not a player dam) | 24–26 m |
| **Dornwächter** (nature) | root-throne hollow behind a seed-pod door; a shrine split by roots; a spore grotto | root walls, thorn trunks, luminous mushrooms (light), seed pods, moss, hanging vines, bones in roots, bramble barriers, spore vents | thorn roots telegraph under the floor; the spore field stays as poison | 20–22 m (dense) |
| **Sandwächter** (sun) | sun-well temple under a ceiling shaft; a buried tomb with drifting sand; a mirror gallery where mirrors turn the lance | sun-disc mosaic, obelisks, sand drifts, half-buried statues, mirror panels, sarcophagi, gold braziers, sun banners, light shafts | the lance's lane lights 0.8 s ahead; mirrors throw the lance back at the warden; the sandstorm's scour ring | 26 m |
| **Sichelwächter** (moon) | night observatory with a star-chart floor; a dream well (a still black pool); a crescent cloister | crescent arches, moon dials, reflecting pools, shadow stones, lunar lanterns, star-chart inlays, veil curtains, sleeping moths, mist bands | crescent arcs marked on the floor; the room's light turns at the phase change (its phase leap behind the player) | 22–24 m |
| **Splitterwächter** (star) | meteor crater with a terraced rim; a star-map vault with points of light overhead; hovering rock chunks | meteorite shards, splitting crystal clusters, floating chunks, dark glass plates, a nova rune, ceiling star lights, fallen iron, spark dust | shooting-star marks 0.8 s; the nova ring reaches the rim | 24–26 m |

## 6. The Ancients (proposal)

Encounters end in calming; the place shows its Ancient's traces before it
appears (silhouette, then silence or an ambience cue, then a prop changed
between visits, then the room; never a boss icon).

| Ancient | Place | Scale | Signature props | Traces before |
|---|---|---|---|---|
| **Sylvaroth** (nature, 6 m) | the heart of a root network: its own rift dungeon (canon: roots that grow while played); or an overworld grove sanctum | 36–42 m, fight zoom 20–24 | giant root columns as cover, a living stump at the centre, hanging root curtains, an antler-shaped dead trunk, Moosling sprouts, mint sap nodes | the giant-root trace prop; Mooslings stop and look up; roots grown since the last visit (saved) |
| **Gaiathyr** (earth, 6 m) | a hall inside a living mountain, its own rift dungeon | 36–42 m (boulder 10 m) | hex basalt columns with glowing seams, amber crystal veins, torn ground slabs, crack stars, rock-shell rubble | footprints in stone, crystal veins in the walls, rumbling, a boulder moved between visits. Open: its blows dent terrain, rift-core plots never |
| **Nerevyth** (water) | a flooded system with shifting waterways, its own rift dungeon | a long oval about 40 × 26 m, the long axis along the screen | channels whose course changes, submerged columns, weirs, lantern piers, shoals | a stream running against the current, a river that wanders between visits |
| Pyrathos, Iskariel, Aurelion, Selunara, Astravae | the canon's dungeon lines (heat-changing rooms, a preserved ruin, night rooms, broken geometry); Aurelion an open-air sun sanctum | 36–42 m; diameter 6–8 × the body height, at least far reach + 8 m | one hero architecture, one natural material, one light, one trace prop each | as above |

## 7. Technical seams and risks (Codex, checked)

- **Placement**: extend `CaveChamber.of`'s pure data with template entries
  (per element, stable keys, scaled placement coordinates, the existing wall
  and find clearances) and instantiate them through `WorldPropField`'s chunk
  jobs; props through `WorldPropCatalog` / `WorldPropScatter`. No parallel
  system.
- **Cut and depth**: sprite props do not follow the pillars' cave cut by
  themselves; big props need their per-pixel depth, anchors and footprints.
- **Residency**: a large room spans several chunks; the warden must not be
  freed while the player fights in a resident part of its room (today: its
  centre chunk).
- **Light**: static room lights stand outside the effect budget; their overlap
  with the warden's effects must stay within the engine's 8 per object
  without dimming anything.
- **Chamber water**: the cave waters keep today's chamber dry (user
  2026-10-18); the boss-room package brings the chamber's pools and plans
  pool beds, dry lanes, pillar ring and props as one.
- **Cave cut**: tall decoration only reads if the room's cut height differs
  from the cave's 1.5 m (a room-local cut, as the tunnel view has its own) or
  if the decoration is built low; a design question, see 8.
- **Wake range**: set apart from the room size, or the warden wakes as soon as
  the player enters a large room.
- **Ancients**: `AncientStage` is unsaved; an arena needs identity and
  version, entry and return, encounter state, streaming-safe ownership.

## 8. The questions put

Put to the user on 2026-10-18 (recommendation first; all answered with the
recommendation, see "Decisions"):

1. Warden room size: 22–26 m through a boss footprint in the layout / ~20 m / stay at 10–16 m and decorate / an arena of its own.
2. Which caves get the new room: never-entered caves only (entered ones keep theirs) / new worlds only.
3. How rooms are made: procedural hall + hand-authored kit per warden / fully hand-made rooms / procedural scatter only.
4. Anteroom with shrine and a seal that never traps / open entry as today / a seal that locks until the fight ends.
5. Tall decoration under the cave cut: a higher cut in boss rooms only / decoration kept low under 1.5 m / tall props allowed to be cut.
6. Pillars and destructibility: pillars stay protected, some decoration breaks / pillars break in phase two.
7. Room light: a few real light islands per room / many glowing props, each with light.
8. Ancients' places: their own rift dungeons (canon) with an overworld sanctum for traces / overworld sanctums only / later.
9. Choosing each warden's concept: on concept images per warden in a later round / from this table now.
10. When: own package after the cave waters / after the alpha with the remaining wardens / now in A4.8.
