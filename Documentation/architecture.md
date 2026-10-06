# Architecture and risks

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

## Documentation architecture

The Codex-era product specification
(`archive/Duskroots_Technical_Design_Paper.md`), agent brief
(`archive/Farming_Game_Master_Prompt.md`) and agent workflow
(`../.claude/archive/codex-legacy/ai-development-contract.md`) are archived
and historical only. The working rules are in `../CLAUDE.md`.

Global implementation status lives under
`../Project_Knowledge/project-state/`. Detailed domain truth lives under
`domains/`, while progress, validation and issue history live under
`progress/` and `issues/`. Domain documents must distinguish planned design
from implemented runtime behavior and must be updated with meaningful changes.

The new Rifthollow RPG is `Partially Implemented` at M0 and M1. The runtime
architecture below describes the existing local Duskroot foundation and its
known boundaries. Directional character states, the 2D body-rift shader and the
HUD framework are verified M1 foundations; they are not evidence that
player-vitals, rift-energy gameplay or the wider RPG systems exist.
The binding order of all work is the roadmap [alpha-plan.md](alpha-plan.md);
the former R0-R4 migration sequence is archived in
[`rebaseline-clean-world-plan.md`](archive/rebaseline-clean-world-plan.md).
Architecture-v2 traceability and package-to-phase mapping are archived in
[`architecture-v2-migration-matrix.md`](archive/architecture-v2-migration-matrix.md).

## Binding sprite-driven presentation architecture — 2026-09-20

Status: `ACCEPTED` as a documentation and architecture decision. This completes
chronological Sprite-Fusion migration item 3; it does not claim runtime,
renderer, asset, provider, registry or visual acceptance.

Duskroots uses a 2D-sprite-driven 2.5D, Paper-Mario-like presentation.
Characters, animals, mobs, buildings, trees, props, terrain presentation and
other visible world content are 2D sprites, tiles, decals or equivalent 2D
assets by default. Spatial depth comes from placement, layering, draw/depth and
Y sorting, camera behavior, scale, anchors, occlusion, parallax, shadows and
scene composition.

Sprite Fusion is the central production workflow where it is applicable to
those sprite assets. Directional animated entities receive only the directions,
frames, phases and timing required by their motion and camera contract. Static
or mostly static assets do not receive eight directions by default.

### Binding four-cardinal presentation directions — 2026-09-21

Status: `ACCEPTED` as a project-wide target decision; runtime and active assets
are unchanged by this documentation update. Every future direction-dependent
player, character, creature, mob, tool and effect contract uses only North,
South, East and West. Diagonal movement remains fully available and normalized;
only visible facing/animation resolves to a cardinal state.

Amended 2026-09-23 (user decision, runtime in `CardinalFacing`): the
isometric camera stays (`SCREEN_YAW = 45°`, screen input rotated into the
world; a trial north-facing camera was reverted the same day). For held
direction keys the **most
recently pressed key that still contributes to the movement wins** (W then D →
East, D then W → North; releasing it returns to the key still held; a key
cancelled by its opposite is skipped). Without a key order (analog input,
mobs, cursor/world directions) the larger absolute screen-axis component
selects the signed cardinal direction; near a diagonal the previous facing is
kept while its axis is within `KEEP_RATIO` (0.85) of the other. With no prior
facing the deterministic South default applies. Zero input preserves the last
facing.

No future acceptance gate requires diagonal clips or variants. Static assets
still receive no directional variants unless gameplay/camera behavior proves a
need. The active `duskroot_default`/`quality_v5` eight-direction files remain
preserved historical/current-runtime evidence until a separately authorized,
tested migration maps diagonal input to the four states. Old diagonal files may
be removed only after zero-reference proof and a verified external backup.
This decision supersedes earlier project-wide eight-direction targets, not
facts about the existing asset set or historical validation.

