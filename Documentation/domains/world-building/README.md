# World building

## Purpose

Own grid-based placement and alteration of paths, fields, structures,
stations, bridges, fences and other persistent world changes.

## Boundaries

The addressed surface model owns placement contracts. Presentation may render a
structure only through accepted high-quality 2D pixel-art sprites in isometric
2.5D; Blender models are reference only. Collision, clearance and
traversal remain spatial contracts. Networking and saves wrap the mutations.

## Current paths

`game/scripts/world/world_root.gd` supplies the empty R1 bootstrap. Populated
geometry construction has been removed; the persistent grid builder remains
`Planned`.

Visible future structures/props consume approved 2D assets from the
[world-asset production contract](../../asset-pipeline/world-asset-production.md);
their sprite does not define footprint, collision, clearance or persistence.
