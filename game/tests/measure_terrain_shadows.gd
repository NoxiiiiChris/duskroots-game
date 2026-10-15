extends SceneTree
## Terrain shadow measurement (a tool, not a test;
## Documentation/plan/performance.md): seed 1 at the spawn, the steps of
## graphics/terrain_shadows interleaved over ROUNDS (median frame each), then
## a picture of each step at noon, morning and evening, HUD hidden.
## Run on a quiet machine, windowed, never beside another Godot or a render.
## Usage: Godot --path game --script res://tests/measure_terrain_shadows.gd -- <folder for the pictures>
const CaptureStart := preload("res://tests/capture_start.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")
const SAMPLE_SECONDS := 3.0
const ROUNDS := 4

func _initialize() -> void:
	call_deferred("run")

func _median() -> float:
	for i in range(30): await process_frame
	var frames: Array[float] = []
	var last := Time.get_ticks_usec()
	var began := last
	while Time.get_ticks_usec()-began<SAMPLE_SECONDS*1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now-last)/1000.0)
		last = now
	frames.sort()
	return frames[frames.size()/2]

func _mode(world: GeneratedWorld, mode: String) -> void:
	TerrainShadowMesh.mode = mode
	world.shadows.refresh_all()
	var waited := Time.get_ticks_msec()
	while not world.shadows._tasks.is_empty() and Time.get_ticks_msec()-waited<30000: await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = "1"
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		quit(1); return
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	var world: GeneratedWorld = app.world_root
	app.tool_layer.visible = false
	app.hud.visible = false
	# The steepest ground within reach of the spawn.
	var field := TerracedWorldGenerator.Field.new(world.runtime.generator)
	var spawn: Vector3 = world.spawn_anchor
	var best := Vector3.ZERO
	var drop := 0
	for cy in range(-25,26):
		for cx in range(-25,26):
			var at := Vector2i(floori(spawn.x/2.0)+cx,floori(spawn.z/2.0)+cy)
			var here: Dictionary = field.cell(at.x,at.y)
			var there: Dictionary = field.cell(at.x+1,at.y)
			if str(here.get("kind","")).begins_with("water") or str(there.get("kind","")).begins_with("water"): continue
			var step := int(here.level)-int(there.level)
			if step>drop:
				drop = step
				best = Vector3(at.x*2.0+5.0,0.0,at.y*2.0+5.0)
	print("MODE steepest drop %d levels at %s" % [drop,best])
	for spot: String in ["spawn"]:
		if spot=="cliff": await CoverSpot.go(self,app,best)
		var waited := Time.get_ticks_msec()
		while not world.jobs_idle() and Time.get_ticks_msec()-waited<60000: await process_frame
		for i in range(240): await process_frame
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		# The settings' frame cap (the screen's refresh rate by default) would bound the reading.
		Engine.max_fps = 0
		print("MODE %s: player at %s, chunks %d" % [spot,app.player.global_position,world.terrain.size()])
		# Before any step was switched: do the thin bright border lines of the
		# later pictures come with the switching?
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/mode_%s_before.png" % [out,spot])
		var sums := {}
		for mode: String in TerrainShadowMesh.MODES: sums[mode] = []
		for round in range(ROUNDS):
			var order: Array = TerrainShadowMesh.MODES.duplicate()
			if round%2==1: order.reverse()
			for mode: String in order:
				await _mode(world,mode)
				(sums[mode] as Array).append(await _median())
		for mode: String in TerrainShadowMesh.MODES:
			var values: Array = sums[mode]
			values.sort()
			var walls := 0
			await _mode(world,mode)
			for body: Node in world.terrain.values():
				var proxy := body.get_node_or_null(TerrainShadowMesh.NODE) as MeshInstance3D
				if proxy!=null and proxy.visible: walls += (proxy.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			print("MODE %s %s: %.1f ms (rounds %s), wall vertices %d" % [spot,mode,(values[1]+values[2])/2.0,str(values.map(func(v: float) -> float: return snappedf(v,0.1))),walls])
		for minute: int in [720,450,1080]:
			app.session.world.state.minute = minute
			for mode: String in TerrainShadowMesh.MODES:
				await _mode(world,mode)
				for i in range(60): await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/mode_%s_%d_%s.png" % [out,spot,minute,mode])
		app.session.world.state.minute = 720
		await _mode(world,TerrainShadowMesh.FULL)
	quit(0)
