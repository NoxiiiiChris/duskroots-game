extends SceneTree
## Water plant review (review tool, not a test; water plants and the props'
## touch reaction, 2026-10-08): the real game at noon at given points of a
## seed, the player standing at each; with a walk a body then goes from
## there towards a second point (through the plants: PropTouches follows
## positions) and `--walk` frames are kept; with `--frames` that many frames
## of the standing view are kept too (the plants' motion in wind, weather
## and water), once per weather of `--weather`.
## Usage: Godot --path game --script res://tests/capture_water_plants.gd -- [--seed=<digits>] [--zoom=<camera size>]
##        [--weather=<clear|cloudy|rain>[,...]] [--frames=<n>] [--walk=<frames kept>] [--gap=<frames between kept ones>]
##        [--lead] [--mob=<moosling|fadenfuchs>] [--biome=<start biome>] [--waves=<strength>[,...]]
##        <name>=<x>,<z>|here[><x>,<z> | >@<category or prop id prefix>] [...]
## `--waves`: the surface waves' strength (LiquidRipples.strength, W0 look
## variants); each one is captured in turn, its name after the weather's.
## `here`: where the player stands (the start, with `--biome` in that biome).
## `>`: the point walked towards; `>@bush`, `>@tree`, `>@cactus`...: the
## nearest such prop to the point instead, the body starting APPROACH metres
## before it and going through it. The body is the player, slid at a
## walking pace (through everything), with `--lead` walking on its own
## input (the game's speed and collisions), or with `--mob` that creature
## beside the standing player. Writes
## artifacts/water-plants/game_<seed>_<name>.png (1280x800), with frames
## ..._<weather>_f<1..n>.png and with a walk ..._walk<1..n>.png.

