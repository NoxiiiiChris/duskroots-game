extends SceneTree
## Fish cost review (fish performance, review tool, not a test): the real
## game on a developer seed, the player set by the nearest river or brook
## with fish (play_fish_water.gd's search) or at `--at=x,z`, then for
## SAMPLE_TICKS physics ticks the fish's own ticks are taken over and timed
## as the game runs them (SimTiers' slots: a middle fish ticks in its slot
## only): their minds, their bodies' steps split part by part
## (FishSwim.profile: the water read under it, the evasion, the beat, the
## look ahead, the bank's hold, the aim, move_and_slide, the bed after the
## move; the bed rays and surface reads summed wherever they were made),
## and their looks in every drawn frame. The fish are counted by tier, the
## near ones by whether they show in the picture and by their distance. A
## fixed loop before and after (measure_play's yardstick) reads the main
## thread's own speed, so readings of a machine that changes speed compare.
## The frame rate is read with the fish shown and with them hidden and still.
## Usage: Godot --path game --script res://tests/bench_fish.gd -- [--seed=<digits>] [--at=<x>,<z>]
## (`--physics-60`, `--no-fish-cap` and `--no-fish-levers` as in the game).
## Prints the counts and the times: ms per physics tick and per drawn frame,
## µs per fish tick. The times of the fish's own ticks need no picture: with
## `--headless --fixed-fps 30` (or 60 with `--physics-60`) it runs in the
## background, the same fish every run, without the frame rates (a window
## behind others or a sleeping display is slowed down by macOS).

