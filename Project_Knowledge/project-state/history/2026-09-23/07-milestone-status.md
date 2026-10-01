(Moved here from `Project_Knowledge/project-state/07-milestone-status.md` on 2026-09-30 when the plan was restructured; a Codex-era page, not maintained since 2026-09-23 and not binding. The current state is in [`00-current-state.md`](../../00-current-state.md) and the roadmap [alpha-plan.md](../../../../Documentation/alpha-plan.md).)

# Milestone status

## Reconciled scope — 2026-09-23

- R4 — `Partially Implemented`: data contracts and an opt-in nine-chunk
  technical prototype exist; the prototype's focused/graphical checks failed,
  its aggregate did not run, and visible production terrain, accepted
  ChunkManager consumption and safe loaded spawn remain open.
- M1 — `Partially Implemented`: preserved player/HUD/glow exist; PlayerEntity,
  vitals, level/XP/element and sprite-based energy-tool foundation remain open.
- M4 — `Planned`: shared Entity/Mob foundation and friendly Moosling added.
- M6 — `Planned`: first hostile elemental/size-varied Slime added.
- Validation-process contract — `Implemented` in documentation; operational
  compliance remains tracked by `QA-009` as `Partially Implemented`.
- Sprite-Fusion migration items 1–8 — complete: repository/writer truth
  and active asset/reference hashes are frozen in the
  [baseline](../../../../Documentation/archive/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md),
  and the supplied [migration specification](../../../../Documentation/archive/sprite-fusion-migration.md)
  is persisted and routed. Item 3 adds the accepted documentation-only
  [presentation decision](../../../../Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20).
  Item 4 adds the evidence-backed
  [repository inventory](../../../../Documentation/archive/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md)
  without implementing any classified change. Item 5 repairs the five
  classified active documentation groups and standardizes the visible-2D
  versus spatial-infrastructure boundary. Item 6 maps that target into the
  existing M0–M8, R4 and W0–W3 plan/status surfaces without replacing their
  technical contracts or promoting a milestone. Item 7 migrates the reusable
  skill contracts and shared templates to complete references and four
  cardinal outputs, with retained technical/visual/human, hash, backup and
  promotion gates. The old eight-view foundation remains historical; W2's
  world-asset skill still awaits 100 accepted IDs. Item 8 adds the central
  offline-first adapter, corrected to permit a complete eight-view provider
  batch while retaining only four cardinal integration candidates. No live
  provider, registry, runtime or asset
  acceptance evidence. Item 9 is the only next chronological step. No milestone
  is promoted.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../../../Documentation/archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

2026-09-12 rotation: CQ-01 local tooling recovery is implemented/tested but
changes no R3/M2 acceptance outcome. Outgoing writer stops at the
[handoff](../../../../Documentation/archive/rebaseline/session-handoff-2026-09-12.md);
The isolated R4 data slice now exists; world-art production remains Planned.

This file tracks the relationship between the existing runtime and the new
Rifthollow RPG design. The new design is deliberately rebaselined at M0; the
legacy local farming M2 foundation does not count as completion of new RPG
milestones.

Mandatory transition status: R0/R1/R2 are `Implemented` ([R2 evidence and handoff](../../../../Documentation/archive/rebaseline/R2-no-inventory.md)); R3 is `Partially Implemented` (typed data, renderer spike open); R4 is `Partially Implemented`. They establish evidence,
remove deprecated populated-world and inventory paths, create the clean chunk
surface/render substrate and implement deterministic hierarchical semantic
terrain with bounded streaming before normal
milestone expansion. See the
[transition plan](../../../../Documentation/archive/rebaseline-clean-world-plan.md).

Item 6 mapping boundary: R4 retains seed/configuration, semantic generation,
request admission, lifecycle, bounded streaming, collision, traversal,
persistence and safe-spawn acceptance. M1/M6 visible tools, magic and effects
use sprites/sheets/decals/masks; M2–M5 visible terrain, structures, props,
entities and portals use sprites/tiles over that substrate; M7 authority and M8
release ownership are unchanged. W0–W3 remain `Planned` at 0/500 and item 18
still owns the operational Sprite Fusion provider migration.

