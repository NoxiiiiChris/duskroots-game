# Duskroots – Technical Design Paper

> **Codex-era document, not maintained since 2026-09-23.** It is kept for its
> product vision. Where it conflicts with [AGENTS.md](AGENTS.md),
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


Status: `Partially Implemented` concept and runtime rebaseline, 2026-09-11

This document is the canonical technical design for the new Duskroots direction.
It describes the intended game and its contracts; it does not claim that the
new RPG, magic, procedural-world or dungeon systems are implemented. The
existing local farming foundation remains documented in
`Project_Knowledge/project-state/00-current-state.md`.

The binding 2026-09-20 presentation decision supersedes older target wording
inside this document: Duskroots is a 2D-sprite-driven spatial 2.5D game.
Visible characters, creatures, buildings, trees, props, terrain, Rift-energy
tools, magic and effects default to sprites, sheets, tiles, decals or masks.
Node3D/world coordinates, logical height/depth, semantic terrain, collision,
navigation, lighting, cameras and invisible proxies remain valid technical
infrastructure. Retained meshes and bakes are diagnostic/reference evidence,
not production alternatives. Sprite Fusion is the central target production
workflow where applicable; provider migration remains planned in the ordered
[migration sequence](Documentation/archive/rebaseline-clean-world-plan.md).

The binding 2026-09-21 direction decision limits every future directional
visual contract to North, South, East and West. Movement remains fully diagonal
and normalized; presentation resolves via the documented dominant-axis/last-
facing rule. Existing quality_v5 eight-direction assets remain preserved
current-runtime evidence until a separately authorized, tested migration.

### Verified implementation baseline

The following foundations are already `Implemented` on the active runtime path:

- the canonical species name **Rifthollow** and identifier `rifthollow`;
- the approved local quality_v5 player revision: eight-direction eight-frame
  idle, walk, run, jump, sprint-jump, sleep and left/right punch clips, retained
  one-frame sit poses, weighted timing and the code-driven state machine;
- the 2D character body-rift glow shader, synchronized glow overlay, night
  gating, pulse and local rift light;
- the HQ-v3 in-game HUD framework with visual slots for health, rift energy and
  stamina, plus live time, position and facing;
- removal of the former objective journal and mandatory house-visit route from
  the playable UI path.

The HUD stat values are still presentation placeholders. `PlayerVitalsState`,
stamina consumption/recovery, health rules and rift-energy gameplay are
`Planned`; their visual slots are not evidence that those domain systems exist.

R1 replaces the `Deprecated` populated valley, pre-placed structures and sprite
fixtures with a neutral collision-bearing WorldRoot. R2 removes the `Deprecated`
inventory/shared-storage/farming implementation and introduces strict minimal
schema 3 at a new save path, protecting all legacy saves. Source, runtime and
graphical evidence are tracked in `Documentation/archive/rebaseline/R1-clean-shell.md`
and `Documentation/archive/rebaseline/R2-no-inventory.md`; the full migration remains
`Partially Implemented`, not completion of architecture-v2 or M2.

## 1. Product identity

Duskroots is a cooperative 2–4 player farming, exploration and real-time RPG
about a community of black rift-bodied beings living in a world that exists
mostly in shadow. Their life energy comes from the moon; rare individuals can
draw on stellar energy. Their body rifts shape energy into tools, weapons,
shields and magic.

The player restores and expands a small starting village, farms, builds,
travels through a persistent, practically infinite seed-generated world,
discovers mystical cultures and enters recurring underground dungeon runs
through stable rifts in the ground. The tone is mystical horror-cozy: warmth,
community and farming exist beside darkness, melancholy and uncanny discovery.

EarthBound is a tonal reference only: strange warmth, unusual characters,
humour beside melancholy and mystical everyday life. Duskroots must not copy
EarthBound names, characters, story, maps, UI, terminology, assets or exact
visual signatures.

