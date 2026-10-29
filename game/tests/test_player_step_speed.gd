extends SceneTree
## The step hop and stuck bodies (movement package II, M1; user 2026-10-23),
## headless in the real app on StepStage: real terrain chunks with dug holes,
## raised strips, a wall and pits. The real player walks with its steering,
## its step and its jump; every tick's real position is read.
##   * walking or running over holes one column wide, through a field of
##     them and along an edge never carries the body faster than its ground
##     speed;
##   * a hole narrower than the body is walked over like solid ground: no
##     hop, no sinking (also a narrow pit too deep to climb out of);
##   * a body pressed into a wall, or standing in a pit, walks away again;
##   * a body in a pit it can jump out of gets out;
##   * a body caught in the ground (placed into a slot narrower than itself)
##     hops free after half a second; a body pressed into a wall or into a
##     pit's corner, or kept in a pit it cannot climb, never does.
##
## Run with `--fixed-fps 30` (one physics tick per frame).
## `-- --report` prints each scenario's numbers, `--only=<prefix>` runs the
## scenarios whose name starts with it, `--trace` prints their ticks.

const STAGE_APP := "res://tests/fixtures/step_stage_app.gd"
const STAGE := "res://tests/fixtures/step_stage.gd"
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const REPORT_FLAG := "--report"
const ONLY_FLAG := "--only="
const TRACE_FLAG := "--trace"
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
const DELTA := 1.0/FPS
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## (a third of a second)
const SETTLE_TICKS := FPS/3
## The run of a scenario (ticks), of a walk over a narrow pit (it ends
## before the next pit), of a body in a wide pit, and how often a jumping
## one jumps (5 s, 11/6 s, 4 s, 2/3 s).
const RUN_TICKS := 5*FPS
const PIT_TICKS := 11*FPS/6
const WIDE_PIT_TICKS := 4*FPS
const JUMP_EVERY := 2*FPS/3
## Ticks of walking away after a scenario, and how far that must carry (m)
## or, inside a pit the body cannot leave, this share of the room it has;
## ticks waited for a jump to land first.
const AWAY_TICKS := FPS
const AWAY_METRES := 0.5
const AWAY_ROOM_SHARE := 0.8
const LAND_TICKS := 3*FPS/2
## A tick's real ground travel may exceed the ground speed by this share
## (the easing's last step, a contact's slide).
const SPEED_TOLERANCE := 0.05
## Walking over a narrow hole, the body sinks no deeper than this (m).
const SINK_TOLERANCE := 0.02
## Edge walks: the angle toward and away from the edge (degrees) and how far
## from the edge the body's middle starts (m).
const EDGE_ANGLE := 8.0
const EDGE_GAP := 0.4
## A body this close to the stage's ground level beside a pit is out of it (m).
const OUT_HEIGHT := 0.05
## A pit from this many steps deep is a cliff: no way out without a way up.
const CLIFF_STEPS := 6
## How far before a narrow pit's middle the body starts its walk across (m).
const NARROW_RUN_UP := 1.0
## A slow motion's scale (UltTempo), the ticks a walk is given to come to
## speed and measured over, and how far its way's share may be off.
const TIME_SCALE := 0.5
const SCALE_RAMP_TICKS := FPS
const SCALE_TICKS := FPS/3
const SCALE_TOLERANCE := 0.05
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint"]
## What a scenario checks.
const SPEED := "speed"
const LEVEL := "level"
const NO_HOP := "no_hop"
const AWAY := "away"
const OUT := "out"
## A caught body hops free (PlayerUnstuck); a body that is not caught never does.
const RESCUED := "rescued"
const NO_RESCUE := "no_rescue"

var checks := 0
var failures := 0
var report := false
var trace := false
var only := ""
var app: Node
var _stage: GDScript

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	report = arguments.has(REPORT_FLAG)
	trace = arguments.has(TRACE_FLAG)
	for argument: String in arguments:
		if argument.begins_with(ONLY_FLAG): only = argument.trim_prefix(ONLY_FLAG)
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0:
		for scenario: Dictionary in _scenarios():
			if str(scenario.name).begins_with(only): await _play(scenario)
		if only.is_empty():
			await _check_time_scale()
			await _check_shown_speed()
	await _end()

