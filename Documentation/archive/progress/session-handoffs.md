# Session handoffs

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Append-only operational handoffs for controlled Codex task rotation. Canonical
status remains under `Project_Knowledge/project-state/`; this file records what
a successor must verify before continuing.

## 2026-09-23 — Sprite-Fusion migration item 8

SESSION HANDOFF

Completed:
- Chronological item 8 adds one central dry-run-first development adapter at
  `tools/sprite_fusion/`. It uses the official `POST /generate` payload/SSE
  contract and reuses local safe-ID, atomic JSON and PNG checks. The default
  dry run makes no provider call or file write. Live execution is code only;
  it was not invoked. Item 9 is the sole `NEXT`.

Changed:
- The adapter refuses the provider's eight-view `direction-set`; Duskroots
  N/S/E/W candidates must be separately planned/reviewed `edit` requests.
  A live response would stage under `artifacts/sprite-fusion/candidates/`,
  outside active Godot assets. It does not write the registry or promote art.
- Current-state, open-work, risk, issue, milestone, validation and progress
  routes now distinguish this local code from unverified provider access,
  output, visual QA, human approval and runtime acceptance.

Removed:
- Nothing. Active `duskroot_default`/`quality_v5` eight-direction assets,
  registry, imports/UIDs, normal `BootstrapWorld`, R4 data/admission/lifecycle/
  streaming/collision/save contracts and their failed evidence remain intact.

Current state:
- Items 1–8 complete; item 9 only is next. R0–R2 remain `Implemented`,
  R3/R4 `Partially Implemented`; M0/M1 remain `Partially Implemented`, M2–M8
  and W0–W3 `Planned` at 0/500. No generated or promoted candidate exists.
- Writer: `01a0ca74-f25b-7b90-a26f-9500563734ba`. No item-9 task was
  created before this writer's final, as the latest delegation requires.
  The shared non-Git checkout remains single-writer; isolated R4 repair cannot
  write shared files or canonical records concurrently.

Known blocker:
- No blocker for item-9 access configuration. Provider account/key/credits,
  live SSE/output behavior and four-cardinal visual consistency are unverified.
  The old eight-view importer/validator/promotion cannot accept four-view
  candidates unchanged; later candidate integration must retain all QA,
  approval, exact-hash, external-backup, promotion and rollback gates.

Tests used:
- Focused offline check 1 `PASS`: real complete South PNG hash matched the
  frozen baseline, `edit` dry-run planned North, and eight-view operation was
  rejected. No provider/API request ran.
- Scoped check 2 `PASS`: adapter syntax, single provider write path, 20-item
  chronology, status routes, selected frozen files and both full `quality_v5`
  trees agree. Its first attempt used a wrong source-tree path in the harness;
  correction and rerun passed. No Godot, import, graphics, aggregate or
  external paid API test ran.

Next chronological item:
- Item 9 only: process-only `SPRITE_FUSION_API_KEY` authentication and a
  non-generating credits preflight, recording a blocker if unavailable. No
  asset generation or runtime integration is authorized by item 8.

Read first in next session:
- `AGENTS.md`, `Documentation/sprite-fusion-migration.md`,
  `Documentation/rebaseline-clean-world-plan.md`, both 2026-09-20 baseline/
  inventory documents, this handoff, `tools/sprite_fusion/README.md`, and the
  item-8 final answer.

## 2026-09-22 — Sprite-Fusion migration item 7

SESSION HANDOFF

Completed:
- Chronological item 7 migrated the four existing character/variant/QA/
  integration skill entrypoints and the shared animation contract/templates to
  a complete-reference, four-cardinal Sprite-Fusion target. The future
  `duskroot-world-assets` contract is recorded in the existing W0–W3 programme;
  that skill remains absent until W2's first 100 accepted semantic IDs.

Changed:
- New direction-dependent output is North, South, East and West; movement stays
  diagonally normalized with stable dominant-axis/last-facing presentation.
  Static world art has no automatic directions. Each animated clip/object/effect
  retains its own motion-derived frame count, timing, phases and loop; explicit
  user counts win. Technical QA, individual visual review, human approval,
  hashes, external backup, authorized promotion and selective rollback remain
  separate gates.
- Existing eight-view Foundation/config/scripts/schemas and active
  `duskroot_default`/`quality_v5` are preserved. Their historical approval does
  not approve new Sprite-Fusion candidates. No duplicate roadmap was created.

Removed:
- Nothing. No active asset, registry, Godot runtime, import, UID, save, R4
  source, provider code or historical artifact was removed or changed.

Current state:
- Migration items 1–7 are complete; item 8 is the sole next chronological item.
  R0–R2 remain `Implemented`, R3/R4 `Partially Implemented`; M0/M1 remain
  `Partially Implemented`, M2–M8 and W0–W3 `Planned` at 0/500.
- Normal startup remains `BootstrapWorld`; the opt-in nine-chunk R4 prototype
  retains Focus 2's 5/117 and Graphics 1's 9/138 failures and lacks a rerun
  after correction and an aggregate. Isolated R4 repair may not write this
  shared checkout or canonical records concurrently; integration is serial.
- Writer: `01a0c4be-9e63-70e3-ac5c-5f68dc0c89d4`.
- Sole local Farming successor: `01a0ca74-f25b-7b90-a26f-9500563734ba`,
  “Duskroot Sprite-Fusion-Migration Punkt 8”. It remains read-only until this
  writer publishes final.

Known blocker:
- None for item-8 planning and dry-run-first adapter implementation. Actual
  official provider capabilities/model/operation identity, credit state and
  usable account access remain unverified. The item-7 skill contract does not
  authorize a provider call, paid generation or item-9 secret configuration.

Tests used:
- Check 1 `PASS`: four Skill frontmatters and two JSON templates parse and the
  four-cardinal/legacy gates are present. `quick_validate.py` was unavailable
  due to missing Python `yaml`; Ruby YAML/JSON supplied equivalent checks.
- Check 2 `PASS`: 20-item chronology, 11 status routes, 383 local links,
  14 baseline hashes, both `quality_v5` trees, reference register, three
  complete South inputs and unique script UIDs agree. A case-sensitive
  harness anchor and one missing explicit validation NEXT sentence were
  corrected before the targeted rerun.
- No Godot, import, graphics, aggregate, provider or external API run.

Next chronological item:
- Item 8 only: implement one central dry-run-first `tools/sprite_fusion/`
  adapter after verifying current official capability and endpoint contracts;
  reuse only needed provider-independent import, validation, registry and
  promotion logic. Do not begin item 9 auth/credits or later asset/runtime work.

Read first in next session:
- `AGENTS.md`
- `Documentation/sprite-fusion-migration.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- `Documentation/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md`
- this latest handoff entry and the final answer of the item-7 writer
- `.agents/skills/duskroot-*`, `docs/animation-pipeline/standard.md` and
  `Documentation/asset-pipeline/world-asset-production.md`

## 2026-09-21 — Sprite-Fusion migration item 6

SESSION HANDOFF

Completed:
- Chronological item 6: mapped the accepted Sprite-Fusion target into the
  existing M0–M8, R4 and W0–W3 plan/status surfaces without adding a roadmap
  or replacing their technical contracts.
- Recorded the binding future four-cardinal (`N/S/E/W`) presentation contract,
  normalized diagonal movement and stable dominant-axis/last-facing rule.
- Recorded the user-approved isolated R4 repair/verification boundary without
  authorizing concurrent shared-checkout writes or status promotion.

Changed:
- Synchronized current state, open work, risks, issue overview/register,
  global/domain milestones, validation/progress routes and existing core
  architecture/design surfaces.
- Mapped visible sprite/tile/sheet/decal/mask presentation onto preserved R4
  data/admission/lifecycle/streaming/collision/save/acceptance and M0–M8
  ownership. W0–W3 remain 0/500 with item 18 owning provider migration.
- Classified existing `quality_v5`, Moosling and retained PixelLab
  eight-direction facts as current/historical evidence rather than future
  direction requirements.

Removed:
- Nothing. No runtime/source, provider, skill, adapter, asset, registry,
  import, UID, save, historical snapshot or checkpoint was removed, renamed,
  regenerated, promoted, activated or otherwise implemented.

Current state:
- Migration items 1–6 are complete; item 7 is the sole next chronological
  item. Items 8–20 remain later work.
- R0/R1/R2 remain `Implemented`; R3/R4 remain `Partially Implemented`.
  M0/M1 remain `Partially Implemented`; M2–M8 and W0–W3 remain `Planned`.
- Normal startup remains `BootstrapWorld`. The opt-in nine-chunk R4 prototype
  retains Focus 2's 5/117 and Graphics 1's 9/138 failures; the post-graphics
  correction and aggregate remain unrun, so no runtime/visual acceptance is
  claimed.
- Future directional visible output is only North, South, East and West.
  Diagonal movement remains normalized; active `quality_v5` diagonal clips
  stay unchanged until separately authorized migration, zero-reference proof
  and verified external backup.
- An isolated R4 work copy may prepare repair/verification, but it cannot write
  this checkout or canonical records; serialized integration starts by
  verifying the post-Graphics-1 correction and cannot revive the old task as
  complete.
- Current writer: `01a0c4a7-e5f5-78f3-955f-4e25c7416420`.
- Sole successor: `01a0c4be-9e63-70e3-ac5c-5f68dc0c89d4`, “Duskroot Sprite-Fusion-Migration
  Punkt 7”. It must remain read-only until this predecessor publishes final.

Known blocker:
- None for documentation-only item 7. Actual Sprite Fusion capability,
  provider/model/operation identity and credit state remain `Unknown`; item 7
  must not call the provider or begin item 8 adapter/runtime/asset work.

Tests used:
- Check 1 `PASS`: exact 20-item chronology, unchanged milestone/technical
  boundaries, four-cardinal future target, preserved active eight-direction
  evidence and isolated R4 continuation boundary agree.
- Check 2 `PASS`: exactly one item-6 entry exists in every required progress,
  validation and handoff surface; routers/statuses agree. Registry,
  active/source `quality_v5`, reference register, three complete South inputs,
  13 technical-slice sources and six associated UIDs match the frozen baseline.
- Neither check failed or required a rerun.
- Godot, `tools/check.py`, import, graphics, aggregate/regression, Sprite
  Fusion, PixelLab and every other external/paid API operation were not run.

Next chronological item:
- Item 7 only: migrate the relevant character, variant and world-asset skill
  contracts to the approved Sprite-Fusion/four-cardinal workflow while
  retaining QA, review, backup, promotion and rollback gates. Do not call a
  provider, implement the item-8 adapter, alter active assets/runtime or begin
  later items.

Read first in next session:
- `AGENTS.md`
- `Documentation/sprite-fusion-migration.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- `Documentation/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md`
- this latest handoff entry
- `Documentation/architecture.md`
- `Documentation/README.md` and
  `Project_Knowledge/project-state/README.md`
- the project-local `.agents/skills/duskroot-*` contracts and their shared
  `docs/animation-pipeline/` standard, read-only until predecessor final.

## 2026-09-20 — Sprite-Fusion migration item 5

SESSION HANDOFF

Completed:
- Chronological item 5: repaired the active core/domain contradictions
  classified as `DOC-04`, `DOC-05`, `DOC-06`, `DOC-10` and `DOC-13`.
- Standardized the active target terminology to 2D-sprite-driven spatial 2.5D
  presentation while preserving valid spatial technical infrastructure and
  retained diagnostic/reference evidence.

Changed:
- Core README/master/technical/AI/art briefs now distinguish the Sprite-Fusion
  target from retained PixelLab/GPT Image implementation or migration input.
- R3 diagnostic, active domain, animation export, coordination, art-layout and
  validation routes now use the same visible-2D versus spatial-infrastructure
  boundary.
- Marked migration item 5 complete and item 6 `NEXT`; synchronized current
  state, open work, risks, issues, milestones and progress.

Removed:
- Nothing. No document, historical log/snapshot, runtime/source, asset, skill,
  adapter, registry, import, UID or provider implementation was removed,
  renamed, promoted, converted, reimported or activated.

Current state:
- Migration items 1–5 are complete; item 6 is the sole next chronological
  item. Item 5 is documentation repair only, not runtime or visual acceptance.
- Visible characters, creatures, buildings, trees, props, terrain and effects
  default to 2D sprites, sheets, tiles, decals or masks. Node3D/world space,
  logical height/depth, semantic terrain, collision, navigation, lighting,
  cameras and invisible proxies remain valid technical infrastructure.
- Isolated 3D comparisons and retained Blender/GLB/bake evidence are diagnostic
  or reference material, not production alternatives.
- R0/R1/R2 remain `Implemented`; R3/R4 remain `Partially Implemented`.
- Active `duskroot_default`/`quality_v5` remains unchanged.
- The canonical Sprite-Fusion Rifthollow input remains the complete normal
  Idle/South PNG with SHA-256
  `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc`,
  never separated body parts.
- Every later animation retains its own motion-derived frame count, timing,
  phases and loop decision. Only item 17's explicit minimal Idle has four
  frames.
- Current writer: `01a0bf62-d7f0-78d3-b51b-12dd6e60cc3d`.
- Sole successor: `01a0c4a7-e5f5-78f3-955f-4e25c7416420`, “Duskroot
  Sprite-Fusion-Migration Punkt 6”. It must remain read-only until this
  predecessor publishes final.

Known blocker:
- None for item 6. Its scope is existing M0–M8, R4 and W0–W3 plan/status
  mapping only; all skill/provider/runtime/deletion work remains deferred.

Tests used:
- Check 1 `PASS` after one harness-only repeat: all five repair groups contain
  the binding terminology and per-clip frame rule; obsolete active target
  phrases are absent. The first attempt used three line-wrap-sensitive literals;
  only those search anchors were corrected.
- Check 2 `PASS` after one targeted repeat: exact 20-item chronology, routed
  status, the single new handoff, active registry/`quality_v5`, complete South
  inputs, reference register and frozen technical-slice hashes agree. The first
  attempt exposed one missing explicit R0–R4 router sentence and otherwise only
  an over-specific status-search form; the router and harness were corrected.
- Godot, `tools/check.py`, import, graphics, aggregate/regression, Sprite
  Fusion and every other external/paid API operation were not run.

Next chronological item:
- Item 6 only: map the migration into the existing M0–M8, R4 and W0–W3
  plan/status surfaces without replacing their data, admission or collision
  contracts. Do not begin item 7 skill migration or later implementation.

Read first in next session:
- `AGENTS.md`
- `Documentation/sprite-fusion-migration.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- `Documentation/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md`
- latest entry in `Documentation/progress/session-handoffs.md`
- `Documentation/README.md` and
  `Project_Knowledge/project-state/README.md`
- `Documentation/milestones.md`,
  `Project_Knowledge/project-state/07-milestone-status.md` and the existing
  domain/asset W0–W3 milestone surfaces owned by item 6.

## 2026-09-20 — Sprite-Fusion migration item 4

SESSION HANDOFF

Completed:
- Chronological item 4: created the evidence-backed repository-wide
  [KEEP/MIGRATE/REPAIR/DELETE inventory](../rebaseline/sprite-fusion-migration-inventory-2026-09-20.md)
  with 65 concrete documentation, runtime/presentation, provider, asset,
  skill, adapter, registry, import and UID entries.
- Distinguished visible 3D production remnants from valid Node3D/world-space,
  logical height/depth, semantic terrain, collision, navigation, lighting,
  camera, invisible-proxy and isolated diagnostic/reference infrastructure.

Changed:
- Marked migration item 4 complete and item 5 `NEXT` in the existing
  clean-world checklist.
- Linked the single inventory from the existing documentation/project routers,
  current state, open work, risk, issue, milestone, development and validation
  surfaces; no second roadmap or document tree was created.
- Corrected only two check-discovered evidence defects: a missing inventory
  link in the milestone log and the baseline's invalid 60-character
  `main.tscn` hash. The source file was unchanged; its verified SHA-256 is
  `cf90311dd1a8af8abf461e3d7529de5060924f333350d3a5286665e62837b45f`.

Removed:
- Nothing. `DELETE` is only an item-20 candidate classification after
  zero-reference proof and verified external backup.

Current state:
- Migration items 1–4 are complete; item 5 is the sole next chronological
  item. Item 4 is inventory evidence only, not an executed repair, migration,
  deletion, reimport or implementation.
- R0/R1/R2 remain `Implemented`; R3/R4 remain `Partially Implemented`.
- Active `duskroot_default`/`quality_v5`, gameplay/runtime sources, providers,
  registries, skills and imported assets remain unchanged.
- The canonical Sprite-Fusion Rifthollow input remains the complete normal
  Idle/South PNG with SHA-256
  `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc`,
  never separated body parts.
- Later animations retain individual motion-derived frame counts, timings,
  phases and loop decisions. The explicit four-frame minimal Idle belongs only
  to item 17 and creates no universal default.
- Current writer: `01a0bf4d-fa95-7891-8cad-e990d7cf1ba7`.
- Sole successor: `01a0bf62-d7f0-78d3-b51b-12dd6e60cc3d`, “Duskroot
  Sprite-Fusion-Migration Punkt 5”. It was created in the saved local Farming
  project after both completion checks and must remain read-only until this
  predecessor's final release.

Known blocker:
- None for item 5. All later provider, asset, skill, runtime and deletion work
  remains deliberately deferred to its named item.

Tests used:
- `2/2` targeted checks passed. Check 1 verified all 65 classified rows and
  their live legacy-tree/registry/import/UID evidence. Check 2 verified the
  exact 20-item chronology, routed status and frozen active/reference/runtime
  hashes.
- Check 1 was repeated only after correcting its `rg -h` harness switch.
  Check 2 was repeated only after repairing the missing milestone link and the
  malformed baseline hash described above.
- Godot, `tools/check.py`, import, graphics, aggregate/regression, Sprite
  Fusion and every other external/paid API operation were not run.

Next chronological item:
- Item 5 only: repair the contradictory core/domain documentation and
  standardize presentation terminology using inventory rows DOC-04, DOC-05,
  DOC-06, DOC-10 and DOC-13. Do not begin item 6 mapping or any skill,
  provider, asset, runtime, registry or deletion work.

Read first in next session:
- `AGENTS.md`
- `Documentation/sprite-fusion-migration.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- `Documentation/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md`
- latest entry in `Documentation/progress/session-handoffs.md`
- `Documentation/README.md` and
  `Project_Knowledge/project-state/README.md`
- `Documentation/architecture.md`, its routed domain decisions and only the
  documents classified under the item-5 rows above.

## 2026-09-20 — Sprite-Fusion migration item 3

SESSION HANDOFF

Completed:
- Chronological item 3: recorded the binding 2D-sprite-driven 2.5D,
  Paper-Mario-like presentation in the existing global architecture and domain
  decision hierarchy.
- Established Sprite Fusion as the central sprite-production workflow where
  applicable, without a blanket eight-direction rule for static assets.

Changed:
- Marked migration item 3 complete and item 4 `NEXT` in the existing
  clean-world checklist.
- Synchronized current state, open work, risk/milestone/issue status and the
  existing development, milestone and validation logs.
- Marked directly conflicting provider/visible-3D target statements as
  superseded or retained migration input without starting their inventory,
  repair or implementation.

Removed:
- Nothing. No source, runtime, asset, import, UID, registry, skill, provider or
  historical evidence was removed or modified.

Current state:
- Migration items 1–3 are complete; item 4 is the sole next chronological
  item. Item 3 is an accepted documentation decision, not runtime or visual
  implementation.
- Visible characters, animals, mobs, buildings, trees, props, terrain and
  other world content default to 2D sprites/assets. Spatial effect comes from
  placement, layering, depth/Y sorting, camera, scale, anchors, occlusion,
  parallax, shadows and composition.
- Node3D/world space, logical height/depth, semantic terrain, collision,
  navigation, lighting, camera and invisible proxies remain valid technical
  infrastructure. True visible 3D requires a later concrete documented
  technical exception; item 3 grants none.
- R0/R1/R2 remain `Implemented`; R3/R4 remain `Partially Implemented`.
- Active `duskroot_default`/`quality_v5` assets were not modified.
- The canonical Rifthollow input remains the complete normal Idle/South sprite
  with SHA-256
  `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc`,
  never separated body parts.
- Later animations retain individual motion-derived frame counts, durations
  and phases; explicit user counts such as the four-frame minimal Idle win.
- Current writer: `01a0be24-a9b3-72e0-a1e0-67db7f08bf63`.
- Sole successor: `01a0bf4d-fa95-7891-8cad-e990d7cf1ba7`, “Duskroot
  Sprite-Fusion-Migration 04 – Repository-Inventar”. It was created in the
  saved local Farming project after both completion checks and must remain
  read-only until this predecessor's final release.

Known blocker:
- None for item 4. Existing R3/R4 runtime, renderer and visual limitations stay
  open and receive no status change from this documentation-only decision.

Tests used:
- `2/2` targeted documentation checks passed: one accepted global decision
  with four domain and four router links; exact 20-item checklist with items
  1–3 complete, item 4 as the only `NEXT`, and preserved R0–R4/reference rules.
- Each check's first execution aborted on a line-wrap-sensitive `rg` literal;
  only the harness was corrected and only that check was repeated. No project
  content defect was found.
- Godot, `tools/check.py`, aggregate/regression, Sprite Fusion and every other
  external/paid API operation were not run.

Next chronological item:
- Item 4 only: produce the evidence-backed repository-wide
  KEEP/MIGRATE/REPAIR/DELETE inventory with concrete call sites, imports and
  UIDs. Do not begin item 5 repairs, deletions or migrations.

Read first in next session:
- `AGENTS.md`
- `Documentation/sprite-fusion-migration.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- latest entry in `Documentation/progress/session-handoffs.md`
- `Documentation/README.md` and
  `Project_Knowledge/project-state/README.md`
- `Documentation/architecture.md` and only the routed sources needed for the
  item 4 inventory.

## 2026-09-20 — Sprite-Fusion migration item 2

SESSION HANDOFF

Completed:
- Chronological item 2: persisted the supplied Sprite-Fusion migration
  specification unchanged at `Documentation/sprite-fusion-migration.md`.
- Linked the canonical file from `AGENTS.md`, `Documentation/README.md` and
  `Project_Knowledge/project-state/README.md`.

Changed:
- Marked migration item 2 complete and item 3 `NEXT` in the existing
  clean-world checklist.
- Synchronized current state, open work, risks, milestone/issue status and the
  existing development, milestone and validation logs.

Removed:
- Nothing.

Current state:
- Migration items 1–2 are `Implemented`; item 3 is the sole next
  chronological item.
- R0/R1/R2 remain `Implemented`; R3/R4 remain `Partially Implemented`.
- Specification persistence made no binding architecture decision and changed
  no runtime, asset, skill, adapter, registry, provider or issue status.
- Active `duskroot_default`/`quality_v5` assets were not modified.
- The canonical Rifthollow input remains the complete normal Idle/South sprite
  with SHA-256
  `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc`,
  never separated body parts.
- Later animations retain individual motion-derived frame counts, durations
  and phases; explicit user counts such as the four-frame minimal Idle win.
- Current writer: `01a0be1d-bcd5-7a12-86d7-764eb6099626`.
- Sole successor: `01a0be24-a9b3-72e0-a1e0-67db7f08bf63`, “Duskroot
  Sprite-Fusion-Migration 03 – Architekturentscheidung”. It was created in the
  saved local Farming project after both completion checks and must remain
  read-only until this predecessor's final release.

Known blocker:
- None for item 3. Existing R3/R4 runtime and visual limitations remain open
  and receive no status change from this documentation-only item.

Tests used:
- 2/2 targeted documentation checks passed: byte-identical specification plus
  3/3 router links; exact 20-item checklist with items 1–2 complete, item 3 as
  the only `NEXT`, and preserved R0–R4 status.
- Godot, `tools/check.py`, aggregate/regression, Sprite Fusion and every other
  external/paid API operation were not run.

Next chronological item:
- Item 3 only: record the binding sprite-driven 2.5D architecture decision in
  the existing canonical decision sources. Do not begin the item 4
  KEEP/MIGRATE/REPAIR/DELETE inventory.

Read first in next session:
- `AGENTS.md`
- `Documentation/sprite-fusion-migration.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- latest entry in `Documentation/progress/session-handoffs.md`
- `Documentation/README.md` and
  `Project_Knowledge/project-state/README.md`

## 2026-09-20 — Sprite-Fusion migration item 1

SESSION HANDOFF

Completed:
- Chronological item 1: reconciled repository/writer truth, kept R3/R4
  `Partially Implemented`, and froze active asset/reference/source hashes.
- Confirmed the canonical Rifthollow input is the complete normal Idle/South
  sprite, not separated body parts.

Changed:
- Added the 20-item migration checklist to the existing clean-world plan.
- Added the evidence baseline and synchronized current state, open work, risks,
  validation, milestone status, issues and progress logs.
- Recorded that future animations use individual motion-derived frame counts
  and durations; explicit user counts take precedence.

Removed:
- Nothing.

Current state:
- R0/R1/R2 are `Implemented`; R3/R4 are `Partially Implemented`.
- Normal startup uses `BootstrapWorld`. The opt-in technical nine-chunk source
  is present but unaccepted: Focus 1 terminated, Focus 2 failed 5/117,
  Graphics 1 failed 9/138, and the aggregate was not run.
- Active `duskroot_default`/`quality_v5` remains unchanged.
- Current writer: `01a0bdff-66a2-7050-88e3-df31070ca209`.
- Sole successor: `01a0be1d-bcd5-7a12-86d7-764eb6099626`, “Duskroot
  Sprite-Fusion-Migration 02 – Spezifikation”. It was created in the saved
  local Farming project after both completion checks and must remain read-only
  until this predecessor's final release.

Known blocker:
- None for item 2. The unaccepted R4 technical slice remains an existing
  `WORLD-001`/`WORLD-005`/`QA-004` limitation, not a reason to skip item 2.

Tests used:
- 2/2 targeted completion checks passed. Godot, aggregate/regression and all
  external APIs were not run.

Next chronological item:
- Item 2 only: copy the supplied source specification to
  `Documentation/sprite-fusion-migration.md`; link it from `AGENTS.md`,
  `Documentation/README.md` and `Project_Knowledge/project-state/README.md`.

Read first in next session:
- `AGENTS.md`
- `Documentation/rebaseline-clean-world-plan.md`
- `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md`
- latest entry in `Documentation/progress/session-handoffs.md`
- `/Users/christiandreger/Downloads/DUSKROOT_SPRITE_FUSION_MIGRATION.md`

## 2026-09-12 — coordinator plan-health audit and R4 release checkpoint

- Plan-health audit sequence reset: this documentation reconciliation is audit
  baseline 0; the next bounded audit is due after 8–10 subsequently completed
  writer sessions and must record its sequence here.
- Sole successor: `01a09747-4039-79b1-831f-f6def6c0d295`, “Duskroots R4 –
  sichtbarer Welt-Vertical-Slice”; verified idle/read-only with no Goal, tests or
  mutations while this coordinator writes.
- Predecessor `01a0972b-a89a-7e01-80d8-cc8c26c08208` is externally archived;
  no old Goal or automatic continuation may be resumed.
