# R3 — typed world substrate and reversible render spike

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Current writer/qualification checkpoint:
[2026-09-12 session rotation](session-handoff-2026-09-12.md).
Older counts below are dated diagnostic evidence, not a fresh R3 completion.

Status: `Partially Implemented`. Entry (2026-09-11): R2 handoff, final aggregate and graphics
logs, current/open/validation state, canonical phase/migration contracts and
world-generation/building/art domain guidance read. R2 is Implemented.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R2_01a09102`,
4,453 files, capture and isolated restore PASS. Independent R0 comparison
confirms 3,958 player/source/runtime/HUD/shader preservation files unchanged.

Latest local preservation checkpoint: full explicit Mobile and Forward+
graphical suites each PASS 606 checks with 136 fresh hash-verified files;
3,959 selected R0 files (including project settings) unchanged. Exact attempts,
sampled visual review and remaining backend gates are in
[backend qualification](R3-render-backend-decision.md). No production renderer
transition or R3 completion. The world-asset programme is separately
[Planned after accepted R3](../../asset-pipeline/world-asset-production.md),
without generation or skill creation in this checkpoint.

## Scope, non-goals and recovery

Latest pixel candidate: `WorldPixelProjection` and its unit/GPU helpers now
exist; 209 math/negative checks PASS. Full Mobile/Forward+ spike 338 PASS each;
Compatibility retains 24 receiver failures. Eighteen aligned 32-PPM 1×/2×
candidate frames have exact RGB equality; fractional controls expose drift.
Actual player input/follow retains ground contact. [Scope and exact attempts](R3-render-backend-decision.md).
Production smooth camera/zoom, combined effects and rebase-phase integration
remain unqualified; complete ART-03 remains NOT_RUN, not implicitly closed.

Latest LIGHT-02/03/04 diagnostic: GPU shadow extents at three heights, same-node
offscreen movement and roof visibility/collision/shadow policy now pass on all
three backends. Full spike: Mobile/Forward+ 249 PASS each; Compatibility
249 checks / 24 existing receiver failures. Each run archives 55 hash-verified
files. [Methods, failed attempts and evidence limits](R3-render-backend-decision.md).
The new helper lives only under `game/tests/`; no production renderer or art
path changed. Headless retains explicit `NOT_RUN` for the new pixel cases.

First slice: strict typed config/seed/signed coordinates/address/surface/
connector/tile/chunk state and lifecycle interface, with pure deterministic
conversions separated from Node3D presentation. Stable integers precede local
float conversion. Fail closed on wrong types, nonfinite values, overflow,
unknown versions and excessive sizes. No schema-3 save migration in this slice.

Next slice: an explicitly isolated feature-flagged height/bridge/light render
comparison. Normal startup retains the empty neutral fallback. No production
settlement, resource, NPC, animal or Moosling placement. No player/sprite edits,
automatic renderer promotion, user-save access or external paid generation.

Restore only the explicit R2 snapshot paths into a new external directory;
compare newer changes before any selective live recovery. New R3 files must
be listed in the handoff and cannot be bulk removed blindly.

## Planned tests and evidence boundary

- GEN-02: exact negative floor division, chunk/cell roundtrip and distant
  integer coordinates without float identity loss.
- Config/seed/address negatives, size/counter bounds, deterministic keys and
  independent random domains. Local conversion subtracts origin in integer
  space first and rejects distant/unloaded presentation positions.
- Surface/connector semantic validity, multi-level identity and lifecycle
  cancellation/ready/fallback contracts; these are not full R4 streaming.
- Import, focused tests, aggregate and unchanged clean-world real graphics.
- Separate render comparison covers HEIGHT/LIGHT/ART and measured costs.
  Unexecuted architecture-v2 tests remain NOT_RUN, never implied by a data test.
- Every slice records changed files, source/visual/runtime evidence, retained
  dead-code consumers and affected domain/global documentation.

R3 is not complete until the isolated render spike and documented acceptance
matrix are delivered. R4 generation, persistent mutations and rebasing, then
M0–M8 product work remain separate gates.

## Typed substrate checkpoint

Implemented under `game/scripts/world/`: world_contract.gd, world_seed.gd,
world_generation_config.gd, chunk_coord.gd, world_address.gd,
world_coordinates.gd, surface.gd, surface_connector.gd, tile_descriptor.gd,
world_chunk_state.gd and chunk_manager.gd. Existing WorldRoot owns a config,
origin address and empty lifecycle manager without altering its scene children.
Invalid config retains the fallback; replacing a live lifecycle is rejected.

Hard contract: unsigned-64 decimal seed string, int64 signed chunk fields
bounded to ±(2^40−1), power-of-two 8–64 cells/chunk, dyadic 0.25/0.5/1/2/4 metre
cells, local X/Y radius ≤8,192 cells and bounded ±1,000 metre surface elevation.
Subtract integer origin before local float conversion; domain X/Y/Z maps to
Godot X/Z/Y. Address JSON stores canonical decimal chunk strings. Surface
footprints/column count, tile ownership, explicit connectors and lifecycle
capacity/tokens are checked. This is not full navigation, origin-rebase event
handling, terrain generation, persistence, or a WorldDescriptor catalogue.

Focused `test_world_substrate.gd`: 186 assertions PASS. It exercises negative
boundaries, distant local roundtrip, serialization/type/version/overflow
negatives, independent random domains, canonical semantic insertion order,
multi-level identity, lifecycle cancellation/capacity and preserved fallback.
Initial Unicode-negative probes exposed ASCII-conversion diagnostics; validators
now inspect codepoints directly and reject without engine diagnostics.
Full aggregate PASS: 9 Python / 5,599 Godot assertions, import and Asset Lab
smoke. Real clean-world graphics PASS (31 checks, four
fresh captures) in `artifacts/rebaseline/R3/graphics-es4w4lmc`.

GEN-02 has focused data evidence; GEN-01/03 and full GEN-04/05 remain NOT_RUN
as terrain/rebase/worker tests. Lifecycle tokens are only partial GEN-05 evidence.
Full HEIGHT/LIGHT/ART/PERF acceptance remains open; see diagnostic evidence below.
Dead-code pass: new data interfaces are consumed by focused tests/WorldRoot;
no old content or inventory path was reintroduced or source asset removed.

New post-R4 world-selection request is documentation only, `Planned`:
[canonical contract](../../domains/ui-and-input/world-selection-contract.md).
WorldDescriptor/world catalogue/PixelPlanets/UI runtime are not implemented.

## Binding presentation clarification and diagnostic spike

On 2026-09-11 the user made high-quality 2D pixel-art sprites mandatory for
all visible world objects in isometric spatial 2.5D. Blender models serve as
reference only. The binding 2026-09-20 decision supersedes the former
class-wide real-3D exception: visible Rift-energy tools, magic and effects
follow the 2D sprite/sheet/decal/mask default. Invisible spatial
collision/shadow proxies and logical height/depth remain separate from visible
object art. The 3D spike is an isolated technical reference, not a selectable
production environment. Old renderer-choice wording is Deprecated; simple
diagnostic bakes do not satisfy production pixel art.

Added `tools/bake_render_spike.py`, `game/scripts/world/render_spike.gd`,
`game/scripts/world/spike_sprite.gdshader`, `game/tests/test_render_spike.gd`
and the `spike` suite in `tools/check_graphics.py`. Blender 5.1.1 ran in a fresh
background process, without modifying existing model sources or a user's scene.
`artifacts/render-spike/r3-bake-v02` holds seven diagnostic reference objects,
shared albedo/normal/position/height bounds, pivots, exact file hashes, geometry
and an isolated .blend. v01 remains diagnostic history; inward primitive faces
were corrected before v02 and a convex outward-normal check was added.

Focused headless test: 47 checks PASS. Local Godot graphics test: PASS, 15
fresh evidence files in `artifacts/rebaseline/R3/graphics-tsq7d59g`.
Checks cover synchronized masks/maps, position reprojection, unit normals,
unchanged collision bodies across modes, standing over/under the bridge,
roof hide policy and unchanged domain state. They do not prove continuous
ramp traversal, height-aware interaction, pixel stability or final lighting.
Direct overview-image review found visible alignment and illumination defects
in the 2D path relative to the reference. Visual acceptance is FAIL for this
diagnostic revision, not contradicted by the narrower automated PASS.
Performance, target hardware, multiplayer, export and production art acceptance
remain NOT_RUN. Normal startup is still the empty bootstrap; no new world
object, character asset or user save was activated/modified by this spike.

Follow-up diagnostic capture `artifacts/rebaseline/R3/graphics-kkmmpw2_`
also passes the graphics harness (15 fresh files). The fixture now fixes camera
focus and resets movable light position before each mode: previously camera
follow interpolation and the previous mode's final light position confounded
the A/B images. Alignment now matches in the reviewed overview; strong
triangular lighting/shadow artifacts remain in the 2D path. Visual acceptance
therefore remains FAIL. No production camera or player code changed.

## Backend diagnosis and traversal/pixel regressions

Superseding diagnostic checkpoint: [backend qualification](R3-render-backend-decision.md).
Compatibility's built-in shadow receiver retains vertex-stage quad coordinates;
its same-scene test now correctly FAILs 24 pixel comparisons. An explicit
Forward+/Metal override on Apple M4 passes 118 checks, including 24 fixed
light/height probes, eight continuous player walks and 22 captures. Maximum
averaged RGB-channel error versus the reference is 0.0108933 (limit 16/255).
The reference material's sRGB/Lambert/no-specular settings now match the sprite
contract. No pixel assets, player code or production renderer setting changed.

All eight walks (ramp up/down, bridge over/under in both visual modes) reach
their elevations with zero floor misses over 724 physics samples. Maximum
per-frame step is 0.085581 m. Focused headless test: 71 PASS; it is now in
`tools/check.py`. The snapshot helper now includes the diagnostic bake tool
and explicit v02 package for reproducibility. New backend/driver/adapter
metadata and pixel samples prevent headless success from hiding this GPU error.

R3 remains Partially Implemented. Production backend qualification, complete
height-aware interaction, offscreen/height-variable shadow cases, diagonal
pixel stability, curve and performance gates remain open. All 37 acceptance
IDs remain stable; current backend failure is not a failed player-physics test.

Mobile/Metal independently passes the same 118 graphical checks in
`graphics-46tl_qt9` (23 fresh files, maximum channel error 0.0126362).
Full aggregate after adding the headless spike: 9 Python / 5,670 Godot checks,
import and Asset Lab smoke PASS. Snapshot helper safety tests: six PASS.
The sum is calculated from only the commands actually listed in tools/check.py,
not historical orphan logs. Recounting the immutable R2 snapshot proves 5,413
checks; the earlier typed R3 checkpoint is 5,599. Prior handwritten totals
were 100 too high and are corrected in the handoffs/state/progress records.
No test or raw historical log was removed or altered for this correction.

Checkpoint snapshot (not completed R3):
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R3_backend_checkpoint_01a09102`.
4,526 explicit files captured and isolated restore verified PASS. It includes
the diagnostic bake package and source/check logs, not all graphical attempt
directories; those remain at the named artifact paths above. Independent R0
hash comparison confirms 3,959 selected player/source/runtime/HUD/shader and
project.godot files unchanged. User saves were not opened. Final scoped doc
check: 108 Markdown files, 182 local links, no broken targets, 37 unique IDs.
Dead-code check confirms the spike is consumed only by its explicit test and
test runners; normal app startup has no spike preload. No subagents used.

