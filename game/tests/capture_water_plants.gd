extends SceneTree
## Water plant review (review tool, not a test; water plants and the props'
## touch reaction, 2026-10-08): the real game at noon at given points of a
## seed, the player standing at each; with a walk the player is then slid
## from there towards a second point at a walking pace (through the plants:
## PropTouches follows positions) and WALK_SHOTS frames are kept; with
## `--frames` that many frames of the standing view are kept too, FRAME_GAP
## process frames apart (the plants' motion in wind, weather and water).
## Usage: Godot --path game --script res://tests/capture_water_plants.gd -- [--seed=<digits>] [--zoom=<camera size>]
##        [--weather=<clear|cloudy|rain>] [--frames=<n>] [--walk=<frames kept>] <name>=<x>,<z>[><x>,<z>] [...]
## (`>`: the point walked towards). Writes
## artifacts/water-plants/game_<seed>_<name>.png (1280x800), with frames
## ..._f<1..n>.png and with a walk ..._walk<1..n>.png.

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

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var zoom := DEFAULT_ZOOM
	var spots := {}
	var weather := ""
	var frames := 0
	var walk := WALK_SHOTS
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
		elif argument.begins_with("--zoom="): zoom = float(argument.trim_prefix("--zoom="))
		elif argument.begins_with("--weather="): weather = argument.trim_prefix("--weather=")
		elif argument.begins_with("--frames="): frames = int(argument.trim_prefix("--frames="))
		elif argument.begins_with("--walk="): walk = int(argument.trim_prefix("--walk="))
		elif argument.contains("="): spots[argument.get_slice("=",0)] = argument.get_slice("=",1)
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/water-plants")
	DirAccess.make_dir_recursive_absolute(directory)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("seed %s: world fell back: %s" % [seed_text,app.world_root.failure])
		quit(1)
		return
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	if not weather.is_empty(): app.session.world.state.weather = weather
	var world: GeneratedWorld = app.world_root
	for name: String in spots:
		var points: PackedStringArray = str(spots[name]).split(">")
		var stand := _point(world,points[0])
		await CoverSpot.go(self,app,stand)
		var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
		vitals.health = vitals.health_max
		app.zoom_target = zoom
		app.camera.size = zoom
		for i in range(SETTLE_FRAMES): await process_frame
		await _shot("%s/game_%s_%s.png" % [directory,seed_text,name])
		for frame in range(frames):
			for i in range(FRAME_GAP): await process_frame
			await _shot("%s/game_%s_%s_f%d.png" % [directory,seed_text,name,frame+1])
		print("Captured %s at %s (gait '%s', %d props touched)" % [name,app.player.position,world.gait_at(app.player.position),world.prop_field.touched(app.player.position,0.3).size()])
		if points.size()<2: continue
		var heading := (_point(world,points[1])-stand)
		heading.y = 0.0
		heading = heading.normalized()
		var touched := 0
		for shot in range(walk):
			for i in range(WALK_GAP):
				app.player.global_position += heading*WALK_SPEED/float(Engine.physics_ticks_per_second)
				await physics_frame
			touched = maxi(touched,world.prop_field.touched(app.player.position,0.3).size())
			await _shot("%s/game_%s_%s_walk%d.png" % [directory,seed_text,name,shot+1])
		print("  walked to %s (gait '%s', up to %d props touched at once)" % [app.player.position,world.gait_at(app.player.position),touched])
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
