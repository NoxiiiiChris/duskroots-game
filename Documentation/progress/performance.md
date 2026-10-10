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

