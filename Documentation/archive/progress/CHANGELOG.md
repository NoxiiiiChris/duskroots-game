# Changelog

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

## 2026-09-12 — Entity/Mob and visible-progress architecture rebaseline

Added the canonical Entity domain; fixed PlayerEntity element/colour authority;
bound friendly Moosling to M4 and hostile Slime to M6; accepted their existing
visual packages without claiming runtime integration; replaced per-contract
aggregate testing with 15/45-minute risk-based gates; made R4 one visible slice;
and added efficient single-writer rotation plus an 8–10-session plan-health audit.
No gameplay source, active asset or save was changed.

## 2026-09-12 — Request Envelope v1 completed bounded checkpoint

Isolated immutable typed Envelope exact5/7/4 preserves the complete Ledger and
generator snapshots and emits only started tickets in lexical order. Canonical
seed/config/world/generator/ticket/coordinate binding and full-field reconstruction;
no new generation execution or worker/production/save effect. Private local Ledger
validation explicitly accepted: immediate-step semantics, not historical origin,
wire deserialization, authenticity or authority. Public bootstrap/Epoch1 comparison;
full test replays require complete input histories. Synthetic epochs prove only
local validity. Freeze17 leaves every earlier contract/source/test/UID/golden intact.

Oracle1 PASS46 chains/258 full snapshots/638 requests+2synthetic epoch fixtures.
Import1 session30134 Exit0/3.464s. Focused1 terminal Exit0/0.542s was compile FAIL;
93/0 partial count is NOT PASS. Original source/log preserved. Coordinator approved
ONLY one Dictionary annotation and Focused2: session59778 Exit0,5,922/0 PASS7.541s.
Audit1 session78758 Exit1 was external helper false positive: direct-call scan
missed sort_custom(_ticket_before). Original verifier/tooltrace retained; no
redirected Audit1 log existed, exported excerpt is explicitly a tooltrace excerpt.
Coordinator approved ONLY callable-reference counting plus Audit2, Exit0/3.575s.
No source/test/UID/runner/golden repair for this audit. Actual pre-aggregate hashes
and verifier PASS were written BEFORE runUTC20:08:25. No unconditional continuation
after failed audit, no fabricated pre-run evidence or unauthorized retry.

Exactly ONE Aggregate1 session82313 Exit0: **136,420 Godot /27 Python PASS**,
29.393s Python/430.585s whole run; import/Asset Lab smoke PASS.
New Envelope5,922/0 and frozen Ledger6,840/0 included;90s/Suite unchanged.
Source unchanged since Focused2 and throughout aggregate.25,998 current entries;
25,993/25,994 old entries unchanged, only runner+1 suite and4 new source/test/UIDs,
zero deletions.74 tracked R4 hashes=73 source/test/UID plus separately audited runner.
17 frozen contracts,69 old algorithm/source/test/UID hashes,37 acceptance rows
and Shell decisions/eight phase suffixes preserved. No production caller or
proven dead code removed. WORLD-008 and all earlier failures stay open/retained.

