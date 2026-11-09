# Performance clean-up plan

State of 2026-10-15. Branch `feature/perf-streaming` (worktree
`.claude/worktrees/perf-streaming`), main merged in, not merged into main. This plan continues the
code audit of 2026-10-09; the measuring log is
`Documentation/progress/performance.md`, whose last sections are the
closeout of 2026-10-12 (what is verified and what is not), package 7's
readings of that evening, the readings of 2026-10-13 (the watts, the
shadow passes' discard, the scripts by function) and the ground's shadow
rebuild of that day. The user's directive for the work from here on is
`Documentation/plan/performance-directive.md`.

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
- **The aim is a sustained minimum of 60 frames a second** in
  representative real play (user 2026-10-12): moving and exploring, chunks
  generated, streamed in and activated, physics, creatures and the usual
  effects, over a long session on the MacBook Air M4. A median is no proof;
  the measures and the conditions of success are in the directive.
- **Technical redesigns are released** (user 2026-10-12, "volle
  Freigabe"): where a measurement shows that a system cannot meet the aim
  (rendering and shaders, world generation, chunk streaming, the physics
  infrastructure), it may be redesigned or replaced without asking first,
  and is reported afterwards. What stays the user's: product, visual
  quality and every default; the picture is never lowered silently; saves,
  world data and the art gates of `CLAUDE.md` hold, and movement, input and
  collision results stay what they are (their tests and records prove it).
- **Codex reads only risky changes** before they count as done (user
  2026-10-12): engine patches, code on threads, save and world data, a
  larger redesign. No standing second opinion and no debates beyond that.
- **Readings are taken on the real, current game** (user 2026-10-12,
  evening): `main` is merged into the branch before a reading that is to
  say what a player gets (`fe278663b`). The reference is the user's own
  play: the exclusive full screen, on the external 1080p monitor and on the
  built-in display alike.
- **The ground cover of each biome is to be checked too** (user 2026-10-12,
  evening): its builds may be part of the hitches of world generation and
  streaming.
- **The look may be changed where the aim needs it** (user 2026-10-13, in
  the measuring window: "du hast die komplette Freigabe jedes System wie
  bspw. Shader etc. soweit umzubauen, damit es effizienter, besser und
  stabiler läuft. Auch darfst du an der Optik schrauben, wenn es nötig
  ist."). Read here as: the smallest change a measurement calls for, built
  without asking first and reported afterwards with pictures before and
  after and their frame times. Defaults, product and scope outside
  performance stay questions for the user; saves, world data and the art
  gates hold.
- **Codex may read whenever a second opinion helps** (user 2026-10-13:
  "Lass Codex dann noch mit drüber schauen, wenn du eine zweite Meinung
  brauchst"), beyond the risky changes it reads in any case. A solution
  path is cross-checked with it through its CLI before it is built (user
  2026-10-13, afternoon).
- **No estimates** (user 2026-10-13, afternoon: "Wir brauchen
  evidenzbasierte Aussagen und daraus resultierende Lösungswege."): a
  statement rests on something read or measured and says which; a number
  that would be a calculation or a guess is not given.
- **A complete rebuild is released** (user 2026-10-13, afternoon) for the
  systems that still cause trouble, together with Codex's strongest model,
  "wenn es nötig ist und ihr beide feststellt, dass die bisherige Version
  nicht 'fixbar' ist und deutlich leichtgewichteter zu bauen geht". Both
  readers found the warm-up fixable; nothing was rebuilt.
- **A fix holds for every creature** (user 2026-10-13, afternoon: "Die
  Patches sollen für alle bestehenden Mobs/Ancients etc. und für künftige
  gelten. (Auch bspw. für die gebauten Elementals)"): what is found on one
  mob is fixed in the shared mechanism for every existing and future mob,
  Ancient and Elemental, with a guard a new one cannot pass by.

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
| `7737c5ee2` | Package 5: a released chunk's mesher task is reaped, never waited for; the job loop checks its budget before a job; the cover's tone masks are built on a worker from the title on |
| `2548a7001` | Package 5: a chunk's water plants are planned on a worker (`WorldPropField._plan_water`) |
| `5edf84cf4` | `main` (`e8f03572d`) merged into the branch |
| `76c28794a` | Package 5: the scatter is planned on the chunk's generation task (`WorldPropPlan`), the live tests follow when the chunk is resident; the catalogue's kind pools are read-only; two fixes from the Codex review (cover signature: pools and bare bands; `TerrainShadowField.admitted`) |
| `f0afacac6` | Package 5: the ruins are planned on the generation task too (`RuinSites` caches locked); `place()` records its parts |
| `996afe704` | `tests/frame_phases.gd`: a frame's phases stamped by the tool; `measure_streaming.gd` prints the worst frames split by them |
| `d99c9245d` | Reading tools (2026-10-13): `tools/perf/play/power.py` (the power log beside a run), `sample_tree.py`, `profile.py` with `measure_play.gd --profile` |
| `ac22d8650` | The ground's shadow passes without the cutaway's discard: `TerrainCastShaders` (each ground shader and its twin), `CutawayGlobals` (the cutaway's globals in one place); the step full 11.8 to 5.7 ms standing, the picture the same |
| `4746c701e` | `graphics/render_resolution` (`RenderResolution`: High the screen's own pixels, Medium and Low a half and a third of them; the third engine patch scales a whole fraction up texel by texel); `graphics/fps_cap` step Automatic (the screen's refresh rate), the default |
| `88f6348be` | The ground cover's tufts give their depth bias to the vertex; `tools/perf/play/sample_callers.py` |
| `7ba694926` | The render warm-up draws as the world's window does and counts drawn frames; the load job's reveal draws the ground's twins (headless tests only, its proof on the renderer owed) |
| `aa0756f88`, `12ade92da` | `DrawnFrames` (drawn frames counted for the warm-up and the reveal, a covered window waited for once); `TerrainCastShaders.show_other` (the reveal's hold beside the cutaway's ask), the reveal begins again when a cut comes on in it |
| `c92c4f51f` | A creature kind's request to the frame loader names the library of what it flings (`FragmentSpawner.roots`, `MobDirector.slime_roots`) |
| `3b270618f`, `ace669fb7` | `GeneratedLooks`: the catalogue of the looks the engine generates a shader for, drawn by the warm-up and kept; its checker (`unknown_in`, `unknown_of`) and `test_generated_looks` |
| the fourth engine patch | `tools/perf/godot-4.6-gles3-lazy-variants.patch`: no default program of every variant where the GL has no program binaries; installed 2026-10-13 |
| `d7d8a5a2b` | `measure_play.gd` notes when the ground's twins come on and the first creature of each kind |
| `c1b6664c2`, `42d8cd300` | Every creature's, projectile's, cave's and figure's library through `CreatureFrameLoader`, the guard's lists and the source scan; `tests/look_watch.gd` in the creature tests (Codex's read of the change owed) |
| `787511463` | `SharedPreload` loads every sound event's files on threads before a reveal |
| `f5e6d36fe`, `5d5706ebf`, `0398fd98a` | `measure_play.gd`: `--minute`, the settle's longest frame, the guard's lists, the input walk's detours, per frame texture and buffer memory and what was drawn |
| `bac6b751c` | The SessionStart hook's graph build ends at once while a play reading runs |
| `a5f8d7e2a` | A cave's creature libraries asked for at the way in (`MobDirector.ask_cave_libraries`; a loader takes a library a class holds already as loaded: `CreatureFrameLoader.held`); `--first-ticks` keeps its stamps and gives a turn back in the next step |
| `f4b213c89` | The loader guard's source scan reads a line's code without its trailing comment |
| `f8ab88810` | `measure_play.gd`: `pre_ms` (the time before a step's first physics tick), `--probe-adds`, the census of the engine's physics list, the fragment mobs' arrivals |
| `e13b10dba` | The shared canvas warm-up: `RenderWarmup` draws every canvas_item shader and the engine's own canvas program behind the space backdrop, in every command kind the screens use |
| `ec1fb4a44` | Every creature enters the world at its place (`ActorContact.enter`), `ActorContact.hold_body` holds a physics body where its node stands (contact made, first settle, reset), `PlayerPlacement` for the player, `ActorContact.placed_late` with `test_actor_placement` and checks in `test_load_job`, `test_elemental` |
| `3f83cfb5e` | `measure_play.gd`: the scripted walk holds while the game is paused |
| `7e4de2e53` | `PlacementWatch` (replaces `PlayerPlacement`): every walking body held once a physics tick after all nodes; a creature it puts in place, or one the step swept after its tick, noted in `placed_late` (Codex k1) |
| `71e1514c5` | The loader guard's scan reads a script whole: a string over lines hides nothing, neither a build nor the marker counts inside a string (Codex k1) |
| `cb61fc252` | The canvas warm-up's subject leaves with the cover at once (`check_cover`); `RenderWarmup.CANVAS_UNDRAWN` refused in the game's scripts and scenes (Codex k1) |
| `a3c45117d` | main merged in: the Git setup, the fragment spawn fix `046bab7c9`, the multiplayer plan review |
| `58e6118d3`, `68c3dce81` | The log and plan of 2026-10-14 night and 2026-10-15 morning; the user's ground-set decisions, the integer generator's scope, the world migration settled |
| `cdcf4855c` | `CreatureLibraries`: one lifetime by owner counting for every creature library (owners and roles named at the request, a sweep under the app, release after 20 s without owners, generations); `library.json` on a loader thread; FAILED libraries built nowhere and their spawns skipped; an Ancient's strips named only where a cell shows a frame; an Ancient's further ground sets as parts round the figure (`AncientGround`: 16 m, hysteresis 8 m), changed inside `present`; Codex read m's findings (a parked loader finishes its loads, failed loads taken, failures forgotten at the release, failed spawn paths closed, held sets owned, every cell read) |
| `640dcc129` | main merged in: the coordination rules (`duskroot-coord`), the Linux path of the engine build, the spawn place test reading the server at entry (`ec2ff3856`), the icon snap |

Tests added: `test_scatter_memo.gd`, `test_creature_frame_loader.gd`,
`test_terrain_shadow_mesh.gd`, `test_cover_fingerprint.gd`,
`test_chunk_plans.gd`, `test_terrain_cast_shaders.gd`,
`test_actor_placement.gd`, `test_ancient_ground.gd`. Tools: `tests/measure_streaming.gd` (the walk),
`tests/measure_terrain_shadows.gd` (the shadow steps and their pictures),
`tests/measure_picture_cost.gd` (what each part of the picture costs),
`tests/frame_phases.gd` (their shared phase stamps).

Package states: 1 done (readings in the log; the before and after only by
its order), 2 done, 3 closed (seam walls struck by the user 2026-10-10; the
separate render thread tried on 2026-10-11: no gain), 4 done, 5 done, 5b
half done, 8 struck (2026-10-11), 6 built (2026-10-11, its open ends in
section 6), 7 and 9 open (section 6).

## 3. What the readings say (seed 1, noon, 1280x800, M4 MacBook Air)

All readings with their dates and conditions are in
`Documentation/progress/performance.md`; this is what they add up to.

**The walk** (45 s at 3.9 m/s, `996afe704`): median 22.8 ms, p95 32, p99
38, worst 100; 72 of 1890 frames over 33 ms; no unready chunk in view. The
planning of a chunk's props in its physics tick fell from 27 to 30 ms to
0.4 ms; a cover build no longer leads the streaming step. The step's
slowest job is the first spawn of a creature kind (9 to 14 ms: the kind's
library is built on the main thread, `FragmentMob._library` and its like;
later spawns of the kind take about 1 ms).

**A frame's phases** (medians of the walk): render 17.2 ms, process scripts
2.2, physics scripts 2.0, flush 0.4, physics server 0.2. The game is bound
by drawing, not by scripts. The worst frames are render spikes (one of
81 ms in 45 s, with nothing arriving) and frames of about 40 ms in which a
spawn or a cover job meets a slow draw. What makes a draw spike is not
known yet.

**What the picture costs** (standing at the spawn, 20.5 ms a frame, 422
draw calls, 878,000 triangles; `measure_picture_cost.gd`):

| Taken away | Frame | Note |
|---|---|---|
| The sun's shadow | -9.4 ms | 205 of the draw calls, 666,000 of the triangles: the shadow passes draw three times the triangles of the picture itself |
| Every caster (the shadow is only read) | -7.6 ms | reading the shadow costs about 1.8 ms |
| The terrain's casting | -5.4 ms | 1.28 million ground vertices, two thirds of them in flat tops |
| The terrain casting from walls (medium step) | -1.9 ms | the walls still cost about 3.5 ms |
| The props' casting | -1.5 ms | 94 props, 77 draw calls |
| The terrain altogether | -6.3 ms | so drawing it in the picture costs about 1 ms |
| The props / the ground cover / the creatures | -1.5 / -1.4 / -0.7 ms | |
| The 3D world | -15.6 ms | 4.8 ms are left (the HUD, the player, the creatures) |
| Shadow map 2048 / 1024 | -0.3 / -0.2 ms | within the noise (about 1 ms) |
| One shadow split | 0.0 ms | within the noise |
| The 3D picture at half size / the window at half size | +0.7 / -0.5 ms | within the noise: the picture is not bound by its pixels |

So on this machine the frame is bound by geometry, most of all by the
terrain's triangles in the shadow passes. A smaller picture or a smaller
shadow map gains nothing here (unmeasured: a 4K or fullscreen window, other
GPUs). The low shadow step is not faster than the medium one because the
step's cost is not its vertex count alone: the question of 2026-10-10 is
answered so far, and the steps are to be measured again once the tops are
coarser (package 8).

**A chunk's generation task** (single thread, six chunks of a walk): 495 ms
a chunk, of it `generate()` 190 ms (64 cells: objects, addresses and their
validation, not the terrain field, whose 196 ring cells take 8 ms) and the
contour mesher 271 ms. Up to four run at once; the world's start of 9 to
12 s is mostly them.

## 4. Open points

- **Every creature's library comes through `CreatureFrameLoader`** (built
  2026-10-13, headless only): loaded on threads and built on a worker
  before the creature spawns, for the overworld's kinds and what they
  fling, a cave's whole plan (asked for at the mounting, the passage stays
  dark until it is there), an Ancient's and an Elemental's strips with
  every ground set and layer. A class that builds on the main thread
  reports it; `unannounced` and `late` name such a library after a reading,
  and the loader's test refuses a new builder outside the known ones. NOT
  read on the renderer: a cave's passage, a stage's spawn, the lists after
  a walk, the memory of an Ancient's every ground set loaded ahead. A
  sound's files were read at its first play (up to 4.7 ms an event,
  headless); `SharedPreload` loads them on threads before a reveal now.
- **Draw spikes** (40 to 80 ms in the render phase with a small streaming
  step): cause unknown. Candidates: the first use of a material or shader
  variant, a new chunk's or cover's first draw, the shadow map's update.
  Next: note per frame which jobs ran in the frames before a spike.
- **A chunk's generation task** is about 240 ms of GDScript on its worker
  (profile of 2026-10-13: the contour field 67 ms, its `g` alone 34 ms in
  54,700 calls; the mesher 43; the tops 18; the generator 15; the walls 13;
  the relief 11; `ChunkCoord` and `WorldContract.token` 15), 100 chunks a
  minute in a run. Its output is world data: any change must leave
  `base_hash`, the snapshot and the mesh equal.
- **Thin bright lines** along chunk and cell borders with vsync off, on
  `main` already (`7350812f7`): not this plan's; handed on as its own task
  (started 2026-10-10).
- `test_load_job` failed once on "the test world is removed" and passed on
  the repeat (2026-10-09); green in every run since.
- The measuring tool's cliff spot (`CoverSpot.go`) returned the player to
  the spawn: no reading in front of a cliff yet.
- After an edit a chunk casts from its ground mesh until its new walls
  arrive from the worker (wall steps only).
- The shadow walls' material has no housing cutaway (`cutaway.gdshaderinc`):
  in a cellar, a cave or the depth view the medium and low steps may cast
  where the full step, whose terrain shaders discard there, casts nothing.
  Not looked at on a picture yet.
- **The ground cover's builds** (user 2026-10-12): "cover" is the slowest job
  of the streaming step in more frames than any other (in about 2,000 of
  11,400 frames of a 180 s walk, up to 13 ms against the step's budget of
  3 ms). Read apart and split 2026-10-27, §10, with the quadrants round
  structures grown on a worker too.
- **The work of a physics tick goes with the creatures alive** (read on
  2026-10-13): 0.12 to 0.13 ms a creature and tick, 10 creatures standing
  and up to 29 in a walk. A creature's tick is many small world queries
  (for 12 creatures a frame: 61 physics rays, 157 `WorldGround.liquid_at`,
  61 `hollow_at`, 39 `WorldGait._bed`). Candidate: one snapshot of the
  ground a creature and tick, shared by its queries; nothing a creature
  does may change by it (the creature rules).
- **The picture's size in the full screen is the GPU's heat** (2026-10-13):
  13.4 W for 3456x2160 on the 1080p monitor, 4.0 to 5.4 W with the 3D
  picture at half size, 0.5 W for the surface and the HUD alone. Next:
  the render resolution as a setting (section 5) with an upscale that
  copies texels.
- **The 3D picture's cost a pixel** is what is left then (4.8 W standing at
  half size). Unmeasured candidates: the top shader's neighbourhood scan
  (nine fetches of the biome map, a nested search and up to nine value
  noises a fragment), the cover's discards, culling disabled on every
  ground shader.
- **Shader programs compiled in play** (the draw spikes above; the frames
  of 70 ms to 0.9 s): gone from the scripted walk since the afternoon of
  2026-10-13 (run e7: no compile after the reveal, no frame over 26.0 ms).
  Three things did it: the warm-up draws as the world's window does and
  the reveal draws the ground's twins; `GeneratedLooks` holds every look
  the engine generates a shader for; the engine's fourth patch compiles no
  default program of every variant. The disk cache cannot work with
  Apple's OpenGL (no program binary format): a dead end. NOT proven: what
  the walk does not meet (caves, the depth view, night and dusk, fog, a
  lamp's first light, ice and lava, Ancients, Elementals, structures, the
  built-in display's unscaled path). The proof of each is a run with the
  engine's compile print.
- **The frames over 16.67 ms that are left are the scripts'** (e7: 107 of
  10,802, the longest 26.0 ms, physics scripts 7 to 14 ms and process
  scripts 3 to 6 ms in the same frame): the creatures' ticks and the
  streaming step, which is over its budget of 3 ms in 12 to 13 % of a
  walk's frames (the cover's job its slowest in about 1,900 of them).
- **What the machine carries over ten minutes and more is not read**: no
  run was longer than 180 s.
- **Ice and lava surfaces** follow the cutaway through
  `TerrainCastShaders` like the ground; water and streams are blended and
  cast nothing. The props' and the cover's shaders still discard in the
  shadow passes (the props' casting costs about 0.3 ms).
- **Texture memory** goes from 1.9 to 2.8 GB within a walk of 180 s (the
  creatures' frames); package 6s's sheets are still switched off.
- `main` was merged into the branch on 2026-10-10 (`5edf84cf4`) and again on
  2026-10-12 (`fe278663b`); merge again before the full suite at the plan's
  end. The player's physics and input
  are held through `PlayerStillness`, never `set_physics_process` or
  `controls_enabled`.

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
| Terrain shadows | high, medium, low (ids full, efficient, fast) | built; since 2026-10-13 high costs 1.0 ms more than no terrain shadow (standing, 1280x800) and medium 0.3 ms | default high |
| Render resolution | high, medium, low: the screen's own pixels, a half, a third of them | built (2026-10-13), default high: on the 1080p monitor beside the 2x display the 3D picture is 1728x1080 instead of 3456x2160 (12.9 W of GPU and 55 frames a second standing against 3.8 W and 60); on the built-in display high is the surface's 2940x1837 | the 3D picture is scaled up texel by texel (the third engine patch); the HUD keeps the surface's size; the user's decisions: this default, these three steps, no smoothed step above |
| Frame cap | Automatic (the screen's refresh rate), none, 30 to 240 | built (2026-10-13), default Automatic (the user's decision): vsync does not hold the frames to the refresh in a window | owned by the display adapter; a run without a display stays uncapped |
| Shadow resolution | 4096, 2048 | none measurable (2048: -0.3 ms, 1024: -0.2 ms); 8192 cost +12 ms earlier | coarser edges: a look step for weak devices |
| Streaming reach | 5x5, 7x7 | hides pop-in on strong devices | wanted as a setting (2026-10-10); more live chunks and casters; the start still waits for the inner 5x5 only |
| Prop and creature shadows | on, off | about 1 ms | not chosen (2026-10-10) |

## 6. Work packages

Each package: its own commit, its affected suites, and a reading with the
measuring tools where it claims a gain. Done: 1 (quiet baseline), 2
(settings groundwork), 4 (cover off the main thread), 5 (prop planning,
eviction, job budget, masks). Closed: 3 (seam walls struck; the render
thread untried).

**The user's decisions of 2026-10-11 (evening)**, after the readings in the
log's last section:

- **Package 8 (coarser tops) is struck.** Merged tops gain at most about
  1 ms in the shadow passes and nothing measurable in a form without
  T-junctions; shared vertices and the renderer on its own thread gain
  nothing.
- **The median frame is cleared up** (2026-10-11, the log's section "The
  median frame"): on macOS the engine's GLES3 driver issues two GL
  timestamp queries every frame, and Apple's OpenGL layer answers them by
  flushing and waiting for the GPU; the main thread stands in that wait
  for about 70 % of a frame. Without the queries (a measuring shim,
  `tools/perf/gl_noquery_shim.c`) the standing frame is 11 ms instead of
  19.6 ms and the walk's 12.5 ms instead of 22.2 ms. No project setting
  switches them off and ANGLE is slower (45.7 ms). The way out is the
  engine: a build from source with the query issued only while
  timestamps are captured, or an upstream fix. The user (2026-10-11): an
  engine build of our own sounds right, on Godot 4.6 (the editor in use;
  the repository's `.tools` engine and its export templates are still
  4.5.2), and is Windows hit as well? 4.6 is measured the same
  (`tools/perf/query_probe`: 6.8 ms against 1.4 ms a frame); Windows is
  not measured and not expected to wait (the wait is Apple's OpenGL
  layer), to be read with the probe there. The build is a package of
  its own (section 6, package 6e). The earlier text of this point:
- **The median frame was to be cleared up thoroughly** (about 50 FPS
  standing, 44 walking; it hardly answers to less work for the GPU, and
  what bounds it is not known). This needs a window nobody covers: the
  user gives the machine free for it; until then the other packages run.
  Tried so far: see the log. Not possible: the GL renderer gives no GPU
  time on macOS (`viewport_get_measured_render_time_gpu` reads 0), and the
  frame profile is not exposed to scripts. Next: an Instruments reading
  (Metal System Trace, Time Profiler) of a slow frame, readings on a
  matched GPU clock state, an exported release build.
- **Order of the rest: 5b, 6, 7.** Package 7 builds all three settings
  (streaming reach, render resolution, shadow resolution); the preset rule
  by device is still to be asked.

Open:

- **5b. Leftovers of the hitches.** Done: a creature kind's library is
  built on a worker (`CreatureFrameLoader`, `69ed75cf3`); the walk's
  streaming step peaks at 5.5 ms (15.8 before), 19 to 41 frames of about
  1930 over 33 ms. Open: one draw spike of 76 to 111 ms a walk, always near
  frame 600, in the render phase with a viewport CPU time of 2 ms. It is
  not the freeing of evicted chunks (freed one a frame, the spike stayed;
  the trial is not kept). It follows the first slimes of the walk by 5 to
  8 frames; the shaders are warmed already (`RenderWarmup`), so the
  suspects are the first draw of a kind's frames (1,400 to 1,900 textures
  loaded on threads) or a program variant the warm-up's quad does not
  reach. Read in a window on 2026-10-11 (log's last section): the spike
  is not the walk's and not a spawn's; it comes at fixed moments after
  the start, also standing, and two of its three moments vanish with the
  creatures' node hidden. Next: which creature draws what first at those
  moments (its clips' frames), and the creatures' texture memory (1.8 GB
  at the reveal, growing).
- **6. World start** (readings in the log's section "where a world
  start's time goes"; scope decided by the user on 2026-10-11, all of it
  built on this branch):
  - **6a. The contour mesher made faster** (the largest lever, for the
    start and for chunks arriving in play): a task is 480 ms, 437 ms of it
    the mesher (sampling the fine grid 53 ms, building from cached samples
    259 ms for about 14,000 triangles), and it scales badly over threads
    (four tasks at once take 640 ms each). What stops scaling in GDScript:
    dictionaries read by string keys, object fields, new dictionaries and
    arrays, `str()`; int keys, packed arrays and vectors scale. So: the
    samples and the per-triangle work on packed or int-keyed data, fewer
    allocations a triangle (`TerrainContourWater.lake` twice and
    `_lava_flood` run for every triangle), measured function by function
    first. `bench_terrain_mesher.gd` prints the fingerprints every change
    must keep (seed 1: chunks `843cc2a1885c6eca`, pits `8fccb436733eda11`
    and `d5452d05b79a8978`).
  - **6b. A start without the freeze:** the call that opens a world blocks
    the main thread for about 2 s before the loading screen moves (the
    world object 0.5 s; `GeneratedWorld._ready` 1.2 s, nearly all of it
    the spawn search `TerrainSpots.near`). Search on a worker, the world
    waiting for its anchor; the anchor must stay the same (a test).
  - **6c. The stream network's shared caches computed once:** the first
    chunk's cells cost about 1 s (114 traces, each on a fresh field), the
    others 6 to 19 ms, and the four first tasks each compute the same
    traces. World data: the traces and regions must stay equal, with a
    Codex review.
  - **6d. The loading screen's points:** about 1 s passes between READY
    and the reveal; prop jobs counted before the reveal; the hidden 3D
    world not rendered while loading. Built here (user 2026-10-11); expect
    conflicts with A4.95's branch at the merge.
  - Open for a free, cool machine: how many generation tasks run while
    loading and at which priority (low priority holds them to three of the
    pool's ten threads; single trials read 5.8 to 11 s and settle nothing).
  - **Built on 2026-10-11** (`81a8b8a52` to `f635aa67f`; readings in the
    log's last section):
    - 6a: a field sample is an array read by `TerrainSample` slots; a
      wall's cliff check reads levels only and is bounded by the cells'
      levels; dry cells skip the lake passes; tops emit without arrays; a
      sample's own top is memoised. The 25 start chunks mesh in about
      300 ms a chunk alone (459 before); every fingerprint is equal. Pure
      moves: `TerrainContourTops`, `TerrainContourEdits`.
    - 6c: `TerrainStreams._claim` / `_publish`: a trace or region is
      computed once, other askers wait (`test_stream_caches.gd`).
    - 6b: `SpawnSearch`: the anchor and the starter's spot on one pool
      task; `open_world` holds the main thread about 0.45 s instead of
      1.5 s (`test_spawn_search.gd`).
    - 6d: the start area's waiting jobs count before the reveal; the
      covered 3D world is not drawn before the warm-up phase.
  - **The open ends of package 6 are closed** (2026-10-11 evening, the
    log's section of that name): the stream caches keep only a finished
    result (a real script error was tried in both builds); the particles'
    removal is seen in a window and held by `test_local_emitters.gd`;
    "the world object's first creation" was the title's preload not yet
    done when a script opens a world within 1.5 s of the launch (29 to
    35 ms once the title has idled); READY to the reveal fell from about
    730 to 380 ms (four cover quadrants grow at once behind the loading
    screen, `GroundCoverQueue`); the mesher's rest brought the start
    chunks to about 260 ms a chunk alone and 400 ms each with four at
    once; the world's job queue is `WorldJobs`.
  - **Left on purpose:** `generated_world.gd` is at 644 lines; the edit
    rebuilds' machinery is the next part to move out, in the architecture
    step after the merges (other unmerged branches change it). The task
    count and priority while loading is still to be read on a free
    machine.
- **6e. An engine build without the per-frame timestamp queries.** The
  user's decisions of 2026-10-11:
  - **One patched 4.6 build for everything:** the editor, the
    repository's `.tools` engine (the tests, `tools/check.py`, every
    reading) and the export templates come from the same patched 4.6
    source; the affected suites run once against it.
  - **Its own session, after the Slime pilot has its readings** (the
    compile loads the machine for 20 to 40 minutes).
  - **Windows is read by the user** on their own PC with
    `tools/perf/query_probe`: first the official 4.6 build alone (its
    median and its "OpenGL API" line), then the official against the
    patched Windows build.
  - **Upstream:** the issue's draft is
    `Documentation/upstream/godot-gles3-timestamp-queries.md`; the patch
    joins it once the build has checked it. The user sends it, or
    releases it to be sent.
  The change: `GLES3::Utilities::capture_timestamp` issues its GL query
  only while a reader exists (`capturing_timestamps`, a viewport
  measuring its render time) and reads back only issued queries. Before
  and after with the probe and the walk; the pictures must be the same
  (the change touches no draw). Every earlier reading of what a part of
  the picture costs is taken again with the patched build before package
  7's settings are judged.
  **Built on 2026-10-12** (the log's section "Package 6e"):
  - The patched build is the repository's engine: `.tools/Godot.app`
    (`4.6.stable.custom_build`; the official 4.5.2 stays beside it as
    `.tools/Godot-4.5.2.app`), a second editor
    `/Applications/Godot-Duskroots.app` beside the official one, and the
    universal macOS export templates under `export_templates/4.6.stable/`.
    The source and the build live in `~/godot-build`;
    `tools/perf/build_patched_godot.py` rebuilds them from the two patches
    beside it.
  - Read: the probe 6.4 -> 1.7 ms, standing 19.6 -> 11.4 to 12.5 ms, the
    walk 22 -> 14.4 to 17.3 ms; no `glQueryCounter` left in the sample;
    the suites of the world and the streaming pass under it.
  - A second patch joined (user 2026-10-12): GDScript's exit cleanup, which
    stopped at a freed list entry, left scripts uncleared and made three
    tests print leaks at exit.
  - The user's decisions of 2026-10-12: OpenGL and Metal, no Vulkan; the
    editor arm64, the templates universal (the export preset asks for it);
    the Windows editor cross-built for their reading; both patches in every
    target; a draft for upstream for each finding
    (`Documentation/upstream/`), sent by the user.
  - Two small changes in the game came with it: the generation config is
    checked once and sealed (its reads ran every check), and a chunk's
    collision shapes are sent to the physics server once instead of twice.
  - Open: the Windows reading (the user); the readings owed with the
    display awake (the walk capped at 60 against uncapped, the release
    build against the editor, the full screen at the display's own
    resolution); the two upstream issues.
- **6s. Sprite sheets, a pilot with the Slime** (user 2026-10-11, before
  package 7). The creatures are 24,824 single PNGs (239 MB; 112 to 128 px
  a frame, uncompressed, no mipmaps), each a texture of its own: texture
  memory stands at 1.8 GB at the reveal and grows while frames trickle in
  (16 a frame), and the draw spike follows the creatures. The Slime alone
  is 10,560 frames in eight forms (84 MB). The pilot: the Slime's clips
  as sheets with the frames cropped to their figure and packed (offsets
  in the table), built by the Blender pipeline's sheet builder
  (`docs/pipeline/README.md`), read by the creature's library in place of
  single frames; a test that every frame is pixel for pixel today's;
  readings in a window of texture memory, load time and the spike, shown
  to the user before any other kind follows. No visual loss, no VRAM
  compression. Art integration fails closed
  (`.claude/rules/art-and-creatures.md`): the sheets are a new reviewed
  version beside the frames, nothing approved is overwritten, no
  duplicate imports or UIDs. Afterwards, as steps of their own: indexed
  textures (a palette in the shader), kinds unloaded when none is near.
  Cheap first check: does the spike go when a kind's frames are drawn
  once behind the loading screen?
  - **Built on 2026-10-11** (`638933710`; readings in the log's section
    "Package 6s"): `tools/blender_pixel/creature_sheets.py` packs an
    export's frames beside them, the Slime's eight folders are 9 pages
    (30 to 43 % of the frames' texels, 389 MB of RGBA8 down to 130 MB);
    `CreatureSheets`, `SpriteAnimationSystem.build_sheet_sequences` and
    the loader and the Slime's shaders read them (since `22a89d1d6` on
    `feature/sheets-6s`, not in `main`: a `SheetFrame` drawn on the full
    canvas and one integer texel reader, `dr_frame_texel.gdshaderinc`, for
    body, halo and shadow twin; `frame_grid` is gone)
    (`docs/pipeline/README.md`, "Runtime sheets of cropped frames");
    `test_creature_sheets.gd` proves every frame equal. The user's
    decisions that day: the window readings in one block at the end; the
    sheets inside the `v4` folders beside the frames, no new version; the
    art gate for a repack of approved pixels is the automatic evidence
    (the equality test, the packer's check, hashes, a dated backup, the
    A/B picture in a window), and the sheets are then active on the
    unmerged branch.
  - **Open, in this order** (the user moved the window block to
    2026-10-12):
    1. The A/B picture: `tests/capture_sheet_compare.gd` (sheets, single
       frames, sheets again, the clocks stopped). A first run, with the
       clocks not yet held between the passes, showed the same picture to
       the eye (halo, glow, shadow) and scattered single pixels that
       differ by about as much as two sheet passes differ: not a proof
       yet.
    2. With it clean: `CreatureSheets.enabled` on, in a commit of its own.
    3. The cheap first check and the spike: `tests/measure_creature_draws.gd`
       with `--no-sheets`, `--no-sheets --predraw`, the sheets, and
       `--no-lights` / `--no-halo` if a spike names a light or a second
       pass (beside the first draw of a texture a shader variant or a
       form's light becoming visible is a suspect: one more draw call,
       no node added).
    4. The walk with and without the sheets in turn
       (`measure_streaming.gd`, `-- --no-sheets`): texture memory, each
       library's load time, median and frames over 33 ms; once more with
       the timestamp-query shim.
    5. The readings to the user with a recommendation on the other kinds.
       Packed as they are (an offline estimate with the packer's own
       cells), all 24,824 frames go from 2,613 MB of RGBA8 to 710 MB in
       56 pages; the large ones are the Eisschnepfe (320 px frames, 666
       to 104 MB), the Hohlspinne (430 to 124) and the Erzknacker (418 to
       94). A kind joins only with its display code reading the sheets
       through the integer texel reader (`CreatureSheets.READERS`), its
       test and the user's word. **2026-10-16 (6s):** the A/B's cause
       measured and fixed on `feature/sheets-6s` (`22a89d1d6`): cropped
       AtlasTexture quads made the shadow twin rasterise differently and
       float UVs picked the neighbouring texel below 1 px a texel; with the
       full-canvas frame and the integer reader the art gate's window run
       showed sheets equal to frames in all six shots. The sheets stay off
       until the user's word.
    6. Left as it is: `fragment_mob.gd` stands at about 617 lines (608
       before); its library (`_library`, `build_library`,
       `adopt_library`) is the part to move out when other kinds join.
- **7. Further settings** (section 5): streaming reach, render resolution,
  shadow resolution, each built switchable with pictures and frame times;
  the preset rule by device.
  Read again with the patched engine (2026-10-12, the log's table): the
  frame now answers to them. Of 14.0 ms standing at the spawn the sun's
  shadow is 8.8 ms and the terrain's casting 7.9 ms (its own shaders in the
  shadow passes: the same triangles with a plain material leave 6.9 ms in
  all, but do not cast what the shaders cast); a 2048 map saves 4.5 ms, a
  1024 map 6.2 ms, one split 5.2 ms, the 3D picture at half size 2.1 ms.
  Also to settle there: the frame cap. In a window vsync does not hold the
  frames, so the game renders flat out in its default settings;
  `graphics/fps_cap` exists and is 0. Capped at 60 against uncapped is to
  be read with the display awake, and the user's aim is a constant 60
  frames a second as the minimum (2026-10-12).
  **The three readings owed are taken** (2026-10-12, evening; the log's
  last section, on the merged state `fe278663b`):
  - The full screen, as the user plays, is under 60 frames a second from
    the first minute: 37 on the external monitor and 44 on the built-in
    display with the step full, 53 with the user's own step (efficient).
    The picture's size is the largest part (the engine draws a 1080p
    monitor at 3456x2160 while the built-in display is attached), the
    terrain's shadow the second; both taken together read 10.4 ms instead
    of 27.0 ms.
  - No walk of three minutes holds its frame rate: the thermal pressure
    level reaches 2 within one to two minutes, the cores run 1.5 to 3.2
    times slower and the scripts then fill the frame. A cap at 60 holds 60
    for about 100 s in the window and delays this by half a minute; the
    release build's scripts are 1.2 to 1.4 times faster. The full screen
    with the 3D picture at half size, the step efficient and the cap held
    57 to 60 for 180 s (5 % of its frames' work over 16.67 ms): the nearest
    reading to the aim so far, not the aim.
  - Vsync is not read yet.
  **Read and built on 2026-10-13** (the log's two sections of that day):
  - The readings owed are taken beside the user's power log: series T
    (the stand, the paced walk, the walk, the walk with nothing drawn, the
    walk with the step efficient), vsync, the shadow trials, the scripts by
    function, the walk by real input, the release build in the user's full
    screen with and without the half-size picture.
  - **The terrain's shadow is rebuilt** (`TerrainCastShaders`,
    `CutawayGlobals`): the cutaway's discard is out of the ground's shadow
    program while nothing is cut away. The step full reads 5.7 ms instead
    of 11.8 ms standing in the window, the picture pixel for pixel the
    same; the switch costs 0.1 ms. The step efficient is still 0.7 ms
    cheaper and stays a step.
  - **The render resolution is a setting** (`RenderResolution`, the third
    engine patch, installed): its default draws the 3D world in the
    screen's own pixels. With it, the rebuilt shadow and the frame cap's
    new default the user's own play reads 59.6 frames a second over 15
    minutes by real input in the release build (58.6 to 60.0 in every
    minute; 40.7 over 3 minutes before), at 3.6 W of GPU and 2.4 W of CPU.
  - **The ground cover's tufts** give their depth bias to the vertex: half
    the cover's cost, the cover as dense as it was.
  - **Not reached: a minimum of 60.** That reading has 60 frames over
    33 ms, seven of them of 75 to 120 ms and three of 0.2 to 0.9 s; the
    render phase leads in 24 of the 60, the scripts in the others.
  **Read and built on the afternoon of 2026-10-13** (the log's section of
  that name; runs e1 to e7 in a window the user opened):
  - The warm-up's proof on the renderer: no project shader file compiles
    in the walk, the first cutaway is no slow frame (1021 ms before).
  - `DrawnFrames` (a covered window is waited for once and its looks are
    drawn again), the reveal's two forms kept apart from the cutaway's
    ask, a kind's projectile library loaded with its own, the catalogue of
    generated looks with its checker, the engine's fourth patch
    (installed on the user's word). With all of it the walk compiles
    nothing after the reveal and has no frame over 26.0 ms.
  - Not reached: a minimum of 60 (the scripts' frames, section 4).
  **Order from here, superseded by the list after it** (the user asked on
  2026-10-13, 12:50, for no game start for now: what needs a run waits for
  their word):
  1. **The shader compiles in play** (the frames of 70 ms to 0.9 s; the
     log's section on them). Built and unproven: the warm-up draws as the
     world's window does and counts drawn frames, the reveal draws the
     ground's twins. Owed: the proof run (the walk and a first cutaway
     with the engine's compile print: no compile in play); then the looks
     the warm-up cannot draw on a quad, drawn behind the loading screen as
     the world draws them (one of every creature kind, the sprites' and
     particles' generated materials, the liquids); and why the 4.6 build
     keeps no shader cache on disk (a run that prints the GL's program
     binary formats).
  2. **The 3D picture's cost a pixel** at the built-in display's size (a
     surface of 5.4 megapixels there): the top shader's scan of the cells
     round a pixel is at most 0.9 to 1.8 ms; culling back faces is
     disproven; the cover is done.
  3. **The streaming step's jobs over budget** (the cover's builds first,
     by biome), and the Slime's sprite sheets (package 6s) for the
     creatures' first draws and their texture memory.
  4. **The generation tasks** (about 240 ms of GDScript a chunk, 0.5 to 1.1
     cores of the worker pool): first the script itself (`g` and its
     callers in `TerrainContourField`, the `ChunkCoord` and
     `WorldContract.token` calls on the generation path, the threshold
     sums a sample), with `base_hash`, the snapshot and the mesh equal;
     native code or a lower thread priority only if that is not enough,
     each as its own measured trial.
  5. **A creature's tick**: one snapshot of the ground a creature and tick.
  6. **The long reading again** once the compiles are out of play: 10 to
     20 minutes by real input in the release build (the first one, z1, is
     in the log: the held directions kept the figure within 257 m; a walk
     that keeps generating chunks is still to be read), then the
     acceptance reading, defined with the user (the exported game, the
     user's full screen, real play, the directive's measures). Until it is
     taken the aim counts as not reached.
  **Order from here, as of the afternoon of 2026-10-13** (the user took
  the second screen away and asked for no game start until further word:
  what needs one waits):
  1. **Every creature** (the user's word): built headless on the evening
     of 2026-10-13 (`c1b6664c2`; section 4 and the log's section of that
     name): each kind's, each projectile's, a cave's and each figure's
     library through the loader, the guard, the catalogue's checker in the
     creature tests. Its reads on the renderer are among the owed runs.
  2. **Owed runs, once a window is given**: a cool machine with the final
     state (e6 and e7 ended at thermal levels 1 and 2); the walk by real
     input for 10 to 20 minutes; a cave, the depth view, night and dusk,
     an ice and an ash biome, a structure, an Ancient and an Elemental,
     each with the compile print; the built-in display; the Quality page's
     row and the frame cap's Automatic in a plain game start.
  3. **The scripts' frames**: the streaming step's jobs over budget (the
     cover's builds by biome), a creature's tick (one snapshot of the
     ground a creature and tick), the first spawn of a kind.
  4. The 3D picture's cost a pixel on the built-in display, the generation
     tasks, the long reading, the acceptance reading: as in the list above.
  **Taken on the evening of 2026-10-13** (the second screen back; the
  log's section "The final state on the renderer"): the final state on a
  cool machine (f2: no frame over 23.4 ms in the 180 s walk), 15 minutes
  by real input and 15 minutes of generating in the release build at
  thermal level 0 (z2, z3: mean 60.0, 1 % low 54.2 and 52.1). **Open from
  them:** two frames of z3 with a long render phase (64.9 and 35.0 ms)
  that were no shader compile and did not repeat at their place (e9);
  next z3 again with the tool's new per-frame columns, then the runs
  still owed from item 2 (night, snow, ash, the stages, a cave, the
  built-in display).
  **Added that evening, from the other sessions' hand-overs** (section
  8): the first opening of a screen with its own canvas shader, with the
  compile print (what a canvas program's first draw costs; after it the
  user decides on a shared canvas warm-up, whose first user would be the
  Rissgeflecht screen); the flame elemental's stage once its branch holds
  the new main (built on 4.5.2, never run on the 4.6 build); the frame of
  a dig's rebuild with the session of tunnel package 3. Those sessions
  and the one of package 6s (the Slime's sprite sheets) start no Godot
  without asking the performance session, which tells them when its runs
  are taken.
  Owed too: Codex's read of `c1b6664c2` and its read of the two frames
  (both prompts in `~/godot-build/readings/tools/`, beside the run
  scripts and the readers).
  Still the user's: the preset rule (which preset a first start picks),
  the acceptance reading's terms. In `main` since the evening of
  2026-10-13 (`51b12fd11`, the user's fast-forward; a session isolated to
  a worktree cannot run it); the work goes on on `feature/perf-streaming`.
  Decided on 2026-10-13: the render resolution's default and steps, the
  frame cap's default (section 5); the fourth engine patch's install.
  **Taken on the night of 2026-10-13** (the log's section of that name):
  Codex's two reads and a follow-up; the guard's gap they found closed
  (`7ce70401f`); count runs at night and in snow (no compile in the walk,
  no library on the main thread); the frame probe and z4 (not a clean
  repeat: other load from its seventh minute; no compile in the walk by
  its own history, no draw of z3's kind, the canvas fence's wait never
  entered); the scripts' frames read from the rows taken (a creature's
  first ticks lead, and the place repeats them). The Animation Lab was
  removed on the user's word (`4c21b2f85`).
  **Order from here, as of 2026-10-14 (afternoon, handed to a fresh
  session):**
  0. In the worktree, uncommitted: the cave's libraries asked for at the
     way in (`world_spaces.gd`, `mob_director.gd`,
     `creature_frame_loader.gd` `held`, a check in
     `test_creature_frame_loader.gd`) and a fix of `--first-ticks`
     (`measure_play.gd`: the stamps kept in plain Arrays). Run
     `test_creature_frame_loader`, `test_cave_travel`,
     `test_cave_creatures` and a parse check, commit, let Codex read it,
     then prove it with `count_run.sh ... --cave=20,60` (no wait between
     "the cave ready" and "opening", the guard's `late` list empty).
  0b. Codex's read `codex_j_prompt.md` (both theses on the first ticks,
     the probe, the two fix commits) was scheduled for 17:13 with its
     answer at `~/godot-build/readings/2026-10-14/codex_j_out.md`; the
     fragment fix session waits to start its own Codex read until this one
     is in (tell it "Codex frei").
  0c. Built next on the user's word: the shared canvas warm-up
     (`RenderWarmup` draws every canvas_item shader once on the UI's own
     canvas behind the loading screen; the Rissgeflecht sessions are its
     first users); an Ancient's ground sets near the figure only, loaded on
     threads ahead, packed where sensible, never a main-thread read or an
     empty frame (design with Codex first; memory read on the stages).
  1. **A creature's first ticks.** The ticks with the most physics scripts
     repeat at the same places of the walk (189.5 s and 205.4 s: 12.8 to
     20.4 ms in one tick, in z3 and z4): find the kind and the call (a
     profile window there, or the kinds' first ticks timed headless), fix
     it in the shared mechanism, prove it with the walk.
  2. **The owed runs** (a window): z3 once more, clean (`probe_run.sh`;
     the disk at `/Volumes/SSD` idle or out). The count runs still owed:
     the built-in display (`--screen=1`), ash (`--start=` at open ash
     ground), the stages, a cave's passage (`--cave=`: its wait, the
     guard's lists, the compiles), the pause menu's first draw
     (`--menu=`: what a canvas program's first draw costs; after it the
     user decides on a shared canvas warm-up), the flame elemental's stage
     once its branch holds the new main.
  3. Codex's read `codex_h_prompt.md` (the two fix commits, z4, the
     scripts' frames), asked again after its usage limit.
  4. The scripts' other frames: the process-led one of z3, the flush of
     chunks leaving (z2), the tick's growth with the creatures; the
     generation tasks' CPU load.
  5. Then the user's: the preset rule, the acceptance reading's terms. And
     the throwaway diagnostics out of the engine source, the editor and
     release targets rebuilt (`frame_probe.py off`, then the two older
     prints `off`).

  **Order from here, as of 2026-10-14 (evening, handed to a fresh
  session).** Done that evening: items 0, 0b and the canvas half of 0c of
  the list above; item 1 found and fixed (the log's section "2026-10-14,
  evening": a new creature's second motion test swept from the world's
  origin; w2 has no physics step of 8 ms in its nodes' ticks).
  0. Codex's reads owed, handed over on the user's word (the handing
     session's schedule was stopped, nothing of it runs): the next session
     schedules them in its own background as its first step: k
     (`~/godot-build/readings/tools/codex_k_prompt.md`: the commits
     `a5f8d7e2a`, `f4b213c89`, `e13b10dba`, `ec1fb4a44` and the stall
     thesis) with `codex_when.sh 202610142214 ...` (Codex's usage limit ends
     at 22:13 that day; a later start needs no wait), then l
     (`codex_l_prompt.md`: the Ancients' ground-set design) with
     `codex_after.sh` on k's answer. Answers at
     `~/godot-build/readings/2026-10-14/codex_k_out.md` and
     `codex_l_out.md`; `codex_k_log.txt` holds the first try that hit the
     limit. A read that ends on the limit again is scheduled again. Every
     finding is checked in the code before anything is changed. The
     fragment fix session's short read comes after l.
  1. The fragment and cave mobs' spawner (`fragment_spawner.gd`) belongs to
     the session "Fix fragment mobs' first state computed at the world
     origin" (told 2026-10-14): once it places them before `add_child`
     (best through `ActorContact.enter`), a walk's `placed_late` is empty;
     until then they are held and noted. Then `test_cave_creatures` can
     refuse `placed_late` too. Agreed with it by message (2026-10-14,
     evening): it keeps `fragment_spawner.gd`, `fragment_mob.gd` and
     `fadenfuchs.gd` (its worktree `fragment-first-state`, a test
     `test_spawn_place` that compares each kind's server transform with its
     node's); it does not touch `_spawn_fadenfuchs` and
     `ElementalActor.spawn`, which `ec1fb4a44` changed here; after this
     branch's merge it moves its spawner onto `ActorContact.enter`. It asks
     the performance contact before every Godot start and wants one short
     Codex read after k and l.
  2. An Ancient's ground sets (the user's decision of 2026-10-14, design in
     `codex_l_prompt.md`): with Codex's answer, the design and its open
     choices go to the user (AskUserQuestion: the horizon, the release
     rule, packing at export or at load); built "bruchsicher" (no
     main-thread read, no empty frame), then a count run on Gaiathyr's stage.
  3. The canvas warm-up's proof on the renderer: a count run with `--menu`
     (no `CanvasShaderGLES3` compile in the reading) and `compile_costs.py`
     on the frames where the canvas programs now compile.
  4. Generation integer-deterministic (the user's decision relayed by the
     session "Duskroot Multiplayer Anforderungen analysieren" [cff415] on
     2026-10-14; split by messages with it): no new float quantization or
     float comparison that decides topology in generation code; the integer
     generator as its own package with golden records and the user's look
     approval, after items 2 and 3 (the user, 2026-10-14); measure integer noise in
     GDScript against FastNoiseLite built with `-ffp-contract=off`;
     collision building kept separable from render meshing. cff415 writes
     the spec (`coop-and-servers.md` §10.2) and a determinism test, asks
     before every Godot start, builds nothing from `~/godot-build` without
     word, and asks before a GitHub push (pack-objects load).
  5. The clean z3 on the user's word; the owed z-runs then read the new
     placement against z3 and z4.
  6. The scripts' other frames (the process-led one of z3, the flush of
     chunks leaving, the tick's growth with the creatures); a creature's
     first tick is still 2 to 4 ms of real work (headless, editor build).
  7. Five throwaway diagnostics in the engine source (`frame_probe.py`,
     `shader_log.py`, `version_probe.py`, `tick_probe.py`,
     `motion_probe.py`, each `off`) before anything is installed; the
     editor and release targets rebuilt. The uninstalled builds with them:
     `~/godot-build/godot/bin/godot.macos.editor.arm64`,
     `~/godot-build/godot.release_tickprobe` (tick and motion probe),
     `~/godot-build/godot.release_probe` (frame probe).
  8. The merge into `main` once Codex's read k is in and its findings are
     dealt with (the user, 2026-10-14: other sessions then build their
     creatures on `ActorContact.enter`); the main checkout's one-line change
     in `player.gd` blocks a fast-forward that touches it: hand the user the
     command. The repository has the remote `origin`
     (`git@github.com:NoxiiiiChris/duskroots-game.git`, private, set up by
     the session cff415).
  **Order from here, as of 2026-10-15 (the performance contact is the
  session local_a6e14de4).** Done: item 0's read k1 (the four commits) and
  its findings (`7e4de2e53`, `71e1514c5`, `cb61fc252`; the log's section of
  2026-10-14 night and 2026-10-15); item 1 (the fragment fix `046bab7c9` in
  main and merged into the branch, `a3c45117d`); item 3 (c13: no compile in
  play). Codex runs with `-m gpt-6.1-sol` (the user, 2026-10-15).
  0. The merge into `main` (the user's decision of 2026-10-14: after read k
     and its findings): the user fast-forwards `main` in the main checkout;
     its uncommitted blank line in `player.gd` is the import's and is
     reverted first. Then the roadmap page (`--desktop`), and the fragment
     fix session moves its spawner onto `ActorContact.enter` and adds
     `placed_late` to its test.
  1. Package 6s goes on after the merge, in a fresh session on its own
     branch from `main` (the user, 2026-10-14 night), started by chip from
     the performance contact; windows through the performance contact. Its
     hand-over: `Documentation/handover/package-6s-sprite-sheets.md`.
  2. An Ancient's ground sets: Codex's read l is in
     (`~/godot-build/readings/2026-10-14/codex_l_out.md`). The user's
     decisions (2026-10-15, AskUserQuestion): the sets of the biomes within
     a radius around the figure, loaded ahead on threads (the radius is
     proposed when it is built); release by owner counting, "nicht nur von
     Gaiathyr, sondern für alle bisherigen und künftigen Ancients und Mobs,
     welche sowas brauchen" (one lifetime in the loader for every creature
     library); the FX strips packed later, at export, through the art gates.
     A spawn must not wait for a reload in play (section 8, rule 4): a mob
     kind's library is owned by every resident chunk that plans it, not by
     its live creatures alone. The technical design goes to Codex
     (`-m gpt-6.1-sol`) before it is built. Codex's demands
     for "bruchsicher": separate states for loaded, failed and waiting, a
     set counted loaded only when every clip, direction and frame is there;
     no `library.json` read on the main thread; one asynchronous spawn
     entry (a direct `spawn` uses only a prepared library); the switch of a
     set made inside `present` (`set_sprite_frames` stops the sprite);
     owner counts and generations for release, every holder unwound; biomes
     mapped to sets before they are counted. Counter-tests: a missing strip,
     a late set mid-clip, two figures on different grounds, a drop during a
     request, a world change before the callback, a capture's direct spawn.
     Then a count run on Gaiathyr's stage (c7 read 5,465 MB).
  3. Generation integer-deterministic (item 4 above): after the ground sets.
     Its scope (the session cff415's Codex read of main `fb836a2d3`, each
     point checked by it in the code, relayed 2026-10-15): every
     authoritative generation decision, not only the height noise
     (`terraced_world_generator.gd:276-283`): the cave layout's curves and
     levels (`cave_layout.gd:219-246`), the rivers' slopes and thresholds
     (`terrain_rivers.gd:58-74`), the landmarks' rims
     (`terrain_landmarks.gd:157-177`), ruin sites
     (`ruin_sites.gd:249-271,341-350`), groves and collidable props
     (`world_groves.gd:55-75,95-109`, `world_prop_scatter.gd:181-204`); the
     ground cover is cosmetic. `WorldChunkState.base_hash` covers surfaces,
     connectors, tiles and identity, not props or collision: its
     determinism test hashes those too. Collision without render meshes
     needs the first build and the edit rebuilds alike
     (`terrain_presenter.gd:321-359,386-415,458-484`).
  4. Chunks leaving: `GeneratedWorld._detach` frees every leaving chunk's
     body in one frame (4 to 6 chunks: a median 3.5 to 5.3 ms of flush, at
     most 11.4 ms; w2's only frame with a busy part over 16.67 ms); spread
     the frees over frames without changing when creatures leave.
  5. The clean z3 on the user's word.
  6. The scripts' other frames (item 6 above): the physics steps of 40 to 89
     creatures' usual ticks (h17).
  7. Codex's read k2 (`codex_k2_prompt.md`: the off-CPU steps, which the
     release template shows too, headless).
  8. The throwaway diagnostics out of the engine source before anything is
     installed (item 7 above).

  **Order from here, as of 2026-10-15 (afternoon; the user: this session
  coordinates until the merge, then a fresh performance session that loads
  the coordination mod takes over).** Done: item 2 of the list above, the
  ground sets and one lifetime for every creature library (`cdcf4855c`,
  Codex's read m and its findings; c14: Gaiathyr's stage 2,858 MB of
  textures against 5,465 MB in c7, no compile in play, no library built on
  the main thread); main merged in (`640dcc129`).
  0. The merge into `main`: the user fast-forwards `main` in the main
     checkout (its uncommitted blank line in `player.gd` is the import's and
     is reverted first). Then the roadmap page (`--desktop`), and the
     sessions waiting for it are told: the fragment fix session (spawner onto
     `ActorContact.enter`, `placed_late` in its test), the Rissgeflecht
     screen (the canvas warm-up), package 6s, the tunnel session (package 3,
     the tool Graben) and the flame elemental (both: section 8 sent; each
     owes a count run with the compile print through its new content before
     its merge, the tunnel's on the frame that applies a dig).
  1. The creature architecture (`Documentation/plan/creature-architecture.md`;
     the user's decisions of 2026-10-15 after Codex's read o: a thin
     `Creature` base with composed parts, kinds told apart by separate
     traits, every kind in turn, each with an extended trace and its own
     commit). It carries the splits due (`ancient_actor.gd` 623 lines,
     `fragment_mob.gd` 647, `elemental_actor.gd` 604) and the scripts'
     frames (p3: with 21 slimes `SlimeBrain._physics_process` 0.5 to 2.7 ms
     a frame with what it calls).
  2. A kind loads ahead of residency (the user, 2026-10-15, Codex read m's
     finding 5): its library is asked for when a chunk in the ring beyond
     the resident one plans it, so neither a first encounter nor a return
     waits for its load; measured with the package.
  3. Generation integer-deterministic (the scope in item 3 of the list
     above).
  4. Chunks leaving spread over frames, with Codex's read n as its checks
     (`~/godot-build/readings/2026-10-15/codex_n_out.md`): a hidden chunk's
     props leave the group queries at once (the paving feeds the gait, the
     traces and the ruin sounds read the groups), the world's fallback
     drains its queue, one free a frame bounds no frame's time (d1: one free
     up to 5.709 ms); read on the renderer.
  5. The clean z3 on the user's word.
  6. Codex's read k2 (the off-CPU steps).
  7. The throwaway diagnostics out of the engine source before anything is
     installed.

  **Order and start conditions, as of 2026-10-15 (evening; binding for the
  next performance session; the user: it starts only when its work can
  begin, and works in this order).** `main` holds everything above
  (`47e1509ae`). The session is started when the first of these happens,
  and the session that causes it tells the user: a session asks for a count
  run (the tunnel's package 3 once its tool runs; the flame elemental after
  the user's light decision and its merge of `main`), or the fragment
  follow-up (`fix/spawner-actor-enter`) is in `main`. Its first step checks
  every start condition below against `origin/main` and the board; an item
  whose condition does not hold waits, and with nothing to do the session
  reports what each item waits for and ends without a change.
  1. On call, before any build package: the count runs other sessions ask
     for: the tunnel's apply frame (a 10 m corridor over a chunk border, a
     lasso chamber at `TerrainEditAuthority.MAX_AREA` over two chunks, a
     break-through); the flame fight (about 38 lights against the engine's
     32 a frame and 8 an object, after the user's look decision); a screen's
     new full-screen layer. When idle between them: Codex's read k2; the
     clean z3 only on the user's word; the throwaway diagnostics out of the
     engine before anything is installed.
  2. A kind loaded ahead of residency. Start: `fix/spawner-actor-enter` in
     `main`. **Built and measured (2026-10-16, branch `perf/kinds-ahead`;
     log "a kind loaded ahead of residency"):** with the ring no residency
     waited after the world start's tail in 240 s of walking; without it
     kinds waited in play and loaded again after their release. The user's
     follow-ups of 2026-10-16: (a) the world's reveal waits for the
     libraries of the start area and the ring too (28 kinds were still
     loading when play began): **built and measured** on
     `perf/start-creatures` (`MobDirector.counters` as a source of the
     load's warm-up; no wait after the reveal in 120 s); (b) the ring's
     lead at x2 the run (7.8 m/s, `measure_play.gd --speed`): one wait in
     240 s, a Slime form (1.3 s), since a site's forms are named only once
     the plain Slime is loaded.
     The count runs of item 1 were taken on 2026-10-16: the flame fight (no
     compile, the light budget `EffectLights` on the user's word, in `main`)
     and Graben's apply frame (no compile; the chamber's click frame 68.1 ms
     is the tunnel package's own; each swap one job of up to 5.6 ms, item 3).
  3. The terrain edit's apply frame and chunks leaving. The tunnel session
     READ the shared swap: one `WorldJobs` job a chunk, not split by the
     3 ms budget, in which `set_faces` builds GodotPhysics3D's BVH on the
     main thread and `attach_sides` re-creates every step, cliff and rail
     shape of the chunk; chunks leaving with Codex's read n as its checks.
     Start: tunnel package 3 in `main`, its apply reading taken. **Both
     hold since 2026-10-16** (package 3 in `main` `6e6e3d0b1`; Graben's
     click-cost fix re-read: the chamber's click frame 34.7 and 33.6 ms
     against 68.1 ms; the underground water, `e0fdaa94e`, then let the
     lake gate search read every hollowed column, 247 to 290 ms, until it
     read each column once and only beside a lake on 2026-10-20: 34.7 ms
     again in a clean release run, rule 14 of section 8). **Measured and decided (2026-10-16; log "the
     terrain edit's swap by part"):** a chunk's swap costs 1.2 to 5.6 ms,
     the mesh and the floor's collision most of it; the BVH is built on
     the main thread whatever thread asks (Codex's read r). The user:
     "chunks leaving first; the edit swap stays as it is". **Built** on
     `perf/edit-swap`: `ChunkDepartures` takes a leaving chunk's body out
     of the tree at once and frees one a frame (before: 4 to 6 freed in one
     frame at a border crossing, 6 to 8.9 ms); Codex's read s found no
     regression, its test finding is fixed. **Measured** (2026-10-18,
     release, the walk of 120 s): in the frames where 4 to 6 chunks leave,
     the world step at most 3.6 ms instead of 11.8 ms and the busy frame at
     most 13.6 ms instead of 36.4 ms; the reading's longest frame 21.4 ms
     (36.5 ms before).
  3a. **Chunk cache in memory** (the user, 2026-10-16; decisions in the
     table below). A chunk left behind keeps its generated data in memory,
     so walking back does not generate it again. Start: item 3 in `main`
     (the cache hands its chunks to the same swap). **Measured (2026-10-18,
     log "the chunk cache in memory"):** the contour mesher is three
     quarters of a generation task (214 of 284 ms on one thread); its
     pieces with the ring, the windows and the shadow walls compress to a
     mean 0.43 MB a chunk (the worker's whole output holds 8.5 MB live and
     its props plan holds textures, so it is not cached). The user's
     budget: 128 MB (2026-10-18). **Built** on `perf/chunk-cache`
     (`ChunkCache`, Codex's reads t, u and v): one blob a chunk with the
     mesher's result and the inputs it was made from; a worker uses it
     only when its checksum holds and the coordinate, ring and windows equal
     its own task's, otherwise the mesher runs and the fresh blob replaces
     it; the rest of the task (the chunk state with the admission check, the
     props plan) runs on every visit. The map lives on the main thread; the
     chunks a runtime holds are pinned, the longest unvisited leave first;
     one cache for the open world's spaces (`WorldSpaces`), so a cave
     entered again finds its chunks; a world that closes keeps its entries,
     one that fails drops them; `--no-chunk-cache` leaves it out.
     `test_chunk_cache` (in `check.py`) is red without it. **Measured**
     (2026-10-18, release, a walk turning round every 160 m, two pairs in
     alternation): about 31 % of the chunks come back and all of them from
     the cache; their task a median 49 to 52 ms instead of 197 to 208 ms,
     their way from the request to resident ground a median 150 to 166 ms
     and at most 284 ms; all chunks' median 266 to 267 ms instead of 350 to
     367 ms (the tail is the fresh chunks'); the whole process 0.06 to 0.09
     CPU s a second less; the main thread and the frames unchanged. A
     straight walk (nothing comes back) pays the packing, about 0.02 CPU s
     a second, with the same streaming times. In play a chunk holds 0.28 to
     0.38 MB of the cache.
  3b. **A resident chunk's memory** (the user, 2026-10-18: planned after
     3a, built on the user's word). **Measured** (2026-10-18, headless,
     the editor build, the 25 chunks round the spawn built as the world
     builds them; log "the chunk cache in memory"): a resident chunk holds
     14.0 MB of static memory, its `mesh_data` 7.0 MB as bytes, of it the
     per-cell pieces 3.4 MB and the merged surfaces 2.8 MB: the same
     geometry twice (the surfaces feed the ground mesh's build and the
     shadow walls, the pieces the edit rebuilds and the floor's collision
     parts); 25 to 35 chunks are resident in play. **Read and measured**
     (2026-10-18, log "a resident chunk's memory"; Codex's read w found no
     reader missed): the merged copy is read only while a body is built or
     swapped (the ground mesh, `attach_sides`) and by the shadow walls'
     worker when the walls are missing; the merged floor and the meta
     `faces` by nothing; the pieces and the ring by the edit rebuilds, the
     floor's collision parts and the waterfalls; the terrain queries read
     the meta `cells` and physics. Taken off part by part a resident chunk
     held: the merged surfaces 3.40 MB, the merged floor 0.50 MB, the
     pieces 4.28 MB, the ring 0.15 MB, the shadow walls 0.29 MB, the
     collision 2.94 MB (the shapes keep their faces beside the physics
     server's copy). **The user's choice** (2026-10-18): the merged copy
     goes once a body is built; the shadow walls stay; the collision's
     copies are a package of their own, later, on the user's word (physics).
     **The collision's copies, measured** (2026-10-20, headless, the 25
     chunks round the spawn; log "the collision's copies"): of a chunk's
     2.94 MB the physics server (GodotPhysics3D, the setting DEFAULT) holds
     2.165 MB of its own (17,186 triangles, 132 bytes a triangle: vertices,
     faces, BVH), the shape resources' `faces` arrays 0.738 MB, the nodes
     0.036 MB. Only the resources' copy can go: by server-only shapes
     (Codex's read y: `CollisionObject3D` counts shapes by index, so a body
     could then never take a node shape again, and the RIDs need an owner)
     or by an engine patch (no debug view, no saving or navigation baking
     from the shapes, guarded update paths); with Jolt the server keeps the
     same array, so neither would save anything there. **The user's
     choice** (2026-10-20): left as it is.
     **Built** (`perf/resident-chunk-memory`, `TerrainMeshData`, Codex's read
     x): `attach_sides`, the last stage of the streamed build, of
     `TerrainPresenter.build` and of an edit's swap, lets the copy go; a
     later reader on the main thread takes `merged_of` (made again from the
     pieces, counted in `remerged`); the walls' worker gets the surfaces or
     the pieces bound on the main thread and merges them itself; the meta
     `faces` is gone; `--keep-mesh-copy` keeps the copy for a reading's
     comparison. `test_resident_chunk_memory` (in `check.py`) is red
     without it. **Measured** (2026-10-20, the editor build, exclusive full
     screen, the walk of 120 s): at the world start (25 chunks) 536 MB of
     static memory against 634 MB with the copy, 3.9 MB a chunk, as headless
     (14.4 to 10.5 MB a chunk); at the walk's end 666 to 667 MB with 35
     chunks against 740 MB with 34. **Release** (2026-10-20, afternoon, two
     pairs with `--keep-mesh-copy` in alternation, the walk of 120 s; log
     "the release reading of item 3b"): the process footprint at the end
     (35 chunks) 133 and 152 MB lower; the edit swap's jobs 1.7 to 7.7 ms
     against 1.5 to 6.0 ms, the same frames from the click to the last
     swap; the frames: all four runs hold 60 FPS for 45 s, then turn bound
     by the graphics chip and the heat, and the change's runs read a busy
     median 0.3 to 0.6 ms higher in the cool part (the render phase the
     same) and every phase higher in the hot part; the change adds no work
     a frame (READ), the gap's cause is UNVERIFIED. After an edit's swap
     the walls' worker merges the pieces first (about 1 ms, on a worker).
  4. The creature architecture, kind by kind (`creature-architecture.md`,
     section 5). Start: the flame elemental and the fragment follow-up in
     `main`, package 6s's Slime readings taken and the user's word on sheets
     for the other kinds, item 2 in `main`, no other session claiming
     creature files.
  5. Generation integer-deterministic (the scope in item 3 of the list of
     2026-10-15). Start: item 3 in `main`. When items 4 and 5 may both
     start, 4 goes first (the user, 2026-10-15).
  5a. **Chunk cache on disk** (the user, 2026-10-16; decisions in the table
     below), like the region files of a Minecraft world folder: a world
     restarted or continued reads its visited chunks instead of generating
     them. Start: item 5 in `main` (only an integer generator makes a cached
     chunk the same on every machine) and item 3a.
  6. Then the final performance test between the closed Playtest (A9) and
     the alpha release.

  **Chunk caching — the user's decisions of 2026-10-16** (asked after the
  inventory of that day: a chunk is generated anew at every visit, 250 to
  420 ms on a worker, most of it the contour mesher; nothing is kept when
  it leaves; nothing chunk-level is on disk but the player's edits; the
  generator is deterministic but float-based; the world start's terrain
  phase reads 4.6 to 7.4 s, release, windowed):

  | Decision | Choice | Why | Revisit when |
  |---|---|---|---|
  | Scope | Both, in stages: memory first (3a), disk after (5a) | The user: like a Minecraft world folder; nothing loaded for good, memory not filled up; later gains for the server in multiplayer | the memory cache's readings are in |
  | Order | Memory after item 3, disk after item 5 | A disk cache is identical across machines only with the integer generator | item 5 slips |
  | Memory limit | A fixed budget in MB, the longest unvisited chunk leaves first; no player setting | The user: the memory is not filled up | the measured size of a cached chunk |
  | Disk place and care | A cache folder of its own in the world's folder; the game discards and rebuilds a cache that no longer fits (another generator identity, a broken file) by itself; `save.json`, `edits/` and the descriptor are never touched | The cache is no save: it is regenerated from the seed and the edits at any time | never for saves (hard rule) |
  | Disk size | Every visited chunk is kept, without a limit (as Minecraft does) | The user's choice | a world's cache grows beyond what players accept |
  | Multiplayer | The server keeps both caches for its world; clients a memory cache for their session only, no world folder on a client | Host-authoritative worlds (`coop-and-servers.md`, which already names a chunk cache budget on the server) | A5's design |

  Decided by me from these (facts, not the user's): the key is the
  generator's `identity()` (contract, version, configuration, stage) with
  the chunk's coordinate; whatever depends on the player's edits, the
  water flows or hollows (the mesh's `windows()`) is cached only with
  their revision in the key or not at all, measured first; a cached
  chunk passes the same admission check as a generated one
  (`generation_identity`), so a wrong cache fails closed into a fresh
  generation. Measured in 3a (2026-10-18, item 3a above): the mesher's
  result is what pays and what is kept (0.43 MB a chunk), the windows
  travel inside the entry and are compared whole; the budget is the
  user's 128 MB.
- **9. End of the plan:** `main` merged again, the full suite once,
  `STATE.md`, the roadmap if a phase changes, then the user decides on the
  merge into `main`.

Also built on 2026-10-11: the setting `graphics/show_fps` (a row on the
Quality page, off by default) shows the HUD's frame rate label
(`3a5664d05`).

After performance, from the audit (`Claude outputs/audit-2026-10-09.md` in
the main checkout): data loss first (layer runs beyond the reader's limit,
destructive reload, saving across files, the silent schema 6 to 7 rewrite),
then the missing tests (SaveSystem, world catalogue, structure authority),
then architecture (player.gd, simulation inside the presentation), which
touches movement and input and needs the user's explicit release.

## 7. Traps

- The worktree has no `.tools` engine: start the main checkout's
  `.tools/Godot.app/Contents/MacOS/Godot`. In a session isolated to this
  worktree a guard refuses a command whose name is a quoted path: start it
  as `env "<path>/Godot" ...`, keep shell commands plain (no heredocs, no
  `cd ..`), and let scripts do the edits of several places.
- A guard hook refuses any command that names the check script while a
  Godot process runs anywhere; edit that file with the Edit tool.
- Measure only windowed, vsync off, interleaved rounds; a covered or
  minimised window idles and reads too fast. Look at the processes first:
  other sessions start suites and renders at any time.
- Measure only while the display is awake and the user's session is
  unlocked: with the display asleep macOS runs the game's main thread on
  the efficiency cores (frames twice as long, script phases two to seven
  times; 2026-10-12, the log's traps). Record the display's state and the
  user's idle time with each run, and throw away runs taken otherwise.
- `measure_streaming.gd`'s scan of the view (169 points a frame) is itself
  about a third of the standing script time: for what the scripts cost,
  walk without it.
- The engine is the patched 4.6 since 2026-10-12: a reading taken with the
  official 4.5.2 or 4.6 does not compare with one taken since.
- The engine's `Performance.TIME_PROCESS` and `TIME_PHYSICS_PROCESS` are the
  slowest step of the last second, set once a second: for one frame use
  `tests/frame_phases.gd`.
- Measure a peak where it happens before moving code: the prop planning's
  peak was taken for the water plants and for the scatter in turn, from
  timings on chunks that were not resident; it was the scatter's cold memo
  and then the ruins' search (`place_peak_parts` shows the parts).
- A shadows-only mesh is the walls' form; do not move them to a render
  layer the camera skips (a reading with that looked like no terrain shadow
  at all).
- The terrain shaders discard fragments (the housing cutaway, the cliff's
  fringe), in the shadow passes too: a shadow-only stand-in with a plain
  material does not cast what they cast.
- A reading of a minute says nothing about play: the fanless machine's
  thermal pressure level (`notifyutil -g
  com.apple.system.thermalpressurelevel`) reaches 2 within one to two
  minutes of a walk and the cores then run up to three times slower. Read
  three minutes at least, start each run at level 0 after a rest, alternate
  what is compared, and keep the level beside every window
  (`tools/perf/play/run_play.sh` does all of it). Level 0 is not a cold
  machine.
- The phases' medians do not add up to the frame; their means do
  (`tools/perf/play/account.py`). The render phase is the main thread's
  time with the buffer swap, not the GPU's.
- A reading in a 1280x800 window is not the full screen: the engine draws a
  1x monitor at the largest scale of all screens (3456x2160 on a 1080p
  monitor beside the built-in display). Name the picture's size with every
  reading (`measure_play.gd` reads it back from the viewport's image).
- A measuring tool must not hide nodes to spare the drawing: creature and
  contact scripts ask `is_visible_in_tree()`. Take the camera's cull mask
  and the sun's shadow instead (`measure_play.gd --no-3d`).
- Codex is asked for a second reading through its CLI from the main
  session, read-only (`codex exec --sandbox read-only -C <worktree> -o
  <out> - < <prompt>`): it found the cover signature's missing inputs and
  the shadow step lost by a chunk in generation.
- A series of readings starts the game from this worktree for every run:
  do not edit a script, a shader or `run_play.sh` while one runs (a later
  run would read the changed file). New, unreferenced files and the
  documents are safe.
- `ioreg`'s GPU "Device Utilization %" is the busy share at whatever
  frequency the GPU runs (82 to 91 % at 1.5 W and at 6 W alike): read the
  GPU from the power log (`tools/perf/play/power.py`), which needs the
  user's `sudo powermetrics`.
- Under a frame cap the yardstick reads the frequency the system chose for
  a lightly used cluster (0.20 ms at 3.0 to 3.5 GHz with no thermal
  pressure), not heat alone: keep the cluster's frequency beside it.
- The engine's script profiler (`measure_play.gd --profile`, the engine
  started with `-d`) reads nonsense for a function that ran on a worker
  when a window closed, and a profiled run is slower: take shares from its
  first clean window, never frame times.
- `Engine.time_scale = 0` (the picture tools' stopped clocks) makes a frame
  of the game take seconds and floods the log with non-finite transforms:
  a picture takes about two minutes, and the window looks hung. The cause
  is not looked at.
- A shader program belongs to the conditions it is drawn under: a file
  "drawn once" on a quad in another viewport is not compiled for the
  world's window (a scaled 3D picture tonemaps in the engine's post step:
  other programs; so do other light set-ups and the depth variants). And a
  switch's cost read after the things were drawn once says nothing about
  their first use: read a first use in a fresh start.
- The engine's source at `~/godot-build/godot` is its own repository: this
  session's guard refuses version control there. Change it by a script and
  let `tools/perf/build_patched_godot.py --check` say what is applied; a
  throwaway diagnostic is taken out again the same way, and the binary in
  `bin/` is rebuilt (seconds).
- The window a measuring tool opens goes to the test settings' monitor; the
  screens' numbers follow which one is the primary screen that day
  (`measure_play.gd` prints them): pass `--screen`.
- A sampler line of `run_play.sh` can cut into a printed record: count a
  record by its head alone, and set the count beside `grep -c` (a reader
  that asked for the whole line missed one compile of 41).
- A hash of a shader version's code sections does not tell two shaders
  apart; its defines belong to its identity. A cleared version does not say
  why it was cleared (freed, or its code set again).
- Two starts of the game do not give the same picture (141,183 of
  1,024,000 pixels differ between two pictures of the spawn by one
  engine): compare pictures within one process, or compare what was
  compiled.
- Runs one after another heat the fanless machine although each begins at
  pressure level 0: the sixth and seventh run of an afternoon reached
  levels 1 and 2 in their last minute. Give a reading of frame times a
  long rest, and read the level of every window, not of the start alone.
- Another session's work shows in a reading (three git processes in one
  second of e5, a frame of 44.8 ms): keep `hid_log.sh` beside every run
  and look at its second before a slow frame is taken for the game's.
- The engine's default materials: a new StandardMaterial3D repeats its
  texture (`texture_repeat` is on), a sprite's inner material does not;
  `GeneratedLooks.describe` prints what differs from a new material.
- The isolation guard reads a command's text: a script that only prints
  the word for the version control tool in a string is refused when it is
  given inline. Put such text in a file with the Write or Edit tool.
- Codex's usage limit can end a read without an answer (twice on
  2026-10-13); its last lines name the time it is back. Keep the prompt
  file and run it again then; mark the read as owed in the commit.
- A headless run has no loader threads: a request runs at once and every
  library builds on the main thread. A headless test proves the paths and
  the guard's lists, never that a spawn waited or that a frame was short.
- A spawn that is made to wait for a load changes what a creature does
  when the world goes on meanwhile (a cave's find mined, a blow landed):
  load ahead behind a covered moment and keep the spawn where it is.
- A compaction or a new session starts the SessionStart hook, whose graph
  build keeps one to two cores busy for minutes: it took reading e9 from
  thermal level 0 to 2 (2026-10-13). The hook now ends while
  `tests/measure_play.gd` runs, once that script is in the checkout the
  session started in; read `hid.log` beside every run all the same.
- The uninstalled editor target with the prints is for counting only: it
  needs about half as much CPU again as the release template for the same
  walk (1.38 against 0.90 cores) and does not hold thermal level 0.
- The tool's render phase is not the engine's draw alone: what is connected
  to `frame_pre_draw` after the tool's stamp runs inside it (the cutaway's
  `settle`, which gives every ground material its other shader). The frame
  probe's `pre_draw` shows that part.
- A developer option that finds nothing falls back without a word:
  `--spawn-biome` with no open ground of the biome in reach starts at the
  normal spawn (seed 1 and ash). Check the first creatures' times and the
  cutaway switches against the noon walk's before a run counts as another
  biome's; `--start=<x>,<z>` names the place.
- A full screen is not moved to another screen after the start (macOS):
  `measure_play.gd` starts the app with the reading's window through its
  own settings file; read the tool's "PLAY window" line all the same.
- A disk the system indexes or reads through its file system service
  (`UVFSService`, `fskitd`: an exFAT disk) loads the machine like a build
  and took z4 from thermal level 0 to 2. `hid_read.py` sums what ran
  beside a run by process and minute; `mem_log.sh` keeps the memory
  pressure beside it.
- The engine source holds three throwaway diagnostics since the night of
  2026-10-13 (the compile print, the version probe, the frame probe), and
  the source's `bin/godot.macos.template_release.arm64` is the probe
  variant: `~/godot-build/godot.release_paths` is the copy with the four
  patches alone, `~/godot-build/godot.release_probe` the one for
  `probe_run.sh`. Take all three out before a build is installed.
- A search through the generator's climate cell by cell is too slow for
  kilometres: read the cheap noise layer first, the climate only where
  that passes.
- A headless run with the editor build is no picture of play's spikes: its
  main thread stalls off the CPU for 7 to 170 ms inside ordinary GDScript
  (ObjectDB's spin lock in a debug build), the release template does not
  (h9 against h12, 2026-10-14). Read the main thread's CPU beside the wall
  (`tick_probe.py`), and take a spike's cause from a release run.
- GDScript's profiler names its functions only with the debugger active
  (`-d`); its frame data holds the workers' functions too, and it files
  native calls under the wrong script.
- The uninstalled builds' process name is lower case
  (`godot.macos.editor.arm64`): `pgrep -fl Godot` misses them; use
  `ps -Ao comm= | grep -i godot` as `run_play.sh` does.
- `run_play.sh` refuses a locked session; macOS `sample` slows the sampled
  main thread itself; `test_player_motion` runs with `--fixed-fps 60`.
- A kinematic body (every CharacterBody3D) placed after it entered the tree
  is swept by its next physics step from where it entered (GodotPhysics3D):
  section 8, rule 10. With Jolt the mode toggle is no at-once placement.
- Codex's weekly usage limit cut read k after 148,712 tokens (2026-10-14,
  22:57): split a read so the merge's gate comes first (k1), and call
  `-m gpt-6.1-sol` (the user, 2026-10-15).
- The isolation guard refuses a command that names git twice; a branch
  name with "git" in it counts (`feature/git-setup`): use its hash.
  `git merge-tree --write-tree --name-only <ours> <theirs>` previews a merge
  without touching a file.
- After ten messages to other sessions since the user's last input, the
  app pauses further ones until the user writes again.
- A SceneTree test that awaits `physics_frame` resumes inside that signal:
  await `process_frame` before freeing nodes.
- Godot runs from different worktrees share one `user://` (the project's
  name): a test that creates and deletes worlds (`test_cave_travel`) failed
  once beside another worktree's run and passed alone.
- A session started before the coordination mod was installed has neither
  its hooks nor its tools; a measuring window is the lock `measuring`, not a
  message. `/coord-allow` takes its argument literally (a trailing full stop
  is part of the glob).
- A node that leaves the tree is not at its end: a cave parks the
  overworld's director with its loader. What a node must settle before it
  goes (threads, threaded loads) is settled at `NOTIFICATION_PREDELETE`, not
  in `_exit_tree`.

## 8. What new work must keep (the hand-over to other sessions, 2026-10-13)

What the performance work built holds only while new content comes in
through it. Each rule names its mechanism and what tells when it is passed
by. Measured, not assumed: a look's first draw in play cost frames of up to
1,021 ms; an Ancient's or an Elemental's library built at its first spawn
read its strips on the main thread for 133 to 1,078 ms (headless).

1. **A look's first draw compiles its shader, so every look is drawn
   before a world's reveal.** `RenderWarmup` draws every *spatial* shader
   file below `res://scripts/world` and `res://art/shaders`
   (`SHADER_FOLDERS`; a shader the world draws through a MultiMesh also
   belongs in `INSTANCED`), under the sun alone and with an unshadowed
   OmniLight3D beside it: the two light set-ups the world has. A shader
   file elsewhere, or a new kind of light (a spot, a lamp with shadows),
   is a program nothing draws ahead.
2. **A material the engine writes the shader for is a look too.** Every
   new combination of a StandardMaterial3D's modes, features and flags,
   and every new combination of a Sprite3D's, AnimatedSprite3D's or
   Label3D's flags, needs an entry in `GeneratedLooks.LOOKS`
   (`game/scripts/loading/generated_looks.gd`); textures, colours and
   numbers make no new look; a material drawn by particles or a MultiMesh
   is its own (`"instanced":true`). `GeneratedLooks.unknown_in(root)` names
   what is missing; `tests/look_watch.gd` reads every node a test brings
   into the tree (see `test_elemental.gd`): a new creature's or prop's test
   uses it.
3. **Canvas shaders (the UI's) are drawn ahead too** (since `e13b10dba`):
   `RenderWarmup` draws every canvas_item shader file below
   `CANVAS_FOLDERS` (`res://art/shaders`, `res://art/vendor`) and the
   engine's own canvas program behind the space backdrop, as a rect, a
   nine-patch, a polygon and a primitive; `test_load_job` refuses a shader
   file anywhere else. A screen that draws 2D particles, a mesh or a
   MultiMesh, uses clip_children, a CanvasGroup, a BackBufferCopy or a 2D
   light adds that to `RenderWarmup.CanvasSubject` first: `test_load_job`
   refuses each in the game's scripts and scenes
   (`RenderWarmup.CANVAS_UNDRAWN`, since `cb61fc252`). A
   shader written in code at run time is a program nothing draws ahead. The
   full screen leaves the graphics chip little room (busy at a median 86
   and 88 %, at most 91 %, at 60 FPS in the two long readings of
   2026-10-13): a new full-screen layer is read on the renderer before it
   counts as done.
4. **Every creature's library comes through `CreatureFrameLoader`**
   before its first spawn: a mob's, what it flings or leaves, an Ancient's,
   an Elemental's (`request(roots, then, owner, role)`; for figures
   `AncientLook.announce`, `AncientActor.when_loaded`,
   `ElementalActor.when_loaded`; a cave's kinds and their `flings` in
   `FragmentSpawner.KINDS`, loaded at the mounting). A class that builds
   SpriteFrames itself calls `CreatureFrameLoader.built_on_use(root)` there
   and is named in `BUILDERS` of `test_creature_frame_loader.gd`, whose
   source scan refuses any other. A spawn is never made to wait in play
   (it changes what a creature does): the load comes first, behind a
   covered moment. A library lives by its owners (`CreatureLibraries`,
   since `cdcf4855c`, the user's decision of 2026-10-15): the request names
   an owner object and a role; the owner keeps it until it drops the role
   (`disown_role`) or is freed, and a key without owners for 20 s is
   released (the class caches' release callables, the loaders' `forget`, a
   new generation). Whoever keeps a library past its request owns it (a
   chunk's planned kinds: the director under `chunk:<key>`, and the kinds
   of the chunks one ring beyond the resident area under `ahead_ring`
   (`KindsAhead`, since 2026-10-16), both from one plan,
   `MobDirector.chunk_plan`: a kind a chunk spawns is named there, or its
   residency asks for it unplanned (`KindsAhead.unplanned`, refused by
   `test_kinds_ahead` and `test_load_job`); a cave's: the
   passage; a stage's figure: the stage; the companion: itself; a figure:
   its base and the ground sets round it); a class that caches a library
   registers `CreatureLibraries.on_release` where it adopts or builds it. A
   library with a missing frame or a broken `library.json` is FAILED: built
   nowhere, listed in `CreatureFrameLoader.failed_roots` until its release,
   its spawns skipped, checked before any code reads it (a swarm, a
   companion). An Ancient's further ground sets are parts of their own
   (`<root>#set:<ground>`), owned within 16 m of the figure (`AncientGround`)
   and changed inside `AncientLook.present`.
5. **No file is read on the main thread in play.** Prop textures (the
   registry's texture fields) and sound files (events of the catalogue
   under `res://assets/runtime/audio/`) are loaded by `SharedPreload`;
   what else loads at first use gets a threaded load ahead.
6. **The ground's shadows and the cutaway.** The ground casts its shadows
   with twin shaders that have no discard. Whoever opens the ground asks
   `TerrainCastShaders.cut_in_shadows(on)`; a new ground or cover shader
   that discards for the cutaway gets its twin through
   `TerrainCastShaders.give`. A cut that comes on restarts a load's reveal.
7. **A chunk's work goes through the world's jobs** (`WorldJobs`, 3 ms a
   frame), never whole in the frame the chunk arrives.
8. **The 3D picture's size and the frame cap are settings**
   (`graphics/render_resolution`, the cap's Automatic); the warm-up draws
   as the window does, so code that sets the 3D scale itself leaves it
   behind.
9. **Engine and readings.** `.tools/Godot.app` in the main checkout is
   Godot 4.6 from source with four patches. `tools/perf/play/run_play.sh`
   refuses while another Godot runs, and no Godot is started (not headless
   either) while a session holds the lock `measuring` of the coordination
   mod (`duskroot-coord`, since 2026-10-15; a reading takes it first). The
   proof that a change compiles and loads nothing in play is a run with
   the compile print (section 7's traps), not a headless test.
10. **Every body that walks enters the world at its place** (the user,
   2026-10-14: "bruchsicher" for every mob, NPC, Ancient and Elemental, and
   the player). A spawn goes through `ActorContact.enter(parent, body, at)`
   (placed, then added); a creature's teleport is followed by
   `contact.reset()`; `ActorContact` holds the physics body where its node
   stands when the contact is made, at the first settle and at every reset
   (`hold_body`), and `PlacementWatch` (under the app, since `7e4de2e53`)
   holds every creature and the player once a physics tick after all
   nodes. A creature placed or moved without enter or reset, or moved after
   the watcher's tick (a deferred call, a timer, a tween), lands in
   `ActorContact.placed_late`: it must stay empty (`test_load_job`,
   `test_elemental`; `measure_play.gd` prints it). A new kind of walking
   body (an NPC) gets an `ActorContact` like every creature (it follows the
   watcher through it); a body without one is followed with
   `PlacementWatch.follow`.
11. **The mesher's inputs travel in the ring or the windows** (the chunk
   cache, item 3a, since 2026-10-18). `ChunkCache` gives a chunk the
   contour mesher's earlier result when the generator's identity, the
   coordinate, the ring of generator cells and the edit and water windows
   (`ChunkRuntimeCoordinator.windows`, hollows included) are the same as
   then. Whatever else a new change lets `TerrainContourMesher.mesh` or the
   pieces depend on (a setting, a static switch, a new argument) is
   something the cache cannot see: it goes into the windows, the
   generator's cells or `identity()`, or the cache serves the mesh from
   before it. A new kind of world gets its own identity (`identity()`
   names the stage climate and the cave).
12. **A built chunk keeps its mesher's pieces alone** (item 3b, since
   2026-10-20). Once `TerrainPresenter.attach_sides` has run, a body's
   meta `mesh_data` holds `pieces`, `ring`, `shadow` and `shadow_slack`,
   no merged `surfaces`, `floor`, `steps`, `walls` or `rails`. New code
   that needs the merged geometry of a built chunk takes
   `TerrainMeshData.merged_of(data)` on the main thread (it counts in
   `remerged`, which `test_resident_chunk_memory` refuses on the build and
   swap paths), or binds `data.pieces` on the main thread and merges them
   on its worker (as `TerrainShadowField` does); a worker never gets the
   body's `mesh_data` dictionary itself, which the main thread changes.
   A new build stage after `attach_sides` comes before its
   `TerrainMeshData.keep_pieces`.
13. **A cave's plan is made on a worker** (since 2026-10-20, the user's
   decision: on the main thread it held the rift key's frame for 52.1 ms in
   the release build, 42.1 ms of it scripts). `WorldSpaces.enter` starts a
   `CavePlan.Job` and the pull and the closing Riss-Sog cover it; whatever a
   cave plans at its entry (its layout and waters, finds, chamber, spawns,
   and anything new beside them) goes into `CavePlan.make`, which runs on
   the worker pool: it reads the seed, the rift and its own containers only
   (no static var, node, loader, file or setting) and is read-only once
   handed over; what needs the main thread (the creature loader) follows
   in `WorldSpaces._take_plan`. `test_cave_plan` compares a worker's plan
   with the main thread's: a new part of the plan goes into its summary.
14. **The lake gates are looked for beside natural lake water only**
   (since 2026-10-20: Graben's lasso chamber hands 1,024 hollowed columns
   to the water model, whose gate search read every place of every seed's
   3x3 neighbourhood: 217 ms of a 247 to 290 ms click). `TerrainWaterGates.near`
   reads each column round the seeds once, and `level_at` answers at once
   where `beside_lake` finds no natural lake water (`natural.column(c).y`)
   on a DIRS4 neighbour, the one place `TerrainWater.lake_level` takes a
   level from. A lake level from anywhere else (a cave's or a built lake in
   `lake_level`) is a source `beside_lake` cannot see: it goes into
   `beside_lake` too, or its gates are never found. `test_underground_water`
   compares the gates with the full search (`_full_near`) and counts the
   reads a far chamber and doubled seeds cost.

## 9. What the clean-up taught (the résumé of 2026-10-15)

The user asked for it at the hand-over of 2026-10-15: what this work showed
for every later performance and optimisation step. The rules that bind new
work are section 8; the traps are section 7.

**What counted** (each MEASURED, details in the log):

| Cause | What was built | Effect |
|---|---|---|
| A look's first draw compiled its shader in play | `RenderWarmup` draws every look ahead behind a covered moment: spatial shaders, generated materials (`GeneratedLooks`), canvas shaders | Frames of up to 1,021 ms gone; no compile in play (count runs c13, c14) |
| Creature libraries read and built on the main thread at a first spawn | `CreatureFrameLoader`: loads on threads, builds on workers, `library.json` on a thread | Spawn frames of 133 to 1,078 ms gone; `library.json` 7.9 ms to 0.012 ms |
| The ground's shadow passes ran the cutaway's discard | Twin shaders without it (`TerrainCastShaders`) | The shadow step 11.8 to 5.7 ms |
| The 3D picture at the screen's full size, no cap | `graphics/render_resolution`, the cap's Automatic | Full screen 40.7 to 59.6 FPS over 15 minutes; the release build a mean 60.0 FPS |
| New creatures swept from the world's origin (motion tests of 4 to 8 ms) | Placed before they enter (`ActorContact.enter`), `PlacementWatch` | No physics step of 8 ms in the walk |
| Texture memory | Ground sets round the figure, release by owner counting (`CreatureLibraries`) | Gaiathyr's stage 5,465 to 2,858 MB |

**What to keep doing:**

1. Measure in the build that shows the truth. Spikes are read on the
   release template: the editor build stalls off the CPU for 7 to 170 ms in
   ordinary GDScript (headless). A frame reading needs the display awake,
   the session unlocked, the thermal level beside it and the picture's size
   named. A headless test proves logic, not frames.
2. "Nothing compiles or loads in play" is proven by a count run with the
   compile print on the renderer, never by a headless test.
3. Whatever is drawn for the first time compiles. Every new shader, look and
   kind of light goes into the warm-up's lists; the tests refuse what is
   missing.
4. Nothing is read or built on the main thread in play: loads ahead on
   threads, builds on workers, adoption on the main thread.
5. A budget splits only what comes in pieces: the 3 ms of `WorldJobs` do
   not split one job (the terrain edit's swap is one job a chunk).
6. The graphics chip is busy at a median 86 to 88 % at 60 FPS in full screen:
   a new full-screen layer is read on the renderer before it counts as done.
7. Light is a budget. No shadowed omni or spot light: each draws every object
   it touches once more (READ, GLES3). The engine draws at most 32 lights a
   frame and 8 an object (defaults, not raised in `project.godot`).
8. Memory is the next lever: the creature libraries hold about 4.1 GB of
   textures (READ from the PNG headers; the overworld's mobs about 2 GB).
   Sheets (package 6s) and the owner-counted release work on it.
9. A fix goes into the shared mechanism with a guard (prevent, self-heal,
   note, test): what is found on one creature holds for all.
10. Codex as a second reader found real defects in every read of threads,
    lifetimes and engine patches (read m: six); each finding is checked in
    the code (read m: one disproven).
11. Parallel sessions: one lock `measuring`, one shared `user://`, and a
    node that leaves the tree is not at its end (a parked director comes
    back: settle at deletion).
12. Order by dependency: a package starts when what it builds on is in
    `main` (section 6, "Order and start conditions"), so no session waits on
    or merges against work in progress.

## 10. The world's actors (2026-10-26, branch `claude/fish-f2`)

User order of 2026-10-26: the frame rate dropped visibly near fish and
stuttered hard at a river full of fish, plants and water (seed 1, x 157.5,
z 241.2, found with `play_fish_water.gd --probe=<file>`, a line a second of
where the player stands and what the frame cost); then the world's actors
after the Minecraft pattern. Every number below is MEASURED with the tools
named; the machine's load swung between 2 and 27 that day (other sessions'
git, Python and Blender runs), so only runs read back to back under the
`measuring` lock are compared, alternating where it matters.

**Tools.** `game/tests/bench_fish.gd` (the fish by the nearest river: their
minds, bodies and looks timed by hand, the rate with and without them);
`game/tests/bench_actors.gd` (every creature counted by kind and by its
distance, every script tick timed by kind and class, the rate read uncapped
with the creatures, the cover, the props and the wake each switched off;
`--at=x,z`, `--wake-parts`, `--quick`, and `--no-sim-tiers` / `--no-fish-cap` for the A/B).

| Cause | What was built | Effect (measured) |
|---|---|---|
| A fish read its water column four times a tick (surface, lava, bed ray) | the surface kept per 0.5 m terrain column for `FishSwim.COLUMN_TICKS`, the bed always by an exact ray (an edge under water can lie inside a column), no look-ahead holding its place, the actors gathered once a frame, the alarm asks only predators, the look sets parameters only on change (8b5d7f619) | bench_fish, 120 fish, back to back: bodies 9.7 -> 3.9 ms a tick, minds 1.1 -> 0.4, looks 0.4 -> 0.3; 30.5 -> 38.6 fps with the fish |
| `LiquidRipples.publish` wrote the waves' texture on every physics tick (two a frame when slow) while the GPU still drew with it: the game waited | three textures written in turn, at most once a frame, only when the sources changed; the texture holding the global is not bound again (6ebf9e1fb) | bench_actors at the river, uncapped: writing alone about 20 ms a frame (`--wake-parts`: 33.7 ms with it, 13.7 ms without); 32.4 ms frames before, 18.5 ms after |
| Every creature ticked at full rate on every loaded chunk | the simulation tiers (below) | bench_actors at the river, two A/B pairs alternating: 24.1 / 24.3 ms frames (41.6 / 41.1 fps) without the tiers, 20.4 / 20.4 ms (49.0 / 49.1 fps) with them; per physics tick fish 6.4-6.5 -> 4.7-4.8 ms, Slimes 2.95 -> 2.1, foxes 0.53 -> 0.19, Mooslinge 0.40 -> 0.36 |

At the river the creatures are 100 fish, 18 Slimes, 3 foxes and 2 Mooslinge
on 27 to 28 loaded chunks: 14 within 16 m of the player, 30 within 24 m, 53
within 32 m, 119 within 48 m; with the tiers 32 near, 87 middle, 4 frozen.
Ground cover and props hidden changed nothing there (bench_actors).

**The simulation tiers (`SimTiers`, `game/scripts/entities/creature/`;
user decisions 2026-10-26).** One node per world (`App`, beside
`LiquidWake`) places every creature before any of them ticks
(`process_physics_priority` -1000): NEAR within 24 m of the nearest player
at full rate; MIDDLE to 48 m the whole tick every third physics tick, each
creature in a slot of its own handed out in turn (as many in every tick),
with three ticks' delta, its picture (`Creature.picture()`, the kind's
`visual`, and its contact shadow) eased each frame between where its last
tick began and ended, its poses stepped on the beat as before; FROZEN
beyond: loaded and shown, not simulated. At full rate whatever the
distance: who fights a player (`MobBars.engaged()`: its kind's `fights`, or
a blow within `MobBars.HIT_SECONDS`), a boss (`CreatureSpec.ROLE_BOSS`), a
player's companion (`EnduringVitals.COMPANION`), whatever is on screen (the
picture grown by a tenth of its height), and what a kind wants now
(`Creature.sim_full()`: a fish's leap or snap). The members of a group
(`Creature.sim_group()`: a fish school, a moth swarm) take the most active
member's tier and one slot; a swarm's clock steps only in a tick the tier
gives (Codex). Hysteresis 1 m at each radius; a picture's offset fades out
(0.05 s) when a creature comes back to full rate. Pattern: a central
scheduler plus a two-line gate at the top of every kind's tick
(`delta = SimTiers.step(self,delta)`); velocity-based movement goes through
`Creature.slide()` (move_and_slide over the tick's span: it reads the
physics delta itself). Rejected: the scheduler taking the ticks over (it
would fight the kinds' own `set_physics_process` and change the order), a
component node per creature (135 more ticking nodes), the engine's
`VisibleOnScreenEnabler3D` (on or off only, no middle, no groups, no
exemptions).

**What new work must keep.** (1) Every creature enters through
`ActorContact.enter` (it joins the tiers there) and its tick starts with
`SimTiers.step`; a creature's part with a tick of its own asks with its
creature (`SlimeBrain`). (2) Velocity-based movement of a creature goes
through `Creature.slide()`, never `move_and_slide()`; displacement-based
movement (`move_and_collide`, direct positions) takes the tick's delta and
needs nothing. (3) Per-tick logic that runs before the gate (a subclass's
code before `super._physics_process`) runs every frame on the real delta:
cooldowns may, a shared clock or anything that moves the world may not (the
swarm). (4) A group that must stay in step names itself in `sim_group()`.
(5) Near the player nothing changes: the gate returns the physics delta and
`slide()` is `move_and_slide()`; the creature trace (`trace_creatures.gd`)
recorded on the commit before and after is identical (337,626 lines).

**Fail-safe.** A creature not placed in this physics frame, one in a world
without the node, and every creature in a headless run (tests; the server
until A5 gives every player its simulation distance, `coop-and-servers.md`
§10.4) runs at full rate; switched off (`SimTiers.enabled`,
`--no-sim-tiers`) or gone, every creature is released at full rate with its
picture on its body. `test_sim_tiers.gd` (suite row `sim-tier-tests`) checks
slots, the middle's way and time, freezing and waking, the picture with no
jump, the exemptions, groups and a real swarm, and the fail-safe.

**The ground cover's jobs (2026-10-27, user pick of 2026-10-26).**
`measure_play`'s world step named "cover" its slowest job in about a tenth
of the frames, up to 5.4 to 6.8 ms against the step's 3 ms budget: the
budget is checked before a job, so a long one runs past it.
`game/tests/bench_cover.gd` (windowed; every resident quadrant rebuilt
step by step, each read, the plan, the growth, the nodes and the swap
timed) read a quadrant's main-thread part at 1.8 ms at a lake (-130, 177)
and up to 4.8 ms at the start's snow, ash and sand: the height grid's 484
rays 1.2 ms, a layered set's columns up to 1.5 ms, a layer's mesh arrays
up to 1.7 ms of the finish; the nodes' swap into the tree under 0.02 ms.
Built: `GroundCoverQueue` runs a quadrant as short jobs, each named for
the step's diagnostics ("cover rows", "cover inputs", "cover layer",
"cover plan", "cover finish"): the grid a band of 8 rows a job, the other
inputs with the signature, each layered set's columns a band of 11 rows a
job, the plan, the nodes; the layer's mesh arrays are made on the worker
(`GroundCoverLayer.mesh_arrays` in `GroundCoverBuild.grow`), and the grid's
rays share one query (`GeneratedWorld.terrain_query`, 31 % cheaper in the bench,
the heights byte for byte equal). Every job at most 0.76 ms in the bench
at the start; the cover tuft for tuft unchanged (`test_cover_fingerprint.gd`,
which also checks the jobs' order and the banded grid). The rays stay on
the main thread: the physics server is not thread-safe without its own
thread, a physics setting. `measure_play`, 60 s from the start, two pairs
alternating, old / new: the slowest cover job 5.5 / 6.7 -> 1.6 / 1.9 ms;
frames whose slowest job was a cover job over 2 ms 547 / 550 -> 0 / 0;
the step's overrun past its budget median 0.92 / 1.01 -> 0.41 / 0.45 ms;
frames with a step over 4 ms 265 / 320 -> 110 / 125, over 5 ms 61 / 61 ->
16 / 16; the frame rate unchanged within the runs' spread (105 to 112 fps
on both sides). A quadrant with structures or paving in reach grew on the
main thread (its lookups read the live structure layer): the plan now
carries a snapshot of the structure columns' ground spans
(`StructureLayer.ground_spans`, which `covers_ground` reads too), so every
quadrant grows on a worker. `bench_cover.gd --structures` (a core, a floor,
a fence and a rug by the start; four quadrants in their reach), two pairs
alternating: their growth on the main thread 17.7 / 20.4 ms a quadrant
(max 18.9 / 22.0) -> on the worker; their plan job 0.46 / 0.56 -> 0.52 /
0.67 ms with the snapshot. `test_cover_fingerprint.gd` checks the snapshot
against the live layer and that no tuft roots on the floor.

**The fish cap (2026-10-27).** The user saw 3 fps near fish in a world of
many lakes (seed 7545589205182893680): `bench_actors` at (-56, 72) read 486
fish on 36 chunks, fish physics 12.2 ms per tick, 145 fps with the
creatures hidden; a frame that runs long makes Godot run up to 8 physics
ticks to catch up, each as dear: the spiral. User decision: at most 120
fish round the player, the nearest groups first (Minecraft's mob cap;
`FishSpawner.MAX_FISH`, `creatures.md` §8.1c). `bench_actors --quick` at
the same spot, the cap on and off (`--no-fish-cap`) alternating back to
back under the `measuring` lock, load 3 to 6: off 381 fish (129 / 130
near), 36.8 / 38.0 and 36.8 / 37.1 fps (first / second reading), fish
physics 9.6 ms per tick, SimTiers 0.94 ms; on 119 / 120 fish (88 / 103
near), 42.1 / 41.7 and 46.5 / 47.8 fps, fish physics 7.2 / 7.3 ms per tick,
SimTiers 0.46 / 0.49 ms, the cap's own turn 0.012 ms. The worst frame (35
to 47 ms) is the same either way. The near fish stay (the nearest groups
are kept), so the cost a near fish has per tick (about 0.06 ms) remains:
the global 30 Hz physics with interpolation (user 2026-10-27, its own
package) halves the ticks it is paid in.

**30 Hz physics with interpolation (2026-10-27, user decision as its own
package).** `project.godot` `physics/common/physics_ticks_per_second=30`,
`physics_interpolation=true`; `PhysicsRate` holds the policy. Pattern:
Godot's own interpolation for the actors only (the player, every creature
through `ActorContact.enter`, `MobProjectile`, `LightningBeast`); the app's
branch is off, so the world, the camera, the HUD and the effects are placed
each frame as before. Rejected: an own interpolation layer (SimTiers'
picture easing for every body: a copy of the engine's, every new node would
need it) and 30 Hz without interpolation (stairs on a 60 to 120 Hz display).
Probed headless first: a node off under an interpolated body follows its
drawn place; a node on that is written each frame with tick values is drawn
like its source, one written with values that change every frame judders
(the camera: off, it follows `get_global_transform_interpolated()`). Built:
`reset_physics_interpolation()` at every teleport (`App.reset_position`,
the safety snap, `WorldSpaces`, the respawn, the ladder and the rift
passage that place the body each frame, scripted moves,
`ActorContact.reset`, a projectile's launch, the beast's cast); a walker's
pose step drawn at once (`ActorContact.stepped`, user pick: the step stays
hard); SimTiers' middle tier drawn off (its own easing; user pick: still
every third tick, now 10 Hz); followers read the drawn place (`MobBars`,
`GroundCoverField`; `OverheadBubbles` and `CharacterLight` are drawn as
placed); the waves' clock bound each frame, the wake's steps per tick's way
(`LiquidWake.STEPS_PER_TICK`); tick-sized values kept per second
(`FishSwim.COLUMN_S`, `PropTouches.MIN_SPEED`, `PlayerUnstuck.STILL_SPEED`).
The player's body steps twice in a tick (`PhysicsRate.player_steps`, user
pick 2026-10-27): at 30 Hz the doubled step sank it 3.2 cm over narrow
holes and left a swim's push 7 cm short of a 0.75 m bank; at 60 steps a
second its movement is the released one (`test_player_motion` with
`-- --physics-60`: 59/0). `--physics-60` runs the game at 60 Hz without
interpolation for an A/B. Tests run with `--fixed-fps 30`; their tick
counts keep their seconds.

Readings back to back under the `measuring` lock, 60 Hz (`--physics-60`)
and 30 Hz alternating. `measure_play` on seed 1, 60 s walk, two pairs:
physics scripts p99 16.1 / 16.1 -> 12.3 / 12.7 ms, max 42.3 / 33.2 -> 19.5
/ 22.4 ms; frames over 33 ms 0.56 / 0.50 % -> 0.12 / 0.42 %; 1 % low 25.4 /
28.0 -> 33.3 / 29.1 fps; mean 103.3 / 106.4 -> 109.7 / 98.1 fps (within the
runs' spread); process scripts median 1.59 / 1.66 -> 1.75 / 1.96 ms.
`bench_actors --quick` at the lake world (-56, 72) with the cap, four pairs:
the machine ran in two speeds (fish 3.0 to 3.3 or 7.1 to 7.3 ms a tick at
60 Hz for the same 116 to 120 fish), so the frame rates overlap (60 Hz 45
to 73 fps, 30 Hz 59 to 145); the fish's physics a second fell from 179 to
435 ms (mean 308) to 111 to 181 ms (mean 150). A fish's tick costs more at
30 Hz (its mind thinks every 0.1 s and its columns are read every 0.1 s
whatever the rate), its body's work halves. Uncapped (393 / 440 fish) one
pair read 49.9 vs 38.0 fps and another 139.6 vs 136.7 fps: no reading. Open:
the user's play test; `trace_creatures.gd`'s recordings (outside the repo)
recorded anew at 30 Hz; a record of `test_player_motion` at 30 Hz is not
needed while the player steps at 60 Hz.

**The fish's cost split (2026-10-27 to 29, user order after the 30 Hz
readings: "die Ergebnisse sind Mist").** `bench_fish.gd` (reworked: `--at`,
the fish run by hand right after SimTiers has placed them, as in play: a
first version ran them before the placing and was refused by Codex; each
part of a step timed with one lap's own cost taken off,
`FishSwim.profiling`; the reads counted and timed alone; the near fish
counted by the picture; a yardstick). The readings run headless with
`--fixed-fps` in the background (no window: a window behind others or a
sleeping display is slowed by macOS, one night's readings crawled at 0.3
fps and were dropped). This machine changes its speed up to twice between
runs (the same untouched part, `move_and_slide`, read 2.0 to 3.8 µs a fish
tick), so the parts are compared as shares of the body, which held steady
from run to run. Lake world (-56, 72), capped (115 to 120 fish, 84 to 104
near, 15 to 31 middle).

| share of the body's step | 30 Hz (3 runs) | 30 Hz with the levers (3 runs) | 60 Hz (1 run) |
|---|---|---|---|
| here (the column under it) | 17 % | 16 to 17 % | 12 % |
| evade (the bodies round it) | 15 to 16 % | 11 % | 18 % |
| loops (the beat, the way) | 12 % | 13 % | 10 % |
| ahead (the water ahead) | 21 % | 22 % | 21 % |
| keep_in (the bank's hold) | 11 to 12 % | 13 % | 14 % |
| aim (its height) | 7 to 8 % | 8 % | 9 % |
| move_and_slide | 5 to 6 % | 5 to 6 % | 6 % |
| after (the bed after the move) | 9 to 10 % | 10 to 11 % | 12 % |
| of all: the reads (bed rays, surface reads) | 29 to 33 % | 28 to 31 % | 27 % |
| of them the surface reads' lava check | 8 % | 6 to 8 % | 5 % |

Per fish tick, headless: the body 33 to 60 µs and the mind 4.6 to 6.9 µs
at 30 Hz, 26 and 2.3 µs at 60 Hz (the machine's speed swings these);
2.3 to 2.4 bed rays and 0.7 surface reads a fish tick at 30 Hz, 0.3 at
60 Hz (the column is read every 0.1 s whatever the rate); the evasion
scanned 5 bodies a fish tick (4 actors and the player) and found none
within reach in any run. Near fish outside the picture (windowed
readings): 4 to 12 of 94 to 107, all between 16 and 24 m.

What it says, measured: the fish's cost is its own GDScript and its
queries spread over many parts, none dominant; the reads are about a
third, `move_and_slide` about a twentieth; a narrower radius outside the
picture touches a tenth of the near fish at this lake. Two levers were
tried (user pick 2026-10-28; `--no-fish-levers` leaves the kept one out),
three pairs alternating against the parts they leave untouched (loops,
aim, move_and_slide): the bodies round a fish gathered with their places
and radii once a physics tick (a body is looked at closely only when its
place this tick lies within reach plus GATHER_SLACK_M; none within reach
answers at once, `CLEAR`): the evasion 0.62 -> 0.42 of them, kept; the
surfaces read shared by every fish of a world for the same 0.1 s: 0.70 ->
0.57 surface reads a fish tick, taken out again (Codex 2026-10-28: a fish
in a flooded tunnel under a lake would share the lake's column; its gain
was a few hundredths of the body). Both together: the body 4.00 -> 3.80
(5 % less). The bench checks itself (no frozen fish ticked, every tick
standing for one to three, the middle fish's ticks) and fails otherwise.

**The native swim prototype (2026-10-29, user decision 2026-10-28/29: a
GDExtension prototype, logic only, as a measurement; whether the fish
switch to it is the user's decision).** FishSwim's computing parts (the
evasion's reach and fronts, the way, the look ahead's point, the glide
with its hold-off, the bank's hold, the aim) are a C++ class
`FishSwimCore` (`native/fish_swim`, godot-cpp 10.0.0 pinned, built against
this repository's own engine by `tools/native/build_fish_native.py`: the
engine's API dumped from `.tools/Godot.app`, the library and its
`.gdextension` written to `game/native_bin`, not in git). The reads (bed
rays, surface reads), the beat, a leap, a snap, the bed after the move and
the signals stay GDScript (`game/native/fish_swim_native.gd`: a FishSwim
whose step hands its maths to the core; `FishNative.swim_for` gives it to
every new fish with `--fish-native`). Pattern: godot-cpp, one RefCounted
core per fish, called typed from GDScript. GDScript knows a native class
only when the extension is loaded at the engine's start (loaded later at
run time, the script does not compile in game mode: "Native class not
found"), and typed calls are what make it pay: a probe read 0.019 µs a
typed call, 0.10 µs an untyped one, 0.14 µs the same maths in GDScript.
So the build writes the `.gdextension` where the import lists it, on the
building machine only; a machine without the build has no such file and
every fish swims in GDScript, as without the switch. Rejected: a C++ module
in the engine (it binds the game further to our engine build; the user
asked for GDExtension), an extension listed for every machine (one
without the library would print load errors and could not compile the
native swim), untyped calls (five times the cost a call).
`test_fish_native.gd` (not in the suite: the library is built per machine;
it fails without it) swims pairs of fish, one in GDScript and one with the
core, at one spot with the same wishes through six scenes (the eight ways
and the modes in turn, the bank, a sprint, the ramp and wading water, the
bands, a hunt's height, rest, under the swimming player, head-on at a
body): 4,125 ticks, place, velocity, facing, clip and pose, blocked,
aground and surface the same (worst difference 0.000000 m). The fish
tests swim, mind, habitat, vitals and stage pass with and without
`--fish-native`.

The A/B runs in one process (`bench_fish.gd --fish-native-ab`: every fish
with the native swim, its switch alternating FishSwim's GDScript step and
the core's in pairs of a sample and a split, the order swapped every
pair), lake world (-56, 72), headless, 30 Hz, 112 to 120 fish (90 to 103
near). Editor build, three runs of three pairs; the release template
(`godot.release_paths`), two runs of three pairs, of which two pairs were
dropped because the parts both sides run alike moved by 1.7 and 2.0 times
inside the pair (the machine changed its speed; the yardstick read 0.12
-> 0.31 ms in one of them):

| µs a fish tick | editor: GDScript -> native (median of 9 pairs) | ratio (range) | release: ratio (4 pairs) |
|---|---|---|---|
| aim | 3.37 -> 0.38 | 0.11 (0.09 to 0.13) | 0.12 to 0.17 |
| evade | 4.83 -> 2.59 | 0.54 (0.49 to 0.56) | 0.51 to 0.56 |
| keep_in (with its read) | 5.66 -> 4.55 | 0.80 (0.75 to 0.93) | 0.72 to 0.84 |
| ahead (with its read) | 10.29 -> 9.75 | 0.95 (0.89 to 1.10) | 0.82 to 0.94 |
| here, loops, move_and_slide, after (the same code) | 21.8 -> 20.3 | 0.94 (0.89 to 1.03) | 0.89 to 0.98 |
| the body (sum of the parts) | 40.7 to 56.8 -> 34.3 to 44.5 | 0.83 (0.78 to 0.90) | 0.76 to 0.84 |
| the body against the same code's parts | 2.04 to 2.19 -> 1.82 to 1.90 | 0.87 | 0.84 to 0.88 |

Saved a fish tick: 4.0 to 12.5 µs, median 8.4 (editor), 7.0 to 14.3 µs
(release); the body unsplit 0.73 to 0.89 of GDScript's in seven editor
pairs (two blocks held a stall: a GDScript block of 161.9 µs with its mind
at 27.6 µs, a native one of 58.3 µs). Derived from these: at the 75 to 80
fish ticks a physics tick of this lake, the median saving is 0.63 to 0.67
ms a physics tick. The same code's parts read 3 to 11 % lower on the
native side in 8 of 9 editor pairs (cause not found; the comparison
against them is the conservative 0.87). The GDScript side runs FishSwim's
step through one call more (`super`, 0.04 to 0.11 µs, outside the parts).

What it says, measured: the core computes its maths at a tenth (the aim)
to a half (the evasion) of GDScript's cost, and the body is 13 to 17 %
cheaper. The rest of the body is the reads and the GDScript round them
(here, ahead, keep_in: 2.5 bed rays at 3 to 5.6 µs and 0.85 to 0.91
surface reads at 6 to 11.6 µs a fish tick, the lava check two thirds of a
surface read), the beat (loops), move_and_slide and the bed after the
move: a body that also read in C++ would need the water model's reads
there too (Method 2's questions).

**Open.** The absolute frame times of the last readings (24 ms without the
tiers) lie above an earlier reading the same day on the same code (10.0 ms
at 17:16, before the hour of heavy load from other sessions); no thermal
warning was recorded, the display's state was not read. The A/B pairs are
valid against each other; the one measuring date before the release reads
the absolute numbers. The tiers' radii and rate are constants of
`SimTiers` (A5 moves them into `server.toml` per server).

**The hitches of play (2026-10-29, user order: render spikes, then the
process scripts' spikes, then the physics ticks, each measured).** Readings
in `~/godot-build/readings/2026-10-29/` (release, lake world
`--seed=7545589205182893680 --start=-56,72`, 60 s walks). A reading's row
runs from one process step to the next: its process, flush and render are
the frame before's, its physics the next frame's; an engine iteration (what
reaches the screen) is a row's physics with the next row's other phases
(reduce by iteration, never by row, when phases are paired). The counts
below: iteration i = physics scripts + physics server of row i + process
scripts + flush + render + idle of row i+1, rows from 8 s on (`at_ms` >=
8000), "with a tick" by row i's `ticks`, its world step row i+1's
`step_ms`; the CSVs of each label beside its log.

1. Render spikes. A probe release build with the compile print and the
   frame probe (`DUSK_FRAME_PROBE`) read no shader compiled in play over two
   walks; the 73 ms render spike of one walk did not recur (the largest
   21.8 ms). The flock's two shaders are drawn instanced by the warm-up
   (`RenderWarmup.INSTANCED`, `ffee1e687`).
2. Process scripts after every chunk crossing: 5 to 10 ms more for about 7
   frames. Attributed with 0.1 s script profiler windows
   (`measure_play.gd --profile=0.1`, editor build `-d`; the window's end is
   printed to 0.01 s since, `profile.py` read sub-second windows as empty
   before): the
   ring ahead planned the new row a chunk a frame
   (`KindsAhead._drain`, budget 2 ms), and a chunk's plan was 5 to 8 ms,
   almost all `FishHabitat`'s water scan. Now the fish plans are made on
   workers (`FishSpawner.prepare`, `608c69e4a`). Per crossing, process
   scripts without the world step: the worst frame 5.4 to 10.5 -> 2.0 to
   3.1 ms, the 10 frames after it 24 to 64 -> 14 to 21 ms (three walks
   before, one quiet walk after).
3. Physics ticks. The tick's own cost is spread evenly (no period over 2 to
   6 ticks: 3.6 to 3.9 ms mean). Before the change 55 of the 57 iterations
   over 16.7 ms had a tick, 49 of them a world step over 1 ms as well: a
   tick frame now leaves admission and jobs to the next frame without a
   tick, which gets its budget on top (`WorldJobs.yields`, switch
   `--no-tick-yield`; never at 30 fps and below, while loading or before
   READY). Headless CPU A/B (3 alternating pairs, `--fixed-fps 120`, P-core
   yardstick 0.087 to 0.099 ms; the walk not held to real time): tick
   iterations p99 8.4 to 9.4 -> 7.1 to 7.3 ms, all iterations p99 6.5 to
   7.1 -> 6.2 to 6.3 ms, iterations without a tick p99 1.9 to 2.4 -> 2.6 to
   2.8 ms. Windowed A/B (3 alternating pairs, display awake, no input,
   thermal 0, yardstick 0.094 to 0.097 ms; an earlier pair was void: the
   machine in use on one side, the display asleep on the other), by
   iteration: tick iterations p95 14.6 to 16.5 -> 12.4 to 14.7 ms, all
   iterations p99 14.6 to 16.5 -> 13.1 to 16.2 ms (lower in every pair),
   iterations over 16.7 ms 40, 6 and 60 -> 39, 6 and 6; iterations without
   a tick p99 10.4 to 11.2 -> 11.8 to 13.4 ms (the carried budget's jobs
   and their uploads land there); p99.9 17.7 to 17.8 -> 16.6 to 18.0 ms,
   mixed. The rows' own "1 % low" reads lower with the yield (51 to 62
   against 61 to 67 fps): a row pairs one frame's process and render with
   the next frame's tick, so it stacks what the yield moved apart; it is
   not what reaches the screen.
4. The physics tick itself (user order of 2026-10-29: the physics tick,
   then the GPU's render cost, then fish package 3). Profiled (editor `-d`,
   lake walk, 10 s windows; `profile.py`'s tables): a physics tick is
   mostly fish, `FishSwim.step` 3.4 ms, `FishFlock._physics_process` 1.2
   ms, `FishBrain.think` 0.6 ms, `SimTiers` 0.4 ms a tick there. A fish
   past `SimTiers.BEAT_NEAR_M` (8 m) from the nearest player now ticks at
   the middle rate (every 3 ticks, its picture eased between, as a far
   fish's; its poses step on the world's beat anyway; a leap or snap at
   full rate), on screen (user pick 2026-10-29 after the reading below)
   and off it up to `MIDDLE_M` (the same day; not read on its own);
   `--no-fish-beat` leaves it out. `bench_fish.gd` (release, headless, lake world, 120 fish, three
   clean alternating pairs; a first one, disturbed by a Blender render, left
   out): fish ticks a physics tick 73 to 81 -> 41 to 50, the fish's
   mind and body a tick 2.3 to 3.0 -> 1.5 to 1.9 ms (0.59 to 0.79 of
   before by the yardstick).

5. **Fish as data (fish-manager.md, 2026-10-31).** `bench_fish --path-ab`
   (one process, release, headless, lake world, 120 fish; two runs of six
   pairs, data over node, medians): mind and body per fish tick 0.87 and
   0.92, the frame with them still 0.79 and 0.85, swimming 0.82 and 0.99 (the
   pairs spread 0.76 to 1.37). The windowed reading is still owed, and so
   is the render probe's reading with every frame printed (point 1): two
   windows on the MacBook Air (2026-11-01, 2026-11-09) drew no frames and
   were void (fish-manager.md, "Package 7 state and how to go on"; a
   reading that draws too few frames now fails by itself). From 2026-11-11
   the work goes on at a stronger machine (user 2026-11-09): readings of the
   two machines do not compare.