const Play := preload("res://tests/play_fish_water.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const WAIT_MSEC := 180000
## Frames the fish are given to come and settle, then still frames the
## loaded chunks must hold for (the world is whole).
const SETTLE_FRAMES := 600
const STILL_FRAMES := 300
const SAMPLE_TICKS := 300
const RATE_FRAMES := 300
## The near fish counted by their distance from the player (m).
const RINGS_M := [8.0,16.0,24.0]
## measure_play's yardstick: a fixed loop of the main thread.
const YARDSTICK_ROUNDS := 10000
## Laps timed for one lap's own cost, and ticks every fish's reads are timed
## alone in.
const LAP_ROUNDS := 20000
const READ_ROUNDS := 30

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var at := Vector2(NAN,NAN)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
		elif argument.begins_with("--at="):
			var parts := argument.trim_prefix("--at=").split(",")
			if parts.size()==2: at = Vector2(float(parts[0]),float(parts[1]))
	# Headless (no window, in the background) the fish are tiered as in play
	# all the same; there is no picture to read a rate from.
	var drawn := DisplayServer.get_name()!="headless"
	if not drawn: SimTiers.enabled = true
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
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var world: GeneratedWorld = app.world_root
	var stand := Vector3(at.x,0.0,at.y)
	if is_nan(at.x):
		var found := Play._nearest(world,app.player.global_position,PackedStringArray(["river","stream"]))
		if not found.is_empty():
			var anchor := (Vector2(found.cell)+Vector2(0.5,0.5))*world.runtime.generator.cell_metres()
			var bank: Dictionary = world.open_spot_near(anchor.x,anchor.y,Play.BANK_RINGS)
			stand = Vector3(float(bank.get("x",anchor.x)),0.0,float(bank.get("z",anchor.y)))
	if not is_nan(stand.x):
		stand.y = float(world.authority.height(TerrainEdits.column_at(stand.x,stand.z)))*TerrainEdits.STEP_METRES
		await CoverSpot.go(self,app,stand)
	_phase("settle")
	for i in range(SETTLE_FRAMES): await process_frame
	var held_from := Time.get_ticks_msec()
	var count := -1
	var still := 0
	while still<STILL_FRAMES and Time.get_ticks_msec()-held_from<WAIT_MSEC:
		await process_frame
		still = still+1 if world.terrain.size()==count else 0
		count = world.terrain.size()
	var spawner: FishSpawner = app.mobs.fishes
	_phase("rate")
	var shown := await _rate() if drawn else NAN
	# The same fish from here: the cap's turns (a group swapped for a nearer
	# one) wait until the reading is over.
	spawner.set_physics_process(false)
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return FishSpawner.alive(body))
	print("BENCH FISH: %d Hz physics, the player at %s, %d fish in %d chunks (%d waiting groups), %d actors in the world" % [Engine.physics_ticks_per_second,app.player.global_position.snapped(Vector3.ONE*0.1),fish.size(),spawner.chunk_spawns.size(),spawner.waiting.size(),get_nodes_in_group(ActorContact.GROUP).size()])
	var tiers := _count(app,fish)
	var yard_before := _yardstick()
	# Their ticks are taken over from here, as the game runs them.
	for body: Variant in fish:
		(body as Fish).set_physics_process(false)
		(body as Fish).set_process(false)
	# First as they run in play (no split), then split part by part.
	_phase("sample")
	var times: Dictionary = await _sample(fish)
	FishSwim.reset_profile()
	FishSwim.profiling = true
	_phase("split")
	var split: Dictionary = await _sample(fish)
	FishSwim.profiling = false
	var ticked := int(times.ticks)
	var split_ticked := int(split.ticks)
	# What one lap of the split costs itself (subtracted from each part).
	var lap_us := _lap_cost()
	# What one read costs alone, at every fish's place.
	_phase("reads")
	var reads: Dictionary = await _read_costs(world,fish)
	_phase("looks")
	# Their looks in every drawn frame over as long a time.
	var look_us := 0
	var frames := 0
	var looked_from := Time.get_ticks_usec()
	var ticks_from := Engine.get_physics_frames()
	while Engine.get_physics_frames()-ticks_from<SAMPLE_TICKS:
		await process_frame
		frames += 1
		var from := Time.get_ticks_usec()
		for body: Variant in fish:
			if not FishSpawner.alive(body): continue
			var one := body as Fish
			if one.creature_look!=null and one.visual.sprite_frames!=null and one.visual.sprite_frames.has_animation(one.visual.animation): one.creature_look.present(one._look_state)
			if one.look!=null: one.look.present()
		look_us += Time.get_ticks_usec()-from
	var looked_s := float(Time.get_ticks_usec()-looked_from)/1000000.0
	var yard_after := _yardstick()
	var per_tick := func(us: float) -> float: return us/1000.0/float(SAMPLE_TICKS)
	var per_fish := func(us: float, of: int) -> float: return us/float(maxi(of,1))
	print("BENCH FISH: yardstick %.3f ms before, %.3f ms after (the main thread's own speed)" % [yard_before,yard_after])
	print("BENCH FISH: in play %d fish ticks in %d physics ticks (%.1f a tick); mind %.3f ms per tick (%.1f us per fish tick), body %.3f ms per tick (%.1f us per fish tick)" % [ticked,SAMPLE_TICKS,float(ticked)/float(SAMPLE_TICKS),per_tick.call(times.mind),per_fish.call(times.mind,ticked),per_tick.call(times.swim),per_fish.call(times.swim,ticked)])
	print("BENCH FISH: fish ticks by the physics ticks they stand for %s (in the split %s); frozen fish ticked %d times" % [times.spans,split.spans,int(times.frozen)+int(split.frozen)])
	# The run ran the fish as the game does (Codex 2026-10-28): no frozen
	# fish ticked, every tick stood for one to MIDDLE_EVERY physics ticks,
	# and middle fish ticked their middle ticks.
	var faults := _faults(times,tiers)+_faults(split,tiers)
	if not faults.is_empty(): print("BENCH FISH: CHECK FAILED, the readings are not the game's: %s" % "; ".join(faults))
	# The split: each part less its own lap's cost (lap_us), per fish tick.
	var profile: Dictionary = FishSwim.profile
	var laps: Dictionary = FishSwim.laps
	var summed := 0.0
	var lines := []
	for part: StringName in [&"here",&"evade",&"loops",&"ahead",&"keep_in",&"aim",&"move_and_slide",&"after",&"snap",&"jump"]:
		if not profile.has(part): continue
		var own := maxf(0.0,float(profile[part])-lap_us*float(laps[part]))
		summed += own
		lines.append("%s %.1f us (%d)" % [part,per_fish.call(own,split_ticked),int(laps[part])])
	print("BENCH FISH: split %d fish ticks, one lap %.2f us taken off each part; body %.1f us per fish tick with the laps, %.1f without them: %s" % [split_ticked,lap_us,per_fish.call(float(split.swim),split_ticked),per_fish.call(summed,split_ticked),", ".join(lines)])
	print("BENCH FISH: reads per fish tick: %.2f bed rays (%.2f us each alone), %.2f surface reads (%.2f us each alone: water level %.2f, lava %.2f)" % [float(FishSwim.bed_rays)/float(maxi(split_ticked,1)),reads.ray,float(FishSwim.surface_reads)/float(maxi(split_ticked,1)),reads.water+reads.lava,reads.water,reads.lava])
	print("BENCH FISH: evasion: %.1f bodies scanned per fish tick, %.2f of them within its reach" % [float(FishSwim.evade_bodies)/float(maxi(int(laps.get(&"evade",0)),1)),float(FishSwim.evade_near)/float(maxi(int(laps.get(&"evade",0)),1))])
	print("BENCH FISH: looks %.3f ms per drawn frame (%d frames in %.1f s)" % [float(look_us)/1000.0/float(maxi(frames,1)),frames,looked_s])
	print("BENCH FISH: a second: fish mind and body %.1f ms (%d ticks), looks %.1f ms (%.0f frames)" % [per_tick.call(float(times.mind+times.swim))*float(Engine.physics_ticks_per_second),Engine.physics_ticks_per_second,float(look_us)/1000.0/looked_s,float(frames)/looked_s])
	for body: Variant in fish:
		if FishSpawner.alive(body):
			(body as Fish).set_physics_process(true)
			(body as Fish).set_process(true)
	spawner.set_physics_process(true)
	spawner.visible = false
	spawner.process_mode = Node.PROCESS_MODE_DISABLED
	if drawn:
		var hidden := await _rate()
		print("BENCH FISH: %.1f fps with the fish, %.1f fps with them hidden and still" % [shown,hidden])
	quit(0 if faults.is_empty() else 1)

