# Entity domain

Status: `Planned`. Canonical owner of shared identity, progression, elements,
factions, lifecycle, components, spawning and streaming rules for interactive
world objects.

`Entity` covers players, mobs, NPCs, plants, resources, projectiles and
destructible objects. It is a serializable `RefCounted` domain object, not a
mandatory Godot scene-node superclass. Runtime nodes hold an Entity instance
and only the components required by their archetype.

Creature behaviour research (perception, drives, bounded memory, biologically
inspired networks): [docs/systems/neurobiological-ai.md](../../../docs/systems/neurobiological-ai.md)
(proposal, 2026-09-28).

## Boundaries

- This domain owns identity, common state and component contracts.
- Character presentation remains in `characters` and `art-and-presentation`.
- Damage and abilities remain in `magic-and-combat`.
- Spawn geography and loaded-area readiness remain in `world-generation`.
- Save formats remain in `persistence`.
- Multiplayer authority is prepared here but is not implemented before M7.

## Canonical documents

- [Current state](current-state.md)
- [Entity, element and mob contract](entity-contract.md)
- [Milestones](milestones.md)
- [Known issues](known-issues.md)
- [Decisions](decisions.md)

Expected future code paths are `res://scripts/entities/`,
`res://data/entities/` and entity-specific scene adapters. These paths are
`Planned`; their absence is tracked as `ENTITY-001`.
