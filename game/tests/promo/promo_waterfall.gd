extends RefCounted
## Promo clip "waterfall" (tests/capture_promo_clip.gd): a quiet night by the
## tallest fall in the flat stone mountains near the spawn whose drop faces the
## camera, the player beside its pool in profile. One "start" beat.

## Waterfall: search regions around the spawn, the smallest drop (0.25 m
## steps), how much a step outweighs a metre of distance, where the player
## stands (m out from the foot, m to screen right), how far the frame leans
## from the fall toward the player (0..1), and the clip length (13 s).
const FALL_REGIONS := 6
const FALL_BIOMES := ["stone","mountain"]
const FALL_MIN_STEPS := 4
const FALL_STEP_SCORE := 25.0
const FALL_STAND_OUT := 2.5
const FALL_STAND_SIDE := 1.5
const FALL_DRY_TRIES := 8
const FALL_FRAME_PLAYER := 0.35
const FALL_FRAMES := 780
## The fall lies screen-left of the player (FALL_STAND_SIDE): face it in profile.
const FALL_FACING := "west"


## The capture (tests/capture_promo_clip.gd): frames, beats, camera and helpers.
var cap
var app: Node

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	var fall: Variant = _find_fall()
	if fall==null:
		push_error("No waterfall facing the camera near the spawn")
		return false
	var top: Vector3 = fall.top
	var foot: Vector3 = fall.foot
	var down: Vector3 = fall.down
	# Beside the pool, toward the camera and a little to screen right.
	var right := Vector3(1,0,0) if absf(down.x)<0.5 else Vector3(0,0,-1)
	var authority: TerrainEditAuthority = app.world_root.authority
	var stand := foot+down*FALL_STAND_OUT+right*FALL_STAND_SIDE
	for i in range(FALL_DRY_TRIES):
		if authority.water(TerrainEdits.column_at(stand.x,stand.z))==TerrainEdits.NO_WATER: break
		stand += right*TerrainEdits.COLUMN_METRES
	await cap.go(stand)
	await cap.land()
	# In profile toward the fall (a back view read as a keyhole shape).
	app.player.facing = FALL_FACING
	cap.frame_on = (top+foot)*0.5+(app.player.global_position-foot)*FALL_FRAME_PLAYER
	for i in range(cap.SETTLE_FRAMES): await cap.step()
	print("Waterfall: drop %d steps, top %s foot %s, player %s" % [fall.drop,top,foot,app.player.global_position])
	cap.recording = true
	cap.mark("start")
	for i in range(FALL_FRAMES): await cap.step()
	cap.recording = false
	return true

## The tallest stream drop in the stone country near the spawn (user: the
## flat stone mountains) with its low side east or south (facing the
## camera): {top, foot, down} or null.
func _find_fall() -> Variant:
	var generator: TerracedWorldGenerator = app.world_root.runtime.generator
	if not generator.has_method("stream_network"):
		push_error("This build has no stream network (A4.7 streams)")
		return null
	var streams: Object = generator.call("stream_network")
	var region_cells: int = streams.get_script().get_script_constant_map()["REGION_CELLS"]
	var field := TerracedWorldGenerator.Field.new(generator)
	var cell := TerrainPresenter.CELL_METRES
	var spawn: Vector3 = app.player.position
	var home := Vector2i(floori(spawn.x/cell/region_cells),floori(spawn.z/cell/region_cells))
	var best: Variant = null
	for dy in range(-FALL_REGIONS,FALL_REGIONS+1):
		for dx in range(-FALL_REGIONS,FALL_REGIONS+1):
			var trace: Array = streams.call("trace",generator,home+Vector2i(dx,dy))
			for i in range(trace.size()-1):
				var a: Vector2i = trace[i]
				var b: Vector2i = trace[i+1]
				var drop := field.level(a.x,a.y)-field.level(b.x,b.y)
				if drop<FALL_MIN_STEPS or not (b-a) in [Vector2i(1,0),Vector2i(0,1)]: continue
				if not FALL_BIOMES.has(field.biome(a.x,a.y)) and not FALL_BIOMES.has(field.biome(b.x,b.y)): continue
				var foot := Vector3((a.x+b.x+1)*cell*0.5,field.level(b.x,b.y)*TerracedWorldGenerator.STEP_METRES,(a.y+b.y+1)*cell*0.5)
				var distance := Vector2(foot.x-spawn.x,foot.z-spawn.z).length()
				var score := drop*FALL_STEP_SCORE-distance
				if best==null or score>float(best.score):
					best = {"score":score,"drop":drop,"foot":foot,"top":foot+Vector3.UP*drop*TerracedWorldGenerator.STEP_METRES,
						"down":Vector3(b.x-a.x,0,b.y-a.y)}
	return best
