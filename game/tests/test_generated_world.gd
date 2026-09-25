extends SceneTree
## One bounded suite; --world-visible adds the real 60-second graphical walk/captures.

var checks := 0
var failures := 0
var captured: Array[String] = []
var seen_chunks: Dictionary = {}
var min_y := 100.0
var max_frame_ms := 0.0
var frame_times: Array[float] = []
var walk_started := 0
var app
var output_dir := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func canonical_numbers(value: Variant) -> Variant:
	# JSON parser returns floats: retype integer fixture fields, keep config metre float.
	if typeof(value)==TYPE_FLOAT: return int(value)
	if typeof(value)==TYPE_ARRAY:
		var rows: Array = []
		for item: Variant in value: rows.append(canonical_numbers(item))
		return rows
	if typeof(value)==TYPE_DICTIONARY:
		var data := {}
		for key: Variant in value: data[key] = canonical_numbers(value[key])
		return data
	return value

func data_checks() -> void:
	var fixtures: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/generated_world_v1.json"))
	var config := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
	for raw: Dictionary in fixtures.cases:
		var gold: Dictionary = canonical_numbers(raw)
		var coord := ChunkCoord.create(gold.coord[0],gold.coord[1])
		var plan := ChunkStreamingPlan.create(config,gold.world,coord,{})
		var ledger := ChunkRequestLedger.bootstrap(plan)
		var envelope := ChunkGenerationRequestEnvelope.create(ledger,WorldSeed.create(gold.seed))
		var batch := WorldGenerationResultBatch.create(envelope)
		check(batch!=null,"Valid result factory "+str(gold.coord))
		if batch==null: continue
		var data: Dictionary = batch.as_data(envelope)
		check(batch.generation_calls==1,"Exactly one generation call")
		check(WorldGenerationResultBatch.exact(data.results[0].chunk,gold.chunk),"Full independent chunk snapshot")
		check(WorldGenerationResultBatch.exact(data.results[0].borders,gold.borders),"Full independent closed borders")
		check(data.results[0].chunk_hash==gold.chunk_hash,"Independent canonical SHA256")
		var restored := batch.chunk_at(0,envelope)
		check(restored!=null and WorldGenerationResultBatch.exact(restored.canonical_data(config),gold.canonical),"Full public typed reconstruction")
		data.results[0].chunk.surfaces[0].elevation_mm += 1
		restored.surfaces[0].elevation_mm += 1
		check(batch.valid(envelope) and batch.generation_calls==1,"Output copies isolated, accessors never regenerate")
		var wrong := ChunkGenerationRequestEnvelope.create(ledger,WorldSeed.create("2"))
		check(not batch.valid(wrong),"Wrong generation binding rejected")
		batch._data.results[0].chunk.surfaces[0].elevation_mm += 1
		check(not batch.valid(envelope) and batch.as_data(envelope).is_empty(),"Private fault injection fails closed")
	# Terrace golden: generator identity and chunk hashes are locked.
	var v2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/generated_world_v5.json"))
	var terraced := TerracedWorldGenerator.create(WorldSeed.create(v2.seed),config)
	check(terraced.identity()==v2.identity and terraced.identity()!=HierarchicalWorldGenerator.create(WorldSeed.create(v2.seed),config).identity(),"Terrace terrain has its own locked identity")
	for case: Dictionary in v2.cases:
		var chunk := terraced.generate(ChunkCoord.create(int(case.coord[0]),int(case.coord[1])))
		check(chunk!=null and chunk.base_hash(config)==case.chunk_hash,"Terrace golden chunk "+str(case.coord))
	var residents := {}
	for x in range(-1,2):
		for y in range(-1,2): residents["overworld/"+str(x)+","+str(y)] = ChunkCoord.create(x,y)
	var empty := ChunkGenerationRequestEnvelope.create(ChunkRequestLedger.bootstrap(ChunkStreamingPlan.create(config,"overworld",ChunkCoord.create(0,0),residents)),WorldSeed.create("1"))
	var zero := WorldGenerationResultBatch.create(empty)
	check(zero!=null and zero.valid(empty) and zero.generation_calls==0 and zero.as_data(empty).results.is_empty(),"Empty envelope does no work")
	check(WorldGenerationResultBatch.create(null)==null and WorldGenerationResultBatch.create(empty,1.0)==null,"Invalid input and float version rejected")
	await runtime_checks()

