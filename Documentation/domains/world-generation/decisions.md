# Decisions

- Complete R4 as one visible, bounded vertical slice: Seed -> generation ->
  admission -> ChunkManager -> WorldRoot -> terrain -> safe player start.
- Ecological Entity spawn profiles enter in M4 after surface/chunk readiness.
  They use deterministic world/spawn domains and cannot depend on frame or load
  order. M7 authority is prepared but does not block local spawning.

Coordinator explicitly accepted exact5/7/4 Envelope schema and PRIVATE LOCAL
Ledger-snapshot step validation before Goal/source. Public bootstrap/Epoch1 checks
remain; later checkpoints cannot prove history/authenticity. No foreign private
API/wire factory; request rows only started.
[Envelope decision](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Coordinator accepted Ledger-v1 exact12-field schema, bounded immediate-checkpoint
reconstruction, active-only capacity and explicit non-authenticity boundary BEFORE
Goal/source edits. Bootstrap reuses public Batch; first-advance tests use Transition.
[Ledger decision](../../archive/rebaseline/R4-chunk-request-ledger-v1.md).

Coordinator accepted exact10-field Transition schema and source/hash/list-order
rules before source edits, including full typstrict config equality and explicit
non-chainable/no-ledger/no-runtime-effect semantics.
[Decision](../../archive/rebaseline/R4-chunk-request-transition-plan-v1.md).


Coordinator accepted the exact six-field typed Batch schema, full public Source
reconstruction, Chebyshev/Manhattan/numeric x/y comparator and SHA256 encoding
BEFORE source edits. [Decision](../../archive/rebaseline/R4-chunk-request-batch-plan-v1.md).


Coordinator accepted the exact12-field streaming-plan schema, canonical
world/coord resident binding, clipped Chebyshev sets and rejection of resident
or final-target capacity overflow before source changes. See the
[streaming contract](../../archive/rebaseline/R4-chunk-streaming-plan-v1.md).

Coordinator accepted the exact10-field Region schema, public parent factories,
I-bound identity and concrete P-bound key before edits in the
[Region contract](../../archive/rebaseline/R4-region-v1-decision.md).

Coordinator accepted the 256-cell semantic extent, complete generator-bound
provenance, ground-only scope and explicit domain-edge clipping in the
[MacroRegion ADR](../../archive/rebaseline/R4-macroregion-v1-decision.md).

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

- R3 uses int64 ChunkCoord fields bounded to ±(2^40−1), canonical decimal
  serialization, dyadic local cell sizes and integer-origin subtraction before
  Godot float conversion. Config version/size/load bounds fail closed. Data
  readiness is not traversal readiness; collision notification is a separate
  trusted-presenter lifecycle gate, not proof that a real collider exists.
  The empty bootstrap remains the production fallback during render comparison.

- R1 replaces populated construction with one neutral collision-bearing
  WorldRoot (52×48, spawn 0/0.1/5), not a generator or renderer migration.
  Asset Lab gets an isolated neutral stage. Former stations are rejected at
  the session boundary. Unused constructors/fixture data are removed with R0
  recovery; source art and the 3D palette/bake reference remain separate.

- Clean neutral bootstrap world first; deterministic generated terrain second;
  authored/deterministic settlement templates only after chunk acceptance.
- First version uses local coordinates, not a physically spherical planet.
- Generated output is a pure function of seed and stable coordinates wherever
  possible.
- Use signed 64-bit-or-wider chunk coordinates and stable `WorldAddress` values;
  engine-local float transforms are never persistent identity.
- Use independent deterministic random domains. Godot `FastNoiseLite` Perlin
  fields may influence environment, but macro regions, routes, surfaces,
  connectors and semantic terrain define topology.
- Separate pure generation data, semantic asset resolution, visible
  presentation, collision/shadow proxies, streaming lifecycle and persistent
  mutation overlays.
- The binding
  [sprite-driven presentation decision](../../architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
  requires visible terrain and world assets to resolve to 2D sprite/tile/layer
  content by default. Node3D world space, logical elevation/depth, semantic
  terrain, collision, navigation, lighting, camera and other invisible proxies
  remain valid; this documentation decision changes no R3/R4 runtime contract.
- A cell may expose multiple surfaces. Cross-surface travel requires explicit
  ramps, stairs, ladders, jumps or portals.
- Overworld topology persists across unload/reload, revisit and save/load.
- A future world-selection UI consumes immutable seed/config identity through a
  `WorldDescriptor`; it cannot expose planet types, mutate generator rules or
  use a preview as generation authority. Runtime integration is post-R4 only.
- World-object selection consumes approved semantic registry IDs. Visual
  variants and shader phase use independent presentation domains and cannot
  perturb deterministic terrain, resource or dungeon generation.

## Amendment — terrain v5 (user, 2026-09-24)

Binding source: [plan/world.md §3.1](../../plan/world.md#31-a1-decisions-user-2026-09-24-after-the-a1-spike). The natural generator uses 0.25 m
steps (`TerracedWorldGenerator` v5, contract `r5-terrace-v5`, 8 steps per 2 m band, plateau
3.5, ramps 1.0–1.5 m); v4 worlds are not supported (the user deletes them). Every seed
samples its noise at its own domain offset: Simplex is 0 at the origin for every seed, so
v4 spawned every world on the same flat meadow. Player edits compose into the contour
fields as CSG, so untouched terrain is exactly the generator's. Golden fixture:
`game/tests/fixtures/generated_world_v5.json`.

## Amendment — terrain v6 (user, 2026-09-29)

Binding source: [plan/world.md §3.2](../../plan/world.md#32-terrain-v6-decisions-user-2026-09-29--phase-a47) (phase A4.7). Supersedes the v5
relief above: `TerracedWorldGenerator` v6 (contract `r6-terrain-v6`) builds a continuous
height from continent, hills (flattened in desert and swamp climates) and mountains
inside a low-frequency mask; cliff zones snap it down to whole bands (6 m in mountains,
2.5 m in the lowlands), ramp zones keep the slope as the ways up, micro relief keeps
plateaus alive, peaks stay below 30 m; stone and snow are mountain biomes. Still 0.25 m
steps, the same domain offset per seed and the same CSG edits. World generator version 2
(`WorldDescriptor.GENERATOR_VERSION`): v5 worlds are listed as unsupported and left
untouched. The v5 golden fixture stays as history; a v6 fixture comes with the A4.7
phase-end test. Natural cliff walls from 0.5 m are rock (`TerrainCliffRelief`,
presentation only; collision stays the flat walls).
