# Validation strategy

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

## Binding presentation test boundary — 2026-09-20

Production visual acceptance targets 2D sprites, sheets, tiles, decals or masks
in the spatial 2.5D scene. Node3D/world coordinates, logical height/depth,
collision, navigation, lighting, cameras and invisible proxies remain valid
technical infrastructure. The retained Blender/GLB/material and reference-3D
checks below are historical or isolated diagnostic evidence; they do not
authorize a visible 3D production pipeline. Later migration item 20 owns their
replacement/removal decisions after zero-reference proof and verified backup.

## Runtime-slice budget and progress gate

Focused tests, diagnosis and one justified rerun share 15 minutes per runtime
slice. A complete phase gate including diagnosis has 45 minutes. Run one
aggregate only at phase completion, shared runtime integration or a central
save/authority-contract change. Documentation/status-only changes and isolated
shader-parameter edits do not trigger it.

At expiry record `FAIL`, `BLOCKED` or `NOT_RUN`; continue unless security, save
integrity, startup or data integrity is genuinely affected. Tests are never
weakened to fit the budget. Every runtime slice must also provide a directly
startable scene, visible behaviour, a reproducible manual path and capture.
Static checks and hashes alone do not satisfy this gate.

Entity coverage is `Planned`: schema and 1–100 bounds; XP/evolution recipes;
element matrix and bounded terrain reactions; player colour/element/save/HUD;
deterministic spawn IDs, elements and sizes under changed load order; sleep,
unload, restore and deltas; FSM invalid transitions; factions and targets;
Surface-Graph paths/leash; Slime telegraph/hit/death/cooldown/no-loot; Moosling
trust/active-companion/talents/flee; shader visual authority isolation.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](rebaseline/R4-chunk-generation-request-envelope-v1.md).

Envelope suite `game/tests/test_chunk_generation_request_envelope.gd`:46 chains,
258 full oracle cases and2 synthetic epochs. Focused2 5,922/0 PASS7.541s;
Focused1 compile FAIL retained. Local snapshot validation grants no historical
authenticity or wire authority; no new generation in focus.

Ledger suite `game/tests/test_chunk_request_ledger.gd`: 29 independent complete
Integer/SHA256 chains/241 steps, full public source replay/permutation, Batch
bootstrap/Transition first-advance reference and two synthetic epoch checkpoints.
Synthetic MAX state proves only overflow handling, not historical factory origin.
Focused1 6,840/0 PASS5.155s; sole aggregate130,498 Godot/27 Python PASS.
No worker/persistence/runtime proof.

Optional `checker_diagnostic` suite remains isolated and excluded from `all`.
Further checker diagnosis is user-deferred; no run is scheduled. Final attempts
retain the original 3 failures each, with calibrated instrumentation and exact
restoration. [Evidence](rebaseline/R3-checker-cause-isolation.md).
Independent R4 pure-data tests are the next authorized scope under
[the dependency exception](rebaseline/R3-render-deferral-R4-data-entry.md).


## Combined curve/raster diagnostic — 2026-09-12

`python3 tools/check_graphics.py --phase R3 --suite curve_raster --rendering-method forward_plus`
executes the shared GPU fixture; use `gl_compatibility` for its other measured
backend. It also runs in the full graphical spike. Headless records it NOT_RUN.
Current result is FAIL (three raster positions), not a test to disable or soften.
[Fixed contract and retained attempts](rebaseline/R3-combined-curve-raster.md).

## Current local Default motion gate — 2026-09-10

`quality_v5` is integrated after dated backup and visual review. Full aggregate:
5,438 Godot checks + 9 Python tests, zero failures. The graphical motion suite
passes 272 checks using the real scene, viewport mouse delivery and physics.
Run `.tools/Godot.app/Contents/MacOS/Godot --path game --script res://tests/test_motion_integration.gd -- --capture-motion`.
It disables saves, plays all 64 eight-frame directional clips in the existing
lab and captures all 32 E/W walk/run frames at supported zoom. Inspect captures;
positive assertions never substitute for visual limb/joint/texture review.

Source QA must compare near/far limb thickness, outline and material detail at
homologous phases, distinguish full geometry from visible occluded portions,
retain original sole texels, and prove translation-invariant jump torsos with
attached joint roots. Rebuild and versioned import/rollback follow
[the canonical contract](../domains/characters/animation-integration.md).
No damage/network, exact stride-distance or target-hardware acceptance is implied.

