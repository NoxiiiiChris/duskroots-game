# Decisions

- `Entity` is a serializable `RefCounted` domain parent held by runtime nodes;
  it is not a universal Godot physics-node inheritance tree.
- Player, mobs, NPCs, plants, resources, projectiles and destructibles are
  Entities and use only their archetype's enabled components.
- Every Entity has level 1–100 and a primary element; XP is active only through
  a progression component.
- Gameplay owns element state. Shader colour is a projection of that state.
- The five base elements (nature, earth, water, flame, frost) and the three
  special elements (sun, moon, star) use one versioned reaction matrix
  (`ElementMatrix`, version 2; element palette v2, 2026-09-26).
- Persistent terrain reactions are explicit, bounded and allowlisted.
- Wild identity and variants are deterministic; changed/tamed/unique instances
  persist, while unchanged wild instances reconstruct from seed.
- Offscreen entities sleep instead of running physics indefinitely.
- Moosling is the friendly reference Entity. Slime is the first hostile
  reference Entity. Their local implementation does not wait for multiplayer
  authority (the roadmap's A5 co-op core).
- Accepted Moosling-v3 and Slime-v2 art is the production baseline and is not
  regenerated or subjected to another general art approval cycle. Technical
  import, backup, hash and runtime checks remain mandatory.
  *Superseded:* both creatures were rebuilt through the Blender pixel pipeline
  (AGENTS.md, character pipeline 2026-09-24): Slime v3 (2026-09-26) and the
  Moosling rebuild (runtime `creatures/moosling/v3/`, 2026-09-26; the runtime
  is `creatures/moosling/v4/` since the locomotion rework, 2026-10-02).
- Mobs and player structures (user, 2026-09-28; alpha-plan §7.1): mob bodies
  collide with `PhysicsLayers.MOB_MASK` (cliffs, solid props, players and
  solid structure pieces on `PIECES`), never with walkable ground; they stand
  on terrain and structure plates through `MobFooting` (one shared probe for
  every mob, server-safe physics queries). Closed doors block, open doors
  pass; the tamed companion rejoins a player it cannot reach.
  *Amended 2026-10-01:* the companion jumps to the player only beyond 30 m;
  blocked by a cliff or wall it waits 2 s and tries again.
- World contact of every mob (user, 2026-10-01; creatures plan §8.2, work
  package 2, committed on branch `feature/actor-world-contact` (`949b9180`),
  merged into main 2026-10-02; `main` with the Rifthollow movement batch is merged into the
  branch, `31414518`): one `ActorContact` per mob body
  (`game/scripts/entities/contact/actor_contact.gd`, simulation only) keeps the
  body on the ground under it every physics step, also when a rift edit moves
  that ground. Walking toward a rise of 0.4 m or more that `MobFooting` lets it
  climb (about 1 m without a plate overhead) the body gathers 0.1 s and hops,
  but only where the way is free (`test_move`: a cliff wall or a rock on the
  step means no hop); a drop of 0.4 m or more is fallen with gravity (a body
  killed in the air comes down); smaller steps are eased by the sprite at
  1.5 m/s. A fragment mob's attack movement (bite lunge, ram) does not break
  off for a hop. A mob wades and trudges by the player's rule (`WorldGait`:
  lake shore 0.55, pond and lava 0.7, snow and swamp 0.85). Lava: fragment mobs
  burn by their flame factor and stop at the edge unless immune; the Slime
  burns and keeps out of lava, a flame slime burns at half
  (`DuskrootWorld.FLAME_LAVA_FACTOR`) and is not immune; Moosling and
  Fadenfuchs keep out of lava but take no damage (they have no hurt or death
  path). The Ancient uses the same `ActorContact` (no hops). Terrain edits
  count every body in the group `world_actors` with its real body radius
  (player 0.32 m; before: 0.35 m for every body, and the Ancient was not
  counted). Implementation and footfall weights (Kiesel-Molch 0.8,
  Eisschnepfe 0.3, Glutkäfer 0.4):
  [docs/pipeline/README.md](../../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01).
