# R4 bounded four-patch composition v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for bounded four-patch composition; contract fixed before source edits. R3/R4 remain
`Partially Implemented`.

## Entry and bounded exit

Writer 01a0966d-7dde-7ca1-b638-84b628e2a39c received coordinator 01a07c34's
fresh sole-writer release after predecessor 01a0965f completed FINAL, completed
Goal, terminal operations and external archival. Separate animation was
completed/idle and never contacted. Application-Shell planning is authorized
baseline. Passive inspection shows prior editor PID7826 and service processes,
no test/generation job. Mandatory bootstrap, current status/issues/logs/FINAL,
world-generation/building/testing and six source contracts/callers read.
Data/ has no conductor. No animation or Shell runtime work.

All 25,950 predecessor source entries and 26 R4 hashes match. Before edits,
206 selective copies verified in external checkpoint
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-four-patch-20260912-182432/`.
source-before.json includes source/art/tools/skills and animation documentation.
Six previous contract documents, source/UIDs and goldens remain frozen.
Recovery is per-file only; no whole-checkout restore or protected user-save access.
Own Goal covers this one slice through independent validation, necessary regression,
caller/preservation audit and synchronized complete FINAL checkpoint. Successor
creation follows Goal completion, outside its criteria. Foreign mutation stops
own work until a renewed coordinator release; animation is never influenced.

## Frozen contract: r4-four-patch-v1

Factory version 1 snapshots via Composition.create. Identity is SHA256 of
`r4-four-patch-v1|` plus composition-v1 identity. `compose(input)` accepts exactly
TWO complete canonical composition-v1 envelopes from that factory. For each,
validate outer contract/version/identity and sources Array length two, call
Composition.compose(supplied.sources) exactly once, and compare the complete
expected envelope using frozen Incidence._exact. Exactly four membership calls,
sixteen cell calls maximum; only supplied addresses. The frozen closed-max border
adapter remains bounded, not a new halo. Wrong shape/type/excess keys/noncanonical
inner arrays/mixed identities/forged observations fail closed with {}.

The two pairs must have distinct pair_keys. Their four full 2x2 leaves have
distinct patch keys and disjoint cells. Using existing WorldAddress integer
coordinates, require leaf minima exactly (x,y), (x+2,y), (x,y+2), (x+2,y+2).
Exactly sixteen cells form one 4x4 square. Since both pairs are already full
4x2/2x4 rectangles, this permits exactly the horizontal and vertical domino
partitions. Reject overlaps, holes, gaps, staggered/diagonal/L/strip tilings.
Never generate an alternative decomposition inside this API.

Output: contract, version, identity, square_key, patch_keys, sources,
interface_edges, points, components. sources contains BOTH complete pair
envelopes sorted by pair_key, without changing any nested source, original
patch_boundary slot or pair context. Input pair order and Dictionary insertion
order are irrelevant; inner arrays must remain canonical. patch_keys is the
lexical unique list of four leaf patch keys. square_key = SHA256(identity + `|`
+ sorted patch_keys joined by `|`), independent of pair decomposition but bound
to precisely this leaf coverage and version, never a global curve/persistence ID.

Shared existing corner/edge records must compare fully; cell-owned segments keep
original owners. interface_edges lists all EIGHT shared existing edges between
the four leaves, lexical unique, independent of the two-pair decomposition.
This includes the already reconciled pair seams and the new inter-pair seam.
No coordinate geometry or new crossing is produced.

points is a separate view sorted by original point key, retaining crossing,
edge_key and lexical unique original segment_keys. Frozen _context reads only
supplied sixteen cell-level envelopes plus WorldAddress validity. Compare both
leaf and pair source slots against the derived slots: coordinates/address must
match; only patch_boundary with supplied neighbor may become regular/equality/
saddle, with exact existing regular endpoint incidence; all other statuses stay.
Missing level or conflicting reference fails closed. Residual domain/patch
boundaries and equality/saddle remain unresolved, never ends or closure.

Components group original LEAF component keys by shared existing endpoint keys.
Pair-derived component keys are deliberately not membership identity inputs,
because their decomposition differs. Each group: key, member_component_keys,
segment_keys, point_keys, cell_keys, context_point_keys; lists lexical unique;
components sorted by key. key = SHA256(identity + `|` + square_key + `|` + sorted
leaf member keys joined by `|`). Context point keys flag any nonregular composed
slot. No new segment/diagonal/equality/saddle resolution, path order, orientation,
closure/termination, geometry or global component identity. Empty sources retain
all source observations and eight interface edges, with empty points/components.

The canonical projection excluding sources is identical across the two legal
pair decompositions; complete sources differ intentionally and remain intact.
Independent tests compare both complete envelopes to separate full goldens and
compare that projection. Only existing WorldAddress/Surface/TileDescriptor and
SurfaceConnector semantics apply; contour membership creates no travel edge.

## Acceptance boundaries and planned validation

Independent complete Python integer/Fraction/SHA256 goldens with member union-find
versus engine stack traversal. Require actual joins for both inter-pair seam axes,
distinct groups, negative/far/all signed domain edges, equality/coincident/empty
observations; decomposition/permutation/reconstruction/random and mutation
isolation; invalid shapes and hostile full envelopes. Run focused checks and
necessary aggregate, then scoped caller/dead-code/preservation and document audit.
Retain failed attempts; never alter older goldens or thresholds to pass.

Full GEN-01/03,TERRAIN-02,ART-03 remain NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
All 37 acceptance rows unchanged; four checker pixels and24 receiver errors remain
deferred without probes/repeats/repair. World art Planned 0/500, Moosling M4.
Shell runtime including Settings remains Planned after accepted R4/M2; M7 peers,
M8 hardware/export. No production renderer/streaming/rebase/save/travel,
entities/resources/inventory/assets/animation. Data tests prove no unsampled
bilinear field, slopes/water/collision/navigation/organic visuals or human approval.

## Validation and preservation

Implemented isolated `r4-four-patch-v1`: exactly two validated composition-v1
pairs containing four full 2x2 leaves in one 4x4 square, max 16 supplied cells.
Both complete pairs and nested sources remain unchanged. Separate point context
and leaf-member equivalence are independent of the two legal pair decompositions;
keys bind exact square coverage, never global curves. Six prior contracts,
implementations and goldens remain frozen.

Focused-2 **1,130/1,130 PASS**, Exit0. Independent Python integer/Fraction/SHA256
and pairwise member union-find produced 26 complete envelopes for 13 positions,
both decompositions. Actual inter-pair N/S and E/W joins, two distinct groups
at a negative region seam, real unresolved equality, coincident/empty records,
far coordinates and actual crossings at all four signed domain boundaries.
All leaf-cell permutations in both partitions, pair/source order, Dictionary
insertion, fresh reconstruction, four chunk sizes, corner extremes, random/query
and caller/factory/result isolation, hostile nested envelopes and invalid tilings.
No natural strict saddle fixture claimed; frozen exhaustive upstream tests remain.

Retained attempt: focused-1 had a GDScript parse error from an inferred Variant
in the new test (local p); explicit Dictionary annotation fixed the test only.
The engine returned Exit0 despite parse failure: log inspection rejected that run.
No assertions executed there, no PASS. Import-1 Exit0; focused-2 completed normally.
No algorithm/terrain/threshold/prior-golden change or unrecorded test retry.

Required aggregate-1 **Exit0, 10,091 Godot /27 Python PASS**, import/Asset Lab
smoke PASS. Frozen hierarchy117, contours228, connectivity364, incidence371,
components608, composition1124; new four-patch1130. No graphical/checker/backend
run, production worker/load/save/rebase, visual/human, multiplayer, hardware/export
or fresh runtime-soak acceptance. Aggregate details/logs retained externally.

Preservation:25,949/25,950 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files, zero deleted. All six prior contracts
and source/goldens byte-identical, authorized animation/skills and Shell planning
preserved. No production consumer: focused test -> FourPatch -> Composition
exactly twice; context reads only supplied 16 levels/address validity. No enlarged
Incidence.assemble, new samples/halo, SurfaceConnector travel or second world model.
No dead-code deletion or protected user-save access. No subagents: bounded module,
independent full numerical oracle and separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-four-patch-20260912-182432/`;
206 verified before copies, source manifests, full oracle outputs, import/focused/
aggregate logs, caller/source review and final hashes. Per-file recovery only.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels / 24 receiver errors stay deferred; world art Planned 0/500,
Moosling M4. Shell runtime including Settings remains Planned after accepted R4/M2;
M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; no unsampled-field/geometry/closure proof.