- Canonical next package: one visible `Seed -> generation -> admission ->
  ChunkManager -> WorldRoot -> terrain -> safe player start` slice. No further
  autonomous R4 micro-contracts.
- New future scope: Entity/Player foundation after R4, friendly Moosling in M4,
  hostile Slime in M6; all remain `Planned` runtime.
- Validation contract: 15-minute focused slice, 45-minute complete phase gate,
  aggregate only at genuine gates. Deferred R3 visual errors remain open but do
  not authorize repeated diagnosis.
- Release gate: successor must reread updated canonical documents, produce its
  read-only Decision Point, then wait for coordinator approval before setting a
  bounded Goal or changing files.
- Gate result: Decision Point accepted with a minimal internal Result-Batch
  constraint. The task was released as sole writer and began a fresh bounded
  Goal for the complete visible slice. No other writer was released; Slime
  animation work remains independent and untouched.

## 2026-09-12 — rotation requested from task 01a09102

- Predecessor: `01a09102-f428-7ba1-9ab4-57c9feb30654`
- Successor: `01a095bc-1ea9-7bb0-ad64-3be63937627c`, created but read-only until
  predecessor and its old Goal are explicitly stopped
- Goal boundary: finish/checkpoint R3 only; do not begin R4 in the predecessor
- Current status: R0-R2 `Implemented`; R3 `Partially Implemented`; R4 `Planned`
- Verified documentation baseline: 2026-09-12 project-state and validation logs
  report 6,149 Godot and 9 Python aggregate checks passing; configured
  Compatibility retains 24 known receiver-probe failures
- Current runtime boundary: typed world substrate and isolated renderer/raster/
  interaction/subtle-curve diagnostics exist; production world generation,
  streaming and production presentation integration do not
- Preservation: quality_v5 player, body-rift shader, HQ-v3 HUD and protected
  saves remain binding; world-art programme remains `Planned`, 0/500
- Open evidence: full production renderer/camera/curve combination, target-
  hardware performance, human art acceptance, multiplayer and export
- Next safe package: verify predecessor completion and its latest file/test
  evidence, then resolve the smallest remaining R3 production qualification
  gate documented in `03-open-work.md`; do not start R4 before R3 acceptance
- Writer state: handoff requested; successor must remain read-only while the
  predecessor is still active or has not explicitly stopped

This entry is an initial coordination record, not the predecessor's final
handoff. The successor must append the final task IDs and evidence after the
single-writer gate is satisfied.

## 2026-09-12 — FINAL predecessor handoff 01a09102 → 01a095bc

This final entry supersedes the provisional coordination entry above; that
entry is retained as history, including its superseded nine-Python-test total.

- Predecessor: `01a09102-f428-7ba1-9ab4-57c9feb30654`.
- Existing successor: `01a095bc-1ea9-7bb0-ad64-3be63937627c`,
  **Duskroots R3 – frische Fortsetzung**. It reports its Goal set and has
  explicitly remained read-only pending this final handoff. No second successor.
- Full Goal remains implementation/qualification of Duskroots R0–R4/M0–M8,
  with player/art/HUD/save preservation. That objective is **not complete**.
  This is a writer handoff, not project success or a smaller replacement Goal.
- Exact phase: R3/M2 qualification; last code slice was CQ-01 developer-tool
  publication recovery. R4 and asset production were not started.

### Status and open gates

- `Implemented`: R0/R1/R2 preservation/clean bootstrap/legacy inventory and
  farming removal; quality_v5 player/body-rift/HQ-v3; local cooperating-CLI
  promotion journal/lock/stage/registry-commit/receipt recovery.
- `Partially Implemented`: R3 addressed data, isolated interaction, renderer,
  raster and subtle local-curve diagnostics; broader product M0/M1 foundations.
- `Planned`: R4 generation/streaming/rebase; production presentation integration,
  complete RPG/dungeon/co-op/release; world-art programme 0/500 accepted.
- `Blocked` qualification: configured Compatibility retains 24 receiver probe
  failures; animation reference register has 581 missing files + one scene
  mismatch. These are not failures of the preserved player's current suite.
- `Unknown` / `NOT_RUN`: final combined 27-Python-test rerun; complete human art,
  production combined camera/effects/curve/rebase, target hardware, real co-op,
  export, Windows and power-cut/network-filesystem promotion qualification.
- `Deprecated`: populated valley/placed actors, inventory/storage, old farming/
  shared sleep and schema-2 runtime. Active paths removed; provenance retained.

All 37 acceptance IDs are unchanged. HEIGHT-01/LIGHT-01 remain FAIL; full
ART-03 remains NOT_RUN. Alternative-backend diagnostics do not authorize a
production backend switch. CQ-02–08 remain open; CQ-01's local recovery does
not authenticate reviewer identity or prove an atomic multi-file transaction.

### Changed files and preservation

Last source slice: `tools/pixellab/cli.py`, new `promotion.py` and
`test_promotion.py`, `tools/check.py`, `tools/check_asset_pipeline.py`.
Exact five hashes, documentation changes and prior checkpoint are in the
[detailed final checkpoint](../rebaseline/session-handoff-2026-09-12.md).

Preceding R3 tuning changed `game/scripts/world/curve_presentation_system.gd`,
`spike_curve_terrain.gdshader`, `game/tests/test_curve_presentation.gd`,
`render_spike_curve_probe.gd`, new `test_curve_graphics.gd` and
`tools/check_graphics.py`. Curve remains opt-in: .0006 strength, 8 m flat radius,
64 m local bound, 1.5 m cap; 0.06 m drop at 18 m, not a finite world radius.
Five mixed status pages were consolidated with preserved Deprecated archives.

Last verified preservation comparison: **3,962 protected file hashes unchanged**,
including registry/styles, player/runtime/source art, HUD, shaders and project
settings. No user saves accessed; no actual asset promotion, vendor request or
production journal/lock. No active sprite or production camera/backend change.

### Executed checks and evidence

- Aggregate `python3 tools/check.py`: exit 0, **6,149 Godot + 26 Python PASS**,
  import/Asset Lab smoke PASS. Its Python subprocess predates the final guard.
  Evidence: `artifacts/pixellab-unit.log` and named Godot logs in `artifacts/`.
- Integrated asset check: 26 Python + 62 Godot and Asset Lab smoke PASS.
- Final focused promotion suite: **18 PASS in 9.333 s**, including the final
  source-change-before-commit guard. Tool session 41920 output is in predecessor
  task history, not mislabelled as an archived full-run log. Final combined
  9 existing + 18 promotion = 27 Python rerun remains NOT_RUN.
- Actual child-process exit after registry commit, lock release/recovery,
  before/after write faults, rename/cleanup failure, tamper/symlink/refusal,
  exact retry and explicit activation exercised only in synthetic temp repos.
- Prior focused subtle curve: 76 PASS each on Mobile/Forward+/Compatibility;
  full Mobile spike 422 PASS, 107 verified files. Attempts and visual boundaries:
  [curve record](../rebaseline/R3-curve-presentation.md).
- Final predecessor handoff verification before this index completion:
  five source hashes match; 26 linked documents/205 local targets, zero missing;
  37 unique acceptance IDs. No new test or implementation in this finalization.

Not run: final combined 27-test suite; full Forward+/Compatibility spikes with
the subtle profile; new soak, real promotion, human approval, hardware,
multiplayer, exports and Windows/power-loss/network-filesystem testing.

### Recovery checkpoints

- `/Users/christiandreger/Desktop/Duskroot_Backups/cq01-promotion-20260912.JcfpML/`:
  pre-edit CLI and both runners; helper/test are new additions.
- `/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-12_R3_subtle_curve_01a09102`:
  4,554-file capture and isolated restore PASS, predating subtle tuning/docs
  consolidation and CQ-01. Do not overwrite the current checkout from it.

### Next smallest package and entry/exit criteria

Entry: successor has its Goal, observes this predecessor's final response and
idle/terminal turn, confirms exclusive writer ownership, reads required
canonical documents and verifies checkpoint hashes. Unexpected differences
require inspection, never blind restore. No engine/check process is to be
restarted merely because a historical task handle exists.

First close the validation gap: run `python3 tools/check.py` once on the final
files; expected 27 Python and 6,149 Godot checks. Exit requires actual preserved
results and honest reconciliation of any failures, not matching counts alone.

Then the next smallest **R3** package is qualification of the existing subtle
profile in the full Forward+ and Compatibility spike (no new rendering code):
run `tools/check_graphics.py --phase R3 --suite spike --rendering-method
forward_plus`, then the equivalent `gl_compatibility` run, serially. Expected
suite size 422; retain every attempt, verify captures/hashes and distinguish
the 24 known receiver failures from any new regression. CQ-06 mtime-only
freshness remains a limitation: verify output provenance, do not infer it from
hashes alone. Exit is a backend-scoped evidence/difference record, not automatic
R3 acceptance. No production backend switch, R4 or asset production in this
package. Follow later canonical gates before expanding scope.

### Explicit writer stop

All predecessor-owned checks are terminal: 11776 aggregate, 89079 asset check,
41920 final focused check; Sol audit finished read-only. A fresh process-list
check during this finalization found no Godot, check runner, promotion CLI or
snapshot process (only the inspection command itself).

**After this final documentation patch and the final response: no predecessor
operation remains active, no further repository mutations, tests or automatic
implementation continuation are permitted here.** The old Goal is unfinished
and is not marked complete; its existing blocked state is not changed or used
to claim success. Writer ownership transfers only to the named successor after
it observes the predecessor idle. This finalization creates no successor.

## 2026-09-12 — FINAL R3 qualification checkpoint from 01a095bc

- Predecessor: `01a095bc-1ea9-7bb0-ad64-3be63937627c`.
- Successor: `01a095c8-20e6-7db0-8eed-cd25bd390592` (Farming, local); exactly one created.
- Goal: Duskroots ab dem dokumentierten R3-Checkpoint evidenzbasiert bis zur
  nächsten Rotationsgrenze weiterentwickeln, ohne Qualitäts-, Sicherheits-,
  Dokumentations- oder Abnahmegrenzen abzukürzen. This Goal is bounded to this
  rotation; it does not require or claim completion of R3 or the whole game.
- Rotation boundary: three independently reviewable verification slices
  completed (final aggregate, Forward+, Compatibility); stop before new code.
- Entry evidence: former predecessor 01a09102 terminal/idle, final handoff,
  old Goal blocked without automatic continuation; coordinator archived it
  and explicitly confirmed exclusive writer ownership. No overlapping writer.

### Implemented and acceptance boundaries

R0–R2 `Implemented`; R3 `Partially Implemented`; R4 `Planned`. The final
combined regression gap is closed. Full subtle-profile Forward+/Compatibility
qualification was executed, without any production backend change.
`Blocked`: configured Compatibility receiver qualification retains 24 failures;
animation reference register retains its separately documented 582 deviations.
`Unknown`: target hardware, human/final art acceptance, multiplayer/export.
`Deprecated`: removed populated valley/actors, inventory/storage/farming and
schema-2 runtime; historical source/reference art and user saves preserved.
World-art programme `Planned`, 0/500; Moosling remains future M4 companion.
HEIGHT-01/LIGHT-01 FAIL, full ART-03 NOT_RUN; all 37 IDs unchanged.

### Changes and evidence

No gameplay, shader, asset, test or tool source edited; no source deleted.
4,118 current source/art/tool SHA-256 values unchanged after both graphics runs.
No user save was accessed or changed; no vendor calls or actual promotions.
Test-only preload/call-site ownership checked for spike/curve/raster helpers.

Documentation updated:
- `Project_Knowledge/project-state/{README,00-current-state,03-open-work,06-validation-status}.md`
- `Documentation/domains/{testing-and-performance,art-and-presentation}/current-state.md`
- `Documentation/issues/open-issues.md`
- `Documentation/progress/{development-log,milestone-log,validation-log,session-handoffs}.md`
- `Documentation/rebaseline/{R3-render-backend-decision,R3-curve-presentation,R3-successor-qualification-2026-09-12}.md`

Exact results:
1. `python3 tools/check.py`: exit 0, **27 Python tests / 6,149 Godot checks**,
   import/Asset Lab smoke PASS; final CQ-01 guard included.
2. `python3 tools/check_graphics.py --phase R3 --suite spike --rendering-method forward_plus`:
   **422 checks / 0 failures**, exit 0; `graphics-d6el9x3w`.
3. Equivalent `gl_compatibility`: **422 checks / 24 failures**, exit 1;
   `graphics-76nrwxpf`. Exact failure labels match `graphics-jqz5bvwp` and
   no additional ERROR lines were present.

Both attempts under `artifacts/rebaseline/R3/`: 107 verified capture hashes,
724 traversal samples, zero floor misses, eight injected input interruptions
recovered, no external input loss. Native spatial-2D curved image per backend
was inspected: no exposed plane rim; not human/final pixel-art approval.
Curve marker error <=0.179756 px. Reports explicitly retain combined moving
raster/lighting/post-process and far picking as NOT_RUN.

Evidence, prior logs and recovery support:
`/Users/christiandreger/Desktop/Duskroot_Backups/r3-successor-entry-20260912-151232/`.
Contains complete `final-combined.log`, 78 previous logs plus their hashes,
`source-before-graphics.json`, `qualification-summary.json`, initial changed-doc
backups and both retained prior transient spike output directories. Do not
restore the whole checkout. Immutable graphics attempts remain in the repo.
The transient output directory was absent before each serial graphics run;
this strengthens this run's provenance, but does not fix CQ-06's general
mtime-only runner ownership limitation. CQ-02–08 remain open.

No full regression rerun after documentation-only edits is needed: all tested
source hashes are unchanged. Final local-link/37-ID/preservation verification
is recorded in the qualification file. No new 60-second soak, production smooth
camera/zoom/effects, far picking, curved shadows, rebase, production pixel art,
human acceptance, target hardware, multiplayer or export was executed.

### Next smallest R3 package

After predecessor final/idle and completed bounded Goal, set the new explicit
Goal with the same rotation scope. Read all required bootstrap documents in
protocol order, this final entry and the qualification record; verify the
recorded source and capture hashes before implementing.

Add only an isolated combined moving-raster/subtle-curve probe. Inspect
`game/tests/render_spike_pixel_probe.gd`, `render_spike_curve_probe.gd`,
`test_render_spike.gd` and their projection/curve modules: existing helpers
currently exercise separate scenes. First define measured CPU/GPU position,
near-field collision and exact restoration checks with negative controls.
Then execute the smallest combined case in a new test-owned fixture using
existing diagnostic assets. Preserve real player, production camera/backend,
HUD, shader/art, user saves and the empty world. No production integration.

Exit: actual captures and fixed-threshold/negative-control evidence for the
bounded combined case, focused tests and required regression, source/call-site
and preservation audit, synchronized domain/issues/progress/global docs. If
something fails, retain the attempt and diagnose it without weakening thresholds.
Full ART-03, production smooth zoom/light/post-process, curved shadows, rebase,
far picking and performance stay open unless independently measured. No R4,
world assets, new skill or CQ-02 domain detour before its own scope/rotation gate.

### Writer termination

All three owned execution sessions are terminal: 56646 aggregate, 75769
Forward+, 38624 Compatibility. Process inspection after their completion found
no Godot/check process. No background task, asset job or subagent was started.
After final synchronization and successor-ID bookkeeping, this task performs
no more repository writes or tests. The bounded Goal was marked complete for this checkpoint only before the
single successor was created; no automatic implementation continuation is allowed.
The successor MUST remain read-only until final response, idle/archived status
and stopped Goal are all confirmed. Never create a second successor.

## 2026-09-12 — FINAL combined R3 diagnostic checkpoint from 01a095c8

- Predecessor/writer: `01a095c8-20e6-7db0-8eed-cd25bd390592`.
- Sole successor: `01a095d5-7db7-7c31-af16-bc3ffc586959` (saved Farming root).
- Rotation-scoped Goal: Duskroots ab dem dokumentierten R3-Checkpoint
  evidenzbasiert bis zur nächsten Rotationsgrenze weiterentwickeln, ohne
  Qualitäts-, Sicherheits-, Dokumentations- oder Abnahmegrenzen abzukürzen.
- Three reviewable slices: shared test implementation and focused Forward+
  evidence; independent Compatibility reproduction/classification; integrated
  full-spike and aggregate preservation with synchronized documentation.
- Goal completion is only this diagnostic/rotation checkpoint, not a fixed
  raster defect, accepted R3 or completed game. No domain expansion occurred.
- Entry was read-only until predecessor final confirmation turn completed and
  coordinator confirmed completed Goal, idle/external archive and sole writer.

### Status, changes and preservation

R0–R2 `Implemented`; R3 `Partially Implemented`; R4 and world art `Planned`,
0/500; Moosling future M4. Full ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL and all
37 acceptance IDs unchanged. `Blocked` qualification: configured Compatibility
receiver has its prior 24 failures; reference register retains 582 deviations.
`Unknown`: full art/human, hardware, multiplayer/export and exact checker-drift
root cause. `Deprecated`: removed valley/actors/inventory/farming/schema-2
runtime, with old assets/evidence/saves preserved.

New `game/tests/render_spike_curve_raster_probe.gd` (+ generated UID) shares
the existing curve fixture and moves a 32-PPM raster camera in sprite mode.
Changed `game/tests/test_curve_graphics.gd`, `test_render_spike.gd`,
`tools/check_graphics.py` register focused and full-graphical routes. Headless
explicitly records combined GPU NOT_RUN. Original curve/pixel helpers and
production camera/backend/input/physics/shaders/art are unchanged. No deletion,
asset job, vendor request, user-save read/write or subagent.

Before edits, 4,118 prior source/art/tool hashes and both 107-file prior
graphics archives verified. After edits, 4,116 prior entries unchanged; only
test_render_spike.gd and check_graphics.py intentionally differ in that old
manifest. Focused runner and new probe/UID are separately hashed. Sole consumers
of the new probe are two test runners; no production call site.

Canonical detailed record:
[combined raster/curve](../rebaseline/R3-combined-curve-raster.md).
Updated affected art/testing current-state, milestones, known-issues; global
README/current/open/validation state; central issues; development/milestone/
validation logs; curve/backend/migration records; Tests/README and this handoff.
No project phase or asset gate was promoted.

### Exact evidence and retained failure

- Initial `graphics-dbcy9io8`: FAIL before captures, alias Projection collided
  with builtin type. Child explicitly terminated; failed source/log retained.
  Alias corrected to PixelProjection, no threshold change.
- Focused Forward+ `graphics-nv7flunt`: **136 checks / 3 failures**, exit 1,
  25 capture/report hashes verified.
- Focused Compatibility `graphics-14n8tsxs`: **136 / same 3 failures**, exit 1,
  25 hashes verified.
- Full Forward+ `graphics-_fufcrm0`: **558 / same 3 failures**, exit 1,
  131 hashes verified, no other ERROR labels; 724 traversal samples, no floor
  loss, eight injected holds recovered, no external input loss.
- `python3 tools/check.py`: **exit 0, 6,149 Godot / 27 Python PASS**, 27 tests
  in 28.951 s, editor import/Asset Lab smoke PASS. Headless is not GPU acceptance.

All three actual GPU attempts fail only snapped positions 0/6/8 with 1/1/2
checker-pixel changes. Maximum RGB difference 27/255 exceeds fixed 1/255
tolerance. Fixed marker error <=0.186384px passes 0.35px; actual disabled-curve
and wrong-CPU-focus controls fail that same tolerance as intended. Raw camera
control detects 74,132 (Forward+) / 74,118 (Compatibility) pixel occurrences.
Near-field physics/semantic invariance and bitwise camera/curve restoration
pass. Original failing case is retained and MUST NOT be weakened or hidden.
Native curved capture inspected; no production pixel-art/human approval.

Full expanded Compatibility/Mobile, fresh 60-second soak, production smooth
follow/zoom, moving curve focus, lighting/shadows/post-process, rebase, far
picking, wide foundations, hardware, multiplayer/export and human review NOT_RUN.
The curve focus is fixed at zero; moving camera is not moving curve ownership.

