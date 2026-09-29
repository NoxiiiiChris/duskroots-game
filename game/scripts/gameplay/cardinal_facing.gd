class_name CardinalFacing
extends RefCounted
## Binding four-direction facing rule (N/E/S/W) for all directional actors.
## Screen-space input: +x is east, -y is north.
## Held direction keys (player): the most recently pressed key that still
## contributes to the movement wins, so W then D faces east and D then W
## faces north (from_pressed). Without a key order (analog input, mobs,
## cursor directions) the dominant axis wins; near a diagonal the previous
## facing is kept while its axis is still within KEEP_RATIO of the other.

const DIRECTIONS := ["north","east","south","west"]
const KEEP_RATIO := 0.85
const ACTION_DIRECTIONS := {"move_up":"north","move_right":"east","move_down":"south","move_left":"west"}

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

## `order` lists held directions, newest first. Opposite keys cancel in
## `screen`, so a newest key that no longer moves the actor is skipped.
static func from_pressed(order: Array, screen: Vector2, current: String) -> String:
	if not screen.is_finite() or screen.length_squared()<=0.0001:
		return current if current in DIRECTIONS else "south"
	for direction: Variant in order:
		if direction in DIRECTIONS and screen_vector(str(direction)).dot(screen)>0.1:
			return str(direction)
	return from_screen(screen,current)

## Updates a newest-first held-key order from the current key state. Keys
## pressed in the same frame are ordered by strength (analog sticks); on a
## tie the current facing stays newest, so a simultaneous press never flips it.
static func update_pressed(order: Array, strengths: Dictionary, current: String = "") -> void:
	for direction: Variant in order.duplicate():
		if float(strengths.get(direction,0.0))<=0.0: order.erase(direction)
	var fresh: Array = []
	for direction: String in DIRECTIONS:
		if float(strengths.get(direction,0.0))>0.0 and direction not in order: fresh.append(direction)
	fresh.sort_custom(func(a: String, b: String) -> bool:
		if not is_equal_approx(float(strengths[a]),float(strengths[b])): return float(strengths[a])<float(strengths[b])
		return b==current and a!=current)
	for direction: String in fresh: order.push_front(direction)

## World yaw of the screen axes. The production camera is isometric: it looks
## down the grid diagonal, so screen input is rotated +45° around Y into the
## world. Every screen<->world conversion goes through here.
const SCREEN_YAW := PI/4.0
## Unit vector from the focus toward the camera (equal axes: true isometry).
const CAMERA_BACK := Vector3(0.5773502691896258,0.5773502691896258,0.5773502691896258)
## Sine and cosine of the view's elevation (35.26 deg): CAMERA_BACK.y and the
## length of its horizontal part.
const VIEW_SIN := 0.5773502691896258
const VIEW_COS := 0.816496580927726
## Upright (Y-billboard) sprites rendered at the camera's elevation show
## their height foreshortened by VIEW_COS; their texel rows stand this much
## taller so texels are square on screen and the sprite shows at its
## rendered size (user 2026-09-29: props and creatures).
const UPRIGHT_ROW_SCALE := 1.0/VIEW_COS
## Node scale of an upright creature sprite (rows UPRIGHT_ROW_SCALE tall).
const UPRIGHT_SCALE := Vector3(1.0,UPRIGHT_ROW_SCALE,1.0)

## World height of `texels` rows of an upright sprite with `pixel_size`
## (jump lifts in texels, creature frames).
static func upright_metres(texels: float, pixel_size: float) -> float:
	return texels*pixel_size*UPRIGHT_ROW_SCALE

static func screen_to_world(screen: Vector2) -> Vector3:
	return Vector3(screen.x,0,screen.y).rotated(Vector3.UP,SCREEN_YAW)

static func world_to_screen(direction: Vector3) -> Vector2:
	var screen := direction.rotated(Vector3.UP,-SCREEN_YAW)
	return Vector2(screen.x,screen.z)

## World direction (for cursors, mobs and knockback) mapped back to screen space.
static func from_world(direction: Vector3, current: String) -> String:
	return from_screen(world_to_screen(direction),current)

## Screen-space unit vector for a cardinal facing name.
static func screen_vector(direction: String) -> Vector2:
	match direction:
		"north": return Vector2(0,-1)
		"east": return Vector2(1,0)
		"west": return Vector2(-1,0)
	return Vector2(0,1)
