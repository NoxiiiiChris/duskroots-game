extends SceneTree
## Stream review (A4.7 review tool, not a test): per seed, the streams in the
## regions around the spawn (count, cells, falls, trace time), then the real
## game at noon beside the nearest waterfall (a drop of FALL_STEPS or more),
## the nearest cascade run, the nearest stream mouth at a lake, the nearest
## frozen stream (snow) and the
## nearest pond and puddle (to compare the water looks).
## Usage: Godot --path game --script res://tests/capture_streams.gd -- [seed,seed,...] [--stats]
## (--stats: numbers only, runs headless). Writes
## artifacts/streams/seed_<seed>_<spot>.png (1280x800).

const DEFAULT_SEEDS := ["1","2","3"]
const REGIONS := 4
const FALL_STEPS := 4
## Chunks around the spawn searched for a pond and a puddle.
const POOL_CHUNKS := 6
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
const READY_FRAMES := 1200
const SETTLE_FRAMES := 360
const ZOOM := 16.0
const NOON := 720
## The player stands this far (m) from the spot, toward the camera.
const STAND_OFF := Vector2(2.5,2.5)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var stats := false
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--stats": stats = true
		elif not argument.begins_with("--"): seeds = argument.split(",")
	var app: Node = null
	var directory := ProjectSettings.globalize_path("res://../artifacts/streams")
	if not stats:
		root.size = Vector2i(1280,800)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
		DirAccess.make_dir_recursive_absolute(directory)
		app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		await process_frame
	for seed_text: String in seeds:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
		var spawn := TerrainSpots.near(generator,WorldRoot.SPAWN)
		var spots := _survey(seed_text,generator,spawn)
		if stats: continue
		app.developer_seed = seed_text
		app.open_world(null)
		for i in range(READY_FRAMES):
			await process_frame
			if app.world_ready: break
		print("seed %s: world ready after %.0f ms (deadline %.0f ms)" % [seed_text,app.world_root.ready_msec,GeneratedWorld.START_DEADLINE_USEC/1000.0])
		app.begin()
		app.session.time_frozen = true
		app.session.world.state.minute = NOON
		for name: String in spots:
			var spot: Vector3 = spots[name]
			await _go(app,spot+Vector3(STAND_OFF.x,0.0,STAND_OFF.y))
			app.zoom_target = ZOOM
			app.camera.size = ZOOM
			for i in range(SETTLE_FRAMES): await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/seed_%s_%s.png" % [directory,seed_text,name]
			root.get_texture().get_image().save_png(path)
			print("Captured ",path," at ",spot)
	quit(0)

## Streams around the spawn; the nearest waterfall, cascade and mouth
## (name -> world point).
func _survey(seed_text: String, generator: TerracedWorldGenerator, spawn: Vector3) -> Dictionary:
	var streams := generator.stream_network()
	var field := TerracedWorldGenerator.Field.new(generator)
	var home := Vector2i(floori(spawn.x/2.0/TerrainStreams.REGION_CELLS),floori(spawn.z/2.0/TerrainStreams.REGION_CELLS))
	var started := Time.get_ticks_usec()
	var traces := 0
	var cells := 0
	var falls := 0
	var best := {}
	for dy in range(-REGIONS,REGIONS+1):
		for dx in range(-REGIONS,REGIONS+1):
			var trace := streams.trace(generator,home+Vector2i(dx,dy))
			if trace.is_empty(): continue
			traces += 1
			cells += trace.size()
			for i in range(trace.size()-1):
				var a: Vector2i = trace[i]
				var b: Vector2i = trace[i+1]
				var drop := field.level(a.x,a.y)-field.level(b.x,b.y)
				var point := Vector3((a.x+b.x+1)*1.0,float(field.level(b.x,b.y))*TerracedWorldGenerator.STEP_METRES,(a.y+b.y+1)*1.0)
				var name := ""
				if drop>=FALL_STEPS:
					falls += 1
					name = "waterfall"
				elif drop>=1 and i+3<trace.size() and field.level(trace[i+1].x,trace[i+1].y)>field.level(trace[i+3].x,trace[i+3].y): name = "cascade"
				elif field.is_water(b.x,b.y): name = "mouth"
				elif field.climate(a.x,a.y)=="snow": name = "frozen"
				if name.is_empty(): continue
				var distance := Vector2(point.x-spawn.x,point.z-spawn.z).length()
				if not best.has(name) or distance<float(best[name][1]): best[name] = [point,distance]
	print("seed %s: %d traces in %d regions, %d cells, %d falls of %d+ steps, traces %.0f ms" % [seed_text,traces,(REGIONS*2+1)*(REGIONS*2+1),
		cells,falls,FALL_STEPS,(Time.get_ticks_usec()-started)/1000.0])
	# The nearest pond and puddle, to compare the water looks.
	var centre := ChunkRuntimeCoordinator.coord_for_position(spawn)
	for cy in range(centre.y-POOL_CHUNKS,centre.y+POOL_CHUNKS+1):
		for cx in range(centre.x-POOL_CHUNKS,centre.x+POOL_CHUNKS+1):
			for pool: Dictionary in TerrainPools.of(generator,ChunkCoord.create(cx,cy)):
				var point := Vector3(float(pool.x),float(pool.level)*TerracedWorldGenerator.STEP_METRES,float(pool.z))
				var distance := Vector2(point.x-spawn.x,point.z-spawn.z).length()
				if not best.has(pool.kind) or distance<float(best[pool.kind][1]): best[pool.kind] = [point,distance]
	var result := {}
	for name: String in best:
		result[name] = best[name][0]
		print("  nearest %s at %s (%.0f m)" % [name,best[name][0],best[name][1]])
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
