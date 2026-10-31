extends SceneTree
## The reference trace of today's fish, the fish as nodes (fish-manager.md,
## "Package 3 design" and "Codex's read of this design"), recorded before they
## become data objects so the refactor can be compared with today's behaviour
## tick by tick. One fixed scenario of SCENE_TICKS physics ticks on SwimStage
## (a basin with a ramp, a deep part, an east bank and a shelf), the real app
## with its own camera, the simulation tiers on (the stage's app has none: they
## are made as the app makes them) and the clock held by day, the fish not
## drawn by a flock:
##   * a school of 6 rudd, a lone perch at the east bank heading into it, a
##     resting wels on the bed, a pike made hungry at HUNGRY_TICK and a jumper
##     trout with a leap wished, brought in with fixed spawn ids;
##   * the player walks the bank, steps into the water near the school (it
##     flees), runs off beyond SimTiers.NEAR_M (the fish tick at the middle
##     rate, the pike hunts and eats) and walks back (near again); a bare
##     actor floats to and fro through the basin, so the fish evade other
##     bodies;
##   * after every tick, all fish ticked, the trace takes each fish by spawn
##     id: alive, place, velocity, facing, the sprite's animation and frame,
##     wanted mode, its tier and whether it is on screen; and the places of
##     the player and the actor. Tick 0 is the state as the fish came, tick k
##     the state after k ticks.
## Run with `--fixed-fps 30` (one physics tick per frame). Modes (arguments
## after `--`):
##   * `--record=<absolute path>`: runs the scenario and writes the trace there
##     (zstd, store_var); how the fixture was made;
##   * none: runs the scenario and compares it with the fixture, positions and
##     velocities within TRACE_EPS, all else exactly; the first difference is
##     named by spawn id, tick, field, want and got (`--against=<path>` takes
##     another trace for the fixture, e.g. to show two records alike).
##   * without `--fish-nodes` (the switch of FishSpawner.data_path): the same scenario
##     with the fish as FishBody objects the spawner's FishBodies ticks, no
##     fish node (fish-manager.md package 3, 2c); the traced fields are read
##     from the body and its picture, the comparison is with the SAME fixture,
##     the node fish's.
## Every run also checks that the scenario happened (a flee, an eat, tier
## changes both ways, the bank, a leap). A missing fixture is a failure.

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const FIXTURE := "res://tests/fixtures/fish_trace_v1.trace"
const RECORD_ARG := "--record="
const AGAINST_ARG := "--against="
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
## The trace's version, its tolerance for places and velocities (m, m/s) and
## the fields of a fish's series (the first two are vectors).
const VERSION := 1
const TRACE_EPS := 1e-4
const FISH_FIELDS := ["alive","position","velocity","facing","animation","frame","mode","tier","screen"]
const VECTOR_FIELDS := ["position","velocity"]
## The tier of a fish not in the water, and the chunk key it is brought in.
const NO_TIER := -1
const CHUNK_KEY := "trace"
## The kinds (test_fish_mind's) and the minute of the day by day.
const LONE_KIND := "fish_perch"
const RESTING_KIND := "fish_wels"
const JUMPING_KIND := "fish_trout"
const SCHOOL_KIND := "fish_rudd"
const HUNTING_KIND := "fish_pike"
const BY_DAY := 720
## The scenario: its length in physics ticks, the ticks the player stands by
## before the fish come, and the multiple of physics ticks they come on, so the
## tiers' slots (SimTiers: a slot is a share of MIDDLE_EVERY, a placement
## lasts DECIDE_EVERY ticks) fall the same in every run.
const SCENE_TICKS := 600
const SETTLE_TICKS := 30
const ALIGN_TICKS := SimTiers.MIDDLE_EVERY*SimTiers.DECIDE_EVERY
const SCHOOL_SIZE := 6
## Where the fish come, in metres from the basin's north-west corner (x east,
## z south; y is the water's middle, settled into the band): the school's
## middle, the lone fish at the east bank, the others.
const SCHOOL_AT := Vector2(6.0,2.5)
const LONE_AT := Vector2(9.3,3.6)
const RESTING_AT := Vector2(8.8,5.3)
const HUNTING_AT := Vector2(7.0,0.9)
const JUMPING_AT := Vector2(3.0,1.2)
const SPAWN_Y := -1.0
## The school's members stand this far apart (m) in a block four wide.
const SCHOOL_GAP := 0.3
const SCHOOL_WIDTH := 4
## The lone fish keeps its heading, east into the bank, this long unless
## blocked (s). The pike is made hungry at HUNGRY_TICK, with the player gone
## and the fish at the middle rate (made hungry at the start it set every fish
## fleeing at once and the jumper's wish was lost); the jumper wishes to leap
## at JUMP_WISH_TICK.
const LONE_HEADING_S := 30.0
const HUNGRY_TICK := 270
const JUMP_WISH_TICK := 2
## The player's way: the tick each stop is reached at, and the stops in metres
## from the basin's north-west corner (x east, y up, z south): the bank's
## west end, a walk along the bank, into the water by the school, a hold, a
## run off to the south beyond SimTiers.NEAR_M of the school, a hold, a walk
## back (slower than FishBrain.RUSH_SPEED: no flee on the bank).
const PLAYER_TICKS: Array[int] = [0,90,130,170,340,360,590,600]
const PLAYER_STOPS: Array[Vector3] = [Vector3(1.0,0.0,6.8),Vector3(5.5,0.0,6.8),Vector3(5.5,0.0,5.0),Vector3(5.5,0.0,5.0),Vector3(5.5,0.0,29.0),Vector3(5.5,0.0,29.0),Vector3(5.5,0.0,6.8),Vector3(5.5,0.0,6.8)]
## The actor's way: a bare body floating through the basin between two stops
## (same coordinates), a leg this long in ticks, there and back again.
const ACTOR_STOPS: Array[Vector3] = [Vector3(2.0,0.0,0.8),Vector3(9.0,0.0,5.2)]
const ACTOR_LEG_TICKS := 150
## The actor's body: its radius and its capsule's height (m).
const ACTOR_RADIUS := 0.3
const ACTOR_HEIGHT := 1.2
## The lone fish touched the bank when its middle came this near the basin's
## east edge (m) for this many ticks.
const BANK_NEAR_M := 0.6
const BANK_TICKS := 3
## A school member's sprint counts as fleeing the player when it comes while
## the player is in the water or within this many ticks after (one second).
const FLEE_WINDOW_TICKS := FPS

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript
var spawner: FishSpawner
var _tiers_were := false
## The scenario's fish by spawn id, in the order they came; the two the
## scenario drives; the bare actor; the eats the spawner told of.
var _fish: Dictionary = {}
var _jumper: FishBody
var _hunter: FishBody
var _actor: CharacterBody3D
var _ate := 0
## The earliest difference a comparison found (tick, text).
var _earliest_tick := -1
var _earliest := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_tiers_were = SimTiers.enabled
	SimTiers.enabled = true
	await _start()
	if failures==0:
		var trace := await _scenario()
		_check_scenario(trace)
		if not _argument(RECORD_ARG).is_empty(): _record(trace,_argument(RECORD_ARG))
		else: _compare(trace)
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
	spawner = FishSpawner.new()
	spawner.player = app.player
	spawner.clock = func() -> int: return BY_DAY
	app.world_root.add_child(spawner)

