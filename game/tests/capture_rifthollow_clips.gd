extends SceneTree
## Rifthollow clip review (not a test; user request 2026-09-30): drives the
## player through the new clips with simulated input and logs, per scenario,
## which clip and frame the sprite shows (runs of equal frames compressed,
## with their length in physics frames). Without "probe" it also captures the
## strike slash, the sits, the edge sit and the chair at 1280x800.
## Godot --path game --script res://tests/capture_rifthollow_clips.gd -- [probe] [body] [tag]
## Writes artifacts/rifthollow-clips/<tag>_<shot>.png.

const NOON := 780
const NIGHT := 1320
const ZOOM := 7.0
## Strike shots this long after the click (the slash has left the hand).
const STRIKE_SHOT_SECONDS := 0.2
## Second batch: status effect lengths and strengths, the search radius for
## wading/trudging ground and how long the death + respawn is logged.
const STATUS_SECONDS := 1.5
const KNOCKBACK_SECONDS := 0.4
const KNOCKBACK_SPEED := 4.0
const GAIT_SEARCH_METRES := 40
const TRAVEL_SETTLE_FRAMES := 60
const TRAVEL_SETTLE_MSEC := 20000
const WATER_SEARCH_CELLS := 200
const DEATH_LOG_SECONDS := 4.5
const START_WAIT_MSEC := 180000
## The death shot: the clip has ended and the figure is half dissolved.
const DISSOLVE_SHOT_SECONDS := 1.45

var app: Node
var world: GeneratedWorld
var player: CharacterBody3D
var directory := ""
var tag := "clips"
var probe := false
## "body": only the second batch's scenarios (status, gaits, death).
var only_body := false
## The generated world is up (a start past the deadline falls back to a flat surface).
var world_ok := false
var serial := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument=="probe": probe = true
		elif argument=="body": only_body = true
		elif not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,800)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC:
		# A capture waits for the world (a busy machine): the start deadline is the game's.
		(app.world_root as GeneratedWorld).started_usec = Time.get_ticks_usec()
		await process_frame
	world_ok = (app.world_root as GeneratedWorld).status=="READY"
	if not world_ok: print("world not ready (",(app.world_root as GeneratedWorld).status,"): terrain scenarios are skipped")
	directory = ProjectSettings.globalize_path("res://../artifacts/rifthollow-clips")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	world = app.world_root
	player = app.player
	for i in range(60): await process_frame
	if not only_body:
		await _locomotion()
		await _strikes()
		await _gestures()
		await _sits()
		await _edge_and_chair()
	await _body_states()
	print("Rifthollow clip review done")
	quit(0)

# --- Scenarios ------------------------------------------------------------------

func _locomotion() -> void:
	await _reset("south")
	await _log("walk right 1.2 s, release",[["move_right",1.2],["",0.6]])
	await _reset("south")
	await _log("tap up (turn south -> north)",[["move_up",0.1],["",0.8]])
	await _reset("east")
	await _log("walk right, then left (moving 180)",[["move_right",0.8],["move_left",0.8],["",0.5]])
	await _reset("south")
	await _log("sprint right 1.5 s, walk 0.8 s, stop",[["sprint+move_right",1.5],["move_right",0.8],["",0.6]])
	await _reset("south")
	await _log("sprint right, reverse to left (run turn)",[["sprint+move_right",1.2],["sprint+move_left",1.0],["",0.7]])
	await _reset("south")
	await _log("sprint from standing, stop",[["sprint+move_down",1.2],["",0.7]])

func _strikes() -> void:
	await _reset("south-east")
	app.tool.set_mode(RiftTool.MODES.find("fight"))
	var slashes_before := _count_slashes()
	var started := Time.get_ticks_msec()
	var first_slash := -1
	var log := []
	for index in range(3):
		_aim(player.global_position+Vector3(1.5,0,0.6))
		app.tool.fight.slash()
		for frame in range(int(0.45*Engine.physics_ticks_per_second)):
			await physics_frame
			log.append(_frame_label())
			if first_slash<0 and _count_slashes()>slashes_before: first_slash = Time.get_ticks_msec()-started
			if frame==int(STRIKE_SHOT_SECONDS*Engine.physics_ticks_per_second): await _shot("strike_%d" % index,false)
	print("[strike combo x3] ",_compress(log))
	print("  first slash after ",first_slash," ms; attack_active now ",player.attack_active)
	app.tool.set_mode(RiftTool.MODES.find("shape"))

func _gestures() -> void:
	await _reset("south")
	player.show_hurt(player.global_position+Vector3(1,0,0))
	await _log("hurt",[["",0.6]])
	await _reset("south")
	print("  wave accepted ",player.clips.play_gesture("wave"))
	await _log("wave",[["",1.4]])
	await _reset("south")
	await _log("idle 16 s (variant expected after 8-14 s)",[["",16.0]])

