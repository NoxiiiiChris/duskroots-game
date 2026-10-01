# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

R2 `Implemented` (2026-09-11): complete source/data/modal/payload
excision and minimal schema 3 exist; full phase gate and evidence tracked in
[R2 handoff](../../rebaseline/R2-no-inventory.md). Product milestones remain open.

- R2: introduce a minimal clean-world schema/path or explicit incompatible-load
  result; preserve the old schema-2 file untouched and remove inventory fields.
- M1: implement the private Rifthollow progression record and persisted
  `PlayerVitalsState`, including stamina, revision and migration tests.
- M2: define world seed/contract, stable world addresses, surfaces, mutations
  and moon/stars persistence.
- Post-R4: add an isolated local-world catalogue for `WorldDescriptor`; test
  create/load/delete confirmation, corrupt entries, seed validation and strict
  preservation of rebaseline and legacy saves.
- M5: persist portal visit sequence, exact active run, closed-run claims and
  rewards; prove `DUN-01..04` and applicable `SAVE-*` cases.
- M7: validate shared/private reconnect snapshots.
- M8: run migration, corruption and interrupted-write QA.

- Post-R4/M2 application shell: separate versioned Settings store precedes runtime
  adapters and UI; catalogue/Descriptor then feed bounded world-load orchestration.
  No early Settings-core exception. Preserve protected saves and define commit/
  recovery semantics without copying CQ-03 into a new store.
  [Ordered contract](../../../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
