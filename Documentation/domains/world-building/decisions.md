# Decisions

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Components-v1 groups existing cell-owned segment keys within one validated
incidence patch, preserving all source records. It grants no travel or surface
mutation; incomplete context proves no contour endpoint or closure.
[Decision](../../archive/rebaseline/R4-contour-components-v1.md).

Incidence-v1 consumes existing cell envelopes in at most 2x2 patches, retaining
source ownership and explicit context. It cannot grant travel or mutate surfaces.
[Decision](../../archive/rebaseline/R4-contour-incidence-v1.md).

Contour incidence is not SurfaceConnector traversal: connectivity-v1 reuses
source point keys and cell ownership only. No geometry/Surface/TileDescriptor
mutation. [Decision](../../archive/rebaseline/R4-contour-connectivity-v1.md).

Sample contours are derived data attached to existing addressed descriptors
only in an isolated versioned envelope. They do not create SurfaceConnector
travel edges or mutate any Surface, WorldChunkState or geometry.
[Decision](../../archive/rebaseline/R4-terrain-contours-v1.md).

- R1 replaces populated construction with one neutral collision-bearing
  WorldRoot (52×48, spawn 0/0.1/5), not a generator or renderer migration.
  Asset Lab gets an isolated neutral stage. Former stations are rejected at
  the session boundary. Unused constructors/fixture data are removed with R0
  recovery; source art and the 3D palette/bake reference remain separate.

- Construction is grid/tile based.
- Visible buildings, trees, props and structures resolve to 2D sprite/assets
  under the binding
  [presentation decision](../../architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20).
  Their `WorldAddress`, footprint, elevation, clearance, collision and
  occupancy remain spatial technical contracts, not visible 3D assets.
- Entities/items and structures share stable `WorldAddress`/`surface_id`
  references independent of visible representation.
- Structures declare footprint, elevation, clearance, traversal, connector and
  occupancy contracts. Bridges must permit validated above/below use.
- Freeform arbitrary 3D building is not part of the first implementation.
- R3 interaction keeps wire-untrusted intent fields separate from trusted
  actor/tool/visibility context. The local bounded diagnostic transaction is
  not M7 authentication or a persistent replay ledger; future adapters must
  preserve this boundary. See [contract](../../archive/rebaseline/R3-interaction-contract.md).
- No legacy house/prop placement survives the clean-world transition. Future
  village structures enter through explicit settlement or player-building data.

## Amendment — A1 terrain edits (user, 2026-09-24)

Binding source: [plan/world.md §3/§3.1](../../plan/world.md#31-a1-decisions-user-2026-09-24-after-the-a1-spike). Terrain is player-editable on
0.5 m columns in 0.25 m height steps (limits −8 m / +32 m). Edits are sparse per-chunk
deltas (`TerrainEdits`, binary region files under `worlds/<id>/edits/`, written with every
save and the 5-minute autosave). Every change is an intent validated by the headless
`TerrainEditAuthority` (schema, duplicate, stale revision, rate, range, bounds, props block,
never bury occupants). Since A4.8 the water of edited terrain is a settled state computed
from the terrain (`TerrainWater`; `Documentation/plan/world.md` "Water fit and edit water"):
ground dug below a lake's level beside it fills to that level, streams and lava take the
ways the edits open, and undoing an edit brings the old water back.
Brush looks: soft (organic terrace edge) and hard (crisp column). Structures (A4) remain
separate placements on top of this terrain layer. The line "Freeform arbitrary 3D building
is not part of the first implementation" is superseded for terrain shaping only.
