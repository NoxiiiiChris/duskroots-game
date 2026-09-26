# Open issues and blockers

## Alpha A1–A3 reconciliation — 2026-09-26

The binding plan is `Documentation/alpha-plan.md` (A1–A3 merged into
`main`). Several register rows below predate it; their current state (no
ID is closed here, the user owns acceptance):

- `PLAYER-001` / `UI-004`: `PlayerVitalsState` exists and persists per
  player; the HUD binds health, rift energy and stamina from it
  (`duskroot_hud.gd` refresh). Status in practice: **Implemented**
  (test_hud, test_session_state); balance stays open.
- `RPG-001`: the rift tool (A2) with Shape/Dissolve/Fight, energy costs
  and the matter memory (A3) exist; energy tree and element abilities
  are A6. **Partially Implemented**.
- `ENTITY-001` / `ENTITY-002`: `Entity`, `PlayerEntity` (level, XP,
  element) exist (test_entity_foundation). **Implemented** for the Alpha
  scope.
- `MOB-001` / `MOB-002`: Moosling (Blender rebuild, `ba99f42b`) and
  Slime v3 run in the world (test_moosling_companion, test_slime_combat).
  Catching is A7.
- `INVENTORY-001`: the resource-ownership ADR asked for is
  `domains/persistence/adr-resource-ownership.md` (A3); test_no_inventory
  still passes.
- Open from A1–A3: A1 flood mouth still shows the natural beach edge
  ("sand bar", user to judge); A2 Element/Bind modes are locked
  placeholders (A6/A7); A3 Ancient trace props wait for their art (Meshy
  prompt `Documentation/prompts/meshy-ancient-trace-props.md`) and the
  trace interaction question (dissolvable / E line / scenery).
- Suite baseline: see the validation log entry of 2026-09-26 (30/30).

## R4 technical-slice reconciliation — 2026-09-20

No new issue ID is needed: this is current evidence for `WORLD-001`,
`WORLD-005` and `QA-004`. The former R4 writer left an opt-in nine-chunk
technical scene and source integration. Independent oracle/import checks pass,
but Focus 1 terminated, Focus 2 failed 5/117 checks, Graphics 1 failed 9/138
checks and the planned aggregate never ran. The source correction recorded
after Graphics 1 has no subsequent execution evidence. Normal startup remains
`BootstrapWorld`; neither the captures nor `READY` runtime JSON establish R4,
M2, traversal, visual or production acceptance. Preserve the exact checkpoint
and frozen hashes from the
[2026-09-20 migration baseline](../rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).

Item 4 has completed the evidence-backed
[repository classification](../rebaseline/sprite-fusion-migration-inventory-2026-09-20.md)
with concrete call sites, imports and UIDs, but fixes no runtime issue and
changes no issue status. Item 5 subsequently repairs the classified active
core/domain documentation contradictions without changing runtime/provider/
asset state or any issue status. Item 6 now maps the migration into existing
M0–M8, R4 and W0–W3 plan/status surfaces as documentation only and changes no
  issue status. Item 7 migrated the relevant skill contracts. Item 8 added an
  offline-first central adapter without a live provider, runtime or asset
  operation; item 9 is the sole next action.
  `ANIM-TOOL-001`, `ART-011` and `QA-006` retain their current statuses. Item 19 still owns
replacement of the visible presentation layer; deterministic data, admission,
lifecycle and invisible collision remain separate preservation contracts.
The accepted future runtime directional target is four cardinal outputs
(`N/S/E/W`), with normalized diagonal movement and stable cardinal facing.
The official provider batch may contain eight retained raw outputs; only
visually identified cardinal views are later integration candidates. Existing
`quality_v5` eight-direction files are preserved current-state evidence; no
  runtime mapping, regeneration or deletion occurs in item 7. An isolated R4
repair/verification work copy may proceed without concurrent writes to this
checkout or its canonical surfaces, but integration/status remains serialized
and its first evidence step is the unrerun post-Graphics-1 correction.

## Entity and Mob foundation — 2026-09-12

### ENTITY-001

- Date: 2026-09-12
- Domain: entities
- Status: `Planned`
- Severity: P1
- Expected: serializable Entity base, component/archetype registry, level/XP,
  elements, factions, lifecycle, spawning, sleeping and persistence contracts.
- Actual: `game/scripts/entities/entity.gd` holds the full contract record
  (validation, XP curve, components, sleep/wake, persistence form);
  `element_matrix.gd` and `faction_matrix.gd` are versioned data. Regression:
  `game/tests/test_entity_foundation.gd`.
- Cause/current knowledge: architecture is now specified; implementation follows
  accepted visible R4 inside consumer-owned vertical slices.
