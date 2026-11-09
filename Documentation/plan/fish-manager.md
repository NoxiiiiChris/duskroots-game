# Fish manager (Method 2): fish as data, drawn by MultiMesh

Branch `claude/fish-f2`. Why: the fish's cost per tick (`performance.md` §10) is
their own GDScript and engine queries spread over many parts; a native core for
the swim's maths saved 13 to 17 % of the body (§10, "The native swim
prototype"); what is left is reads, the beat, `move_and_slide` and what a node
costs (its physics body, its callbacks, its interpolation, its sprite and
materials, a draw call or two each).

## Decisions (user, 2026-10-29)

| Decision | Choice | Why | Revisit when |
|---|---|---|---|
| The native core | kept as a measurement behind `--fish-native` | the language is decided with this manager, where native code could also cover reads and nodes | the manager is measured |
| Which fish | all fish as data: no fish node | 90 of 116 fish at the lake world are near (full rate); the near ones make the cost | never |
| Language | GDScript first, then measured; a C++ loop is the user's decision with the numbers | runs on every machine | the A/B readings |
| Parity | everything as today: hits (WorldImpacts), aim and lock (CombatAim), projectiles, health bars and damage numbers, eating and schools, splashes and rings, glow lights, depth tint, sounds, SimTiers | proven by the fish tests and identical captures | never |
| Build | approach A in packages, the drawing first (below) | logic reuse keeps parity; each step measured | a package's reading says otherwise |
| Switch | the new path is the default once built and tested; the node path stays selectable until the user's acceptance, then it is deleted | | the user's play test |

Rejected: pure structure-of-arrays with every rule rewritten as loops (the whole
rulebook anew, the highest parity risk, in GDScript hardly faster than per-fish
objects: the prototype showed the cost is in the logic itself); only the
drawing by MultiMesh (does not make the fish data).

## Approach A

Each fish is a light data object (no node, no physics body, no sprite); one
manager per world ticks them, draws them with one MultiMesh per export (kind
and form), and interpolates between ticks itself. The places and what the
picture needs live in packed arrays the MultiMeshes and the queries read. The
swim, leap, mind and school rules (FishSwim, FishLeap, FishBrain, FishSchool,
BeatLoops) stay nearly unchanged: they talk to the data object instead of the
node. Against walls a fish moves by a shape cast instead of `move_and_slide`.

Facts to build on (read 2026-10-29; `fish_look_for_multimesh_2026-10-29.md`
in the session notes): the fish's picture is an AnimatedSprite3D with the
crack glow body pass and, for glowing forms, the halo pass; per fish it needs
its transform, its frame cell, `depth_radius`, `water_line`, `water_mix`,
`depth_cut`. In the GL Compatibility renderer a MultiMesh's `INSTANCE_CUSTOM`
and colour are half floats (`scene.glsl`: `unpackHalf2x16`), so world heights
go in relative to the instance's place, and a frame is an index into a cell
table; `MODEL_MATRIX` holds the instance's transform in the vertex stage
(`model_matrix * instance transform`), `NODE_POSITION_WORLD` is the node's.

## Packages

1. **Where the node path costs** (measurement): the fish's frame split into
   drawing, the engine's work for their nodes and bodies, and their scripts, at
   the lake world (-56, 72). Skills: `godot-optimization`.
2. **Drawing by MultiMesh** (fed by today's Fish nodes first): one MultiMesh
   per export, the crack glow and halo shaders ported to instance data, a cell
   table per export, pixel-identical captures against the AnimatedSprite3D.
   Skills: `3d-essentials`, `shader-basics`, `godot-optimization`.
3. **The data object and the manager's tick**: FishBody (place, velocity,
   facing, clip, pose), the manager ticking in SimTiers' order, its own
   interpolation, SimTiers for creatures without a node, the shape cast
   instead of `move_and_slide`. Skills: `physics-system`, `component-system`,
   `gdscript-advanced`.
4. **Interfaces**: WorldImpacts, CombatAim and MobProjectile find fish
   through the manager; MobBars, sounds and lights get anchors on demand.
   Skills: `ability-system`, `hud-system`, `audio-system`.
5. **Spawner, schools, eating** on the manager. Skills: `ai-navigation`.
6. **Tests on both paths**: the fish tests with and without the node path,
   a parity test node against data, captures. Skills: `godot-testing`.
7. **A/B reading, the user's play test and acceptance, the node path
   deleted** (usage check first).