## 2. Binding design decisions

| Area | Decision |
|---|---|
| Player beings | The Rifthollow: one species with individually distinct characters |
| Tone | Mystical, melancholic and occasionally strange-humorous |
| Rift meaning | Natural life channels, not inherently a curse |
| Gameplay priority | RPG and exploration lead; farming remains an equal core pillar |
| Combat | Real-time action |
| World | Clean bootstrap world first; deterministic, persistent and practically infinite chunk world next; settlement content only after the substrate is accepted |
| Dungeons | A stable portal creates a fresh deterministic run after the preceding run has ended; an active run resumes exactly |
| Progression | Personal rift-energy tree |
| Co-op | Shared world; private identity, vitals and energy-tree progress; future resource ownership requires a new contract |
| Construction | Semantic grid/surface based; gameplay uses spatial 2.5D data and visible structures/world objects resolve to 2D sprite assets by default |
| Camera | Isometric 2D-sprite-driven spatial 2.5D presentation with a local curvature illusion |
| Narrative | Discovery-led, without a quest journal or forced house visits |

## 3. Core player loop

1. Live in and improve the starting village.
2. Farm, gather and build to sustain the community.
3. Shape rift energy into tools, magic and protection.
4. Explore generated regions, cultures, landmarks and resources.
5. Find ground rifts and enter their unique underground spaces.
6. Recover resources, memories and cultural knowledge.
7. Expand the personal energy tree and change the shared world.
8. Return to the village and decide what to investigate next.

The game does not use a mandatory list of houses to visit. Story is delivered
through places, conversations, rituals, objects, visual changes, dungeons and
optional world events. Minimal interaction hints, energy and session state
remain allowed UI; objective-journal and legacy inventory presentation are not
part of the rebaseline runtime.

## 4. World and cosmology

The starting village is a small community of the Rifthollow. The surrounding
world is cold, shadowed and only partially illuminated by moonlight. Moon energy
supports ordinary life. Stellar energy is rare and may create unusual abilities,
cultural roles or story consequences.

The first implementation uses a locally traversable world, not a physically
spherical planet. A Curve-/vertex-shader provides a subtle, view-local recession
of terrain and distant presentation, compatible with high-quality 2D pixel art.
The 2026-09-12 direction rejects a strong, unnatural small-planet appearance.
The near interaction field stays flat; deformation never accumulates with
travel distance or global coordinates and defines no finite overworld radius.
Collision, grid, save and authority logic remain independent of this illusion.

The migration first produces a clean, collision-bearing bootstrap world with no
houses, signs, farms, NPCs, animals, mobs, resources or decorative props. That
surface exists only to preserve and test player, camera, shader and HUD behavior.

The later outer world is persistent and practically infinite. It is generated
from `WorldSeed`, signed 64-bit-or-wider `ChunkCoord` values and a versioned
`WorldGenerationConfig`. Noise, including globally sampled Godot
`FastNoiseLite` Perlin fields, is an environmental input rather than the whole
generator. Macro regions, routes, surfaces, elevations, connectors and semantic
terrain are resolved before presentation assets. Output is deterministic and
independent of chunk load order, revisit and save/load.

Gameplay coordinates use horizontal `X/Y` and vertical `Z`; a documented
adapter maps them to Godot coordinates. A `WorldAddress` combines world ID,
chunk coordinate, local cell and `surface_id`. Multiple walkable surfaces may
occupy the same horizontal cell, enabling bridges, ramps, cliffs and traversal
above or below another surface. Global identity never depends on float32 engine
positions. Engine transforms stay near the active origin and later use origin
rebasing. Negative-coordinate floor division, shared-edge ownership and
bounded-context generation are mandatory deterministic contracts.

Generation, simulation, persistence and presentation remain separate. The
generator emits semantic terrain and surface data; a tile/asset resolver chooses
compatible visual assets. Untouched base terrain is regenerated from seed and
contract version, while mutations, player-created objects and active dungeon
runs are persisted. The future start village is explicit settlement/template
content placed only after the chunk substrate is accepted; it is not a
restoration of the removed prototype valley.

