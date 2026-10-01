# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

- R4 visible vertical slice — `Partially Implemented`: finish generation,
  admission, ChunkManager consumption, sprite-/tile-based visible terrain and
  safe player start as one slice; preserve semantic data, lifecycle, bounded
  streaming and invisible collision; no additional autonomous micro-contracts.
- M4 Entity ecology — `Planned`: deterministic spawn candidates and population
  budgets only after collision/navigation-ready surfaces.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../rebaseline/R4-chunk-generation-request-envelope-v1.md).

R1 `Implemented` (2026-09-11): clean bootstrap/removal, full regression and
graphical gate pass; acceptance tracked in
[R1 handoff](../../rebaseline/R1-clean-shell.md). R2 and product milestones remain open.

- R1: remove the populated valley and establish a clean playable shell.
- R3/M2: define `WorldRoot`, seed, generator version, signed chunk,
  `WorldAddress`, cells, multiple surfaces/connectors and clean bootstrap
  boundaries; execute the reversible renderer vertical spike.
- R4/M4: implement hierarchical macro/route/surface generation, deterministic
  environmental fields, semantic tile resolution, organic terrain, origin
  rebasing and bounded streaming.
- M8: profile generation, loading stalls and memory on target hardware.
- M4: add deterministic Moosling spawn candidates only after terrain/biome,
  navigation, streaming and persistence contracts are accepted; no R1 clean-
  world fixture placement.
- Post-R4: expose accepted immutable seed and generator version through
  `WorldDescriptor` for local catalogue creation/loading. No selection UI may
  invent planet types or alter the accepted generation contract.
- R4/M4 presentation: map semantic terrain/biome/resource descriptors to
  accepted world-asset registry IDs. Missing art uses explicit validated
  fallback, never an implicit staging or legacy scan. Technical 3D comparison
  and collision geometry are not production-visible terrain exceptions.

Acceptance requires `GEN-01..05`, `SAVE-01..04`, `HEIGHT-01..03`,
`TERRAIN-01..08` and `PERF-01..02`: same-seed reproducibility independent of
load order/revisit/save, negative-coordinate correctness, stable surfaces,
identical shared borders, stale-job cancellation, unload hysteresis,
collision-ready traversal, organic silhouettes and measured budgets.

- Post-R4/M2 application shell: provide accepted bounded chunk/persistence and
  collision-ready contracts to the [load pipeline](../../../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
  Request identity rejects stale completion; world preparation never rerolls
  topology or loads the whole world. Existing R4 work/acceptance is unchanged.
