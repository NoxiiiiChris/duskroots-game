# R4 immutable Chunk-Request Ledger v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: contract decision and source `Implemented`; focused and aggregate PASS.
Coordinator01a07c34 accepted this separate contract BEFORE source edits and Goal.
Writer01a09717 entered after predecessor01a09708 completed FINAL/Goal and all
own operations, coordinator external archival AFTER FINAL and fresh sole-writer
release. Animation never contacted. Shell planning is authorized baseline.
25,990 predecessor source entries,66 R4 hashes and16 frozen contracts match.
155 Beforecopies verified outside game:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
Only prior editor7826 and existing services; no owned runtime operation.

## Versioned API and exact schema

RefCounted ChunkRequestLedger.bootstrap(source:Variant,version:Variant=1) and
static advance(previous:Variant,current:Variant,version:Variant=1) return a typed
Ledger or null. Inputs only currently valid typed StreamingPlan-v1, respectively
Ledger-v1 plus StreamingPlan-v1. Strict INT1 version. No Dictionary/from_data,
wire/import/checkpoint/epoch-setting API, public mutators or caller references.
Unconfigured/invalid valid()=>false, as_data()=>{}, ledger_key()=>empty String.
Every factory result and output is independently deep-isolated.

Exact TWELVE fields: contract,version,ledger_epoch,previous,current,started,kept,
resolved,cancelled,active_tickets,deferred_keys,ledger_key.
contract=r4-chunk-request-ledger-v1. current is ALL12 unchanged Streaming fields.
previous={} for bootstrap; otherwise EXACTLY ledger_epoch,ledger_key,current,
active_tickets from the immediate predecessor. Its current has all12 fields.
No recursive previous, old events, object chain or retained historical log.

Ticket EXACTLY chunk_key,ticket_id,first_epoch,first_plan_key. All five ticket
lists (four events and active) ASCII-lexical by canonical chunk_key, unique key
and ticket_id within each list. Ticket encoding T is the fixed Array projection
[chunk_key,ticket_id,first_epoch,first_plan_key]. T(list) projects each ticket.
Coordinates use unchanged world+'/'+ChunkCoord.key(), parsed with public Coord.
first_epoch strict INT1..ledger_epoch; first_plan_key lowercase64hex.
started uses current epoch/plan_key. Kept/resolved/cancelled preserve ALL ticket
fields from previous, including unchanged ticket_id and first_epoch.

Epoch strict INT1..2147483647. Bootstrap1; every advance increments even with
identical source/no events. Reject previous epoch>=MAX BEFORE addition. No clock,
RNG, global mutable counter or Manager-token coupling. Synthetic coherent MAX
fixtures are explicitly test-only, not proof of historical factory creation.

## Exact identity encoding

All SHA256 values are lowercase64hex, UTF8 whitespace-free JSON.stringify with
no trailing newline. Dictionary insertion order is never identity input.
Ticket ID = SHA256([CONTRACT,VERSION,world_id,chunk_key,first_epoch,first_plan_key]).
Checkpoint projection P=[] at bootstrap, otherwise
[previous.ledger_epoch,previous.ledger_key,previous.current.plan_key,
 T(previous.active_tickets)].
Ledger key = SHA256([CONTRACT,VERSION,ledger_epoch,P,current.plan_key,T(started),
 T(kept),T(resolved),T(cancelled),T(active_tickets),deferred_keys]).
Existing full config identities retain Float1.0/2.0/4.0; numeric world '1' valid.

## Partition, retention and capacity

Bootstrap selection and complete deferred list MUST agree typstrictly with
public ChunkRequestBatchPlan.create(source). Advance previous active tickets:
now resident -> resolved; otherwise still request -> kept; otherwise cancelled.
World and config_identity AND complete recursively typstrict configs must match.
Candidate requests exclude kept. Rank Chebyshev/Manhattan/numeric x/numeric y
at current center; first min(jobs_per_frame,candidates) started, remainder
complete deferred_keys in priority order. Events themselves are lexical.
active_tickets = lexical kept+started. Every active key must be in current
request_keys, hence required_keys. Overflow above max_live_chunks fails closed;
no truncation, eviction or reservation interpretation. Only active tickets count;
residents are NOT added. The valid Streaming required bound already guarantees
capacity for the correctly derived subset. Saturation means all requests active
and no starts; kept uses no start budget. No RAM/worker/live-admission claim.
Resolved/cancelled are declarative and disappear from next active snapshot;
only current events and immediate checkpoint retained. Old caller-held ledgers
stay unchanged. No token invalidation, real cancellation or completion authority.

## Reconstruction and deliberately bounded provenance

