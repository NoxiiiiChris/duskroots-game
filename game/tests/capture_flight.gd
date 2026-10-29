extends SceneTree
## Flight review (movement package III dev test, user 2026-10-29,
## plan/flight.md; review tool, not a test): the real game on grass at the
## player's zoom with the rift wings unlocked (PlayerFlight). The figure runs
## along a heading on open ground, jumps, opens the wings, beats up toward
## the height limit, flies on with the key held, turns, lets go into a dive,
## catches it with a beat and comes down on spread wings; shot every
## SHOT_EVERY frames (60 a second with --fixed-fps 60):
##   flight_<time>  at noon and at night (the wings' light)
## `--window-screen=<n>` (after `--`) keeps the capture in a window of
## 1280x800 on screen n, whatever the player's display settings say (a
## full-screen window on macOS stands in a Space of its own, where it is
## hardly drawn). Each run also writes <run>.json: per shot the figure's
## height over the ground, its ground speed, the wings' state and the rift
## energy, and the shots each step of the flight began at.
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_flight.gd -- --window-screen=1
## Writes artifacts/flight/<run>_<nnn>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const SCREEN_ARG := "--window-screen="
const WINDOW_SIZE := Vector2i(1280,800)
const BIOME := "grass"
const TIMES := {"noon":720,"night":1380}
## The way flown: along FIRST (south-east on the screen), then along SECOND
## (south-west).
const FIRST := Vector3.RIGHT
const SECOND := Vector3.BACK
## Frames (60 a second): the run-up before the jump, the wait after the
## jump's crouch before the wings open, between two beats, flying on with
## the key held along each heading, the key let go (the wings fold after
## PlayerFlight.FOLD_AFTER), and after the landing.
const RUN_UP := 6
const OPEN_AFTER := 9
const BEAT_EVERY := 21
const BEATS := 6
const HOLD := 90
const LET_GO := 36
const LANDED := 40
const SETTLE_FRAMES := 40
## The longest a flight is shot (frames).
const MOST_FRAMES := 1200
const SHOT_EVERY := 3

var app: Node
var directory := ""
var _run := ""
var _frame := 0
var _shots := 0
var _marks := {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = WINDOW_SIZE
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/flight")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	_windowed()
	if not await CoverSpot.start_in(self,app,BIOME):
		push_error("The world did not get ready")
		quit(1)
		return
	_windowed()
	app.session.time_frozen = true
	app.player.unlocks = MovementUnlocks.all()
	var spot: Vector3 = app.player.position
	for time: String in TIMES:
		app.session.world.state.minute = TIMES[time]
		await _fly("flight_%s" % time,spot)
	quit(0)

## One flight from `spot`, shot from the run-up to the landing.
func _fly(run: String, spot: Vector3) -> void:
	_run = run
	_frame = 0
	_shots = 0
	_marks = {"steps":{},"shots":[]}
	(app.session.world as DuskrootWorld).rest("local")
	_place(spot)
	for i in range(SETTLE_FRAMES): await physics_frame
	var player = app.player
	_step("run")
	_press(FIRST)
	await _frames(RUN_UP)
	_step("jump")
	await _press_jump()
	while (player.grounded() or player.jump_windup) and _frame<MOST_FRAMES: await _frames(1)
	await _frames(OPEN_AFTER)
	_step("open")
	await _press_jump()
	for beat in range(BEATS):
		await _frames(BEAT_EVERY)
		_step("beat_%d" % beat)
		await _press_jump()
	await _frames(HOLD)
	_step("turn")
	_release_moves()
	_press(SECOND)
	await _frames(HOLD)
	_step("let_go")
	Input.action_release("jump")
	await _frames(LET_GO)
	_step("catch")
	await _press_jump()
	while not player.grounded() and _frame<MOST_FRAMES: await _frames(1)
	_step("landed")
	_release_moves()
	await _frames(LANDED)
	_release()
	var file := FileAccess.open("%s/%s.json" % [directory,run],FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(_marks))
	print("%s: %d shots, %d beats, at %s" % [run,_shots,player.flight.beats,player.position])

## `count` drawn frames, a shot every SHOT_EVERY of them.
func _frames(count: int) -> void:
	for i in range(count):
		await process_frame
		_frame += 1
		if _frame%SHOT_EVERY==0: await _shoot()

## The shot the step `name` begins at.
func _step(name: String) -> void:
	(_marks.steps as Dictionary)[name] = _shots

## A jump press right after a physics tick (pushed between two ticks of the
## 30 Hz physics it can be missed), the key held as a real key is.
func _press_jump() -> void:
	await physics_frame
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	root.push_input(event)
	Input.action_press("jump")

func _shoot() -> void:
	var flight: PlayerFlight = app.player.flight
	var state := ("folded" if flight.folded else "spread") if flight.active else "none"
	var vitals: PlayerVitalsState = app.session.world.player_vitals(app.session.actor_id)
	var speed := Vector2(app.player.velocity.x,app.player.velocity.z).length()
	(_marks.shots as Array).append({"height":snappedf(flight.height,0.01) if is_finite(flight.height) else -1.0,"speed":snappedf(speed,0.01),"wings":state,"energy":snappedf(vitals.rift_energy,0.1)})
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%03d.png" % [directory,_run,_shots])
	_shots += 1

## The capture in a window on the screen `--window-screen` names (none: as
## the settings have it).
func _windowed() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with(SCREEN_ARG): continue
		var screen := clampi(int(arg.trim_prefix(SCREEN_ARG)),0,DisplayServer.get_screen_count()-1)
		root.mode = Window.MODE_WINDOWED
		root.current_screen = screen
		root.size = WINDOW_SIZE
		var usable := DisplayServer.screen_get_usable_rect(screen)
		root.position = usable.position+(usable.size-WINDOW_SIZE)/2

func _place(at: Vector3) -> void:
	_release()
	app.player.reset_local_animation_state()
	app.player.position = at
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = at

## Presses the move keys whose screen vector points along the world heading.
func _press(heading: Vector3) -> void:
	var screen := CardinalFacing.world_to_screen(heading.normalized()).normalized()
	if screen.x>0.0: Input.action_press("move_right",screen.x)
	if screen.x<0.0: Input.action_press("move_left",-screen.x)
	if screen.y>0.0: Input.action_press("move_down",screen.y)
	if screen.y<0.0: Input.action_press("move_up",-screen.y)

func _release_moves() -> void:
	for action: String in ["move_left","move_right","move_up","move_down"]: Input.action_release(action)

func _release() -> void:
	_release_moves()
	Input.action_release("jump")