R3/R4 remain partial; HEIGHT-01/LIGHT-01 FAIL, fullGEN-01/03,TERRAIN-02,ART-03
NOT_RUN. Checker4/receiver24 deferred; world art Planned0/500,MooslingM4.
All Shell runtime after acceptedR4/M2, multiplayerM7,hardware/exportM8.
No R3 graphics/animation/asset/physics/input/camera/Save work. Aggregate and static
PASS do not establish visual/traversal/streaming/save/multiplayer/hardware/export
or human acceptance. Per-file recovery only against newer legitimate work.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-envelope-v1-20260912-215509/`.

Coordinator changed the next package after Goalclosure and BEFORE successor
creation in response to the user request for visible progress. The isolated
Result-Batch micro-successor is superseded; NONE was created. Exactly one next
read-only task: Duskroots R4 – sichtbarer Welt-Vertical-Slice. Plan the coherent
Seed/Config/Envelope -> bounded synchronous generation -> validated results ->
existing ChunkManager admission/lifecycle -> WorldRoot -> visible deterministic
terrain -> player starts on a loaded area. Necessary data contracts are internal
parts of this one slice, not further one-contract session endpoints. First
read-only Decision Point BEFORE Goal/files/tests: exact runtime/fail-closed
admission/budgets/threading/render bridge/spawn-readiness/tests/performance/rollback.
Freeze18; no inventory/houses/NPCs/mobs/assets/save/multiplayer/Shell-menu/WORLD-008
incidental fix or R3 overtesting. External archival AFTER completed FINAL and
fresh release remain prerequisites. This writer performs no runtime integration.
[Complete contract and retained attempts](../rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Request Envelope v1 focused checkpoint

Exact5/7/4 Envelope/generator/request schema; immutable copies, canonical uint64
seed, complete unchanged Ledger, started-only lexical rows and request SHA256.
Public generator identity reconstruction only; no new generation execution.
Accepted private LOCAL Ledger-step validation, no history/authenticity/wire claim.
Independent oracle46 chains/258 complete snapshots/638 requests+2synthetic epochs.
Import1 Exit0/3.464s. Focused1 Exit0/0.542s was FAIL due to source Variant-inference
compile error;93/0 partial count is not PASS. Original source/log retained.
Coordinator authorized exact one-line Dictionary annotation and only Focused2:
5,922 checks/0 failures,Exit0/7.541s. No golden change or unauthorized retry.
True preflight/pre-import/pre-focus/pre-focus2 manifests retained outside game.
Fresh preservation25,998 source entries,17 frozen contracts,69 old source hashes;
only old runner+1 suite and4 new source/test/UIDs.37 acceptance rows and Shell
preserved. WORLD-008 remains open; no R3 graphics/animation/runtime/save impact.
Aggregate NOT_RUN pending separately successful terminal pre-Aggregate audit.
Goal active through terminal checkpoint; no FINAL or Goalcompletion claimed here.
[Contract and retained attempts](../rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 completed

Ledger-v1 pure data implementation and bounded local reconstruction PASS.
Focused1 6,840/0 in5.155s; exactly Aggregate1 Exit0:130,498 Godot/27Python PASS,
29.296s Python/420.829s entire run;90s/Suite unchanged.29 complete independent
chains/241 steps plus2 synthetic epoch fixtures. No Godot failure/retry.
All16 old contracts and old algorithms/goldens/UIDs unchanged; only runner+1
and4 new source/test/UIDs.37 acceptance rows/Shell/animation preserved.
Oracle1 coverage FAIL plus authorized one-fixture Oracle2 PASS, and preparatory
runner-hash audit FAIL plus honest during-aggregate checkpoint are retained;
no pre-aggregate manifest claimed. No runtime/authority/persistence integration.
WORLD-008 and R3 deferral remain open. Next only coordinator-selected request
Envelope-v1 after this terminal Goal checkpoint and external single-writer gates.
[Complete contract, attempts and evidence](../rebaseline/R4-chunk-request-ledger-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 focused checkpoint

Pure typed12-field bootstrap/advance with stable kept tickets, epochs1..2147483647,
current declarative events and one nonrecursive previous checkpoint. Full public
reconstruction of both Streaming sources and current partitions; accepted LOCAL
provenance boundary, no authenticity/history replay/wire/save/authority claim.
Active subset requests, max_live_chunks bound; started-only jobs_per_frame.
29 independent full Integer/SHA256 chains,241 steps plus2 synthetic epoch fixtures.
Import1 session91510 Exit0/3.241s; Focused1 session49464 Exit0:
6,840 checks/0 failures in5.155s. Exactly Aggregate1 session35685 now pending;
unchanged90s/Suite. No Godot failure or retry. Oracle1 Exit1 (missing resolved_evicted
coverage) retained; coordinator allowed only Teleport resident(0,0)->(1,0) and
Oracle2. Oracle2 PASS:8 prior-active -> resident/resolved/evict cases, all counters
positive. Original oracle/goldens/error and exact correction retained externally.
All16 earlier R4 contracts/sources/UIDs/goldens frozen; only old source change is
runner+1 suite and4 new source/test/UIDs. WORLD-008 remains open and untouched.
37 acceptance rows/R3 deferral/animation/Shell/production/save boundaries unchanged.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
No aggregate result, FINAL or Goalcompletion is claimed in this focused entry.
[Contract](../rebaseline/R4-chunk-request-ledger-v1.md).

## 2026-09-12 — Request Transition Plan v1 completed bounded checkpoint

Implemented pure non-chainable10-field comparison over one validated Batch and
one current StreamingPlan. Equal world/config identity AND full typstrict config;
resolved/keep/cancel lexical, new/deferred by current-center numeric Batch priority.
Only new requests consume jobs_per_frame; no global in-flight-capacity claim.
Both complete sources retained, fully reconstructed through public APIs;
invalid sources/partitions/provenance fail closed and deep isolation is tested.
299 independent complete Integer/SHA256 fixtures:294 valid/5 incompatible.
Coverage includes104 keep+new-over-budget cases,76 resolved-but-evicted cases,
38 resolved-outside-required retained cases,5 cases with all3 old partitions,
all jobs1..8 and domain extremes. No worker/queue/token/real cancellation effect.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
**9,402 checks/0 failures in9.980s**. Exactly ONE necessary Aggregate1 session72408
Exit0: **123,658 Godot/27 Python PASS**, 29.230s Python/415.539s whole run.
Import and Asset Lab smoke PASS; unchanged90s/Suite. No failed own run or retry.

All15 earlier R4 contracts/algorithms/sources/UIDs/goldens unchanged. Only existing
source change is runner+1 suite;4 new source/test/UID files, zero deletions or
production consumers/dependencies.25,985/25,986 old source entries unchanged;
25,990 current entries/66 R4 hashes. Shell decisions/eight phase suffixes and
legitimate user work preserved. WORLD-008 stays open; old Batch/Streaming/
MacroRegion failed-attempt histories remain frozen and are not reinterpreted.
37 acceptance rows unchanged; R3/R4 partial, HEIGHT-01/LIGHT-01 FAIL;
fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred. No R3 graphics,
animation/Shell runtime/content/generation/production/save access. Art Planned0/500,
MooslingM4; all Shell runtime after acceptedR4/M2, multiplayerM7/hardware-exportM8.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-transition-plan-v1-20260912-211444/`.
Next only coordinator-selected immutable Chunk-Request-Ledger v1 in ONE read-only
waiting successor after this Goal complete; external archival AFTER completed
FINAL and fresh sole-writer release required before its work. No ledger code here.
[Exact contract/evidence](../rebaseline/R4-chunk-request-transition-plan-v1.md).


