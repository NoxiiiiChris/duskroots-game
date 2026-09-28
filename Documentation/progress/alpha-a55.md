# Alpha A5.5 — Map + compass (plan, 2026-09-28)

Branch `feature/a5.5-map-compass` (from `feature/a4.5-ledges-floors-furnishing`
@ `aafef0d9`; rebase onto `main` once A4.5 and A5 are merged).
Decisions: [alpha-plan §15.1](../alpha-plan.md#151-a55-map--compass-decisions-user-2026-09-28);
scope and exit criteria: alpha-plan §11. Mockups: `artifacts/a55-mockups/`
(sampled from the live `TerracedWorldGenerator`, seed 7340125, 384 × 384 m).
Status: **decided, not built**. Built **after the A5 co-op core** (it needs
server-owned player data, player-position replication and Steam text input).
Nothing below is runtime evidence.

## Starting point in the code (checked 2026-09-28 on the A4.5 branch)

- **Generator is map-ready.** `TerracedWorldGenerator.Field.cell(x, y)` gives
  level, kind and biome per 2 m cell without a chunk scene; it is pure and
  already runs on `WorkerThreadPool` (`chunk_runtime_coordinator.gd:88`).
  Props and remnants are pure per chunk: `WorldPropScatter.candidates(...)`,
  `WorldRemnants.candidate/trace_candidate(...)`. The mockup sampler
  (`artifacts/a55-mockups/sample_world.gd`) uses exactly these calls.
- **Edits and structures** are readable per column: `TerrainEdits.column /
  layers / top_material`, `StructureLayer` pieces with `column`, `level`,
  `owner`; `core_of(owner)` is the only owner index (no echo/chest index;
  `StructureAuthority.prune_echoes()` scans). Echo expiry is
  `data.expires` (`ECHO_MINUTES = 1440` = one game day = 360 s real time).
- **No exploration history** exists: `ChunkManager` forgets evicted chunks;
  `GeneratedWorld.chunk_resident` (`generated_world.gd:13`) is the only hook.
- **Save cap.** `save.json` holds every player's record and is capped at
  2 MiB (`SaveSystem.MAX_BYTES`); the per-player record has only
  `{revision, vitals, entity, matter}` and no position. Large per-world data
  already lives in binary region files (`edits/*.dked`, `*.dkst`, atomic
  write + SHA-256).
- **HUD.** `DuskrootHud` renders a native `SubViewport` at an integer scale
  (`DuskrootUiScale`); it has a facing readout only (`compass.png` + "LOOK S",
  `duskroot_hud.gd:153`), no target arrows or map. Colour language in
  `RiftToolHud` (`ACCENT e1c682`, `TEAL 1f8c8c`, `GOLD e8b45a`, `BRONZE
  c88a4a`). `app.gd` is already 750 lines: the map goes into its own classes.
- **Input.** M is free; pad Back is `tool_fusion` (`input_bindings.gd:44`,
  opened in `fusion_panel.gd:100`); L3/R3 are taken in A4.5.
- **Camera.** Orthographic iso, `CardinalFacing.SCREEN_YAW = 45°`,
  `screen_to_world` / `world_to_screen` (`cardinal_facing.gd:59-64`); screen
  up = world −x −z.
- **Networking today** sends each client only its own record
  (`duskroot_transport.gd:150`) and has no position replication; A5 adds it.

## Architecture (Opus proposal, follows the binding rules)

- **`MapMemory`** (pure data, per player, server-owned): explored bits per
  2 m cell (one 64-bit word per 16 m chunk), a **seen snapshot** per chunk that
  had edits/structures when last seen (16 × 16 palette indices + 16 × 16
  levels at 1 m, plus the edit/structure revision), discovered foreign cores,
  seen remnants/traces, pins (≤ 100, symbol id, name ≤ 24 chars, private or
  shared, waypoint flag) and the last bed. Stored as per-player binary region
  files `worlds/<id>/players/<actor>/map/m.<rx>.<ry>.dkmp` (8 × 8 chunks,
  versioned, atomic, SHA-256, same pattern as `TerrainEdits`); small parts
  (pins, bed, waypoint) in the player save record (schema bump + migration).
  Shared pins are world data (save state), replicated live.
- **Reveal authority.** The host reveals from its authoritative player
  positions (A5 movement plausibility), never from client data: every time a
  player moves ≥ 2 m, cells within 40 m are set; changed words and new
  snapshots go to the owning client as deltas; join-in-progress receives the
  player's own map on demand (per region). Runs headless.
- **`MapSampler`** (pure, headless, worker-safe): per chunk a 16 × 16 m grid
  of palette index + level from generator + edits + structures + props. The
  map palette is derived from the pack biome colours and `MaterialLooks`.
  Used by the host for snapshots and by the client for rendering unedited
  chunks.
- **`MapBaker`** (client): bakes screen-aligned tiles in the **rotated iso
  grid** (each map pixel samples the world through the inverse 45° rotation,
  nearest) from cached chunk samples; relief lines, shores, dots, exploration
  rim with a 4 × 4 Bayer dither; three zoom steps as integer pixel scales of
  the HUD scale. Tiles cached with an LRU and invalidated by the owning
  chunk's snapshot revision. Worker pool with the existing
  `add_task`/`is_task_completed` pattern and a per-frame upload budget.
- **`MapOverlay`** (presentation): full-screen layer, world darkened ≈ 70 %,
  HUD hidden, player controls off, markers (core, echo, pins, waypoint,
  remnants, traces, foreign cores, co-op players, self), key hints, pin
  editor (symbol ring + optional name + private/shared + waypoint).
- **`EdgeArrows`** (HUD): for each target off screen an arrow + icon +
  distance (echo: + time left) clamped to a safe frame that avoids the HUD
  panels; stacked when targets share an edge; hidden on screen.
- **Map table**: a furnishing piece (A4.5 furnishing ring) with its own
  explored bits (world data, region files like the player map); E merges
  both ways as one authority intent.

## Work packages (build order)

1. **MapMemory + persistence**: data model, region files, save-schema bump
   and migration for pins/bed/waypoint, 100-pin cap, name validation,
   shared-pin world list. Headless tests (round trip, corruption fallback,
   cap, migration).
2. **Reveal authority**: host-side reveal from authoritative positions,
   seen snapshots with revisions, discovered cores/remnants/traces, deltas
   and join-in-progress transfer of the own map; adversarial tests (client
   cannot write exploration, duplicate/stale deltas change nothing).
3. **MapSampler + palette**: pure sampler over generator + edits +
   structures + props; parity test against the chunk mesher's biome/level
   for sample chunks.
4. **MapBaker**: rotated iso tiles, relief/shore/dots/rim, three zoom
   steps, LRU; performance capture (bake time per tile, no frame > 16.7 ms
   while panning and while walking with the map closed).
5. **MapOverlay + input**: action `map` (M) and pad Back tap/hold split
   (tap = map, hold = fusion); darken layer, HUD hidden, controls off,
   zoom/pan/centre, markers, pin editor (Steam on-screen keyboard on pad,
   plain typing on keyboard), localisation keys (DE/EN).
6. **Edge arrows (K1)**: targets own core, own echo (+ time left), waypoint,
   co-op players (name + distance), last bed; safe frame around HUD panels;
   8-direction correctness test.
7. **Map table**: furnishing piece (C+ look through the Blender pipeline,
   user approval), merge intent (E), tests.
8. **Verification at the end** (not per step): focused suites with the
   240 s watchdog, `test_no_inventory`, two-client co-op run (personal maps,
   live shared pins, table merge), captures `game/tests/capture_a55_review.gd`
   → `artifacts/a55-review/` at native and zoomed scale, perf numbers.

## Open (ask when reached, do not decide)

- Map table cost and look (mockup/pose approval like the other furniture).
- Pixel art of the 8 pin symbols and the marker set (mockup; placeholders
  until approved).
- Exact zoom steps (proposal: 1 map px = 1 m at 3×, 2×, 1× HUD pixels).
- Whether a taken remnant keeps a faded marker or disappears from the map.
- How far the edge arrows show co-op players (always, or only within a
  range) and whether a very distant echo still gets an arrow.
- Cave layer (A4.6, later): the map keys everything by layer `surface` so a
  cave layer can be added; how caves show on the map is asked in A4.6.
