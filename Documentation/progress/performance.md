# Performance — deferred to the final test before the alpha release

User decision 2026-09-30: during development there are no performance checks
per change or phase: no 60 fps floor, no frame-time, edit-latency or
world-start measurements. The targets (stable 60 fps and an edit visible in
≤150 ms, alpha-plan §3.1; the world start inside 10 s, §7.2) are measured and
met in a final test between the closed Playtest of A9 (a private setting,
target Spring 2027) and the alpha release (alpha-plan §11), so it includes the
effects of the visual finish of §16. The 10 s start fail-safe of that time
(`START_DEADLINE_USEC`) is gone from the code: a world start has no deadline
(user 2026-10-09). The performance session planned after
the A4.7 merge was stopped after its first measurements; this log keeps them
so the final test starts from them. Nothing was changed in the game.

## Starting point

A4.7 phase end (2026-09-30, details in
[alpha-a47-terrain.md](alpha-a47-terrain.md#phase-end-performance-check-2026-09-30-quiet-machine-after-merging-main)):
frame 18-21 ms at six spots (seed 1, zoom 21), shadows with 4 splits the
largest single cost, world start 3.1-3.8 s, mesher 212-478 ms per chunk on
worker threads (means; worst 836 ms), ground cover 2.4-5.4 ms per 8 m
quadrant on the main thread (means; worst 12.5 ms).

## Measurement method (Mac, GL Compatibility)

- Engine: the local `.tools` Godot 4.5.2 editor build (the project declares
  4.6); repeat the key readings with the release engine in the final test.
- Vsync off after `app.begin()` (the settings turn it back on), window always
  on top.
- Render size: the root viewport renders at the window size in Godot pixels,
  which macOS counts at the largest screen scale (2 with the built-in Retina
  display), so the external 1080p screen reports 3840x2160. A 1280x800 window
  renders 1280x800 pixels on either screen. The A4.7 reading of 3366x2104
  came from a run with an enlarged window. Fullscreen on the 1x external
  screen would render 3840x2160, four times the pixels it shows.
- Readings are bimodal (samples of ~9-11 ms and ~17-19 ms in the same run;
  GPU clock states on the fanless MacBook Air M4). Compare only interleaved
  A/B rounds with alternating order, 8 or more rounds, the median frame of
  each sample and the median of the samples.
- Discard samples whose frames were not all drawn (a covered window idles at
  6.9 ms per frame). Do not measure while another Godot process runs: other
  sessions' captures load the GPU, and their always-on-top windows cover
  this one. Detect them by the executable (`ps -Ao pid=,comm=`), not with
  `pgrep -f`, which also matches the shell that launched the game.
- The harness was a scratch SceneTree script outside the repo (not kept;
  rebuild it from this description): it opens seed 1, hops to the spots,
  applies named variants (shadow mode, atlas size, casters, window size,
  hidden layers, extra CPU load) and prints the medians.

## Findings (seed 1, grass spot (81, 0.3, 245), zoom 21, noon, M4 MacBook Air)

- Not fill-bound at 1280x800: windows of 640x400, 1280x800 and 2560x1600
  measured 16.8 / 17.0 / 17.4 ms in one interleaved run. A lower internal 3D
  resolution would only help large windows and fullscreen. (The A4.7
  isolation read 21.3 ms at the same spot; single runs differ with the GPU
  clock state, see the method.)
- Sun shadows: off saved 3-6 ms across three runs (the A4.7 isolation: 21.3
  -> 13.4 ms, ~8 ms). The directional shadow
  atlas size dominates: 8192 cost +12 ms over the default 4096; 2048 was
  inconclusive in one run and would coarsen the shadows (a look decision).
  Terrain chunks without shadow casting measured ~12 against ~17 ms in one
  run; terraces then cast no terrain shadows (a look decision). Two splits
  saved ~2.5 ms at A4.7 without a visible difference.
- The main thread waits 68-76 % of each frame in the GL renderer's per-frame
  timestamp query (`capture_timestamps_end` -> `glQueryCounter`, where
  Apple's GL driver flushes and waits on a semaphore; in the 4.5.2 build
  used here this happens without any profiling flag). CPU and GPU partly
  serialise: in some
  rounds 5 ms of extra CPU work per frame added 5.5 ms to the frame.
- Main-thread CPU work per frame is ~5-6 ms: physics scripts ~1.8 ms,
  process scripts ~1.1 ms, rendering ~2.5 ms (3D ~1.2, canvas ~0.6, swap
  ~0.4).
- One frame at the spot: main pass 263 draw calls and ~193 k primitives,
  shadow pass ~330 k primitives; 33 terrain chunks, 182 visible meshes (69
  cast shadows), 137 ground-cover multimeshes, 42 animated sprites (20 cast
  shadows), 18 CPU particle emitters.
- ANGLE (`--rendering-driver opengl3_angle`) was slower (43 against ~18 ms)
  and its first start missed the 10 s start deadline (shader compilation):
  not a lever.

## Levers for the final test

Measure first; every look change goes to the user with before/after shots.

1. Shadows: atlas size, casters (terrain, props, sprite twins), splits.
2. The separate render thread (`--render-thread separate`, overlaps the
   timestamp wait with the scripts) and fewer draw calls (terrain surfaces
   and per-chunk materials).
3. A fixed internal 3D resolution with a nearest upscale for large windows
   and fullscreen (the pixel look must stay crisp).
4. Fragment cost of `terrain_top.gdshader` (the bare atlas adds three value
   noises per top fragment in biomes with a bare set; the stone moss paints
   stone tops and cliff rims), the cliff and the water shaders (not dominant
   at 1280x800).
5. The ground-cover build per quadrant (main thread; the A4.7 clearing added
   about 1-2 ms, e.g. grass 2.7 -> 4.5 ms; idea: feed it the mesher's
   real-edge values instead of `GroundCoverClear.shows_bare` computing
   `TerrainNaturalField.real_edge`).
6. The mesher's worker cost (212-478 ms per chunk in the editor build): it
   limits the frame if streaming is the bottleneck and it bounds the world
   start (3.1-3.8 s at A4.7; target inside 10 s).
7. The edit latency (target ≤150 ms from submit to the swapped mesh; the
   A4.7 phase end read a per-cell rebuild of 13-16 ms on the worker, worst
   49 ms; in the game the mesher speed-up read 50-80 ms, the first stroke of
   a session ~200 ms).

## Added since, to look at in the final test

- Props' answers (2026-10-08): `PropTouches` walks the cover's actor group
  every physics frame (a dictionary lookup of 3 x 3 touch cells per moving
  actor); a new touch hands the shake arrays to every prop material once per
  frame (`WorldPropScatter._hand_shakes`: two array uniforms on each shared
  material); the shake clock is one global uniform. The prop shader loops
  over 16 shake slots per vertex and evaluates a gust band per fragment.
- Water plants (2026-10-08): a wet chunk reads up to 256 natural columns
  (`WorldWaterPlants.candidates`, plus the shore search of bank plants) when
  its props are placed; dry chunks return after about 100 field lookups.
  Looked through on 2026-10-09 (nothing measured): a wet chunk without a
  pond no longer hashes its dry cells (the seed hash of a 1 m cell came
  before the wet test: up to 256 SHA-256 per chunk, now only the wet
  cells'); the rest is cached column reads (`TerrainNaturalField`), the
  shore search runs only for bank plants that passed their roll.
  `PropTouches` allocates the actor group's array every physics frame and
  reads 3 x 3 touch cells per moving actor: left as is (small, and no cheaper
  form keeps every actor's touch); a touch sound adds one `AudioDirector`
  call per actor at most every 0.28 s.

## Seen while measuring

- Fast hops across the world: a queued floor job of a chunk that was evicted
  meanwhile received a freed body (the floor lambda in `generated_world.gd`
  compares `terrain.get(key)==body` with both null), so
  `TerrainPresenter.attach_floor(null)` raised a script error
  (`terrain_presenter.gd:340`). Not fixed in this session; fixed on
  2026-09-30 on `fix/terrain-job-eviction` (evicting a chunk now drops its
  waiting jobs; see the development log).

## Performance clean-up, readings of 2026-10-10 (evening)

Branch `feature/perf-streaming` at `f283dfb3e` (packages 2, 4 and the first
part of 5), seed 1, noon, 1280x800 windowed, vsync off, M4 MacBook Air. No
Godot and no Blender ran beside it; Spotlight was indexing (about one and a
half cores). Plan: `Documentation/plan/performance.md`.

- Walk of 45 s at 3.9 m/s (`measure_streaming.gd`): median 22.8 ms, p95
  31.9, p99 44.0, worst frame 94.6; 75 of 1875 frames over 33 ms. No unready
  chunk in view, jobs pending in view 0.4 % of the frames, cover pending
  4.9 %. World start 9.8 s (the world itself 7.7 s).
- The streaming step's peak 16.3 ms, all of it one job: a creature `spawn`.
  Cover jobs no longer lead it (before the split a cover build led with
  19.6 ms).
- **Prop planning (`WorldPropField.place`) peaks at 29.7 ms** in one physics
  tick, outside the job budget: the largest single hitch left.
- Terrain shadow steps at the spawn (`measure_terrain_shadows.gd`, four
  interleaved rounds): high (full) 20.4 ms, medium (efficient) 16.5, low
  (fast) 17.9; wall vertices 461,886 and 127,794. **Low is not faster than
  medium** in any round (13.2, 17.4, 18.4, 18.7 against 11.6, 16.4, 16.6,
  17.2), with under a third of the vertices: the walls' vertex count is not
  what the shadow pass costs.
- `test_cave_travel`: 44 checks, 0 failures (it had failed twice beside
  renders).
- A baseline walk on `1a3e69ce4` was started for a before and after, but a
  Blender render and a Godot import of other sessions began during it
  (median 40.0 ms, start 21.5 s): not usable. The comparison is still owed.

The thin bright lines along chunk and cell borders: they are in the shadow
tool's picture taken before any step is switched, and in a plain capture as
soon as vsync is off; with vsync on the same view shows none. They are also
there on the branch's base on `main` (`7350812f7`, vsync off). So they are
older than this branch, are not caused by the shadow setting, and a player
who turns VSync off sees them. Cause not found.

## Before and after, night of 2026-10-11

Same tool and view, two walks three minutes apart. No Godot or Blender ran
when each began, but another session started test suites during the second
(the baseline), and the load average stayed near 5 to 7 throughout: the
order of the two holds, the size of the gap does not.

| Walk of 45 s | `1a3e69ce4` (before packages 2 to 5) | `e94c2600d` (after, `main` merged) |
|---|---|---|
| Median / p95 / p99 (ms) | 34.4 / 55.5 / 81.5 | 24.7 / 38.0 / 49.5 |
| Worst frame (ms) | 165.1 | 131.5 |
| Frames over 33 ms | 677 of 1259 | 169 of 1713 |
| Jobs pending in view | 4.7 % | 0.5 % |
| Cover pending in view | 16.9 % | 8.6 % |
| Slowest job of the streaming step | cover, 27.2 ms | spawn, 19.9 ms |
| World start | 11.7 s | 11.9 s |

What holds whatever the load: a cover build no longer leads the streaming
step. What did not work: **the prop planning still peaks at 26.7 ms** with
the water plants on their worker (29.7 ms before). The parts were timed on
chunks that were not resident, where the scatter's own layers find no open
ground and return early; on resident chunks the scatter is the long part.
The head's walk read 22.8 ms median, 94.6 ms worst the evening before
(`f283dfb3e`, quieter machine): tonight's 24.7 and 131.5 are within what the
load does, so the merge of `main` shows no cost of its own here.



## Readings of 2026-10-11, after the prop plan (`996afe704`)

No Godot or Blender ran beside these; a system daemon (`dasd`) held one core
for part of the time, the load average was 4 to 9.

**The walk** (`measure_streaming.gd`, three runs after the scatter and the
ruins moved to the generation task): median 22.8 to 24.1 ms, p95 29.7 to
32.4, p99 34.8 to 38.2, worst frame 83 to 100 ms, 30 to 72 frames over
33 ms of about 1850. The planning of a chunk's props in its physics tick:
0.4 to 0.5 ms at worst (scatter 0.37 ms, ruins 0.01 ms), from 26.7 to
29.7 ms. Between the two moves the peak read 17.7 ms, 17.4 ms of it the
ruins' search for a site's ground. The streaming step's slowest job: a
creature spawn, 9.4 to 14.4 ms.

**A frame's phases** (`frame_phases.gd`, medians of one walk): physics
scripts 2.0 ms, physics server 0.2, process scripts 2.2, flush 0.4, render
17.2, idle 0.0. The eight worst frames of that walk: render 81.5 ms of
100.5 with nothing arriving and a streaming step of 1.0 ms; then frames of
40 to 44 ms with a render of 19 to 39 ms and a spawn job (9.4 and 14.3 ms)
or a cover job (1.7 to 3.2 ms) in the process step. Chunks becoming
resident took 0.6 ms of a tick at most, their listeners 0.2 ms.

**What the picture costs** (`measure_picture_cost.gd`, the spawn, three
interleaved rounds, medians; 25 chunks with 1,278,000 ground vertices, 94
props, 5 creatures, shadow map 4096, four splits):

| Variant | Frame (ms) | Draw calls | Triangles |
|---|---|---|---|
| As it is | 20.5 | 422 | 877,658 |
| Sun shadow off | 11.0 | 217 | 211,721 |
| Nothing casts (the shadow is only read) | 12.8 | 219 | 211,721 |
| Terrain casts nothing | 15.1 | 305 | 211,897 |
| Terrain casts from walls (medium step) | 18.5 | 341 | 447,675 |
| Props cast nothing | 19.0 | 345 | 877,500 |
| Shadow map 2048 | 20.1 | 421 | 877,654 |
| Shadow map 1024 | 20.3 | 421 | 877,648 |
| One shadow split | 20.5 | 312 | 551,611 |
| Terrain hidden | 14.2 | 270 | 29,207 |
| Props hidden | 18.9 | 263 | 877,122 |
| Creatures hidden | 19.8 | 414 | 877,630 |
| Ground cover hidden | 19.0 | 389 | 849,742 |
| 3D world hidden | 4.8 | 68 | 849 |
| 3D picture at half size | 21.2 | 421 | 877,666 |
| Window at half size | 20.0 | 424 | 877,520 |

A round varies by about 1.5 ms, so differences under 1 ms say nothing. The
render phase is the frame less about 3 ms in every variant.

**A chunk's generation task** (single thread, headless, six chunks along
the walk; ms a chunk): `generate` 189.9, the four borders 3.0, shore 4.3,
pools 0.5, rifts 6.5, `cells_around(3)` 8.2, mesh 271.2, snapshot and hash
11.4; together 494.9. The ring's 196 cells on one fresh field: 8.1 ms. The
slowest task of a world start: 1683 ms. The scatter's spacing layers of
nine chunks on a fresh field cost 48 ms (a far, cold region), so the plan
adds little to a task.

**The scatter on resident chunks** (25 chunks, 94 candidates): 18.9 ms a
chunk with a cold memo (81 ms the first call of a run), 2.6 ms with a warm
one; the chunk's own layers: main 0.3, cover 1.3, grove 2.5 ms.

## Readings of 2026-10-11 (evening): what cheaper terrain casting gains

Branch at `3b5c3341b` plus the tool's new variants; seed 1, the spawn, noon,
1280x800, vsync off unless said, M4 MacBook Air shortly after a restart. No
other Godot and no Blender ran; the load average was 2 to 3.5.
`measure_picture_cost.gd` with `--rounds=12` and `--only` (fewer variants
over more rounds); the tool now also takes `--vsync`.

**The ground of the 25 chunks:** 1,278,000 vertices in 426,000 un-indexed
triangles, 422,239 of them in surfaces that cast. Its flat 0.25 m squares
merged freely into rectangles (T-junctions, no regard for what the shaders
read): 262,579 triangles. Merged as a mesh could carry them (only squares
whose corners the top shaders read as far from every edge, inside one 2 m
cell and one surface, each rectangle a fan that keeps its rim's points):
350,102. So the squares that can merge are 38 % of the triangles at best
and 17 % in a form without T-junctions, not two thirds: most top triangles
near an edge are band polygons. With vertices equal in every attribute
shared by an index the ground has 497,702 vertices; with equal positions
shared, 268,733.

| Variant (what the terrain casts from) | Run 1 (ms) | Run 2 (ms) | Primitives |
|---|---|---|---|
| As it is | 20.5 | 20.0 | 877,660 |
| Nothing | 16.8 | 17.4 | 211,900 |
| Its shadow walls (the medium step) | 18.0 | | 447,670 |
| A plain stand-in of its triangles | 19.6 | 19.2 | 872,590 |
| A stand-in, tops merged freely | 18.6 | 19.0 | 653,260 |
| A stand-in, tops merged cell by cell | 19.8 | 19.4 | 780,700 |
| A plain stand-in, indexed | | 18.0 | 872,580 |
| A stand-in merged freely, indexed | | 18.6 | 653,260 |
| The ground meshes themselves indexed | | 20.0 | 877,530 |

Medians of 12 interleaved rounds; a round of the stand-ins varies by about
1 ms, the rounds of "nothing" and of the walls are bimodal (about 12 to 13
and 17 to 19 ms), and one stretch of 13 s read 7.2 ms in every variant (the
window was covered).

- **Coarser tops gain at most about 1 ms** in the shadow passes (merged
  freely against the plain stand-in: -1.0 and -0.2 ms), and nothing that
  can be measured in the form a mesh without T-junctions could carry (+0.2
  and +0.2 ms). Package 8's premise (about 5 ms) does not hold.
- The terrain's own shaders cost about 0.9 ms in the shadow passes (the
  plain stand-in against "as it is": -0.9 and -0.8 ms).
- Indexing the ground meshes gains nothing (-0.1 ms). A stand-in of bare
  positions gains about 1 ms from its index.
- The terrain's casting altogether: 2.6 to 3.7 ms in these runs (5.4 ms in
  the reading of three rounds).
- **The renderer on its own thread** (`--render-thread separate`, two
  alternating runs of 8 rounds each): 20.3 and 20.7 ms against 20.5 and
  20.4 ms on the main thread. No gain; the lever left untried in package 3
  is tried.
- **With vsync on** (set by the tool, 60 Hz screen, 6 rounds): as it is
  20.2 ms, the sun's shadow off 12.6 ms, the terrain casting nothing
  18.0 ms, from walls 18.8 ms. The frames are not held to the screen's
  refresh in this window (12.6 ms), so the readings with vsync off stand
  for what a player gets here.
- The walk with vsync off (45 s): median 22.6 ms, p95 30.4, p99 36.2, worst
  82.1 (its render phase 68.5 ms with a viewport CPU time of 2.2 ms and
  nothing arriving); 44 of 1919 frames over 33 ms. A walk with vsync on was
  taken while the window was covered: no reading.

The frame hardly answers to less work for the GPU (fewer triangles in the
shadow passes, shared vertices, a smaller map, fewer splits, a smaller
picture); it answers to whole casters taken away. What bounds it is not
settled by these readings.

## Readings of 2026-10-11 (night): where a world start's time goes

Seed 1, M4 MacBook Air (warm from the evening's runs, in use beside them),
scratch scripts, nothing kept in the code.

**The timeline of one start** (10.2 s to the reveal): the call that opens
the world blocks the main thread for 1.7 to 2.6 s (headless: creating the
world object 0.5 s, its `_ready` 1.2 s, nearly all of it the spawn search
`TerrainSpots.near`, which fills the stream network's shared caches on the
main thread); then 6.5 s in which the 25 chunks are generated, four tasks
at a time, the main thread nearly idle (no job waiting, a world step of 5
to 60 ms a quarter second); then about 1 s from READY to the reveal.

**A chunk's cells** on one thread, the 25 start chunks nearest first: the
first chunk 1011 ms (the shared region caches: 6 stream regions, 42 water,
42 lava and 30 torrent traces, each trace on a fresh field), every further
chunk 6 to 19 ms. Four workers starting together each compute the same
traces.

**A generation task alone** (warm caches): 480 ms, of it the contour mesher
437 ms. **Tasks at once** (high priority): 2 take 575 ms, 4 take 748 ms
(a task 640 ms), 8 take 2656 ms (a task 2050 ms: the six efficiency cores
and contention). With the release export template: alone 388 ms, 4 at once
509 ms, 8 at once 1143 ms. The generation tasks are added at low priority,
which the pool holds to three of its ten threads. The mesher bench reads
all 25 chunks in parallel at 1.5 times the serial speed.

**What stops scaling** (400,000 operations, alone against each of four
tasks, editor and release build alike): a dictionary read by a string key
x10, a typed object's field x10 to x12, a new dictionary x9 to x10, a new
array x6.5, `str()` with a string compare x17 to x20; a dictionary read by
an int key, a packed array read and a new Vector3 scale (x1.2).

**Trials of the task count in the game** (one start each, so only their
order of size): eight low-priority tasks while loading 5.8 s of generation
(6.5 s with four), eight at high priority 11 s, four at high priority
7.9 s. Not kept: single runs on a warm machine do not settle it.


## Package 6 built, readings of 2026-10-11 (late)

Seed 1, M4 MacBook Air, headless scratch scripts; another session's game
ran beside every reading (load average 5 to 11), so only best passes and
shares are given and no reading of the thread scaling is clean.

**The mesher's profile before** (25 start chunks, overriding subclasses,
so with overhead: 508 ms a chunk against 408 plain): `_bands` 309 ms for
1,010 triangles (the walls: their look 92 ms, their collision 78 ms, 63 of
it `cliff_across`, which built two full samples a wall), the flat path
75 ms for 6,782 triangles, sampling 73 ms, the two lake passes 36 ms. Not
the lakes but the walls were the largest part.

| Step | Start chunks alone (ms a chunk, best pass) |
|---|---|
| Before | 459 |
| Samples as arrays (`81a8b8a52`) | 370 |
| Cliff levels, dry cells, tops (`80f2de708`) | 294 |
| Level bound, own top (`eb1faba6a`) | about 300 (within the noise) |

The profile after: 318 ms plain; left are the cliff relief 68 ms, the
flat path 56 ms, sampling 56 ms, the walls' collision 52 ms (its level
reads 38 ms before the bound), the band tops 29 ms. Four tasks at once
took 1.8 to 2.4 times as long each in every reading, function by function
alike, before and after: that looks like the cores (another game running),
not like one contended function. The bench's fingerprints (`843cc2a1885c6eca`,
`8fccb436733eda11`, `d5452d05b79a8978`) and those of the start chunks of
seeds 1 and 7 held after every step.

**The stream caches** (`84f3a35f0`): 223 and 225 traces and regions for
the 25 regions round the spawn of seeds 1 and 7, the same asked in order,
backwards and from eight threads; the test's run fell from 23 to 10 s.

**A start** (headless, two runs each): `open_world` held the main thread
1438 and 1545 ms before, 437 to 680 ms after (`530bed995`); the anchor
arrives about 1.5 s after the request, READY at 7.3 to 9.5 s, the reveal
0.5 s later. The call was held by two searches, not one: the world's
anchor and, in `MobDirector.configure`, the starter's spot (about 1 s
while the caches were cold). One frame of 0.6 to 0.8 s stands in every
start: the first Fadenfuchs's spawn job.

## Readings in a window, 2026-10-11 (19:30, the machine free)

Seed 1, 1280x800, vsync off, no other Godot.

**The mesher, clean:** the 25 start chunks of seeds 1 and 7 take 289 and
286 ms a chunk alone and 466 and 421 ms each with four at once (x1.5 to
x1.6; the bare mesher was 437 ms before the package).

**A start** (`f635aa67f`, one run each): with the covered world hidden,
READY after 6.7 s and the reveal after 7.2 and 7.5 s, the longest frame
while loading 34 and 252 ms (the first draw before the reveal); with the
world drawn all along, READY after 7.0 s, the reveal after 8.1 s, the
longest frame 365 ms. The first revealed frames are the same picture
(props and cover stand). `open_world` holds 230 to 410 ms. No Fadenfuchs
job of 0.6 s: that was the headless run's. One run stalled 35 s after the
reveal with 7.4 ms frames before it: its window was covered.

