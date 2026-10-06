# AI development contract

> **Codex-era document, not maintained since 2026-09-23.** The domain
> documents still use its status vocabulary. Where it conflicts with
> [AGENTS.md](../AGENTS.md), [CLAUDE.md](../CLAUDE.md) or the roadmap
> [alpha-plan.md](alpha-plan.md), those win. Its R0-R4 and M0-M8 steps, the
> clean-world plan, the session rotation and the Sprite-Fusion/PixelLab route
> are retired; the retired documents are in
> [Documentation/archive/](archive/README.md).

For side-view revisions, measure complete near/far arm and leg widths at
homologous bone cross-sections, outline runs, shading/detail pixels and
frame stability. Measure occluded and visible areas separately. Compare gait
phase i against the opposite limb at i+4; compare corresponding strike hands.
Correct masks at their source, retain native sole texels, and require visual
review after metrics pass. Jump torso textures must remain invariant under
translation; every shoulder/hip must share the torso's motion. No belly
scaling or per-frame patch pixels.

Current Default animation work must follow [quality_v5 integration](domains/characters/animation-integration.md):
local source repairs, all-direction visual review, new version, dated backup,
explicit activation, weighted durations and existing-state attack hooks. Never
reapply the superseded legacy no-Punch or nine-frame assumptions.

Animation creation, diagnosis and integration must route through the matching
project-local skill under `.agents/skills/` and the shared contracts in
`docs/animation-pipeline/`. A technical PASS cannot be promoted to visual or
human acceptance. The toolchain is implemented, but adapter coverage remains
bounded as recorded in `docs/animation-pipeline/validation.md` and issue
`ANIM-TOOL-001`.

The clean-world transition is governed by
[the rebaseline plan](archive/rebaseline-clean-world-plan.md). During that transition,
sprite-pixel repairs are out of scope; preserve approved quality_v5 and record
artistic residuals without attempting regeneration.

This contract applies to Codex, Claude and other agents working on Duskroots.
It is mandatory for code, assets, tests, configuration and documentation.

The binding presentation terminology is **2D-sprite-driven spatial 2.5D**.
Visible characters, creatures, buildings, trees, props, terrain, Rift-energy
tools, magic and effects default to sprites, tiles, sheets, decals or masks.
Node3D/world coordinates, logical elevation/depth, semantic terrain,
collision, navigation, lighting, cameras and invisible proxies remain valid
technical infrastructure. Diagnostic 3D comparisons, meshes and bake/reference
inputs are not production alternatives. Sprite Fusion is the target central
production workflow where applicable; the ordered migration plan owns when its
skills, adapter, credentials and asset programmes change.

Long-running Codex work additionally follows the mandatory
[session-rotation protocol](archive/session-rotation-protocol.md). Exactly one task may
write to this non-Git checkout; every successor sets a new explicit Goal and
boots from current repository evidence plus the latest documented handoff.
Never create one session per micro-contract. Rotate at visible slice boundaries,
terminate or truthfully block the old scoped Goal, stop automatic continuation
and archive the old task before releasing the sole new writer. Every 8–10
completed writer sessions, perform the protocol's bounded plan-health audit and
continue the same session's planned slice afterward.

## Before changing anything

1. Read repository instructions and `README.md`.
2. Read `Farming_Game_Master_Prompt.md` and
   `Duskroots_Technical_Design_Paper.md`.
3. Read the roadmap `Documentation/alpha-plan.md` and the matching
   `Documentation/plan/*.md` file (the Sprite-Fusion migration and the
   clean-world plan are archived).
4. Read `Project_Knowledge/project-state/README.md` and the relevant status
   files.
5. Read the affected domain's `README.md`, `current-state.md`,
   `milestones.md` and `known-issues.md`.
6. Check `Documentation/issues/open-issues.md` and the relevant milestone log.
7. Inspect actual call sites, tests, manifests and runtime paths before editing.
8. For phase work, read the preceding phase entries in development, milestone
   and validation logs. Chat history is never the phase handoff source.
9. For R3-M8 architecture work, read
   `Documentation/archive/architecture-v2-migration-matrix.md` and implement only the
   package mapped to the active repository phase. The external v2 package is
   migration input; canonical repository documents remain the execution truth.

## Canonical project invariants

- The species is **Rifthollow** and the internal identifier is `rifthollow`.
  Alternative species terminology must not be introduced into active design or
  architecture documents.
- Quality_v5 directional idle, walk, run, jump, sprint-jump, sleep and separate
  left/right punch states, retained sit poses and the character's 2D body-rift
  glow shader are verified runtime foundations. Preserve their state
  transitions, weighted timing and regression coverage.
- The HQ-v3 HUD framework is implemented with visual health, rift-energy and
  stamina slots. Until authoritative values are wired, document its stat
  binding as `Planned`, not `Implemented`.