func runtime_checks() -> void:
	var streaming := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.STREAMING)
	var manager := ChunkManager.new(streaming)
	var runtime := ChunkRuntimeCoordinator.new(manager)
	check(runtime.failed.is_empty(),"Streaming coordinator accepts its profile")
	runtime.update(ChunkCoord.create(0,0))
	check(runtime.jobs.size()>0 and runtime.jobs.size()<=4 and manager.live_count()==runtime.jobs.size(),"Update issues a bounded number of threaded jobs")
	var rows: Array[Dictionary] = []
	var deadline := Time.get_ticks_msec()+5000
	while rows.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
		rows = runtime.collect()
	check(not rows.is_empty() and rows[0].request.chunk_key=="overworld/0,0","Nearest chunk is generated first")
	var direct := TerracedWorldGenerator.create(WorldSeed.create("1"),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)).generate(ChunkCoord.create(0,0))
	check(not rows.is_empty() and rows[0].chunk_hash==direct.base_hash(WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)),"Threaded chunk equals direct deterministic generation")
	check(not runtime.collision_ready("overworld/0,0",999),"Wrong token cannot mark collision")
	var evicted := runtime.update(ChunkCoord.create(10,10))
	check(evicted.has("overworld/0,0") and not manager.can_traverse("overworld/0,0"),"Far recenter evicts and releases old chunks")
	runtime.abort("Injected cancellation")
	check(manager.live_count()==0 and runtime.jobs.is_empty(),"Abort releases all owned lifecycle entries and jobs")

