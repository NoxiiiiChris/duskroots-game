# Known issues

Updated 2026-09-28 from the code.

- `ENTITY-001` — `Partially Implemented`, P1: the Entity record, element and
  faction matrices, progression and lifecycle exist
  (`game/scripts/entities/`); a component/archetype registry, ecological spawn
  profiles, hierarchical FSM and Surface-Graph navigation are still absent.
- `ENTITY-002` — `Implemented`: the player has a persistent `PlayerEntity`
  with level, XP and element (`player_entity.gd`,
  `game/tests/test_entity_foundation.gd`).
- `MOB-001` — `Implemented`: the Moosling is a live friendly Entity with
  trust, taming and follow (`game/scripts/entities/mobs/moosling.gd`,
  `game/tests/test_moosling_companion.gd`).
- `MOB-002` — `Implemented`: the Slime is a live hostile Entity
  (`slime_brain.gd` + `game/scripts/gameplay/slime_motion.gd`, spawned by
  `mob_director.gd`). `SlimeBrain` decisions have no dedicated regression test.
- `ANIM-MOOS-001` — `Blocked`, P2: no dedicated reviewed K.O. clip exists
  (Moosling v4 clips: idle, curious, tame and the planned locomotion: waddle, trot, flee, sprint with their transitions and turns). The Moosling currently
  takes no damage, so this blocks only a future visible K.O.
