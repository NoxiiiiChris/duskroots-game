extends SceneTree
## Landmark review (A4.7 review tool, not a test): per seed, the landmark
## sites in the regions around the spawn (counts per kind), then the real
## game at noon in front of the nearest needle of each form (spire, cluster,
## tower) and the nearest mesa (on the side facing the camera), plus the
## world start time.
## Usage: Godot --path game --script res://tests/capture_landmarks.gd -- [seed,seed,...] [--stats]
## Writes artifacts/landmarks/seed_<seed>_<form or mesa>.png (1280x800).

const DEFAULT_SEEDS := ["1","2","3"]
const REGIONS := 4
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
const READY_FRAMES := 1200
const SETTLE_FRAMES := 360
const ZOOM := 24.0
const NOON := 720
## The player stands this far (m) beyond a landmark's edge, on the side
## facing the camera.
const STAND_OFF := 4.0
const KINDS := {TerrainLandmarks.NEEDLE:"needle",TerrainLandmarks.MESA:"mesa"}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var stats := false
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--stats": stats = true
		elif not argument.begins_with("--"): seeds = argument.split(",")
	var app: Node = null
	var directory := ProjectSettings.globalize_path("res://../artifacts/landmarks")
	if not stats:
		root.size = Vector2i(1280,800)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
		DirAccess.make_dir_recursive_absolute(directory)
		app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		await process_frame
	for seed_text: String in seeds:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
		var spots := _survey(seed_text,generator)
		if stats: continue
		app.developer_seed = seed_text
		app.open_world(null)
		for i in range(READY_FRAMES):
			await process_frame
			if app.world_ready: break
		print("seed %s: world ready after %.0f ms" % [seed_text,app.world_root.ready_msec])
		app.begin()
		app.session.time_frozen = true
		app.session.world.state.minute = NOON
		for name: String in spots:
			await _go(app,spots[name])
			app.zoom_target = ZOOM
			app.camera.size = ZOOM
			for i in range(SETTLE_FRAMES): await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/seed_%s_%s.png" % [directory,seed_text,name]
			root.get_texture().get_image().save_png(path)
			print("Captured ",path," at ",spots[name])
	quit(0)

## Sites around the spawn; where to stand for the nearest needle and mesa.
func _survey(seed_text: String, generator: TerracedWorldGenerator) -> Dictionary:
	var spawn := WorldRoot.SPAWN
	var home := Vector2i(floori(spawn.x/generator.cell_metres()/TerrainLandmarks.REGION_CELLS),floori(spawn.z/generator.cell_metres()/TerrainLandmarks.REGION_CELLS))
	var counts := {}
	var best := {}
	var started := Time.get_ticks_usec()
	for dy in range(-REGIONS,REGIONS+1):
		for dx in range(-REGIONS,REGIONS+1):
			var site := generator.landmark_sites().site(generator,home+Vector2i(dx,dy))
			var kind := int(site.kind)
			counts[kind] = int(counts.get(kind,0))+1
			if not KINDS.has(kind): continue
			var centre: Vector2 = site.centre
			var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
			var radius := float(site.radius) if kind==TerrainLandmarks.MESA else float(site.parts[0][2])
			var stand := centre+Vector2(toward.x,toward.z).normalized()*(radius+STAND_OFF)
			var distance := centre.distance_to(Vector2(spawn.x,spawn.z))
			var name: String = TerrainLandmarks.FORM_NAMES[int(site.form)] if kind==TerrainLandmarks.NEEDLE else KINDS[kind]
			if not best.has(name) or distance<float(best[name][1]):
				best[name] = [Vector3(stand.x,float(site.base)*TerracedWorldGenerator.STEP_METRES,stand.y),distance]
	print("seed %s: sites %s (0 none, 1 needle, 2 mesa, 3 ruin) in %.0f ms" % [seed_text,counts,(Time.get_ticks_usec()-started)/1000.0])
	var result := {}
	for name: String in best:
		result[name] = best[name][0]
		print("  nearest %s: stand at %s (%.0f m)" % [name,best[name][0],best[name][1]])
	return result

func _go(app: Node, target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await physics_frame
	for i in range(HOP_FRAMES): await physics_frame
