(Moved here from `Project_Knowledge/project-state/01-module-map.md` on 2026-09-30 when the plan was restructured; a Codex-era page, not maintained since 2026-09-23 and not binding. The current state is in [`00-current-state.md`](../../00-current-state.md) and the roadmap [alpha-plan.md](../../../../Documentation/alpha-plan.md).)

# Module map

## Planned Entity module

Canonical documentation: `Documentation/domains/entities/`. Future domain code
is expected under `game/scripts/entities/` and data under `game/data/entities/`;
neither path exists yet. Runtime player/mob nodes will compose serializable
Entity records and optional components. `SlimeMotion` remains presentation, not
AI/damage authority.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

`chunk_generation_request_envelope.gd` binds started-only immutable requests to
public generator identity; private LOCAL Ledger snapshot validation is explicitly
accepted, no wire/history/authenticity claim. Only its test consumes it.

`chunk_request_ledger.gd` owns bounded immutable request state and current events,
with public source reconstruction and explicit local-provenance limits. Envelope
and tests consume it; it consumes public Batch/Streaming/Config/Coord/WorldContract.

`chunk_request_transition_plan.gd` owns a non-chainable comparison of one Batch
and one current StreamingPlan. Full public reconstruction validates provenance,
config compatibility and five request partitions; its focused test and Ledger tests
consume it (the latter only as an independent first-advance reference).


`chunk_request_batch_plan.gd` owns a deterministic numeric request partition over
one public typed StreamingPlan; source reconstruction validates full provenance.
Its focused test, TransitionPlan and Ledger consume it; no scheduling or production attachment.


`chunk_streaming_plan.gd` owns bounded operational target sets and exact snapshot
reconstruction using existing config/coordinate contracts. Its focused test and
RequestBatchPlan, RequestTransitionPlan and Ledger are the callers; no lifecycle, generation, presentation or production attachment.

`region_descriptor.gd` owns one canonical64-cell ground region with a complete
validated MacroRegion parent; I-bound factory identity, P-bound region key,
nominal containment and explicit clipping. Only its focused test consumes it.

`macro_region_descriptor.gd` maps one validated ground address or chunk to a
typed macro lattice descriptor using existing hierarchy constants and identity.
Its focused test and RegionDescriptor consume it; no production or contour dependency.

`terrain_contour_two_start_counts.gd` reconstructs exactly one full TwoStart
query and counts its existing rows by nearest-start assignment. Its focused
test is the only caller; no production consumer or new traversal.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-contour-two-start-counts-v1.md).

`terrain_contour_two_start.gd` validates one full adjacency envelope once;
queries bounded two-start minimum hops with all nearest-start ties retained.
Its focused test and TwoStartCounts call it; no production consumer or new samples.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-two-start-v1.md).

`terrain_contour_hop_distance.gd` validates one complete adjacency envelope
exactly once and queries bounded minimum hop layers over its direct neighbors.
Only its focused test calls it; no production consumer or new samples.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-hop-distance-v1.md).

`terrain_contour_adjacency.gd` validates one full four-patch envelope and indexes
existing segment/point/owner references plus direct neighbors and observed degree.
Its focused test, HopDistance and TwoStart call it; no production consumer.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-adjacency-v1.md).

`terrain_contour_four_patch.gd` validates exactly two complete pairs and 16 cells;
retains full sources, groups original leaf members and derives separate context.
Its focused test and Adjacency call it; no production consumer.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-four-patch-v1.md).

`terrain_contour_composition.gd` validates exactly two component envelopes,
retains both sources and composes member equivalence through existing endpoints.
It reads at most eight supplied cells; its focused test and FourPatch call it.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-composition-v1.md).

`game/scripts/world/terrain_contour_components.gd` validates one incidence patch
and groups existing segment keys; retains its complete source and unresolved
context. Its focused test and the isolated two-patch composer call it; no production consumer.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-components-v1.md).

`game/scripts/world/terrain_contour_incidence.gd` validates at most four existing
connectivity envelopes, deduplicates observations and emits bounded incidence
with explicit missing/unresolved context. Its tests and the isolated component adapter call it; no production
consumer, geometry or SurfaceConnector edge.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-incidence-v1.md).

`game/scripts/world/terrain_contour_connectivity.gd` derives versioned regular
cell-level incidence from TerrainContourData. Its tests and the isolated incidence assembler call it;
no production attachment or SurfaceConnector dependency.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-connectivity-v1.md).

`game/scripts/world/terrain_contour_data.gd` derives versioned sample-edge
and contour records through the existing generator APIs and serializes existing
TileDescriptor/WorldAddress. Tests and the isolated connectivity adapter call it.
[Contract](../../../../Documentation/archive/rebaseline/R4-terrain-contours-v1.md).

`game/scripts/world/hierarchical_world_generator.gd` owns isolated v1 macro/region
height samples and canonical WorldChunkState generation. Its callers are tests
and the isolated TerrainContourData sample adapter; no production caller exists;
WorldChunkState optionally records generation_identity, preserving old fixture hashes.
[Contract and evidence](../../../../Documentation/archive/rebaseline/R4-hierarchical-data-v1.md).

Generated assets now use `game/assets/registry/assets.json`,
`game/scripts/assets/` and the development-only `tools/pixellab/` pipeline.
The old manifest/catalog description below has been replaced by a read-only
legacy import bridge. Sprite stabilization previously used `sprite_showcase.gd`
plus `game/data/sprite_fixtures.json` for temporary main-world placement/cycling;
that `Deprecated` placement path was removed in R1 and is recoverable from the external R0 snapshot.
`sprite_actor.gd` remains a reusable presentation adapter. The new loader
applies registry pivots and status-scoped safe paths; the animation builder validates atlas and image-sequence frames. Regression
coverage is in `game/tests/test_sprite_contract.gd`.

