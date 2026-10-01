# R4 bounded two-start layer counts v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for the bounded summary; contract fixed before source edits. R3/R4 remain
`Partially Implemented`.

## Entry, scope and bounded exit

Writer 01a096b2-5316-7de3-99fd-f21e42601717 observed predecessor 01a09699
completed FINAL. Coordinator 01a07c34's final binding release confirms predecessor
completion/external archival and sole writer, animation idle and no relevant
background operation. Earlier two truncated coordinator messages are ignored.
Fresh source comparison:25,966 entries and42 R4 hashes match. Passive process
inspection shows known editor PID7826 and services only. No animation contact.
All TEN previous R4 documents, algorithms, sources/UIDs and goldens are frozen.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-counts-20260912-194101/`,
228 verified before copies, source manifest, predecessor hashes and37 acceptance
rows. Individual-file recovery only; no protected saves or whole-checkout restore.
Foreign mutation reinstates read-only pending fresh coordinator release.
Own bounded Goal includes implementation, independent validation, one necessary
aggregate, documentation and terminal rotation checkpoint; successor creation
follows Goal completion outside its criteria. No subagents for this narrow module.

## Frozen contract: r4-two-start-counts-v1

Version1 factory snapshots via TwoStart.create. Factory identity is SHA256 of
`r4-two-start-counts-v1|` plus the frozen TwoStart factory identity.
`summarize(input)` accepts exactly ONE complete canonical two-start-v1 envelope
with its TEN exact fields. Require strict contract/version/identity, then call
`TwoStart.query(input.source,input.start_segment_keys,input.hop_limit)` exactly
ONCE. Compare the ENTIRE supplied query with that reconstruction using frozen
Incidence._exact BEFORE counting. Wrong types, excess/missing keys, forged or
noncanonical nested observations, starts, limits, query keys or layers fail
closed with `{}`. This includes zero-hop and unreachable source observations.
Dictionary insertion order is irrelevant; canonical source start order is not
normalized. A start swap is accepted only through upstream TwoStart.query,
which already produces the identical lexical canonical query.

Output exactly ELEVEN fields: contract, version, identity, square_key, index_key,
query_key, summary_key, source, start_segment_keys, hop_limit, bins.
source is the ENTIRE fresh validated TwoStart query, unchanged. Existing square,
index, query keys and lexical supplied start keys retain their meaning.
summary_key = SHA256(identity + `|` + source.query_key). No global/persistent ID.

bins has exactly source.hop_limit+1 entries, including empty suffixes. Bin index
d is the existing integer hop distance; each bin has exactly single_start_counts
and tie_count. single_start_counts has exactly two lexical rows, each with
start_segment_key (one of the two supplied starts) and count (nonnegative int).
Count a source.layers[d] row in exactly that start's count when its nearest list
has one key; otherwise count it once in tie_count when both starts are nearest.
Every existing row contributes exactly once; total of both singles plus ties
equals that source layer's length. Zero-hop is counts1,1 and tie0. Empty suffix
bins have counts0,0 and tie0. No percentage, weighting or cumulative count.

Only existing validated result rows are counted. No additional traversal, query,
sample, halo, region, geometry, path choice, orientation, closure or production.
Upstream validation retains four full2x2 leaves/max16 cells, both full pairs and
eight leaf seams with unchanged frozen closed-max adapter and unresolved context.
Projection excluding source is identical across both legal decompositions;
full nested sources differ intentionally and remain intact. Results, caller and
factory are isolated; no mutable RNG/cache or file access in the algorithm.

## Planned validation and retained gates

Independent complete count outputs from the frozen independent integer/Fraction/
SHA256 and Floyd-Warshall query oracle; no engine-produced expected results.
Both decompositions, start swap, ties, separate/unreachable groups, all13 source
positions,0/15 and empty suffixes; negative/seam/far/domain cases; sums, permutation,
reconstruction, RNG/mutation isolation and strict invalid inputs. Measure focused
runtime before exactly one necessary aggregate with unchanged90s per-suite limit.
Retain every failed attempt. Runner problems require coordinator clarification.

All37 acceptance rows unchanged. Full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN;
HEIGHT-01/LIGHT-01 FAIL. Four checker pixels/24 receiver failures deferred without
probe, repeat, threshold experiment or repair. World art Planned0/500, Moosling M4.
ALL Shell runtime including Settings Planned after accepted R4/M2; M7 multiplayer,
M8 hardware/export. No assets/entities/resources/inventory/animation, persistence,
streaming/rebase, unsampled bilinear fields/slopes/water, collision/navigation,
visual/human/full GEN/TERRAIN/R4 acceptance. Shell decisions and phase sections
remain preserved. Current bootstrap/world/building/testing/source contracts read;
unrelated art/animation/MCP domains not loaded.

## Focused evidence

Import1 Exit0 (session16674). Focused1 Exit0 (session19126):21,842 checks,
0 failures; real46.52s/user45.90s/sys0.43s, under unchanged90s runner limit.
620 complete independent count goldens from frozen full Floyd-Warshall query
outputs,13positions/both decompositions,144 tied rows and12 maxlimit queries
omitting unreachable supplied segments. Every integer limit0..15; all24 cell
orders on every leaf in both partitions are coupled into48 reconstructions,
not a Cartesian product. Full-source hashes, projection, counts, sums, zero-hop,
empty suffixes, start swap/fresh rebuilding, RNG and caller/result/factory
isolation; invalid query/source/layer/start/limit/identity and genuinely
unreachable altered observations reject. Natural strict saddle or single-segment
fixtures are not claimed. Old exhaustive classifiers remain unchanged.
Independent second reasoning/source review confirms one query and full exact
comparison before counting; only the focused test consumes Counts.
Aggregate1 Exit0:48,863 Godot/27 Python PASS (29.302s Python,394.61s whole run),
import and Asset Lab smoke PASS; session57630 terminal. Exactly one aggregate,
no own failed test or retry.

## Exactly next package — Planned by coordinator

The contour-statistics chain ends after Counts; no further count/histogram,
ranking, path or graph-query microslice is authorized. Coordinator 01a07c34
explicitly selects the next existing R4 core: a bounded semantic MacroRegion-v1
contract, in exactly one fresh read-only waiting task titled
“Duskroots R4 – begrenzter semantischer Makroregionenvertrag”.
After external archival AFTER completed FINAL and fresh sole-writer release,
read current WorldSeed/config/WorldAddress/ChunkCoord/random-domain/hierarchy-v1
contracts and callers. Before source changes define a separately versioned pure,
typed, deterministic mapping from stable integer addresses/chunk coordinates to
a bounded MacroRegionDescriptor and stable identity using the existing hierarchy.
If region size or identity semantics are not unambiguous, document a bounded
contract/ADR decision and ask the coordinator; never invent values.
No biome/resource/route/settlement/rift/contour geometry/tile/streaming/save/rebase/
renderer/asset/production work. Freeze all ELEVEN R4 contracts including Counts.
Validate negatives, limits, chunk sizes, seed/config/generator versions, order,
random-domain isolation and invalid input; focused/necessary aggregate plus
preservation/caller/dead-code/docs and terminal rotation checkpoint. No new Goal
before the gate. No R3 graphics or Shell runtime. This next package is Planned.

## Full checkpoint evidence

Implemented isolated `r4-two-start-counts-v1`: one complete canonical
TwoStart query is reconstructed exactly once and fully compared with frozen
Incidence._exact before counting. Each supplied hoplayer has two lexical
start-bound integer single counts and one tie count. Each existing row counts
once; zero-hop1/1/0 and empty suffix0/0/0. Entire source query and existing
keys preserved, query-bound summary identity. Max16 existing cells, no new
traversal/graph/region or production. All TEN earlier contracts/sources/UIDs/
goldens byte-identical; source algorithms and all earlier assertions unchanged.

Import1 session16674 Exit0. Focused1 session19126 **21,842/21,842 PASS**, Exit0,
real46.52s/user45.90s/sys0.43s, measured before regression under unchanged90s.
Aggregate1 session57630 **Exit0:48,863 Godot /27 Python PASS** (29.302s Python,
394.61s whole run); import and Asset Lab smoke PASS. Exactly one necessary
aggregate, no retry or failed own test. Earlier TwoStart aggregate1 timeout and
coordinator-authorized aggregate2 remain preserved historical evidence.
Frozen hierarchy117/contours228/connectivity364/incidence371/components608/
composition1124/four-patch1130/adjacency1495/hop-distance6165/two-start9270 unchanged.

Independent Python Counter over frozen complete integer/Fraction/SHA256 plus
Floyd-Warshall query outputs produces620 COMPLETE summary outputs; no engine
result is used as its own oracle.13positions/both decompositions, all62 valid
unordered pairs per decomposition at0/1/2/3/15,144 tied rows and12 maxlimit queries
omitting unreachable supplied segments. Full source/output/projection hashes,
explicit bins, integer counts/sums/zero-hop/empty suffixes agree. Negative,
N/S and E/W seams, far and all signed domain boundaries, equality/coincident/
empty inputs; all16 integer limits, start swap through upstream query, deep
Dictionary order, fresh reconstruction and RNG/factory/caller/result isolation.
All24 cell orders on each of4leaves in both partitions are coupled into48
reconstructions, not an exhaustive Cartesian product. Hostile outer/nested/query/
start/limit/layer/identity/type, dangling/duplicate/forged/mixed observations,
and genuinely unreachable modified observations reject. No natural single-
segment or strict-saddle fixture claimed; previous classifiers remain frozen.

Preservation:25,965/25,966 prior source entries unchanged; tools/check.py only
adds one suite. Four new source/test/UID files, zero deletions. All25,970 source
entries unchanged across aggregate. All TEN old R4 contract documents and
algorithms/UIDs/goldens preserved,46 final R4 source/UID/runner hashes.
Shell decisions and existing phase sections unchanged; animation/skills,
quality_v5/body-rift/HQ-v3/input/physics/camera and protected saves preserved.
Source/caller review: only focused test calls Counts; one TwoStart.query plus
full exact comparison before bounded counting; no production edge. No old
source deletion or new dependency. WorldAddress/Surface/TileDescriptor/
SurfaceConnector semantics remain unchanged; contour counts grant no travel.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-counts-20260912-194101/`:
228 verified before copies; source-before/pre-aggregate-source/source-after-tests/
source-current, predecessor/final hashes, acceptance rows, counts-oracle.py/json,
goldens.gd.txt, import1/focused1/aggregate1 logs/results, caller-audit/source-review,
runner/documentation diffs, changed-docs, final verifier/report and successor prompt.
Recovery is individual-file only, never whole-checkout restore or user-save access.