### Checkpoint and next smallest package

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r3-combined-20260912-152515/`.
35 selective pre-edit copies verified; source-before.json, backup-hashes.json,
final-source-hashes.json, aggregate.log, 78 prior aggregate logs/hashes,
graphics-verification.json and first-gpu-differences.json retained. Old transient
outputs were moved intact before serial runs; output absence at start supports
these attempts, without fixing general CQ-06 mtime-only ownership.

Entry: successor verifies this predecessor's final turn, idle/external archival,
completed bounded Goal and no operation; then creates its own bounded Goal.
Do not repeat unchanged aggregate/full graphics just to match old counts.
First verify the five final source hashes and archived evidence.

Next smallest R3 package: test-only root-cause isolation for these exact four
checker-pixel occurrences. Inspect the shared probe, actual camera poses from
WorldPixelProjection and shader logical-coordinate interpolation. Compare flat
and curved baseline at the saved pixel coordinates; keep original offsets,
case, comparisons and thresholds. Distinguish float camera/raster precision
from checker interpolation before proposing a narrow repair. A cause is not
proved by a convenient PASS or higher tolerance. No production camera/backend,
shader-art, gameplay, asset or world activation; no R4 or CQ-02 detour.

Exit: actual retained diagnostic/control captures and hashes, evidence-backed
cause or explicit remaining uncertainty, focused/required regression, scoped
call-site/preservation audit and synchronized domain/issues/progress/global
status. R3/full ART-03 stays unaccepted until its full contract actually passes.

### Writer termination

All owned sessions are terminal: 53021 initial failure, 59520 Forward+ focused,
61255 Compatibility focused, 63320 full Forward+, 62977 aggregate. Process
inspection after the aggregate found no Godot/check process. No background
job or subagent exists. Only final documentation verification/successor-ID
bookkeeping remains before final response; no further implementation or tests.

The bounded Goal was completed for this checkpoint before exactly one
successor was created. The successor remains read-only until final response,
idle/external archival and stopped Goal are confirmed. **Do not self-archive
inside this final turn**: report readiness to the coordinator for external
archival after the final response. No old automatic Goal continuation.

Final audit for 01a095c8: 20 Markdown files / 185 local links / zero missing
targets; 37 unchanged acceptance IDs, five final source hashes verified and
4,116 prior source/art/tool entries preserved. External final-verification.json
contains exact paths and results. No test or engine operation remains active.

## 2026-09-12 — FINAL checker deferral / R4 data-entry handoff from 01a095d5

- Predecessor: `01a095d5-7db7-7c31-af16-bc3ffc586959`.
- Sole successor: `01a095e5-6c13-7b32-bba6-a00d61ec8d1b`, saved Farming root;
  read-only until final completed turn and externally confirmed archival.
- Rotation-scoped Goal: Duskroots ab dem dokumentierten R3-Checkpoint
  evidenzbasiert bis zur nächsten Rotationsgrenze weiterentwickeln, ohne
  Qualitäts-, Sicherheits-, Dokumentations- oder Abnahmegrenzen abzukürzen.
- Boundary: cause-instrumentation/pose controls/backend qualification completed;
  user explicitly stopped further checker work and authorized independent R4
  data work. Rotate now before changing domain. This Goal closure is a bounded
  checkpoint, never completed R3/R4 or a finished game.
- Entry: predecessor 01a095c8 final turn completed, bounded Goal complete,
  coordinator confirmed no operation and externally archived it before entry.

### Binding user priority change

The user explicitly defers the four checker-boundary pixels and the separate
24 Compatibility receiver failures. They remain known, unaccepted
presentation/release risks. No more checker probes, backend repeats, threshold
experiments or repairs in this work path. The user authorizes independent,
content-free R4 pure-data generation despite R3 remaining partial. This
supersedes the old blanket dependency and old "next checker diagnosis" prompt.
Read [the exact decision and R4 entry/exit](../rebaseline/R3-render-deferral-R4-data-entry.md).
Do not ask for this authorization again or turn the risks into a fake PASS.

R0–R2 Implemented; R3 Partially Implemented; R4 Planned (no generator slice
implemented in this task). Full ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL; 37 IDs
unchanged. World-art Planned 0/500; Moosling remains M4. Blocked presentation
qualification retains its failures; reference register retains 582 deviations.
Unknown: exact upstream GPU precision stage, full art/human, hardware,
multiplayer/export. Deprecated: removed valley/actors/inventory/farming/schema-2
runtime; historical assets/evidence and all protected saves retained.

### What changed and what the evidence proves

New `game/tests/render_spike_checker_diagnostic.gd` (+ generated UID), changed
`game/tests/test_curve_graphics.gd` and `tools/check_graphics.py`. The helper is
opt-in, excluded from `--suite all`, has no production caller and restores its
in-memory instrumented shader/material/pose to bitwise original output.
Original combined/curve/pixel helpers, WorldPixelProjection, terrain shader,
production camera/backend/gameplay, quality_v5/body-rift/HUD/assets are unchanged.
No deletions, asset generation, user-save access, background jobs or subagents.

GPU float-bit transport now proves exact logical-coordinate checker boundary
flips at z=-13 (offsets 0/6), x=1 and x=15 (offset 8). Actual camera basis and
projection are unchanged; tiny pose differences are measured. Separate exact
pose substitutions remove offsets 0/6 without changing the original failed
cases. A double-precision triangle model supports an interpolation-precision
contribution, but does not prove the particular GPU/driver rounding stage.
[Detailed source/evidence/limitations](../rebaseline/R3-checker-cause-isolation.md).

Final focused attempts (no more requested):
- Forward+ `graphics-pgm4dtfp`: 532 checks / original 3 FAIL, 155 verified files.
- Compatibility `graphics-eg8t2cjt`: same 532 / 3, 155 verified files.
- Independent PNG/hash/float-bit replay: 60 decoded pairs per backend and
  exactly four full-image checker changes, flat parity stable at monitored
  points, both pose controls and bitwise restoration verified.
- Required aggregate `python3 tools/check.py`: exit 0, 6,149 Godot / 27 Python
  PASS (28.672s Python), import/Asset Lab smoke PASS. Headless is not GPU acceptance.

Retained attempts: `graphics-x0xoq1aw` parse failure (owned child terminated),
`graphics-jsvxjebt` 207/3, `graphics-8hmsg77n` 212/3,
`graphics-2i3zae_w` 212/6 (3 additional byte-transport calibration failures,
those Compatibility coordinates not accepted). Final nibble transport is
calibrated on all 16 levels in three channels across 256 pixels plus exact
known float patterns. This corrects instrumentation only; original thresholds
and all 18 offsets are untouched. No discarded failure or hidden raster mask.

New full-spike/Mobile/60-second soak/production follow-zoom/moving curve
focus/light-shadow-postprocess/rebase/far picking/wide foundations/hardware/
multiplayer/export/human acceptance NOT_RUN. Do not rerun them merely to match
old counts. CQ-06 mtime-only runner provenance remains open; all own graphical
attempts were serial with an absent transient output directory.

### Checkpoint and restoration

External `/Users/christiandreger/Desktop/Duskroot_Backups/r3-checker-cause-20260912-153858/`:
34 selective verified pre-edit copies; source-before.json covers 24,204 existing
source/art/tool files; 78 old aggregate logs/hashes; full aggregate.log;
intermediate failed/working diagnostic sources and retained transient outputs.
Only two entries in that prior source manifest changed intentionally:
`game/tests/test_curve_graphics.gd`, `tools/check_graphics.py`.
The new helper and UID are covered by final-source-hashes.json.
Reproducible evidence scripts/results are in
`artifacts/rebaseline/R3/checker-cause-20260912/`.
Restore only reviewed specific files, never the checkout or protected saves.

### Exactly next R4 package

After this predecessor's final completed turn, stopped Goal, no operations and
external archival confirmation, set a fresh rotation-scoped Goal and load the
mandatory bootstrap documents in order. Read the user-authorized exception
before interpreting older R3 gates. Inspect actual current WorldAddress,
ChunkCoord, generator config, random-domain and chunk data APIs/call sites/tests.
Then implement the smallest pure-data, versioned, deterministic hierarchical
world generator on stable integer addresses. Noise is only input to hierarchy.

Entry/exit are explicit in the decision: deterministic fixed seed/config/version,
negative coordinates, shared chunk borders, load-order invariance, random-domain
isolation, invalid-input rejection, proportionate regression and synchronized
world/domain/issues/logs/global status. No houses, NPCs, animals, mobs, resources,
inventory, assets, world runtime attachment or production renderer activation.
Full R4 streaming/persistence/rebase and visual acceptance remain separate.
Do not resume checker diagnosis. Preserve all active player/HUD/input/physics
and saves. No new external approval is needed for this already-authorized slice.

### Writer termination

All owned executions are terminal: 47207 initial failed child, 20501/57266/13903/
53340/79357 graphics, 82058 read-only evidence replay and 60188 aggregate.
Process inspection after aggregate found no Godot/check process. No background
job or subagent. Only final documentation/hash/ID bookkeeping remains; no more
implementation, test or cause-analysis run. Complete this bounded Goal, create
exactly one read-only successor, record ID and finish. The coordinator must
archive this predecessor externally AFTER final turn; never self-archive during
finalization. The successor must not write before that gate.

Final checkpoint audit: 24 synchronized Markdown files, 228 local links with
zero missing targets; all 37 acceptance IDs retained. 24,202 prior source/art/
tool entries unchanged, exactly two intentional existing-file edits. Four final
source hashes are recorded externally. The bounded Goal is now complete and
exactly one R4 successor exists. No implementation/test/analysis operation
remains. External archival is requested only after this final turn completes.

## 2026-09-12 — FINAL first R4 hierarchical data checkpoint from 01a095e5

- Predecessor/writer: `01a095e5-6c13-7b32-bba6-a00d61ec8d1b`.
- Successor: `01a095f2-fec4-7a61-98fc-0ddc1fedb954`, created once after Goal
  closure; read-only until final turn and external archival confirmation.
- Goal: Duskroots ab dem dokumentierten R4-Datenentry-Checkpoint evidenzbasiert
  bis zur nächsten Rotationsgrenze weiterentwickeln, ohne Qualitäts-,
  Sicherheits-, Dokumentations- oder Abnahmegrenzen abzukürzen.
- Boundary: the explicitly requested smallest pure-data package is completed;
  checkpoint/rotate before expanding its semantic contract. This is not full
  R4 or project completion. No additional implementation slice is started here.
- Entry verified: predecessor 01a095d5 final turn completed, bounded Goal
  complete, no operation; coordinator confirmed external archival and sole
  writer release before this writer's Goal and any mutations.

### Actual result and status

[Canonical v1 contract, source scope and attempts](../rebaseline/R4-hierarchical-data-v1.md).
New HierarchicalWorldGenerator snapshots existing WorldSeed/config, derives
256-cell macro and 64-cell regional height anchors with independent SHA-256
domains, then resolves integer-mm addressed height samples and existing
WorldChunkState/Surface/TileDescriptor records. Shared vertex samples are
closed, while owned ground cells remain half-open and unique. All generated
surfaces are non-traversable; no unqualified physics slopes/readiness claim.

Implemented: bounded content-free data algorithm `r4-hierarchy-v1`, factory
validation, canonical provenance, deterministic border API and focused tests.
Partially Implemented: R4 now has this data slice; R3 and product M0/M1 remain
partial. R0–R2 Implemented. Planned: contours/routes/connectors/biomes, asset
resolver, production generation attachment, streaming/hysteresis/cancellation,
mutation/save compatibility and actual rebasing; full product M4 and later work.
Blocked presentation qualification retains four checker pixel flips and 24
Compatibility receiver errors. User explicitly deferred all further diagnosis;
HEIGHT-01/LIGHT-01 FAIL and full ART-03 NOT_RUN remain. Unknown: exact GPU
precision stage, organic visual/human, target hardware, multiplayer/export.
Deprecated: removed valley/actors/inventory/farming/schema-2 active paths;
retained historical sources/assets/saves confer no execution permission.
World-art Planned 0/500, Moosling M4 unchanged. All 37 acceptance rows unchanged;
full GEN-01/03 and TERRAIN-02 remain NOT_RUN beyond bounded data evidence.

### Changed source and preservation

New `game/scripts/world/hierarchical_world_generator.gd` + UID and
`game/tests/test_hierarchical_world_generator.gd` + UID.
Existing `game/scripts/world/world_chunk_state.gd` adds optional validated
64-hex generation_identity; empty identity preserves old canonical fixture data.
`tools/check.py` adds the new headless suite. No second coordinate/chunk model.
Only tests call the generator. No production WorldRoot/ChunkManager, physics,
input, camera/shader/renderer, player, quality_v5, body-rift, HUD or asset edit.
No deletion, population, user-save read/write, new dependency or subagent.

External checkpoint `/Users/christiandreger/Desktop/Duskroot_Backups/r4-data-20260912-155638/`:
143 pre-edit source/document copies, source-before.json 24,210 entries,
24,208 unchanged and exactly two intentional existing changes above. Four
predecessor final-source hashes verified before edits. Six own final source/UID
hashes in final-source-hashes.json; old logs retained, scoped caller/preservation
report, Python oracle and initial faulty oracle, attempts and aggregate.log.
Only specific reviewed restore paths; never whole-checkout restore or saves.

### Validation

- First focused: 106 PASS.
- Second: 117 / 1 FAIL from independent Python oracle dictionary ordering,
  retained in focused-2.log. Corrected to sorted JSON keys; terrain unchanged.
- Final focused: 117 PASS; independent full identity/chunk hash and six exact
  Python height vectors, negative and distant integer coordinates, all four
  chunk sizes, shared borders/corners/address parity, reverse order/fresh
  instances, two test threads versus serial, random-domain/global-RNG isolation,
  mutated input/output isolation and invalid cases.
- Required `python3 tools/check.py`: exit 0, 6,266 Godot / 27 Python PASS
  (28.673 s Python), import and Asset Lab smoke PASS. Existing headless GPU
  cases remain NOT_RUN; no new checker/backend/threshold run.
- No production streaming, saved terrain, origin rebase, real worker lifecycle,
  terrain collision/normals, graphical/organic/human, hardware, multiplayer or
  export acceptance. CQ-02–08/CQ-06 runner provenance remain separate open risks.

Affected domain, issue, development/milestone/validation, architecture and
project-state documents now agree on the limited R4 status. Historical R3
entries remain historical; the explicit deferral supersedes old diagnosis asks.

### Exactly next smallest package

Read the predecessor FINAL, canonical v1 contract and
[the R3 deferral / R4 entry decision](../rebaseline/R3-render-deferral-R4-data-entry.md).
After completed final turn, terminal bounded Goal, all operations terminal and
coordinator-confirmed external archival, immediately set the successor's own
rotation-scoped Goal and read the mandatory bootstrap in order.

Next: define and implement only a versioned pure-data terrain edge/contour
contract derived from the existing integer samples. Inspect actual existing
Surface/TileDescriptor/connector contracts first; reuse them, no parallel world
model. Freeze v1 identity/hash goldens and preserve the current generator.
Explicitly distinguish sampled elevations from slope/collision geometry. Define
edge/corner ownership and bounded neighboring sample context before edits.
Prove equal shared edge/contour classification across negative/distant chunk
boundaries, order and domain isolation, and invalid-input fail-closed behavior.
No production traversal readiness, renderer/streaming/save attachment, visual
acceptance or routes/content expansion. Keep full acceptance rows unclaimed.
Secure a scoped checkpoint, meaningful tests/regression, call-site/dead-code/
preservation audit and synchronized canonical domain/issues/logs/global status.
Do not resume checker probes, backend repetitions or threshold experiments.
Preserve player/HUD/art/saves; no assets, houses, NPCs, mobs, animals, resources,
inventory or Moosling integration. Follow the existing rotation protocol.

### Writer termination

Owned sessions 33180 (import/focused), 9079 (failed oracle case), 59240
(corrected focused) and 21861 (aggregate) are completed. No background operation
or subagent. Only final documentation/hash/successor-ID bookkeeping remains;
no further implementation or test. Complete the bounded Goal, create exactly
one waiting successor and record its ID, then finish. Ask the coordinator to
archive this writer externally AFTER final turn; never self-archive in finalization.

Final audit: 33 changed/linked documents, 298 local links, zero missing targets;
37 acceptance rows unchanged; six source/UID hashes verified. Process inspection
found no Godot/check process. Bounded Goal complete; exactly one successor
created as recorded above. All implementation/test operations ended; after this
ID bookkeeping there will be no more repository mutation in this task.

## 2026-09-12 — FINAL R4 contour-data checkpoint from 01a095f2

- Writer: `01a095f2-fec4-7a61-98fc-0ddc1fedb954`.
- Successor: `01a09600-64cf-7842-a12d-2ce241d5587c`, created exactly once
  after bounded Goal closure; must await completed FINAL and external archival.
- Goal: Duskroots from the documented R4 data checkpoint to the next rotation
  boundary, exclusively versioned pure terrain edge/contour data and validation,
  preservation, synchronized documentation and one waiting successor.
- Entry: predecessor 01a095e5 completed its final turn; coordinator 01a07c34
  confirmed terminal Goal, all operations ended and external archival. Own Goal
  set before mutations; no competing writer or subagent.
- Boundary: one independently reviewable sample-classification package complete;
  rotate before adding connected-contour semantics. Not full R4 completion.

### Result, statuses and contract

[Canonical entry/exit, exact algorithm, source scope and evidence](../rebaseline/R4-terrain-contours-v1.md).
Implemented: isolated r4-contours-v1, 250-mm masks, integer/rational edge
crossings, exact shared corner identity and positive-side chunk ownership,
strict factory/classifier validation and tests. Existing TileDescriptor and
WorldAddress reused in derived envelopes; no mutation of WorldChunkState.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. Planned: connected
contours, saddle/equality policy, routes/connectors/resolver, production world
jobs/streaming/rebase/persistence, all content and product M4. Blocked renderer
qualification retains HEIGHT-01/LIGHT-01 FAIL. Four checker flips and separate
24 Compatibility receiver failures are explicitly user-deferred; do not resume
pixel/backend/threshold diagnosis. Unknown: visual/human/organic terrain,
multiplayer, hardware/export acceptance. Deprecated valley/fixture actors,
inventory/farming/schema-2 paths stay removed; retained assets/saves untouched.
World art Planned 0/500, Moosling M4. All 37 acceptance rows unchanged; full
GEN-01/03, TERRAIN-02 and ART-03 stay NOT_RUN. CQ-02–08 and CQ-06 mtime-only
runner provenance remain separate open risks.

### Changed files, preservation and recovery

New game/scripts/world/terrain_contour_data.gd + UID and
new game/tests/test_terrain_contour_data.gd + UID. Existing tools/check.py gains
one named suite. r4-hierarchy-v1, WorldChunkState, Surface/TileDescriptor/
SurfaceConnector, v1 tests/goldens, WorldRoot/ChunkManager, input/physics/camera,
quality_v5/body-rift/HQ-v3 HUD and assets preserved. Only tests enter the new
adapter; it reads generator sample/border APIs, never calls chunk generate.
No deleted source, production consumer, user-save read/write or new dependency.

External checkpoint `/Users/christiandreger/Desktop/Duskroot_Backups/r4-contours-20260912-161119/`:
184 verified pre-edit copies; source-before.json 24,214 entries, 24,213 unchanged
and only tools/check.py intentionally changed. Six predecessor final-source
hashes verified before edits. 79 old aggregate logs retained; import.log,
focused-1.log/2.log, aggregate.log, contour-oracle.py/json, preservation.json,
final-source-hashes.json and final-verification.json retain evidence.
Restore only individually reviewed copies; never whole checkout or user saves.

### Validation and exact missing evidence

Focused 223/223 PASS, then 228/228 PASS after independent full envelope hash,
endpoint/coincident and real seam crossing additions; no failed attempt.
Final python3 tools/check.py exit 0: 6,494 Godot / 27 Python PASS (28.779 s
Python); import and Asset Lab smoke PASS; unchanged generator 117/117 PASS.
Two test threads match serial; no real job lifecycle or loading is claimed.
Four sizes, negative/far/extreme boundaries, unique corner owner, full shared
edge records, order, random/caller/result isolation and invalid inputs tested.
No graphical/checker/backend run. No connected-curve/mesh/collision, organic
art/visual/human, production streaming/save/rebase, hardware, multiplayer or
export test. Passing this package grants no traversable surface.

### Exactly next smallest package

After the full single-writer gate, own explicit rotation Goal and mandatory
bootstrap, implement only bounded pure-data contour connectivity, with explicit
saddle/equality/segment ownership policy and version before edits. Existing
r4-hierarchy-v1 and r4-contours-v1 semantics and independent goldens are frozen.
New semantics require explicit versioning. Reuse current addresses/edges;
no second world model, geometry, renderer, streaming/save/rebase attachments,
traversable readiness, routes/population/assets or deferred R3 diagnosis.
Require independent topology/seam/corner/order/domain/invalid-input proof,
scoped checkpoint, meaningful regression, preservation/caller audit and
synchronized domain/issues/development/milestone/validation/global docs.

### Writer termination

Owned session 24549 (import/focused) and 96221 (aggregate) completed; focused-2
completed synchronously. No background operation or subagent. Only final
static verification and successor-ID bookkeeping remain; no more source edits
or tests. Complete the bounded Goal and create exactly one waiting successor,
record ID, stop after FINAL. Ask coordinator 01a07c34 to externally archive
this writer AFTER completed final turn; never self-archive in finalization.

Final static audit: 37 synchronized documents, 323 local links, zero missing
targets; all 37 acceptance rows unchanged; ten final source/UID hashes verified.
Goal is complete; exactly one waiting successor exists. All owned executions
are terminal. No further source/test work; external archival requested only
after this final turn completes.

## 2026-09-12 — FINAL R4 regular-cell connectivity checkpoint from 01a09600

- Writer: `01a09600-64cf-7842-a12d-2ce241d5587c`.
- Successor: `01a0960f-bf82-78e2-894f-87faa6f57a17` (sole waiting successor).
- Goal: only versioned pure contour incidence through this rotation boundary,
  independent tests, preservation and synchronized final checkpoint.
- Entry: predecessor 01a095f2 final turn completed; coordinator 01a07c34 confirmed
  Goal complete, all operations terminal, external archival (`archived=true`)
  and sole writer release before this writer's Goal and mutations.
- Boundary: one independently reviewable regular-cell incidence package complete;
  rotate before cross-cell assembly. This is not full R4/project completion.

### Actual contract and status

[Canonical version, source scope, entry/exit and evidence](../rebaseline/R4-contour-connectivity-v1.md).
Implemented: separate `r4-connectivity-v1`, identity SHA256(CONTRACT|contour
identity); existing source cell envelope unchanged; strict regular levels pair
their two edge points into undirected cell-owned segments. All equalities and
saddles remain explicitly unresolved, without segments or a chosen diagonal.
Segment key includes identity/existing address/level. Source edge/corner keys,
fractions and ownership are retained; no along-edge equality segment is emitted.
No SurfaceConnector travel edge, WorldChunkState attachment or competing model.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. Planned: cross-cell
assembly, saddle/equality resolution, geometry/resolver, production world jobs,
streaming/rebase/save, routes/content and product M4. Blocked: renderer
qualification retains HEIGHT-01/LIGHT-01 FAIL. Four checker boundary pixels and
24 separate Compatibility receiver errors stay user-deferred: no further
probe, backend repetition, threshold experiment or repair. Full ART-03,
GEN-01/03 and TERRAIN-02 NOT_RUN; all 37 acceptance rows unchanged.
Unknown: organic/visual/human, multiplayer, hardware/export acceptance.
Deprecated valley/fixtures/inventory/farming/schema-2 runtime remains removed.
World art Planned 0/500, Moosling M4 and CQ-02–08/CQ-06 provenance risks unchanged.

### Changed files and preservation

New game/scripts/world/terrain_contour_connectivity.gd + UID and
new game/tests/test_terrain_contour_connectivity.gd + UID; tools/check.py has
one suite-registration line. No prior world module, golden or contract source
changed. Only tests call the new module; it adds one isolated contour adapter
caller. No production scene/renderer/WorldRoot/ChunkManager/persistence edge.
No deletion, asset generation/integration, user-save access or new dependency.
Quality_v5/body-rift/HQ-v3/player/input/physics/camera/assets byte-preserved.

External checkpoint `/Users/christiandreger/Desktop/Duskroot_Backups/r4-connectivity-20260912-162631/`:
115 verified selective copies; source-before.json 24,218 entries, 24,217
unchanged, only tools/check.py intentionally changed. Ten predecessor source
hashes verified before edits. Fourteen final source/UID hashes; independent
connectivity-oracle.py/json, import.log, focused-1.log/2.log, aggregate.log,
old-logs/, caller-audit.txt and preservation.json retain evidence.
Restore only individually reviewed copied files; never whole checkout or saves.

### Validation and limits

Focused 357/357 PASS, final 364/364 PASS after explicit E/W seam and real
endpoint/coincident-rejection cases; no failed attempt. Full required aggregate
exit 0: 6,858 Godot / 27 Python PASS (29.161 s Python), import and Asset Lab
smoke PASS. Unchanged hierarchy 117/117 and contours 228/228 PASS.
Independent full connectivity/source-envelope and hierarchy chunk goldens;
all binary masks and 65 equality-containing ternary patterns, asymmetric
saddles, 17-level bounds and mixed equal/regular levels; real nonempty N/S and
E/W seam points with distinct segment owners; 8/16/32/64 partition boundaries,
negative/far/extreme addresses and source corner parity. Fresh/reverse order,
random/caller/result isolation, invalid inputs and two test threads pass.
Threads are pure-data evidence, not real worker/job/load/save/rebase acceptance.
No geometry/collision, global curve, slope/water or unsampled bilinear-field
claim. No graphics/checker/backend run, visual/human, multiplayer, hardware or
export validation. Surfaces remain non-traversable.

### Exactly next smallest package

After completed final turn, terminal Goal/operations, externally confirmed
archival and sole writer release, set own explicit rotation Goal. Read the
mandatory bootstrap in order and the new canonical contract above.
Next: separately versioned pure incidence assembly for at most four adjacent
existing addressed cells. Define exact allowed patch shapes/bounds, membership,
identity/order, shared endpoint incidence and patch-boundary/unresolved-neighbor
semantics BEFORE edits. Retain distinct cell-owned segments and reject duplicate
cells/segments, mixed identities, nonadjacent/invalid data and inconsistent
shared source records. Missing context is not a termination or closure proof.
No saddle/equality resolution; freeze all three existing v1 contracts/goldens.
Independent seam/corner/negative/far/extreme, permutation/reconstruction, domain
isolation and invalid-input tests; scoped checkpoint, proportionate regression,
preservation/caller audit and domain/issues/logs/global synchronization.
No production geometry, renderer, streaming/rebase/save attachment, traversal,
assets or population. R3 deferral and all existing human/visual gates persist.

### Writer termination

Import session 72725 completed; focused attempts completed synchronously;
aggregate session 97799 completed exit 0. No background operation or subagent.
Only final static documentation/hash verification, Goal/successor/ID bookkeeping
remains; no more source/test work. Exactly one waiting successor; record its
ID and finalize. Coordinator 01a07c34 must archive this writer externally AFTER
completed final turn, never self-archive in finalization.

Final static audit: 38 synchronized documents, 348 local links, zero missing
local targets; all 37 acceptance rows unchanged and 14 final source/UID hashes
verified. All owned executions are terminal. Process 7826 is an unrelated
pre-existing /Applications/Godot.app instance started 16:10:08, before this
task; it was neither launched nor stopped here. No owned Godot/check process
remains. Only single-successor/Goal/final-ID bookkeeping remains.

Exactly one read-only successor was created as recorded above. All source,
test and documentation work is complete; final verification passed. The bounded
Goal is to be closed before FINAL and external archival. No repository mutation
will follow this final bookkeeping. The successor may not write before the
full gate, including externally confirmed archival after this final turn.

## 2026-09-12 — FINAL R4 bounded incidence checkpoint from 01a0960f

- Writer: `01a0960f-bf82-78e2-894f-87faa6f57a17`.
- Successor: `01a0963f-2f72-7450-9632-c60311920cc7` (exactly one, read-only until the full gate).
- Goal: only separately versioned bounded incidence assembly, independent
  validation, preservation and synchronized rotation checkpoint. Following-task
  creation is deliberately outside the Goal's fulfillment criteria.
- Entry: predecessor 01a09600 completed FINAL, terminal Goal/operations and
  externally confirmed archival; coordinator 01a07c34 released this writer.
- Boundary: one independently reviewable data slice; stop before components.

### Implemented behavior and preserved limits

[Canonical source scope, strict contract, attempts and next package](../rebaseline/R4-contour-incidence-v1.md).
New TerrainContourIncidence validates existing connectivity envelopes against
at most four existing cell addresses. Accepts only singleton, horizontal/vertical
pair or complete 2x2; rejects holes, duplicates, foreign identities/versions,
invalid data and inconsistent source records. Shared corners/edges/point
references deduplicate; distinct cell-owned segments remain unchanged.
Patch boundary, global domain boundary and supplied equality/saddle-unresolved
neighbor context stay explicit. No contour termination/closure, geometry,
SurfaceConnector travel, WorldChunkState attachment or new world model.

R0–R2 Implemented; R3/R4 and product M0/M1 Partially Implemented. Planned:
components/global curves, saddle/equality resolution, geometry/resolver,
production jobs/streaming/rebase/save, traversal, routes/population and product M4.
Blocked: renderer acceptance retains HEIGHT-01/LIGHT-01 FAIL. Four checker
pixels and 24 separate receiver failures remain explicitly user-deferred:
no probe/backend/threshold/rework. Full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN;
all 37 acceptance rows unchanged. Unknown: organic/visual/human, multiplayer,
hardware/export. Deprecated valley/fixtures/inventory/farming/schema-2 runtime
remains removed. World art Planned 0/500, Moosling M4, CQ-02–08/CQ-06 unchanged.

### Scope, foreign work and preservation

Only own source changes: new game/scripts/world/terrain_contour_incidence.gd,
new game/tests/test_terrain_contour_incidence.gd plus their UIDs; one suite line
in tools/check.py. No prior world module or independent golden changed. Three
prior v1 contract documents are byte-identical. Only the new test calls this
module; it alone adds an isolated connectivity-cell caller. No deletion,
production scene/renderer/input/physics/HUD change, new dependency or save access.

Two separately user-authorized Slime/Moosling work turns overlapped this writer.
Both times preservation checks detected foreign mutations; this writer stopped
all own operations/edits and waited read-only for explicit coordinator release
after true foreign FINALs. It never contacted/influenced the Slime task or
changed its files/processes. The Application-Shell task is separate/read-only,
completed with zero changes/tests/background processes; no integration here.
Final release followed foreign completed FINAL at 1789226395. Only pre-existing
user editor 7826 remained; it was not started or stopped here.

Foreign art/source/skill deltas are a separately authorized baseline, never own
R4 work or artistic acceptance. Final **25,917 source/art/tool/skill entries are
unchanged** during the completed regression. Active quality_v5/body-rift/HQ-v3,
player/input/physics/camera remain preserved. External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-incidence-20260912-164259/`.
Initial 24,237 hashes/118 verified copies; resumed baselines and document copies;
all attempts, independent incidence-oracle.py/json, caller-audit and final hashes.
Restore only individually reviewed files; no wholesale restore or user saves.

### Actual validation and failed attempts

Final focused2 **371/371 PASS**. Nine independent full Python integer/Fraction/
SHA256 envelope goldens: nonempty N/S/E/W seams, real unresolved neighbor,
negative/far/outer-domain crossings, equal corner/coincident observations.
All permutations, fresh reverse reconstruction, four partition sizes, signed
closed corners, random/caller/result/factory isolation and hostile inputs pass.
Upstream exhaustive saddle/equality classifications are preserved; no natural
strict saddle assembly fixture or unsampled bilinear/geometry proof is claimed.

Final aggregate4 **Exit0; 7,229 Godot /27 Python PASS** (28.725s Python),
import/Asset Lab smoke PASS. Hierarchy 117, contours 228, connectivity 364 and
incidence 371 all PASS. No R3 graphics/checker/backend run. No real production
worker/stream/load/save/rebase, visual/human, multiplayer, hardware/export test.

Retained: focused1 371checks/1FAIL because Godot refused the negative test's
String write to an integer Array; corrected test mutation, no algorithm repair.
Aggregate1/3 each controlled Exit143 after separate concurrent writer detected;
neither is an exclusive preservation/aggregate PASS. Aggregate2 Exit1: all 371
incidence checks passed but summary format was wrong; corrected only the new
suite's print line to match the unchanged strict runner. Aggregate4 is final.
Pre-freeze oracle coordinate-domain correction and resumed-document audit
relative-path correction are also recorded in the canonical attempt history.

### Exactly next smallest package

After complete single-writer gate, own Goal and mandatory ordered bootstrap:
separately versioned pure connected-component membership over ONE validated
incidence-v1 patch, still maximum four cells. Define exact source scope, input
bounds/validation, canonical component IDs/sorted segment members, context
propagation and entry/exit BEFORE edits. Group existing segment keys only.
No global closure/termination, path/curve geometry, saddle/equality resolution,
travel or production readiness. Reject forged/dangling/duplicate incidence and
mixed identities. Freeze all four current contracts and independent goldens.
Independent nonempty components/seams/boundaries, negative/far/extreme,
permutation/reconstruction/domain-isolation and invalid-input tests; scoped
backup, meaningful regression, caller/preservation audit and synchronized docs.
No assets, renderer, Application-Shell integration, streaming/rebase/save,
traversal, routes/entities/resources/inventory or deferred R3 diagnosis.

### Writer termination and final gate

All owned sessions terminal: import29486 Exit0, focused5086 Exit1, focused17364
Exit0, aggregate63338 Exit143, aggregate10688 Exit1, aggregate99679 Exit143,
aggregate95056 Exit0. No background operation, subagent or recurring monitor.
No additional source edits or tests. Final static document/link/hash/acceptance
verification remains before bounded Goal completion. Then create exactly one
waiting successor, record its ID, FINAL and stop. Coordinator 01a07c34 externally
archives this writer only AFTER completed final turn; never self-archive here.