## Package 1 readings (2026-10-29)

`bench_fish.gd --node-split` at the lake world (-56, 72), 120 fish: the mean
frame time with the fish shown and swimming, hidden and swimming, hidden and
still (their `_physics_process` and `_process` off), in turn three times (the
order reversed every round), then with them freed; medians.

| ms a frame | headless, `--fixed-fps 30` (a frame is a physics tick), 2 runs | windowed, uncapped (about 200 fps), 2 runs |
|---|---|---|
| shown / hidden / still / gone | 3.94 to 4.01 / 3.93 to 3.95 / 1.03 to 1.05 / 0.86 to 0.87 | 5.12 to 5.23 / 4.94 to 5.00 / 3.98 to 4.00 / 3.88 to 3.89 |
| drawing (shown - hidden) | 0.01 to 0.07 (nothing is drawn headless) | 0.18 to 0.23 |
| their scripts with their nodes' calls (hidden - still) | 2.88 to 2.92 a tick | 0.94 to 1.02 (the looks' `_process` every frame and the ticks' share) |
| the nodes' presence (still - gone) | 0.17 to 0.18 | 0.10 to 0.11 |

The windowed runs were taken with the displays asleep (read by the run:
`system_profiler` "Display Asleep" 2), so the drawing may read low; to be
read again with the display awake. What it says, measured: the fish cost
their scripts first (the ticks and, every drawn frame, the looks'
`_process`); drawing them is a fifth of that per frame, the nodes'
presence a tenth. Package 2 takes both the drawing and the per-frame looks
into the flock (one loop writing the MultiMeshes instead of a `_process`
and a sprite per fish).

## Package 2: drawing by MultiMesh (built 2026-10-29)

`FishFlock` (one per world, made by the App beside SimTiers) draws every
fish of a sheet export as an instance of one MultiMesh (a herd per export:
all 30 fish exports have one sheet page each). Its passes are the fish
sprite's crack glow and halo in their flock form: the two shaders' bodies
moved into `dr_creature_crack_glow.gdshaderinc` and
`dr_creature_crack_halo.gdshaderinc`; with `DR_FLOCK` defined
(`dr_fish_flock_crack_glow.gdshader`, `dr_fish_flock_crack_halo.gdshader`)
the shared includes (`dr_frame_texel`, `dr_creature_water`,
`dr_sprite_depth`) take a fish's frame cell, water values and depth radius
from varyings that `dr_fish_flock.gdshaderinc` fills per instance from a
float data texture, the quad's vertices are placed as a Sprite3D places
them, and the instance's own place stands for `NODE_POSITION_WORLD`;
without it every other creature shader compiles as before. Fed once a
physics tick after every fish ticked (its place, its frame, its pivot, its
pixel size, FishLook's water values; its looks are presented there, not in
a `_process` of its own) and drawn between ticks by the engine's
interpolation of the MultiMesh (`set_buffer_interpolated`); a middle fish
(SimTiers) gets two places a tick on the line from where its last tick
began to where it stands, this tick's share of SimTiers' span and the
next's, so the interpolation draws it every frame where SimTiers eases its
sprite (Codex 2026-10-29: a tick's place alone stepped it; the fade of a
picture's offset back to full rate, exponential each frame, is drawn
through its places at the ticks). The fish's own
sprite stays hidden as the holder of its frame. `--fish-sprites` keeps
every sprite (the node path); a fish of an export without a sheet keeps
its sprite.

Pattern and rejected alternatives: the values per fish in a float data
texture, rejected `INSTANCE_CUSTOM` and the instance colour (half floats in
the Compatibility renderer, `scene.glsl` `unpackHalf2x16`: not the same
picture); the engine's MultiMesh interpolation, rejected interpolating the
places in GDScript every frame (a loop per frame); one shader body with a
flock branch, rejected copies of the two shaders (a parallel
implementation).

Proven: `capture_fish_flock.gd` (windowed, SwimStage at noon): two sets of
the same fish (glowing and plain forms, a pike, shallow, deep past the
limit, one wading with its back out), one by the flock and one by sprites,
drawn in the same frame by three camera twins (render layers: flock,
sprites, neither): at the lake the fish fill 6,306 pixels and at the wader
1,546; 0 pixels differ between the flock's picture and the sprites'. With
`--old-shaders=<folder>` a third set wears the two passes' shaders of the
previous commit (`git show`): 0 pixels differ from the sprites' either, so
the rework keeps the picture of every creature that wears them.
`test_fish_flock.gd` (12 checks, `--fixed-fps 120`: four frames a tick):
the herds, every fish's handed values against its sprite's each tick, a
fish leaving, a herd growing, a hidden fish, a middle fish swimming drawn
every frame within 0.1 mm of SimTiers' eased sprite, the switch.

