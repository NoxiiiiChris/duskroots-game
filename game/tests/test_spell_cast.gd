extends SceneTree
## Spells v1: the body's cast (PlayerCast, Documentation/plan/spells.md §3,
## §4, §7.1), headless in the real app on the motion stage
## (tests/fixtures/motion_stage.gd):
##   * a cast the body cannot play yet (the charge archetype) is refused;
##   * without its clips a cast fails closed: refused before anything is
##     paid, nothing of the body changed, the strike unharmed;
##   * with its clips (once the Blender package exported them): the body
##     roots, the spell leaves exactly once at the contact frame, the strike
##     waits, held movement ends the cast from its cancel frame.
## Run with `--fixed-fps 60`.

const STAGE := "res://tests/fixtures/motion_stage.gd"
const STAGE_APP := "res://tests/fixtures/motion_stage_app.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const SETTLE_TICKS := 10
const PHASE_TICKS := 120
const STILL_SPEED := 0.05
## Ticks of the hold walk before its pace is read, and how far off it may be (m/s).
const HOLD_WALK_TICKS := 60
const PACE_SLACK := 0.15
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint"]

var checks := 0
var failures := 0
var app: Node3D
var _stage: GDScript
var _released := 0
## What the last release saw: the hand it named, the clip and frame shown,
## where the spell left from and where the body stood.
var _released_hand := ""
var _released_clip := ""
var _released_frame := -1
var _released_from := Vector3.ZERO
var _released_body := Vector3.ZERO

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0: await _check_cast()
	await _end()
	print("SPELL CAST TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _start() -> void:
	_stage = load(STAGE)
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.player.controls_enabled,"the stage is open and the player moves")

func _end() -> void:
	for action: String in HELD_ACTIONS:
		if InputMap.has_action(action): Input.action_release(action)
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	for frame in range(10): await process_frame

func _tick(count: int = 1) -> void:
	for tick in range(count): await physics_frame

func _place() -> void:
	app.player.reset_local_animation_state()
	app.player.position = _stage.FIELD
	app.player.velocity = Vector3.ZERO
	await _tick(SETTLE_TICKS)

func _speed() -> float:
	return Vector2(app.player.velocity.x,app.player.velocity.z).length()

func _release(hand: String) -> void:
	_released += 1
	_released_hand = hand
	_released_clip = str(app.player.visual.animation)
	_released_frame = app.player.visual.frame
	_released_from = app.player.cast.hand_point()
	_released_body = app.player.global_position

func _check_cast() -> void:
	var player = app.player
	var bolt := SpellBook.spec("element_bolt")
	var ahead: Vector3 = _stage.AHEAD
	await _place()
	check(player.cast.ready_for(SpellBook.spec("earth_thrust"),Vector3.ZERO)!="","a cast without a direction or its clips is refused")
	check(player.cast.ready_for(bolt,Vector3.ZERO)==PlayerCast.NOT_NOW,"a cast without a direction is refused")
	var facing: String = player.facing_for_world_direction(ahead)
	var clips: bool = player.visual.sprite_frames.has_animation(PlayerCast.FLICK+PlayerCast.FIRST_HAND+"_"+facing)
	if not clips:
		check(player.cast.ready_for(bolt,ahead)==PlayerCast.NO_CLIP,"without its clips the bolt's cast is refused")
		check(player.cast.ready_for(SpellBook.spec("discharge"),ahead)==PlayerCast.NO_CLIP and player.cast.ready_for(SpellBook.spec("rift_shield"),ahead)==PlayerCast.NO_CLIP,
			"so are a charge and a shield without theirs")
		check(not player.cast.begin(bolt,ahead,_release) and not player.cast.active and not player.action_locked,"and nothing of the body changes")
		check(player.start_strike(ahead,Callable()),"the strike is unharmed")
		check(player.cast.ready_for(bolt,ahead)==PlayerCast.NOT_NOW,"while it runs no cast starts")
		return
	_released = 0
	check(player.cast.ready_for(bolt,ahead).is_empty() and player.cast.begin(bolt,ahead,_release),"with its clips the bolt's cast starts")
	_check_held(player)
	Input.action_press("move_right")
	await _tick(3)
	check(player.cast.active and player.action_locked and _speed()<STILL_SPEED,"the cast roots the body against the held key")
	check(not player.start_strike(ahead,Callable()),"the strike waits while a cast runs")
	for tick in range(PHASE_TICKS):
		if not player.action_locked: break
		await _tick()
	check(_released==1,"the spell left the hand exactly once, at the contact frame")
	# The flick's clip is the hand's the spell leaves from, shown at its
	# contact frame, the hand ahead of the body (the user's play test
	# 2026-10-23: the other hand's clip played, the spell left from behind).
	check(_released_clip==PlayerCast.FLICK+_released_hand+"_"+facing,"the flick plays the clip of the hand the spell leaves from (%s, %s)" % [_released_clip,_released_hand])
	check(_released_frame==int(player.cast._phases(PlayerCast.FLICK+_released_hand).contact),"the sprite shows the contact frame as the spell leaves (frame %d)" % _released_frame)
	var ahead_m := (_released_from-_released_body).dot(ahead)
	check(ahead_m>0.0,"the spell leaves from the hand ahead of the body, never from behind it (%.2f m)" % ahead_m)
	await _tick()
	check(not player.cast.active and not player.action_locked,"from the cancel frame the held movement ends the cast")
	Input.action_release("move_right")
	await _place()
	player.cast.begin(bolt,ahead,_release)
	check(player.cast.hand==PlayerCast.FIRST_HAND and player.cast.next_hand!=PlayerCast.FIRST_HAND,"the flick alternates its hands")
	player.reset_local_animation_state()
	check(not player.cast.active and player.cast.next_hand==PlayerCast.FIRST_HAND,"a reset ends the cast and starts over with the first hand")
	await _check_charge(ahead)

