# Rift dungeons

## Purpose

Own persistent ground-rift portals, atomic run reservation, deterministic
per-visit dungeon generation, active-run resume, claims and discovery content.

## Boundaries

Dungeons request resources, energy unlocks and story discoveries through
validated domain contracts. The world generator supplies deterministic input.
Portal identity is persistent; each closed visit permits a fresh complete run.
The legacy inventory is never revived: future carried resources use the M3
resource-state contract.

## Code paths

No runtime dungeon implementation exists yet. This domain is a planned M5
boundary.