Reconstruct BOTH stored Streaming snapshots exclusively through public
Config.from_data, Coord.from_strings and Streaming.create. Compare ALL12 fields,
exact key sets, scalar types, list order and values. Validate bounded predecessor
active tickets: canonical unique lexical keys in its request set, ticket fields,
epoch bounds/first-plan binding when issued at predecessor epoch and ticket IDs.
Epoch1 predecessor additionally reconstructs bootstrap exactly (including key).
Recompute the complete current partition, tickets, capacity and ledger key and
compare all12 output fields; never validate by hash alone. First advance key
projection is checked independently against public Transition-v1 in tests;
later advances against independent full multi-step Integer/SHA256 goldens.

Coordinator explicitly accepts LOCAL immediate-checkpoint reconstruction, not
full bootstrap-to-current replay. Public advance checks valid factory-created
typed input; there is no untrusted serialized input API. Private storage is not
a security boundary. Coherently forged private state cannot establish historical
issuance, and old predecessor keys/first-plan hashes are not re-proven historical
evidence. ledger_key/ticket_id are deterministic integrity provenance, NEVER
authenticity, signature, authority, trust boundary or protection against coherent
private manipulation. This is neither wire/save/multiplayer nor authority format.
Future persistence/network input requires a separate authoritative, fully
validatable contract. Tests distinguish malformed local state from coherent
synthetic epoch-boundary fixtures, without claiming unprovable history validation.

## Validation, preservation and terminal rotation

Independent full Integer/SHA256 multi-step fixtures: movement/teleport/stable
keep IDs, resolved/cancelled/new starts, saturation/no-op, permutation and public
reconstruction, input/output/factory mutation, malformed typed sources, mismatch,
all jobs1..8/radii/domain edges, strict epoch bounds and overflow. Measure focus
then exactly ONE necessary aggregate with unchanged90s/Suite; no unplanned retry.
All SIXTEEN earlier R4 contracts/algorithms/sources/tests/UIDs/goldens frozen.
Audit callers/dead-code/preservation/links/status; synchronize domain/current-state/
issues/development/milestone/validation/FINAL. No proven dead code to delete.
No workers/threads/callbacks/Manager/SceneTree/production, saves/clock/RNG,
contour statistics/traversal, region contents/biomes/environment/routes/resources/
tiles/graphs/assets. WORLD-008 remains open; no Config or identity repair.
R3/R4 partial;37 acceptance rows unchanged. HEIGHT-01/LIGHT-01 FAIL;
fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred.
Art Planned0/500, MooslingM4; all Shell runtime after acceptedR4/M2,
multiplayerM7/hardware-exportM8. Animation/quality_v5/Body-Rift/HQ-v3HUD/input/
physics/camera/skills/user saves preserved. Per-file recovery only, never whole
checkout restore or save access. One bounded Goal ends with terminal FINAL;
only AFTER truthful Goalcomplete one waiting successor, external coordinator
archival AFTER completed FINAL and fresh release. No self-archive.

## Next smallest package — Planned by coordinator

Exactly one future read-only waiting successor:
“Duskroots R4 – Chunk-Generation-Request-Envelope v1”. Only after this Ledger
aggregate, documentation/terminal checkpoint and Goal complete; predecessor
completed FINAL, external archival AFTER FINAL and fresh release required.

Pure immutable typed deterministic data over exactly one valid Ledger-v1 and
valid WorldSeed. Publicly reconstruct HierarchicalWorldGenerator.create(seed,
ledger.current config/world,generator_version=1) and check identity WITHOUT
executing generation. Request rows exclusively ledger.started; never kept,
resolved,cancelled,deferred. Preserve complete Ledger plus nonrecursive generator
snapshot: generator_contract,generator_version,canonical uint64 decimal seed,
world_id,complete config,config_identity,generation_identity. Each request row
has full unchanged ticket, canonical Chunk-Key/ChunkCoord and request_key binding
new contract/version,ticket_id,generation_identity,chunk key. Canonical row order;
empty started is valid empty requests. No reprioritization/additional admission.
Seed is input, not a secret or WorldDescriptor/Save identity; no new RNG contract.
Exact API/schema/hashencoding/reconstruction/version decision BEFORE new source
or Implementation-Goal. Freeze all17 prior R4 contracts/sources/tests/UIDs/goldens.
Independent full goldens for seed/config/world/version,started-only,ticket mutation,
negative/domain coordinates,empty/order/reconstruction/invalid cases; measured
focus then one necessary aggregate, unchanged90s/Suite and complete audits/docs.
No generator execution,chunk data,WorldChunkState,worker/thread/queue/cancellation,
result admission/save/clock/SceneTree/production. WORLD-008 remains open; no R3
graphics, animation, Shell runtime or current-slice expansion. No envelope source
is implemented or authorized in the Ledger slice.

## 2026-09-12 — Immutable Request Ledger v1 completed bounded checkpoint