Future directional acceptance is four-cardinal only: North, South, East and
West. Normalized diagonal movement remains, but visible facing uses the binding
dominant-axis/last-facing rule. Active quality_v5 eight-direction assets remain
preserved current-state evidence until a separately authorized, tested
migration; no diagonal-file deletion is authorized.

Independent R4 repair/verification may be prepared in an isolated working copy
without writing this shared checkout or canonical records. Integration and any
status change remain serialized under one released writer. A continuation must
begin from Focus 2's 5/117 and Graphics 1's 9/138 failures, verify the unrerun
post-graphics correction first and must not reactivate the old task as complete.

| Milestone | New-design status | Evidence | Next gate |
|---|---|---|---|
| M0 | Partially Implemented | Technical paper, master prompt, fixed Rifthollow name, discovery-led narrative boundary and asset registry/style contracts | Species history, cultures and moon/stars mythology |
| M1 | Partially Implemented | Registry-backed player; reviewed local quality_v5 directional clips, grounded jump phases and alternating punch hooks; 2D body-rift glow shader; implemented HQ-v3 HUD framework | `PlayerVitalsState`, stamina/energy rules and binding, personal progression and first sprite-/sheet-/decal-based Rift-energy tool; manual sprite-pixel corrections are outside the Codex gate |
| M2 | Planned | R1 clean shell and partial R3 data/render/raster/subtle-curve diagnostics exist; no complete product acceptance | Production world/surface and sprite-driven spatial presentation integration plus remaining R3/R4/M2 gates |
| M3 | Planned | Old inventory-coupled farming was removed by R2 | New grid/farming/resource contract consuming approved sprite registry IDs without reviving legacy inventory |
| M4 | Planned | Isolated R4 data foundation; no product acceptance | Persistent practically infinite hierarchical terrain, semantic resolver, sprite/tile presentation, origin rebasing and bounded streaming |
| Post-R4 | Planned | Documentation contract only | Local `WorldDescriptor` catalogue, immutable seed selection and deterministic presentation-only globe preview; preserve protected saves |
| M5 | Planned | None | Persistent portals and recurring deterministic per-visit dungeon runs with sprite/tile/decal presentation independent of run state |
| M6 | Planned | None | Sprite-/sheet-/decal-based tool and magic library plus combat |
| M7 | Planned | ENet groundwork only; no acceptance | Host/client authority and reconnect |
| M8 | Planned | None | Release, target-hardware, Sprite Fusion provenance/import and accessibility QA |

Asset programme checkpoint: W0-W3 are `Planned`, accepted count 0/500. W0 is
the provider-independent post-R3 contract freeze; the operational Sprite Fusion
provider migration remains unimplemented and belongs to chronological item 18.
W1 retains the first 100 accepted cross-category semantic IDs in batches of at
most 25, W2 retains the later project-local reproduction-skill gate, and W3
retains the 500-ID target. Production may run beside R4, but activation belongs
to the consuming milestone and cannot satisfy its runtime acceptance by itself.

Moosling integration checkpoint: `Planned`. The candidate belongs after the
accepted world/surface/chunk substrate, never in the R1 clean bootstrap. Target
M4 as friendly_animal/player_companion. Candidate technical QA and hashes PASS;
fresh visual/provenance and entity-runtime gates remain open. See the
[Moosling contract](../../../../Documentation/domains/characters/moosling-integration-contract.md).

HUD integration checkpoint: presentation framework `Implemented`; authoritative
health/rift-energy/stamina binding `Planned`. The checkpoint contributes to M1
but does not close it.

Milestone updates must also be recorded in
`Documentation/progress/milestone-log.md` and the affected domain's
`milestones.md`.

## Application-shell mapping — 2026-09-12

M0 specification integration `Implemented`; M0 overall remains
`Partially Implemented`. Post-R4/M2 Settings, real adapters, existing-menu UI,
bootstrap, local catalogue and world-load slices remain `Planned`; Settings core
has no early-entry permission. M7 network and M8 hardware/export boundaries
remain unchanged. No R4 acceptance or existing milestone status is promoted.
[Canonical dependency table](../../../../Documentation/domains/ui-and-input/decisions.md#ordered-implementation-slices).
