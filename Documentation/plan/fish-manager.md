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

## Open

- Settled 2026-10-29: a glowing fish's glow and halo were white
  (`element_tint` unset; only its cracks keyed its glow colour); the user
  picked them in its glow colour on a before/after capture
  (`creatures.md` §8.1c F5). The flock copies the passes' values, so it
  draws them so too.
