# R4 Chunk-Streaming Target Plan v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: contract decision `Implemented`; implementation `Implemented` with focused and aggregate PASS evidence.
Coordinator01a07c34 accepted this exact decision BEFORE source changes.
Writer01a096e6 entered after Region writer01a096d7 completed FINAL/Goal, terminal
operations, external archival AFTER FINAL and fresh sole-writer release. Separate
animation completed/idle, never contacted; Shell planning is authorized baseline.
Passive process inspection: prior Godot editor7826 and services only.
25,978 predecessor source entries and54 R4 hashes matched;140 verified before
copies at `/Users/christiandreger/Desktop/Duskroot_Backups/r4-streaming-plan-v1-20260912-203735/`.
All THIRTEEN previous R4 contracts/sources/UIDs/goldens frozen byte-for-byte.

## Versioned input, schema and identity decision

RefCounted ChunkStreamingPlan.create(config, world, center, resident_by_key,
version=1), guarded Variant inputs, typed result or null. Contract
`r4-chunk-streaming-plan-v1`, strict integer version1. Use unchanged valid
WorldGenerationConfig, WorldContract.token(world), ChunkCoord center. No second
address model. resident_by_key is a bounded Dictionary of exact canonical
`world + "/" + coord.key()` strings to valid typed ChunkCoord values, matching
the existing ChunkManager key convention. Every key MUST equal the given world
and value key. Wrong types, foreign worlds, noncanonical/alias keys, duplicate
coordinates, invalid bounds and unsupported versions fail closed. A Dictionary
cannot represent repeated identical keys; duplicates already discarded by an
upstream caller cannot be detected here. Distinct alias keys/repeated coordinate
values are rejected; v1 has no external wire-ingestion/deserialization API.

Exact12 as_data fields: contract, version, world_id, config, config_identity,
center_key, resident_keys, required_keys, request_keys, retain_keys, evict_keys,
plan_key. config is the complete unchanged config.as_data snapshot;
config_identity uses the existing config.identity() without redefining it.
Version is integer; coordinates stay canonical decimal inside existing keys.
All five key lists are ASCII-lexicographically sorted String arrays, including
resident_keys. Dictionary insertion order is not provenance; its exact semantic
set is. Original input objects and config remain unchanged and outputs are fresh
independent deep copies. Factory results never share mutable input/output data.

plan_key = lowercase SHA256 of UTF-8 whitespace-free JSON.stringify of
[contract, version, world_id, config_identity, center_key, resident_keys].
No final newline. It binds all semantic inputs including full operational config;
no WorldSeed, domain_hash, terrain identity or persistent WorldDescriptor/Save ID.
A hash alone is not validation. Reconstruct all four derived sets from validated
snapshot inputs, recompute the full12-field record and compare exact structure,
scalar types, sorted lists and all values. Forged lists, stale provenance and
partial/reordered/extra-field output fail closed. Invalid state yields false,
empty plan_key and empty as_data. Private snapshots are not a public input API.

## Metric, domain bounds, sets and capacity

Chebyshev distance max(abs(x-center.x), abs(y-center.y)), integer only. Both axes
are bounded by unchanged ChunkCoord.LIMIT = 2^40-1. At most6-cell offsets and
valid signed coordinates keep additions/subtractions safely within int64.
Clip each active candidate range to [-LIMIT,LIMIT] BEFORE creating coordinates.
No wrapped or invalid ChunkCoord is ever constructed. No WorldAddress, cell,
region or generator sampling is involved; all valid edge chunks are included.

- required_keys: ALL valid chunks at distance <= config.active_radius (1..4).
- request_keys: required minus resident.
- retain_keys: residents at distance <= config.unload_radius (active < unload <=6).
- evict_keys: residents at distance > unload_radius.

The outer hysteresis ring retains only existing residents, with no new requests.
retain and evict partition residents; requests are disjoint from residents;
required is covered by requests plus its resident members. No priority ordering.
Both resident_count <= max_live_chunks AND size(unique(retain union required))
<= max_live_chunks are mandatory; otherwise null. A full old resident set may
be evicted and replaced in the abstract target, but no transient lifecycle,
execution order or live admission is prescribed. No truncation of required,
arbitrary eviction or hysteresis violation to fit capacity. Config's own
active-square capacity guarantee is necessary but not sufficient for this union.
At most81 required and256 resident entries; all work is explicitly bounded.

## Verification, scope and rotation

Independent complete integer/SHA256 goldens for active radii1..4, every legal
unload radius, all4 chunk sizes/5 dyadic cell sizes, negative/domain boundaries,
empty/full resident sets, hysteresis, lexical order, config provenance, exact
capacity/overflow, duplicates/foreign/malformed inputs, caller/output/private
mutation and factory isolation. Focus runtime measured before exactly ONE
necessary aggregate, unchanged90s per-suite limit; no unapproved retries.
Preservation/call-site/dead-code, links/status/37 acceptance-row and Shell audits.
No production caller and no old R4 source/test/golden change.