**The walk** (45 s): median 22.3 ms, p95 28.1, p99 31.0, worst 77.9; 11
of 1963 frames over 33 ms (19 to 41 before, 72 at the plan's start); the
streaming step peaks at 6.4 ms.

**The draw spike is not the walk's and not a spawn's.** It stands with
`--no-spawns` (72.5 ms at frame 459) and with `--stand` (58.1 ms at frame
502): about ten seconds after the tool's begin whatever the player does.
A probe standing for 25 s from the reveal on (the engine's monitors a
frame) reads frames of 57 to 113 ms at the same moments in every run
(about 0.1 s, 3.4 s and 15.1 s after the begin), in the render phase,
with one more draw call in that frame and no node added. With the
creatures' node hidden the frames at 3.4 s and 15.1 s are gone (others
remain at 0.7 s, 14.3 s and 21 s); with the player or the ambient
particles hidden they stay. So the suspects are a creature's first draw
of something (an animation's frames) at a fixed moment of its behaviour;
not settled. Beside it: texture memory stands at 1.8 GB at the reveal
and grows by about 1 MB a frame for many seconds (16 new resources a
frame: the creatures' frames arriving).

## The median frame, 2026-10-11 (20:00): the engine's timestamp queries

Seed 1, 1280x800, vsync off, the player standing (`measure_streaming.gd
-- --stand`) unless said; another session's Godot ran now and then, the
readings below were repeated and interleaved.

**Where the main thread is** (macOS `sample`, 10 s at 1 ms, the official
4.5.2 editor binary, driver "OpenGL API 4.1 Metal"): 68 to 71 % of its
time in `GLES3::Utilities::capture_timestamps_end` ->
`capture_timestamp` -> `glQueryCounter` -> `gldGetQueryInfo` ->
`GLDContextRec::flushContext` -> a semaphore wait
(AppleMetalOpenGLRenderer). No other thread is busy meanwhile: the main
thread waits for the GPU to finish the frame. Drawing itself
(`draw_viewports`) is 12 %, the physics step 8 %, the process step 7 %.
The GLES3 driver issues two timestamp queries a frame ("Internal Begin",
"Internal End") whether or not a profiler listens (the same in the 4.5
branch and in master, `drivers/gles3/storage/utilities.cpp`); Apple's
OpenGL layer over Metal answers the query by flushing the context and
waiting. So a frame is the CPU's work plus the GPU's, one after the
other, and the GPU idles while the scripts run: that is why the frame
answered to whole passes taken away and hardly to fewer triangles,
pixels or a smaller shadow map, and why its readings were bimodal.

**Without the queries** (`tools/perf/gl_noquery_shim.c`, a measuring aid
loaded with `DYLD_INSERT_LIBRARIES`; nothing else changes, the picture
is the engine's own):

| | With the queries (ms) | Without (ms) |
|---|---|---|
| Standing, median | 19.5, 19.6, 19.8 | 11.1, 10.9 |
| Standing, render phase | 16.5 | 8.8 |
| Walk, median / p95 / p99 | 22.2 / 28.0 / 31.0 | 12.5 / 16.3 / 26.0 |
| Walk, frames over 20 ms / 33 ms | 1810 / 13 of 1965 | 49 / 2 of 3554 |

About 51 -> 90 frames a second standing and 45 -> 80 walking. Without
the queries the main thread is busy half its time: 41 % waits in the
buffer swap (the GPU's pace), 24 % draws, 22 % is the process step's
scripts, 8 % the physics step. The worst frame of a walk (72 ms) stays:
the draw spike is its own matter.

**What does not help:** the project setting
`debug/settings/profiler/max_timestamp_query_elements` (set to 0 in a
linked scratch project: the queries are issued all the same, the
driver's limit is its own constant); ANGLE (`--rendering-driver
opengl3_angle`, which issues no such query): median 45.7 ms, the main
thread waits in ANGLE's Metal buffer pool in the shadow passes.

**So:** on macOS the frame's bound is not this game's but the engine's
driver. It goes with an engine built from source with the query issued
only while timestamps are captured (a change of a few lines), or with an
upstream fix; nothing in the project can switch it off. Every earlier
reading of what a part of the picture costs was taken with the wait in
place and is to be read again without it before package 7's settings
are judged.

## The open ends of package 6, closed on 2026-10-11 (evening)

Seed 1, M4 MacBook Air; another session worked in the same worktree and
ran its own Godot now and then, so the readings are repeated ones.

**The stream caches' failure path.** A real script error raised inside a
claimed region (by hand, the debug and the release build) showed that a
debug build's broken-off function hands back its typed default, an empty
dictionary, which the single flight kept as the region. `_publish` now
keeps only a read-only dictionary (`fa0886ecf`); with it the waiting
thread got through and computed the region's 16 cells in both builds.

**The particles' removal, seen in a window.** A started world holds 19
spray emitters under its chunks and the player's own particle node and
nothing else, at dawn, at night (minute 1380) and in rain; the spray by
the player emits. `test_local_emitters.gd` holds the switching.

**"The world object's first creation" was the title's unfinished
preload.** `open_world` holds the main thread 29 and 35 ms once the
title has idled for 3.5 s, and 406 to 579 ms when a script opens a world
0.8 to 1.5 s after the launch: the shared prop catalogue then loads its
textures in the call instead of finding them preloaded. A player cannot
reach "Play" that fast; nothing is changed.

**From READY to the reveal.** It was 730 ms: 536 and 555 ms for the 49
cover quadrants of the visible ring, built one a frame (a quadrant's
main-thread share is 1.3 to 2.8 ms of a 12 ms loading budget; the frame
waited for its one worker), then two warm-up frames, one of 150 ms (the
world's first draw). With four quadrants growing at once behind the
loading screen (`13322facb`, `GroundCoverQueue`) the surroundings phase
takes 177 ms (twice) and READY to the reveal about 380 ms; the cover's
fingerprint is unchanged.

**The mesher's rest** (`emit_corners` for the rock's triangles, a weight
table's total kept with it, a plain sample's level search ended at its
first field below zero): the 25 start chunks of seeds 1 and 7 take 266
and 253 ms a chunk alone (289 and 286 before) and 422 and 394 ms each
with four at once; the bench's chunks 317 and 325 ms (474 to 604 at the
package's start). Every fingerprint is equal.

**`generated_world.gd`** is at 644 lines (693): its job queue is
`WorldJobs` (`5bde55a91`). What is left above 600 is the edit rebuilds'
machinery, which other unmerged branches change.

## The timestamp queries in Godot 4.6, and on Windows (2026-10-11, late)

**Which engine runs what.** `game/project.godot` names 4.6 as its
feature version and the editor in `/Applications` is 4.6.stable
(`89cea1439`); the repository's own engine, `.tools/Godot.app`, which
every test, `tools/check.py` and every reading of this log use, is
4.5.2.stable, and only 4.5.2's export templates are installed.

**4.6 is the same.** The 4.6 branch's
`drivers/gles3/storage/utilities.cpp` issues the two queries a frame
without a condition, like 4.5 and master. Measured with the probe
project `tools/perf/query_probe` (a plain scene, 400 boxes, a shadowed
sun, 1,091 draw calls) under 4.6.stable: median 6.85 and 6.72 ms a
frame as it is, 1.38 and 1.41 ms with the measuring shim (alternating
runs); the sample shows the main thread 59.7 % of its time in
`capture_timestamps_end` -> `glQueryCounter` -> `flushContext` -> a
semaphore wait. So the wait is the engine's on macOS, whatever the game.

**Windows is not measured.** What can be said from the code and the
sample: the engine issues the same queries wherever its GLES3 driver
runs on desktop OpenGL (`is_gles_over_gl()`), which on Windows is the
native driver of the graphics card; where it falls back to ANGLE it
issues none. The wait itself sits in Apple's OpenGL layer over Metal
(`gldGetQueryInfo` flushing the context in AppleMetalOpenGLRenderer),
which Windows does not have; a desktop driver is expected to record a
timestamp query without waiting, and the engine reads the answers two
frames later. Whether a given Windows driver holds the frame is to be
read there: the probe project under the official build and under one
without the queries, median against median.


## Package 6s: the Slime's sprite sheets, built on 2026-10-11 (night)

No window reading yet but one picture (below); the window block is moved
to 2026-10-12.

**The frames, measured offline.** All 10,560 Slime frames are 96x96 RGBA
PNGs with an alpha of 0 or 255 and load as `FORMAT_RGBA8` without mipmaps
(36,864 bytes each, 389 MB for the eight folders). The figure's opaque box
is 44 / 56 / 88 px wide and 34 / 45 / 58 px high (least, median, most, the
plain form); summed it is 21 to 33 % of the frames' texels, 29 to 42 %
with 4 texels of margin a side. No frame touches its edge. Of a form's
1,320 cropped cells about 1,040 are distinct.

**The pages.** Shelves, tallest first, margin 4, no gap: one page a form
(2048 x 1770 to 2046 x 2048), two for the spikes; 9 pages, 30 to 43 % of
the frames' texels (130 MB of RGBA8), 2.8 MB of PNG beside the frames'
10.6 MB. The packer's check (every frame rebuilt from its cell, nothing
opaque within the margin of a region but its own figure) passes for all
eight.

**Headless.** `test_creature_sheets.gd`: 106 checks, every frame of every
clip and direction read from its page equal to the single frame; it fails
and names the frame when a cell's x or its place in the frame is moved by
one in a table. `test_creature_frame_loader.gd` 28, `test_slime_gaits.gd`
171 (with the sheets on and off), `test_slime_habitat.gd` 31 checks, no
failure.

**Codex** (CLI, read-only): its design read came to the same design on
its own (pages by form, a 2048 px cap, a region with a margin, the glow's
waves by the frame's own texels); it asked for a gap between cells, which
the margin of both neighbours already is (the packer checks it). Its
review of the diff found two gaps, both closed: a table that fits in
form but is another export's was taken (now refused by character,
version, variant and frame size; that the pixels are the frames' stays
the packer's and the test's proof, not a check at run time), and the
sheets were active before any window evidence (now off until the A/B
picture).

**One A/B picture** (`capture_sheet_compare.gd`'s first form; 54 slimes,
every element in six clips and facings, three size classes, 1280x800, by
day and by night): halo, glow band, core and shadows show in both; 2,732
of 1,024,000 pixels differ by day at 0.69 screen pixels a texel (31,490
by night), and two passes drawn from the sheets differ by 2,155 (37,129),
because the clocks ran on between the passes. Where both sheet passes
agree and the frames differ: 360 to 1,202 pixels, 20 to 40 of them by
more than a step of 40, single pixels and rows at texel boundaries. So nothing structural shows, and
nothing is proved: the tool now holds the clocks through all passes and
adds a layout at one screen pixel a texel.

**All kinds, estimated offline** with the packer's cells and shelves:
24,824 frames, 2,613 MB of RGBA8 as single frames, 710 MB in 56 pages
(27 %). By kind (MB before -> after): Eisschnepfe 666 -> 104 (320 px
frames), Hohlspinne 430 -> 124, Erzknacker 418 -> 94, Kiesel-Molch 205
-> 63, Glutkäfer 188 -> 81, Fadenfuchs 120 -> 54 and its juvenile 120 ->
29, Moosling 70 -> 35, the Slime's folders 46 -> 14 to 20 each.

## Package 6e: the patched engine, built and read on 2026-10-12

**The build.** Godot 4.6-stable (`89cea1439`) is cloned to `~/godot-build/godot`,
outside the repository, and built with SCons through `uvx scons` and the
Xcode command line tools (no full Xcode, no Vulkan SDK): `vulkan=no`,
`metal=yes` on arm64, `debug_symbols=no`, no LTO. The macOS editor is
arm64; the macOS export templates are universal (arm64 with Metal and
OpenGL, x86_64 with OpenGL only: the engine builds Metal for arm64 alone;
the export preset asks for `universal`); the Windows editor (x86_64, native
OpenGL, `vulkan=no d3d12=no`) is cross-built with mingw-w64. From scratch
on the M4: the editor about 15 minutes, a template 5 to 7.
`tools/perf/build_patched_godot.py` repeats it (`--check` only verifies the
source and the patches). Two patches, kept as `tools/perf/godot-4.6-*.patch`:

1. **The timestamp queries** (`drivers/gles3/storage/utilities.cpp`, `.h`).
   Every caller outside the driver already has a reader (`RENDER_TIMESTAMP`
   is guarded by `capturing_timestamps`, `RendererViewport::_draw_viewport`
   by `measure_render_time`), so only the two internal timestamps change:
   they issue their GL query while `capturing_timestamps` is set, read once
   a frame. Codex's read found two points, both built in: a timestamp
   without a query reports the GPU time of the closest queried one (else
   the frame profile's base is 0 in the frames around a switch), and the
   flag is read once per frame (it can be set from another thread).
2. **GDScript's exit cleanup** (`modules/gdscript/gdscript.cpp`), see "The
   exit leak" below.

**The probe** (`tools/perf/query_probe`, alternating, three each, median of
a frame): official 4.6.stable 6.37 / 6.45 / 6.59 ms, patched 1.94 / 1.71 /
1.62 ms (about 1,300 against 4,000 frames in 8 s). A `sample` of the
patched build's main thread holds no `glQueryCounter`; what waits is the
buffer swap.

**GPU times are 0 on macOS in any build.**
`viewport_get_measured_render_time_gpu` reads 0.000 ms with
`viewport_set_measure_render_time` on, in the official build as in the
patched one, with and without `--gpu-profile`
(`tools/perf/query_probe/profile_check.gd`); godotengine/godot#102634 says
the same ("Apple just chooses to ignore the timestamps"). So on macOS the
queries cost 60 to 70 % of a frame for a value that is always 0, and
whether the visual profiler's GPU times are unchanged while it is open can
only be read on Windows or Linux.

**The game** (seed 1, 1280x800, vsync off, the main state `23a7fb474` in a
worktree of its own; official 4.6.stable against patched, alternating):

| | Official 4.6 | Patched |
|---|---|---|
| Standing, median (ms) | 19.6 / 19.6 | 11.4 / 12.5 |
| Standing, render phase (ms) | 16.5 / 16.6 | 9.2 / 10.2 |
| Standing, frames over 20 ms | 875 / 861 of about 2,260 | 41 / 42 of about 3,700 |
| Walk (`measure_streaming.gd`), median (ms) | 22.0 / 22.6 | 14.4 to 17.3 (five runs) |
| Walk, render phase (ms) | 17.1 / 17.3 | 5.5 to 7.2 |
| Walk, frames over 20 ms | 1,680 / 1,691 of about 1,930 | 218 to 540 of about 2,500 to 2,970 |

The official build with the measuring shim walks at 14.5 and 17.8 ms: the
patch does what the shim did. The first 4.6 import of the main state
rewrote no tracked file.

**The pictures.** A capture of the start from each build shows the same
scene; they are not equal pixel by pixel, because the scene moves (cover,
trees, the portrait, creatures) and 240 frames reach another moment in each
build: 2.2 % of the pixels differ between two captures of the official
build, 5.2 % between two of the patched one, 10.9 and 13.3 % across the
builds. No difference in light, shadow or colour was seen.

**Where the walk's main thread is, patched** (`sample`, 10 s at 1 ms): busy
for 90.6 % of its time (in the official build it waited for 70 %):
GDScript 62 % (the physics step 33.6 %, the process step 30.4 %), drawing
34.7 %. The ten worker threads are busy for 5 to 27 % each; the whole game
uses about 3.5 cores of ten. Of the script time 37 points are the script VM
itself and 11 the system libraries under it (allocation, locks); engine
calls are small: ray queries 2.2 %, `ConcavePolygonShape3D` updates 2.9 %,
`AudioStreamPlayer3D.play` 1.2 %.

**Which scripts** (the engine's local profiler, `-d --profiling`, one
frame a second; it sums every thread, so the workers' generation is in it
and the total exceeds a frame). Walking, by share of the script self time:
`terrain_contour_field.gd` 17.2 % (`g`: 1,921 calls a frame),
`terrain_contour_mesher.gd` 11.2 %, `world_generation_config.gd` 6.5 %
(`valid`: 271 calls a frame), `terrain_contour_tops.gd` 4.8 %,
`chunk_coord.gd` 4.3 %, `world_contract.gd` 3.9 %; about 60 % is terrain
generation and meshing, creatures, HUD and cover hardly show. Standing:
`measure_streaming.gd` itself 30 % (its scan of 169 points a frame creates
as many `ChunkCoord`s: the tool's script phases are too high by that),
`GroundCoverTrail.flush` 20 %.

**Two changes in the game.**
- `WorldGenerationConfig.valid()` ran every check on every `get_value`
  (the generators read the config in their loops). The data is now checked
  once and made read-only (`_sealed`): 10,000 reads take 4.5 ms instead of
  66.1 ms. `tests/test_world_generation_config.gd` guards the contract
  (what is refused stays refused) and the cost (a read against a full
  check in the same run).
- The collision shapes of a chunk were sent to the physics server twice:
  `backface_collision` was set after `set_faces`, and the engine rebuilds
  the shape on that assignment (`ConcavePolygonShape3D::
  set_backface_collision_enabled`; both calls show in the sample, 88 and
  47 samples). The flag is now set first, in the four places of
  `TerrainPresenter` (floor, steps, walls, rails); the shape is the same.
  The "floor" job read 3.0 to 4.3 ms a run before and 2.2 to 3.2 ms after
  (peaks 6.6 to 9.2 against 3.7 to 5.0 ms), in runs whose machine state
  was not recorded (see the traps): take the sample's shares as the size.

**What a part of the picture costs, read again** (`measure_picture_cost.gd`,
patched, 8 rounds, the spawn, standing; "before" is the table of
2026-10-11 with the wait in place):

| Variant | Before (ms) | Patched (ms) | Gain now |
|---|---|---|---|
| As it is | 20.5 | 14.0 | |
| Sun shadow off | 11.0 | 5.2 | -8.8 |
| Nothing casts (the shadow is only read) | 12.8 | 6.1 | -8.0 |
| Terrain casts nothing | 15.1 | 6.2 | -7.9 |
| Terrain casts from walls | 18.5 | 6.5 | -7.5 |
| Terrain casts from a plain stand-in | 19.6 | 6.9 | -7.1 |
| ... a stand-in with merged tops | 18.6 | 6.6 | -7.4 |
| ... merged cell by cell | 19.8 | 6.9 | -7.1 |
| ... a plain stand-in, indexed | 18.0 | 6.6 | -7.4 |
| Ground meshes indexed | 20.0 | 13.4 | -0.7 |
| Props cast nothing | 19.0 | 13.6 | -0.4 |
| Shadow map 2048 | 20.1 | 9.5 | -4.5 |
| Shadow map 1024 | 20.3 | 7.8 | -6.2 |
| One shadow split | 20.5 | 8.8 | -5.2 |
| Terrain hidden | 14.2 | 3.5 | -10.5 |
| Props hidden | 18.9 | 13.7 | -0.3 |
| Creatures hidden | 19.8 | 14.2 | +0.2 |
| Ground cover hidden | 19.0 | 12.5 | -1.5 |
| 3D world hidden | 4.8 | 1.6 | -12.4 |
| 3D picture at half size | 21.2 | 12.0 | -2.1 |
| Window at half size | 20.0 | 11.4 | -2.6 |

With the wait gone the frame answers to the shadow map's size, its splits
and the picture's size, which it did not before. Half the frame is the
terrain in the shadow passes, and nearly all of that is the terrain's own
shaders there, not its triangles (the same triangles with a plain material:
6.9 ms). The stand-in does not cast what the shaders cast (the cutaway, the
cliff's fringe; plan, section 7): what it may replace is package 7's
question, with pictures.

**The exit leak** (`test_chunk_plans`, `test_cover_fingerprint`,
`test_elemental`: about 10,900 leaked instances at exit, their checks
passing) is the engine's. `GDScriptLanguage::finish()` walks its list of
scripts holding a reference to the current one, but drops that reference
after it has stepped to the next entry: when the drop destroys the current
script and that script held the last reference to the next one (here
`local_load_job.gd` and its base `load_job.gd`, which sits right behind
it), the loop reads a freed entry and ends; with prints in a throwaway
build it visited 65 of 288 scripts, and the 223 left kept their static
caches. Whether it happens depends on the order in which scripts were
loaded: one unused `preload` of `rift_tool.gd` (or of
`tests/capture_start.gd`, which names RiftTool) in the main loop script is
enough, and probes holding other scripts instead narrowed it to that
(nothing in the game is wrong: not the statics, not the tool's lambdas on
the world's undo, each tried and ruled out). The patch holds every script
until all are cleared; with it the three tests exit without an error line.
Codex confirmed the reading and asked for the snapshot to be taken under
the language's mutex (done). Draft for upstream:
`Documentation/upstream/godot-gdscript-finish-cleanup.md`.

**The suites under the patched 4.6** (headless): `test_stream_caches` 17,
`test_terrain_shadow_mesh` 14, `test_terrain_v6` 53, `test_world_stats` 68,
`test_world_delete` 13, `test_chunk_plans` 22, `test_cover_fingerprint` 21,
`test_elemental` 94, `test_world_generation_config` 31, `test_cliff_drops`
31, `test_player_motion` 59 checks (the last with `--fixed-fps 60`), no
failure and, with both patches, no error line at exit. The cover's
fingerprint is the one from before the game's two changes
(`4d0d2a8c897abd6b`, 13,218 tufts), and the player's motion record holds.

**Measuring traps found on the way.**
- **A sleeping display makes every window reading worthless.** With the
  display asleep macOS runs the game's main thread on the efficiency cores
  for 100 % of its frames (logical CPUs 0 to 5 on this M4; a fixed GDScript
  loop of 10,000 rounds takes 0.47 to 0.94 ms instead of 0.13, a stand
  reads 24.0 ms instead of 11.4 to 12.8), while a plain shell process may
  still run at full speed and the system's thermal pressure level
  (`notifyutil -g com.apple.system.thermalpressurelevel`) stays 0. Before a
  run: `system_profiler SPDisplaysDataType | grep "Display Asleep"`, and
  `ioreg -c IOHIDSystem | grep HIDIdleTime` for how long the user has been
  away. Several "slow" runs of this day (frames of 20 to 31 ms, script
  phases twice as long, the main thread on efficiency cores for 30 to
  70 %) were taken like that, some of them beside another session's Godot;
  what was first read into them (the heat of a fanless machine, the other
  Godot) is not established.
- With the display awake the main thread stays on the performance cores
  (0.0 to 0.5 % of its frames begin on an efficiency core), and a walk
  without the streaming tool's scan reads 12.5 to 12.8 ms for a minute
  (physics scripts 1.5 to 2.1 ms a tick, process scripts 0.8 to 1.6 ms,
  render 8.7 to 9.5 ms, 1 to 5 % of the frames over 25 ms).
- The main thread already has the highest QoS class (`0x21`, user
  interactive) when started from a shell and when opened as an app bundle;
  asking for it changes nothing (nine alternating runs). The worker pool's
  threads ask for "user initiated" (`drivers/apple/thread_apple.cpp`).
- "Vsync on" does not hold the frames to the refresh in a window (as on
  2026-10-11: 78 frames a second with it on): in its default settings
  (windowed, vsync on, `graphics/fps_cap` 0) the game renders flat out. A
  walk capped at 60 against an uncapped one is owed: its runs fell into the
  time the display slept.
- `viewport_set_measure_render_time` issues two queries a frame in the
  patched build too (2.4 % of the main thread in the walk's sample) and
  reads 0 for the GPU here.
- A shipped release template refuses `--path`; to run the project folder
  with a release engine build the template with `disable_path_overrides=no`
  (a measuring binary, not the one to ship).

**Release against editor, relative only.** The same walk with a release
engine (the template with path overrides allowed) and with the editor
binary, alternating, both taken while the display slept (so both on the
efficiency cores, no reading of what a player gets): the fixed GDScript
loop 0.19 to 0.23 ms against 0.33 to 0.36 ms, the physics scripts of the
first window 2.4 to 2.9 ms against 5.3 to 5.9 ms, the process scripts 4.7
to 5.8 ms against 7.2 to 7.4 ms, the frame 21.3 and 23.4 ms against 25.7
and 26.1 ms, the render phase the same. So scripts run 1.4 to 2 times
faster in an exported game; the reading with the display awake is owed.

**Open.** The Windows reading (the user, with the probe and the patched
Windows editor: the official build alone, then both, and the visual
profiler's GPU times); the walk capped at 60 against uncapped, the release
build against the editor, and the full screen at the display's own
resolution, all with the display awake; the two upstream issues (drafts,
not sent).

## Closeout of the session of 2026-10-12: what is verified and what is not

**Outcome.** The user's aim, set during this session, is a constant 60
frames a second as the minimum in representative play, the world streaming
in included. It is not reached and not verified: the session's overall
outcome is `FAILED_TO_MEET_FINAL_PERFORMANCE_TARGET`. That names the
target, not the work: the engine build, its two patches, the two changes
in the game and the readings below stand and are kept. No further
implementation follows in this session; the next one starts fresh from
this section, the plan and the handover chip.

**What the session was to do.** Package 6e: one patched Godot 4.6 build
for the editor, the repository's engine and the export templates; proof
by the probe, a sample, the game and a picture; the picture's costs read
again; a Windows build and an upstream draft prepared. Added by the user
on the way: the exit leak of three tests, `STATE.md`, the checks in the
hot path, what the main thread holds while walking, "use the hardware
better", and the 60 frames as the minimum.

**Built and kept.** The engine with both patches, installed (`.tools`,
`/Applications/Godot-Duskroots.app`, the macOS templates) and repeatable
(`tools/perf/build_patched_godot.py`); `f98e030a4` the generation config
sealed after one check; `7f8b5bc2a` a chunk's collision shapes sent to the
physics server once; `69aa62087` the patches, drafts, plan and log; in
`main` `a4cc1723d` (`STATE.md`). The Windows editor with the probe is
packed in `~/godot-build/out/`.

**Verified readings and their conditions.** The scenarios differ and do
not compare with each other; nor does a reading of the official 4.5.2
(every section above this day's) or of the official 4.6 compare with one
of the patched build as if the engine were the same. All: M4 MacBook Air,
macOS 27, 1280x800 windowed, vsync off (it does not bind in a window
anyway), seed 1, noon with the clock frozen, the editor binary, no other
Godot running.

| Scenario | Engine | Reading | Display |
|---|---|---|---|
| The probe project (no game), median of 8 s | official 4.6 / patched | 6.37 to 6.59 / 1.62 to 1.94 ms | not recorded, user at the machine |
| Standing at the spawn, `measure_streaming.gd -- --stand`, 45 s | official 4.6 / patched | 19.6 / 11.4 and 12.5 ms | not recorded, user at the machine |
| Walk, `measure_streaming.gd` (with its own scan), 45 s | official 4.6 / patched | 22.0 and 22.6 / 14.4 to 17.3 ms | not recorded |
| Walk without the scan (scratch tool), 32 to 60 s, four runs | patched | 12.3 to 12.8 ms; physics scripts 1.5 to 2.1, process scripts 0.8 to 1.6, render 8.7 to 9.5 ms; 1 to 5 % of the frames over 25 ms | awake (0.0 to 0.5 % of the frames on efficiency cores) |
| The picture's costs, standing, 8 rounds of 2 s a variant | patched | the table above (14.0 ms as it is) | not recorded, user at the machine |

The first two rows ran on the main state `23a7fb474`, the walk without
the scan on this branch with the game's two changes. "Patched" was the
first patch alone until 20:20; the second patch changes the exit only.

**Contaminated runs, thrown away as readings.** With the display asleep
macOS runs the game's main thread on the efficiency cores (measured
directly: 100 % of the frames, the fixed loop 0.47 to 0.94 ms instead of
0.13, a stand 24.0 ms). The runs it spoiled: the walk capped at 60
against uncapped (18:52 to 19:01, with another session's Godot beside
them as well), the release build against the editor (19:21 to 19:27), and,
with the display's state unrecorded and two regimes showing, parts of the
QoS series and of the first splits of the main thread (18:10 to 18:40).
What they are still good for: they led to the display finding, and the
release build's script speed relative to the editor's holds, both sides
having been throttled alike.

**Refuted on the way** (each by a measurement or by Codex's read of the
source): the main thread needing a higher QoS class (it has the highest,
`0x21`; nine runs showed no change); the main thread on efficiency cores
while the display is awake (0.0 to 0.5 %); the heat of the fanless machine
(the thermal pressure level stayed 0; not shown either way for long
sessions); a second Godot as the cause of the slow runs (never separated
from the sleeping display); for the exit leak: uncleared static caches, a
cycle between RiftTool and RiftToolAim, the tool's Callables on the
world's undo.

**Reverted.** Every throwaway change to the engine (prints in the exit
cleanup, a QoS switch, a sampler of the main thread's cores): the source
holds the two patches and nothing else. No change to the game was
reverted. Of the scratch binaries `~/godot-build/godot.exp` (the sampler)
and `godot.release_paths` (a release engine that takes `--path`) are kept
for the owed readings.

**Interpretations, not verified.** That a cap at 60 evens the pacing and
spares the machine; that the release build halves the script spikes in
play; that the terrain's shadow can be cast for much less with the same
picture; that a walk slows down after a minute and its physics scripts
grow (one run, 18:49, the display's state at its end unknown).

**Not tested at all.** The full screen at the display's own resolution;
Windows; sessions longer than two minutes; play started from the editor
with its debugger attached; the exported app; any play that is not the
scripted straight walk; night, weather, fights, caves, building.

**Unresolved.** Single frames of 100 to 390 ms in every walk and 1 to 5 %
of the frames over 25 ms in the clean runs; the walk's main thread busy
for 91 %, 62 points of it GDScript; physics script frames of up to 34 ms
of unknown cause; "floor" and "cover" jobs of 4 to 9 ms against a budget
of 3; the draw spike of package 5b; the game rendering flat out in a
window by default.

**Conclusions that stand against each other.** The walk reads 14.4 to
17.3 ms with the streaming tool and 12.3 to 12.8 ms without its scan: two
tools, and the display's state unknown for the first. Before this day the
frame did not answer to the shadow map's size or the picture's size; with
the patched engine it does. The older note of "bimodal" readings from
"GPU clock states" may have been the sleeping display in part. The gain
of the collision change was read in runs of unequal state.

**Risks in the architecture.** The share of GDScript on the main thread
grows with what the world holds; the main-thread jobs have a budget but no
limit for one job; the terrain's shaders run in every shadow pass; the
engine is now built by us (a rebuild with every Godot release until the
two reports are taken upstream; only macOS templates exist for 4.6);
there is no check of the frame during development, by the user's rule.

**Package 7.** Nothing of it is built. Done for it: the picture's costs
read again with the patched engine, and the findings that the frame now
answers to its settings and that the game is not held to the refresh.
Open: the three readings (capped at 60 against uncapped, release against
editor, full screen), the terrain's shadow cost with pictures, then the
settings.

**Why the aim stays unverified.** The clean readings cover a scripted
straight walk of at most a minute in a small window with the editor
binary; they show late frames and spikes; nothing was read capped, in full
screen, in a release build with the display awake, over a long session or
on Windows. A median of 12.5 ms is not a minimum of 60 frames a second.

## Package 7's readings in a window, 2026-10-12 (evening): the full screen, the cap, the release build, the heat

**State read.** The user's word that evening: the readings are taken on the
real, current game. `main` (`a4cc1723d`) was merged into the branch
(`fe278663b`; one conflict, `CLAUDE.md`'s command list, both sides kept);
after an import the suites of the modules both sides touched pass:
`test_world_generation_config` 31, `test_terrain_shadow_mesh` 14,
`test_hollows` 66, `test_tunnel_bodies` 35, `test_player_motion` 59
(`--fixed-fps 60`), `test_stream_caches` 17, `test_chunk_plans` 22,
`test_cover_fingerprint` 21 checks (the fingerprint unchanged).

**Tools.** `tests/measure_play.gd` replaces the scratch tool of the closeout:
a walk or a stand in the window state a player has (window mode, monitor,
cap, vsync and shadow step applied through the game's own settings
adapters), one row a frame, and at the end frames a second (mean, 1 % low,
minimum), the frame's median, p95, p99 and maximum, the shares over one and
two 60 Hz refreshes, the phases, the streaming step with its slowest job,
memory and the yardstick. `tools/perf/play/run_play.sh` runs one reading
(the display's and the session's state checked first, the thermal pressure
level awaited at 0, samples every 5 s), `reduce_log.py` prints its windows,
`account.py` the frame's accounting from the rows. The logs and rows of this
evening are kept in `~/godot-build/readings/2026-10-12-evening/`.

**Conditions of every row below.** M4 MacBook Air, 16 GB, macOS 27, on AC
power; two screens: an external 1920x1080 monitor at 60 Hz (the main screen,
1x) and the built-in display in a scaled mode ("looks like 1470x956", 2x);
seed 1, noon with the clock frozen, the scripted walk (the body slid at
3.9 m/s along one line, its physics held), vsync off (read back 0); the
display awake, the session unlocked, the user away from the machine (idle
time in each log), no other Godot; each run started at thermal pressure
level 0 plus 40 s. Level 0 is not a cold machine: the runs followed one
another for an hour, so later runs started warmer. "Editor" is the
repository's `.tools` build (`4.6.stable.custom_build.89cea1439`), "sampler"
`~/godot-build/godot.exp` (the same source printing the main thread's
cores), "release" `~/godot-build/godot.release_paths`.

**How the user plays** (their `settings.cfg`, read only): exclusive full
screen on monitor 0, vsync off, no cap, terrain shadows "efficient". Every
reading before this evening was a 1280x800 window with the step "full".

**The picture's size.** On macOS the engine draws every window at the
largest backing scale of all attached screens
(`platform/macos/display_server_macos.mm`: `layer.contentsScale =
screen_get_max_scale()`). With the built-in display attached the external
1x monitor counts as 3840x2160, and the full screen there is drawn at
3456x2160 (16:10 inside it): 7.5 megapixels for a panel of 2.1. The built-in
display's full screen is 2940x1837, 5.4 megapixels for a panel of 4.3.

**Walks of 60 s, uncapped, editor** (in this order; each from level 0):

| Case | Picture | Shadows | Frames/s | Median (ms) | Over 16.67 ms | Over 33.33 ms | 1 % low | Render phase (ms) |
|---|---|---|---|---|---|---|---|---|
| Window | 1280x800 | full | 76.7 | 13.01 | 3.6 % | 0.17 % | 31.2 | 9.57 |
| Full screen, external | 3456x2160 | full | 37.3 | 27.04 | 96.2 % | 2.72 % | 16.2 | 21.24 |
| Full screen, built-in | 2940x1837 | full | 43.5 | 22.78 | 94.1 % | 2.84 % | 15.4 | 17.42 |
| Full screen, external (the user's) | 3456x2160 | efficient | 52.7 | 18.77 | 84.4 % | 1.52 % | 23.6 | 13.59 |
| ... 3D picture at half size | 1728x1080 in 3456x2160 | full | 54.2 | 18.04 | 86.0 % | 1.81 % | 14.4 | 14.07 |
| ... 3D picture at half size | 1728x1080 in 3456x2160 | efficient | 94.5 | 10.44 | 2.8 % | 0.21 % | 30.3 | 6.63 |
| Full screen, built-in, 3D at half size | 1470x919 in 2940x1837 | full | 60.8 | 16.30 | 34.8 % | 0.96 % | 22.3 | 12.58 |

The window on the merged state reads as the branch did before it (13.0 ms
against 12.3 to 12.8): what `main` brought costs nothing measurable there.
The half size is a trial for the cost only (`scaling_3d_scale`; the engine
scales up with a linear filter): on the external monitor it is the panel's
own pixels.

**Walks of 180 s, in the order taken:**

| Run | Case | Frames/s, first / last 30 s | Whole run: frames/s, 1 % low | Busy part over 16.67 / 33.33 ms | Thermal level 1 from, 2 from |
|---|---|---|---|---|---|
| L1 | window, uncapped, sampler | 77.1 / 48.2 | 63.5, 21.5 | 30.3 % / 0.94 % | 57 s, 72 s |
| L2 | window, cap 60, sampler | 60.0 / 49.7 | 57.1, 24.1 | 19.7 % / 0.77 % | 77 s, 97 s |
| L5 | full screen external, efficient, uncapped, editor (the user's settings) | 53.4 / 37.3 | 42.6, 14.4 | 89.6 % / 8.51 % | 42 s, 52 s |
| L6 | the same with the 3D picture at half size and cap 60, editor | 59.5 / 57.6 | 59.2, 25.3 | 5.2 % / 0.25 % | 86 s, 121 s |
| L3 | window, uncapped, release | 76.9 / 52.9 | 67.6, 22.6 | 18.8 % / 0.94 % | 59 s, 74 s |
| L4 | window, cap 60, release | 59.8 / 54.7 | 58.5, 25.4 | 10.8 % / 0.52 % | 80 s, 100 s |

"Busy part" is the frame without its idle end, where a cap sleeps: under a
cap the frame itself is 16.67 ms by construction, so half the frames are
"over" it by the cap's own jitter (p99 of 18.6 to 20.8 ms while it holds).
A run of the old branch state taken before the merge with the user at the
machine (A1, window, uncapped, editor) fell the same way, 76.8 to 50.7
frames a second; it is not a row here.

**The frame's accounting** (L1, means of 30 s; the phases follow one another
and add up to the mean frame, which medians do not):

| Window | Frame (ms) | Physics scripts | Process scripts | Flush | Render phase | Ticks a frame | Yardstick (factor) | Physics scripts a tick at first speed |
|---|---|---|---|---|---|---|---|---|
| 0-30 s | 12.97 | 1.64 | 1.87 | 0.36 | 8.96 | 0.78 | 0.146 (1.00) | 2.10 |
| 90-120 s | 17.11 | 5.81 | 3.08 | 0.62 | 7.37 | 1.03 | 0.270 (1.85) | 3.06 |
| 150-180 s | 20.73 | 7.73 | 6.38 | 0.89 | 5.44 | 1.24 | 0.343 (2.35) | 2.64 |

The physics scripts' growth by 4.7 is three factors that multiply out: the
core 2.35 times slower, 1.59 times the physics ticks a frame (the frame rate
fell), and 1.26 times the work a tick. Under the cap, with the core hardly
slower yet, a tick's scripts went from 2.15 to 3.7 ms within 120 s (L2):
the work grows along the walk on its own. The render phase is the main
thread's time from the draw's begin to its end with the buffer swap:
submitting, and waiting when the GPU is behind (9.6 ms uncapped, 2.5 ms for
the same scene under the cap); it is not the GPU's time.

**Verified.**
- In both full screens the game is under 60 frames a second from the first
  cold minute, with the step "full" (37 and 44) and with the user's own
  settings (53).
- The picture's size and the terrain's shadow are the two largest parts
  there: on the external monitor the half-size 3D picture saves 9.0 ms (full)
  and 8.3 ms (efficient), the step efficient 8.3 ms at full size and 7.6 ms
  at half size; both together 27.0 to 10.4 ms.
- No walk of 180 s holds its frame rate. The thermal pressure level reaches
  2 within 52 to 121 s in every one, the yardstick then reads 1.5 to 3.2
  times its first value, and the frame rate falls: uncapped in the window
  to 48 (editor) and 53 (release), capped to 50 and 55, with the user's
  settings in the full screen to 33 to 40.
- While the yardstick doubled in L1 the main thread's frames began on
  performance cores (0 to 2 % on efficiency cores for 120 s, 5 to 16 %
  after): the performance cores themselves ran slower.
- A cap at 60 holds 60 for 90 to 105 s in the window (the frame's work 6 to
  7 ms, 9 to 10.5 ms idle a frame) and delays level 2 by about 25 s; it does
  not prevent it, and the last 30 s read like the uncapped run's. The
  physics scripts a tick are the same with and without it (2.15 against
  2.10 ms); the yardstick reads 8 to 20 % slower under it.
- Release against editor, both from the first window: the yardstick 0.102
  against 0.146 ms, the physics scripts a tick 1.70 against 2.10 ms, the
  process scripts 1.52 against 1.87 ms a frame; the frame the same while
  the GPU bounds it (13.0 ms).
- In the last 30 s of the uncapped window run the scripts are 14.1 of
  20.7 ms (editor) and 10.6 of 18.9 ms (release) of the mean frame.

**Likely, not proven.** That heat is what slows the cores: the level and
the yardstick move together, and nothing else was varied. Which part heats
the machine is open: the drawing, the main thread, or the generation tasks
on the worker pool. One sample during L4 read the GPU 87 % utilised and the
process on 1.5 cores.

**Corrected.** The closeout's "the heat of the fanless machine: refuted"
holds only for its runs of a minute; the readings of 12.3 to 12.8 ms were
the first, cool minute of a small window.

**Not read yet** (the user paused the window at 22:20; tomorrow): a stand of
180 s (the drawing alone), the walk over ground already generated
(`--pace=8`), the walk with nothing drawn (`--no-3d`: the camera's cull
mask and the sun's shadow, no node hidden), each with the GPU's utilisation
and the threads' CPU time sampled; `sudo powermetrics` beside them, started
by the user (watts and core frequencies); whether vsync binds in a window
and in each full screen; the walk by real input (`--input`: these walks hold
the player's physics); the shadow trials below.

**Prepared for the terrain's shadow** (`measure_picture_cost.gd`, unrun):
every terrain shader discards through the housing cutaway as its first
statement, so the engine cannot use its shared shadow material for the
ground and runs the shaders' fragment stage in all four splits of the sun's
shadow. Two trials leave the discard out of the shadow passes alone
(`IN_SHADOW_PASS`, a compile-time constant in the GL renderer): the cutaway's,
and the cutaway's with the cliff fringe's; `--pictures=<folder>` saves every
variant with the clocks stopped and counts the pixels that differ from "as
it is".

### The pause of 2026-10-12 (22:20): what the next reading starts from

The user paused the measuring window; nothing ran after L4, no process of
this work was left running, the worktree is clean, and neither settings
file was written (the tool applies its options through the adapters and
stores nothing; the player's `settings.cfg` and the test runs' are as they
were on 2026-10-11). An outside technical review the user passed on that
evening is taken in below as hypotheses to check, not as findings.

**The frame's accounting model, final** (it replaces every sum of phase
medians; one such sum in the session's chat, "6.5 + 5.9 + 4.8 = 18.4 ms" for
the last window of an uncapped run, was wrong twice: the medians add up to
17.2, and they are not the frame, whose mean there was 20.73 ms):
- `FramePhases` stamps six spans on the main thread that follow one another
  and cover the time between two `process_frame` signals: physics scripts,
  physics server, process scripts, flush, render, idle. Their means over a
  window add up to the mean frame (`account.py` prints the sum beside it).
- All six are main-thread wall time: work or waiting. None is the GPU's
  time, which is not measured (the GL renderer reports none on macOS). The
  render phase holds the draw calls' submission and the buffer swap, where
  the main thread waits when the GPU is behind.
- The physics spans are summed over the ticks of the frame. A tick is
  1/60 s of game time, so a frame of 20 ms carries 1.2 ticks on average and
  a frame of 13 ms 0.78: the physics scripts a frame grow when the frame
  rate falls, at the same work a tick. The rows of 2026-10-12 hold no tick
  count; their ticks are taken as 60 a second. From now on the tool writes
  the count (`ticks`).
- "At first speed" divides a script time by the yardstick's factor against
  the run's first window. It assumes that the game's scripts slow down as
  the yardstick's integer loop does, which is not checked.
- So "work a tick x slower core x ticks a frame" is a model that reproduces
  the measured means (2.64 x 2.35 x 1.24 = 7.7 ms for L1's last window); its
  factors are estimates under the two assumptions above.

**The yardstick's factors and their source.** By windows of 15 s, L1 read
0.137 ms at 0 to 15 s, 0.283 at 105 to 120 s (2.07 times) and 0.340 to
0.399 from 120 s on (2.5 to 2.9 times). The accounting table's factors are
medians of 30 s against the first 30 s (0.146): 1.85 at 90 to 120 s, 2.70
at 120 to 150 s, 2.35 at 150 to 180 s. No frequency of a core and no watt is
measured: any power budget of the machine is an assumption until
`powermetrics` is read.

**Medians beside the means** (L1, windows of 15 s: 0 to 15 s / 105 to 120 s /
165 to 180 s): the frame 13.07 / 16.77 / 19.21 ms; physics scripts 1.56 /
5.11 / 6.19; process scripts 0.85 / 3.05 / 5.88; render 9.98 / 6.21 / 4.91.
The process scripts carry spikes the medians hide: over the whole run their
median is 2.31 ms, their p99 12.78 ms, their slowest frame 29.1 ms (physics
scripts 3.91 / 17.55 / 37.9).

**Release against editor, exactly.** Compared: L3 with L1 (uncapped) and L4
with L2 (capped), all in the 1280x800 window, full shadows, valid
conditions. First 30 s: the yardstick 1.43 times faster (0.102 against
0.146 ms), the physics scripts a tick 1.24 times (1.70 against 2.10 ms), the
process scripts a frame 1.23 times (1.52 against 1.87 ms); in the last 30 s
both scripts together 1.34 times (10.6 against 14.1 ms a frame). The frame
is the same while the GPU bounds it. No release run exists in a full
screen or with the half-size picture.

**The GPU.** One sample during L4 read 87 % "Device Utilization"
(`ioreg`, the whole device, not this process) and the process on 1.5 cores.
It says the GPU was busy under the cap in that second; it is not its share
of the heat or of the frame.

**The tools and what is not validated.**
- In the repository: `game/tests/measure_play.gd`,
  `tools/perf/play/run_play.sh`, `reduce_log.py`, `account.py`
  (`eff5e7fd7`). Outside it: `~/godot-build/godot.exp` (the sampler build),
  `~/godot-build/godot.release_paths` (the release template that takes
  `--path`), `~/godot-build/readings/2026-10-12-evening/` (40 files: every
  log and row of the evening, the series scripts as they ran),
  `~/godot-build/readings/series_t.sh` (the next series, unrun),
  `~/godot-build/probes/measure_windows.gd` (the closeout's scratch tool,
  superseded, kept).
- The evening's runs were taken with an earlier form of the run script
  (thermal level only, every 5 s). The repository's form also samples the
  GPU's utilisation and the threads' CPU time; **it has not run in a window
  yet.** Its thread reading rests on two things seen once and not proven:
  that the first thread `ps -M` lists is the main thread, and that the
  worker pool's threads show priority `37T` (seen in one windowed release
  run; in a headless run every thread showed `31T` and the workers' sum read
  0). The pool's threads also grow the ground cover and build shadow walls
  and creature libraries, so their time is not chunk generation alone. It
  uses differences of cumulative CPU time, never the instantaneous share.
  Check both against a `sample` of the process in the first run before any
  number of it is used.
- Added to `measure_play.gd` after the last reading and run headless only:
  `--pace`, `--no-3d` (the camera's cull mask and the sun's shadow; no node
  hidden, since creature and contact scripts ask `is_visible_in_tree()`),
  the tick count, and the chunk tracking (tasks in flight, a task's own
  time, the way from a request to resident ground). A generation task's
  time (`out.ms`, the earlier "260 to 500 ms a chunk") is wall time on its
  worker, not CPU time.

**Inventory of the readings** (logs and rows in
`~/godot-build/readings/2026-10-12-evening/` under the label):

| ID | Configuration | State | Usable | Question | Again? |
|---|---|---|---|---|---|
| p0_probe | window, uncapped, editor, 12 s | complete | as a check of the tool only | does the tool run | no |
| a1_uncapped_editor | window, uncapped, editor, 180 s, the branch before the merge, the user at the machine | complete | no (old state, user active); it shows the same fall | the sustained walk | no (L1) |
| b1_uncapped_release | window, uncapped, release, the branch before the merge | interrupted at its start | no | release against editor | no (L3) |
| q1_window | window, uncapped, editor, 60 s | complete | yes | the merged state against before | no |
| q2_full_external | full screen external, full shadows | complete | yes | what the full screen costs | no |
| q3_full_builtin | full screen built-in, full shadows | complete | yes | the same on the built-in display | no |
| q4_full_external_efficient | full screen external, efficient | complete | yes | the user's own settings, cold | no |
| s1_full_external_half | q2 with the 3D picture at half size | complete | yes, for the cost | what the picture's size costs | no |
| s2_full_external_half_efficient | q4 with the 3D picture at half size | complete | yes, for the cost | both parts together | no |
| s3_full_builtin_half | q3 with the 3D picture at half size | complete | yes, for the cost | the same on the built-in display | no |
| l1_window_uncapped_exp | window, uncapped, sampler, 180 s | complete | yes | does a walk hold; where the main thread runs | no |
| l2_window_cap60_exp | window, cap 60, sampler, 180 s | complete | yes | what the cap changes | as T3, with the samples |
| l5_full_external_user | full screen external, efficient, uncapped, editor, 180 s | complete | yes | what the user gets over minutes | no |
| l6_full_external_half_cap60 | l5 with the half-size picture and cap 60 | complete | yes | the candidate, sustained | after each change |
| l3_window_uncapped_release | window, uncapped, release, 180 s | complete | yes | release against editor | no |
| l4_window_cap60_release | window, cap 60, release, 180 s | complete | yes | the capped release build | after each change (the acceptance run of the window) |
| t1_stand_cap60 | window, cap 60, a stand, 180 s | not taken | | the drawing's load alone | take |
| t2_pace_cap60 | window, cap 60, `--pace=8` | not taken | | a walk without new chunks | take |
| t3_walk_cap60 | window, cap 60, the walk | not taken (L2 without the samples) | | the walk with generation, beside T2 | take |
| t4_walk_cap60_no3d | window, cap 60, `--no-3d` | not taken | | scripts, streaming and generation alone | take |
| v1 to v3 | stands of 25 s with vsync on: window, each full screen | not taken | | does vsync bind | take |
| powermetrics | beside T1 to T4, started by the user | not taken | | watts and core frequencies | take |
| picture cost trials | `measure_picture_cost.gd -- --only=cutaway --pictures=<folder>` | not taken | | is the discard the shadow passes' cost; is the picture the same | take |
| input walk | `measure_play.gd -- --input` | not taken | | the player's own physics and input in the frame | take |

No release run and no run by real input exists in a full screen: the
acceptance reading of the aim (the exported game, the user's full screen,
real play, over minutes) is still to be defined with the user and taken.

## Readings in a window, 2026-10-13: where the heat comes from, the shadow passes' discard, the scripts by function

**State read.** Branch `feature/perf-streaming` at `58cd8b247`, the engine
`4.6.stable.custom_build.89cea1439`, nothing built since the pause. The user
gave a window of 60 to 75 minutes and started
`sudo powermetrics --samplers cpu_power,gpu_power,thermal -i 5000` beside it
(`~/godot-build/readings/powermetrics.log`: the watts of the CPU and of the
GPU, every core's frequency and residency, the thermal pressure, every 5 s,
for the whole machine). Logs, rows and the series scripts as they ran:
`~/godot-build/readings/2026-10-13/`.

**Conditions of every row below.** M4 MacBook Air, 16 GB, macOS 27, booted
at 09:59, on AC power; the two screens of 2026-10-12, but the built-in
display is the primary one today: Godot numbers it 0 and the external 1080p
monitor 1 (the other way round the day before), so every run names its
screen and the window runs are put on the external monitor (`--screen=1`)
as the day before's were. Seed 1, noon with the clock frozen, the scripted
walk unless said, vsync off unless said, the display awake, the session
unlocked, no other Godot; each run started at thermal pressure level 0 plus
40 s. Level 0 is not a cold machine: the input walk and the two release
runs each began within two minutes of a run that had ended at level 2. The
user's last input was logged every 5 s (`hid.log`): nobody touched the
machine during t3, t4, p2 and v3; in the other runs there was input for some
seconds (t2 for a minute, t5 in its first minute, r2 for most of it, t1's
last 30 s with another load beside the game: 7.9 W of CPU against 1.1 to
3.6 W before). The frame's values are the game's own either way; the watts
are the machine's.

**Tools added.** `tools/perf/play/power.py` (the powermetrics log beside a
reading: watts, busy cores and their frequency per cluster, the GPU, per
window), `sample_tree.py` (a `sample` file reduced to one thread's tree or
its functions by own time), `profile.py` and `measure_play.gd --profile=<n>`
with `DUSK_ENGINE_ARGS=-d` in `run_play.sh` (the engine's own script
profiler in windows of n seconds: every GDScript function's own and total
time and its calls, with a count of the nodes processed by script), a third
shadow trial in `measure_picture_cost.gd` (the cutaway's discard kept in the
shadow passes behind a uniform that is off).

**The run script's thread sampling is validated** (probe `p1_probe`, a
`sample` of 5 s beside two `ps -M`): `sample` lists the main thread first
and ten threads named "WorkerThread 0" to "9"; `ps -M` lists the main thread
first (priority 47T, by far the most CPU time) and exactly ten threads at 37T
that use CPU time (two more at 37T used none; the audio thread reads 97R).
So `cpu_main` and `cpu_workers` are what they say. The pool's threads also
grow cover and build shadow walls: their time is not generation alone.
`ioreg`'s "Device Utilization %" is the GPU's busy share at whatever
frequency it runs: it read 82 to 91 % in every drawn run, at 656 MHz and
1.5 W as at 1434 MHz and 6.0 W. It says nothing without the frequency; use
the power log.

**Series T: which part heats the machine** (the 1280x800 window on the
external monitor, capped at 60, the editor build, terrain shadows full
unless said, 180 s each):

| Run | The game's cores: main / workers | CPU (W) | GPU (W; active at) | P cluster: busy cores at | Level 1 / 2 from | Frames/s, first / last 30 s |
|---|---|---|---|---|---|---|
| t1, a stand | 0.32 / 0.02 | 3.1 | 4.5; 97 % at 1281 MHz | 1.04 at 3510 MHz | never | 60.0 / 60.0 |
| t2, the walk over ground already generated (`--pace=8`) | 0.35 / 0.02 | 1.8 | 4.6; 97 % at 1272 MHz | 0.75 at 3232 MHz | never | 60.0 / 60.0 |
| t3, the walk | 0.54 / 0.93 (first 90 s: 0.46 / 0.69) | 4.5 | 6.0; 96 % at 1434 MHz | 1.36 at 3733 MHz falling to 2.47 at 2192 MHz | 118 s / 138 s | 60.0 / 58.2 |
| t4, the walk with nothing drawn (`--no-3d`) | 0.36 / 0.66 | 4.4 | 0.1 | 1.15 at 3889 MHz | never | 60.0 / 60.0 |
| t5, the walk with the step "efficient" | 0.45 / 0.73 | 5.6 | 1.5; 91 % at 656 MHz | 1.47 at 3823 MHz | 159 s / never | 59.9 / 59.9 |

- VERIFIED. What the earlier log called "the cores run slower" is the
  machine lowering the performance cluster's frequency under thermal
  pressure: in t3 from 3.7 to 2.2 GHz while the busy cores went from 1.4 to
  2.5 (the same work needs more core time), and in the input walk and the
  release runs below down to 1.2 to 1.6 GHz.
- VERIFIED for these runs. Within 180 s the pressure level stays 0 while
  the game stands or walks over ground it already has (t1, t2: the whole
  game without generation, 6.4 W for the machine) and while it walks with
  nothing drawn (t4: 4.5 W); the walk that is drawn reaches level 2 after
  138 s (t3: 10.5 W). With the terrain's shadow at the step efficient the
  same walk reads 59.8 to 60.0 frames a second in every window of 15 s and
  reaches level 1 after 159 s (t5: 7.1 W). Those are means: t5's slowest
  1 % of frames are 39.0 frames a second (9 frames over 33 ms, the slowest
  92 ms), so it is not a held minimum of 60.
- The walk reads 2.7 W of CPU and 1.4 W of GPU more than the stand and
  the paced walk (the machine's watts, other processes in them; the scenes
  differ, so this is how the runs compare, not a split by part). In the
  walk the worker pool is busy with 0.5 to 1.1 cores at 3.7 to 3.9 GHz
  and the main thread with 0.1 to 0.25 of a core more than standing.
- VERIFIED. The GPU is busy 96 to 97 % of the time at a cap of 60 in the
  small window with full shadows, at 87 to 98 % of its top frequency
  (1470 MHz): the picture leaves it no room there.
- VERIFIED as a relation across the runs, LIKELY as its cause. The physics
  scripts of a tick go with the creatures alive, at 0.116 to 0.133 ms a
  creature and tick while the cores run at full speed: 10 creatures and
  1.2 to 1.5 ms in the stand, 13 and 1.6 to 1.8 ms in the paced walk, 15.5
  rising to 29.3 creatures and 1.8 to 3.9 ms in the walk (the same numbers
  of creatures as in L2 the day before: the world is the same). The
  profile below carries it: the creatures' own callbacks are 2.0 of the
  physics scripts' milliseconds in its first window. This is the "work of
  a tick that grows along a walk on its own".
- The yardstick under a cap reads the frequency the system chose for a
  lightly used cluster, not heat alone: 0.20 ms in t1 and t2 at level 0
  with the cluster at 3.0 to 3.5 GHz, 0.15 ms at 3.8 GHz. Use the cluster's
  frequency from the power log beside it.

**The terrain's shadow** (`c1_shadow_trials`: `measure_picture_cost.gd`, the
1280x800 window, a stand at the spawn, uncapped, shadows full, medians of 8
interleaved rounds; then a picture of each variant with the clocks stopped,
compared with "as it is", which taken a second time at the end differs in 0
pixels):

| Variant | Frame (ms) | Against as it is | Pixels that differ, of 1,024,000 |
|---|---|---|---|
| As it is | 11.8 | | 0 |
| Terrain casts nothing | 4.5 | -7.2 | 65,828 |
| Terrain casts from walls (the step efficient) | 4.8 | -7.0 | 18,012 |
| Terrain casts from a plain stand-in | 5.3 | -6.5 | 2,667 |
| Terrain shaders, the cutaway's discard left out of the shadow passes | 5.5 | -6.3 | 22 |
| ... and the cliff fringe's discard too | 5.3 | -6.4 | 189 |
| ... the cutaway's discard kept there behind a uniform that is off | 10.9 | -0.9 | 22 |

- VERIFIED. The cutaway's `discard` in the terrain shaders' shadow program
  costs 6.3 of 11.8 ms of the frame. It is the discard being in the program
  that costs, not its test: behind a uniform that is off, where no fragment
  reaches it, it still costs 5.4 ms.
- The 22 pixels are one spot of 8 by 9 pixels of grass beside a tree trunk
  (537 to 544, 777 to 785), the same in the variant behind the switch, which
  cannot change a shadow: LIKELY the trial's override materials (another
  drawing order at a tie of depth), not the shadow. Without the fringe's
  discard 189 pixels differ, along cliff edges, for 0.2 ms: the fringe
  stays.

**The scripts by function** (`p2_walk_cap60_profile`, the walk capped at 60
with the engine's script profiler in windows of 30 s; a profiled run is
slower and reached level 2 after 133 s, so shares are read from its first
window, and a function that ran on a worker when a window closed can read
nonsense: `profile.py` drops what lies beyond the window, and the second
window's mesher values are unusable):
- The generation side (the contour field and mesher, the generator, relief,
  streams, the prop plan, the cover's growth) is 6.4 ms of own time a frame
  in the first 30 s, 0.39 of a core; everything else 3.1 ms.
- A chunk's generation is about 240 ms of GDScript own time, spread wide:
  `TerrainContourField` 67 ms (its `g` alone 34 ms in 54,700 calls a chunk),
  `TerrainContourMesher` 43, `TerrainContourTops` 18, the generator 15, the
  walls 13, the relief 11, `ChunkCoord` 10 (6,500 `create` and 10,000 `key`
  calls a chunk) with `WorldContract.token` 5, the lake 9. No single
  function is more than 14 %.
- The entry points, total time a frame in the first window:
  `SlimeBrain._physics_process` 0.95 ms and `SlimeMotion._physics_process`
  0.42 (up to 14 slimes), `Moosling._physics_process` 0.56 (4),
  `GeneratedWorld._process` 0.80 (the streaming step),
  `GroundCoverField._process` 0.29, `ModeWheelHud._draw` 0.23 (drawn again
  every frame), `BaseController._process` 0.17.
- A creature's tick is many small world queries: in that window, a frame,
  61 `MobFooting._ray` (physics rays), 157 `WorldGround.liquid_at`, 61
  `hollow_at`, 39 `WorldGait._bed`, 30 `ActorContact.ground_y`, for 12
  creatures.
- A `sample` of the main thread in the probe (5 s of a capped walk): 34 %
  asleep in the cap, 26 % in the draw (4 % of it the buffer swap), 21 % in
  the physics callbacks, 18 % in the frame callbacks; under the callbacks no
  engine function stands out (the script VM's own call, variants, small
  allocations).

**The walk by real input** (`i1_input_cap60`, the player's own physics and
held directions, window, cap 60, shadows full; 186 chunks in 180 s, 357 m):
level 1 after about 55 s and level 2 after 70 s (it began on a hot machine),
60 frames a second until then, 47 to 55 from 105 s on, the performance
cluster at 1.6 GHz by the end. Under the pressure level "Heavy" the machine
allowed the game 1.7 W of CPU and 4.1 W of GPU.

**The release build in the user's full screen** (external monitor, drawn at
3456x2160, the step efficient, capped at 60, 180 s each):

| Run | Frames/s, first / last 30 s | Whole run: frames/s, 1 % low | GPU (W), first / last 30 s | CPU (W), first / last 30 s | Level 1 / 2 from |
|---|---|---|---|---|---|
| r1, as the user plays | 51.7 / 32.3 | 40.7, 12.4 | 13.4 at 1469 MHz / 4.0 | 3.3 / 1.0 | 40 s / 45 s |
| r2, the 3D picture at half size (1728x1080) | 58.5 / 52.0 | 56.6, 17.8 | 4.0 at 1212 MHz / 2.8 | 4.0 / 1.7 | 55 s / 80 s |

- VERIFIED. In the user's own full screen the GPU is the heat: 13.4 W, flat
  out, for a picture of 7.5 megapixels on a panel of 2.1, and the frame is
  bound by it from the first second (render phase 13.8 to 16.7 ms, 48 to 55
  frames a second cold). Level 2 comes after 45 s; then the system holds the
  GPU at 4 to 6 W and the CPU at 1.0 to 1.4 W, and in the last 30 s it ran
  the work on the efficiency cores (5.2 of them busy, 0.25 of a performance
  core).
- With the 3D picture at half size the GPU needs 4.0 to 5.4 W and the run
  reads 58 to 60 for 90 s (means of 15 s; its slowest 1 % of frames are
  17.8 frames a second over the whole run); it began 85 s after r1 had
  ended at level 2 and reached level 2 after 80 s.
- Stands of 40 s in that full screen, capped at 60, the editor build, the
  step efficient (series X): with nothing of the 3D world drawn the GPU
  draws 0.5 W (55 % active at 338 MHz), with the 3D picture at half size
  4.8 W (95 % at 1110 MHz), as it is 13.5 W (flat out at 1468 MHz, 55
  frames a second). The surface of 7.5 megapixels and the HUD are not the
  cost; the 3D picture is, by its pixels.

**Vsync** (stands of 25 s, uncapped, vsync on and read back as on): the
window 85.8 frames a second, so it does not bind there (VERIFIED again);
the external full screen 40.6 (a median of 24.5 ms) and the built-in one
48.2 (20.4 ms): slower than a refresh, and not held to two refreshes.

**What the machine carries is not read yet.** What the runs show: 6.4 W
for 180 s without a pressure level (t1, t2), 7.1 W to level 1 after 159 s
(t5), 10.5 W to level 2 after 138 s (t3), 16.7 W to level 2 after 45 s
(r1); and at "Heavy" the machine drew 5 to 6 W in all (i1, r1, r2), which
is what the game still got after it had been slowed, not what the machine
carries for good. UNVERIFIED: the power at which a session of ten minutes
and more stays at 60; no run was longer than 180 s. It needs walks of 10
to 20 minutes by real input in the release build, at fixed screen and
picture size, at several loads, with the frame's lows, the chunks' way to
resident ground, the watts, the frequencies and the pressure level beside
them.

**The frames that fall out of the mean.** Every drawn run holds single
frames of 80 to 92 ms, one or two in the first 30 s of a stand (t1, t2)
and one about every 30 to 45 s of a walk (t5: in five of its twelve
windows), in the render phase (its slowest frame 78 to 83 ms in t1 to t3);
the streaming step is over its budget of 3 ms in 10 to 16 % of a walk's
frames (the cover's job is its slowest in about 2,000 of 10,800). They are
why a run at "60.0" has a 1 % low of 33 to 50. Not looked at on this day;
the draw spikes are the plan's open point of the same name.

**Inventory, added to the pause's table.** Taken and usable: t1 (its last
30 s with another load), t2, t3, t4, t5, v1 to v3, x1 to x3, the power log
beside all of them, c1 (the picture cost trials), p2 (the profile; shares
only), i1 (the input walk), r1 and r2 (the release build in the external
full screen). Not taken: any run longer than 180 s, a release run on the
built-in display, the acceptance reading.

## The ground's shadow passes without the cutaway's discard, built on 2026-10-13

**Built.** The ground's shader files (`terrain_top`, `terrain_material_top`,
`terrain_side`, `terrain_cliff`, `terrain_ice`, `terrain_lava`) cut through
`CUTAWAY_APPLIES && cutaway_discards(..)`; the include makes that
`(!IN_SHADOW_PASS)`, so the sun's shadow program of a ground shader holds no
cutaway discard (the cliff fringe's stays: without it 189 pixels differed
for 0.2 ms). Each of the six has a twin, its code with `CUT_IN_SHADOWS`
defined, that keeps the cutaway in the shadow passes
(`TerrainCastShaders`). The cutaway's eleven shader globals are set in one
place (`CutawayGlobals.put`: the housing cutaway, the depth, cave and tunnel
views, the Riss-Sog, and three capture tools), which knows from their
values whether anything can be discarded at all; once a frame, before it
draws, the ground's materials (held by weak reference) take the files'
form or the twins. So while nothing is cut away the shadow is today's, and
while something is, the cut ground casts nothing, as before. The render
warm-up draws the twins too. `test_terrain_cast_shaders.gd` (58 checks:
every file's twin, each global on its own as the shader reads it, two cuts
at once, off and on between two frames, freed materials). Pattern picked:
two shaders and a swap of the materials' shader; rejected: a uniform in
front of the discard (measured: 10.9 ms, the discard's presence is the
cost) and a shadows-only stand-in with a plain material (2,667 pixels
differ: it does not cast what the cliff fringe leaves out).

**Read on the built state** (`c2_shadow_after`, `c3_switch_cost`,
`c4_switch_first_use`; the 1280x800 window, a stand at the spawn, uncapped,
shadows full, the user away, no shader error in any log):

| Variant | Frame (ms) | Pixels that differ from the built state, of 1,024,000 |
|---|---|---|
| As it is now | 5.7 | 0 (and 0 taken a second time) |
| The twins on every ground material (the state until this day) | 11.8 | 0 |
| Terrain casts from walls (the step efficient) | 5.0 | 17,994 |
| Terrain casts nothing | 4.7 | 65,841 |

- VERIFIED. With the step full a frame of that view is 5.7 ms instead of
  11.8 ms, and the picture is the same pixel for pixel (the 22 pixels of
  the trial were its override materials). The step full now costs 1.0 ms
  more than a terrain that casts nothing, the step efficient 0.3 ms.
- VERIFIED for that view (25 chunks, 31 materials held). The switch is a
  call of 0.08 to 0.12 ms, and no frame after it is slower than the state
  it leads to (4 to 6 ms and 11 to 13 ms), also the first time after a
  start. UNVERIFIED: the first use with an empty shader cache, and the
  switch with 49 chunks and structures in view.
- Not read: a walk with the built state and its watts (t5, the step
  efficient, is its nearest reading: 1.5 W of GPU against 6.0 W), and a
  picture with a cut on (a house, a cave, the depth view): there the twins
  are the old shaders word for word.

**Codex's read of the day's findings and of this change** (CLI, read-only,
on the user's word; what it found and what was done):
- Three capture tools set cutaway globals past `CutawayGlobals`
  (`capture_tunnels`, `capture_depth_view`, `capture_depths`): they go
  through it now.
- One view's update sets several globals in a row (the cave's cut off, the
  tunnel's band on), which would have swapped every material twice in a
  frame: the swap now follows once, before the draw (`settle`).
- A shader assignment rebuilds the material's data in the GL renderer, so
  the switch's cost was to be measured before it counts: read above.
- "About 5 W" was the power after throttling, not a budget; the watts
  between runs compare whole runs, not parts; the creature relation is a
  relation; the means hide the 1 % lows. The section above is worded
  accordingly.
- It confirmed by reading: `_any()` matches `cutaway_discards` term by
  term, no ground material is made past `TerrainCastShaders.give` or off
  the main thread, the preprocessor carries the define into the include,
  and the GL renderer keeps the ground on its own shadow material (the
  colour pass still discards), so the same triangles cast.
- For what comes next it named: in `terrain_top.gdshader` nine fetches of
  the biome map with a nested search and up to nine value noises a
  fragment; for the generation three places in the GDScript before any
  native code or thread priority; for a creature's tick one snapshot of the
  ground a tick. None of it is measured yet.

**A search result the user passed on** (general shader advice, checked
against the code): moving work to the vertex stage is done where the look
allows (position, level and edge distances are varyings; the texel grid,
the dither and the biome borders are per pixel by design); mipmaps,
`unshaded`, `vertex_lighting` and replacing branches by `mix` would change
the picture or cost more here (the branches skip texture reads); one of its
render modes does not exist in the engine. Two points are taken as trials
with pictures for the next window: the ground's shaders have culling
disabled without a recorded reason, and the top shader's neighbourhood
scan.

## The render resolution and the frame cap, built on 2026-10-13

**The user's decisions** (asked with the pictures below): the render
resolution's default is the screen's own pixels, drawn pixel for pixel;
its steps are High, Medium, Low, with no step above (the smoothed
picture of twice the panel's size goes); the frame cap's default is a new
step "Automatic", the refresh rate of the window's screen. The user also
allowed, on that day: the patched engine installed, the builds it replaced
removed, their own settings file changed (the cap set to Automatic; a copy
of the file as it was is beside the day's readings), and a thinner ground
cover "nur wenn wirklich sinnvoll und optisch passend".

**Built** (`4746c701e`). `graphics/render_resolution` (`RenderResolution`):
the root window's 3D picture is drawn at a whole fraction of its surface.
High divides by the surface pixels that lie on one of the screen's (2 on
the 1080p monitor beside the 2x display, 1 on the built-in display),
Medium and Low by twice and three times that. A third engine patch
(`tools/perf/godot-4.6-gles3-whole-number-upscale.patch`: the GL
renderer's post copy samples the nearest texel when the target is a whole
multiple of the 3D picture, rounded down) scales it up texel by texel; the
HUD and every 2D layer keep the surface's size. The quality adapter owns
the id and follows the window's size; the presets write it; the Quality
page has its row. `graphics/fps_cap` has the step Automatic
(`DisplaySettingsAdapter.FPS_CAP_SCREEN`), its default; a run without a
display stays uncapped, and the measuring tools set their own cap.
`test_settings_menu.gd` (68 checks). Codex read the engine patch: the
filter does not stay on the texture (the post copy sets it back), the post
shader reads the colour once, no engine switch does the same; it noted
that a target that does not divide evenly counts as whole by design
(2940x1837 to 1470x918) and that `FRAGCOORD`, `VIEWPORT_SIZE` and the
depth texture are the 3D picture's size, so the shaders' 2x2 dithers are
twice as large on the surface (on a 1x monitor: as a picture drawn at the
panel's size has them).

**The engine.** Built with the three patches by
`tools/perf/build_patched_godot.py --windows` (incremental: seconds a
target) and installed on the user's word: the main checkout's
`.tools/Godot.app`, `/Applications/Godot-Duskroots.app`, the export
templates `4.6.stable`; the version string is unchanged
(`4.6.stable.custom_build.89cea1439`), `.tools/SHA512-SUMS.txt` holds the
new binary's sum. The replaced builds, the pack of 2026-10-12, the sampler
build and the new pack (a duplicate once installed) are in the user's
Trash. `~/godot-build/godot.release_paths` is rebuilt with the patch (a
full build of the release template with `disable_path_overrides=no`,
4.7 minutes); the source tree's `bin/godot.macos.template_release.arm64`
is that variant until the build script runs again.

**Read** (series Y: the external full screen, standing, capped at 60, the
step efficient, the editor build, 20 s each; `y1` to `y3` with a picture
of the last frame):

| Variant | 3D picture | Frames/s | GPU (W; active at) | CPU (W) |
|---|---|---|---|---|
| As it was | 3456x2160 | 55.0 (bound by the GPU) | 12.9; 99 % at 1469 MHz | 2.8 |
| Half size, the engine's linear upscale | 1728x1080 | 59.9 | 4.3; 90 % at 1139 MHz | 2.6 |
| Half size, texels copied (the patch; the new default there) | 1728x1080 | 59.9 | 3.8; 92 % at 1135 MHz | 1.7 |

`compare_resolution_a.png` beside the logs shows the three as the 1080p
panel shows them: the patched picture is the pixel art's own texels, the
old one a smoothed picture of twice the size.

**What the ground costs a pixel** (`c5`, the 1280x800 window, and `c6`,
the external full screen at 3456x2160; standing, uncapped, shadows full,
medians of 8 and of 4 interleaved rounds; pictures in the window):

| Variant | Window (ms) | Full screen (ms) | Pixels that differ, of 1,024,000 |
|---|---|---|---|
| As it is | 5.6 | 18.5 | 0 |
| Ground with back faces culled | 5.7 | 18.3 | 2,771 |
| Terrain top without its scan of the cells round a pixel | 4.8 | 16.7 | 4,639 |
| Ground with copies of its own materials (the trials' own difference) | 5.6 | 18.4 | 0 |
| Ground cover hidden | | 14.0 | |
| Terrain casts from walls | | 17.6 | |
| 3D picture at half size | | 10.7 | |

- DISPROVEN. Culling the ground's back faces gains nothing and changes
  the picture.
- VERIFIED for that view. The ground cover is the largest single part of
  the 3D picture's cost a pixel: 4.4 of 18.5 ms at 7.5 megapixels. Its
  shader discards and writes the fragment's depth itself (a bias that is
  zero for most tufts), and a tuft's quad is a third empty pad.
- The top shader's scan is at most 0.8 ms in the window and 1.8 ms in the
  full screen (the trial removes the biome borders' blend: an upper bound).
- The picture tool's clocks are all but stopped now instead of stopped: a
  picture takes seconds instead of two minutes, and the picture taken a
  second time still differs in 0 pixels.

## The long reading, the ground cover and the single slow frames, 2026-10-13 (midday)

**The long reading** (`z1_long_input_full_external_release`: 15 minutes by
real input with the player's own physics, the release build with the three
patches, the exclusive full screen on the external monitor, the new
defaults: the 3D picture in the screen's pixels (1728x1080 in a surface of
3456x2160), the cap at 60, the step efficient as the user has it; the user
away; it began four minutes after a full engine build, at pressure level 0
plus 40 s):

| | r1, the state before (180 s) | z1 (900 s) |
|---|---|---|
| Frames a second, whole run | 40.7 (31 to 35 in the last minute) | 59.6; every single minute 58.6 to 60.0 |
| 1 % low / 0.1 % low | 12.4 / 5.1 | 32.4 / 12.9 |
| Frames over 33.33 ms | 9.66 % | 0.11 % (60 frames) |
| The frame's work: median, p99 | 22.4, 55.9 ms | 7.7, 22.5 ms |
| GPU, CPU (W) | 13.4 then 4 to 6 under pressure, 3.3 then 1.0 | 3.6, 2.4 |
| Pressure level | Heavy after 45 s | Heavy after about 100 s, then between Moderate and Heavy |

- VERIFIED for this run. In the user's own play the mean frame rate now
  holds 59 to 60 for 15 minutes. The machine is still at "Heavy" most of
  the time at 6 W in all, and the performance cluster is slowed at times
  (2.3 to 3.8 GHz, the yardstick 1.0 to 1.6 times its fastest), but the
  frame's work (7 to 11 ms a minute's mean) leaves the room.
- NOT reached: a minimum of 60. Of its 53,651 frames 60 are over 33.33 ms:
  50 between that and 75 ms, seven of 75 to 120 ms and three of 225, 629
  and 902 ms. The render phase is more than half of the frame in 24 of the
  60 (the ten longest among them, with no streaming job in the frame); the
  others are the scripts' (corrected after Codex's read of the handover:
  an earlier wording had "about ten" and "all in the render phase").
- r1 is no controlled "before" for it: r1 slid the body along a line, z1
  held input with the player's own physics, and r1's 13.4 W is its first
  30 s (8.2 W over its whole run, the machine throttling it).
- The reading's limit: the held directions took the figure only 257 m from
  its start (it stood against something for minutes at a time): 557 chunks,
  37 a minute, not the 100 of a straight run, and six minutes with none.
  While chunks were generated the pressure went to Heavy; in the minutes
  without it fell to Moderate.
- Memory was no part of it afterwards: no swap in use, 76 % free with the
  game closed. The disk had 3.5 GB free during the run.

**The ground cover** (`c7_cover_trials` in the 1280x800 window with
pictures, `c8_cover_trials_full_screen` in the external full screen at the
new default; standing, uncapped, shadows full; then `c9_cover_built` on the
built shader):

| Variant | Window (ms) | Full screen (ms) | Pixels that differ, of 1,024,000 |
|---|---|---|---|
| As it was | 5.5 | 10.3 | 0 |
| The tufts without their depth write | 4.8 | 9.3 | 1,935 |
| The tufts' depth bias given to the vertex | 4.8 | 9.2 | 54 |
| The cover hidden | 4.1 | 8.6 | 260,910 |
| The top shader without its scan | | 9.4 | |
| Terrain casts from walls | | 9.6 | |

- Built (`ground_cover.gdshader`): a tuft's depth bias (zero for most
  tufts) is on its vertex's clip position instead of written by every
  fragment, which had kept the GPU from rejecting a hidden tuft early. It
  halves the cover's cost; the 54 pixels are five spots of 1 to 20 pixels
  where overlapping tufts tie in depth. On the built shader the window
  reads 4.9 ms, no shader error.
- DISPROVEN as worth it: a thinner cover (the user allowed one "nur wenn
  wirklich sinnvoll und optisch passend"). What is left of the whole cover
  is 0.6 to 0.8 ms; the cover stays as dense as it is.
- At the new default the external full screen stands at 9.2 ms uncapped
  with the step full (18.5 ms at the surface's full size in the morning's
  state with the rebuilt shadow, about 27 ms the evening before).

**The single slow frames** (`s1_walk_full_external_sampled`: the walk in
the external full screen, the editor build, with a `sample` of the process
over 165 s; the sampled run itself is slowed by the sampling and no frame
reading). The user's own observation: the hitches come when they walk into
ground where new chunks are generated, and once on a teleport back to the
spawn. On the main thread under the draw (23,249 of 80,072 samples;
`sample_callers.py`):
- 1,257 samples in `ShaderGLES3::_compile_specialization`: 754 in the
  colour pass through `_initialize_version` (a shader version bound for the
  first time), 435 in the colour pass for a further specialization of a
  known version, 68 in the shadow passes; `glLinkProgram` is 338 of them.
- 531 samples in Apple's `buildPipelineState` (a Metal pipeline built at a
  draw), 114 and 32 in `glBufferData` for material parameters and mesh
  uploads, about 130 in `glTexImage2D`.
- VERIFIED: shaders are compiled in play, in the draw, although the title's
  warm-up draws every world shader file once. LIKELY: these are the frames
  of 70 to 250 ms. UNVERIFIED: which shaders they are (the stack names
  none), and what the three stalls of 0.2 to 0.9 s were.
- Codex's read of the sample (on the user's word): a first bind compiles a
  version's default for every variant, and a missing pair of variant and
  specialization compiles on the spot; the warm-up's quad under one sun and
  one shadowless lamp cannot produce the other light set-ups, the looks of
  sprites, particles and further standard materials, or the real meshes'
  vertex layouts, for which a Metal pipeline can be built anew without a
  new shader key; the game's shader cache on disk holds program binaries,
  so not every run compiles everything. Its fix to build first: the
  warm-up extended by the versions and specializations that are seen to
  compile late, proven by the same walk's count falling toward zero.

**Which shaders compile in play** (`d1_shader_log`, `d2_shader_log`: the
same walk of 150 s in the external full screen twice, the editor binary
built with a throwaway print in `ShaderGLES3::_compile_specialization` and
after a version's load from the disk cache; the print is out of the source
again, never installed, and the source holds the three patches only):
- VERIFIED. 173 compiles before the walk and 77 in it, in both runs; no
  version came from the disk cache in either. The game's GL cache folder
  was last written on 2026-10-11 by the 4.5.2 engine (ANGLE program
  binaries, as Codex read from a file); with the 4.6 build nothing is
  written or read. UNVERIFIED why (Apple's GL may offer no program binary
  format; it needs a run that prints the formats and the cache's state).
- VERIFIED. In the walk: single new specializations of large versions in
  the first seconds; a creature shader's whole first initialization at
  6.5 s; generated standard-material shaders (sprites, particles) at 9 s,
  37 s and 99 to 102 s, 30 compiles; two more versions' first
  initializations at 12.6 s and 18.1 s; and at 143.9 s four versions
  initialized in one frame, 23 compiles: the frame of 811 ms. Their sizes
  are the top, side, cliff and ice shaders', which had been initialized
  once before, at the world's first drawn frames.
- LIKELY (both readers): those four are the ground's twins at their first
  use, a cut coming on in a hollow (`DepthCutaway.open`). Before the
  shadow rebuild the capped walks in the window had no frame over 103 ms
  (t1 to t5; r1, throttled at the surface's full size, had three of 210
  to 267 ms); every run after it has frames of 0.2 to 1.0 s (z1: 225,
  629, 902 ms; s1: 923 ms; d1: 811 ms; d2: 1,021 ms). The switch's own
  reading that morning could not show it: its twins had been drawn before.
  The two logs hold one compile record more each than the reader counts
  (174 and 78 in d2: a sampler line cuts into a record).
- LIKELY (Codex, from the engine: `rasterizer_scene_gles3.cpp`, "if we're
  scaling, we apply tonemapping etc. in post"): with the render resolution
  the world's window draws a scaled 3D picture, whose shaders take other
  specializations than the warm-up's unscaled stage built; and the warm-up
  counted process frames, which can pass without a draw. The masks, decoded
  by Codex from `scene.glsl`: `10003b` and `10003f` the base pass with and
  without omni lights, `34003b` and `34003f` the same with additive
  lighting and four shadow splits, `202f` the shadow pass, `500110` the
  default every variant gets at its first initialization.

**Built, its proof owed** (headless tests only: the user asked for no game
start after these runs): the warm-up's stage is scaled where the world's
window is and draws every material once more when the window changes
between a full and a scaled picture; a material counts as drawn only when
a frame was drawn since it was shown; the load job's reveal draws the
finished world two frames more with the ground's twins, on the world's own
meshes. `test_load_job.gd` 58 checks. The proof is the same walk and a
first cutaway with the compile print: no compile in play, no frame of
0.2 s and more. Not built yet: the creatures', sprites' and particles'
looks and the liquids' shaders drawn behind the loading screen as the
world draws them (their first uses are the frames of 70 to 120 ms).

## The proof of the warm-up, the generated looks and the default programs, 2026-10-13 (afternoon)

**The user's words of this session.** A measuring window ("Ab jetzt frei",
"Offen, bis ich stoppe"; headless runs allowed). No estimates any more:
"Wir brauchen evidenzbasierte Aussagen und daraus resultierende
Lösungswege." A complete rebuild of the systems that still cause trouble is
released, together with Codex, "wenn es nötig ist und ihr beide feststellt,
dass die bisherige Version nicht 'fixbar' ist und deutlich leichtgewichteter
zu bauen geht" (not needed so far: both readers found the warm-up fixable).
The solution path was cross-checked with Codex through its CLI. What is
fixed on one creature holds for every existing and future mob, Ancient and
Elemental. The engine's fourth patch may be installed.

**Conditions of every run below.** The scripted walk (the body slid, its
physics held), seed 1, noon with the clock frozen, 180 s; the exclusive full
screen on the external 1080p monitor (screen 1: the built-in display is the
primary one), the surface 3840x2160, the 3D picture 1728x1080 (the render
resolution's step high), capped at 60, terrain shadows efficient; the
uninstalled editor target with throwaway prints: every shader compile
(`shader_log.py`), from e2 on every shader version's first bind and
clearing with its defines, a hash of its code and its uniforms
(`version_probe.py`), in e1 the shader cache's state (`cache_probe.py`).
Logs, rows, the probes and their readers:
`~/godot-build/readings/2026-10-13-pm/`. Each run began at thermal pressure
level 0 plus 40 s (e7: 150 s). The runs followed each other with engine
builds between them: e1 to e3 stayed at level 0, e4 and e5 ended at 1, e6
was at 1 from 120 s and at 2 from 150 s, e7 at 1 from about 130 s and at 2
from about 160 s. `hid.log`: input at the machine for seconds at a time in
e1 and e2; three git processes of another session at 16:42:19, where e5's
frame of 44.8 ms falls. d2 is the morning's run before `7ba694926` (150 s).

| Run | State | Compiles: all / in the walk | Longest frame (ms) | Frames over 33.33 ms | 1 % low / 0.1 % low |
|---|---|---|---|---|---|
| d2 | before `7ba694926` | 252 / 78 | 1021.2 | 38 | 19.9 / 4.6 |
| e1 | `aa0756f88` | 316 / 41 | 93.3 | 8 | 40.1 / 14.9 |
| e2 | the same, with the version print | 316 / 41 | 107.0 | 9 | 39.8 / 14.4 |
| e3 | a trial: no default program a variant | 119 / 13 | 35.8 | 1 | 47.2 / 34.4 |
| e4 | the trial again | 119 / 12 | 37.0 | 1 | 47.6 / 36.3 |
| e5 | `c92c4f51f`, the trial on | 119 / not read | 44.8 (beside another load) | 2 | 47.2 / 34.1 |
| e6 | `3b270618f`, no trial | 428 / 0 | 45.7 (at level 2) | 6 | 42.3 / 26.5 |
| e7 | `3b270618f` and the fourth patch | 167 / 0 | 26.0 | 0 | 49.0 / 42.5 |

- VERIFIED (e1, e2). The warm-up of `7ba694926` and `aa0756f88` works on
  the renderer: no project shader file compiles in the walk. The ground's
  twins come on at 145.7 s (the tool notes it since e2), and no frame near
  it is among the ten slowest (the tenth is 28.3 ms); in d2 that was the
  frame of 1021 ms.
- VERIFIED (e2). What still compiled were engine-generated material
  shaders alone: seven first binds of shader versions in the walk, 36
  compiles on their frames (five or six each: a default program for each of
  the four variants and what the draw asked for) and five single
  specializations later. Each of the seven slowest render-led frames (67 to
  107 ms) is the frame right after one of the seven first binds, by its
  drawn-frame number. One generated version lost its programs in play
  (first bound at drawn frame 6522, cleared at 7839); the engine clears
  them when the shader is freed or its code is set again, and which it was
  is not read.
- VERIFIED (the probe in e1, the engine's source). The shader cache on disk
  cannot work with Apple's OpenGL: `GL_NUM_PROGRAM_BINARY_FORMATS` is 0, the
  extension is not listed, `glGetProgramBinary` and `glProgramBinary` are not
  loaded, a linked program's binary length is 0 (GL version "4.1 Metal -
  91.7"). The game's cache folder holds scene shader files of two moments
  only (2026-09-30 and 2026-10-11, the ANGLE trials); the folders of the
  other engine builds are empty. A dead end, and it stays one.
- VERIFIED (e2, the engine's source). 188 of e2's 316 compiles have the
  default specialization (`500110`): `ShaderGLES3::_initialize_version`
  compiles one for every variant at a version's first bind, to fill the
  cache that cannot exist here. Nothing in `drivers/gles3` reads a default
  program afterwards (the fallback is behind `if (false)`, `build_queued`
  is never set); a draw asks for the default once, at the renderer's start.
- VERIFIED (e3, e4 against e1, e2: two runs each way, one binary, the trial
  switched by an environment variable). Without the default programs a run
  compiles 119 programs instead of 316, and a first bind in play costs 18
  to 28 ms of render instead of 67 to 107. No shader error, no "unable to
  bind".
- VERIFIED (e4, e5). The longest frame left in e3 and e4 was a tick of
  physics scripts at 48.9 s (22.6 to 24.1 ms in e1 to e4): the first
  `GelLump` came into the world in it and built its sprite library there
  (`MobProjectile.launch`). With the library asked for ahead with the
  Slime's (`c92c4f51f`) that tick is 6.5 ms.
- VERIFIED (e6, e7). With the catalogue of generated looks (`3b270618f`)
  no program compiles after the walk begins, with and without the fourth
  patch; with the patch no frame is over 26.0 ms. Every program e7 compiled
  e6 compiled too (99 distinct); what e6 compiled besides are 121 default
  programs. That is the evidence that the patch leaves the picture alone:
  two starts of the game do not give the same picture (the installed
  engine's two pictures of the spawn differ in 141,183 of 1,024,000
  pixels, the patched build's from the installed one's in 136,603), so a
  comparison of pixels between two starts proves nothing here.
- NOT reached: a minimum of 60. In e7 the frame's work is over 16.67 ms in
  107 of its 10,802 frames (0.99 %; 39 to 56 frames in e1 to e5, which
  stayed cooler), the longest 26.0 ms. Its six slowest frames are led by
  the scripts (physics scripts 7 to 14 ms, process scripts 3 to 6 ms in
  the same frame, the render phase at most 4.6 ms); the world's streaming
  step is over its budget of 3 ms in 12 to 13 % of a walk's frames (e1,
  e2), the cover's job its slowest in about 1,900 of them.
- UNVERIFIED: every look and shader the walk does not meet (caves, the
  depth view, night and dusk, fog, a lamp's first light, ice and lava
  biomes, Ancients, Elementals, structures, the built-in display's
  unscaled path); the frame times of a cool machine with the final state
  (e6 and e7 ran at levels 1 and 2 in their last minute); a walk by real
  input; Windows.

**Built** (each with its tests; the commits' messages hold the detail):
- `aa0756f88`, `12ade92da`: `DrawnFrames` counts drawn frames for the
  warm-up and the reveal (macOS draws nothing in a covered window:
  `godot_window_delegate.mm`, `main.cpp`); a window that draws nothing is
  waited for once (the limit applied to every pass of every material
  before) and what counted then is drawn again when it draws;
  `TerrainCastShaders` keeps the cutaway's ask and the reveal's hold apart
  (`show_other`), and a cut that comes on in the reveal starts it again.
  `test_load_job` 79 checks.
- `c92c4f51f`: a kind's request to the frame loader names the library of
  what it flings (`FragmentSpawner.roots`, `MobDirector.slime_roots`).
  `test_creature_frame_loader` 43 checks.
- `3b270618f`: `GeneratedLooks`, a catalogue of the looks the engine
  generates a shader for (29 keys as data: every StandardMaterial3D the
  world uses and the inner materials of its sprites and labels, which are
  StandardMaterial3D set up from the node's flags), drawn by the warm-up
  before a reveal and kept for the app's life; `unknown_in` reads a tree
  and names a look that is missing with the entry to add.
  `test_generated_looks` 14 checks. No creator was touched.
- The fourth engine patch (`godot-4.6-gles3-lazy-variants.patch`): no
  default program of every variant where the GL has no program binaries.
- `d7d8a5a2b`: `measure_play.gd` notes when the ground's twins come on and
  the first creature of each kind.

**Codex's reads** (CLI, read-only, its strongest model, three reads; its
first try ended on its usage limit). Taken: e2 had 41 compiles in its walk,
not 40 (a sampler line cut into a record), and the proof is "no compile
after the reveal", not "no first bind"; a hash of the code sections alone
does not tell two shaders apart (the defines belong to it); a clearing does
not say why; a cut in the reveal's last frames let `settle` write over the
reveal's form (closed in `12ade92da`, read again: closed); a scan of the
sources for creation statements is not fail-closed, a catalogue of keys is
the simpler form; the checker missed next passes (taken) and cannot see
what is drawn past the scene tree; the cave's spawns do not go through the
frame loader. Confirmed by its reading: the catalogue's key holds every
field of the engine's, `for_2d` matches the engine statement for statement,
particles draw through the same MultiMesh layout as the warm-up's stage,
the patch's condition is the cache's own. Not taken: a `class_name` for the
new test (one of the 103 test scripts has one).

**The engine, installed on the user's word of that afternoon.** Built with the four
patches by `tools/perf/build_patched_godot.py --windows` (the editor
incremental, the release template in full: 5.1 minutes) and installed where
the three-patch build was: the main checkout's `.tools/Godot.app`,
`/Applications/Godot-Duskroots.app`, the export templates `4.6.stable`.
The version string is unchanged (`4.6.stable.custom_build.89cea1439`); the
binary's sum begins `66e7f834aefb` (`.tools/SHA512-SUMS.txt`), the same at
all three places. What it replaced and the pack (a duplicate once
installed) are in the user's Trash under dated names;
`~/godot-build/godot.release_paths` is rebuilt with the four patches, and
the source tree's `bin/godot.macos.template_release.arm64` is that variant
again until the build script runs. The source holds no diagnostic. The
affected tests ran headless with the installed engine: load job 79, cast
shaders 58, frame loader 43, generated looks 15, settings menu 68, no
failure.

**The second screen is gone since the install** (the user disconnected
the external monitor and asked for no game start until further word): every
reading above is of the external full screen; nothing is read on the
built-in display's unscaled path.

## Every creature's library through the loader, 2026-10-13 (evening, no game start)

**The user's word.** "Die Patches sollen für alle bestehenden Mobs/Ancients
etc. und für künftige gelten. (Auch bspw. für die gebauten Elementals)".
The external monitor was gone and no game start was to be made: everything
below is read, built and tested headless (a headless run has no loader
threads: a request runs at once, so the threaded paths are UNREAD on the
renderer).

**Read** (an inventory by an explorer agent, re-read where it was acted on;
the first plan was refuted by Codex in three points, see below). With
nothing asking `CreatureFrameLoader`, these built their library on the main
thread at first use: a cave's creatures (Erzknacker, Hohlspinne, the
Glimmfalter swarm: `FragmentSpawner.on_cave_resident` spawns in the tick
the chunk is resident) and what they fling (RockSplinter, WebLump); the
companion Moosling (`restore_companion`); an Ancient and the earth
Elemental (`AncientLook.library` loads every body strip with `load`, each
new ground set's FX again in play, `ElementalPiece` its layers), which
spawn from the developer stages only today. Every sound's files load at
its first play (`SfxCatalogue`): built the same evening, see the end of
this section.

**Measured** (`tests/measure_figure_library.gd`, headless, the installed
engine, one process each way; the disk's cache state not controlled):

| Figure | Strips | First build as it was: body / FX of its ground sets / layers (ms) | With every strip loaded before: the assembly alone (ms) |
|---|---|---|---|
| Sylvaroth | 504 | 221.7 / 133.2 / none | 6.1 / 5.9 / none |
| Gaiathyr | 968 | 946.4 / 1078.1 / none | 16.7 / 23.3 / none |
| Earth Elemental | 1,272 | 524.7 / 205.3 / 182.3 | 8.7 / 2.6 / 9.9 |

- VERIFIED headless: a first spawn read its strips on the main thread, 0.2
  to 0.9 s for the body alone. Loaded ahead, the assembly is still 6 to
  21 ms a spawn: it goes to a worker too.
- Codex counted the files (read-only): Gaiathyr 968 strips, 129,219,396
  bytes on disk (656 of them FX, in five ground sets), Sylvaroth 504 and
  45,488,469, the earth Elemental 1,272 and 33,223,250. What all of a
  figure's strips cost in memory when they are loaded ahead is UNVERIFIED
  (it needs a run with the renderer).

**Built** (`c1b6664c2`, and `42d8cd300` for the look watcher):
- The guard, in one place: `CreatureFrameLoader.asked`, `unannounced` (a
  class built a library on the main thread with no request before it) and
  `late` (it built it there although a request had named it, in a run with
  loader threads: a frame failed to load or the spawn did not wait).
  FragmentMob, Moosling, Fadenfuchs, AncientLook and ElementalPiece report
  where they build (`built_on_use`). `measure_play.gd` prints both lists
  after a reading. `test_creature_frame_loader` refuses a script outside
  the known builders that makes sprite frames, and a known class builder
  that does not report: a future creature's own builder fails the suite.
- Caves: the spawn stays in the tick its chunk is resident. The cave's
  director asks for the libraries of its whole plan and of what those
  kinds fling when it is mounted, and `WorldSpaces` keeps the passage dark
  until they are loaded (`MobDirector.creatures_loaded`).
- The companion rejoins in the call as before; its Moosling's library is
  asked for at the mounting.
- Ancients and Elementals: `AncientLook.strip_paths` names every strip,
  the loader loads them on threads and builds the whole library on a
  worker (`build_library` with the FX of every ground set and every part's
  layer, `adopt_library`); `AncientActor.when_loaded` and
  `ElementalActor.when_loaded` are the spawn's way in play (both stages
  use them); `spawn` alone still builds on the main thread (tests,
  captures).
- Looks: `tests/look_watch.gd` reads every node that comes into the tree
  against the catalogue of generated looks; the elemental, cave creature
  and Slime tests and the looks test use it. None of them showed a look
  the catalogue does not hold.
- Headless tests of the package: creature frame loader 58 checks,
  elemental 95, cave creatures 118, cave travel 111, Slime habitat 31,
  Slime gaits 172, mob bars 13, generated looks 15, load job 79, no
  failure.

**Codex's read of the first plan** (taken): a spawn that comes frames after
its chunk changes what a cave's creature does (an Erzknacker whose vein is
mined meanwhile comes without its threat, a Hohlspinne misses a blow, a
swarm's route takes the finds that are left), so the libraries must be
there before the cave is let in, not the spawn made to wait; a companion
that joins later leaves a window in which it can be tamed over; "asked for"
is no proof of "ready" (a failed frame leaves the build to the class); a
root-wide hook does not tell ground sets apart, so the whole library is
built ahead; the path provider must skip the Elemental's sixteen layer
strips that have no file by design (it lists existing files only); a
static check on the sources is needed beside spawn tests. Its read of the
change itself ended on its usage limit and is scheduled.

**Owed on the renderer:** a cave's passage (its wait, the lists after it),
a stage with an Ancient and with the Elemental (the spawn's frame, the
lists, texture memory with every ground set loaded), the lists after a
walk.

**Sounds** (the same evening, headless). Measured with
`tests/measure_sound_loads.gd`, one process each way: 352 events, 1,051
files (all Ogg Vorbis); a first ask read its files on the main thread, up
to 4.73 ms an event, 162 events over 1 ms, 403.9 ms in all; with the files
loaded before, 0.03 ms at most (loading them all took 160.7 ms in that
run). Built: `SharedPreload` names every sound's files after the prop
textures and loads them on threads, kept for the app's life; a world's
reveal waits for it as before. `test_load_job` 80 checks. UNREAD on the
renderer: the reveal's wait with the sounds in it, and memory.

## The final state on the renderer, 2026-10-13 (evening): a clean walk, real input, a long generating walk

The second screen was back from about 19:30. All runs: the external
3840x2160 display at 60 Hz as the primary screen, exclusive full screen,
picture 3456x2160, 3D scale 0.50, vsync off, cap 60, terrain shadows
efficient, noon, on the charger. Files: `~/godot-build/readings/2026-10-13-evening/`
(the process list and the idle time beside every run in `hid.log`).

| Run | Build | Walk | Chunks a minute | FPS mean / 1 % low / 0.1 % low / minimum | Longest frame | Frames over 33.33 ms | Frames with work over 16.67 ms | Thermal level |
|---|---|---|---|---|---|---|---|---|
| f1, 180 s | installed (editor target) | scripted | 96.0 (288) | 60.0 / 46.0 / 28.4 / 18.0 | 55.4 ms | 4 | 65 of 10,798 | not counted: input at the Mac, backupd, mobileassetd and UVFSService busy |
| f2, 180 s | installed (editor target) | scripted | 100.0 (300) | 60.0 / 51.1 / 45.8 / 42.7 | 23.4 ms | 0 | 15 of 10,802 | 0 |
| z2, 900 s | release template | real input, 33 detours, 623 m | 20.4 (306) | 60.0 / 54.2 / 51.3 / 44.1 | 22.7 ms | 0 | 1 of 54,004 | 0; CPU 2.0 W, GPU 2.9 W |
| z3, 900 s | release template | scripted, 3,509 m | 100.3 (1,505) | 60.0 / 52.1 / 45.2 / 13.2 | 75.6 ms | 2 | 6 of 54,001 | 0 in all 180 samples; CPU 3.7 W, GPU 3.1 W |
| e9, 900 s | uninstalled editor target with the compile print | scripted, as z3 | 100.1 (1,505) | a count run, throttled: its frame times do not count | | | | 1 to 2 from 90 s on |

What they say:

- **The final state holds over 15 minutes of generating at thermal level
  0** (z3): the fanless machine carries 100 chunks a minute at 3.7 W CPU
  and 3.1 W GPU without a step in the level. z2 (real input) generated a
  fifth of that; the input walk's detours (`5d5706ebf`) took it 623 m.
- **Texture memory does not grow with the distance**: 1,906 -> 2,871 MB
  after 180 s (f2), 1,894 -> 2,871 MB after 900 s and 3.5 km (z3).
- **No creature library was built on the main thread** in any run (the
  guard's two lists empty before and in every reading), and the settle's
  longest frame was 24.6 to 29.0 ms.
- **Two frames of z3 are open.** Row 46619 at 777.0 s: 75.6 ms, of it
  render 64.9 (physics scripts 5.5, process scripts 4.6; the chunk count
  went 1323 -> 1324 and four jobs came into the waiting list in it). Row
  47102 at 785.1 s: 39.1 ms, of it render 35.0, with no job, no chunk and
  no creature change beside it. The rows around both have render 2.5 to
  4.4 ms; the third longest render phase of the whole run is 9.4 ms. No
  foreign process was busy in the samples of those seconds.
- **They were not a shader program's compile, and the place does not
  repeat them.** e9, the same walk with the compile print: 71 first binds
  before the walk, none in it, no compile in the whole walk; its largest
  render phase within 40 rows of 777 s and 785 s is 6.5 ms and 5.4 ms.
  What they were is not known. Left to tell apart: an upload in the draw
  (a texture's first use, a chunk's buffers), a shadow redraw, a state the
  driver builds for a known program, the buffer swap (the render phase
  holds it), an event outside the game. `measure_play.gd` writes texture
  memory, buffer memory, draw calls, drawn objects and primitives per frame
  since `0398fd98a` (parse-checked, not yet run); the next step is z3 once
  more on a cool, idle machine. Codex was asked for its read of the
  engine's draw (scheduled for when its usage limit ends).

**What disturbed e9** (a trap, and its fix). The user compacted this
session at about 20:30. A compaction starts the SessionStart hook, which
rebuilds the code graph: one to two Python processes at about 98 % of a
core each from 20:30:27 to 20:32:45 (`graph.json` written 20:32:49), the
Spotlight indexer beside them. The thermal level went 0 -> 1 at 20:30:58
and -> 2 at 20:31:18 and stayed at 1 to 2 to the run's end, twelve
minutes after that load was gone. The editor target itself needs more
CPU than the release template for the same walk (1.38 against 0.90 cores
in the first full minute, both at level 0). Which of the three (the graph
build, the editor target, the Claude window in use on the other screen:
WindowServer at a mean 27 % against 14 % in z3, input in 32 of 69 samples
against 1 of 180) tipped the level is not separated. Fix: the hook's
script ends at once while `tests/measure_play.gd` runs (`bac6b751c`).

**Still unread on the renderer:** z3 again with the new columns; night
(`--minute=0`), a snow and an ash biome, an Ancient's and the Elemental's
stage, a cave's passage (no tool yet), the built-in display, each with
the compile print; the guard's lists and texture memory on a stage.

## The night of 2026-10-13: Codex's reads, four count runs, the frame probe, the repeat of z3

Files: `~/godot-build/readings/2026-10-13-night/` (runs, `hid.log`,
`mem.log`, Codex's answers `codex_g2_out.md`), Codex's first two answers in
`2026-10-13-evening/` (`codex_f_out.md`, `codex_g_out.md`), the tools and
prompts in `~/godot-build/readings/tools/`.

**Codex's read of `c1b6664c2`** (every creature's library through the
loader), each point checked in the code:

- VERIFIED and fixed (`7ce70401f`): the guard was blind where
  `AncientLook._fx_frames` builds a ground set's FX in play (a figure that
  spawned past the loader holds the body alone), and the source scan was
  content with a marker anywhere in a builder's file. The build is noted
  now, `adopt_library` completes a library held already, and the test reads
  every builder file function by function and knows a class's builder that
  is called or handed on outside the known files (65 checks).
- VERIFIED and fixed: a waiting call whose owner is gone (a stage whose
  world closed while its figure loaded) is dropped, not called.
- Open, to be measured: the cave's wait is not neutral in principle (only
  the player is held; creatures that spawned with their chunk go on while
  the libraries load). Whether any frame passes between "the cave is ready"
  and "its libraries are loaded" is not read yet: `measure_play.gd --cave`
  prints both.
- Not followed: a `class_name` for a script in `game/tests` (none there
  carries one). Its point on the Animation Lab's list fell away: the user
  had the Lab removed (below).

**Four count runs** (the probe build, counting only; the full screen as
before):

| Run | What | Compiles in the walk | First binds before / in the walk | Creature libraries on the main thread | Texture memory MB |
|---|---|---|---|---|---|
| c1 | night (`--minute=0`), 180 s | 0 | 71 / 0 | none | 1,909 -> 2,871 |
| c2 | snow (`--spawn-biome=snow`), 180 s | 0 | 70 / 0 | none | 1,154 -> 2,871 |
| c3 | meant as ash | does not count: `--spawn-biome=ash` found no open ash ground within the developer start's reach in seed 1 and fell back to the normal spawn (the walk's creature times and cutaway switches are those of the noon walk) | | | |
| c4 | meant as the built-in display | does not count: with `--screen=1` the window stayed on screen 0 (the app starts in the test settings' full screen and a full screen moved to another screen in the same frame stays where it was) | | | |

Both are closed in the tool (`626928d42`): the app starts with the
reading's window through a settings file of the tool's own, and
`--start=<x>,<z>` begins a reading at a named place. UNREAD on the
renderer; where seed 1 holds open ash ground is still being searched.

**The two frames of z3, Codex's read and what was checked.**

- VERIFIED (Codex was right): row 47102 is the row the ground gave its
  twins back (the tool's cutaway line names it). "Nothing from the game
  beside it" was wrong.
- MEASURED against the switch as a sufficient cause: 162 switches in z2 and
  z3, the render phase at the switch's row at a median 3.2 to 3.3 ms
  (all rows 2.85), 161 of them at most 4.95 ms, one 35.0 ms.
- READ: `CutawayGlobals.settle` runs inside the measured render phase (it
  is connected to `frame_pre_draw` after the tool's stamp), and with it the
  loop that gives every ground material the other shader.
- READ: row 46619's long draw is the first draw after the step in which a
  chunk's visual job ran (the row's job, waiting list and chunk count are
  sampled at the next `process_frame`).
- So both draws follow a burst of new or replaced render objects made by
  the game in that frame. INFERRED, not shown: that the time was a wait for
  the graphics chip. Codex named the engine's candidates; the one with a
  wait written in the source is the canvas buffers' fence
  (`rasterizer_canvas_gles3.cpp`: up to 100 ms when a buffer older than two
  frames is not signalled).

**The frame probe** (`~/godot-build/readings/tools/frame_probe.py`, a
throwaway change to the engine source, never installed): the stages of a
frame's draw are timed on the main thread (the `frame_pre_draw` callbacks,
the scene's update, the viewports with the 3D scene, its shadows and its
post step, the canvas with the fence wait, the blit, the buffer swap, the
`frame_post_draw` callbacks) and a draw of at least `DUSK_FRAME_PROBE` ms
prints them; every 3600 frames their sums. The release template built with
it also carries the compile prints (`~/godot-build/godot.release_probe`;
`probe_run.sh` runs it with the idle-time and memory logs and keeps the
display awake while it waits for thermal level 0). `measure_play.gd` writes
each row's count of drawn frames beside it (`7ed5f0537`).

**z4: z3 again with the probe build** (900 s, the same walk, the user away:
no input in 178 samples).

- It is NOT a clean repeat: from 22:04 on other load ran beside it
  (`UVFSService` and `fskitd`: an exFAT disk at `/Volumes/SSD` read through
  the system's file system service, with Spotlight; `mobileassetd`; from
  22:08 to 22:11 `python3` and the version control tool of another
  session). Thermal level 1 from 22:05, 2 from 22:09. Its first six
  minutes are clean.
- VERIFIED for z4: no shader compile in the walk by its own history (71
  first binds before it, none in it), no creature library on the main
  thread.
- MEASURED: no draw of z3's kind. The longest render phase of 53,970 frames
  is 13.7 ms (at level 2); at the places of z3's two frames the row after
  chunk 1324's visual job has 6.4 ms and the cutaway's off switch 5.6 ms.
  In the clean six minutes no frame is over 33.33 ms and the longest render
  phase is 9.6 ms.
- MEASURED: the canvas fence's wait was never entered (`waits=0` in every
  3600-frame sum) and after the load no fence was found open when its
  buffer came round again. For z4 that wait is ruled out; for z3 it stays
  UNVERIFIED.
- MEASURED, where the render phase goes (main thread, clean windows): the
  3D scene 1.9 to 2.0 ms a frame (of it the shadow passes 0.34 to 0.6, the
  post step 0.43 to 0.46), the canvas 0.45, the buffer swap 0.25, the
  scene's update 0.1. Single draws of 8.5 to 9.6 ms sat once in the swap
  (6.7 ms) and otherwise in the 3D scene outside shadows and post (6.7 ms).
- State of the question: two frames of one run (z3), none in z2, f2, e9,
  z4. No cause is named. A clean repeat is still owed.

**The scripts' frames, from the rows already taken** (`busy_frames.py`,
`spawn_ticks.py`; z3 and the clean part of z4, release build, level 0):

- z3 has six frames with work over 16.67 ms in 54,000: the two render-led
  ones above, three led by the physics scripts of ONE tick (17.1, 12.8 and
  8.4 ms) and one by the process scripts (13.7 ms, of it the world's step
  4.7). z2 (real input) has one, led by the flush (10.0 ms in the frame
  five chunks and four creatures left).
- **A creature's first ticks are the peak, and the place repeats it.** All
  twelve ticks with the most physics scripts are the tick creatures arrive
  in or the one after; away from an arrival one tick's physics scripts stay
  under 6.7 ms (median 2.18, 51,688 ticks). The same rows lead in z4: row
  12325 at 205.4 s (two creatures arrive: 20.4 ms; z3 17.1 ms), row 11370
  at 189.5 s (the tick after four arrive: 12.9 and 12.8 ms), rows 9032,
  10898, 21323, 5614 likewise. A cause inside the game, by the kind that
  arrives there; which kind and which call is not read yet.
- The tick grows with the creatures in the world: a median 0.30 ms with 0
  to 4 of them, 3.55 ms with 40 to 44 (z3).
- The world's step passes its 3 ms budget in 99.4 % of the frames a
  `visual` job leads, 91.5 % for `floor`, 89.5 % for `sides`, 9.7 % for
  `cover`; its longest was 5.69 ms. READ (`world_jobs.gd`): the budget is
  checked before a job starts, so a step with work left always ends past
  it by the last job's length. No frame over a refresh was led by the step
  alone.

**The first ticks, narrowed without a window** (2026-10-14, three headless
walks of the first 215 s with the installed editor build; a headless run
keeps everything on the main thread and its times are not a release
build's, so only what leads and what does not is taken from them;
`h1_headless_walk`, `h2_headless_profile`, `h3_headless_walk`):

- MEASURED (h1; the tool names what arrived in each row since
  `3026bb79b`): the heavy ticks hold arrivals of every kind, not of one:
  Slimes (79 of 150 arrivals; the arrival's tick at a median 11.0 ms
  against 4.8 ms for a tick away from one), Fadenfuchs (13.0), Moosling
  (11.9), and the lump a Slime spits (7.8, up to 24.4). So the shared
  mechanism, as the user's rule asks.
- DISPROVEN (h3; the tool's columns `resident_ms` and `listeners_ms`): the
  chunk that becomes resident beside an arrival. The world's own part of
  such a tick is a median 0.42 ms (p90 0.61; placing a chunk's props at
  most 1.6 ms); in the tick of 20.7 ms with two Slimes arriving it is
  0.4 ms.
- MEASURED (h2, the engine's script profiler in windows of one second,
  `profile_peaks.py --actors`): no single function carries it. A window
  that holds two heavy ticks has 20 ms more own time in the bodies'
  scripts than the median window, spread over many functions; the largest
  single ones are under 2.5 ms. The profiler also counts the generation
  workers' functions into a window, so a window's whole sum says nothing
  about the main thread.
- READ: the lump is made in the tick of the Slime that spits
  (`MobDirector._on_slime_spat`: the node, its sprite and its material in
  the physics tick); every other kind comes through a job of the world's
  step and its first physics tick follows. An inventory of what a
  creature's first ticks run (an explorer agent's read, the lines not yet
  re-read): a Slime is dressed twice at its arrival (`_ready` with no
  element, then its real form with its halo material and light), the
  feet's first landings each repeat world reads, and
  `GroundCoverProps.on_paving` asks the scene tree for a group on every
  call.
- Next, without a window: time one body's first tick piece by piece (a
  headless harness that spawns a Slime, a fox, a Moosling and a lump
  through the real spawn functions and stamps its own first three ticks),
  then fix what leads in the shared mechanism and prove it with the walk.
- READ beside it, not a matter of speed: a Glutkäfer's first patrol leg
  and a Kieselmolch's first wander goal are computed before the spawner
  has set the body's place and home, so they aim at the world's origin
  (`FragmentMob._ready` enters the first state; the spawner sets
  `global_position` and `home` after `add_child`). Handed to the user as
  its own task; nothing of it was changed here.

**2026-10-14, afternoon: the first ticks stamped, the owed count runs**
(files in `~/godot-build/readings/2026-10-14/` and `2026-10-13-night/`):

- MEASURED (`h4_first_ticks`, headless; `measure_play.gd --first-ticks=3`
  calls every arrival's nodes' first three physics ticks itself and stamps
  them): a creature's own first tick costs many times its later ones:
  SlimeBrain tick 1 median 1.18 / max 4.74 ms (later 0.06), Moosling 2.10 /
  15.37 (later 0.14 to 0.39), Fadenfuchs 2.00 / 6.52 (later 0.16 to 0.36);
  SlimeMotion and the lump stay small. But at the heaviest places most of
  the tick lies outside the arriving creatures' own nodes: 205.6 s, two
  Slimes: 21.80 ms = own 3.41 + the rest 18.39; 106.9 s: 22.85 = 7.88 +
  14.97. Elsewhere the own part leads (a Moosling alone: 11.88 = 8.80 +
  3.08). What "the rest" is, is open. READ, a thesis for it: adding a node
  that physics-processes marks the engine's list of them dirty, and the next
  physics step sorts all of them (`SceneTree::_process_group`,
  `Node::is_greater_than`); our census counts only 20 to 59 scripted ones,
  not the engine's own (an AudioStreamPlayer3D while it plays, ...). The
  probe for it (`--probe-adds`, an empty physics node added every few
  seconds, and the census with the engine's own ticked nodes) is written as
  an edit script, not applied yet.
- Count runs (the probe editor build, counting only), all with 0 compiles
  in play and the guard's lists empty unless named:

  | Run | Texture memory MB | Remark |
  |---|---|---|
  | c5, the built-in display (screen 1, picture 2940x1837, 3D scale 1.00) | 1,882 -> 2,854 | the window opened where it reads now |
  | c6, ash (`--start=1,-19`) | 2,413 -> 2,871 | the creature times and cutaway switches differ from the noon walk's |
  | c7, Gaiathyr's stage | **5,465** | every ground set loaded ahead since `c1b6664c2` |
  | c8, Sylvaroth's stage | 1,311 | |
  | c9, the earth Elemental's stage | 2,285 | |
  | c10, a cave's passage (`--cave=20,60`, rift r.0.0) | 2,341 -> 2,772 | the cave was ready at 22.68 s, the player arrived at 23.58 s: **0.90 s waited for the creatures' libraries**; and the Glimmfalter's library was built on the main thread all the same (`late`), the run's longest frame 258.6 ms behind the dark raster |
  | c11, the pause menu opened in play (`--menu=20,40`) | 1,904 -> 2,462 | its canvas program was compiled before the reading |

- MEASURED (z4's compile history with its frame lines,
  `compile_costs.py`): a draw with two canvas programs compiled took
  12.7 ms, of it the canvas 10.7 ms (one reading); a draw with one spatial
  program compiled took 11.7 to 17.7 ms, with two 21.9 to 28.2 ms (the
  warm-up's own, before the reveal).
- The user's decisions that afternoon (AskUserQuestion): a shared canvas
  warm-up is built; an Ancient's ground sets are loaded as a hybrid of "only
  the biomes near the figure, on threads ahead" and "cropped, packed sheets
  where sensible", "bruchsicher" above all (a set that is not there yet must
  never make a main-thread read or an empty picture); the clean z3 waits for
  the user's word.
- Built, not yet tested or committed (the fragment fix session held Godot):
  the cave's libraries are asked for when the way in begins
  (`MobDirector.ask_cave_libraries` from `WorldSpaces.enter`, through the
  app's loader), and a loader neither loads nor builds again a library a
  creature class holds already (`CreatureFrameLoader.held`), so the cave's
  director finds them and lets the player in when the cave is ready; with a
  check in `test_creature_frame_loader`.

**The Animation Lab is gone** (`4c21b2f85`; the user in this session: the
Lab reached with F6 and the whole debug menu are removed completely; asked:
the F6 panel with all its tabs, and the body's showcase state too). The
golden record of the player's motion was compared unchanged first (59
checks, every row and transition equal), then the flag's name left its
head.

**Traps met that night.**
- An option that silently falls back gives a run that looks right:
  `--spawn-biome` without open ground of the biome in reach starts at the
  normal spawn. Compare the first creatures' times and the cutaway switches
  with the noon walk's before a run counts as another biome's.
- A disk that the system indexes or reads through its file system service
  spoils a reading as a build does; `hid_read.py` sums what ran beside a
  run by process and by minute.
- Codex's usage limit ended a third read (`codex_h_prompt.md`: the two fix
  commits, z4, the scripts' frames); it is asked again by `codex_when.sh`.
- A scan of the generator's climate cell by cell is far too slow for a
  search over kilometres (no result in 50 minutes): read the cheap noise
  layer first.

## 2026-10-14, evening: the cave's wait gone, the canvas warm-up, the heavy ticks found and fixed

Files: `~/godot-build/readings/2026-10-14/` (c12, h5 to h16, w1 refused, w2,
Codex's answer j, `h10_sampled.sample.txt`); the readers and probes in
`~/godot-build/readings/tools/` (`probe_read.py`, `tick_context.py`,
`tick_kinds.py`, `tick_funcs.py`, `tick_cpu.py`, `early_read.py`,
`sample_paths.py`, `ancient_pixels.py`; the throwaway engine diagnostics
`tick_probe.py` and `motion_probe.py`, both `on` in the engine source now).

**The cave's libraries at the way in** (`a5f8d7e2a`). MEASURED (c12, the
probe editor build, full screen, `--cave=20,60`): the creatures' libraries
loaded at 21.52 s, the moment the cave began to load; "the cave ready in the
frame of its arrival", opening at 22.43 s; the guard's lists empty; no
compile in the reading. Before (c10): 0.90 s waited, the Glimmfalter's
library built on the main thread.

**Codex's read j, each point checked in the code.**
- VERIFIED and fixed (`a5f8d7e2a`): `--first-ticks` gave an arrival's turn
  back in the same step's `physics_frame`, so the tree's pass ticked it twice
  (`physics_frame` is emitted before `_process(true)`).
- VERIFIED and fixed (`f4b213c89`): the loader guard's scan kept a line's
  trailing comment, so a marker written only there would have passed.
- VERIFIED and taken into the tool (`f8ab88810`): the probe's marker could
  fall on a row without a tick; the census missed internal children; the
  fragment mobs' arrivals were not seen at all (they come in below the
  FragmentSpawner, not below the director).
- Thesis A (the engine re-sorts its physics list after a new physics node)
  DISPROVEN as the cost: MEASURED (h5, column `pre_ms`: from the last
  `physics_frame` handler to the first node's tick, which holds the sort): a
  median 0.007 ms in quiet ticks, at most 0.073 ms in the 20 heaviest rows of
  14 to 38 ms; the three stimuli (a ticked node added, a plain one, a tick off
  and on) alike; the engine's physics list held 26 nodes.

**The heavy ticks, node by node** (`tick_probe.py`: every node's physics
tick timed in `SceneTree::_process_group`, with the main thread's CPU time
and, with `-d`, GDScript's frame data; `motion_probe.py`: every motion test
of `GodotSpace3D::test_body_motion`).
- MEASURED (h6, h9; headless, the editor build): most heavy steps are carried
  by ONE node whose tick takes 4 to 105 ms against its usual 0.03 to 0.3 ms,
  and its CPU time is a small part of that (a Moosling 104.53 ms wall, 0.36
  ms CPU). MEASURED (h12, the release template with the probe, headless):
  2,056 steps of at least 4 ms, the main thread's CPU 98 % of their wall
  time. So the off-CPU stalls are the editor build's (h10, macOS `sample`:
  waits on ObjectDB's spin lock under `Variant::get_validated_object`, 249
  samples; the workers idle in 92 % of their samples), not the game's.
- MEASURED (h13, every node's first six ticks cut out of the profiler's frame
  data): a new creature's early ticks are mostly `move_and_slide` (a Moosling
  22.16 ms over 9 calls, a Fadenfuchs 18.66 over 8, a Glutkäfer 17.26 over 7,
  a Kiesel-Molch 13.30 over 6).
- MEASURED (h14 to h16, the motion probe): of a new creature's motion tests
  the SECOND takes 3.7 to 8.3 ms, its box holding 48 to 143 shapes (44 to 107
  trimeshes), every other one 0 to 4 and under 0.05 ms; the box of test 2
  spans from the world's origin to the creature (a Moosling at (-24.9, 1.25,
  88.9): its shape's box `P (-25.07, 0, -0.16) S (25.23, 1.83, 89.17)`), and
  in test 1 the server still holds the body at (0, 0, 0).
- READ (the cause): GodotPhysics3D takes a kinematic body's first transform
  at once and every later one as the motion of its next step, whose shapes'
  boxes it sweeps from the old place to the new (`godot_body_3d.cpp:354-363`,
  `:668`; `godot_collision_object_3d.cpp:185-200`). The spawners added a
  creature first (registered at the origin) and placed it after. Nothing in
  the game reacts to a body entering an area (no `body_entered` anywhere), so
  the sweep cost time and nothing else.
- Built (`ec1fb4a44`, the user's word "bruchsicher" for every mob, NPC,
  Ancient and Elemental, and on their word the player): `ActorContact.enter`
  places a body before it enters (MobDirector's Moosling, companion,
  Fadenfuchs and Slime, the Ancients', the Elementals'); `ActorContact.hold_body`
  puts a physics body farther than 1 m from its node in place at once (the
  mode turned static and back, so the server takes the next transform as it
  is) when the contact is made, at the first settle and at every reset;
  `PlayerPlacement` does it for the player after every node's tick; a late
  placement is noted in `ActorContact.placed_late` (a debug build warns,
  `measure_play.gd` prints it, `test_load_job` and `test_elemental` refuse it:
  both were red with the old order). The player's golden record is unchanged
  (`test_player_motion`, 59 checks). The fragment and cave mobs' spawner is
  the fragment fix session's: until it uses `enter`, they are held and noted.
- MEASURED (w2, the release template with both probes, full screen 3456x2160,
  thermal level 0, the scripted walk of 215 s): 12,902 frames, a mean 60.0
  FPS, p99 18.2 ms, the longest frame 22.3 ms, none over 33.33 ms; NO physics
  step of 8 ms or more in the nodes' ticks (the same binary printed 2,056 at
  4 ms headless) and no motion test of 1 ms or more; z3 and z4 had 12.8 to
  20.4 ms in one tick at 189.5 s and 205.4 s of the same walk. `placed_late`:
  glutkaefer.gd, eisschnepfe.gd, kieselmolch.gd (held).

**The shared canvas warm-up** (`e13b10dba`, the user's decision of the
afternoon): `RenderWarmup` draws every canvas_item shader file
(`CANVAS_FOLDERS`) and the engine's own canvas program, one a drawn frame, on
a CanvasLayer of the window's root just below the space backdrop (its shader
writes alpha 1), as a rect, a nine-patch, a polygon and a primitive (the GLES3
canvas shader's specializations), only while the backdrop covers it. READ:
the Shader Baker bakes for Metal, D3D12 and Vulkan only. `test_load_job`
refuses a shader file the warm-up does not draw (40 today). Its proof on the
renderer (a count run with `--menu` and `compile_costs.py`) is owed.

**An Ancient's ground sets** (the user's decision of the afternoon). MEASURED
(the PNG headers; the strips import Lossless without mipmaps, 4 bytes a
pixel): Gaiathyr's body 1,137.8 MB, each of five FX ground sets 489.3 MB, all
3,598.8 MB; Sylvaroth's body 261.5 MB, each set 40.9 MB; the earth
Elemental's body 733.4 MB, one set 380.6 MB. The FX strips are 70 to 76 %
filled. A design (the base part with the default set, the other sets as
loader parts asked for as their biomes become resident, a set worn only when
held, dropped when its biome left; packing a later step) is with Codex
(`codex_l_prompt.md`); it goes to the user before it is built.

**Traps met.**
- A headless editor build's spikes are no picture of play: its main thread
  stalls off the CPU inside ordinary GDScript (a debug build's ObjectDB
  waits); the release template does not.
- GDScript's profiler names its functions only with the debugger active
  (`-d`, `gdscript_compiler.cpp:2466`), counts the workers' functions into a
  frame and files native calls under the wrong script (`GDScript.new` under
  `local_player_input.gd`).
- `pgrep -fl Godot` misses the uninstalled builds (`godot.macos.editor.arm64`
  is lower case): `ps -Ao comm= | grep -i godot`.
- `run_play.sh` refuses a locked session (w1); macOS `sample` slows the
  sampled main thread; `test_player_motion` needs `--fixed-fps 60`.


## 2026-10-14 night and 2026-10-15: the canvas warm-up proven, Codex's reads k1 and l, the watcher for every body

Files: `~/godot-build/readings/2026-10-14/` (c13, h17, `codex_k_log2.txt`, `codex_l_out.md`,
`session_a6e14de4_*.md`) and `~/godot-build/readings/2026-10-15/` (`codex_k1_out.md`). Session
local_a6e14de4, the performance contact since 2026-10-14 20:30. Readers added to the tools
folder: `flush_departures.py`, `long_frames_split.py`.

**The canvas warm-up on the renderer** (plan item 3). MEASURED (c13, the probe editor build with
the compile print and `DUSK_FRAME_PROBE=20`, full screen 3840x2160 on screen 0, picture 3456x2160
at 3D scale 0.50, the scripted walk of 90 s, the pause menu opened at 20 s and closed at 40 s,
thermal level 0 before and after; the repository's first GitHub push ran beside it, which a count
does not mind): all 221 compiles fall in drawn frames 0 to 180; the reading spans drawn frames of
about 889 to 6290. So nothing compiled in play: not at the HUD's first draw, not at the menu's
open or close, not in the walk. 60 CanvasShaderGLES3 compiles in frames 0 to 28: the engine's own
program and the 14 canvas_item files (10 below `art/shaders/ui`, 4 below `art/vendor/pixelplanets`),
each in four specializations, one file a drawn frame. Before (c11), the HUD face's and the vial's
programs compiled at drawn frame 1016, after the reveal. `compile_costs.py`: a drawn frame with
four canvas compiles alone took 19.2 to 24.7 ms of canvas, behind the backdrop.

**A tool artifact** (fixed, `3f83cfb5e`): c13's frame 2402 (61.1 ms: flush 38.3, process scripts
19.5) came right after the menu closed. The scripted walk had moved the body on through the pause;
at the resume 32 chunks and 21 creatures left in one frame. The walk holds while paused now.

**What the release walks' long frames are** (READ from the rows of w2, z2, z3; release builds, cap
60, vsync off). 7.2 to 8.9 % of the frames are over 17.5 ms, and 87 to 96 % of those have a busy
part (the measured phases) under 10 ms and an idle end of a median 9.3 to 10.6 ms; a frame over
17.5 ms is followed by one of a median 15.75 ms (w2). That is the cap's own pacing (the section of
2026-10-12, evening, has it), not work. Frames whose busy part passes 12 ms: w2 85 of 12,902 (14
ms: 13; 16.67 ms: 1), z3 323 of 54,001 (38; 6), z2 80 of 54,004 (14; 1).

**Chunks leaving** (READ from the same rows): a row in which 4 to 6 chunks leave at once (the
ring's trailing row as the walk crosses a chunk border) flushes a median 3.5 to 5.3 ms (w2: 70
rows, at most 11.37 ms; z3: 299 rows, at most 8.46 ms) against 0.27 to 0.28 ms in quiet rows; a
creature leaving alone 0.30 to 0.35 ms. `GeneratedWorld._detach` frees every leaving chunk's body
in the frame its eviction is found. w2's only frame with a busy part over 16.67 ms was such a row
(6 chunks, flush 11.4 ms).

**The physics steps after `ec1fb4a44`** (h17: the release template with the tick probe at 4 ms,
headless, the session unlocked, uncapped at 140 frames a second, the 215-s walk): 383 steps of at
least 4 ms wall, 339 with at least 4 ms of CPU, mostly 40 to 89 ticked nodes at their usual times
(a median 4.3 ms of CPU): the tick's growth with the creatures (plan item 6). 16 steps had less CPU
than half their wall: an AudioStreamPlayer3D's tick 13.5 ms wall against 0.02 ms CPU (usual 0.003
ms), slime brains 41.3 / 0.33 and 20.9 / 0.27. Not comparable with h12 by counts: h12 ran with the
session locked and a yardstick of 0.310 ms against 0.088 ms.

**Creature libraries are never released** (READ): `AncientLook._libraries` and
`FragmentMob._libraries` are static and `CreatureFrameLoader._libraries[root].kept` keeps every
loaded texture for the loader's life (the app's loader for the Ancients and Elementals); nothing
clears them. An Ancient's library stays resident until the app quits (Gaiathyr's 3,598.8 MB).

**Codex's read k** (the four commits of 2026-10-14 and the stall thesis) ran from 22:14 to 22:57
and was cut by the usage limit (148,712 tokens, no answer; the CLI named 2026-10-20 for its
return); the next morning the user reported the limit reset. Split for it: **k1** (the four commits, the merge's gate) and k2
(the stall thesis, owed). From 2026-10-15 every Codex call takes `-m gpt-6.1-sol` (the user: astra
uses too much of the shared usage).

**Codex's read k1, each point checked in the code, and what was built from it:**
- VERIFIED and fixed (`71e1514c5`): the loader guard's scan read each line alone, so a string over
  lines could hide a build, and a string's text stayed in the code, so the marker written in a
  string counted. The scan reads a script whole now (one RegEx for strings and comments), proved
  red first on the counterexample.
- VERIFIED and fixed (`7e4de2e53`): the holds at the contact, the first settle and reset left a
  creature moved without reset, or placed inside another node's tick, to the step's sweep, and a
  move after the player's watcher (a deferred call, a timer, a tween) went unseen. PlacementWatch
  (replacing PlayerPlacement) holds every watched body once a tick after all nodes, notes a
  creature it had to put in place, and at the next tick's start notes a creature the step took
  farther than the slack. MEASURED (a throwaway benchmark, 80 bodies, 2,000 rounds, headless):
  0.009 ms a round in the release template, 0.012 ms in the editor build.
- READ, now in the comments: the mode toggle also zeroes the server's velocities and makes the
  broadphase pairs anew (no Area3D in the game); Jolt keeps a kinematic transform as a target, so
  the at-once placement is GodotPhysics3D's.
- VERIFIED and fixed (`cb61fc252`): clip_children and a CanvasGroup take an internal shader of
  their own, 2D lights, particles and meshes other specializations, none drawn by the canvas stage
  and none in the game (searched); `test_load_job` refuses them now (`CANVAS_UNDRAWN`, proved red
  with a throwaway script). A hide of the backdrop later in a frame could show a subject for that
  frame: the backdrop's visibility_changed now drops it at once. A single line is a primitive,
  thin or wide (the comment was wrong, the coverage right).
- READ, no change: no regression of movement or the authority tick by the watcher; the cave plan
  at the way in is the director's in every case (edits do not enter `CaveSpawns.plan`); `held`
  means present, not complete, and two loaders can build the same library twice (no overwrite).

**Codex's read l** (the Ancients' ground-set design): the hybrid holds, the design is not yet
"bruchsicher". READ by it: a library counts as ready after a failed or empty load and is then built
on the main thread; `request` reads `library.json` on the main thread; `spawn` without
`when_loaded` builds in `_ready`; `AnimatedSprite3D.set_sprite_frames` stops the sprite (frame 0);
releasing needs owners, generations and every holder unwound (the loader's `kept`, the look's
textures and shader parameters, `ElementalActor.entry`, `ElementalPiece._layer_frames`);
`GeneratedWorld.terrain` holds staging chunks too and follows the player. Its smaller design: the
base held per active owner, further sets as validated resources with owner counts, availability
published by callbacks and the switch made inside `present`, the current set as the fallback;
packing later and through the art gates. It goes to the user with its open choices.

**main merged into the branch** (`a3c45117d`): the Git setup (addons, `.gitattributes`, LFS
pointers), the fragment spawn fix (`046bab7c9`: fragment and cave mobs placed before add_child)
and the multiplayer plan review. Tests after the merge: test_spawn_place 45, test_elemental 96
(it refused kieselmolch.gd before, through the watcher), test_actor_placement 14,
test_cave_creatures 118, test_load_job 90, test_cave_travel 111, test_creature_frame_loader.

**Traps met.**
- A worktree session's isolation guard refuses a command that names git twice, and a branch name
  with "git" in it counts (`feature/git-setup`): use its hash.
- After ten messages to other sessions since the user's last input, the app pauses further ones
  until the user writes again.
- A SceneTree test that awaits `physics_frame` resumes inside that signal: await `process_frame`
  before freeing nodes.

## 2026-10-15, afternoon: one lifetime for every creature library, an Ancient's ground sets round the figure

Files: `~/godot-build/readings/2026-10-15/` (d1, c14, p3, Codex's reads m, n, o). The user's
decisions of the day (AskUserQuestion): the ground sets within a radius around the figure (16 m,
hysteresis 8 m); release by owner counting for every existing and future creature library that
needs it; the FX strips packed later, at export; build now and commit after Codex's read; a draft
for one base entity and one base brain class for every mob first (kinds like Minecraft's,
capabilities such as interactable, attackable, stats), then the user decides; this session keeps
coordinating until the merge and hands over to a fresh session that loads the coordination mod
`duskroot-coord`.

**Measured before the build.**
- MEASURED (release template, headless): `ResourceLoader.load_threaded_request` of Gaiathyr's
  library.json (1.88 MB) returns in 0.012 ms on the main thread and is done after 5 frames; the same
  file read and parsed on the main thread takes 7.9 ms. A creature's request read its library.json
  on the main thread before (mob files 4 to 111 KB, the earth Elemental's 0.89 MB).
- MEASURED (release template, a window of 640x360, thermal level 0, one warm run): Gaiathyr's stone
  set, 128 strips, loaded on loader threads (16 in flight) in 178 ms, its SpriteFrames built on a
  worker in 17 ms; the body, 312 strips, 500 ms. READ (its library.json): the gaits 0.45, 0.9, 1.8
  and 4.2 m/s (the charge).
- READ: the earth Elemental's library names 16 layer strips whose cells are all empty (the hand
  hidden behind the body). Corrected 2026-10-16 (the earth elemental check, session cc6741ea):
  `AncientLook.strip_paths_of` skips such strips by their data (`drawn()`, `ancient_look.gd:96`),
  with no file check; all 1,272 named strips exist.
- READ (the PNG headers, width x height x 4 bytes): the creature libraries hold 4,139.8 MB of
  textures together; the overworld's mob kinds about 2 GB (Eisschnepfe 698.0 MB, the eight Slime
  forms 518.7, the fox and its juvenile 251.6, Kieselmolch 214.7, Glutkaefer 197.4, Moosling 73.5),
  the cave kinds 0.9 GB (Hohlspinne 450.9, Erzknacker 438.3, Glimmfalter 18.9), the earth Elemental
  1,270.6 MB. A kind loads 1,300 to 1,900 single frames.

**Built** (`cdcf4855c`, one commit, the two parts touch the same files): `CreatureLibraries`
(owners held weakly under roles, a sweep under the app, release after a grace of 20 s,
generations), ownership at the loader's request (chunks, caves, stages, the companion, the figure),
library.json on a loader thread, FAILED libraries built nowhere and their spawns skipped, strips
named only where a cell shows a frame; an Ancient's base (body, layers, default set) and every
further ground set as a part of its own, `AncientGround` (the sets of the biomes within 16 m owned,
those beyond 24 m let go), the change of set made inside `present`, the spawn's set loaded before
the spawn.

**Codex's read m** (gpt-6.1-sol, 16:39 to 16:43, the built diff), each finding checked in the code:
- VERIFIED, fixed: a loader taken out of the tree (a cave parks the overworld's director with its
  loader) took its running loads in `_exit_tree` without counting them and kept the ids of the
  builds it had waited for; such a library never finished. The settling moved to
  `NOTIFICATION_PREDELETE`.
- VERIFIED, fixed: a threaded load that failed was never taken (READ `resource_loader.cpp`: a
  request's token goes only with `load_threaded_get`).
- VERIFIED, fixed: a failure outlived its generation in `failed_roots`; it goes with the release and
  a later successful adoption.
- VERIFIED, fixed: a Glimmfalter swarm read its library before the failure check; a saved
  companion rejoined and built a failed library on the main thread (it stays away this session, its
  save untouched).
- VERIFIED, fixed: a ground set held already got no further owner; the radius read a 4 m grid over
  2 m cells and missed chunk arrivals.
- DISPROVEN: a slime's form change building in play (its element is set only at its spawn,
  `slime_brain.gd:147`, after the group's request). Kept by design: a class accessor builds on use
  as the last resort and notes it.
- Decided by the user: a kind released after its last chunk left loads again when the player comes
  back, as at its first encounter (which waited before the change too); loading a kind ahead of
  residency is a package of its own.

**Measured after.** MEASURED (c14, the probe editor build with the compile print, full screen,
Gaiathyr's stage, 90 s standing; the same options as c7, taken before read m's fixes, which touch
no draw): texture memory 2,858 MB against 5,465 MB in c7 (video 2,994 against 5,591 MB); 221
compiles, all in drawn frames 0 to 180; no library built on the main thread; no warning; the same
draw calls at the end as c7 (278).

**The script profile now** (p3: the installed editor engine under `-d`, headless, the walk of 120 s,
`--profile=10`; a profiled run is slower than a plain one, read the shares): with 21 slimes (a body
and a brain node each) `SlimeBrain._physics_process` takes 0.5 to 2.7 ms a frame with what it calls,
`SlimeMotion` 0.17 to 0.5, the Mooslings 0.1 to 1.6, the foxes 0.03 to 1.1; `PlacementWatch` 0.014 to
0.07 ms.

**Codex's read n** (the chunks leaving spread over frames, a design not built): hiding a leaving
chunk does not take its props out of the group queries (READ `ground_cover_props.gd:148-152` checks
the prop's own `visible`; the paving still feeds the gait, `world_gait.gd:92-100`,
`actor_contact.gd:332-336`; `ancient_trace.gd:25-38` and `ruin_sounds.gd:24-28` neither); the world's
fallback leaves a queue behind (`generated_world.gd:246,548-553`); a disabled body leaves the
physics space at once (`DISABLE_MODE_REMOVE`). One free a frame bounds the count, not the frame's
time (MEASURED d1: one free at most 5.709 ms). The package keeps these as its checks.

**Codex's read o** (the creature architecture draft): not to be released as drafted; a universal
`take_hit` changes the hit route, tick orders differ by kind, a clip's progress is simulation,
construction and wiring orders differ, random draws depend on seed, count, order and (the
Elementals) an instance id, a golden trace proves its scenarios only. Its points and the user's
decisions (a thin base with composed parts, separate traits, every kind in turn) are in
`Documentation/plan/creature-architecture.md`.

**Coordination.** The tunnel session (package 3, the tool Graben) and the flame elemental's
session have the rules of the plan's section 8 and wait for the merge; each owes a count run with the
compile print before its own merge (the tunnel's: the frame that applies a dig).

**Traps met.**
- Godot runs from different worktrees share one `user://` (the project's name): a test that creates
  and deletes worlds (test_cave_travel) failed once beside another worktree's run and passed alone.
- A session started before the coordination mod was installed has neither its hooks nor its tools.
- `/coord-allow` takes its argument literally: a trailing full stop is part of the glob.
- A MobDirector that never enters the tree never takes its loader and spawner in: a test frees them.

## 2026-10-15 evening and 2026-10-16: a kind loaded ahead of residency, the count runs of the flame fight and Graben

**Built (item 2 of the order, `c633be950`).** `KindsAhead`: the director owns the kinds of the
chunks within the active radius + 1 (role `ahead_ring`), laid ring by ring when the streaming
centre moves; a stage plans its resident area alone, a cave and a fallen-back world nothing.
Residency and the ring read one plan (`MobDirector.chunk_plan`); what a resident chunk asks for
that the ring did not hold is noted (`KindsAhead.unplanned`, refused by `test_kinds_ahead` and
`test_load_job`), a residency request that waits is noted with its wait (`waits`, `open`,
`report()`). `--no-kinds-ahead` leaves the ring out for a comparison. Codex's read p checked.

**Measured (the A/B, 2026-10-16).** MEASURED, release template, windowed 1280x800 (3D scale
0.50), cap 60, the slid walk at 3.9 m/s (the player's run), `--pace=160`, 240 s; a throwaway
subclass of `measure_play.gd` printed `KindsAhead.report()` at the reading's start (the world
start, then forgotten) and at its end. Runs k1 and k2 with the ring, k3 without (k2 spoiled
from 134 s for frames: the window was covered; its notes are whole; k3 had input beside it and
reached thermal level 1 at its end).

| | world start: waits / sum / longest | still waiting at the reading's start | the reading: waits / longest | last wait answered (process s) | unplanned |
|---|---|---|---|---|---|
| k1 ring | 8 / 20.6 s / 3.5 s | 28 | 14 / 3.9 s | 18.2 | 0 |
| k2 ring | 8 / 19.5 s / 3.3 s | 28 | 14 / 4.0 s | 17.7 | 0 |
| k3 none | 22 / 73.6 s / 5.3 s | 14 | 21 / 4.4 s | 194.1 | (nothing is planned) |

- With the ring every wait of the reading was answered in its first ~10 s (the start's tail:
  kinds east of the start and the Slime's stone and puddle forms); none in the 230 s after.
- Without it the waits went on in play (25.1, 30.6, 31.9 s) and kinds released behind the walk
  loaded again when it turned back (107.8 s: 2.1 s, 134.1 s: 1.4 s, 194.1 s: 1.4 s). With the
  ring one form was released and nothing loaded again.
- Texture memory: peak 2,812 MB with the ring (both runs), 2,750 MB without; 2,750 MB at the end
  of all three. Laying the ring: 79 times, at most 3.12 ms. No library built on the main thread.
- Frame times not separable (k1 busy median 6.15, p99 10.56 ms; k3 6.25 / 14.13 with input and
  heat). Not measured: the lead at a walk faster than the run (status effects up to x2).
- READ (`app.gd:502-503`): the world's reveal waits for `SharedPreload` and `RenderWarmup` only,
  not for the creature libraries, so 28 kinds were still loading when play began. The user
  (2026-10-16): the reveal waits for the start area's and the ring's libraries too (a package of
  its own), and the lead is read at x2 speed.

**The flame elemental's whole fight** (count run asked for by its session; branch head
`a4f472cbb`, then `4f060e029`, now in `main`). MEASURED, exclusive full screen 3840x2160, picture
3456x2160 at 3D scale 0.50, cap 60, terrain shadows efficient, thermal level 0; a throwaway
driver (`fight_count.gd`, a subclass of `measure_play.gd`) forced wake, blow, slam, throw, ember
rain, trail, rush, phase two, blow, ember rain, trail in a loop with the game's camera and HUD
and counted every frame the visible omni lights and those whose range reaches each terrain mesh.
- f1 (probe build, compile print, 150 s): 0 compiles and 0 first binds in the fight, no library
  on the main thread, `placed_late` empty, textures 2,156 MB constant. Visible omni lights at
  most 23 (never over the engine's 32); a terrain mesh reached by more than 8 in 4,697 of 9,002
  frames (52 %), at most 23. READ (`drivers/gles3/rasterizer_scene_gles3.cpp:76-100`): an object
  keeps the first 8 omni lights in the culler's pairing order and drops the rest, not the
  nearest or the brightest; `project.godot` does not raise the limit.
- f2 (release template, 150 s): mean 60.0 FPS, 1 % low 52.2, frame max 28.7 ms (an idle end),
  busy median 4.87 / p99 7.10 / max 11.0 ms; GPU busy 86 to 92 %. The blended fringe passes' own
  cost is not separable from 5 s GPU samples.
- The user then chose one budget for every creature's effect lights (`EffectLights`, at most 6,
  the newest win; the flame session built it). f3 (probe build, 150 s): 0 compiles in the fight,
  visible omni lights at most 11, a terrain mesh reached by more than 8 in 1,314 of 9,001 frames
  (14.6 %), at most 11 (the figure's own light, the player's, the blow flashes and the world's
  are outside the budget). f4 (release, 150 s): mean 60.0, 1 % low 52.1, max 21.5 ms, busy
  median 4.91 / p99 7.41 / max 15.9 ms, GPU 86 to 91 %.

**Graben's apply frame** (tunnel package 3, head `352217ac1`; `measure_dig.gd`: a 60-column
corridor over a chunk border, a 1,024-column chamber, an 18-column break-through). MEASURED,
the same full screen. g1 (probe build, compile print): 0 compiles and 0 first binds in the
reading, no library on the main thread, `placed_late` empty. g2 (release template):

| Stroke | click frame | its process scripts | frames click to last swap | slowest swap | world step max |
|---|---|---|---|---|---|
| corridor | 15.8 ms | 5.7 ms | 5 | 4.57 ms | 4.93 ms |
| chamber | 68.1 ms | 57.6 ms | 9 | 5.61 ms | 8.33 ms |
| break-through | 18.1 ms | 8.3 ms | 5 | 4.07 ms | 6.81 ms |

The chamber's click frame (the authority's submit of 1,024 columns) is the reading's one frame
over 33.3 ms; the tunnel session works on it. Each swap is one `WorldJobs` job, not split by the
3 ms budget (12 of 2,700 frames over it): item 3 of the order. The cutaway came on at the
break-through (43 ground materials to their twins) without a long frame. The probe build showed
one render phase of 74.4 ms at the corridor's swap with no compile; the release template did
not repeat it (cause unverified; the editor build's stalls, section 9).

**Tests.** `tools/check.py` failed on any line with `ERROR:`, and `test_creature_frame_loader`'s
deliberate probes print three engine errors (since `cdcf4855c`): a test now announces each error
it provokes (`EXPECTED ERROR: <start of its text>`) and the check allows one matching error line
per announcement (`a8a751e49`, the user's choice). After `main` was merged in (`39ab1a569`):
`test_kinds_ahead` 16/0, `test_load_job` 91/0, `test_creature_frame_loader` 102/0.

**Traps met.**
- A teleport made outside a physics tick (in `_process`) lands in `ActorContact.placed_late` even
  with `contact.reset()`: `PlacementWatch` compares the server with where the body stood after its
  own tick. A measuring driver moves bodies at a tick's start (`physics_frame`).
- zsh does not split an unquoted variable into words (`set -- $pair`): an option went into a
  run's label instead of its arguments. Pass options as separate words.
- macOS has no `timeout`: `perl -e 'alarm shift; exec @ARGV' <s> <command>` caps a Godot run.
- A session started Godot while the lock was held (it read the board before the lock was taken);
  `run_play.sh` refused the reading, nothing was spoiled.
- Someone at the machine covering the window ends drawing (render 0, GPU 0 %): the frames of such
  a reading do not count from that moment.

## 2026-10-16, evening: the reveal waits for the start's creature libraries; count runs for Riftweave and the earth Elemental

**Built (branch `perf/start-creatures`, on `perf/kinds-ahead`).** The App gives the load its
`MobDirector` as a third source of the warm-up phase (`MobDirector.counters`: the ring's libraries,
`KindsAhead.counters`, which hold the resident area's kinds from the same plan, and the mounting's).
A library that failed counts as done; Slime sites whose forms are not named yet count one more.
Fail-safe: the reading lays the ring itself; where no ring can be laid or the director is kept off
(a stage) nothing holds the reveal (a first version held the elemental stage's load for good:
`test_elemental` showed it); a library released while the load waits is asked anew with the centre
standing (Codex's read q, CONFIRMED red in `test_kinds_ahead` without it: the load held at (0, 1)).
`measure_play.gd` reads `--speed=<m/s>` and prints `KindsAhead.report()` at the reading's start and
end (agreed with 6s).

**Measured.** MEASURED, release template, windowed 1280x800 (3D scale 0.50), cap 60, the slid walk,
`--pace=160`, mains power, thermal level 0:

| Run | world start: waits / still waiting at the reveal | the reading: waits | laid / peak | textures at the reading's start |
|---|---|---|---|---|
| k1 (before, 3.9 m/s, 240 s) | 8 / 28 | 14 (first ~10 s) | 79 / 2.42 ms | 1,846 MB |
| k5 (the gate, 3.9 m/s, 120 s) | 38 / 0 | 0 | 41 / 2.15 ms | 2,467 MB |
| k6 (the gate, 7.8 m/s = x2, 240 s) | 38 / 0 | 1 (a Slime form, 1.3 s) | 158 / 2.31 ms | 2,467 MB |

- With the gate no creature waits after the reveal at the run's speed; every start wait lies behind
  the loading screen. How much longer the loading screen stands is not measured.
- At twice the run one wait in 240 s: the Slime's magma form at chunk 5,5 (1,285 ms). A site's forms
  are named only once the plain Slime is loaded, and the ring lies one 16 m chunk ahead, which the
  walk crosses in about 2 s at 7.8 m/s (a calculation from the speed and the chunk size).
- Frames: k5 max 19.8 ms, busy p99 10.18 ms; k6 max 26.8 ms, busy p99 12.19 ms; none over 33.3 ms.

**The Rissgeflecht screen** (count run asked for by its session, plan section 8 rule 3: a new
full-screen layer; `feature/riftweave-screen` `8abbf0bd5`). A throwaway driver
(`riftweave_count.gd`, measure_play.gd standing) drove the session's list twice (open, a stage taken,
moves, the deep, the detail page, turns, strand changes, the other panel kinds, back, refunds,
closed). MEASURED, exclusive full screen, picture 3456x2160 at 3D scale 0.50: 0 compiles and 0 first
binds in the reading, at the first opening too; no library on the main thread. Release: mean 60.0
FPS, max 22.3 ms, none over 33.3 ms. Two first-time frames: the first detail page 22.3 ms (scripts
18.1 ms, textures +2 MB; its session reads it as the font's glyph cache), and one of 19.0 ms render
that its session showed to be the world start's creature loads (textures rising in the first 6 s of
play on `main`, which the gate above ends). GPU busy 86 to 90 % open and closed alike (5 s samples).

**The earth Elemental's stage** (asked for by its check session; `main` `804e03b76`, the fight
driver with the arts columns and shell). MEASURED, the same full screen: 0 compiles in the reading,
the guard lists empty, textures 2,310 MB constant, `EffectLights.shown()` at most 6 (56 frames), a
terrain mesh reached by more than 8 omni lights in 129 of 9,002 frames (1.4 %, at most 10). The
stage's settle frames (after `app.begin()`, where the figure spawns): the longest 42.1 ms on the
release template (47.7 ms on the probe build), against 25.6 ms on the flame stage; cause not read,
handed to the earth session.

**Graben's click-cost fix re-read** (tunnel session, `542ba1991`, now in `main`). MEASURED, release,
the same full screen, mains power, two runs: the chamber's click frame 34.7 and 33.6 ms (process
scripts 25.6 and 24.6 ms) against 68.1 ms (57.6) before; still the reading's one frame over 33.3 ms;
corridor and break-through unchanged within these runs.

**The world start's length with the reveal's wait** (`measure_play.gd` prints each load phase from
the request, `b7007f535`). MEASURED, release, windowed 1280x800, standing, three alternating pairs,
thermal level 0 (one start at 1), `--no-kinds-ahead` as the run without the wait (no ring, so
nothing holds the reveal):

| Run | terrain phase ends | warm-up phase (to the reveal) | ready after the request |
|---|---|---|---|
| l1 / l3 / l5, the wait | 7.38 / 5.99 / 5.39 s | 3.83 / 4.15 / 4.36 s | 11.47 / 10.39 / 10.14 s |
| l2 / l4 / l6, no wait | 4.64 / 5.77 / 4.59 s | 0.30 / 0.37 / 0.42 s | 5.16 / 6.46 / 5.26 s |

The wait for the start's creature libraries adds 3.5 to 4.0 s to the world start (the warm-up
phases' difference); a world start has no deadline (the user, 2026-10-09). The terrain phase (4.6 to
7.4 s) is what a chunk cache on disk would shorten (plan section 6, items 3a and 5a, the user's
decisions of 2026-10-16).

## 2026-10-16, night: the terrain edit's swap by part, chunks leaving in two steps, two re-reads

**The terrain edit's swap by part** (plan section 6, item 3; `measure_dig.gd`, release template,
12 swaps, temporary prints in the swap, not committed). MEASURED: a chunk's swap costs 1.2 to 5.6 ms
in all; the mesh 0.6 to 3.8 ms, the floor's collision about 0.7 ms a quarter (all four quarters 2.7
to 2.8 ms, the faces themselves 0.15 to 0.23 ms of it), the sides 0.07 to 1.35 ms, pools, spray,
steam and the water fill under 0.15 ms. The world step's longest frame 7.8 ms, over its 3 ms budget
in 11 of 2,700 frames. Codex's read r (READ in the engine's source): a concave shape's BVH is built
on the main thread whichever thread calls `set_faces` (`PhysicsServer3DWrapMT` with
`run_on_separate_thread` off), so a worker cannot take it; only spreading a chunk's shape builds
over earlier frames would. The user kept the swap as it is ("chunks leaving first; the edit swap
stays as it is").

**Chunks leaving, before** (`x1_detach`, release, exclusive full screen, the walk of 120 s, a
throwaway probe that took each body out of the tree and freed it at once). MEASURED over 190
chunks: out of the tree a median 0.016 ms, at most 0.078 ms; freeing a median 0.65 ms, p95 1.69 ms,
at most 2.39 ms. The ring's trailing row leaves together as the walk crosses a chunk border: 38
frames lost 4 to 6 chunks at once, and their freeing cost 6.05 to 8.89 ms in the worst frames (the
world step in those frames a median 4.79 ms, at most 11.78 ms).

**Built (branch `perf/edit-swap`).** `ChunkDepartures` (`game/scripts/world/chunk_departures.gd`):
`GeneratedWorld._detach` takes a leaving chunk's body out of the tree at once (it leaves every
group, the physics space and the picture in that frame) and the departures free one body a frame,
stepped at the top of the world's `_process`, before its fallback return. Fail-safe: a fallback
and a shut free what waits; the departures free the rest when they are released (a world freed
while parked); a body freed elsewhere meanwhile is skipped. Codex's read s (node lifetimes): no
regression; every later reader of a chunk body checks it is still the resident one or looks it up
by key (rebuilds, water plants, cover, shadows), the eviction's listeners hold their own nodes,
exit effects (groups, an Area's `body_exited`, particles, the leaf tween) come at once instead of at
the frame's end with no consumer that minds; `free()` from `_process` on a body out of the tree is
safe. Its one finding held: the test proved the world's wiring by a search of the source. Now
`test_chunk_departures` drives a bare `GeneratedWorld`'s own `_detach`, `_process`, `shut` and
`fail`, and checks that a leaving body's collision leaves the physics space at once (13/0; 6 of
them red with the old `_detach`'s `queue_free`); `tools/check.py` runs it.

**Chunks leaving, after** (`x2_departures`, 2026-10-18, the same walk of 120 s, release template,
exclusive full screen 3456x2160 at 3D scale 0.50, mains power, thermal level 0 throughout, no other
heavy process; `x1_detach` ended at thermal level 2 and carried its probe's prints). MEASURED, the 38
frames in which 4 to 6 chunks left at once (both runs: 200 chunks resident, 38 such frames):

| Run | world step median / p95 / max | process scripts median / p95 / max | busy median / p95 / max |
|---|---|---|---|
| x1, freed at once | 4.79 / 11.35 / 11.78 ms | 7.71 / 14.51 / 15.05 ms | 14.25 / 26.35 / 36.39 ms |
| x2, one a frame | 1.18 / 3.14 / 3.58 ms | 3.41 / 5.05 / 5.55 ms | 9.89 / 12.10 / 13.60 ms |

The freeing moved to the frames after: their process scripts (rows 1 to 8 after a departure) a
median 2.53 ms against 1.67 ms before, p95 4.82 ms, at most 5.96 ms. The whole reading: mean 60.0
FPS, 1 % low 52.7 (47.0 before), max 21.4 ms (36.5 before), busy p99 12.72 ms (18.12 before), the
world step at most 4.9 ms (11.8 before), none over 33.3 ms.

**Re-reads for other sessions.** The Rissgeflecht screen's glyph fix (`2287c7ee6`, `r3_release`,
the same full screen): the first detail page 14.9 ms against 22.3 ms (scripts 4.3 against 18.1 ms);
done. The earth Elemental's stage, a spawn probe (`e3` to `e8`, throwaway prints): adopting the
earth library 0.01 ms, the stage's build and spawn about 1 ms; neither is the long frame.
**OPEN POINT** (the earth session asked to record it; the user: no frame probe now, cleared at the
latest in the reading before the alpha): the stage's settle frame 3, right after `app.begin()`,
29 to 41 ms (31.4 ms release; the flame stage 25.6 ms), and settle frame 78, 36 to 46 ms on the
probe build (42.1 ms release, in 4 of 6 runs), about 0.2 s before the earth library is adopted; the
loader's `_process` under 3 ms in those frames. Cause not read.

**The cave-view leftovers' count run** (2026-10-17, asked for by their session;
`feature/a48-cave-view-leftovers` `44e8efdbd`: three new spatial shaders, a Riss-Sog discard line in
the creature shaders and the shader fire, five unused generated looks removed, `CutawayPieces` on
`frame_pre_draw`). MEASURED, exclusive full screen, picture 3456x2160 at 3D scale 0.50, the probe
build: the cave passage both ways (`--cave=20,60`) and the flame fight (five loops of its parts,
`--lights`) compile nothing and bind no version first in the reading (82 versions, all bound before
it); `EffectLights.shown()` at most 6, a terrain mesh reached by more than 8 omni lights in 1,434 of
9,002 frames (at most 11). Release, the cave passage: mean 60.0 FPS, the way in and out at most
26.2 ms (flush 17.8 ms as the cave is freed on the way out); one frame of 69.7 ms (render 64.9 ms)
9 s after the return with nothing changed in the scene, during a Blender render at 97 % CPU
(UNVERIFIED as its cause); GPU busy median 84 %. Release, the fight: two runs spoiled (a Blender render
at 97 % CPU and thermal level 2; then the exclusive full screen lost and input on the machine), not
counted. Repeated clean on 2026-10-18 (mains power, thermal level 0, no Blender, no input): the
cave passage mean 60.0 FPS, 1 % low 54.4, max 20.2 ms, busy p99 10.53 ms, flush at most 10.6 ms (the
cave freed on the way out), GPU busy median 87 %; the 69.7 ms frame did not come back. The fight
mean 60.0 FPS, max 21.4 ms, busy p99 7.16 ms, render p99 4.70 ms, GPU busy median 89 % (on `main`
`4f060e029`, run f4: max 21.5, busy p99 7.41, render p99 4.11, GPU 87 %), textures 2,342 MB against
2,224 MB; none over 33.3 ms.

