# Current project state

## Sprite-Fusion migration reconciliation — 2026-09-22

Chronological migration items 1–8 are complete. The supplied
[Sprite-Fusion migration specification](../../Documentation/sprite-fusion-migration.md)
now has one canonical in-project location and is linked from the three existing
routers. Item 3 records the binding
[sprite-driven 2.5D presentation decision](../../Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
in the existing architecture/domain decision hierarchy. This is an accepted
documentation decision, not runtime implementation or visual acceptance. Item
4 is the completed evidence-backed
[KEEP/MIGRATE/REPAIR/DELETE inventory](../../Documentation/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md);
classification performed no repair, migration, deletion, reimport or provider/
runtime implementation. Item 5 then repaired the classified `DOC-04`,
`DOC-05`, `DOC-06`, `DOC-10` and `DOC-13` active documentation surfaces
without changing runtime/provider/asset state. Item 6 then maps the accepted
presentation into the existing M0–M8, R4 and W0–W3 plan/status surfaces while
preserving their data, admission, streaming, collision, save and acceptance
contracts. Item 7 migrates the existing character/variant/QA/integration skill
contracts and the future world-asset skill contract to the four-cardinal
Sprite-Fusion target while retaining all review/promotion boundaries. Item 8
adds the offline-first central adapter; item 9 is `NEXT`. No provider request
or asset was produced. R4 remains
`Partially Implemented`: the former sole-writer task
`01a09747-4039-79b1-831f-f6def6c0d295` left an opt-in nine-chunk technical
terrain prototype, but its focused and graphical runs failed and its planned
aggregate/handoff never ran. It is no longer an active writer. Normal startup
still uses `BootstrapWorld`; no generated production world is accepted.
R0/R1/R2 remain `Implemented`; R3/R4 remain `Partially Implemented`.
Future visible directional output is bindingly limited to `N/S/E/W` while
diagonal movement stays normalized. Active `quality_v5` eight-direction files
remain unchanged current-state evidence pending later zero-reference proof and
verified external backup.

The active migration sequence and exact next item are in the
[clean-world plan](../../Documentation/rebaseline-clean-world-plan.md). Frozen
source/asset hashes and retained failure evidence are in the
[2026-09-20 baseline](../../Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).
Item 8 adds the offline-first [central adapter](../../tools/sprite_fusion/README.md),
corrected to retain all eight raw provider directions while allowing only four
reviewed cardinal integration candidates. No provider call or asset promotion
occurred; item 9 is the sole `NEXT`.
The exact successor and release condition are recorded in the latest handoff.

The common Entity architecture is `Planned`: player and all interactive world
objects use the new [Entity domain](../../Documentation/domains/entities/README.md).
Moosling is binding friendly M4; Slime is binding first hostile M6. The new
15/45-minute validation budget and 8–10-session plan-health audit are mandatory.
This section supersedes older writer/task wording below where chronology differs.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Writer01a0972b entered after predecessor01a09717 completed FINAL/Goal and all
operations, coordinator external archival AFTER FINAL and fresh release.
The bounded Goal owns only Envelope-v1; animation/Shell baseline preserved.
R3 visual deferral authorizes independent R4 data only.
[Binding decision](../../Documentation/rebaseline/R3-render-deferral-R4-data-entry.md).
[Current evidence](../../Documentation/rebaseline/R3-checker-cause-isolation.md).

Canonical status for the actual implementation, distinct from the full brief.

**Session rotation / single writer:** read the
[2026-09-12 handoff](../../Documentation/rebaseline/session-handoff-2026-09-12.md)
before continuing. The previous writer 01a095bc completed the
final combined check (6,149 Godot / 27 Python PASS).
[Current qualification](../../Documentation/rebaseline/R3-successor-qualification-2026-09-12.md).

Synchronized baseline (2026-09-12): Rifthollow terminology is canonical;
quality_v5 directional idle/walk/run/jump/sprint-jump/sleep/left-right-punch,
retained sit poses, the 2D body-rift glow shader and HQ-v3 HUD are
`Implemented`. Product M0 and M1 remain `Partially Implemented`. HUD stat
binding and player vitals/stamina remain `Planned`. R1 removed the populated
valley/world fixtures; R2 removed the deprecated inventory/shared-storage
stack and passed its preservation gate. R3 typed data and diagnostic renderer
work are `Partially Implemented`; R4 remains `Partially Implemented` in the R0-R4
[clean-world transition](../../Documentation/rebaseline-clean-world-plan.md); see
[`Documentation/domains/player-state/`](../../Documentation/domains/player-state/).
Architecture v2 additionally specifies a persistent practically infinite
semantic world, multi-surface addresses, a reversible renderer spike and
recurring per-visit dungeon runs. Production generation/streaming and dungeon runtime
remain `Planned`; R3 data and backend-scoped tests have bounded evidence in the
[migration matrix](../../Documentation/architecture-v2-migration-matrix.md).

- [00 Current state and release readiness](00-current-state.md)
- [01 Module map](01-module-map.md)
- [02 Implemented capabilities](02-implemented-capabilities.md)
- [03 Open work](03-open-work.md)
- [04 Known risks](04-known-risks.md)
- [05 Integration map](05-integration-map.md)
- [06 Validation status](06-validation-status.md)
- [07 Milestone status](07-milestone-status.md)
- [08 Global issue overview](08-issue-overview.md)
- [Source-quality audit and remediation backlog](../../Documentation/audits/2026-09-12-code-quality.md)
- [Deprecated historical state-page archive](history/2026-09-12/README.md)
- [Domain documentation](../../Documentation/domains/)
- [Progress log](../../Documentation/progress/README.md)
- [Issue register](../../Documentation/issues/)
- [AI development contract](../../Documentation/ai-development-contract.md)
- [Codex session-rotation protocol](../../Documentation/session-rotation-protocol.md)
- [Entity domain](../../Documentation/domains/entities/README.md)
- [Latest session handoffs](../../Documentation/progress/session-handoffs.md)
- [Art and UI direction](../../Documentation/art-direction.md)
- [Generated asset pipeline](../../Documentation/asset-pipeline/README.md)
- [Sprite-Fusion-target world-asset production contract](../../Documentation/asset-pipeline/world-asset-production.md)
- [Snapshots policy](snapshots/README.md)
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../Documentation/domains/ui-and-input/typography.md).

Animation authoring/QA now uses the project-local [Duskroot animation skills](../../docs/animation-pipeline/README.md). See that index for source-backed references, candidate-only tests and explicit remaining limits. Older generic production prompt instructions are superseded for the body-part workflow; historical records remain evidence.
