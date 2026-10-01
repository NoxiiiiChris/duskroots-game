# R4 RegionDescriptor-v1 decision — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: contract decision `Implemented`; descriptor implementation `Implemented` with focused and aggregate evidence.
Contract fixed before Region source or test edits. R3/R4 remain Partially Implemented.

Writer 01a096d7-7a36-73e1-b798-991480cd8256 entered after predecessor
01a096c2 completed FINAL/Goal and all operations, external archival AFTER FINAL
and fresh coordinator01a07c34 sole-writer release. Separate animation completed/
idle and never contacted. Shell planning is authorized baseline; all its runtime
remains Planned after accepted R4/M2. Passive process check retains editor7826.
All25,974 predecessor entries and50 R4 hashes match;135 before copies verified at
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-region-v1-20260912-202055/`.
All twelve prior R4 contracts/sources/UIDs/goldens frozen. Per-file recovery only.

## Accepted decision before source edits

[MacroRegion-v1](R4-macroregion-v1-decision.md) exposes three distinct identities:
G=generation_identity (hierarchy), I=identity (MacroRegion contract plus G),
P=region_key (concrete macro coordinates plus G). Coordinator explicitly accepted
I for factory identity and requires P for the concrete region key. The full
fresh parent descriptor is retained. All proposed API/schema fields accepted.

## Frozen versioned schema, factory and encoding

Contract r4-region-v1, version1; independent bounded WorldSeed domain `region`.
Let R be canonical decimal global region_x,region_y, joined by one comma.
Exact UTF-8 encodings without whitespace or trailing newline:
identity=seed.domain_hash('region','r4-region-v1|'+I).
region_key=seed.domain_hash('region','r4-region-v1|'+P+'|'+R).
These are generation/content provenance, NOT persistent Save/WorldDescriptor IDs.
Full config including operational fields deliberately changes provenance.

One RefCounted RegionDescriptor; Variant-guarded from_address(seed,config,world,
address,version=1,macro_version=1,generator_version=1) and from_chunk with coord
instead of address. Validate strict integer supported versions, existing valid
seed/config/address/chunk and world token. Ground only, matching supplied world.
Construct and validate its private parent through the unchanged MacroRegion
factory. Parent owns existing seed/config/world snapshot; Region snapshots its seed and
records I/P. Revalidate parent I/P against those recorded bindings and recompute
parent hashes with the Region seed to reject valid-but-foreign mutation. No private
parent fields consumed as API, no external parent or wire-deserialization API.

as_data has exactly10 fields: contract,version,identity,region_key,macro_region,
region_x,region_y,size_cells,nominal_bounds,valid_bounds. macro_region is the full
fresh unchanged13-field MacroRegion-v1 output, including its concrete P key.
Versions/size are integers; region coordinates and bound endpoints canonical
signed decimal strings; hashes lowercase SHA256. Bounds have exactly min_x,
min_y,max_x,max_y; max exclusive. No duplicate top-level world/generator model.

Only Generator.REGION_CELLS=64 defines size. Global region coordinates use
ChunkCoord.floor_div(global_cell,REGION_CELLS). Bounds nominally [r*64,(r+1)*64)
on each axis. Require containment inside validated parent nominal bounds and
nonempty intersection with its valid_bounds. Full macro has4x4 regions because
canonical256/64=4. All allowed chunk sizes divide64; a valid whole chunk maps
to one region. Never construct an out-of-domain WorldAddress at partial edges.
Revalidation bounds coordinates BEFORE multiplication, checks parent validity,
seed binding and parent containment. Invalid new/mutated snapshot returns false,
empty identity/key/Dictionary. Every output is fresh and deeply isolated.

## Validation and scope

Independent complete Integer/SHA256 goldens, negative coordinates, -1/0,63/64,
255/256, extremes/partial clipping, all chunks, parent binding, seed/config/world/
versions, reconstruction/order, random-domain/global-RNG and mutation isolation;
fail-closed hostile inputs. Measure focused runtime before exactly one necessary
aggregate with unchanged90s suite limit; no unapproved retry. Preservation,
caller/dead-code, links/status/37 unchanged acceptance rows and synchronized docs.
Bounded Goal before source edits includes only this package and terminal FINAL;
successor creation follows Goal closure, outside fulfillment criteria.

No region contents, biomes/environment/routes/resources/tiles/graphs/streaming/
saves/rebase/rendering/assets/production, animation, Shell runtime or R3 graphics.
Contour statistics ended. Full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN;
HEIGHT-01/LIGHT-01 FAIL; four checker pixels/24 receiver failures deferred.
World art Planned0/500; MooslingM4, multiplayerM7, hardware/exportM8.

## 2026-09-12 — RegionDescriptor-v1 completed bounded checkpoint

Implemented pure typed64-cell RegionDescriptor with full fresh MacroRegion-v1
parent, nominal containment and valid-domain intersection. Schema and I/P encoding
were coordinator-approved before source changes; bounded Goal set. No contents,
production attachment, private parent API, new dependency or old algorithm edit.
Import1 session68475 Exit0/3.451s; Focused1 session39657 Exit0:
**15,067 checks/0 failures in6.472s**.654 complete independent Integer/SHA256
goldens;299 frozen MacroRegion oracle outputs independently reconstructed exactly.
All4 chunks/5 cell sizes, 4x4 nominal tiling across negative/full macros, X/Y
seams, extremes/clipping, parent/seed/config/world/version, reverse reconstruction,
dictionary order, domain/global-RNG and caller/result/private mutation isolation.
Hostile/unsupported input and forged parent/region coordinates fail closed.
Exactly one necessary Aggregate1 session85755 Exit0: **72,801 Godot/27
Python PASS**, 29.255s Python/401.993s entire run. Import and
Asset Lab smoke PASS. Unchanged90s per-suite limit; no retry or failed own
runtime attempt. Import1, Focused1 and Aggregate1 are terminal.
Twelve prior R4 contracts and old sources preserved; runner+1 suite and4 new
source/test/UID files only. Shell decisions/phase gates and legitimate animation
baseline retained. R3/R4 remain Partially Implemented, all37 acceptance rows
unchanged; four checker pixels/24 receiver errors deferred. No R3 graphics,
Shell runtime, animation, user-save access, assets or production world work.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-region-v1-20260912-202055/`.

