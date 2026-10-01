# Current state

Status: `Partially Implemented` (updated 2026-09-28 from the code; the mob
contact lines 2026-10-01).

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
  (`DuskrootWorld.mark_defeated`). On the branch `feature/actor-world-contact`
  (not merged) `SlimeBrain` owns the slime's `ActorContact`; the slime burns in
  lava (`DuskrootWorld.LAVA_DPS`) and keeps out of it (a flame slime burns at half, the player's `FLAME_LAVA_FACTOR`).
- **Moosling (friendly):** `Moosling` (`moosling.gd`) state machine
  IDLE/WANDER/CURIOUS/WARY/FOLLOW. Trust grows from calm proximity; `E`
  (interact) tames it once it trusts the player; the tamed Moosling follows
  (`FOLLOW`, faction `player_companion`). No attack, no damage. The companion
  jumps to the player only beyond 30 m; blocked by a cliff or wall it waits 2 s
  and tries again (branch `feature/actor-world-contact`, not merged). The
  companion persists (`DuskrootWorld.set_companion`) and is restored after load
  (`MobDirector.restore_companion`). Runtime art: Blender rebuild v3
  (`game/assets/runtime/creatures/moosling/v3/`).
- **Fadenfuchs (wild):** `Fadenfuchs` (`fadenfuchs.gd`) state machine
  IDLE/WANDER/CURIOUS/WARY/REST/POUNCE with sit/sleep rests, mouse pounce and
  terrain-step jump/fall (the shared `ActorContact` rule on the branch
  `feature/actor-world-contact`, not merged; it keeps its jump and fall clip
  frames); 30 % juveniles (`v1_juvenile`). Taming and companion
  behaviour are not implemented; the exported tame clip is unused.
- **Facing:** Slime, Moosling and Fadenfuchs all use `OctantFacing`
  (`slime_motion.gd:141`, `moosling.gd:237`, `fadenfuchs.gd:260`).
- **World contact (every mob; branch `feature/actor-world-contact`, 2026-10-01,
  not merged):** Moosling, Fadenfuchs, the fragment mobs and the Slime (through
  `SlimeBrain`) each own an `ActorContact`
  (`game/scripts/entities/contact/actor_contact.gd`): the body follows the
  ground under it, also under rift edits; steps of 0.4 m up to
  `MobFooting.CLIMB` are hopped and drops of 0.4 m or more fallen; wading
  slows it by the player's rule. Lava: fragment mobs burn by their flame
  factor and stop at the edge unless immune; the Slime burns and keeps out
  (a flame slime burns at half); Moosling and Fadenfuchs keep out but take no
  damage. Terrain edits count every body in the group `world_actors` with its
  real body radius. The Ancient stands in the world through the same
  `ActorContact` (it strides over steps without hopping). Known limits:
  ponds slow a body but do not count as water for the splash;
  `MobFooting.HEADROOM` (1.0 m) still assumes mobs no taller than the large
  slime; mobs do not collide with each other; mobs without jump clips hop with
  their walk clip. Decisions: [decisions.md](decisions.md); implementation:
  [docs/pipeline/README.md](../../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01).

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
