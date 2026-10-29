extends SceneTree
## Swimming (movement package II, M2; user 2026-10-23), headless in the real
## app on SwimStage: a dug basin with a ramp and banks, and a lake of the
## generator's deep-water cells.
##   * the body swims from chest-deep water on, floats with its feet
##     FLOAT_DEPTH under the surface and stands again where the ground rises;
##   * it swims at 60 % of the walk speed, at 85 % with the sprint key, which
##     drains stamina (a full bar in about 20 s) and ends with it;
##   * the jump key pushes it onto a bank up to 1 m over the water, not onto a
##     higher one, and does nothing without a bank;
##   * it swims up onto a submerged shelf from the deep side and stands;
##   * a push right after it came into the water stays a number;
##   * it drops into deep water without harm;
##   * it never swims in lava (the world's "pond");
##   * deep water's lids let the player in and keep a mob out;
##   * dry ground never swims.
##
## Run with `--fixed-fps 30` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const PlayerScript := preload("res://scripts/gameplay/player.gd")
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
const DELTA := 1.0/FPS
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## (half a second)
const SETTLE_TICKS := FPS/2
## How close the floating body keeps to its float depth (m), how close a
## measured speed comes to the wanted one (share), how close a stamina
## drain comes to its rate (share).
const FLOAT_TOLERANCE := 0.05
const SPEED_TOLERANCE := 0.04
const DRAIN_TOLERANCE := 0.15
## Ticks a swim is measured over, after this many to reach its speed (1 s,
## 1 s), a walk (6 s) and a jump key's push (1.5 s).
const MEASURE_TICKS := FPS
const RAMP_UP_TICKS := FPS
const WALK_TICKS := 6*FPS
const KICK_TICKS := 3*FPS/2
## Ticks a swimmer placed near a bank swims toward it, so it touches it (2/3 s).
const APPROACH_TICKS := 2*FPS/3
## Stamina left before the empty swim, and the ticks it swims in two halves
## (both inside the recovery's delay once the bar is empty; half a second
## each).
const ALMOST_EMPTY := 1.0
const EMPTY_TICKS := FPS/2
const FALL_HEIGHT := 4.0
## A spot of plain ground far from all water.
const DRY_SPOT := Vector3(4.0,0.0,4.0)
const MOB_RADIUS := 0.3
const MOB_HEIGHT := 0.8
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint"]

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0:
		await _check_ramp()
		await _check_speeds()
		await _check_stamina_empty()
		await _check_kicks()
		await _check_shelf()
		await _check_fall_in()
		await _check_lava()
		await _check_lake()
		await _check_dry()
	await _end()

func _start() -> void:
	_stage = load(STAGE)
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.world_root.get_script()==_stage,"the stage is open and play has started")
	check(app.player.controls_enabled and app.player.is_physics_processing(),"the player moves")

