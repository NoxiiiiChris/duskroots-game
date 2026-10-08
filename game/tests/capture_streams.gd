extends SceneTree
## Stream review (A4.7 review tool, not a test): per seed, the streams in the
## regions around the spawn (count, cells, falls, trace time), then the real
## game at noon beside the nearest waterfall (a drop of FALL_STEPS or more),
## the nearest cascade run, the nearest stream mouth at a lake, the nearest
## frozen stream (snow) and the
## nearest pond and puddle (to compare the water looks); since the natural
## streams (A4.8) also the nearest bend (a stream running at a slant), the
## nearest wide stream and the nearest river ford; since the river flow
## package (2026-10-07) the nearest lava stream and the wake at a walk and
## at a run (the player slid through the river ford's water at WAKE_SPEED
## for WAKE_FRAMES physics frames before the capture).
## Usage: Godot --path game --script res://tests/capture_streams.gd -- [seed,seed,...] [--stats] [--only=<spot>,<spot>]
## (--stats: numbers only, runs headless). Writes
## artifacts/streams/seed_<seed>_<spot>.png (1280x800).

const CaptureStart := preload("res://tests/capture_start.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEEDS := ["1","2","3"]
const REGIONS := 4
const FALL_STEPS := 4
## Chunks around the spawn searched for a pond and a puddle.
const POOL_CHUNKS := 6
const SETTLE_FRAMES := 360
## Tries to reach a spot, and how near (m) the player must still be after
## settling.
const ARRIVE_TRIES := 3
const ARRIVED_METRES := 2.0
const ZOOM := 16.0
const NOON := 720
## The player stands this far (m) from the spot, toward the camera.
const STAND_OFF := Vector2(2.5,2.5)
## Cells round the spawn searched for a river ford (every RIVER_STRIDE-th),
## and the deepest water (steps) of a ford.
const RIVER_CELLS := 200
const RIVER_STRIDE := 2
const FORD_STEPS := 2
## The wake captures: the player slides along +x at this speed (m/s; a
## walk and a run through a stream at 85 %) for this many physics frames
## (LiquidWake follows positions).
const WAKE_SPEED := {"wake_walk":1.6,"wake":3.3}
const WAKE_FRAMES := 75

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var stats := false
	var only := []
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--stats": stats = true
		elif argument.begins_with("--only="): only = argument.get_slice("=",1).split(",")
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
		if not await CaptureStart.wait_ready(self,app):
			print("seed %s: world fell back: %s" % [seed_text,app.world_root.failure])
			quit(1)
			return
		print("seed %s: world ready after %.0f ms" % [seed_text,app.world_root.ready_msec])
		app.begin()
		app.session.time_frozen = true
		app.session.world.state.minute = NOON
		for name: String in spots:
			if not only.is_empty() and not only.has(name): continue
			var spot: Vector3 = spots[name]
			var target := spot+Vector3(STAND_OFF.x,0.0,STAND_OFF.y)
			# A fall or a burn can send the player back to the spawn: go again.
			for attempt in range(ARRIVE_TRIES):
				await CoverSpot.go(self,app,target)
				var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
				vitals.health = vitals.health_max
				app.zoom_target = ZOOM
				app.camera.size = ZOOM
				for i in range(SETTLE_FRAMES): await process_frame
				if Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()<=ARRIVED_METRES: break
				print("  %s: player left the spot (now %s), again" % [name,app.player.position])
			if WAKE_SPEED.has(name):
				for i in range(WAKE_FRAMES):
					app.player.global_position += Vector3(float(WAKE_SPEED[name])/float(Engine.physics_ticks_per_second),0.0,0.0)
					await physics_frame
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
				if field.stream_info(a.x,a.y).has("lava"): name = "lava"
				var distance := Vector2(point.x-spawn.x,point.z-spawn.z).length()
				var names := [name]
				# A slant: the trace turns at this cell and at the next two.
				if i+3<trace.size() and b-a!=trace[i+2]-b and trace[i+2]-b!=trace[i+3]-trace[i+2] and b-a==trace[i+3]-trace[i+2]: names.append("bend")
				if TerrainStreamWidth.width_of(int(field.stream_info(a.x,a.y).get("volume",0)))>=TerrainStreamWidth.BROOK and not field.is_water(a.x,a.y): names.append("wide")
				for found: String in names:
					if not found.is_empty() and (not best.has(found) or distance<float(best[found][1])): best[found] = [point,distance]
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
	# The nearest river ford (TerrainRivers).
	var middle := Vector2i(floori(spawn.x/generator.cell_metres()),floori(spawn.z/generator.cell_metres()))
	for y in range(middle.y-RIVER_CELLS/2,middle.y+RIVER_CELLS/2,RIVER_STRIDE):
		for x in range(middle.x-RIVER_CELLS/2,middle.x+RIVER_CELLS/2,RIVER_STRIDE):
			if TerrainRelief.river_cut(field,x,y)<=0.0 or not field.is_water(x,y) or field.water_table(x,y)-field.terrain_level(x,y)>FORD_STEPS: continue
			var point := Vector3((x+0.5)*generator.cell_metres(),0.0,(y+0.5)*generator.cell_metres())
			var distance := Vector2(point.x-spawn.x,point.z-spawn.z).length()
			if not best.has("river") or distance<float(best["river"][1]):
				best["river"] = [point,distance]
				best["wake"] = [point,distance]
				best["wake_walk"] = [point,distance]
	var result := {}
	for name: String in best:
		result[name] = best[name][0]
		print("  nearest %s at %s (%.0f m)" % [name,best[name][0],best[name][1]])
	return result
