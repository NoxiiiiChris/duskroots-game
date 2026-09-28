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