### Seed-based world selection and previews

Status: `Planned`; runtime implementation is gated on accepted R4 deterministic
world persistence and streaming. A `WorldDescriptor` identifies a local world
with a stable `world_id`, immutable `WorldSeed`, display name, generator version,
creation time and preview version. The seed is the sole source of individual
world variation: there are no planet types, hidden generator profiles or user-
exposed generator sliders.

The future local-world catalogue may create a random seed, validate an entered
seed, load a selected descriptor and delete a descriptor only after explicit
confirmation. It must use a new versioned persistence boundary and must never
overwrite, migrate or delete the protected rebaseline or legacy saves.

A shader-rendered globe is a deterministic visual preview derived from the
descriptor. It may derive palette and lighting from the seed, but is not a world
simulation and never affects terrain, gameplay, collision, saves or authority.
The later multiplayer menu may display server-provided preview metadata, but no
host, join, discovery or connection is claimed before M7 co-op acceptance.
The canonical detailed follow-up contract is
[world selection](Documentation/domains/ui-and-input/world-selection-contract.md).

## 5. The Rifthollow

The player species is named **Rifthollow**. Singular *a Rifthollow*, plural *the
Rifthollow*, adjective *Rifthollow*. The name is canonical and must not be
substituted by working titles in code, assets or documentation. The internal
identifier is `rifthollow`; no alternative species identifier is valid in
active specifications.

A Rifthollow is a black, readable silhouette with luminous energy rifts across
its body. The name states what the figure is: hollow and lightless in form, lit
from within through the rifts.

Individual identity is represented through:

- body silhouette and proportions;
- rift pattern, density and colour accents;
- moon/stars affinity;
- clothing and practical equipment;
- personality and cultural background;
- personal energy-tree specialisation.

Living beings, NPCs, animals, crops, pickups and ordinary item icons remain 2D
authored sprite assets. The target environment is an isometric pixel-art
diorama backed by spatial 2.5D world data. The 2026-09-11 user clarification
makes high-quality 2D pixel-art sprites/tiles mandatory for all visible world
objects. Blender models are reference sources only; blockout bakes do not
constitute finished or approved pixel art. Synchronized normal, depth/position,
optional height, emission, invisible collision and shadow-proxy data support
the sprite presentation. The isolated feature-flagged 3D path is a technical
reference for the M2 spike, not a selectable production alternative. Acceptance
must prove the 2D implementation; retained reference sources are not deleted.

Rift-generated energy tools and active manifestations follow the same visible
2D default. Their sprite, sheet, decal or mask presentation may use bounded
shaders and spatial placement, while interaction volumes, logical depth and
authority remain separate technical contracts. A later true-visible-3D use
would require its own concrete documented technical exception; none exists.

For the active legacy-backed player variant, quality_v5 directional idle, walk,
run, jump, sprint-jump, sleep and separate left/right punch clips and their
code-driven state machine are `Implemented`; sit remains one authored frame per
direction. The successful breathing export is integrated as the active idle
loop. The separate south-facing `jump_south` AnimationPlayer clip is a validated
editor/reference rig and is not the gameplay animation source. This validates
the runtime integration contract, not final production artwork or human art
acceptance. Reconstructed fully hidden E/W far limbs, fine stride calibration,
dedicated farming actions, combat hit/damage and target-hardware acceptance
remain open. The character's 2D body-rift glow shader is `Implemented`; it is
separate from the still-`Planned` sprite-driven energy-tool system.

