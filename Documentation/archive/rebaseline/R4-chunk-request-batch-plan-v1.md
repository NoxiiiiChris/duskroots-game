# R4 Chunk-Request Batch Plan v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: contract decision `Implemented`; source `Implemented` with focused and aggregate PASS evidence.
Coordinator01a07c34 accepted this exact decision before source changes.
Writer01a096f9 entered after StreamingPlan writer01a096e6 completed FINAL/Goal,
all own operations terminal, external archival AFTER FINAL and fresh sole-writer
release. Passive check: existing Godot editor7826 and services only. Separate
animation never contacted; Shell documentation is authorized baseline.
25,982 predecessor source entries and58 R4 hashes matched.145 verified before
copies outside game at `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-batch-plan-v1-20260912-205720/`.
All FOURTEEN earlier R4 contracts/algorithms/sources/UIDs/goldens frozen byte-for-byte.

## Versioned input and exact schema

RefCounted ChunkRequestBatchPlan.create(source: Variant, version: Variant=1)
returns a typed object or null. Only a typed, currently valid ChunkStreamingPlan
v1 object is accepted. No Dictionary/wire/deserialization input API exists.
Contract `r4-chunk-request-batch-plan-v1`; version strictly TYPE_INT1.
Exact six fields: contract, version, source, selected_keys, deferred_keys,
batch_key. source is the entire unchanged12-field source.as_data snapshot;
all config fields, five source lists, world, center and identity are retained.
No caller objects or mutable output references are retained/shared.

batch_key = lowercase SHA256 of UTF8 whitespace-free JSON.stringify of
[CONTRACT, VERSION, source.plan_key], with no newline or extra whitespace.
Existing Config identity encoding is unchanged, including Float1.0/2.0/4.0.
This binds the full operational input provenance; it is not a persistent Save ID.

## Priority and bounds

Strictly parse source center and every request key against source.world_id using
existing ChunkCoord.from_strings and exact world + '/' + coord.key() equality.
No new coordinate/address/world model or float conversion. Canonical comparator:
ascending Chebyshev distance, then Manhattan distance, then NUMERIC x, NUMERIC y.
At most81 requests; source config bounds jobs_per_frame to1..8. selected_keys
contains first min(jobs_per_frame, request_count); deferred_keys the ordered rest.
Both are disjoint and their concatenation is the full prioritized request set,
whose union exactly equals source.request_keys. Empty requests give two empty lists.
Only requests and jobs_per_frame determine selection; source's other lists remain
provenance, never additional work. Distances use safe int64 differences, at most
2*ChunkCoord.LIMIT per axis and4*LIMIT Manhattan even before neighborhood bounds.

## Validation and isolation

create first checks typed source.valid() and takes its public as_data snapshot.
valid() validates the exact6-field shape, reconstructs stored source ONLY through
public WorldGenerationConfig.from_data, ChunkCoord.from_strings and
ChunkStreamingPlan.create from full config/world/center/residents. It compares
ALL12 source fields with fresh public as_data using exact keys, scalar types,
array order and values before recomputing the complete6-field result. No private
StreamingPlan _data or private helper is used as API. Snapshot reconstruction is
internal batch validation, not a new public source wire importer.
Wrong/missing/extra fields, invalid types/versions, noncanonical/foreign/duplicate
keys, tampered sets/config/provenance/hash/order/capacity fail closed. Hash-only
validation is forbidden. Invalid factory=>null, valid=>false, as_data=>{},
batch_key()=>empty String. as_data returns a fresh deep copy. Original source,
config, residents, output and independent factory results remain isolated.

## Verification and limits

Independent complete integer/SHA256 goldens cover empty/small/excess request
sets, all jobs_per_frame1..8, ties/numeric order, negative/extreme/domain-edge
coordinates, input order, mutation/factory/reconstruction isolation and malformed
source rejection. Measure focus before exactly ONE necessary aggregate with
unchanged90s suite limit; no unplanned retry without coordinator. Preserve full
failure history if any. Audit preservation, callers/dead code, links/status,
37 unchanged acceptance rows, Shell decisions/eight phase suffixes and docs.