## What in `sampled` the game would not have done with fish in `tiers`
## (_count's): frozen fish ticked, a tick standing for more than
## MIDDLE_EVERY physics ticks, middle fish without a middle tick.
func _faults(sampled: Dictionary, tiers: Array) -> Array[String]:
	var faults: Array[String] = []
	if int(sampled.frozen)>0: faults.append("%d ticks of frozen fish" % int(sampled.frozen))
	for span: int in sampled.spans:
		if span<1 or span>SimTiers.MIDDLE_EVERY: faults.append("%d ticks standing for %d" % [int(sampled.spans[span]),span])
	if int(tiers[SimTiers.Tier.MIDDLE])>0 and int(sampled.spans.get(SimTiers.MIDDLE_EVERY,0))==0: faults.append("no middle tick of %d middle fish" % int(tiers[SimTiers.Tier.MIDDLE]))
	return faults

## The fish by tier; the near ones by whether they show in the picture, by
## their distance and why they are near. Returns the counts by tier (near,
## middle, frozen, unplaced).
func _count(app: Node, fish: Array) -> Array:
	var tiers := [0,0,0,0]
	var near_shown := 0
	var near_hidden := 0
	var full := 0
	var rings := []
	rings.resize(RINGS_M.size())
	rings.fill(0)
	var hidden_rings := rings.duplicate()
	var camera := app.get_viewport().get_camera_3d()
	var player: Vector3 = app.player.global_position
	for body: Variant in fish:
		var one := body as Fish
		var placed: SimTiers.Placement = one.sim_tier
		var tier := placed.tier if placed!=null else SimTiers.Tier.NEAR
		tiers[tier if placed!=null else 3] += 1
		if tier!=SimTiers.Tier.NEAR: continue
		var shows := camera!=null and SimTiers.on_screen(camera,one.global_position,one.head if one.head>0.0 else SimTiers.DEFAULT_HEAD_M)
		if shows: near_shown += 1
		else: near_hidden += 1
		if SimTiers.full_rate(one,{}): full += 1
		var far := Vector2(one.global_position.x-player.x,one.global_position.z-player.z).length()
		for index in range(RINGS_M.size()):
			if far<=float(RINGS_M[index]):
				rings[index] += 1
				if not shows: hidden_rings[index] += 1
				break
	print("BENCH FISH: tiers %d near, %d middle, %d frozen, %d unplaced (full rate)" % [tiers[0],tiers[1],tiers[2],tiers[3]])
	print("BENCH FISH: near %d in the picture, %d outside it; %d at full rate for their kind (a leap or a snap)" % [near_shown,near_hidden,full])
	var lines := []
	for index in range(RINGS_M.size()): lines.append("%d within %.0f m (%d of them outside the picture)" % [rings[index],float(RINGS_M[index]),hidden_rings[index]])
	print("BENCH FISH: near by distance (each ring past the one before): %s" % ", ".join(lines))
	return tiers