## 2026-10-18: the chunk cache in memory (plan item 3a)

**What a generation task costs, by part** (scratch script, headless, the editor build, seed 1, 50
chunks: the 25 round the spawn and 25 at x 10 to 14, the generator's caches warm, one thread;
another session's Godot ran beside it, so the shares are firmer than the milliseconds). MEASURED: a
task 284 ms a chunk; the contour mesher 214 ms (75.6 %), the props plan 23 ms (8.2 %), the shadow
walls 19.8 ms (7.0 %), the ring of generator cells 7.6 ms, the chunk state 5.0 ms, the admission's
fields 4.3 ms, the hash 3.0 ms, the borders 2.8 ms, the shore 1.8 ms, the snapshot 0.9 ms, the
pools 0.5 ms. In the game (release template, `x2_departures`) a task's own time reads a median
196 ms, p95 409 ms.

**What a cached chunk holds.** MEASURED (same script): the worker's whole output held live is
8.5 MB a chunk (static memory); `var_to_bytes` of it a mean 6.5 MB, and not lossless: the props plan
holds the catalogue's prop dictionaries with their textures (objects keep only their id). The
mesher's pieces with the ring, the windows and the shadow walls: a mean 3.36 MB as bytes (median
2.95, max 7.27), with zstd 0.425 MB (12.7 %; pack 5.1 ms, unpack 1.7 ms; FastLZ 0.75 MB, deflate
0.45 MB at 35 ms a pack). `merge(pieces)` 0.96 ms; the mesh rebuilt from the decoded pieces equals
the mesher's 50/50, the props plan run again on the decoded ring equals the first 50/50. READ in
the engine (`cowdata.h`, `variant_call.cpp`): `compress()` leaves its array at 1.5 times its size,
the blob built from it is allocated at its size, so the budget's count is the memory held.

