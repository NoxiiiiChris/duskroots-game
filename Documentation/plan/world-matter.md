# World matter: loose mass and water dynamics (concept, package W5)

State of 2026-10-23. Concept and mockups only, no game code. Branch
`claude/world-matter-w5` from `main` at `5a6ca448a`. The build (W6) starts
only after the build rework (`feature/a48-build-rework`) is in `main`, as a
world package before A5 (parallel to A4.9). Lines cited below are those of
`5a6ca448a` unless marked "build branch" (`feature/a48-build-rework` at
`5ad844644`). Codex read this concept on 2026-10-23 (section 13); its
findings are worked in. Mockups:
[world-matter-mockups/index.html](world-matter-mockups/index.html).

## 1. Goal, decisions, limits

User decisions (2026-10-23, five question rounds, not asked again):

- **Sand and snow become real mass, the cover layer plus sand terrain.** The
  snow/sand/ash layer gets a real thickness: it slides into holes, can be
  pushed away, feet sink. Sand terrain columns (0.25 m steps) also slide when
  undermined. Settled per edit on the authority, the slide shown with pixel
  grains; a new save version, old worlds stay untouched.
- **Liquids keep today's settled model** but react noticeably more
  dynamically and correctly, performance first. Wrong today: water reacts to
  terrain not connected to it (that bug is package W2, not this one), and
  pits fill too uniformly (section 7 here).
- **Placement:** a world package before A5, after the build rework; concept
  and mockups now, code after the build rework is in `main`.

Three warnings of an earlier Codex control read bind this design:

1. An edit-order-independent rest state of loose mass is **not**
   guaranteed. So the settled mass is **stored and replicated as the edit's
   result**, never re-derived from the terrain (unlike the water, section 7).
2. A pure volume flow does not reach the settled target by itself. So the
   water transient is **target-bound**: it only times the way to the
   authoritative settled state and ends with a correction onto it.
3. Settling off the main thread needs a **transaction boundary**: plan and
   snapshot in one frame, worker, revision check, one synchronous commit
   (section 6).

The user's answers to this concept's questions (2026-10-23, section 12)
are worked into the sections below: only the tool pushes mass, today's
thicknesses, the slide continues later without a gameplay limit, grains as
clumps with dust, pits filled by a front with foam and spray in at most
4 s, the gait by real thickness.

Limits: physics, movement and input stay as they are except the gait the
user chose (G2, section 9). No screen filter, no see-through
dithering (user 2026-10-21): grains and layers hide hard in every cutaway.
Nothing here touches the generator's topology.

## 2. What exists today

- **Terrain columns.** 0.5 m columns, heights in 0.25 m steps from -64 to
  192, chunks of 32x32 columns, regions of 8x8 chunks
  (`terrain_edits.gd:22-41`). Natural heights are not stored
  (`TerrainNaturalField.column`, a main-thread cache). An edited column
  stores `Vector3i(height, style, water)` and its built material runs
  `[material, count, ...]` bottom to top (`terrain_edits.gd:43-46, 68-92`).
  Natural material is derived: the biome's material down to 1 m below the
  natural surface (desert and beach: `sand`, snow: `snow`, ash: `basalt`),
  stone below (`MaterialRegistry.natural`, `material_registry.gd:57-60`,
  `TerrainEditAuthority.material_at` `:348`). `sand` and `snow` are
  buildable materials (`material_registry.gd:32, 40`). Nothing slides today.
  A column also becomes "edited" without a height change: tunnel mouths
  are hardened in place (`terrain_hollow_ops.gd:125-139`), a dissolved
  prop's ground is written bare (`terrain_edit_authority.gd:523-538`).
- **Cover layer.** Its depth is procedural and never stored:
  base + hill x fBm^1.6 on a 0.25 m grid, tapered at its edge
  (`cover/ground_cover_layer.gd:16-28, 73-121`). Ranges per style
  (`cover/ground_cover_styles.gd:39, 46, 72`): snow 0.14-0.52 m, desert sand
  0.05-0.17 m, ash 0.04-0.11 m. The layer keeps off edited columns, liquids,
  pools and 1 m round lava (`ground_cover.gd:305-327`); W1 fixes its
  floating over dug columns. Prints are a client-side trail texture that
  drifts shut in 30 s (`ground_cover_trail.gd:14-15`,
  `ground_cover_field.gd:380-422`); sinking is visual only (a quarter of the
  capsule, `ground_cover_field.gd:183, 232`). The only reader of `depth_at`
  is the tuft rooting (`ground_cover_build.gd:144, 203`). The gait reads the
  biome, not a depth (`world_gait.gd:28-60`). The cover is not part of the
  chunk cache.
- **Several surfaces per column.** Hollow spans `[floor, ceiling, ...]`
  (`terrain_hollows.gd:42-64`, roof at least 2 steps); plates
  `{Vector3i(x, bottom, z): Vector4i(material, thickness, group, flags)}`
  (`structure_layer.gd:202-209`). On the build branch one query joins them:
  `BuildSpace.runs(column)` gives the solid runs `[bottom, top)` of ground
  (hollows cut out) and plates, touching runs joined; `solid` adds the
  solid pieces; `surface(column, level)` tells a run's top, its ceiling and
  whether that top is the ground itself or a plate (`build_space.gd:3-14,
  105-129, 150-169, 198-201, 236-242`, build branch).