No WorldRoot/ChunkManager attachment, SceneTree, queue, priority, time, worker,
thread, token, cancellation, generation, chunk data, terrain, prefetch, retry,
save, renderer, asset, content, R3 graphics, animation or Shell runtime work.
R3/R4 remain Partially Implemented. Four checker pixels/24 receiver failures
remain deferred, HEIGHT-01/LIGHT-01 FAIL and full GEN-01/03,TERRAIN-02,ART-03
NOT_RUN. World art Planned0/500; MooslingM4; Shell after acceptedR4/M2;
multiplayerM7; target hardware/exportM8. No user-save access or whole restore.
Bounded Goal covers only this data package and terminal FINAL checkpoint.
Successor creation follows Goal completion, outside its criteria;
exactly one read-only successor needs external archival and fresh release.

## Focused evidence and retained failures

Import1 session96727 Exit0/3.273s. Focused1 session98008 Exit1/1.248s:
29,478 checks/2,023 failures. Exactly one coordinator-authorized Diagnostic2
session89444 Exit1/1.237s reproduced all failures with bounded field reporting.
337 fixtures differed ONLY in config_identity and derived plan_key: the new
Python oracle incorrectly normalized integral floats to integers. Existing
Config.identity retains 1.0/2.0/4.0 JSON spelling. The other failure incorrectly
expected numeric ASCII world token "1" to be invalid. No production defect or
contract change. Initial complete goldens/test/source and both FAIL logs retained.

Coordinator allowed only the proven new oracle/fixture correction and Focused3.
The independent oracle now preserves float JSON; only337 derived hash pairs
changed, all input/coordinate/set fields identical. Numeric world is positive.
Focused3 session32877 Exit0: **29,478 checks/0 failures in1.213s**.
473 full integer/SHA256 goldens:449 valid/24 rejected; all config/radius/chunk/
cell-size and domain cases, partitions, order, factory/input/output/private
mutation, strict malformed/foreign/duplicate/capacity/type/version cases pass.
Production source unchanged since Import1. Exactly one necessary aggregate subsequently passed as recorded below;
no further focused retries or changes to frozen predecessors are authorized.

## Next smallest package — Planned by coordinator

Exactly one future read-only waiting successor: “Duskroots R4 – begrenzter
Chunk-Request-Batchplan v1”. Only after this package passes its aggregate,
documentation, terminal checkpoint and bounded Goal closure; external archival
AFTER completed FINAL and fresh sole-writer release remain mandatory.

Pure typed deterministic batch data over exactly ONE completely validated
ChunkStreamingPlan-v1 result. Consume only source.request_keys and the existing
config.jobs_per_frame bound. Strictly parse each canonical world/coord key against
source.world_id and existing ChunkCoord; no new world or coordinate model.
Priority tuple is ascending (Chebyshev distance to center, Manhattan distance to
center, NUMERIC x, NUMERIC y). No lexical-coordinate priority. selected_keys is
at most jobs_per_frame first requests; deferred_keys is the prioritized remainder.
They are disjoint and their complete union equals source.request_keys.
Embed complete unchanged source provenance; batch_key binds new contract/version
and source.plan_key. Exact schema/API/hash encoding needs a separate decision
BEFORE source changes. Freeze all14 then-existing R4 contracts/sources/UIDs/goldens.
Independent full goldens: empty/small/excess requests, jobs_per_frame1..8,
negative/extreme coordinates, distance ties, order/mutation and malformed source.
Measured focused runtime then one necessary unchanged90s aggregate and full
preservation/caller/dead-code/link/status/docs/terminal rotation checkpoint.
No job start, token assignment, queue mutation, thread, cancellation, completion,
retry, generation, chunk data, save, WorldRoot/ChunkManager attachment or production.
No R3 graphics, animation, Shell runtime, content or expanded current slice.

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

### Final static and terminal checkpoint

Final static verification PASS:38 synchronized documents,500 local file links,
25 heading links,zero missing targets. All37 acceptance rows and13 previous R4
contracts/algorithms/sources/UIDs/goldens byte-identical.58 R4 hashes;25,982 source
entries unchanged across aggregate/final audit.25,977/25,978 previous entries
unchanged; only runner+1 suite,4 new source/test/UIDs,zero deleted files.
New UIDs unique; Shell decisions and8 phase suffixes preserved. No production
caller or new dependency. Focused3 29,478/0 PASS1.213s; one aggregate Exit0:
102,279 Godot/27Python PASS,29.422s Python/403.154s whole run. Both original
failed focus attempts and exact new-oracle correction remain retained.
All own commands and import/focus/aggregate operations are terminal; no job,
worker,subagent or monitor. Passive process check retains prior editor7826
and services. Implementation, independent verification, necessary regression,
synchronized documentation and terminal rotation checkpoint achieved.
Close bounded Goal before the sole successor creation; no further source edit
or runtime test here. Coordinator archives externally AFTER completed FINAL.