| File / module | Responsibility |
|---|---|
| `game/scenes/main.tscn` | Project entry scene |
| `game/scripts/presentation/app.gd` | Scene composition, orthographic follow camera, bounded presentation zoom, Duskroot atmosphere and logo-backed title/menu; no objective-journal route |
| `game/scripts/presentation/post_process.gd` | Non-interactive full-frame CanvasLayer filter and shader parameter setup |
| `game/scripts/presentation/character_light.gd` | Presentation-only warm local light and camera-facing halo for sprite fixtures; player opts out for shader glow |
| `game/scripts/presentation/flashlight.gd` | Presentation-only automatic night mouse flashlight as one compact shader cone |
| `game/scripts/world/world_root.gd` | Implemented neutral bounded bootstrap: one collision-bearing surface, spawn and local movement bounds |
| `game/scripts/world/curve_presentation_system.gd` / `spike_curve_terrain.gdshader` | Bounded local presentation math and test-only terrain vertex deformation; sprite/reference foot offsets live in render_spike, no physics/domain/save ownership or production consumer |
| `game/scripts/world/world_pixel_projection.gd` | Implemented explicit local raster candidate: native PPM/integer zoom, snapped isometric presentation pose and fail-closed precision guards; only diagnostic/unit consumers, no production camera or rebase integration |
| `game/scripts/world/world_mutation_intent.gd` / `world_interaction_state.gd` | Strict intent and bounded local R3 diagnostic transaction; consumed by isolated camera/physics spike only, no production save/ENet adapter |
| `game/scripts/presentation/duskroot_session.gd` | Clock/weather/HUD/save coordinator; R2 removed inventory UI and world-action dispatch |
| `game/scripts/presentation/sprite_animation_system.gd` | Shared deterministic atlas/image-sequence-to-SpriteFrames builder with frame validation |
| `game/scripts/assets/asset_registry.gd` / `asset_contract.gd` | Loads the canonical registry/style profile and enforces stable IDs, statuses and root-confined paths |
| `game/scripts/assets/asset_loader.gd` | Shared runtime adapter for approved PNG sequences and retained sequence/atlas actors; item-region adapters removed in R2 |
| `game/scripts/assets/generated_asset_actor.gd` / `asset_lab.gd` | Registry-backed character actor and development-only real-renderer review UI |
| `tools/pixellab/` | Dry-run-first PixelLab client, binding prompts, safe ZIP normalization, validator, promotion CLI and offline tests |
| `.agents/skills/duskroot-*` | Project-local animation authoring, QA, variant and guarded integration workflows |
| `docs/animation-pipeline/` / `tools/animation_pipeline/` | Hash-bound animation references, shared defect/approval contracts, safe production/QA/review/export helpers and focused tests |
| `game/scripts/presentation/sprite_actor.gd` | Generic AnimatedSprite3D presentation actor for current NPC/animal sheets |
| `game/scripts/gameplay/player.gd` | Character physics, bounded screen-relative movement, code-driven idle/walk/run/jump/sit/sleep state machine, directional sequence selection, material-free 1:1 base sprite and exact-transform night-gated body-rift glow/outline |
| `game/scripts/gameplay/input_bindings.gd` | Named actions, default keyboard mappings |
| `game/scripts/presentation/duskroot_hud.gd` / `duskroot_hud_bar.gd` | Implemented HQ-v3 HUD presentation with live time/position/facing and placeholder visual health/rift-energy/stamina slots |
| `game/scripts/gameplay/duskroot_world.gd` | Strict schema-3 seed/clock/calendar/player-revision state; bounded authority/replay boundary, no domain verbs |
| Former `farming_system.gd` / `inventory_system.gd` | `Deprecated` and removed in R2; recoverable in R1 external snapshot; M3 needs a new ownership contract |
| `game/scripts/gameplay/time_system.gd` / `weather_system.gd` | Deterministic local clock, day transitions and weather schedule |
| `game/scripts/persistence/save_system.gd` / `save_schema.gd` | Strict minimal schema 3, atomic validated envelope/backups at rebaseline-v3.json; protected hearth.json never read/written |
| `game/data/valley.json` | `Deprecated`: no runtime consumer; retained palette reference for 3D bake/source spec |
| Former `game/data/farming.json` | `Deprecated` and removed in R2; legacy item/station definitions are not a runtime input |
| `game/scripts/world/` data/lifecycle modules | R3 typed seed/config, int64 chunk/address, local conversion, surface/connector/tile/chunk data and bounded token lifecycle implemented/tested; isolated generator v1 now exists; renderer adapter, actual rebasing and streaming remain Planned |
| `game/assets/` | Canonical generated-asset registry, versioned style profiles, staging, approved runtime directories, references and previews |
| `game/art/` | `2d/` retains legacy runtime art and its migration manifest; `references/` holds protected sources/provenance; crop atlas and shaders stay at the art root; DR-prefixed 3D sources/exports are retained references, not placed world objects. Production objects must be high-quality 2D pixel art in isometric spatial 2.5D; real-3D energy tools/magic remain the exception. R3 blockout bakes are isolated diagnostics only. |
| `Project_Knowledge/ideas/duskroot-light-isolation/` | Deferred atmosphere, character-atlas and threat ideas; not current implementation |
| `game/tests/` | Production-scene behavior tests |
| `tools/` | CLI engine launcher and fail-on-error check runner |

Future domain/network/persistence boundaries: `Documentation/architecture.md`.
The planned canonical vitals boundary is documented in
`Documentation/domains/player-state/`; no `PlayerVitalsState` runtime module
exists yet.