**Built** (`perf/chunk-cache`, `ChunkCache`; plan section 6, item 3a). Codex's read t of the
design (READ: no hidden input of the mesher beyond the ring, the origin, the edge seed and the two
windows; `==` on the windows sound; no shared state off the main thread) and two findings taken: a
world that closes keeps its entries, the results of released tasks are not stored. Codex's read u
of the diff: one cache budget per world was in fact two (`WorldSpaces.open()` calls `close()`, which
replaced the cache after the overworld had taken it; the cache now belongs to the overworld and
caves get its), misshapen or forged entries could pass (a second checksum over the raw bytes, the
pieces' shape down to what `merge()` reads, re-read v), and `measure_play.gd` could count a later
request of a chunk from an earlier one (released requests and a world swap now reset it).
`test_chunk_cache` (36 checks, in `check.py`) is red without the cache (`--no-chunk-cache`: walking
back 0 hits); `test_cave_travel` checks that a cave entered again takes its chunks from the
overworld's cache. The user chose the budget: 128 MB.

**The effect** (`p1` to `p4`, `s1`, `s2`; `run_play.sh`, release, exclusive full screen, picture
3456x2160 at 3D scale 0.50, cap 60, efficient shadows, 120 s each, mains power, no Blender in the
runs; a Blender batch of another session before them, so `p1` warmed to thermal level 2). MEASURED,
the walk turning round every 160 m (`--pace=160`, about 31 % of the chunks asked for come back),
with and without `--no-chunk-cache` in alternation:

| Run | cache | thermal | chunks asked | hits | a task's own time ms median / p95 / max | request to resident ms median / p95 / max | CPU s a second, whole process | frame max | busy p99 |
|---|---|---|---|---|---|---|---|---|---|
| p1 | on | 0 to 2 | 192 | 60 | 180 / 616 / 774 | 267 / 934 / 2902 | 0.877 | 42.1 ms | 15.85 ms |
| p2 | off | 0 to 1 | 193 | | 208 / 576 / 897 | 367 / 851 / 1049 | 0.936 | 20.8 ms | 11.33 ms |
| p3 | on | 0 to 1 | 194 | 60 | 171 / 485 / 834 | 266 / 817 / 988 | 0.850 | 21.2 ms | 11.39 ms |
| p4 | off | 0 to 1 | 193 | | 197 / 586 / 828 | 350 / 833 / 983 | 0.939 | 19.8 ms | 10.81 ms |

The chunks that came from the cache alone: a task's own time a median 49 and 52 ms (p95 69 and 72,
at most 73 ms) and the way from the request to resident ground a median 150 and 166 ms, at most 267
and 284 ms. The tail (p95, max) is the fresh chunks'. The cache held 56.9 MB in 153 entries and
59.0 MB in 157 (0.37 MB a chunk in play). `p1`'s five frames over 33.3 ms (at most 42.1 ms) stand at
117.7 to 118.3 s with no chunk work in them (no job waiting, the world step 1.5 ms), physics scripts
14 to 20 ms and render 12 to 13 ms, at thermal level 2; `p3` at the same place read 21.2 ms (LIKELY
the heat, not the cache). The main thread's share is unchanged (0.390 to 0.398 CPU s a second in
all four); the whole process used 0.06 to 0.09 CPU s a second less with the cache.

