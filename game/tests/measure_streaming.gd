extends SceneTree
## Streaming measurement (a tool, not a test; Documentation/plan/performance.md):
## seed 1, the player slides diagonally at a run for SECONDS; per frame the
## frame time and what is still missing inside the camera's ground reach
## (unready chunks, queued jobs, queued cover), then the slowest job and
## the WORST frames split by where they went (FramePhases: the scripts of
## the physics and the process step, the physics server, the flush of freed
## nodes, drawing with the buffer swap), with the world's streaming step and
## its slowest job, the chunks that became resident and the viewport's own
## render time beside them.
## Run on a quiet machine, windowed, never beside another Godot or a render.
## Usage: Godot --path game --script res://tests/measure_streaming.gd
## (add --render-thread separate before --script to compare thread models).
## It also prints the texture memory at the reveal and at the end and how
## long each creature library took from its request to its adoption
## (LibraryClock); `-- --no-sheets` reads every creature from its single
## frames (CreatureSheets off: the state before package 6s).
const CaptureStart := preload("res://tests/capture_start.gd")
const FramePhases := preload("res://tests/frame_phases.gd")
const VIEW := 26.0
const SPEED := 3.9
const SECONDS := 45.0
const GRID := 4.0
## The slowest frames that are printed with their parts.
const WORST := 8
const BEFORE_WORST := 16

const MEGABYTE := 1048576.0

## Times every creature library from the frame its request is seen to the
## frame it is adopted (the loader's own state, read each frame).
class LibraryClock extends Node:
	var app: Node
	## Library root -> [asked msec, ready msec (-1: not yet), textures].
	var seen := {}

	func _process(_delta: float) -> void:
		var loader: CreatureFrameLoader = app.mobs.frame_loader if app.get("mobs")!=null and app.mobs!=null else null
		if loader==null: return
		for library_root: String in loader._libraries:
			var library: Dictionary = loader._libraries[library_root]
			if not seen.has(library_root): seen[library_root] = [Time.get_ticks_msec(),-1,library.paths.size()]
			if int(seen[library_root][1])<0 and bool(library.ready): seen[library_root][1] = Time.get_ticks_msec()

	func report() -> String:
		var rows := PackedStringArray()
		var total := 0
		for library_root: String in seen:
			var row: Array = seen[library_root]
			total += int(row[2])
			rows.append("%s %s ms (%d textures)" % [library_root.trim_prefix("res://assets/runtime/creatures/"),str(int(row[1])-int(row[0])) if int(row[1])>=0 else "unfinished",row[2]])
		return "%d libraries, %d textures: %s" % [seen.size(),total,", ".join(rows)]

func _initialize() -> void:
	call_deferred("run")

func _texture_megabytes() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MEGABYTE

