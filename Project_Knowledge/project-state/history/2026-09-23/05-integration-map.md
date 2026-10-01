(Moved here from `Project_Knowledge/project-state/05-integration-map.md` on 2026-09-30 when the plan was restructured; a Codex-era page, not maintained since 2026-09-23 and not binding. The current state is in [`00-current-state.md`](../../00-current-state.md) and the roadmap [alpha-plan.md](../../../../Documentation/alpha-plan.md).)

# Integration map — 2026-09-12

## Planned Entity flow

`WorldSeed + spawn identity -> EntityRegistry -> Entity/components -> runtime
node -> presentation shader/animation`; changed state flows through a new
versioned persistence boundary. PlayerEntity additionally projects vitals,
level and element into HUD. Moosling consumes this flow in M4; Slime adds combat
components in M6; M7 adds host authority without redesigning local identity.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Isolated edge: test_chunk_generation_request_envelope -> Envelope -> public
Ledger/Streaming/Batch/Config/Seed/Coord/WorldContract and Generator.create/identity.
No new generate call, worker or production consumer.

Isolated edge: test_chunk_request_ledger -> Ledger -> public Batch/Streaming/
Config/Coord/WorldContract. Ledger tests alone use Transition as the first-advance
reference. No foreign private API, Manager or production edge.

Isolated edge: `test_chunk_request_transition_plan.gd -> ChunkRequestTransitionPlan
-> public BatchPlan / StreamingPlan / Config / ChunkCoord / WorldContract`.
Full source reconstruction and deep snapshots, no private foreign API or manager
consumer. Transition is not accepted as previous input and owns no ongoing ledger.


Isolated edge: `test_chunk_request_batch_plan.gd -> ChunkRequestBatchPlan ->
ChunkStreamingPlan` public valid/as_data/create and Config/ChunkCoord/WorldContract.
No private source API, external wire input, manager calls or production consumer.


Isolated edge: `test_chunk_streaming_plan.gd -> ChunkStreamingPlan ->
WorldGenerationConfig/ChunkCoord/WorldContract`. Existing Manager key convention
is reused without importing/calling ChunkManager or any lifecycle/production API.

Isolated edge: `test_region_descriptor.gd -> RegionDescriptor -> MacroRegionDescriptor`
public factories/validation/output, canonical Generator.REGION_CELLS and
WorldSeed.domain_hash. No private parent API, sample, contour or production edge.

Isolated edge: `test_macro_region_descriptor.gd -> MacroRegionDescriptor ->
WorldAddress/ChunkCoord + HierarchicalWorldGenerator.identity + WorldSeed.domain_hash`.
No generator sample, contour query, chunk generation or production consumer.

Isolated edge: `test_terrain_contour_two_start_counts.gd -> TerrainContourTwoStartCounts
-> TwoStart.query` exactly once, then frozen complete Incidence._exact before
counting. Entire source query preserved; no new graph or production edge.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-contour-two-start-counts-v1.md).

Isolated edge: `test_terrain_contour_two_start.gd -> TerrainContourTwoStart
-> Adjacency.index` exactly once plus full frozen `_exact` comparison.
Same16 cells; direct adjacency only, no production or travel attachment.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-two-start-v1.md).

New isolated edge: `test_terrain_contour_hop_distance.gd -> TerrainContourHopDistance
-> Adjacency.index` exactly once plus complete `_exact` source comparison.
Maximum16 existing cells; no new samples or production/world/travel attachment.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-hop-distance-v1.md).

New isolated edge: `test_terrain_contour_adjacency.gd -> TerrainContourAdjacency
-> FourPatch.compose` exactly once; max16 supplied cell validation. Complete
source retained; no new samples, geometry or production attachment.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-adjacency-v1.md).

New isolated edge: `test_terrain_contour_four_patch.gd -> TerrainContourFourPatch
-> Composition.compose` exactly twice; max 16 supplied cell validation.
Separate context reads supplied levels and address validity, never enlarged
assembly or new samples. No production attachment.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-four-patch-v1.md).

New isolated edge: `test_terrain_contour_composition.gd -> TerrainContourComposition
-> Components.membership` exactly twice; Incidence._context reads supplied levels
only for the separate composed view. No eight-cell assemble or neighbor query.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-composition-v1.md).

New isolated edge: `test_terrain_contour_components.gd -> TerrainContourComponents
-> TerrainContourIncidence.assemble` for exactly one supplied patch, at most four
existing cell calls. No neighbor sampling or production attachment.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-components-v1.md).

New isolated edge: `test_terrain_contour_incidence.gd -> TerrainContourIncidence
-> TerrainContourConnectivity.cell` for at most four supplied cell addresses.
No neighbor halo, chunk generation or production attachment.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-incidence-v1.md).

New isolated edge: `test_terrain_contour_connectivity.gd ->
TerrainContourConnectivity -> TerrainContourData.cell/classify_heights`.
No production consumer; segment endpoint keys reuse the frozen source envelope.
[Contract](../../../../Documentation/archive/rebaseline/R4-contour-connectivity-v1.md).