The straight walk (`s1` with, `s2` without; nothing comes back, so every chunk is packed and none
taken): 200 chunks each; a task's own time 184 / 374 / 605 ms against 170 / 352 / 586 ms, the request
to resident 285 / 600 / 1518 ms against 281 / 584 / 1451 ms; the whole process 0.942 against 0.921
CPU s a second (the packing, about 0.02); the cache 62.5 MB in 225 entries (0.28 MB a chunk). `s1`
has one frame of 73.0 ms at 98.2 s, its render 63.9 ms, with no chunk work, no job, no new texture
in it: the long render phase seen once before (69.7 ms on 2026-10-17), cause not read (UNVERIFIED;
no frame probe now). `s2` had an input on the machine about 54 s into it (the HID idle time at its
end); its frames show no lost full screen.

**A resident chunk's memory** (the user's follow-up, "measure after 3a"). MEASURED (scratch script,
headless, the editor build, the 25 chunks round the spawn built as the world builds them): a
resident chunk holds 14.0 MB of static memory (its row's data 9.2 MB, the body with its collision
and nodes 5.0 MB more); of its metadata `mesh_data` is 7.0 MB as bytes, its per-cell pieces 3.4 MB
and the merged surfaces 2.8 MB the largest parts.

## 2026-10-18, evening: the count run of spells v1 package 7

