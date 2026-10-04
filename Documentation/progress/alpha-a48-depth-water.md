# Alpha A4.8 — Depth and water (2026-09-30)

Branch `claude/jovial-lamarr-218ce6` (worktree `jovial-lamarr-218ce6`), from
`main` at `6d7c8a5e`. Scope and earlier decisions: alpha-plan §3.2 (rows
"Water behaviour when editing", "Depth variation A4.8") and the A4.8 row of
§11; the A4.7 log's "Decisions for later phases"
([alpha-a47-terrain.md](alpha-a47-terrain.md)).

Structure (user 2026-09-30: "beides in die gleiche Phase, sauber
strukturiert"): part 1 the water model, part 2 the depth forms on it, part 3
visibility (wider gorges, camera cutaway), part 4 the final check (every mob
in every ground cover; no ramps or stacked rock forms left). Order: a spike
with captures per form for the user's approval first, then the full build.

## Phase-start decisions (user 2026-09-30)

| Topic | Decision |
|---|---|
| Lava when editing | **Like water, everywhere**: lava follows the new water model (digging diverts it, dug pits fill with it and it flows on, channels from lava lakes carry it, no damming) without a boundary: a dug channel can lead lava out of the ash field into other biomes. Chosen over "like water, kept inside the ash field" (recommended) and "lava stays fixed" |
| Generator version | **Count up, `CONTRACT` stays**: `TerracedWorldGenerator.VERSION` 7 -> 8, `WorldDescriptor.GENERATOR_VERSION` 3 -> 4; existing worlds are listed as unsupported and left untouched; a seed keeps its base landscape, only the new forms are added |
| Extra exit criteria | **Headless water tests** (same terrain gives the same water in any edit order, undo or refilling a trench restores the old course, streams never climb, lakes stay full, reach ~128 m), **headless form tests** (frequency per biome, every gorge and crater walkable in and out, depth at most 16 m, spawn clear) and **save/load exact** (after save and load water and forms are identical; the water is recomputed from the terrain, not stored) |
| Structures and water | **Solid pieces block water**: walls, blocks and pillars count as high ground for the water, which flows around them (as around filled ground, without damming); floors and plates over water let it pass beneath. Refined on 2026-10-02 (section "Water decisions"): only walls and plates hold water back |

## Caves pulled into A4.8 (user 2026-09-30)

The user moved phase **A4.6 Caves** into A4.8 ("Ziehe dir dann auch noch
Punkt 4.6 ran - Höhlen. Diese passen hier am besten."). A4.6 had been placed
after the A5 co-op core so that the cave layer is network-aware from the
start; built now, it follows the binding multiplayer rule (serialisable
deltas, deterministic generation, server-authoritative edits) and A5
replicates it. Proposed order inside the phase: water model -> depth forms
-> visibility (gorge cutaway) -> caves -> final check; sinkholes become real
cave entrances. Question round (user 2026-09-30):

| Topic | Decision |
|---|---|
| Technique and look | **Stepped caves** (recommended): a cave is a second height layer under the surface; floors and ceilings in the same 0.25 m steps, rock walls like the cliffs, several storeys possible; digging sideways opens column by column (0.5 m). Chosen over smooth 3D caves (voxels, marching cubes) and blocky voxels |
| View underground | **Own cave view**: a short transition (fade) into a cave view; the surface disappears entirely while the player is below. Chosen over the recommended cut view (everything above the player cut away, dark cut caps) and a half-transparent ceiling |
| Depth and extent | **Multi-storey to about -48 m** (recommended): shallow caves in every biome, deep systems of 2-4 storeys under the mountains joined by ramps and shafts; entrances in sinkholes, cliff walls and gorge walls; the dig limit in caves goes with it |
| Content now | **All four**: darkness and light (the flashlight, built lamps, glowing crystals/fungi; daylight only at the entrances), underground water (cave lakes and streams on the same water model), finds and material (crystals, ore veins or splinters in the walls for the matter memory, A3), cave creatures (Kiesel-Molch and others spawn in caves) |

Still to ask with the cave mockups: the cave view's details, digging and
building sideways (tool targeting), which finds and materials, which
creatures, light values.

## Coordination (2026-09-30)

- Fragment-mob session: no longer touches the terrain/lava files; its
  `liquid_sounds.gd` reads the chunk "cells" meta (`stream`, `lava`, lake
  kinds), the "falls" meta and `TerrainAsh.live_lava`. Told that the meaning
  changes with the water model; `live_lava` / `lava_at` stay the source of
  truth and a liquid query for dug courses follows after the spike.
- Floor-job session (`fix/terrain-job-eviction`, committed `aea234f1`, not in
  `main` yet): changes `_collect_rebuilds`
  and the `queue_job(name, chunk, job, first)` signature in
  `generated_world.gd`; it is merged first, and the edit/rebuild split here
  keeps its invariant (swap jobs carry their chunk key, eviction clears the
  swap state).
- Ground-cover session: idle, merged into `main` (`05faa397`). Found why mobs
  leave no prints in snow and sand (`GroundCoverField._press` needs
  `is_on_floor()`, which the mobs never report: they place their feet by
  hand). Asked to take the cover side of part 4 (a grounded query, the mob
  side reading existing air state only, captures per mob and cover); it wires
  the new water query into `GroundCover.cover_of` / `_layer_columns` when it
  exists.
- Fragment-mob session: its sound wiring is in `main` (`ed4348ce`,
  `LiquidSounds._spots` reads the cells/falls meta and `live_lava`); this
  branch may switch `_spots` to the new liquid query itself. The user asks
  to split `generated_world.gd` (over 600 lines) by responsibility in this
  phase; suggested cut: the ground and liquid queries (`is_open_ground`,
  `open_spot_near`, `pool_at`, `speed_scale_at`, `lava_at`, `lava_cell`, the
  new liquid query) and `biome_point`.

## Spike (2026-09-30, uncommitted until the user's approval)

Built on the branch (no code check yet; `main` merged up to `b3d323aa`):

- **Depth forms** (`terrain_depths.gd`): one site per 192 m region (four
  tries per region, dry centre, clear of the spawn and the landmarks), kinds
  by climate: gorges (mountain gorge graded through the relief, the
  direction carving deepest wins; desert canyon with a dry floor; sunken lane
  1-3 m; half-flooded swamp channel), craters (stepped bowl, raised rim,
  groundwater or an own lake), sinkholes, mountain lakes (own level, stepped
  bed, outflow notch with a stream). Walls step back 0.7 m per metre of depth.
  About 70 % of the regions hold a form (~230 m apart).
- **Lake beds and water levels**: natural ground below the lakes' level is a
  real bed in bands of 0.5 m; every cell has a water table (groundwater at the
  lakes' level, a crater or mountain lake's own); the lake surface covers the
  ground below its level (the bank's own contour is the shore); the visual
  lake shelf is gone; frozen lakes are walked on (ice is floor).
- **Generator split**: `terrain_relief.gd` (the v6 relief, no logic change),
  the stream bed rules moved to `TerrainStreams` (`level_of`, `bed_of`,
  `cells_of`), `terraced_world_generator.gd` 481 lines; VERSION 8,
  descriptor 4, `TerrainEdits.MIN_HEIGHT` -64, biome map float with
  `LEVEL_BIAS` 64.
- **Water model** (`terrain_water.gd`, `TerrainWater`): the settled state
  computed from the terrain (never stored): generator traces an edit comes
  near are followed on the 0.5 m columns from their last untouched cell; a
  course crosses a flat to its nearest lower column (a band about 3.5 m wide
  along its way), fills dug pits up to their rim and flows on, ends at a
  lake, at ground at a lake's level, in a natural hollow (a small puddle) or
  after 256 columns, and comes back to its own bed below the diversion
  (the generator water resumes there); lake gates: a pit dug below a
  neighbouring lake's level fills to it, a channel down to lower ground
  carries a stream; lava follows the same rules (work package 3 changed
  two of these: a course on ground at a lake's level runs on to the lake,
  and a pit never fills above the ground its water came over). Rendering:
  courses draw as stream water on the columns
  (`TerrainContourStream.fine_at`; from their samples out to the banks
  since work package 3, `_course`), pools as
  flood water (`TerrainWater.merge_pools`), dried generator stream cells
  draw none (`dry`). The A1 one-time flooding (`_flood`) and the rule
  "edited stream cells hide their water" are gone.
- **World**: `GeneratedWorld` owns the `TerrainWater` (solved at load, per
  edit, undo and reload), the chunk windows carry it to the workers; the
  ground and liquid queries moved to `WorldGround` (`world_ground.gd`,
  `generated_world.gd` 546 lines); `TerrainAsh.live_lava` and the lava
  queries read the water model.
- **Fall guard** (`player.gd`): the player was sent back to the spawn when
  falling 8 m below the spawn's height, which deep forms trigger (a sinkhole
  with groundwater); the guard now sits 4 m below the lowest possible ground
  (`TerrainEdits.MIN_HEIGHT`). Movement itself is unchanged.
- **Review tools**: `capture_depths.gd` (forms per seed), `capture_water_edits.gd`
  (divert, undo, pit, fill, lake channel, mountain lake outflow, lava),
  `capture_cave_stage.gd` (cave mockups: caps or void view, dark or dim
  light, crystals and fungi as placeholders).

Spike findings so far: gorges read well (terraced walls); a crater lake shows
its stepped bed through the water; sinkholes are hard to see from outside
(the near rim hides the shaft); dug trenches deeper than they are wide hide
their water (the visibility of part 3); the cave void view reads clearly,
the caps view hides the floors.

## Spike approval and decisions (user 2026-10-01)

Contact sheets shown: `artifacts/a48-spike/forms.png`, `lake-beds.png`,
`water.png`, `caves.png` (seeds 1 and 2; seed 3 did not start under machine
load from parallel sessions). The spike is approved with these decisions:

| Topic | Decision |
|---|---|
| Gorges, lanes, channels | Look approved. The generator must make **varied, random, organic variants** of every form (not one shape per kind) |
| Water fit | **No water standing past its ground**: every surface is cut exactly to the terrain it lies on; the user wants water physics fitted near-perfectly to the game terrain |
| Lake beds | The **clear** variant. The blotches on the lake surface must go unless they come from the bed's texture. The water uses **normal maps, height maps** and the like |
| Sinkholes | **Steeper, deeper and larger**, with organic random variation in size and depth |
| Frequency | As planned (about one form per 150-250 m) |
| Groundwater in dug pits | **Only with a connection** (stream, fall or lake channel); dry cellars and pits down to the dig limit stay possible |
| Blocked stream, no way round | It **ends in a small puddle** before the block; the bed below runs dry (no damming) |
| Lava meets water | **Crust + steam**: the lava ends at the contact and cools to dark crust there (presentation only, reversible), with steam; the water flows on |
| A4.7 leftovers | **All three now**: plunge pools under stacked falls, basins in desert and snow, stream water slows the player |
| Gorge cutaway | **Dithered like the cellar** (hard 50 % pixel raster above the player's height + 1 m on the camera side) |
| Cave view | **Void** (rock above 1.5 m over the player's floor hidden, black around) |
| Cave light | **Dark + discovery**: near black, only lights show; visited areas stay faintly visible |
| Cave transition | A **small, subtle visual transition in the Duskroot style**; its time may be used to load the caves |
| Digging sideways | An **own tunnel mode**, valid on the surface too, rounding off the whole building system; possibly the crystal is projected to the mouse position and rotated to match |
| Finds | **Ores + crystals**, **glowing fungi + plants**, and **placeholders** (possibly a small sign with a short hint text) where props are still missing |
| Cave creatures | **Concepts + mockups first**; A4.8 builds the spawn sites and rules, the creatures are built through the Blender pipeline after approval |
| Underground water | **Cave lakes, underground streams, lava deep down**. Surface water running into caves was not chosen |

## Work package 1: the spike as reviewed code (2026-10-01)

The spike went through the code check (Sonnet reviewer on the whole diff:
3 high, 9 medium, 12 low findings). Fixed before the commit:

- **Water model, same state whatever the history** (high): a lake gate lost
  its water when a later edit touched the ground beside it, and a trace was
  not found again from the far end of its course. Every source now keeps its
  definition (the trace record or the gate's columns and level) and
  `TerrainWater.update` works off a queue (`_resolve`): after a source is
  solved, the sources its result reaches are solved again, until nothing
  changes. Two dependencies exist and both run downhill, so the result is
  the same in any order and after a reload (`solve_all`):
  - **joins**: a course ending in another stream's bed marks that cell; the
    stream's trace, where its own water was cut off further up, carries
    water again from there (its bed between stays dry);
  - **the other liquid's dried bed** is ground like any other: a course
    crosses it, and is solved again when it dries or fills.
- **Basins** dry exactly with the stream cells they lie round
  (`TerrainStreams` cells carry `centres`); before, any basin cell beside a
  dried cell dried, also another stream's, and a lava lake's outer ring
  stayed.
- **Natural hollows** always end a course in a puddle; before, a hollow
  whose rim touched the stream's own bed further down brought the stream
  back uphill.
- **Lava** (high): pools of lava drew as blue water; they are still lava
  surfaces now (`TerrainContourWater.lava_pool`). Lava no longer ends at
  ground at the lakes' level (that rule is the ground water's, for water
  only), which had stopped every lava course in the low ash fields; lava
  reaching a lake meets it.
- **Wading speed on edited ground** (high, movement): the old rule came
  back (an edited column slows only under the lake's water left over it;
  a filled-in pond or shallow no longer slows).
- **Solid pieces** (phase-start decision) were not wired: a solid piece or a
  plate standing on a column's ground is high ground for the water
  (`StructureLayer.blocks_ground`, `solid_columns` for the load; since
  work package 3 only plates and wall-like pieces, `dam_columns`), and
  placing, removing and undoing pieces moves the water.
- **Authority layer**: the water model belongs to the terrain edit
  authority (`TerrainEditAuthority.liquids`); terrain edits, structure
  changes and undo steps return `flowed` (the columns whose water changed),
  the world node only schedules the re-mesh. A headless server gets the same
  water without the scene.
- **Structure**: `terrain_water_course.gd` (the course solver, split out of
  `terrain_water.gd`, 505 + 318 lines), `terrain_sites.gd` (the region site
  index shared by `TerrainLandmarks` and `TerrainDepths`: memo, near sites,
  hash values, dry probe), depth limits derived from
  `TerrainEdits.MIN_HEIGHT`, the `-999` level sentinel named
  (`TerrainContourField.NO_LEVEL`), dead code removed (the stored
  `WATER_ONLY` style, `GeneratedWorld.biome_point`).
- **Tests**: `test_water_model.gd` (45 checks) is in `tools/check.py`: every
  state reached step by step equals the one solved fresh, a lake trench
  keeps its water after a later edit beside it, a solid piece acts like
  filled ground, a fenced-in stream ends in a puddle with its bed and basins
  dry, a stream led into another's cut-off bed brings it back from the join
  in either order, and a lava pit fills with lava.

Kept as they are (reviewer notes, checked): ice as floor and the deep-water
lids from the bed up are the old behaviour on real lake beds (frozen lakes
were walked on, deep water blocked); the fall guard sits 4 m below the dig
limit and moves with it when the caves deepen the world; the hash value
indices of the depth forms get names with the organic variants (next
package).

Verification: `python3 tools/check.py` green (terrain 41, water model 45
checks); `capture_water_edits.gd -- 1` runs every step (divert, undo, pit,
fill, lake channel, mountain lake outflow, lava pit, lava divert).

Known and open after this package (water physics, next packages):

- A course wets a band 3 columns to each side of its way; a small flat
  bounded by walls (a trench floor's dead end, a bypassed arm of the bed) is
  not covered wall to wall yet.
- A course takes the first lower way it reaches; a dug pit beside it that
  is not on that way stays dry (seen with a pit in a lava stream's U-turn).
  Whether water should split into every lower way it touches is asked.
- Which structure pieces block water besides plates and solid pieces as
  built now (doors, fences, furniture) is asked.
- A mountain lake that lies on the border of snow and another climate shows
  square ice patches (the ice follows the cells).

## Merges of main and added scope (2026-10-01)

- Main merged up to `c492e30b`. `WorldGait` (the Rifthollow movement
  package) replaced `speed_scale_at`; it reads the water model now (a
  filled pit wades, lava slows like a pond, a pool's surface is the water
  level), `WorldGround.speed_scale_at` is gone. A stream bed at a lake's
  level keeps the lake's water when its stream is diverted.
- **Cliff drops and fall damage** joined A4.8 (user 2026-10-01, recorded by
  the Rifthollow session in `roadmap.json` and `plan/world.md` §3.2): drop
  from every cliff, gorge and crater edge (the rail stays only where the
  drop ends in deep water, until the movement package opens it); no damage
  below 4 m, rising evenly, lethal from about 12 m; landing in water (not
  lava) none, a deep snow layer halves it; mobs never walk off a cliff by
  themselves, a shove knocks them over and they take fall damage.
- **Stream water slows to 85 %** everywhere (user 2026-10-01): gait
  `stream` stays the lake-level stream cells (wade clip), shallow flowing
  water gets a new gait `brook` (plain clips; agreed with the Rifthollow
  session).
- **Ground cover** follows the water model (`2e0676b5`, `4469b06c`; reviewed
  by the ground-cover session): no tuft and no layer on a wet column, the
  ash layer keeps its clearance from lava that still flows and from the
  water model's lava (`WorldGround.lava_near`, skipped while the model
  holds no lava). A dried stream bed stays bare; the user decides that
  look from a capture of a dried bed in the snow.
- After the A4.8 merge this session starts the fresh session "Movement
  package II" (swimming, ledge pull-up, glide), after confirming with the
  user (user wish relayed by the Rifthollow session).

## Work package 2: water fit on generated terrain (2026-10-01/02)

The user's main complaint, with a screenshot of a stream whose water sheet
stood out past its bank: "no water standing past its ground", wanted
everywhere, and the fault class kept coming back. `game/tests/test_water_fit.gd`
measures it on the chunk meshes (headless, no game start): every outer edge
of every liquid surface (lake and flood water, ice, stream water, lava) must
end at more of the same liquid, at a bank, at a falling sheet or as a film
that has run out; every falling sheet must hang between its liquid and its
landing (kinds: flush, drop, step, bare; source, hang, lost, cut, double).
It never passes on a world without liquid (`MIN_EDGES`, `MIN_SHEETS`). First
run on seed 1 (9 x 9 chunks): 198 faults on 2851 outer edges, all on streams.
Causes and fixes:

- **Banks** (`TerrainStreams.level_of`, `BANK_REACH`): at a cascade the bank
  of the lower cell stood exactly level with the bed above it, and a bed
  beside lower ground had no bank at all. Dry ground at or below a
  neighbouring bed now rises a step above the highest such bed, and no dry
  ground within two cells of a bed lies exactly at that bed's level.
- **Beds own their ground** (`TerrainContourField.bed_owner`): a sample near
  a stream belongs to the bed of the stream cell with the heaviest weight
  (tie: the higher bed); the stream cells count toward a threshold only up
  to that bed's level, only against the open ground below it, and never on
  a bank. A lip is one straight line for every step of a fall, and no bed
  apron runs along the next bed's walls. A lip that wanders off the cell
  border (three attempts) left wedges where it met its bank and was dropped.
- **Whose water** (`TerrainContourStream.bed_of`, `band_bed`): a band at a
  bed's level carries that bed's water when one of the marching triangle's
  own corner samples is the bed's, the same samples the terrain draws the
  band from.
- **Falls** (`TerrainContourStream.fall`): every open edge of a stream's
  water is a lip and pours; a sheet lands on what the mesh shows right in
  front of it (`TerrainContourField.level_at`), on the lake's surface over a
  lake, not at all in a slot; a fall that lands on a dry ledge under its lip
  runs on over the ledge's edge (`_ledge_source`, `wall_at`).
- Sonnet review done, findings fixed (one weight sum `bed_shares`,
  `square_of`, integer ledge steps, the audit's `COVER` and `_doubled`).

Verified: seeds 1, 2 and 3 at 17 x 17 chunks, 0 faults each.

## Water decisions (user 2026-10-02)

Asked with the capture `artifacts/water-edits/seed_1_snow_after.png`:

| Question | Answer |
|---|---|
| A dried stream bed (its stream was diverted) | **Bare bed** in every biome: the dark gravel and earth bed stays visible (no cover layer, no tufts), so the old course reads and comes back with an undo. |
| Water with two open ways (a side channel at bed level that leads downhill) | **It splits, every open way**: side channels at bed level become arms of their own, pits with a connection fill; a deeper channel still takes the whole stream. A high technical safety cap (about 16 arms per stream). |
| Pieces that hold water back | **Walls and plates only**: walls, floors, foundations and stairs; doors and windows count as wall. Fences, furniture, chests, lamps and plants let it through and stand in the water. |
| Diverted water on level ground with no channel | **A thin film that runs out at its edge**: the surface thins toward its free edge and ends at ground height; nothing floats or stands past its ground. A real bed is a dug channel. |

The home core (a solid block of 3 x 3 columns) is treated as wall: the
water flows round it. Since 2026-10-02 the user wants no game starts for
testing until further notice: this package was verified headless only.

## Work package 3: edit water (2026-10-02)

The four decisions above in the model, and the same fit on edited terrain.

**Model** (`TerrainWater`, `TerrainWaterCourse`):

- Only plates and wall-like pieces hold water (`StructureLayer` "dams",
  `dam_columns`, `blocks_ground`).
- A course takes every near way off a flat as an arm of its own (`WAYS`,
  `SPREAD`, `MAX_ARMS`; arms merge where they meet), and dug ground level
  with the water and joined to it fills from wall to wall (`_still`).
- **A pool never rises above the flat that feeds it.** Before, a pit dug
  beside a bed filled past the bed's level, flooded the bed and ran off over
  the ground a step higher. Now the pit stands level with the bed (`full`)
  and the flat is searched again for its other ways (`feeders`). A course's
  first flat is capped at its own level too: a bed with no way on ends in a
  puddle, also when a pit beside it is full or a column of it was dug.
- A pool's water leaves over the ground level with its surface as over any
  flat (the same band, the same ways); before, a single column was wet, and
  none at all where the course ended there (a pit in a level lava bed left
  the bed dry between the pit and the rejoin).
- A blocked bed's puddle reaches the block (`HOLLOW_REACH` is a cell and
  `NEAR` columns).
- A course on ground at a lake's level runs on to the lake's water (the
  old "mouth at the water table" rule left it ending in a fall onto dry
  beach). The ground level with a gate's lake is its dry shore: only what
  was dug below it takes the lake's water.
- A natural column holds lake water where the mesh draws it
  (`TerrainContourField.natural_column` with
  `TerrainContourWater.LAKE_REACH`); before, low shore columns beside a lake
  counted as dry ground and drew courses into them. The same value is the
  edit authority's natural water (`TerrainEditAuthority.water`), so the
  player's water level, the wet footstep and the rift tool's strokes now
  count those shore columns as lake too, as they look.

**Mesh** (`TerrainContourStream`, `TerrainContourMesher`,
`TerrainContourWalls`):

- **Course water is drawn from the samples** on its columns (`_course` in
  `bed_of`), like a generator bed: it covers its columns and the band on to
  the bank's own contour. Before, the triangle's middle picked a column and
  the water ended at the column border short of its bank. Cells round a
  course are always contoured (`flow_zone`).
- **The thin film** (`lift_at`, `_wetness`): where the model's water ends on
  ground level with its bed (a dried bed beside it, a band on open ground, a
  puddle) the surface runs out to ground height within a sample. A fall's
  top follows the water's edge (it slants where a film runs out along the
  lip; no sheet where the film has run out). The film exists only near the
  model's water (`film_zone`), so generated water looks the same in a chunk
  with edits elsewhere as in its neighbour without.
- **One surface at a level pool**: where stream water borders a pool that
  stands level with its bed (a full pit beside a stream, a pool's outflow)
  it meets the pool's surface (`POOL`); before, a 10 cm sheet stood between
  them, at an outflow even facing the wrong way.
- **Wall normals** (`TerrainContourWalls.crossing`): a hard edit's wall runs
  through its high corner samples, whose middle is the wall's own, so the
  "face the low side" test was undecided and half of all hard walls faced
  uphill (in the code since A1). Falls into dug pits were missing because
  of it; the walls' facing and their dug-step materials are now the same on
  all four sides of a pit. **The collision is unchanged**: it keeps reading
  the ground across such a wall along the wall's line (`across`), as it
  always has, so a steep dug staircase is a railed cliff or a climbable
  step depending on its direction, as before. The cliff-drop package
  (rails go, the player drops) decides that.
- **Flood water** covers exactly what lies under it: ground below a pool's
  level beside the pool keeps its own look and a stream on it keeps its
  water (`_flat_triangle`, `_bands`: before, all lower ground within 1.5 m
  of a pool took the lake-bed look and lost its stream water).

**Audit** (`test_water_fit.gd -- --edits`, eight scenes from
`game/tests/water_scenes.gd`: a pit in a bed, a diverting trench, a filled
bed, a side channel with a pit, a level dead-end channel, a pit joined to a
bed, a trench from a lake, a pit in a lava stream): first run 354 faults in
8 of 8 scenes. The audit itself learnt: sheets with a slanted top (read from
both triangles), a film that has run out, a shared edge is more liquid
(a probe 6 cm beyond a thin triangle read the wrong plane), and a wall
rising from the edge is a bank (a hard edit can leave a natural rim without
width between a bed and a pit; the collision walls show it).

Known and left: such a rim without width (a paper-thin wall of the natural
bank, up to a step high) stands where a hard pit cuts into a bank within a
sample of its contour. It is terrain from A1's hard edits, not water; the
water ends at it correctly.

Sonnet review of this package (a Python port of the course solver, fuzzed
on about 9,000 scenes; the mesh side by reading): no endless loop, pools
never above their cap. Fixed after it: the first flat's cap (above), a
bound on the flats an arm crosses, arms flow into another arm's dry ground,
each way queued and each end noted once, the collision kept as it was, the
film near the model's water only, one overlap test for `occupied` and
`blocks_ground`, the every-open-way scenes shared by both tests
(`WaterScenes`), a test of which pieces hold water back, a minimum of
measured edges per edit scene, dead code and stale docs.

Verified (headless, no game start), on the tree with work package 4:
`test_terrain_v6.gd` 45 checks, `test_water_model.gd` 66 checks,
`test_water_fit.gd` 23 checks (seeds 1, 2 and 3 at 9 x 9 chunks and the
eight edit scenes), 0 failures each; before the review fixes the wide run
(17 x 17 chunks per seed plus the edit scenes) was clean too. The fit suite
needs about four minutes of CPU; under the load of other sessions' renders
it ran 24 minutes and past the 480 s limit of `tools/check.py`, which is a
limit of wall time (the suite itself passed).

Owed when game starts are allowed again: before/after captures of the
cascades for the user, the moved-water captures (tufts, sand, ash, snow) for
the cover and props session, the mob check in every cover at the phase end.

## Work package 4: water leftovers without a game start (2026-10-02)

The parts of the water list that can be verified headless (the look parts
need captures and wait for the user's word, see the open points):

- **Stream water slows to 85 %** (user 2026-10-01): `WorldGait` gait
  `brook` for flowing stream water (a generated stream that still carries
  open water, not lava, not frozen, not dried by the water model; a course
  of the model), while the body stands in it (the banks inside a stream
  cell and a plate over the water lie higher). Plain clips, with splashes
  and rings at the water's surface (`Footfalls`), the catalogue's
  shallow-water step `sfx_step_water`. Gait `stream` (stream cells at lake
  level, wade clip) slows to 85 % too.
- **Plunge pools under stacked falls** (`TerrainStreams._basins`,
  `FALL_STEPS`): falls of 0.5 m or more in cells one after the other that
  drop 1 m only together end in a plunge pool like one tall fall (a tall
  fall has its own pool; the stack starts anew below it). On the developer
  seeds about 13, 10 and 2 more pools within 13 x 13 stream regions;
  `test_terrain_v6.gd` checks them (`_stacks`).
- **A lake freezes as a whole** (the open point "square ice patches"):
  whether a lake cell is ice came from the snow climate of its own natural
  height, so a mountain lake at the snow line froze cell by cell. Now the
  climate at the height of the water's surface decides
  (`TerracedWorldGenerator.Field.frozen`, `frost`), and where the cold ends
  inside a lake the mesher draws the ice's edge along the smooth frost line
  between the cells (`TerrainContourField` "frost",
  `TerrainContourWater._part`: a second clip of the lake's polygon): no ice
  over open water any more (the two surfaces overlapped by about 1.5 m at
  the same height), no stepped edge. A beach forms only beside open water.
  Seen in top views of the meshes (seed 2 at 320 / 604, seed 1 at 240 / 800).

A second Sonnet review read the changes since the first one (the fixes and
this package): the collision is bit for bit as before, no loop without
bound, no recursion through the frost margin. Fixed after it: a stream bed
frozen with its lake is no brook, the stack rule above, the exact division
of a partly frozen lake, shared helpers (`mark_around`, `_column_at`,
`StructureLayer._is`, one `frozen`), the named `NO_FIELD`.

The look parts followed with captures (work package 5).

## Work package 5: the water look (2026-10-03/04)

Built with capture runs (user 2026-10-03: targeted captures for the water
look are allowed), the user's choices of 2026-10-04 on a contact sheet
(`artifacts/water-look-sheet.png`).

- **One water everywhere** (user 2026-10-04: puddles and every other water
  use the same new shader, no duplicates). The surface lives in
  `terrain_water_surface.gdshaderinc`: its depth over the bed (read from the
  depth texture) picks three tones (shallow, mid, deep) across a Bayer
  dither, so the stepped beds read through and nothing else patterns the
  water (no blotches); a height map of two noise layers, stretched into
  wavelets along the screen rows, is lit against the sun (normal map) and
  its steepest sunward texels glint; a foam line and a dark rim at the
  shore. `terrain_water.gdshader` draws lakes, the water model's pools,
  flood water and, as flat decals with a rounded outline
  (`terrain_pool_outline.gdshaderinc`), ponds and puddles;
  `terrain_stream.gdshader` draws the streams with the same surface, its
  ripples carried downstream. Gone: `terrain_pond.gdshader`,
  `terrain_puddle.gdshader`, `terrain_water_glint.gdshaderinc`. Colour
  variant "tief" (user's pick of three). Swamp ponds are the same water in
  swamp tones (`TerrainPresenter.MURKY_POND`); algae and the ripple ring
  went (user: water plants come later, under and above water, for every
  water but puddles).
- **Ice without cell-shaped patches** (`terrain_ice.gdshader`): the mesh's
  shore distance is exact only for about a metre, so the pale band ends
  inside that; the deep-blue centre comes from the 2 m corner field through
  a wide dither. Frozen ponds are the same ice on a decal.
- **Ponds in the desert (a rare oasis, `TerrainPools.OASIS_CHANCE`) and the
  snow (frozen)**; no puddles there. The sand and snow cover layers leave
  ponds open (`GroundCover._layer_columns`), they lay over them before.
- **Fill and drain animation** (`WaterFill`; user 2026-09-30: settled state
  plus a 1 to 2 s animation; 2026-10-04: draining too). The water model
  notes what an update changed (`TerrainWater.before`, `dry_before`);
  `WaterFill.plan` makes the fresh columns of it (a course runs in along
  its distance from the source, a pool rises as one surface from its pit's
  bottom, a pit dug into a stream fills), `WaterFill.drained` the columns
  whose water went or sank. A chunk's swap gets per-chunk copies of its
  liquid materials with a mask of those columns
  (`terrain_water_fill.gdshaderinc`); draining keeps the old mesh's liquid
  surfaces until they have sunk. An animation goes on across a second swap
  of its chunk. Lava fills and drains the same way. A load animates nothing.
- **Lava meets water** (user 2026-10-04: the water wins). A course notes
  the other liquid's column it ended on (`TerrainWater.meets`). New rule:
  lava also ends on the water another source holds (before, two diverted
  liquids could lie on the same columns); the water runs as if the lava
  were not there, and lava sources are solved again where water came or
  went in a cell they read. `terrain_lava.gdshader` cools the lava round a
  meeting point to a crust with glowing cracks; `MeetSteam` puffs rise
  there. `test_water_model.gd` checks it on a trench that leads a lava
  stream into a stream (`WaterScenes.lava_meet`): meeting points, no column
  held by both liquids, equal to a fresh solve, undo.
- **Sounds**: `LiquidSounds` follows the water model (dried stream cells
  are silent, courses and lava pools sound).
- Review tools: `capture_start.gd` holds the 10 s start deadline off in
  capture tools only; `capture_depths.gd` shoots look variants
  (`--looks`) and the desert and snow ponds; `capture_water_edits.gd` holds
  the fill animation and shoots its stages, with the steps `sand` and
  `meet`; `capture_streams.gd` goes again when the player was sent back.

Verified: `test_water_model.gd` 76, `test_terrain_v6.gd` 45,
`test_water_fit.gd` 23 checks, 0 failures; captures in `artifacts/depths`,
`artifacts/streams`, `artifacts/water-edits` (seed 1 and 2).

Review fixes (2026-10-04, fresh session on `claude/kind-meitner-c1d093`,
which carries this branch plus the current `main`: groves, bare-biome
plants, volcanic props, Gaiathyr phase 2; the merge had no conflicts):
- The fill and drain plan waits in `WaterFillQueue` and goes with the
  rebuild that is launched next for its chunk (before, the swap read it, so
  a second edit during a rebuild in flight gave its plan to the wrong swap);
  a reload clears it. `generated_world.gd` is at 581 lines with that.
- `TerrainWater.meets` holds the meeting columns only; their surface is read
  when a chunk's window is taken (`meet_level`), so no stored level goes
  stale and the state no longer depends on which source was added last.
- Meeting points are one per 2 m cell (`MeetSteam.points`): the lava's crust
  takes the `MAX_MEETS` nearest to the chunk's middle (before: the first
  eight of the window incl. its margin), steam is one emitter per cell, at
  most `MAX_EMITTERS` per chunk, on the waterfall spray's particle helpers.
- Shaders: `water_fill_lower` and `water_fill_hidden` shared by the three
  liquid shaders, the surface's alphas and ripple mix are uniforms, a pool
  decal no longer reads the depth texture; `lake_material` is
  `ice_material`; `LiquidSounds` gives a cell one loop.
- Left as they are: the third copy of the start-deadline wait
  (`capture_start.gd` beside the Ancient stage and promo capture tools,
  which belong to other sessions) and the shore field computed for every
  chunk (only ice reads it).
- Not judged yet (needs the screen): the fill animation at a chunk seam (the
  plan is split by column ownership).

Answers of the user to the open points (2026-10-04):
- Water plants: a package of the props queue after A4.8 is in `main`.
- Sounds: all three (a hiss where lava meets water, water running in, water
  draining); row in `Documentation/audio/sfx-backlog.md`, prompts with the
  phase's audio check.
- Water a world dent lets in follows the terrain, onto a plot too where its
  ground lies lower; no rule for the plot's edge.
- Mobs slow to 85 % in stream water like the player; the splash in the
  water model's water is added in A4.8 (through `Footfalls`).

Open after this package:
- The splash in the water model's water (above).
- The oasis frequency (`TerrainPools.OASIS_CHANCE` 0.06) is not confirmed
  by the user yet.
- Owed once game starts are allowed: before and after captures of the
  cascades, a mob check in every cover, the fill animation at a chunk seam.
- `structure_authority.gd` stands at 622 lines: split with its next change.

## Added requirement: mountain shapes (user 2026-10-04)

Binding for the terrain generation: when the depth forms are built, the
generation of the mountains is reworked too. Almost all mountains look
alike today (a big block with rounded corners), which does not read as
natural. The terrain is generated naturally random, with real, noticeable
variance in shape, in every biome. It is part of the package "organic depth
forms" (roadmap A4.8 part 2, `plan/world.md` row "Depth variation A4.8").

Answers of the user (2026-10-04):
- Forms, mixed at random: ridges and chains (a crest line, spurs,
  saddles), single peaks (narrowing to the top, steps of uneven height, one
  steep and one gentler side), broken massifs (several summits with valleys,
  cirques and bays, a jagged outline), table mountains (a flat top, steep
  walls, an irregular outline, single rocks before it).
- An own character per biome, weighted, every form possible everywhere:
  desert table mountains and rock towers, snow and stone rugged ridges and
  peaks, forest and grass soft ridges and chains of hills, swamp low knolls,
  ash broken.
- Flanks: a mix of walls and slopes. Wall heights vary (about 2-10 m),
  between them walkable slopes, scree ramps and ledges; each mountain has
  steep and gentle sides at random; passes and rock stairs stay.
- Review: headless relief maps (top view with shading, several seeds and
  biomes, before and after) as a sheet first, then a few targeted game
  captures of the forms for the approval (the user allows those).

Where the block shape comes from today (`TerrainRelief`): the mountain mask
is one low-frequency noise (750 m, two octaves), so its outline is round;
inside it the height is `_peaks(noise) * tall`, which stays near half the
massif's height almost everywhere, and the cliff bands floor it to 6 m
tiers of the two-octave relief: a slab in the mask's outline. Starting
points for the rework: a form per massif chosen by low-frequency noise and
the climate's weights; a warped, ragged mask outline; height profiles per
form (ridged noise along a crest, distance to jittered summits, a plateau
threshold); an uneven ladder of tier heights in place of the fixed 6 m
band; gentle sides through the pass mechanism (`way`: smooth relief snapped
to 0.5 m rock steps). `test_terrain_v6.gd`, `test_water_fit.gd` and the
stream tracer read this relief and must stay clean.