The project-local animation production system under `.agents/skills/`,
`docs/animation-pipeline/` and `tools/animation_pipeline/` is `Implemented`
as a guarded authoring/QA/export toolchain. Four discoverable skills, 139
hash-bound reference entries, fail-closed candidate checks, isolated
backup/restore and a portable synchronized review viewer are validated. This
does not equal blanket art approval: only bounded East-Walk and North-Jump
production adapters were smoke-tested; reconstructed Idle East/South matched
the accepted exports byte-for-byte; diagonal Idle inputs were hash-checked but
not newly rendered; full stride, all-direction Fighting, Godot landing/input
and target-hardware visual acceptance remain outside that tool validation.
Sprite-pixel corrections stay user-managed.

### Moosling roaming-mob integration

The Moosling is the binding friendly reference Entity for M4. It is curious and
cautious, may observe or approach a calm player, keeps distance from hectic
movement and flees after damage. It is never a hostile M6 alternative. Nature
is its common element; rare Moon and Star variants differ only through a subtle
shader aura and taming difficulty. Mooslings have no size or body-colour
variants and no offensive attacks.

Trust grows from time, calm proximity, positive interactions and suitable food.
Multiple tamed Mooslings may persist per player, but only one may be active.
Their combinable talent branches are exploration, farm help and healing.
Initial abilities may use accepted Idle/Walk presentation plus shader/VFX. A
visible K.O. state is `Blocked` by `ANIM-MOOS-001` until a dedicated reviewed
clip exists; that issue does not block the remaining M4 integration.

Moosling-v3 is the user-accepted visual production baseline and must not be
regenerated or subjected to another general art-approval cycle. Activation
still requires candidate-specific hashes, Godot import, external backup and
runtime playback proof. Entity identity, ecological spawn, Surface-Graph
navigation, streaming, persistence and taming follow the canonical
[Entity contract](Documentation/domains/entities/entity-contract.md).

### Slime hostile-mob integration

The Slime is the first hostile reference Entity in M6, after the shared M4 mob
foundation and combat/vitals authority exist. It is immediately aggressive,
detects the player through line of sight, proximity and sound, observes bounded
pursuit and leash distances, and uses a telegraphed jump attack. Damage is
authorized only during its explicit active hit window. It initially drops no
loot and must not revive the removed inventory model.

Nine elemental subtypes (Shadow, Light, Flame, Frost, Storm, Nature and rare
Sun, Moon, Star) combine with the three authored size classes small, normal and
large. These 27 combinations are selected deterministically from world seed and
spawn ID. Element affects shader palette, resistances, attack effect and bounded
behaviour; size affects authored collider, reach and stat curves. A defeated
instance stays removed, while its spawn point may create a new ID after cooldown.

Slime-v2 animation is the user-accepted visual production baseline and is not
regenerated. `SlimeMotion` remains a presentation/motion adapter; it must not
own AI, damage or authoritative Entity state. Hash, import, external backup and
main-world playback checks remain required before activation.

## 6. Rift energy and tools

Rifts are the main interface between character identity and gameplay. Energy
can form farming tools, axes, hoes, swords, shields, whips, lightning, flame,
ice and other later-defined manifestations. Each energy tool must be designed
and produced from a documented semantic and visual specification through the
approved sprite workflow.

### Energy-tool rendering contract

An energy tool is a visible 2D sprite, sheet, decal or mask asset placed in the
spatial 2.5D scene. Bounded shaders may animate emission, cutouts, bands,
gradients, distortion and trails. The desired result needs a readable
silhouette, crisp masked edges, authored colour bands, emissive rift channels,
restrained outlines, correct occlusion and camera readability. Logical depth,
collision and interaction volumes remain spatial technical infrastructure and
must not be inferred from pixels or used to make presentation authoritative.

For every tool, the agent must create a design record containing its purpose,
shape language, source energy, gameplay verbs, sprite/variant construction, shader
parameters, animation states, collision/interaction volume, performance
budget, accessibility/readability notes and validation captures.

The canonical record location is
`Documentation/domains/rift-energy/tool-designs/`. The record, generated
runtime visual and behavior tests must remain consistent.