## What the casting hand holds while the flick winds up (its charge, package
## 4a): drawn in front of the body's depth plane while the hand is seen (the
## body hid it), on the hand's own spot on screen.
func _check_held(player) -> void:
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	var pixel: Array = player.cast.hand_pixel()
	if camera==null or pixel.is_empty():
		print("SPELL CAST TESTS: no camera or no hand anchor on this stage, the held point is not checked")
		return
	var held: Vector3 = player.cast.held_point()
	var hand: Vector3 = player.cast.hand_point()
	var back := camera.global_basis.z
	var level := Vector3(back.x,0.0,back.z).normalized()
	var ahead: float = (held-player.global_position).dot(level)
	var same_spot := camera.unproject_position(held).distance_to(camera.unproject_position(hand))<0.5
	if float(pixel[3])>0.0:
		check(ahead>=player.SPRITE_DEPTH_RADIUS and same_spot,"what the seen hand holds is drawn in front of the body, on the hand's spot (%.2f m)" % ahead)
	else:
		check(held.is_equal_approx(hand),"what a covered hand holds stays at the hand")

## A charge on the real body (spells.md §3, §4): in, hold, the slow hold walk
## at its planned pace with the facing kept toward the aim, and the release
## once after the let-go.
func _check_charge(ahead: Vector3) -> void:
	var player = app.player
	var discharge := SpellBook.spec("discharge")
	await _place()
	check(player.cast.ready_for(discharge,ahead).is_empty() and player.cast.begin(discharge,ahead),"with its clips a charge starts")
	var aimed: String = player.facing
	check(player.cast.phase==PlayerCast.Phase.IN and not player.action_locked,"it begins with its in clip, the body free to walk slowly")
	for tick in range(PHASE_TICKS):
		if player.cast.phase==PlayerCast.Phase.HOLD: break
		await _tick()
	check(player.cast.phase==PlayerCast.Phase.HOLD,"then it holds")
	Input.action_press("move_up")
	await _tick(HOLD_WALK_TICKS)
	var pace := _speed()
	var planned: float = float(player.stride.runtime.gaits[PlayerCast.HOLD_WALK].speed_mps)
	check(player.cast.active and absf(pace-planned)<PACE_SLACK,"it walks slowly at the hold walk's planned pace (%.2f of %.2f m/s)" % [pace,planned])
	check(player.facing==aimed,"facing the aim, whatever way it walks (%s)" % player.facing)
	check(not player.sprinting(),"and never sprints while it holds")
	_released = 0
	player.cast.let_go(_release)
	Input.action_release("move_up")
	for tick in range(PHASE_TICKS*2):
		if not player.cast.active: break
		await _tick()
	check(_released==1 and not player.cast.active and not player.action_locked,"let go, the release leaves once and hands the body back")