## The speed the body shows (its gait's choice: walk or run) is its way's
## over its step, not over the whole tick (regression, Codex 2026-10-28: a
## step's solver speed came out halved, a sprint stayed in the walk).
func _check_shown_speed() -> void:
	var row: Vector4i = StepStage.HOLE_ROWS[0]
	var player: CharacterBody3D = app.player
	_release_all()
	_place(StepStage.column_point(Vector2i(row.x-8,row.z),0))
	for tick in range(SETTLE_TICKS): await physics_frame
	_press(Vector3.RIGHT,false)
	for tick in range(SCALE_RAMP_TICKS/2): await physics_frame
	_press(Vector3.RIGHT,true)
	for tick in range(SCALE_RAMP_TICKS): await physics_frame
	var shown: Vector3 = player.get("_actual")
	_release_all()
	var speed := Vector2(shown.x,shown.z).length()
	check(absf(speed-player.run_speed())<=player.run_speed()*SPEED_TOLERANCE,"sprinting on from a walk it shows its run's speed (%.2f m/s, run %.2f)" % [speed,player.run_speed()])

## In slow motion the body's way a tick follows the time scale (regression,
## Codex 2026-10-28: the share of the tick each of its steps moved by
## counted the scale twice: a quarter of the way at half the scale).
func _check_time_scale() -> void:
	var row: Vector4i = StepStage.HOLE_ROWS[0]
	var start := StepStage.column_point(Vector2i(row.x-8,row.z),0)
	var ways: Array[float] = []
	for scale: float in [1.0,TIME_SCALE]:
		_release_all()
		_place(start)
		for tick in range(SETTLE_TICKS): await physics_frame
		Engine.time_scale = scale
		_press(Vector3.RIGHT,false)
		for tick in range(SCALE_RAMP_TICKS): await physics_frame
		var from: Vector3 = app.player.global_position
		for tick in range(SCALE_TICKS): await physics_frame
		ways.append(Vector2(app.player.global_position.x-from.x,app.player.global_position.z-from.z).length())
		Engine.time_scale = 1.0
	_release_all()
	var share := ways[1]/maxf(ways[0],0.0001)
	check(absf(share-TIME_SCALE)<=SCALE_TOLERANCE,"at a time scale of %.2f the body walks that share of its way a tick (%.3f: %.3f m against %.3f m)" % [TIME_SCALE,share,ways[1],ways[0]])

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
	print("PLAYER STEP SPEED TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the scenarios ---------------------------------------------------------------

## One scenario: where the body starts, the world direction it is pushed,
## whether it sprints, how often it jumps (0: never), how long it runs and
## what it must show (SPEED, LEVEL, NO_HOP, AWAY, OUT; OUT leaves `pit`, a
## Rect2 in metres).
func _scenario(scenario_name: String, start: Vector3, heading: Vector3, sprint: bool, jump_every: int, ticks: int, wanted: Array[String], pit := Rect2()) -> Dictionary:
	return {"name":scenario_name,"start":start,"heading":heading.normalized(),"sprint":sprint,
		"jump_every":jump_every,"ticks":ticks,"checks":wanted,"pit":pit}

func _scenarios() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var flat: Array[String] = [SPEED,LEVEL,NO_HOP,NO_RESCUE]
	var speed: Array[String] = [SPEED,NO_RESCUE]
	for row: Vector4i in StepStage.HOLE_ROWS:
		var start := StepStage.column_point(Vector2i(row.x-8,row.z),0)
		for sprint: bool in [false,true]:
			list.append(_scenario("hole_row_depth%d_%s" % [row.w,_pace(sprint)],start,Vector3.RIGHT,sprint,0,RUN_TICKS,flat))
	var field := StepStage.HOLE_FIELD
	var field_low := StepStage.column_point(Vector2i(field.position.x-2,field.position.y-2),0)
	var field_high := StepStage.column_point(Vector2i(field.position.x-2,field.end.y+1),0)
	for sprint: bool in [false,true]:
		list.append(_scenario("hole_field_up_%s" % _pace(sprint),field_low,Vector3(1,0,1),sprint,0,RUN_TICKS,flat))
		list.append(_scenario("hole_field_down_%s" % _pace(sprint),field_high,Vector3(1,0,-1),sprint,0,RUN_TICKS,flat))
	for strip: Vector4i in StepStage.STRIPS:
		var edge_z := float(strip.z)*TerrainEdits.COLUMN_METRES
		var start := Vector3(float(strip.x)*TerrainEdits.COLUMN_METRES+1.0,0.0,edge_z-EDGE_GAP)
		for angle: float in [0.0,EDGE_ANGLE,-EDGE_ANGLE]:
			var heading := Vector3.RIGHT.rotated(Vector3.UP,-deg_to_rad(angle))
			for sprint: bool in [false,true]:
				list.append(_scenario("edge_height%d_angle%+d_%s" % [strip.w,int(angle),_pace(sprint)],start,heading,sprint,0,RUN_TICKS,speed))
	var wall_start := StepStage.column_point(Vector2i(StepStage.WALL.x-6,(StepStage.WALL.y+StepStage.WALL.z)/2),0)
	var into_wall: Array[String] = [SPEED,AWAY,NO_RESCUE]
	list.append(_scenario("wall_walk",wall_start,Vector3.RIGHT,false,0,RUN_TICKS,into_wall))
	list.append(_scenario("wall_jump",wall_start,Vector3.RIGHT,false,JUMP_EVERY,RUN_TICKS,into_wall))
	list.append(_scenario("wall_jump_sprint",wall_start,Vector3.RIGHT,true,JUMP_EVERY,RUN_TICKS,into_wall))
	for index in range(StepStage.PITS.size()):
		var pit := StepStage.PITS[index]
		var depth := StepStage.PIT_DEPTHS[index]
		var metres := Rect2(Vector2(pit.position)*TerrainEdits.COLUMN_METRES,Vector2(pit.size)*TerrainEdits.COLUMN_METRES)
		var centre := metres.get_center()
		# A pit narrower than the body cannot hold it: the body walks across
		# it from a run-up; a wider one is started in.
		var narrow := minf(metres.size.x,metres.size.y)<2.0*PlayerScript.BODY_RADIUS
		for heading: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3(1,0,1)]:
			var wanted: Array[String] = [SPEED,AWAY,NO_RESCUE]
			if narrow: wanted.append_array([LEVEL,NO_HOP])
			# A jump straight at a wall gets out of a pit a jump can clear;
			# into a corner it does not.
			elif depth<CLIFF_STEPS and (heading.x==0.0 or heading.z==0.0): wanted.append(OUT)
			var start := Vector3(centre.x,float(-depth)*TerrainEdits.STEP_METRES,centre.y)
			if narrow: start = Vector3(centre.x,0.0,centre.y)-heading.normalized()*NARROW_RUN_UP
			list.append(_scenario("pit%dx%d_depth%d_%s" % [pit.size.x,pit.size.y,depth,_heading_name(heading)],start,heading,false,0 if narrow else JUMP_EVERY,PIT_TICKS if narrow else WIDE_PIT_TICKS,wanted,metres))
	# Caught: placed down in a slot narrower than the body, deeper than a jump.
	var trap := StepStage.PITS[StepStage.TRAP_PIT]
	var trap_metres := Rect2(Vector2(trap.position)*TerrainEdits.COLUMN_METRES,Vector2(trap.size)*TerrainEdits.COLUMN_METRES)
	var trap_at := Vector3(trap_metres.get_center().x,float(-StepStage.PIT_DEPTHS[StepStage.TRAP_PIT])*TerrainEdits.STEP_METRES,trap_metres.get_center().y)
	var caught: Array[String] = [RESCUED,AWAY]
	list.append(_scenario("caught_in_slot",trap_at,Vector3.RIGHT,false,0,PIT_TICKS,caught,trap_metres))
	return list

