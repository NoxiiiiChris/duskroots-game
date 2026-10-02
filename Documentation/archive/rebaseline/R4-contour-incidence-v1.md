# R4 bounded contour incidence assembly v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for bounded patch observations and incidence. Entry was
recorded as Planned before source edits. R3/R4 remain `Partially Implemented`.

## Entry, source scope and exit fixed before edits

Writer `01a0960f-bf82-78e2-894f-87faa6f57a17` verified predecessor 01a09600's
completed final turn. Coordinator 01a07c34 confirmed its complete Goal, terminal
owned operations, external archival (`archived=true`) and sole writer release.
This writer set its own rotation-scoped Goal. Mandatory bootstrap, latest logs,
issues and world-generation/building/testing domains and actual WorldAddress,
Surface, TileDescriptor, SurfaceConnector and contour callers were read.
Data/ has no conductor. No subagent is needed for this bounded module.

All fourteen predecessor final source hashes match. External pre-edit checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-incidence-20260912-164259/`.
24,237 source/art/tool hashes, 118 verified selective copies, prior logs and
all 37 acceptance rows. Recovery is per reviewed file, never whole checkout.
Protected user saves are never accessed.

Source scope: new `game/scripts/world/terrain_contour_incidence.gd`, new
`game/tests/test_terrain_contour_incidence.gd`, their UIDs and one registration
in `tools/check.py`. Preserve all three frozen v1 sources and independent goldens.
No production consumer, Surface/TileDescriptor/SurfaceConnector mutation,
WorldChunkState attachment, renderer, geometry, traversal, assets or dependency.

Exit: independent nonempty topology/seam/corner/negative/far/extreme vectors,
order/reconstruction/random/mutation isolation and adversarial input tests;
focused checks and necessary aggregate regression; caller/preservation audit;
domain/issues/progress/milestone/validation/global/FINAL synchronization.
Stop at this single independently reviewable data checkpoint. Creation of the
next task is after Goal completion, outside this Goal's completion criteria.

## Frozen assembly contract: r4-incidence-v1

Version 1. Configured factory snapshots the existing connectivity factory and
configuration. Identity = SHA256(`r4-incidence-v1|` + connectivity identity).
`assemble(cells)` accepts only a nonempty Array of existing connectivity-v1
cell envelopes from that exact factory identity. Maximum four unique cells.
Accepted membership is exactly a filled axis-aligned rectangle of width and
height each 1 or 2: singleton, horizontal/vertical adjacent pair, full 2x2.
Reject three cells, L shapes, diagonal-only adjacency, holes, strips of length
3/4, distant cells, duplicates, foreign world/surface/config/version/identity.
This intentionally narrow patch domain can be extended only in a new contract.

Each supplied envelope is checked with exact recursive types/keys/lengths and
values against the existing connectivity API at its validated address. At most
four distinct cell calls; validation never asks for any neighbor outside the
input. Existing closed-boundary sample adapter may use its bounded border API
(at most 65 vertices per boundary lookup). No chunk generation, cache, RNG,
streaming or recursive halo. No custom noise or second world model.
Only frozen expected structure is traversed; malformed excess arrays/keys fail
before traversal. Reject inconsistent shared corner/edge records and duplicate
segment keys; never publish partial output. Return fresh data or `{}`.

Output retains complete unchanged cell envelopes sorted by lexical existing
WorldAddress.key. `cell_keys` uses the same order; patch_key = SHA256(identity
+ `|` + the sorted keys joined with `|`). World token grammar excludes `|`.
Distinct cell-owned segments are retained, lexically sorted by existing key.
Corner and full edge observations are deduplicated by existing source keys and
sorted lexically, including equality corners/coincident edges without segments.
Unresolved cell-level observations carry address, level and exact status, ordered
by lexical address then ascending numeric level.

`points` contains only points referenced by actual regular segments, sorted by
existing source point key. These are strict interior edge crossings in frozen
connectivity-v1; equality/corner contacts cannot become segment endpoints.
Each point retains its unchanged crossing record, edge_key, sorted incident
segment_keys and two context slots (negative-side cell first, positive second).
Shared endpoint references merge; segments never merge or change ownership.

Context is computed from the canonical edge's integer lower endpoint/axis:
horizontal edge touches (x,y-1)/(x,y), vertical (x-1,y)/(x,y). Each slot records
decimal x/y, existing address key if valid, and one of:

- `regular`: supplied cell has a regular segment at this level referencing point;
- `equality_unresolved` or `saddle_unresolved`: supplied cell observes that
  unresolved level, without inferred segment;
- `patch_boundary`: valid addressed cell absent from input, no sample/query;
- `domain_boundary`: cell lies outside the frozen address domain, no address/query.

A supplied cell with no matching level or regular incidence is inconsistent and
fails closed. An unresolved observation anywhere in the patch remains explicit,
even when it touches no regular point. Missing context and global domain bounds
prove neither contour termination nor closure. No closed/open-curve labels,
component/path traversal, orientation, winding or topology repair are emitted.

## Acceptance limits

Linear sample interpolation/incidence does not prove the unsampled bilinear
field, slopes, water, collision/navigation or organic visual quality. No
saddle/equality resolution, production geometry, renderer/streaming/rebase/save
attachment, traversable readiness, routes/content, houses/NPCs/mobs/resources,
inventory or assets. SurfaceConnector represents travel, not contour incidence.

All 37 full acceptance rows stay unchanged: full GEN-01/03, TERRAIN-02 and ART-03
NOT_RUN, HEIGHT-01/LIGHT-01 FAIL. Four R3 checker pixels and 24 Compatibility
receiver errors remain user-deferred; no probe/backend/threshold/repair work.
World art Planned 0/500; Moosling M4; CQ-02–08 and CQ-06 provenance remain open.
Technical data tests do not supply visual/human/multiplayer/hardware/export proof.

## Writer overlap, resumed baseline and retained attempts

The first preservation scan found concurrent separately user-authorized Slime
work. This writer stopped mutations and safely terminated its own aggregate
process and direct child (session 63338, exit 143). No aggregate PASS follows
from that run. All Slime processes/files remained untouched. Coordinator
01a07c34 required read-only waiting, then renewed sole-writer release after the
Slime task's completed FINAL at 1789225630. The separate Application-Shell task
was completed/idle with zero changes/tests/background operations and is outside
this slice. No messages were sent to influence the Slime task.

Resumed process inspection found only the long-existing user editor PID 7826
(started 16:10:08), which remained untouched; no foreign test/capture writer.
Thirteen frozen predecessor source/UID/golden hashes still matched; the
fourteenth, tools/check.py, has exactly the intended single suite line.
Three changed Slime source/tool files and 837 additions were recorded solely
as separately authorized foreign baseline, not this task's work or art approval.
`authorized-foreign-baseline.json` names them; `resumed-source-before.json`
and 69 copied/hashed resumed documents preserve the post-Slime state.

Retained attempts:

- focused-1: 371 checks, one failure. A negative test tried writing a String to
  Godot's typed integer fraction Array; Godot refused the mutation, leaving valid
  input. Corrected the test to insert a wrong integer; no algorithm repair.
- focused-2: 371 checks, zero failures, including every full independent golden.
- aggregate.log: controlled interruption, exit 143, concurrent-writer context;
  not a preservation or aggregate PASS.
- aggregate-2.log: exit 1. All 371 incidence checks passed, but the test's summary
  text failed the runner's exact uppercase completion format. Only the new
  suite's print line was corrected; runner validation was not weakened.
- aggregate-3.log: controlled interruption, exit 143. The separately authorized
  Slime task received another user request after its earlier FINAL and changed
  slime.py. The renewed preservation check detected it; no exclusive aggregate
  or preservation PASS is claimed. Own process/direct child were terminated;
  all further edits, tests and baseline writes paused again.
- Coordinator renewed exclusive release after that new completed FINAL at
  1789226395 and a passive process check (only prior editor PID 7826 remained).
  All R4 source/contract hashes were rechecked; own source change since the first
  resumed baseline was exactly the corrected test summary. New foreign Slime,
  Moosling and skill changes were captured in `resumed-2-source-before.json`
  and `resumed-2-delta.json`, never edited or attributed to R4.
- The pre-freeze Python oracle's distant coordinate was corrected to fit the
  8-cell address domain before test constants were emitted. The resumed-doc
  audit initially used a wrong relative-path base and was corrected; no project
  file was altered by that failed audit expression.

## Independent evidence and interpretation

External `incidence-oracle.py/json` uses Python unbounded integers, Fraction,
SHA256 and the preserved independent height oracle, never Godot output. Nine
complete nonempty envelope goldens cover a 2x2 negative seam, E/W seam, equality,
unresolved neighbor, distant cells and all four signed outer-domain regions.

- Identity: `77c99ddfe8958c3bb6ebaa301a347cacf5925893c40a438b12518ce1726ece35`.
- 2x2 at (-55,-1): `9c991fe3696a5bf3cd9c6e04585180bf196596c1c71faf50418a12f93afce7ab`.
- E/W pair at (-1,-490): `15fcb02f32874765563056bc2764425c3d236b7071e95082c3f856dbc8a683b0`.
- Unresolved-neighbor 2x2 at (26,-99): `6aa7024d5fd737db07583093159de2fc18df947ff558fa2b6244527164bfaa57`.
- Distant 2x2 at (7000000000000,-6999999999948):
  `2797ad17d52c53441aca9383fec602759932bde1ddbbdad16d883c9f91ef228d`.

Nonempty seam patches independently contain two distinct segments and three
points; N/S rational 1/3 and E/W 7/10 stay exact. Nine corners/twelve edges in a
2x2 prove full-record deduplication. The real equal corner and coincident source
interval remain observations, not added segments. A real unresolved equality
neighbor differs from the same omitted neighbor's patch-boundary status.
Every extreme oracle patch has an actual segment crossing the domain boundary;
additional tests include all four exact global corners at 8/16/32/64-cell sizes.

All input permutations, fresh reverse reconstruction, nonempty partition seams,
caller/result/factory snapshot and random-domain isolation pass. Invalid shapes,
duplicate cells/segments, foreign identities/config/world, bad versions/types,
addresses and tampered shared source/endpoint/owner records fail closed.
Saddles are never resolved; exhaustive saddle/equality classification remains
the unchanged connectivity suite's evidence. No naturally occurring strict
saddle assembly fixture is claimed; the independent bounded search found none.
No production worker, loading, persistence, global components or curve proof.

## Next smallest package and rotation

Rotate at this bounded checkpoint; no second slice here. Next: separately
versioned pure connected-component membership over ONE validated incidence-v1
patch (maximum four cells). Define canonical component identities/sorted members,
input bounds, source validation and unresolved/missing-context propagation before
edits. Components group existing segment keys only; no global closure/termination,
curve paths/geometry, saddle/equality resolution, traversal or production claim.
Reject dangling/duplicate/forged incidence and mixed identities. Preserve all
four source contracts/goldens; independently test nonempty multiple/single
components, seams, boundaries, permutations and invalid data. No assets, renderer,
streaming/rebase/save/population or Application-Shell integration.

Successor waits for completed FINAL, complete bounded Goal, terminal owned
operations, coordinator-confirmed external archival and sole writer release,
then sets its own rotation Goal and reads the mandatory bootstrap. Any separate
user work is preserved; a new writer conflict reinstates the read-only gate.

## Final regression and preservation

Completed aggregate-4: exit 0, **7,229 Godot / 27 Python PASS** (28.725 s Python),
import and Asset Lab smoke PASS. The final incidence summary is 371/0, hierarchy
117/0, contours 228/0 and connectivity 364/0. No R3 graphics were executed.
All 25,917 final resumed source/art/tool/skill hashes are unchanged during the
completed regression. Three prior contract documents are byte-identical.
Only tests call TerrainContourIncidence; it adds one isolated connectivity-cell
consumer, no production/WorldRoot/ChunkManager/SurfaceConnector/persistence edge.
No source deletion, user-save access or foreign Slime/Moosling/skill edits.
Initial source deltas remain separated from the legitimate foreign work.
Final hashes/preservation, document links and unchanged 37 acceptance rows are
recorded in preservation-final.json and final-verification.json externally.
The earlier interrupted/failed aggregates remain retained and are not PASS.

Finalization clarification: aggregate-4 and the immediate 25,917-entry unchanged
hash check are time-bound technical evidence. A later independent animation
user turn changed three animation SKILL.md files and added moosling_refine.py;
this writer paused finalization without another test or edit until coordinator
release after completed FINAL at 1789226930. Final current baseline: **25,918
entries**, separately preserved in resumed-3-source-before.json. All **18 tested
R4 source/UID/runner hashes remain identical** to aggregate-4. The exact four
foreign path deltas are in final-foreign-delta.json; no R4-relevant source change,
so no further aggregate was run. Foreign art/skill work is not R4 output or
approval. Final current preservation is separate from the earlier timed run.
