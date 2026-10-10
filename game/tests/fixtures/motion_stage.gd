class_name MotionStage
extends WorldRoot
## The stage of the player's trajectory test (test_player_motion.gd): the
## bootstrap floor plus four fixed colliders, each some metres along AHEAD
## from its own start point, and a gait and a water level that are answered
## explicitly. Nothing here is generated, streamed or random.

## The world direction the "move_right" key walks toward.
static var AHEAD: Vector3 = CardinalFacing.screen_to_world(Vector2.RIGHT).normalized()

## Start points (m). The open field has nothing near it.
const FIELD := Vector3(0.0,0.0,0.0)
const STEP_START := Vector3(-12.0,0.0,-8.0)
const WALL_START := Vector3(12.0,0.0,-8.0)
const LEDGE_LOW_START := Vector3(-12.0,LEDGE_LOW_HEIGHT,8.0)
const LEDGE_HIGH_START := Vector3(12.0,LEDGE_HIGH_HEIGHT,8.0)
## The step: within the body's step-up height, its near face this far ahead.
const STEP_HEIGHT := 0.5
const STEP_DISTANCE := 1.5
const STEP_SIZE := 4.0
## The wall: too high for anything, its near face this far ahead.
const WALL_HEIGHT := 3.0
const WALL_DISTANCE := 1.5
const WALL_WIDTH := 4.0
const WALL_DEPTH := 1.0
## The ledges: platforms the body starts on and walks off (a light and a
## heavy fall); the edge lies half a platform ahead.
const LEDGE_LOW_HEIGHT := 1.2
const LEDGE_HIGH_HEIGHT := 2.6
const LEDGE_SIZE := 4.0

## What the stage answers under the feet.
var stage_gait := ""
var stage_water_level := NAN

func gait_at(_position: Vector3) -> String:
	return stage_gait

func water_level_at(_position: Vector3) -> float:
	return stage_water_level

func spawn_point() -> Vector3:
	return FIELD

func _ready() -> void:
	super()
	for box: Dictionary in boxes():
		_add_box(str(box.name),box.centre as Vector3,box.size as Vector3)

## The stage's colliders (the fixture's head keeps them).
static func boxes() -> Array[Dictionary]:
	var step_centre := STEP_START+AHEAD*(STEP_DISTANCE+STEP_SIZE*0.5)
	var wall_centre := WALL_START+AHEAD*(WALL_DISTANCE+WALL_DEPTH*0.5)
	return [
		{"name":"Step","centre":Vector3(step_centre.x,STEP_HEIGHT*0.5,step_centre.z),"size":Vector3(STEP_SIZE,STEP_HEIGHT,STEP_SIZE)},
		{"name":"Wall","centre":Vector3(wall_centre.x,WALL_HEIGHT*0.5,wall_centre.z),"size":Vector3(WALL_WIDTH,WALL_HEIGHT,WALL_DEPTH)},
		{"name":"LedgeLow","centre":Vector3(LEDGE_LOW_START.x,LEDGE_LOW_HEIGHT*0.5,LEDGE_LOW_START.z),"size":Vector3(LEDGE_SIZE,LEDGE_LOW_HEIGHT,LEDGE_SIZE)},
		{"name":"LedgeHigh","centre":Vector3(LEDGE_HIGH_START.x,LEDGE_HIGH_HEIGHT*0.5,LEDGE_HIGH_START.z),"size":Vector3(LEDGE_SIZE,LEDGE_HIGH_HEIGHT,LEDGE_SIZE)},
	]

## A ground box whose depth (local z) runs along AHEAD.
func _add_box(box_name: String, centre: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = PhysicsLayers.GROUND
	body.collision_mask = 0
	body.transform = Transform3D(Basis.looking_at(AHEAD,Vector3.UP),centre)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
