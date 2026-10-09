class_name FallDamage
extends RefCounted
## What a fall costs (user 2026-10-01 and 2026-10-08), for the player and
## every mob alike: nothing below SAFE_METRES, rising evenly from there, the
## whole health from LETHAL_METRES, as a share of the body's full health.
## Water at lake level (a lake, a river, a filled pit: where a body wades or
## swims) takes the whole fall; a brook, a pond, a puddle or lava does not.
## A snow layer (where a body trudges through snow) halves it; ground cover
## softens nothing. The height is measured from the highest point of the
## fall to the landing.
## Pure rules: the vitals authority applies the damage (DuskrootSession for
## the player, each mob for itself), so the same runs on a host.

const SAFE_METRES := 4.0
const LETHAL_METRES := 12.0
## Share of the damage a landing in snow leaves.
const SNOW_SHARE := 0.5
## The gaits of water that takes a fall (WorldGait).
const WATER_GAITS := ["wade","swim","stream"]
## How the player's figure takes a landing, by the share of its full health
## it cost: from STAGGER_SHARE it staggers for STAGGER_SECONDS, from
## TUMBLE_SHARE it is thrown onto its back and gets up again (PlayerTumble);
## below, the hurt gesture alone.
const STAGGER_SHARE := 0.25
const TUMBLE_SHARE := 0.5
const STAGGER_SECONDS := 0.7
## The landing jolts the camera (CameraTremor.kick) from KICK_FROM_METRES of
## falling, by this weight per metre fallen.
const KICK_FROM_METRES := 2.0
const KICK_WEIGHT_PER_METRE := 0.8
enum Ground {HARD,SNOW,WATER}

## Share (0..1) of its full health a body loses that fell `height` m onto
## `ground`.
static func share(height: float, ground: Ground) -> float:
	if not is_finite(height) or ground==Ground.WATER: return 0.0
	var hard := clampf((height-SAFE_METRES)/(LETHAL_METRES-SAFE_METRES),0.0,1.0)
	return hard*SNOW_SHARE if ground==Ground.SNOW else hard

## What a body that comes down at `position` lands on (hard ground outside
## a world: stages, tools).
static func ground_at(world: WorldRoot, position: Vector3) -> Ground:
	if world==null: return Ground.HARD
	if world.gait_at(position) in WATER_GAITS: return Ground.WATER
	return Ground.SNOW if world is GeneratedWorld and WorldGait.in_snow(world as GeneratedWorld,position) else Ground.HARD

## Health a body of `health_max` loses that fell `height` m and landed at
## `position` in `world`.
static func points(world: WorldRoot, position: Vector3, height: float, health_max: float) -> float:
	return share(height,ground_at(world,position))*health_max

## The weight the landing of a fall of `height` m jolts the camera with (0
## for a short one).
static func kick(height: float) -> float:
	return height*KICK_WEIGHT_PER_METRE if height>=KICK_FROM_METRES else 0.0
