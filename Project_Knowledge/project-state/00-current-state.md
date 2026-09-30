# Current state — 2026-09-30

The binding plan is [alpha-plan.md](../../Documentation/alpha-plan.md). A1–A4.5
are merged into `main` (A4.5 on 2026-09-29 at `7e7a56f5`). Merged on
2026-09-29 from `claude/inspiring-sammet-6288ba`: the A4.5 follow-ups
(cutaway corner columns, ground cover after `READY`, furniture batch 1 in
C+, the prop stage `game/tests/capture_prop_stage.gd` with the binding size
rule and the creature sizes, alpha-plan §7.2) and the first A4.7 terrain v6
packages (alpha-plan §3.2,
[alpha-a47-terrain.md](../../Documentation/progress/alpha-a47-terrain.md)):
generator v6 (mountains with 6 m cliff tiers, lowland cliffs, ramp zones as
ways up; world generator version 2) and natural rock cliff walls from 0.5 m
(`TerrainCliffRelief`, `terrain_cliff.gdshader`, tones against the sun, the
top's texels over the rim; review stage `capture_cliff_stage.gd`). The open
A4.7 points continued on `claude/intelligent-rhodes-d40d41`, merged into
`main` on 2026-09-30 (`c68c8cdc`):
digging, mesher speed-up, rock and bare ground, streams and waterfalls,
mountains with ways up, ledges, landmarks (`d6b4b362`) and connected water
(`eeb117e9`) are done there. On 2026-09-30 came the phase-end package
(generator version 7 / world descriptor 3, streams never climb, the new
terrain test, a lean `tools/check.py`; `98b7122d`), the stone moss as stepped
mounds on a moss-free rock tile (`9bb5c66b`), the merge of `main`
(`5ac3ebde`) and the water review and rework (water at lake level is the
lake's, beds per biome, full-width falls, lakes in the streams' style, cover
off bare ground and pool fronts; `de0b88f9`, `12c50c40`), then the
phase-end performance check (frame 18-21 ms); the user closed A4.7 on
2026-09-30. Performance is deferred (user 2026-09-30): no performance checks
during development (frame rate, edit latency, world start), a final
performance test between the closed Playtest of A9 and the alpha release;
the first measurements and levers are in
[performance.md](../../Documentation/progress/performance.md). Next (user
interviews 2026-09-30): the phase A4.8 Depth and water (water behaviour when
editing and depth variation together), and one package for the magic and
ash biomes
([alpha-plan §3.2](../../Documentation/alpha-plan.md#32-terrain-v6-decisions-user-2026-09-29--phase-a47)).
Rifthollow animation package (31 new clips: turn, transitions, strike combo,
idle variants, gestures, sits, plus their game integration `PlayerClips`,
`PlayerSeat`, `PlayerStrike`, 32 sound events) is done, tested and approved by
the user on 2026-09-30 and merged into `main` 2026-09-30
(branch `feature/rifthollow-anims`, merge `9ec6b35c`); details in
[docs/pipeline/README.md](../../docs/pipeline/README.md#rifthollow-clips-2026-09-30-integrated).
Build state, decisions and verification: [alpha-a45.md](../../Documentation/progress/alpha-a45.md).
All test suites under `game/tests/test_*.gd` were deleted on 2026-09-29 by
the user's decision (partly outdated); review captures and fixtures stay.
Since the A4.7 merge one new test, `game/tests/test_terrain_v6.gd` (41
checks), and a lean `tools/check.py` (import, file audits, that test) guard
the terrain in `main`.
The sections below the next heading are the 2026-09-23 baseline and are
historical.

# Current state — 2026-09-23 (historical below)

Sprite-Fusion migration items 1–8 are complete; item 9 is the only next
chronological work. Item 3 recorded the binding
[sprite-driven 2.5D presentation architecture](../../Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
in the existing architecture/domain decision hierarchy. It is an accepted
documentation decision, not runtime, renderer, asset, skill, provider, registry
or visual implementation. Item 4 recorded the evidence-backed
[repository inventory](../../Documentation/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md)
without repairing, migrating, deleting, reimporting or implementing any
classified path. Item 5 repaired only the active contradictions classified as
`DOC-04`, `DOC-05`, `DOC-06`, `DOC-10` and `DOC-13`. Visible content now
consistently follows the 2D-sprite-driven spatial 2.5D terminology; spatial
technical infrastructure and diagnostic/reference 3D evidence remain
explicitly separate. No runtime, provider, asset, skill, registry or import
state changed. Item 6 maps the accepted visual target into the existing
M0–M8, R4 and W0–W3 plan/status surfaces: R4 keeps its data, generation,
admission, lifecycle, streaming, collision, persistence and safe-spawn gates;
W0–W3 stay `Planned` at 0/500 and item 18 still owns provider migration. No
runtime, provider, skill, asset, registry or acceptance state changed in item
6. Item 7 migrated only reusable skill/animation contracts and templates:
future directional production is four-cardinal from complete approved sprites,
with individual clip timing and retained QA/human/backup/promotion gates. The
old eight-direction foundation/config/scripts and active `quality_v5` remain
unchanged. The world-asset skill is still absent at 0/500 until the first 100
accepted semantic IDs satisfy W2. Item 8 adds one offline-first development
adapter under `tools/sprite_fusion/`, with no provider call or staged result.
The official `direction-set` operation returns eight views. Following the
2026-09-23 user correction, the adapter permits that complete batch and keeps
all eight raw results as hashed provenance; only the visually identified and
reviewed N/S/E/W views may later enter an integration candidate. No API index
is assumed to identify a direction. Registry, promotion and runtime remain
untouched.
R0/R1/R2 remain `Implemented`; R3/R4 remain
`Partially Implemented`. Entity foundation, PlayerEntity, Moosling M4 and
Slime M6 are `Planned`, not runtime claims. The accepted Moosling-v3 and
Slime-v2 packages remain presentation baselines only.

The former R4 visible-slice task
`01a09747-4039-79b1-831f-f6def6c0d295` is no longer active. It left an opt-in
nine-chunk technical terrain source plus retained captures, but Focus 1 was
terminated, Focus 2 failed 5/117 checks, Graphics 1 failed 9/138 checks and no
aggregate or final handoff ran. Normal startup still creates `BootstrapWorld`.
The technical slice is migration input, not an accepted generated production
world or an accepted presentation layer. Exact hashes and attempt evidence:
[migration baseline](../../Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).

Validation now follows a 15-minute focused-slice and 45-minute phase budget;
aggregate runs occur only at true gates. The deferred R3 visual defects remain
open but cannot restart unlimited testing or block independent R4 progress.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

The reusable foundation-gated animation architecture is now implemented. The
preserved v3 `duskroot_default` `idle` candidate is marked
`IDLE_CLIP_REPAIR_REQUIRED` after black-bar/compositor-artifact review. The new
isolated v4-r6 repair candidate has machine QA `PASS`, visual status `REVIEW`,
human review `PENDING`, integration `NOT_AUTHORIZED`, and 13 frames per
direction (starting pose plus 12 motion phases). Active Godot
art/imports/runtime PNGs/UIDs and the promoted foundation remain unchanged.
Detailed evidence is in [animation validation](06-validation-status.md).

Session rotation: item 8 is owned by task
`01a0ca74-f25b-7b90-a26f-9500563734ba`; the sole item-9 successor and
release condition are recorded in the latest handoff.
Latest validation is recorded in [validation status](06-validation-status.md).
CQ-01 local recovery is Implemented; remaining audit fixes and R3 qualification stay open.
No R4 production world/art activation. The detected writer overlap ended before
the fresh aggregate; separate Slime changes are retained as foreign baseline.

This is current implementation status, not a chronological log. Historical
claims and superseded test counts are in [the archive](history/2026-09-12/README.md).
[Test scope and latest results](06-validation-status.md) are separate from status.

| Status | Current boundary |
|---|---|
| Implemented | R0 preservation, R1 clean collision-bearing WorldRoot, R2 inventory/farming removal and strict schema-3 local save boundary; preserved quality_v5 player, 2D body-rift glow, HQ-v3 HUD, title/menu and smooth isometric camera. |
| Partially Implemented | Product M0/M1 and transitions R3/R4: isolated integer hierarchical generation is tested; typed addressed world data, bounded lifecycle and isolated interaction/render/raster/curve diagnostics exist; production world generation, streaming and presentation integration do not. |
| Planned | Remaining R4 organic contours, production terrain/streaming/rebasing; persistent overworld and portals/runs; vitals and HUD binding, progression, content, M7 co-op and M8 release. |
| Blocked | Production renderer acceptance on the configured Compatibility backend retains 24 receiver-probe failures. Animation reference verification retains 582 deviations; this blocks reliance on that register, not clean-shell execution. |
| Unknown | Final art/human acceptance, target-PC frame pacing, real multiplayer conditions and packaged/export readiness. |
| Deprecated | The populated valley, placed NPC/animal/mob fixtures, inventory/shared storage, coupled farming/shared sleep and schema-2 runtime. R1/R2 removed their active paths; retained source art and historical records are not active gameplay. |

## Binding identity and presentation

Duskroots is the product name; Rifthollow is the species. Internal Duskroot
project/save identifiers remain stable. The paper defines the discovery-led
RPG and EarthBound boundary; it is not an implementation claim.

The binding documented architecture is a sprite-driven spatial 2.5D,
Paper-Mario-like presentation: characters, animals, mobs, buildings, trees,
props, terrain presentation, Rift-energy tools, magic and other visible world
content default to 2D assets. Placement, layering, depth/Y sorting, camera,
scale, anchors, occlusion, parallax, shadows and scene composition create the
spatial effect. Sprite Fusion is central where applicable; static assets do not
receive directional variants without need. Future directional players,
characters, creatures, mobs, tools and effects use only North, South, East and
West. Diagonal movement remains normalized and resolves visibly through the
binding dominant-axis/last-facing rule. Existing active quality_v5 diagonal
clips remain unchanged current-runtime evidence, not future requirements.
Node3D world space, logical elevation/
depth, semantic terrain, camera, lighting, collision, navigation and invisible
technical proxies remain valid infrastructure rather than visible 3D asset
production. True visible 3D requires a later concrete documented technical
exception; item 3 grants none. This architecture is not yet runtime-implemented;
diagnostic 3D/bake fixtures are retained migration inputs, not final art.

Independent R4 repair/verification may be prepared only in a separate working
copy with no write path into this shared non-Git checkout or its canonical
records. Integration and status changes remain serialized under one released
writer. Any continuation starts from the retained Focus 2/Graphics 1 failures,
verifies the unrerun post-graphics correction first and cannot mark the old R4
task complete.

The 2026-09-12 curve direction is subtle, local and view-relative, never a
small planet or a finite-world radius. A weaker opt-in diagnostic profile now
exists; normal startup has no curve consumer. Production ownership, distant
picking and combined effects remain open. See
[curve evidence](../../Documentation/rebaseline/R3-curve-presentation.md).

## Actual runtime and preservation

The bootstrap remains a bounded neutral 52 × 48 collision surface without
houses, resources or non-player actors; this is not the infinite overworld.
The active default uses quality_v5 directional clips, retained sit poses,
weighted motion/landing and alternating left/right strikes. Combat damage and
vitals are not supplied by those animation hooks.

The HQ-v3 HUD framework is active; name/health/rift-energy/stamina are
placeholders. Time, coordinates and facing are live. Rubik is screen UI;
Pixelify Sans is lore/world text. No inventory UI remains.

Local time/weather and minimal schema-3 saves use
`user://duskroot/saves/rebaseline-v3.json`. The old `hearth.json` path and
generations are protected before read/write; no migration or deletion of user
saves is authorized. Atomic per-file replacement is not a multi-file
transaction; [audit risks](../../Documentation/audits/2026-09-12-code-quality.md)
include the backup-rotation failure path.

## Navigation and downstream gates

- [R0](../../Documentation/rebaseline/R0-baseline.md),
  [R1](../../Documentation/rebaseline/R1-clean-shell.md),
  [R2](../../Documentation/rebaseline/R2-no-inventory.md) are the phase evidence.
- [R3 substrate](../../Documentation/rebaseline/R3-world-substrate.md) and
  [backend/raster qualification](../../Documentation/rebaseline/R3-render-backend-decision.md)
  own diagnostic scope. R3/M2 are not accepted as complete.
- [Open work](03-open-work.md) owns pending implementation; the
  [migration matrix](../../Documentation/architecture-v2-migration-matrix.md)
  retains exactly the existing 37 acceptance IDs.
- World-art production remains Planned, 0/500 accepted; accepted R3 and the
  first-100 human-review/skill gate remain binding. Moosling is a future M4
  friendly companion, not an active world actor.

No global code-quality, visual, multiplayer, hardware or release approval is
implied by a green aggregate.