Finalization clarification: aggregate-4 and the immediate 25,917-entry unchanged
hash check are time-bound technical evidence. A later independent animation
user turn changed three animation SKILL.md files and added moosling_refine.py;
this writer paused finalization without another test or edit until coordinator
release after completed FINAL at 1789226930. Final current baseline: **25,918
entries**, separately preserved in resumed-3-source-before.json. All **18 tested
R4 source/UID/runner hashes remain identical** to aggregate-4. The exact four
foreign path deltas are in final-foreign-delta.json; no R4-relevant source change,
so no further aggregate was run. Foreign art/skill work is not R4 output or
approval. Final current preservation is separate from the earlier timed run.

Final static gate PASS: 38 synchronized R4 documents, 358 local links, zero
missing targets; all 37 acceptance rows unchanged; 18 tested R4 source hashes
and all 25,918 current baseline entries verified. No own operation remains.
The bounded implementation/validation/documentation Goal is achieved; following
creation and ID bookkeeping are outside its completion criteria. No more source
edits or tests; final external archival must follow the completed final turn.

Bounded Goal is complete. Exactly one waiting successor was created and recorded.
All own operations are terminal; no more edits/tests after this bookkeeping.
External archival is requested only after this writer completes its final turn.

## 2026-09-12 — FINAL Application-Shell-Planintegration documentation slice

- Writer: `01a09623-c753-7242-b1b0-531a56f36b59`;
  coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
- Entry: coordinator explicitly confirmed prior R4 writer
  `01a0960f-bf82-78e2-894f-87faa6f57a17` complete/terminal/archived and
  Slime-Animationssession `01a09601-01d2-7850-8a4b-ad008b6fa60b` complete/idle.
  R4 successor `01a0963f-2f72-7450-9632-c60311920cc7` remains read-only until
  coordinator grants its writer entry. This record grants no permission.
- Goal: integrate existing read-only Application Shell analysis into canonical
  documentation and perform static checks only; no runtime implementation.
- Result: M0 specification integration `Implemented`; Startup/Input
  `Partially Implemented`, existing schema-3 local save `Implemented` only
  in its prior evidenced scope; Settings, audio/display adapters, local catalogue
  and real world loading remain `Planned`.
- All runtime slices, including Settings core, wait for accepted R4 as post-R4/M2
  work. No early entry is implied. Multiplayer M7; hardware/export M8.
