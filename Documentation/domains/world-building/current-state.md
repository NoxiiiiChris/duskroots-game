# Current state

2026-09-27 A4 (branch `claude/elegant-davinci-15e1f0`, not merged yet):
building beyond terrain exists — a structure layer (pieces and plates on
the 0.5 m column grid, own region files), a headless structure authority
(costs, support, plots with trust protection, echo, respawn), room
recognition for homes and the rift-core / chest / fusion artefact panels.
Decisions: [alpha-plan §7.1](../../plan/base-and-housing.md#71-a4-decisions-user-2026-09-27);
state and evidence: [progress/alpha-a4.md](../../progress/alpha-a4.md).

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

R4 now reuses Surface/TileDescriptor for isolated generated ground data. It
creates no building or mutation behavior; surfaces are non-traversable until
an explicit contour/collision contract is qualified.
[Contract and evidence](../../archive/rebaseline/R4-hierarchical-data-v1.md).

Status: `Partially Implemented` for R3 substrate; production building `Planned`.

R1 replaces the populated valley with a neutral collision-bearing WorldRoot.
No houses, signs, props, crops, paths, bridges or fixture actors are instantiated;
legacy station interactions are rejected. No authoritative grid-based
construction or terrain mutation system exists. The R1 gate and retained
source-art consumers are tracked in [the handoff](../../archive/rebaseline/R1-clean-shell.md).

R3 typed address/surface/connector/descriptor contracts, continuous bridge/ramp
traversal and isolated height-aware picking now have focused tests. The local
diagnostic mutation checks range, ready floor, height, tool, sight, revision
and bounded replay before one commit; only the addressed level changes.
State tests: 121 PASS; Mobile graphical spike: 139 PASS. This does not implement
production construction, mutation persistence or M7 authority. See the
[interaction boundary](../../archive/rebaseline/R3-interaction-contract.md) and
[R3 checkpoint](../../archive/rebaseline/R3-world-substrate.md).