Asked for by the spells session (`feature/spells-v1` `a1ab8bf1f`: lightning ribbons with an
`EffectLights` light a strike, the Rissschild in two passes with a `hint_screen_texture` shimmer,
the Bruchwelle's pressure wave, the charge runes, Glutatem flipbooks, Erdstoss v2, rift_smoke,
break_dust). A throwaway driver (`spells_count.gd`, measure_play.gd standing at the start) cast every
v1 spell in turn through `RiftToolMagic.press` / `let_go` with the use action held and the developer
switch on: the bolt in all eight elements, the discharge charged 75 frames, the shield held 90, the
breath held 80, Erdstoss, Bruchwelle; three to four rounds in 150 s. Exclusive full screen, picture
3456x2160 at 3D scale 0.50, cap 60, efficient shadows, mains power, thermal level 0, no Blender.
A first pair of runs did not hold the held spells (`RiftToolMagic.tick` lets go while `tool_use` is
not held; the driver's fault, fixed); the second release run is clean from 30 to 133 s only (a
higher render median before, an input on the machine and the lost full screen after).

- MEASURED, probe build, both runs: one compile and first bind in play, the same program, an
  engine-written material (unshaded, vertex colour, UV, both sides, no alpha scissor) 7 to 8 frames
  after the first bolt's press, never again; that frame 89.9 ms on the probe build, 21.1 to 23.4 ms
  on the release template. LIKELY the bolt's aura: `SpellSprites.follow()` starts it see-through,
  drawn with the sprite's own material (blend, Y billboard, nearest), a combination
  `GeneratedLooks.LOOKS` lacks (READ; section 8 rule 2); handed to the spells session.
  Nothing else compiles: the shield with its screen texture, lightning, runes, flipbooks, wave.
