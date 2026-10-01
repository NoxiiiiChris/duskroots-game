# R4 bounded hop-distance layers v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for bounded hop-distance queries; contract fixed before source edits. R3/R4 remain
`Partially Implemented`.

## Entry and scope

Writer 01a0968a-3c60-7751-9346-6065d06eea73 verified predecessor 01a0967b
completed FINAL. Coordinator 01a07c34 confirmed Goal complete, terminal owned
operations, external archival AFTER FINAL and fresh sole-writer release.
Separate animation is completed/idle and never contacted or influenced.
Authorized Application-Shell planning remains baseline; passive process check
shows prior user editor PID7826 and services only. Foreign mutation reinstates
read-only waiting for a fresh coordinator release and preservation reconciliation.
Mandatory bootstrap, latest status/issues/logs/FINAL including Shell, affected
world-generation/building/testing and actual source contracts/callers read.
Data/ has no conductor. No animation work or subagent; bounded single-module
scope uses an independent full numerical oracle and separate reasoning review.

All25,958 predecessor entries and34 R4 hashes match. External checkpoint
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-hop-distance-20260912-185558/`
contains216 verified selective before copies and source/acceptance manifests.
All EIGHT prior contract documents, source/UIDs and goldens are byte-frozen.
Recovery is per-file only; never whole-checkout restore or protected user saves.
Own Goal covers this slice through complete terminal documented checkpoint;
successor creation follows Goal completion outside its fulfillment criteria.
Scope: new terrain_contour_hop_distance.gd and focused test with engine UIDs,
one tools/check.py suite entry and affected canonical documentation.

## Frozen contract: r4-hop-distance-v1

Version1 factory snapshots through Adjacency.create. Factory identity is SHA256
of `r4-hop-distance-v1|` plus adjacency identity. No cache or mutable random stream.
`query(input, start_segment_key, hop_limit)` accepts exactly ONE canonical
adjacency-v1 envelope with its nine exact outer fields. Strict contract/version/
identity match; start must be TYPE_STRING and hop_limit TYPE_INT in0..15
(no bool/float coercion). Then Adjacency.index(input.source) is called exactly
ONCE and the entire supplied envelope compared with the fresh expected source
using frozen Incidence._exact. No extra queries; same four full2x2 leaves,
max16 supplied cells and unchanged upstream bounded closed-max sample adapter.
Missing/extra keys, wrong types, forged/dangling/duplicate/mixed observations,
noncanonical inner array order or foreign generator/world/config fail closed {}.
Dictionary insertion order is irrelevant. Start must be an existing regular
segment key in that validated index. An empty index has no valid start, hence
all queries on it return {}; no invented empty-success identity.

Output exact fields: contract, version, identity, square_key, index_key,
query_key, source, start_segment_key, hop_limit, layers.
source is the ENTIRE fresh validated adjacency envelope, all nested observations
unchanged. square_key and index_key are its unchanged existing references.
query_key = SHA256(identity + `|` + index_key + `|` + start_segment_key + `|`
+ decimal hop_limit). These are index/query-scoped IDs, never global curves or
persistent-world reachability claims. Changing limit or start changes query_key.

layers has exactly hop_limit+1 Arrays: layers[d] is the lexical unique list of
existing segment keys whose MINIMUM direct Shared-Endpoint hop distance from
start within the supplied graph equals integer d. layers[0] is [start] even
when limit=0 or its observed degree=0. Trailing unoccupied layers are empty.
Traverse only existing direct adjacency, once per discovered key; no transitive
edge, chosen path, parent/predecessor, orientation or geometric distance.
Omitted keys may be farther than the limit or unreachable in this supplied
graph; no global conclusion follows. Limits do not imply world coverage.
No new samples, halo, enlarged region, adaptive queries or production attachment.

Canonical projection excluding source agrees across both legal pair decompositions;
complete nested sources remain distinct and unmodified. Input, factory and result
mutations are isolated. Missing/patch/domain/equality/saddle context remains
source observation, never an end, closure or complete contour coverage.

## Validation and unchanged gates

Independent complete Python integer/Fraction/SHA256 source goldens feed a new
all-pairs Floyd-Warshall distance oracle; engine uses breadth-first layers.
Compare full outputs including full source, not only counts. Cover all existing
starts at multiple limits including0/15 in both decompositions; nonempty chains,
multiple groups/unreachable supplied segments, N/S and E/W seams, negative/far,
all four signed domain crossings, real equality, empty/coincident rejection.
Permutation/reconstruction/random/query/factory/caller/result isolation and
hostile nested inputs; focused and exactly one necessary aggregate regression,
caller/dead-code/preservation/link/status and synchronized documentation.
Retain all failed attempts without weakening old contracts/goldens/thresholds.

No WorldAddress/Surface/TileDescriptor/SurfaceConnector change or second world
model. No travel/navigation/collision, unsampled bilinear fields/slopes/water,
geometry, renderer/R3 graphical probe, streaming/rebase/save/production worker,
assets/entities/resources/inventory/animation or Shell runtime. All37 acceptance
rows unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels and24 receiver failures remain deferred. World art Planned
0/500; Moosling M4. All Shell runtime including Settings remains Planned after
accepted R4/M2, multiplayer M7 and hardware/export M8. No visual/human approval,
full GEN/TERRAIN/R4, live peer, target-hardware or release evidence is implied.

## Validation and preservation

Implemented isolated `r4-hop-distance-v1`: one fully validated adjacency
source, max16 supplied cells, an existing regular start and strict integer
limit0..15. Exactly one Adjacency.index reconstruction plus complete frozen
_exact comparison precedes breadth-first traversal. Full source and all context
remain unchanged. Minimum-distance layers are lexical with exact zero-hop and
empty suffix behavior; identity binds index/start/limit. No selected path,
orientation, geometry, closure, global coverage or production attachment.

Focused-1 **6,165/6,165 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall produce350 COMPLETE query outputs
at13 positions/both decompositions, all35 existing starts at limits0/1/2/3/15.
Full source/output/projection hashes and explicit layers agree. N/S and E/W
seams, negative multiple groups, equally distant neighbors, unreachable supplied
groups, real equality, far addresses and all four signed domain crossings;
empty/coincident and empty corners reject invented starts. Every leaf-cell
permutation in both decompositions, pair/source reconstruction, Dictionary order,
four chunk sizes/domain corners, all integer limits0..15, RNG/query and factory/
caller/result isolation; hostile forged/dangling/duplicate/mixed inputs rejected,
including forged unreachable observations at limit0. No natural strict saddle
fixture claimed; existing exhaustive classifiers/goldens remain unchanged.

Exactly one required aggregate-1 **Exit0:17,751 Godot /27 Python PASS**
(29.396s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 all unchanged. Import1 session91554, focused1
session71354 and aggregate1 session99638 are terminal. No background job,
subagent or monitor. No Godot test failure/retry or algorithm/golden repair.
Pre-run static review corrected only the new copied suite label before tests;
a read-only helper lookup used a missing filename then found verify-final.py
via rg. Both details retained in attempts.txt; no old runner rule was weakened.

Preservation:25,957/25,958 existing entries unchanged; only tools/check.py adds
one suite. Four new source/test/UID files, zero deletions. All25,962 final source
entries stayed unchanged across aggregate. All EIGHT prior contract documents,
sources/UIDs and goldens byte-identical; authorized animation/skills and Shell
planning preserved. Only focused tests call HopDistance; one Adjacency.index
validation adds no sample/halo/production consumer. WorldAddress, Surface,
TileDescriptor and SurfaceConnector callers remain existing semantic/data or
diagnostic paths; no second world model, travel or readiness claim.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-hop-distance-20260912-185558/`:
216 verified before copies; source-before/pre-aggregate/source-after-tests
manifests; complete independent oracle JSON/script, import/focused/aggregate logs,
attempts, source-review/caller-audit, runner/documentation diffs and final verifier.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded module with independent full numerical oracle and separate
reasoning review; unrelated domains, animation authoring and MCPs not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred with no graphics/threshold run.
World art Planned0/500; Moosling M4. All Shell runtime including Settings remains
Planned after accepted R4/M2; M7 multiplayer, M8 hardware/export. No assets,
entities/resources/inventory, animation, production worker/load/save/rebase,
unsampled bilinear interior/slopes/water, collision/navigation, organic visual,
human, runtime soak, real peer, target-hardware or export acceptance.

