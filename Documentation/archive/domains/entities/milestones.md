# Entity milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

Updated 2026-09-28 from the code; see [current state](../../../domains/entities/current-state.md).

- R4 prerequisite — `Partially Implemented`: complete the visible deterministic
  world slice before adding world entities.
- Entity foundation — `Implemented, review pending` (2026-09-24): schema, registry, element matrix, faction
  matrix, level/XP, lifecycle, components and persistence boundary.
- Player Entity — `Implemented, review pending` (2026-09-24): authoritative player vitals, level, XP, element,
  faction and HUD projection.
- M4 mob foundation — `Partially Implemented` (slice 2026-09-23): deterministic
  chunk spawning, sleep by removal and reconstruction from seed, flat state
  machines and Moosling activation with taming and follow
  (`game/scripts/entities/mobs/`). Open: ecological spawn profiles,
  hierarchical FSM, Surface Graph and steering.
- M6 hostile reference — `Implemented` (slice 2026-09-23): Slime detection,
  leash, attack with anticipation marker (`SlimeMotion`), death and persistent
  spawn cooldown (`slime_brain.gd`, `mob_director.gd`).
- Fadenfuchs wild animal — `Implemented` (2026-09-27, `fadenfuchs.gd`); taming
  and companion behaviour not implemented.
- M7 authority — `Planned`: host ownership, sender binding, reconnect and
  duplicate prevention.
- Presentation mapping — visible player, creature and mob output is sprite-
  based by default; Entity identity, simulation, navigation, collision,
  persistence and authority remain independent contracts and keep their
  existing milestone ownership.

Each runtime slice must finish in a directly startable scene with a documented
manual path and capture. Pure schemas do not form a standalone autonomous
milestone; they are implemented inside the first visible consumer slice.
