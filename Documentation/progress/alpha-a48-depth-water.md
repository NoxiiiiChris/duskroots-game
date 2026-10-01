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
| Structures and water | **Solid pieces block water**: walls, blocks and pillars count as high ground for the water, which flows around them (as around filled ground, without damming); floors and plates over water let it pass beneath |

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
  carries a stream; lava follows the same rules. Rendering: courses draw as
  stream water on the columns (`TerrainContourStream.fine_at`), pools as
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
  (`StructureLayer.blocks_ground`, `solid_columns` for the load), and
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