## Calls `each` in every physics tick after SimTiers has placed the
## creatures (its priority runs first; physics_frame comes before both,
## Codex 2026-10-28), then says so.
class AfterTiers extends Node:
	signal ticked
	var each: Callable
	func _physics_process(delta: float) -> void:
		each.call(delta)
		ticked.emit()

## SAMPLE_TICKS physics ticks of the fish run by hand as the game runs them
## (SimTiers' slots, after its placing); {mind, swim: µs, ticks: fish
## ticks, spans: ticks by the ticks they stand for, frozen: ticks of frozen
## fish (none)}.
func _sample(fish: Array) -> Dictionary:
	var sampled := {"mind":0,"swim":0,"ticks":0,"spans":{},"frozen":0}
	var after := AfterTiers.new()
	after.process_physics_priority = SimTiers.PRIORITY+1
	after.each = func(delta: float) -> void:
		for body: Variant in fish:
			if not FishSpawner.alive(body): continue
			var one := body as Fish
			var span := SimTiers.step(one,delta)
			if span<=0.0: continue
			sampled.ticks += 1
			var count := roundi(span/delta)
			sampled.spans[count] = int(sampled.spans.get(count,0))+1
			if one.sim_tier!=null and one.sim_tier.tier==SimTiers.Tier.FROZEN: sampled.frozen += 1
			var from := Time.get_ticks_usec()
			if one.mind!=null: one.mind.think(span)
			var mid := Time.get_ticks_usec()
			one.swim.step(span)
			sampled.mind += mid-from
			sampled.swim += Time.get_ticks_usec()-mid
	root.add_child(after)
	for tick in range(SAMPLE_TICKS): await after.ticked
	after.queue_free()
	return sampled

## What one FishSwim.lap costs itself (µs), over LAP_ROUNDS laps.
func _lap_cost() -> float:
	var from := Time.get_ticks_usec()
	var at := from
	for index in range(LAP_ROUNDS): at = FishSwim.lap(&"calibration",at)
	var cost := float(Time.get_ticks_usec()-from)/float(LAP_ROUNDS)
	FishSwim.profile.erase(&"calibration")
	FishSwim.laps.erase(&"calibration")
	return cost

## What a fish's reads cost alone at every fish's place (µs each): the
## water model's level, its lava, the bed ray.
func _read_costs(world: GeneratedWorld, fish: Array) -> Dictionary:
	var costs := {"water":0.0,"lava":0.0,"ray":0.0}
	var count := 0
	for round_index in range(READ_ROUNDS):
		await physics_frame
		for body: Variant in fish:
			if not FishSpawner.alive(body): continue
			var one := body as Fish
			var at := one.global_position
			var t0 := Time.get_ticks_usec()
			var level := world.water_level_at(at)
			var t1 := Time.get_ticks_usec()
			world.lava_at(at)
			var t2 := Time.get_ticks_usec()
			var top := level if not is_nan(level) else at.y
			one.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,top,at.z),Vector3(at.x,top-FishSwim.BED_DEPTH,at.z),FishSwim.BED_MASK,[one.get_rid()]))
			costs.water += t1-t0
			costs.lava += t2-t1
			costs.ray += Time.get_ticks_usec()-t2
			count += 1
	for key: String in costs: costs[key] = float(costs[key])/float(maxi(count,1))
	return costs

## Notes that the reading reaches `phase`: when, at which physics tick and
## drawn frame (a reading that stalls shows where).
func _phase(phase: String) -> void:
	print("BENCH FISH: phase %s at %s, physics tick %d, frame %d" % [phase,Time.get_time_string_from_system(),Engine.get_physics_frames(),Engine.get_process_frames()])

## The mean frame rate over RATE_FRAMES frames.
func _rate() -> float:
	var from := Time.get_ticks_usec()
	for i in range(RATE_FRAMES): await process_frame
	return float(RATE_FRAMES)/(float(Time.get_ticks_usec()-from)/1000000.0)

func _yardstick() -> float:
	var began := Time.get_ticks_usec()
	var x := 12345
	for index in range(YARDSTICK_ROUNDS):
		x = (x*1103515245+12345)&0x7fffffff
	return (Time.get_ticks_usec()-began)/1000.0
