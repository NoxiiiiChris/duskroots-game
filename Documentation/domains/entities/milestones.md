# Entity milestones

- R4 prerequisite — `Partially Implemented`: complete the visible deterministic
  world slice before adding world entities.
- Entity foundation — `Implemented, review pending` (2026-09-24): schema, registry, element matrix, faction
  matrix, level/XP, lifecycle, components and persistence boundary.
- Player Entity — `Implemented, review pending` (2026-09-24): authoritative player vitals, level, XP, element,
  faction and HUD projection.
- M4 mob foundation — `Planned`: ecological spawning, FSM, Surface Graph,
  steering, sleeping, reconstruction and Moosling activation.
- M6 hostile reference — `Planned`: Slime detection, leash, telegraphed attack,
  active hit window, death and spawn cooldown.
- M7 authority — `Planned`: host ownership, sender binding, reconnect and
  duplicate prevention.
- Presentation mapping — visible player, creature and mob output is sprite-
  based by default; Entity identity, simulation, navigation, collision,
  persistence and authority remain independent contracts and keep their
  existing milestone ownership.

Each runtime slice must finish in a directly startable scene with a documented
manual path and capture. Pure schemas do not form a standalone autonomous
milestone; they are implemented inside the first visible consumer slice.