- Workaround: do not describe player or isolated creature adapters as Entities.
- Affected milestones: M1, M3, M4, M6, M7.
- Fix: implement the canonical Entity contract without deep node inheritance.
- Regression: schema/bounds, deterministic identity, component activation,
  sleep/restore, persistence and authority negatives.
- Remaining risk: duplicate identity, state drift and cross-domain coupling.

### ENTITY-002

- Date: 2026-09-12
- Domain: entities, player-state, UI/input, persistence
- Status: `Planned`
- Severity: P1
- Expected: PlayerEntity with level, XP, element, faction, revision and vitals;
  element drives persistent accent palette and HUD.
- Actual: `PlayerEntity` (world-scoped, `player:<id>`) persists in save schema 6
  (`rebaseline-v6.json`; v5/v4/v3 import read-only). New game asks for one of
  six base elements; element drives crack/glow colour, rift light, subtle
  particles and the HUD accent (level + XP bar). XP has no gameplay source
  yet (M4/M6); the development panel grants +100 XP for testing.
- Cause/current knowledge: no player Entity/save contract is implemented.
- Workaround: preserve black body, glow and HUD; never infer element from colour.
- Affected milestones: M1 and post-R4 character setup.
- Fix: add world-scoped PlayerEntity through a new versioned save boundary.
- Regression: colour-element-save-HUD roundtrip and invalid palette/evolution.
- Remaining risk: save incompatibility and presentation becoming authority.

### MOB-001

- Date: 2026-09-12
- Domain: entities, characters, world-generation, persistence
- Status: `Implemented — user review pending` (2026-09-24)
- Severity: P1
- Expected: friendly M4 Moosling with deterministic spawn, navigation, trust,
  taming, one active companion and exploration/farm-help/healing talents.
- Actual: user-accepted Moosling-v3 Idle/Walk package exists but is not imported
  or integrated into the main world.
- Workaround: keep package immutable; do not place it in R4 bootstrap.
- Affected milestone: M4; M7 later owns network authority.
- Fix: integrate after shared mob foundation and accepted M4 surfaces.
- Regression: spawn/load order, paths, flee, trust, ownership, unload/restore.
- Remaining risk: duplicate companions and invalid-surface restoration.

### MOB-002

- Date: 2026-09-12
- Domain: entities, magic-and-combat, characters
- Status: `Implemented — user review pending` (2026-09-24)
- Severity: P1
- Expected: first hostile M6 Slime with nine elements, three sizes, perception,
  leash, telegraphed jump, active hit window, death and respawn-point cooldown.
- Actual: user-accepted Slime-v2 presentation/`SlimeMotion` exists only in an
  isolated path; no AI, damage authority or main-world spawn exists.
- Workaround: preserve assets and keep presentation outside game-state authority.
- Affected milestone: M6; M7 later owns network authority.
- Fix: integrate through the common Entity/Mob components, initially no loot.
- Regression: 27 deterministic variants, sensors/leash, hit window, death,
  cooldown, no loot and no inventory path.
- Remaining risk: collider/size imbalance and duplicate damage.

### QA-009

- Date: 2026-09-12
- Domain: testing-and-performance, process
- Status: `Partially Implemented`
- Severity: P1
- Expected: visible slices, 15-minute focused and 45-minute phase budgets, with
  aggregate regression only at real gates.
- Actual: documentation contract is updated; operational compliance has not yet
  been demonstrated by the next R4 runtime slice.
- Workaround: stop noncritical checks at budget and carry honest outcomes.
- Affected milestones: R4 and M0–M8.
- Fix: apply the contract beginning with the active R4 visible-world task.
- Regression: audit elapsed test time, aggregate trigger and visible evidence.
- Remaining risk: orchestration/test work again displaces playable progress.

### ANIM-MOOS-001

- Date: 2026-09-12
- Domain: entities, characters
- Status: `Blocked`
- Severity: P2
- Expected: dedicated reviewed Moosling K.O. animation before visible K.O.
- Actual: accepted v3 package contains Idle and Walk only.
- Workaround: disable visible K.O.; use flee/recovery flows that do not fake it.
- Affected milestone: M4 presentation only.
- Fix: user-authorized future animation production and normal integration gate.
- Regression: clip hash/import/playback and state-transition review.
- Remaining risk: none for Idle/Walk/taming; only K.O. readability.

## WORLD-008 — Config numeric type inconsistency

Status: `Planned` correction; current rejection is verified existing behavior.
WorldGenerationConfig.valid starts with an INT/FLOAT guard for cell_metres,
but membership in its typed float array rejects Integer1/2/4. Diagnostic2
confirms floats1.0/2.0/4.0 accepted and valid StreamingPlans, integers rejected.
This batch slice preserves existing Config and all14 frozen contracts; do not
silently widen the API or normalize the previous identity encoding. Three new
negative fixtures retain observed rejection. A future coordinator-approved
contract decision is needed; no existing R4 acceptance result changes.
[Exact attempts](../rebaseline/R4-chunk-request-batch-plan-v1.md).