- Files/checks: [complete 30-file report and static evidence](validation-log.md#2026-09-12--application-shell-documentation-gate).
  Existing Markdown only; no source/asset/skill/config/save mutation, imports,
  runtime tests or background processes. No new successor created.
- Risks: UI-008/UI-009 unimplemented, DOC-APP-001 engine compatibility Unknown;
  CQ-03/06/07 and deferred R3 visual findings unchanged. All new runtime checks
  NOT_RUN; existing 37 v2 acceptance rows are not promoted.
- Next work: coordinator may return sole writing to the existing R4 successor
  for the bounded connected-component data package recorded in
  [open work](../../../Project_Knowledge/project-state/03-open-work.md).
  Shell runtime remains phase-gated; this slice does not change that package.
- Preservation/rollback: only the listed documentation files were edited;
  source findings were read without modifying runtime or user data. No on-disk
  backup/checkpoint was created in this documentation-only slice. Pre-edit
  document content and exact generated diff were held in the active tool session;
  this is not a durable restore artifact.
- Exit: final static checks PASS (30 documents, 304 local links, 35 heading
  links; zero link/status errors, 37 distinct v2 IDs). Goal closure precedes
  final coordinator handoff.
  No operation/background process is left running; no autonomous successor.

## 2026-09-12 — FINAL bounded R4 component membership

Writer: `01a0963f-2f72-7450-9632-c60311920cc7`.
Predecessor: `01a0960f-bf82-78e2-894f-87faa6f57a17`.
Successor: `01a0965f-50ed-7c00-8ddf-36077ae487a4` (read-only waiting).
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.

### Goal, gate and protected baseline

Own bounded Goal covers one pure component-membership slice, independent checks,
regression, preservation/caller audit and synchronized rotation checkpoint.
Successor creation is outside its completion criteria. Entry was read-only until
coordinator confirmed predecessor FINAL completed, Goal complete, all operations
terminal and externally archived. The intervening Application-Shell writer
01a09623 then had its exclusive documentation slot and completed/closed its Goal,
reported zero background operations and was externally archived. Fresh coordinator
sole-writer release followed. Shell's 30 document changes and legitimate Slime/
Moosling/skill work are authorized baseline, never R4 work. Animation task
01a09601-01d2-7850-8a4b-ad008b6fa60b was never contacted or influenced.
Passive process checks retained user editor PID 7826 unchanged.

Read mandatory bootstrap, actual current FINAL/Shell/status/issues/logs,
world-generation/building/testing domains, all four frozen contracts and actual
WorldAddress/Surface/TileDescriptor/SurfaceConnector and consumers. No Data/
conductor; no subagents justified for this bounded single-module work. No
animation/persistence/UI implementation context was expanded beyond preservation
and the required Shell phase boundary.

### Implemented and unchanged boundaries

New `game/scripts/world/terrain_contour_components.gd` with `membership(patch)`;
new focused test and two UIDs; one `tools/check.py` suite registration.
Separate version `r4-components-v1`, identity SHA256(contract + | + incidence
identity). Exactly one canonical incidence-v1 envelope, max four cells; strict
bounded reconstruction through existing assemble and exact full comparison.
Reject noncanonical/forged/dangling/duplicate data and mixed identities.
Output retains the entire fresh unchanged source. Components group existing
segment keys through shared endpoints, preserving owners. Canonical component
key binds identity, patch_key and sorted members. All key arrays/component order
are canonical; context_point_keys reference existing non-regular context slots.
Unattached unresolved observations remain source data. No global contour ID,
closure/termination, path/orientation/geometry or saddle/equality resolution.
[Full frozen input/output and acceptance contract](../rebaseline/R4-contour-components-v1.md).

R0–R2 Implemented; R3/R4 and product M0/M1 Partially Implemented. Full
GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL. All 37 acceptance
rows preserved. Four checker pixels and 24 separate receiver failures remain
user-deferred: no diagnosis/probes/backend repeats/threshold experiments/repair.
World art Planned 0/500, Moosling M4, CQ-02–08/CQ-06 provenance and Shell risks
unchanged. Shell runtime Planned after accepted R4/M2; M7 multiplayer, M8 release.
No assets/entities/resources/inventory, renderer/physics/streaming/rebase/save,
travel or production attachment. Preserved quality_v5, body-rift, HQ-v3,
input/physics/camera and all legitimate animation/Shell changes; no user saves.

### Actual evidence and retained attempts

Focused-2: 608/608 PASS. Fourteen full independent Python integer/Fraction/SHA256
goldens, pairwise equivalence closure independent of engine traversal. Nonempty
N/S and E/W seam joins, two distinct components at region seam (-1022,-257),
real unresolved neighbor, empty/coincident/equal-corner observations, far patch
and all four actual signed domain crossings. Four partition sizes, all input
cell permutations, dictionary insertion order, fresh/reverse reconstruction,
random-domain/query order and caller/result/factory isolation, hostile inputs.
No natural strict saddle fixture claimed; upstream exhaustive tests preserved.

Aggregate-1: Exit0, 7,837 Godot /27 Python PASS (29.311s Python); import and
Asset Lab smoke PASS. Hierarchy117/Contours228/Connectivity364/Incidence371/
Components608 all PASS. No graphics/visual/human, real multiplayer/hardware/
export or production worker/loading/persistence/streaming/rebase proof.

Oracle first adapter attempt failed because lists were not hashable coordinate
keys; new adapter normalized to tuples. Initial narrow multiple-component search
found none; targeted 64-cell-region seam search found an actual fixture.
No terrain/code/threshold/golden changes. Focused-1 compile failed due inferred
component_key type; process safely stopped Exit130. Explicit String annotation
fixed compilation; focused-2 and aggregate-1 passed. Import Exit0 alone was not
reported as a successful focused compile. All attempt evidence is retained.

### Preservation, recovery and caller audit

External `/Users/christiandreger/Desktop/Duskroot_Backups/r4-components-20260912-175113/`:
134 verified pre-edit copies, 25,918 baseline entries, 18 verified predecessor
source hashes, 37 acceptance rows; source-before/after-tests, preservation.json,
22 final source/UID/runner hashes, complete oracle.py/json, import/focused logs,
aggregate-1.log and caller-audit. Individual reviewed file recovery only;
no whole-checkout restore or protected save access.

Final source comparison: 25,917/25,918 prior entries unchanged; sole existing
source edit tools/check.py, four new module/test/UID files, zero missing files.
All FOUR predecessor contract documents and source/goldens byte-identical.
Only tests call Components; it alone adds a bounded Incidence.assemble consumer.
No WorldRoot/ChunkManager/SurfaceConnector/renderer/persistence consumer, no dead
source deletion. No new foreign source mutations detected during this slice.
Affected domain/decision/issue/progress/milestone/global docs synchronized;
full document/link/acceptance/source audit recorded in final-verification.json.

### Exactly next smallest package

Separately versioned bounded two-patch component composition over exactly two
nonoverlapping, side-adjacent full 2x2 patches (combined 4x2 or 2x4, eight cells
maximum). Consume the existing validated components-v1 envelopes and existing
endpoint keys only. Before edits define exact pair validation, canonical input/
output identity/order, ownership and interface-context reconciliation; preserve
both complete input sources without rewriting patch_boundary observations.
Reject overlap/gaps/diagonal contact/mixed identities/forged references. No
queries outside those eight supplied cells and no implicit halo. Join existing
members through shared existing endpoints only; retain equality/saddle and
remaining boundary uncertainty, with no global closure/termination or geometry.
Independent nonempty seam joins and distinct components, negative/far/extreme,
permutation/reconstruction/isolation/hostile-input tests, scoped backup,
regression/caller/preservation audit and synchronized documentation are required.
No production attachment, renderer, streaming/rebase/save, travel, assets,
entities/resources/inventory, animation or Application-Shell runtime.

### Terminal operations and external rotation

Own import session20156 Exit0, failed focused9824 Exit130, focused80103 Exit0,
aggregate4137 Exit0. No owned background operation, subagent or monitor remains.
Final static verification PASS: 38 synchronized documents, 427 local links,
zero missing targets, all 37 acceptance rows unchanged; 22 final R4 hashes and
25,922 post-test source/art/tool/skill entries verified. No Shell contract line
was removed. The bounded implementation/validation/documentation objective is
achieved. Following Goal closure and successor bookkeeping are the only actions
remaining; successor creation is outside the completed objective.
No further source edits/tests. Close Goal truthfully after verification, create
exactly one read-only waiting successor and record its ID. Coordinator must
externally archive this writer AFTER its completed FINAL turn; never self-archive.
The successor must verify current source/docs and wait for that completed FINAL,
complete Goal, terminal operations and fresh coordinator-confirmed external
archival/sole-writer release. Any foreign mutation reinstates read-only waiting.

Bounded Goal is complete. Exactly one read-only waiting successor was created
and its ID recorded above. All own operations are terminal. No more source
edits or tests; coordinator external archival must follow completed FINAL.

## 2026-09-12 — FINAL bounded R4 two-patch composition

Writer: `01a0965f-50ed-7c00-8ddf-36077ae487a4`.
Predecessor: `01a0963f-2f72-7450-9632-c60311920cc7`.
Successor: `01a0966d-7dde-7ca1-b638-84b628e2a39c` (read-only waiting).
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.

### Goal, gate and preserved baseline

Own explicit Goal covers exactly this implementation, independent validation,
preservation/caller audit and synchronized rotation checkpoint. Successor creation
is after Goal completion and outside its criteria. Entry was strictly read-only
until coordinator confirmed predecessor completed FINAL, complete Goal, terminal
operations and external archival, plus fresh exclusive release. Independent
animation task 01a09601-01d2-7850-8a4b-ad008b6fa60b was completed/idle; never
contacted, interrupted or influenced. Application-Shell's 30 completed planning
documents are authorized baseline. Prior editor PID7826 remains untouched.

Read actual mandatory bootstrap/current status/issues/development/milestone/
validation/FINAL including Shell, world-generation/building/testing documents,
five frozen contracts and actual WorldAddress/Surface/TileDescriptor/
SurfaceConnector sources/callers. Data/ has no conductor; no animation/runtime
Shell work. No subagents, bounded module and separate independent oracle.
All 25,922 predecessor source entries and22 R4 hashes matched at entry.
Own baseline25946 adds coverage of24 pre-existing animation-pipeline documents.
205 before copies verified externally before source editing.

### Implementation, validation and limits

Implemented isolated `r4-composition-v1`: exactly two side-adjacent full 2x2
component patches, at most eight supplied cells. Strict full-envelope validation,
original sources/ownership unchanged, separate interface context and pair-scoped
member equivalence. No new samples/halo, global closure/termination or geometry.
All five predecessor contracts, implementations and independent goldens frozen.

Focused-1 **1,124/1,124 PASS**, Exit0. Fourteen complete independent Python
integer/Fraction/SHA256 goldens use member union-find, independently of engine
stack traversal. Actual N/S and E/W joins; two distinct joined groups at negative
region seam; real unresolved interface equality; coincident/empty observations;
far coordinates and actual crossings at all four signed domain edges. All source
cell permutations, reversed pair order/dictionary insertion, four chunk sizes,
reconstruction, random/query/factory/caller/result isolation and hostile inputs.
No natural strict saddle composition fixture claimed; upstream exhaustive
classification tests remain unchanged. No saddle/equality resolution.

Exactly one required aggregate-1 **Exit0, 8,961 Godot /27 Python PASS**
(29.263 s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608; composition1124.
No graphical/checker/backend/threshold run, production worker/streaming/rebase/
loading/save, multiplayer, hardware/export, visual or human acceptance.

Retained oracle attempts: initial candidate labels did not prove emptiness or
boundary crossing. Bounded searches found an actual empty pair and south crossing;
the first explicit all-boundaries assertion failed for the north candidate.
Retained search1 script, then searched at most 256 north positions to find an
actual crossing. No terrain/source/threshold/prior golden changes. Import-1,
focused-1 and aggregate-1 all completed successfully without a Godot test retry.

Preservation: 25,945/25,946 existing entries unchanged; sole existing source edit
is one tools/check.py suite registration. Four new source/test/UID files, zero
deletions. The baseline additionally covers 24 existing animation-pipeline docs.
All five prior contract documents and source/goldens byte-identical; authorized
animation/skills and completed Application-Shell planning preserved. No protected
user-save access. Only the focused test consumes Composition; bounded Components
validation and supplied-context helper reuse add no production caller.

External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-patch-20260912-180921/`;
205 verified before copies, source manifests, oracle/search attempts and complete
JSON outputs, import/focused/aggregate logs, caller review/diffs and final hashes.
Individual-file recovery only, never whole-checkout restore. No subagents: one
bounded module with an independent numerical/reference algorithm sufficed.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels and 24 receiver failures remain deferred. World art Planned
0/500, Moosling M4, CQ-02–08/CQ-06 and Shell risks unchanged. All Shell runtime
including Settings remains Planned after accepted R4/M2; M7 multiplayer, M8 export.

### Source ownership and retained operations

New game/scripts/world/terrain_contour_composition.gd and
new game/tests/test_terrain_contour_composition.gd plus two engine UIDs.
Only existing source change: one tools/check.py suite registration.
Full canonical input validation reconstructs each components-v1 source once;
max8 cell calls. Uses existing WorldAddress integer bounds, shared endpoint keys
and original owners. Separate context helper reads only eight supplied levels;
no new samples, neighbor halo or assembly beyond the frozen four-cell contract.
Both full source envelopes and original patch_boundary contexts remain unchanged.
Identity/component keys bind exact pair coverage, never global persistent curves.

Own import session31421 Exit0, focused83443 Exit0, aggregate35707 Exit0.
All owned operations are terminal; no subagent/background monitor remains.
No foreign source mutations detected. Preservation/rollbacks are per-file;
no whole-checkout restore, protected user-save access or arbitrary source deletion.
The five previous canonical contract documents must remain unchanged even when
this successor advances; historical evidence is not a new instruction.

### Exactly next smallest package

Separately versioned bounded four-patch composition for exactly four full
2x2 component sources tiling one 4x4 square (16 supplied cells maximum), supplied
as exactly two disjoint adjacent composition-v1 pairs. Define canonical leaf
coverage/member identity, pair validation and interface reconciliation before
edits; preserve both complete pair envelopes and all nested original contexts.
Compare the two valid horizontal/vertical pair decompositions independently,
without claiming global curve identity. Reuse existing endpoints/owners only;
no halo, new samples, arbitrary regions, equality/saddle resolution, closure,
termination or geometry. Reject overlaps, gaps, invalid tilings, mixed/forged
sources. Independent complete goldens, nonempty joins/distinct components,
negative/far/domain/isolation/invalid tests, scoped backup, necessary regression,
caller/preservation audit and synchronized rotation documentation required.
No production, renderer, streaming/save/rebase, travel, assets/entities/inventory,
animation or Application-Shell runtime. All six previous contracts/goldens frozen.

### External rotation

Final static document/link/source/acceptance verification is recorded externally
in final-verification.json. After that verification, close the bounded Goal
truthfully, create exactly one read-only waiting successor and record its ID.
No more source edits/tests. Coordinator must externally archive this writer
AFTER the completed FINAL turn; never self-archive. Successor must verify the
completed FINAL, Goal complete, terminal owned operations, confirmed external
archival and fresh sole-writer release. Any new foreign mutation reinstates
read-only waiting without contacting the independent animation session.

### Final static checkpoint

38 synchronized documents, 435 local links with zero missing targets; all37
acceptance rows unchanged. Five frozen contracts and 26 final R4 source/UID/
runner hashes verified; final preservation coverage25,950 entries. Canonical
Application-Shell contract byte-identical, all related phase sections preserved.
All own operations terminal. No foreign source mutation detected; prior editor
untouched. Implementation/validation/documentation objective achieved; Goal
closure and subsequent successor bookkeeping remain. No further source/test work.

Bounded Goal complete (703 s). Exactly one read-only successor created after
Goal closure and recorded above. All own operations terminal. No further source
edits/tests; coordinator archival must follow the completed FINAL turn.

## 2026-09-12 — FINAL bounded R4 four-patch composition

Writer: `01a0966d-7dde-7ca1-b638-84b628e2a39c`.
Predecessor: `01a0965f-50ed-7c00-8ddf-36077ae487a4`.
Successor: `01a0967b-bdfe-7730-87b8-f6fd952efb00` (read-only waiting).
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.

### Goal, entry and protected baseline

Own bounded Goal covers exactly this implementation, independent oracle/review,
focused and aggregate tests, caller/preservation audit and synchronized complete
rotation checkpoint. Creation of a successor follows Goal closure and is outside
its completion criteria. No prior Goal was resumed. Entry remained read-only
until predecessor completed FINAL, Goal complete, terminal own operations and
coordinator-confirmed external archival, followed by fresh sole-writer release.
The independent animation task was completed/idle; never contacted, interrupted
or influenced. Completed Application-Shell planning is authorized baseline.
Only prior user Godot editor PID7826 and background service processes were
observed; no foreign test/generation job. No foreign source mutation detected.

Actual mandatory bootstrap/current status/issues/progress/FINAL including Shell,
affected world-generation/building/testing domains, six frozen contracts and
WorldAddress/Surface/TileDescriptor/SurfaceConnector sources/callers were read.
Data/ has no conductor. No animation skill/body/art work; no Shell runtime work.
25,950 predecessor source entries and 26 R4 hashes matched before editing;
206 selective before copies were verified externally. Source-before includes
legitimate animation tools/skills/docs. Individual-file rollback only.

### Implementation, validation and limitations

Implemented isolated `r4-four-patch-v1`: exactly two validated composition-v1
pairs containing four full 2x2 leaves in one 4x4 square, max 16 supplied cells.
Both complete pairs and nested sources remain unchanged. Separate point context
and leaf-member equivalence are independent of the two legal pair decompositions;
keys bind exact square coverage, never global curves. Six prior contracts,
implementations and goldens remain frozen.

Focused-2 **1,130/1,130 PASS**, Exit0. Independent Python integer/Fraction/SHA256
and pairwise member union-find produced 26 complete envelopes for 13 positions,
both decompositions. Actual inter-pair N/S and E/W joins, two distinct groups
at a negative region seam, real unresolved equality, coincident/empty records,
far coordinates and actual crossings at all four signed domain boundaries.
All leaf-cell permutations in both partitions, pair/source order, Dictionary
insertion, fresh reconstruction, four chunk sizes, corner extremes, random/query
and caller/factory/result isolation, hostile nested envelopes and invalid tilings.
No natural strict saddle fixture claimed; frozen exhaustive upstream tests remain.

Retained attempt: focused-1 had a GDScript parse error from an inferred Variant
in the new test (local p); explicit Dictionary annotation fixed the test only.
The engine returned Exit0 despite parse failure: log inspection rejected that run.
No assertions executed there, no PASS. Import-1 Exit0; focused-2 completed normally.
No algorithm/terrain/threshold/prior-golden change or unrecorded test retry.

Required aggregate-1 **Exit0, 10,091 Godot /27 Python PASS**, import/Asset Lab
smoke PASS. Frozen hierarchy117, contours228, connectivity364, incidence371,
components608, composition1124; new four-patch1130. No graphical/checker/backend
run, production worker/load/save/rebase, visual/human, multiplayer, hardware/export
or fresh runtime-soak acceptance. Aggregate details/logs retained externally.

Preservation:25,949/25,950 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files, zero deleted. All six prior contracts
and source/goldens byte-identical, authorized animation/skills and Shell planning
preserved. No production consumer: focused test -> FourPatch -> Composition
exactly twice; context reads only supplied 16 levels/address validity. No enlarged
Incidence.assemble, new samples/halo, SurfaceConnector travel or second world model.
No dead-code deletion or protected user-save access. No subagents: bounded module,
independent full numerical oracle and separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-four-patch-20260912-182432/`;
206 verified before copies, source manifests, full oracle outputs, import/focused/
aggregate logs, caller/source review and final hashes. Per-file recovery only.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels / 24 receiver errors stay deferred; world art Planned 0/500,
Moosling M4. Shell runtime including Settings remains Planned after accepted R4/M2;
M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; no unsampled-field/geometry/closure proof.

### Owned files and terminal operations

Added game/scripts/world/terrain_contour_four_patch.gd and
 game/tests/test_terrain_contour_four_patch.gd, plus their two engine UIDs.
Only existing source edit: one new suite in tools/check.py. Sources frozen
before aggregate; all 25,954 entries unchanged across the completed run.
All six previous R4 contract documents, implementations and goldens preserved.
Canonical Shell decisions byte-identical; phase sections retained. No deletion,
whole-checkout restore or protected user-save access.

Owned import 63611 Exit0; focused-1 returned Exit0 but its parse-error log means
FAIL, not acceptance; focused-2 session 7087 Exit0; aggregate-1 session 57532 Exit0.
All operations terminal, no background task/subagent or monitor remains.
Aggregate Python 27 tests took 29.403s; complete Godot total 10,091 confirmed from
fresh named suite summaries. No graphical/production-worker/runtime-soak claim.
External source-review.txt and caller-audit.txt retain the focused reasoning and
usage audit; documentation.diff/changed-docs.json identify the document changes.
Final static results and hashes are in final-verification.json.

### Exactly next smallest package

Separately versioned bounded regular-segment adjacency index over exactly ONE
fully validated four-patch-v1 envelope (the same four full 2x2 leaves, max 16 cells).
Define complete source validation, square-bound identity, exact sorted segment/
endpoint/owner references and direct shared-endpoint adjacency before edits.
Preserve the full envelope and all nested observations; index only existing
members/segments/points, never create endpoints or resolve equality/saddles.
Verify both pair decompositions yield the same canonical index while retaining
their full sources. Degree and absent context are observations, never closure,
termination, oriented paths or geometry. Reject forged/dangling/duplicate/mixed
inputs; no arbitrary-region expansion, halo/new samples or production consumer.
Independent complete nonempty/multiple/seam/negative/far/domain goldens,
permutation/reconstruction/isolation/invalid tests, scoped backup, necessary
regression, caller/preservation audit and synchronized FINAL required.
All seven prior contracts/sources/goldens stay frozen. No renderer/R3 graphics,
streaming/save/rebase/travel/assets/entities/inventory/animation or Shell runtime.

### External rotation gate

After the final static check, mark this bounded Goal truthfully complete, create
exactly one read-only waiting successor and record its ID. Then FINAL and stop.
No further source edits/tests. Coordinator must externally archive this writer
AFTER completed FINAL; never self-archive. Successor must verify latest FINAL,
complete Goal, terminal operations, confirmed external archival and fresh
sole-writer release. Foreign changes reinstate read-only waiting. Never contact
or influence independent animation task 01a09601-01d2-7850-8a4b-ad008b6fa60b.

Final-verifier attempt1 was safely interrupted: an external audit helper
reloaded a manifest per path. The retained helper was corrected to load once;
no project source/test/golden changed. Parent Exit0 is not verifier PASS.

### Final static checkpoint

37 synchronized documents,420 local links with zero missing targets; all37
acceptance rows unchanged. Six frozen contracts and30 final R4 source/UID/
runner hashes verified; final preservation coverage25,954 entries. Canonical
Application-Shell contract byte-identical and existing phase sections preserved.
All owned operations terminal, no foreign source mutation detected. Implementation,
independent validation, necessary regression, documentation and rotation checkpoint
achieved. Goal closure and then successor bookkeeping follow; no source/test work.

Bounded Goal complete after711s. Exactly one read-only waiting successor
01a0967b-bdfe-7730-87b8-f6fd952efb00 created after Goal closure. All own
operations terminal; no further source edits/tests. Coordinator external archival
must follow the completed FINAL turn before renewed sole-writer release.

## 2026-09-12 — FINAL bounded R4 regular-segment adjacency

Writer: `01a0967b-bdfe-7730-87b8-f6fd952efb00`.
Predecessor: `01a0966d-7dde-7ca1-b638-84b628e2a39c`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor: `01a0968a-3c60-7751-9346-6065d06eea73` (read-only waiting).

### Gate, Goal and protected baseline

Coordinator confirmed predecessor completed FINAL, completed Goal, all own
operations terminal and external archival AFTER FINAL, then sole-writer release.
Independent animation completed/idle, never contacted or influenced. Completed
Application-Shell planning is authorized baseline. Passive process check shows
prior editor PID7826 and services only. Fresh source hashes matched all25,954
predecessor entries and30 R4 hashes;211 selective before copies verified outside
game. Mandatory actual bootstrap/current status/issues/logs/FINAL including Shell,
seven R4 contracts, world-generation/building/testing domains and source/callers
read. Data/ has no conductor. No animation skills or unrelated domains loaded.
Own explicit Goal scoped exactly this adjacency slice through independent
validation, one necessary aggregate, preservation/caller review, documentation
and full FINAL checkpoint. Any foreign mutation requires read-only waiting and
renewed coordinator release; no whole-checkout restore or user-save access.

### Implementation, independent evidence and limitations

Implemented isolated `r4-adjacency-v1` over exactly ONE fully validated
four-patch-v1 envelope, max 16 supplied cells. Full source retained; exact original
segment/endpoint/owner and leaf/square membership references, direct symmetric
shared-endpoint adjacency, observed degrees. Canonical index agrees across both
pair decompositions; full sources remain distinct. All seven prior contracts,
sources and independent goldens frozen. No global closure/termination or geometry.

Focused-1 **1,495/1,495 PASS**, Exit0. Independent Python integer/Fraction/SHA256
oracle produces 26 COMPLETE outputs for 13 positions / both decompositions.
Pairwise segment endpoint intersections independently check engine point-index
lookup. Five-segment/four-link case rejects transitive clique; multiple groups at
negative region seam, both seam axes, actual equality context, coincident/empty,
far coordinates and all four signed domain crossings. Every leaf-cell permutation
in both decompositions, source/pair reconstruction order, deep Dictionary order,
four chunk sizes/domain corners, RNG/query and caller/factory/result isolation;
forged/dangling/duplicate/mixed/hostile nested observations rejected.
No natural strict saddle fixture claimed; frozen exhaustive classifiers retained.

Exactly one required aggregate-1 **Exit0: 11,586 Godot / 27 Python PASS**;
import/Asset Lab smoke PASS. Prior hierarchy117, contours228, connectivity364,
incidence371, components608, composition1124, four-patch1130 unchanged; adjacency1495.
No graphical/checker/backend, production worker/load/save/rebase, runtime soak,
visual/human, multiplayer, target-hardware or export acceptance.

Retained helper failures: oracle attempt1 Exit1 used a prefix split that matched
a nested source string, causing SyntaxError before evaluation. New external
adapter corrected to newline-anchored split; initial helper retained. Runner
registration helper attempt1 Exit1 StopIteration used an incomplete line match;
no runner mutation occurred until corrected. No Godot test failure or retry,
source-algorithm repair, old golden or threshold change. Import-1 Exit0.

Preservation: 25,953/25,954 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files; zero deleted. All seven prior contract
documents/source/goldens and authorized animation/skills/Shell baseline preserved.
Only focused tests consume Adjacency; exactly one FourPatch.compose validates
at most16 supplied cells. No new samples/halo, alternate world model, production
consumer or SurfaceConnector travel. Independent review in source-review.txt;
caller-audit.txt retains source references. No subagents: narrow module and
independent full numerical oracle with separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-adjacency-20260912-184003/`;
211 verified before copies, manifests, oracle/complete JSON, import/focused/
aggregate logs, retained helper attempts, caller/review and final hashes.
Per-file recovery only; no whole-checkout restore or protected user-save access.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred, world art Planned0/500,
Moosling M4. All Shell runtime including Settings stays Planned after accepted
R4/M2; M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; data proves no unsampled bilinear interiors,
slopes/water, collision/navigation, organic visuals or full R4 acceptance.

### Owned files and terminal operations

Added game/scripts/world/terrain_contour_adjacency.gd,
game/tests/test_terrain_contour_adjacency.gd and their two engine UID files.
Only existing source edit: one tools/check.py suite registration. All seven
previous R4 contract documents, implementations/UIDs and independent goldens
remain byte-identical. Canonical Shell decisions and Shell phase sections remain.
No deletion, asset/animation/physics/input/camera/HUD edit or production consumer.

Own import session19190 Exit0; focused1 session95618 Exit0 with1495/0 summary;
aggregate1 session35174 Exit0 with11586 Godot /27 Python PASS (29.312s Python).
All operations terminal; no background job, subagent or monitor remains.
All25,958 source entries stayed unchanged across aggregate, captured in
pre-aggregate-source.json and source-after-tests.json. Logs and complete oracle
outputs retained, with failed helper attempts explicitly recorded in attempts.txt.
Source-review.txt and caller-audit.txt record scope and independence. Final
source/hash/documentation/acceptance results are recorded in final-verification.json.

### Exactly next smallest package

Separately versioned bounded pure-data hop-distance query over exactly ONE
fully validated adjacency-v1 envelope, retaining its complete source and all
nested observations. Same four full2x2 leaves, max16 cells. Query one existing
regular segment key and an explicit integer hop limit0..15; return exact minimum
shared-endpoint hop layers within the supplied graph, each layer lexically sorted.
No chosen path, orientation, geometric distance or global reachability claim.
Before edits define full Adjacency.index(source.source) reconstruction exactly
once plus frozen _exact comparison, query/index-bound identity, strict limits,
zero-hop behavior and fail-closed foreign/dangling/forged/duplicate inputs.
Only existing direct adjacency may be traversed; preserve unresolved/absent
context as observations, never contour ends, closure or complete-world coverage.
No region enlargement, adaptive queries, new samples/halo or production consumer.
Independent complete distance-layer goldens via a different graph-distance method,
nonempty/multiple/seam/negative/far/domain/zero-limit/unreachable-in-supplied-graph
cases, both decompositions, permutation/reconstruction/random/mutation isolation,
invalid inputs, focused and necessary aggregate, preservation/caller audit and
synchronized FINAL required. All EIGHT prior contracts/sources/goldens frozen.
No renderer/R3 graphics, streaming/save/rebase/travel/assets/entities/inventory,
animation or Application-Shell runtime. No full GEN/TERRAIN/R4 acceptance.

### Rotation and external archival gate

After final static verification, close this bounded Goal truthfully. Only then
create exactly ONE read-only waiting successor and record its ID. FINAL and stop;
no further source edits/tests. Coordinator must externally archive this task
AFTER completed FINAL; never self-archive. Successor verifies newest FINAL,
complete Goal, terminal own operations, confirmed external archival and fresh
sole-writer release before any tests/artifacts/hashes/baseline/mutations.
Animation task01a09601-01d2-7850-8a4b-ad008b6fa60b is never contacted, interrupted
or influenced. Its renewed user activity invalidates exclusivity until a fresh
coordinator gate/preservation reconciliation. Preserve Shell authorized planning;
all Shell runtime stays Planned after accepted R4/M2, M7 peers, M8 hardware/export.

### Final static checkpoint

37 synchronized documents, 427 local links with zero missing targets; all 37
acceptance rows unchanged. Seven frozen R4 contracts and 34 final source/UID/
runner hashes verified; final preservation coverage 25,958 entries. Canonical
Shell decisions byte-identical; existing Shell phase sections retained.
Own import/focused/aggregate and verification operations terminal. No foreign
source mutation detected; prior user editor PID7826 untouched. Implementation,
independent validation, one necessary regression, preservation/caller review,
documentation and complete rotation checkpoint achieved. Goal closure then
successor bookkeeping follow; no additional source/test work in this task.

Goal completed after772s, before successor creation. Exactly one waiting successor
01a0968a-3c60-7751-9346-6065d06eea73 created in saved Farming root, local environment.
This is post-Goal bookkeeping only; no source/test work. Coordinator archival
must follow this writer's completed FINAL before renewed sole-writer release.

## 2026-09-12 — FINAL bounded R4 hop-distance layers

Writer: `01a0968a-3c60-7751-9346-6065d06eea73`.
Predecessor: `01a0967b-bdfe-7730-87b8-f6fd952efb00`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor: creation follows Goal completion; exactly one read-only waiting task.

### Goal, gate, scope and owned operations

Own explicit Goal covers exactly this pure hop-distance slice through validation,
necessary regression, preservation/caller/doc audit and complete terminal checkpoint.
Predecessor completed FINAL verified; coordinator confirmed complete Goal, terminal
own operations and external archival AFTER FINAL with fresh sole-writer release.
Independent animation is completed/idle and never contacted or influenced. All
Application-Shell documentation is authorized baseline; prior editor PID7826
untouched. Fresh source hashes match predecessor; scoped external baseline saved.
Any foreign mutation requires own safe termination and renewed read-only gate.
Mandatory actual bootstrap/current status/issues/logs/FINAL including Shell,
eight contracts, affected world-generation/building/testing and actual callers
read; Data/ has no conductor. No animation or unrelated domain work.

Implemented isolated `r4-hop-distance-v1`: one fully validated adjacency
source, max16 supplied cells, an existing regular start and strict integer
limit0..15. Exactly one Adjacency.index reconstruction plus complete frozen
_exact comparison precedes breadth-first traversal. Full source and all context
remain unchanged. Minimum-distance layers are lexical with exact zero-hop and
empty suffix behavior; identity binds index/start/limit. No selected path,
orientation, geometry, closure, global coverage or production attachment.

Focused-1 **6,165/6,165 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall produce350 COMPLETE query outputs
at13 positions/both decompositions, all35 existing starts at limits0/1/2/3/15.
Full source/output/projection hashes and explicit layers agree. N/S and E/W
seams, negative multiple groups, equally distant neighbors, unreachable supplied
groups, real equality, far addresses and all four signed domain crossings;
empty/coincident and empty corners reject invented starts. Every leaf-cell
permutation in both decompositions, pair/source reconstruction, Dictionary order,
four chunk sizes/domain corners, all integer limits0..15, RNG/query and factory/
caller/result isolation; hostile forged/dangling/duplicate/mixed inputs rejected,
including forged unreachable observations at limit0. No natural strict saddle
fixture claimed; existing exhaustive classifiers/goldens remain unchanged.

Exactly one required aggregate-1 **Exit0:17,751 Godot /27 Python PASS**
(29.396s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 all unchanged. Import1 session91554, focused1
session71354 and aggregate1 session99638 are terminal. No background job,
subagent or monitor. No Godot test failure/retry or algorithm/golden repair.
Pre-run static review corrected only the new copied suite label before tests;
a read-only helper lookup used a missing filename then found verify-final.py
via rg. Both details retained in attempts.txt; no old runner rule was weakened.

Preservation:25,957/25,958 existing entries unchanged; only tools/check.py adds
one suite. Four new source/test/UID files, zero deletions. All25,962 final source
entries stayed unchanged across aggregate. All EIGHT prior contract documents,
sources/UIDs and goldens byte-identical; authorized animation/skills and Shell
planning preserved. Only focused tests call HopDistance; one Adjacency.index
validation adds no sample/halo/production consumer. WorldAddress, Surface,
TileDescriptor and SurfaceConnector callers remain existing semantic/data or
diagnostic paths; no second world model, travel or readiness claim.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-hop-distance-20260912-185558/`:
216 verified before copies; source-before/pre-aggregate/source-after-tests
manifests; complete independent oracle JSON/script, import/focused/aggregate logs,
attempts, source-review/caller-audit, runner/documentation diffs and final verifier.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded module with independent full numerical oracle and separate
reasoning review; unrelated domains, animation authoring and MCPs not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred with no graphics/threshold run.
World art Planned0/500; Moosling M4. All Shell runtime including Settings remains
Planned after accepted R4/M2; M7 multiplayer, M8 hardware/export. No assets,
entities/resources/inventory, animation, production worker/load/save/rebase,
unsampled bilinear interior/slopes/water, collision/navigation, organic visual,
human, runtime soak, real peer, target-hardware or export acceptance.

### Exact owned file changes

Added game/scripts/world/terrain_contour_hop_distance.gd,
game/tests/test_terrain_contour_hop_distance.gd and their two engine UID files.
Only pre-existing source edit is one tools/check.py suite registration.
Eight earlier R4 contract documents, source/UIDs/goldens frozen. Canonical
Shell decisions byte-identical and existing Shell phase sections preserved.
New contract: Documentation/rebaseline/R4-contour-hop-distance-v1.md;
affected domain/issues/development/milestone/validation/global state synchronized.
Complete changed-docs.json/documentation.diff and final-verification.json reside
in the external checkpoint. No deleted file, active-art/player/input/physics/
camera/HUD edit, production consumer or protected user-save access.

### Exactly next smallest package

Separately versioned bounded two-start minimum-hop layers over exactly ONE
fully validated adjacency-v1 envelope (same four full2x2 leaves, max16 cells).
Exactly two distinct existing regular start keys and strict integer limit0..15.
Before source edits freeze one Adjacency.index(input.source) reconstruction plus
complete _exact comparison, canonical sorted starts, index/query-bound identity,
zero-hop behavior and exact minimum-distance layers. For each returned existing
segment retain ALL equally nearest supplied starts, lexically sorted, without
choosing a path or direction. Both complete sources/decompositions are preserved.
Use only supplied direct adjacency; no new samples/halo/regions, equality/saddle
resolution, geometry, global reachability/closure, navigation or production.
All NINE prior contracts/sources/UIDs/goldens remain byte-identical. Independent
complete goldens with a different distance method; ties, disconnected groups,
zero/max limits, both decompositions, negative/seam/far/domain, permutation,
reconstruction/random/mutation isolation and hostile inputs. Fresh external
baseline, focused and necessary aggregate, caller/preservation/doc checks and
terminal FINAL checkpoint required. No R3 graphics, animation, assets/entities/
inventory, Shell runtime, streaming/rebase/save or full GEN/TERRAIN/R4 acceptance.

### External archival and rotation

After final static verification, close this bounded Goal truthfully. Create
exactly ONE read-only waiting successor only after Goal closure, record its ID,
send FINAL and stop; no more source edits/tests. Coordinator must EXTERNALLY
archive AFTER completed FINAL; never self-archive. Successor waits for complete
Goal, terminal own operations, completed FINAL, confirmed external archival and
fresh sole-writer release before tests/artifacts/hash baselines/mutations.
Animation01a09601-01d2-7850-8a4b-ad008b6fa60b is never contacted/interrupted/
influenced; renewed user activity invalidates exclusivity until fresh gate and
preservation reconciliation. Preserve Shell baseline and all phase limits.

### Final static checkpoint

37 synchronized documents,434 local links with zero missing targets, all37
acceptance rows unchanged. Eight frozen R4 contract documents and38 final source/
UID/runner hashes verified; final preservation covers25,962 entries with zero
unexpected deltas. Canonical Shell decisions byte-identical, existing phase
sections retained. All owned import/focused/aggregate operations terminal;
no foreign source mutation, background job, subagent or monitor. Prior user
editor PID7826 untouched. Implementation, independent validation, one necessary
regression, caller/preservation audit, documentation and terminal rotation
checkpoint achieved. Goal closure then successor bookkeeping follow; no further
source edits/tests in this task.

Bounded Goal complete after734s. Exactly one read-only waiting successor
01a09699-b430-74d0-b773-de913547709b created AFTER Goal closure. All owned
operations terminal; no further source edits/tests. Coordinator external archival
must follow this writer's completed FINAL before fresh sole-writer release.

## 2026-09-12 — FINAL bounded R4 two-start minimum-hop layers

Writer: `01a09699-b430-74d0-b773-de913547709b`.
Predecessor: `01a0968a-3c60-7751-9346-6065d06eea73`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor creation follows Goal completion; exactly one read-only waiting task.

### Goal, gate and scope

Own bounded Goal covers exactly this pure two-start slice through independent
validation, required regression and explicitly authorized retry, caller/preservation/doc audit and full
terminal checkpoint. Successor creation is outside fulfillment criteria.
Completed predecessor FINAL verified; coordinator confirmed complete Goal,
terminal owned operations, external archival AFTER FINAL and fresh sole-writer
release. Animation completed/idle, never contacted or influenced. Shell's
30 documents are authorized baseline. Fresh passive process check showed only
prior user editor PID7826 and services; foreign mutation requires own safe
termination then read-only until fresh coordinator release. Current source/
hashes matched predecessor;223 external before copies verified before edits.

Implemented isolated `r4-two-start-v1`: exactly two distinct regular starts,
one fully reconstructed/validated adjacency envelope, max16 supplied cells and
strict integer limit0..15. One Adjacency.index call plus frozen full _exact
comparison precedes traversal. Both minimum distances and ALL equal nearest
starts are retained, lexical; full source/context and both decompositions
preserved. No selected path, orientation, geometry, closure or production.

Focused1 and final Focused3 **9,270/9,270 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall generate620 COMPLETE outputs at
13 positions/both decompositions, all62 valid unordered pairs per decomposition
at0/1/2/3/15. Explicit layers/full-output/source/projection hashes agree.
144 tied rows and12 max-limit queries omitting unreachable supplied segments.
N/S and E/W seams, negative multiple groups, equality/coincident/empty, far
addresses and all four signed domain crossings; every leaf permutation in both
partitions, pair/source rebuilding, deep Dictionary order, four chunk sizes/
domain corners, all integer limits0..15, RNG/query and factory/caller/result/
start-array isolation. Hostile forged/dangling/duplicate/mixed inputs fail
closed even at0 or in unreachable observations. Start swap preserves independent full output. Final exact-byte Focused3 took
71.33s (user70.62/sys0.51), below unchanged90s. Focused2 took71.40s.
No natural single-segment or strict saddle fixture claimed; a conditional single-segment assertion is not exercised by the far fixture. Frozen exhaustive classifiers remain unchanged.

Coordinator-authorized aggregate2 **Exit0: 27,021 Godot /27 Python PASS**
(29.403s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 and hop-distance6165 unchanged. Import1 session20396,
focused1 session34398, focused2 session23755, focused3 1500, failed aggregate1 session83105
and aggregate2 80188 terminal. No background job,
subagent or monitor. Aggregate1 Exit1 timed out on the new suite at the unchanged90s runner limit;
no PASS for that attempt. The runner does not persist timeout partial stdout;
the timeout diagnostic and full passing focused1 log remain. Final focused2
removes redundant second queries: swapped inputs directly match independent
complete goldens. All620 goldens/coverage and runner90s preserved; all assertions retained, including the unexecuted single-segment scaffold. No algorithm repair or golden/threshold change.
Coordinator explicitly authorized exactly one justified aggregate retry. Bootstrap combined reads exceeded output budgets; relevant contracts
were reread in portions, large golden literal excluded from later source reads.
Data/ absent. Attempts retained; no failed output or prior log overwritten.

Preservation:25,961/25,962 prior source entries unchanged; only tools/check.py
adds one suite. Four new source/test/UID files, zero deletions. All25,966 source
entries unchanged across final aggregate. All NINE earlier R4 contract documents,
sources/UIDs/goldens byte-identical; authorized animation/skills and Shell baseline
preserved. Only focused tests call TwoStart. Actual WorldAddress/Surface/
TileDescriptor/SurfaceConnector callers remain existing data/diagnostic paths;
no second world model or travel/readiness claim. No old source deletion.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-20260912-191356/`:
223 verified before copies, source-before/pre-aggregate/source-after-tests/
source-current and predecessor/final hashes, acceptance rows, complete oracle
JSON/script, goldens.gd.txt, import/all three focused/both aggregate logs, attempts, source-review/
caller-audit, runner/documentation diffs, changed-docs and final verifier/report.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded single-module work with independent full numerical oracle
and separate reasoning review. Unrelated domains, animation skills and MCPs
were not loaded; actual bootstrap/Shell/world-building/generation/testing and
source contracts/callers supplied the relevant context.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, Moosling M4. ALL Shell runtime including Settings stays
Planned after accepted R4/M2; multiplayer M7, hardware/export M8.
No assets/entities/resources/inventory/animation, production worker/streaming/
load/save/rebase, unsampled bilinear fields/slopes/water, collision/navigation,
organic visuals, human, live peer, target-hardware or full GEN/TERRAIN/R4 acceptance.

### Exact owned changes

Added game/scripts/world/terrain_contour_two_start.gd and
game/tests/test_terrain_contour_two_start.gd plus their engine UID files.
Only existing source edit: one tools/check.py suite registration.
New contract Documentation/rebaseline/R4-contour-two-start-v1.md;
affected domains/issues/logs/milestones/global state synchronized. Exact paths
and diffs in changed-docs.json/documentation.diff and runner.diff.
Nine previous contract documents and all source/UIDs/goldens frozen.
Shell decisions/phase sections unchanged; no active art/player/HUD/input/
physics/camera/persistence/production source edit or protected-save access.

### Exactly next smallest package — Planned

Separately versioned bounded summary of ONE completely validated two-start-v1
query envelope: per-layer segment counts split by one nearest supplied start
versus a tie between both starts. Retain the ENTIRE source query unchanged;
summary/query-bound identity, exact limit+1 bins, zero-hop and empty suffixes.
Before source edits define one TwoStart.query reconstruction with its supplied
adjacency/start pair/limit plus frozen full _exact comparison. Count only
existing returned rows; no traversal, new samples, expanded regions, selected
path, geometry, closure, global coverage or production. All TEN contracts,
sources/UIDs/goldens frozen. Independent complete count goldens from the frozen
independent distance oracle, both decompositions, start-swap, ties, limits,
invalid inputs and isolation; focused plus necessary aggregate and full
preservation/caller/documentation/terminal rotation checkpoint. This is Planned;
entry requires predecessor completed FINAL, complete Goal, terminal operations,
external archival AFTER FINAL and a fresh coordinator sole-writer release.

### External archival and rotation

Close the bounded Goal after final static verification and terminal own
operations. Then create exactly ONE read-only waiting successor, record its ID,
send FINAL and stop. Coordinator must externally archive AFTER completed FINAL;
never self-archive. Successor verifies completed FINAL/Goal/terminal operations,
external archival and fresh sole-writer release before tests/artifacts/hash
baselines/mutations. Separate animation01a09601 is never contacted/influenced;
renewed user activity requires fresh gate and preservation reconciliation.

### Final static checkpoint

38 synchronized documents,463 local links,zero missing targets; all37 acceptance
rows unchanged. Nine frozen R4 contract documents and42 final R4 source/UID/
runner hashes verified. All25,966 source entries unchanged across final aggregate,
zero unexpected deltas. Shell decisions byte-identical and phase sections
preserved. New UIDs unique. Final source/test review and caller audit complete.
Aggregate1 Exit1 timeout retained; coordinator-authorized Aggregate2 Exit0,
27,021 Godot/27 Python PASS; final Focused3 9,270 PASS in71.33s.
All owned import/focused/aggregate operations terminal, no background job,
subagent or monitor. Known user editor PID7826 untouched; no foreign mutation.
Implementation, independent validation, authorized regression/retry, documentation
and full terminal rotation checkpoint achieved. Goal closure then successor
bookkeeping follow; no further source edits or tests in this task.

Bounded Goal complete after1293s. Exactly one read-only waiting successor
01a096b2-5316-7de3-99fd-f21e42601717 created AFTER Goal closure. All own
operations terminal; no further source edits/tests. External archival by
coordinator must follow this writer's completed FINAL before fresh release.


## FINAL — 2026-09-12 — R4 bounded two-start count checkpoint

Predecessor/current writer: `01a096b2-5316-7de3-99fd-f21e42601717`.
Successor: not yet created; creation is strictly after Goal completion.
Own Goal: exactly bounded Counts implementation, independent full validation,
necessary aggregate, preservation/caller/docs and complete terminal checkpoint.
Entry predecessor01a09699 completed FINAL independently observed; coordinator
final binding release confirmed completed predecessor/external archival and
sole-writer release. Separate animation idle, never contacted or influenced.

Implemented isolated `r4-two-start-counts-v1`: one complete canonical
TwoStart query is reconstructed exactly once and fully compared with frozen
Incidence._exact before counting. Each supplied hoplayer has two lexical
start-bound integer single counts and one tie count. Each existing row counts
once; zero-hop1/1/0 and empty suffix0/0/0. Entire source query and existing
keys preserved, query-bound summary identity. Max16 existing cells, no new
traversal/graph/region or production. All TEN earlier contracts/sources/UIDs/
goldens byte-identical; source algorithms and all earlier assertions unchanged.

Import1 session16674 Exit0. Focused1 session19126 **21,842/21,842 PASS**, Exit0,
real46.52s/user45.90s/sys0.43s, measured before regression under unchanged90s.
Aggregate1 session57630 **Exit0:48,863 Godot /27 Python PASS** (29.302s Python,
394.61s whole run); import and Asset Lab smoke PASS. Exactly one necessary
aggregate, no retry or failed own test. Earlier TwoStart aggregate1 timeout and
coordinator-authorized aggregate2 remain preserved historical evidence.
Frozen hierarchy117/contours228/connectivity364/incidence371/components608/
composition1124/four-patch1130/adjacency1495/hop-distance6165/two-start9270 unchanged.

Independent Python Counter over frozen complete integer/Fraction/SHA256 plus
Floyd-Warshall query outputs produces620 COMPLETE summary outputs; no engine
result is used as its own oracle.13positions/both decompositions, all62 valid
unordered pairs per decomposition at0/1/2/3/15,144 tied rows and12 maxlimit queries
omitting unreachable supplied segments. Full source/output/projection hashes,
explicit bins, integer counts/sums/zero-hop/empty suffixes agree. Negative,
N/S and E/W seams, far and all signed domain boundaries, equality/coincident/
empty inputs; all16 integer limits, start swap through upstream query, deep
Dictionary order, fresh reconstruction and RNG/factory/caller/result isolation.
All24 cell orders on each of4leaves in both partitions are coupled into48
reconstructions, not an exhaustive Cartesian product. Hostile outer/nested/query/
start/limit/layer/identity/type, dangling/duplicate/forged/mixed observations,
and genuinely unreachable modified observations reject. No natural single-
segment or strict-saddle fixture claimed; previous classifiers remain frozen.

Preservation:25,965/25,966 prior source entries unchanged; tools/check.py only
adds one suite. Four new source/test/UID files, zero deletions. All25,970 source
entries unchanged across aggregate. All TEN old R4 contract documents and
algorithms/UIDs/goldens preserved,46 final R4 source/UID/runner hashes.
Shell decisions and existing phase sections unchanged; animation/skills,
quality_v5/body-rift/HQ-v3/input/physics/camera and protected saves preserved.
Source/caller review: only focused test calls Counts; one TwoStart.query plus
full exact comparison before bounded counting; no production edge. No old
source deletion or new dependency. WorldAddress/Surface/TileDescriptor/
SurfaceConnector semantics remain unchanged; contour counts grant no travel.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-counts-20260912-194101/`:
228 verified before copies; source-before/pre-aggregate-source/source-after-tests/
source-current, predecessor/final hashes, acceptance rows, counts-oracle.py/json,
goldens.gd.txt, import1/focused1/aggregate1 logs/results, caller-audit/source-review,
runner/documentation diffs, changed-docs, final verifier/report and successor prompt.
Recovery is individual-file only, never whole-checkout restore or user-save access.

Context: actual bootstrap/AI/rebaseline/matrix/status/issues/latest FINAL/Shell,
world-generation/building/testing and all frozen source contracts/callers read.
Initial combined outputs exceeded budgets; relevant contracts subsequently read
in portions; large goldens inspected as structured data. Data/ absent. No
subagents: narrow module, independent full numerical oracle and separate reasoning
review. Unrelated art/animation authoring/MCP domains not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, MooslingM4. ALL Shell runtime including Settings Planned
after accepted R4/M2; multiplayerM7, hardware/exportM8. No assets/entities/
resources/inventory/animation, production generation/worker/streaming/load/save/
rebase, unsampled bilinear fields/slopes/water, collision/navigation, organic
visuals, human, live peer, hardware/export or full GEN/TERRAIN/R4 acceptance.

All own import/focused/aggregate operations terminal; no background job,
subagent or monitor. Final static verification and Goal closure precede exactly
one read-only waiting successor and external archival AFTER completed FINAL.
Coordinator explicitly ends contour-statistics microslices after Counts;
next is the bounded semantic MacroRegion-v1 contract, never an invented size
or identity and never a new graph/region-expansion/production package.

### Exactly next smallest package — Planned

The contour-statistics chain ends after Counts; no further count/histogram,
ranking, path or graph-query microslice is authorized. Coordinator 01a07c34
explicitly selects the next existing R4 core: a bounded semantic MacroRegion-v1
contract, in exactly one fresh read-only waiting task titled
“Duskroots R4 – begrenzter semantischer Makroregionenvertrag”.
After external archival AFTER completed FINAL and fresh sole-writer release,
read current WorldSeed/config/WorldAddress/ChunkCoord/random-domain/hierarchy-v1
contracts and callers. Before source changes define a separately versioned pure,
typed, deterministic mapping from stable integer addresses/chunk coordinates to
a bounded MacroRegionDescriptor and stable identity using the existing hierarchy.
If region size or identity semantics are not unambiguous, document a bounded
contract/ADR decision and ask the coordinator; never invent values.
No biome/resource/route/settlement/rift/contour geometry/tile/streaming/save/rebase/
renderer/asset/production work. Freeze all ELEVEN R4 contracts including Counts.
Validate negatives, limits, chunk sizes, seed/config/generator versions, order,
random-domain isolation and invalid input; focused/necessary aggregate plus
preservation/caller/dead-code/docs and terminal rotation checkpoint. No new Goal
before the gate. No R3 graphics or Shell runtime. This next package is Planned.

### Exact changed source and recovery

Added game/scripts/world/terrain_contour_two_start_counts.gd and
game/tests/test_terrain_contour_two_start_counts.gd plus both engine UID files.
Only prior source edit: one tools/check.py suite registration. New contract:
Documentation/rebaseline/R4-contour-two-start-counts-v1.md. Affected domain/
issue/status/log/milestone docs synchronized; exact report in changed-docs.json
and documentation.diff. All ten previous contract files frozen. No deleted
source, protected saves, art, production or Shell runtime change.
External checkpoint contains before copies and byte manifests; reviewed
individual-file recovery only. No whole-checkout restore.

### Rotation gate

Close own Goal only after final verification and terminal operations. Then
create exactly ONE read-only waiting successor in saved Farming local project,
record ID, request coordinator EXTERNAL archival AFTER completed FINAL, send
FINAL and stop. Never self-archive. Successor requires completed FINAL, complete
Goal, terminal own operations, external archival and fresh sole-writer release;
no Goal/tests/artifacts/baselines/mutations before gate. Renewed animation/user
activity requires fresh preservation and coordinator reconciliation.
If creation fails, place the complete copied successor prompt here and stop.

### Final static checkpoint

38 synchronized documents,471 local links,zero missing targets;37 acceptance
rows unchanged. TEN frozen R4 contract documents and46 final source/UID/runner
hashes verified. All25,970 source entries unchanged across aggregate, no
unexpected delta or deleted file. New UIDs unique. Shell decisions byte-identical
and phase sections preserved. Focused21,842 PASS in46.52s; sole Aggregate1
Exit0:48,863 Godot/27 Python PASS. All own operations terminal; no subagent,
background job or monitor. Known user editor PID7826 untouched.
Implementation, independent validation, necessary regression, documentation
and full terminal checkpoint achieved. Close Goal, then perform only successor
bookkeeping and FINAL; no further source edits or tests in this task.

### Goal closure and sole waiting successor

Bounded Goal complete after818s (about14minutes), all implementation/validation/
documentation/terminal-checkpoint criteria achieved. AFTER Goal completion,
exactly ONE read-only waiting successor created:
`01a096c2-ab19-7182-b6ab-b144b1485c2a`,
“Duskroots R4 – begrenzter semantischer Makroregionenvertrag”, saved Farming local.
Its prompt freezes all11R4 contracts, ends contour-statistics microslices,
requires coordinator clarification for ambiguous macro size/identity, and
forbids Goal/tests/artifacts/hash-baselines/mutations before completed predecessor
FINAL, terminal Goal/operations, external archival AFTER FINAL and fresh release.
Coordinator must archive this writer externally AFTER completed FINAL; never
self-archive. No further source edits/tests. All own operations terminal.

## 2026-09-12 — MacroRegion-v1 bounded checkpoint

Implemented `MacroRegionDescriptor`: pure typed mapping of a validated ground
WorldAddress/ChunkCoord to the existing256-cell macro lattice, nominal and clipped
half-open integer bounds. Coordinator accepted the decision before source edits.
Keys bind full generator/config provenance under independent `macro-region`;
they are NOT persistent spatial WorldDescriptor/Save identities. No contents,
sampling, contours, production consumer or new dependency.

Import1 Exit0; Focused3 **8,871 checks/0 failures in1.193s**. Exactly one
Aggregate1 (session50500) **Exit0:57,734 Godot/27 Python PASS** (29.313s Python,
395.13s whole run), import and Asset Lab smoke included.
299 full independent integer/SHA256 oracle fixtures; all4 chunk sizes/5 cell
sizes, negatives/seams/extremes/clipping, every chosen chunk's5,440 cells,
config/seed/world/version, order/reconstruction and domain/mutation isolation.

Failures retained: Focused1 rejected invalid fixture289 then hit harness null
access; owned process safely terminated, exit-15/36.77s. Coordinator-authorized
Diagnostic2 Exit1/8,862 checks/2 failures/1.11s identified TYPE_INT cell_metres=1
rejected by existing Config. Only this new fixture changed to valid Float1.0;
normal Focused3 passed. Initial oracle/goldens and both logs retained. A later
static preservation script initially compared unsorted JSON keys; corrected
sorting confirms only fixture289 changed, without source/oracle changes.

All eleven previous R4 documents/algorithms/sources/UIDs/goldens preserved.
One runner suite registration, four new source/test/UID files, no deletion.
No R3 graphics, Shell runtime, animation or user-save access. R3/R4 remain
Partially Implemented; all37 acceptance rows unchanged; world art Planned0/500,
MooslingM4, Shell after acceptedR4/M2, multiplayerM7, hardware/exportM8.
Next only coordinator-selected64-cell RegionDescriptor-v1 in a fresh gated
read-only successor; no contour statistics or region contents. Final preservation
and links are recorded in the external checkpoint and current contract.

### Ownership, preservation and recovery

Writer01a096c2-ab19-7182-b6ab-b144b1485c2a entered after Counts01a096b2
completed FINAL/Goal, terminal operations, external archival and coordinator
01a07c34's fresh release. Independent animation completed/idle and never contacted.
Current legitimate AGENTS/skills/animation and authorized Shell planning retained.
Known user Godot editor7826 untouched; no new production/editor action.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-macroregion-decision-20260912-195859/`.
107 verified selective before copies (82 initial plus25 before documentation
edits), source-before/pre-aggregate/source-current, 46 predecessor R4 hashes,
full independent macro-oracle/goldens and original failing input, import1/
focused1/diagnostic2/focused3/aggregate1 logs/results, source-review/caller-audit,
runner/documentation diffs, final-verification and successor prompt.
Recovery is reviewed individual-file only, never whole-checkout or user saves.
New files: game/scripts/world/macro_region_descriptor.gd, its UID,
game/tests/test_macro_region_descriptor.gd and its UID. Only changed old source:
tools/check.py adds one suite; no old source deletion or algorithm change.

Mandatory actual bootstrap/master/technical/AI/rebaseline/matrix/status/issues/
latest FINAL+Shell and world-generation/building/testing/source contracts read.
All eleven frozen contracts and their algorithms inspected directly; large new
goldens parsed as data, not printed in full lines. Some combined initial reads
were truncated; relevant contracts/records subsequently read in bounded portions.
Data/ absent. Unrelated animation authoring/art/MCP domains not loaded.
No subagents: narrow module, independent full numerical oracle and separate
proportional source/reasoning review sufficed. No unapproved model override.

### Exact next smallest package — Planned

Coordinator selects “Duskroots R4 – begrenzter semantischer RegionDescriptor-v1”.
Use canonical REGION_CELLS=64 and floor global coordinate mapping; half-open
nominal region, explicit valid-domain intersection, ground-only world/config/
generator binding. A region references its existing MacroRegion-v1 and proves
nominal containment; full macro contains4x4 regions. Versioned Region content key
binds contract/MacroRegion identity/decimal region coords via new bounded
WorldSeed domain, not future persistent spatial identity. Fix schema/encoding/
factory/validation before source edits; coordinator decision for any ambiguity.
Freeze all TWELVE contracts including MacroRegion-v1. Independently test -1/0,
63/64,255/256, extremes, all chunks, seed/config/world/versions/reconstruction/
order/domain isolation; focused and one necessary aggregate; preservation/
caller/dead-code/docs and full rotation. No region content, environment, biomes,
routes/corridors/resources/tiles/neighbor graphs/streaming/save/rebase/rendering
or production. No more contour statistics, R3 graphics or Shell runtime.

### Terminal rotation gate

All own import/focused/aggregate operations terminal; no subagents/background
jobs/monitors. Final static verifier must PASS before bounded Goal completion.
Then create exactly ONE read-only waiting successor, record its ID, request
coordinator EXTERNAL archival AFTER completed FINAL, send FINAL and stop.
Never self-archive. Successor needs completed FINAL, complete Goal, terminal
operations, external archival and fresh sole-writer release; no tests/artifacts/
baselines/Goal/mutations beforehand. Renewed user/animation activity requires
fresh reconciliation. Full copyable prompt is in the external checkpoint;
if creation fails, copy it into this handoff and stop. No old Goal continuation.

### Final static checkpoint

38 synchronized documents,483 local links,zero missing targets. All37 acceptance
rows and all ELEVEN previous R4 documents/algorithms/UIDs/goldens preserved.
50 final R4 source/test/UID/runner hashes;25,974 source entries unchanged across
the sole aggregate.25,969/25,970 prior entries unchanged; tools/check.py only
adds one suite. Four new source/test/UID files; no deletions, unique new UIDs.
Shell decisions and phase sections byte-preserved, legitimate animation/skills
and player/HUD/input/physics/camera retained. Source review and caller audit:
only the new focused test consumes MacroRegionDescriptor; no production edge.

Import1, focused1/diagnostic2/focused3 and aggregate1 all terminal. Focused3
8,871/0 PASS in1.193s; Aggregate1 Exit0:57,734 Godot/27 Python PASS,
29.313s Python/395.13s entire run. Both earlier focused failures and the static
JSON-order verifier error retained; no production algorithm was changed to
accommodate a fixture. No background job, subagent or monitor. Known user editor
PID7826 untouched. Implementation, independent validation, necessary regression,
documentation and complete terminal checkpoint are achieved. Close bounded Goal
before exactly one successor creation; no further source edits or tests here.

### Goal closure and sole waiting successor

Bounded Goal completed after973s (about16minutes), implementation/validation/
documentation/terminal-checkpoint criteria achieved. AFTER Goal completion,
exactly ONE read-only waiting successor created in saved Farming local:
`01a096d7-7a36-73e1-b798-991480cd8256`,
“Duskroots R4 – begrenzter semantischer RegionDescriptor-v1”.
Successor remains read-only without Goal/tests/artifacts/baselines/mutations
until this completed FINAL, terminal Goal/operations, coordinator EXTERNAL
archival AFTER FINAL and fresh sole-writer release. All twelve current R4
contracts frozen for successor. No further source edit or test in this task.
Coordinator must archive externally after completed FINAL; never self-archive.

## 2026-09-12 — FINAL bounded R4 RegionDescriptor-v1

Writer: `01a096d7-7a36-73e1-b798-991480cd8256`.
Predecessor: `01a096c2-ab19-7182-b6ab-b144b1485c2a`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor: exactly one read-only waiting task, created only after Goal completion;
its ID is recorded below when available. Creation is outside Goal criteria.

### Entry, bounded Goal and implementation

Own Goal includes this pure Region package, independent proportional validation,
necessary regression, preservation/caller/dead-code and complete documented
terminal checkpoint. Gate was read-only until completed predecessor FINAL/Goal,
terminal owned operations, coordinator external archival AFTER FINAL and fresh
sole-writer release. Separate animation completed/idle and never contacted.
No renewed foreign mutation was detected. Shell planning is authorized baseline.

Exact schema, factory, bounds and I/P encoding were resolved with coordinator
BEFORE source edits. Contract identity binds parent I; concrete region key binds
parent P. Complete fresh13-field parent sits in the10-field region output.
Existing64-cell size/floor division,4x4 nominal parent containment and explicit
valid-domain intersection; no second generator/address/size model. Parent source
unchanged, no private parent fields consumed as API. All malformed/foreign inputs
fail closed; no out-of-range WorldAddress, content or runtime attachment.
[Canonical Region contract](../rebaseline/R4-region-v1-decision.md).

### Exact executed validation and retained limits

Implemented pure typed64-cell RegionDescriptor with full fresh MacroRegion-v1
parent, nominal containment and valid-domain intersection. Schema and I/P encoding
were coordinator-approved before source changes; bounded Goal set. No contents,
production attachment, private parent API, new dependency or old algorithm edit.
Import1 session68475 Exit0/3.451s; Focused1 session39657 Exit0:
**15,067 checks/0 failures in6.472s**.654 complete independent Integer/SHA256
goldens;299 frozen MacroRegion oracle outputs independently reconstructed exactly.
All4 chunks/5 cell sizes, 4x4 nominal tiling across negative/full macros, X/Y
seams, extremes/clipping, parent/seed/config/world/version, reverse reconstruction,
dictionary order, domain/global-RNG and caller/result/private mutation isolation.
Hostile/unsupported input and forged parent/region coordinates fail closed.
Exactly one necessary Aggregate1 session85755 Exit0: **72,801 Godot/27
Python PASS**, 29.255s Python/401.993s entire run. Import and
Asset Lab smoke PASS. Unchanged90s per-suite limit; no retry or failed own
runtime attempt. Import1, Focused1 and Aggregate1 are terminal.
Twelve prior R4 contracts and old sources preserved; runner+1 suite and4 new
source/test/UID files only. Shell decisions/phase gates and legitimate animation
baseline retained. R3/R4 remain Partially Implemented, all37 acceptance rows
unchanged; four checker pixels/24 receiver errors deferred. No R3 graphics,
Shell runtime, animation, user-save access, assets or production world work.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-region-v1-20260912-202055/`.

Next only coordinator-selected bounded Chunk-Streaming Target Plan v1, pure
data required/request/retain/evict sets under active/unload Chebyshev radii.
No implementation here; successor waits for FINAL/Goal/terminal/external archival
and fresh release. Full exact next scope is in the Region contract and handoff.

### Preservation, recovery and source ownership

Initial25,974 predecessor entries and50 R4 hashes matched.135 verified before
copies plus source-before/pre-aggregate/source-current,54 final R4 hashes,
654 complete independent goldens/region-oracle.py,299 frozen parent-oracle
comparisons, import1/focused1/aggregate1 logs/results, source-review/caller-audit,
runner/documentation diffs, heading-link audit, final-verification and complete
successor prompt are retained in the external checkpoint stated above.
Only per-file reviewed recovery; never whole-checkout restore or user-save access.

New source files: game/scripts/world/region_descriptor.gd and UID;
game/tests/test_region_descriptor.gd and UID. Only changed preexisting source:
tools/check.py adds ONE suite; unchanged90s limit. No deleted source or dependency.
All TWELVE prior R4 documents, algorithms, sources, UIDs and independent goldens
byte-identical.25,973/25,974 old source entries unchanged; four new files.
All25,978 source entries unchanged across the aggregate and final audit.
New UIDs unique. Canonical Shell decisions and8 phase suffixes byte-preserved;
legitimate AGENTS/skills/animation, quality_v5, body-rift, player/HUD/input/physics/
camera and protected saves retained. Current new caller edge is only focused test
-> RegionDescriptor -> public MacroRegion API; no production/scene/signal/input
consumer. No proven dead source needed deletion; no speculative cleanup.

Mandatory actual bootstrap/master/technical/AI/rebaseline/matrix/current states,
issues/development/milestone/validation/FINAL+Shell, twelve frozen contracts and
world-generation/building/testing/data/caller sources were inspected. Data/ and
Sources/README.md absent. A first combined output and initial attempt to omit
golden lines were truncated; source/test bodies were reread in bounded portions
and complete goldens parsed as data. No runtime attempt was hidden or repeated.
Unrelated animation authoring/art/MCP domains were not loaded. No subagents:
bounded module, independent complete numerical oracle and separate focused
source/reasoning review sufficed. No unapproved model override.

### Next smallest package, no implementation here

Coordinator-selected “Duskroots R4 – begrenzter Chunk-Streaming-Zielplan v1”.
Semantic descriptor stage pauses; no further contour statistics or region contents.
Pure typed deterministic data plan from validated config/world/central ChunkCoord
and bounded same-world resident set. Chebyshev active-radius required/request,
unload-radius resident retain/evict, lexical canonical keys, unchanged input/config
provenance and plan_key. Hysteresis keeps resident outer-ring chunks without new
requests. Exact schema/identity/world binding/capacity/edge-clipping decision BEFORE
source edits; ask coordinator for ambiguity. Reject duplicates/mixed worlds/
overcapacity/malformed/out-of-domain inputs, no wrap or input mutation.
Independent full integer oracles: active_radius1..4, all chunk sizes/hysteresis,
negative/domain extremes, empty/full sets, order/mutation/factory isolation.
Freeze all THIRTEEN current R4 contracts/sources/UIDs/goldens; measured focus then
one necessary unchanged90s aggregate plus preservation/caller/dead-code/docs.
No WorldRoot/ChunkManager/SceneTree/worker/thread/save/production attachment,
priority/jobqueue/time/cancellation/generation/chunk data/terrain/prefetch/retry.
No R3 graphics, animation, Shell runtime, biomes/resources/tiles/assets/content.
[Current planned scope](../../../Project_Knowledge/project-state/03-open-work.md).

### Terminal rotation gate

Import1, Focused1 and Aggregate1 are terminal. No background job, subagent or
monitor remains; passive process check retains only prior editor7826 and services.
All substantive implementation/independent verification/regression/documentation
work is achieved. Final static verifier must PASS before bounded Goal completion.
Then exactly ONE read-only waiting successor is created, ID appended, coordinator
asked for EXTERNAL archival AFTER completed FINAL, final response and STOP.
Never self-archive. Successor needs completed FINAL, Goal complete, all operations
terminal, external archival and fresh sole-writer release; no Goal/tests/artifacts/
baselines/mutations beforehand. Renewed user/animation activity requires fresh
reconciliation. If creation fails, full copyable prompt goes into this handoff.

### Final static checkpoint

38 synchronized documents,486 local file links and24 heading links; zero missing
targets. All37 acceptance rows and all TWELVE prior R4 contracts/algorithms/UIDs/
goldens byte-identical.54 final R4 hashes;25,978 source entries unchanged across
aggregate and final audit;25,973/25,974 previous entries unchanged, sole old source
change is runner+1 suite. Four new source/test/UIDs, zero deletions, unique UIDs.
Shell decisions and8 phase suffixes preserved. No new production caller.
Import1/Focused1/Aggregate1 terminal; no background job/subagent/monitor, editor7826
untouched. Focused15,067/0 PASS6.472s; single aggregate Exit0:72,801 Godot/27Python
PASS,29.255s Python/401.993s full run. Zero failed own runtime attempts/retries.
Implementation, independent validation, necessary regression, synchronized docs
and complete terminal rotation checkpoint achieved. Close bounded Goal before
sole successor creation; no further source changes or tests in this task.

### Goal closure and sole waiting successor

Bounded Goal complete after777s (about13minutes); implementation, independent
verification, regression, documentation and terminal checkpoint achieved.
AFTER Goal closure exactly ONE successor created in saved Farming local:
`01a096e6-f5d0-79e1-a866-f82143c2ab69`,
“Duskroots R4 – begrenzter Chunk-Streaming-Zielplan v1”.
It waits READ-ONLY without Goal/tests/artifacts/baselines/mutations until this
completed FINAL, all terminal operations, coordinator EXTERNAL archival AFTER
FINAL and fresh sole-writer release. Thirteen R4 contracts frozen for successor.
External full successor prompt retained. No further source edit or test here.
Coordinator must archive externally AFTER completed FINAL; never self-archive.

## 2026-09-12 — FINAL bounded R4 Chunk-Streaming Target Plan v1

Writer: `01a096e6-f5d0-79e1-a866-f82143c2ab69`.
Predecessor: `01a096d7-7a36-73e1-b798-991480cd8256`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor: not created until bounded Goal completion; exact one then appended.

### Entry and bounded scope

First predecessor read was inProgress; task stayed read-only, no Goal/tests/
artifacts/baselines/mutations before the gate. Actual predecessor FINAL/Goal and
terminal operations verified; coordinator explicitly confirmed external archival
AFTER FINAL and granted fresh sole-writer release. Separate animation completed/
idle and NEVER contacted, interrupted or influenced. Passive process check kept
only preexisting Godot editor7826 and services. Shell planning is authorized.
All25,978 predecessor source entries and54 R4 hashes matched;140 before copies
independently hash-verified outside game at `/Users/christiandreger/Desktop/Duskroot_Backups/r4-streaming-plan-v1-20260912-203735/`.
Exact12-field API/schema/metric/ASCII sort/domain bounds/world binding/capacity/
identity decision was coordinator-approved and documented BEFORE source edits.
Then new bounded Goal covered only this data package and complete terminal
rotation checkpoint; successor creation excluded from its fulfillment criteria.


## 2026-09-12 — Chunk-Streaming Target Plan v1 completed bounded checkpoint

Implemented pure typed deterministic target sets from validated config/world/
center/residents, exact12-field provenance, Chebyshev clipping/hysteresis and
strict resident plus retain-union-required capacity. Full reconstruction validates
all derived lists and hashes; caller/output/factory snapshots are isolated.
473 complete independent Integer/SHA256 goldens (449 valid/24 rejected).
Import1 session96727 Exit0/3.273s; Focused3 session32877 Exit0:
**29,478 checks/0 failures in1.213s**. Exactly one necessary Aggregate1
session70048 Exit0: **102,279 Godot/27 Python PASS**, 29.422s Python,
403.154s entire run, import and Asset Lab smoke PASS. Unchanged90s
per-suite limit. No further runtime run after this checkpoint.

Failures retained: Focused1 session98008 Exit1/29,478 checks/2,023 failures,
1.248s; coordinator-authorized Diagnostic2 session89444 same failures/Exit1,
1.237s. Proven new oracle error normalized Float1.0/2.0/4.0 contrary to existing
Config identity JSON; only337 new config_identity/plan_key pairs corrected.
One negative fixture incorrectly rejected numeric ASCII world "1"; now positive.
Initial complete goldens/test/source, both FAIL logs and exact correction audit
retained. New implementation source unchanged since Import1; no prior golden edit.

All13 previous R4 contracts/sources/UIDs/goldens frozen. Only one old-source edit:
runner+1 suite, plus4 new source/test/UIDs; no deletion or production caller.
Shell decisions/phase sections and legitimate animation/skills preserved.
R3/R4 remain Partially Implemented;37 acceptance rows unchanged; four checker
pixels/24 Compatibility receiver errors deferred. No R3 graphics, Shell runtime,
animation, assets/content, production streaming/generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-streaming-plan-v1-20260912-203735/`.
Next only coordinator-selected pure Chunk-Request-Batchplan v1 in ONE waiting
successor after completed FINAL/Goal, terminal operations, external archival
AFTER FINAL and fresh sole-writer release. No batch implementation here.


### Preservation and recovery

New files: game/scripts/world/chunk_streaming_plan.gd and UID;
game/tests/test_chunk_streaming_plan.gd and UID. Only old source change is one
suite registration in tools/check.py; unchanged90s per-suite limit. No dependency,
deleted source, caller migration or whole-checkout restore. Per-file recovery
only after comparison against newer user work; user saves not read/copied.
All13 prior R4 documents and old algorithms/sources/UIDs/goldens byte-identical.
25,977/25,978 old source entries unchanged;4 new files;25,982 source entries
unchanged between pre-aggregate and final verification.58 current R4 source hashes.
Canonical Shell decisions and8 phase suffixes preserved. Current AGENTS/skills,
quality_v5, Body-Rift, HQ-v3HUD, player/input/physics/camera and user assets intact.
No new production consumer: only test -> ChunkStreamingPlan -> public Config/
ChunkCoord/WorldContract APIs. Existing Manager string-key convention reused
without any import/call/lifecycle attachment. No proven dead code to remove.

External checkpoint contains before copies/copies.json, source-before and
pre-aggregate/source-current/final-source-hashes manifests, full independent
streaming-oracle.py and473 complete goldens, initial oracle/goldens/test/source,
failure grouping and337-pair correction audit, Import1/Focused1/Diagnostic2/
Focused3/Aggregate1 logs+terminal results, caller-audit/source-review,
runner/documentation diffs, link/status/preservation verifier and successor prompt.
No failed attempt omitted or old golden repaired. First task-tool response was
oversized; predecessor completion was then verified through compact wait status
and actual on-disk FINAL. Large golden literal never used as a text dump.

### Context, evidence limits and next slice

Read actual AGENTS/README/documentation conductor/master/technical paper/AI
contract/rebaseline/matrix, current project-state/issues/development/milestone/
validation/FINAL including Shell, world-generation/building/testing conductors,
R3 substrate, Region contract and relevant config/coord/manager/test/runner callers.
Data/ and Sources/README absent; no scoped AGENTS in touched source/test/tool dirs.
13 frozen contracts protected by hashes; unrelated art-authoring and MCP domains
not loaded. No subagents: one bounded module plus independent full numerical
oracle and separate source/reasoning review sufficed. No model override.

Implementation/automated/static evidence does not establish production streaming,
traversal, collision, persistence, readiness, graphics, multiplayer, export or
target-hardware performance. All37 acceptance results unchanged. FullGEN-01/03,
TERRAIN-02,ART-03 remain NOT_RUN; HEIGHT-01/LIGHT-01 FAIL. R3/R4 partial;
checker4/receiver24 deferred; no backend/pixel/threshold/retry investigation.
World art Planned0/500; MooslingM4; all Shell runtime including Settings after
acceptedR4/M2; multiplayerM7; hardware/exportM8. No content/entities/inventory.

Next smallest package: coordinator-selected “Duskroots R4 – begrenzter
Chunk-Request-Batchplan v1”, pure typed data over ONE validated streaming plan.
Use only requests/jobs_per_frame. Priority ascending Chebyshev, Manhattan,
numeric x, numeric y. Selected<=jobs_per_frame and deferred exactly partition
requests; complete unchanged source provenance; versioned batch key binds source
plan_key. Strict existing key parsing, separate exact API/schema/encoding decision,
14 frozen contracts and independent full goldens before one necessary aggregate.
No queue/jobs/tokens/threads/cancellation/completion/retry/generation/chunkdata/
saves/WorldRoot/ChunkManager/production or R3/animation/Shell runtime.
[Full next scope](../rebaseline/R4-chunk-streaming-plan-v1.md#next-smallest-package--planned-by-coordinator).

### Terminal rotation gate

Import1/Focused1/Diagnostic2/Focused3/Aggregate1 terminal. Final static verification
must PASS before bounded Goal complete. No background worker/job/subagent/monitor;
preexisting editor7826 untouched. After complete terminal checkpoint and Goal
closure create exactly ONE read-only waiting successor, append ID, request
coordinator EXTERNAL archival AFTER completed FINAL, final answer and STOP.
Never self-archive. No further source edits/tests here. Successor needs actual
completed FINAL/Goal, all operations terminal, external archival AFTER FINAL and
fresh sole-writer release. Renewed user/foreign mutation requires fresh gate and
preservation reconciliation. If creation unavailable, full copyable prompt goes
into this handoff and stop; never infer permission from historical instructions.

### Final static and terminal checkpoint

Final static verification PASS:38 synchronized documents,500 local file links,
25 heading links,zero missing targets. All37 acceptance rows and13 previous R4
contracts/algorithms/sources/UIDs/goldens byte-identical.58 R4 hashes;25,982 source
entries unchanged across aggregate/final audit.25,977/25,978 previous entries
unchanged; only runner+1 suite,4 new source/test/UIDs,zero deleted files.
New UIDs unique; Shell decisions and8 phase suffixes preserved. No production
caller or new dependency. Focused3 29,478/0 PASS1.213s; one aggregate Exit0:
102,279 Godot/27Python PASS,29.422s Python/403.154s whole run. Both original
failed focus attempts and exact new-oracle correction remain retained.
All own commands and import/focus/aggregate operations are terminal; no job,
worker,subagent or monitor. Passive process check retains prior editor7826
and services. Implementation, independent verification, necessary regression,
synchronized documentation and terminal rotation checkpoint achieved.
Close bounded Goal before the sole successor creation; no further source edit
or runtime test here. Coordinator archives externally AFTER completed FINAL.

### Goal closure and sole waiting successor

Bounded Goal complete after977s (about16minutes); implementation, independent
verification, necessary regression, synchronized documentation and terminal
checkpoint achieved. AFTER Goal closure exactly ONE successor created in saved
Farming local: `01a096f9-710d-7ab2-86f8-e205fd1c4366`,
“Duskroots R4 – begrenzter Chunk-Request-Batchplan v1”.
It waits READ-ONLY without Goal/tests/artifacts/baselines/mutations until this
completed FINAL, all terminal operations, coordinator EXTERNAL archival AFTER
FINAL and fresh sole-writer release. Fourteen R4 contracts frozen for successor.
External complete successor prompt retained. No further source edits or tests.
Coordinator must archive externally AFTER completed FINAL; never self-archive.

## 2026-09-12 — FINAL bounded R4 Chunk-Request Batch Plan v1

Writer: `01a096f9-710d-7ab2-86f8-e205fd1c4366`.
Predecessor: `01a096e6-f5d0-79e1-a866-f82143c2ab69`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor: created only AFTER bounded Goal complete; sole ID appended below.

### Entry, decision and scope

Started read-only while predecessor inProgress. Actual completed FINAL/Goal,
terminal own operations, coordinator external archival AFTER FINAL and fresh
sole-writer release verified before Goal/tests/artifacts/baselines/mutations.
Animation never contacted or influenced. Passive processes: only prior editor
7826 plus services. Shell30-document planning baseline authorized. All25,982
source entries and58 predecessor R4 hashes matched;145 before copies verified
outside game. Exact six-field API/schema/source reconstruction/comparator/hash
and fail-closed boundary accepted by coordinator and written BEFORE source edit;
then new bounded Goal. Successor creation excluded from fulfillment criteria.


## 2026-09-12 — Request Batch Plan v1 completed bounded checkpoint

Implemented pure typed6-field request partition over one fully validated
StreamingPlan, full12-field source snapshot and public source reconstruction.
Priority ascending Chebyshev/Manhattan/numeric x/y; selected bounded by existing
jobs_per_frame, deferred complete. No scheduling, admission or production edge.
319 independent complete fixtures:316 valid Integer/SHA256 source/batch goldens
and3 negative Config integer-cell inputs. Import1 session85857 Exit0/3.245s;
Focused3 session96648 Exit0: **11,977 checks/0 failures in2.435s**.
Exactly ONE necessary Aggregate1 session49741 Exit0: **114,256 Godot/27 Python
PASS**, 29.241s Python, 405.546s whole run. Import/Asset Lab smoke PASS;
unchanged90s per-suite limit. No additional runtime run after this checkpoint.

Retained failures: Focused1 session96489 Exit1:11,977 checks/5 failures/2.419s.
Three new integer-cell fixtures were wrongly classified valid; two typed-array
fault injections failed before mutation, emitting engine errors and two FAILs.
Authorized Diagnostic2 Exit0/0.193s proves Config rejects INT1/2/4 but accepts
FLOAT1.0/2.0/4.0. Exactly authorized correction changed only those3 new expected
results to rejection and2 test injections to whole untyped[1] arrays; all316
valid complete goldens unchanged. New production source unchanged since Import1.
WORLD-008 is an open separate Config-contract finding with correction Planned;
no old Config/contract/identity/golden or previous acceptance was changed.

All14 earlier R4 contracts/algorithms/sources/UIDs/goldens frozen. Only old-source
change: runner+1 suite;4 new source/test/UID files; no deletion/dependency/production
consumer.25,981/25,982 old source entries unchanged;25,986 current entries and
62 R4 hashes. Shell decisions/eight phase suffixes and legitimate user work
preserved. R3/R4 partial;37 acceptance rows unchanged. Checker4/receiver24 deferred,
HEIGHT-01/LIGHT-01 FAIL; fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN. No R3 graphics,
animation, Shell runtime, terrain/content, generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-batch-plan-v1-20260912-205720/`.
Next only coordinator-selected pure Chunk-Request-Transitionplan v1 in one
read-only successor after Goal closure and completed FINAL, terminal operations,
external archival AFTER FINAL and fresh sole-writer release. No transition code here.


### Preservation, callers and recovery

New game/scripts/world/chunk_request_batch_plan.gd and UID, matching focused test
and UID; one tools/check.py suite line only. Fourteen old contracts and every old
algorithm/test/golden/UID unchanged.25,986 source entries identical across aggregate
and final audit. No new UID collision, dependency, deleted file or production
caller. Dependency is test -> Batch -> public StreamingPlan/Config/ChunkCoord/
WorldContract only. Private state touched solely by explicit test fault injection;
production uses no parent private helper/storage. No proven dead code to delete.
Preserve AGENTS/skills/quality_v5/Body-Rift/HQ-v3HUD/input/physics/camera/user work.
Recovery is individual before-copy comparison against newer user changes, never
whole-checkout restore. User saves were not read/copied/changed.

Checkpoint has copies/source-before/pre-aggregate/source-current/final R4 hashes,
independent batch-oracle.py/319 complete goldens, initial versions, correction audit,
all import/focus/diagnostic/aggregate terminal results and logs, source/caller
reviews, document/runner diffs and link/status/preservation verifier. Full
successor prompt retained. Prior StreamingPlan337-pair float-oracle error and
MacroRegion failure history remain in their frozen contracts/checkpoints.

### Loaded context and evidence limits

Actual AGENTS/README/documentation conductor/master/technical paper/AI contract/
rebaseline/matrix/current project-state/issues/progress/milestone/validation/FINAL
including Shell, relevant world-generation/world-building/testing domain files,
existing StreamingPlan/Config/Coord/Manager/WorldContract/test/runner inspected.
Data/ and Sources/README absent. No scoped source/test/tool AGENTS present.
Unrelated art-authoring/MCP domains not loaded; no subagents, one bounded module
and independent numerical oracle plus separate source/reasoning review sufficed.
No model override. Memory lookup had no relevant hit and supplied no decisions.
Automated/static evidence establishes no live streaming/traversal/collision/
readiness/persistence/graphics/multiplayer/export/hardware acceptance. World art
Planned0/500; MooslingM4; all Shell runtime including Settings after acceptedR4/M2,
multiplayerM7/hardware-exportM8. No contents/entities/inventory/second roadmap.

### Next scope and terminal rotation gate

Only future Chunk-Request-Transitionplan v1 as specified by coordinator:
[exact bounded next scope](../rebaseline/R4-chunk-request-batch-plan-v1.md#next-smallest-package--planned-by-coordinator).
Previous selected snapshot and current StreamingPlan with same world/config;
resolved/keep/cancel and prioritized new/deferred partitions, full sources,
versioned identity. No runtime cancellation/result acceptance or production.
Freeze all15 contracts; separate decision before edits, measured focus, one
necessary90s aggregate and full documentation/preservation gate.

All own import/focus/diagnostic/aggregate processes terminal. No worker/job,
subagent/monitor/background continuation. Final static PASS precedes Goal closure.
Then exactly one read-only successor, append ID, request external coordinator
archival AFTER completed FINAL, final response and STOP. No self-archive or further
source/runtime work. Renewed user/foreign mutation requires fresh gate and baseline
reconciliation; never infer permission from historical requests. If creation
unavailable, place full copyable prompt here and stop.

### Final static and terminal checkpoint

Final verifier PASS:38 synchronized documents,517 local file links,26 heading
links,zero missing targets. All37 acceptance rows,14 prior R4 contracts and old
algorithms/sources/UIDs/goldens byte-identical;62 current R4 hashes and25,986
source entries unchanged across aggregate/final checks.25,981/25,982 previous
entries unchanged; only runner+1 suite,4 new source/test/UIDs,zero deletions.
Shell decisions and8 phase suffixes preserved, new UIDs unique, no production
caller/new dependency. Focused3 11,977/0 PASS2.435s; one Aggregate1 Exit0:
114,256 Godot/27Python PASS,29.241s Python/405.546s whole run. Original Focused1
FAIL and authorized Diagnostic2/correction fully retained; WORLD-008 remains
separately Planned correction. New production source unchanged since Import1.
Own import/focus/diagnostic/aggregate and all commands terminal, no worker/job/
subagent/monitor; passive check shows prior editor7826 and services only.
Implementation, independent validation, necessary regression, documentation and
terminal rotation checkpoint achieved. Close bounded Goal before sole successor
creation; no more source edits/runtime tests. External archival by coordinator
only AFTER completed FINAL. Successor must remain read-only until fresh release.

### Goal closure and sole waiting successor

Bounded Goal complete after832s (about14minutes), after implementation,
independent checks, necessary regression, documentation and terminal checkpoint.
AFTER Goal closure exactly ONE successor created in saved Farming local:
`01a09708-bb08-72a0-b270-0a049ed3f725`,
“Duskroots R4 – begrenzter Chunk-Request-Transitionplan v1”. It remains READ-ONLY
without Goal/tests/artifacts/baselines/mutations until this completed FINAL,
terminal own operations, coordinator EXTERNAL archival AFTER FINAL and fresh
sole-writer release. Full prompt retained externally; fifteen R4 contracts now
frozen for successor. No further source edit/test or self-archive.

## 2026-09-12 — Request Transition Plan entry and focused checkpoint

Writer01a09708-bb08-72a0-b270-0a049ed3f725; predecessor01a096f9-710d-7ab2-86f8-e205fd1c4366;
coordinator01a07c34-a7cd-7590-9804-3303b459da0d. Actual predecessor completed FINAL
and coordinator-confirmed Goal complete/terminal operations/external archival
AFTER FINAL plus fresh sole-writer release preceded any mutation or tests.
Animation task never contacted/influenced. Passive editor7826 and services only.
All25,986 predecessor source entries/62 R4 hashes matched;150 Beforecopies verified
outside game in `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-transition-plan-v1-20260912-211444/`.
Exact10-field non-chainable contract/config equality/encoding/list order/cancel
semantics agreed and documented BEFORE source edits, then own bounded Goal.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:9402/0 in9.980s.
Exactly one Aggregate1 session72408 remains running,90s/Suite unchanged.
No FINAL/Goalcompletion or aggregate result is claimed by this entry.
Next scope selected by coordinator: immutable data-only Request-Ledger v1,
[exact bounded scope](../rebaseline/R4-chunk-request-transition-plan-v1.md#next-smallest-package--planned-by-coordinator).
No ledger source here. Await actual aggregate and full terminal checkpoint.

## 2026-09-12 — FINAL bounded R4 Chunk-Request Transition Plan v1

Writer: `01a09708-bb08-72a0-b270-0a049ed3f725`.
Predecessor: `01a096f9-710d-7ab2-86f8-e205fd1c4366`.
Coordinator: `01a07c34-a7cd-7590-9804-3303b459da0d`.
Successor: only AFTER bounded Goal complete; sole ID appended below.

### Entry, contract and bounded Goal

Began read-only while predecessor turn inProgress. Its actual completed FINAL
was inspected, then coordinator explicitly confirmed Goal complete, own operations
terminal and external archival AFTER FINAL and supplied a fresh sole-writer
release. Animation never contacted/influenced. Passive editor7826 and services
only. All25,986 predecessor source entries/62 R4 hashes matched;150 Beforecopies
verified outside game. Exact10-field API/encoding/list order/full config equality/
cancel semantics and non-chainable boundary accepted by coordinator and recorded
BEFORE source edits, then own bounded Goal. Successor creation is excluded from
fulfillment criteria. Only this one module slice executed.

## 2026-09-12 — Request Transition Plan v1 completed bounded checkpoint

Implemented pure non-chainable10-field comparison over one validated Batch and
one current StreamingPlan. Equal world/config identity AND full typstrict config;
resolved/keep/cancel lexical, new/deferred by current-center numeric Batch priority.
Only new requests consume jobs_per_frame; no global in-flight-capacity claim.
Both complete sources retained, fully reconstructed through public APIs;
invalid sources/partitions/provenance fail closed and deep isolation is tested.
299 independent complete Integer/SHA256 fixtures:294 valid/5 incompatible.
Coverage includes104 keep+new-over-budget cases,76 resolved-but-evicted cases,
38 resolved-outside-required retained cases,5 cases with all3 old partitions,
all jobs1..8 and domain extremes. No worker/queue/token/real cancellation effect.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
**9,402 checks/0 failures in9.980s**. Exactly ONE necessary Aggregate1 session72408
Exit0: **123,658 Godot/27 Python PASS**, 29.230s Python/415.539s whole run.
Import and Asset Lab smoke PASS; unchanged90s/Suite. No failed own run or retry.

All15 earlier R4 contracts/algorithms/sources/UIDs/goldens unchanged. Only existing
source change is runner+1 suite;4 new source/test/UID files, zero deletions or
production consumers/dependencies.25,985/25,986 old source entries unchanged;
25,990 current entries/66 R4 hashes. Shell decisions/eight phase suffixes and
legitimate user work preserved. WORLD-008 stays open; old Batch/Streaming/
MacroRegion failed-attempt histories remain frozen and are not reinterpreted.
37 acceptance rows unchanged; R3/R4 partial, HEIGHT-01/LIGHT-01 FAIL;
fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred. No R3 graphics,
animation/Shell runtime/content/generation/production/save access. Art Planned0/500,
MooslingM4; all Shell runtime after acceptedR4/M2, multiplayerM7/hardware-exportM8.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-transition-plan-v1-20260912-211444/`.
Next only coordinator-selected immutable Chunk-Request-Ledger v1 in ONE read-only
waiting successor after this Goal complete; external archival AFTER completed
FINAL and fresh sole-writer release required before its work. No ledger code here.


### Preservation, callers and recovery

New game/scripts/world/chunk_request_transition_plan.gd and UID, focused test
and UID, exactly one tools/check.py suite line. No other old-source change;
all15 previous contract documents and algorithms/tests/goldens/UIDs byte-identical.
Dependency is test -> Transition -> public Batch/Streaming/Config/Coord/WorldContract.
No production or ChunkManager caller, private foreign helper/storage API, new
runtime dependency or proven dead code to remove. Test-only fault injections
are explicitly marked and not presented as supported input APIs.
Preserve AGENTS/skills/quality_v5/Body-Rift/HQ-v3HUD/input/physics/camera/user work.
Recovery compares individual Beforecopies to newer user edits, never restores
whole checkout. User saves were not read, copied or changed.
Checkpoint contains150 verified copies, source-before/pre-aggregate/source-current/
final hashes, independent full oracle/goldens/coverage, all three terminal run
logs/results, source/caller review, runner/document diffs and static/final verifier.
Full next-task prompt retained externally for recovery if creation is unavailable.

### Loaded context, missing evidence and agent usage

Read actual AGENTS/README/documentation conductor/master/technical paper/AI
contract/rebaseline/matrix, relevant current project-state/issues/progress/
milestone/validation and actual FINAL including Shell, all15 frozen R4 contract
semantics, world-generation/building/testing domains and public Batch/Streaming/
Config/Coord/WorldContract/Manager source plus test/runner/call sites.
Data/ and Sources/README absent. No scoped source/test/tool AGENTS present.
Unrelated art-authoring/MCP domains not loaded; no subagents, one bounded module
and independent mathematical oracle plus separate source review sufficed.
Memory search supplied no execution decision; current files were authoritative.
Automated/static evidence grants no live streaming/traversal/readiness/persistence/
visual/multiplayer/hardware/export acceptance. WORLD-008 remains separately open;
old failure history preserved. All Shell runtime including Settings stays Planned
post-acceptedR4/M2, no second roadmap. R3 deferral unchanged; art0/500, MooslingM4.

### Next scope and terminal rotation

Only the coordinator-selected pure immutable Chunk-Request-Ledger v1:
[full next scope](../rebaseline/R4-chunk-request-transition-plan-v1.md#next-smallest-package--planned-by-coordinator).
Every advance new object, bootstrap from Streaming, stable kept ticket IDs,
declarative events/full active snapshot, epoch/identity/capacity/retention decision
BEFORE edits. Freeze16 contracts. No worker/manager/save/production integration.
No ledger implementation in this slice. Own import/focus/aggregate terminal,
no worker/job/subagent/monitor or background continuation. Final static checkpoint
precedes truthful Goal complete, then exactly one waiting successor, append ID,
coordinator external archival request AFTER completed FINAL, final response/STOP.
No self-archive or further runtime tests. Renewed user/foreign mutation requires
fresh gate/preservation reconciliation. Never infer permission from old requests.

### Final static and terminal checkpoint

Final verifier PASS:38 synchronized documents,532 local file links,29 heading
links,zero missing targets. All37 acceptance rows,15 old contracts and all prior
algorithms/sources/UIDs/goldens unchanged.25,990 current source entries/66 R4
hashes identical before aggregate and after final checks;25,985/25,986 old entries
unchanged, only runner+1 suite and4 new source/test/UIDs,zero deletions.
Shell decisions/eight phase suffixes preserved; new UIDs unique; no production
caller/dependency. Focused1 9,402/0 PASS9.980s; exactly one Aggregate1 Exit0:
123,658 Godot/27Python PASS,29.230s Python/415.539s whole run. No own failed run
or retry. WORLD-008 and all old failure histories remain unchanged.
Own import/focus/aggregate and commands terminal; no worker/job/subagent/monitor.
Passive check retains pre-existing editor7826 and services only. Implementation,
independent verification, necessary regression, documentation and terminal
rotation checkpoint achieved. Close bounded Goal before sole successor creation;
no further source edits or runtime tests. Coordinator external archival only
AFTER completed FINAL; successor remains read-only until fresh release.

### Goal closure and sole waiting successor

Bounded Goal complete after724s (about12minutes), after implementation,
independent verification, necessary regression, documentation and terminal
checkpoint. AFTER Goal closure exactly ONE successor created in saved Farming
local: `01a09717-21e0-7f22-aa3d-ddcfa4fe96dc`,
“Duskroots R4 – begrenztes immutable Chunk-Request-Ledger v1”.
It waits READ-ONLY without Goal/tests/artifacts/baselines/mutations until this
completed FINAL, all terminal operations, coordinator EXTERNAL archival AFTER
FINAL and fresh sole-writer release. Full prompt retained externally; all16 R4
contracts frozen for successor. No further source edit/test or self-archive.

## 2026-09-12 — Immutable Request Ledger v1 focused checkpoint

Pure typed12-field bootstrap/advance with stable kept tickets, epochs1..2147483647,
current declarative events and one nonrecursive previous checkpoint. Full public
reconstruction of both Streaming sources and current partitions; accepted LOCAL
provenance boundary, no authenticity/history replay/wire/save/authority claim.
Active subset requests, max_live_chunks bound; started-only jobs_per_frame.
29 independent full Integer/SHA256 chains,241 steps plus2 synthetic epoch fixtures.
Import1 session91510 Exit0/3.241s; Focused1 session49464 Exit0:
6,840 checks/0 failures in5.155s. Exactly Aggregate1 session35685 now pending;
unchanged90s/Suite. No Godot failure or retry. Oracle1 Exit1 (missing resolved_evicted
coverage) retained; coordinator allowed only Teleport resident(0,0)->(1,0) and
Oracle2. Oracle2 PASS:8 prior-active -> resident/resolved/evict cases, all counters
positive. Original oracle/goldens/error and exact correction retained externally.
All16 earlier R4 contracts/sources/UIDs/goldens frozen; only old source change is
runner+1 suite and4 new source/test/UIDs. WORLD-008 remains open and untouched.
37 acceptance rows/R3 deferral/animation/Shell/production/save boundaries unchanged.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
No aggregate result, FINAL or Goalcompletion is claimed in this focused entry.
[Contract](../rebaseline/R4-chunk-request-ledger-v1.md).


## 2026-09-12 — FINAL bounded R4 immutable Chunk-Request Ledger v1

Writer01a09717-21e0-7f22-aa3d-ddcfa4fe96dc;
predecessor01a09708-bb08-72a0-b270-0a049ed3f725;
coordinator01a07c34-a7cd-7590-9804-3303b459da0d.
Successor ID appended only AFTER truthful bounded Goal complete.

### Entry and scope

Read-only entry inspected predecessor actual completed FINAL/Goal and terminal
operations, then coordinator explicitly confirmed external archival AFTER FINAL
and fresh sole-writer release. Separate animation never contacted/influenced;
Shell planning accepted baseline. Source/config/plan/16 contracts and callers
read;25,990 old source entries/66 tracked hashes and16 contracts matched.
155 Beforecopies verified outside game. Coordinator accepted exact12-field
schema and explicitly LOCAL immediate-checkpoint reconstruction, no historical
authenticity, with active-only capacity and no residents surcharge. Versioned
contract written BEFORE own bounded Goal and source. No source/runtime work
preceded these gates. Exactly one module; successor creation excluded from Goal.

## 2026-09-12 — Immutable Request Ledger v1 completed bounded checkpoint

Implemented isolated immutable typed12-field bootstrap/advance. Stable kept
four-field tickets, epoch1..2147483647, current events and bounded nonrecursive
previous checkpoint; full public Streaming reconstruction and exact local step
comparison. LOCAL provenance only: no authenticity, historical replay, wire/save/
multiplayer/authority claim. Active subset requests; started-only jobs budget;
residents not counted as extra active tickets. No runtime cancellation or Manager.
29 independent complete Integer/SHA256 chains/241 steps plus2 synthetic epoch
fixtures;76 saturated,100 zero-start,163 over-start-budget,8 resolved/evicted steps.
Public Batch bootstrap and Transition first-advance reference; later full oracles.
Import1 session91510 Exit0/3.241s. Focused1 session49464 Exit0:
**6,840 checks/0 failures in5.155s**. Exactly ONE Aggregate1 session35685 Exit0:
**130,498 Godot/27 Python PASS**,29.296s Python/420.829s entire run.
Import/Asset Lab smoke PASS; unchanged90s/Suite. No Godot failure or retry.

Retained helper failures: Oracle1 Exit1 failed its missing resolved_evicted
coverage assertion. Coordinator authorized ONLY new Teleport resident(0,0)->(1,0)
and Oracle2; all counters positive,8 prior-active->resident/resolved/evict cases.
Original oracle/goldens/error and exact one-fixture diff retained. No old golden
or source repair. Preparatory hash audit Exit1 wrongly froze tools/check.py;
the shell nevertheless started sole Aggregate1. Immediate inspection confirmed
ONLY authorized runner+1-suite differed, no foreign mutation. Coordinator allowed
that one run to finish. NO pre-aggregate manifest was written or later claimed;
explicit during-aggregate manifest and final comparison retained. Source continuity
since focus uses edit history/preceding file mtimes plus during/final hashes,
not a nonexistent separate pre-focus hash checkpoint.

All16 old contracts and65 old algorithm/source/test/UID hashes frozen. Old map66
includes separately audited runner; current map70=69 source hashes+runner.
25,989/25,990 initial source entries unchanged, only runner+1 and4 new source/
test/UIDs,zero deletions.25,994 current entries. Shell decisions/eight phase suffixes
and all37 acceptance rows preserved. WORLD-008 remains open and unmodified;
all old Batch/Streaming/MacroRegion failures retained. R3/R4 partial; HEIGHT-01/
LIGHT-01 FAIL,fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred.
No R3 graphics,animation,Shell runtime,content,generation,production or save access.
Art Planned0/500,MooslingM4; all Shell runtime post-acceptedR4/M2,multiplayerM7,
hardware/exportM8. Checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
Next only coordinator-selected Chunk-Generation-Request-Envelope v1, with exact
API/schema/encoding/reconstruction decision before its Goal/source. No envelope
implementation in this slice. Successor only after terminal checkpoint and Goal
complete; completed FINAL/external archival AFTER FINAL/fresh release gate writing.

### Preservation and recovery

New game/scripts/world/chunk_request_ledger.gd plus UID, focused test plus UID;
exactly one tools/check.py suite line. No prior algorithm/contract/golden/UID edit,
new dependency or production caller. Ledger -> public Batch/Streaming/Config/
Coord/WorldContract. Its tests alone add public Transition first-advance reference.
No foreign private helper/storage consumed; fault injections explicitly test-only.
No proven dead code removed. Whole-checkout restore prohibited; per-file comparison
against newer legitimate user work required before any recovery. No user saves
read/copied/modified. Existing editor7826 remains untouched.

Checkpoint contains155 verified copies,source-before,during-aggregate-source,
source-current,final hashes,verify.py,independent oracle/full goldens/coverage,
original Oracle1 and accepted one-fixture correction,all terminal run logs/results,
preparatory audit failure,source continuity record,source/caller review,runner/
document diffs and full ready-to-copy successor prompt. During-aggregate hashes
must never be renamed as pre-run evidence. No new source changes after Focused1.

### Loaded context, agents and evidence boundaries

Read actual AGENTS/README/documentation conductor/master/technical paper/AI
contract/rebaseline/matrix,current project-state/issues/latest development/
milestone/validation,actual FINAL including Shell,16 frozen R4 contracts,
world-generation/building/testing domain guidance,public Streaming/Batch/
Transition/Config/Coord/WorldContract/Manager sources and test/runner/call sites.
Data/README and Sources/README absent. No scoped source/test/tool AGENTS found.
Unrelated art authoring/MCP domains not loaded. No subagents: one bounded module,
independent mathematical oracle and separate source review were sufficient.
Memory lookup supplied no execution decision; current files authoritative.
Automated/static PASS grants no visual/traversal/streaming/readiness/save/
multiplayer/hardware/export acceptance. Full history and authenticity deliberately
absent, not silently claimed from ticket/ledger hashes. Old issues stay open.

### Next package and terminal rotation

Only coordinator-selected [Chunk-Generation-Request-Envelope v1](../rebaseline/R4-chunk-request-ledger-v1.md#next-smallest-package--planned-by-coordinator).
Bind ONLY started tickets to public generator identity without execution. Complete
Ledger and nonrecursive generator snapshot; exact API/schema/encoding/reconstruction/
version decision before next Goal/source. Freeze17 contracts. No new world/seed/
RNG model,worker/generation/admission/production/save. Full copied prompt retained
externally; create exactly one waiting successor AFTER Goalclosure. If creation
unavailable, put that complete prompt here and stop.
Own import/focus/aggregate terminal, no job/worker/subagent/monitor or autonomous
background continuation. Final static/terminal verification precedes Goalcomplete.
After creation only successor-ID/handoff finalization, coordinator external archival
request AFTER completed FINAL, final response/STOP. No self-archive or more runtime
tests. Renewed user/foreign activity reinstates fresh gate/preservation reconciliation.

### Final static and terminal checkpoint

Final verifier PASS:38 synchronized documents,548 local file links,30 heading
links,zero missing targets. All37 acceptance rows,16 old contracts and65 old
algorithm/source/test/UID hashes unchanged; current70 tracked hashes include
69 source hashes plus separately audited runner.25,994 source entries identical
between during-aggregate and final checks;25,989/25,990 old entries unchanged,
only runner+1 and4 new source/test/UIDs,zero deletions. Shell decisions/eight phase
suffixes preserved; UIDs unique; no production caller/dependency.
Focused1 6,840/0 PASS5.155s; exactly Aggregate1 Exit0:130,498 Godot/27Python PASS,
29.296s Python/420.829s entire run. All commands/import/focus/aggregate terminal;
no owned worker/job/subagent/monitor. Prior editor7826 and existing services only.
Oracle1 and preparatory audit failures retained with authorized dispositions;
no pre-run hash checkpoint claimed. WORLD-008 and all old failures unchanged.
Implementation,independent verification,necessary regression,documentation and
terminal rotation checkpoint achieved. Close bounded Goal before sole successor
creation. No further source edits/runtime tests. External coordinator archival
only AFTER completed FINAL; successor stays read-only until fresh release.

### Goal closure and sole waiting successor

Bounded Goal complete after955s (about16minutes), after implementation,
independent verification,one necessary regression,documentation and terminal
checkpoint. AFTER Goal closure exactly ONE successor created in saved Farming
local: `01a0972b-a89a-7e01-80d8-cc8c26c08208`,
“Duskroots R4 – Chunk-Generation-Request-Envelope v1”.
It waits READ-ONLY without Goal/tests/artifacts/baselines/mutations until this
completed FINAL,all terminal operations,coordinator EXTERNAL archival AFTER FINAL
and fresh sole-writer release. Its exact contract Decision Point precedes its own
Implementation-Goal/source. Full prompt retained externally; all17 R4 contracts
frozen for successor. No further source edit/runtime test or self-archive.

## 2026-09-12 — Request Envelope v1 focused checkpoint

Exact5/7/4 Envelope/generator/request schema; immutable copies, canonical uint64
seed, complete unchanged Ledger, started-only lexical rows and request SHA256.
Public generator identity reconstruction only; no new generation execution.
Accepted private LOCAL Ledger-step validation, no history/authenticity/wire claim.
Independent oracle46 chains/258 complete snapshots/638 requests+2synthetic epochs.
Import1 Exit0/3.464s. Focused1 Exit0/0.542s was FAIL due to source Variant-inference
compile error;93/0 partial count is not PASS. Original source/log retained.
Coordinator authorized exact one-line Dictionary annotation and only Focused2:
5,922 checks/0 failures,Exit0/7.541s. No golden change or unauthorized retry.
True preflight/pre-import/pre-focus/pre-focus2 manifests retained outside game.
Fresh preservation25,998 source entries,17 frozen contracts,69 old source hashes;
only old runner+1 suite and4 new source/test/UIDs.37 acceptance rows and Shell
preserved. WORLD-008 remains open; no R3 graphics/animation/runtime/save impact.
Aggregate NOT_RUN pending separately successful terminal pre-Aggregate audit.
Goal active through terminal checkpoint; no FINAL or Goalcompletion claimed here.
[Contract and retained attempts](../rebaseline/R4-chunk-generation-request-envelope-v1.md).


## 2026-09-12 — FINAL bounded R4 Request Envelope v1

Writer01a0972b-a89a-7e01-80d8-cc8c26c08208; predecessor01a09717; coordinator01a07c34.

## 2026-09-12 — Request Envelope v1 completed bounded checkpoint

Isolated immutable typed Envelope exact5/7/4 preserves the complete Ledger and
generator snapshots and emits only started tickets in lexical order. Canonical
seed/config/world/generator/ticket/coordinate binding and full-field reconstruction;
no new generation execution or worker/production/save effect. Private local Ledger
validation explicitly accepted: immediate-step semantics, not historical origin,
wire deserialization, authenticity or authority. Public bootstrap/Epoch1 comparison;
full test replays require complete input histories. Synthetic epochs prove only
local validity. Freeze17 leaves every earlier contract/source/test/UID/golden intact.

Oracle1 PASS46 chains/258 full snapshots/638 requests+2synthetic epoch fixtures.
Import1 session30134 Exit0/3.464s. Focused1 terminal Exit0/0.542s was compile FAIL;
93/0 partial count is NOT PASS. Original source/log preserved. Coordinator approved
ONLY one Dictionary annotation and Focused2: session59778 Exit0,5,922/0 PASS7.541s.
Audit1 session78758 Exit1 was external helper false positive: direct-call scan
missed sort_custom(_ticket_before). Original verifier/tooltrace retained; no
redirected Audit1 log existed, exported excerpt is explicitly a tooltrace excerpt.
Coordinator approved ONLY callable-reference counting plus Audit2, Exit0/3.575s.
No source/test/UID/runner/golden repair for this audit. Actual pre-aggregate hashes
and verifier PASS were written BEFORE runUTC20:08:25. No unconditional continuation
after failed audit, no fabricated pre-run evidence or unauthorized retry.

Exactly ONE Aggregate1 session82313 Exit0: **136,420 Godot /27 Python PASS**,
29.393s Python/430.585s whole run; import/Asset Lab smoke PASS.
New Envelope5,922/0 and frozen Ledger6,840/0 included;90s/Suite unchanged.
Source unchanged since Focused2 and throughout aggregate.25,998 current entries;
25,993/25,994 old entries unchanged, only runner+1 suite and4 new source/test/UIDs,
zero deletions.74 tracked R4 hashes=73 source/test/UID plus separately audited runner.
17 frozen contracts,69 old algorithm/source/test/UID hashes,37 acceptance rows
and Shell decisions/eight phase suffixes preserved. No production caller or
proven dead code removed. WORLD-008 and all earlier failures stay open/retained.

R3/R4 remain partial; HEIGHT-01/LIGHT-01 FAIL, fullGEN-01/03,TERRAIN-02,ART-03
NOT_RUN. Checker4/receiver24 deferred; world art Planned0/500,MooslingM4.
All Shell runtime after acceptedR4/M2, multiplayerM7,hardware/exportM8.
No R3 graphics/animation/asset/physics/input/camera/Save work. Aggregate and static
PASS do not establish visual/traversal/streaming/save/multiplayer/hardware/export
or human acceptance. Per-file recovery only against newer legitimate work.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-envelope-v1-20260912-215509/`.

Coordinator changed the next package after Goalclosure and BEFORE successor
creation in response to the user request for visible progress. The isolated
Result-Batch micro-successor is superseded; NONE was created. Exactly one next
read-only task: Duskroots R4 – sichtbarer Welt-Vertical-Slice. Plan the coherent
Seed/Config/Envelope -> bounded synchronous generation -> validated results ->
existing ChunkManager admission/lifecycle -> WorldRoot -> visible deterministic
terrain -> player starts on a loaded area. Necessary data contracts are internal
parts of this one slice, not further one-contract session endpoints. First
read-only Decision Point BEFORE Goal/files/tests: exact runtime/fail-closed
admission/budgets/threading/render bridge/spawn-readiness/tests/performance/rollback.
Freeze18; no inventory/houses/NPCs/mobs/assets/save/multiplayer/Shell-menu/WORLD-008
incidental fix or R3 overtesting. External archival AFTER completed FINAL and
fresh release remain prerequisites. This writer performs no runtime integration.
[Complete contract and retained attempts](../rebaseline/R4-chunk-generation-request-envelope-v1.md).


### Final static and terminal checkpoint

Final audit PASS:38 synchronized documents,562 local file links,29 heading links,
zero missing targets;37 acceptance rows,17 frozen contracts and69 old source/
test/UID hashes unchanged.25,998 entries identical to pre-Focused2 and actual
pre-aggregate manifests;74 tracked hashes include73 source/test/UID plus separate
runner. Only new source/test+2UIDs and runner+1 suite; zero deletions. Shell
canonical decisions and8 phase suffixes retained, UIDs unique, no production caller.
Exactly Aggregate1 terminal Exit0:136,420Godot/27Python PASS430.585s;29.393sPython.
Focused2 terminal5,922/0 PASS7.541s. Failed Focused1 and Audit1 plus the separately
approved minimal corrections retained without falsely promoting their results.
No new generator execution or gameplay/readiness/visual/hardware/save acceptance.
All import/focus/audit/aggregate operations terminal, no owned job/worker/subagent/
monitor or autonomous background continuation. Only prior editor7826 and existing
services; user saves never read/copied. No further source edits or runtime tests.

Actual context: root AGENTS/README/documentation conductor, complete master/
technical paper/AI contract/rebaseline/matrix, current-state/open-work/risks and
latest logs/issues/FINAL including Shell, world-generation/world-building/testing
conductors, Ledger/hierarchy contracts, public Ledger/Streaming/Batch/Config/Seed/
Coord/WorldContract/Generator sources and relevant tests/runner/call sites.
Frozen17 verified by exact hashes; historical test literals inspected as data.
Data/README and Sources/README absent. Unrelated art authoring, Design and MCP
workflows not loaded. No subagents; one bounded module did not justify extra cost.
Documentation updated in38 canonical/domain/status/issue/progress/test/handoff
files, not the17 frozen contracts. Whole-checkout restoration prohibited.

Implementation, independent verification, necessary regression, preservation/
caller/dead-code/link/status audits and terminal documentation checkpoint achieved.
Close the bounded Goal truthfully BEFORE creating exactly the coordinator-selected
read-only visible-world Vertical-Slice successor. Successor creation is outside Goal criteria.
Then append its ID, request EXTERNAL coordinator archival AFTER completed FINAL,
send FINAL and stop. New activity requires fresh gate/preservation reconciliation.

### Goal closure, supersession and sole waiting successor

Bounded Envelope Goal complete after1384s (about23minutes), after implementation,
independent verification,one aggregate,documentation and terminal final audit.
Before successor creation the coordinator relayed the user's visible-progress
priority: the isolated Result-Batch micro-successor is explicitly superseded.
NONE of that former successor was created. Only minimal coordination/handoff
wording changed after Goalclosure; source/tests/UIDs/runner unchanged and no
additional tests. Fresh source/Freeze17 equality confirmed after that change.

Exactly ONE successor created after Goalclosure in saved Farming/local:
`01a09747-4039-79b1-831f-f6def6c0d295`,
“Duskroots R4 – sichtbarer Welt-Vertical-Slice”.
Complete current prompt retained in external checkpoint
`successor-verticalslice-prompt.txt`; prior Result-Batch prompts are superseded
historical evidence, not execution authorization. New task starts read-only,
without Goal/files/tests, and plans the coherent generation/admission/WorldRoot/
visible-terrain/player-readiness slice with internal data contracts. Its Decision
Point and fresh external release precede any implementation.

Successor waits for this actual completed FINAL, all owned operations terminal,
Goalcomplete, coordinator EXTERNAL archival AFTER FINAL and fresh sole-writer
release. This writer must not self-archive, edit sources or run further tests.
After successor-ID finalization, request external archival, send FINAL and STOP.

## SESSION HANDOFF — Claude runtime takeover (2026-09-23)

Owner: Claude (game implementation). Codex keeps prompt/documentation/Sprite-Fusion
migration. Git was initialised this session (branch `main`, baseline `a90179f`);
each side stages only its own paths.

Completed (commits):
- `65bc77e` four-cardinal facing (`CardinalFacing`, dominant axis + last-facing hysteresis) for player and SlimeMotion; quality_v5 diagonal files untouched.
- `417f1c1` R4: streamed generated terrain (radius 2, unload 3, ≤49 live, WorkerThreadPool generation) is the normal start world; bootstrap surface remains real fallback; opt-in `generated_world.tscn` removed.
- `b6df825` M1: `PlayerVitalsState` (health/rift energy/stamina, sprint drain, delayed recovery, rest), HUD bars bound, save schema 4 (`rebaseline-v4.json`); schema-3 saves import read-only.
- `8db8672` export presets (macOS/Linux/Windows); Linux arm64 release export verified to start and play.
- `ab88f7d` world-prop runtime (`world_props.json` manifest, deterministic per-chunk scatter, layer-2 collision).
- `11c25cb` procedural HD pixel-art placeholder props + seamless grass (`tools/world_props/generate.py`).
- `baea6a9` M6 slice: hostile Slime (Entity record, MobDirector spawns, chase/leash FSM, telegraphed attack damages player, punches defeat it, respawn cooldown, player defeat → respawn).
- `3b87969` M4 slice: Moosling-v3 companion (cardinal clips imported with verified hashes, curiosity/wariness, trust, [E] tames, follows).

Working correctly (headless, Godot 4.6.2): generated_world 196/0, world_props 13/0,
slime_combat 13/0, moosling_companion 11/0, sprite_contract 4705/0, motion 246/0,
session_state 51/0, save_system 53/0, foundation/clean_world/hud/no_inventory/
playable/transport/slime_motion/world_substrate all 0 failures.
Pre-existing, unchanged: test_art_ui "Rift light emits nothing in daylight" and
test_render_spike bake-manifest hash fail on the baseline too.

Open / next exact tasks:
1. Persist companion + defeated-spawn state (new save boundary; currently in-memory).
2. Night readability: after ~18:30 the world is near-black (atmosphere only lights the player).
3. Replace procedural props with Codex GPT-Image batch (brief: `artifacts/claude/codex-auftrag-erste-welt-assets.md`); switch generator to "fill missing IDs only" once Codex entries land.
4. Streaming origin rebasing for very long walks (float precision) — not started.
5. Player name / HUD name placeholder; interaction prompt polish.

Do not touch (Codex): `tools/sprite_fusion/**`, Documentation/prompt/agent structure, `game/assets/references/**`.
Read first next session: this handoff → `git log --oneline` → `game/scripts/world/generated_world.gd`, `game/scripts/entities/mobs/mob_director.gd`.
Validation tool: Godot 4.6.2 headless in a scratch copy (never import inside the shared checkout while the editor runs).

## SESSION HANDOFF — Claude terrain v4 + persistence (2026-09-23, later)

Completed (commits): c8a0f90 terrain v2 (terraces/cliffs/ramps/water) → cad3848 pixel water shader →
42fad92e v3 varied 0.5 m steps + player step-up → 4bae5f54 lighting/moonlit night + face-winding fix →
dc19fc67 save schema 5 (companion + respawn cooldowns, v3/v4 read-only) → 74d9758d tile pack
(tools/tile_pack/*, assets/runtime/world/pack, registry/biome_props.json, status "review") →
9f3b536c terrain v4 (fBm simplex terraces, biomes, grid lakes/ice, ponds/puddles, wind shader, particles).
Checks green: terrain_v2 16/0, generated_world 202/0, world_props 19/0, slime 15/0, moosling 15/0,
save_system 59/0. Not re-run: full check.py, export.
User decisions: see Claude memory "duskroot-tile-pack-decisions" (derive textures, cleaned pack, pack
replaces Codex staging props, magic built not generated). Lakes: straight cell-grid shores (user).
Open: user screenshot sign-off (artifacts/claude/terrain-v4/), wind gust global, cliff_corner files unused,
codex gpt-6-luna unavailable on ChatGPT account. Next per plan: Entity/PlayerEntity → App-Shell → M4 → M6
(see artifacts/claude/plan-audit-2026-09-23.md).

## SESSION HANDOFF — Claude world polish + Entity/PlayerEntity (2026-09-23 → 24)

State: all work is UNCOMMITTED in the working tree on top of 9f3b536c (ask the user before committing).
Binding tool from now on: Godot MCP Toolkit (editor plugin on :6550; bridge configured in root `.mcp.json`
via `npx -y @npgamedev/godot-mcp-server`, `GODOT_MCP_PROJECT_PATH=…/Farming/game`). Never run a headless
`--import` (so not `tools/check.py`) while the user's editor is open; run suites one by one instead.

Done (the user checked it visually, "fine for now"):
- World: iso camera kept; last-pressed facing (architecture amendment 2026-09-23); sun shadows for all props,
  mobs, animals and the player growing out of `ContactShadow` (`SpriteSunShadow` twin; `BlobShadow` deleted);
  cel-lit props with normal/depth maps (`tools/tile_pack/depth_maps.py`, registry schema 3, footprint collision);
  prop spacing; leaves fall from tree crowns; calmer grass tile; translucent lake shader.
- Locomotion: walk 1.9 / run 3.9 m/s, playback from the measured step length (0.75 / 1.15 m per loop), eased
  acceleration; the Moosling waddle is synced (its catch-up speed still slides: it needs a run/hop clip).
- Terrain: `game/scripts/world/terrain_contour_mesher.gd` builds natural terrace, shore and ramp edges
  (Gaussian-smoothed level and water fields with fBm noise, marching triangles on 0.25 m, worker thread).
  Biome crossfade in `terrain_top.gdshader` via atlases (Compatibility limit: 16 texture units).
- Plan step G (review pending): Entity record, ElementMatrix, FactionMatrix, PlayerEntity; save schema 6
  (`rebaseline-v6.json`; v5/v4/v3 read-only); new game → element choice; element accents plus HUD LV/XP;
  dev panel +100 XP. Test: `game/tests/test_entity_foundation.gd` (57/0).

Verification (2026-09-24, every runner suite run one by one, no import): 137,093 checks.
Failing:
1. render_spike 27: pre-existing, identical at HEAD.
2. terrain_v2 "A 1.5 m cliff cannot be walked or jumped up": the contour smoothing can leave a thin 0.5 m
   ledge at the foot of some cliffs (an intermediate threshold from a cell two cells away). That strip gets
   step collision, so the player climbs one step, and the rail then blocks. FIRST TASK next session: suppress
   sub-cliff slivers in `_bands`/`_wall` (e.g. merge thresholds whose zero lines lie within ~0.4 m, or rail
   every strip in a triangle whose total drop is at least CLIFF_LEVELS) and keep `test_terrain_v2` green.
Everything else is 0 failures, including generated_world 193, playable 193, transport 193 and save 61.

Next per the binding plan (rebaseline-clean-world-plan.md:404-422): App-Shell → M4 (mob foundation +
Moosling) → M6 (combat + Slime). Memory: `project_duskroot_session_2026_09_23.md`, `reference_godot_mcp.md`.

## SESSION HANDOFF — Claude App-Shell logic + edge readability (2026-09-24)

State: UNCOMMITTED on top of 6f10938e (ask the user before committing; the plugin install and other agents'
work stay uncommitted as before). Godot editor was open: no headless `--import`, suites run one by one.

Done:
- Cliff ledge fix: `TerrainContourMesher._cliff_across` (0.6 m probes); chunks mesh with 3 cell rings.
- App-Shell (plan step 2), logic complete, menus interim:
  - Settings: `game/scripts/settings/` (schema, store `user://duskroot/settings.cfg`, `DuskrootSettings`
    Default/Saved/Draft/Applied, input/audio/display adapters, 15 s display confirmation);
    UI `scripts/presentation/settings_menu.gd`. Tests: `tests/test_settings.gd` (102/0).
  - Bootstrap: no world at launch; `SpaceBackdrop` (`art/shaders/ui/space_backdrop.gdshader`); `app.gd`
    `app_state`, `open_world/close_world/cancel_load/exit_to_title`, `load_epoch` readiness barrier.
  - Worlds: `WorldDescriptor`, `WorldCatalogue` (`user://duskroot/worlds/<id>/world.json + save.json`),
    `world_menu.gd`, `PlanetPreview` (vendored PixelPlanets 8ec6ee30, only Rivers/LandMasses in natural
    colours). Old save slot and v3-v5/hearth imports removed from code (user decision; the user deletes the
    files). Tests: `tests/test_world_catalogue.gd` (78/0).
- Edge readability (user request): terrace tops carry the distance to their drop edge (UV2.y) and to the next
  wall's foot (COLOR.a); `terrain_top.gdshader` draws a dark outline, a light lip and a two-step foot shade;
  walls darken toward their foot. Review captures: `artifacts/world-review/edges_*.png` (before: `final_*`).

Verification (2026-09-24, one by one, no import): all 43 runner suites green except `test_render_spike`
(27 failures, pre-existing and identical at HEAD). Ported to the no-world-at-launch flow: foundation,
clean_world, hud, playable, entity_foundation, save_system, art_ui, no_inventory, moosling, render_spike.

Open / waiting on the user:
- Edge outlines: accepted by the user as they are (2026-09-24). Unused planet types removed.
- Delete the old save files (command given in chat); reset Controls to Defaults once in Settings (their
  stored settings still hold the old numpad zoom binding without the mouse wheel).

Next: complete menu redesign (HUD style; components float headless in space; earth-like planets float too;
focus/hover via mockups) → M4 (mob foundation + Moosling) → M6 (combat + Slime).

## SESSION HANDOFF — Claude menu redesign + Alpha planning (2026-09-24, late)

Commits: `84ce2464` (App-Shell logic, edge outlines), `7cb95a85` (floating menu redesign, DE/EN, bold
font fix). Suites: 42/43 green, `test_render_spike` 27 failures pre-existing.

New binding plan: **[Documentation/alpha-plan.md](../alpha-plan-2026-09-30.md)** (first Steam Playtest). It replaces the
post-R4 binding order; Sprite-Fusion items 12-20 are shelved; the user reworks the player character (do not
touch player sprites). All decisions come from nine question rounds with the user and are listed there.

Next session starts **phase A1 (terrain foundation)**:
1. Read alpha-plan.md §3 and §11-§13, `TerrainContourMesher`, `TerracedWorldGenerator`, `ChunkRuntimeCoordinator`,
   `GeneratedWorld`, `TerrainPresenter`.
2. Ask the user open point §13.10 once a small spike shows the options (refine natural terrain too, or edits only).
3. Build: fine field (0.5 m / 0.25 m) derived deterministically, per-chunk edit deltas under `worlds/<id>/edits/`,
   fine mesher with soft/hard columns and visual parity, dirty rebuild with atomic swap, simple flooding,
   headless-capable edit authority (intents, revisions, duplicate/stale rejection), tests + captures.
Working rules: ask instead of deciding (many questions welcome), German chat, Godot editor may be open
(no headless `--import`; run suites one by one; `tools/check.py` imports first), commit only own files
(other agents' docs stay uncommitted; mixed files: stage only own hunks).

## SESSION HANDOFF — Claude A1 terrain foundation (2026-09-24 → 25)

State: UNCOMMITTED in worktree `.claude/worktrees/busy-germain-e45827` (branch
`claude/busy-germain-e45827`) on top of 845497a4; ask the user before committing. The
worktree has its own `.godot` import cache (user-approved import inside the worktree only).

User decisions (question rounds + A1 spike): recorded in [alpha-plan §3.1](../alpha-plan-2026-09-30.md).
Spike code was removed after A1 landed (approach now in `TerrainContourMesher`); images in
`artifacts/a1-spike/` (`sheet_relief.png`, `sheet_edits.png`).

Built:
- Terrain v5 (`TerracedWorldGenerator`): 0.25 m steps, plateau 3.5, ramps 1.0–1.5 m, per-seed
  noise domain offset (v4 spawned every world on the same meadow: Simplex = 0 at the origin).
  Golden fixture `tests/fixtures/generated_world_v5.json`; shader level bias 64 (`LEVEL_BIAS`).
- `TerrainContourMesher`: CSG edit columns (soft Gaussian / hard box field with walls on column
  edges), flooded water, per-2 m-cell pieces (`only` rebuilds + `merge`), lazy generator cells.
- `TerrainEdits` (sparse deltas, binary region files `edits/r.<rx>.<ry>.dked`, SHA-256, atomic),
  `TerrainNaturalField`, `TerrainEditAuthority` (headless; intents, revisions, duplicate/stale,
  rate, range, bounds −8/+32 m, props block, occupancy, flooding with cap 1024).
- `GeneratedWorld`: main-thread job queue with per-frame budget (3 ms playing / 12 ms loading),
  staged admission (visual → 4 floor quadrants → sides), props one per job, dirty-cell rebuilds
  on workers with atomic `TerrainPresenter.swap` (only touched floor quadrants), `submit_edit`,
  `flush_edits`/`reload_edits`. Admission validation/hash moved to the worker
  (`ChunkManager.accept_verified`). These fix the chunk-load stutter (collect 18 ms + 12 ms floor BVH).
- Save: edits flush with every save; autosave every 5 min; load-last-save reloads edits;
  `WorldCatalogue.delete` also removes `edits/`. Dev brush (`TerrainDevBrush`, debug builds):
  B toggle, LMB/RMB raise/lower, `[`/`]` size, H soft/hard.
- Tests: new `tests/test_terrain_edits.gd`; `test_terrain_v2` and `test_generated_world` ported
  to v5. Review captures: `tests/capture_a1_review.gd` → `artifacts/a1-review/`.
- Later (2026-09-25): user accepted v5 relief (natural cliffs rare, no generated ramps; cliff/ledge
  tests on edited terrain in `test_terrain_v2`); non-solid cover props hide on edits. Fixes: soft
  edits use true distance away from their edge (no dark diamond), starter Moosling never on the
  spawn (`open_point_near` avoid radius), chunks admitted strictly nearest first, flood water follows
  the dug contour, joins its lake and shows a lake bed without edge outlines (`bed` UV2 flag, UV2.x
  now level+64+1). Slime test picks a clear line. Measured: streaming peak 6–8 ms, edit swap 73–135 ms
  (single brush), ~250 ms for a 40-intent burst.
- Open: flood mouth still shows the natural beach edge like a sand bar (user to judge); review
  captures `artifacts/a1-review/a1e_*` await user sign-off; commit needs user approval; the user
  deletes old v4 worlds (`~/Library/Application Support/Godot/app_userdata/Duskroot/duskroot/worlds/`).