Amended 2026-09-28 (user decision, code state): the player (since 2026-09-24)
and all Blender-rebuilt creatures face eight directions through `OctantFacing`
(`game/scripts/gameplay/octant_facing.gd`): Slime v3
(`slime_motion.gd`), Moosling v3 and Fadenfuchs
(`game/scripts/entities/mobs/`). The four-direction rule above applies only to
directional actors not yet rebuilt through the Blender pipeline;
`CardinalFacing` keeps the camera yaw and world/screen conversion. See
CLAUDE.md, direction rule.

Node3D/world space, logical height and depth, semantic terrain data, collision,
navigation, lighting, camera systems and invisible technical proxies remain
valid infrastructure. Their use is not visible 3D asset production. True
visible 3D assets are not the default and require a later, concrete documented
technical exception before production or activation; this decision grants no
class-wide exception. Diagnostic scenes, blockouts, legacy meshes and retained
bake/reference inputs do not establish such an exception or production
acceptance.

This decision supersedes conflicting target-architecture statements in older
active documents. Their descriptions of current code and retained inputs remain
evidence for the item 4 inventory; item 5 owns broad documentation repair. The
domain consequences are recorded in the existing
[art and presentation decisions](domains/art-and-presentation/decisions.md),
[character decisions](domains/characters/decisions.md),
[world-building decisions](domains/world-building/decisions.md) and
[world-generation decisions](domains/world-generation/decisions.md). The
supplied rationale was the
[Sprite-Fusion migration specification](archive/sprite-fusion-migration.md),
archived with Sprite-Fusion on 2026-09-24; the production path is the Blender
pixel pipeline (`CLAUDE.md`).

## Current milestone boundary

The repository currently contains a runnable local Duskroot foundation, not
the accepted multiplayer vertical slice. R1/R2 remove populated content and the
`Deprecated` inventory/farming stack. Minimal schema-3 local clock/weather and
save/authority groundwork remain. The current state is a clean playable shell
preserving the player and its presentation
systems. ENet sessions, content entities and reconnect are not implemented as
accepted online features.

## Generated asset boundary — 2026-09-08

The provider statements in this older boundary describe the retained
pre-migration implementation and planned inputs, not the binding target
workflow. The 2026-09-20 decision above makes Sprite Fusion central where
applicable; chronological items 4, 7, 8 and 18 own inventory and migration.

The guarded asset dependency direction is
`provider -> immutable staging -> validator -> Asset Lab/review -> manual promotion -> registry -> runtime`.
PixelLab remains the character-specific provider path. GPT Image 2.0 owns the
planned world/object catalogue defined in
[`asset-pipeline/world-asset-production.md`](asset-pipeline/world-asset-production.md).
`tools/pixellab/` owns external HTTP, jobs, ZIP import and technical checks;
gameplay has no dependency on it. `game/scripts/assets/` owns the Godot
registry/loader contract and development-only Asset Lab. New runtime code reads
only `game/assets/registry/assets.json`.

The development-only Asset Lab `Generate` tab is a UI adapter over the same
local CLI. It binds free-form instructions to the mandatory style profile,
an explicit body preset and either the complete eight-view default reference or
an intentional from-scratch strategy. Standard default variants edit the
existing eight-rotation PixelLab character; Pro uses that character as its
eight-direction style source. The UI keeps pasted credentials masked and in memory, and starts live work only after
cost acknowledgement and confirmation. It does not add PixelLab networking to
the game runtime or place credentials in process arguments.

The former `game/art/2d/duskroot_asset_manifest.json` is a read-only legacy
import source. Its 95 records have been normalized into the new registry with
stable IDs; the default player has since moved to approved local quality_v5
status while other migrated assets retain `legacy` status. The player, presentation actor and item-icon
paths use `asset_loader.gd`; the old catalog is no longer a runtime dependency.
Approved generated art can load only from `res://assets/runtime/`; staging is
visible only to the development Asset Lab and rejected candidates are excluded.