Streaming-plan v1 capacity/world-binding/edge decisions resolved before source.
Its isolated data checks do not close WORLD-001/004/005, QA-004 or production
streaming/performance/persistence. New test-oracle float encoding and numeric-world
fixture errors corrected; both failed focus attempts remain in the
[contract evidence](../rebaseline/R4-chunk-streaming-plan-v1.md).

Region-v1 identity decision resolved: I binds factory identity; P binds concrete
region key. Ground64-cell mapping is focused-tested with full parent snapshots;
whole regression passed. Existing WORLD/QA statuses unchanged.

MacroRegion-v1 decision is resolved by coordinator: existing 256-cell lattice,
full-generator provenance, ground-only input and partial-edge clipping.
WORLD-001/004/005 and QA-004 remain at their existing status; no persistence or
production capability is closed by this isolated mapping.

WORLD-001/005 and QA-004 remain Partially Implemented.
2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../rebaseline/R4-chunk-generation-request-envelope-v1.md).

## User-authorized visual-risk deferral — 2026-09-12

ART-009 / QA-004 remain Partially Implemented. Preserve four reproducible
checker boundary changes and 24 separate Compatibility receiver errors as
unaccepted production/release risks. Checker classification is measured;
precise upstream GPU rounding remains Unknown. Further pixel diagnosis is
stopped, without a repair or weakened tolerance. This does not block the
independent R4 pure-data generator package explicitly authorized in
[the decision](../rebaseline/R3-render-deferral-R4-data-entry.md).
[532-check backend attempts, retained failures and preservation](../rebaseline/R3-checker-cause-isolation.md).


## R3 combined raster failure — 2026-09-12

ART-009 / QA-004 remains `Partially Implemented`. New shared curve/raster probe:
Forward+ and Compatibility each 136 checks / 3 failures; full Forward+ 558 /
same 3. Four checker pixels exceed the fixed tolerance; exact cause Unknown.
Keep the failing samples/thresholds and isolate camera/projection versus checker
interpolation. No production fix or acceptance. The existing 24 Compatibility
receiver failures remain independently open.
[Evidence, reproduction and next work](../rebaseline/R3-combined-curve-raster.md).

## Source-quality review — 2026-09-12

Successor final combined check PASS: 27 Python and 6,149 Godot checks, exit 0.
The final-check gap is closed; CQ-02–08 and R3 qualification remain open.
Fresh complete subtle-profile Compatibility: 422 checks / the same 24 receiver
failures, no additional errors; Forward+ 422 PASS. ART-009/QA-004 stay partial.
[Fresh evidence](../rebaseline/R3-successor-qualification-2026-09-12.md).

[GPT-5.6 Sol audit](../audits/2026-09-12-code-quality.md): eight source-backed
findings; CQ-01 local recoverable publication is now Implemented with
[fault/retry evidence](../asset-pipeline/promotion-recovery.md). Remaining remediation
is Planned. The original highest priority was recoverable/idempotent asset
promotion; reviewer attribution, registry ownership/type guards, save-generation
failure semantics and graphical evidence ownership follow. These are static
findings, not fresh failure-injection outcomes. Soak registration is an explicit
coverage gap; partial RenderSpike setup affects only the diagnostic. No bulk
dead-code deletion or Enterprise/release approval. CQ labels are local to the
audit, not new architecture acceptance IDs.

## Planned world-asset production gates

ART-011 (`Planned`, P1, art-and-presentation): implement the
[world-asset programme](../asset-pipeline/world-asset-production.md) only after
item 18 migrates its provider workflow to Sprite Fusion and accepted R3
projection/pixel/renderer contracts exist. At least 500 distinct accepted IDs;
first 100 with explicit human acceptance before Skill-Creator creates the
reproduction skill. No generation, promotion or production acceptance yet.
Provider availability is `Unknown`, not a confirmed blocker. R4 remains
independent and content-free; item 3 grants no visible real-3D exception.

QA-006 (`Planned`, P1, testing-and-performance): fresh inventory, provenance,
unique counting, per-class raster QA, duplicate/style drift, visual review,
shader isolation, performance and promotion/rollback evidence are `NOT_RUN`.
Next action is contract/validator preparation after the R3 gate, followed by
small reviewed batches; completion requires actual consumer-path validation.

## Existing cross-domain register

