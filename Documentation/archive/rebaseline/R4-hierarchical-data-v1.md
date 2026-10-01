# R4 hierarchical data v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Partially Implemented` for R4. This first bounded package implements
pure content-free terrain data only. R3 remains `Partially Implemented`;
HEIGHT-01/LIGHT-01 FAIL and full ART-03 NOT_RUN are unchanged. The four checker
pixels and 24 Compatibility receiver errors are explicitly deferred under
[the user decision](R3-render-deferral-R4-data-entry.md). No further graphics run.

## Entry and source scope

Writer `01a095e5-6c13-7b32-bba6-a00d61ec8d1b` entered only after predecessor
`01a095d5-7db7-7c31-af16-bc3ffc586959` completed its final turn, completed its
bounded Goal and ended all operations. Coordinator `01a07c34-a7cd-7590-9804-3303b459da0d`
confirmed external archival and exclusive writer release. A fresh bounded Goal
was created before implementation. Mandatory bootstrap, affected world/building/
test contracts, actual types, caller paths and predecessor source hashes read.
No subagents; this narrow data package was handled by one writer.

Pre-edit scope/exit was stated before editing: isolated generator using existing
WorldSeed/config/WorldAddress/WorldChunkState; deterministic macro → region →
integer samples → Surface/TileDescriptor; fixed version; focused negative,
seam, order, domain and preservation tests; synchronize status without full
R4 acceptance. Data readiness must not imply collision/traversal readiness.

Source scope:
- new `game/scripts/world/hierarchical_world_generator.gd` and engine UID;
- `game/scripts/world/world_chunk_state.gd`: optional generation identity;
- new `game/tests/test_hierarchical_world_generator.gd` and engine UID;
- `tools/check.py`: register the focused suite in the normal headless gate.

No production caller was added. Existing WorldRoot, ChunkManager, address,
config, seed, camera, shaders, input, physics, player, HUD and assets are preserved.
No competing chunk/address/config model, new dependency or deleted source.

## Frozen deterministic contract

Algorithm `r4-hierarchy-v1`, version 1, is separate in meaning from the existing
WorldGenerationConfig/WorldChunkState schema version 1. Unsupported algorithm
versions fail closed. A future algorithm must use a new contract and explicit
compatibility work; changing v1 goldens to conceal output drift is forbidden.
The factory snapshots the validated seed/config; caller mutations cannot alter
it. Results are fresh objects; no shared cache or mutable random stream exists.

Identity uses existing WorldSeed.domain_hash with domain `generator` and
`r4-hierarchy-v1|world_id|config.identity()`. Full config identity is retained,
including operational fields; changing those conservatively changes provenance,
even when geometric samples are unchanged. Seed remains canonical uint64 decimal.
Generated chunk canonical data adds this 64-lowercase-hex generation_identity.
Empty identity preserves exact pre-existing diagnostic canonical format.
This field is provenance, not authentication or a save compatibility loader.

All logical coordinates and interpolation remain signed int64, within existing
ChunkCoord ±(2^40−1) and 8/16/32/64-cell config limits. No global Vector2/Vector3,
float32, engine RNG, FastNoiseLite or transform is used. Heights are integer mm.

1. Macro lattice spacing is 256 cells. SHA-256 domain `terrain-macro` hashes
   `r4-hierarchy-v1|world_id|macro_x,macro_y`; the first seven hexadecimal digits
   modulo 17 yield elevation `value*250−2000` mm.
2. Regional lattice spacing is 64 cells. Regional anchors inherit bilinearly
   interpolated macro heights plus domain `terrain-region` value modulo 9,
   `value*25−100` mm. Parent coordinates and remainders use floor division.
3. Address samples bilinearly interpolate the four regional anchors, with one
   integer floor after summing all four weighted products. Global coordinates
   select bounded lattice context; only small local remainders enter products.
4. Each sample exposes decimal global X/Y, macro/region IDs, height_mm and
   `lowland` below zero or `upland` otherwise. This is a minimal semantic
   hierarchy, not a finished biome/corridor/organic terrain catalogue.
5. A chunk owns exactly size² ground addresses in a half-open cell interval.
   Each receives a one-cell Surface at the sample elevation and a TileDescriptor
   with terrain above, material `earth`, contour `heightfield`, variant 0.
   No assets are resolved. Surfaces are deliberately non-traversable; no
   connectors, actors, spawns, resources, houses or inventory are emitted.

`border(coord,side)` returns size+1 ordered shared vertex samples; east/west
increase Y, north/south increase X. Neighbor borders refer to the identical
integer locations. A corner may be reported by four chunks, while cells retain
unique ownership. The closed outermost vertex at the address-domain maximum
is permitted internally; it is not a new out-of-range owned WorldAddress.
These samples do not claim matching rendered meshes/normals/colliders.

## Validation and retained attempts

Focused attempt 1: 106 checks PASS. Attempt 2: 117 checks / 1 FAIL because the
independent Python canonical oracle initially retained dictionary insertion
order, whereas Godot JSON.stringify sorts keys. The initial oracle and failed
log are retained. The oracle was corrected to sorted keys without changing
terrain code or accepting a Godot-produced hash as its own oracle.
Final focused attempt 3: 117/117 PASS. Required aggregate exit 0: 6,266 Godot
checks / 27 Python tests PASS (28.673 s Python), import and Asset Lab smoke PASS.
All executions completed. No graphical checker or backend rerun occurred.

Independent Python integer/SHA-256 golden identity for maximum uint64 seed,
world overworld and chunk_cells=8:
`9bf65f6b6cc430616f66cb05a7d6f3c5fbe9e6ffa710cc76144e716182fb8efb`.
Chunk 0,0 canonical hash:
`c1d67ff757b4a4a31cd28b4e11c035218410fb321ab3fcebd72683f5efc93bbd`.
Six independent sample goldens include negative macro/region boundaries and
±35,184,372,088,800 cell coordinates. Tests also cover full chunk ownership,
all four chunk sizes, border corners/address parity, load/generation order,
two independent test threads versus serial output, random-domain/global-RNG
isolation, snapshot/result mutation isolation and invalid inputs.

This is bounded data evidence toward GEN-01/03 and TERRAIN-02. Full mapped
rows remain NOT_RUN: no production worker lifecycle, road/landmark transition,
contour renderer, traversal, persistence, rebasing, streaming, hardware,
multiplayer, export or human/visual acceptance was executed.

## Checkpoint and next boundary

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-data-20260912-155638/`.
143 selective pre-edit document/source copies, source-before.json with 24,210
source/art/tool entries, preserved aggregate logs, four verified predecessor
hashes. Only reviewed individual file restores are permitted; no whole-checkout
restore and no protected user-save read/write.

The package ends at this independently reviewable data checkpoint. Remaining
R4 work is Planned: richer semantic contours/routes/surfaces/connectors,
asset resolver, explicit generator compatibility/persistence, production job
queues/cancellation, streaming/hysteresis, origin rebasing and collision gates.
Next smallest safe package: define/test a versioned pure-data terrain edge and
contour contract from these integer samples before any renderer or streaming
attachment. Preserve v1 goldens, half-open ownership and fail-closed traversal;
do not introduce population or resume deferred checker work.

Final preservation audit: 24,208/24,210 prior entries unchanged, exactly the two
intended existing source edits listed above; no missing files. Only generator
and test definitions/callers refer to the new generator. All 37 acceptance
rows remain unchanged. Six final source/UID hashes plus evidence hashes and
retained prior aggregate logs are stored in the external checkpoint.
