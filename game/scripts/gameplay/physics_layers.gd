class_name PhysicsLayers
extends RefCounted
## Single source of truth for collision layer bits.

const GROUND := 1        # terrain and the bootstrap fallback floor
const SOLID_PROPS := 2   # trees, rocks, occluders
const MOBS := 4          # creatures (slimes, mooslings)
const PLAYER := 8        # local player bodies
const CLIFFS := 16       # terrace cliff walls
const STRUCTURES := 32   # A4 pieces and plates (walkable, not terrain: rays for spawns/props skip them)
const PIECES := 64       # solid structure pieces (door, window, fence, chest, core), also on STRUCTURES
const CLIFF_RAILS := 128 # the rails above cliff walls: they hold only from below (CliffRails)
const DEEP_WATER := 256  # deep water's lids along its edges and the rails over it: they hold
                         # every mob, the player swims (movement package II, user 2026-10-23)

## What every mob body collides with (user decision 2026-09-28): cliffs, solid
## props, players and structure pieces. Ground and plates are walked on through
## MobFooting instead of collision. The rails keep a mob from walking off a
## cliff; a shove takes them out of its way (ActorContact). Deep water's
## lids keep them out of deep water.
const MOB_MASK := CLIFFS|CLIFF_RAILS|DEEP_WATER|SOLID_PROPS|PLAYER|PIECES
