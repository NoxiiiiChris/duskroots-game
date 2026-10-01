# R4 bounded two-start minimum-hop layers v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for bounded two-start queries; contract fixed before source edits. R3/R4 remain
`Partially Implemented`.

## Entry and scope

Writer 01a09699-b430-74d0-b773-de913547709b verified predecessor 01a0968a
completed FINAL. Coordinator 01a07c34 confirmed completed Goal, terminal
operations, external archival AFTER FINAL and fresh sole-writer release.
Separate animation completed/idle, never contacted or influenced. Passive
process inspection found only the known editor PID7826 and services.
Mandatory bootstrap, current status/issues/logs/FINAL including Shell, affected
world-generation/building/testing domains and nine actual source contracts read.
Data/ has no conductor. No animation or Shell runtime work, no subagents.
25,962 predecessor source entries and38 R4 hashes match. External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-20260912-191356/`
contains223 verified before copies and source/acceptance manifests.
All NINE previous R4 contract documents, sources/UIDs and goldens are frozen.
Recovery is per-file only; no whole-checkout restore or protected saves.
Foreign mutation reinstates read-only pending fresh coordinator release.
Own bounded Goal includes this slice, independent validation, regression,
documentation and terminal rotation checkpoint; successor creation is afterwards.

## Frozen contract: r4-two-start-v1

Version1 snapshots via Adjacency.create. Factory identity = SHA256 of
`r4-two-start-v1|` plus adjacency identity. No cache, file access or mutable RNG.
`query(input, start_segment_keys, hop_limit)` requires TYPE_ARRAY with exactly
two different TYPE_STRING keys and TYPE_INT limit0..15 (no coercion).
Require the exact nine adjacency outer fields and strict contract/version/identity.
Call Adjacency.index(input.source) exactly ONCE, then use frozen Incidence._exact
to compare the ENTIRE input with the reconstruction BEFORE traversal. This uses
only the same four full2x2 leaves, max16 supplied cells and frozen closed-max
sample adapter. Both starts must exist as regular segment keys in this index.
An empty or single-segment index has no valid pair; invalid inputs return {}.
Missing/extra fields, wrong types, forged/dangling/duplicate/mixed observations
and noncanonical nested arrays fail closed, also at limit0 and for unreachable
observations. Dictionary insertion and supplied start order are irrelevant.

Output exactly10 fields: contract, version, identity, square_key, index_key,
query_key, source, start_segment_keys, hop_limit, layers. Starts are sorted
lexically and copied. Source is the ENTIRE fresh validated adjacency envelope,
unchanged, with both full pairs, all leaves, context and unresolved observations.
square_key/index_key retain existing values. query_key = SHA256(identity + `|`
+ index_key + `|` + sorted starts joined with `|` + `|` + decimal limit).
Keys are index/query-scoped, never global curve or persistent reachability IDs.

layers contains exactly limit+1 arrays, including empty suffixes. A row has
exactly segment_key and nearest_start_keys. layers[d] contains every existing
segment whose MINIMUM direct Shared-Endpoint hop distance from either supplied
start is d, once, sorted lexically by segment_key. nearest_start_keys contains
ALL supplied starts at that same minimum distance, lexical and unique.
layers[0] contains both starts, each bound only to itself, even at limit0.
Only existing direct adjacency is traversed. Engine independently runs bounded
breadth-first discovery from each start, then combines minimum distances and
all ties; no chosen path, parent, predecessor, orientation or geometry.
Segments beyond the limit or unreachable from both starts are absent, without
any global conclusion. Limit15 does not assert world coverage.

Projection excluding source is identical for both legal pair decompositions;
complete sources intentionally differ and are preserved. Factory/caller/results
are isolated. Missing/patch/domain/equality/saddle context is unchanged source
observation, never an end, closure or complete curve/world coverage.
No extra samples, halo, region expansion, adaptive queries or production consumer.

## Validation and unchanged gates

Independent complete integer/Fraction/SHA256 source goldens and all-pairs
Floyd-Warshall distance matrix built from pairwise endpoint intersections;
compare full output hashes, source hashes and explicit minimum/tie layers.
Both decompositions, all valid start pairs at0/1/2/3/15, ties, separate groups,
negative/seam/far/all signed domain edges, empty/coincident rejection,
permutation/reconstruction/RNG/mutation isolation and hostile inputs.
Focused tests plus exactly one necessary aggregate; caller/dead-code,
preservation, local links, statuses and37 acceptance rows checked.
No natural strict saddle fixture claimed; frozen exhaustive tests preserved.

Full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL. Four checker
pixels and24 receiver errors deferred without probes/repeats/repair.
World art Planned0/500, Moosling M4. All Shell runtime including Settings stays
Planned after accepted R4/M2; M7 multiplayer, M8 hardware/export.
No assets/entities/resources/inventory/animation, production worker/streaming/
load/save/rebase, unsampled bilinear fields/slopes/water, collision/navigation,
organic visuals, human or full GEN/TERRAIN/R4 acceptance.

## Validation and preservation

Implemented isolated `r4-two-start-v1`: exactly two distinct regular starts,
one fully reconstructed/validated adjacency envelope, max16 supplied cells and
strict integer limit0..15. One Adjacency.index call plus frozen full _exact
comparison precedes traversal. Both minimum distances and ALL equal nearest
starts are retained, lexical; full source/context and both decompositions
preserved. No selected path, orientation, geometry, closure or production.

Focused1 and final Focused3 **9,270/9,270 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall generate620 COMPLETE outputs at
13 positions/both decompositions, all62 valid unordered pairs per decomposition
at0/1/2/3/15. Explicit layers/full-output/source/projection hashes agree.
144 tied rows and12 max-limit queries omitting unreachable supplied segments.
N/S and E/W seams, negative multiple groups, equality/coincident/empty, far
addresses and all four signed domain crossings; every leaf permutation in both
partitions, pair/source rebuilding, deep Dictionary order, four chunk sizes/
domain corners, all integer limits0..15, RNG/query and factory/caller/result/
start-array isolation. Hostile forged/dangling/duplicate/mixed inputs fail
closed even at0 or in unreachable observations. Start swap preserves independent full output. Final exact-byte Focused3 took
71.33s (user70.62/sys0.51), below unchanged90s. Focused2 took71.40s.
No natural single-segment or strict saddle fixture claimed; a conditional single-segment assertion is not exercised by the far fixture. Frozen exhaustive classifiers remain unchanged.

Coordinator-authorized aggregate2 **Exit0: 27,021 Godot /27 Python PASS**
(29.403s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 and hop-distance6165 unchanged. Import1 session20396,
focused1 session34398, focused2 session23755, focused3 1500, failed aggregate1 session83105
and aggregate2 80188 terminal. No background job,
subagent or monitor. Aggregate1 Exit1 timed out on the new suite at the unchanged90s runner limit;
no PASS for that attempt. The runner does not persist timeout partial stdout;
the timeout diagnostic and full passing focused1 log remain. Final focused2
removes redundant second queries: swapped inputs directly match independent
complete goldens. All620 goldens/coverage and runner90s preserved; all assertions retained, including the unexecuted single-segment scaffold. No algorithm repair or golden/threshold change.
Coordinator explicitly authorized exactly one justified aggregate retry. Bootstrap combined reads exceeded output budgets; relevant contracts
were reread in portions, large golden literal excluded from later source reads.
Data/ absent. Attempts retained; no failed output or prior log overwritten.

Preservation:25,961/25,962 prior source entries unchanged; only tools/check.py
adds one suite. Four new source/test/UID files, zero deletions. All25,966 source
entries unchanged across final aggregate. All NINE earlier R4 contract documents,
sources/UIDs/goldens byte-identical; authorized animation/skills and Shell baseline
preserved. Only focused tests call TwoStart. Actual WorldAddress/Surface/
TileDescriptor/SurfaceConnector callers remain existing data/diagnostic paths;
no second world model or travel/readiness claim. No old source deletion.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-20260912-191356/`:
223 verified before copies, source-before/pre-aggregate/source-after-tests/
source-current and predecessor/final hashes, acceptance rows, complete oracle
JSON/script, goldens.gd.txt, import/all three focused/both aggregate logs, attempts, source-review/
caller-audit, runner/documentation diffs, changed-docs and final verifier/report.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded single-module work with independent full numerical oracle
and separate reasoning review. Unrelated domains, animation skills and MCPs
were not loaded; actual bootstrap/Shell/world-building/generation/testing and
source contracts/callers supplied the relevant context.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, Moosling M4. ALL Shell runtime including Settings stays
Planned after accepted R4/M2; multiplayer M7, hardware/export M8.
No assets/entities/resources/inventory/animation, production worker/streaming/
load/save/rebase, unsampled bilinear fields/slopes/water, collision/navigation,
organic visuals, human, live peer, target-hardware or full GEN/TERRAIN/R4 acceptance.