## Addressed interaction slice

[Interaction contract/evidence](R3-interaction-contract.md): strict
WorldMutationIntent, bounded local WorldInteractionState, real camera picking,
ready-floor resolution and actor visibility ray now feed one atomic diagnostic
mutation. Focused 121 checks PASS; Mobile/Metal graphics 139 checks PASS with
27 fresh files in `graphics-r964n1t2`. Ground/upper objects at the same X/Z
change independently, wrong level/tool/sight reject, replay does not duplicate
the commit. Sprite feedback captures were reviewed. HEIGHT-02 is now scoped
PASS; production mutation persistence, resources, connector reach and M7 are
not implemented by this slice. The empty main world remains unchanged.

Fresh full aggregate: 5,808 Godot / 9 Python checks, import and Asset Lab smoke
PASS; includes 88 headless spike and 121 state checks. Fresh preservation
comparison: 3,959 selected R0 hashes unchanged. Test-only call-site audit finds
no production app, input, save or ENet consumer for the interaction probe.

Scoped documentation check after this slice: 109 Markdown files, 194 local
links, zero missing targets and 37 unique unchanged acceptance IDs. No
subagents used. The later full backend preservation and LIGHT-02/03/04
checkpoints above supersede those initially unexecuted cases. Remaining phase
work is backend cost/full visual qualification, diagonal pixel stability and
curve presentation; R3 is not complete and no M3/M7 feature is inferred.

## Shadow-case recovery checkpoint

The later [curve checkpoint](R3-curve-presentation.md) captures/restores 4,544
files, including the raster work added after this shadow snapshot. Its curve
diagnostic is opt-in and does not activate a new production world renderer.

`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R3_shadow_checkpoint_01a09102`:
4,537 explicit files captured and isolated restore tested PASS. This includes
the new test helper and current source/docs before the final issue/evidence
record updates; named graphical attempt archives remain in project artifacts,
not implicitly in this snapshot. Restore into a new external directory first
and compare newer changes before any selective live recovery. No user saves
were read or copied. Fresh R0 preservation: 3,959 selected hashes unchanged.
Scoped documentation check: 55 Markdown files / 183 local links, zero missing
targets and 37 stable unique acceptance IDs. No subagents used.