## 2026-09-12 — Request Transition Plan focused checkpoint

Pure non-chainable10-field comparison over a fully validated Batch and current
StreamingPlan; same world/config identity AND full typstrict config equality.
Old selected partitions resolved/keep/cancel lexical; new/deferred follow current
center numeric priority, new-only jobs_per_frame budget. Full unchanged snapshots,
public source reconstruction, deep isolation; no ongoing ledger or runtime effect.
299 complete independent Integer/SHA256 fixtures:294 valid/5 incompatible.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
9,402 checks/0 failures in9.980s. No retry or failed attempt. Exactly one necessary
Aggregate1 session72408 running with unchanged90s/Suite; no result claimed yet.
All15 old contracts and old sources/UIDs/goldens unchanged; only runner+1 suite
and4 new source/test/UID files. WORLD-008 remains open and unmodified.37 acceptance
rows and R3/animation/Shell/production/save boundaries unchanged.
[Exact contract/evidence](../rebaseline/R4-chunk-request-transition-plan-v1.md).


## 2026-09-12 — Request Batch Plan v1 completed bounded checkpoint

Implemented pure typed6-field request partition over one fully validated
StreamingPlan, full12-field source snapshot and public source reconstruction.
Priority ascending Chebyshev/Manhattan/numeric x/y; selected bounded by existing
jobs_per_frame, deferred complete. No scheduling, admission or production edge.
319 independent complete fixtures:316 valid Integer/SHA256 source/batch goldens
and3 negative Config integer-cell inputs. Import1 session85857 Exit0/3.245s;
Focused3 session96648 Exit0: **11,977 checks/0 failures in2.435s**.
Exactly ONE necessary Aggregate1 session49741 Exit0: **114,256 Godot/27 Python
PASS**, 29.241s Python, 405.546s whole run. Import/Asset Lab smoke PASS;
unchanged90s per-suite limit. No additional runtime run after this checkpoint.

Retained failures: Focused1 session96489 Exit1:11,977 checks/5 failures/2.419s.
Three new integer-cell fixtures were wrongly classified valid; two typed-array
fault injections failed before mutation, emitting engine errors and two FAILs.
Authorized Diagnostic2 Exit0/0.193s proves Config rejects INT1/2/4 but accepts
FLOAT1.0/2.0/4.0. Exactly authorized correction changed only those3 new expected
results to rejection and2 test injections to whole untyped[1] arrays; all316
valid complete goldens unchanged. New production source unchanged since Import1.
WORLD-008 is an open separate Config-contract finding with correction Planned;
no old Config/contract/identity/golden or previous acceptance was changed.