func capture(name: String) -> void:
	if output_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	var path := output_dir+"/"+name+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"Real viewport capture "+name)
	captured.append(path)

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--world-output="): output_dir = arg.trim_prefix("--world-output=")
	var visual := "--world-visible" in OS.get_cmdline_user_args()
	if not output_dir.is_empty(): DirAccess.make_dir_recursive_absolute(output_dir)
	await data_checks()
	app = load("res://scenes/main.tscn").instantiate()
	if app.get_script()==null:
		check(false,"Scene script must load")
		finish()
		return
	root.add_child(app)
	app.begin()
	var deadline := Time.get_ticks_msec()+12000
	while not app.world_ready and Time.get_ticks_msec()<deadline: await physics_frame
	var world: GeneratedWorld = app.world_root
	check(app.world_ready and world.status=="READY","Normal startup releases only after real collider/ray/capsule readiness: "+world.failure)
	if world.status!="READY":
		finish()
		return
	await frames(12)
	check(app.player.is_on_floor(),"Player actually stands on generated collision")
	check(world.chunk_manager.live_count()<=49 and world.runtime.residents.size()>=25,"Active radius resident within capacity")
	check(world.terrain.size()==world.chunk_manager.live_count()-world.runtime.jobs.size(),"Every attached chunk is lifecycle-owned")
	for body: StaticBody3D in world.terrain.values():
		var faces: PackedVector3Array = body.get_meta("faces")
		# Contoured floor: whole triangles covering at least every cell once.
		check(faces.size()>=384 and faces.size()%3==0 and _floor_faces(body)==faces.size(),"Collision floor follows the contoured terrain")
		check(body.get_node("GroundMesh").mesh.get_surface_count()>=1,"Terrace chunk has visible geometry")
	if visual: await capture("01-ready")
	walk_started = Time.get_ticks_msec()
	var duration := 60000 if visual else 8000
	var previous := Time.get_ticks_usec()
	var jump_done := false
	var punch_done := false
	var hit_bound := false
	while Time.get_ticks_msec()-walk_started<duration:
		var elapsed := Time.get_ticks_msec()-walk_started
		var phase := mini(3,int(elapsed/(duration/4.0)))
		var actions := ["move_right","move_down","move_left","move_up"]
		for action: String in actions: Input.action_release(action)
		Input.action_press(actions[phase])
		Input.action_press("sprint")
		if elapsed>duration/3 and not jump_done and app.player.is_on_floor(): jump_done = app.player.start_jump()
		if elapsed>duration*2/3 and not punch_done and app.player.is_on_floor(): punch_done = app.player.start_punch(Vector3(1,0,0))
		await physics_frame
		var now := Time.get_ticks_usec()
		var dt := (now-previous)/1000.0
		previous = now
		frame_times.append(dt)
		max_frame_ms = maxf(max_frame_ms,dt)
		min_y = minf(min_y,app.player.position.y)
		seen_chunks[str(floori(app.player.position.x/16.0))+","+str(floori(app.player.position.z/16.0))] = true
		hit_bound = hit_bound or not world.has_ground(app.player.position)
		if world.status!="READY": break
	for action: String in ["move_right","move_down","move_left","move_up","sprint"]: Input.action_release(action)
	await frames(30)
	check(world.status=="READY" and min_y> -4.0,"Traversal retains real ground without safety fallback")
	check(not hit_bound,"Player never stands on unloaded ground")
	check(world.chunk_manager.live_count()<=49 and world.terrain.size()<=49,"Streaming stays bounded while walking")
	check(seen_chunks.size()>=2,"Movement crosses a generated chunk seam")
	# Punch clips follow later (user decision 2026-09-24): the strike hook fails closed.
	check(jump_done and not punch_done and not app.player.attack_active,"Jump hook usable; strike hook fails closed until punch clips exist")
	check(app.player.is_on_floor(),"Player lands on generated terrain")
	if visual: await capture("02-after-walk")
	var hashes := {}
	for key: String in world.terrain: hashes[key] = world.terrain[key].get_meta("chunk_hash")
	var report := {"status":world.status,"walk_ms":Time.get_ticks_msec()-walk_started,"chunks_seen":seen_chunks.keys(),
		"boundary_stop":hit_bound,"generation_calls":world.runtime.generated,"live_chunks":world.chunk_manager.live_count(),
		"startup_ms":world.ready_msec,"generation_peak_ms":world.runtime.peak_ms,"step_peak_ms":world.step_peak_ms,
		"max_frame_ms":max_frame_ms,"captures":captured}
	frame_times.sort()
	report["p95_frame_ms"] = frame_times[int(frame_times.size()*0.95)] if not frame_times.is_empty() else 0
	if not output_dir.is_empty():
		var file := FileAccess.open(output_dir+"/runtime.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"  "))
	print("GENERATED WORLD EVIDENCE: "+JSON.stringify(report))
	# Failure rollback is a real physical fallback, not a READY result.
	world.fail("Injected collision failure")
	await frames(30)
	check(world.status=="FAILED_FALLBACK" and world.chunk_manager.live_count()==0,"Failure releases owned terrain and manager entries")
	check(app.player.is_on_floor() and world.get_node("BootstrapSurface").visible,"Safe fallback is actual colliding neutral floor")
	app.queue_free()
	await frames(3)
	# Same scene rebuilt after teardown: compare all nine hashes and safe spawn.
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.begin()
	deadline = Time.get_ticks_msec()+12000
	while not app.world_ready and Time.get_ticks_msec()<deadline: await physics_frame
	world = app.world_root
	check(world.status=="READY" and world.terrain.size()>=25,"Revisit returns ready")
	for key: String in hashes:
		if not world.terrain.has(key): continue
		check( world.terrain[key].get_meta("chunk_hash")==hashes[key],"Revisit preserves "+key)
	finish()

func finish() -> void:
	if is_instance_valid(app): app.queue_free()
	await frames(3)
	print("GENERATED WORLD TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## Face count over the quadrant floor shapes (TerrainPresenter.FLOOR_PARTS).
static func _floor_faces(body: Node) -> int:
	var total := 0
	for part in range(TerrainPresenter.FLOOR_PARTS):
		total += (body.get_node(TerrainPresenter.floor_part_name(part)).shape as ConcavePolygonShape3D).get_faces().size()
	return total