- `PlayerVitalsState` is the canonical planned resource contract. Stamina is
  separate from rift energy and governs running, strenuous actions and
  sleep/rest recovery.
- The objective journal and mandatory house-visit route are removed and must
  not be reintroduced through UI, narrative or milestone wording.
- The populated valley, structures, plots, signs and main-world fixture actors
  are `Deprecated`; the target bootstrap world is empty except for a neutral
  collision surface and preserved player/presentation systems.
- The current inventory/bag/shared-storage system is `Deprecated` and must be
  removed across every active layer. A later resource model needs a new ADR and
  may not inherit the legacy slot/stack contract implicitly.
- Old user saves and historical evidence are retained. Schema replacement must
  use a new path/version or explicit non-destructive incompatibility handling.
- The overworld target is deterministic, persistent and practically infinite.
  Streaming, revisit and save/load must not reroll discovered topology.
- World identity uses signed 64-bit-or-wider chunk coordinates plus local cell
  and `surface_id`; global identity may not depend on float32 engine transforms.
- Perlin/noise is an input to hierarchical generation, not a substitute for
  macro regions, routes, surfaces, connectors and semantic terrain.
- The visible target is the binding sprite-driven spatial 2.5D path. Preserve
  the isolated R3 3D comparison and bake/reference evidence for measured
  diagnosis; it cannot become a production alternative. Collision, height and
  other spatial contracts survive the visible-layer migration.
- A rift portal persists. A pending/active dungeon run resumes exactly; after a
  run is closed, the next visit creates a new deterministic complete run.
- R2 still removes the legacy inventory implementation. References to carried
  dungeon resources mean a future M3-owned resource-state contract, never the
  deprecated bag/slot/shared-storage system.

## Before implementation

State the affected domain, milestone, intended behavior, files in scope,
validation strategy and documentation updates. Keep the diff minimal and do
not describe planned work as implemented.

## After implementation

1. Run relevant automated checks, builds and manual checks where possible.
2. Update the affected domain's current state and milestone status.
3. Add a progress entry with date, scope, validation and remaining work.
4. Add or update issue records for failures, blockers and residual risks.
5. Update global project-state files only when the project-wide status changed.
6. Record architecture decisions in the relevant `decisions.md` or ADR.
7. Report changed files, checks, skipped checks and open risks.
8. Perform and document a scoped dead-code audit after each phase. Trace
   definitions, imports/preloads, scene/resources, signals, input actions,
   serialized fields, data and tests before deleting anything.

## Visible-progress and validation budget

- A runtime slice ends in a directly startable scene, visible behaviour,
  reproducible manual path and capture or equivalent runtime evidence.
- Required schemas and contracts are implemented inside that slice; they do
  not become separate autonomous micro-contract sessions.
- Focused checks, diagnosis and one justified rerun have a combined 15-minute
  budget per runtime slice.
- A complete phase gate including diagnosis has a 45-minute budget.
- Run one aggregate regression only at phase completion, shared runtime
  integration or a central save/authority contract change.
- Do not run aggregate regression for documentation/status-only changes or an
  isolated shader-parameter edit.
- At budget expiry, record the outstanding check as `FAIL`, `BLOCKED` or
  `NOT_RUN` and continue. Only a genuine security, save-integrity, startup or
  data-integrity failure stops the overall plan.
- Noncritical visual and combinatorial residue remains an issue; tests are
  never weakened to manufacture a pass.

When implementation and documentation disagree, preserve the observed runtime
truth, mark the unsupported claim `Unknown` or `Planned`, and register the
conflict. Never promote a presentation placeholder to implemented domain state.

## Status vocabulary

- `Implemented`: implemented and validated on the relevant real path.
- `Partially Implemented`: some behavior exists, but acceptance is incomplete.
- `Planned`: specified but not implemented.
- `Blocked`: cannot progress because a documented dependency is missing.
- `Unknown`: not inspected or not validated sufficiently.
- `Deprecated`: retained for compatibility but not the preferred path.

These are the only status values. Issue registers use the same vocabulary;
`Open`, `Resolved`, `Active`, `Done` and similar aliases are not permitted as
status field values.

## Evidence rules

Static inspection, automated checks, builds and live visual/network acceptance
are separate evidence classes. A green local test does not prove multiplayer,
release, target-hardware performance or visual acceptance unless those paths
were actually exercised.

Validation outcomes use only `PASS`, `FAIL`, `NOT_RUN` and `BLOCKED`; future
checks are marked `Planned`. These outcomes do not replace the implementation
status vocabulary. Architecture-v2 work must retain the stable test IDs
`GEN-*`, `SAVE-*`, `HEIGHT-*`, `LIGHT-*`, `ART-*`, `TERRAIN-*`, `DOC-*`,
`DUN-*` and `PERF-*` defined in the migration matrix.

## Energy-tool presentation rule