All14 earlier R4 contracts/algorithms/sources/UIDs/goldens frozen. Only old-source
change: runner+1 suite;4 new source/test/UID files; no deletion/dependency/production
consumer.25,981/25,982 old source entries unchanged;25,986 current entries and
62 R4 hashes. Shell decisions/eight phase suffixes and legitimate user work
preserved. R3/R4 partial;37 acceptance rows unchanged. Checker4/receiver24 deferred,
HEIGHT-01/LIGHT-01 FAIL; fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN. No R3 graphics,
animation, Shell runtime, terrain/content, generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-batch-plan-v1-20260912-205720/`.
Next only coordinator-selected pure Chunk-Request-Transitionplan v1 in one
read-only successor after Goal closure and completed FINAL, terminal operations,
external archival AFTER FINAL and fresh sole-writer release. No transition code here.
[Exact contract/evidence](../rebaseline/R4-chunk-request-batch-plan-v1.md).



## 2026-09-12 — Request Batch Plan focused checkpoint

Six-field typed pure Batch over exactly one validated StreamingPlan, full source
provenance and public reconstruction; numeric Chebyshev/Manhattan/x/y ordering
and exact bounded selected/deferred partition. No scheduling or runtime hookup.
319 complete independent fixtures:316 valid full source/batch Integer/SHA256
goldens,3 negative integer-cell Config regressions. Import1 session85857 Exit0
3.245s; Focused1 session96489 Exit1,11,977 checks/5 failures in2.419s retained.
Authorized Diagnostic2 Exit0/0.193s confirms existing integer-cell rejection.
Only3 new expectations reclassified negative and2 test injections replaced with
whole untyped lists;316 valid goldens and new production source unchanged.
Authorized Focused3 session96648 Exit0:11,977 checks/0 failures in2.435s.
One necessary aggregate pending, unchanged90s/Suite. WORLD-008 is recorded for
separate future correction, not fixed. All14 old contracts frozen; all37
acceptance rows and R3/animation/Shell/production/save boundaries unchanged.
[Exact contract/evidence](../rebaseline/R4-chunk-request-batch-plan-v1.md).


## 2026-09-12 — Chunk-Streaming Target Plan v1 completed bounded checkpoint

Implemented pure typed deterministic target sets from validated config/world/
center/residents, exact12-field provenance, Chebyshev clipping/hysteresis and
strict resident plus retain-union-required capacity. Full reconstruction validates
all derived lists and hashes; caller/output/factory snapshots are isolated.
473 complete independent Integer/SHA256 goldens (449 valid/24 rejected).
Import1 session96727 Exit0/3.273s; Focused3 session32877 Exit0:
**29,478 checks/0 failures in1.213s**. Exactly one necessary Aggregate1
session70048 Exit0: **102,279 Godot/27 Python PASS**, 29.422s Python,
403.154s entire run, import and Asset Lab smoke PASS. Unchanged90s
per-suite limit. No further runtime run after this checkpoint.

Failures retained: Focused1 session98008 Exit1/29,478 checks/2,023 failures,
1.248s; coordinator-authorized Diagnostic2 session89444 same failures/Exit1,
1.237s. Proven new oracle error normalized Float1.0/2.0/4.0 contrary to existing
Config identity JSON; only337 new config_identity/plan_key pairs corrected.
One negative fixture incorrectly rejected numeric ASCII world "1"; now positive.
Initial complete goldens/test/source, both FAIL logs and exact correction audit
retained. New implementation source unchanged since Import1; no prior golden edit.

All13 previous R4 contracts/sources/UIDs/goldens frozen. Only one old-source edit:
runner+1 suite, plus4 new source/test/UIDs; no deletion or production caller.
Shell decisions/phase sections and legitimate animation/skills preserved.
R3/R4 remain Partially Implemented;37 acceptance rows unchanged; four checker
pixels/24 Compatibility receiver errors deferred. No R3 graphics, Shell runtime,
animation, assets/content, production streaming/generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-streaming-plan-v1-20260912-203735/`.
Next only coordinator-selected pure Chunk-Request-Batchplan v1 in ONE waiting
successor after completed FINAL/Goal, terminal operations, external archival
AFTER FINAL and fresh sole-writer release. No batch implementation here.
[Exact contract/evidence](../rebaseline/R4-chunk-streaming-plan-v1.md).

## 2026-09-12 — Chunk-Streaming Target Plan v1 focused checkpoint

Pure typed bounded operational plan implemented; exact12-field schema and
world-key/capacity/edge decisions accepted before edits. Required/request and
resident retain/evict use clipped Chebyshev active/unload radii and hysteresis.
Both resident and final-target capacity fail closed. No lifecycle/production
attachment, generation, terrain, save, R3 graphics, animation or Shell runtime.
Import1 PASS3.273s. Focused1 FAIL29,478/2,023 in1.248s; authorized Diagnostic2
same FAIL in1.237s identified new oracle float JSON and numeric-world fixture
errors. Only new oracle/fixture corrected; production source unchanged.
Focused3 PASS29,478/0 in1.213s,473 full independent goldens. Both failed attempts
and original goldens retained. Necessary single aggregate and final audits pending.
All13 earlier R4 contracts/goldens frozen; R3/R4 remain Partially Implemented,
all37 acceptance rows unchanged. Shell runtime remains after acceptedR4/M2.
[Exact contract/evidence](../rebaseline/R4-chunk-streaming-plan-v1.md).

## 2026-09-12 — RegionDescriptor-v1

Added pure64-cell ground region descriptors with complete validated macro parent,
I-bound identity and P-bound key.15,067 focused checks PASS; one aggregate
72,801 Godot/27 Python PASS.
Twelve prior R4 contracts preserved; no production content or runtime attachment.
[Contract](../rebaseline/R4-region-v1-decision.md).

## 2026-09-12 — MacroRegion-v1

Added isolated typed256-cell ground macro mapping with clipped domain bounds
and generation-provenance identity. 8,871 focused checks; one aggregate
57,734 Godot/27 Python PASS. Eleven old R4 contracts preserved.
[Contract and retained attempts](../rebaseline/R4-macroregion-v1-decision.md).

## 2026-09-12 — bounded R4 two-start count checkpoint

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
[Contract and next package](../rebaseline/R4-contour-two-start-counts-v1.md).

## 2026-09-12 — bounded R4 two-start minimum-hop layers

9,270 focused checks and620 complete independent goldens PASS. Authorized aggregate2 after aggregate1 timeout:
27,021 Godot /27 Python PASS. Nine prior contracts frozen; full source/all ties
retained, no production or phase acceptance.
[Contract](../rebaseline/R4-contour-two-start-v1.md).

## 2026-09-12 — bounded R4 two-patch composition checkpoint