func _sits() -> void:
	await _reset("south-west")
	print("  sit accepted ",player.toggle_sit()," variant ",player.seat.variant)
	await _log("ground sit, then move",[["",1.6],["move_left",0.05],["",1.0]])
	await _reset("south-west")
	player.toggle_sit()
	await _log_only(1.2)
	await _shot("sit_ground")
	player.toggle_sit()
	await _log_only(1.0)
	app.session.world.state.minute = NIGHT
	for i in range(5): await process_frame
	await _reset("south-west")
	print("  night sit accepted ",player.toggle_sit()," variant ",player.seat.variant)
	await _log_only(1.2)
	await _shot("sit_rest_night")
	player.toggle_sit()
	await _log("rest: stand up",[["",1.0]])
	app.session.world.state.minute = NOON
	for i in range(5): await process_frame

## A 1 m pit in front of the player for the edge sit, and a chair on a plot.
func _edge_and_chair() -> void:
	var feet := player.global_position
	var home := TerrainEdits.column_at(feet.x,feet.z)+Vector2i(3,3)
	var ground := world.authority.height(home)
	_hover(home)
	var high := []
	var low := []
	for z in range(0,8):
		for x in range(0,8): (low if z>=4 else high).append([home.x+x,home.y+z,ground if z<4 else ground-4])
	_terrain(high,"level")
	await _breathe()
	_terrain(low,"level")
	await _settle()
	# Standing on the rim, facing the pit (world +z, whatever the camera yaw).
	await _stand(home+Vector2i(3,3),OctantFacing.from_world(Vector3(0,0,1),"south"))
	print("  edge sit accepted ",player.toggle_sit()," variant ",player.seat.variant," sprite offset ",player.visual.position)
	await _log_only(1.4)
	await _shot("sit_edge")
	player.toggle_sit()
	await _log("edge: stand up",[["",1.0]])
	# A core makes the plot, the chair stands on it.
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = 500
	app.session.world.credit_matter("local",gains)
	for piece: String in MaterialRegistry.SPECIAL_PIECES: app.session.world.learn_piece("local",piece)
	await _breathe()
	_hover(home+Vector2i(3,1))
	print("  core ",_report(_structure("place",{"kind":"core","column":[home.x+1,home.y],"rot":0})))
	await _breathe()
	print("  chair ",_report(_structure("place",{"kind":"chair","column":[home.x+5,home.y+1],"rot":0,"level":ground})))
	await _settle()
	await _stand(home+Vector2i(5,2),OctantFacing.from_world(Vector3(0,0,-1),"north"))
	for i in range(10): await process_frame
	print("  chair focus ",app.base.focus.get("kind",""))
	print("  chair interact ",app.base.interact())
	await _log_only(1.2)
	await _shot("sit_chair")
	app.base.interact()
	await _log("chair: stand up",[["",1.0]])

## Second batch (2026-09-30): status effects, gaits by ground, death and respawn.
func _body_states() -> void:
	var authority: DuskrootWorld = app.session.world
	await _reset("south")
	print("  stagger applied ",authority.apply_effect("local","stagger",STATUS_SECONDS,1.0))
	await _log("stagger",[["",STATUS_SECONDS*0.5]])
	await _shot("stagger",false)
	await _log("stagger (rest)",[["",STATUS_SECONDS*0.5+0.3]])
	await _reset("south")
	print("  knockback applied ",authority.apply_effect("local","knockback",KNOCKBACK_SECONDS,KNOCKBACK_SPEED,"",Vector2(1,0)))
	await _log("knockback",[["",0.9]])
	# Travel to the nearest snow / swamp first (the generator's biome search).
	for entry: Array in ([] if not world_ok else [["trudge","snow",["trudge"]],["wade","water",["wade","pond","stream"]]]):
		var gait: String = entry[0]
		var area: Variant = _shallow_water(player.global_position) if entry[1]=="water" else world.ground.biome_point(str(entry[1]),player.global_position)
		if area==null:
			print("  no ",entry[1]," biome found")
			continue
		# Load the target first (the app puts a player on unloaded ground back).
		var target: Vector3 = area
		world.set_focus(target)
		var until := Time.get_ticks_msec()+TRAVEL_SETTLE_MSEC
		while Time.get_ticks_msec()<until and not (world.has_ground(target) and world.jobs_idle()): await process_frame
		if not world.has_ground(target):
			print("  the ",entry[1]," ground did not load in time")
			continue
		player.global_position = target+Vector3.UP*0.5
		player.velocity = Vector3.ZERO
		for i in range(TRAVEL_SETTLE_FRAMES): await process_frame
		var spot: Variant = _find_gait(entry[2])
		if spot==null:
			print("  no ",gait," ground found in the ",entry[1])
			continue
		await _stand(TerrainEdits.column_at((spot as Vector3).x,(spot as Vector3).z),"south")
		print("  ",gait," gait here: ",player.get("gait")," speed ",WorldGait.SPEED[player.gait])
		await _log(gait+": stand, walk, stand",[["",1.0],["move_right",1.4],["",0.8]])
		await _shot(gait)
	await _reset("south")
	authority.player_vitals("local").health = 0.0
	await _log("death",[["",DISSOLVE_SHOT_SECONDS]])
	await _shot("dissolve",false)
	await _log("dissolve + respawn",[["",DEATH_LOG_SECONDS-DISSOLVE_SHOT_SECONDS]])