Rift-energy tools are designed during implementation through the approved
sprite workflow. The agent must create a design record and a visible 2D sprite,
sheet, decal or mask presentation; bounded shaders may supply emission,
distortion and animation. The record must include silhouette, sprite/variant
construction, shader parameters, gameplay verbs, independent spatial
interaction volume, performance budget, accessibility/readability notes and
visual evidence.

## Generated 2D asset rule

All new generated 2D art follows the guarded staging, validation, Godot review,
promotion and activation boundaries in `Documentation/asset-pipeline/README.md`.
The current PixelLab CLI/token wording below describes retained pre-migration
implementation only. Sprite Fusion is the target central workflow where
applicable; items 7–9 own its skill, adapter and secret migration. No provider
output enters active runtime folders directly. Archive contents and registry
paths are untrusted inputs and must pass traversal, schema, PNG, alpha, frame,
direction, FPS, loop and baseline validation.

For future Rifthollow character variants, Sprite Fusion must deliver only
North, South, East and West. The complete normal Idle/South PNG is the canonical
input; approved identity/anatomy references, an explicit body contract and the
single-dome rear-head rule remain mandatory. Diagonal movement remains
normalized and resolves through the documented dominant-axis/last-facing rule.
The retained eight-view PixelLab source set is comparison/provenance evidence,
not a future output requirement. Single-view generation is not evidence of a
successful identity-preserving variant.

Technical validation moves nothing. Human review in the real Godot Asset Lab
must precede manual promotion; activation is a separate explicit action.
Review must verify a continuous rear-head dome and confirm that the selected
body preset is visibly expressed from front, side, three-quarter and rear.
Rejected candidates remain retained for provenance but excluded from runtime.
The legacy manifest and stable IDs remain intact until a usage audit supports a
separate migration decision.

The Asset Lab API-key field must remain blank by default, masked and
non-persistent. A key may be exposed to the local CLI only through the temporary
`PIXELLAB_API_TOKEN` child-process environment; it must be cleared immediately
and must never appear in arguments, status text, captures or project files.

World, prop and item sprites currently have an inherited planning contract in
[`world-asset-production.md`](asset-pipeline/world-asset-production.md)
whose `0/500` count, stable semantic IDs, 25-item batches, first-100 gate and
promotion separation remain migration inputs. GPT Image 2.0 is not target
provider authority; item 18 owns migration to Sprite Fusion. An agent must
never invent a provider model revision, seed or request identifier. The
programme begins only after the applicable production pixel,
projection and renderer contract, runs in reviewable batches of at most 25 and
does not block R4 engineering. Only technically valid, visually reviewed and
explicitly accepted unique semantic registry IDs count toward the minimum 500;
frames, directions, palettes, shader states, duplicates and rejected candidates
do not count.

After the first 100 accepted IDs span all required categories, use the canonical
Skill-Creator workflow to create the project-local `duskroot-world-assets` skill.
The skill must freeze the proven style references, prompts, dimensions,
validators, review gates, registry procedure and failure handling before the
remaining production continues. Do not create that skill from unapproved
candidates or inferred quality. Environmental motion for foliage and plants is
shader-driven and deterministic from stable world addresses; it must not mutate
gameplay, collision, persistence, authority or generator output. Technical QA,
visual review and human acceptance remain separate evidence levels.

## Documentation minimum

Every meaningful change updates the affected domain documentation and adds a
progress or validation entry. A resolved bug additionally needs a cause,
fix, regression test and residual-risk statement. A milestone cannot be
closed with code and tests alone.

## Phase continuation gate

A phase ends only when code, focused validation, whole-project regression,
domain documentation, issue state, milestone state and validation evidence
agree. Before starting the next phase, reread the just-written records and
state its entry conditions. If a check is skipped, name the exact missing
evidence and carry it forward as an issue; never convert absence of evidence
into success.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../Documentation/domains/ui-and-input/typography.md).

## Application-shell execution gate

The [canonical shell specification](domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract)
is documentation integrated in M0. All Settings/bootstrap/adapter/UI/catalogue/
world-load runtime work is `Planned` for post-R4/M2 and requires accepted R4,
including an isolated Settings core. A future early-entry exception requires
explicit user direction and canonical gate update; the existing R3 deferral
does not supply it. Preserve menu design and protected saves, never invent
functional settings or progress. Multiplayer remains M7; hardware/export M8.
Use the existing slice DoD, source-backed issue records and acceptance matrix;
a documentation PASS is not runtime evidence.

## Domain naming rule

Phase labels such as R4 and M4 belong only to milestone/progress mapping and
historical evidence. New classes, runtime files, scenes, APIs, node names, data
contracts and test helpers use domain/responsibility names, never phase prefixes.
Examples: GeneratedWorld, GeneratedWorldScene, ChunkRuntimeCoordinator,
TerrainPresenter and WorldGenerationResultBatch. Frozen historical generator,
save and contract identifiers retain their compatibility; renaming them needs a
separate scoped migration and is not an incidental cleanup.