func run() -> void:
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	CreatureSheets.enabled = not OS.get_cmdline_user_args().has("--no-sheets")
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var clock := LibraryClock.new()
	clock.app = app
	root.add_child(clock)
	app.developer_seed = "1"
	var opened := Time.get_ticks_msec()
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("MEASURE: world fell back"); quit(1); return
	print("MEASURE start: ready after %d ms (world %.0f ms)" % [Time.get_ticks_msec()-opened,app.world_root.ready_msec])
	print("MEASURE creatures %s, texture memory at the reveal %.0f MB" % ["from sheets" if CreatureSheets.enabled else "from single frames",_texture_megabytes()])
	app.begin()
	# `-- --no-spawns`: no creature is spawned during the walk (is a spike
	# theirs?).
	if OS.get_cmdline_user_args().has("--no-spawns"): app.world_root.chunk_resident.disconnect(app.mobs._on_chunk_resident)
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	for i in range(240): await process_frame
	# `-- --vsync` turns the vertical sync on, as a player has it (set either
	# way: the stored settings may hold it off): the frames over 20 ms are
	# then the ones that missed a 60 Hz refresh.
	var vsync := OS.get_cmdline_user_args().has("--vsync")
	# `-- --stand`: the player stands (is a spike the walk's or the clock's?).
	var stand := OS.get_cmdline_user_args().has("--stand")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	# The settings' frame cap (the screen's refresh rate by default) would bound the reading.
	Engine.max_fps = 0
	print("MEASURE vsync %s, screen %.0f Hz" % ["on" if vsync else "off",DisplayServer.screen_get_refresh_rate()])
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
	world.resident_ms = 0.0
	world.resident_listeners_ms = 0.0
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var phases: Node = FramePhases.new()
	root.add_child(phases)
	# Per frame: [frame, phases, world step, slowest job, resident chunks'
	# tick, their listeners, viewport render cpu, arrived, bodies, jobs].
	var parts: Array[Array] = []
	var residents := world.runtime.residents.size()
	# The creatures of the frame before, to name the ones a frame adds.
	var known := {}
	for node: Node in app.mobs.get_children(): known[node] = true
	var bodies := world.terrain.size()
	while Time.get_ticks_usec()-began<SECONDS*1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now-last)/1000000.0
		last = now
		frames.append(dt*1000.0)
		parts.append([dt*1000.0,phases.frame(),world.last_step_ms,world.last_step_job,world.resident_ms,world.resident_listeners_ms,
			RenderingServer.viewport_get_measured_render_time_cpu(viewport),
			world.runtime.residents.size()-residents,world.terrain.size()-bodies,world.jobs.waiting.size(),_arrivals(app.mobs,known)])
		residents = world.runtime.residents.size()
		bodies = world.terrain.size()
		world.resident_ms = 0.0
		world.resident_listeners_ms = 0.0
		at += dir*(0.0 if stand else SPEED)*dt
		var hit := world.terrain_ray(at.x,at.y)
		player.global_position = Vector3(at.x,hit.position.y if not hit.is_empty() else player.global_position.y,at.y)
		var vitals: PlayerVitalsState = app.session.world.player_vitals(app.session.actor_id)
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
		for job: Dictionary in world.jobs.waiting:
			var coord := ChunkStreamingPlan._coord_from_key(str(job.chunk),ChunkRuntimeCoordinator.WORLD)
			if coord==null: continue
			var centre := Vector2(coord.x*16.0+8.0,coord.y*16.0+8.0)
			if centre.distance_to(at)<=VIEW+8.0: props += 1
		if props>0: prop_frames += 1
		if world.cover.queued_within(at,VIEW)>0: cover_frames += 1
	var order := range(parts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return float(parts[a][0])>float(parts[b][0]))
	for index: int in order.slice(0,WORST):
		var row: Array = parts[index]
		var phase: Dictionary = row[1]
		print("MEASURE worst frame %d of %d, %.1f ms: physics scripts %.1f (chunks becoming resident %.1f, their listeners %.1f), physics server %.1f, process scripts %.1f (world step %.1f, slowest job %s), flush %.1f, render %.1f (viewport cpu %.1f), idle %.1f; %d arrived, bodies %+d, jobs queued %d" % [
			index,parts.size(),row[0],phase[FramePhases.PHYSICS_SCRIPTS],row[4],row[5],phase[FramePhases.PHYSICS_SERVER],phase[FramePhases.PROCESS_SCRIPTS],row[2],str(row[3]),
			phase[FramePhases.FLUSH],phase[FramePhases.RENDER],row[6],phase[FramePhases.IDLE],row[7],row[8],row[9]])
	# What ran in the frames before the worst one (a draw spike follows what
	# was queued earlier): [frame ms, world step ms, slowest job, arrived,
	# bodies, new creatures].
	var before: Array[String] = []
	for index in range(maxi(0,order[0]-BEFORE_WORST),order[0]):
		before.append("[%.1f, %.1f, %s, %d, %d, %s]" % [parts[index][0],parts[index][2],str(parts[index][3]),parts[index][7],parts[index][8],str(parts[index][10])])
	print("MEASURE before the worst: "+", ".join(before))
	# The phases' medians, for the steady cost.
	var steady := PackedStringArray()
	for name: String in FramePhases.PHASES:
		var values: Array = parts.map(func(row: Array) -> float: return float((row[1] as Dictionary)[name]))
		values.sort()
		steady.append("%s %.1f" % [name,values[values.size()/2]])
	print("MEASURE phases, median ms: "+", ".join(steady))
	frames.sort()
	var n := frames.size()
	var over33 := frames.filter(func(ms: float) -> bool: return ms>33.3).size()
	var over20 := frames.filter(func(ms: float) -> bool: return ms>20.0).size()
	print("MEASURE frames: n=%d median=%.1f p95=%.1f p99=%.1f max=%.1f over20ms=%d over33ms=%d" % [n,frames[n/2],frames[int(n*0.95)],frames[int(n*0.99)],frames[n-1],over20,over33])
	print("MEASURE view: frames with unready chunk in view %.1f%% (worst %d points), with jobs pending in view %.1f%%, with cover pending in view %.1f%%" % [100.0*holes/n,worst_holes,100.0*prop_frames/n,100.0*cover_frames/n])
	print("MEASURE world: step_peak %.1f ms parts %s; prop planning peak %.1f ms parts %s; live chunks %d" % [world.step_peak_ms,str(world.peak_parts),world.place_peak_ms,str(world.place_peak_parts),world.terrain.size()])
	print("MEASURE textures: %.0f MB at the end; creature %s" % [_texture_megabytes(),clock.report()])
	quit(0)

## The creatures added to `mobs` since the call before, by their script.
func _arrivals(mobs: Node, known: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for node: Node in mobs.get_children():
		if known.has(node): continue
		known[node] = true
		var script := node.get_script() as Script
		result.append(script.resource_path.get_file().get_basename() if script!=null else node.get_class())
	return result