## Exactly next smallest package

Separately versioned bounded regular-segment adjacency index over exactly ONE
fully validated four-patch-v1 envelope (the same four full 2x2 leaves, max 16 cells).
Define complete source validation, square-bound identity, exact sorted segment/
endpoint/owner references and direct shared-endpoint adjacency before edits.
Preserve the full envelope and all nested observations; index only existing
members/segments/points, never create endpoints or resolve equality/saddles.
Verify both pair decompositions yield the same canonical index while retaining
their full sources. Degree and absent context are observations, never closure,
termination, oriented paths or geometry. Reject forged/dangling/duplicate/mixed
inputs; no arbitrary-region expansion, halo/new samples or production consumer.
Independent complete nonempty/multiple/seam/negative/far/domain goldens,
permutation/reconstruction/isolation/invalid tests, scoped backup, necessary
regression, caller/preservation audit and synchronized FINAL required.
All seven prior contracts/sources/goldens stay frozen. No renderer/R3 graphics,
streaming/save/rebase/travel/assets/entities/inventory/animation or Shell runtime.

Final-verifier attempt1 was safely interrupted: an external audit helper
reloaded a manifest per path. The retained helper was corrected to load once;
no project source/test/golden changed. Parent Exit0 is not verifier PASS.

### Final static checkpoint

37 synchronized documents,420 local links with zero missing targets; all37
acceptance rows unchanged. Six frozen contracts and30 final R4 source/UID/
runner hashes verified; final preservation coverage25,954 entries. Canonical
Application-Shell contract byte-identical and existing phase sections preserved.
All owned operations terminal, no foreign source mutation detected. Implementation,
independent validation, necessary regression, documentation and rotation checkpoint
achieved. Goal closure and then successor bookkeeping follow; no source/test work.

Bounded Goal complete after711s. Exactly one read-only waiting successor
01a0967b-bdfe-7730-87b8-f6fd952efb00 created after Goal closure. All own
operations terminal; no further source edits/tests. Coordinator external archival
must follow the completed FINAL turn before renewed sole-writer release.
