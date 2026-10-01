# R4 Chunk-Request Transition Plan v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: decision `Implemented`; source `Implemented` with focused and aggregate PASS evidence.
Coordinator01a07c34 confirmed this exact contract BEFORE source edits.
Writer01a09708 entered after predecessor01a096f9 completed FINAL/Goal and all
own operations, external archival AFTER FINAL and fresh sole-writer release.
Passive check retained editor7826 and existing services. All25,986 predecessor
source entries and62 R4 hashes matched.150 before copies verified outside game:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-transition-plan-v1-20260912-211444/`.
All FIFTEEN earlier R4 contracts/algorithms/sources/tests/UIDs/goldens frozen.

## Exact versioned API and encoding

RefCounted ChunkRequestTransitionPlan.create(previous: Variant, current: Variant,
version: Variant=1) accepts exactly one typed currently valid BatchPlan-v1 and
one typed currently valid StreamingPlan-v1; strict TYPE_INT1. No Dictionary/wire
deserialization API. Invalid factory returns null. Unconfigured/invalid state:
valid()=>false, as_data()=>{}, transition_key()=>empty String.

Exact TEN fields: contract, version, previous, current, resolved_keys, keep_keys,
cancel_keys, new_request_keys, deferred_keys, transition_key.
contract=`r4-chunk-request-transition-plan-v1`; version=integer1.
previous retains all six Batch fields including its full12-field source;
current retains all12 Streaming fields. No shared input/output/factory references.

transition_key=lowercase SHA256 of UTF8 whitespace-free JSON.stringify of
[CONTRACT, VERSION, previous.batch_key, current.plan_key], no trailing newline.
Existing source identities and Float1.0/2.0/4.0 config encoding remain unchanged.
This is snapshot provenance, never authentication, Save ID or completion authority.

## Partition, ordering and semantic boundary

Require equal world_id AND config_identity AND recursively typstrict equality
of both complete configs. Different centers and resident sets are allowed.
For each previous.selected key exactly once: resolved if now resident, otherwise
keep if still requested, otherwise cancel. Each of these three lists is unique,
ASCII-lexically sorted, mutually disjoint; their union equals previous.selected.
Residents outside current.required may resolve previous selections. Streaming
retain/evict decisions are retained unchanged, even for such resolved keys.

New candidates are current.request_keys minus keep_keys. Sort by ascending
Chebyshev, Manhattan, NUMERIC x, NUMERIC y from the CURRENT center, exactly the
Batch comparator. new_request_keys is the first min(jobs_per_frame,candidates),
deferred_keys is the complete ordered remainder. They are unique/disjoint;
their concatenation is the full prioritized candidate set. No key appears in
both a previous partition and the new/deferred partition. All coordinate math
is bounded int64 using existing canonical world/ChunkCoord key strings.

jobs_per_frame limits ONLY new_request_keys. keep+new may exceed that budget;
this makes NO claim about admissible global in-flight capacity. No capacity
reinterpretation is introduced. selected means open only in the caller-provided
previous Batch snapshot. This is a declarative NON-CHAINABLE snapshot comparison,
not an ongoing queue/in-flight ledger. A Transition is rejected as previous input.
A later ledger/token contract must independently represent ongoing open work.
Cancel means absent from both current residents and requests; it causes no token
invalidation, worker abort, resource free, scheduling or other runtime action.

## Full reconstruction and validation

Reconstruct both stored Streaming sources using ONLY public Config.from_data,
ChunkCoord.from_strings, StreamingPlan.create; compare all12 fields recursively
with exact key sets, scalar types, list order and values. Reconstruct previous
through public BatchPlan.create and compare all6 fields. Recheck compatibility,
derive the entire10-field expected Transition and compare every field typstrictly.
No foreign private helper/storage is an API; no hash-only validation. Malformed,
missing/extra, forged, reordered, duplicate, aliased/foreign, incompatible source
data fails closed. Test-only private fault injection is explicitly identified.

## Verification and unchanged scope

Independent complete Integer/SHA256 goldens cover movement/teleport, new residents,
hysteresis/eviction, cancellation/keep/new/deferred, ties/jobs1..8/negative/domain
edges, dictionary permutations, reconstruction and mutation/factory isolation,
incompatible worlds/configs and malformed sources. Measure focus then exactly
ONE necessary aggregate with unchanged90s suite limit; no unplanned retry.
Preservation/call-site/dead-code/link/status audits and synchronized domain,
project-state, issues, development/milestone/validation/FINAL documentation.

No workers/threads/tokens/epochs/queue mutation/result acceptance/generation/chunk
data/saves/clock/retries/SceneTree/production. No contour expansion or traversal,
regions/content/biomes/environment/routes/resources/tiles/graphs/assets.
WORLD-008 remains open, no Config repair. All37 acceptance rows unchanged:
R3/R4 partial; HEIGHT-01/LIGHT-01 FAIL; fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN.
Checker4/receiver24 deferred. World art Planned0/500; MooslingM4. R3 graphics,
animation and Shell runtime untouched; all Shell runtime after acceptedR4/M2,
multiplayerM7/hardware-exportM8. Preserve authorized Shell planning and user work.
Close this bounded Goal only after terminal full checkpoint. Exactly one waiting
successor only AFTER Goal complete, outside fulfillment criteria. External
coordinator archival AFTER completed FINAL required; never self-archive.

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

## Next smallest package — Planned by coordinator

Exactly one future read-only successor: Duskroots R4 – begrenztes immutable
Chunk-Request-Ledger v1. A separate typed immutable data-only state is to support
multiple plan changes; every advance returns a new object. Bootstrap selects at
most jobs_per_frame requests from one valid StreamingPlan using Batch priority.
Advance accepts a valid prior ledger/current plan with equal world and complete
config, resolves resident active tickets, keeps still-needed ticket_id/first_epoch,
cancels others and starts at most jobs_per_frame remaining requests. Active is
kept+started, bounded by max_live_chunks. Monotone epoch starts at1; safe maximum
and overflow rejection require a separate decision. Ticket identity derives from
contract/world/chunk/first_epoch/first-issue plan key; no RNG/global mutable token.
Canonical started/kept/resolved/cancelled events and complete active tickets;
ledger_key binds predecessor/current plan/result. No real cancellation/worker/
callbacks/manager mutation/saves/clock/production. Transition-v1 is an independent
consistency reference for first advance only, not the later ledger state.
Before source edits decide exact schema, epoch bound, ticket encoding, event
retention and capacity behavior. Freeze all16 contracts. Independent multi-step
full goldens and exactly one necessary unchanged90s aggregate plus audits/docs.
WORLD-008 stays open. No R3 graphics/animation/Shell runtime. Creation only AFTER
this Goal complete; external archival AFTER FINAL and fresh release gate writing.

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

### Final static and terminal checkpoint

Final verifier PASS:38 synchronized documents,532 local file links,29 heading
links,zero missing targets. All37 acceptance rows,15 old contracts and all prior
algorithms/sources/UIDs/goldens unchanged.25,990 current source entries/66 R4
hashes identical before aggregate and after final checks;25,985/25,986 old entries
unchanged, only runner+1 suite and4 new source/test/UIDs,zero deletions.
Shell decisions/eight phase suffixes preserved; new UIDs unique; no production
caller/dependency. Focused1 9,402/0 PASS9.980s; exactly one Aggregate1 Exit0:
123,658 Godot/27Python PASS,29.230s Python/415.539s whole run. No own failed run
or retry. WORLD-008 and all old failure histories remain unchanged.
Own import/focus/aggregate and commands terminal; no worker/job/subagent/monitor.
Passive check retains pre-existing editor7826 and services only. Implementation,
independent verification, necessary regression, documentation and terminal
rotation checkpoint achieved. Close bounded Goal before sole successor creation;
no further source edits or runtime tests. Coordinator external archival only
AFTER completed FINAL; successor remains read-only until fresh release.

### Goal closure and sole waiting successor

Bounded Goal complete after724s (about12minutes), after implementation,
independent verification, necessary regression, documentation and terminal
checkpoint. AFTER Goal closure exactly ONE successor created in saved Farming
local: `01a09717-21e0-7f22-aa3d-ddcfa4fe96dc`,
“Duskroots R4 – begrenztes immutable Chunk-Request-Ledger v1”.
It waits READ-ONLY without Goal/tests/artifacts/baselines/mutations until this
completed FINAL, all terminal operations, coordinator EXTERNAL archival AFTER
FINAL and fresh sole-writer release. Full prompt retained externally; all16 R4
contracts frozen for successor. No further source edit/test or self-archive.
