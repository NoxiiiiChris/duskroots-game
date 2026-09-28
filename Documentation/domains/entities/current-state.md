# Current state

Status: `Partially Implemented` (updated 2026-09-28 from the code).

## Entity foundation and PlayerEntity

Implemented: the shared Entity record (`game/scripts/entities/entity.gd`),
versioned element and faction matrices (`element_matrix.gd`,
`faction_matrix.gd`), growth profile 1 (level 1–100, XP curve 40·level^1.6),
lifecycle/sleep/wake, strict persistence validation, and the world-scoped
`PlayerEntity` (`player_entity.gd`). Manual path: start the game →
"Start Duskroot" → choose an element → the HUD shows `LV 1`, the XP bar and the
element accent; the rift cracks, night glow and motes use the element colour.
The development panel (Animation Lab) grants +100 XP. Regression:
`game/tests/test_entity_foundation.gd`.

## Mobs (live in the start scene)

`MobDirector` (`game/scripts/entities/mobs/mob_director.gd`) is created by
`game/scripts/presentation/app.gd` and spawns Slime, Moosling and Fadenfuchs on
resident chunks:

- **Spawning:** deterministic per world seed and chunk
  (`MobDirector.spawn_for`, `moosling_for`, `fadenfuchs_for`); Slime and
  Fadenfuchs element per individual (celestial elements 0.9 %), Moosling
  always nature (`AncientRegistry.fragment_element`). A starter Moosling stands
  near the spawn. No spawns on rift-core plots (`on_plot`). Spawns are a flat
  chance per chunk, not biome/ecology profiles.
- **Sleep/reconstruction:** wild mobs are freed when their chunk is evicted and
  reconstruct from seed on revisit (`_on_chunk_evicted`).
- **Slime (hostile):** `SlimeBrain` (`slime_brain.gd`) state machine
  IDLE/WANDER/CHASE/RETURN/DEAD with sense, forget and leash radii, three size
  classes, attack cooldown and contact damage through the `DuskrootWorld`
  authority. `SlimeMotion` (`game/scripts/gameplay/slime_motion.gd`) stays the
  presentation/motion adapter (Slime v3, eight directions). Player punches and
  the rift-tool slash (`hit_arc`) damage slimes; a defeated slime credits rift
  essence and gets a persistent respawn cooldown
  (`DuskrootWorld.mark_defeated`).
- **Moosling (friendly):** `Moosling` (`moosling.gd`) state machine
  IDLE/WANDER/CURIOUS/WARY/FOLLOW. Trust grows from calm proximity; `E`
  (interact) tames it once it trusts the player; the tamed Moosling follows
  (`FOLLOW`, faction `player_companion`). No attack, no damage. The companion
  persists (`DuskrootWorld.set_companion`) and is restored after load
  (`MobDirector.restore_companion`). Runtime art: Blender rebuild v3
  (`game/assets/runtime/creatures/moosling/v3/`).
- **Fadenfuchs (wild):** `Fadenfuchs` (`fadenfuchs.gd`) state machine
  IDLE/WANDER/CURIOUS/WARY/REST/POUNCE with sit/sleep rests, mouse pounce and
  terrain-step jump/fall; 30 % juveniles (`v1_juvenile`). Taming and companion
  behaviour are not implemented; the exported tame clip is unused.
- **Facing:** Slime, Moosling and Fadenfuchs all use `OctantFacing`
  (`slime_motion.gd:141`, `moosling.gd:237`, `fadenfuchs.gd:260`).

Persisted mob state lives in `DuskrootWorld.state.mobs`
(`game/scripts/gameplay/duskroot_world.gd`, `empty_mobs()`: companion and
defeated cooldowns). Unchanged wild mobs are not persisted.

Regression: `game/tests/test_moosling_companion.gd` (deterministic spawn,
starter, trust, taming, follow), `game/tests/test_fadenfuchs.gd` (deterministic
spawns, juveniles, clips, rest, pounce), `game/tests/test_save_system.gd`
(companion and cooldown save roundtrip). `SlimeMotion` and `SlimeBrain` have
no dedicated test (the unregistered SlimeMotion test was deleted 2026-09-28).

## Not yet implemented

Component/archetype registry beyond the component list, ecological spawn
profiles, hierarchical FSM (mobs use flat per-class state machines), sensors
beyond distance checks (no line of sight or sound), Surface-Graph navigation
(mobs ray-snap to the ground), Fadenfuchs taming, multiple owned Mooslings,
companion talent tree, visible Moosling K.O., and multiplayer authority (M7).