Implemented isolated `r4-composition-v1`: exactly two side-adjacent full 2x2
component patches, at most eight supplied cells. Strict full-envelope validation,
original sources/ownership unchanged, separate interface context and pair-scoped
member equivalence. No new samples/halo, global closure/termination or geometry.
All five predecessor contracts, implementations and independent goldens frozen.

Focused-1 **1,124/1,124 PASS**, Exit0. Fourteen complete independent Python
integer/Fraction/SHA256 goldens use member union-find, independently of engine
stack traversal. Actual N/S and E/W joins; two distinct joined groups at negative
region seam; real unresolved interface equality; coincident/empty observations;
far coordinates and actual crossings at all four signed domain edges. All source
cell permutations, reversed pair order/dictionary insertion, four chunk sizes,
reconstruction, random/query/factory/caller/result isolation and hostile inputs.
No natural strict saddle composition fixture claimed; upstream exhaustive
classification tests remain unchanged. No saddle/equality resolution.

Exactly one required aggregate-1 **Exit0, 8,961 Godot /27 Python PASS**
(29.263 s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608; composition1124.
No graphical/checker/backend/threshold run, production worker/streaming/rebase/
loading/save, multiplayer, hardware/export, visual or human acceptance.

Retained oracle attempts: initial candidate labels did not prove emptiness or
boundary crossing. Bounded searches found an actual empty pair and south crossing;
the first explicit all-boundaries assertion failed for the north candidate.
Retained search1 script, then searched at most 256 north positions to find an
actual crossing. No terrain/source/threshold/prior golden changes. Import-1,
focused-1 and aggregate-1 all completed successfully without a Godot test retry.

Preservation: 25,945/25,946 existing entries unchanged; sole existing source edit
is one tools/check.py suite registration. Four new source/test/UID files, zero
deletions. The baseline additionally covers 24 existing animation-pipeline docs.
All five prior contract documents and source/goldens byte-identical; authorized
animation/skills and completed Application-Shell planning preserved. No protected
user-save access. Only the focused test consumes Composition; bounded Components
validation and supplied-context helper reuse add no production caller.

External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-patch-20260912-180921/`;
205 verified before copies, source manifests, oracle/search attempts and complete
JSON outputs, import/focused/aggregate logs, caller review/diffs and final hashes.
Individual-file recovery only, never whole-checkout restore. No subagents: one
bounded module with an independent numerical/reference algorithm sufficed.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels and 24 receiver failures remain deferred. World art Planned
0/500, Moosling M4, CQ-02–08/CQ-06 and Shell risks unchanged. All Shell runtime
including Settings remains Planned after accepted R4/M2; M7 multiplayer, M8 export.
[Contract and exact next package](../rebaseline/R4-contour-composition-v1.md).

## 2026-09-12 — bounded contour component membership

Added separate components-v1 over one validated incidence patch (up to four
cells), with unchanged complete sources and explicit context references.
608 focused PASS; aggregate 7,837 Godot / 27 Python PASS. Retained initial
compile/oracle attempts; all four prior v1 contracts/goldens preserved.
No global curve, production activation or acceptance-row promotion.
[Contract and evidence](../rebaseline/R4-contour-components-v1.md).

## 2026-09-12 — Application-shell specification

Integrated Settings/startup/loading requirements into the existing M0 and
post-R4/M2 plan; all runtime remains Planned after accepted R4, multiplayer M7,
hardware/export M8. Added dependency/DoD and negative/device/performance cases,
source-backed UI-008/UI-009 and DOC-APP-001, and corrected scoped stale docs.
No runtime, menu design, assets or saves changed.
[Contract](../../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).

## 2026-09-12 — bounded contour incidence assembly

Added separately versioned singleton/pair/2x2 assembly with strict source
validation and explicit missing/unresolved context; prior three contracts frozen.
371 focused checks; final aggregate 7,229 Godot / 27 Python PASS. Retained failed
attempts and twice-paused writer overlap; separate Slime changes preserved.
No world activation or full R4 acceptance.
[Contract and evidence](../rebaseline/R4-contour-incidence-v1.md).

## 2026-09-12 — isolated regular-cell contour connectivity

Added separately versioned pure incidence data, preserving both source v1
contracts. Regular cells pair strict crossings; saddle/equality cases stay
unresolved. Focused 364 PASS, aggregate 6,858 Godot / 27 Python PASS; no world
activation. [Contract](../rebaseline/R4-contour-connectivity-v1.md).

## 2026-09-12 — recoverable CLI asset publication and writer checkpoint

Added hash-bound journal/stage/commit/receipt recovery, writer exclusion and
synthetic fault/retry tests; no active assets promoted. Updated contracts and
audit status without claiming platform/power-loss or human approval. See
[session-rotation handoff](../rebaseline/session-handoff-2026-09-12.md).

## 2026-09-11 — reversible local curve prototype

Added bounded curve math, genuine diagnostic terrain vertex bending and
matching upright sprite/reference offsets. Focused negative/math, GPU
projection, pixel restoration and unchanged-collision probes accompany it.
No production renderer, camera, art, world population or saves were changed.
[Evidence and open boundaries](../rebaseline/R3-curve-presentation.md).

## 2026-09-11 — tested explicit raster candidate, no camera migration

Added a local isometric pixel-projection candidate and math/GPU regressions.
Aggregate 6,017 Godot / 9 Python PASS; Mobile/Forward+ spike 338 PASS each.
The native 1×/2× candidate is stable while fractional controls expose drift.
Production smooth camera/zoom, shaders, art and saves remain unchanged.
[Evidence and remaining integration](../rebaseline/R3-render-backend-decision.md).

## 2026-09-11 — GPU shadow-length, offscreen and roof evidence

Added isolated measured LIGHT-02/03/04 regressions using unchanged diagnostic
sprites/proxies. Mobile/Forward+ spike 249 PASS; Compatibility retains 24
receiver failures while the new cases pass. Aggregate 5,808 Godot / 9 Python
PASS. No production camera, shader, art, world or save change.
[Evidence](../rebaseline/R3-render-backend-decision.md).

## 2026-09-11 — full alternative-backend preservation evidence

Mobile and Forward+ each pass all five graphical suites (606 checks, 136 fresh
hash-verified files). Selected R0 player/HUD/shader/project-setting hashes remain
unchanged. No renderer migration or final art approval; [remaining R3 gates](../rebaseline/R3-render-backend-decision.md).

## 2026-09-11 — planned 500-object production contract

Consolidated phase-bound GPT Image 2.0 world-art requirements across canonical
specifications, asset/art/world/testing domains and global work/issues/evidence.
First-100 human acceptance gates the reproduction skill; shader motion and
registry promotion remain isolated from gameplay. No generation or activation;
R4 content-free engineering and the real-3D tool/magic exception are preserved.
[Contract](../../asset-pipeline/world-asset-production.md).

## 2026-09-11 — R3 height-aware interaction and negative tests

Added strict addressed intents, bounded local transactional state and isolated
camera/floor/sight picking. Tests prove level isolation, rejected-state safety,
idempotent retries and distant integer precision. Diagnostic sprite tint is
derived from committed state. Aggregate 5,808 Godot / 9 Python; Mobile
graphics 139 PASS. No production renderer/input, source art or save changes.
[Contract and remaining work](../rebaseline/R3-interaction-contract.md).

## 2026-09-11 — R3 reproducible backend and traversal tests

Added eight continuous player walks, 24 GPU light/height comparisons and actual
backend metadata to the isolated spike; reference sRGB/Lambert settings now
match the sprites. Forward+ and Mobile pass; Compatibility correctly fails.
Aggregate now includes 71 headless spike checks and prints per-suite-derived
totals. Corrected a +100 handwritten total error: R2 5,413, typed R3 5,599,
current R3 5,670 Godot checks. Raw historical logs unchanged. Added explicit
diagnostic bake snapshot inputs and [backend qualification](../rebaseline/R3-render-backend-decision.md).
No production backend, world-object activation, character asset or save change.

## 2026-09-11 — binding 2D world art and retained 3D magic exception

User clarification consolidated in Master, Technical Paper, executable Goal,
rebaseline plan, migration matrix, architecture and affected art/world/state
documents: high-quality 2D pixel-art world objects in isometric spatial 2.5D;
Blender models reference only. User explicitly retains real-3D energy tools
and magic. The isolated 3D comparison is diagnostic, not a production choice.
No approved sprites, model sources, user saves or main-world content changed.
R3 diagnostic evidence and unresolved lighting artifacts are recorded in the
[handoff](../rebaseline/R3-world-substrate.md); technical PASS is not visual
or production-art acceptance.

## 2026-09-11 — R3 typed substrate checkpoint and post-R4 UI contract

R3 `Partially Implemented`: strict config/seed/int64 address conversion,
surface/connector/tile/chunk data and bounded token lifecycle now exist;
WorldRoot still renders the empty fallback. Focused 186 assertions PASS;
full aggregate 9 Python / 5,599 Godot plus import/Asset Lab smoke PASS. Clean
real graphics: 31 PASS, four fresh captures. R2 external snapshot/restore
4,453 files PASS; R0 preservation comparison 3,958 files unchanged. Renderer
spike, generator, rebasing, streaming, world persistence and M7/M8 remain open.
[R3 handoff](../rebaseline/R3-world-substrate.md) records paths and limits.

Additive seed-world-selection request is `Planned`, documentation only after
consolidating already-updated canonical specs/domains. WorldDescriptor owns
identity; immutable seed, new isolated catalogue, protected saves, pinned MIT
PixelPlanets review before use, deterministic gameplay-independent preview,
existing UI/root and no new autoload/scene switch. No host/join/discovery before
M7. Runtime begins only after accepted R4. [Canonical contract](../../domains/ui-and-input/world-selection-contract.md).
Fresh docs check: 78 files / 173 local links, no broken targets; 37 unique
acceptance IDs. This is not feature runtime or release acceptance.

## 2026-09-11 — R2 gate and Moosling prerequisite checkpoint

R2 `Implemented`: complete inventory/farming/UI/input/data/save/transport
excision, minimal strict schema 3 and protected old-save path. Final aggregate
PASS: 9 Python / 5,413 Godot assertions, import and Asset Lab smoke. Graphics
PASS: clean 31, HUD 82 at 960×600 and 1440×900, motion 272 with 77 fresh files.
Manual window closes caused earlier motion FAILs; user confirmed, complete
rerun passed. New harness requires completion/freshness and preserves attempts.
Dead-code/preservation, exact logs/captures, deferred hardware/export/M7 gates:
[R2 handoff](../rebaseline/R2-no-inventory.md). No user save or sprite changed.

Moosling: exact source task's two conversation turns/attachment read; external
snapshot verifies 2,835 export hashes and all 128 historical reviewed frames.
Fresh Idle/Walk technical QA PASS, each 1,449 PASS / 128 visual REVIEW; five
new audit safety tests PASS. Current visual/runtime gates NOT_RUN. No active
integration: M4 friendly_animal/player_companion, with source/raster/provenance
and entity/spawn/save/network obligations in the
[contract](../../domains/characters/moosling-integration-contract.md).
R3/R4 and product completion remain `Planned`/unfinished.

## 2026-09-11 — R1 clean shell gate

R1 `Implemented`: neutral WorldRoot/Asset Lab, seven obsolete composition/data/
UID files removed with R0 recovery, no live fixtures/plots/stations or hidden
world actions. Fixed initial HUD 0×0 output without changing art. Full aggregate
PASS: 9 Python, 5,483 Godot assertions, import/Asset Lab smoke. Graphics PASS:
31 clean-world, 272 motion, 82 HUD each at 960×600/1440×900; day/night inspected.
Active player/quality_v5/shader/art hashes unchanged; isolated wall/review tests
replace obsolete house/fixture assertions. R2-R4 remain `Planned`, no user saves
touched. Scope, failed intermediate tests, retained consumers and R2 entry:
[R1 handoff](../rebaseline/R1-clean-shell.md).

## 2026-09-11 — R0 preservation gate

R0 `Implemented`; R1-R4 remain `Planned`. Added explicit-input snapshot and
six safety tests. External capture and isolated restore verify all 4,445 files.
Fresh aggregate: 9 Python/5,438 Godot checks and import/Asset Lab smoke PASS;
graphical motion 272 PASS, HUD 84 PASS each at 960×600/1440×900. Historical
register FAIL: 581 absent files and one scene hash mismatch, carried without
changing art or approval hashes. No gameplay or user-save changes. Full scope,
dependency audit, artifacts and R1 entry: [R0 handoff](../rebaseline/R0-baseline.md).

## 2026-09-11 — architecture-v2 documentation migration

- Consolidated the supplied v2 master/integration/addendum package into the
  canonical paper, master prompt, architecture, transition plan and Goal.
- Replaced one-time rift consumption with persistent portals and recurring
  deterministic runs while preserving exact active-run resume.
- Added signed large-world addresses, multi-surface/connectors, hierarchical
  semantic generation, origin rebasing and organic terrain contracts.
- Added the reversible 3D-versus-visible-2D/spatial-2.5D renderer spike and
  Blender bake/reference contract without changing runtime code.
- Preserved R2 removal of the legacy inventory; future resource ownership
  remains a separate M3 design.
- Added stable acceptance IDs and cross-phase traceability.
- Updated the exact-session retrieval prompt so a fresh task summarizes the
  complete v2 migration before starting the autonomous Goal.
- Added the Moosling as a phase-gated planned roaming-mob integration, linked to
  its source task and protected by animation, world, persistence and spawn QA.

## 2026-09-10

- Rebaseline documentation around a mandatory clean playable world before
  further product expansion.
- Mark the populated valley, houses/signs/plots/props, main-world fixture actors
  and current inventory/shared-storage stack `Deprecated` pending R1/R2.
- Preserve quality_v5 player motion, body-rift glow, camera/presentation and
  HQ-v3 HUD as binding regression baselines.
- Specify clean `WorldRoot`, versioned global-coordinate Perlin terrain,
  chunk streaming, non-destructive save replacement and per-phase dead-code/
  documentation gates.
- Record latest animation provenance and the distinction between integrated
  quality_v5 motion and the reference-only `jump_south` rig clip.
- Add the executable full-development Goal and exact-session retrieval prompt;
  expose both through the root navigation.
- Add `Documentation/README.md` as the relevance-first documentation conductor
  and bind it to the R0-R4 phase order.
- Reclassify the old player-art README as `Deprecated` compatibility material
  so it cannot override the active quality_v5 contract.
- Re-run the aggregate baseline after documentation consolidation: 9 Python
  tests, Godot import, Asset Lab smoke and 5,438 Godot assertions passed with
  zero failures.
- Incorporate the latest animation-tooling task: four discoverable project
  skills, hash-bound references and guarded QA/production/review/transfer
  helpers; record bounded adapter/live-acceptance limits as `ANIM-TOOL-001`.
- Repeat the full aggregate against the merged final workspace; result remains
  5,438 Godot assertions and zero failures.

- Rebuild E/W boot ownership and complete near/far limbs with measured width, outline and shading consistency.
- Rebuild both eight-direction jumps from parts with invariant torso textures and attached joints.
- Activate reviewed eight-direction motion revision after external backup.
- Preserve weighted timings and gait phase; gate landing on real ground.
- Restore reachable LMB input with alternating single strikes and lifecycle hooks.
- Retain original physics, old assets and successful breathing-idle sources.
- See [integration and restoration](../../domains/characters/animation-integration.md).

## 2026-09-09 – south-facing rig jump in the editor

- Created and saved `jump_south` through Godot's UI in `game/scenes/main.tscn`:
  0.6 seconds, non-looping, four poses at 0.0/0.2/0.4/0.6 seconds.
- Keyed position, rotation and scale for `Body` and its six body parts
  (21 continuous linear tracks, 84 keys). Body Y is 2/-15/3/0;
  torso squash/stretch, raised arms and tucked/landing legs form the poses.
- Played the AnimationPlayer preview from the beginning and inspected poses.
  Read-only validation of the saved resource passed duration, loop, key times
  and all final transforms against rig defaults. Existing `idle` and `jump`
  animations remain present. No gameplay-state integration was added.

## 2026-09-08 – repository specification synchronization

- Made **Rifthollow** and `rifthollow` the only active species terminology.
- Recorded directional idle/walk/run/jump/sit/sleep and the 2D body-rift glow
  shader as implemented character foundations.
- Recorded the HQ-v3 health/rift-energy/stamina HUD framework as implemented
  presentation while retaining honest placeholder/data-binding limits.
- Added the planned `PlayerVitalsState` and stamina authority, persistence,
  recovery and validation contracts.
- Consolidated M0/M1 status, issue vocabulary and removed-objective boundaries.
- Changed documentation only; no game source or asset was modified.

## 2026-09-08 – Rifthollow eight-view/body correction

- Added binding v2 reference copies and SHA-256 provenance for all eight default
  Rifthollow directions.
- Added feminine-slender, neutral and masculine-broad body contracts plus the
  smooth single-dome rear-head rule.
- Routed Standard variants through PixelLab state editing and Pro through the
  eight-direction style character instead of relying on one south reference.
- Fixed parent-folder direction parsing so 200-frame PixelLab exports normalize.
- Added Asset Lab body/reference controls and explicit semantic review gates.
- Retained and rejected the defective v1 live candidate; no v2 live spend or
  production promotion occurred.

## 2026-09-08 – controlled PixelLab asset-system rebuild

- Added the canonical asset registry, versioned Rifthollow style profile,
  staging/runtime/reference layout and 95-record legacy migration.
- Added the dry-run-first PixelLab character v3/Pro CLI, bounded jobs, safe ZIP
  import, strict frame validator and manual promote/reject/activate flow.
- Added registry-backed Godot loaders/actors and a standalone Asset Lab using
  the real valley, lighting and post-process path.
- Added a responsive `Generate` tab with direct instructions, Standard/Pro,
  size/seed, masked in-memory API-key entry, dry-run and confirmed asynchronous
  live generation through the same local CLI.
- Cut player, presentation actor and item-icon consumers over to the new loader
  without changing stable IDs or deleting old art.
- Added focused automated checks, four inspected graphical captures and the
  canonical asset-pipeline/masterprompt documentation.
- No live PixelLab request or new production-asset approval occurred.

## 2026-09-07 – Rifthollow naming, legacy save retirement and night-glow controls

- Named the player species **Rifthollow** (singular *a Rifthollow*, plural *the
  Rifthollow*, identifier `rifthollow`). The name is canonical and permanent; it
  replaces all prior working terminology.
- Removed the pre-Duskroot save converter and its test. Legacy saves are no
  longer supported; `save_system.gd` accepts only the `duskroot` envelope. The
  naming audit keeps guarding the retired brand names.
- Removed the journal/sign discovery UI and the bottom control legend. Physical
  signposts stay as world dressing. Closes UI-001 and NARR-001.
- Added the night rift glow: camera-facing overlay, pulsing outline, a
  world-lighting rift omni, and separate accent/body colour overrides with live
  glow, colour and day/night controls in the F6 animation lab.

## 2026-09-07 – Documentation architecture and RPG concept rebaseline

- Added the canonical Duskroots technical design paper.
- Added the mandatory AI development contract.
- Added domain-specific documentation scaffolding.
- Added central progress, validation and issue logs.
- Marked the new rift-being RPG direction as planned M0 work.
- Preserved the existing local farming foundation as the current runtime state.

## 2026-09-07 – Shader-generated energy-tool contract

- Changed rift-energy tools from the ordinary 2D asset rule to an explicit 3D
  procedural mesh/material exception with a flat, visually 2D-like shader style.
- Added the AI-generated tool design-record contract and tool-design index.
- Updated the technical paper, master prompt and affected domain documents.