New isolated chain: `test_terrain_contour_data.gd -> TerrainContourData ->
HierarchicalWorldGenerator.sample/border -> WorldAddress/TileDescriptor data`.
No attachment to existing generated chunks or production consumers.
[Contract](../../../../Documentation/archive/rebaseline/R4-terrain-contours-v1.md).

New tested edge: `test_hierarchical_world_generator.gd -> HierarchicalWorldGenerator
-> WorldSeed/config/WorldAddress -> WorldChunkState/Surface/TileDescriptor`.
There is no production, renderer, save or ChunkManager attachment edge.
[Contract and evidence](../../../../Documentation/archive/rebaseline/R4-hierarchical-data-v1.md).

Current source-backed boundaries; historical integrations are in
[the archive](../2026-09-12/README.md). No diagram edge implies acceptance.

## Active runtime — Implemented

`main.tscn -> presentation/app.gd -> WorldRoot + player + camera + HUD + menu`.

The app also owns post-process, flashlight and Animation Lab. WorldRoot is the
empty bounded bootstrap and holds R3 configuration/lifecycle data; it does not
run a world generator. Smooth follow/zoom is unchanged.

`app -> DuskrootSession -> DuskrootWorld / time / weather -> SaveSystem -> schema 3`.

The current save is `user://duskroot/saves/rebaseline-v3.json`; protected
`hearth.json` and its generations have no read/migration/write edge.
Per-file atomic replacement/verified backups are not a multi-file transaction;
[audit](../../../../Documentation/audits/2026-09-12-code-quality.md).

`app input -> player -> asset_loader / sprite_animation_system -> quality_v5 PNGs`.

Existing scene/registry IDs own directional movement, grounded jumps and
alternating punch clips. Source parts remain outside imports via .gdignore.
[Character mapping](../../../../Documentation/domains/characters/animation-integration.md).
HUD uses the active HQ-v3 components, not the old unreferenced
`duskroot_hud_frame.gd` decoration. PlayerVitalsState binding remains Planned.

## Isolated engineering paths — Partially Implemented

`R3 tests -> WorldSeed/config/WorldAddress -> surfaces/connectors/semantic data`
and `tests -> ChunkManager lifecycle`: strict data foundations, no generator,
production streaming or rebase owner.

`render tests -> RenderSpike -> reference_3d / spatial_2d`, with isolated
WorldInteractionState, WorldPixelProjection and CurvePresentationSystem probes.
No edge connects these presentation candidates to normal app startup, player
save/network state or production camera settings. Configured Compatibility
remains unchanged and fails its known receiver gate.

Protocol-2 DuskrootTransport is an isolated ENet foundation exercised over
localhost. No production host/join service, multi-process co-op or account
service is integrated.

## Development assets — Implemented tooling, qualified limits

`explicit developer action -> PixelLab CLI -> staging -> validation/review
-> registry/runtime files -> Godot loader`.

Godot gameplay does not contact PixelLab. Live generation requires confirmation;
the Asset Lab token is masked, temporary and not a process argument. The v1
generated candidate was rejected; v2 live correction is unverified.
Promotion now uses a local journal/stage/registry-commit/receipt protocol with
failure/retry tests. Reviewer/cache weaknesses remain
[open audit findings](../../../../Documentation/audits/2026-09-12-code-quality.md);
this is not an atomic multi-file or authenticated human-approval transaction.

Blender sources, old GLBs/materials and reference bakes are development inputs.
Direct .blend import is disabled. Reference validation is not authorization to
place visible 3D models in production.

## Future edges — Planned

- WorldSeed -> hierarchical semantic generator -> surfaces/connectors ->
  tile resolver -> visible 2D pixel-art presenter; stable integer WorldAddress
  survives origin rebasing. Invisible spatial collision/shadow proxies and
  real-3D Rift tools/magic remain explicit exceptions.
- RiftPortal -> atomic DungeonRun reservation -> exact active-run persistence
  -> closed claim ledger -> next visit index/new complete run.
- Post-R4 WorldDescriptor -> immutable local catalogue -> load/create and
  presentation-only seed preview; M7 adds a server-descriptor handshake.
- Accepted R3 -> verified world-art staging -> technical/visual/human acceptance
  -> semantic registry; first 100 accepted IDs gate the production skill,
  total at least 500. Deterministic foliage phase affects rendering only.

Removed R1/R2 edges: app-to-valley/showcase placements, inventory/storage,
farming presenter/state, shared sleep, item-icon gameplay adapters and schema-2
save/transport payloads. Source art/legacy registry records remain provenance,
not active placements or resources.

## Application-shell target edge — Planned

Settings model/store (separate from SaveSchema and generator config) -> real
input/display/audio adapters -> existing-menu Settings UI -> app bootstrap/state
-> selected WorldDescriptor -> accepted R4 chunk/persistence readiness ->
gameplay control. Every runtime edge waits for accepted R4; no autoload or new
root was introduced. Current startup remains synchronous and world load remains
absent. [Ownership and safeguards](../../../../Documentation/domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