## Dependency map

Current R2 composition:

`main.tscn -> app.gd -> world/world_root.gd + player.gd + duskroot_session.gd + duskroot_hud.gd + flashlight.gd`

WorldRoot owns only a neutral collision surface. Session owns minimal clock/
weather/save coordination with strict schema 3; no inventory or world verbs.
Asset Lab uses the same neutral bootstrap as an isolated preview stage.

- Presentation owns scene composition, camera, 3D blockout materials, 2D sprite
  presentation, the bounded camera zoom and Duskroot lighting only.
- There is no full-frame post-processing: the `post_process.gd` CanvasLayer
  overlay and its `dr_post_duskroot.gdshader` pass were removed on 2026-09-26
  (user decision). Rebuild requirements (real post-processing, never a UI
  overlay) are in [post-processing.md](domains/art-and-presentation/post-processing.md).
- `character_light.gd` owns presentation-only warm OmniLight3D sources and
  camera-facing additive halos for fixture actors. The player opts out; its
  material-free base `AnimatedSprite3D` remains the authored 1:1 sprite, while
  an exact-transform overlay applies the night-only white-pixel glow and soft
  outline without modifying entity/domain state or the sprite pivot.
- `flashlight.gd` owns the automatic night flashlight: one bounded,
  mouse-ground-projected shader cone. It is hidden by title/menu state
  and has no gameplay, save or network dependency.
- Gameplay owns bounded local movement and collision; an input direction is its
  input contract. The player currently owns a code-driven idle/walk/run/jump/
  sprint_jump/sit/sleep/punch presentation state machine and attack lifecycle hooks. Future authority can call the same
  direction/action interface.
- `duskroot_session.gd` coordinates local clock/weather, HUD and save/menu flow.
  R2 removed inventory/farming requests and UI; future domain systems remain separate.
- `farming_presenter.gd` was removed in R1; no crop/soil/highlight nodes remain.
  `sprite_animation_system.gd` is the shared
  deterministic atlas-to-`SpriteFrames` builder used by the player.
- `asset_registry.gd` and `asset_loader.gd` resolve stable IDs, validate
  status-specific roots and adapt both approved PNG sequences and retained
  legacy atlas/sequence records. `generated_asset_actor.gd` is shared by the
  standalone Asset Lab and runtime-compatible character presentation.
- Valley/showcase constructors and fixture data were removed in R1. Retained
  `game/data/valley.json` is only a 3D-source palette reference, not live content.
- The current local world simulation owns clock, weather and domain services. It
  must not depend on UI or ENet; a future server authority can host the same
  domain contracts.
- Planned networking translates ENet sender IDs into authorized intents and
  sends per-player snapshots. It must never accept client resource, vital or
  score results.
- Local persistence already serializes validated versioned state through
  temporary writes, atomic rename and rotating verified backups. Online shared
  persistence and reconnect ownership remain planned extensions.
- `PlayerVitalsState` is the planned authority-owned boundary for health, rift
  energy and stamina. It belongs to `domains/player-state/`; HUD code may render
  snapshots but may not own or mutate these resources.

`WorldRoot` owns active chunk presentation roots and bootstrap traversal safety.
`WorldGenerator` is a pure deterministic semantic data generator. `ChunkManager` owns
bounded lifecycle, generation queues, cancellation, hysteresis and ready-state
transitions. `ChunkPresenter` resolves visible representation and collision from
immutable chunk/surface data.
`GridWorldSystem` owns later mutations. None owns UI, player identity, saves or
networking.

## Entity composition architecture

Status: `Planned`. `Entity` is a serializable `RefCounted` domain parent held by
runtime nodes, not a shared CharacterBody inheritance root. Player, mobs, NPCs,
plants, resources, projectiles and destructibles carry stable identity, revision,
level 1–100 and primary element plus only their archetype's components.

The common dependency direction is:

```text
WorldSeed/SpawnProfile -> EntityRegistry -> Entity + Components
                                      -> runtime node
                                      -> animation/shader presentation
                                      -> versioned persistence delta
```

Presentation is downstream: player accent, Slime colour and Moosling aura render
the authoritative element but never set it. Unchanged wild Entities reconstruct
from stable spawn IDs; changed/tamed/unique Entities persist. Unloaded Entities
sleep. Local M4/M6 work prepares authority seams but does not wait for M7.
Canonical details: [Entity contract](domains/entities/entity-contract.md).

No speculative service may be described as implemented. R3 introduces only
the smallest interfaces and tests needed by the empty shell plus the reversible
renderer spike. R4 adds hierarchical generation and globally sampled
environmental fields. Full contracts are in the rebaseline plan.

The target world address is `(world_id, signed chunk_x/chunk_y, local_x/local_y,
surface_id)`. Domain `X/Y` is horizontal and `Z` is vertical; a single adapter
maps to Godot axes. Stable IDs, negative floor division, shared-edge ownership
and origin rebasing prevent engine float precision from becoming world identity.
Cells may own multiple surfaces. Surfaces carry footprint, elevation,
traversability, clearance, material, owner and connectors. Picking resolves a
surface/object first, then validates range, line of sight, height, tool and
revision before an atomic mutation.

## Art and UI contracts

Characters, NPCs, animals, crops, harvestables, pickups and ordinary item icons
are 2D sprite assets with authored sprite sheets. All visible characters,
creatures, buildings, trees, props and other world objects must use
high-quality 2D pixel-art sprites/tiles over isometric spatial 2.5D surface
data. Blender models are retained migration/reference inputs only; diagnostic
bakes do not satisfy production art quality.
Synchronized normals, depth/position, optional height and material/emission
support the sprites; invisible collision and shadow proxies remain spatial.
The feature-flagged 3D path is only an isolated M2 technical reference, never a
production alternative. Visible Rift-energy tools, magic and effects follow
the same 2D default. Any later true-visible-3D use requires its own concrete
documented technical exception; none is granted by migration item 3. Collision
is independent of presentation.

The inherited GPT Image 2.0 world-asset programme remains `Planned`, at 0/500,
as migration input rather than target provider authority. Chronological item 18
owns its later Sprite-Fusion migration while retaining semantic IDs, batches of
at most 25, the first-100 review/skill gate and promotion controls. Item 3
authorizes no generation. Static world sprites may use bounded
`WorldAddress`-phased shader animation; it has no collision, navigation,
gameplay, save or authority effect.

The local player currently has explicit idle, walk, run, jump, sprint_jump, sit, sleep and single-hand punch
states from the registry-backed `duskroot_default` eight-direction sequence
contract. Use-tool and gather retain directional idle fallbacks; the
same metadata-driven pipeline is used by the supplied presentation NPCs,
animals and creatures. The removed inventory atlas is not a future resource
contract; new item/tool/spell representations resolve through approved stable
registry IDs when their owning domain is implemented.
Every living entity needs explicit idle, walk and action states, with run where
the entity supports it, stable feet/pivots, directional variants and data-driven
atlas metadata. The reviewed local default uses distinct eight-frame walk and run sequences,
weighted one-shots and preserved locomotion phase. Source parts, dated backup
and input/physics boundaries are in [animation integration](domains/characters/animation-integration.md). No old farmer sheet is part of the active presentation.

The player body-rift glow is an `Implemented` 2D character shader/overlay with
night gating, pulse and synchronized animation geometry. It does not satisfy
the separate `Planned` real-3D shader-generated energy-tool contract.

The non-player character, animal and creature fixtures were removed from the
main runtime in R1. Their source/reference assets remain in the
registry or an isolated development lab; later systems create content only from
explicit entity/spawn contracts.

