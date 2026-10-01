# R4 bounded contour connectivity v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for bounded regular-cell incidence; R3/R4 remain
`Partially Implemented`. Entry and semantics below were recorded as Planned
before source edits. This is not connected-world, geometry or phase acceptance.

## Entry and source scope fixed before edits

Writer `01a09600-64cf-7842-a12d-2ce241d5587c` verified predecessor 01a095f2's
completed FINAL. Coordinator 01a07c34 explicitly confirmed terminal Goal,
all operations ended, external archival (`archived=true`) and sole writer
release. Own rotation-scoped Goal set before mutation. Mandatory bootstrap and
world-generation/building/testing documents, actual addresses, Surface,
TileDescriptor, SurfaceConnector and callers were read. Data/ has no conductor.
No subagent is needed for this bounded single-module package.

Ten predecessor source hashes match. Verified pre-edit checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-connectivity-20260912-162631/`.
24,218 source/art/tool hashes, 115 selective copies, old test logs and all 37
acceptance rows retained. Recovery is per reviewed file only, never a whole
checkout restore or protected user-save access.

Source scope: new `game/scripts/world/terrain_contour_connectivity.gd` and
`game/tests/test_terrain_contour_connectivity.gd`, their Godot UIDs and one
suite registration in `tools/check.py`. Freeze hierarchy-v1 and contours-v1,
their independent goldens and all existing world contracts. No production
caller, attachment, renderer, traversal, geometry, assets or new dependency.

## Separate versioned semantics

Contract `r4-connectivity-v1`, version 1. Identity is SHA256 of that contract,
`|`, and the frozen contours-v1 identity. Factory snapshots through the existing
contour factory. Public `cell(WorldAddress)` reads exactly one existing contour
cell; only the four existing samples influence the result (the frozen closed
boundary adapter may read its bounded border of at most 65 vertices).

The returned envelope contains the unchanged `source` contour cell and a
separate `levels` array. Source edge/corner keys and rational intersections are
reused exactly. It neither rewrites the TileDescriptor nor attaches data to
WorldChunkState. SurfaceConnector represents travel between surfaces (ramp,
stairs, ladder, jump, portal), so it is deliberately not used for contour
incidence. No alternative world, surface or address model is introduced.

For each ascending 250-mm level:

- Any equal corner: `equality_unresolved`, no segments. This includes isolated
  vertex contact, multiple equal corners, coincident edges and flat plateaus.
  Exact corner keys and coincident intervals remain available in `source`.
  They are observations, never guessed continuations or degenerate segments.
- Alternating masks 5/10 without equality: `saddle_unresolved`, no segments.
  No asymptotic decider, sign tie-break, parity or diagonal is selected.
- Other nonuniform masks without equality: `regular`, connect the exactly two
  strict edge crossings. Edge indices are north/east/south/west = 0/1/2/3.
  This is undirected combinatorial incidence only. It supplies no shape,
  orientation, winding, tessellation or sampled-field interior guarantee.
- Off-level uniform samples emit no contour levels, as in the source contract.

Each regular cell-level has exactly one segment, identified by connectivity
identity + `/` + existing address key + `/` + decimal level. Endpoint keys are
sorted lexically; identity uses no global floats. Segment ownership is the
half-open cell's WorldAddress and chunk. Neighbor cells own different segments
sharing the same edge-point key. No segment lies along a shared edge because
all equality cases are unresolved. Closed global-max sample ownership remains
the frozen clamped source rule; segments stay owned by valid interior cells.

Public pure `classify_heights(Variant)` validates via the frozen classifier and
returns level status and edge-index pairs for four bounded integer heights.
Invalid arrays/factories/addresses fail closed. No arbitrary serialized envelope
import API, network boundary, state cache, RNG or file access is introduced.
New saddle/equality resolution later requires a new contract, never a silent
reinterpretation of either v1.

## Exit criteria and acceptance boundary

Independent binary-mask topology table, exhaustive ternary equality cases,
wide-level bounds, rational/endpoint/coincident source preservation, exact
identity/full-envelope goldens; positive/negative/far/outermost boundaries at
all chunk sizes; shared endpoints and distinct segment owners; fresh/reversed
reconstruction, random-domain and mutation isolation, invalid-input rejection.
Focused tests, necessary aggregate regression, preservation/caller audit and
domain/issues/development/milestone/validation/global/FINAL synchronization.

Linear edge interpolation is not evidence about unsampled bilinear interiors,
slopes, water, collision/navigation, organic silhouettes or art quality.
No full GEN-01/03, TERRAIN-02, R4, graphics/human, multiplayer, hardware/export
acceptance. R3's four checker pixels and separate 24 Compatibility receiver
failures remain user-deferred: no probes, backend repetition or repair.
HEIGHT-01/LIGHT-01 FAIL; full ART-03 NOT_RUN. All 37 acceptance rows unchanged.
World art Planned 0/500, Moosling M4, active player/HUD/assets/saves preserved.
CQ-02–08 and CQ-06 mtime-only runner provenance remain separate open risks.

## Final evidence and caller/preservation audit

Focused attempt 1: 357 checks, zero failures. Attempt 2: 364 checks, zero
failures, after explicit E/W seam and real equality-rejection additions.
No failed attempt or source repair. Required aggregate exit 0: 6,858 Godot /
27 Python PASS (29.161 s Python), import/Asset Lab smoke PASS. Unchanged
hierarchy suite 117/117 and contour-source suite 228/228 PASS.
No graphics, deferred checker diagnosis or backend/threshold repetition.

Independent Python SHA256/integer/Fraction oracle:

- Connectivity identity: `a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7`.
- Complete envelope (-55,0), max uint64 seed, 8-cell config:
  `30d82b2625b3d5de2357f55c6b2aa7f81ec4fdf35ee9cf9be04dfeeb8381f511`.
- Source hash stays `e47900dee1c3ae4088c3289c58f2873191849f0ccb2bdd31e75bb6856b08c91e`.
- North/south crossing at (-55,0) uses level -1250 and shared source key;
  neighbor (-55,-1) owns a distinct segment in chunk -7,-1 versus -7,0.
- Vertical seam (0,-490): endpoint heights -1757/-1747 mm, level -1750,
  exact fraction 7/10. Adjacent segment owners are -1,-62 and 0,-62.
- Equality vectors: (26,-99) [-750,-743,-752,-759], (25,-99)
  [-757,-750,-759,-765], (-204,-369) [250,250,245,246]. Each publishes no
  segment at its equal level; source corner identity/coincident interval remains.

All 16 binary masks and all 65 equality-containing assignments of the 81
ternary sign patterns were independently asserted. Asymmetric saddles are
still unresolved regardless of relative corner magnitudes. Equality extrema
can coexist with regular intermediate levels. Four partition sizes, negative,
far and signed outermost coordinates, source corner/edge parity and cell-owned
incidence pass. Fresh/reverse reconstruction and two pure-data test threads
match serial results, without production loading/concurrency acceptance.
Invalid inputs and mutated caller/output isolation pass.

Only test_terrain_contour_connectivity calls TerrainContourConnectivity.
It alone adds an isolated TerrainContourData cell/classifier caller; no scene,
WorldRoot, ChunkManager, renderer, SurfaceConnector or persistence consumer.
No deleted/dead source or newly introduced dependency. Existing source/art/tool
manifest: 24,217/24,218 unchanged; the sole existing edit is one suite line in
tools/check.py. Four source/UID additions. Fourteen final source hashes recorded.
All protected player/HUD/input/physics/camera/assets and prior v1 goldens remain
byte-identical. No protected user-save path was opened, copied or mutated.

External evidence: copies.json, source-before.json, predecessor-hashes.json,
connectivity-oracle.py/json, import.log, focused-1.log/2.log, aggregate.log,
old-logs/, caller-audit.txt, preservation.json and final-source-hashes.json.
Final documentation/hash/acceptance validation is in final-verification.json.
Current domain, issues, development/milestone/validation and project-state
records are synchronized. No full acceptance row or visual risk was promoted.

## Next smallest package and rotation

This one independently reviewable incidence package is the rotation boundary.
Next is a separately versioned bounded pure-data incidence assembly over at
most four adjacent existing addressed cells: reuse source point keys and
cell-owned segments, distinguish patch boundary from unresolved neighbor
context, reject duplicate cells/segments, mixed identities, invalid/nonadjacent
inputs and inconsistent shared source observations. Missing context cannot
prove a contour ends or closes. Do not resolve saddle/equality cases or create
a global world model. Preserve all three frozen v1 contracts and goldens.

Before edits, define exact accepted patch shapes, membership/context bounds,
output identity/order and unresolved/boundary semantics. Require independent
nonempty seam/corner, negative/distant/extreme, permutation/reconstruction,
random isolation and fail-closed tests, scoped backup, regression and doc audit.
No geometry, renderer, streaming/save/rebase attachment, traversal, assets or
population; all current acceptance boundaries and R3 deferral remain binding.
Successor waits for this writer's completed FINAL, terminal Goal/operations and
coordinator-confirmed external archival; then sets its own bounded Goal.