func _end() -> void:
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	SimTiers.enabled = _tiers_were
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("FISH TRACE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the scenario -----------------------------------------------------------------

## Runs the scenario and returns its trace: entry 0 is the fish as they came,
## entry k the state after the k-th tick (all fish ticked).
func _scenario() -> Dictionary:
	check(Engine.physics_ticks_per_second==FPS,"the world ticks at %d Hz (run with --fixed-fps %d)" % [FPS,FPS])
	app.player.global_position = _world_at(PLAYER_STOPS[0])
	for tick in range(SETTLE_TICKS): await physics_frame
	while Engine.get_physics_frames()%ALIGN_TICKS!=0: await physics_frame
	# The stage's app has no tiers (they are made with the edit authority): as the app makes them.
	app.world_root.add_child(SimTiers.create(func() -> Array: return [app.player.global_position] if is_instance_valid(app.player) else []))
	_actor = _make_actor()
	var roles := _spawn()
	var trace := _new_trace(roles)
	_note(trace)
	for tick in range(SCENE_TICKS):
		_drive(tick)
		await physics_frame
		_note(trace)
	return trace

## Brings the fish in, in this order, with fixed spawn ids; returns the spawn
## ids by role.
func _spawn() -> Dictionary:
	spawner.ate.connect(func(_at: Vector3) -> void: _ate += 1)
	var spots := []
	for index in range(SCHOOL_SIZE): spots.append(_spot(SCHOOL_AT)+Vector3(SCHOOL_GAP*float(index%SCHOOL_WIDTH)-SCHOOL_GAP*1.5,0.0,SCHOOL_GAP*floorf(float(index)/float(SCHOOL_WIDTH))-SCHOOL_GAP))
	_bring(SCHOOL_KIND,spots,"school")
	var lone := _bring(LONE_KIND,[_spot(LONE_AT)],"lone")[0]
	# Heading into the east bank, kept until the bank blocks it.
	lone.turn_to(OctantFacing.from_world(Vector3.RIGHT,lone.facing))
	lone.wanted_way = lone.swim.forward()
	lone.mind.roam_s = LONE_HEADING_S
	_bring(RESTING_KIND,[_spot(RESTING_AT)],"rest")
	_hunter = _bring(HUNTING_KIND,[_spot(HUNTING_AT)],"pike")[0]
	_jumper = _bring(JUMPING_KIND,[_spot(JUMPING_AT)],"jump")[0]
	_jumper.turn_to(OctantFacing.from_world(Vector3.LEFT,_jumper.facing))
	_jumper.wanted_way = _jumper.swim.forward()
	_fish = spawner.fishes.duplicate()
	var made_as_asked := _fish.values().all(func(held: Variant) -> bool: return (held is FishBody)==FishSpawner.data_path)
	check(_fish.size()==SCHOOL_SIZE+4 and made_as_asked,"the scenario's %d fish are all there (%d), %s" % [SCHOOL_SIZE+4,_fish.size(),"as bodies (data path)" if FishSpawner.data_path else "as nodes (node path)"])
	var roles := {"school":[],"lone":[],"rest":[],"hunter":[],"jumper":[]}
	for id: String in _fish:
		var group := FishSpawner.group_of(id)
		if group.contains("_school"): roles.school.append(id)
		elif group.contains("_lone"): roles.lone.append(id)
		elif group.contains("_rest"): roles.rest.append(id)
		elif group.contains("_pike"): roles.hunter.append(id)
		else: roles.jumper.append(id)
	return roles

## What the scenario sets at the start of tick `tick`: the player and the
## actor along their ways (the player's velocity is its step a tick), the
## pike's hunger, the jumper's wish.
func _drive(tick: int) -> void:
	app.player.global_position = _player_at(tick)
	app.player.velocity = (_player_at(tick+1)-_player_at(tick))*float(FPS)
	_actor.global_position = _actor_at(tick)
	if tick==HUNGRY_TICK: _hunter.mind.hunger_s = 0.0
	if tick==JUMP_WISH_TICK: _jumper.mind.jump_wish_s = FishBrain.JUMP_WISH_S

## The player at the start of tick `tick`: along its stops, in a line between
## two, held after the last.
func _player_at(tick: int) -> Vector3:
	var last := PLAYER_TICKS.size()-1
	if tick>=PLAYER_TICKS[last]: return _world_at(PLAYER_STOPS[last])
	for index in range(last):
		if tick>=PLAYER_TICKS[index+1]: continue
		var share := float(tick-PLAYER_TICKS[index])/float(PLAYER_TICKS[index+1]-PLAYER_TICKS[index])
		return _world_at(PLAYER_STOPS[index].lerp(PLAYER_STOPS[index+1],share))
	return _world_at(PLAYER_STOPS[last])

## The actor at the start of tick `tick`: to and fro between its two stops.
func _actor_at(tick: int) -> Vector3:
	var cycle := tick%(2*ACTOR_LEG_TICKS)
	var phase := cycle if cycle<=ACTOR_LEG_TICKS else 2*ACTOR_LEG_TICKS-cycle
	return _world_at(ACTOR_STOPS[0].lerp(ACTOR_STOPS[1],float(phase)/float(ACTOR_LEG_TICKS)))

## A bare body of the actors' group with the radius the fish read and a
## capsule (they dive under it or turn away from it), on no physics layer.
func _make_actor() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = "TraceActor"
	body.collision_layer = 0
	body.collision_mask = 0
	body.add_to_group(ActorContact.GROUP)
	body.set_meta(ActorContact.RADIUS_META,ACTOR_RADIUS)
	var capsule := CapsuleShape3D.new()
	capsule.radius = ACTOR_RADIUS
	capsule.height = ACTOR_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = ACTOR_HEIGHT*0.5
	body.add_child(shape)
	body.position = _actor_at(0)
	app.world_root.add_child(body)
	return body

# --- the trace --------------------------------------------------------------------

## An empty trace: the scenario's constants, the spawn ids (in spawn order)
## and by role, and a series for the player, the actor and each fish.
func _new_trace(roles: Dictionary) -> Dictionary:
	var scenario := {
		"ticks":SCENE_TICKS,"fps":FPS,"basin":SwimStage.basin_rect(),"school_size":SCHOOL_SIZE,
		"kinds":[SCHOOL_KIND,LONE_KIND,RESTING_KIND,HUNTING_KIND,JUMPING_KIND],"hungry_tick":HUNGRY_TICK,"jump_wish_tick":JUMP_WISH_TICK,
		"player_ticks":PLAYER_TICKS,"player_stops":PLAYER_STOPS,"actor_stops":ACTOR_STOPS,"actor_leg_ticks":ACTOR_LEG_TICKS,
		"spawns":[SCHOOL_AT,LONE_AT,RESTING_AT,HUNTING_AT,JUMPING_AT],
	}
	var fish := {}
	for id: String in _fish:
		fish[id] = {
			"alive":PackedByteArray(),"position":PackedVector3Array(),"velocity":PackedVector3Array(),
			"facing":PackedStringArray(),"animation":PackedStringArray(),"frame":PackedInt32Array(),
			"mode":PackedStringArray(),"tier":PackedInt32Array(),"screen":PackedByteArray(),
		}
	return {"version":VERSION,"scenario":scenario,"ids":_fish.keys(),"roles":roles,"player":PackedVector3Array(),"actor":PackedVector3Array(),"fish":fish}

## Takes the state now into `trace`: the player, the actor and every fish by
## spawn id (one gone: not alive, the rest empty).
func _note(trace: Dictionary) -> void:
	_push(trace,"player",app.player.global_position)
	_push(trace,"actor",_actor.global_position)
	var camera := root.get_camera_3d()
	for id: String in trace.ids:
		var series: Dictionary = trace.fish[id]
		var live := FishSpawner.alive(_fish[id])
		# The node path reads the fish node and its sprite, the data path the
		# body and its picture: the same fields.
		var node := _fish[id] as Fish if live else null
		var body := FishSpawner.body_of(_fish[id]) if live else null
		var held: Object = node if node!=null else body
		var placed: SimTiers.Placement = held.sim_tier if live else null
		var picture: Object = node.visual if node!=null else body.picture if live else null
		_push(series,"alive",1 if live else 0)
		_push(series,"position",held.global_position if live else Vector3.ZERO)
		_push(series,"velocity",held.velocity if live else Vector3.ZERO)
		_push(series,"facing",held.facing if live else "")
		_push(series,"animation",String(picture.animation) if live else "")
		_push(series,"frame",picture.frame if live else 0)
		_push(series,"mode",held.wanted_mode if live else "")
		_push(series,"tier",placed.tier if placed!=null else NO_TIER)
		_push(series,"screen",1 if live and camera!=null and SimTiers.on_screen(camera,held.global_position,held.head if held.head>0.0 else SimTiers.DEFAULT_HEAD_M) else 0)

## Appends `value` to the packed series `field` of `holder` (a packed array
## read from a dictionary is a copy: it is put back).
func _push(holder: Dictionary, field: String, value: Variant) -> void:
	var series: Variant = holder[field]
	series.append(value)
	holder[field] = series

## Writes `trace` to `path` (zstd, store_var).
func _record(trace: Dictionary, path: String) -> void:
	if failures>0:
		push_error("FAIL: the scenario did not happen as designed: no trace is written")
		return
	var file := FileAccess.open_compressed(path,FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	check(file!=null,"the trace can be written to %s (%s)" % [path,error_string(FileAccess.get_open_error())])
	if file==null: return
	file.store_var(trace)
	file.close()
	print("FISH TRACE: recorded %d ticks, %d fish to %s" % [SCENE_TICKS,(trace.ids as Array).size(),path])

## A trace read from `path` ({} when it is missing or is none).
func _read(path: String) -> Dictionary:
	var file := FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if file==null: return {}
	var value: Variant = file.get_var()
	file.close()
	return value as Dictionary if value is Dictionary else {}

## The value after `prefix` among the arguments after `--` ("": none).
func _argument(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix): return argument.trim_prefix(prefix)
	return ""

# --- the comparison ---------------------------------------------------------------

## Compares `got` (this run) with the recorded trace: the scenario, the spawn
## ids, then every series; the earliest difference is named at the end.
func _compare(got: Dictionary) -> void:
	var path := _argument(AGAINST_ARG) if not _argument(AGAINST_ARG).is_empty() else FIXTURE
	var want := _read(path)
	check(not want.is_empty(),"the reference trace %s is there and reads" % path)
	if want.is_empty(): return
	check(want.get("version",0)==VERSION,"the reference trace is version %d (%s)" % [VERSION,want.get("version")])
	check(want.get("scenario",{})==got.scenario,"the scenario is the recorded one (%s against %s)" % [want.get("scenario"),got.scenario])
	check(want.get("ids",[])==got.ids and want.get("roles",{})==got.roles,"the same fish came in the same order (%s against %s)" % [want.get("ids"),got.ids])
	if want.get("ids",[])!=got.ids: return
	_earliest_tick = -1
	_earliest = ""
	for label: String in ["player","actor"]: _compare_series(label,"position",want[label],got[label])
	for id: String in got.ids:
		for field: String in FISH_FIELDS: _compare_series(id,field,want.fish[id][field],got.fish[id][field])
	if not _earliest.is_empty(): push_error("FAIL: the earliest difference: "+_earliest)

## Checks one series against its record; notes the earliest difference.
func _compare_series(label: String, field: String, want: Variant, got: Variant) -> void:
	var at := _first_difference(field,want,got)
	var text := ""
	if at>=0:
		text = "%s, tick %d, %s: want %s, got %s" % [label,at,field,want[at] if at<want.size() else "(none)",got[at] if at<got.size() else "(none)"]
		if _earliest_tick<0 or at<_earliest_tick:
			_earliest_tick = at
			_earliest = text
	check(at<0,text)

## The first entry where `got` differs from `want` (-1: none; places and
## velocities within TRACE_EPS, all else exactly; a different length differs
## where the shorter ends).
func _first_difference(field: String, want: Variant, got: Variant) -> int:
	var shared := mini(want.size(),got.size())
	for index in range(shared):
		if field in VECTOR_FIELDS:
			if not _near(want[index],got[index]): return index
		elif want[index]!=got[index]: return index
	return shared if want.size()!=got.size() else -1

func _near(a: Vector3, b: Vector3) -> bool:
	return absf(a.x-b.x)<=TRACE_EPS and absf(a.y-b.y)<=TRACE_EPS and absf(a.z-b.z)<=TRACE_EPS

# --- that the scenario happened ---------------------------------------------------

## The ticks the scenario's events happened at (-1: none), read from the
## trace alone so it reads a recorded one the same.
func _events(trace: Dictionary) -> Dictionary:
	var events := {"water":-1,"water_end":-1,"flee":-1,"eat":-1,"to_middle":-1,"to_near":-1,"bank":0,"leap":-1,"on_screen":0,"off_screen":0}
	var basin := trace.scenario.basin as Rect2
	var player := trace.player as PackedVector3Array
	for tick in range(player.size()):
		if basin.has_point(Vector2(player[tick].x,player[tick].z)):
			if events.water<0: events.water = tick
			events.water_end = tick
	var fish: Dictionary = trace.fish
	for id: String in trace.ids:
		var series: Dictionary = fish[id]
		var alive := series.alive as PackedByteArray
		var tiers := series.tier as PackedInt32Array
		for tick in range(1,alive.size()):
			if alive[tick-1]==1 and alive[tick]==0: events.eat = tick if events.eat<0 else mini(int(events.eat),tick)
			if alive[tick]==1:
				events.on_screen = int(events.on_screen)+int((series.screen as PackedByteArray)[tick])
				events.off_screen = int(events.off_screen)+1-int((series.screen as PackedByteArray)[tick])
			if alive[tick-1]==1 and alive[tick]==1:
				if tiers[tick-1]==SimTiers.Tier.NEAR and tiers[tick]==SimTiers.Tier.MIDDLE and events.to_middle<0: events.to_middle = tick
				if tiers[tick-1]==SimTiers.Tier.MIDDLE and tiers[tick]==SimTiers.Tier.NEAR and events.to_near<0: events.to_near = tick
	# A school member at a sprint while the player is in the water: it fled the player.
	for id: String in trace.roles.school:
		var modes := fish[id].mode as PackedStringArray
		for tick in range(maxi(int(events.water),0),mini(modes.size(),int(events.water_end)+FLEE_WINDOW_TICKS)):
			if modes[tick]==FishSwim.SPRINT:
				events.flee = tick if events.flee<0 else mini(int(events.flee),tick)
				break
	for id: String in trace.roles.lone:
		var places := fish[id].position as PackedVector3Array
		for place: Vector3 in places:
			if place.x>=basin.end.x-BANK_NEAR_M and place!=Vector3.ZERO: events.bank = int(events.bank)+1
	for id: String in trace.roles.jumper:
		var animations := fish[id].animation as PackedStringArray
		for tick in range(animations.size()):
			if animations[tick].begins_with(FishSwim.JUMP_CLIP+"_"):
				events.leap = tick
				break
	return events

## Checks that the scenario happened and prints when.
func _check_scenario(trace: Dictionary) -> void:
	var events := _events(trace)
	print("FISH TRACE: events %s (ticks; bank: ticks at the east edge; on/off screen: fish-ticks)" % [events])
	check(int(events.water)>=0 and int(events.flee)>=0,"the school fled the player in the water (water from tick %d, first sprint at %d)" % [events.water,events.flee])
	check(int(events.eat)>=0 and _ate>=1,"a fish was eaten (tick %d, %d told by the spawner)" % [events.eat,_ate])
	check(int(events.to_middle)>=0 and int(events.to_near)>=0,"fish changed tier near to middle (tick %d) and back (tick %d)" % [events.to_middle,events.to_near])
	check(int(events.bank)>=BANK_TICKS,"the lone fish stayed at the east bank (%d ticks within %.1f m)" % [events.bank,BANK_NEAR_M])
	check(int(events.leap)>=0,"the jumper leapt (tick %d)" % events.leap)
	check(int(events.on_screen)>0 and int(events.off_screen)>0,"some fish were on screen, some off (%d, %d fish-ticks)" % [events.on_screen,events.off_screen])

# --- helpers ----------------------------------------------------------------------

## A place in metres from the basin's north-west corner to the world.
func _world_at(stop: Vector3) -> Vector3:
	var basin := SwimStage.basin_rect()
	return Vector3(basin.position.x+stop.x,stop.y,basin.position.y+stop.z)

## A fish's spawn spot (x, z from the basin's corner) at SPAWN_Y.
func _spot(at: Vector2) -> Vector3:
	return _world_at(Vector3(at.x,SPAWN_Y,at.y))

## A group of `kind` at `spots` with fixed ids ("fish@trace_<tag>:0:<member>").
func _group(kind: String, spots: Array, tag: String) -> Dictionary:
	var members := []
	for index in range(spots.size()):
		members.append({"spawn_id":"fish@trace_%s:0:%d" % [tag,index],"x":spots[index].x,"z":spots[index].z,"size":1.0})
	return {"id":"fish@trace_%s:0" % tag,"kind":kind,"form":str((Fish.traits_of(kind).forms as Array)[0]),"members":members}

## The bodies of a group's fish (a fish node's body, or the body itself).
func _bring(kind: String, spots: Array, tag: String) -> Array[FishBody]:
	var came := spawner.spawn_group(CHUNK_KEY,_group(kind,spots,tag))
	check(came.size()==spots.size(),"%s comes (%d of %d)" % [tag,came.size(),spots.size()])
	var bodies: Array[FishBody] = []
	for held: Variant in came: bodies.append(FishSpawner.body_of(held))
	return bodies