The first implementation must build a reusable `EnergyToolVisualSystem` (or
equivalent) that takes stable tool data and selects/animates the approved 2D
visual.
Tool gameplay remains separate from presentation. A placeholder mesh is valid
only during early engineering; M1/M6 acceptance requires the shader-driven 3D
visual path to be live.

All manifestations use a common authority-facing action contract:

```text
use_rift_action(actor_id, action_id, target_id_or_cell, client_revision)
```

The authority validates actor identity, unlocked node, energy cost, cooldown,
range, target type, world revision and action-specific permissions. Invalid
actions fail without spending energy or mutating the world.

The personal rift-energy tree covers tools, combat/magic, protection, farming,
movement, exploration and world alteration. It is not shared progression in
co-op.

Stamina is a separate personal resource. Running and explicitly strenuous
actions consume stamina; ordinary walking does not. Stamina recovers after a
configured recovery delay while no consuming action is active, and sleep/rest
restores it according to authority-owned rules. Zero stamina must prevent a new
stamina-consuming action or reduce it to a documented non-consuming fallback;
it must never produce a negative value. Rift energy must not be used as a
substitute for stamina.

## 7. Farming and world building

Farming remains a complete target system, not a decorative side activity. It
includes soil preparation, planting, watering, growth, harvesting, resource
ownership and use of the resulting resources in settlement development and
energy progression. R2 removed the legacy local farming implementation coupled
to the deprecated inventory and populated valley. M3 must rebuild the domain
on the stable grid and define a new
resource contract instead of reviving `inventory_system.gd`.

World alteration uses stable semantic cells and surfaces:

- each cell has a stable coordinate and revision;
- farming and placement actions target cells, not arbitrary client geometry;
- 2D crops, actors and item representations occupy or reference a stable
  `surface_id` and world address;
- structures, paths, bridges, fences and stations have spatial footprints,
  elevation, clearance, traversal and connector contracts independent of their
  mandatory visible 2D pixel-art presentation;
- every mutation is validated, persisted and replicable.

Freeform 3D building is outside the first implementation scope.

## 8. Rift dungeons

Each ground rift is a persistent `RiftPortal` with a stable `RiftDungeonId`,
world address, archetype and monotonic `next_visit_index`. Entering reserves a
`DungeonRunId` and deterministic run seed before activation. While that run is
`Pending` or `Active`, save/load and reconnect resume the exact layout and state.
Leaving or completing it closes the run. A later visit through the same portal
creates a new complete dungeon instance using the next visit index.

The authority persists portal metadata, active run identity, generation
contract, run status, mutations, claims and visit sequence. Anti-repeat rules
may reduce immediate repetition but never silently reroll an active run. Run
generation must produce a validated gameplay graph with reachable entrance,
exit and required objectives.

Dungeons are used for:

- resources unavailable on the surface;
- cultural and historical discoveries;
- energy-tree unlocks;
- story progression through places and objects;
- controlled real-time danger and environmental puzzles.

The system must prevent duplicate entry rewards, duplicate resource claims,
stale revisions and inconsistent reconnect state.

## 9. Runtime architecture and data contracts

The implementation keeps these boundaries separate:

- `world simulation`: time, grid, resources, rifts and shared state;
- `gameplay systems`: farming, energy actions, combat, building and dungeons;
- `world generation`: seed, chunks and deterministic content;
- `persistence`: shared world save and private player save;
- `networking`: sender identity, authority and replication;
- `presentation`: sprites, sprite-driven energy tools, spatial
  environment renderer, camera, curve shader and UI;
- `narrative`: cultures, discovered knowledge and event state.

`Entity` is the common serializable domain parent for players, mobs, NPCs,
plants, resources, projectiles and destructible objects. It is a lightweight
`RefCounted` record held by runtime nodes, not a requirement that all scene
objects inherit from one physics node. Archetypes activate optional components
for vitals, progression, elements, factions, perception, hierarchical FSM,
Surface-Graph navigation/local steering, combat, interaction, spawning,
presentation, persistence and companions.