Next only coordinator-selected bounded Chunk-Streaming Target Plan v1, pure
data required/request/retain/evict sets under active/unload Chebyshev radii.
No implementation here; successor waits for FINAL/Goal/terminal/external archival
and fresh release. Full exact next scope is in the Region contract and handoff.


## Next smallest package — Planned by coordinator

After this Region checkpoint, the semantic descriptor stage pauses. Exactly one
successor: “Duskroots R4 – begrenzter Chunk-Streaming-Zielplan v1”. No work on it
in this slice. Entry requires completed FINAL/Goal, terminal owned operations,
coordinator external archival AFTER FINAL and a fresh sole-writer release.

Pure typed deterministic data plan, no WorldRoot/ChunkManager/SceneTree/worker/
thread/save or production attachment. Inputs: validated config, world token,
central ChunkCoord and bounded validated same-world resident ChunkCoords.
Use Chebyshev square neighborhoods already implied by config.valid/max_live_chunks:
required is every valid chunk within active_radius; request is required not
resident; retain is resident within unload_radius; evict is resident outside.
Residents between active and unload are retained, never newly requested there.
Separate lexical canonical required_keys/request_keys/retain_keys/evict_keys,
unchanged input/config provenance and plan_key. Exact schema/identity/world binding/
edge-clipping rules before source, precise coordinator decision for ambiguity.
No invalid/wrapped coordinates; duplicate/mixed-world/overcapacity/malformed inputs
fail closed, input sets untouched. Independent complete integer oracles across
active_radius1..4/all chunks/hysteresis/negatives/extremes/empty/full/reordered/
mutated data. Freeze all13 then-existing R4 contracts/sources/UIDs/goldens; focused,
exactly one necessary aggregate and preservation/caller/dead-code/links/status/docs.
No priorities/queues/timers/cancellation/generation/chunk data/terrain/prefetch/
retry policy, content, R3 graphics, animation, Shell runtime or production streaming.

### Final static checkpoint

38 synchronized documents,486 local file links and24 heading links; zero missing
targets. All37 acceptance rows and all TWELVE prior R4 contracts/algorithms/UIDs/
goldens byte-identical.54 final R4 hashes;25,978 source entries unchanged across
aggregate and final audit;25,973/25,974 previous entries unchanged, sole old source
change is runner+1 suite. Four new source/test/UIDs, zero deletions, unique UIDs.
Shell decisions and8 phase suffixes preserved. No new production caller.
Import1/Focused1/Aggregate1 terminal; no background job/subagent/monitor, editor7826
untouched. Focused15,067/0 PASS6.472s; single aggregate Exit0:72,801 Godot/27Python
PASS,29.255s Python/401.993s full run. Zero failed own runtime attempts/retries.
Implementation, independent validation, necessary regression, synchronized docs
and complete terminal rotation checkpoint achieved. Close bounded Goal before
sole successor creation; no further source changes or tests in this task.