Implemented isolated immutable typed12-field bootstrap/advance. Stable kept
four-field tickets, epoch1..2147483647, current events and bounded nonrecursive
previous checkpoint; full public Streaming reconstruction and exact local step
comparison. LOCAL provenance only: no authenticity, historical replay, wire/save/
multiplayer/authority claim. Active subset requests; started-only jobs budget;
residents not counted as extra active tickets. No runtime cancellation or Manager.
29 independent complete Integer/SHA256 chains/241 steps plus2 synthetic epoch
fixtures;76 saturated,100 zero-start,163 over-start-budget,8 resolved/evicted steps.
Public Batch bootstrap and Transition first-advance reference; later full oracles.
Import1 session91510 Exit0/3.241s. Focused1 session49464 Exit0:
**6,840 checks/0 failures in5.155s**. Exactly ONE Aggregate1 session35685 Exit0:
**130,498 Godot/27 Python PASS**,29.296s Python/420.829s entire run.
Import/Asset Lab smoke PASS; unchanged90s/Suite. No Godot failure or retry.

Retained helper failures: Oracle1 Exit1 failed its missing resolved_evicted
coverage assertion. Coordinator authorized ONLY new Teleport resident(0,0)->(1,0)
and Oracle2; all counters positive,8 prior-active->resident/resolved/evict cases.
Original oracle/goldens/error and exact one-fixture diff retained. No old golden
or source repair. Preparatory hash audit Exit1 wrongly froze tools/check.py;
the shell nevertheless started sole Aggregate1. Immediate inspection confirmed
ONLY authorized runner+1-suite differed, no foreign mutation. Coordinator allowed
that one run to finish. NO pre-aggregate manifest was written or later claimed;
explicit during-aggregate manifest and final comparison retained. Source continuity
since focus uses edit history/preceding file mtimes plus during/final hashes,
not a nonexistent separate pre-focus hash checkpoint.

All16 old contracts and65 old algorithm/source/test/UID hashes frozen. Old map66
includes separately audited runner; current map70=69 source hashes+runner.
25,989/25,990 initial source entries unchanged, only runner+1 and4 new source/
test/UIDs,zero deletions.25,994 current entries. Shell decisions/eight phase suffixes
and all37 acceptance rows preserved. WORLD-008 remains open and unmodified;
all old Batch/Streaming/MacroRegion failures retained. R3/R4 partial; HEIGHT-01/
LIGHT-01 FAIL,fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred.
No R3 graphics,animation,Shell runtime,content,generation,production or save access.
Art Planned0/500,MooslingM4; all Shell runtime post-acceptedR4/M2,multiplayerM7,
hardware/exportM8. Checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
Next only coordinator-selected Chunk-Generation-Request-Envelope v1, with exact
API/schema/encoding/reconstruction decision before its Goal/source. No envelope
implementation in this slice. Successor only after terminal checkpoint and Goal
complete; completed FINAL/external archival AFTER FINAL/fresh release gate writing.

### Final static and terminal checkpoint

Final verifier PASS:38 synchronized documents,548 local file links,30 heading
links,zero missing targets. All37 acceptance rows,16 old contracts and65 old
algorithm/source/test/UID hashes unchanged; current70 tracked hashes include
69 source hashes plus separately audited runner.25,994 source entries identical
between during-aggregate and final checks;25,989/25,990 old entries unchanged,
only runner+1 and4 new source/test/UIDs,zero deletions. Shell decisions/eight phase
suffixes preserved; UIDs unique; no production caller/dependency.
Focused1 6,840/0 PASS5.155s; exactly Aggregate1 Exit0:130,498 Godot/27Python PASS,
29.296s Python/420.829s entire run. All commands/import/focus/aggregate terminal;
no owned worker/job/subagent/monitor. Prior editor7826 and existing services only.
Oracle1 and preparatory audit failures retained with authorized dispositions;
no pre-run hash checkpoint claimed. WORLD-008 and all old failures unchanged.
Implementation,independent verification,necessary regression,documentation and
terminal rotation checkpoint achieved. Close bounded Goal before sole successor
creation. No further source edits/runtime tests. External coordinator archival
only AFTER completed FINAL; successor stays read-only until fresh release.

### Goal closure and sole waiting successor

Bounded Goal complete after955s (about16minutes), after implementation,
independent verification,one necessary regression,documentation and terminal
checkpoint. AFTER Goal closure exactly ONE successor created in saved Farming
local: `01a0972b-a89a-7e01-80d8-cc8c26c08208`,
“Duskroots R4 – Chunk-Generation-Request-Envelope v1”.
It waits READ-ONLY without Goal/tests/artifacts/baselines/mutations until this
completed FINAL,all terminal operations,coordinator EXTERNAL archival AFTER FINAL
and fresh sole-writer release. Its exact contract Decision Point precedes its own
Implementation-Goal/source. Full prompt retained externally; all17 R4 contracts
frozen for successor. No further source edit/runtime test or self-archive.
