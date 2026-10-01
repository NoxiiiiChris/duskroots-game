# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

- Process gate — `Implemented` as documentation contract: 15-minute focused
  slice budget, 45-minute phase gate, narrow aggregate triggers and visible
  runtime evidence. Operational compliance begins with the next R4 slice.
- Entity tests — `Planned`: schema/level/XP/evolution, element matrix, player
  colour-save-HUD, deterministic spawn/variants, sleep/restore/deltas, FSM,
  faction/navigation/leash, Moosling trust/talents and Slime hit/death/cooldown.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../rebaseline/R4-chunk-generation-request-envelope-v1.md).

User-directed deferral (2026-09-12): four checker boundary changes remain
reproducible; independent bit-decoded evidence explains checker classification,
while the upstream GPU precision stage remains Unknown. Final opt-in diagnostics:
532 / original 3 FAIL on each of Forward+ and Compatibility, 155 verified files
each. The separate 24 Compatibility receiver failures remain. No further pixel
investigation; R3 Partially Implemented, full ART-03 NOT_RUN. Independent R4 data
work is authorized by [this decision](../../rebaseline/R3-render-deferral-R4-data-entry.md).
[Exact evidence](../../rebaseline/R3-checker-cause-isolation.md).


R3 combined diagnostic checkpoint (`Partially Implemented`): shared moving
raster/subtle-curve test implemented, raster contract FAIL on both tested
backends. No R3/M2 completion. [Evidence](../../rebaseline/R3-combined-curve-raster.md).

R3 `Partially Implemented`: typed contracts, continuous traversal and backend-
scoped pixel regressions; full acceptance is tracked in the
[R3 handoff](../../rebaseline/R3-world-substrate.md).

R2 `Implemented` (2026-09-11): complete source/data/modal/payload
excision, minimal schema 3 and full phase gate; evidence tracked in
[R2 handoff](../../rebaseline/R2-no-inventory.md). Product milestones remain open.

R1 `Implemented` (2026-09-11): clean bootstrap/removal, full regression and
graphical gate pass; acceptance tracked in
[R1 handoff](../../rebaseline/R1-clean-shell.md). Product milestones remain open.

R0 `Implemented` on 2026-09-11; [baseline and R1 handoff](../../rebaseline/R0-baseline.md).
Register authoring failures are carried independently from active runtime preservation.

- M0: document evidence classes and domain test ownership.
- R0-R2: capture preservation hashes, validate a clean scene tree/render,
  remove inventory tests only after adding inventory-absence/save-safety tests,
  and run one whole gate at each true phase completion. Later internal slices
  use focused checks under the 15-minute budget.
- R3-R4: execute the mapped `GEN`, `SAVE`, `HEIGHT`, `LIGHT`, `ART`, `TERRAIN`,
  `DOC` and `PERF` cases for coordinate conversion, negative coordinates,
  stable surfaces, renderer comparison, same-seed hashes, shared borders,
  load-order/revisit/save stability, origin rebasing, cancellation, hysteresis,
  traversal safety, organic terrain and frame/memory budgets.
- M5: execute `DUN-01..04` for reservation, active-run resume, fresh next visit,
  reachability and duplicate-claim protection.
- M4: validate friendly Moosling animation playback, direction mapping, navigation,
  collision, deterministic spawn, unload/reload, save/load and duplicate-spawn
  protection and authority; do not reclassify the companion as hostile.
- M1: preserve character-animation/body-shader/HUD regressions and add vitals,
  stamina, rift-energy and HUD-binding behavior/negative tests. A later
  authorized direction migration must verify normalized diagonal movement plus
  deterministic North/South/East/West facing and prove zero active references
  before any diagonal-file removal.
- M2–M7: add behavior and negative tests with each feature.
- Asset W0–W3: after item 18, validate provider-reported Sprite Fusion
  provenance, unique semantic counts, directory/registry boundaries, RGBA/
  raster/pivot/projection contracts, duplicates/style drift, 1x/2x/4x review,
  real Godot day/night rendering, shader isolation/reduced motion/offscreen
  cost and skill reproducibility. These checks are `NOT_RUN`; inherited GPT
  Image 2.0 records are migration evidence, not target-provider acceptance.
- M8: run target hardware, export, save migration, accessibility and release QA.

Every milestone needs automated or manual evidence plus updated documentation.

- Post-R4/M2 application shell: execute the
  [shell acceptance matrix](../../Tests-README.md#application-shell-acceptance)
  with each slice; new runtime cases currently NOT_RUN. M8 adds target hardware/
  export, M7 real peers. Static documentation checks close no existing v2 row.
