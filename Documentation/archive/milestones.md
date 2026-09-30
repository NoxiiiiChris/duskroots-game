# Duskroots production milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

**2026-09-24:** the binding product order is the [Alpha plan](alpha-plan-2026-09-30.md)
(first Steam Playtest, phases A1-A9, mapped onto M0-M8 in its §12). The
Sprite-Fusion migration items 12-20 are shelved (user decision). Status rows
below lag behind the runtime; see the latest session handoff.


2026-09-23 migration item 8: the central Sprite Fusion development adapter
exists with an offline default. It can stage the complete eight-view provider
batch and reserves only reviewed N/S/E/W for later integration. It has no
live provider, candidate, registry, promotion, Godot or milestone acceptance
evidence. Item 9 is the sole `NEXT`; all M0–M8, R4 and W0–W3 statuses below
remain unchanged.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../rebaseline/R4-chunk-generation-request-envelope-v1.md).

The new product direction is tracked from M0. The executable project currently
contains the clean local Duskroot foundation; R2 removes legacy farming pending M3,
and that groundwork is not
counted as completion of the new RPG milestones.

Before M1-M8 continue, the mandatory R0-R4 transition in
[`rebaseline-clean-world-plan.md`](rebaseline-clean-world-plan.md) establishes
the evidence baseline, removes populated prototype content and the current
inventory stack, creates the clean world substrate and then implements
deterministic persistent semantic terrain and bounded streaming. Perlin fields
remain one input, not the complete world architecture. These transition phases use the same
completion gate as product milestones.

| ID | Scope | Status |
|---|---|---|
| M0 | Concept, mythology, cultures, contracts and documentation (species named: Rifthollow) | Partially Implemented |
| M1 | Character, player-vitals/rift-energy state and first sprite-/sheet-/decal-/mask-based Rift-energy tool | Partially Implemented |
| M2 | Clean world root, world/surface model, reversible diagnostic render spike, grid/seed/chunk substrate, moon/stars and sprite-driven spatial 2.5D presentation | Planned |
| M3 | Farming and grid-based world building | Planned |
| M4 | Deterministic persistent, practically infinite chunk-based outer world | Planned |
| M5 | Persistent rift portals, recurring deterministic dungeon runs and discovery-led story | Planned |
| M6 | Full sprite-/sheet-/decal-/mask-based tool/magic library, combat and energy tree | Planned |
| M7 | 2–4 player co-op, authority and reconnect | Planned |
| M8 | Performance, accessibility, migration and release QA | Planned |

## Sprite-Fusion mapping — migration item 6

This is a mapping into the existing milestones, not a new roadmap. It changes
no milestone status and implements no runtime, provider, skill or asset work.
M0 owns the accepted documentation architecture; M1 owns the preserved player
plus the first visible sprite-based Rift-energy tool; M2 owns the spatial world
substrate and sprite-driven presentation boundary; M3 owns sprite-based farming
and construction consumers without restoring legacy inventory; M4 owns the
deterministic streamed world and sprite/tile semantic presentation; M5 owns
sprite-based portals/dungeon presentation over unchanged run persistence; M6
owns sprite-based tools, magic and effects over independent combat authority;
M7 retains multiplayer authority and reconnect; M8 retains target-hardware,
import/provenance, accessibility, export and release acceptance.

R4 remains the prerequisite content-free terrain slice. Sprite presentation
does not replace its seed/configuration, semantic data, request admission,
lifecycle, bounded streaming, collision, traversal, persistence or safe-spawn
contracts. The diagnostic 3D comparison and retained bake evidence are not
production alternatives. Asset W0–W3 remain `Planned` at 0/500; item 18 still
owns their operational move from the inherited provider contract to Sprite
Fusion while preserving batches of at most 25, unique-ID counting, the
first-100 skill gate, QA, promotion and consumer-owned activation.

Every future direction-dependent visual deliverable uses only North, South,
East and West. Diagonal movement remains normalized and selects a cardinal
animation through the binding dominant-axis/last-facing rule. Existing active
quality_v5 eight-direction assets remain unchanged until a separately
authorized and tested migration; their current existence is evidence, not a
future acceptance requirement.

The unaccepted opt-in nine-chunk R4 prototype remains migration input: normal
startup is `BootstrapWorld`; Focus 2 has 5/117 failures, Graphics 1 has 9/138
failures, the post-graphics correction was not rerun and no aggregate/final
handoff exists. A fresh R4 continuation may be prepared in an isolated working
copy, but only one released writer may integrate into this shared non-Git
checkout or alter canonical status. It must verify that correction first and
cannot reactivate the old task as completed.

## Milestone completion gate

A milestone is complete only when the scoped behavior is implemented, relevant
automated or manual validation exists, every affected domain document is
updated, global progress/status is updated and open risks are recorded.

## M0 – concept and specification

Finalize character identity, moon/stars/rift mythology,
cultures, story boundaries, EarthBound separation, system contracts and this
documentation workflow.