## Exactly next smallest package — Planned

Separately versioned bounded summary of ONE completely validated two-start-v1
query envelope: per-layer segment counts split by one nearest supplied start
versus a tie between both starts. Retain the ENTIRE source query unchanged;
summary/query-bound identity, exact limit+1 bins, zero-hop and empty suffixes.
Before source edits define one TwoStart.query reconstruction with its supplied
adjacency/start pair/limit plus frozen full _exact comparison. Count only
existing returned rows; no traversal, new samples, expanded regions, selected
path, geometry, closure, global coverage or production. All TEN contracts,
sources/UIDs/goldens frozen. Independent complete count goldens from the frozen
independent distance oracle, both decompositions, start-swap, ties, limits,
invalid inputs and isolation; focused plus necessary aggregate and full
preservation/caller/documentation/terminal rotation checkpoint. This is Planned;
entry requires predecessor completed FINAL, complete Goal, terminal operations,
external archival AFTER FINAL and a fresh coordinator sole-writer release.

## Rotation gate

Close the bounded Goal after final static verification and terminal own
operations. Then create exactly ONE read-only waiting successor, record its ID,
send FINAL and stop. Coordinator must externally archive AFTER completed FINAL;
never self-archive. Successor verifies completed FINAL/Goal/terminal operations,
external archival and fresh sole-writer release before tests/artifacts/hash
baselines/mutations. Separate animation01a09601 is never contacted/influenced;
renewed user activity requires fresh gate and preservation reconciliation.

### Final static checkpoint

38 synchronized documents,463 local links,zero missing targets; all37 acceptance
rows unchanged. Nine frozen R4 contract documents and42 final R4 source/UID/
runner hashes verified. All25,966 source entries unchanged across final aggregate,
zero unexpected deltas. Shell decisions byte-identical and phase sections
preserved. New UIDs unique. Final source/test review and caller audit complete.
Aggregate1 Exit1 timeout retained; coordinator-authorized Aggregate2 Exit0,
27,021 Godot/27 Python PASS; final Focused3 9,270 PASS in71.33s.
All owned import/focused/aggregate operations terminal, no background job,
subagent or monitor. Known user editor PID7826 untouched; no foreign mutation.
Implementation, independent validation, authorized regression/retry, documentation
and full terminal rotation checkpoint achieved. Goal closure then successor
bookkeeping follow; no further source edits or tests in this task.

Bounded Goal complete after1293s. Exactly one read-only waiting successor
01a096b2-5316-7de3-99fd-f21e42601717 created AFTER Goal closure. All own
operations terminal; no further source edits/tests. External archival by
coordinator must follow this writer's completed FINAL before fresh release.
