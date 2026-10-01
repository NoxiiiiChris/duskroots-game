# Known issues

WORLD-008 correction is Planned: existing Config rejects integer cell_metres1/2/4
while accepting float1.0/2.0/4.0 despite its INT/FLOAT type guard. Confirmed by
bounded diagnostic; intentionally unchanged in the frozen source contract.


WORLD-001/004/005 retain their existing statuses. MacroRegion content identity
is bounded generation provenance; persistence compatibility and production
terrain/streaming remain Planned.

WORLD-001/005 and QA-004 remain Partially Implemented.
2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

| ID | Status | Issue |
|---|---|---|
| WORLD-001 | Partially Implemented | Isolated v1 macro/region height generation exists; production terrain/streaming/persistence is absent. |
| WORLD-002 | Unknown | Large-world streaming and memory limits are unknown. |
| WORLD-003 | Implemented | R1 clean WorldRoot/removal passes source/tree, full preservation regression and graphics; see R1 handoff. |
| WORLD-004 | Partially Implemented | v1 identity/goldens, border/order tests pass; persisted generator-version compatibility remains Planned. |
| WORLD-005 | Partially Implemented | R3 signed addresses, negative floor conversion, surfaces/connectors/descriptors and bounded lifecycle pass focused tests; actual origin rebasing, production generator attachment, renderer and streaming remain Planned. |
| WORLD-006 | Planned | No semantic tile catalogue/resolver or organic-terrain visual acceptance suite exists. |
| WORLD-007 | Planned | Seed-only local-world catalogue depends on accepted R4 seed/config/persistence contracts; no world-selection runtime exists. |
| MOB-001 | Planned | Moosling spawn integration is phase-gated until biome, navigation, persistence and streaming contracts are accepted. |