## Documentation gate

The new Rifthollow RPG is not covered by the legacy local-farming suite yet.
Every new behavior must identify its owning domain under
`Documentation/domains/`, add automated or manual acceptance evidence, and
record the result in `Documentation/progress/validation-log.md`. A passing
legacy suite does not close a new RPG milestone.

The current valley, fixture, farming, inventory and schema-2 assertions are now
deprecated behavior. R1/R2 may remove obsolete suites only after replacement
coverage proves: a clean scene tree/render contains no forbidden entities;
quality_v5 player/glow/HUD behavior is preserved; inventory input/UI/state/
transport/save references are absent; new saves round-trip; old schema-2 save
data is not overwritten or deleted. R3/R4 additionally require deterministic
coordinate/configuration, Perlin border/load-order, cancellation, hysteresis,
collision-ready traversal and measured frame/memory tests.

Historical asset-pipeline status (2026-09-08; current motion results above):
`python3 tools/check_asset_pipeline.py` passes 9 Python tests, 62 Godot
registry/runtime checks and the standalone Asset Lab smoke test. It is offline
and covers the v2 style/body/anatomy contract, hashed eight-view references,
legacy import count, traversal protection, RGBA8/hard alpha, exact 200-frame
normalization, directions/FPS/loops, state/v3/Pro payload separation, token
requirement, failed/timed-out jobs, the real player loader, item compatibility
and the generator UI's instruction/body/reference fields, blank/masked key,
fail-closed live button and secret-free process arguments.

The full `python3 tools/check.py` aggregate also passes: import, naming audit,
9 PixelLab unit tests, 3,007 Godot assertions and the Asset Lab smoke test all
complete without failures. It also audits the ten-family surface package and
`dr_` shader naming. Visual final-art quality, a corrected v2 live PixelLab response,
NPC/animal domain runtime and online multiplayer remain outside the automated
scope. The first live v1 response is retained as rejected evidence; the
corrected v2 live response and artistic acceptance remain open. Character
sprite generation is paused; no live generation is an acceptance step for the
current work.

## Generated asset gate

This gate documents a future optional workflow. Do not run or promote a new
character job without a later explicit decision. If resumed externally, add
manual eight-direction checks for ears, stature, torso width, limb proportions,
rear-arm anatomy and a real Punch strike.

```sh
python3 tools/check_asset_pipeline.py
tools/godot.sh res://scenes/asset_lab.tscn
```

Before promotion, inspect idle/walk/run/action in all eight directions, toggle
day/night, compare review/reference actors, and retain captures at 1280×800 and
960×600. Also inspect the `Generate` tab at both resolutions without entering a
real key in capture or test evidence. Technical pass and screenshots do not authorize promotion; a named
human reviewer must run `candidate promote`, with `--activate` only as a
separate player-selection decision.

## Historical pre-R1/R2 test descriptions — Deprecated

The following legacy descriptions through the old multiplayer checklist are
retained history, not current executed coverage or instructions to restore
valley/inventory behavior. Current source suites and the latest
[validation state](../../Project_Knowledge/project-state/06-validation-status.md)
are authoritative. Real co-op belongs to M7; older M3–M5 wording below is superseded.

### Historical executable coverage
`python3 tools/check.py` from repository root. No external service is contacted.
`game/tests/test_foundation.gd` loads the production scene and drives its actual
input and physics. Coverage: title input lock, orthographic/equal-axis camera,
screen-relative motion, walk/sprint caps, diagonal normalization, real movement,
bounded presentation zoom and input gating, local menu input lock, house/stream
collision, bridge crossing, restart and world bounds, automatic flashlight
activation/range and daylight fade. A full-route test walks from spawn around the
houses, across the bridge and through the whole valley using actual input and
physics. It stops in front of the workshop step rather than on the step.

At that historical checkpoint, additional 3D-workstream gates were documented
in `game/art/3d/docs/pipeline.md`: Blender geometry validation, glTF
verification, Godot import and the Workshop contract. Blender MCP evidence and
CLI validators remain retained diagnostics; neither supplies current
production-art acceptance. Graphical material and Animation Lab captures remain
historical manual evidence, separate from the headless aggregate.