Context: actual bootstrap/AI/rebaseline/matrix/status/issues/latest FINAL/Shell,
world-generation/building/testing and all frozen source contracts/callers read.
Initial combined outputs exceeded budgets; relevant contracts subsequently read
in portions; large goldens inspected as structured data. Data/ absent. No
subagents: narrow module, independent full numerical oracle and separate reasoning
review. Unrelated art/animation authoring/MCP domains not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, MooslingM4. ALL Shell runtime including Settings Planned
after accepted R4/M2; multiplayerM7, hardware/exportM8. No assets/entities/
resources/inventory/animation, production generation/worker/streaming/load/save/
rebase, unsampled bilinear fields/slopes/water, collision/navigation, organic
visuals, human, live peer, hardware/export or full GEN/TERRAIN/R4 acceptance.

All own import/focused/aggregate operations terminal; no background job,
subagent or monitor. Final static verification and Goal closure precede exactly
one read-only waiting successor and external archival AFTER completed FINAL.
Coordinator explicitly ends contour-statistics microslices after Counts;
next is the bounded semantic MacroRegion-v1 contract, never an invented size
or identity and never a new graph/region-expansion/production package.

### Final static checkpoint

38 synchronized documents,471 local links,zero missing targets;37 acceptance
rows unchanged. TEN frozen R4 contract documents and46 final source/UID/runner
hashes verified. All25,970 source entries unchanged across aggregate, no
unexpected delta or deleted file. New UIDs unique. Shell decisions byte-identical
and phase sections preserved. Focused21,842 PASS in46.52s; sole Aggregate1
Exit0:48,863 Godot/27 Python PASS. All own operations terminal; no subagent,
background job or monitor. Known user editor PID7826 untouched.
Implementation, independent validation, necessary regression, documentation
and full terminal checkpoint achieved. Close Goal, then perform only successor
bookkeeping and FINAL; no further source edits or tests in this task.

### Goal closure and sole waiting successor

Bounded Goal complete after818s (about14minutes), all implementation/validation/
documentation/terminal-checkpoint criteria achieved. AFTER Goal completion,
exactly ONE read-only waiting successor created:
`01a096c2-ab19-7182-b6ab-b144b1485c2a`,
“Duskroots R4 – begrenzter semantischer Makroregionenvertrag”, saved Farming local.
Its prompt freezes all11R4 contracts, ends contour-statistics microslices,
requires coordinator clarification for ambiguous macro size/identity, and
forbids Goal/tests/artifacts/hash-baselines/mutations before completed predecessor
FINAL, terminal Goal/operations, external archival AFTER FINAL and fresh release.
Coordinator must archive this writer externally AFTER completed FINAL; never
self-archive. No further source edits/tests. All own operations terminal.