- Abilities act on the world (user, 2026-10-01, binding; creatures plan §8.2,
  work package 3, built on the same branch on top of work package 2, reviewed
  and committed there 2026-10-02, merged into main 2026-10-02): every ability of every actor is a blow
  resolved by `WorldImpacts` (`game/scripts/entities/contact/world_impacts.gd`),
  also as gameplay. Terrain: only heavy blows (Ancients, future big mobs) dent
  the terrain, permanently like rift edits (as the world actor,
  `TerrainEditAuthority.WORLD_ACTOR`: `submit` refuses the name, only host code
  edits as the world through `submit_as_world`, no cost, no yield), and plots
  with a rift core stay protected for real: the world actor touches no column
  of any rift-core plot, the player's own included
  (`StructureAuthority.terrain_locked`); what small mobs leave are marks
  that regenerate with time (flattened cover, prints). Props only rock
  (nothing breaks); trees shed leaves. Hits: an Ancient's blows hit the player
  and every mob in reach (test stage only); the Ancient reacts to hits (flinch,
  stagger) but has no health; mob attacks can hit other mobs, but mobs avoid
  striking each other (a mob holds its attack while another creature stands in
  the blow); hit mobs and the player fly back visibly by the blow's force
  (`ActorContact.knock` / `launch`, the player's status effect "knockback").
  Water and lava answer (splash, sparks). Mechanics, numbers and known limits:
  [docs/pipeline/README.md](../../../docs/pipeline/README.md#abilities-act-on-the-world-worldimpacts-user-2026-10-01).
  *Decided 2026-10-02 (user, binding):* (1) the player is thrown back only by a
  hard blow (a push of 5 m/s or more, `WorldImpacts.THROW_MIN_PUSH`: the status
  effect "knockback", 0.3 s, with the knockback clip); a lighter blow only
  nudges (the quiet status effect "nudge", 0.15 s, a step of about 0.2 m, the
  hurt gesture stays, no knockback clip, no cue, no dust). (2) Mobs do not
  strike each other on purpose, but nobody blocks for good (`BlowHold`): a
  creature holds its blow while another stands in it, waits 0.6 s, then
  circles its target to the side away from whoever stands in the way until the
  blow is clear (the slime hops round a narrow lane). (3) A creature hit by
  anyone but the player (another creature's blow, an Ancient's) flinches (hurt
  clip, thrown back) and then goes on with what it was doing; only the player's
  blow turns a creature on the player; fighting back against the attacker was
  offered and not chosen (its own package). (4) Steady shots for captures:
  `AncientStage.steady(app)` switches the view tremor off and takes the player
  out of the blows (in the game and on the stage tremor and knockback stay
  on).
- Locomotion rework package (user, 2026-10-02; creatures plan §8.2): the
  Rifthollow and the six existing mobs are brought to the locomotion quality
  rule figure by figure, each in its own session with its own questions, review
  and approval; order: shared foundation + Moosling (done), Rifthollow,
  Fadenfuchs, Kiesel-Molch, Glutkäfer, Eisschnepfe, Slime. Valid for every
  figure: a start out of the stance, a stop after the left and the right strike,
  gait-change and curve clips to both sides; standing turns in 45 degree steps;
  in motion the facing changes only at a foot's strike, at most 45 degrees per
  step; the body of a mob steps on with each pose (no gliding); a walking figure
  stands on one pivot in every direction only where the user decides so for that figure (the Moosling does; asked per figure, user 2026-10-02); review by browser compare page plus
  stride strips from the game; open choices are built switchable and the losers
  deleted; the step sound of small mobs is decided per figure; for the
  Rifthollow both planted-feet variants sit behind a developer switch and the
  user picks in the game (physics and input untouched). Implementation:
  [docs/pipeline/README.md](../../../docs/pipeline/README.md) "Planned
  locomotion".
