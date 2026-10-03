# Entity domain

Status: `Partially Implemented` (see [current state](current-state.md)).
Canonical owner of shared identity, progression, elements,
factions, lifecycle, components, spawning and streaming rules for interactive
world objects.

`Entity` covers players, mobs, NPCs, plants, resources, projectiles and
destructible objects. It is a serializable `RefCounted` domain object, not a
mandatory Godot scene-node superclass. Runtime nodes hold an Entity instance
and only the components required by their archetype.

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
- [Milestones (archived, M0-M8)](../../archive/domains/entities/milestones.md)
- [Known issues](known-issues.md)
- [Decisions](decisions.md)

Code lives in `res://scripts/entities/` (Entity record, matrices,
`PlayerEntity`, `AncientRegistry`), `res://scripts/entities/mobs/`
(`MobDirector`, `SlimeBrain`, `Moosling`, `Fadenfuchs`) and
`res://scripts/entities/contact/` (`ActorContact`, the shared world contact of
every mob, `ActorFeet`, `WorldImpacts`, which resolves every ability as a
blow, and `BlowHold`, which keeps mobs from striking each other for good; on
branch `feature/actor-world-contact`, merged into main 2026-10-02; what is seen and
heard of them is `Footfalls` in `res://scripts/presentation/`). `res://data/entities/` and a component/archetype registry do not exist
yet (`ENTITY-001`).