Required stable types are:

- `WorldSeed`
- `WorldGenerationConfig`
- `ChunkCoord`
- `WorldChunk`
- `GridCell`
- `WorldMutationIntent`
- `RiftDungeonId`
- `RiftPortal`
- `DungeonRunId`
- `DungeonRunState`
- `WorldAddress`
- `Surface`
- `SurfaceConnector`
- `TileDescriptor`
- `EnergyToolId`
- `EnergyToolVisualSpec`
- `EnergyToolShaderProfile`
- `EnergyTreeNode`
- `PlayerVitalsState`
- `PlayerRiftState`
- `SharedWorldState`
- `PrivatePlayerState`
- `EntityId`
- `EntityArchetypeId`
- `Entity`
- `EntityOrigin`
- `EntityLifecycle`
- `ElementId`
- `ElementReactionMatrix`
- `MobArchetype`
- `EcologicalSpawnProfile`

Required service boundaries are:

- `WorldGenerator`
- `RiftDungeonGenerator`
- `GridWorldSystem`
- `RiftEnergySystem`
- `RiftDungeonRegistry`
- `SurfaceResolver`
- `SemanticTileResolver`
- `WorldOriginService`
- `SharedWorldSave`
- `PrivatePlayerSave`
- `CurvePresentationSystem`
- `ChunkManager`
- `EntityRegistry`
- `EntityPersistenceService`
- `MobSpawnService`
- `SurfaceNavigationService`

The curve presentation system must not own gameplay, save or network state.

### Player and character state contract

The player is a `PlayerEntity extends Entity` domain specialization held by the
existing player runtime node. Level 1–100, XP, primary element, faction,
revision and vitals are authoritative data. New players choose one of Shadow,
Light, Flame, Frost, Storm or Nature during character setup after creating a
world. Sun, Moon and Star are later evolution results. The Rifthollow body
remains black; its rift/accent palette is derived from the primary element.
Cosmetic nuance is allowed only within that palette. Shader parameters display
the state and never determine it.

`PlayerVitalsState` is the authority-owned runtime record for bounded character
resources:

```text
PlayerVitalsState {
  health: float
  max_health: float
  rift_energy: float
  max_rift_energy: float
  stamina: float
  max_stamina: float
  stamina_recovery_block_until_tick: int
  revision: int
}
```

Every current value must be finite and satisfy `0 <= current <= maximum`; every
maximum must be finite and greater than zero. Costs, recovery and damage are
committed by the authority and increment `revision` atomically. The client may
request an action but may not submit trusted resource results. A rejected
action spends neither stamina nor rift energy.

`PrivatePlayerState` owns PlayerEntity identity, level/XP, element, personal
progression, `PlayerRiftState` and
the latest authoritative `PlayerVitalsState`. The deprecated inventory fields
are not part of this target contract. Any later personal resource ownership
model requires its own domain record and decision before implementation. The stamina
snapshot is persisted so reconnecting or reloading cannot reset exertion for an
advantage. Exact costs, recovery rates and sleep restoration values remain
data-driven balancing inputs and require M1 validation before they become
`Implemented`.

## 10. Multiplayer contract

Co-op remains a product goal. The server/host owns the canonical world seed,
clock, grid, farming state, rift states, dungeon rewards and shared story
state. Clients send bounded intents and never send trusted resource, energy,
score or reward results.

Shared state includes village, farm, world mutations, persistent rift portals,
active dungeon runs, shared resources and story discoveries. Private state includes
player identity, personal energy tree, vitals and personal cosmetics. Resource
ownership remains undefined until M3 and must not inherit the removed bag/slot
model by accident.

Reconnect must restore an authoritative snapshot. Host departure must fail
clearly unless a tested migration path exists. No silent progress loss is
acceptable.