| ID | Domain | Severity | Status | Summary | Next action |
|---|---|---|---|---|---|
| CONCEPT-001 | narrative-and-cultures | P1 | Partially Implemented | Rifthollow name is fixed; cultures and detailed history are not final | Complete M0 content pass |
| PLAYER-001 | player-state | P1 | Planned | `PlayerVitalsState`, stamina consumption/recovery and private snapshot persistence are specified but absent | Implement and negatively test M1 vitals boundary |
| RPG-001 | rift-energy | P1 | Planned | New rift-energy and real-time RPG systems do not exist in runtime | Implement M1 contracts and prototype |
| WORLD-001 | world-generation | P1 | Partially Implemented | Isolated data and an unaccepted opt-in nine-chunk prototype exist; persistent outer world, streaming and accepted production presentation are absent | Complete the ordered migration and R4/M2 presentation contracts |
| DUNGEON-001 | rift-dungeons | P1 | Planned | Persistent portals and recurring deterministic dungeon runs are not implemented | Implement M5 portal/run lifecycle |
| NET-001 | multiplayer | P1 | Partially Implemented | Existing ENet work is not multiplayer acceptance for the new design | Complete M7 authority and reconnect tests |
| ART-004 | art-and-presentation | P3 | Planned | An optional future generated body variant is not approved; active quality_v5 remains the runtime baseline | User-managed art decision; do not block the Codex Goal or spend externally without authorization |
| ANIM-TOOL-001 | characters/testing | P2 | Partially Implemented | Item 7 migrated the skill contracts; item 8 added an offline-first Sprite-Fusion adapter, but no new candidate QA or live provider evidence exists | Extend per requested clip only after its later authorized step; require fresh technical, visual, human and live Godot evidence before integration |
| UI-004 | ui-and-input/player-state | P1 | Partially Implemented | Three resource slots are rendered, but their values are placeholders and the stamina slot retains a legacy internal node name | Bind authoritative vitals and rename the node during source implementation |
| WORLD-003 | world-generation/world-building | P1 | Implemented | R1 removed populated constructors/fixtures; neutral collision surface passes full gate | Preserve through R3–R4 |
| INVENTORY-001 | ui/farming/persistence/networking | P1 | Implemented | R2 removed legacy source/UI/input/data/save/transport paths; aggregate/graphics pass | New M3 resource-ownership ADR, no legacy revival |
| SAVE-003 | persistence | P1 | Implemented | Minimal strict schema 3, new path, old-save protection and negative tests pass | Add stable-address persistence in R4 |
| QA-002 | testing-and-performance | P1 | Implemented | R0–R2 absence, traversal, preservation, new-save and graphical regressions pass | Keep through R3–R4 |
| QA-007 | testing-and-performance | P2 | Implemented | Lost one-shot test input diagnosed via telemetry; owned holds recover each physics tick, with eight release controls and a recovered external interruption | Preserve [evidence](../rebaseline/R3-curve-presentation.md) and keep production input unchanged |
| WORLD-005 | world-generation/world-building | P1 | Partially Implemented | R3 typed contracts pass; the opt-in runtime slice has failed checks and resolver/rebase/streaming plus sprite-driven presentation acceptance remain open | Preserve data contracts and complete ordered R4/M2 migration |
| WORLD-007 | world-generation/persistence/ui-and-input | P1 | Planned | No seed-only local-world catalogue, immutable `WorldDescriptor` or preview-card evidence exists | Implement only after R4; preserve legacy/rebaseline saves |
| ART-009 | art-and-presentation | P1 | Partially Implemented | Isolated raster/curve/caster probes exist; fresh results and failed attempts are recorded in R3 evidence; Compatibility receiver failure remains | Complete production camera/effects/curve/performance and backend qualification |
| ART-010 | art-and-presentation | P2 | Planned | PixelPlanets preview provenance, pinned commit, project-renderer import/compile and cost evidence are absent | Review before post-R4 preview use |
| NET-004 | multiplayer/ui-and-input | P1 | Planned | Server catalogue/preview metadata and connection authority contract do not exist | Define and validate in M7; no pre-M7 connection UI |
| QA-004 | testing-and-performance | P1 | Partially Implemented | GEN-02, ramp/interaction and bounded LIGHT-02/03/04 cases have evidence; other mapped gates remain open or failing | Extend and log mapped tests at their actual evidence level |
| ENTITY-001 | entities | P1 | Planned | Shared Entity/component/archetype system is absent | Implement inside post-R4 consumer slices |
| ENTITY-002 | entities/player-state | P1 | Planned | Player lacks Entity, level, XP and persistent element | Implement M1/player setup boundary |
| MOB-001 | entities/characters/world-generation | P1 | Planned | Accepted Moosling-v3 is not integrated as the friendly M4 Entity | Integrate after M4 mob foundation; K.O. remains separate blocker |
| MOB-002 | entities/magic-and-combat | P1 | Planned | Accepted Slime-v2 is not integrated as the first hostile M6 Entity | Integrate after combat/vitals authority |
| QA-009 | testing-and-performance | P1 | Partially Implemented | The interrupted R4 task retained bounded attempts but did not reach an accepted gate; migration now limits every milestone cut to two targeted completion checks | Enforce the migration test rule at each chronological item |
| ANIM-MOOS-001 | entities/characters | P2 | Blocked | Dedicated Moosling K.O. clip is absent | Block only visible K.O.; do not block M4 Idle/Walk integration |
| RELEASE-001 | testing-and-performance | P0 | Unknown | Target hardware, export and release acceptance remain unknown | Complete M8 QA |

