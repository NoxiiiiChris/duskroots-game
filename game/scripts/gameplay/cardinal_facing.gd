class_name CardinalFacing
extends RefCounted
## Binding four-direction facing rule (N/E/S/W) for all directional actors.
## Screen-space input: +x is east, -y is north. The dominant axis wins; near a
## diagonal the previous facing is kept while its axis is still within
## KEEP_RATIO of the other, so analog input and 45° movement do not flicker.

const DIRECTIONS := ["north","east","south","west"]
const KEEP_RATIO := 0.85

static func from_screen(screen: Vector2, current: String) -> String:
	if not screen.is_finite() or screen.length_squared()<=0.0001:
		return current if current in DIRECTIONS else "south"
	var horizontal := "east" if screen.x>0.0 else "west"
	var vertical := "south" if screen.y>0.0 else "north"
	var ax := absf(screen.x)
	var ay := absf(screen.y)
	if current==horizontal and ax>=ay*KEEP_RATIO:
		return horizontal
	if current==vertical and ay>=ax*KEEP_RATIO:
		return vertical
	return horizontal if ax>ay else vertical

## Isometric world direction (movement rotates screen input by +PI/4 around Y).
static func from_world(direction: Vector3, current: String) -> String:
	var screen := direction.rotated(Vector3.UP,-PI/4.0)
	return from_screen(Vector2(screen.x,screen.z),current)

## Screen-space unit vector for a cardinal facing name.
static func screen_vector(direction: String) -> Vector2:
	match direction:
		"north": return Vector2(0,-1)
		"east": return Vector2(1,0)
		"west": return Vector2(-1,0)
	return Vector2(0,1)
