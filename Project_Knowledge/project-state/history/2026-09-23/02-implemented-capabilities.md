(Moved here from `Project_Knowledge/project-state/02-implemented-capabilities.md` on 2026-09-30 when the plan was restructured; a Codex-era page, not maintained since 2026-09-23 and not binding. The current state is in [`00-current-state.md`](../../00-current-state.md) and the roadmap [alpha-plan.md](../../../../Documentation/alpha-plan.md).)

# Implemented capabilities — 2026-09-12

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Only active capabilities and implemented diagnostic foundations belong here.
For test dates/counts use [validation](../../06-validation-status.md); for superseded
inventory/valley/asset-era prose use [history](../2026-09-12/README.md).

## Production shell — Implemented

- `main.tscn -> presentation/app.gd -> WorldRoot`: empty neutral collision
  surface, original player, smooth isometric follow/zoom, title/menu,
  post-process and flashlight. No main-world non-player fixtures.
- `duskroot_default` resolves the locally integrated quality_v5 sequences:
  eight directions of idle/walk/run/jump/sprint_jump/sleep and both punch hands;
  retained one-frame sit poses. Weighted timings, grounded landing and
  one accepted click per alternating strike are active. This is animation/input,
  not health/damage or complete RPG combat.
- Material-free base sprite plus synchronized night-only 2D body-rift glow.
  The [animation integration contract](../../../../Documentation/domains/characters/animation-integration.md)
  owns provenance and rollback; current reference-register failure is separate.
- HQ-v3 transparent native-pixel HUD, corner placement, fluid visual slots,
  shared physical UI sizing and idle/hover fades. Stats/name are placeholders;
  time/coordinates/facing are live. Rubik screen UI and Pixelify Sans lore/world
  typography remain binding. [UI contract](../../../../Documentation/domains/ui-and-input/quality-v3.md).
- Minimal local time/weather/session; schema-3 validation, checksum, verified
  temporary writes and backup recovery. Protected legacy paths are not opened.
  [R2 excision and save boundary](../../../../Documentation/archive/rebaseline/R2-no-inventory.md).

## Development tooling — Implemented with explicit limits

The registry/loader, staging validator, offline/live PixelLab adapter and
standalone Asset Lab exist. The active default has local quality_v5 approval;
the rejected generated v1 body is still rejected. Other retained legacy
records/art are provenance, not evidence of world placement. No corrected v2
live promotion is claimed and no new generation is authorized by this page.

Four local animation skills and guarded candidate tooling exist. Their earlier
723-hash register PASS is superseded by the R0 FAIL (581 missing files and one
main-scene mismatch). Do not infer all-clip approval from tooling tests.

The reusable foundation-gated animation architecture is implemented in
`tools/animation_pipeline/idle.py`. It requires a promoted, human-approved
foundation with valid provenance hashes before generating a candidate, derives
frame count from its motion plan, and records pixel provenance and deterministic
QA. The preserved `duskroot_default` eight-direction `idle` v3 candidate is
marked `IDLE_CLIP_REPAIR_REQUIRED`; the new isolated repair candidate under
`artifacts/animation-candidates/duskroot-default-idle-20260913-v4-r6/` contains
13 frames per direction (starting pose plus 12 phases), machine QA `PASS`,
visual review `REVIEW`, human review `PENDING`, and no authorized Godot
integration. Active art, imports, runtime PNGs, UIDs and the promoted foundation
were not changed.

Asset promotion now has a local recovery journal/lock and verified retry tests;
reviewer attribution and mutable registry returns still have
[source-review findings](../../../../Documentation/audits/2026-09-12-code-quality.md);
this pipeline has no blanket production-safety approval. Blender/material
validation belongs to dated reference evidence, not current visible-3D
production authorization.

## R3 diagnostic foundation — Partially Implemented

Strict WorldSeed/config/ChunkCoord/WorldAddress, surfaces/connectors,
semantic TileDescriptor/WorldChunkState, local coordinate conversion and
bounded ChunkManager lifecycle are implemented and tested. Production generation integration,
streaming scheduler and origin-rebase orchestration remain Planned.

WorldMutationIntent/WorldInteractionState and real camera/floor/sight tests
cover bounded addressed interaction, level/range/tool/revision checks and
actor-scoped replay. Normal player input, persistence and networking have no
production adapter to this diagnostic.

Opt-in render fixtures compare reference geometry with mandatory visible
2D/spatial-2.5D presentation; depth/lighting/casters/roof visibility, explicit
raster sampling and subtle curve profiles have bounded evidence. They do not
activate the renderer, camera snapping or curvature in normal startup.
[Substrate](../../../../Documentation/archive/rebaseline/R3-world-substrate.md),
[renderer](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md),
[curve](../../../../Documentation/archive/rebaseline/R3-curve-presentation.md).

## Not active

Deprecated and removed by R1/R2: populated valley/signs/plots, NPC/animal/mob
test placements, inventory/shared-storage UI and state, farming and shared
sleep readiness. Retained sprites, tool/sleep animation contracts and the
isolated ENet protocol-2 test foundation are not dead merely because later
gameplay consumers are Planned. No co-op, infinite-world or release acceptance.
