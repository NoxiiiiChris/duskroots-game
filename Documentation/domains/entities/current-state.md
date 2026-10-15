# Current state

Status: `Partially Implemented` (updated 2026-09-28 from the code; the mob
contact and blow lines 2026-10-01).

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
  (`SlimeHabitat.site` and `group`, `moosling_for`, `fadenfuchs_for`); Slime and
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
  the rift-tool slash damage slimes; a defeated slime credits rift essence and
  gets a persistent respawn cooldown (`DuskrootWorld.mark_defeated`). On the
  branch `feature/actor-world-contact` (merged into main 2026-10-02) `SlimeBrain` owns the
  slime's `ActorContact`; the slime burns in lava (`DuskrootWorld.LAVA_DPS`)
  and keeps out of it (a flame slime burns at half,
  `DuskrootWorld.FLAME_LAVA_FACTOR`, and is not immune); the slash and the
  slime's lunge contact are `WorldImpacts` blows there (the lunge nudges the
  player at 3 m/s x its reach, a light blow, and is held by a narrow lane while
  another creature stands in it: `BlowHold`, the slime waits 0.6 s and hops
  round).
- **Moosling (friendly):** `Moosling` (`moosling.gd`) state machine
  IDLE/WANDER/CURIOUS/WARY/FOLLOW. Trust grows from calm proximity; `E`
  (interact) tames it once it trusts the player; the tamed Moosling follows
  (`FOLLOW`, faction `player_companion`). No attack, no damage. The companion
  jumps to the player only beyond 30 m; blocked by a cliff or wall it waits 2 s
  and tries again (branch `feature/actor-world-contact`, merged into main 2026-10-02). The
  companion persists (`DuskrootWorld.set_companion`) and is restored after load
  (`MobDirector.restore_companion`). Since the locomotion rework (2026-10-02,
  `76d1353b`) it walks by its gaits through `GaitWalker` (waddle 0.58, trot
  1.1, flee 1.65, sprint 4.4 m/s; its own step sound every 0.3 m; calm turns
  in steps, a hop turn in a hurry; the companion sets out beyond 3.2 m,
  trots up to 2.0 m and sprints beyond 4.5 m until back within 3.2 m; near
  lava it only waddles and stops at the edge). Runtime art: Blender rebuild
  v4 (`game/assets/runtime/creatures/moosling/v4/`; v3 is removed).
- **Fadenfuchs (wild):** `Fadenfuchs` (`fadenfuchs.gd`) state machine
  IDLE/WANDER/CURIOUS/WARY/REST/POUNCE with sit/sleep rests, mouse pounce and
  terrain-step jump/fall (the shared `ActorContact` rule on the branch
  `feature/actor-world-contact`, merged into main 2026-10-02; it keeps its jump and fall clip
  frames); 30 % juveniles. Since the locomotion rework (approved by the user
  2026-10-04, branch `claude/great-mclaren-a7a115`, not yet merged into main)
  it walks by its gaits through `GaitWalker` (walk 0.3, trot 1.0 for wander
  legs of 3 m or more, flee 2.6 m/s; its own step sound every 0.3 m; calm
  turns in steps, a hop turn in a hurry; one pivot for every direction), moved
  by `ActorContact` with per-paw ground contact (`ActorFeet`: print, dust or
  splash with every paw); the pounce moves the body pose by pose in its three
  air poses (0.9 m), never toward lava. The juvenile (`v2_juvenile`) uses the
  same clips at 70 % of the pace. Runtime art: Blender rebuild v2
  (`game/assets/runtime/creatures/fadenfuchs/v2/`, 49 clips; v1 is removed),
  its tail runs a wave in every gait and keyed clip. Taming and companion
  behaviour are not implemented; the exported tame clip is unused.
- **Facing:** Slime, Moosling and Fadenfuchs all use `OctantFacing`
  (`slime_motion.gd:141`, the Moosling and the Fadenfuchs through their `GaitWalker` (`gait_walker.gd`)).