Application-shell specification is integrated in
[UI/input decisions](../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
This scoped documentation result does not complete M0 or implement the shell.

## M1 – character and rift core

Preserve the implemented controllable Rifthollow foundation, quality_v5
directional idle/walk/run/jump/sprint-jump/sleep/punch state machine, retained
sit poses, visible body-rift shader and HQ-v3 HUD framework. Deliver
authoritative `PlayerVitalsState`, stamina
consumption/recovery/sleep rules, rift-energy state, HUD binding, one
sprite-/sheet-/decal-/mask-based Rift-energy tool action, personal progression data and a small
testable interaction area.

The player becomes a `PlayerEntity` with stable identity, level 1–100, XP,
faction and primary element. Its black body stays fixed; element determines the
rift/accent palette. New characters choose one of five base elements (palette v2, 2026-09-26) after world
selection; Sun, Moon and Star remain later data-driven evolutions.

## M2 – clean world and world basis

Complete the clean `WorldRoot`, `WorldAddress`, multi-surface model, connectors,
grid, seed, signed large-world chunk boundary, moon/stars state, save boundary
and presentation-only curve shader. Execute the reversible renderer spike with
the mandatory bridge/height/light slice before accepting the mandatory 2D pixel-art environment
path. No pre-placed houses, signs,
farm plots, NPCs, animals or mobs are accepted in this milestone. Settlement
templates are later content on top of the accepted world substrate.

The world-asset programme is tracked separately so it cannot conceal or block
world engineering: Asset W0 freezes the production pixel/projection/renderer
contract after accepted R3; after item 18 migrates the inherited provider
workflow, W1 creates and accepts the first 100 Sprite-Fusion-produced semantic
object IDs in batches of at most 25; W2 creates and verifies the project-local
`duskroot-world-assets` skill from those accepted references; W3 reaches at
least 500 accepted unique IDs. Runtime activation remains owned by the
consuming product milestone rather than by the asset count.

### Post-R4/M2 application-shell follow-up

Status: `Planned`. Accepted R4 is required for every runtime slice, including
Settings core; no early entry without a future explicit user decision.
Ordered work: Settings core/persistence -> real input/display/audio adapters ->
existing-menu Settings UI -> bootstrap/application state -> local catalogue ->
bounded world-load/readiness. Use the
[canonical slice table and DoD](../domains/ui-and-input/decisions.md#ordered-implementation-slices).
No menu redesign, new root/global manager, fake settings/progress or save migration.
This follow-up neither delays nor replaces R4 acceptance.

## M3 – farming and world building

Redesign farming and resource ownership on stable addressed surfaces, with
validated mutations, height-aware picking, semantic placement and persistence.
Do not restore the removed
`inventory_system.gd` or its bag/slot/shared-chest contract.

## M4 – procedural outer world

Implement deterministic hierarchical seed/chunk generation, independent random
domains, macro regions, routes, organic contours, surfaces/connectors, semantic
tile resolution, bounded streaming, origin rebasing and exploration state.
Prove shared borders, negative coordinates, load-order/revisit/save stability,
stale-job cancellation, hysteresis and performance budgets before adding
resources, landmarks or settlements. Generated art may be produced in parallel
after Asset W0, but only approved registry IDs may enter runtime and their
presence must not weaken determinism, streaming, save or performance gates.

Implement the scalable local Entity/Mob foundation inside visible M4 slices:
registry, archetypes, element/faction matrices, ecological spawn profiles,
hierarchical FSM, Surface-Graph navigation, local steering, sleeping,
reconstruction and persistent deltas. Then integrate Moosling as the friendly,
tameable Nature (rare Moon/Star) reference Entity. Its accepted v3 Idle/Walk
package is exempt from the 0/500 world-art count and from renewed general art
review, but not from hash/import/backup/runtime checks. K.O. remains blocked
only by `ANIM-MOOS-001`.

## M5 – rift dungeons and story

Implement persistent rift portals, atomic run reservation, deterministic
per-visit generation, exact active-run resume, immutable closed-run history,
claim protection, lore and durable visit sequencing. Portals, dungeon props,
magic and effects use the same sprite-/tile-/decal-/mask-based visible default;
that presentation does not replace portal identity or run persistence.

## M6 – real-time RPG and magic

Implement sprite-/sheet-/decal-/mask-based action tools, magic and elemental
manifestations with independent spatial interaction, combat, protection,
cooldowns and the personal energy tree. Integrate Slime as the
first hostile Entity using the accepted v2 presentation: nine elemental
subtypes, three authored sizes, deterministic 27-variant selection, perception,
leash, telegraphed jump, authoritative hit window, death and spawn cooldown.
No initial loot and no legacy inventory dependency.

## M7 – co-op

Implement authority, shared/private state, replicated grid/dungeons, reconnect,
host exit and adversarial validation for 2–4 players.

## M8 – release QA

Profile target hardware, validate migration and export, review accessibility,
assets, licensing, crash/error handling and release blockers. Audit the accepted
500-object registry count, provider-reported Sprite Fusion provenance after
item 18, first-100 skill baseline, near-duplicate exclusions, pixel-perfect
evidence and shader-animation cost. Historical GPT Image 2.0 records remain
migration evidence, not target-provider acceptance.

Application-shell acceptance is staged: M2 runs each local behavior/device gate;
M7 adds real authority/reconnect; M8 completes macOS/Retina and other target-device,
performance/accessibility/crash/export qualification. See the
[test matrix](../../Tests/README.md#application-shell-acceptance).