static func _pace(sprint: bool) -> String:
	return "run" if sprint else "walk"

static func _heading_name(heading: Vector3) -> String:
	return "x%+d_z%+d" % [int(signf(heading.x)),int(signf(heading.z))]

# --- one run ---------------------------------------------------------------------

func _play(scenario: Dictionary) -> void:
	var player: CharacterBody3D = app.player
	_release_all()
	_place(scenario.start)
	for tick in range(SETTLE_TICKS): await physics_frame
	var heading: Vector3 = scenario.heading
	var jump_every: int = scenario.jump_every
	var allowed: float = (player.run_speed() if scenario.sprint else player.walk_speed())*(1.0+SPEED_TOLERANCE)
	_press(heading,scenario.sprint)
	var last := player.global_position
	var fastest := 0.0
	var fastest_tick := -1
	var travelled := 0.0
	var lowest := last.y
	var hops := 0
	var rescues: int = player.unstuck.hops
	var out_tick := -1
	var pit: Rect2 = scenario.pit
	for tick in range(int(scenario.ticks)):
		if jump_every>0 and tick%jump_every==jump_every/2: _jump()
		var hopping: bool = player.step_hop_active
		await physics_frame
		var now := player.global_position
		var ground := Vector2(now.x-last.x,now.z-last.z).length()
		if trace:
			print("  t%3d pos %s v %s floor %s bridged %s wedged %s hop %s jump %s fall %s d %.3f" % [tick,now.snapped(Vector3.ONE*0.001),
				player.velocity.snapped(Vector3.ONE*0.01),player.is_on_floor(),player.bridged,player.wedged,player.step_hop_active,player.jump_active,player.fall_active,ground])
		travelled += ground
		if ground/DELTA>fastest:
			fastest = ground/DELTA
			fastest_tick = tick
		lowest = minf(lowest,now.y)
		if player.step_hop_active and not hopping and not player.unstuck.hopping(): hops += 1
		if pit.size!=Vector2.ZERO and out_tick<0 and not pit.grow(PlayerScript.BODY_RADIUS).has_point(Vector2(now.x,now.z)) and now.y>-OUT_HEIGHT:
			out_tick = tick
		last = now
	_release_all()
	rescues = player.unstuck.hops-rescues
	var away := -1.0
	if scenario.checks.has(AWAY):
		# A jump still in the air keeps its course: the walk away starts on the ground.
		for tick in range(LAND_TICKS):
			if not player.jump_active: break
			await physics_frame
		_press(-heading,false)
		var from := player.global_position
		for tick in range(AWAY_TICKS):
			await physics_frame
			if trace:
				print("  away t%3d pos %s v %s floor %s bridged %s wedged %s support %.3f" % [tick,player.global_position.snapped(Vector3.ONE*0.001),
					player.velocity.snapped(Vector3.ONE*0.01),player.is_on_floor(),player.bridged,player.wedged,player.support_y])
		away = Vector2(player.global_position.x-from.x,player.global_position.z-from.z).length()
		_release_all()
	var start: Vector3 = scenario.start
	var sunk := start.y-lowest
	if report:
		print("%-30s fastest %5.2f m/s (t%3d, max %.2f) mean %4.2f sunk %5.2f hops %d rescues %d out %4d away %5.2f end %s" % [
			scenario.name,fastest,fastest_tick,allowed,travelled/(float(scenario.ticks)*DELTA),sunk,hops,rescues,out_tick,away,player.global_position.snapped(Vector3.ONE*0.01)])
	if scenario.checks.has(SPEED):
		check(fastest<=allowed,"%s: the body is never faster than its ground speed (%.2f m/s at tick %d, allowed %.2f)" % [scenario.name,fastest,fastest_tick,allowed])
	if scenario.checks.has(LEVEL):
		check(sunk<=SINK_TOLERANCE,"%s: the body walks over narrow holes without sinking (%.3f m)" % [scenario.name,sunk])
	if scenario.checks.has(NO_HOP):
		check(hops==0,"%s: no step hop over narrow holes (%d)" % [scenario.name,hops])
	if scenario.checks.has(AWAY):
		var room := AWAY_METRES
		if pit.size!=Vector2.ZERO and out_tick<0 and start.y<-OUT_HEIGHT:
			room = minf(room,(minf(pit.size.x,pit.size.y)-2.0*PlayerScript.BODY_RADIUS)*AWAY_ROOM_SHARE)
		check(away>=room,"%s: the body walks away afterwards (%.2f m in %d ticks)" % [scenario.name,away,AWAY_TICKS])
	if scenario.checks.has(RESCUED):
		check(rescues>=1,"%s: a caught body hops free" % scenario.name)
	if scenario.checks.has(NO_RESCUE):
		check(rescues==0,"%s: a body that is not caught never hops free (%d)" % [scenario.name,rescues])
	if scenario.checks.has(OUT):
		check(out_tick>=0,"%s: the body gets out of a pit it can jump out of" % scenario.name)

## Puts the body at a scenario's start as the app's own reset does.
func _place(start: Vector3) -> void:
	app.player.reset_local_animation_state()
	app.player.position = start
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = start

## Presses the move keys whose screen vector points along the world heading.
func _press(heading: Vector3, sprint: bool) -> void:
	var screen := CardinalFacing.world_to_screen(heading).normalized()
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