The existing local farming foundation has additional legacy open work in
`Project_Knowledge/project-state/03-open-work.md`.

## Architecture-v2 implementation gaps

### WORLD-005

- Date: 2026-09-11
- Affected domain: world-generation, world-building, persistence
- Milestone: R3-R4 / M2-M4
- Status: `Partially Implemented`
- Severity: P1
- Reproduction: inspect `game/scripts/world/` and `test_world_substrate.gd`;
  typed address/surface/connector data exists, but no terrain renderer/resolver
  or origin-rebase service exists.
- Expected: signed stable addresses, correct negative floor division,
  deterministic surfaces/connectors and local engine transforms.
- Actual: neutral WorldRoot owns tested empty config/address/lifecycle; 186
  focused assertions PASS. Generation, renderer comparison and rebasing remain open.
- Current knowledge: v2 contracts are consolidated in the migration matrix.
- Workaround: keep the world local and do not claim infinite-world support.
- Affected milestones: R3, R4, M2, M3, M4.
- Fix: implement in mapped phases after preservation and cleanup gates.
- Regression test: `GEN-01..05`, `HEIGHT-01..03`, applicable `SAVE-*`.
- Remaining risk: topology drift, precision loss and invalid traversal.

### WORLD-007

- Date: 2026-09-11
- Affected domain: world-generation, persistence, ui-and-input,
  art-and-presentation, multiplayer
- Milestone: post-R4 local catalogue; M7 server contract
- Status: `Planned`
- Severity: P1
- Reproduction: no `WorldDescriptor`, local-world catalogue, seed-selection UI
  or preview shader exists in runtime.
- Expected: an immutable, versioned world identity with validated seed and an
  isolated deterministic preview; protected saves remain inaccessible to its
  create/load/delete paths.
- Actual: one schema-3 rebaseline save path exists; it is not a catalogue and
  has no descriptor or preview contract in runtime.
- Current knowledge: PixelPlanets has not been selected at a fixed commit,
  imported or tested in the project renderer.
- Workaround: retain the current single-session menu and do not claim world
  selection or multiplayer availability.
- Affected milestones: R4, post-R4 local selection, M7, M8.
- Fix: implement only after R4 with descriptor validation and persistence
  boundaries; add server metadata only with M7 authority.
- Regression test: seed immutability, invalid seed, atomic catalogue operation,
  protected-save preservation, preview isolation/determinism, UI focus/scale,
  shader compile/cost and M7 authority tests.
- Remaining risk: incompatible worlds, destructive path resolution, preview
  resource pressure and misleading multiplayer UI.

### ART-009

- Date: 2026-09-11
- Affected domain: art-and-presentation, world-generation
- Milestone: R3 / M2
- Status: `Partially Implemented`
- Severity: P1
- Reproduction: run the isolated spike with explicit `gl_compatibility`; 24
  light/height pixel probes fail. The same 118 checks pass under `forward_plus`.
- Expected: correct sprite receiver shadows and full interaction, visual and
  performance evidence before production backend acceptance.
- Actual: Compatibility's vertex-stage shadow coordinates do not follow the
  fragment position map. Production still uses its empty bootstrap; the
  diagnostic Forward+ run is not a production switch.
- Current knowledge: world objects, tools, magic and effects default to 2D
  sprites/assets; Blender is migration/reference input only. Any true visible
  3D use requires a later concrete documented technical exception.
- Workaround: isolated CLI qualification; never conceal failure with visible
  3D objects or disabled shadows. [Evidence](../rebaseline/R3-render-backend-decision.md).
- Affected milestones: R3, M2, M4, M8.
- Fix: execute the exact vertical slice in the migration matrix.
- Regression test: `LIGHT-01..04`, `ART-01..03`, `TERRAIN-01..08`, `PERF-*`.
- Remaining risk: depth, picking, bridge clearance and offscreen shadows.

### ART-011

- Date: 2026-09-11
- Affected domain: art-and-presentation, world-generation, world-building,
  farming, rift-energy, magic-and-combat, UI/input
