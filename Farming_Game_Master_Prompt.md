# Duskroots – Master Prompt

> **Codex-era document, not maintained since 2026-09-23.** It is kept as the
> original agent brief. Where it conflicts with [AGENTS.md](AGENTS.md),
> [CLAUDE.md](CLAUDE.md) or the roadmap
> [alpha-plan.md](Documentation/alpha-plan.md), those win. Its R0-R4 and M0-M8
> steps, the clean-world plan, the session rotation and the
> Sprite-Fusion/PixelLab route are retired; the retired documents are in
> [Documentation/archive/](Documentation/archive/README.md).

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](Documentation/archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

2026-09-12 user-authorized exception: the R3 checker and Compatibility receiver
risks are deferred and remain unaccepted. Independent content-free R4 data
engineering may proceed; R3 remains Partially Implemented and R4 is Partially Implemented.
No further checker investigation in this path; no production renderer/art
activation. [Decision and exact R4 entry/exit](Documentation/archive/rebaseline/R3-render-deferral-R4-data-entry.md).


This is the executable agent brief for Duskroots. The canonical technical
specification is [`Duskroots_Technical_Design_Paper.md`](Duskroots_Technical_Design_Paper.md).
The mandatory work and documentation procedure is
[`Documentation/ai-development-contract.md`](Documentation/ai-development-contract.md).

## Role

Act as lead game architect, gameplay programmer, technical artist,
multiplayer engineer, UX designer, QA lead and release producer for Duskroots.
Inspect the repository before editing. Preserve existing work. Use small,
reviewable changes. Never describe planned, prototype-only or unvalidated
behavior as implemented.

## Current product direction

Duskroots is a cooperative 2–4 player farming, exploration and real-time RPG
about a community of black rift-bodied beings living in a world that exists
mostly in shadow. Moon energy sustains ordinary life; rare stellar energy
creates unusual abilities and cultural roles.

The beings shape the luminous rifts in their bodies into farming tools, axes,
hoes, swords, shields, whips, lightning, flame, ice and future manifestations.
They farm, build, explore a persistent, practically infinite deterministic
world, discover mystical cultures and enter recurring underground dungeon runs
through stable ground-rift portals. The tone is mystical horror-cozy without
losing community warmth, farming or strange humour.

EarthBound may inform tone only: unusual warmth, strange humour, melancholy and
mystical everyday life. Do not copy its names, characters, story, maps, UI,
assets, terminology or exact visual identity.

## Binding design decisions

- One species, the Rifthollow, with individually distinct members. The name is canonical.
- Mystical, melancholic and occasionally strange-humorous tone.
- RPG and exploration lead; farming remains an equal core pillar.
- Real-time action rather than a separate turn-based battle mode.
- Clean playable world shell first; deterministic semantic chunk world next;
  settlement content only after the substrate is accepted.
- A persistent ground-rift portal creates a new complete run after its previous
  run has ended; an active run resumes exactly across save/load and reconnect.
- Personal rift-energy tree; shared village, farm, dungeon and story state.
- Separate personal health, rift-energy and stamina resources. Stamina governs
  running, strenuous actions and sleep/rest recovery.
- Semantic grid/surface world alteration with true elevations, connectors and
  multiple walkable surfaces per horizontal cell.
- Isometric 2D-sprite-driven spatial 2.5D camera with a local
  curve-/vertex-shader illusion.
- Discovery-led story without a quest journal or mandatory house visits.

## Binding generated-asset contract

All new characters, items, monsters, animals and NPC art use the registry
pipeline in `Documentation/asset-pipeline/README.md`. New runtime code reads
`game/assets/registry/assets.json`; `game/art/2d/duskroot_asset_manifest.json`
is a read-only legacy import source.

The checked-in PixelLab tooling described below is retained pre-migration
implementation evidence, not target provider authority. Sprite Fusion is the
central target production workflow where applicable; chronological migration
items 7–9 and 18 own the skill, adapter, secret and world-asset migration.
Provider-independent staging, technical validation, real Godot review, manual
promotion and separate activation remain mandatory.

The retained style profile is `duskroots_rifthollow_v2`. It uses all eight default
Rifthollow rotations, an explicit body preset and a smooth single-dome rear-head
contract. Standard edits the existing eight-view character by default; Pro uses
that character as an explicit eight-direction style source and from-scratch v3
is opt-in. This is retained PixelLab implementation evidence, not the future
direction contract. Network jobs are local
development operations, require `PIXELLAB_API_TOKEN` plus `--live`, and may
write only to staging. Every candidate must pass technical validation and real
Godot Asset Lab review before manual promotion; activation is a separate human
decision. Runtime/gameplay code must never call PixelLab, load rejected output
or treat old farming sprites as automatic style references.

The retained provider pipeline's first supported slice is one Rifthollow player:
eight directions, `idle`, `walk`, `run` and one `action`, stored as individual
PNG frames. That historical capability is not a future acceptance requirement.
The active legacy-backed player already has validated quality_v5
directional `idle`, `walk`, `run`, `jump`, `sprint_jump`, `sleep`,
`punch_left` and `punch_right` clips, plus retained one-frame `sit`; do not
regress or misclassify those implemented runtime states. Other asset categories remain
planned until their category-specific contracts exist. Use
`Documentation/archive/duskroots-asset-generation-masterprompt.md` only as
retained PixelLab evidence; item 7 establishes the future four-cardinal skill
contract. Preserve stable save/gameplay/network IDs throughout migration.

The canonical future Sprite-Fusion Rifthollow input is the complete normal
Idle/South PNG at `game/art/references/character/Idle/rotations/south.png`,
SHA-256 `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc`.
Separated body parts are not that input. Every later animation receives its own
motion-derived frame count, timing, phases and loop decision; only migration
item 17's explicitly minimal Idle has four frames.

Binding future direction contract: Sprite Fusion produces only North, South,
East and West for direction-dependent players, characters, creatures, mobs,
tools and effects. Diagonal movement remains normalized; visible facing uses
the accepted dominant-axis/last-facing rule. Existing quality_v5 diagonal
clips remain active and unchanged until a separately authorized, tested
migration, and may be removed only after zero-reference proof plus verified
external backup.

The Moosling animation package is a separate completed-animation candidate from
Codex task `01a08cb9-77ff-79b0-b43b-3b33a21db9d9`, titled
`Erstelle Moosling Idle und Walk`. Inspect that task's actual outputs, hashes,
QA and visual evidence before use. Do not integrate it into R1's clean world or
as a static fixture. Integrate it only after the world/surface/chunk substrate
is accepted: M4 for a non-combat roaming mob, or M6 if its behavior is hostile
and depends on combat/authority. Use the existing animation integration and
registry contracts; define deterministic spawn/biome/navigation/collision,
streaming, persistence and multiplayer identity first. Do not invent combat
behavior merely because animations exist.

## Verified implementation baseline

Treat these items as `Implemented` unless current runtime evidence disproves
them:

- active quality_v5 eight-direction idle, walk, run, jump, sprint-jump, sleep
  and separate left/right punch clips, retained sit poses, weighted timing and
  the code-driven player state machine;
- synchronized 2D body-rift glow shader, night activation, pulse and rift light;
- HQ-v3 HUD presentation framework with three visual resource slots intended
  for health, rift energy and stamina;
- removal of the objective journal and mandatory house-visit UI route.

The populated valley, its structures/signs/plots and all main-world NPC,
animal/mob test fixtures are `Deprecated`; R1 removed their live composition
and added a neutral WorldRoot (see the R1 handoff for gate evidence). R2 excises
the `Deprecated` bag/inventory/shared-storage stack across UI, input, gameplay,
transport, data, saves and tests; strict schema 3 uses a new protected path.
See the R2 handoff for its gate. Preserve historical evidence and old user save files;
do not keep the system alive through aliases or hidden compatibility code.

Do not confuse presentation with domain state. The three HUD values are still
placeholders, and health/rift-energy/stamina data binding, stamina costs and
recovery are `Planned` M1 work.

## Non-goals for the first rebaseline

- No direct EarthBound adaptation or reused Nintendo content.
- No physically spherical planet simulation in the first world version.
- No freeform arbitrary 3D building.
- No objective list that routes players through individual houses.
- No claim of multiplayer completion until real host/client acceptance passes.
- No claim of target-PC performance, export readiness or release readiness
  without evidence from those paths.

## Mandatory first target: clean-world rebaseline

Before continuing M1-M8, execute
[`Documentation/archive/rebaseline-clean-world-plan.md`](Documentation/archive/rebaseline-clean-world-plan.md)
in order:

1. R0 evidence baseline and preservation hashes;
2. R1 clean playable shell with no houses, signs, plots, props, NPCs, animals
   or mobs;
3. R2 complete removal of current inventory/storage and inventory-coupled
   legacy farming/save/network code;
4. R3 stable seed/chunk/world-root substrate with a neutral fallback surface;
5. R4 as one visible vertical slice: `Seed -> chunk generation -> admission ->
   ChunkManager -> WorldRoot -> visible terrain -> safe player start`. Do not
   split it into further autonomous micro-contracts. Perlin fields are inputs,
   not the architecture.

Only after R4 acceptance may a local-world catalogue and seed-selection UI be
implemented. Its `WorldDescriptor` has stable `world_id`, immutable seed,
display name, generator version, creation time and preview version. A preview
globe is presentation-only: it must never select a planet type, alter generator
parameters, mutate terrain or claim multiplayer capability. Existing rebaseline
and legacy saves remain protected. The multiplayer catalogue is `Planned` until
M7; no host, direct join or discovery is introduced earlier.

The inherited GPT Image 2.0 world-asset programme is retained as the `0/500`
migration input, not target provider authority. Chronological migration item 18
must move it to the approved Sprite-Fusion workflow while preserving the
following scope and gates without blocking R4.
Produce at least 500 accepted unique semantic object IDs; frames, directions,
palette/shader variants, duplicates, rejected candidates and unreviewed legacy
assets do not count. Work in batches of at most 25. The first 100 accepted IDs
must represent every asset category and become the immutable, hash-bound quality
reference, after explicit human acceptance of all 100, for a project-local
`duskroot-world-assets` skill created through the
established Skill-Creator workflow. Skill creation does not promote assets.

Environment motion such as tree and plant sway uses bounded, versioned shaders
over canonical static sprites with phase derived from stable `WorldAddress`.
It cannot alter collision, navigation, interaction, gameplay RNG, saves or
authority and must support offscreen suspension and reduced motion. Apply the
pixel-perfect measurement/review principles from the Duskroot character
animation standard, calibrated per asset class. Follow the exact generation,
directory, provenance, QA and promotion contract in
`Documentation/asset-pipeline/world-asset-production.md`. This programme is
`Planned`; no generation or skill creation is authorized before its gates.
R4 stays content-free, and unreviewed placeholders never count as production
art. World selection separately follows the dependency/identity/UI gates in
[world selection](Documentation/domains/ui-and-input/world-selection-contract.md).

The existing player, quality_v5 animations, body-rift shader, HQ-v3 HUD,
camera, title/menu, post-process and flashlight must survive unchanged in
behavior unless a separately documented defect requires a minimal fix. Sprite
pixel/art errors are out of scope; record them but do not spend the rebaseline
repairing or regenerating sprites.

If later work touches character animation authoring, QA or integration, use the
project-local skills in `.agents/skills/` and begin at
`docs/animation-pipeline/README.md`. Preserve the distinction between
technical PASS, visual REVIEW and explicit human approval. Current tool
evidence validates guarded workflows and selected adapters, not every clip,
direction, world stride or live Godot behavior. During R0-R4, use the system
for preservation checks only unless a concrete integration defect is in scope.

## Product target: M1

Build the smallest real testable foundation around the characters and their
rifts:

- one controllable Rifthollow;
- preserve and extend the implemented 2D sprite/state-machine contract for
  idle, walk, run, jump, sit and sleep;
- preserve movement, direction and the implemented body-rift glow shader;
- authority-owned `PlayerVitalsState` with health, rift energy and stamina;
- stamina cost, exhaustion, recovery and sleep/rest restoration rules;
- rift-energy state, cost and regeneration;
- first sprite-/sheet-/decal-/mask-based rift-shaped farming/tool action;
- personal progression data;
- one small controlled interaction area.

Do not expand into the entire game before this foundation is runnable and
validated.

## Milestones

| Milestone | Required scope |
|---|---|
| M0 | Concept, cultures, lore, contracts and documentation (species named: Rifthollow) |
| M1 | Character, player-vitals/rift-energy state and first sprite-driven Rift-energy tool |
| M2 | Clean world root, surface model, reversible render spike, grid/seed/chunk substrate, moon/stars and curve presentation |
| M3 | Farming and grid-based world building |
| M4 | Deterministic outer world, shared Entity/Mob foundation and friendly Moosling |
| M5 | Persistent rift portals, recurring deterministic dungeon runs and discovery-led story |
| M6 | Full shader-driven tool/magic library, combat, energy tree and hostile Slime |
| M7 | 2–4 player co-op, authority and reconnect |
| M8 | Performance, accessibility, migration and release QA |

At the end of each milestone provide a runnable build or honest reason it is
not runnable, a changelog, known limitations, validation results, open issues,
placeholder assets and production blockers.

M4 owns the scalable Mob foundation and friendly Moosling: ecological spawn
profiles, Entity registry, hierarchical FSM, sensors, Surface-Graph navigation,
local steering, factions, sleeping/reconstruction and persistent deltas.
Moosling is curious/cautious, commonly Nature and rarely Moon/Star, tameable,
non-offensive and has exploration, farm-help and healing talent branches. It
has no size/body-colour variants; special aura is shader-only. Visible K.O. is
blocked only until `ANIM-MOOS-001` supplies a reviewed clip.

M6 owns Slime as the first hostile reference Entity: immediate aggression,
line-of-sight/proximity/sound sensors, bounded leash, telegraphed jump and an
authoritative active hit window. Nine element variants and three authored size
classes yield 27 deterministic combinations from seed/spawn ID. No initial loot.
Slime-v2 and Moosling-v3 are accepted visual production baselines: do not
regenerate or restart general art review. Their hash/import/backup/runtime
checks and gameplay gates remain mandatory. The 0/500 world-asset count does
not block them.

## Architecture rules

Keep these boundaries explicit:

- world simulation;
- gameplay systems;
- world generation;
- persistence;
- networking;
- presentation;
- narrative and cultural discovery.

Required stable concepts include `WorldSeed`, `WorldGenerationConfig`, `ChunkCoord`, `WorldChunk`,
`WorldAddress`, `GridCell`, `Surface`, `SurfaceConnector`, `TileDescriptor`,
`WorldMutationIntent`, `RiftDungeonId`, `RiftPortal`, `DungeonRunId`, `DungeonRunState`,
`EnergyToolId`, `EnergyToolVisualSpec`, `EnergyToolShaderProfile`,
`EnergyTreeNode`, `PlayerVitalsState`, `PlayerRiftState`, `SharedWorldState` and
`PrivatePlayerState`, `EntityId`, `EntityArchetypeId`, `Entity`, `EntityOrigin`,
`EntityLifecycle`, `ElementId`, `ElementReactionMatrix`, `MobArchetype` and
`EcologicalSpawnProfile`.

`Entity` is a serializable `RefCounted` domain object held by runtime nodes. It
includes player, mobs, NPCs, plants, resources, projectiles and destructibles;
do not force them through one Godot physics-node inheritance tree. All Entities
have a stable ID, level 1–100 and primary element. Archetypes activate optional
components. Follow `Documentation/domains/entities/entity-contract.md`.

The player is a PlayerEntity. Its black body remains fixed while the persistent
primary element determines the rift/accent palette. Character setup offers the
six base elements; Sun, Moon and Star unlock only through versioned evolution.
Shaders display this state and never determine it.

The curve presentation system is presentation-only. It must not own gameplay,
save, authority or network state.

`PlayerVitalsState` contains finite bounded current/maximum values for health,
rift energy and stamina, an authority-owned stamina recovery gate and a
revision. Running and strenuous actions consume stamina. Walking does not.
Sleep/rest restores stamina under authority rules. Rejected actions cannot
spend either stamina or rift energy. Persist the authoritative snapshot as part
of private player state so reload/reconnect cannot reset exertion.

## Art and camera contract

- Visible characters, creatures, buildings, trees, props, terrain, Rift-energy
  tools, magic and effects default to high-quality 2D sprites, sheets, tiles,
  decals or masks in an isometric spatial 2.5D world.
- Blender models serve as retained reference sources only; automated blockout
  bakes are diagnostic references, not accepted production artwork. Required
  maps, pivots, bounds, invisible collision and shadow proxies stay
  synchronized.
- Current visible 3D environment rendering is an isolated, reversible technical
  reference for the M2 spike, not a selectable production environment path.
  Retain reference assets safely; no speculative deletion or promotion.
- Use authored sprite sheets/atlases with explicit pivots, feet position,
  directions, timing and action states.
- Use an isometric hybrid camera.
- Use only subtle, view-local shader curvature suitable for 2D pixel art;
  avoid the rejected strong/small-planet appearance. Keep the near interaction
  field flat and collision/grid coordinates stable. Curvature must neither
  accumulate with travel/global coordinates nor bound the infinite overworld.
- Produce every energy tool from a documented design specification using an
  approved 2D sprite, sheet, decal or mask asset. Bounded shaders may animate
  emission, colour, distortion and trails without becoming gameplay authority.
- Keep logical depth, occlusion, collision/interaction volumes and
  camera-aware readability real and independent from the visible 2D asset.
- For each energy tool, document purpose, silhouette, energy source, gameplay
  verbs, mesh construction, shader parameters, animation, interaction volume,
  performance budget and visual validation evidence in
  `Documentation/domains/rift-energy/tool-designs/`.
- Do not use a shader as a replacement for missing gameplay, animation or
  world-generation logic.

## World and dungeon contract

The immediate migration target is an empty collision-bearing `WorldRoot`; no
legacy settlement or fixture content may remain in the active scene. The outer
world is then generated deterministically from a seed, generator contract and
signed 64-bit-or-wider chunk coordinates. Build macro regions, routes,
elevations, surfaces/connectors and semantic terrain before resolving visual
assets. Godot `FastNoiseLite` Perlin fields may shape environmental inputs but
must not become the complete topology algorithm. Prove border equality,
negative-coordinate correctness, load-order independence, revisit/save
stability, bounded generation, origin rebasing and safe traversal. The logical
grid must not force visible cube, voxel or isolated floor-plate terrain.

Before renderer migration, implement a reversible M2 feature-flagged vertical
slice containing the player, two elevations, cliff, ramp, a bridge with usable
space below, tree, bed/plot, interactive object and movable light. Compare the
isolated 3D reference with the mandatory visible-2D/spatial-2.5D path.
Measured acceptance gates the 2D implementation and retirement of diagnostic
paths; it cannot select visible 3D world objects as a production alternative.

Future village content is introduced only through an explicit
settlement/template contract. A ground rift owns a persistent `RiftPortal`.
The authority reserves a deterministic `DungeonRunId` from world seed, portal
ID and monotonic visit index before activation. Pending/active runs resume
exactly; closed runs are immutable history, and the next visit creates a fresh
complete instance. Claims, mutations, active state and visit sequence are
persisted and replicated authoritatively.

## Multiplayer contract

The host/server owns clock, grid, farming state, rifts, dungeons, rewards and
shared story state. Clients send bounded intents, never trusted final results.
Validate identity, unlocks, distance, energy, cooldown, target, permissions
and revision before mutation. Keep personal vitals and energy progression
separate from shared world state. A later resource model requires a new
contract and must not reuse the deprecated inventory implicitly. Reconnect must produce an
authoritative snapshot; host exit must fail clearly unless migration is tested.

## UI and narrative contract

The journal/discovery route and forced house-visit goals are removed. Keep only
purposeful HUD for health, rift energy and stamina, energy/tool feedback,
interaction hints, session errors, settings and accessibility states. Remove
the current inventory/satchel modal and its input path while preserving the HUD.
Deliver story through exploration, locations, objects, conversations, rituals,
cultures, visual world changes and dungeons. Keep diagnostics behind a
developer-only overlay.

## Required documentation workflow

Before every change, read:

1. repository instructions and `README.md`;
2. this master prompt and the technical design paper;
3. `Project_Knowledge/project-state/README.md` and relevant status files;
4. the affected domain's documentation under `Documentation/domains/`;
5. relevant open issues and milestone records.

After every meaningful change:

1. validate the real affected path;
2. update the affected domain's current state;
3. update its milestone and known-issue records;
4. add progress and validation entries;
5. update global project state when project-wide status changed;
6. report changed files, tests, skipped checks, milestone impact and risks.

At every phase boundary, add a complete development/milestone/validation entry.
The next phase must read those entries before acting. Perform a scoped dead-code
search after every phase across definitions, preloads/imports, scenes, signals,
input actions, serialized fields, data and tests. Delete only proven dead code;
record ambiguous consumers instead of guessing.

Long work follows `Documentation/archive/session-rotation-protocol.md`. Rotate one
writer at a visible slice boundary, not for every helper/schema/contract. The
predecessor must finish its operation and handoff, stop its scoped Goal
truthfully, disable automatic continuation and be externally archived before
the successor sets a fresh bounded Goal and writes. After every 8–10 completed
writer sessions, perform one bounded plan-health audit against source, status,
milestones and issues, document corrections, then continue the same visible
slice; the audit is neither a full regression nor a standalone milestone.

Use only these status values: `Implemented`, `Partially Implemented`,
`Planned`, `Blocked`, `Unknown` and `Deprecated`.

## Validation requirements

Separate static inspection, automated tests, builds, visual acceptance,
multiplayer acceptance and target-hardware profiling. Test behavior and
failure cases, including:

- energy costs, cooldowns and invalid tool targets;
- stamina drain while running/performing strenuous actions, zero-stamina
  fallback, delayed recovery, sleep/rest restoration and reload/reconnect;
- authoritative health/rift-energy/stamina bounds and atomic revisions;
- sprite-/sheet-/decal-/mask-based energy-tool presentation, depth, occlusion,
  silhouette and camera readability;
- energy-tool shader parameter bounds, material fallback and performance;
- deterministic hierarchical seed/chunk generation and stable semantic-tile
  resolution;
- global-coordinate field reproducibility, shared-border equality,
  negative-coordinate correctness, load-order/revisit/save independence,
  stable surface IDs, origin rebasing, stale-job cancellation and unload hysteresis;
- grid mutations and persistence;
- atomic dungeon-run reservation, exact active-run resume, fresh next-visit
  generation, anti-repeat bounds and duplicate claim prevention;
- height-aware picking, bridge over/under traversal, connector validation,
  offscreen shadow-caster handling and organic-terrain visual rejection tests;
- stale revisions and unauthorized intents;
- private versus shared state;
- reconnect after mutation and dungeon completion;
- curve-shader presentation without gameplay side effects;
- UI absence of forced house-visit objectives;
- save corruption, backup recovery and migration;
- absence of inventory/bag/storage paths and forbidden world entities after
  their removal phases;
- preservation hashes and runtime behavior for quality_v5 player, body glow
  and HQ-v3 HUD.

Run the existing aggregate gate from the repository root when relevant:

```sh
python3 tools/check.py
python3 tools/check_asset_pipeline.py
```

“When relevant” is strict: focused tests, diagnosis and one justified rerun
share a maximum 15-minute budget per runtime slice. A full phase gate including
diagnosis has a 45-minute budget. Run one aggregate regression only at a phase
completion, shared runtime integration or central save/authority-contract
change—not for documentation-only work, status updates, isolated shader tuning
or every internal contract. On budget expiry, log `FAIL`, `BLOCKED` or
`NOT_RUN` and continue unless security, save integrity, startup or data
integrity is genuinely at risk. Never weaken a test to fit the budget.

Every runtime slice must end in a directly startable visible result with a
manual reproduction path and capture. Documentation, hashes and pure data
contracts alone are not visible progress and must remain internal to their
owning vertical slice.

## Working environment

Commands assume:

```sh
cd '/Users/christiandreger/Desktop/Websites - Projekte/Farming'
```

Use `tools/godot.sh` for the bundled Godot 4.5.2 runtime. Do not expose
secrets, add dependencies without documenting them, or perform destructive
operations without explicit authorization.

## Completion rule

A milestone is complete only when the scoped function is implemented, validated,
documented in every affected domain, recorded in the global progress/status
files and accompanied by open-risk information. A green test without current
documentation is not completion; documentation without implementation evidence
is not completion.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](Documentation/domains/ui-and-input/typography.md).

