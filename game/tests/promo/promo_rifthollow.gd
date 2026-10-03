extends RefCounted
## Clip 05 "The Rifthollow" (tests/capture_promo_clip.gd -- rifthollow shot=<name>):
## a cinematic trailer told by the narrator, one shot per capture run so every
## shot keeps its own place, time of day and zoom. Seed 1; places picked from the
## location scout 2026-09-30. Remotion cuts, cross-fades and times the shots to
## the narration (promo/tiktok/narration/rifthollow.json).

## The two-tier fall in the grass cliffs (location scout 2026-09-30, after the
## A4.7 merge): the foot cell below its drop.
const FALL_FOOT := Vector3(41,6,179)
## How far the frame leans from the fall toward the player (0..1), and up (m).
const FALL_FRAME_PLAYER := 0.45
const FALL_FRAME_LIFT := 1.5
## Per shot: where (a world point, or "waterfall" for the fall's dry bank),
## the time of day (minutes), whether the clock runs during the shot (light
## changes, e.g. the sunrise), the ortho height (m; 8.5 / 11.33 / 17 show
## Rifthollow texels at exactly 4x / 3x / 2x), how long it records, and
## whether the player is in the picture.
const SHOTS := {
	"establish":{"at":"waterfall","minute":400,"clock":true,"zoom":24.0,"frames":900,"player":false},
	"veins":{"at":Vector3(-145,0,-63),"minute":1320,"clock":false,"zoom":17.0,"frames":960,"player":false},
	"wake":{"at":Vector3(89,0,261),"minute":380,"clock":true,"zoom":8.5,"frames":1680,"player":true},
	"walk":{"at":Vector3(86.5,0,258.5),"minute":430,"clock":true,"zoom":11.33,"frames":1500,"player":true},
	"stone":{"at":Vector3(-49,0,15),"minute":660,"clock":false,"zoom":11.33,"frames":360,"player":true},
	"water":{"at":"waterfall","minute":720,"clock":false,"zoom":11.33,"frames":360,"player":true},
	"root":{"at":Vector3(-155.5,0,117),"minute":560,"clock":false,"zoom":11.33,"frames":360,"player":true},
	"ash":{"at":Vector3(-145,0,-63),"minute":1000,"clock":false,"zoom":11.33,"frames":360,"player":true},
	"dusk":{"at":"waterfall","minute":1050,"clock":false,"zoom":14.0,"frames":840,"player":true},
	"night":{"at":Vector3(-7,0,63),"minute":1380,"clock":false,"zoom":11.33,"frames":600,"player":true},
}
## Camera drift over a shot without the player: where it starts, relative to
## the spot it ends on (m along screen x, screen y).
const DRIFT := {"establish":Vector2(-10,4),"veins":Vector2(-4,2)}
## Dusk: the time of day sweeps from the shot's minute to this one (the clock
## alone moves too slowly for dusk into night inside one shot).
const DUSK_TO_MINUTE := 1170
## Wake: seconds asleep before rising (the narrator's "a Rifthollow" beat), then
## the waking gestures.
const WAKE_SLEEP_FRAMES := 840
const GESTURE_FRAMES := 180
## Walk: frames walking, looking around, walking on.
const WALK_FIRST := 330
const WALK_LOOK := 240
## Montage touches: frames before reaching out.
const TOUCH_DELAY := 90
## Night: frames before the Rifthollow turns toward the forest.
const NIGHT_TURN := 180
## Bank search around the fall's foot: rings of 0.5 m columns out to this many
## metres, ground at most BANK_LEVELS 0.25 m steps off the foot, flat around.
const BANK_METRES := 12.0
const BANK_LEVELS := 4

var cap
var app: Node

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	if not SHOTS.has(cap.shot):
		push_error("Unknown rifthollow shot '%s' (one of %s)" % [cap.shot,SHOTS.keys()])
		return false
	var spec: Dictionary = SHOTS[cap.shot]
	var at: Variant = spec.at
	if spec.at is String:
		# The fall's ground must be streamed in before a dry bank can be found.
		await cap.go(FALL_FOOT)
		await cap.land()
		at = _fall_bank()
	if at==null:
		push_error("No place for shot "+cap.shot)
		return false
	await cap.go(at)
	await cap.land()
	app.zoom_target = float(spec.zoom)
	app.camera.size = app.zoom_target
	app.session.world.state.minute = int(spec.minute)
	app.player.visible = bool(spec.player)
	cap.frame_on = app.player.global_position
	if spec.at is String:
		# Fall and player share the frame; the player faces the fall in profile.
		cap.frame_on = FALL_FOOT.lerp(app.player.global_position,FALL_FRAME_PLAYER)+Vector3.UP*FALL_FRAME_LIFT
		app.player.facing = "east" if CardinalFacing.world_to_screen(FALL_FOOT-app.player.global_position).x>0.0 else "west"
	await _prepare()
	for i in range(cap.SETTLE_FRAMES): await cap.step()
	app.session.time_frozen = not bool(spec.clock)
	cap.recording = true
	cap.mark("start")
	match cap.shot:
		"establish","veins": await _drift(int(spec.frames))
		"wake": await _wake(int(spec.frames))
		"walk": await _walk(int(spec.frames))
		"stone": await _channel(int(spec.frames))
		"water","root","ash": await _touch(int(spec.frames))
		"dusk": await _sit(int(spec.frames))
		"night": await _night(int(spec.frames))
	cap.recording = false
	app.session.time_frozen = true
	print("Rifthollow shot %s: %d frames at %s, ortho %.2f m" % [cap.shot,cap.frame,app.player.global_position,app.camera.size])
	return true