func _end() -> void:
	_release_all()
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("PLAYER SWIM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the checks -------------------------------------------------------------------

## Down the ramp into the deep part: it swims at its float depth; back up
## the ramp: it stands again.
func _check_ramp() -> void:
	var basin := SwimStage.basin_rect()
	var row := basin.get_center().y
	await _place(Vector3(basin.position.x-1.0,0.0,row))
	_press(Vector3.RIGHT,false)
	await _ticks(WALK_TICKS)
	_release_all()
	var player = app.player
	check(player.swim.active and player.gait=="swim","the body swims where the water is chest deep (%s, gait %s)" % [player.global_position,player.gait])
	await _ticks(SETTLE_TICKS)
	check(absf(player.global_position.y-(0.0-PlayerSwim.FLOAT_DEPTH))<FLOAT_TOLERANCE,"it floats with its feet %.1f m under the surface (%.3f)" % [PlayerSwim.FLOAT_DEPTH,player.global_position.y])
	_press(Vector3.LEFT,false)
	await _ticks(WALK_TICKS)
	_release_all()
	check(not player.swim.active and player.gait!="swim","up the ramp it stands again (%s, gait %s)" % [player.global_position,player.gait])

## Its speeds: 60 % of the walk, 85 % with the sprint key, which drains
## stamina at a full bar per 20 s.
func _check_speeds() -> void:
	var player = app.player
	var walk: float = player.walk_speed()
	var plain := await _swim_speed(false)
	check(absf(plain-walk*PlayerSwim.SPEED_SHARE)<=walk*PlayerSwim.SPEED_SHARE*SPEED_TOLERANCE,"it swims at %.0f %% of the walk speed (%.2f m/s, walk %.2f)" % [PlayerSwim.SPEED_SHARE*100.0,plain,walk])
	var vitals := _vitals()
	var before := vitals.stamina
	var fast := await _swim_speed(true)
	var drained := before-vitals.stamina
	var seconds := float(RAMP_UP_TICKS+MEASURE_TICKS)*DELTA
	check(absf(fast-walk*PlayerSwim.SPRINT_SHARE)<=walk*PlayerSwim.SPRINT_SHARE*SPEED_TOLERANCE,"with the sprint key at %.0f %% (%.2f m/s)" % [PlayerSwim.SPRINT_SHARE*100.0,fast])
	var rate := PlayerVitalsState.SWIM_SPRINT_COST_PER_SECOND
	check(absf(drained-rate*seconds)<=rate*seconds*DRAIN_TOLERANCE,"the fast swim drains about %.1f stamina a second (%.1f in %.1f s)" % [rate,drained,seconds])

## With its stamina gone the fast swim ends: the plain speed again, for the
## recovery's delay at least (then the bar refills and the sprint may start
## again from SPRINT_RESTART_MIN).
func _check_stamina_empty() -> void:
	var player = app.player
	var basin := SwimStage.basin_rect()
	await _place_swimming(Vector3(basin.position.x+float(SwimStage.RAMP+1)*TerrainEdits.COLUMN_METRES,-PlayerSwim.FLOAT_DEPTH,basin.get_center().y))
	_vitals().stamina = ALMOST_EMPTY
	_press(Vector3.RIGHT,true)
	await _ticks(EMPTY_TICKS)
	var start: Vector3 = player.global_position
	await _ticks(EMPTY_TICKS)
	var end: Vector3 = player.global_position
	_release_all()
	var speed := Vector2(end.x-start.x,end.z-start.z).length()/(float(EMPTY_TICKS)*DELTA)
	var walk: float = player.walk_speed()
	check(_vitals().stamina<PlayerVitalsState.SPRINT_RESTART_MIN,"the fast swim emptied the bar (%.1f)" % _vitals().stamina)
	check(absf(speed-walk*PlayerSwim.SPEED_SHARE)<=walk*PlayerSwim.SPEED_SHARE*SPEED_TOLERANCE,"with no stamina the sprint key swims at the plain speed (%.2f m/s)" % speed)
	_vitals().stamina = _vitals().stamina_max

## The jump key: onto the east bank (0.75 m over the water), not onto the
## north one (1.5 m), nothing with no bank ahead.
func _check_kicks() -> void:
	var player = app.player
	var basin := SwimStage.basin_rect()
	var row := basin.get_center().y
	var bank_x := basin.end.x
	await _place_swimming(Vector3(bank_x-0.6,-PlayerSwim.FLOAT_DEPTH,row))
	_press(Vector3.RIGHT,false)
	await _ticks(APPROACH_TICKS)
	_jump()
	await _ticks(KICK_TICKS)
	_release_all()
	var bank := float(SwimStage.EAST_HEIGHT)*TerrainEdits.STEP_METRES
	check(not player.swim.active and player.global_position.x>bank_x and absf(player.global_position.y-bank)<FLOAT_TOLERANCE,"the jump key pushes it onto a bank %.2f m over the water (%s)" % [bank,player.global_position])
	var north := basin.position.y
	var deep_x := basin.position.x+float(SwimStage.RAMP+SwimStage.DEEP/2)*TerrainEdits.COLUMN_METRES
	await _place_swimming(Vector3(deep_x,-PlayerSwim.FLOAT_DEPTH,north+0.6))
	_press(Vector3.FORWARD,false)
	await _ticks(APPROACH_TICKS)
	_jump()
	await _ticks(KICK_TICKS)
	_release_all()
	check(player.swim.active and player.global_position.z>north,"a bank %.1f m over the water is too high (%s)" % [float(SwimStage.NORTH_HEIGHT)*TerrainEdits.STEP_METRES,player.global_position])
	await _place_swimming(Vector3(deep_x,-PlayerSwim.FLOAT_DEPTH,row))
	_jump()
	await _ticks(KICK_TICKS)
	check(player.swim.active and not player.jump_active and absf(player.global_position.y+PlayerSwim.FLOAT_DEPTH)<FLOAT_TOLERANCE,"with no bank ahead the jump key does nothing (%s)" % player.global_position)

## From the deep part onto the submerged shelf: it rides over its edge and
## stands on it. A push at once on coming into the water, toward ground
## lower than the feet, is refused and leaves the body's speed a number.
func _check_shelf() -> void:
	var player = app.player
	var shelf := SwimStage.shelf_rect()
	var shelf_top := -float(SwimStage.SHELF_DEPTH)*TerrainEdits.STEP_METRES
	await _place_swimming(Vector3(shelf.get_center().x,-PlayerSwim.FLOAT_DEPTH,shelf.position.y-1.0))
	_press(Vector3.BACK,false)
	await _ticks(WALK_TICKS/2)
	_release_all()
	check(not player.swim.active and absf(player.global_position.y-shelf_top)<FLOAT_TOLERANCE,"from the deep side it gets onto a shelf %.2f m under the water and stands (%s)" % [-shelf_top,player.global_position])
	var basin := SwimStage.basin_rect()
	await _place(Vector3(basin.position.x+float(SwimStage.RAMP)*TerrainEdits.COLUMN_METRES,0.5,basin.get_center().y))
	_press(Vector3.LEFT,false)
	var finite := true
	for tick in range(KICK_TICKS):
		if player.swim.active and not player.jump_active: _jump()
		await physics_frame
		finite = finite and is_finite(player.velocity.y) and is_finite(player.global_position.y)
	_release_all()
	check(finite and player.swim.active,"a push on coming into the water toward lower ground is refused, the speed stays a number (%s)" % player.global_position)

## A lava pit the world names "pond", with a level of its own: never swum.
func _check_lava() -> void:
	var player = app.player
	var lava := SwimStage.lava_rect()
	await _place(Vector3(lava.get_center().x,-PlayerSwim.FLOAT_DEPTH,lava.get_center().y))
	check(not player.swim.active and player.gait==SwimStage.LAVA_GAIT,"lava is never swum in (gait %s)" % player.gait)

## Dropped over the deep part it comes down in the water, unharmed.
func _check_fall_in() -> void:
	var player = app.player
	var basin := SwimStage.basin_rect()
	var deep_x := basin.position.x+float(SwimStage.RAMP+SwimStage.DEEP/2)*TerrainEdits.COLUMN_METRES
	var health := _vitals().health
	await _place(Vector3(deep_x,FALL_HEIGHT,basin.get_center().y))
	await _ticks(WALK_TICKS/2)
	check(player.swim.active and absf(player.global_position.y+PlayerSwim.FLOAT_DEPTH)<FLOAT_TOLERANCE,"a body dropped into deep water swims (%s)" % player.global_position)
	check(_vitals().health==health,"a drop of %.0f m into the water costs nothing (%.1f of %.1f)" % [FALL_HEIGHT,_vitals().health,health])

## The generator's deep water: the player walks off its edge and swims, a
## mob stops at its lid.
func _check_lake() -> void:
	var player = app.player
	var lake := SwimStage.lake_rect()
	var row := lake.get_center().y
	await _place(Vector3(lake.position.x-1.5,0.0,row))
	_press(Vector3.RIGHT,false)
	await _ticks(WALK_TICKS/2)
	_release_all()
	check(player.global_position.x>lake.position.x+PlayerScript.BODY_RADIUS and player.swim.active,"the player passes deep water's lid and swims (%s)" % player.global_position)
	var mob := CharacterBody3D.new()
	mob.collision_layer = PhysicsLayers.MOBS
	mob.collision_mask = PhysicsLayers.MOB_MASK|PhysicsLayers.GROUND
	var capsule := CapsuleShape3D.new()
	capsule.radius = MOB_RADIUS
	capsule.height = MOB_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = MOB_HEIGHT*0.5
	mob.add_child(shape)
	mob.position = Vector3(lake.position.x-1.5,0.0,row+1.0)
	root.add_child(mob)
	for tick in range(WALK_TICKS/2):
		await physics_frame
		mob.velocity = Vector3(PlayerScript.WALK_SPEED,0.0,0.0)
		mob.move_and_slide()
	check(mob.position.x<lake.position.x,"a mob stops at deep water's lid (x %.2f, the lake from %.1f)" % [mob.position.x,lake.position.x])
	mob.queue_free()

## Dry ground: no swim, the plain gait.
func _check_dry() -> void:
	var player = app.player
	await _place(DRY_SPOT)
	_press(Vector3.RIGHT,false)
	await _ticks(RAMP_UP_TICKS)
	_release_all()
	check(not player.swim.active and player.gait=="","dry ground never swims (gait %s)" % player.gait)

# --- helpers ----------------------------------------------------------------------

## The mean ground speed (m/s) of a swim along +x in the deep part, after
## RAMP_UP_TICKS to reach it.
func _swim_speed(sprint: bool) -> float:
	var player = app.player
	var basin := SwimStage.basin_rect()
	var from_x := basin.position.x+float(SwimStage.RAMP+1)*TerrainEdits.COLUMN_METRES
	await _place_swimming(Vector3(from_x,-PlayerSwim.FLOAT_DEPTH,basin.get_center().y))
	_press(Vector3.RIGHT,sprint)
	await _ticks(RAMP_UP_TICKS)
	var start: Vector3 = player.global_position
	await _ticks(MEASURE_TICKS)
	var end: Vector3 = player.global_position
	_release_all()
	return Vector2(end.x-start.x,end.z-start.z).length()/(float(MEASURE_TICKS)*DELTA)

func _vitals() -> PlayerVitalsState:
	return app.session.world.player_vitals(app.player.actor_id)

## Puts the body at `at` as the app's own reset does and lets it settle.
func _place(at: Vector3) -> void:
	_release_all()
	app.player.reset_local_animation_state()
	app.player.position = at
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = at
	await _ticks(SETTLE_TICKS)

## Puts the body in deep water and waits until it floats.
func _place_swimming(at: Vector3) -> void:
	await _place(at)
	check(app.player.swim.active,"the body placed at %s swims" % at)

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

## Presses the move keys whose screen vector points along the world heading.
func _press(heading: Vector3, sprint: bool) -> void:
	var screen := CardinalFacing.world_to_screen(heading.normalized()).normalized()
	if screen.x>0.0: Input.action_press("move_right",screen.x)
	if screen.x<0.0: Input.action_press("move_left",-screen.x)
	if screen.y>0.0: Input.action_press("move_down",screen.y)
	if screen.y<0.0: Input.action_press("move_up",-screen.y)
	if sprint: Input.action_press("sprint")

func _jump() -> void:
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	root.push_input(event)

func _release_all() -> void:
	for action: String in HELD_ACTIONS:
		if InputMap.has_action(action): Input.action_release(action)