## 11. UI and narrative presentation

The journal/discovery route and house-visit goals have been removed. Current
physical signposts are deprecated valley content and are removed by the
clean-world phase. The UI keeps only
information needed to act and understand state:

- health, rift energy and stamina;
- energy and current rift action;
- time and environmental phase;
- current tool/action feedback;
- interaction prompts;
- multiplayer/session errors;
- settings and accessibility controls.

Story information is discovered in the world. Debug data remains behind an
explicit developer overlay.

## 12. Milestones

| ID | Scope | New-design status |
|---|---|---|
| M0 | Concept, cultures, contracts and documentation (species name decided: Rifthollow) | Partially Implemented |
| M1 | Character, vitals/rift-energy state and first sprite-driven Rift-energy tool | Partially Implemented |
| M2 | Clean world root, world/surface contracts, render spike, grid/seed/chunk substrate, moon/stars and curve presentation | Planned |
| M3 | Farming and grid-based world building | Planned |
| M4 | Deterministic persistent outer world, shared Entity/Mob foundation and friendly Moosling | Planned |
| M5 | Persistent rift portals, recurring deterministic dungeon runs and discovery-led story | Planned |
| M6 | Full shader-driven tool/magic library, combat, energy tree and hostile elemental Slime | Planned |
| M7 | 2–4 player co-op, reconnect and authority | Planned |
| M8 | Performance, accessibility, migration and release QA | Planned |

Before product milestones advance, the mandatory R0-R4 transition in
`Documentation/archive/rebaseline-clean-world-plan.md` removes the deprecated populated
valley, fixture actors and inventory stack (R0–R2 gates now Implemented).
The repository runtime is a clean shell with minimal schema-3 persistence. Its verified character
animation, body-rift shader and HUD framework count as M1 foundations, but M1 remains `Partially Implemented` until the
vitals/rift-energy domain, stamina rules, personal progression and first
sprite-driven Rift-energy tool pass acceptance.

## 13. Acceptance rules

A milestone is complete only when:

1. the scoped behavior is implemented;
2. automated or manual validation exists;
3. every affected domain document is updated;
4. global progress and status are updated;
5. known failures and residual risks are recorded.

Documentation must never promote `Planned`, `Partially Implemented`, `Blocked`
or `Unknown` work to `Implemented` without evidence.

Runtime slices must end in a directly startable, visible result with a
reproducible manual path and capture. Supporting data contracts are implemented
inside that vertical slice and do not create autonomous micro-milestones.
Focused testing, diagnosis and one justified rerun have a combined 15-minute
budget per slice; a complete phase gate including diagnosis has a 45-minute
budget. On expiry, record the outstanding result as `FAIL`, `BLOCKED` or
`NOT_RUN` and continue unless it exposes a real security, save, startup or data-
integrity failure. A whole-project regression runs only at phase completion,
shared runtime integration or a central save/authority-contract change.

## 14. AI implementation contract

Every agent must read the root instructions, this paper, the global project
state, the affected domain documentation and open issues before editing. After
editing, it must run proportionate validation and update the affected domain
status, milestone log, validation log and issue records. See
`Documentation/ai-development-contract.md` for the operational procedure.
During the rebaseline, every phase must additionally read the previous phase's
development, milestone and validation entries and perform a scoped dead-code
audit before it may advance.

Long work rotates exactly one writer at visible slice boundaries under
`Documentation/archive/session-rotation-protocol.md`; never one session per helper
contract. The predecessor closes its scoped Goal, stops all continuation and is
archived before the successor sets a fresh Goal. Every 8–10 completed writer
sessions, run one bounded plan-health audit against source/status/milestones/
issues, document corrections, then continue the same visible slice.

## 15. Generated asset system