## The nearest dry, flat column beside the fall's foot (screen sides first, as
## the fall shows in profile), or null.
func _fall_bank() -> Variant:
	var authority: TerrainEditAuthority = app.world_root.authority
	var foot := TerrainEdits.column_at(FALL_FOOT.x,FALL_FOOT.z)
	var foot_level := roundi(FALL_FOOT.y/TerracedWorldGenerator.STEP_METRES)
	var best: Variant = null
	var best_score := INF
	var reach := int(BANK_METRES/TerrainEdits.COLUMN_METRES)
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var column := foot+Vector2i(dx,dy)
			var level := authority.height(column)
			if absi(level-foot_level)>BANK_LEVELS or not _dry_flat(authority,column,level): continue
			var at := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,level*TerracedWorldGenerator.STEP_METRES,(column.y+0.5)*TerrainEdits.COLUMN_METRES)
			var screen := CardinalFacing.world_to_screen(at-FALL_FOOT)
			# Beside the fall (screen x) beats above or below it.
			var score := screen.length()+absf(screen.y)*2.0
			if screen.length()>=2.0 and score<best_score:
				best = at
				best_score = score
	return best

func _dry_flat(authority: TerrainEditAuthority, column: Vector2i, level: int) -> bool:
	for dy in range(-1,2):
		for dx in range(-1,2):
			var near := column+Vector2i(dx,dy)
			if authority.water(near)!=TerrainEdits.NO_WATER or authority.height(near)!=level: return false
	return true

## Pose before the settle frames (the first recorded frame already shows it).
func _prepare() -> void:
	match cap.shot:
		"wake":
			# Sleep and get_up exist in the four diagonals only (bed facings).
			app.player.begin_scripted(app.player.global_position,"south-east")
			app.player.play_scripted("sleep")
		"stone","ash": app.player.facing = "west"
		"root": app.player.facing = "west"
		"walk": app.player.facing = "east"
		"night": app.player.facing = "south"

func _hold(frames: int) -> void:
	for i in range(maxi(frames,0)): await cap.step()

func _drift(frames: int) -> void:
	var end: Vector3 = cap.frame_on
	var basis: Basis = app.camera.global_transform.basis
	var move: Vector2 = DRIFT[cap.shot]
	var start := end+basis.x*move.x-basis.y*move.y
	for i in range(frames):
		# Straight, eased: frame_on set per frame (no follow smoothing).
		cap.frame_on = start.lerp(end,smoothstep(0.0,1.0,float(i)/float(frames)))
		await cap.step()

func _wake(frames: int) -> void:
	await _hold(WAKE_SLEEP_FRAMES)
	cap.mark("rise")
	app.player.play_scripted("get_up")
	var rising := 0
	while not app.player.scripted_clip_done():
		await cap.step()
		rising += 1
	app.player.end_scripted(app.player.global_position)
	await _hold(GESTURE_FRAMES/2)
	cap.mark("stretch")
	app.player.clips.play_gesture("idle_stretch")
	await _hold(GESTURE_FRAMES)
	cap.mark("hand")
	app.player.clips.play_gesture("idle_hand")
	await _hold(frames-WAKE_SLEEP_FRAMES-rising-GESTURE_FRAMES*3/2)

func _walk(frames: int) -> void:
	cap.frame_track = func() -> Vector3: return app.player.global_position
	cap.mark("walk")
	await cap.walk(["move_right"],WALK_FIRST)
	cap.mark("look")
	app.player.clips.play_gesture("idle_look")
	await _hold(WALK_LOOK)
	cap.mark("on")
	await cap.walk(["move_right"],frames-WALK_FIRST-WALK_LOOK)

func _channel(frames: int) -> void:
	await _hold(TOUCH_DELAY)
	cap.mark("touch")
	app.player.clips.set_channeling(true)
	await _hold(frames-TOUCH_DELAY)
	app.player.clips.set_channeling(false)

func _touch(frames: int) -> void:
	await _hold(TOUCH_DELAY)
	cap.mark("touch")
	app.player.clips.play_gesture("interact")
	await _hold(frames-TOUCH_DELAY)

func _sit(frames: int) -> void:
	for i in range(TOUCH_DELAY): await _dusk_step(i,frames)
	cap.mark("sit")
	# The sit key path checks controls; no input is pressed meanwhile.
	app.player.controls_enabled = true
	app.player.toggle_sit()
	app.player.controls_enabled = false
	for i in range(TOUCH_DELAY,frames): await _dusk_step(i,frames)

## One frame of the dusk shot, its light moved toward DUSK_TO_MINUTE.
func _dusk_step(i: int, frames: int) -> void:
	app.session.world.state.minute = int(lerpf(float(SHOTS.dusk.minute),DUSK_TO_MINUTE,float(i)/float(frames)))
	await cap.step()

func _night(frames: int) -> void:
	await _hold(NIGHT_TURN)
	cap.mark("turn")
	app.player.facing = "north"
	await _hold(frames-NIGHT_TURN)