- Milestone: Asset W0-W3; consumer milestones M2-M6 and M8
- Status: `Planned`
- Severity: P1
- Reproduction: inspect the asset registry and programme evidence; no freshly
  accepted world-object ID exists for this programme and its provider workflow
  has not yet been migrated to Sprite Fusion.
- Expected: at least 500 technically valid, visually reviewed and explicitly
  accepted unique semantic IDs, produced in batches of at most 25; the first
  100 cross-category IDs create the reproducible skill baseline.
- Actual: the contract and taxonomy exist, but generation, acceptance, skill
  creation, promotion and runtime activation are `NOT_RUN`; count is 0/500.
- Cause or current knowledge: the binding presentation architecture is decided,
  but item 18 still owns migration of the inherited GPT Image 2.0 contract to
  Sprite Fusion. Production also waits for the accepted R3 pixel/projection/
  renderer contract and must not block R4.
- Workaround: use explicit diagnostic placeholders or already approved assets
  while continuing content-free world engineering.
- Affected milestones: R3, R4, Asset W0-W3, M2-M6, M8.
- Fix: complete migration item 18, then execute the bounded generation/review/
  promotion workflow through the updated canonical contract.
- Regression test: provenance/schema/hash checks, raster/pivot/palette/alpha
  checks, near-duplicate/style-drift audit, native/nearest-neighbour and real-
  Godot day/night review, registry rollback and consumer-path validation.
- Remaining risk: quota gaming, provider drift/cost, inconsistent style,
  accidental runtime activation and broken Godot UID/import references.

### QA-006

- Date: 2026-09-11
- Affected domain: testing-and-performance and every world-asset consumer
- Milestone: Asset W0-W3 and M8
- Status: `Planned`
- Severity: P1
- Reproduction: no programme-specific inventory, provenance, duplicate, pixel,
  shader-isolation, GPU-cost or promotion/rollback report exists.
- Expected: every candidate batch has separated technical, visual and human
  evidence, and every counted ID is independently auditable.
- Actual: all production checks are `NOT_RUN`; existing renderer and character-
  animation checks do not prove world-asset quality.
- Cause or current knowledge: validators and shader profiles cannot be frozen
  until R3 accepts the production presentation contract and real batches exist.
- Workaround: keep all future output in immutable staging and count nothing
  without the complete evidence chain.
- Affected milestones: R3, Asset W0-W3, M2-M6, M8.
- Fix: implement class-calibrated validators, reports and Godot review harnesses
  with W0/W1; freeze them into the skill only after 100 accepted IDs.
- Regression test: malformed provenance/path/PNG rejection, duplicate and near-
  duplicate rejection, integer-scale render tests, shader reduced-motion and
  stable-address phase tests, performance budget and atomic rollback.
- Remaining risk: automated metrics may miss visual defects; explicit human
  acceptance remains mandatory and cannot be inferred from a technical PASS.

### QA-004

- Date: 2026-09-11
- Affected domain: testing-and-performance and all architecture-v2 consumers
- Milestone: R3-M8
- Status: `Partially Implemented`
- Severity: P1
- Reproduction: the acceptance matrix now has GEN-02/HEIGHT-03 evidence and
  explicit Compatibility HEIGHT-01/LIGHT-01 failures; other scenarios remain open.
- Expected: each mapped case records `PASS`, `FAIL`, `NOT_RUN` or `BLOCKED` at
  the correct evidence level.
- Actual: typed substrate, continuous player traversal and backend-scoped
  pixel tests exist; they do not prove generation/persistence/full lighting.
- Current knowledge: green headless checks cannot prove the failing GPU path.
- Workaround: do not promote milestones from document presence.
- Affected milestones: R3-R4, M2-M8.
- Fix: implement tests with their owning feature and log every result.
- Regression test: `DOC-01..04` consistency gate plus mapped suites.
- Remaining risk: false completion if static and runtime evidence are conflated.

## MOB-001

- Date: 2026-09-11
- Affected domain: characters, art-and-presentation, world-generation,
  testing-and-performance
- Milestone: M4, preserving friendly_animal/player_companion identity
- Status: `Planned`
- Severity: P1
- Reproduction: inspect the separate task
  `01a08cb9-77ff-79b0-b43b-3b33a21db9d9`; no verified active runtime mob
  integration exists in the current project state.
- Expected: verified animation candidate, stable entity ID, deterministic spawn
  and biome rules, navigation/collision, streaming, save/load and duplicate-
  spawn protection; combat only where the combat contract exists.
- Actual: fresh technical QA PASS for Idle/Walk; all 2,835 export and 128
  historical reviewed-frame hashes verified in an isolated snapshot. Fresh
  visual/playback, independent assembly-evidence gates and runtime remain open.
- Current knowledge: exact source-task conversation and attachment read;
  [candidate and planned entity contract](../domains/characters/moosling-integration-contract.md)
  preserves friendly companion role and records all hashes and evidence limits.
