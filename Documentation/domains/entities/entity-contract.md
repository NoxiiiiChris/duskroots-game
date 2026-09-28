# Entity, element and mob contract

Status: target contract, `Partially Implemented`; what exists today is in
[current state](current-state.md).

## Entity record

Every Entity has:

```text
Entity {
  entity_id: EntityId
  archetype_id: EntityArchetypeId
  entity_revision: int
  level: int                    # inclusive 1..100
  xp: int
  growth_profile_version: int
  primary_element: ElementId
  secondary_affinities: Array[ElementId]
  faction_id: FactionId
  relationship_tags: Array[StringName]
  lifecycle_state: EntityLifecycle
  origin: EntityOrigin
  enabled_components: Array[ComponentId]
}
```

IDs and revisions are stable domain values and never Node instance IDs or
floating-point transforms. All Entities have a level and primary element. XP
changes only when their archetype enables progression; transient projectiles
and ordinary pickups normally retain a static level.

Optional components are: vitals, progression, element/reactions, faction,
perception, hierarchical FSM, Surface-Graph navigation/local steering, combat,
interaction, spawn/streaming, presentation/animation/shader, persistence and
companion/talent tree.

## Elements

Elements are the eight forces of the Ancients (palette v2, user decision
2026-09-26, [ancients.md](../narrative-and-cultures/ancients.md)). Base
(terrestrial) elements are `nature`, `earth`, `water`, `flame` and `frost`.
Special (celestial) elements are `sun`, `moon` and `star`; they are extremely
rare and reached only through evolution. The retired ids `storm` (now
`water`), `light` and `shadow` (removed, fall back to `nature`) are rewritten
when a save loads (`Entity.LEGACY_ELEMENTS`, `SaveSchema.migrate_elements`). A versioned data matrix owns
strengths, weaknesses, resistances, status effects, allowed combinations and a
small allowlist of bounded persistent terrain reactions.

Element evolution is a versioned recipe evaluated from archetype, level,
location, celestial state, items and events. Gameplay state selects shader
parameters; shaders never infer or mutate an element.

## Level and spawn derivation

Wild levels combine an area band, bounded world progress and deterministic
variation derived from world seed and spawn identity. Ecological spawn profiles
may use biome, moon phase, time, weather, elevation, rarity and population
budget. Candidate selection must remain deterministic across frame rate, load
order, revisit and changed chunk scheduling.

Three shared size classes are supported: `small`, `normal`, `large`. Each uses
authored collider, range and bounded stat profiles. Arbitrary scene scaling is
not a gameplay size system.

## Simulation, persistence and authority

- Unchanged wild entities reconstruct from stable spawn IDs.
- Changed, unique and tamed entities persist identity-stable deltas or full
  state as required by their archetype.
- Unloaded entities sleep; no continuous offscreen physics simulation exists.
- Defeated instances remain removed. A spawn point may create a new entity with
  a new ID after its data-driven cooldown.
- Save extensions use a new versioned boundary and never mutate protected
  schema-3 or legacy saves.
- Local implementation does not wait for M7. Host authority, sender binding,
  reconnect and duplicate prevention remain explicit M7 acceptance work.

## Mob foundation

`MobArchetype`, Entity Registry, ecological spawn profiles, hierarchical FSM,
sensors, Surface-Graph routing, local steering, faction matrix and
sleep/reconstruction are shared systems. AI and damage authority do not live in
animation/presentation adapters.

### Moosling — M4 friendly reference Entity

- Friendly, curious and cautious; observes and may approach.
- Keeps distance from hectic movement and flees after damage.
- Usually `nature`; rare `moon` or `star` variants use only a subtle aura.
- No body-colour or size variants.
- All variants are tameable at data-driven difficulty.
- Trust grows through time, calm proximity, positive interactions and suitable
  food.
- Multiple owned Mooslings may persist; only one is active per player.
- A combinable talent tree has exploration, farm-help and healing branches.
- No offensive attack. Initial abilities reuse Idle/Walk plus shader/VFX.
- Visible K.O. remains `Blocked` until a dedicated reviewed clip exists.

### Slime — M6 hostile reference Entity

- Immediately hostile; perceives by line of sight, proximity and sound.
- Bounded pursuit, forget and leash distances.
- Telegraphs a jump attack; damage exists only during the authoritative active
  hit window.
- No initial loot and no dependency on the removed inventory.
- Nine elemental subtypes and three size classes form 27 controlled variants.
- Element changes shader palette, resistances, attack effect and bounded
  behaviour; size changes authored collider/range/stat curves.
- Element and size derive deterministically from world seed and spawn ID.
- The existing `SlimeMotion` remains a presentation adapter; AI, damage and
  state authority must be moved into their owning components.
