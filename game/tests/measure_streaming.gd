extends SceneTree
## Streaming measurement (a tool, not a test; Documentation/plan/performance.md):
## seed 1, the player slides diagonally at a run for SECONDS; per frame the
## frame time and what is still missing inside the camera's ground reach
## (unready chunks, queued jobs, queued cover), then the slowest job.
## Run on a quiet machine, windowed, never beside another Godot or a render.
## Usage: Godot --path game --script res://tests/measure_streaming.gd
## (add --render-thread separate before --script to compare thread models).
const CaptureStart := preload("res://tests/capture_start.gd")
const VIEW := 26.0
const SPEED := 3.9
const SECONDS := 45.0
const GRID := 4.0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = "1"
	var opened := Time.get_ticks_msec()
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("MEASURE: world fell back"); quit(1); return
	print("MEASURE start: ready after %d ms (world %.0f ms)" % [Time.get_ticks_msec()-opened,app.world_root.ready_msec])
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	for i in range(240): await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var world: GeneratedWorld = app.world_root
	var player: CharacterBody3D = app.player
	player.stillness.hold_physics(PlayerStillness.SCRIPTED)
	var dir := Vector2(1.0,0.6).normalized()
	var at := Vector2(player.global_position.x,player.global_position.z)
	var frames: Array[float] = []
	var holes := 0; var prop_frames := 0; var cover_frames := 0; var worst_holes := 0
	var last := Time.get_ticks_usec()
	var began := last
	world.step_peak_ms = 0.0
	world.place_peak_ms = 0.0
	while Time.get_ticks_usec()-began<SECONDS*1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now-last)/1000000.0
		last = now
		frames.append(dt*1000.0)
		at += dir*SPEED*dt
		var hit := world.terrain_ray(at.x,at.y)
		player.global_position = Vector3(at.x,hit.position.y if not hit.is_empty() else player.global_position.y,at.y)
		var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
		vitals.health = vitals.health_max
		var missing := 0
		var x := -VIEW
		while x<=VIEW:
			var z := -VIEW
			while z<=VIEW:
				if Vector2(x,z).length()<=VIEW:
					var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(at.x+x,0,at.y+z)))
					if not world.runtime.residents.has(key): missing += 1
				z += GRID
			x += GRID
		if missing>0: holes += 1
		worst_holes = maxi(worst_holes,missing)
		var props := 0
		for job: Dictionary in world._jobs:
			var coord := ChunkStreamingPlan._coord_from_key(str(job.chunk),ChunkRuntimeCoordinator.WORLD)
			if coord==null: continue
			var centre := Vector2(coord.x*16.0+8.0,coord.y*16.0+8.0)
			if centre.distance_to(at)<=VIEW+8.0: props += 1
		if props>0: prop_frames += 1
		if world.cover.queued_within(at,VIEW)>0: cover_frames += 1
	frames.sort()
	var n := frames.size()
	var over33 := frames.filter(func(ms: float) -> bool: return ms>33.3).size()
	var over20 := frames.filter(func(ms: float) -> bool: return ms>20.0).size()
	print("MEASURE frames: n=%d median=%.1f p95=%.1f p99=%.1f max=%.1f over20ms=%d over33ms=%d" % [n,frames[n/2],frames[int(n*0.95)],frames[int(n*0.99)],frames[n-1],over20,over33])
	print("MEASURE view: frames with unready chunk in view %.1f%% (worst %d points), with jobs pending in view %.1f%%, with cover pending in view %.1f%%" % [100.0*holes/n,worst_holes,100.0*prop_frames/n,100.0*cover_frames/n])
	print("MEASURE world: step_peak %.1f ms parts %s; prop planning peak %.1f ms parts %s; live chunks %d" % [world.step_peak_ms,str(world.peak_parts),world.place_peak_ms,str(world.place_peak_parts),world.terrain.size()])
	quit(0)