The deprecated placement file and clip timer were removed. `sprite_actor.gd` only accepts asset and
animation presentation state; it has no automatic behavior timer. The catalog
applies manifest pivots and the shared builder validates frame bounds/playback
metadata. Player occlusion mirrors a single animation clock.

3D source/export status, the Blender path and the controlled legacy-prefix to
`DR_` namespace migration are recorded in `Documentation/archive/coordination-status.md`.
The migration changes identifiers and references only; it does not change
geometry or materials. Godot reimports the GLB files under
`game/art/3d/export/` as available export inputs; the playable scene still uses
its procedural blockout until explicit placement review.

The title/menu and HQ-v3 HUD remain. The current inventory/satchel UI, modal
scrim, input route and icon ownership are deprecated and removed in R2. Any
future resource UI follows a new resource-domain contract and is not a renamed
copy of the bag/shared-chest implementation.

The HQ-v3 floating HUD renders at native 212x100 into a transparent SubViewport
and is composited at integer 2x on layer 110, above the world filter. Its 64x64
portrait and three 124x12 bars use Rubik, alpha-clipped fluid masks and
no enclosing panel. The visual slots canonically represent health, rift energy
and stamina. Their current values remain placeholders until
`PlayerVitalsState` is implemented. See
`Documentation/domains/ui-and-input/quality-v3.md`.

The current presentation pass applies a dominant dark HD-2D-inspired filter to
the world and modal panels: native-pixel sharpening,
fine animated film grain, warm/cool colour grading, a subtle vignette and
stronger ambience reduction. The filter deliberately avoids scanlines, hard
pixelation and heavy chromatic aberration. Player, NPC and animal presentation
actors receive small warm local lights plus restrained additive halos so they
remain readable as light anchors in the darker scene. The orthographic camera
supports presentation-only zoom from size 18.0 through 30.0 around the default
26.0; zoom is not persisted in gameplay state. Duskroot's title logo is sourced
from `game/art/references/game_style/main_logo.png`; the future character
reference is documented but is not treated as a runtime atlas.

Current persistence accepts strict schema 3 in the `duskroot` envelope at
`user://duskroot/saves/rebaseline-v3.json`. Earlier/unknown schemas are explicitly
incompatible and cannot be overwritten. The normalized legacy `hearth.json`
path and suffixes reject read/write/copy; no legacy save contents are inspected.
Only bounded clock/calendar/seed/revision/private records persist, not positions,
resources, surfaces or dungeon runs. Atomic writes and two backups remain.

## Future intent / data contract
Intent: session epoch, request ID, target stable ID, expected target revision,
verb and bounded arguments. Sender identity is supplied by transport, never
by the payload. Authority checks rate, proximity, tool, ownership, capacity and
resources before one atomic mutation. Cache bounded idempotency results per
session; reject stale revisions without spending inputs.

Shared save: schema version, generator version, world seed, day/time/weather,
revision, chunk mutations, entities and event ledger. Private server-side
player record: opaque player key, `PlayerRiftState` and the latest
authority-owned `PlayerVitalsState`. Vitals contain bounded health, rift energy
and stamina plus a stamina recovery gate and revision. Reconnect requires a
credential design before persistent ownership is implemented. Public
replication excludes private records. Do not log credentials or whole payloads.
A later resource model requires a separate record and ADR.