Measured (`bench_fish --node-split`, lake world, 120 fish, windowed,
alternating flock / sprites / sprites / flock; the fish hidden as whole
nodes, their lights too; the displays asleep in every run):

| ms a frame | flock (2 runs) | sprites (2 runs) |
|---|---|---|
| shown | 4.78 / 4.81 | 5.33 / 5.24 |
| hidden / still / gone | 4.59 / 4.11 / 3.96, 4.59 / 4.06 / 3.94 | 5.06 / 4.03 / 3.90, 5.01 / 3.99 / 3.93 |
| the fish in all (shown - gone) | 0.81 / 0.87 | 1.43 / 1.31 |

The flock takes 0.44 to 0.56 ms off a frame (the fish's share 38 to 40 %
less), most of it the looks presented once a tick instead of every frame.

Open from package 2: SwimStage and other stages without a terrain
authority get none of the world's nodes from the App, so fish on them keep
their sprites unless a test adds a flock (package 6 runs the fish tests on
both paths); a reading with the display awake.

## What package 3 can take away (readings 2026-10-29, user: measure first)

`bench_fish.gd --node-costs` (lake world, 120 fish held still, 200 rounds
each, headless, two runs alike): µs a call less the loop's own.

| call | on a fish's node | on a plain object |
|---|---|---|
| `global_position` get | 0.108 | (place get and set) 0.059 |
| `global_position` set | 0.239 to 0.243 | |
| `velocity` get and set | 0.129 to 0.137 | 0.055 to 0.060 |
| world space and RID (each bed ray) | 0.140 to 0.145 | |
| `show_pose`, the same pose | 0.817 to 0.834 | (a pose's fields) 0.095 to 0.099 |
| `move_and_slide`, still | 0.891 to 0.916 (moving: 2.1 to 2.4, §10's split) | |

Counted in the code, a swimming fish's tick (nothing near it) makes about
five `global_position` gets, one set, one or two velocity reads and one
write, two to three bed rays, one `show_pose` and one `move_and_slide`.
Derived from these (not measured as a whole): its node calls cost it about
2 µs more than a plain object's fields would, `move_and_slide` 2.1 to 2.4
µs that a shape cast would replace at a cost not read; with the nodes'
presence (0.17 ms a tick headless, 0.10 to 0.15 ms a frame windowed) that
is what package 3 can take away, against a body of 36 to 57 µs and 2.9 ms
of the fish's scripts a tick (their reads about a third, §10).

## The reads (built 2026-10-29, user: the reads first, exact and tunnel-safe)

`bench_fish.gd --read-costs` (lake world, every fish's place, µs a call)
read a lava check at 10.2 to 11.9, of it the generator's cell 5.3 to 6.0
and of that the chunk key alone (a `ChunkCoord` with its checks and a
string) 3.7 to 3.9; the water level 4.7 to 6.4; the two together read the
tunnel span and the column's liquid twice; a fish's bed ray made its query
anew with the fish excluded (6.0 to 7.1 against 4.8 to 6.0 with one query
kept). Built, each with the same answers (design refuted by Codex first:
the key keeps the float32 rounding of a `Vector3`, a stream bed may read
its owner's cell, every branch of both reads kept):

- `ChunkRuntimeCoordinator.key_at(x, z)`: `key_for(coord_for_position)`'s
  string kept per chunk coordinate (int64 keys, at most 4,096 kept); used by
  `GeneratedWorld.chunk_cells` (`cell_at`), `has_ground`,
  `WorldGround.pool_at` and the spawner (every caller of `cell_at` gains).
- `WorldRoot.swim_level_at`: the water level unless lava (a stage keeps the
  two calls); `GeneratedWorld` reads them together on open ground through
  `WorldGait.swim_level` (one column, one liquid, the position's own cell
  once), under a roof as before. `FishSwim._surface` uses it.
- `FishSwim._bed_at`: one ray query for every fish, nothing excluded (a
  fish is on no layer), its world's space kept.
- `--no-lean-reads` (with `--no-key-memo`) reads as before, for an A/B.

Proven: `test_swim_level.gd`: `key_at` equals `key_for` at chunk edges, a
hair under them and at 2,000 random places, made and kept; `swim_level_at`
equals the water level unless lava at 56,454 points round the lake world's
start (2,136 in water) and round the nearest lava of seed 1 (`--find-lava`:
1,026 in water, 887 on lava ground; no water stands over lava there, so
that branch is the lava check's own, kept verbatim). The fish tests pass.

Measured (`bench_fish --reads-ab`, lake world, headless, three runs of
three pairs alternating in each run; one pair dropped, the parts both run
alike moved 0.68 inside it): the parts holding the reads (here, ahead,
keep_in, after) 0.80 of before (0.72 to 0.87), the body summed from its
parts 0.85 (0.78 to 0.91), unsplit 0.82; 4.4 µs a fish tick saved (2.9 to
7.4). The parts alike read 0.89 to 1.00 of before (as in the native A/B,
cause not found).

## Package 3 paused; the real play readings (2026-10-29)

`bench_fish.gd --slide-costs` (lake world, 120 fish, two runs): a node's
`move_and_slide` about 1.45 µs (1.64 to 1.67 with putting the node back,
0.20), a motion test of a body made in the physics server, no node, 1.50
to 1.59 (no fish hit a wall): the slide without a node costs the same.
With that, package 3 takes away about 2 µs of node calls a fish tick
(derived) and the nodes' presence; the user asked what would really help
and picked a real reading first: package 3 rests.

`measure_play.gd` (new option `--seed=`), release template
(`godot.release_paths`), display awake, uncapped, 60 s each
(`~/godot-build/readings/2026-10-29/fish_2026-10-29_*`):

| | fps mean | median frame | 1 % low | 0.1 % low | max frame |
|---|---|---|---|---|---|
| lake world, standing at the lake (about 120 fish) | 182 | 4.4 ms | 104 | 98 | 10.5 ms |
| lake world, walking | 148 | 6.2 ms | 59 | 31 | 73 ms |
| seed 1, walking | 193 | 4.5 ms | 76 | 49 | 32 ms |

No frame over 16.7 ms standing at the lake: the fish are no longer the
problem there. Walking, the four slowest frames are render spikes (63.8,
39.7, 26.8, 23.2 ms of render) with no new chunk, texture or creature in
them; the next frames (19 to 21 ms) carry the physics tick's scripts (4.4
to 6.9 ms), process scripts up to 9 ms and a world step up to 4.5 ms
together; the GPU was 82 to 95 % busy.

## Package 3 design (2026-10-29, user: build packages 3 to 7)

Inputs: the node map inside the fish folder and the inventory outside it
(session notes `fish_node_map_package3_2026-10-29.md`,
`fish_node_inventory_method2_2026-10-29.md`). Facts it rests on: a fish is
found by no physics query (layer 0) and by two groups only (SimTiers'
`sim_tiered`, WorldImpacts' quarry); it builds no ActorContact; walls are
its only collision (`move_and_slide` against `WALL_MASK`); its look under
the flock is the flock's (`CreatureLook.present` never runs there; a fish
sets no lift).

1. **`FishBody` (RefCounted): the fish as data, and the one thing every
   rule talks to.** It holds what the rules read and write today on the
   node, under the same names (`global_position`, `velocity`, `facing`,
   the `wanted_*`, `data`, `traits`, `kind`, `form`, `size`, `player`,
   `swim`, `mind`, `look`, `vitals`, `entity`, `head`, `spec`, `sim_tier`),
   its pose (clip, pose, animation, frame, paused) and an `alive` flag, and
   the methods the rules call (`show_pose`, `turn_to`, `beat_clip`,
   `slide`, `take_hit`, `give_vitals`, `sim_group`, `sim_full`,
   `sim_keeps_beat`) with the signal `defeated`. FishSwim, FishLeap,
   FishBrain, FishSchool, FishLook and FishVitals are typed on it instead of
   `Fish`; their bodies of code stay as they are.
2. **Two paths, one rulebook.** The data path (default once built and
   tested): the manager owns the bodies. The node path (`--fish-nodes`
   until the user's acceptance, then deleted): `Fish` (the node) owns a
   `FishBody` and is its adapter: before the body's tick it takes the
   node's place, after it gives the place back, and its sprite shows the
   body's pose.
3. **Moving against walls (`FishBody.slide`) by a mover.** The node path's
   mover is the node's `move_and_slide` (the place and velocity handed over
   and read back: today's sweep). The data path's mover is a body made in
   the physics server (kinematic, no layer, `WALL_MASK`, the fish's
   sphere), moved by `body_test_motion` and its slides along the normals,
   as `move_and_slide` in floating mode does (its slide count and margin);
   `bench_fish --slide-costs` read the server body at the cost of a node's
   slide. A parity test runs both movers through the same walls.
4. **The manager is the flock.** `FishFlock` (one per world) keeps the
   bodies, ticks them at priority 0 through a child ticker (SimTiers places
   at -1000 before; the feed stays at 1000 after) in the order SimTiers
   gives, hands each its tick's world (the space for the bed rays, the
   actors' snapshot FishSwim gathers once a tick) and draws them as today;
   between ticks the MultiMesh interpolates from its own buffers (as now).
5. **SimTiers places data too.** Its subjects become duck-typed objects:
   a node joins by its group as now, a body by a registry the manager fills
   (`SimTiers.join_data`, `leave_data`); what only a node has (its physics
   interpolation, its picture's offset) is done for nodes alone, the flock
   eases a body's picture itself (as for middle fish now). `BeatLoops.body`
   likewise.
6. **Life and release.** A body is retired by its manager (`alive` false,
   its school, mind, look and swim let go, its server body freed): no
   RefCounted cycle outlives it (fish <-> swim, mind, look; the loops'
   body). `FishSpawner.alive`, `FishSchool` and the minds' prey read
   `alive` instead of `is_instance_valid` and `is_queued_for_deletion`.
7. **What package 4 and 5 bring** (named here so package 3 leaves them
   room): blows, aim and projectiles find bodies through the manager
   (`WorldImpacts.targets`); health bars, damage numbers, the rest loop's
   sound and the glow light get a node anchor on demand that the manager
   moves; the spawner makes bodies on the data path. Until package 5 the
   game runs the node path; package 3's tests drive bodies on a stage.

Package 3's tests: the fish tests on the node path unchanged and green
(the adapter), a body ticked by the manager on a test stage swimming,
leaping and resting as a node does (same seed, same places within a small
tolerance, poses identical), the movers' parity at walls, SimTiers placing
bodies (tiers, slots, the beat), nothing left after a retire (object count).

**Codex's read of this design (2026-10-29, "sound with changes"),
binding for the build** (each point checked in the code):

- *Tick place.* Bodies tick where the fish nodes tick today: after the
  player, the spawner and the actors in the tree's order (the nodes are the
  spawner's children under `Mobs/Fishes`), so the ticker is the spawner's
  last child, not a child of `FishFlock` under the world (that would run
  before the player, `app.gd:279,312`). The evasion keeps its live checks
  on the actors (`fish_swim.gd:471`); only the preselection is gathered
  once a tick, as now.
- *The server mover copies floating `move_and_slide` exactly* (engine
  source): up to 6 slides, margin 0.001, recovery counted as a collision
  and done with no motion too, the stop angle 15 degrees plus 0.01 rad with
  short travel taken back, the first slide along the normalised tangent with
  the motion left, later ones the projected remainder, a stop on motion
  against the start; the stored `velocity` is not projected along a wall in
  floating mode; SimTiers' span scaling of the velocity before and after as
  in `Creature.slide`. No platform motion (`platform_wall_layers` 0).
- *Presentation and world access are injected in package 3 already*: the
  glow light, the rest loop's anchor, the passes and the tree's actors are
  needed when a fish is made and presented (`fish_look.gd:85,102`,
  `fish_swim.gd:188`, `fish_leap.gd:144`), so the manager hands them in;
  the native swim (`fish_native.gd:26` and its wrapper) moves along.
- *Blows* (package 4) cover every way, not only `WorldImpacts.targets`:
  `strike` finds quarry itself (`_in_blow`, `world_impacts.gd:124`), and
  `CombatAim`, `MobProjectile` and the lightning beast cast to `Node3D`
  (`combat_aim.gd:115`, `mob_projectile.gd:453`, `lightning_beast.gd:295`).
- *SimTiers*: one placement and one fight identity per fish (the adapter
  and its body never get two slots; `MobBars.engaged` keys by the node
  anchor, so a hit fish must map back), a tick order that does not depend
  on who was due for a new decision, and no `Creature`-typed array or cast
  left on the shared path.
- *Retire* cuts every reference at once: school membership (school ->
  member -> mind -> school), back references, connections bound to the
  body itself, its sound loop and light; also when the world is torn down
  and when a spawn fails; WeakRef users read `alive` as well.
- *Tests against today, not against each other*: reference traces of the
  node fish recorded before the rules change (places, velocities, poses,
  tiers per tick on a fixed stage, a moving player and actor, tier
  changes on, walls at angles and corners), compared after; retire tested
  with a school, a hunt, a health bar and the rest loop.

## Package 3 build state and step 2's plan (2026-10-29)

Built: the reference trace (`52d3aa40d`, `test_fish_trace.gd`, 111 checks);
step 1 (`b46376128`): the rules typed on `FishBody`, `Fish` its adapter,
the trace unchanged; 2a `FishMover` (`6e9b709df`, bit for bit), 2b SimTiers
data subjects (`033260e1a`), 2c the data path behind `--fish-data`
(`aa2c5b5b6`: `FishBodies`, `FishExport`, `FishPicture`; the trace 111/0 on
both paths). Main merged (`acb9114ba`, 2026-10-31); its floor fix moved the
scripted player's height, so the reference was re-recorded by the original
node code (`52d3aa40d` merged with that main, a throwaway worktree) and is
byte-identical to the refactored node path's record (`19cd8763a`). A
reference trace is only ever recorded by the code from before the change it
guards. Next: package 4 (blows, aim, projectiles, the lightning beast and
health bars find bodies), 5 and 6 (the data path the default, the fish
tests on both paths), 7 (the A/B, the user's play test and acceptance, the
node path deleted). Step 2, in three parts:

- 2a `FishMover`: a server body (kinematic sphere, layer 0, `WALL_MASK`)
  moved by `body_test_motion` exactly as floating `move_and_slide` (six
  slides, margin 0.001, recovery as collision, the deepest collision's
  normal, the stop under 15 degrees plus 0.01 rad with short travel taken
  back, the first slide normalised to the motion left, later ones
  projected, a stop against the velocity, the velocity kept; SimTiers'
  span scaling as `Creature.slide`); a parity test of a CharacterBody3D
  twin at walls, corners, a wedge, a slope, a pillar, around the stop
  angle, at rest in contact, overlapping, spans 1 and 3.
- 2b SimTiers places data subjects (registered by the manager) beside
  its nodes, one placement and one slot each, node-only parts for nodes
  only, a data subject fighting when its node anchor is engaged.
- 2c the data path behind `--fish-data` until its tests pass (then the
  default, the node path behind a switch until the user's acceptance):
  the spawner makes bodies (the library, tables, spec, swim, mover, mind,
  look as `Fish._ready` does, the export's passes made once per export,
  the depth radius from the sphere), a ticker as the spawner's last child
  ticks them in spawn order (SimTiers.step, mind, swim), a picture per
  body under the names the flock reads off a sprite (frames, animation,
  frame, offset by the pivot per facing, pixel size, scale, position), the
  flock drawing nodes and bodies alike; `FishBody` reaches the tree
  through the spawner for lookups (world, space, footfalls, sounds,
  camera) and asks the manager for a node anchor only when it needs one
  (a glow light, the rest loop); retire takes a body out of the ticker,
  the flock, the tiers, frees its mover body, stops its loop and light.
  Proof: the reference trace on the data path within its tolerance, the
  fish tests on both paths.

## Packages 4 to 6 (2026-10-31)

Package 4 (`17ce6f467`): what finds a creature finds a body. A scan
(`WorldImpacts.targets`, `_in_blow`) weighs nodes and quarry without a node by
the same names; a keeper (`FishBodies`, `QUARRY_KEEPER_GROUP`) hands in its
bodies. What a scan settles on becomes a node only then
(`WorldImpacts.found`, `FishAnchor`): a blow's report, an aim's hover, a lock,
a bar, damage numbers and hit marks hold that node; `FishBody.stand_in` is the
identity of its fight (SimTiers). Rejected: bodies in the reports (every
reader of `report.hit` and `Array[Node3D]` retyped) and an anchor for every
fish (a node per fish). `FishBody.take_hit` is the one rule on both paths;
`CombatAim` reads a body's figure off its `FishPicture` by a sprite's names.
Kept as it is, by the user (2026-10-31): the lightning beast loses a locked fish
on its next tick on both paths and flies to the last point (its target check
knows world actors only).

Packages 5 and 6 (`b4aca68c3`): the data path is the default, `--fish-nodes`
keeps the node path until the user's acceptance. The spawner, schools and
eating were ported in package 3. The fish tests make their fish through
`FishFixture` and run on both paths (suite rows `fish-*-tests` and
`fish-*-node-tests`; swim 50, mind 52, habitat 29, vitals 125/124, flock 13,
trace 111, stage 13 checks, no failure on either path; native 34).

Package 7, the headless A/B (release template, lake world, 120 fish, 30 Hz, 35
fish ticks a tick): twelve runs apart do not compare (the yardstick moved 0.10
to 0.32 ms), so `bench_fish --path-ab` swims the same groups as nodes and as
bodies in one process, the order swapped each pair; two runs of six pairs each,
data over node, the median of the pairs:

| | run 1 | run 2 |
|---|---|---|
| mind and body per fish tick, by hand | 0.87 | 0.92 |
| the frame with them still, less gone | 0.79 | 0.85 |
| the frame with them swimming, less gone | 0.82 | 0.99 |

Run 2 was the steadier machine (its by-hand pairs 0.89 to 0.93); its frame
pairs still spread 0.76 to 1.37. MEASURED headless only: nothing is drawn.
Open: the windowed reading, the captures
on both paths and the user's play test (all need the user's release), then
the node path's deletion.

## Package 7 state and how to go on (2026-11-09)

The user ended the measuring on the MacBook Air (2026-11-09): from
2026-11-11 the work goes on at a stronger machine. Open, in order: the
windowed A/B, a capture on both paths, the user's play test and acceptance
(asked 2026-11-09: not played yet), the node path's deletion (usage check
first; the table statics of `Fish` stay, `root_of`, `kinds`, `traits_of`,
`band_of` and `look_profile`: the bodies, the spawner, the habitat and the
stage read them), then the render probe (`performance.md` §10, the hitches of
play, point 1).

Two windows on the MacBook Air were void; nothing of them is a reading.
2026-11-01: no frame was drawn from the start (the frame time stood at 6.9
ms, the engine's sleep while no window can draw; `measure_play` read its
window minimized; the machine was in use). 2026-11-09: four blocks drew, then
none (at that moment a peer session's message started a turn in the Claude
app and an input was read at the machine; which of the two took the window
out of sight is not known). Since then a reading that draws too few frames
fails by itself: `bench_fish --path-ab` ends at the first such block,
`measure_play` ends with a failure, and both name the window's mode, its
focus and whether it can draw (`61972a388`, `0a727c7bf`). For the next
window: nobody at the machine, the Claude app not in a full screen space,
and no message to peer sessions that invites an answer (an answer starts a
turn here).

The window's runs, each with the display awake, no input and no other Godot:

- The A/B: `<release template> --path game --script
  res://tests/bench_fish.gd -- --seed=7545589205182893680 --at=-56,72
  --path-ab` (headless the same behind `--headless --fixed-fps 30`). It
  compares inside one process, so a new machine needs no reading of the old
  one.
- The captures: `Godot --path game --script
  res://tests/capture_fish_depth.gd -- --seed=1`, once so and once with
  `--fish-nodes`; `artifacts/fish-depth/look_day.png` and `look_night.png` of
  the two runs are compared pixel by pixel (the second run overwrites the
  first: copy them away between the two).
- The render probe: `DUSK_FRAME_PROBE=0.001` and a probe release template as
  `DUSK_GODOT_RELEASE`, then `tools/perf/play/run_play.sh
  render_<date>_probe_walk_<n> release --seed=7545589205182893680
  --start=-56,72 --seconds=60` twice and once `--seconds=40 --stand`. The
  probe is not in the repository (a throwaway diagnostic by decision): its
  tools (`frame_probe.py on|off` and its readers) and the probe build are on
  the MacBook Air only, under `~/godot-build/` (`readings/tools/`), and are
  carried over before it can run elsewhere.

## Open

- Settled 2026-10-29: a glowing fish's glow and halo were white
  (`element_tint` unset; only its cracks keyed its glow colour); the user
  picked them in its glow colour on a before/after capture
  (`creatures.md` §8.1c F5). The flock copies the passes' values, so it
  draws them so too.
