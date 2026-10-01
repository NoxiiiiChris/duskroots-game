# R4 Chunk-Generation-Request-Envelope v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: contract and isolated source `Implemented`; Focused2 and sole aggregate PASS.
R3/R4 remain `Partially Implemented`; no production or generation execution here.

## Entry, decision and ownership

Writer `01a0972b-a89a-7e01-80d8-cc8c26c08208` entered read-only after Ledger
writer `01a09717-21e0-7f22-aa3d-ddcfa4fe96dc`. Actual completed FINAL was read;
coordinator `01a07c34-a7cd-7590-9804-3303b459da0d` confirmed terminal operations,
external archival AFTER FINAL and fresh sole-writer release. The coordinator
separately accepted the exact Decision Point, including bounded private Ledger
snapshot validation, before the new explicit rotation-scoped Goal/source edits.
Separate animation was never contacted; authorized Shell planning is preserved.

Successful terminal preflight matched all25,994 predecessor source entries,
70 tracked hashes including runner and17 frozen contracts.160 Beforecopies were
verified outside game. Genuine preflight/pre-import/pre-focus/pre-focus2 manifests
were written BEFORE their respective runs; no retrospectively relabeled evidence.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-envelope-v1-20260912-215509/`.
Original editor7826 and existing services untouched; no user-save read or copy.

## Exact public API and schema

RefCounted `ChunkGenerationRequestEnvelope.create(ledger:Variant,seed:Variant,
version:Variant=1,generator_version:Variant=1)` returns a typed Envelope or null.
Inputs only valid typed Ledger-v1 and WorldSeed. Both versions require strict
INT1 BEFORE calling the int-typed Generator factory; Float1.0/true/String1 fail.
Only public `valid()->bool` and `as_data()->Dictionary` accessors; unconfigured
new() has false/{}. No setter/from_data/wire factory or retained caller references.
All source snapshots and every output are deep-isolated through the public API.

Top-level EXACTLY5 fields: contract,version,ledger,generator,requests.
Contract `r4-chunk-generation-request-envelope-v1`, version1.
ledger preserves ALL12 unchanged Ledger fields, including full current/previous
and all original ticket/event lists. No history beyond Ledger's own checkpoint.
generator EXACTLY7 fields: generator_contract,generator_version,seed,world_id,
config,config_identity,generation_identity. Contract r4-hierarchy-v1, version1;
seed canonical uint64 decimal String0..18446744073709551615. config preserves
ALL9 fields and scalar types; no silent defaults or numeric normalization.
world_id equals ledger.current.world_id, including valid numeric token "1".

Each request EXACTLY4 fields: ticket,chunk_key,chunk_coord,request_key.
ticket is ALL4 unchanged chunk_key,ticket_id,first_epoch,first_plan_key.
chunk_coord EXACTLY {x,y}, canonical signed decimal Strings reconstructed with
public ChunkCoord.from_strings; existing ±1099511627775 bounds remain unchanged.
chunk_key = world_id + "/" + ChunkCoord.key() = ticket.chunk_key.
Exactly one row per ledger.started, in identical lexical chunk_key order.
No kept/resolved/cancelled/deferred request, reprioritization or extra admission.
Empty started yields valid empty requests while full provenance is still checked.
No extra top-level envelope key or recursive generator/object references.

## Identity encoding and version binding

request_key is lowercase SHA256 of UTF8 JSON.stringify of the fixed Array
`[CONTRACT,VERSION,ticket.ticket_id,generation_identity,chunk_key]`, compact and
without trailing LF. Dictionary insertion order is never identity input.

Existing config identity is unchanged: SHA256 JSON Array in field order
version,chunk_cells,cell_metres,max_surfaces,active_radius,unload_radius,
max_live_chunks,jobs_per_frame,local_cell_limit. Float1.0/2.0/4.0 remain floats.
Generation identity is exclusively public Generator.identity(); the independent
oracle hashes `seed|generator|r4-hierarchy-v1|world_id|config_identity` as UTF8.
Generator version is bound by strict supported1 and the existing versioned
contract; no new field is inserted into the frozen generator hash.
Seed/world/full configuration changes alter generation provenance and request
keys; ticket/coordinate changes bind request identity. Unsupported versions fail,
never fabricate v2 goldens. Seed is input, not a secret, WorldDescriptor or Save ID.

## Reconstruction and accepted local provenance limit

create validates Ledger through its public valid()/as_data() and snapshots it.
Reconstruct WorldSeed.create, WorldGenerationConfig.from_data and public
HierarchicalWorldGenerator.create(seed,config,ledger.current.world_id,1).
Check valid(), identity() and full typed config equality. Generator sample(),
border(), generate() and private state/helpers are NEVER used by this envelope.

The private snapshot checker reconstructs both stored Streaming sources through
public Config/Coord/Streaming factories and compares ALL12 fields recursively,
including exact key sets, scalar types, list order and values. It duplicates only
the frozen Ledger-v1 LOCAL immediate-step semantics: bounded previous checkpoint,
epoch, ticket ID/epoch/plan binding, compatible complete configs/worlds,
resident-first resolved/kept/cancelled, public complete Batch order minus kept,
started/deferred, active-only capacity, and full Ledgerkey/12-field comparison.
That recomputation validates the Ledger snapshot; it does not reschedule requests.
Bootstrap is additionally compared to public Ledger.bootstrap; an epoch1
predecessor is compared to its public bootstrap checkpoint. All5 envelope fields
and all7 generator/full request fields are rederived and compared, not just hashes.

Coordinator explicitly accepted this bounded private boolean/data comparison.
It creates NO Ledger object from a dictionary and calls NO foreign private API.
Higher-epoch snapshots cannot be publicly rebuilt as typed Ledger objects from
their bounded checkpoint alone; complete history is deliberately absent. Full
public factory replay in tests uses complete fixture input sequences, not a
claimed wire reconstruction capability of arbitrary snapshots.

Private coherent synthetic checkpoints are NOT historical factory-origin proof.
Ledgerkey/ticket/request hashes are neither signatures nor authenticity, trust
boundaries, authority, completion or cancellation tokens. This is not a wire,
save, multiplayer or security contract. A future external input boundary needs
its own separately accepted authoritative contract. Duplication of local Ledger
validation is an explicit maintenance cost accepted to preserve Freeze17.

## Validation and retained attempts

Independent Python Integer/SHA256 oracle:46 full public-input chains,258 complete
Envelope/Ledger/Generator/Request snapshots,638 request rows, plus2 synthetic
MAX-1/MAX epoch snapshots.100 empty-start steps include92 with kept tickets;
started158/kept180/resolved50/cancelled51/deferred111 nonempty steps,136 cases
with negative request coordinates and40 with domain-edge request coordinates.
All5 seed boundaries0/1/2^63-1/2^63/2^64-1,4 chunk sizes,5 float cell sizes,
jobs1..8/radii1..4 and operational config/world binding are covered.

Tests compare full fields and public replay, dictionary/resident permutation,
started-only order, canonical Coord, independent factory/source/output isolation,
missing/extra/null/type-corrupted fields, version rejection, malformed seed,
duplicate/event/row/reordering/ticket/binding errors and empty-set provenance.
Explicit test-only private fault injection is never an input API. Synthetic
epochs demonstrate local acceptance only, not complete bootstrap history.

Import1 session30134 Exit0/3.464s; no import errors.
Focused1 terminal Exit0/0.542s but **FAIL**: source line16 used inferred snapshot
type on Variant ledger. Compile error and consequent invalid calls mean its
93/0 partial summary is NOT PASS. Original source/log preserved. Coordinator
authorized ONLY `var snapshot: Dictionary = ledger.as_data()` and Focused2.
Focused2 session59778 Exit0: **5,922 checks/0 failures in7.541s**, no script errors.
Oracle1 passed; no oracle/golden repair. Exact one-line correction retained.
Exactly one necessary aggregate PASS136,420 Godot/27Python in430.585s;
unchanged90s/Suite. Failed preparatory audit and authorized correction recorded below.

## Preservation and scope

New source/test plus2 UIDs only; tools/check.py adds exactly1 suite, audited
separately from frozen algorithms. All17 previous contracts and69 previous
algorithm/source/test/UID hashes remain byte-identical.25,998 current source
entries;25,993/25,994 prior entries unchanged, only runner+1, zero deletions.
No production caller or proven dead code to remove. Envelope -> public Ledger,
Streaming/Batch, Config, Seed, Coord, WorldContract and Generator create/identity.
No dependency, worker/thread/queue/Manager/SceneTree/Clock/generation execution,
Chunkdata/WorldChunkState/cancellation/result admission/production/save addition.
Existing aggregate generator tests remain unchanged; new focus performs none.

WORLD-008 stays open: INT cell_metres1/2/4 remains rejected. No contour traversal,
region content/biome/environment/route/resource/tile/graph/asset work. R3/R4 partial;
HEIGHT-01/LIGHT-01 FAIL, fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; all37 acceptance
rows unchanged. Checker4/receiver24 remain deferred. World art Planned0/500;
Moosling M4. All Shell runtime after acceptedR4/M2, multiplayerM7, hardware/exportM8.
Preserve animation/quality_v5/body-rift/HQ-v3HUD/input/physics/camera/skills/saves.
Recovery only by per-file comparison against newer legitimate work, never whole
checkout restore. Static/automated evidence is not visual/traversal/streaming/
persistence/multiplayer/hardware/export or human acceptance.

## Next coordinator-selected package — Planned (superseding micro-batch)

The coordinator changed the next scope AFTER this Goal completed and BEFORE any
successor was created. User priority is visible, testable progress. Exactly one
read-only successor: **Duskroots R4 – sichtbarer Welt-Vertical-Slice**.
Plan a coherent chain from Seed/Config/Envelope through bounded synchronous
Chunk generation, validated results, fail-closed admission/lifecycle in existing
ChunkManager and WorldRoot binding to visible deterministic terrain and a player
starting on a loaded area. Result-Batch is an internal candidate contract, not
an independent autonomous endpoint or another micro-session chain.

Before Goal/files/tests, provide exact runtime boundaries, generation/Chunk budgets,
main-thread/threading decision, render bridge, player spawn/readiness, test and
performance evidence, rollback and fail-closed admission as a read-only Decision
Point. Existing18 contracts frozen. No inventory/houses/NPCs/mobs/assets/save/
multiplayer/Shell menu before its gate, incidental WORLD-008 fix or R3 overtesting.
No runtime implementation in this Envelope writer. The former isolated Result-Batch
successor was NOT created. Completed FINAL/Goal, terminal operations, EXTERNAL
coordinator archival AFTER FINAL and fresh release gate successor action.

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

### Final static and terminal checkpoint

Final audit PASS:38 synchronized documents,562 local file links,29 heading links,
zero missing targets;37 acceptance rows,17 frozen contracts and69 old source/
test/UID hashes unchanged.25,998 entries identical to pre-Focused2 and actual
pre-aggregate manifests;74 tracked hashes include73 source/test/UID plus separate
runner. Only new source/test+2UIDs and runner+1 suite; zero deletions. Shell
canonical decisions and8 phase suffixes retained, UIDs unique, no production caller.
Exactly Aggregate1 terminal Exit0:136,420Godot/27Python PASS430.585s;29.393sPython.
Focused2 terminal5,922/0 PASS7.541s. Failed Focused1 and Audit1 plus the separately
approved minimal corrections retained without falsely promoting their results.
No new generator execution or gameplay/readiness/visual/hardware/save acceptance.
All import/focus/audit/aggregate operations terminal, no owned job/worker/subagent/
monitor or autonomous background continuation. Only prior editor7826 and existing
services; user saves never read/copied. No further source edits or runtime tests.

Actual context: root AGENTS/README/documentation conductor, complete master/
technical paper/AI contract/rebaseline/matrix, current-state/open-work/risks and
latest logs/issues/FINAL including Shell, world-generation/world-building/testing
conductors, Ledger/hierarchy contracts, public Ledger/Streaming/Batch/Config/Seed/
Coord/WorldContract/Generator sources and relevant tests/runner/call sites.
Frozen17 verified by exact hashes; historical test literals inspected as data.
Data/README and Sources/README absent. Unrelated art authoring, Design and MCP
workflows not loaded. No subagents; one bounded module did not justify extra cost.
Documentation updated in38 canonical/domain/status/issue/progress/test/handoff
files, not the17 frozen contracts. Whole-checkout restoration prohibited.

Implementation, independent verification, necessary regression, preservation/
caller/dead-code/link/status audits and terminal documentation checkpoint achieved.
Close the bounded Goal truthfully BEFORE creating exactly the coordinator-selected
read-only visible-world Vertical-Slice successor. Successor creation is outside Goal criteria.
Then append its ID, request EXTERNAL coordinator archival AFTER completed FINAL,
send FINAL and stop. New activity requires fresh gate/preservation reconciliation.

### Goal closure, supersession and sole waiting successor

Bounded Envelope Goal complete after1384s (about23minutes), after implementation,
independent verification,one aggregate,documentation and terminal final audit.
Before successor creation the coordinator relayed the user's visible-progress
priority: the isolated Result-Batch micro-successor is explicitly superseded.
NONE of that former successor was created. Only minimal coordination/handoff
wording changed after Goalclosure; source/tests/UIDs/runner unchanged and no
additional tests. Fresh source/Freeze17 equality confirmed after that change.

Exactly ONE successor created after Goalclosure in saved Farming/local:
`01a09747-4039-79b1-831f-f6def6c0d295`,
“Duskroots R4 – sichtbarer Welt-Vertical-Slice”.
Complete current prompt retained in external checkpoint
`successor-verticalslice-prompt.txt`; prior Result-Batch prompts are superseded
historical evidence, not execution authorization. New task starts read-only,
without Goal/files/tests, and plans the coherent generation/admission/WorldRoot/
visible-terrain/player-readiness slice with internal data contracts. Its Decision
Point and fresh external release precede any implementation.

Successor waits for this actual completed FINAL, all owned operations terminal,
Goalcomplete, coordinator EXTERNAL archival AFTER FINAL and fresh sole-writer
release. This writer must not self-archive, edit sources or run further tests.
After successor-ID finalization, request external archival, send FINAL and STOP.
