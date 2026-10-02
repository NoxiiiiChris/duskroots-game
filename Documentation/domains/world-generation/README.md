# World generation

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

## Purpose

Own world seeds, signed large-world chunk coordinates, deterministic
hierarchical terrain/content generation, semantic cells/surfaces/connectors,
streaming, origin rebasing and generated resource/landmark placement.

## Boundaries

Generation creates semantic data; world simulation owns live mutations and the
resolver selects presentation assets. Presentation may curve or rebase local
render geometry but must not alter stable world addresses. Perlin/noise is an
input, not the complete topology model.

## Current paths

`game/scripts/world/world_root.gd` is the neutral bounded R1 bootstrap.
The Valley constructor was removed. `game/data/valley.json` remains only as a
legacy palette reference for `game/art/3d/tools/dr/spec.py`, not live content.
The former transition plan and its target interfaces are archived in
[`rebaseline-clean-world-plan.md`](../../archive/rebaseline-clean-world-plan.md);
the current order is the roadmap [alpha-plan.md](../../alpha-plan.md).

After accepted R4, this domain supplies immutable seed and generator-version
input to the local-world `WorldDescriptor`; the selection UI never owns or
modifies generator rules.

Semantic generation selects only approved registry IDs from the
[world-asset production contract](../../asset-pipeline/world-asset-production.md).
Asset generation never changes terrain topology or generator RNG.