No jobs, tokens, queue mutation, workers/threads, cancellation/completion/retry,
time scheduling, generation, chunk data, saves or WorldRoot/ChunkManager hookup.
No new contour statistics/traversal, region content, biome/environment/routes/
resources/tiles/graph/assets. No R3 graphics, animation or Shell runtime.
R3/R4 Partially Implemented; checker4/receiver24 deferred, HEIGHT-01/LIGHT-01 FAIL,
fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN. Art Planned0/500, MooslingM4;
all Shell runtime after acceptedR4/M2, multiplayerM7, hardware/exportM8.
Exactly this package ends at a terminal documented checkpoint and truthful bounded
Goal complete. Only thereafter one read-only waiting successor; external archival
AFTER completed FINAL and fresh release required. Never self-archive or restore
whole checkout. All prior failure evidence remains in frozen predecessor contracts.

## 2026-09-12 — Request Batch Plan first focused attempt FAIL

Import1 session85857 Exit0/3.245s. Focused1 session96489 Exit1 in2.419s:
11,977 checks/5 failures. The first316 complete source/batch goldens showed no
mismatch. Three additional integer-cell_metres1/2/4 fixtures failed at source
creation/validity; exact existing Config behavior needs bounded diagnosis.
Two malformed-element injections into typed Array[String] were rejected by
Godot before changing the snapshot, leaving the tested batch valid; these test
injections caused engine errors and two assertions. No Batch source defect is
established. Initial oracle/goldens/test/source and full failed log retained in
external request-batch checkpoint. Coordinator contacted for exactly one bounded
diagnostic and conditional new-fixture-only correction plus one focused retry.
No retry or aggregate has run. All fourteen earlier R4 contracts/sources/goldens
remain frozen. Source/validation not yet accepted; runtime integration absent.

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

## Next smallest package — Planned by coordinator

Exactly one future read-only successor: Duskroots R4 – begrenzter
Chunk-Request-Transitionplan v1. Input is one fully valid previous BatchPlan's
selected snapshot plus one fully valid current StreamingPlan; same world and
config_identity mandatory, different centers/residents allowed. Previous selected
partition exactly into resolved(now resident), keep(still requested and not
resident), cancel(neither). Current requests minus keep are prioritized by the
frozen Batch comparator; choose at most current jobs_per_frame new requests,
defer the rest. Retain both complete source snapshots and versioned transition
identity. A resident outside required may be resolved; its retain/evict is
unchanged. Selected means pending only in this data contract, never runtime
completion authority. Exact schema/encoding/list order/cancel meaning require a
separate decision before edits; freeze all15 current contracts/sources/goldens.
No tokens/epochs/workers/threads/queue mutation/result acceptance/generation/
saves/SceneTree/production. Full independent goldens, one necessary unchanged90s
aggregate and complete audits/docs/terminal rotation gate. Successor creation
only after current Goal complete; external archival after FINAL and fresh release.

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

### Final static and terminal checkpoint

Final verifier PASS:38 synchronized documents,517 local file links,26 heading
links,zero missing targets. All37 acceptance rows,14 prior R4 contracts and old
algorithms/sources/UIDs/goldens byte-identical;62 current R4 hashes and25,986
source entries unchanged across aggregate/final checks.25,981/25,982 previous
entries unchanged; only runner+1 suite,4 new source/test/UIDs,zero deletions.
Shell decisions and8 phase suffixes preserved, new UIDs unique, no production
caller/new dependency. Focused3 11,977/0 PASS2.435s; one Aggregate1 Exit0:
114,256 Godot/27Python PASS,29.241s Python/405.546s whole run. Original Focused1
FAIL and authorized Diagnostic2/correction fully retained; WORLD-008 remains
separately Planned correction. New production source unchanged since Import1.
Own import/focus/diagnostic/aggregate and all commands terminal, no worker/job/
subagent/monitor; passive check shows prior editor7826 and services only.
Implementation, independent validation, necessary regression, documentation and
terminal rotation checkpoint achieved. Close bounded Goal before sole successor
creation; no more source edits/runtime tests. External archival by coordinator
only AFTER completed FINAL. Successor must remain read-only until fresh release.
