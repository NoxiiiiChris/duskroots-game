class_name OctantFacing
extends RefCounted
## Eight-direction facing for the player (user decision 2026-09-24; the
## Rifthollow ships real renders for every octant). Screen-space input: +x is
## east, -y is north, so W+D faces north-east. Near an octant boundary the
## current facing is kept for HYSTERESIS_DEG so analog input never flickers.
## The Blender-rebuilt mobs (SlimeMotion, Moosling, Fadenfuchs) use it too.

const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
const HYSTERESIS_DEG := 8.0
# Screen angle (atan2 with y down) of each octant centre.
const ANGLES := {"east":0.0,"south-east":45.0,"south":90.0,"south-west":135.0,"west":180.0,
	"north-west":-135.0,"north":-90.0,"north-east":-45.0}

static func from_screen(screen: Vector2, current: String) -> String:
	if not screen.is_finite() or screen.length_squared()<=0.0001:
		return current if current in DIRECTIONS else "south"
	var angle := rad_to_deg(atan2(screen.y,screen.x))
	if current in ANGLES and absf(angle_difference(deg_to_rad(angle),deg_to_rad(float(ANGLES[current]))))<=deg_to_rad(22.5+HYSTERESIS_DEG):
		return current
	var best := "south"
	var best_diff := INF
	for direction: String in DIRECTIONS:
		var diff := absf(angle_difference(deg_to_rad(angle),deg_to_rad(float(ANGLES[direction]))))
		if diff<best_diff:
			best_diff = diff
			best = direction
	return best

## The facing `octants` further round from `from` (clockwise on screen; negative: to the left).
static func turned(from: String, octants: int) -> String:
	return DIRECTIONS[posmod(DIRECTIONS.find(from)+octants,DIRECTIONS.size())]

## Octants from one facing to another, the short way round (negative: to the left).
static func steps(from: String, to: String) -> int:
	var count := DIRECTIONS.size()
	var half := count>>1
	return posmod(DIRECTIONS.find(to)-DIRECTIONS.find(from)+half,count)-half

## World direction (cursor, knockback) mapped back to screen space.
static func from_world(direction: Vector3, current: String) -> String:
	return from_screen(CardinalFacing.world_to_screen(direction),current)

## Screen-space unit vector of a facing name.
static func screen_vector(direction: String) -> Vector2:
	var angle := deg_to_rad(float(ANGLES.get(direction,90.0)))
	return Vector2(cos(angle),sin(angle))
