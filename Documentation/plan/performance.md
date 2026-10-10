# Performance clean-up plan

State of 2026-10-10. Branch `feature/perf-streaming` (worktree
`.claude/worktrees/perf-streaming`), not merged. This plan continues the
code audit of 2026-10-09; the older measuring log is
`Documentation/progress/performance.md`.

## 1. The user's requirements

- Fix the lag when a world is created and while walking; the world loading
  in must not be noticeable.
- **No visual loss.** A change that can alter the picture is shown as
  before/after pictures with frame times and is taken only when the user
  releases it. The default of every graphics setting keeps today's picture.
- Graphics choices are **settings**, so stronger devices keep the choice,
  and they are **integrated cleanly into the menu** (section 5).
- Efficient and good-looking: no setting may exist only to hide a defect.
- **Everything built here must work in multiplayer** (user 2026-10-10):
  graphics settings and their statics are this device's presentation only,
  never world state; nothing a worker or a skipped rebuild decides may
  change what the simulation or another player sees (the cover, the shadow
  walls and the streaming order are derived from seed, edits and props, the
  same on every device); headless servers run the same paths.
- Test cadence (2026-10-09): per package only the affected suites. The full
  suite runs **once at the very end** of this plan, never before each
  commit; other sessions run suites and renders on the same machine.
- Questions on look, naming, defaults and scope go to the user through
  AskUserQuestion, never decided here.

## 2. What is built (commits on the branch)

| Commit | Content |
|---|---|
| `6001f1805` | Scatter memo of neighbour chunks, one starter search per world, spawns as chunk jobs |
| `5858c594f` | `CreatureFrameLoader`: a kind's frames load on threads before its first spawn |
| `db4e82adb` | One shared `WorldPropCatalog` per run, parsed on the title |
| `c9651333d` | Setting `graphics/terrain_shadows` (full, efficient, fast; default full), `TerrainShadowMesh`, `TerrainShadowField`, graphics page groups Display and Quality |
| `5a1634c85` | Package 2: `GraphicsQualitySettingsAdapter` owns the quality ids, preset row, steps named High, Medium, Low |
| `816f8cde0` | `test_cover_fingerprint.gd`: the tufts of the nine chunks round the spawn of seed 1, tuft for tuft |
| `6424a8841` | Package 4: a neighbour's arrival rebuilds a border quadrant only when its `GroundCoverInputs.signature` changed |
| `04a14e878` | Package 4: `GroundCoverBuild` plan (main), grow (worker), finish (main); one quadrant grows at a time |
| `7737c5ee2` | Package 5, first part: a released chunk's mesher task is reaped, never waited for; the job loop checks its budget before a job; the cover's tone masks are built on a worker from the title on |

Package 3 is closed: the seam walls were struck by the user (2026-10-10);
the separate render thread still waits for a quiet reading and a play test.
Package 5, still open: prop planning (`WorldPropField.place`) reads the live
world (`is_open_ground`, edits), so it is no plain worker move; its peak is
now measured (`place_peak_ms`, printed by `measure_streaming.gd`) and the
quiet run decides. Divisible jobs likewise wait for the slowest job of that
run. The terrain atlases are built once per run at the world's start, behind
the loading screen: nothing to move.

Tests added: `test_scatter_memo.gd`, `test_creature_frame_loader.gd`,
`test_terrain_shadow_mesh.gd`, `test_cover_fingerprint.gd`. Tools added: `tests/measure_streaming.gd`,
`tests/measure_terrain_shadows.gd`.

## 3. What was measured (seed 1, noon, 1280x800, M4 MacBook Air)

Every reading was taken beside Blender renders: orders hold, absolute values
are too high. Repeat on a quiet machine before deciding anything by them.

- Standing, interleaved: normal 20.3 ms, sun shadow off 10.6, 3D hidden 5.0;
  props, mob logic, world logic and cover each at most 1.5 ms.
- Shadow casters: the 25 terrain chunks cost about 8 ms (1.28 million
  vertices, 834,000 of them in flat tops, 334,000 in cliffs); props,
  creatures: under 1 ms; the cover casts nothing.
- Terrain shadow steps at the spawn: full 19.7 ms, efficient 15.5, fast 13.6
  (second series 20.8 / 17.0 / 14.1). Wall vertices 462,000 and 128,000.
- Shadow splits (4, 2, 1): about 1 ms, no visible difference. Separate
  render thread: walk median 22.5 against 24.0 ms.
- Walk of 45 s at 3.9 m/s: median 23 ms, worst frame 89 ms; no unready
  chunk inside the view, jobs pending in view 0.4 % of the frames, cover
  pending 4.5 %, slowest job a cover build of 19.6 ms. World start 10.4 s.

