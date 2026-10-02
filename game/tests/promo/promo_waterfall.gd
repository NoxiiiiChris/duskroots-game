extends RefCounted
## Promo clip "waterfall" (tests/capture_promo_clip.gd): a quiet night by a
## waterfall in the flat stone mountains, the player beside its plunge pool
## in profile. One "start" beat. Needs the A4.7 connected water (plunge
## pools, curtain and spray, commit eeb117e9) and seed 1.

## The fall the terrain session built and checked for this clip (seed 1,
## stone country): the foot of its 3.75 m drop, its low side toward the camera.
const FALL_FOOT := Vector3(-283.0,2.0,37.0)
const FALL_HEIGHT := 3.75
## Where the player stands: screen metres beside the foot (tried outward
## until dry ground at the pool's level), a little toward the camera.
const FALL_STAND_SIDE := 2.5
const FALL_STAND_OUT := 0.5
const FALL_STAND_STEP := 0.5
const FALL_STAND_TRIES := 10
## Ground the player may stand on: at most this many 0.25 m steps off the foot.
const FALL_STAND_LEVELS := 2
## How far the frame leans from the fall toward the player (0..1), and the
## clip length (13 s).
const FALL_FRAME_PLAYER := 0.42
const FALL_FRAMES := 780

## The capture (tests/capture_promo_clip.gd): frames, beats, camera and helpers.
var cap
var app: Node

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	var stand: Variant = stand_spot()
	if stand==null:
		push_error("No dry ground beside the waterfall at %s (seed 1, commit eeb117e9?)" % FALL_FOOT)
		return false
	await cap.go(stand)
	await cap.land()
	# In profile toward the fall (a back view read as a keyhole shape).
	var side := CardinalFacing.world_to_screen(FALL_FOOT-app.player.global_position).x
	app.player.facing = "east" if side>0.0 else "west"
	var top := FALL_FOOT+Vector3.UP*FALL_HEIGHT
	cap.frame_on = (top+FALL_FOOT)*0.5+(app.player.global_position-FALL_FOOT)*FALL_FRAME_PLAYER
	for i in range(cap.SETTLE_FRAMES): await cap.step()
	print("Waterfall: foot %s, player %s facing %s" % [FALL_FOOT,app.player.global_position,app.player.facing])
	cap.recording = true
	cap.mark("start")
	for i in range(FALL_FRAMES): await cap.step()
	cap.recording = false
	return true

## A dry spot at the pool's level beside a fall's foot, screen right first:
## the player's position or null (also used by the clip 05 trailer).
func stand_spot(foot: Vector3 = FALL_FOOT) -> Variant:
	var generator: TerracedWorldGenerator = app.world_root.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var authority: TerrainEditAuthority = app.world_root.authority
	var cell := TerrainPresenter.CELL_METRES
	var foot_level := roundi(foot.y/TerracedWorldGenerator.STEP_METRES)
	var out := CardinalFacing.screen_to_world(Vector2(0,1))*FALL_STAND_OUT
	for sign: float in [1.0,-1.0]:
		var side := CardinalFacing.screen_to_world(Vector2(sign,0))
		for i in range(FALL_STAND_TRIES):
			var at := foot+out+side*(FALL_STAND_SIDE+i*FALL_STAND_STEP)
			var column := TerrainEdits.column_at(at.x,at.z)
			if authority.water(column)!=TerrainEdits.NO_WATER or field.stream(floori(at.x/cell),floori(at.z/cell))!=0: continue
			var level := authority.height(column)
			if absi(level-foot_level)<=FALL_STAND_LEVELS:
				return Vector3(at.x,level*TerracedWorldGenerator.STEP_METRES,at.z)
	return null