- Workaround: keep the Moosling out of the R1 clean bootstrap and do not add a
  static fixture.
- Affected milestones: R1, R3, M4, M6, M7 and M8.
- Fix: revalidate through the existing animation importer/registry, then add the
  owning mob contract at the earliest valid milestone.
- Regression test: playback/state mapping, deterministic spawn, navigation,
  unload/reload, save/load, authority/duplicate-spawn and graphical capture.
- Remaining risk: incomplete animation evidence, premature world coupling and
  accidental invention of combat behavior.

## ANIM-TOOL-001

- Date: 2026-09-10
- Affected domain: characters, art-and-presentation, testing
- Milestone: animation tooling; preservation support for R0/M1
- Status: `Partially Implemented`
- Severity: P2
- Reproduction: compare `docs/animation-pipeline/validation.md` with the full
  active clip matrix. Only selected production adapters and sampled playback
  were newly exercised.
- Expected: each requested clip/direction has current technical, visual and
  live Godot evidence before an authorized integration.
- Actual: four skills and 10 focused unit tests validate; the historical
  55-link/723-hash PASS was superseded by R0 (581 missing files, one scene
  hash mismatch). East/South Idle reconstruction is byte-identical and bounded East-Walk/
  North-Jump paths work. Other adapters, full stride, all-direction Fighting
  and new live Godot acceptance remain unproven by this tool run.
- Current knowledge: the active quality_v5 runtime has separate broader motion
  evidence; tool validation must not be conflated with asset approval.
- Workaround: preserve quality_v5 and do not regenerate sprites during R0-R4.
- Fix: extend and validate adapters only when a separately scoped animation
  task requires them.
- Regression test: focused technical QA plus native/NN/playback review and real
  Godot state/input tests for every changed clip/direction.
- Remaining risk: automated metrics cannot replace human visual judgment.

## PLAYER-001

- Date: 2026-09-08
- Affected domain: player-state, persistence, multiplayer, UI and input
- Milestone: M1
- Status: `Planned`
- Severity: P1
- Reproduction: inspect `duskroot_world.gd`, `save_schema.gd`, `player.gd` and
  `duskroot_hud.gd`; no vitals fields or stamina transitions exist.
- Expected: authority-owned bounded health/rift-energy/stamina state with
  revision, persistence and HUD projection.
- Actual: running selects speed directly; HUD values are static presentation.
- Current knowledge: the technical/data contract is documented, implementation
  has not started.
- Workaround: none; do not treat visual bars as gameplay state.
- Fix: implement the player-state service, schema migration, action integration
  and tests.
- Regression test: finite bounds, atomic costs, zero-stamina fallback, delayed
  recovery, sleep/rest restoration, save/load and reconnect.
- Remaining risk: balance values and network ownership require later acceptance.

## UI-004

- Date: 2026-09-08
- Affected domain: UI and input; player-state
- Milestone: M1 HUD integration
- Status: `Partially Implemented`
- Severity: P1
- Reproduction: launch the HUD or inspect `duskroot_hud.gd`; three bars render,
  but fixed fill values are configured and the third node uses a legacy name.
- Expected: health, rift-energy and stamina bars project authoritative vitals.
- Actual: the visual framework works; values are placeholders.
- Current knowledge: no vitals source exists to bind.
- Workaround: retain the presentation without claiming functional stat values.
- Fix: implement `PlayerVitalsState`, bind snapshots and rename the internal node.
- Regression test: authoritative values, clamp behavior, update propagation,
  zero/full/critical states and modal visibility.
- Remaining risk: accessibility and final balancing remain separate M8 work.

## WORLD-003

- Date: 2026-09-10
- Affected domain: world-generation, world-building, art/presentation
- Milestone: R1/M2
- Status: `Implemented`
- Severity: P1
- Reproduction: historical R0 capture contains the populated scene; current
  R1 composition is `app.gd -> world/world_root.gd`.
- Expected: a clean collision-bearing world containing the preserved player,
  HUD and presentation only.
- Actual: R1 removes constructors/placements and rejects invisible station
  actions. Both game and Asset Lab now use neutral surfaces.
- Current knowledge: focused source/tree, movement and graphical clean-world
  checks pass; full phase gate is tracked in [R1 handoff](../rebaseline/R1-clean-shell.md).
- Workaround: no production fixture mode is retained.
- Fix: R1 implementation and full preservation gate pass; see the R1 handoff.
- Regression test: forbidden scene-node/category scan plus graphical clean-world
  capture and preserved player/HUD motion suite.
- Remaining risk: R2 inventory/schema-2 removal and R3 multi-surface replacement remain separate.

## INVENTORY-001

