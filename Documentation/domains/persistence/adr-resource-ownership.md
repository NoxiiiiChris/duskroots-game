# ADR: Resource ownership — matter memory (A3)

Status: `Accepted` (user decisions 2026-09-24 and 2026-09-26, [plan/resources.md §5/§5.1](../../plan/resources.md#51-a3-decisions-user-2026-09-26)).
Replaces the "later resource model" placeholder in [architecture.md](../../architecture.md) and
[decisions.md](decisions.md). Runtime: `game/scripts/gameplay/material_registry.gd`,
`matter_memory.gd`, `duskroot_world.gd`, `save_schema.gd`; terrain side
`game/scripts/world/terrain_edits.gd`, `terrain_edit_authority.gd`.

## Context

The legacy inventory (items, slots, bags, storage) was removed in R2 and must
not return. The Alpha needs materials for building, fusion and discovery.

## Decision

1. **No items, no slots, no carried objects.** A player owns a **matter
   memory** held by the rift tool: amounts per material id (no cap), the
   materials, fusion recipes and tool shapes the player has discovered.
2. **Ownership.** The memory is **personal** (co-op: per player) and lives in
   the player's private save record (`players.<id>.matter` =
   `{amounts, known, recipes, shapes}`, save schema **7**; schema 6 saves gain
   an empty memory on load). The world is **shared**: built column layers and
   dissolved props/rift remnants are world state in the terrain edit regions
   (format **v2**; v1 still loads).
3. **Authority.** Only the world authority mutates amounts:
   `DuskrootWorld.credit_matter / spend_matter / fuse / learn_shape /
   learn_recipe`. Terrain intents charge through
   `TerrainEditAuthority.cost_check(intent, planned, matter)` — checked and
   charged atomically right before the edit applies; clients never submit
   amounts. Stale/duplicate intents change nothing (A1 rules).
4. **Conservation.** Building costs 1 unit per 0.5 m × 0.25 m column step;
   dissolving returns exactly the built layers, then natural ground (biome
   material 1 m deep, stone below). Material ids are stable indices written
   into region files; new materials only append.
5. **Energy is separate.** Rift energy pays dissolving, fusion element
   ingredients, combat and later abilities; building costs material only.
6. **Discovery = progression input.** First material, shape, recipe and world
   find grant XP (25 / 40 / 60 / +20).

## Consequences

- `test_no_inventory` keeps guarding the retired vocabulary (no
  inventory/storage/bag symbols); the memory uses "matter" names.
- Co-op (A5) replicates memory changes per player and column layers/removals
  per chunk revision.
- "Load last save" rolls back memory and terrain together (both write on
  every save).