### Historical manual M1 acceptance
- Launch fresh; Tab/Enter through Enter Valley, Credits/Back and Quit.
- Walk with WASD and arrows; screen up/right must match camera directions.
- Run into walls, riverbanks and outer boundaries; no escape or falling.
- Walk from spawn across the bridge to every landmark; no blocking or falling.
- Walk behind buildings/trees; a translucent farmer silhouette remains visible.
- Escape, resume and restart; held keys cannot move player while menu is open.
- Check readability at 1280×800 and scaled window sizes; no clipped UI.
- Capture title and play screens with a real renderer. Record hardware and
  frame-time percentiles before claiming a stable 60 FPS target.

### Historical domain / adversarial coverage
| Area | Required behaviors |
|---|---|
| Crops/time/weather | Wet/dry/rain growth, transitions, quality, regrowth; invalid tool/soil/water |
| Inventory/stations | Capacity and ownership; positive/negative crafting; cancellation and one output |
| Economy | Valid/invalid buy/sell, stock bounds, zero/negative/huge quantity, no duplicate currency |
| Authority | Duplicate request IDs, stale revisions, spoofed ownership, distance/cooldown/rate checks |
| Contention | Two clients harvest one field or withdraw last stack; one winner, no double spend |
| Reconnect | After mutation and save boundary; new snapshot and sender identity validated |
| Persistence | Corruption, backup recovery, schema migration, interrupted temp/rename, no silent reset |
| Events | Authority timer, opt-in, ties resolved deterministically, duplicate submissions/rewards |
| UI | Error/empty/loading/offline/retry; keyboard focus and rebinding; local menu does not pause peers |

### Historical multiplayer checklist (not passed; superseded by M7)
1. Start fresh host and separate client on two machines; repeat with 3 and 4.
2. Complete one full day together: till, seed, water, forage, fish, feed animal,
   craft, buy/sell, quest, restore landmark and sleep with team validation.
3. Race harvest and storage interactions; compare authority and each inventory.
4. Save; mutate; reconnect; save again; restart host and reconnect. Verify
   expected save boundary, private ownership, quantities, world revision/time.
5. Enter/decline harvest challenge; check timer/score/ties and exactly one reward.
6. Drop client connection, reject invalid host address, retry; disconnect host.
   Explicit errors must explain recovery and no silent host migration.
7. Simulate latency/loss/reorder; inspect bounded RPC rate, RTT symptoms and
   mismatches without logging private payloads.
8. Profile specified midrange Windows PC with all four players for a complete
   day. Record p50/p95/p99 frame times, memory, draw calls and loading stalls.

No online security, persistence, performance target or release readiness claim
is supported by M1 checks.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../domains/ui-and-input/typography.md).

## Application-shell acceptance