- Date: 2026-09-10
- Affected domain: UI/input, farming, player-state, persistence, networking
- Milestone: R2/M3
- Status: `Implemented` for R2 removal; new M3 resource domain `Planned`
- Severity: P1
- Reproduction: search active scripts/data/tests for `inventory`, `bag`,
  `storage`, `deposit`, `withdraw`, stack/slot fields and the `inventory` action.
- Expected: none of the current inventory implementation exists after R2.
- Actual: legacy UI, world/farming rules, transport fields, schema fields,
  input and data were removed; new-contract tests replace obsolete assertions.
- Current knowledge: hiding the modal would leave active state and authority
  paths, so removal must be cross-layer and atomic.
- Workaround: none; do not extend or polish the deprecated inventory.
- Fix: R2 complete; [gate and evidence](../rebaseline/R2-no-inventory.md).
- Regression test: repository forbidden-reference audit, runtime input/UI
  absence, save round trip and old-save non-destruction.
- Remaining risk: legacy farming cannot remain functional without a newly
  designed resource model.

## Application-shell findings — 2026-09-12

Owner: UI/input with persistence, presentation and testing.
M0 specification integrated; all runtime remediation remains post-R4/M2.
Evidence is static source inspection, not executed failure reproduction.
Existing UI-002 covers rebinding, UI-007/WORLD-007/SAVE-005 cover catalogue,
CQ-03 covers backup-generation transactions. No duplicate acceptance IDs.

### UI-008

- Date: 2026-09-12. Domain: UI/input, persistence, art-and-presentation.
- Milestone: post-R4/M2. Status: `Planned`. Severity: P1.
- Reproduction: inspect app._ready, input_bindings.gd, project.godot and runtime
  Settings/audio/display consumers. No central services/store exist; world and
  player are constructed before menu release.
- Expected: versioned Settings truth, real adapters and settings-first bootstrap.
- Actual/cause: synchronous prototype composition and fixed input defaults;
  development tuning controls are not user settings.
- Workaround: preserve current shell; do not expose unsupported Settings UI.
- Next action: accepted R4 then execute the
  [dependent slices](../domains/ui-and-input/decisions.md#ordered-implementation-slices).
- Regression: startup/config/apply/adapter cases in the
  [test matrix](../../Tests/README.md#application-shell-acceptance), NOT_RUN.
- Remaining risk: unknown device, latency and failure behavior until tested.

### UI-009

- Date: 2026-09-12. Domain: UI/input and persistence.
- Milestone: post-R4/M2. Status: `Planned`. Severity: P2.
- Reproduction: trace app.show_menu -> start_session/load_session and
  DuskrootSession._process; search readers of save_status and request_id.
- Expected: truthful Continue/load action, visible errors, explicit simulation
  policy and unique load identity before any asynchronous integration.
- Actual: Continue Duskroot calls start_session; separate load button exists.
  save_status has no visible consumer; current load is synchronous and resets
  spawn. Session.request_id is not load cancellation. Menu locks controls while
  the clock still ticks. Punch is restricted to mouse events (UI-002 dependency).
- Cause: local-session flow has no application-state/load transaction contract.
- Workaround: use the explicit load action for the existing schema-3 path;
  do not infer a successful load from a button label or silent failure. No new
  asynchronous path or gameplay release may depend on these booleans alone.
- Next action: preserve design, implement visible result handling and documented
  transition/pause policy; remap input dispatch under UI-002 before claiming support.
- Regression: failed title load, real keyboard/controller punch, held modal input,
  cancel A/load B/late A, menu clock policy and repeated cycles; NOT_RUN.
- Remaining risk: source findings are uncorrected; no runtime UX proof.

### DOC-APP-001

- Date: 2026-09-12. Domain: testing/documentation, UI/input.
- Milestone: post-R4/M2 and M8. Status: `Partially Implemented`. Severity: P2.
- Reproduction: compare persistence README, Tests/README historical sections,
  architecture menu-pause assumption, README engine claim and project.godot.
- Expected: exact source paths, evidence-scoped tests and qualified engine API.
- Actual/cause: persistence schema path corrected to gameplay/save_schema.gd;
  pre-R1/R2 Valley/Inventory/M3–M5 multiplayer checklist now explicitly historical
  and superseded by M7; menu-lock/continuing-clock description corrected.
  Docs still identify Godot 4.5.2 while config.features declares 4.6.
- Workaround: do not upgrade the engine or assume API/platform behavior from the
  feature string; preserve project config and existing renderer.
- Next action: qualify actual binary version, supported runtime APIs and export
  template compatibility when runtime checks are authorized.
- Regression: static link/terminology checks for corrected docs; binary/API/
  device/export qualification NOT_RUN.
- Remaining risk: actual engine-version compatibility `Unknown`; documentation
  consistency is not runtime acceptance.