- **The edit transaction.** `TerrainEditAuthority._submit` admits an intent
  through `IntentGate.check`, which remembers its id
  (`intent_gate.gd:17-31`), then plans and `_apply` runs synchronously on
  the main thread: hollow settling, the matter summary, `cost_check`
  (charges atomically and may trim `planned`), the column writes at
  revision `next`, then `flow(changed)` solves the water
  (`terrain_edit_authority.gd:186-223, 474-500`). The rift tool wraps a
  whole stroke, several submits of terrain, plate cuts and plate builds, in
  one `WorldUndo.begin/end` (`rift_tool.gd:446-451`); `begin` notes matter
  and energy, `end` keeps columns, hollows, plates and pieces
  (`world_undo.gd:62-109`). Callers read the result at once
  (`generated_world.gd:433-440`).
- **Water.** `TerrainWater` is a deterministic settled state computed from
  the terrain, never stored, the same in any edit order
  (`terrain_water.gd:1-48`). `WaterFill` is presentation only: fresh water
  runs in along its course's distance (at least 24 columns/s, all within
  1 s) and each pool rises as **one** surface from its pit's bottom in
  0.6 s (`water_fill.gd:1-37, 47-110`); a column holds one animated level,
  a tunnel place only where the open top did not change (`:66-71`), and the
  shader addresses x/z alone (`terrain_water_fill.gdshaderinc:24-31`). A
  mesh swap stops the fill and `attach` carries `{plan, time}` over; a
  drain keeps a copy of the old mesh's liquid surfaces
  (`water_fill.gd:153-208, 243-249`).
- **Saving.** Region files are strict, hashed and fail closed
  (`terrain_edits.gd:303-356`, version check `:315`). `RegionCommit` saves
  the edit, structure and hollow stores of **one folder** as one commit
  (temp files, a hashed manifest, moves; suffixes `.dked .dkst .dkhl`,
  `region_commit.gd:1-40`); `recover` runs before a load, not before a new
  save (`:28-39, 94-99`). World spaces are saved one after another
  (`world_spaces.gd:253-268`), the session file apart
  (`duskroot_session.gd:268-275`). The world catalogue only deletes files
  with known suffixes (`world_catalogue.gd:21, 170`). The world format is
  the descriptor's `GENERATOR_VERSION` (6 = cave waters); every earlier
  count-up listed older worlds as unsupported and left them untouched
  (`world_descriptor.gd:10-22, 123`).
- **Rebuild path (build branch).** `TerrainRebuilds`' swap closure runs
  `TerrainPresenter.swap` (with the water fill and drain plans), the shadow
  refresh, `world.cover.queue(body, coord)` and then
  `structure_view.cutaway.ground_swapped(chunk)` (`terrain_rebuilds.gd:107-118`,
  build branch).
- **Chunk cache.** The mesher's inputs travel in the ring or the windows
  (`ChunkRuntimeCoordinator.windows`, `chunk_runtime_coordinator.gd:105-116`);
  an entry stores and compares only the edit and water windows
  (`chunk_cache.gd:155-162, 192-204`); anything else goes into `identity()`
  (`performance.md` §8 rule 11); chunk work runs through WorldJobs at 3 ms
  a frame (rule 7).
- **Pixel particles.** `PixelParticles.emit(preset, at, colours, scale,
  direction, strength)`, one shared pool of 1536 particles that drops what
  does not fit (`pixel_particles.gd:17, 100-106`).

## 3. Terms and units

- **Terrain height:** a column's ground height in steps (`TerrainEdits` or
  natural). Only terrain edits and sand slides change it.
- **Support:** a surface in a column that loose mass can lie on: the top of
  a solid run of `BuildSpace.runs` with air above it. It is a **ground
  support** when `BuildSpace.surface` reports it as the ground itself (the
  terrain's exposed top or a hollow's floor) and a **plate support**
  otherwise. A plate joined directly onto the ground hides the terrain top:
  that column then has no exposed terrain top. A column holds 0 to n
  supports.
- **Head room:** from a support's top up to the bottom of the next run
  above (`ceiling`), or `NO_CEILING`.
- **Cover mass:** the loose snow, sand or ash on a support (the layer).
- **Sand terrain:** terrain steps whose material is `sand`: natural sand
  (desert, beach, down to 1 m) or built sand runs.
- **Mass unit:** 1/32 of a step = 1/128 m (7.8 mm). Integers only, so
  conservation is exact and the settle is deterministic.

| Constant (proposed name) | Value | Why |
|---|---|---|
| `TerrainMass.UNITS_PER_STEP` | 32 | 1 unit = 7.8 mm, below a texel |
| `TerrainMass.MAX_UNITS` | 512 (4 m) | no support holds more |
| `TerrainMass.CLEARANCE_STEPS` | 8 (2 m) | mass never fills the last 2 m under a ceiling (tunnels stay walkable) |
| `TerrainMass.MAX_RUNS` | 4 | stacked materials per support |
| `TerrainMass.MATERIALS` | `snow`, `sand`, `ash` | ids 1-3, own enum (ash is no matter material) |

**Capacity** of a support: under the open sky (`ceiling == NO_CEILING`,
the sentinel `MAX_HEIGHT + 1` of `BuildSpace`, never a real ceiling)
`MAX_UNITS - its mass`; under a real ceiling `min(MAX_UNITS, (ceiling - top
- CLEARANCE_STEPS) x 32) - its mass`; never below 0. A support whose top run
differs from the arriving material and already holds `MAX_RUNS` runs takes
nothing.

## 4. Addressing and states

**Key.** A mass record belongs to a support, not to a bare column:
`(column, level)` with `level` the support's top step (s16). Runs of one
column never overlap, so the key is unique. The stored key is always the
support's current top.

**When supports change**, the commit applies these rules in this order, so
no record is ever orphaned or doubled:

1. **Moved top** (a dig lowers the ground, a sand step leaves or arrives):
   the record is re-keyed to the new top of the same run.
2. **Covered** (a plate, block, piece or raised ground lands on a support,
   a plate joined onto the ground hides the terrain top): the covered
   support's mass is lifted and pushed (5.1); its key is deleted.
