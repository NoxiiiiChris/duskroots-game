(Moved here from `Project_Knowledge/project-state/08-issue-overview.md` on 2026-09-30 when the plan was restructured; a Codex-era page, not maintained since 2026-09-23 and not binding. The current state is in [`00-current-state.md`](../../00-current-state.md) and the roadmap [alpha-plan.md](../../../../Documentation/alpha-plan.md).)

# Global issue overview

New canonical issues: `ENTITY-001` shared foundation (`Planned`), `ENTITY-002`
PlayerEntity (`Planned`), `MOB-001` friendly Moosling M4 (`Planned`), `MOB-002`
hostile Slime M6 (`Planned`), `QA-009` progress/test budget
(`Partially Implemented`) and `ANIM-MOOS-001` visible K.O. clip (`Blocked`).
See `Documentation/issues/open-issues.md` for full records.

WORLD-008 correction is Planned: existing Config rejects integer cell_metres1/2/4
while accepting float1.0/2.0/4.0 despite its INT/FLOAT type guard. Confirmed by
bounded diagnostic; intentionally unchanged in the frozen source contract.

2026-09-20 reconciliation: the former R4 writer left an opt-in technical
generated-world slice, not an accepted world. Focus 2 failed 5/117 checks,
Graphics 1 failed 9/138 checks, the post-graphics correction is unverified and
the aggregate was not run. This remains within existing `WORLD-001`,
`WORLD-005` and `QA-004`; no duplicate issue ID was created. Exact evidence and
hashes are in the
[migration baseline](../../../../Documentation/archive/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).

Sprite-Fusion migration item 4 completes the evidence-backed
[KEEP/MIGRATE/REPAIR/DELETE inventory](../../../../Documentation/archive/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md)
and item 5 repairs the classified active core/domain contradictions. This
resolves documentation inconsistency only: no runtime/asset issue or issue
status changes. Item 6 maps the accepted target into existing M0–M8, R4 and
  W0–W3 surfaces without promoting them or replacing technical contracts. Item 7
  updates the existing skill contracts. Item 8 adds a dry-run-first central
  adapter without a provider request; item 9 is now the sole `NEXT`.
  `ANIM-TOOL-001`, `ART-011` and `QA-006` stay open because no four-cardinal
  candidate, world-asset skill or runtime proof was produced.

The binding future runtime directional target is four cardinal outputs
(`N/S/E/W`), not a new issue or a runtime change. The provider may produce all
eight directions as one retained raw batch; only four reviewed cardinal views
are later integration candidates. Normalized diagonal movement remains;
stable facing is defined by the architecture decision. Active `quality_v5`
eight-direction files stay unchanged until later zero-reference proof and a
verified external backup. Separately isolated R4 repair/verification may be
prepared without concurrent shared-checkout/canonical-surface writes; evidence
and integration remain serialized, beginning with the post-Graphics-1 fix.


WORLD-001/005 and QA-004 remain Partially Implemented.
2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

2026-09-10: `ANIM-001` source heel cuts and `COMBAT-001` unreachable mouse
attack route are resolved for the local default. Full RPG combat remains
planned; see [resolved issues](../../../../Documentation/issues/resolved-issues.md).

The canonical detailed issue register is
`Documentation/issues/open-issues.md`. This page keeps only project-level
blockers and cross-domain risks visible in the global state.

The [2026-09-12 Sol source audit](../../../../Documentation/audits/2026-09-12-code-quality.md)
adds eight scoped findings (CQ-01–08), including P1 nontransactional asset
promotion. CQ-01 now has an implemented/tested local recovery contract;
other remediation is Planned. Original static findings are not runtime failures
reproduced by this review. They do not replace the 37 stable acceptance IDs.