- MEASURED: `EffectLights.shown()` at most 1, visible omni lights at most 2, a terrain mesh reached
  by at most 2.
- MEASURED, release: median 16.67 ms, p99 18.6 ms, none over 33.3 ms; the held shield's render phase
  a median 2.76 ms against 2.75 ms in the frames before its press, frame max 19.1 ms. Every
  Bruchwelle's release frame runs physics scripts 5.9 to 7.9 ms (a frame of 21.4 to 23.2 ms, the next
  one's flush 3.4 to 7.3 ms), every Erdstoss's 3.2 to 4.9 ms; cause not read.
- The re-read on `6fa54500e` (the aura's look in `GeneratedLooks`, the spell sounds). MEASURED,
  probe build, every spell cast and held: 0 compiles and 0 first binds in play; the first bolt's
  frame at most 19.4 ms. The Bruchwelle's release frames still read 21.9 to 23.9 ms (physics scripts
  7.1 to 9.4 ms), with the spells session.
- The shield's GPU cost, one release pair (the user, 2026-10-18): the shield held in about 95 % of
  the frames against the same stand without casting. MEASURED: GPU busy 86 % in every 15 s window
  against 88 to 91 %, render median 2.84 against 2.93 ms, frame max 19.5 against 20.2 ms, none over
  33.3 ms. The held shield raises nothing measurably at this picture size; the difference lies
  within the day's spread between runs (85 to 91 %), so its cost is below what the counter separates.

