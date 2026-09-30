# Open work — 2026-09-30

- A4.5 furnishing still open: furniture batch 2 + the new chest look,
  batches 3–4 and world props (alpha-plan §7.2), final UI art for the
  placeholder icons.
- A4.7 terrain v6 (merged into `main` 2026-09-30 at `c68c8cdc` and closed by
  the user the same day; list in
  [alpha-a47-terrain.md](../../Documentation/progress/alpha-a47-terrain.md#open-state-2026-09-30-ask-when-reached-do-not-decide)):
  digging, mesher speed-up, rock and bare ground, streams and waterfalls,
  mountains/ways up/ledges/landmarks (`d6b4b362`), connected water
  (`eeb117e9`), the phase-end package (generator version 7, streams never
  climb, `test_terrain_v6.gd`, lean `tools/check.py`; `98b7122d`), stone moss
  (`9bb5c66b`), the merge of `main` (`5ac3ebde`) and the water review and
  rework (`de0b88f9`, `12c50c40`) are done. Still open, not decided (carried
  over): ruins as Blender props (mockups first), material warm-up at world
  start, starter reachability for A7.
- Performance: deferred to a final test between the closed Playtest of A9
  and the alpha release (user 2026-09-30: no performance checks during
  development, whether frame rate, edit latency or world start; the 10 s
  start fail-safe stays).
  First measurements, method and levers (shadow atlas and casters, the GL
  timestamp wait, render thread, internal resolution for large windows,
  ground-cover build):
  [performance.md](../../Documentation/progress/performance.md).
- Bug seen 2026-09-30 while measuring (not fixed): after fast hops a queued
  floor job of an evicted chunk gets a freed body (`generated_world.gd`
  floor lambda, `terrain.get(key)==body` with both null) and
  `TerrainPresenter.attach_floor(null)` raises a script error.
- Next (user interviews 2026-09-30, alpha-plan §3.2 / §11; their place
  against A5 is not set in the plan yet): the phase
  **A4.8 Depth and water**, one phase in three parts (user 2026-09-30):
  the water model (digging diverts streams, dug pits fill, no damming;
  deterministic settled state per edit, server-authoritative, plus a 1-2 s
  fill animation), the depth forms on it (gorges, craters and sinkholes,
  mountain lakes, stepped lake beds, depth up to 16 m; spike and captures
  first) and visibility (wider gorges, cutaway); then one package for the
  **magic and ash biomes** (mockups first).
- Then per alpha-plan §11: A5 co-op core, A5.5 map, A4.6 caves, A6, A7
  (includes the creature re-render at the player's texel density), A7.5
  villages and NPCs.
- `tools/check.py` was rebuilt lean at the A4.7 phase end (`98b7122d`:
  import, file audits, `test_terrain_v6.gd`); each later phase adds the
  tests that guard it.

# Open work — 2026-09-23 (historical below)

## Binding next sequence

1. Complete Sprite-Fusion migration item 9 only: configure process-only
   authentication and run the non-generating credits preflight. The item-8
   [adapter](../../tools/sprite_fusion/README.md) is present but has no live
   request, credit, output or provider acceptance evidence.
2. Continue items 10–20 strictly in the canonical
   [clean-world checklist](../../Documentation/rebaseline-clean-world-plan.md),
   one item and one handoff per session.
3. Resume product/R4 work only through those ordered migration gates; do not
   revive the failed technical 3D presentation as a production target.

Item 8 is complete under writer `01a0ca74-f25b-7b90-a26f-9500563734ba`.
The sole item-9 successor and its read-only release condition are recorded in
the latest handoff.

Item 5 is complete: the repository-wide classification records concrete
documentation, runtime/presentation call sites, providers, assets, skills,
adapters, registries, imports and UIDs; item 5 repaired only the active
documentation contradictions in `DOC-04`, `DOC-05`, `DOC-06`, `DOC-10` and
`DOC-13`. The binding
[sprite-driven presentation decision](../../Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
remains architecture documentation only; items 3–5 do not implement the
architecture, change active assets or resolve R3/R4. Item 6 is now complete as
milestone/plan/status mapping only; item 7 has now migrated the existing
character/variant/QA/integration skill contracts and the future world-asset
skill contract without calling providers, implementing the adapter or changing
assets. The legacy eight-view foundation and its executable tools remain
historical/current evidence, not the future production target.
Item 8 adds the offline-first central adapter and verifies the official
endpoint/payload contract; no live request, registry mutation, promotion or
runtime change occurred. The user's 2026-09-23 correction permits the
provider's complete eight-view `direction-set` batch, retains all eight raw
outputs in staging and selects only reviewed N/S/E/W for later integration.
The active `quality_v5` eight-direction package remains unchanged current-state
evidence. Diagonal files may be removed only after later zero-reference proof
and a verified external backup; item 6 performs neither operation.

The former R4 visible-slice task left opt-in source but no accepted runtime
checkpoint: Focus 1 terminated, Focus 2 failed 5/117, Graphics 1 failed 9/138
and the aggregate was not run. Its final source is frozen as migration input in
the [2026-09-20 baseline](../../Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).
Carry noncritical failures after the 15/45-minute budgets. Track `ENTITY-001`,
`ENTITY-002`, `MOB-001`, `MOB-002`, `QA-009` and `ANIM-MOOS-001` in the central
issue register.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Current pending work only. Historical completed/removed work moved to
[history](history/2026-09-12/README.md); phase order remains the canonical
[clean-world plan](../../Documentation/rebaseline-clean-world-plan.md).

## R3 qualification — Partially Implemented

R0/R1/R2 are Implemented. R3 typed data and diagnostic fixtures exist, but
production renderer and camera acceptance remain open:

The user has deferred further checker-pixel diagnosis and the separate
Compatibility receiver qualification. These remain presentation/release gates,
not blockers for independently authorized R4 data engineering. Do not resume
pixel probes/backend repetitions/threshold experiments in this path.
[Decision and R4 entry/exit](../../Documentation/rebaseline/R3-render-deferral-R4-data-entry.md).
[Measured cause and uncertainty](../../Documentation/rebaseline/R3-checker-cause-isolation.md).

- Resolve or explicitly decide the configured Compatibility receiver failures;
  Mobile/Forward+ diagnostic PASS is not a production backend switch.
- Integrate the explicit raster candidate with preserved smooth follow/zoom,
  lighting, shadows, post-process, subtle curve and origin-rebase phase.
- Define local curve focus ownership, far picking/authority conversion and
  wide-foundation behavior. Keep the near field flat and the horizon subtle;
  never introduce a finite planet radius or global-distance deformation.
- Qualify combined multi-surfaces/connectors, caster/receiver behavior and
  production pixel art. Do not close full ART-03 from isolated probes.

Evidence: [backend](../../Documentation/rebaseline/R3-render-backend-decision.md),
[curve](../../Documentation/rebaseline/R3-curve-presentation.md).
The [code-quality audit](../../Documentation/audits/2026-09-12-code-quality.md)
also tracks promotion, validation, persistence and evidence-runner risks.
Findings are not fixes or new release acceptance.

## R4 world generation — Partially Implemented

The checkout now also contains the unaccepted opt-in `GeneratedWorldScene`
technical slice. Its nine-chunk graphical attempt reached `READY` and captured
two frames, but nine exact visible/collision assertions failed; the recorded
correction has no subsequent focused, graphical or aggregate evidence. Normal
startup still uses `BootstrapWorld`. Preserve the source and failures until
migration item 19 replaces only the visible presentation layer while retaining
the data, admission, lifecycle and collision contracts.

Hierarchy, sample-edge classification, regular-cell connectivity, bounded
incidence, leaf membership, two-/four-patch composition, adjacency and single-/two-start minimum-hop queries and bounded assignment counts exist.
MacroRegion-v1 now maps validated ground addresses/chunks to existing 256-cell
lattice descriptors, with full generator provenance and explicit domain clipping.
RegionDescriptor-v1 is implemented and focused-tested as a pure64-cell child with
complete parent snapshot, I-bound identity/P-bound key and valid-domain clipping.
The necessary single aggregate passed; this package ends at its terminal checkpoint.
The bounded Chunk-Streaming Target Plan v1 is implemented and focused-tested:
exact12-field input/config provenance and required/request/retain/evict keys,
existing world/ChunkCoord model, clipped Chebyshev neighborhoods, hysteresis
and strict resident plus final-target capacity. Pure data; no runtime attachment.
The necessary full regression passed; this package ends at its terminal checkpoint.
Chunk-Request-Transitionplan v1 is implemented with focused PASS, preserving
both complete sources and deriving declarative resolved/keep/cancel/new/deferred.
Its one necessary aggregate passed; this package ends at its terminal checkpoint.
Transition itself remains non-chainable. The separately accepted Ledger-v1 now
supplies immutable ongoing DATA snapshots with focused and aggregate PASS.
Worker execution, admission, completion authority and production streaming remain
Planned. Any serialized or persisted trust boundary needs a separate contract.
Request Envelope-v1 is implemented with Focused2 and sole aggregate PASS.
It binds started-only tickets to generator identity without execution. Coordinator
superseded the isolated Result-Batch micro-successor before creation in favor of
one coherent visible-world Vertical-Slice: generation -> validated results ->
existing ChunkManager/WorldRoot -> visible terrain -> player spawn/readiness.
Data contracts are internal parts, not separate autonomous session endpoints.
Read-only Decision Point before Goal/files/tests must define runtime/admission/
budgets/threading/rendering/spawn/tests/performance/rollback. No content/assets/
inventory/save/multiplayer/Shell menu/incidental WORLD-008 fix or R3 overtesting.
WORLD-008 correction remains Planned; Freeze18 applies to that successor.
[Envelope and next scope](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).
[Transition contract](../../Documentation/rebaseline/R4-chunk-request-transition-plan-v1.md).
[Streaming plan and evidence](../../Documentation/rebaseline/R4-chunk-streaming-plan-v1.md).

The contour-statistics chain has ended. No R3 graphics or Shell runtime.
[Accepted MacroRegion contract and next package](../../Documentation/rebaseline/R4-macroregion-v1-decision.md).

Implement deterministic hierarchical semantic generation from stable integer
addresses: macroregions, regions, corridors/features, surfaces and semantic
tiles. Noise is an environmental input, not the sole world architecture.
Organic terrain must avoid accidental stair-step tile geometry. Add bounded
streaming, persistence deltas and origin-rebasing with explicit lifecycle,
seam/traversal, negative-coordinate and repeatability evidence.

The current neutral bootstrap is not generated terrain. R4 must not silently
reintroduce inventory or placed world population. Phase logs, affected docs,
regression checks and usage-based dead-code audit are mandatory.

An isolated work copy may prepare R4 repair/verification in parallel with the
chronological migration only when it does not write this shared non-Git
checkout, canonical documentation, active assets/runtime or checkpoints.
Integration and status changes remain serialized and evidence-based. Such a
continuation starts from the recorded failures and first verifies the
post-Graphics-1 correction; it must not reactivate the old task as complete.

## Product and content — Planned except partial M0/M1 foundations

- M0: Rifthollow history/cultures, moon/stars/rifts vocabulary and discovery-led
  narrative within the EarthBound boundary.
- M1: PlayerVitalsState, health/rift-energy/stamina rules and HUD binding,
  progression and the first sprite-/sheet-/decal-based Rift-energy tool.
  Animation hooks are active; gameplay damage/resource rules are not.
- M2 onward: persistent practically infinite overworld; stable RiftPortal and
  exact pending/active DungeonRun resume, then a new complete run after every
  closed visit with idempotent claims.
- M3 onward: separately specified resource/building/crafting systems, not the
  removed inventory/farming model.
- M4: revalidate the separate Moosling candidate, then integrate only under the
  [friendly-companion contract](../../Documentation/domains/characters/moosling-integration-contract.md).
  Candidate hashes do not establish live approval. Other actors need category
  contracts, spawn/streaming/persistence and domain behavior.
- M7: actual multi-process/peer authority, host/join/reconnect and hostile-input
  acceptance. Existing localhost tests are not co-op release proof.
- M8: target-hardware profiling, accessibility/localization/audio, licensing,
  export presets/templates, signing and release qualification.

After accepted R4, local-world selection needs immutable WorldDescriptor and
a separate protected catalogue. PixelPlanets preview provenance/license/version
and renderer cost remain unverified; it is presentation only, not a planet
simulation. Server catalogue/host/join stays M7.

## Art gates and preservation

World-art production remains Planned, 0/500 accepted unique semantic IDs.
After accepted R3, first 100 across batches of at most 25 require technical,
visual and explicit human acceptance before creating the reproduction skill.
Exact Sprite Fusion capabilities, provider/model/operation identity and credit
state are `Unknown`; item 18 still owns operational world-provider migration.
[Canonical asset contract](../../Documentation/asset-pipeline/world-asset-production.md).

Visible world assets, Rift tools and magic are 2D sprites/assets, sheets,
decals or masks in spatial 2.5D. No visible real-3D exception or speculative
placement of old GLBs is authorized. Invisible technical spatial proxies remain
allowed; foliage shaders must stay visual-only.

Preserve active quality_v5 art/source, player movement/input, body-rift shader,
HQ-v3 HUD and user saves. Further PixelLab body generation is paused; animation
pixel corrections are user-managed and require the named guarded workflow.
Historical prompts, test fixtures and rejected candidates confer no permission.

## Rifthollow part rebuild — Partially Implemented, gates failed

The replacement part-authoring request and prior 4347-file candidate are preserved in
[the rebuild checkpoint](../../artifacts/rifthollow-rebuild-20260912-v3/README.md).
South/East/North have 14-part drafts each, not accepted drawings. Native neutral
comparisons fail; motion/exposure and negative controls are not run. A separate
v4 raster/ownership-mask experiment is rejected because zero neutral differences
do not establish complete hidden anatomy. No new regular animation batch or
production resource replacement is authorized by these results. The subsequently
user-identified original pixel sprite is recorded as raster/material evidence; its
other directional designs differ from the new turnaround. Continue from the checkpoint
and preserve the distinction between new design references and old pixel-style sources.

## Application shell — Planned

M0 specification is integrated; all runtime begins after accepted R4 in the
post-R4/M2 follow-up, including Settings core. No early exception is authorized.
Settings/store -> real input/display/audio adapters -> existing-menu Settings UI
-> bootstrap/application state -> local catalogue -> bounded world readiness.
M7 owns multiplayer; M8 target hardware/export. The active R4 component package
above is unchanged. [Ordered slices and DoD](../../Documentation/domains/ui-and-input/decisions.md#ordered-implementation-slices).
UI-008/UI-009 remain unimplemented; DOC-APP-001 retains engine-version uncertainty.