Readings of 2026-10-10 (second session, machine still loaded: shares only):

- A cover build of a quadrant: the 121 rays are about 8 % of it, the tuft
  loop about 70 %. After the split the main thread keeps the inputs and the
  signature (11 %), the plan (16 %) and the nodes (4 %); the rest runs on
  the worker. The plan's large part is `_layer_columns` of layered sets.
  The rays stay: replacing them gains little and risks the cover's look.
- Shadow walls on chunk borders are 10 % of the wall vertices of the medium
  step and 4 % of the low step (25 chunks round the spawn); walls where a
  uniform cell meets a contoured one another 1 to 2 %. A wall on a border
  can be a real edge (a hard edit on the seam), so dropping them needs the
  neighbour's level per border segment from the mesher. Not built; the user
  decides whether the gain is worth it.

## 4. Open points found on the way

- `test_cave_travel`: green on the quiet machine (2026-10-10, 44 checks);
  its two failures were the load of three Blender processes.
- `test_load_job` failed once on "the test world is removed" and passed on
  the repeat (2026-10-09). Not looked at.
- Thin bright lines along chunk and cell borders: found 2026-10-10 to come
  with **vsync off** (plain capture, seed 1, noon), not with the shadow
  steps, and to be on `main` already (`7350812f7`). Not this plan's defect,
  but a player with VSync off sees them; cause unknown, handed on as its own
  task.
- Readings of the quiet run are in `Documentation/progress/performance.md`.
  What they say for the next packages: prop planning peaks at 29.7 ms in a
  physics tick (package 5, now the first thing to do); a creature spawn job
  takes 16.3 ms (make it divisible or load ahead); the low shadow step is
  not faster than the medium one (ask the user: drop it or find out why
  before more settings are built on it); the median of 22.8 ms is the
  steady render cost, which only packages 7 and 8 touch.
- The before and after walk against `1a3e69ce4` is in
  `Documentation/progress/performance.md` (2026-10-11); other sessions ran
  beside it again, so only its order is safe.
- `main` (`e8f03572d`: player simulation, rift passage, Rifthollow runtime
  v5) was merged into the branch on 2026-10-10 (`5edf84cf4`); the cover's
  fingerprint stayed equal. Merge again before the full suite at the plan's
  end. The player's physics and input are held through `PlayerStillness`
  now, never `set_physics_process` or `controls_enabled`.
- Package 5 (2026-10-10): a chunk's water plants are planned on a worker
  (`2548a7001`; they were 7 ms a chunk and 34 ms at worst of the 29.7 ms
  planning peak). The scatter's own layers (about 5 ms, 10 at worst) still
  run in the physics tick: they read the live world (`is_open_ground`).
  Measured 2026-10-11: the planning still peaks at 26.7 ms, so the water
  plants were not the peak on resident chunks; the scatter is. Next: time
  `WorldPropScatter.candidates` on resident chunks, then split it (the
  layers before the local filters are pure and can run on the worker; the
  open-ground filter stays on the main thread, or moves into each prop's
  job, where the ray already is).
- The player returned to the spawn in the measuring tool's cliff spot
  (`CoverSpot.go`): no reading in front of a cliff yet.
- After an edit a chunk casts from its ground mesh until its new walls
  arrive from the worker (wall steps only).

## 5. Graphics settings, integrated cleanly

