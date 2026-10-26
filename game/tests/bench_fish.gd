extends SceneTree
## Fish cost review (fish performance, review tool, not a test): the real
## game on a developer seed, the player set by the nearest river or brook
## with fish (play_fish_water.gd's search), then for SAMPLE_FRAMES frames the
## fish's own ticks are taken over and timed part by part (their minds,
## their bodies' steps, their looks), and the frame rate is read with the
## fish shown and with them hidden and still.
## Usage: Godot --path game --script res://tests/bench_fish.gd -- [--seed=<digits>]
## Prints the counts and the times (ms per frame, summed over the fish).

const Play := preload("res://tests/play_fish_water.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const WAIT_MSEC := 180000
## Frames the fish are given to come and settle, timed, and read for the rate.
const SETTLE_FRAMES := 600
const SAMPLE_FRAMES := 600
const RATE_FRAMES := 300
const PART_FRAMES := 120

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC: await process_frame
	if not app.world_ready:
		print("BENCH FISH: the world did not get ready")
		quit(1)
		return
	app.begin()
	var world: GeneratedWorld = app.world_root
	var found := Play._nearest(world,app.player.global_position,PackedStringArray(["river","stream"]))
	if not found.is_empty():
		var anchor := (Vector2(found.cell)+Vector2(0.5,0.5))*world.runtime.generator.cell_metres()
		var bank: Dictionary = world.open_spot_near(anchor.x,anchor.y,Play.BANK_RINGS)
		var stand := Vector3(float(bank.get("x",anchor.x)),0.0,float(bank.get("z",anchor.y)))
		stand.y = float(world.authority.height(TerrainEdits.column_at(stand.x,stand.z)))*TerrainEdits.STEP_METRES
		await CoverSpot.go(self,app,stand)
	for i in range(SETTLE_FRAMES): await process_frame
	var spawner: FishSpawner = app.mobs.fishes
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return is_instance_valid(body))
	print("BENCH FISH: %d fish in %d chunks, %d actors in the world" % [fish.size(),spawner.chunk_spawns.size(),get_nodes_in_group(ActorContact.GROUP).size()])
	var shown := await _rate()
	# Their ticks are timed by hand from here: minds, bodies, looks.
	for body: Variant in fish:
		(body as Fish).set_physics_process(false)
		(body as Fish).set_process(false)
	var times := {"mind":0,"swim":0,"look":0}
	for frame in range(SAMPLE_FRAMES):
		await physics_frame
		var delta := 1.0/float(Engine.physics_ticks_per_second)
		for body: Variant in fish:
			if not is_instance_valid(body): continue
			var one := body as Fish
			var from := Time.get_ticks_usec()
			if one.mind!=null: one.mind.think(delta)
			var mid := Time.get_ticks_usec()
			one.swim.step(delta)
			var end := Time.get_ticks_usec()
			if one.look!=null: one.look.present()
			times.mind += mid-from
			times.swim += end-mid
			times.look += Time.get_ticks_usec()-end
	for part: String in times: print("BENCH FISH: %s %.3f ms per frame" % [part,float(times[part])/1000.0/float(SAMPLE_FRAMES)])
	# The body's parts, each over every fish once a frame.
	var parts := {"water_level":0,"lava":0,"bed_ray":0,"column":0,"move_and_slide":0,"evade":0}
	for frame in range(PART_FRAMES):
		await physics_frame
		for body: Variant in fish:
			if not is_instance_valid(body): continue
			var one := body as Fish
			var at := one.global_position
			var t0 := Time.get_ticks_usec()
			var surface := world.water_level_at(at)
			var t1 := Time.get_ticks_usec()
			world.lava_at(at)
			var t2 := Time.get_ticks_usec()
			var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x,surface if not is_nan(surface) else at.y,at.z),Vector3(at.x,at.y-FishSwim.BED_DEPTH,at.z),FishSwim.BED_MASK,[one.get_rid()])
			one.get_world_3d().direct_space_state.intersect_ray(ray)
			var t3 := Time.get_ticks_usec()
			var water := one.swim.column(at)
			var t4 := Time.get_ticks_usec()
			one.velocity = Vector3.ZERO
			one.move_and_slide()
			var t5 := Time.get_ticks_usec()
			one.swim._evade(at,water)
			var t6 := Time.get_ticks_usec()
			parts.water_level += t1-t0
			parts.lava += t2-t1
			parts.bed_ray += t3-t2
			parts.column += t4-t3
			parts.move_and_slide += t5-t4
			parts.evade += t6-t5
	for part: String in parts: print("BENCH FISH: body part %s %.3f ms per frame" % [part,float(parts[part])/1000.0/float(PART_FRAMES)])
	spawner.visible = false
	spawner.process_mode = Node.PROCESS_MODE_DISABLED
	var hidden := await _rate()
	print("BENCH FISH: %.1f fps with the fish, %.1f fps with them hidden and still" % [shown,hidden])
	quit(0)

## The mean frame rate over RATE_FRAMES frames.
func _rate() -> float:
	var from := Time.get_ticks_usec()
	for i in range(RATE_FRAMES): await process_frame
	return float(RATE_FRAMES)/(float(Time.get_ticks_usec()-from)/1000000.0)
