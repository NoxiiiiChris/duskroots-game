# Alpha A4.7 — Terrain v6 (decisions, 2026-09-29)

Decisions: [alpha-plan §3.2](../plan/world.md#32-terrain-v6-decisions-user-2026-09-29--phase-a47);
scope and exit criteria: alpha-plan §11. A4.5 follow-ups decided in the same
session: alpha-plan §7.2 ("Follow-up decisions after the A4.5 build").

Status (2026-09-30): **generator v6 spike and natural rock walls done** on
`claude/inspiring-sammet-6288ba` (A4.5 follow-ups committed first), then
merged into `main` (2026-09-29); the open points went to a fresh session
(user 2026-09-29). Relief approved.
The digging, mesher split/speed-up, natural rock ground + bare ground,
streams/waterfalls (`76ad027d`), mountains/ways up/ledges/landmarks
(`d6b4b362`) and connected water (`eeb117e9`) packages are done on branch
`claude/intelligent-rhodes-d40d41` (merged into `main` on 2026-09-30, see
below), and since
2026-09-30 also the phase-end package (generator version 7, streams never
climb, terrain test, lean `check.py`; `98b7122d`), the stone moss
(`9bb5c66b`), the merge of `main` into the branch (`5ac3ebde`) and the water
review and rework (`de0b88f9`, `12c50c40`). The phase-end performance check
followed; the branch was **merged into `main` on 2026-09-30 (`c68c8cdc`)**,
and the user closed the phase the same day.
Performance work is deferred to the final test before the alpha release
(user 2026-09-30, [performance.md](performance.md)). Next (user interviews
2026-09-30): phase A4.8 Depth and water (water behaviour when editing and
depth variation together, cleanly structured), and the magic and ash biomes.

## Starting point in the code (checked 2026-09-29)

- `TerracedWorldGenerator` (v5, `CONTRACT r5-terrace-v5`): height =
  continent fBm (1/800, ×6 m) + detail fBm (1/160, ×4.5 m) + 2.2 m; 2 m bands
  with a plateau curve (`PLATEAU 3.5`) quantised to 0.25 m steps; one-cell
  spikes despeckled. 80k samples: max natural edge 1.25 m.
- Climate biomes in `climate()`: snow (h > 8.5 m or cold), stone (h > 5.5 m),
  desert, swamp, forest, grass, grove; magic is not generated.
- Water: lakes below 0 m (shore = cell grid, ice in snow), rounded ponds and
  puddles per chunk; the A1 flooding rule (generator lakes only).
- Natural rock forms: `natural_plates.gd` (A4.5), ~1 per 60 × 60 m, stone and
  snow ×2, rare floating islands.
- Ground cover: `ground_cover_field.gd` on grass/grove/forest only.

## User references (2026-09-29)

`artifacts/a47-references/` (gitignored, local evidence):

| File | Used for |
|---|---|
| `ref_cliff_forest_user_2026-09-29.jpg`, `ref_cliff_plateau_user_2026-09-29.jpg` | Mountain/cliff generation and look: clean grass top, light scalloped rock lip, rounded rock bands and pillars, dark foot shade, cast shadow; clean transitions, nothing stacked |
| `ref_waterfall_bridge_user_2026-09-29.gif`, `ref_waterfall_stonecircle_user_2026-09-29.jpg` | Waterfalls adapted to Duskroot: stepped cascades over rock ledges, bright teal water, foam bands, glints, pool with lily pads/stones; round stone plaza |
| `ref_ruins_user_2026-09-29.jpg` | Ruins: broken grey stone walls, arched window openings, lone pillars, scattered blocks |

The user asked to research proven techniques where the approach is unclear
(e.g. how to render tall heightfield cliffs in this look without visible
stacking) before the spike.

## World start measurement (2026-09-29, carried over from A4.5)

Headless and windowed probes (a temporary script, removed afterwards):
start 3.2–4.0 s; worker time per chunk ~380 ms, of which the contour mesher
~340 ms (87 %); generate, borders, pools, ring, snapshot/hash and the
admission check together ~1 s for all 25 chunks. Only 3 chunks ran at once
(Godot's WorkerThreadPool gives low-priority tasks ~30 % of its threads); 8
high-priority workers kept the same throughput (~7–8 chunks/s, ~1.1 s per
chunk) and cost the main thread time, so the mesher does not scale across
threads (lock or allocation contention suspected; profile first). The first
~5 windowed frames take ~1.5 s together (shader compilation and first loads
suspected). Ground-cover builds now start at `READY` (`337395d1`).

## Spike (2026-09-29)

- **Generator v6** (`TerracedWorldGenerator`, contract `r6-terrain-v6`;
  `WorldDescriptor.GENERATOR_VERSION` 2, v5 worlds listed as unsupported and
  left untouched): continuous height = continent + hills (flattened in
  desert/swamp climates) + mountains inside a low-frequency mask; cliff
  zones (mountains, rarer lowland zones) snap the height down to whole bands
  (6 m / 2.5 m, blended by the mask), ramp zones keep the continuous slope
  (cliffs fade out there: the ways up), micro relief on plateaus; peaks
  capped at 30 m. Stone and snow are mountain biomes.
- Review tools: `game/tests/capture_terrain_overview.gd` (headless relief
  maps + statistics per seed) and `capture_terrain_spots.gd` (in-game shots
  at the nearest tall mountain cliff and lowland cliff; the developer seed
  `--seed=` / `App.developer_seed` opens the unsaved test world with any
  seed).
- Seeds 1-3 over 1.1 x 1.1 km: mountains 9-18 % stone + 9-13 % snow, peaks
  ~21-24 m, cliff edge cells ~1 % (half of them >= 4 m). User 2026-09-29:
  keep these amounts.
- In the game the old wall look failed on tall walls (the 2 m side texture
  repeats: stacked slabs; walls facing away from the sun almost black; stone
  tops look like cobbles). User decisions: real relief walls, stylised wall
  light, natural rock ground (alpha-plan §3.2).
- **Relief walls, first prototype** (rounded pillars with lobes and a light
  lip, displaced grid): rejected by the user ("like a plank fence"); replaced
  by the natural rock walls below.

## Natural rock walls (2026-09-29, second round)

User input: three new references (`art/references/inspo/terrain_cliffs/`:
a grass meadow mesa of chunky rock blocks, a pit wall of blocky columns
under an earthy grass rim, a basalt cliff with lit column tops fading dark),
"it must look natural", use Perlin/Gaussian noise where it helps; after the
first round: the west side of the lowland mesa still had the old texture,
the top texture must blend into the rim, and sides facing away from the sun
must not be lit brightly. Decisions (alpha-plan §3.2): direction approved and
refined, rock from 0.5 m, warm grey rock under grass, cover as built.

- `TerrainCliffRelief` (rewritten): a natural wall from 0.5 m that faces the
  camera becomes rock columns (Gaussian widths around 1.1 m, mountain rock
  x1.5) of stacked blocks. Joints sit in world cells (column chance around a
  Gaussian mean plus a strata noise band, so joints gather in beds), bend
  once and slant; a block has a flat front with a ridge (two faces the sun
  lights differently) and bevels into its column joints (crevices or shallow
  seams). Block depth follows a seeded rock-mass noise plus Gaussian jitter,
  its lean a lean-zone noise; lit caps (ledges) appear where a block stands
  out from the one above, overhangs shade the block below. The rim rises
  and falls with a noise (groups of columns reach it), the foot flares out
  per block. A dark backing face behind the rock closes every gap.
  Everything is world-anchored (u = the base line's screen x, world height,
  the world seed's `rock_noise`), and each piece is pushed out along the
  smoothed field-gradient normal at its ends
  (`TerrainContourWalls.edge_normal`), so pieces of neighbouring
  triangles and chunks join exactly. Walls below 1.5 m are shallower,
  0.25 m steps keep the grass edge; walls turning away from the camera fade
  flat. Collision is unchanged (flat walls, rails, steps).
- `terrain_cliff.gdshader`: stepped tones from each face's true normal
  against the sun (`sun_direction` global shader uniform, set by
  `App.apply_atmosphere`; the sun sits in the west, so south faces read lit,
  fronts mid, east faces dark), light texel line under cap edges, shade
  under overhangs, crevice lines, sparse grain and cracks, a darker foot;
  lit like flat ground (day/night tint), no received sun shadow. Caps carry
  cover in patches, and the fringe continues the top's own texels
  (`terrain_texel.gdshaderinc`, shared with `terrain_top.gdshader`) over
  the rim with hanging blades (grass) or lumps (snow), so the top meets the
  rim without a line.
- Review tool `game/tests/capture_cliff_stage.gd`: synthetic round mesas
  (grass 2.5 m and 1 m, stone 6 m under snow 12 m, desert 2.5 m) meshed by
  the real mesher and presenter under the game's camera and sun, every wall
  orientation, a few seconds per run (`artifacts/cliff-stage/`).
- Measured (headless, 25 chunks each around a seed 1 mountain cliff and a
  lowland spot): mesher mountain mean 207 -> 224 ms per chunk (+8 %, with
  the columns memoized per mesher), worst 344 -> 440 ms, 1.6k rock
  triangles per chunk; lowland 175 -> 181 ms (+3 %). Generator v6 itself:
  6 ms per chunk state plus 2.2 ms for the mesher's 3-ring cell window.
  Worker-thread time; the mesher speed-up package addresses it.
- Code review (Sonnet): no functional bug, collision unchanged; fixed the
  screen conversions (CardinalFacing), the shared hash/noise helpers
  (GroundCover's hash, the generator's noise, the texel include), the file
  split (TerrainCliffRock), the column memo, named tuning values, dead code
  and stale docs, cap rows in the tops' texel rows. Left for later: one
  shared integer hash for GroundCover, NaturalPlates, PropGroundNest and the
  rock (coordinate with the ground-cover session), the mesher split, the
  packed emit API.
- Captures: `artifacts/cliff-stage/rock_walls_review*.png`,
  `artifacts/terrain-spots/` (the pillar prototype in `pillars/`).
- Update 2026-10-04 (props queue, commit 4169300a9, merged into main): the ash
  fields' cliff walls take their own rock set 6 "basalt"
  (`TerrainCliffRelief.ROCK["ash"] = 6`, a seventh `ROCK_TONES` row, scale 1.5,
  same geometry as the mountain set; user "A: Blockform", no glowing joints);
  ledges of ash cliffs use cover set 9 "ash ground" (`ASH_COVER`, shader
  uniform `ash_cover`: the stone tile greyed, no moss); `capture_cliff_stage.gd`
  gains `--ash`. Checked on the cliff stage only, not in a real world. Details
  in `alpha-a45.md`.

## Digging on the new terrain (2026-09-29)

User decisions (alpha-plan §3.2): dug walls use the "soil" look (biome
material to 1 m below the natural surface, flat natural rock below),
chosen from stage mockups (`artifacts/cliff-stage/look_{strata,soil,rock}_dig_*.png`);
the remaining A4.7 points run in a new order; the starter Moosling now
prefers the spawn's own terrace.

- Stacked walls: where an edit meets a cliff (and where nested natural
  levels share an edge), consecutive walls with coinciding lines (within
  3 cm) are drawn as one wall on the lowest line, so rock runs from the
  real foot to the real rim with one fringe. Every wall keeps its own
  collision (collision unchanged).
- Wall look per step near edits: natural steps stay rock, dug steps follow
  the soil look, built layers are unchanged (`mside:<material>`). A natural
  part of a wall under a built band is now rock too (before: the old flat
  pack texture), without a fringe.
- Rock never reaches into edited columns: the relief flattens to flat rock
  at changed columns (other height or built layers; flood water alone does
  not count), full from 1.0 m away. It also flattens where the terrace
  behind has rock of another form size (mountain vs lowland rock), so rock
  ends closed. Backing and fringe keep fixed offsets, so flat rock does not
  z-fight.
- The rock set/biome of a wall comes from the nearest cell at or above the
  wall's top level (a smoothed wall could take the lower meadow's rock: a
  tan column in a grey mountain cut).
- Spawn check (Sonnet, headless probe, seeds 1-40): spawn and starter found
  for all 40 seeds with no fallback; spawn search 1-120 ms (mean 27 ms, once
  in `GeneratedWorld._ready`); spawns up to 436 m from the origin and on
  terraces up to 8.25 m. The starter could land on another terrace (seed 26:
  3 m higher, 15 m away), fixed: `open_point_near` takes a `level` filter,
  the starter searches the spawn's level first and falls back to any level.
- Review tools (not tests): `game/tests/capture_cliff_stage.gd -- --dig
  [--verify] [--collision]` applies pit/notch/raise/rim/cut/step/trench
  strokes through the real `TerrainEditAuthority` on the synthetic stage (a
  shallow lake added for flooding); `--verify` re-meshes every reached cell
  alone on top of the unedited pieces (the game's per-cell rebuild) and
  compares with a full build: 91 cells, 0 differences.
  `game/tests/capture_dig_review.gd -- <seeds>` runs the real game on a
  developer seed: pit/notch/raise strokes at the nearest mountain and
  lowland cliff as undo steps, latency print, player walks, undo/redo, shots
  in `artifacts/dig-review/`.
- Verified in the game (seed 1, mountain 6 m cliff and lowland cliff): the
  player falls into the 1 m pit onto its floor (no fall-through), jumps out
  again, walks into the notch and is blocked by the raised earth; undo/redo
  work (55-85 ms visible). Visual: no rock in pits, no poke-through at the
  raised block, notch and rim cuts clean (stage and game shots).
- Latency: the first stroke at a spot took 251 ms (mountain) / 390 ms
  (lowland) to show, later strokes 54-171 ms; the unmodified `main` build
  measured 158 / 144 / 133 ms at the same mountain spot, and this package
  adds +2 % meshing cost on the stage (1475 -> 1503 ms for 9 edited
  chunks). Edit latency on v6 terrain already exceeded the <= 150 ms target
  before this package; the mesher speed-up must fix it. Debug/editor build
  timings.
- Rebuild reach checked: the ledge probe's theoretical reach (0.6 m + edit
  window) exceeds 2 m, but an edit only changes a probed level within
  ~0.5 m of its column, which stays inside the +-1 cell rebuild reach; the
  stage verify found no mismatch.

## Mesher split and speed-up (2026-09-29)

Commit `c01887e7` on `claude/intelligent-rhodes-d40d41`.

- Split of `terrain_contour_mesher.gd` (1170 lines) by responsibility:
  `TerrainContourField` (sampling, natural fields, edit CSG, changed-column
  memo; 400 lines), `TerrainContourWalls` (crossings, collision, wall look,
  rock fade, dug/natural segments; ~270), `TerrainContourWater` (lakes, ice,
  flood water; ~95) and the mesher core (build, cells, ramps, bands, tops,
  emit; ~550). Output unchanged: the `game/tests/bench_terrain_mesher.gd
  -- 1,2` fingerprints (SHA-256 over every vertex, normal, colour, UV, UV2
  and collision face; 100 chunks plus per-cell edit rebuilds) are identical
  to the previous commit; the cliff stage per-cell verify is clean.
- Profile (editor build, 9 mountain chunks): ~65 % in the per-triangle
  band/contour path, ~20 % field samples, ~7 % cliff-wall probes, ~9 % emit.
- Key finding: GDScript Dictionary/Array/Object allocations and reads of
  shared Dictionaries do not scale across worker threads (micro-benchmark,
  10 threads: plain math and packed arrays 5x, allocations 0.3-0.6x, shared
  dictionary reads 0.1x). The mesher allocated ~20 Arrays/Dictionaries per
  triangle. Flat triangles (all corners on one level, the common case) now
  skip the band path and write straight into packed arrays: serial -12 %
  (mountain) to -34 % (lowland) in the editor build.
- Bug fixed on the way: `_bands` used -1 as "no threshold above", wrong for
  thresholds below 0 (digs under 0 m: wall-foot shade); now a `NO_ABOVE`
  sentinel.
- Release measurement (the user approved downloading the 4.5.2 export
  templates; only the macOS template was kept because the disk ran full),
  seed 1, 25 chunks: release 154-159 ms per chunk, all 25 in parallel
  1.5-1.6 s (2.4-2.7x); editor build 160-270 ms, 1.4-1.7x; debug template
  258-313 ms, 1.2-1.6x (the debug and editor builds count every allocation
  in global atomics). Per-cell edit rebuild 5-6.5 ms release.
- Edit latency in the game (seed 1, editor build, idle world): 50-80 ms for
  pits, notches, raised ground, undo and redo; the earlier 250-390 ms came
  from chunk streaming still running during the strokes. The very first
  stroke of a session took ~200 ms (worker 91 ms): first use of new
  materials (texture loads, shader compile); see the open point below.
- World start (editor build, seeds 1-3): 3.7-4.8 s (deadline 10 s); A4.5
  measured 3.2-4.0 s on v5.
- User decision 2026-09-29 after the release numbers: the mesher is good
  enough; continue with point 2 (rock/bare ground mockups); re-measure when
  streams and landmarks add cost; a C++ (GDExtension) core only if it then
  gets tight (alpha-plan §3.2).
- Starter/spawn question answered (user 2026-09-29): spawn placement stays
  as it is.

## Natural rock ground and bare ground (2026-09-29)

Commit `08b4bad1` on `claude/intelligent-rhodes-d40d41`. User direction from
the look mockups (alpha-plan §3.2): rock ground "yes, continue", bare edge
band "only at real edges", patches "leave as is", tiles "refine".

- Mountain (stone) ground: calm rock mass, soft broken cracks, moss and loose
  stones instead of the pack's cobbles (`tools/tile_pack/bare_art.py` `rock`,
  written as `stone_top.png` by `terrain_art.py`). The moss left the tile on
  2026-09-30 (moss-free tile, moss painted by the world moss field; see
  "Stone moss, water review and rework").
- Bare ground: a second atlas in `terrain_top.gdshader` (tiles
  `<set>_bare.png`: earth, forest floor, scree, snowrock, hardpan, mud;
  generator `tools/tile_pack/bare_art.py --runtime`). It shows in noise
  patches (share per biome: grass/grove 12 %, forest 25 %, stone 15 %, snow
  20 %, desert 15 %, swamp 20 %, magic 10 %; 6 m patches with 1.3 m wobble)
  and in an eroded band (~0.55 m, noise-widened, capped below the field
  saturation, 50 % gaps) along real edges (drops >= 0.5 m). The mesher writes
  the distance to a real edge into the top UV.x from the level-1 threshold
  field. Overlay motifs are hidden on bare texels.
- Tiles refined on user request: periodic Perlin fBm with domain warp, exact
  area shares with Bayer dither, fine relief lit from the upper left, Gaussian
  sizes and clusters for stones, leaves and needles, drifts via a density
  field.
- `TerrainBare` (`game/scripts/world/terrain_bare.gd`) mirrors the shader's
  patch test (`bare_at(biome, x, z)`, pure and deterministic). Scattered props
  keep off bare patches. The ground-cover session was sent the API; the 3D
  grass/forest cover currently still hides grass/forest bare patches (that
  session's decision).
- Swamp shores stay swamp (mud banks) instead of beach; `Field.bank()` keeps
  pools and prop spacing off shores as before.
- Verification: stage verify with digs (`capture_cliff_stage --dig
  --verify`): 91 cells re-meshed alone, 0 differ from the full build (the
  real-edge UV is seam-free). In-game ground shots with
  `capture_terrain_spots --ground` (seed 1). Sonnet review: no bugs; the
  should-fix items were fixed (lazy edge-gap noise, reuse of the dither, edge
  band cap, `share()`, docs).
- **Open measurements (phase-end performance check):** the mesher A/B
  benchmark against the previous commit was inconclusive because other
  sessions' Blender builds loaded the machine (editor numbers noisy, same
  order of magnitude; cost: one extra `g(level-1)` per top vertex). The shader
  frame-time A/B was invalid (the window did not draw; cost: +3 value noises
  per top fragment in biomes with a bare set).

## Streams and waterfalls (2026-09-29)

Commit `76ad027d` on `claude/intelligent-rhodes-d40d41`. Approach chosen by
the user: regional traces (alpha-plan §3.2 "Streams approach"). Decisions
after the first prototype and the user's reviews are in alpha-plan §3.2
("Streams build", "Unified water look", "Ground cover on water").

- Water fills the cut bed from bank to bank, so the width adapts to the
  channel the terrain gives (user: "natural width adapted to the channels");
  this replaced an earlier fixed-width ribbon prototype.
- Frequency medium: 80 % of the 64 m regions get a spring (none in deserts).
  Traces are at most 64 cells, merge into wider streams and end at lakes, in
  hollows or at the length limit (the first build ended them in end ponds; superseded by dug basins in `eeb117e9`, see "Connected water"). Flat
  terraces are crossed with a straight-on bias.
- The generator cuts stream cells one step. The first build cut them below
  lake level at mouths, so the water lay flush with the lake (replaced
  2026-09-30: water at lake level is the lake's, see "Stone moss, water
  review and rework"), and drew one gravel bed (scree tile) in the top shader
  (replaced 2026-09-30 by beds per biome, same section). Falls/cascades are
  sheets at steps between beds or into a lake, with foam below; frozen
  streams are ice; natural rock flattens at falls.
- Edits (first build, still the built behaviour): water hides in stream
  cells whose edit column changed; the A1 flooding rule stays. The planned
  phase "Water behaviour when editing" replaces this (see "Open").
- Unified water look (user chose "lakes as the model"): streams, clear ponds
  (all ponds outside the swamp; the streams' end ponds no longer exist, see
  "Connected water") and puddles use
  the lake palette (foam, rim, shallow/mid tones, glint dashes; clear ponds
  over a sandy bed like the lakes'). Swamp ponds stay murky as the biome
  variant.
- No ground cover on puddles and streams (user: "grass stays out"). The
  ground-cover session implements it on its branch (`GroundCover.cover_of`:
  no cover where `cell.has("stream")`; puddles/ponds are already free in
  `main` since `6d45b64f`). This branch carried a one-line equivalent in
  `ground_cover.gd`; settled by the merge of `main` on 2026-09-30
  (`5ac3ebde`): `main`'s `GroundCover.cover_of` with `STREAM_KEY` is in use.
- Verification: in-game captures on seeds 1 and 3 (`capture_streams.gd`:
  waterfall, cascade, mouth, frozen, pond, puddle); stage dig verify 91 cells,
  0 differences. Two Sonnet reviews; findings fixed (thread safety, ring
  reach, reference cycle, pools on streams, ramp skirts, lake falls,
  allocation-free flat path).
- Measurements: mesher A/B with springs off vs on: +4-8 % per chunk (editor
  build, machine loaded). World start with vs without streams identical
  (~6.5 s editor, seed 1), but the world start is now 6.5-8.3 s under the
  current machine load against 3.7-4.8 s earlier: **open** for the phase-end
  performance check (deadline 10 s; measured there: 3.1-3.8 s).
- Open from this package: once during rapid-hop captures the world failed
  with "Stale collision completion" (not reproducible then; a streaming race
  under teleport hops, not stream-related). Cause found and fixed on
  2026-09-30 (`fix/terrain-job-eviction`): a chunk's waiting "visual" job
  ran after the chunk's eviction and left a body the runtime no longer
  tracked; see the development log. The generator CONTRACT/VERSION was
  unchanged although streams change cell levels; decided at the phase end
  (2026-09-30): version 7 / descriptor 3, CONTRACT kept (`98b7122d`, see
  "Stone moss, water review and rework"). (Note on end ponds reaching ~0.9 m
  over a chunk edge: superseded, end ponds were removed in `eeb117e9`.)

## Mountains, ways up, ledges and landmarks (2026-09-29, `d6b4b362`)

- User request: big mountains more frequent and with more height variation,
  usually climbable (a mountain you cannot get up is fine now and then, not
  the rule). Decisions: ways up = "passes + stairs"; mountain frequency about
  every 600-800 m; natural peaks about 8-40 m, edit limit raised to 48 m.
- Relief: mountain mask wavelength 750 m; a "massif" noise (900 m) gives each
  massif its own height (6-40 m relief); measured peaks per 128 m block
  3-44 m. `TerrainEdits.MAX_HEIGHT` 192 steps (48 m), biome map level bias
  `TerrainPresenter.LEVEL_BIAS` 48. Terrace bands follow the smoothed relief
  (first two octaves), so there are no band-deep pits; mountain tiers stand
  on the lowland bands.
- Passes: corridors along the zero lines of a "passes" noise (~100 m) keep a
  gentler slope with 0.5 m rock steps inside mountains. Rock stairs: 0.5 m
  steps climb to each wall every few dozen metres (stair noise, grade 0.35);
  hollows always get stairs.
- Reachability survey (share of cliff spots with a way up within 30 m walk):
  seed 1 ~35 % -> 41 %, seed 2 ~36 % -> 55 %, seed 3 ~30 % -> 67 %; within
  100 m 68-86 %.
- Wall features on tall rock walls: ledges, overhangs and noses, seeded per
  world. User complaint "ledge tops look glued on, not the real surface
  texture" fixed: wide caps and rim caps show the terrace's own ground
  texture (new cliff kind LEDGE in `terrain_cliff_relief.gd` /
  `terrain_cliff.gdshader`), no bare rock plates.
- Landmarks (`TerrainLandmarks`, new `terrain_landmarks.gd`): rock needles in
  three forms (spire, cluster, tower) and mesas with a walkable tongue (the
  way up), about one per 128 m region, dry ground only, clear of the spawn,
  capped below the edit limit. User approved the look ("Sieht gut aus").
  Capture tool `game/tests/capture_landmarks.gd`.
- Removed: the `NaturalPlates` generator (`natural_plates.gd`) and the
  generator ramp cells (stored natural plates still load). Ponds/puddles
  moved from the generator to the new `TerrainPools` (`terrain_pools.gd`).
- Stone circles/ruins are NOT built: they will be Blender props, mockups
  first for the user's approval. Rift sites and giant trees stay later.
- Sonnet code review before the commit; findings fixed.

## Connected water and waterfall look (2026-09-29, `eeb117e9`)

- User request: "the waters must finally be connected properly"; bug reports
  "a puddle inside a lake" (seed 1) and "angular overflowing water parts".
  Decisions: stream ends = "dig basins"; waterfall = "curtain + spray +
  plunge pool"; night = "foam shimmers faintly".
- Streams end in dug basins where a trace ends in a hollow, and every fall of
  4 steps (1 m) or more gets a plunge pool at its foot. Basin cells
  (Chebyshev 1 around the centre, up to 2 steps above it) sink to the bed, so
  stream and basin are one water surface (`TerrainStreams._basins`, keys
  "bed" and "pour"). The separate end ponds are removed; this also fixes the
  puddle inside a lake (the removed end pond overlapped stream water).
- Banks: dry cells level with a neighbouring bed rise one step. Water
  reaching into a neighbour cell is joined to it at bed level
  (`TerrainContourStream._joined`), which fixes the angular overflow.
- Waterfall curtain (`terrain_stream.gdshader`): lanes of streaks, a bright
  lip, a foam foot. `WaterfallSpray` (new `waterfall_spray.gd`,
  CPUParticles3D) emits pixel droplets at each foot of a fall of 0.6 m or
  more; `WindParticles.update_local_emitters` switches emitters on near the
  view focus. Foam, glints and spray shimmer faintly at night via the new
  shader global `night_factor` (set in `App.apply_atmosphere`, declared in
  project.godot).
- No wall features (ledges/overhangs) beside streams, because they hid the
  falls. Open-spot search moved to `TerrainSpots.near` (`terrain_spots.gd`).
- Verified: stage dig verify 91 cells / 0 differences; world start 7.5-8.5 s
  against the 10 s deadline (machine loaded by other sessions' renders);
  captures of a waterfall on seed 1 by day and at night. The TikTok clip
  session got the waterfall spot (seed 1, foot (-283, 2.0, 37)).
- Notes for the user (open, not decided): basins also form in desert and
  snow (ice in snow); stream water does not slow the player as the old
  ponds did; several stacked falls that exceed 1 m only together get no
  plunge pool.
- Sonnet code review before the commit; findings fixed.
- Stream mouths at lakes, the beds under the water and the width of falls
  were reworked after the user's review on 2026-09-30: see "Stone moss,
  water review and rework".

## Stone moss, water review and rework (2026-09-30)

Commits on `claude/intelligent-rhodes-d40d41` (merged into `main` on
2026-09-30, `c68c8cdc`), in
order: `98b7122d` (phase-end package), `9bb5c66b` (stone moss), `5ac3ebde`
(merge of `main`), `de0b88f9` (water rework) and `12c50c40` (tussock rule for
the pool-front clearing). Decisions: alpha-plan §3.2, rows "Generator
version 7 and phase end", "Stone moss" and "Water at lake level and beds".

### Phase-end package (`98b7122d`)

- `TerracedWorldGenerator.VERSION` 7 and `WorldDescriptor.GENERATOR_VERSION`
  3 (user 2026-09-30; the CONTRACT/VERSION question open since the streams
  package): worlds from before the massif, pass and basin changes are
  unsupported (listed as such, left untouched). `CONTRACT` stays
  `r6-terrain-v6` and seeds the noise, so a seed keeps its landscape.
- Stream traces no longer climb out of hollows: a trace does not step one
  level up any more (it ends in a basin there), and a basin leaves other
  traces above its floor at their own bed, so no stream runs uphill
  (`TerrainStreams._next`, `_basin`).
- New headless test `game/tests/test_terrain_v6.gd` (seeds 1-3):
  determinism, edit limit, open spawn, streams downhill with plunge pools and
  end basins, no dry cell level with a neighbouring bed. `tools/check.py`
  rebuilt lean: Godot import, the file audits and that test (the old suites
  were deleted 2026-09-29).

### Stone moss (`9bb5c66b`)

- User approved the result ("Passt so"); brief: texture and organic height,
  no pimply grain.
- The ground-cover session's world moss field is taken unchanged
  (`terrain_moss.gdshaderinc`, `TerrainMoss`, `TerrainTexel`; contract in
  [alpha-a45.md](alpha-a45.md), "Stone ground cover"), so the terrain's moss
  and the cover's moss cushions follow one field.
- The rock tile (`tools/tile_pack/bare_art.py` `rock()`) is moss-free; its
  cracks have their own tone `5f5d69`, the joint for the moss and the cover's
  gravel. The stone overlay lost its repeating moss blobs.
- `terrain_stone_moss.gdshaderinc` paints the moss on tops and cliff rims
  alike (the same texels, `terrain_texel_ground` helper): a warped height
  field cut into three calm steps with a lit upper-left rim and a shade
  below, five tones (`2f4522`, `4d6b2c`, `6b8a3a`, `8aa84a`, `a6c35e`); the
  tile's cracks show in the deepest tone (the moss creeps a little further
  along them) and darker rock under the moss darkens it one step.
- The moss shader's cost on stone tops and rims belongs to the final
  performance test before the alpha release ([performance.md](performance.md)).

### Merge of `main` (`5ac3ebde`)

`main` was merged into the branch (conflicts in `ground_cover.gd`,
`generated_world.gd` and `structure_layer.gd` resolved): the ground-cover
session's biomes and its `TerrainTexel` / `TerrainMoss` came in. `main`'s
`GroundCover.cover_of` (stream cells stay free, `STREAM_KEY`) is the one in
use, which settles the earlier merge note.

### Water review and rework (`de0b88f9`, `12c50c40`)

User review (2026-09-30): angular overlap and a foam line at stream mouths,
gravel in sand, sand in the stone biome, falls narrower than their stream,
overgrown puddles, grass on bare earth, and the lake shader liked less than
the streams'. Reworked:

- **All water at lake level is the lake's.** `Field.holds_lake`: lake cells
  and stream beds at or below lake level become lake cells and keep their own
  biome. The lake fills such channels up to their banks' feet
  (`TerrainContourWater._channel`); the stream, one step higher, falls into it
  as a cascade. Stream and lake water never meet flush: no angular overlap,
  no dry strip, no foam line across a mouth. A stream's last cell in a lake
  counts as its mouth. Streams at lake level keep their old wading speed (no
  slowdown).
- **Beds under the water per biome and climate** (`TerrainBare.STREAM_BEDS`,
  `LAKE_BEDS`): under streams sand in desert and beach, mud in swamp, scree
  elsewhere; under lakes sand, but scree in stone and snow and mud in swamp.
  The borders between bed materials are organic (noise-bent), not cell edges.
- **Falls as wide as the water pouring over the edge**
  (`TerrainContourStream.pours`, shared with the flat rock beside falls);
  where no water lies below, the sheet lands on the ground.
- **Lakes in the streams' style**: shared glints
  (`terrain_water_glint.gdshaderinc`) and the night shimmer; the lake and ice
  deep tones are smoothed (no 2 m diamonds; `terrain_shore.gdshaderinc`); the
  shore field moved to `TerrainShore`.
- **Ground cover keeps off** the tops' bare ground (patches and the eroded
  edge band) and off the ground a tuft would hide in front of a pond or
  puddle, also across chunk seams (`GroundCoverClear`, new
  `cover/ground_cover_clear.gd`). `12c50c40`: the binding tussock rule (a
  prop's stand and rim always grow, also next to water) is kept for the
  pool-front clearing; only tufts inside a pool drop unconditionally.

### Verification and measurements (2026-09-30)

- `test_terrain_v6`: 41/41 checks green (the rework added: mouths kept,
  streams reach lakes).
- World start ~4.1 s (deadline 10 s).
- Mesher near mouths and falls: 113-223 ms per chunk (debug build, the usual
  range).
- Ground-cover cost of the clearing, measured against the state before the
  rework: about +1-2 ms per 8 m quadrant; mean per quadrant grass 2.7 -> 4.5
  ms, mountain 2.9 -> 3.9 ms, mouth 4.6 -> 5.2 ms.
- Captures: mouths in desert, forest and swamp, a stone channel at lake level,
  the waterfall, puddles and grass. The user approved ("Sieht gut aus").

### Decisions for later phases (user interviews 2026-09-30)

None is built; all three come after the A4.7 merge. Details: alpha-plan §3.2
(rows "Water behaviour when editing", "Depth variation A4.8", "Magic and ash
biomes") and §11.

Water behaviour when editing and depth variation form one phase, **A4.8
Depth and water** (user 2026-09-30: "beides in die gleiche Phase, sauber
strukturiert"): part 1 the water model, part 2 the depth forms on it, part
3 visibility, part 4 a check at the end (user 2026-09-30): every mob against
every ground cover (snow and sand layers, grass, reeds, gravel) renders
correctly and acts on it like the player (slimes and foxes were drawn wrong
in deep snow and left no trace, probably in every cover), and no generator
ramps or old stacked rock forms remain (gone on this branch since
`d6b4b362`; `main` still has them until this merge). A4.8 starts in a fresh
session (user 2026-09-30).

- **Water behaviour when editing** (A4.8 part 1): digging diverts streams (the
  old bed below dries); dug pits fill from a stream or fall up to the rim,
  then the water flows on; channels dug from a lake carry water downhill as a
  stream; no damming (filling a stream bed makes the water take the next way
  around, no pond). Model: a deterministic settled state per edit
  (server-authoritative) plus a short 1-2 s visual fill animation; sources
  unlimited, lakes stay full; reach like generator streams (to a lake, a
  hollow with a basin, or ~128 m); always recomputed from the current terrain
  (reversible). Replaces the first build's rule "edited stream cells hide
  their water".
- **Depth variation** (A4.8 part 2, spike + captures first): gorges and passages
  (mountains, desert canyons, sunken lanes in forest and grass, half-flooded
  channels in the swamp), craters and sinkholes (stone, desert, forest;
  volcano craters reserved for the ash biome), mountain lakes on higher
  terraces (mixed: with and without an outflow), real stepped lake beds
  visible through the water. Depth up to 16 m: ground below lake level fills
  with water and the lower dig limit goes from -8 m to -16 m; deeper gorges
  get wider (~0.7 m per metre) plus a camera cutaway of the near wall; medium
  frequency (~one form per 150-250 m); landscape only for now.
- **Magic biome and ash/volcano biome**: one package, mockups first (the
  volcano after the merge was decided earlier the same day).

## Research (2026-09-29, Sonnet, sources in the session log)

- Cliff looks: the "stacked" cause is the wall UV (2 m vertical period,
  axis switch at 45 degrees). Options were a procedural wall shader, real
  relief geometry (chosen), or shader plus Blender edge strips; screen-space
  depth outlines work on the Compatibility renderer (depth only).
- Waterfalls: one vertical sheet per drop edge of a stream, stepped
  scrolling noise (~4 phases at ~11 fps like the user's GIF) or palette
  cycling, foam bands from UV masks (no depth texture needed), mist as
  GPUParticles3D.
- Streams: context-free noise channels have no direction; the recommended
  pattern is bounded traces per region (sources on high ground descend a
  low-pass height for at most L and end in a lake or pond, polylines cached
  per region, every chunk re-traces the sources in reach), water level per
  stretch = the stepped low-pass height, a waterfall where it drops.
  One-cell features are erased by the despeckle: streams need >= 2 cells or
  a sub-cell analytic layer like the flood water.
- Ways up: our ramp zones are "terrace relaxation" (cheapest, local); a
  per-region flood-fill check over seeds can validate reachability.
- Bare ground and trails: edge/foot distance masks (the mesher already
  emits them), noise patches per biome, trails from a deterministic POI
  graph (Gabriel/RNG edges) as distance masks; props read the same mask.
- Landmarks: region grid + hash (jittered), multi-chunk forms as analytic
  height terms so every chunk agrees.
- Mesher: likely hotspots are per-triangle allocations (~10 Arrays in
  `_bands`, `_emit_full` appends), per-sample Dictionaries with 25 taps per
  level, walls allocating per polygon, `cell()` allocating per call; debug
  and editor builds add global atomics per allocation (thread contention).
  Expected 3-6x from a packed-array restructure; a GDExtension core only if
  still > ~80 ms per chunk or < 4x scaling at 8 workers (measure a release
  export first).
- Rock walls, second round (rendering and forms): t3ssel8r-style 3D pixel
  art = low-poly faceted geometry, few-step light, convex highlights and
  dark silhouette outlines (depth-only outline pass possible later in the
  post-processing phase; the Compatibility renderer has no normal buffer);
  bake per-face data in the mesher and use one banded shader. Pixel-art
  rock rules: tops lightest on every side, 4-5 tones plus a crevice tone,
  chunky clusters, uneven sizes (70/30), do not emphasise every joint.
  Forms: world-anchored prism columns with lit tops at varying heights,
  strata tiers for tall walls, primary/secondary/tertiary forms (4-8 m
  masses, 0.7-1.4 m columns, 0.1-0.3 m chamfers); foot rubble and rim tufts
  as scattered modules are an option for later.

## Phase-end performance check (2026-09-30, quiet machine, after merging main)

Editor build, M4, seed 1 unless noted:
- World start: seeds 2 / 3 / 1: 3.8 / 3.4 / 3.1 s (deadline 10 s; earlier
  3.7-4.8 s).
- Mesher (`bench_terrain_mesher.gd -- 1,2`, headless, per chunk):
  - seed 1: tall 261 ms (worst 449), lowland 212 ms (worst 412);
  - seed 2: tall 478 ms (worst 836), lowland 350 ms (worst 622; the taller
    massifs since `d6b4b362`);
  - per-cell pit rebuild 13-16 ms (worst 49).
  Worker-thread time.
- Ground cover per 8 m quadrant, main thread: 2.4-5.4 ms mean, worst 12.5 ms
  (vs 2.7-4.6 ms before the bare-ground and pool rules).
- Frame time (1280x800 window, vsync off, window on top, zoom 21): 18-21 ms
  at every spot (forest, grass, stone, mountain fall, mouth, swamp).
  **The 60 fps floor is missed.**
  - Isolation (interleaved, median of three, grass): sun shadows with 4
    splits 21.3 ms; with 2 splits 18.9 ms (no visible difference); without
    shadows 13.4 ms; all meshes hidden ~2.5 ms.
  - The directional shadow max distance (80 or 50 m) made no difference.
  - The 3D view renders at 3366x2104 pixels (~7 M per frame) for a 1280x800
    window. (Corrected 2026-09-30: that reading came from an enlarged window;
    a 1280x800 window renders 1280x800 pixels, see
    [performance.md](performance.md).)
  - Single, non-interleaved readings varied up to 2x (GPU clock states):
    compare only interleaved runs.
- User decision 2026-09-30: merge A4.7 now; a fresh, focused **performance
  session** before the A4.8 build. Its levers:
  - the internal 3D render resolution (to the pixel look);
  - shadows (2 splits, fewer casters);
  - the terrain top shader cost;
  - the ground cover (feed it the mesher's real-edge values).
  Target: stable 60 fps, before/after shots for every change.
- Superseded the same day (user 2026-09-30): the performance session is
  shelved after its first measurements; no performance checks during
  development (frame rate, edit latency, world start); the final performance
  test runs before the alpha release. Findings, method and levers:
  [performance.md](performance.md). A4.8 follows directly.

## Open (state 2026-09-30; ask when reached, do not decide)

Order decided by the user 2026-09-29 (alpha-plan §3.2).

Done (see the sections above): digging, mesher split and speed-up, natural
rock ground and bare ground, streams and waterfalls (`76ad027d`), mountains,
ways up, ledges and landmarks (`d6b4b362`), connected water (`eeb117e9`), the
CONTRACT/VERSION question, the new terrain test and the lean `tools/check.py`
(`98b7122d`), stone moss (`9bb5c66b`), the merge of `main` with the cover's
`GroundCover.cover_of` stream exclusion (`5ac3ebde`), the water review and
rework (`de0b88f9`, `12c50c40`), docs and project state (2026-09-30).

The A4.7 phase end is complete: the performance check ran (see above) and
the branch was merged into `main` on 2026-09-30 (`c68c8cdc`). World start
(3.1-3.8 s) and the mesher were measured there; the frame-time items (the
bare atlas and stone moss shader cost, the ground-cover clearing) moved to
the final test before the alpha release ([performance.md](performance.md),
user 2026-09-30).

Planned after the merge (user interviews 2026-09-30; see "Decisions for
later phases" above and alpha-plan §3.2 / §11): phase A4.8 Depth and water
(water behaviour when editing and depth variation together, spike +
captures first); the magic and ash biomes as one package (mockups first).

Still open, not decided (carried over):

- Warm up the terrain/dig materials at world start (first dig ~200 ms, first
  use of new materials: texture loads, shader compile).
- Ruins as Blender props (mockups first); rift sites and giant trees stay
  later.
- Optional later: foot rubble and rim tufts as scattered modules; a
  depth-only outline pass in the post-processing phase.
- Starter reachability for A7 (from the spawn check).
- Connected water: basins in desert and snow, no slow-down in stream water
  (streams at lake level keep their old wading since 2026-09-30), no plunge
  pool for stacked falls that exceed 1 m only together.