Built (package 2): `GraphicsQualitySettingsAdapter` owns every quality id
(`IDS`, in the order of the page's rows) and hands each to its consumer;
`DisplaySettingsAdapter` owns the window's ids only. The Quality page shows a
preset row above the single rows. A preset is never stored: it is the set of
rows it writes (`PRESETS`), and the row reads itself back from the draft,
with "Own" as a last step for a mix. A new setting is added to `IDS`, to
every preset, to the schema and to `SettingsPages._quality`.

The user's decisions of 2026-10-10:

- Presets above the single rows, and the **first start picks a preset by
  device** (this replaces "always today's picture" for the first start only;
  the schema's defaults and the High preset stay today's picture). The rule
  that maps a device to a preset is open: it needs the quiet readings and is
  asked in package 7.
- Steps are named alike in every row: High, Medium, Low (Hoch, Mittel,
  Niedrig); numbers only where the value is a number.
- Wanted: render resolution, shadow resolution, streaming reach, and
  whatever else matters for Duskroots (candidates are proposed with readings
  in package 7). Prop and creature shadows were not chosen.

The rules for every further setting:

1. **One owner per id.** `DisplaySettingsAdapter.ids()` returns every id of
   the category `graphics` and so also validates the quality ids. Give the
   display adapter its own id list and move the quality settings to one
   `GraphicsQualitySettingsAdapter` (replacing the single-setting adapter)
   that owns all quality ids and hands them to their consumers.
2. **Schema.** Each quality setting is an enum with named steps, a default
   that keeps today's picture, a label key and option keys in
   `data/localization/ui.json` (en and de; insert keys, never re-sort the
   file). No `confirm` flag: only window changes need the timed confirmation.
3. **Page.** Rows on the Quality page in a fixed order, strongest effect
   first; one short note per row only where the effect is not obvious. The
   page must fit its sheet in both languages (`test_settings_menu` checks
   it); if the rows outgrow the sheet, page them like the binding rows
   instead of shrinking gaps.
4. **Behaviour.** A change applies at once to the open world, without a
   restart and without a hitch: work goes to workers or the job queue
   (`TerrainShadowField` is the pattern). Defaults restores today's picture.
5. **Tests.** Per setting: schema validation, the adapter reaching its
   consumer, and the page fit. Headless runs have no display: skip, never fake.

Candidate settings (each with before/after pictures and frame times):

| Setting | Steps | Effect | Note |
|---|---|---|---|
| Terrain shadows | high, medium, low (ids full, efficient, fast) | built | default high |
| Render resolution | native, fixed internal sizes with nearest upscale | large in fullscreen and big windows (up to four times the pixels today) | the pixel look must stay crisp: integer or nearest scaling only |
| Shadow resolution | 4096, 2048 | unknown; 8192 cost +12 ms earlier | coarser edges: a look step for weak devices |
| Streaming reach | 5x5, 7x7 | hides pop-in on strong devices | wanted as a setting (2026-10-10); more live chunks and casters; the start still waits for the inner 5x5 only |
| Prop and creature shadows | on, off | about 1 ms | not chosen (2026-10-10) |

## 6. Work packages, in order

Each package: its own commit, its affected suites, and a reading with the
measuring tools where it claims a gain.

1. **Quiet baseline.** Re-run both measuring tools and `test_cave_travel`
   on a quiet machine; write the readings into
   `Documentation/progress/performance.md`. Check the bright lines on `main`.
2. **Settings groundwork** (section 5, points 1 to 5) and the question batch
   (point 6).
3. **Picture-neutral steady gains.** Drop shadow walls that stand between
   two tops of one level across a chunk seam (the walls are built per chunk
   and close every level at its border); try the separate render thread
   (project setting, then a play test for crashes and for scripts that touch
   the RenderingServer off the main thread).
4. **Cover build off the main thread.** First a fingerprint test of the
   cover instances of fixed chunks (count, positions, kinds), then: the 121
   rays per quadrant replaced by data the mesher already has, the instance
   maths on a worker, `queue_neighbours` only where the border really
   changed. The fingerprint must stay equal.
5. **Remaining hitches.** Prop planning on a worker (the memo only removed
   the repeats); no main-thread wait on mesher tasks at eviction (drop the
   result when it arrives); the job queue checks its budget before a job and
   large jobs become divisible; tone masks and terrain atlases built on the
   title or a worker instead of at first biome contact.
6. **World start.** The loading screen before the world's construction
   (tied to the menu choreography of A4.95: planet flight, closing book,
   `LocalLoadJob`; coordinate with that branch), prop jobs counted before
   the reveal, the hidden 3D world not rendered while loading.
7. **Further settings** the user chose in package 2, each with pictures.
8. **Coarser visible tops** (834,000 vertices in flat faces): only if the
   top shader's per-vertex data allows it; a picture comparison decides.
9. **End of the plan:** the full suite once, `STATE.md`, the roadmap if a
   phase changes, then the user decides on the merge into `main`.

After performance, from the audit (`Claude outputs/audit-2026-10-09.md` in
the main checkout): data loss first (layer runs beyond the reader's limit,
destructive reload, saving across files, the silent schema 6 to 7 rewrite),
then the missing tests (SaveSystem, world catalogue, structure authority),
then architecture (player.gd, simulation inside the presentation), which
touches movement and input and needs the user's explicit release.

## 7. Traps

- The worktree has no `.tools` engine: set `GODOT_BIN` to the main
  checkout's `.tools/Godot.app/Contents/MacOS/Godot`.
- A guard hook refuses any command that names the check script while a
  Godot process runs anywhere; edit that file with the Edit tool.
- Measure only windowed, vsync off, interleaved rounds; a covered or
  minimised window idles and reads too fast.
- A shadows-only mesh is the walls' form; do not move them to a render
  layer the camera skips (a reading with that looked like no terrain shadow
  at all).