## The nearest shallow water cell of the generator field (not only resident chunks).
func _shallow_water(around: Vector3) -> Variant:
	var field := TerracedWorldGenerator.Field.new(world.runtime.generator)
	var centre := Vector2i(floori(around.x/field.metres),floori(around.z/field.metres))
	for ring in range(1,WATER_SEARCH_CELLS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				if field.is_water(at.x,at.y) and not field.is_deep(at.x,at.y):
					return Vector3((at.x+0.5)*field.metres,float(field.level(at.x,at.y))*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*field.metres)
	return null

## The nearest spot (1 m grid, rings round the player) with one of the gaits.
func _find_gait(gaits: Array) -> Variant:
	var feet := player.global_position
	for radius in range(1,GAIT_SEARCH_METRES):
		for step in range(radius*8):
			var angle := TAU*float(step)/float(radius*8)
			var at := feet+Vector3(cos(angle),0,sin(angle))*float(radius)
			if world.gait_at(at) in gaits: return at
	return null

# --- Helpers --------------------------------------------------------------------

func _reset(face: String) -> void:
	for action: String in ["move_left","move_right","move_up","move_down","sprint"]: Input.action_release(action)
	player.reset_local_animation_state()
	player.facing = face
	player.clips.interrupt()
	for i in range(20): await physics_frame

## Holds the listed actions ("sprint+move_right", "" = nothing) for the given
## seconds each, and logs the shown frames.
func _log(title: String, steps: Array) -> void:
	var log := []
	for step: Array in steps:
		var actions: PackedStringArray = str(step[0]).split("+",false)
		for action: String in actions: Input.action_press(action)
		for i in range(int(float(step[1])*Engine.physics_ticks_per_second)):
			await physics_frame
			log.append(_frame_label())
		for action: String in actions: Input.action_release(action)
	print("[",title,"] ",_compress(log))

func _log_only(seconds: float) -> void:
	await _log("…",[["",seconds]])

func _frame_label() -> String:
	var dissolve: float = player.figure_dissolve
	return "%s:%d" % [player.visual.animation,player.visual.frame]+("~%.2f" % dissolve if dissolve>0.0 else "")

## "a:0 a:0 a:1" -> "a:0x2 a:1x1"
static func _compress(labels: Array) -> String:
	var out := []
	var last := ""
	var count := 0
	for label: String in labels:
		if label==last: count += 1
		else:
			if count>0: out.append("%sx%d" % [last,count])
			last = label
			count = 1
	if count>0: out.append("%sx%d" % [last,count])
	return " ".join(out)

func _count_slashes() -> int:
	var count := 0
	for child in world.get_children():
		if str(child.name).begins_with("RiftSlash"): count += 1
	return count

func _aim(point: Vector3) -> void:
	app.tool.target_point = point

func _shot(name: String, settle: bool = true) -> void:
	if probe: return
	if settle:
		for i in range(10): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)

func _intent_id() -> String:
	serial += 1
	return "clips:%d" % serial

func _terrain(targets: Array, fit: String) -> Dictionary:
	var first: Array = targets[0]
	var result: Dictionary = world.submit_edit({"intent_id":_intent_id(),"actor":"local","op":"set","center":[first[0],first[1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":targets,"fit":fit,"material":"earth"})
	print("  terrain ",fit," ",result.ok," ",result.reason)
	return result

func _structure(op: String, fields: Dictionary) -> Dictionary:
	var intent := {"intent_id":_intent_id(),"actor":"local","op":op,"base_revision":world.builds.revision()}
	intent.merge(fields)
	return world.submit_structure(intent)

func _report(result: Dictionary) -> String:
	return "%s %s" % [result.ok,result.reason]

func _settle() -> void:
	for i in range(600):
		await process_frame
		if world.edits_settled(): break

func _breathe() -> void:
	var until := Time.get_ticks_msec()+IntentGate.RATE_WINDOW_MSEC+100
	while Time.get_ticks_msec()<until: await process_frame

static func _centre(column: Vector2i) -> Vector3:
	return Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,0,(column.y+0.5)*TerrainEdits.COLUMN_METRES)

func _hover(column: Vector2i) -> void:
	player.global_position = _centre(column)+Vector3.UP*40.0
	player.velocity = Vector3.ZERO

func _stand(column: Vector2i, face: String) -> void:
	var spot := _centre(column)
	var hit: Dictionary = world.terrain_ray(spot.x,spot.z,player.get_rid())
	player.global_position = (hit.position if not hit.is_empty() else spot)+Vector3.UP*0.1
	player.velocity = Vector3.ZERO
	for i in range(40): await physics_frame
	await _reset(face)