3. **Removed** (a plate taken away, a hollow filled, a roof broken open by
   an open cut): the mass drops straight down onto the next support below
   in the same column; if that has no capacity, it is pushed from there
   (5.1). The old key is deleted.
4. **New** (a plate top, a dug hollow's floor): EMPTY, no record.
5. **Two records on one key** (a dropped mass lands on a support that has
   one): they merge, the existing runs below, the arriving runs on top,
   within capacity; what does not fit is pushed (5.1).

**States.**

| State | Stored as | Meaning |
|---|---|---|
| NATURAL | no record | only for the ground support of a column whose terrain height is its natural height and that no transaction has written: the natural mass `N(column)` |
| EMPTY | no record | every other support without mass (hollow floors, plates); `N = 0` counts as EMPTY |
| MASS | runs `[material, units, ...]` bottom to top | the real mass |
| DEPLETED | a record with no runs | a support that is bare by an action (dug, pushed clear, slid away); never confused with NATURAL |
| SUBMERGED | derived per support, not stored | a support under a liquid: its mass is kept, not drawn and inert; a dry plate above a flooded tunnel is not submerged |

**Materialised before any write.** Every transaction that writes a column
in any store, also without a height change (tunnel mouths hardened in
place, a dissolved prop's bare ground, a material swap), first writes that
column's ground support record explicitly (`N` as MASS, or DEPLETED). So
NATURAL only ever means "never written" and stays a pure function of seed
and column. A record equal to EMPTY on a support with `N = 0` is not
written (files stay sparse).

**Natural mass.** `N(column)` is today's layer formula sampled at the
column centre and rounded to units (snow 18-67 units, sand 6-22, ash 5-14
with today's values, which the user kept, G4), 0 where the generator
alone says there is no layer: non-layer biomes, bare patches
(`TerrainBare.bare_at`), the generator's lakes and streams, near natural
lava. Edit water does not change `N`; it makes supports SUBMERGED. `N` is
computed on workers from the seed alone; its formula version joins the
generator's `identity()`.

## 5. Rules

### 5.1 The tool pushes

Every footprint a transaction changes pushes its cover mass out:

- a **dig** (lower, cut, dissolve, Graben's open cut, a world impact's
  dent) lifts the mass of every lowered ground support,
- a **build** (raise, plate, block, solid piece) lifts the mass of every
  support it covers,

and lays it on the **rim**: a breadth-first walk from the lifted support
over neighbouring supports outside the footprint, ring by ring; each ring's
supports with capacity take the mass split evenly (remainder by the key
order), up to their capacity; what is left goes to the next ring. The walk
stays inside the work unit's window (5.4). Mass that finds no capacity there stays on
the lifted support's new top when it has capacity; otherwise the
transaction is refused `"no_room"` and nothing is applied (mass is never
destroyed). The footprint's supports become DEPLETED, then the slide runs:
a rim piled over its angle of repose slides back into a pit, so a pit in
deep snow gets a lip and some snow back in. A house set on snow leaves the
snow piled round its foundation. Walking pushes nothing (G1: only the tool
moves mass).

### 5.2 The cover slides (angle of repose)

**Partners.** For a support A (column c, top a, mass m_A, surface
`s_A = a*32 + m_A`), each of the four neighbour columns c' in the fixed
order +x, -x, +z, -z offers at most one partner: the highest support B of
c' below `s_A` such that c' is air from `max(a, b)` up to `s_A` (the mass
passes through air). B is a partner when

    e = s_A - s_B - DROP[top material of A] > 0   and   capacity(B) > 0

`DROP` is the height the material may stand over its neighbour across one
0.5 m column, `0.5 m x tan(repose)`; `KEEP` is what cohesion holds on an
edge (when any partner lies lower than A's support).

| Material | Repose | `DROP` (units / m) | `KEEP` (units / m) |
|---|---|---|---|
| snow | 40 deg | 53 / 0.41 | 12 / 0.09 |
| sand | 33 deg | 41 / 0.32 | 2 / 0.02 |
| ash | 35 deg | 44 / 0.34 | 4 / 0.03 |

**One move** processes one giver A, all from the state at the move's start:
the movable mass is the units of A's **top run** (minus `KEEP` on an edge);
with k partners in the fixed order, partner j gets
`u_j = min(max(1, floor(e_j / (k + 1))), movable left, capacity(B_j))`.
The units leave A's top run (a run at 0 goes; no runs left = DEPLETED) and
land on top of each B_j (merged into its top run when the material is the
same, a new run otherwise). Only the top run's material moves in one move;
the next move of A sees its next run with that material's `DROP`/`KEEP`.

**Order.** Always the highest qualifying giver next (largest `s`, ties by
the key `(column.y, column.x, level)`), re-evaluated after every move for
the giver, its partners and their neighbours. This makes the result a
function of the snapshot alone, independent of any container's iteration
order.

**It ends.** A pair may end reversed after a move; that is allowed. Every
move still lowers `PHI = sum of s^2` strictly: with `d_j = s_A - s_Bj =
DROP + e_j`, each `u_j <= e_j / (k + 1)` or `u_j = 1 <= e_j`, Cauchy-Schwarz
gives `U^2 + sum u_j^2 <= (k + 1) sum u_j^2 < 2 sum u_j d_j` (with
`DROP >= 2`), which is exactly `PHI_after < PHI_before`. `PHI` is a
non-negative integer, so the settle ends; `MAX_TRANSFERS` (8192 per phase)
stays as a guard (5.4). W6's tests assert the decrease per move.

**Only what changed moves.** A pair is tested only when at least one of its
two supports changed in this transaction (the footprint, the rim that took
pushed mass, every support a move touched, a continuation's frontier
entries). A natural cornice anywhere
else never starts sliding; one beside a dug pit does, because its partner
changed: that is the undermining the user asked for.

Each transfer carries a **depth**: one more than the depth of the move that
last changed its giver; the presentation times the grains by it (9).

### 5.3 Sand terrain slides in 0.25 m steps

Same scheme on terrain height in whole steps, run **before** the cover (the
cover then settles on the final terrain), only between columns whose
terrain top is exposed (a ground support): a plate top never counts as
terrain height and never gives or takes a step. A pair is unstable when
`h_A - h_B > SAND_DROP` (1 step: 0.32 m of repose fits one 0.25 m step), A's
top step is sand, and the pair passes the rule of "only what changed"
(5.2). The highest unstable A (ties by key) gives one step to its steepest
lower neighbour (ties by the direction order); each such move lowers
`sum of h^2` by at least 2, so this phase ends too. The step leaves A's top
(a natural column becomes an edited soft column one step lower; a built run
loses one) and lands on B as a built `sand` step (`_stack`), so the matter
memory stays exact: dissolving it later yields the sand that slid there,
nothing more. The cover on A rides down with its support (4, rule 1), the
cover on B rides up. A slide yields and costs nothing.

A step does **not** move (the pair counts as stable) when A is locked
(foreign plot, ground under a structure, `locked`), carries a prop, would
thin a hollow's roof below `TerrainHollows.ROOF`, or when B is locked,
carries a prop, would rise into its ceiling (`ceiling`, which also covers
a plate joined onto B's ground) or bury an occupant. Sand may slide into
water; the water follows through the commit's `flow`.

### 5.4 Reach: the slide continues later (user 2026-10-23, G3)

A slide has no gameplay limit: it runs on in later world transactions
until every pair it changed stands. The user chose this over a slide that
ends at a fixed reach, knowing that it leaves unsettled state in the world
for a while, runs transactions nobody started, and that an undo step a
follow-up slide crossed is refused.

- **Work unit.** One transaction settles at most `SLIDE_STEP_REACH`
  columns (Chebyshev distance, 8 = 4 m) round its footprint; pushes stay
  inside it too. Supports beyond it are frozen for this transaction. A
  pair across the window's edge that is still over its repose does not
  end the slide: its inner support joins its chunk's **frontier**, stored
  with the mass (8) together with a **hop count**. The same happens to the
  active supports left when `MAX_TRANSFERS` stops a settle.
- **Continuation.** When a world space's queue holds no player group, the
  authority queues a **continuation**: a group of the actor `world` for
  the frontier entries of one chunk (oldest first). It is planned,
  snapshotted, settled and committed like any group (6.1), with those
  entries counted as changed for the pair test and a window of their
  bounding box grown by `SLIDE_STEP_REACH + 1`. Its own edge pairs become
  the next frontier (hop + 1). A continuation starts at the earliest
  `SLIDE_CONTINUE_SECONDS` (0.4 s) after the previous commit of its space,
  so the slide travels visibly, step by step, with its grains.
- **End.** An entry whose pairs all stand drops out; the slide is over
  when its frontier is empty. Every move lowers `PHI` (5.2) and every
  continuation conserves (5.5), so a slide ends on its own on any finite
  slope and loses nothing.
- **Long slides slow down, never stop early.** A long slope can rightly
  slide much further than 64 m (Codex: a valid 192-column sand slope
  reacts over 95 m). From `SLOW_SLIDE_HOPS` (16 steps) on, an entry's
  continuations are spaced by `SLOW_SLIDE_SECONDS` (4 s) instead, so a long
  slide costs little per minute; no unstable pair is ever accepted as
  stable because of its length.
- **Guard** (fail-safe for a fault, never for length): a continuation whose
  settle fails its sums (5.5) or does not lower `PHI` with a move fails
  closed like any transaction; its entries stay in the frontier, flagged
  as paused, are logged once and are not tried again until a stroke of a
  player touches them or the world is loaded again. Nothing is dropped,
  nothing is accepted. W6 tests both: a long slope slides to its end over
  many steps, and a forced fault pauses without a loss.
- **Not resident.** Entries in chunks that are not resident wait in the
  store and go on when the chunk is resident again (the snapshot needs its
  natural data). They are saved, so a slide survives quitting.
- **Player strokes over a frontier** take its entries in their window as
  changed and clear them; their own edge adds new ones.
- **Continuations are world transactions:** they cost and yield nothing,
  enter no undo stack and are replicated as ordinary commit records
  (6.5). Undo never adds frontier entries; an entry left behind by an
  undone step only tests its pairs again and drops out.

### 5.5 Conservation and room

Within one transaction the units per material and the sand steps over the
snapshot's window are the same before and after, except what the stroke's
own matter accounting adds or takes (dug and built steps). Room is checked
on every transfer (capacity, `MAX_RUNS`); lack of room is a regular case
(a boundary, or `"no_room"` in 5.1), never a loss. The settle compares the
sums before it returns; a difference is a bug and fails the transaction
closed (nothing applied).

### 5.6 Special cases

- **Liquids.** A SUBMERGED support (its own column and level under water
  or lava) is a boundary for the cover: it gives and takes no cover mass;
  its mass stays and shows again when the liquid leaves. Cover mass is
  never ground for the water model, so `TerrainWater` stays a function of
  terrain and structures alone and keeps its order independence. Sand
  **terrain** is terrain and may slide into a pool.
- **Lava.** The cover keeps 1 m off lava as today: those supports are a
  boundary.
- **Props** stand in the cover; their columns take part in cover slides
  and are fixed for sand steps (5.3).
- **Occupants.** Cover mass may slide round a body's feet (they sink as
  today); sand steps never rise into a body (checked again at the commit,
  6.1).
- **Hollows and caves.** Hollow floors are supports like any other: snow
  can slide into a tunnel's mouth, up to the clearance. Each cave space
  has its own stores and transaction queue; caves have no natural cover.
- **Undo never slides.** Undo and redo put every support of the step back
  exactly (6.4); a pair at the step's edge that a later neighbour made
  steeper is accepted as it stands, and undo adds no frontier entries.

## 6. The transaction

### 6.1 Phases

1. **Admission (once, at submit).** Schema, `IntentGate.check` (duplicate,
   rate) and a known actor, as today. A stroke's intents (terrain, plate
   cuts, plate builds) come as **one group** with a stroke id. Admitted
   groups enter the world space's FIFO queue; `submit` returns
   `{ok: true, pending: true, ticket}` or a rejection. Nothing has changed.
2. **Plan and snapshot (main thread, at the head of the queue, one
   frame).** Everything that reads the world is done here, so nothing can
   commit between plan and snapshot: range from the actor's current
   position, staleness (6.2), bounds, locks, props, occupancy, ceiling,
   the hollow consequences, the cost **quote** (it may trim `planned`, as
   `cost_check` does today; after this, `planned` is final). A group's
   intents are planned in order, each seeing the earlier ones through
   `BuildSpace`'s overrides; a refused intent drops out of the group, the
   rest go on (as a stroke's submits do today). Then the snapshot: the
   window W = the footprint's bounding box grown by `SLIDE_STEP_REACH + 1`,
   clipped to resident chunks, copied into fresh containers (never the live
   stores): heights and built runs (`TerrainEdits.window`), natural heights,
   natural material depth and `N`, `BuildSpace` runs, surfaces and head
   room with the group's planned change as overrides, mass records, liquid
   and lava per support, prop, lock and ceiling flags; plus the
   **revisions** it depends on (below) and the world space's **epoch**.
3. **Settle (worker, `WorkerThreadPool`).** A pure function of the
   snapshot: materialise (4), push (5.1), sand steps (5.3), cover (5.2),
   the work unit's edge and its frontier (5.4), the sums (5.5). It returns
   per column the new height and
   runs, per support the new record or a delete, and the slide events. It
   reads nothing else (no static state, node, loader, file or setting; the
   rule `performance.md` §8 rule 13 sets for `CavePlan`).
4. **Commit (main thread, one synchronous call).**
   (a) **Still valid?** The epoch is the same; every chunk revision of W in
   the terrain, hollow and mass stores is the same; the **global**
   `StructureLayer.revision` is the same (pieces reach beyond their anchor
   chunk and plots depend on distant cores, so any structure change
   replans); every newly filled volume (raised ground, landed sand steps)
   is still free of occupants (bodies move without revisions). Prop
   changes are covered by the edit store's chunk revisions; residency is
   not a dependency (the stores are world data, natural data never
   changes). Not valid: the result is dropped and the group is **planned
   again** from step 2 (admission is not repeated, the gate already knows
   its ids), at most `MAX_REPLANS` (2) times, then rejected `"busy"`.
   (b) `WorldUndo.begin` (matter, energy, journals of every store,
   chests included) **before** anything is charged.
   (c) `charge` exactly the quote, without trimming. Refused (the actor's
   stock changed meanwhile): `WorldUndo.abort` closes the journals without
   a step, nothing is applied, rejected `"material"` / `"energy"`.
   (d) Terrain columns and runs, hollows, plates and pieces, mass records
   and deletes, all at one revision `next`; then
   `liquids.update(changed + slid columns)` as today; then `WorldUndo.end`.
   (e) `committed(ticket, result)`: only now is the stroke shown, heard,
   counted and sent to peers.

So terrain, mass, water and undo always change together in one main-thread
call; a save runs between commits and only ever sees committed groups. A
group still queued at quit is dropped; its actor was never told success.

### 6.2 Order and staleness

One group is in flight per world space at a time; the queue holds at most
`MAX_QUEUED` (16) groups per actor, more are rejected `"rate"`. A stroke is
stale when **another** actor or the world changed one of its chunks after
its `base_revision`, not when the same actor's own earlier group did: each
chunk keeps the actors of its last `ACTOR_RING` (16) commits. The exemption
holds only when that ring covers the whole interval after `base_revision`;
otherwise the stroke is stale (fail closed). Loading the last save
(`reload_edits` puts earlier revisions back), a space switch and a world
load raise the space's **epoch**: queued groups and running settles of an
older epoch are dropped (rejected `"reloaded"`). World impacts, structure
placements and undo/redo intents join the same queue; a slide's
continuations (5.4) only run while no other group waits, so a player's
stroke never waits behind a running slide for more than one group.

### 6.3 No success before the commit

The rift tool, the build wheel, world impacts and undo treat `pending` as
"not yet": no yield popup, no sound, no matter change, no grains, no
re-mesh. The tool keeps the stroke's preview until `committed` or
`rejected` arrives (normally the next frame or two). Every reader of a
submit's result moves to `committed`: today `GeneratedWorld._edit` reads it
at once (`generated_world.gd:433-440`), as do the stroke's own readers. W6
package 0 inventories every caller of `TerrainEditAuthority.submit`,
`submit_as_world`, `StructureAuthority.submit` and the undo intents.

### 6.4 Undo

`TerrainMass` gets a journal like `TerrainEdits.journal`: the first change
of every support key in a step records its previous record (NATURAL and
EMPTY recorded as "no record"). One group commit is one undo step; it keeps
`mass: {key: [before, after]}` with the columns, hollows, plates and
pieces. Undo and redo are groups too (queued, committed synchronously, no
settle): refused `"changed"` when any support of the step no longer equals
its `after` (today's rule, extended to mass). Since slides reach further
than the footprint and continue in world transactions (5.4), undoing a
step is refused once a newer neighbouring step or a continuation of a slide
changed one of its supports (accepted by the user with G3); undoing newest
first avoids the conflict between the player's own steps, while
protection, occupancy and missing material can still refuse as today
(`world_undo.gd:138-144`).

### 6.5 Stored and replicated as the result

The commit's record is the edit's result: `{revision, epoch, actor,
group, columns: {column: [height, style, water, runs]}, mass: {key: runs |
[] (DEPLETED) | null (deleted: back to NATURAL/EMPTY or the support is
gone)}, frontier: {chunk: [added and removed keys]}, hollows, plates,
pieces, removed_props, slides}`. It is what the
stores hold and what A5 sends to clients; a client applies records in
revision order and never runs the settle. The water stays derived on every
peer from the terrain and structures, as today (its order independence
holds because cover mass is not ground for it, 5.6). `slides` is
presentation data (capped, section 9), neither saved nor needed for the
state.

## 7. The water transient

The settled model (`TerrainWater`) stays as it is: authoritative,
computed in the commit, used by gameplay at once. Only its presentation
changes: today every pool rises as one flat surface in 0.6 s after a front
of at most 1 s, whatever its size and inflow. The new transient times the
way from the **shown** state to the settled target per place. The user
picked look B on the mockups (G6): a film runs in from the inlet, then the
level rises, with a foam edge at the front and spray under the inlet,
within at most 4 s.

**Inputs: a new immutable record built in the commit** from the water
update (`TerrainWater.update`, with `before`, `below_before`, `dry_before`):
the changed **places** (a column's open top, or one of its tunnel places
from `TerrainWaterPlaces`, `terrain_water_places.gd:53-81`) with their
connections, bed, target level (the settled level, or the bed where the
water went) and flow direction; the **sources** of the changed courses
(a diverted trace's entry, a lake gate's mouth, a fall's foot), which
`TerrainWater` exposes read-only for this (its sources are private today);
the **outlets**, old and new. Inflow strength is **new presentation
tuning**, not model data: `STREAM_DISCHARGE` per stream width class, and
for a lake gate `GATE_FLOW` per mouth column driven by the head between the
lake and the water in front of it. The start level of each place is what
is shown now (a running curve's current level, else the old state).

**Flow.** On a worker, a coarse virtual-pipe flow over the changed places
and their neighbours at a fixed step (1/30 s): the flux between connected
places grows with their head difference, sources add their inflow, outlets
take what reaches them. It is **target-bound**: a filling place never rises
above its target (what would spill over runs on along the course), a
draining one never sinks below it. The run stops when every place is within
`WATER_EPS` of its target or at `FILL_SECONDS_MAX` (4 s, G6); what is
still short is closed by the **final correction**: an ease onto the exact
settled level over `CORRECTION_SECONDS` (0.3 s). A pit fed by a small brook
fills from its inlet (a film runs over the floor, then the level rises,
foam at the front), a pit cut from a lake floods fast, and the end state is
always exactly the model's.

**Output and drawing.** Per place `t_wet`, `t_full` and the rise, packed
like today's mask (`_mask`): per chunk one 32x32 RGBA8 texture for the open
tops and one for the tunnel places (delay, rise, duration, flags). A
column with several changed tunnel places animates the one the tunnel
liquid surfaces of that column are drawn for and shows the others settled
at once: today's limit (`water_fill.gd:66-71`), kept on purpose and named
here. W6 checks that the tunnel liquid is its own mesh surface, so its
material can read the second mask; otherwise it needs a vertex attribute.
The liquid shaders (`terrain_water_fill.gdshaderinc`) move each place
along an eased curve between `t_wet` and `t_full`; texture filtering
gives a sloped surface between columns; foam rides the rising places.
Source places emit splash grains through `PixelParticles` while their
inflow runs. Per frame only the clock advances. The front's and the
inlet's surface unrest goes through the reactive water's wave field (W0,
`LiquidWake.wave`, `LiquidRipples`; world.md "Reactive water"): rings from
there, no surface unrest of its own.

**Fill or drain is decided per place from the shown start and the new
target**, not from the model's before and after: water that the model
lowers from 10 to 6 steps but that shows at 2 still fills to 6. A filling
place uses the new mesh, lowered by its curve. A draining place needs the
geometry it is shown on: the controller keeps a copy of the surfaces it is
drawn on (as `WaterFill.drain` does today, `water_fill.gd:183-208`) with
its curve re-based on its current level.

**Interruption.**

- **A following edit** before the transient ends: the transient controller
  (one per world space, owning every running curve, the masks and the kept
  drain copies) evaluates each affected place's current level and hands it
  to the next run as its start; no jump, no restart from the bed. A worker
  run still in flight is dropped (it carries the water's update serial).
- **Until a run's timing arrives** (normally a frame) fresh places hold
  their start level; after `HOLD_SECONDS` (0.25 s) the controller falls
  back to today's `WaterFill.plan` timing, so nothing waits on a worker. A
  run's result that arrives after the fallback started is attached from
  the levels shown at that moment, not from the original start.
- **A chunk's mesh is swapped** (`WaterFill.stop/attach`,
  `water_fill.gd:243-249`): the controller re-binds the same masks, clock
  and drain copies to the new mesh; nothing restarts.
- **A chunk leaves the resident window:** its curves and copies are
  dropped; when it comes back it shows the settled state (a load animates
  nothing, as today). A chunk arriving mid-transient shows the settled
  state too.

The "unconnected" reactions are a model bug, fixed in W2 with regression
tests (in `main` since 2026-10-23, `4f45f1db1`: only a change that reaches
the water diverts it, `TerrainWaterReach`); the transient only shows what
the model decided.

## 8. Saving and world compatibility

- **New store `TerrainMass`** (pure data, headless) with region files
  `m.<rx>.<ry>.dkms`, format version 1: magic `DKMS`, version (u16), rx, ry
  (s32), chunk count (u16); per chunk cx, cy (s32), revision (u32), record
  count (**u32**, no 65,535 cap: plates can stack many supports); per
  record local column index (u16), level (s16), run count (u8, 0 =
  DEPLETED, at most `MAX_RUNS`), per run material (u8, 1-3) and units
  (u16, at most `MAX_UNITS`); after the records the chunk's frontier
  (5.4): entry count (u32), per entry local column index (u16), level
  (s16), hop count (u8, saturating at 255; it only sets the pace) and a
  paused flag (u8, 0 or 1); then the SHA-256 of
  all of it. A chunk with records or frontier entries is written; one
  with neither is not. The file stays
  under `MAX_FILE_BYTES` like the others. Decoding is as strict as
  `TerrainEdits.decode`: every bound checked, duplicates refused, any fault
  fails the whole load. A support's key stays unique per column by
  construction (4).
- **One commit per world space.** `.dkms` joins `RegionCommit.SUFFIXES`; a
  world space saves `[edits, structures, hollows, mass]` in one
  `RegionCommit.save` (`generated_world.gd:489`, `world_spaces.gd:266`), so
  the four region stores of one space are complete or not at all, and a
  group that touched several regions lands in one commit. W5 claims nothing
  beyond one space's folder: spaces are still saved one after another and
  the session file apart, as today.
- **A save never re-stages over a sealed commit.** `RegionCommit.save`
  first runs `recover` (or refuses while a manifest is there), so a retry
  after a failed move cannot overwrite or discard the temp files of a
  sealed commit (`region_commit.gd:28-56, 82-99`). A W6 package 1 test: a
  move fails, then a second save.
- **Load.** Order: `recover`, edits, structures, hollows, mass; then
  `TerrainMass.mismatch(BuildSpace)`: every record must sit on an existing
  support's top with air above, keys unique, or the load fails closed with
  a message, never repaired silently (as `TerrainHollowOps.mismatch`).
  `reload_edits` ("load last save") reads the mass with the others and
  raises the epoch (6.2).
- **Deleting a world.** `WorldCatalogue.EDITS_SUFFIXES` gains `.dkms` and
  `.dkms.tmp` (`world_catalogue.gd:21`), or a world with mass could not be
  deleted.
- **World format.** `WorldDescriptor.GENERATOR_VERSION` counts up to 7
  ("loose mass": the cover's thickness becomes world state). As at every
  count-up before, earlier worlds are **listed as unsupported and left
  untouched**: nothing is read beyond the descriptor, nothing written,
  nothing migrated. A version-7 world opened by an older build is refused
  the same way by its strict `from_data`. `.dked` stays at version 2 (sand
  slides are ordinary column edits).
- **Proof (W6 tests).** A version-6 world folder fixture: listed
  unsupported, every file's bytes and the folder's file list unchanged
  after listing and an attempted open. An aborted save at each
  `RegionCommit` step leaves either the old or the new state of all four
  stores of the space.

## 9. Integration and presentation

- **Cover layer reads mass.** After W1 the layer takes its heights from a
  snapshot at 0.5 m nodes; W6 replaces the procedural depth by the mass:
  per support the thickness of its record (or `N`), plate supports and
  hollow floors with their own layer strips, SUBMERGED supports not drawn.
  Tufts root on it as today (`depth_at`).
- **Cache.** The terrain mesher does not read mass, and the cover is not
  in the chunk cache, so the cache needs no change. The cover builder gets
  a mass window (`TerrainMass.window(chunk, EDIT_MARGIN)`, a fresh
  dictionary safe for a worker). If mass ever becomes a mesher input, it
  goes through the cache entry's schema, its serialisation, `refusal`'s
  comparison and the jobs' freshness (`chunk_cache.gd:155-204`,
  `chunk_runtime_coordinator.gd:99-116`), not only into the windows
  (rule 11). `N`'s formula version goes into `identity()`. A commit marks
  every chunk whose mass changed for a rebuild with the edit's own
  (`rebuilds.schedule` gains `massed`), through WorldJobs (rule 7); a
  worker never reads a built chunk's `mesh_data` (rule 12).
- **`ground_swapped` stays.** Mass rebuilds use the same swap closure
  (`terrain_rebuilds.gd:107-118`, build branch), so the cover's re-queue and
  the cutaway's caps (`ground_swapped`) follow without a new hook.
- **Grains.** The commit's `slides` (merged per support pair, capped at
  `MAX_SLIDE_EVENTS` 256) are played on every peer: a new `PixelParticles`
  preset per material, clumps with dust (G5, look B: a few 2x2 clumps, a
  small dust puff where they land), emits at the giver's
  edge toward the taker, `depth x SLIDE_STEP_SECONDS` (0.08 s) late, all
  within `SLIDE_SECONDS_MAX` (1.2 s); the new caller counts its own
  `GRAIN_BUDGET` (192 per group) against the shared pool. The layer's
  thickness change plays with them as a per-chunk mask (before/after, like
  the water fill) in stepped frames (12 fps); a sand step changes at the
  commit at once with a slump burst (stepped look, no tween). Dust that
  drifts with the air reads the one shared wind (`WorldWind`, the shader
  globals `world_wind_dir` and `world_gust`, in `main` since 2026-10-24)
  and keeps no wind of its own and no gust uniform (guarded by
  `test_world_wind.gd`).
- **Prints and sinking** read the real thickness: an actor sinks by
  `min(thickness, today's cap)`; prints stay the client-side trail that
  drifts shut (G1: walking moves no mass). All mobs share it (the mob
  prints rule).
- **Gait by real thickness** (G2, user 2026-10-23): `WorldGait.at` trudges
  where the support under the feet holds at least `TRUDGE_MIN_UNITS` (19
  units, about 15 cm) of snow, instead of everywhere in the snow biome; a
  cleared path or a dug pit walks normally. It changes movement on the
  user's word, for every actor that reads `WorldGait`; the player's golden
  record is only renewed after the user's play test.
- **Sound:** a grain slide and a pit filling join the audio backlog at the
  track's end (asked, not decided).

## 10. Performance limits

All named constants, measured once between A9 and the alpha release, not
per change. The settle runs off the main thread; its window is bounded by
the stroke's area (`MAX_AREA` 1024 columns) plus `SLIDE_STEP_REACH`;
continuations run one at a time, spaced by `SLIDE_CONTINUE_SECONDS`. The main thread
pays planning and the snapshot copy (bounded by W, one frame), the commit's
writes (as today plus mass) and the water update (unchanged). The
transient's flow runs on a worker once per update; per frame only the clock
advances. Grains share the existing pool within their own budget.

## 11. W6 packages (after the build rework is in `main`)

0. Merge checkpoint: the build rework in `main`, this branch merged;
   inventory of every submit caller and result reader (explorer).
1. `TerrainMass` store, file format, `RegionCommit` suffix and
   recover-before-stage, load and mismatch check, catalogue suffixes,
   descriptor 7, the old-world fixture. Tests: round trip, damaged files,
   aborted commit, a failed move then a second save, old world untouched.
2. `N(column)` on workers, the cover layer drawn from mass with the look
   unchanged: `test_cover_fingerprint` (it hashes only the layer's vertex
   count, `test_cover_fingerprint.gd:49-51`) plus sampled layer heights
   against today's formula and captures in snow, desert and ash.
3. The transaction pipeline (admission, queue, plan and snapshot at the
   head, worker, validity check, epoch, begin/charge/abort, groups, pending
   API, mass journal) with today's rules and no slides yet; every caller
   moved. Tests: edit order on the authority, replan on a conflicting
   commit (no duplicate refusal), a moved body at commit, a charge refused
   after the quote, reload drops queued groups, no success before commit,
   undo/redo of a whole stroke.
4. Settle rules: materialise, push, sand steps, cover slides, the work
   unit's edge, the frontier and its continuations, capacity,
   conservation. Tests: conservation, determinism, `PHI` falls
   per move, a slide continued over several steps to its end, the frontier
   saved and resumed after a reload and after a chunk comes back, a long
   slope slowed but slid to its end, a forced fault paused without a loss,
   `no_room`, plates joined onto ground, a roof
   broken open, locks and occupants, undo/redo across slides, reload.
5. Presentation: grains (clumps with dust), thickness animation, sinking,
   the gait by real thickness (play test before the golden record).
6. Water transient: the place record, worker timing, masks, fill/drain per
   place, interruption, fallback, chunk swaps. Tests: target reached
   exactly, continuity across an interruption, a late result after the
   fallback.

Codex reads every package's design and diff (world data and save formats
are mandatory reads).

## 12. Questions for the user

Asked after the Codex control read on the mockups; the user answered on
2026-10-23 (two rounds, AskUserQuestion):

| | Question | Answer |
|---|---|---|
| G1 | Does walking push mass, or only the tool? | **Only the tool.** Feet sink by the real thickness; prints stay the client-side trail that drifts shut; no world change per footstep. |
| G2 | Gait by biome or by real thickness? | **By real thickness:** trudging from about 15 cm of snow; cleared paths and pits walk normally (a movement change on the user's word, 9). |
| G3 | Slide reach | **Unbounded, continues later** (offered against 2, 4 and 8 m with a stable boundary): world continuations until it stands, undo refused once crossed (5.4). |
| G4 | Thicknesses | **As today:** snow 14-52 cm, sand 5-17 cm, ash 4-11 cm. |
| G5 | Look of the grains (mockup panel 1) | **B, clumps and dust:** a few 2x2 clumps, a small dust puff where they land. |
| G6 | Look and speed of the flow (mockup panel 3) | **B, front with foam and spray**, longest fill **4 s** before the final correction. |

## 13. Codex control read (2026-10-23)

Codex (`codex-peer ask`, read-only) tried to refute the first draft and
gave 24 points; each was checked in the code before it counted. Worked in:
the settle defined move by move with the top run's material, capacity and
a proof that `PHI` falls with pair reversals allowed (points 1, 2); "only
what changed moves" restated (3); support keys with rules for covered,
removed, new and merged supports and a delete marker in the result (4);
terrain height, exposed ground and plate supports kept apart (5); capacity
from head room and `no_room` instead of a loss (6); NATURAL materialised
before any write, SUBMERGED per support (7); planning and the quote at the
head of the queue in one frame with the snapshot, charge without trimming
(8); admission once, replanning without the gate (9); the global structure
revision and an occupancy check at commit (10); the actor ring's coverage
and an epoch for reloads (11); `WorldUndo.begin` before the charge and an
abort (12); a stroke as one group and one undo step, result readers moved
(13); the water place record with sources and outlets, discharge as
presentation tuning (14); two masks and today's tunnel limit named (15);
fill or drain from the shown start, drain copies, late results (16); save
atomicity limited to one space's folder (17); recover before staging (18);
catalogue suffixes and a u32 record count (19); the cache rule for a future
mesher input (20); more than the vertex-count fingerprint (21). Points 22
to 24 confirmed the integer units, frozen boundaries, the main-thread
snapshot of the natural field, cover kept out of the water's ground, the
target correction, the strict descriptor check, the build branch's hook and
the particle pool; old worlds are proven unchanged only by the W6 tests.
