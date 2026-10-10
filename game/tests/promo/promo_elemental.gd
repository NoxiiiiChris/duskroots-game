extends RefCounted
## Test fight "Geröllwächter" (tests/capture_promo_clip.gd -- elemental; user
## 2026-10-10: a complete fight scene against the player dummy): one unbroken
## fight on the elementals' test stage. The elemental fights by itself; the
## dummy is the Rifthollow led through the game's own paths (move actions, the
## rift tool's slash): it walks in, strikes while it is close, backs off for a
## while so the ranged attacks come too, and is kept alive (a dummy does not
## die). The fight runs from the heap's waking to its death.

## Ortho height (m): one sprite texel is one pixel of the 1920 px frame.
const ZOOM := 15.168
const MINUTE := 1185
## The frame follows the middle between both, this far up (m).
const FRAME_LIFT_M := 0.8
## The heap before the dummy walks in, and after its death (frames).
const OPEN_FRAMES := 90
const CLOSE_FRAMES := 240
## The dummy: it strikes from within STRIKE_M of the elemental (or its stuck
## fist), closing in for CLOSE_S, then keeps AWAY_M off for AWAY_S; a slash
## every SLASH_S.
const STRIKE_M := 1.7
const CLOSE_S := 7.0
const AWAY_S := 5.0
const AWAY_M := 6.4
## Backing off, it keeps this far inside the chamber's edge (m).
const EDGE_M := 0.8
const SLASH_S := 0.5
## A move action is held when its axis is this strong.
const AXIS_MIN := 0.38
const MOVES := {"move_left":Vector2.LEFT,"move_right":Vector2.RIGHT,"move_up":Vector2.UP,"move_down":Vector2.DOWN}
const LIMIT_FRAMES := 7200

var cap
var app: Node
var actor: ElementalActor
var _clock := 0.0
var _slash_wait := 0.0

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	actor = ElementalStage.build(app)
	if actor==null:
		push_error("No runtime export for the elemental")
		return false
	if app.tremor!=null: app.tremor.enabled = false
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	app.session.world.state.minute = MINUTE
	app.player.facing = "north"
	cap.frame_track = func() -> Vector3: return (actor.global_position+app.player.global_position)*0.5+Vector3.UP*FRAME_LIFT_M
	actor.state_changed.connect(func(next: String) -> void: cap.mark("state:"+next))
	actor.cue.connect(func(id: String, _at: Vector3) -> void: cap.mark("cue:"+id))
	for i in range(cap.SETTLE_FRAMES): await cap.step()
	cap.recording = true
	cap.mark("heap")
	for i in range(OPEN_FRAMES): await cap.step()
	app.player.controls_enabled = true
	for i in range(LIMIT_FRAMES):
		if actor.state=="dead": break
		_lead(1.0/float(cap.FPS))
		await cap.step()
	_release()
	app.player.controls_enabled = false
	cap.mark("slain")
	for i in range(CLOSE_FRAMES): await cap.step()
	cap.recording = false
	print("Elemental fight: %d frames, slain: %s" % [cap.frame,actor.state=="dead"])
	return true

## One frame of the dummy: alive and with energy, toward or away from the
## elemental through the move actions, a slash at whatever is in reach.
func _lead(delta: float) -> void:
	var vitals: PlayerVitalsState = app.session.world.vitals.get(app.player.actor_id)
	vitals.health = vitals.health_max
	vitals.rift_energy = vitals.rift_energy_max
	_clock = fmod(_clock+delta,CLOSE_S+AWAY_S)
	_slash_wait = maxf(0.0,_slash_wait-delta)
	app.tool.fight.tick(delta)
	var here: Vector3 = app.player.global_position
	var goal := actor.global_position
	for fist: ElementalFist in actor.hands.fists:
		if fist.hand.exposed() and fist.global_position.distance_to(here)<goal.distance_to(here): goal = fist.global_position
	var to := Vector3(goal.x-here.x,0.0,goal.z-here.z)
	var closing := _clock<CLOSE_S or actor.state in ["rest","assemble"]
	var wanted := Vector3.ZERO
	if closing and to.length()>STRIKE_M: wanted = to
	# Backing off, it stays inside the chamber (the elemental would let go of it).
	elif not closing and to.length()<AWAY_M and Vector3(here.x-actor.home.x,0.0,here.z-actor.home.z).length()<actor.chamber_m-EDGE_M: wanted = -to
	_press(CardinalFacing.world_to_screen(wanted).normalized() if wanted.length_squared()>0.0 else Vector2.ZERO)
	if closing and to.length()<=STRIKE_M+actor.body_radius() and _slash_wait<=0.0 and actor.state not in ["rest","assemble","death"]:
		_slash_wait = SLASH_S
		app.tool.target_point = goal
		app.tool.fight.slash()

func _press(screen: Vector2) -> void:
	for action: String in MOVES:
		if screen.dot(MOVES[action])>=AXIS_MIN: Input.action_press(action)
		else: Input.action_release(action)

func _release() -> void:
	for action: String in MOVES: Input.action_release(action)
