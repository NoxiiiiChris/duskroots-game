# R4 terrain edge / contour data v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for this bounded sample-classification contract. R4
remains `Partially Implemented`. Entry was recorded as Planned before edits. This is a bounded pure-data package,
not full R4, organic terrain, collision or renderer acceptance.

## Entry, ownership and exit fixed before source edits

Writer `01a095f2-fec4-7a61-98fc-0ddc1fedb954` verified predecessor 01a095e5's
completed final turn; coordinator 01a07c34 confirmed terminal Goal, no operations
and external archival before this writer created its own rotation-scoped Goal.
Mandatory bootstrap, world-generation/building/testing domains, actual Surface,
TileDescriptor, SurfaceConnector, WorldAddress, configuration and generator
callers were inspected. No Data/README.md exists. No subagent is necessary.

The six predecessor source hashes match. External pre-edit checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-contours-20260912-161119/`.
It contains 24,214 source/art/tool hashes, 184 selective document/world-source
copies, 79 old aggregate logs, predecessor hashes and the 37 acceptance rows.
Only reviewed individual-file recovery is allowed; no whole-checkout restore
or protected user-save access.

Source scope: new `game/scripts/world/terrain_contour_data.gd` + UID,
new `game/tests/test_terrain_contour_data.gd` + UID, and one suite registration
in `tools/check.py`. No changes to r4-hierarchy-v1, its goldens, WorldChunkState,
Surface, TileDescriptor or SurfaceConnector. Existing generator output remains
byte-identical; no descriptor is attached to its chunks or any production path.

Exit: independent fixed classification/identity vectors, positive/negative/far
border and corner equality at all chunk sizes, generation/reconstruction order,
random-domain and mutation isolation, invalid-input rejection, focused and
aggregate checks, source preservation/caller audit and synchronized documents.
All 37 full acceptance rows remain unchanged, including full TERRAIN-02/GEN-03
NOT_RUN. Retain failed attempts. Rotate at this bounded data checkpoint.

## Frozen contract: r4-contours-v1

This contract has its own version 1, distinct from generator/schema version 1.
Identity is SHA-256 of `r4-contours-v1|` followed by the full frozen generator
identity. Snapshot seed/config/world using existing factories. Reject unsupported
versions, malformed config/seed, invalid or foreign/non-ground addresses.
Use only existing generator `sample` and `border` APIs; no copied noise model.

`cell(address)` returns a fresh derived data envelope for an existing ground
WorldAddress: contract/identity, four corner samples, four canonical edges,
contour classifications and one existing TileDescriptor serialized by as_data.
The descriptor retains address, NW sample lowland/upland, earth and variant 0;
contour_id is `r4c1_band` or `r4c1_contoured`. These names apply only in this
versioned envelope; they do not replace the generator's `heightfield` descriptor.
No parallel chunk/surface/address model, connectors or traversable surfaces.

Four samples are NW, NE, SE, SW. Cell domain is half-open; samples include its
closed east/south boundary. Only these four locations influence classification.
At the global maximum closed boundary, the generator's border API supplies the
sample; no out-of-range WorldAddress is manufactured. No extra neighbor chunk
is generated/loaded. Border API uses exactly size+1 locations, at most 65;
closed-corner lookup may compute a bounded existing border list, never a halo
or recursively generated chunk. No cache, engine RNG or global float identity.

Canonical edges increase X (horizontal) or Y (vertical), including south/west
edges; they are never oriented by the querying chunk. Corner key contains the
derived identity and exact decimal X/Y. Edge key adds axis to its low endpoint.
Owner is the chunk containing the low endpoint under existing floor division:
on a seam, the positive-side chunk; corner seams choose the southeast chunk.
Clamp only the closed outermost coordinate to LIMIT to retain a valid owner.
Ownership is a future single-publication rule, not current scene/lifecycle code.
Queries on either side contain identical records and owner keys. Shared corner
intersections use the corner key so endpoint contact cannot become two points.

Contour levels are every 250 mm within the inclusive min/max of sampled
heights. v1 accepts only integer heights in [-2100,2100], the current hierarchy's
mathematical bound (macro [-2000,2000] plus region [-100,100]). At most 17
levels are emitted. No float conversion or configurable threshold is present.
For each level, four bits NW/NE/SE/SW mark height >= level. Record exact equality
bits separately. Alternating masks 5/10 with no equality are `saddle_unresolved`;
any equality is `degenerate`; other masks are `regular`. These classify samples,
not connected curves, meshes, slopes or shore/water gameplay.

Each edge includes endpoint heights and signed delta_mm. Its inclusive levels
have either `coincident` endpoints or an exact reduced rational t=n/d along
the canonical edge. Endpoint intersections t=0/1 use the shared corner key;
interior keys use edge key plus contour level. Fractions describe linear
interpolation of sampled endpoints only, not the unsampled bilinear field or
authoritative collision geometry. Saddle/degenerate connectivity remains
explicitly unresolved; no implicit diagonal, triangle or bridge is selected.

## Preserved acceptance boundaries

R3 and R4 remain Partially Implemented. Four checker flips and 24 Compatibility
receiver failures remain deferred under [the user decision](R3-render-deferral-R4-data-entry.md):
no graphics probes, threshold changes or repairs. HEIGHT-01/LIGHT-01 FAIL;
full ART-03 NOT_RUN. World art Planned 0/500, Moosling M4. No renderer,
streaming/rebase/save attachments, population, assets, physics, input or HUD edits.
Saddle resolution, connected contours, contour-family asset compatibility,
traversal, visual/human, multiplayer, hardware and export evidence remain absent.

## Final evidence and scoped caller audit

Focused attempt 1: 223/223 PASS. Final attempt 2: 228/228 PASS after adding
independent full-envelope golden, endpoint and coincident-edge cases. No failed
attempt or terrain repair. Required aggregate exit 0: 6,494 Godot / 27 Python
PASS (28.779 s Python); import and Asset Lab smoke PASS. Existing generator
suite independently retains 117/117 PASS and all original goldens.

Python unbounded-integer/SHA-256/Fraction oracle reuses the preserved independent
v1 height oracle, not Godot output. Derived identity (max uint64 seed, 8 cells):
`6146ae9980ef7b2ce15d053e55047a15ce12d7f11506a5b05a37fc93c612e6a3`.
Full canonical cell envelope at (-55,0):
`e47900dee1c3ae4088c3289c58f2873191849f0ccb2bdd31e75bb6856b08c91e`.
Heights [-1245,-1260,-1261,-1246] cross -1250 mm with mask 9 and north/south
fractions 1/3 and 4/15. The nonempty crossing on a negative chunk seam is
checked explicitly. Endpoint fractions 0/1 and 1/1 share the exact corner key;
coincident 250-mm edge at (-204,-369) remains an interval, never divided by zero.

All 14 mixed masks plus uniform/no-contour, equality/degenerate and alternating
saddle cases, negative level rounding, 17-level bound and strict invalid
arrays are tested. Borders/corners match at four chunk sizes, positive/negative,
far and all outermost sign combinations. Fresh-instance/reversed calls and two
test threads equal serial output; this does not validate production loading,
worker lifecycle, persistence or rebasing. Caller/result mutation and independent
random-domain activity cannot poison subsequent data.

Only test_terrain_contour_data calls TerrainContourData; that module alone adds
an isolated sample/border caller of HierarchicalWorldGenerator. No scene or
production WorldRoot/ChunkManager references either module. No dead source was
deleted; existing contracts and v1 generator remain used and byte-preserved.
24,213/24,214 prior source/art/tool entries unchanged; only tools/check.py has
one suite-registration edit. Exactly four source/UID files added. External
preservation.json and final-source-hashes.json record the exact audit.

## Exactly next smallest package and rotation

This independently reviewable data package is the rotation boundary. Do not
start another slice here. Next is bounded pure-data contour connectivity only:
first define saddle/equality handling and segment publication ownership; retain
explicit unresolved states until a qualified deterministic policy exists.
Preserve both v1 contracts/goldens and give any new semantics an explicit
version. Reuse existing addresses/derived edges, no competing world model.
Independent topology/negative/edge/corner/order/invalid-input evidence, focused
regression, preservation and synchronized docs are required before that next
checkpoint. No production geometry, renderer, traversal, streaming/save/rebase,
assets or population. The R3 visual deferral remains binding.

Successor must verify completed predecessor FINAL, terminal bounded Goal, no
operation and coordinator-confirmed external archival before any mutation/test.
Follow Documentation/archive/session-rotation-protocol.md and set its own Goal.