- **World contact (every mob; branch `feature/actor-world-contact`, 2026-10-01,
  committed as `949b9180`, merged into main 2026-10-02; `main` merged in, `31414518`):**
  Moosling, Fadenfuchs, the fragment mobs and the Slime (through `SlimeBrain`)
  each own an `ActorContact`
  (`game/scripts/entities/contact/actor_contact.gd`): the body follows the
  ground under it, also under rift edits; steps of 0.4 m up to
  `MobFooting.CLIMB` are hopped where the way is free (`test_move`: a cliff
  wall or a rock on the step means no hop) and drops of 0.4 m or more fallen (a
  body killed in the air comes down), smaller steps eased at 1.5 m/s; a fragment
  mob's attack movement (bite lunge, ram) does not break off for a hop;
  wading and trudging slow it by the player's rule (`WorldGait`: lake shore
  0.55, pond and lava 0.7, snow and swamp 0.85). Lava: fragment mobs burn by
  their flame factor and stop at the edge unless immune; the Slime burns and
  keeps out (a flame slime burns at half, not immune); Moosling and Fadenfuchs
  keep out but take no damage. Terrain edits count every body in the group
  `world_actors` with its real body radius. The Ancient stands in the world
  through the same `ActorContact` (it strides over steps without hopping).
  Footfall weights: Kiesel-Molch 0.8, Eisschnepfe 0.3, Glutkäfer 0.4 (each x
  its size). Known limits: ponds slow a body but do not count as water for the
  splash; `MobFooting.HEADROOM` (1.0 m) still assumes mobs no taller than the
  large slime; mobs do not collide with each other; mobs without jump clips
  hop with their walk clip. Decisions: [decisions.md](decisions.md);
  implementation:
  [docs/pipeline/README.md](../../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01).
- **Abilities act on the world (every actor; branch
  `feature/actor-world-contact`, WP3, built 2026-10-01 on top of WP2; built,
  reviewed and committed on the branch 2026-10-02, merged into main 2026-10-02):**
  `WorldImpacts` (`game/scripts/entities/contact/world_impacts.gd`, a node under
  the world) resolves every ability as a blow on the host: damage, status
  effects and the push for the player through the `DuskrootWorld` authority
  (user 2026-10-02: a push of 5 m/s or more, `WorldImpacts.THROW_MIN_PUSH`, is
  the status effect "knockback" with the knockback clip; a lighter blow is the
  quiet effect "nudge", a step of about 0.2 m with the hurt gesture, no clip,
  cue or dust), the creatures' own `take_hit` (since 2026-10-15 the Moosling
  and Fadenfuchs too: hurt and startled, never defeated, `EnduringVitals`; a
  tamed companion stays out of its player's blows, `spared_by`), a terrain dent for
  heavy blows, then `landed(blow, report)` with the report `{hit, player}`.
  The dent is made by the world actor (`TerrainEditAuthority.WORLD_ACTOR`:
  `submit` refuses the name, only host code edits as the world through
  `submit_as_world`; the world actor touches no column on any rift-core plot,
  the player's own included, `StructureAuthority.terrain_locked`; saved like
  any edit). `ActorContact.knock(from, push)` is the one place a blow throws a
  body, `launch(velocity)` the shove (over 0.3 s, a low arc from 3 m/s).
  Dead creatures leave the group `world_actors` (`ActorContact.leave`): blows
  pass over a corpse. The fragment mobs (`FragmentMob.strike`: Glutkäfer bite
  and slag puddle, Eisschnepfe dive and wing beat, Kiesel-Molch ram and stomp),
  the Slime's lunge contact and the player's rift slash (`RiftToolFight`, split
  out of `RiftTool`, hits only bodies on the player's level) are blows. Mobs do
  not strike each other on purpose, but nobody blocks for good (user
  2026-10-02, `BlowHold`: a creature holds its blow while another stands in it,
  waits 0.6 s, then circles its target to the free side; `FragmentMob.strike_clear`
  and `circle_player`, the slime's lane `SlimeBrain._lane`). A creature hit by
  anyone but the player flinches and goes on with what it was doing
  (`FragmentMob._flinch`, table `flinch_resume`); only the player's blow turns
  a creature on the player. Sylvaroth's slam, swipes, root spikes, thorn volley,
  roar, charge, emerge and submerge are blows on the test stage (dealt by
  `AncientBlows`; test values; he plays hit_react or stagger when hit standing
  and has no health). `Footfalls` shows and sounds them: cover swept or
  scarred, props rocking (the shakes end with the world), tree crowns shedding
  leaves, a ring of earth puffs, splash in water, sparks in lava, tremor;
  `AncientStage.steady(app)` switches the tremor off and the player out of the
  blows for steady captures. Known limits: a creature hurt by another creature
  does not fight back; with a bystander right beside the player a circle blow
  (stomp, wing beat) finds no free side and the creature keeps circling; the
  slag puddle still affects only the player; ponds do not splash; no knockback
  clip for mobs (they fly in their current pose; the fox shows its fall frames
  from its clip's `min_height`); the Ancient does not react to hits while
  walking; Sylvaroth's blow values are test values until his encounter is
  designed; water has no ripple shader for blows (particles only);
  `CameraTremor` has no settings entry. Implementation:
  [docs/pipeline/README.md](../../../docs/pipeline/README.md#abilities-act-on-the-world-worldimpacts-user-2026-10-01).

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