Readings and report: `~/godot-build/readings/2026-10-18/spells-v1-p7/` (`REPORT.md`).

## 2026-10-18 to 20: a resident chunk's memory (plan item 3b)

**What each part holds and who reads it** (scratch script, headless, the editor build, seed 1, the
25 chunks round the spawn built as the world builds them, efficient shadows; each part taken off
in turn, the drop of the static memory a chunk). MEASURED: a resident chunk 14.4 MB; the merged
surfaces 3.40 MB, the merged floor with the meta `faces` (one buffer) 0.50 MB, the merged steps,
walls and rails 0.00 MB (a packed array's `duplicate()` shares its buffer until a write, so the
shapes hold the same ones), the shadow walls 0.29 MB, the pieces 4.28 MB, the ring 0.15 MB, the
meta `cells` 0.07 MB, the props plan 0.015 MB, the other metadata 0.13 MB, the ground mesh 1.99 MB
and the shadow walls' mesh 0.25 MB (the headless renderer's copies; READ: the GL renderer keeps no
vertex data, `drivers/gles3/storage/mesh_storage.h`, and neither does `ArrayMesh`), the floor's
collision 2.05 MB, the step, cliff and rail collision 0.89 MB (READ: `ConcavePolygonShape3D` keeps
its `faces` beside the physics server's copy). The uses' costs a chunk: `merge(pieces)` 1.0 to
1.4 ms, the shadow walls 21.7 to 25.9 ms, zstd packing of the pieces and the ring 6.4 to 7.4 ms
(3.42 to 0.43 MB), unpacking 2.7 to 3.0 ms. READ (Codex's read w found no reader missed): the
merged copy is read only while a body is built or swapped and by the shadow walls' worker when the
walls are missing (a changed setting); the merged floor and `faces` by nothing; the pieces and the
ring by the edit rebuilds, the floor's collision parts and the waterfalls.

**The user's choice** (2026-10-18, asked with the alternatives: the pieces kept only as the chunk
cache's blob, one copy with a cell index): the merged copy goes once a body is built; the shadow
walls stay; the collision's copies are a package of their own, later (physics, on the user's word).

**Built** (`perf/resident-chunk-memory`, `TerrainMeshData`; plan section 6, item 3b, section 8
rule 12). Codex's read x of the diff: no production regression; its two test gaps were fixed (the
waits fail when the world does not settle, the cliff collision is compared face for face, every
chunk an edit reaches must have swapped). `test_resident_chunk_memory` (25 checks) is red without
the change and with `--keep-mesh-copy`; `test_cliff_drops` 31/0, `test_chunk_plans` 22/0,
`test_cave_travel` 112/0. Headless after the change: 10.5 MB a chunk.

**In a window** (`run_play.sh`'s state and samples, a throwaway driver printing the footprint and the
bodies holding the copy after the reading; the editor build, exclusive full screen, picture
2940x1837 at 3D scale 1.00, cap 60, efficient shadows, the walk of 120 s, 468 m, mains power).
MEASURED: at the world start (25 chunks) 536 MB of static memory with the change (`t1`, `t1b`)
against 634 MB with the copy (`t2`), 98 MB or 3.9 MB a chunk; at the walk's end 666 and 667 MB with
35 chunks (none holding the copy, `remerged` 0) against 740 MB with 34 (all holding it); the
process footprint at the end 4,482 and 4,648 MB against 4,779 MB. The frames of these runs do not
count: in `t1` the window drew nothing (render 0) with input on the machine, in `t1b` and `t2`
another session's Godot ran beside them (a side log of the processes every 5 s; the session was
listed under the other machine name, which the lock does not refuse) and `t2` had input and
thermal level 2. The release reading of the frames and of the edit swap's frame is owed (a quiet
window; the user chose memory only for 2026-10-20).

Readings: `~/godot-build/readings/2026-10-20/3b/`.

## 2026-10-20: the collision's copies (the follow-up of plan item 3b)

MEASURED (scratch script, headless, the editor build, the 25 chunks round the spawn built the staged
way after item 3b; static memory): a chunk's collision holds 2.94 MB in 7.7 shapes and 17,186
triangles (the floor 12,005, the steps 2,445, the cliffs 1,368, the rails 1,368). The same faces given
to server-only shapes take 2.165 MB (132 bytes a triangle; made in 4.83 ms a chunk); freeing the
collision nodes while the faces arrays are still held frees 2.202 MB (0.036 MB beside the server's
data); letting the arrays go frees 0.738 MB more (their payload 0.590 MB). READ: the server
(GodotPhysics3D: the setting DEFAULT resolves to it, Codex's read y) builds its own vertices, faces
and BVH from the array (`godot_shape_3d.cpp:1597`), the resource keeps the array
(`concave_polygon_shape_3d.h:40`); in the game only tests read the terrain shapes' faces.

Codex's read y of the two ways to drop the resources' copy: server-only shapes on a chunk body's RID
would have to stay the only shapes of that body for good (`CollisionObject3D` addresses its node
shapes by an index it counts itself, `collision_object_3d.cpp:617-685`), a body's freeing does not
free their RIDs, and a populated shape set to empty keeps its old data; an engine patch dropping the
array after the upload loses the debug view, the gizmos, saving and navigation baking from the shapes
and needs the setters that resend the faces guarded; with Jolt the server keeps the same array, so
neither saves anything there. The user (2026-10-20): left as it is.

## 2026-10-20, afternoon: the count run of the cave waters, the release reading of item 3b

One window on the user's word, other sessions paused, a side log of the processes and the input
idle time every 5 s beside every run (`run_play.sh`'s states and samples; exclusive full screen,
picture 2940x1837 at 3D scale 1.00, cap 60, efficient shadows, mains power).

**The cave waters' count run** (`feature/a48-cave-waters` `d65feafd7`, run in its own worktree; a
throwaway driver on `measure_play.gd`'s passage `--cave=20,100` through rift r.-2.4, flame, tier 2,
two lava pools, 1,360 m from the start, which puts the body beside the first pool once the cave is
ready). MEASURED, probe build (`c3`, clean): 0 compiles and 0 first binds in play through the way
in, the stand by the lava pool with its `CaveLavaLight` shown, and the way out; visible omni lights
at most 7, per terrain mesh at most 4 reaching it (the engine's 8), one lava light. Release (`c4`,
clean up to about 95 s): the entry frame (the way in asked, the cave's plan on the main thread)
52.1 ms with process scripts 42.1 ms, the arrival 43.2 ms (process scripts 28.7, render 13.1, the
cave's textures +66 MB), the stay by the pool no frame over 19.2 ms; `world_wind` 0 in every frame
inside the cave after the first and easing back outside. The cave session took the entry frame
into a package of its own (the plan on a worker). The probe build showed one render phase of
78.0 ms where the body was put by the pool (a jump: four new draws, +574 KB of buffers, no compile);
the release run had no such frame. Two earlier probe runs did not count: in `c1` the counter did
not run (a passage is a stand, which calls no `_steer`), in `c2` the driver read a global shader
uniform every frame, which only an editor may.

**Item 3b, release** (`--keep-mesh-copy` against the change, in alternation; the walk of 120 s;
`r3` was spoiled by input and taken again as `r3b`). MEASURED:

| Run | copy | process footprint at the end (35 chunks) | FPS | busy median / p95 / p99 | 0-45 s busy median | 45-120 s busy median | slowest sides job |
|---|---|---|---|---|---|---|---|
| r1 | dropped | 4,653 MB | 55.0 | 13.18 / 27.93 / 36.11 ms | 6.89 ms | 16.74 ms | 3.0 ms |
| r2 | kept | 4,786 MB | 56.7 | 11.81 / 24.72 / 33.30 ms | 6.30 ms | 15.27 ms | 3.0 ms |
| r3b | dropped | 4,611 MB | 52.6 | 12.63 / 31.19 / 39.69 ms | 6.80 ms | 17.81 ms | 3.2 ms |
| r4 | kept | 4,763 MB | 56.8 | 11.17 / 24.05 / 32.45 ms | 6.46 ms | 15.56 ms | 3.1 ms |

The footprint is 133 and 152 MB lower with the change, 3.8 and 4.3 MB a chunk. All four runs hold 60
FPS for 45 s and then turn bound by the graphics chip and the heat (render 6 to 9 ms, idle about 0,
thermal level 2 at every end). In the cool part the change's runs read a busy median 0.3 to 0.6 ms
higher with the same render phase; in the hot part every phase is higher in them, the render phase
too. READ: the change adds no work a frame (it erases five keys at the end of a chunk's last build
stage); the cause of the gap is UNVERIFIED (the heat state between runs is not measured finer than
the thermal level). The edit swap (`measure_dig.gd`, `d1` with the change, `d2` without, `d2` with
input during its chamber stroke): every swap job 1.7 to 7.7 ms against 1.5 to 6.0 ms, the strokes
5, 8 and 6 frames from the click to the last swap against 6, 8 and 6. The chamber's click frame read
289.8 ms (process scripts 244.1 ms) and 246.8 ms (213.9 ms) in both: not the change, and far above
the 34.7 ms of 2026-10-16 (cause not read).

Readings: `~/godot-build/readings/2026-10-20/cave-waters/` and `.../3b/`.

**The cave plan on a worker, its count run** (asked by the cave-plan package, branch
`claude/elegant-northcutt-03fd67` `5f6ed0782`: `WorldSpaces.enter` starts a `CavePlan.Job` on the
worker pool instead of `CaveLayout.create` with the finds, chamber and spawns in the key's frame;
the same rift, driver and window as `c4`). MEASURED, release (`p1`, input on the machine at about
the entry): no frame over 18.2 ms round the way in (`c4`: 52.1 ms), the passage from 19.9 to 32 s at
most 21.7 ms against `c4`'s 52.1 and the 43.2 ms arrival; closing to loading 0.90 s as in `c4`, so
the raster did not wait for the plan. Probe build (`p2b`): 0 compiles and 0 first binds in play; its
window drew from 20.9 s on only, so the proof covers the passage, the stand by the lava pool and the
way out, not the first 20 s in the overworld (`p2` did not count: its window stopped drawing at
10.5 s). Readings: `~/godot-build/readings/2026-10-20/cave-plan/`.

Every run of this window had a side log of the processes and the input idle time; input on the
machine spoiled `r3`, `p2` and parts of `c4`, `d2` and `p1`, and a locked session stops a reading
(`run_play.sh` refuses it; `c3` began before the lock and its frames do not count).

## 2026-10-20, evening: Graben's chamber click and the lake gate search

The chamber's click frame (the authority's submit of 1,024 hollow columns, `measure_dig.gd`) read
247 to 290 ms in the afternoon window against 34.7 and 33.6 ms on 2026-10-16; the corridor's and the
break-through's process scripts read 13 to 19 ms against 4.9 and 8.8 ms.

**The cause.** READ (git): `e0fdaa94e` (underground water, in `main` through `e9a17a122` on
2026-10-16 at 23:06, after the re-read on `542ba1991`) made `TerrainHollowOps.submit` hand
`changed+hollowed` to the water model instead of `changed` (empty for the chamber, so the model
returned at once), and `WorldUndo` the same. MEASURED (headless, editor build, `main` `1beef7a89`, a
scratch driver running the click's calls one by one with a timer round each; three runs): the click
241 to 254 ms, of it the authority's submit without the water 21 ms and the water's update 223 to
228 ms, nearly all of it `TerrainWaterGates.near` (217 to 225 ms, 0 gates found): every seed's 3x3
neighbourhood read in full, 9,216 visits of 1,251 columns, each place through `level_at` (the
changed test with `mouth()`, heights through the `blocked` test). The undo of the chamber 70 ms
(the search 60 to 64 ms). The physics phases of the click row (15 to 25 ms) are the catch-up after
the long frame: the row's `ticks` read 8 against 2 on 2026-10-16. Codex's read (codex-peer ask):
both shortcuts exact, nothing else on the click's path grew by a like amount; the other callers of
the search are area edits, structure footprints, undo and a world's load (`solve_all`).

**Built** (`perf/graben-chamber-click` `5fe345350`, the user's choice of both measured options:
each column once took the search to 26.6 ms, beside a lake only to 1.45 ms). `near()` reads each
column round the seeds once; `level_at` (the gates' flood too) answers at once where
`TerrainWaterGates.beside_lake` finds no natural lake water on a DIRS4 neighbour (plan section 8,
rule 14). `test_underground_water` 50/0: the gates equal the full search's for a trench and a tunnel
dug from a lake's shore, the tunnel's seeds given twice and a chamber far from any lake; red before
the change in two checks (the doubled seeds 431 reads against 221, the far chamber 114,872 reads
against none). `test_water_model` 77/0, `test_water_fit` 60/0. Headless after (other sessions'
Godot and Blender beside it): the click 29.8 ms (the search 1.66 ms), its undo 9.8 ms, the corridor
4.1 ms, the break-through 5.9 ms.

**The re-read.** MEASURED, release template, exclusive full screen, picture 3456x2160 at 3D scale
0.50 (as in the 34.7 ms run of 2026-10-16; the afternoon window's 247 to 290 ms were read at 2940x1837 and 1.00), cap
60, efficient shadows, thermal level 0, **battery power** (the earlier readings on mains), no other
Godot at either run's start or end, no input during the strokes. `g2` is clean in its side log; in
`g1` another session's Godot (the editor build, 21 % CPU) stood beside the reading at 22:11:45, near
the chamber's stroke, so `g1` does not count as undisturbed:

| Run | corridor click (scripts) | chamber click (scripts) | break-through click (scripts) | chamber: frames to the last swap |
|---|---|---|---|---|
| g1 (a foreign Godot beside it) | 17.1 ms (5.3) | 33.7 ms (24.9) | 17.1 ms (7.0) | 9 |
| g2 | 16.0 ms (5.8) | 34.7 ms (25.6) | 18.3 ms (7.2) | 9 |

The chamber's click is back at the 34.7 and 33.6 ms of 2026-10-16 (the first at the same picture,
the second at 3353x2096, both at 3D scale 0.50 and on mains power),
and as then the one frame of each reading over 33.3 ms (the authority's own submit, 21 ms of it
headless). Readings and the scratch drivers:
`~/godot-build/readings/2026-10-20/graben-click/`.
