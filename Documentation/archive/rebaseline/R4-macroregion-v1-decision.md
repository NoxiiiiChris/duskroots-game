# R4 MacroRegion-v1 decision draft — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: contract decision `Implemented`; descriptor implementation `Implemented` with focused and aggregate evidence.
Coordinator 01a07c34 explicitly accepted option A in all four rows below after
reviewing this draft. R3/R4 remain `Partially Implemented`.

## Entry and verified facts

Writer 01a096c2-ab19-7182-b6ab-b144b1485c2a received coordinator 01a07c34's
fresh sole-writer release after Counts predecessor 01a096b2 completed FINAL,
completed its Goal, ended its operations and was externally archived.
Separate animation was confirmed completed/idle and was never contacted.
Passive process inspection found the existing editor PID7826 and services.
Application-Shell planning is the authorized baseline; all Shell runtime remains
Planned after accepted R4/M2. No R3 graphics or animation work.

Fresh comparison: all 25,970 predecessor source entries and 46 R4 hashes match.
107 verified selective copies (82 initial, 25 additional documentation copies
before their edits) and source/hash manifests are outside game at
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-macroregion-decision-20260912-195859/`.
All eleven previous R4 documents, algorithms, source/UIDs and goldens are frozen.
Recovery is individual-file only; no whole-checkout restore or user-save access.

The [frozen hierarchy contract](R4-hierarchical-data-v1.md) and
[generator](../../../game/scripts/world/hierarchical_world_generator.gd) specify
256-cell macro lattice spacing, 64-cell regional spacing and floor division of
global integer cell coordinates. Samples expose `macro` as `mx,my` but no
independent typed semantic region descriptor or globally scoped region key.
[WorldAddress](../../../game/scripts/world/world_address.gd) provides validated
global integer cells; [ChunkCoord](../../../game/scripts/world/chunk_coord.gd)
provides floor division and the signed domain. All allowed chunk sizes
8/16/32/64 divide 256, so each whole valid chunk lies in one macro lattice cell.

There is no named RandomDomain type in current world source. The existing API
is [WorldSeed.domain_hash](../../../game/scripts/world/world_seed.gd), using bounded
token strings. Keep this API and independent namespaces, without a new RNG.
The current generator identity includes seed, world, hierarchy contract and
the full [config identity](../../../game/scripts/world/world_generation_config.gd),
including operational fields. Sample macro coordinates do not include them.
Existing hierarchy tests explicitly separate unchanged global samples across
chunk sizes from changed factory identity across config values.

## Accepted decisions before source edits

| Rule | Option A: conservative bounded v1 proposal | Option B and trade-off |
|---|---|---|
| Semantic extent | Adopt each existing 256-by-256 lattice cell as one semantic MacroRegion; `(floor(x/256),floor(y/256))`, half-open extent. Reuse `MACRO_CELLS`, do not invent a new size. | A semantic region spans multiple lattice cells or uses another shape. Requires a new product-scale/topology rule; no such value is currently specified. |
| Stable identity | Bind the new contract identity to the complete existing generator identity; region key binds that identity plus decimal macro coordinates. Stable under order/reconstruction, deliberately changes with ANY config change. | Separate persistent spatial identity from generator provenance; operational settings or chunk partition need not change region identity. Requires an explicit list of identity-bearing fields and compatibility semantics. No such projection is currently canonical. |
| Address scope | Ground-only addresses, matching hierarchy sample validation; chunk input means its ground horizontal footprint. Foreign world, invalid and non-ground addresses fail closed. | All valid surfaces at the same horizontal address share a region. Suitable for a horizontal semantic domain, but expands beyond current ground-only sample semantics. |
| Domain-edge extent | Describe the nominal 256-cell half-open lattice extent, plus its intersection with the valid address domain if bounds are exposed; never manufacture out-of-range WorldAddress values. | Reject partial edge regions, or expose only clipped bounds. Rejection would leave valid boundary chunks unmapped; clipped-only extent needs explicit distinction from lattice size. |

Coordinator selected A in each row. In particular, a config-bound key
must not be advertised as a persistence identity surviving config changes.
No region contents, biome assignment or future compatibility behavior follows.

## Frozen MacroRegion-v1 schema and API

Contract `r4-macroregion-v1`, version 1; hierarchy contract/version remain
`r4-hierarchy-v1`/1. The sole size source is Generator.MACRO_CELLS (256).
New domain token: `macro-region`, used through WorldSeed.domain_hash only.
Let G be the unchanged existing hierarchy factory identity and M be canonical
decimal `macro_x,macro_y`. Exact UTF-8 hash encodings, with no whitespace:

- identity = seed.domain_hash(`macro-region`, `r4-macroregion-v1|` + G).
- region_key = seed.domain_hash(`macro-region`, `r4-macroregion-v1|` + G + `|` + M).

These are generation provenance/content identities, NOT persistent spatial
world identities. Any full-config identity change deliberately changes both.
No random value or region content is generated; independent domains are not read.

One RefCounted `MacroRegionDescriptor` has two static factories returning a
typed descriptor or null: `from_address(seed,config,world,address,version=1,
generator_version=1)` and `from_chunk(seed,config,world,coord,version=1,
generator_version=1)`. All external parameters use Variant guards before typed
access; versions require strict TYPE_INT 1. Accept only actual valid canonical
WorldSeed/WorldGenerationConfig/WorldAddress/ChunkCoord objects, a valid world
token and ground address whose world equals the explicitly supplied world.
Chunk factory supplies the same explicit world and constructs its validated
ground origin. Foreign-world addresses fail closed before mapping.
Objects with missing/malformed nested state fail closed before computation.

Factories snapshot seed/config/world and derived integer macro coordinates;
later input mutations cannot alter a descriptor. `valid()`, `identity()`,
`region_key()` and `as_data()` revalidate the snapshot; invalid snapshots return
false/empty string/empty Dictionary. Unconfigured .new() is invalid. There is no
wire-deserialization API, shared cache, long-lived generation worker or source
address retained in the descriptor. Output mutation cannot poison future output.

as_data returns exactly 13 fields: contract, version, generator_contract,
generator_version, generation_identity, identity, region_key, world_id,
macro_x, macro_y, size_cells, nominal_bounds, valid_bounds. Macro coordinates
are canonical signed decimal Strings; versions/size are integers; identities
are lowercase SHA256 hex. Bounds each have exactly min_x,min_y,max_x,max_y as
signed decimal Strings; max is exclusive. Nominal bounds are macro coordinates
times 256 through that origin plus 256. Valid bounds intersect the nominal box
with [-ChunkCoord.LIMIT*chunk_cells,(ChunkCoord.LIMIT+1)*chunk_cells) on each
axis. Require a nonempty intersection. All arithmetic uses bounded int64;
partial negative-domain regions remain valid without out-of-range addresses.
Chunk mapping agrees with every owned ground cell because 8/16/32/64 divide
256. A change in cell_metres changes config provenance, never lattice cell units.

The above schema/token/encoding/validation/version decisions were recorded
before source changes and before the bounded implementation Goal. Earlier
decision-only inspection ran no runtime tests or aggregate.

## Planned verification and unchanged scope

Test negative coordinates, seams, all four chunk sizes and five cell sizes,
seed/config/world/version binding, domain extremes/partial edge extents,
order/reconstruction, random-domain and mutation isolation, and fail-closed
inputs against an independent integer/SHA256 oracle. Measure the focused suite
before exactly one necessary aggregate, preserving the 90-second suite limit.
Preservation/caller/dead-code/link/status checks accompany source work.

All 37 acceptance rows remain unchanged; full GEN-01/03, TERRAIN-02 and ART-03
NOT_RUN, HEIGHT-01/LIGHT-01 FAIL. Four checker pixels and 24 receiver failures
remain deferred. World art Planned 0/500, Moosling M4, multiplayer M7,
hardware/export M8. No further contour-statistics/query microslices, biomes,
resources, routes, settlements, rifts, contour geometry, tiles, streaming,
saves, rebasing, renderer, assets or production. No second roadmap.

## Focused evidence and retained failed attempts

Import1 session95542 Exit0. Focused1 session7406 failed one invalid positive
fixture and then the harness dereferenced null in reconstruction. The owned
Godot process16586 was safely terminated; exit -15 after36.77s. This is a
FAIL/aborted attempt, not PASS. Its complete log and result remain retained.
Coordinator authorized exactly one diagnostic focused retry with fail-safe
fixture reporting. Focused2 session10159 Exit1:8,862 checks/2 failures in1.11s,
no script error; fixture289 and its reverse reconstruction rejected at config
construction. The initial fixture supplied TYPE_INT cell_metres=1, rejected by
existing Config.valid's allowed-value comparison. No descriptor output mismatch
or production-source defect was observed. Original oracle/goldens retained.
Coordinator explicitly allowed correcting only that fixture to Float1.0.
Focused3 session72052 Exit0: **8,871 checks/0 failures in1.193s**; source and
old algorithms unchanged. Both earlier failed attempts remain evidence.

299 complete independent Python integer/SHA256 outputs cover all4 chunk sizes
and5 float cell sizes, -1/0 and multiples of256, all four extreme-domain corners,
partial negative edges, operational config fields, max seed and long world IDs.
Full typed output comparison, hierarchy sample agreement, reverse reconstruction,
all5,440 owned cells across four chosen chunks, half-open seams, every config
field's provenance change, seed/world keys, domain/global-RNG and input/output
mutation isolation pass. Null/wrong scalar/class types, unsupported versions,
foreign/non-ground addresses, invalid locals/nested chunk/seed/config/domain and
forged internal macro overflow fail closed. No external runtime/input/visual
or persistence acceptance is implied. Separate source/reasoning review and
source edges are recorded in the external checkpoint.

## Exactly next smallest package — Planned by coordinator

After this package's complete terminal FINAL, Goal closure, external archival
and fresh sole-writer release, exactly one read-only waiting successor owns
`RegionDescriptor-v1`. Use existing REGION_CELLS=64: half-open lattice regions,
floor global-cell division, 4x4 nominal regions per full macro, explicit valid
address-domain intersection. Ground-only and same full generator/world/config
binding. Each region references its MacroRegion-v1 and proves nominal containment.
The new region content/provenance key binds its versioned contract, MacroRegion
identity and decimal region coordinates through its own bounded WorldSeed domain.
It is not a persistent spatial/Save/WorldDescriptor ID. Fix schema/encoding/API
before edits; ask coordinator if current MacroRegion contract leaves ambiguity.
Freeze all twelve R4 contracts including this one. Independently test -1/0,
63/64,255/256, extremes, all chunk sizes, seed/config/world/versions/order and
domain isolation; focused/one necessary aggregate plus preservation/caller/
dead-code/docs and terminal rotation. No region contents, biomes, environment,
routes/corridors/resources/tiles/neighbor graphs/streaming/save/rebase/rendering
or production; no contour-statistics follow-up, R3 graphics or Shell runtime.

## Completed regression

Aggregate1 session50500 Exit0: **57,734 Godot/27 Python PASS**, 29.313s Python,
395.13s whole run. Exactly one necessary aggregate, no aggregate retry.
Import and Asset Lab smoke PASS. All own import/focused/aggregate processes
terminal. No production graphics, user-save or Shell-runtime acceptance.

### Final static checkpoint

38 synchronized documents,483 local links,zero missing targets. All37 acceptance
rows and all ELEVEN previous R4 documents/algorithms/UIDs/goldens preserved.
50 final R4 source/test/UID/runner hashes;25,974 source entries unchanged across
the sole aggregate.25,969/25,970 prior entries unchanged; tools/check.py only
adds one suite. Four new source/test/UID files; no deletions, unique new UIDs.
Shell decisions and phase sections byte-preserved, legitimate animation/skills
and player/HUD/input/physics/camera retained. Source review and caller audit:
only the new focused test consumes MacroRegionDescriptor; no production edge.

Import1, focused1/diagnostic2/focused3 and aggregate1 all terminal. Focused3
8,871/0 PASS in1.193s; Aggregate1 Exit0:57,734 Godot/27 Python PASS,
29.313s Python/395.13s entire run. Both earlier focused failures and the static
JSON-order verifier error retained; no production algorithm was changed to
accommodate a fixture. No background job, subagent or monitor. Known user editor
PID7826 untouched. Implementation, independent validation, necessary regression,
documentation and complete terminal checkpoint are achieved. Close bounded Goal
before exactly one successor creation; no further source edits or tests here.

### Goal closure and sole waiting successor

Bounded Goal completed after973s (about16minutes), implementation/validation/
documentation/terminal-checkpoint criteria achieved. AFTER Goal completion,
exactly ONE read-only waiting successor created in saved Farming local:
`01a096d7-7a36-73e1-b798-991480cd8256`,
“Duskroots R4 – begrenzter semantischer RegionDescriptor-v1”.
Successor remains read-only without Goal/tests/artifacts/baselines/mutations
until this completed FINAL, terminal Goal/operations, coordinator EXTERNAL
archival AFTER FINAL and fresh sole-writer release. All twelve current R4
contracts frozen for successor. No further source edit or test in this task.
Coordinator must archive externally after completed FINAL; never self-archive.