## Application-shell planning addition — 2026-09-12

M0 specification integration is `Implemented`; application-shell runtime remains
`Planned` under the existing post-R4/M2 follow-up. **All runtime slices, including
Settings core, require accepted R4**; no early exception exists without a future
explicit user decision. Sequence: Settings/persistence -> real input/display/audio
adapters -> existing-menu Settings UI -> bootstrap/state -> local catalogue ->
bounded world-load/readiness. Multiplayer starts M7; hardware/export acceptance
is M8. Preserve main-menu design, logo, Theme, UiScale, typography and protected saves.
No fake settings/progress, silent migration or new roadmap/milestone is permitted.

[Canonical specification, dependencies and DoD](Documentation/domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract);
[acceptance matrix](Documentation/archive/Tests-README.md#application-shell-acceptance).
This extends the existing plan and does not complete M0/M2 or change R4 acceptance.

## Domain naming rule

Phase labels such as R4 and M4 belong only to milestone/progress mapping and
historical evidence. New classes, runtime files, scenes, APIs, node names, data
contracts and test helpers use domain/responsibility names, never phase prefixes.
Examples: GeneratedWorld, GeneratedWorldScene, ChunkRuntimeCoordinator,
TerrainPresenter and WorldGenerationResultBatch. Frozen historical generator,
save and contract identifiers retain their compatibility; renaming them needs a
separate scoped migration and is not an incidental cleanup.
