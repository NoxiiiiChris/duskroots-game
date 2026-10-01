# Decisions

- `Entity` is a serializable `RefCounted` domain parent held by runtime nodes;
  it is not a universal Godot physics-node inheritance tree.
- Player, mobs, NPCs, plants, resources, projectiles and destructibles are
  Entities and use only their archetype's enabled components.
- Every Entity has level 1–100 and a primary element; XP is active only through
  a progression component.
- Gameplay owns element state. Shader colour is a projection of that state.
- The six base and three special elements use one versioned reaction matrix.
- Persistent terrain reactions are explicit, bounded and allowlisted.
- Wild identity and variants are deterministic; changed/tamed/unique instances
  persist, while unchanged wild instances reconstruct from seed.
- Offscreen entities sleep instead of running physics indefinitely.
- Moosling is the friendly M4 reference Entity. Slime is the first hostile M6
  reference Entity. M7 does not block their local implementation.
- Accepted Moosling-v3 and Slime-v2 art is the production baseline and is not
  regenerated or subjected to another general art approval cycle. Technical
  import, backup, hash and runtime checks remain mandatory.
  *Superseded:* both creatures were rebuilt through the Blender pixel pipeline
  (AGENTS.md, character pipeline 2026-09-24): Slime v3 (2026-09-26) and the
  Moosling rebuild (runtime `creatures/moosling/v3/`, 2026-09-26).
- Mobs and player structures (user, 2026-09-28; alpha-plan §7.1): mob bodies
  collide with `PhysicsLayers.MOB_MASK` (cliffs, solid props, players and
  solid structure pieces on `PIECES`), never with walkable ground; they stand
  on terrain and structure plates through `MobFooting` (one shared probe for
  every mob, server-safe physics queries). Closed doors block, open doors
  pass; the tamed companion rejoins a player it cannot reach.
  *Amended 2026-10-01:* the companion jumps to the player only beyond 30 m;
  blocked by a cliff or wall it waits 2 s and tries again.
- World contact of every mob (user, 2026-10-01; creatures plan §8.2, work
  package 2 on branch `feature/actor-world-contact`, not merged): one
  `ActorContact` per mob body (`game/scripts/entities/contact/actor_contact.gd`,
  simulation only) keeps the body on the ground under it every physics step,
  also when a rift edit moves that ground. Walking toward a rise of 0.4 m or more that
  `MobFooting` lets it climb (about 1 m without a plate overhead) the body gathers 0.1 s and hops; a drop of 0.4 m
  or more is fallen with gravity; smaller steps are eased by the sprite. A mob
  wades by the player's rule (`WorldRoot.speed_scale_at`: lake shore 0.55, pond
  and lava 0.7). Lava: fragment mobs burn by their flame factor and stop at the
  edge unless immune; the Slime burns and keeps out of lava a flame slime at half; Moosling and Fadenfuchs keep out of lava but take no damage
  (they have no hurt or death path). Terrain edits count every body in the
  group `world_actors` with its real body radius (player 0.32 m; before: 0.35 m
  for every body, and the Ancient was not counted). Implementation and
  footfall weights:
  [docs/pipeline/README.md](../../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01).