Status: test specification `Implemented`; new runtime scenarios `Planned`,
all outcomes **NOT_RUN**. Runtime begins only after accepted R4, including
Settings core. Existing shell/save tests remain bounded preservation evidence.
[Slice dependencies and DoD](../domains/ui-and-input/decisions.md#ordered-implementation-slices).
No new v2 acceptance IDs or outcome changes; local case names below are test
descriptions, not a second milestone system.

| Area | Positive and negative behavior required | Evidence / gate |
|---|---|---|
| Startup | First/normal launch, missing Settings, corrupt syntax, individually invalid field, old/future version; no procedural-world initialization before selection; Settings before input/display/audio consumers and menu release | Instrument actual main-scene launch; visible and interactive timings, startup failures visible; NOT_RUN |
| Settings storage | Round trip/restart, bounds/types/nonfinite values, malformed binding, version handling, valid-field preservation, unreadable/oversize file, write/flush/verify/rename failure and interruption | Synthetic isolated user-data paths; preserve original bytes, no silent rewrite of unknown version; NOT_RUN |
| Apply state | Default/Saved/Draft/Applied distinct; reset changes Draft only; Apply success/failure, partial adapter failure, failed persistence, Cancel after live preview; restart-required values truthful; late-created consumer receives Applied | Behavior tests plus real consumer effect; no false saved/applied indication; NOT_RUN |
| Input remap | Keyboard/mouse/controller button/axis/trigger, deadzone, primary/secondary slots, action/category/global reset and restart; layout-correct physical labels | Actual event delivery to gameplay, including currently mouse-only punch; preserve alternating one-click contract; NOT_RUN |
| Capture and contexts | Opening click/key and repeat ignored; cancel/reserved/invalid event; simultaneous-context conflict replace/swap/abort, disjoint-context reuse; focus loss, held key, controller unplug/replug | Real Menu/Gameplay/Debug isolation and controller focus; no attack/movement/save input leak or stuck hold; NOT_RUN |
| Display | Supported window/fullscreen modes, monitor/size, VSync/FPS; timeout/cancel/confirm, paused gameplay, focus loss, monitor loss, failed apply, crash before confirmation and restart | Real macOS/window system; previous confirmed or supported safe fallback, pending mode never persisted as confirmed; NOT_RUN |
| Pixel/UI scale | 960x600 and 1440x900 plus actual Retina/non-Retina drawable sizes, 1x/2x scale and mixed-DPI display transitions, menu and HUD resize/focus/scroll | Native/nearest-neighbor sprite/HUD review, crisp edges, no new bilinear filtering; separate Rubik UI rendering and Pixelify world text; NOT_RUN |
| Audio | Each real bus at 0%, intermediate/full volume and mute; preview/cancel/reset/restart, device selection/removal/default fallback and startup | Audible/output evidence from actual routed consumers; zero is mute, no initial full-volume spike; NOT_RUN |
| Catalogue safety | Immutable ID/seed/version, invalid seeds, duplicate IDs, corrupt metadata, path escape attempts, interrupted catalogue operation; existing delete confirmation/recovery contract | Synthetic catalogue fixtures; protected hearth/rebaseline files are not catalogue inputs or mutation targets; NOT_RUN |
| World readiness | Valid/large/modified save, invalid ownership/address/spawn, unknown generator version, missing chunk or corrupt persisted overlay, collision/interaction/entity readiness delayed | Real accepted R4 pipeline and required start area; controls locked until ready, no entire-world load or silent reroll; NOT_RUN |
| Cancellation/lifecycle | Cancel A then load B, late A callback, failed resource, retry, menu return, another save, repeated Menu/World cycles, quit while loading | Request/epoch check at publication; no stale scene activation/save mutation, request-owned cleanup, bounded jobs/nodes/GPU memory; NOT_RUN |
| Error visibility | Invalid save from title, save failure, existing-save Continue semantics, retry/back and pending display failure | Visible menu message with safe action; a field such as save_status alone does not pass; NOT_RUN |
| Preservation | Existing player/body-rift/HUD/menu/logo/Theme/UiScale, physics/input contracts and save bytes; no scene/autoload replacement | Scoped hashes/call-sites, applicable aggregate and fresh graphical review; NOT_RUN |
| Platform/release | Keyboard layouts, controller detection/navigation, fullscreen and output devices on actual macOS; other supported targets; export launch and repeated cycles | Per-slice local device proof, M8 target hardware/export; M7 real peers separately; NOT_RUN |

Use synthetic private fixtures for save/config failures; never probe actual
legacy saves to prove protection. Explicit schema-3 save behavior remains its
own scope. Failed load must leave persistent state unchanged. A recoverable
missing generated base chunk may regenerate only under its unchanged accepted
seed/version contract; missing mutation data must fail rather than erase history.
Test backup-generation failure separately under CQ-03; primary preservation
alone is not proof that every backup stayed unchanged.

### Performance protocol

All new measurements are NOT_RUN; no performance improvement is claimed.
Before implementation, capture the same build/engine/backend/hardware/window/
DPI and fixed save/seed scenarios, then declare reproducible numeric budgets.
Record cold and warm samples, sample counts, p50/p95/p99, worst main-thread
stall, memory and live node/job/GPU-resource counts. Compare Before/After/
Difference under the same conditions:
- launch -> first visible scene and interactive menu; peak/resident memory;
- load: save parsing, chunk I/O, chunk generation, persistent overlay application,
  scene setup and first ready gameplay frame;
- Settings: apply time, display/render reconfiguration and any UI rebuild;
- repeated menu/world/preview cycles: stable configured resource bounds.

Status text is valid where work is not measurable; no timers or copied example
weights may pretend to be progress. Verify threaded-get is never called before
loaded status and workers never mutate the active SceneTree. Warmup needs a
measured cold shader/pipeline stall plus a bounded trial and before/after
evidence; no automatic offscreen viewport or broad preloading.

CQ-06 requires run-owned reports/captures rather than mtime-only freshness.
CQ-07 requires an explicit fresh runtime soak; the aggregate does not include it.
Headless checks cannot prove audio, monitor behavior, controller navigation,
Retina quality or target frame pacing. R3 deferred checker/receiver failures,
full ART-03 and existing GEN-05/SAVE-04/PERF-* outcomes remain unchanged.