| ID | Severity | Status | Project impact |
|---|---|---|---|
| CONCEPT-001 | P1 | Partially Implemented | Rifthollow name and narrative boundary are fixed; history and cultures still block M0 completion. |
| PLAYER-001 | P1 | Planned | `PlayerVitalsState`, stamina rules and HUD binding are specified but not implemented. |
| RPG-001 | P1 | Planned | New rift-energy and RPG systems are not implemented. |
| WORLD-001 | P1 | Partially Implemented | Persistent seed/chunk world and accepted production presentation are absent; the opt-in nine-chunk technical source has failed runtime/graphical evidence and is not a production world. |
| DUNGEON-001 | P1 | Planned | Persistent portals and recurring deterministic dungeon runs are not implemented. |
| WORLD-005 | P1 | Partially Implemented | R3 typed data and isolated generation exist; the opt-in runtime slice is unaccepted, and production rebasing, streaming plus sprite-driven renderer acceptance remain open. |
| ART-009 | P1 | Partially Implemented | Isolated raster/curve/caster tests have backend-scoped evidence; Compatibility receiver failure and production camera/effects/curve/performance qualification remain open. |
| ART-011 | P1 | Planned | Post-R3 world-asset programme: minimum 500 accepted unique IDs; first-100 human-approved tranche gates the reproduction skill. No production/acceptance evidence yet. |
| QA-006 | P1 | Planned | World-art provenance/count/pixel/style/shader and promotion validators are not implemented; existing diagnostic tests do not substitute for them. |
| QA-004 | P1 | Partially Implemented | GEN-02, ramp/interaction and bounded LIGHT-02/03/04 cases have evidence; remaining acceptance rows are explicitly open or failing. |
| QA-007 | P2 | Implemented | Synthetic held-input loss diagnosed; test-only reassertion passes eight release controls and a real external interruption. Failed attempts retained; production input/physics unchanged. |
| MOB-001 | P1 | Planned | Moosling animation candidate exists in a separate task but has no verified entity, spawn, streaming, persistence or runtime integration contract. |
| NET-001 | P1 | Partially Implemented | Existing ENet groundwork is not co-op acceptance. |
| ART-003 | P2 | Deprecated | Historical direct-to-manifest run has 489 failures; it remains evidence, not the current pipeline. |
| ART-004 | P3 | Planned | Optional future generated body variant remains unapproved; manual sprite-art work is user-owned and does not block R0-R4 or M1 engineering. |
| ANIM-TOOL-001 | P2 | Partially Implemented | Animation skills/tooling validate, but selected adapter and sampled visual coverage is not blanket clip/Godot acceptance. |
| UI-004 | P1 | Partially Implemented | HUD slots exist, but vitals values are placeholders and the third node retains a legacy internal name. |
| WORLD-003 | P1 | Implemented | R1 clean WorldRoot/removal passes source/tree, full regression and graphical gate; see R1 handoff. |
| INVENTORY-001 | P1 | Implemented | R2 removes legacy inventory across source/input/UI/data/save/transport; full aggregate/graphics pass. |
| SAVE-003 | P1 | Implemented | Strict schema 3 and protected old-save path pass 48 assertions and complete R2 gate. |
| QA-002 | P1 | Implemented | R0–R2 clean-world, inventory-absence, schema/preservation and full graphics gates pass. |
| RELEASE-001 | P0 | Unknown | Target hardware, export and release QA are unknown. |

Each issue must be maintained in the relevant domain's `known-issues.md` and
the central issue register. `Implemented` issue resolutions also require a
regression test.

## Application-shell additions — 2026-09-12

- UI-008 `Planned`: Settings/adapters/settings-first startup absent.
- UI-009 `Planned`: Continue/load, hidden status, transition/cancellation and
  menu simulation policy gaps; UI-002 owns mouse-only punch/remapping.
- DOC-APP-001 `Partially Implemented`: stale schema path/test/pause wording
  clarified; actual Godot 4.5.2 versus project feature 4.6 compatibility Unknown.
- WORLD-007/UI-007/SAVE-005 and CQ-03 retain their existing scope.

[Reproduction, fixes, tests and risks](../../../../Documentation/issues/open-issues.md#application-shell-findings--2026-09-12).
Runtime remediation is strictly post-R4/M2, all new behavior tests NOT_RUN.