## Risk register
| Risk | Mitigation / release gate |
|---|---|
| Reintroducing removed inventory coupling | R2 forbidden-symbol/call-site tests; new resource ADR before M3 implementation |
| Procedural seams, topology drift or reroll | Hierarchical deterministic domains, canonical shared-edge ownership, border/hash/revisit/save tests and generator-version persistence |
| Streaming stalls or traversal holes | Per-frame generation budget, cancellation, hysteresis and collision-ready gates |
| Large-coordinate precision loss | Signed integer world addresses, local engine transforms, negative-coordinate tests and origin rebasing |
| Renderer migration regression | Mandatory 2D sprites; isolated 3D reference only. Compatibility receiver fails R3 pixel checks; explicit Forward+ diagnostic passes, but no production backend change before qualification. |
| Flat or voxel-like terrain | Semantic contour families and `TERRAIN-01..08` visual rejection suite |
| Dungeon reroll or duplicate claims | Atomic run reservation, persisted active run, monotonic visit index and idempotent claim ledger |
| Spoofed movement / ownership | Server movement simulation and sender-bound identity; negative intent tests |
| Reconnect impersonation | Explicit credential design and recovery policy before persistent accounts |
| Host departure | End session clearly; no host migration in slice; latest verified save recoverable |
| Interrupted/corrupt save | Atomic writes, rotating backups, migration and interruption tests |
| Art ambition exceeds scope | Procedural original blockout and controlled DR namespace; six PNGs plus the Duskroot logo/character references are design inputs, while runtime player/crop/item atlases remain deliberately small and deterministic |
| Graphics portability / 60 FPS | Compatibility remains configured for the empty shell but fails the depth-mapped sprite receiver. Backend qualification and target-hardware performance remain gates; no silent loss of shadows. |
| Fullscreen and shadow cost | The dominant post-process pass and flashlight shadow map are presentation additions; frame pacing on target hardware remains unvalidated |
| Public internet connectivity | ENet direct address first; NAT/relay/platform integration explicitly deferred |
| Commercial release claims | Licenses, accessibility, privacy, store assets, signed exports and external QA gates |

## Assumptions
PC keyboard first, English game text, metres for world units, a neutral
collision-bearing clean bootstrap world, orthographic isometric
camera (45 degree yaw, 35.264 degree elevation) with smooth follow and
screen-relative movement, no combat. Local Escape menu locks player controls; DuskrootSession currently continues
clock ticks while the menu is open. A future explicit local simulation policy
must not let client UI pause online peers.

## Shared sleep domain boundary

`DuskrootWorld.sleep_ready` is legacy transient session readiness, never save data.
Only validated requests from actors with trusted positions can vote after
18:00 at the farmhouse. All currently connected actors must be ready before
dawn advances. Moving away clears the vote; `disconnect_player` removes
presence/readiness while retaining legacy saved state. A disconnect does not
automatically advance time: a remaining farmer must request sleep again.
Dawn and session reset clear all votes. The local game uses this same request
path; ENet presence binding and readiness replication/UI are not implemented.
This farmhouse-specific path is deprecated with the populated world and must
not survive R1/R2 without a new world-neutral rest contract.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../Documentation/domains/ui-and-input/typography.md).

## Application shell — specification, not runtime integration

The [UI/input contract](domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract)
owns detailed Settings, transitions, threading, cancellation and readiness.
M0 specification integration is `Implemented`; runtime follow-up `Planned`,
strictly after accepted R4 in M2. Startup and input remain `Partially Implemented`;
the existing minimal schema-3 save remains `Implemented` only in its bounded scope.

Keep app.gd as composition root and DuskrootSession as local orchestration;
Settings truth and storage are independent of world-generation and SaveSchema.
No autoload is registered today. Planned dependency:
Settings model/store -> runtime adapters -> menu Settings UI -> bootstrap/state
-> selected immutable WorldDescriptor -> bounded chunk/overlay preparation ->
main-thread readiness/publication -> gameplay input. UI never owns world identity
or generator rules. Reuse WorldRoot/ChunkManager instead of a second world service.

Current initialization constructs world/player before title; load is synchronous
schema-3 restore plus bootstrap spawn. There is no production threaded coordinator,
central audio/display settings service or cancellation epoch. Session.request_id
does not authorize late jobs. Save/UI and engine-version gaps are tracked as
UI-009 and DOC-APP-001 in the [issue register](issues/open-issues.md#application-shell-findings--2026-09-12).
No code was changed to resolve these findings.