## Exactly next smallest package

Separately versioned bounded two-start minimum-hop layers over exactly ONE
fully validated adjacency-v1 envelope (same four full2x2 leaves, max16 cells).
Exactly two distinct existing regular start keys and strict integer limit0..15.
Before source edits freeze one Adjacency.index(input.source) reconstruction plus
complete _exact comparison, canonical sorted starts, index/query-bound identity,
zero-hop behavior and exact minimum-distance layers. For each returned existing
segment retain ALL equally nearest supplied starts, lexically sorted, without
choosing a path or direction. Both complete sources/decompositions are preserved.
Use only supplied direct adjacency; no new samples/halo/regions, equality/saddle
resolution, geometry, global reachability/closure, navigation or production.
All NINE prior contracts/sources/UIDs/goldens remain byte-identical. Independent
complete goldens with a different distance method; ties, disconnected groups,
zero/max limits, both decompositions, negative/seam/far/domain, permutation,
reconstruction/random/mutation isolation and hostile inputs. Fresh external
baseline, focused and necessary aggregate, caller/preservation/doc checks and
terminal FINAL checkpoint required. No R3 graphics, animation, assets/entities/
inventory, Shell runtime, streaming/rebase/save or full GEN/TERRAIN/R4 acceptance.

## Rotation gate

Close the bounded Goal only after complete static verification and terminal own
operations. Only then create exactly ONE read-only waiting successor, record its
ID, send FINAL and stop. Coordinator archives this task externally AFTER completed
FINAL; never self-archive. Successor verifies FINAL/complete Goal/terminal own
operations/external archival plus fresh sole-writer release before any test,
artifact, hash baseline or mutation. Independent animation task01a09601 is never
contacted or influenced; new user activity requires fresh preservation/gate check.

### Final static checkpoint

37 synchronized documents,434 local links with zero missing targets, all37
acceptance rows unchanged. Eight frozen R4 contract documents and38 final source/
UID/runner hashes verified; final preservation covers25,962 entries with zero
unexpected deltas. Canonical Shell decisions byte-identical, existing phase
sections retained. All owned import/focused/aggregate operations terminal;
no foreign source mutation, background job, subagent or monitor. Prior user
editor PID7826 untouched. Implementation, independent validation, one necessary
regression, caller/preservation audit, documentation and terminal rotation
checkpoint achieved. Goal closure then successor bookkeeping follow; no further
source edits/tests in this task.

Bounded Goal complete after734s. Exactly one read-only waiting successor
01a09699-b430-74d0-b773-de913547709b created AFTER Goal closure. All owned
operations terminal; no further source edits/tests. Coordinator external archival
must follow this writer's completed FINAL before fresh sole-writer release.