Generated 2D art is a controlled development pipeline, not a runtime service.
The checked-in PixelLab character path and inherited GPT Image 2.0 world
programme are retained pre-migration implementation/planning inputs, not target
provider authority. Sprite Fusion is the central target workflow where
applicable; chronological items 7–9 and 18 own migration. The provider-
independent guarded dependency direction remains:

```text
approved reference + versioned prompt -> provider -> immutable staging
-> technical raster QA -> visual Godot review -> explicit acceptance
-> registry promotion -> runtime semantic resolver
```

`game/assets/registry/assets.json` is the canonical runtime registry. The old
2D farming manifest remains a read-only legacy source so existing IDs and art
continue to load during migration. New production assets use individual RGBA8
PNG frames and immutable versioned metadata; spritesheets are optional exports.

Every generation binds to a versioned style profile. The current profile,
`duskroots_rifthollow_v2`, requires a black readable Rifthollow silhouette,
controlled luminous rifts, a cold indigo/violet base, restrained energy
accents, hard pixel/alpha edges, transparent backgrounds and low-top-down
readability. It additionally binds all eight default character rotations, an
explicit body preset and a single smooth rear-head dome without a center split.
This describes the retained PixelLab reference set, not the four-cardinal
future production target. Old farming art is not an automatic style reference.

The first future Sprite-Fusion production slice is one player with North,
South, East and West plus idle, walk, run and one action. The retained Standard
eight-view state editing and Pro eight-direction style generation paths are
pre-migration PixelLab evidence; from-scratch v3 is likewise not target
authority. The development tool requires an environment token
and an explicit live flag, performs a balance check and retains job provenance.
Technical success never implies artistic acceptance: promotion and activation
are separate manual decisions after review in the real Godot renderer.

After the applicable presentation gates are accepted, the migrated project
builds at least 500 accepted unique world-object IDs through the approved
Sprite-Fusion workflow. Counts exclude
frames, directions, palette/shader variants, near-duplicates, rejected
candidates and unreviewed legacy art. The catalogue covers terrain/topology,
vegetation/natural props, structures/culture/dungeon props, resources/
collectables/farming, 2D tool/weapon/equipment representations and spell/magic
icons, decals, telegraphs and masks. Active rift tools, weapons, magic and
effects also use the visible 2D default; their spatial interaction contracts
remain independent.

The first 100 accepted IDs are a diverse reference tranche produced in batches
of at most 25. Only after their technical, visual and explicit human acceptance gates
pass may Skill-Creator establish the project-local `duskroot-world-assets`
reproduction skill from their immutable hashes, style/prompt profiles, raster
measurements, validators and shader-animation contracts. The remaining minimum
400 continue in batches of at most 25. Neither generation nor skill creation
activates assets automatically or blocks R4 engineering.

This asset programme is `Planned`, not evidence of generated or approved
objects. Exact provider/model availability is `Unknown` until verified.
R4 retains its content-free terrain boundary; no early world population or
inventory is implied. The linked production contract records all unexecuted
checks as `NOT_RUN` and separates new acceptance from legacy registry presence.

Static canonical sprites animate environmental wind, sway or pulse through
versioned shaders. Phase derives from stable `WorldAddress` in an independent
visual random domain; motion is bounded, offscreen-aware and supports reduced
motion. Shader animation never changes collision, navigation, interaction,
gameplay RNG, authority, persistence or domain state. Pixel-perfect acceptance
adapts the character animation standard to each asset class: native raster,
projection/footprint, pivot, RGBA/alpha, palette/cluster/contour measurements,
1x and integer nearest-neighbour detail review, real Godot day/night captures,
hashes, provenance and separate technical/visual/human decisions.

Current implementation status and operations are recorded in
`Documentation/asset-pipeline/README.md`. The adapter and offline slice are
implemented for the retained PixelLab path, not for Sprite Fusion. One paid v1
candidate was rejected for rear-head and body-shape
defects; generation and approval of a corrected v2 Rifthollow player remain
open and therefore do not complete product M1.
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