const CaptureStart := preload("res://tests/capture_start.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const DEFAULT_ZOOM := 14.5
const NOON := 720
const SETTLE_FRAMES := 240
## The walk: its pace (m/s), the physics frames between two kept frames and
## the frames kept.
const WALK_SPEED := 1.8
const WALK_GAP := 9
const WALK_SHOTS := 4
const FRAME_GAP := 8
## A walk to a prop starts this far (m) before it and the player stands this
## far (m) towards the camera while a creature walks.
const APPROACH := 2.5
const WATCH := 2.0
const MOVES := {"move_left":Vector2.LEFT,"move_right":Vector2.RIGHT,"move_up":Vector2.UP,"move_down":Vector2.DOWN}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var zoom := DEFAULT_ZOOM
	var spots := {}
	var weathers := PackedStringArray([""])
	var frames := 0
	var walk := WALK_SHOTS
	var walk_gap := WALK_GAP
	var frame_gap := FRAME_GAP
	var lead := false
	var mob := ""
	var biome := ""
	var strengths := PackedStringArray([""])
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
		elif argument.begins_with("--zoom="): zoom = float(argument.trim_prefix("--zoom="))
		elif argument.begins_with("--weather="): weathers = argument.trim_prefix("--weather=").split(",")
		elif argument.begins_with("--gap="):
			walk_gap = int(argument.trim_prefix("--gap="))
			frame_gap = walk_gap
		elif argument=="--lead": lead = true
		elif argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
		elif argument.begins_with("--mob="): mob = argument.trim_prefix("--mob=")
		elif argument.begins_with("--frames="): frames = int(argument.trim_prefix("--frames="))
		elif argument.begins_with("--walk="): walk = int(argument.trim_prefix("--walk="))
		elif argument.begins_with("--waves="): strengths = argument.trim_prefix("--waves=").split(",")
		elif argument.contains("="): spots[argument.get_slice("=",0)] = argument.get_slice("=",1)
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/water-plants")
	DirAccess.make_dir_recursive_absolute(directory)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	if not biome.is_empty(): app.developer_spawn_biome = biome
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("seed %s: world fell back: %s" % [seed_text,app.world_root.failure])
		quit(1)
		return
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	var world: GeneratedWorld = app.world_root
	for name: String in spots:
		var points: PackedStringArray = str(spots[name]).split(">")
		var stand: Vector3 = app.player.global_position if points[0]=="here" else _point(world,points[0])
		var goal := stand
		if points.size()>1 and points[1].begins_with("@"):
			# The props near the point are placed once the player is there.
			await _go(app,stand)
			var prop := _nearest(world,stand,points[1].trim_prefix("@"))
			if prop==null:
				print("%s: no prop '%s' near %s" % [name,points[1],stand])
				continue
			var way := CardinalFacing.screen_to_world(Vector2.RIGHT)
			print("%s: %s at %s" % [name,prop.get_meta("prop_id","?"),prop.global_position])
			stand = _point(world,"%f,%f" % [prop.global_position.x-way.x*APPROACH,prop.global_position.z-way.z*APPROACH])
			goal = prop.global_position
		elif points.size()>1: goal = _point(world,points[1])
		var heading := goal-stand
		heading.y = 0.0
		heading = heading.normalized()
		var watch := stand+CardinalFacing.screen_to_world(Vector2.DOWN)*WATCH if not mob.is_empty() else stand
		await _go(app,_point(world,"%f,%f" % [watch.x,watch.z]))
		app.zoom_target = zoom
		app.camera.size = zoom
		# Slimes would hunt the player through the picture.
		for brain: Variant in app.mobs.brains.values():
			if brain is Node and is_instance_valid(brain): (brain as Node).process_mode = Node.PROCESS_MODE_DISABLED
		for weather: String in weathers:
			if not weather.is_empty(): app.session.world.state.weather = weather
			for strength: String in strengths:
				var wake := LiquidWake.of(self)
				if not strength.is_empty() and wake!=null: wake.ripples.strength = float(strength)
				for i in range(SETTLE_FRAMES): await process_frame
				var tag := "%s/game_%s_%s%s%s" % [directory,seed_text,name,"" if weather.is_empty() else "_"+weather,"" if strength.is_empty() else "_w"+strength]
				await _shot(tag+".png")
				for frame in range(frames):
					for i in range(frame_gap): await process_frame
					await _shot("%s_f%d.png" % [tag,frame+1])
		print("Captured %s at %s (gait '%s', %d props touched)" % [name,app.player.position,world.gait_at(app.player.position),world.prop_field.touched(app.player.position,0.3).size()])
		if heading.is_zero_approx(): continue
		var body: CharacterBody3D = app.player if mob.is_empty() else _spawn(app,mob,stand)
		var touched := 0
		var from := body.global_position
		var track: Array = []
		for shot in range(walk):
			for i in range(walk_gap):
				if not mob.is_empty(): body.walker.lead(heading,"walk")
				elif lead: _lead(heading)
				else: body.global_position += heading*WALK_SPEED/float(Engine.physics_ticks_per_second)
				await physics_frame
			touched = maxi(touched,world.prop_field.touched(body.position,0.3).size())
			await _shot("%s/game_%s_%s_walk%d.png" % [directory,seed_text,name,shot+1])
			var seen: Vector2 = app.camera.unproject_position(goal)
			track.append([roundi(seen.x),roundi(seen.y)])
		# Where the goal shows in each kept frame (tools/review_gif.py --track keeps it still).
		var file := FileAccess.open("%s/game_%s_%s_walk.json" % [directory,seed_text,name],FileAccess.WRITE)
		file.store_string(JSON.stringify(track))
		file.close()
		_lead(Vector3.ZERO)
		var seconds := float(walk*walk_gap)/float(Engine.physics_ticks_per_second)
		print("  walked %.2f m in %.2f s to %s (gait '%s', up to %d props touched at once)" % [Vector2(body.position.x-from.x,body.position.z-from.z).length(),seconds,body.position,world.gait_at(body.position),touched])
		if not mob.is_empty(): body.queue_free()
	quit(0)

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

## "x,z" as a point on the natural ground there.
static func _point(world: GeneratedWorld, text: String) -> Vector3:
	var parts := text.split(",")
	var x := float(parts[0])
	var z := float(parts[1])
	return Vector3(x,float(world.authority.height(TerrainEdits.column_at(x,z)))*TerrainEdits.STEP_METRES,z)

## The player hops to `target`, kept alive on the way (lava, a fall).
func _go(app: Node, target: Vector3) -> void:
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	vitals.health = vitals.health_max
	var keep := func() -> void: vitals.health = vitals.health_max
	physics_frame.connect(keep)
	await CoverSpot.go(self,app,target)
	physics_frame.disconnect(keep)
	if Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>1.0: print("  not reached: the player stands at %s" % app.player.position)

## The player walks along `way` on its own input (released at zero).
static func _lead(way: Vector3) -> void:
	for action: String in MOVES: Input.action_release(action)
	if way.is_zero_approx(): return
	var screen := CardinalFacing.world_to_screen(way).normalized()
	for action: String in MOVES:
		var strength := screen.dot(MOVES[action])
		if strength>0.01: Input.action_press(action,strength)

## The nearest placed prop to `at` whose category is `selector` or whose id
## begins with it; null without one.
static func _nearest(world: GeneratedWorld, at: Vector3, selector: String) -> Node3D:
	var best: Node3D = null
	for entry: Dictionary in world.prop_field._props_by_key.values():
		var prop: Dictionary = entry.prop
		if prop.is_empty() or not is_instance_valid(entry.node): continue
		if str(prop.get("category",""))!=selector and not str(prop.id).begins_with(selector): continue
		var node: Node3D = entry.node
		if not node.visible: continue
		node.set_meta("prop_id",prop.id)
		if best==null or node.global_position.distance_to(at)<best.global_position.distance_to(at): best = node
	return best

## A creature as the game builds it, standing at `at`, led by this script.
static func _spawn(app: Node, kind: String, at: Vector3) -> CharacterBody3D:
	var hit: Dictionary = app.mobs.ground.call(at.x,at.z,at.y+2.0)
	var spot: Vector3 = hit.get("position",at)
	if kind=="fadenfuchs":
		var fox := Fadenfuchs.new()
		fox.configure(Entity.create("review@fadenfuchs","fadenfuchs",1,"frost","wild",40.0),app.player,app.mobs.ground,1)
		app.world_root.add_child(fox)
		fox.global_position = spot
		return fox
	var moosling := Moosling.new()
	app.world_root.add_child(moosling)
	moosling.global_position = spot
	moosling.configure(Entity.create("review@moosling","moosling",1,AncientRegistry.fragment_element("moosling"),"wild",40.0),app.player,app.mobs.ground,1)
	return moosling
