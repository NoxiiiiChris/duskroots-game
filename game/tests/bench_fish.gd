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
## (`--physics-60`, `--no-fish-cap`, `--no-fish-levers` and `--fish-native`
## as in the game). `--fish-native-ab` gives every fish the native swim
## prototype (FishNative; its library built) and first times AB_PAIRS pairs
## of FishSwim's GDScript step against the native one in this one run, the
## order swapped each pair (performance.md §10: this machine changes its
## speed between runs); `--reads-ab` alike the fish's reads as before
## (FishSwim.lean_reads and ChunkRuntimeCoordinator.memo off) against the
## lean ones. `--node-split` reads only where the fish's nodes
## cost (fish-manager.md package 1): the frame time with the fish shown and
## swimming, hidden and swimming, hidden and still, in turn SPLIT_ROUNDS
## times, then with them gone (drawing, scripts with their nodes' calls, the
## nodes' presence); headless every frame is one physics tick and nothing
## is drawn. `--node-costs` reads only what a fish's node costs its tick
## (fish-manager.md, before package 3): each kind of call a swim step makes
## on its body and its sprite, timed on every fish, against the same on a
## plain object's members. `--read-costs` reads what a fish's reads are made
## of (the water level, the lava check, the bed ray, each part timed alone
## at every fish's place).
## `--path-ab` (package 7) swims the same groups as nodes and as bodies in one
## run, in turn, the order swapped each pair (this machine changes its speed
## between runs): the frame with them swimming, their scripts by hand, the frame
## with them still and gone, per block, and each pair's data over node.
## On the data path, and on the node path with `--fish-nodes` (`--node-costs`
## and `--slide-costs` read a node's calls, node path only).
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
## The native swim's A/B: its switch, its pairs, the parts its core
## computes and the parts both sides run alike (the yardstick), the calls
## timed for what one more call costs (its GDScript side runs FishSwim's
## step through one).
const AB_SWITCH := "--fish-native-ab"
const READS_AB_SWITCH := "--reads-ab"
## The parts the lean reads touch (they hold the reads) and those they do not.
const READ_PARTS: Array[StringName] = [&"here",&"ahead",&"keep_in",&"after"]
const NO_READ_PARTS: Array[StringName] = [&"evade",&"loops",&"aim",&"move_and_slide"]
const AB_PAIRS := 3
const TOUCHED: Array[StringName] = [&"evade",&"ahead",&"keep_in",&"aim"]
const UNTOUCHED: Array[StringName] = [&"here",&"loops",&"move_and_slide",&"after"]
const CALL_ROUNDS := 200000
const NOT_NATIVE := "not every fish swims with the native parts"
## The node split: its switch, its rounds, the frames read per state and the
## frames each state is given first.
## The paths' A/B: its switch and its pairs.
const PATH_SWITCH := "--path-ab"
const PATH_PAIRS := 6
const SPLIT_SWITCH := "--node-split"
## The node costs: their switch and the rounds over every fish.
const COSTS_SWITCH := "--node-costs"
const COST_ROUNDS := 200
const READS_SWITCH := "--read-costs"
## The slide's costs (fish-manager.md package 3): a fish's move_and_slide
## against a motion test of a body made in the physics server (no node).
const SLIDE_SWITCH := "--slide-costs"
const SPLIT_ROUNDS := 3
const SPLIT_FRAMES := 300
const SPLIT_SETTLE := 30
const SHOWN := "shown"
const HIDDEN := "hidden"
const STILL := "still"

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
	var ab := AB_SWITCH in OS.get_cmdline_user_args()
	if ab: FishNative.wanted = true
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
	if PATH_SWITCH in OS.get_cmdline_user_args():
		_phase("path ab")
		quit(0 if await _path_ab(spawner) else 1)
		return
	if SPLIT_SWITCH in OS.get_cmdline_user_args():
		_phase("node split")
		await _node_split(app,spawner)
		quit(0)
		return
	if (COSTS_SWITCH in OS.get_cmdline_user_args() or SLIDE_SWITCH in OS.get_cmdline_user_args()) and FishSpawner.data_path:
		print("BENCH FISH: CHECK FAILED, %s and %s read a fish's node: run with %s" % [COSTS_SWITCH,SLIDE_SWITCH,FishSpawner.NODE_SWITCH])
		quit(1)
		return
	if COSTS_SWITCH in OS.get_cmdline_user_args():
		_phase("node costs")
		quit(0 if await _node_costs(spawner) else 1)
		return
	if READS_SWITCH in OS.get_cmdline_user_args():
		_phase("read costs")
		quit(0 if await _read_parts(world,spawner) else 1)
		return
	if SLIDE_SWITCH in OS.get_cmdline_user_args():
		_phase("slide costs")
		quit(0 if await _slide_costs(spawner) else 1)
		return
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
	_own_ticks(fish,spawner,false)
	var ab_faults: Array[String] = []
	if ab:
		_phase("ab")
		ab_faults = await _ab(fish,tiers)
		if ab_faults.size()==1 and ab_faults[0]==NOT_NATIVE:
			quit(1)
			return
	if READS_AB_SWITCH in OS.get_cmdline_user_args():
		_phase("reads ab")
		ab_faults.append_array(await _pairs(fish,tiers,"reads as before","lean reads",READ_PARTS,NO_READ_PARTS,func(on: bool) -> void:
			FishSwim.lean_reads = on
			ChunkRuntimeCoordinator.memo = on))
		FishSwim.lean_reads = true
		ChunkRuntimeCoordinator.memo = true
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
			if body is Fish and body.creature_look!=null and body.visual.sprite_frames!=null and body.visual.sprite_frames.has_animation(body.visual.animation): body.creature_look.present(body._look_state)
			var looks: FishLook = FishSpawner.body_of(body).look
			if looks!=null: looks.present(get_root().get_process_delta_time())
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
	var faults := _faults(times,tiers)+_faults(split,tiers)+ab_faults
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
	_own_ticks(fish,spawner,true)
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

## The fish's own ticks off or on: each node's, or the keeper's for its bodies.
func _own_ticks(fish: Array, spawner: FishSpawner, on: bool) -> void:
	if is_instance_valid(spawner._bodies): spawner._bodies.set_physics_process(on)
	for body: Variant in fish:
		if body is Fish and FishSpawner.alive(body):
			body.set_physics_process(on)
			body.set_process(on)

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
	for one: Variant in fish:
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
			var one: Variant = body
			var held := FishSpawner.body_of(body)
			var span := SimTiers.step(one,delta)
			if span<=0.0: continue
			sampled.ticks += 1
			var count := roundi(span/delta)
			sampled.spans[count] = int(sampled.spans.get(count,0))+1
			if one.sim_tier!=null and one.sim_tier.tier==SimTiers.Tier.FROZEN: sampled.frozen += 1
			# The node path's sync with its body (Fish.tick's) is left out of the times.
			if one is Fish: one._take_place()
			var from := Time.get_ticks_usec()
			if held.mind!=null: held.mind.think(span)
			var mid := Time.get_ticks_usec()
			held.swim.step(span)
			sampled.mind += mid-from
			sampled.swim += Time.get_ticks_usec()-mid
			if one is Fish: one._give_place()
			else: held.follow()
	root.add_child(after)
	for tick in range(SAMPLE_TICKS): await after.ticked
	after.queue_free()
	return sampled

## The A/B of the native swim in this run (--fish-native-ab): AB_PAIRS
## pairs of a sample and a split each, FishSwim's GDScript step and the
## native one in turn (the native swim's switch `on` set for the block, the
## order swapped every pair so a drift of the machine's speed falls on
## both). Prints each block and, per pair, native over GDScript: the body,
## the parts the core computes and the parts both run alike. Returns the
## blocks' faults ([NOT_NATIVE] when the fish do not all swim natively).
func _ab(fish: Array, tiers: Array) -> Array[String]:
	var native := FishNative.native_swim()
	var natives := fish.filter(func(body: Variant) -> bool: return native!=null and FishSpawner.body_of(body).swim.get_script()==native).size()
	print("BENCH FISH AB: %d of %d fish swim with the native parts" % [natives,fish.size()])
	if native==null or natives!=fish.size():
		print("BENCH FISH: CHECK FAILED, %s (build: tools/native/build_fish_native.py)" % NOT_NATIVE)
		return [NOT_NATIVE]
	var faults := await _pairs(fish,tiers,"gdscript","native",TOUCHED,UNTOUCHED,func(on: bool) -> void: native.set("on",on))
	if not bool(native.get("on")): faults.append("the native swim's switch did not take")
	print("BENCH FISH AB: one more GDScript call costs %.3f us (the GDScript side's step runs through one)" % _call_cost())
	return faults

## AB_PAIRS pairs in this run of a sample and a split each, `toggle` called
## with false (`off`) and true (`on`) in turn, the order swapped every pair
## (a drift of the machine's speed falls on both). Prints each block and per
## pair on over off: the body, the parts `touched` and the parts `alike`.
## Returns the blocks' faults; leaves `toggle` on.
func _pairs(fish: Array, tiers: Array, off: String, on_label: String, touched: Array[StringName], alike: Array[StringName], toggle: Callable) -> Array[String]:
	var lap_us := _lap_cost()
	var faults: Array[String] = []
	var blocks := {false:[],true:[]}
	for pair in range(AB_PAIRS):
		for on: bool in ([false,true] if pair%2==0 else [true,false]):
			toggle.call(on)
			var times: Dictionary = await _sample(fish)
			FishSwim.reset_profile()
			FishSwim.profiling = true
			var split: Dictionary = await _sample(fish)
			FishSwim.profiling = false
			faults.append_array(_faults(times,tiers)+_faults(split,tiers))
			var parts := _parts(lap_us,int(split.ticks))
			var body := float(times.swim)/float(maxi(int(times.ticks),1))
			blocks[on].append({"body":body,"parts":parts})
			var lines := []
			for part: StringName in parts: lines.append("%s %.2f" % [part,float(parts[part])])
			print("BENCH FISH AB: pair %d %s: body %.2f us per fish tick (mind %.2f, %d fish ticks); split (us per fish tick, %d): %s" % [pair+1,on_label if on else off,body,float(times.mind)/float(maxi(int(times.ticks),1)),int(times.ticks),int(split.ticks),", ".join(lines)])
	toggle.call(true)
	var ratios := []
	for pair in range(AB_PAIRS):
		var before: Dictionary = blocks[false][pair]
		var after: Dictionary = blocks[true][pair]
		ratios.append("pair %d: body %.3f, touched parts %.3f, parts alike %.3f" % [pair+1,float(after.body)/maxf(float(before.body),0.001),_sum(after.parts,touched)/maxf(_sum(before.parts,touched),0.001),_sum(after.parts,alike)/maxf(_sum(before.parts,alike),0.001)])
	print("BENCH FISH AB: %s over %s (touched parts %s, parts alike %s): %s" % [on_label,off,touched,alike,"; ".join(ratios)])
	return faults

## Where the fish's nodes cost (--node-split): the mean frame time with
## the fish shown and swimming, hidden and swimming, hidden and still, in
## turn (the order reversed every round), then with them gone; prints each
## reading, the medians and their differences.
func _node_split(app: Node, spawner: FishSpawner) -> void:
	spawner.set_physics_process(false)
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return FishSpawner.alive(body))
	var flocked := fish.filter(func(body: Variant) -> bool: return FishSpawner.body_of(body).flock!=null).size()
	print("BENCH FISH SPLIT: %d fish (%d drawn by the flock), %d Hz physics, %s" % [fish.size(),flocked,Engine.physics_ticks_per_second,"drawn" if DisplayServer.get_name()!="headless" else "headless"])
	_count(app,fish)
	var yard_before := _yardstick()
	var times := {SHOWN:[],HIDDEN:[],STILL:[]}
	for round_index in range(SPLIT_ROUNDS):
		var order: Array = [SHOWN,HIDDEN,STILL] if round_index%2==0 else [STILL,HIDDEN,SHOWN]
		for state: String in order:
			_split_state(fish,spawner,state)
			for frame in range(SPLIT_SETTLE): await process_frame
			var ms := await _frame_ms()
			(times[state] as Array).append(ms)
			print("BENCH FISH SPLIT: round %d %s %.3f ms a frame" % [round_index+1,state,ms])
	_split_state(fish,spawner,STILL)
	for body: Variant in fish:
		if FishSpawner.alive(body): spawner._remove(body)
	for frame in range(SPLIT_SETTLE): await process_frame
	var gone := await _frame_ms()
	var yard_after := _yardstick()
	var median := func(values: Array) -> float:
		var sorted := values.duplicate()
		sorted.sort()
		return float(sorted[sorted.size()/2])
	var shown: float = median.call(times[SHOWN])
	var hidden: float = median.call(times[HIDDEN])
	var still: float = median.call(times[STILL])
	print("BENCH FISH SPLIT: medians shown %.3f, hidden %.3f, still %.3f, gone %.3f ms a frame; yardstick %.3f / %.3f ms" % [shown,hidden,still,gone,yard_before,yard_after])
	print("BENCH FISH SPLIT: drawing %.3f, scripts with their nodes' calls %.3f, the nodes' presence %.3f ms a frame" % [shown-hidden,hidden-still,still-gone])

## The same groups as nodes and as bodies in one run (--path-ab): PATH_PAIRS
## pairs, the order swapped every pair. Each block brings them anew, reads the
## frame with them swimming, their mind and body by hand, the frame with them
## still, and the frame with them gone (the rest of the game: taken off, a drift
## of the machine's speed falls on both sides). False without fish here.
func _path_ab(spawner: FishSpawner) -> bool:
	# As measure_play: a covered window stops drawing.
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	spawner.set_physics_process(false)
	var planned := spawner._planned.duplicate()
	var waiting := spawner.waiting.duplicate()
	if planned.is_empty():
		print("BENCH FISH PATH: CHECK FAILED, no fish swims here (--at=)")
		return false
	var blocks := {true:[],false:[]}
	for pair in range(PATH_PAIRS):
		for data: bool in ([true,false] if pair%2==0 else [false,true]):
			var block: Dictionary = await _path_block(spawner,planned,waiting,data)
			# A covered window or a locked screen draws nothing: its frames say nothing.
			if DisplayServer.get_name()!="headless" and int(block.drawn)<SPLIT_FRAMES/2:
				print("BENCH FISH PATH: CHECK FAILED, a block drew too few frames, %d of %d (the window now: mode %d, focused %s, can draw %s; covered, minimized, on another space or the screen locked)" % [int(block.drawn),SPLIT_FRAMES,root.mode,str(root.has_focus()),str(DisplayServer.window_can_draw())])
				return false
			(blocks[data] as Array).append(block)
			print("BENCH FISH PATH: pair %d %s: %d fish, swimming %.3f, still %.3f, gone %.3f ms a frame; by hand mind %.3f, body %.3f ms a tick (%.1f fish ticks a tick); yardstick %.3f" % [pair+1,"data" if data else "node",int(block.fish),block.swimming,block.still,block.gone,block.mind,block.swim,block.ticks,block.yard])
	# All frozen (nothing ticked): no reading, not a gain.
	if (blocks[true]+blocks[false]).any(func(block: Dictionary) -> bool: return float(block.ticks)<=0.0):
		print("BENCH FISH PATH: CHECK FAILED, a block ran no fish tick")
		return false
	var over := func(key: Callable) -> String:
		var lines := []
		for pair in range(PATH_PAIRS): lines.append("%.3f" % (float(key.call(blocks[true][pair]))/maxf(float(key.call(blocks[false][pair])),0.001)))
		return ", ".join(lines)
	print("BENCH FISH PATH: data over node, the fish's whole frame (swimming less gone): %s" % over.call(func(block: Dictionary) -> float: return float(block.swimming)-float(block.gone)))
	print("BENCH FISH PATH: data over node, what they cost still (still less gone): %s" % over.call(func(block: Dictionary) -> float: return float(block.still)-float(block.gone)))
	print("BENCH FISH PATH: data over node, mind and body by hand per fish tick: %s" % over.call(func(block: Dictionary) -> float: return (float(block.mind)+float(block.swim))/maxf(float(block.ticks),0.001)))
	return true

## One block of _path_ab: the groups of `planned` (and `waiting`) brought anew
## on the path `data`, read as its notes say.
func _path_block(spawner: FishSpawner, planned: Dictionary, waiting: Dictionary, data: bool) -> Dictionary:
	spawner.clear()
	await process_frame
	FishSpawner.data_path = data
	for id: String in planned: spawner.spawn_group(str(planned[id][0]),planned[id][1])
	spawner.waiting = waiting.duplicate()
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return FishSpawner.alive(body))
	var yard := _yardstick()
	for frame in range(SPLIT_SETTLE): await process_frame
	var drawn_from := Engine.get_frames_drawn()
	var swimming := await _frame_ms()
	var drawn_least := Engine.get_frames_drawn()-drawn_from
	_own_ticks(fish,spawner,false)
	var times: Dictionary = await _sample(fish)
	for frame in range(SPLIT_SETTLE): await process_frame
	drawn_from = Engine.get_frames_drawn()
	var still := await _frame_ms()
	drawn_least = mini(drawn_least,Engine.get_frames_drawn()-drawn_from)
	_own_ticks(fish,spawner,true)
	spawner.clear()
	for frame in range(SPLIT_SETTLE): await process_frame
	drawn_from = Engine.get_frames_drawn()
	var gone := await _frame_ms()
	drawn_least = mini(drawn_least,Engine.get_frames_drawn()-drawn_from)
	return {"drawn":drawn_least,"fish":fish.size(),"swimming":swimming,"still":still,"gone":gone,"mind":float(times.mind)/1000.0/float(SAMPLE_TICKS),"swim":float(times.swim)/1000.0/float(SAMPLE_TICKS),
		"ticks":float(times.ticks)/float(SAMPLE_TICKS),"yard":yard}

## A fish's place and velocity as a plain object holds them (the yardstick
## of the node costs).
class Plain:
	var position := Vector3.ZERO
	var velocity := Vector3.ZERO
	var frame := 0
	var animation := &""

## What a fish's node costs its tick (--node-costs): µs a call, over
## COST_ROUNDS rounds of every fish, held still (their ticks off), each kind
## of call a swim step makes on its body and sprite (FishSwim.step,
## Fish.show_pose, Creature.slide), and the same on a plain object. False
## without a fish at the place.
func _node_costs(spawner: FishSpawner) -> bool:
	spawner.set_physics_process(false)
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return FishSpawner.alive(body))
	if fish.is_empty():
		print("BENCH FISH: CHECK FAILED, no fish swims here (--at=)")
		return false
	for body: Variant in fish:
		(body as Fish).set_physics_process(false)
		(body as Fish).set_process(false)
	await physics_frame
	var plain := Plain.new()
	var calls := fish.size()*COST_ROUNDS
	var costs := {}
	var timed := func(label: String, each: Callable) -> void:
		var from := Time.get_ticks_usec()
		for round_index in range(COST_ROUNDS):
			for body: Variant in fish: each.call(body)
		costs[label] = float(Time.get_ticks_usec()-from)/float(calls)
	var empty := func(_body: Variant) -> void: pass
	timed.call("an empty call (the loop)",empty)
	timed.call("global_position get",func(body: Variant) -> void: var _at: Vector3 = (body as Fish).global_position)
	timed.call("global_position set",func(body: Variant) -> void:
		var one := body as Fish
		one.global_position = one.global_position)
	timed.call("velocity get and set",func(body: Variant) -> void:
		var one := body as Fish
		one.velocity = one.velocity)
	timed.call("world space and rid (a ray's)",func(body: Variant) -> void:
		var one := body as Fish
		var _space := one.get_world_3d().direct_space_state
		var _rid := one.get_rid())
	timed.call("show_pose (same pose)",func(body: Variant) -> void:
		var one := body as Fish
		one.show_pose(one.shown_clip(),one.visual.frame))
	timed.call("move_and_slide (still)",func(body: Variant) -> void:
		var one := body as Fish
		one.velocity = Vector3.ZERO
		one.move_and_slide())
	timed.call("plain: place get and set",func(_body: Variant) -> void: plain.position = plain.position)
	timed.call("plain: velocity get and set",func(_body: Variant) -> void: plain.velocity = plain.velocity)
	timed.call("plain: pose (same)",func(_body: Variant) -> void:
		if plain.animation!=&"swim_east": plain.animation = &"swim_east"
		plain.frame = plain.frame)
	var empty_us: float = costs["an empty call (the loop)"]
	var lines := []
	for label: String in costs: lines.append("%s %.3f" % [label,float(costs[label])-(0.0 if label=="an empty call (the loop)" else empty_us)])
	print("BENCH FISH COSTS: %d fish x %d rounds; us a call less the loop's: %s" % [fish.size(),COST_ROUNDS,"; ".join(lines)])
	return true

## What a fish's reads are made of (--read-costs): µs a call at every
## fish's place over COST_ROUNDS rounds, each part alone: the tunnel's
## span, the water model's liquid, the edits' water, the generator's cell,
## its live lava, the whole water level and lava check, and a bed ray's
## query made anew (with the fish excluded) against one made once. False
## without a fish at the place (nothing to read).
func _read_parts(world: GeneratedWorld, spawner: FishSpawner) -> bool:
	spawner.set_physics_process(false)
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return FishSpawner.alive(body))
	if fish.is_empty():
		print("BENCH FISH: CHECK FAILED, no fish swims here (--at=)")
		return false
	_own_ticks(fish,spawner,false)
	await physics_frame
	var places: Array[Vector3] = []
	for body: Variant in fish: places.append(FishSpawner.place_of(body))
	var space := spawner.get_world_3d().direct_space_state
	# What a fish's ray excludes: its node on the node path; a body has none.
	var rid: RID = fish[0].get_rid() if fish[0] is Fish else RID()
	var reused := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.DOWN,FishSwim.BED_MASK)
	var calls := places.size()*COST_ROUNDS
	var costs := {}
	var timed := func(label: String, each: Callable) -> void:
		var from := Time.get_ticks_usec()
		for round_index in range(COST_ROUNDS):
			for at: Vector3 in places: each.call(at)
		costs[label] = float(Time.get_ticks_usec()-from)/float(calls)
	timed.call("an empty call (the loop)",func(_at: Vector3) -> void: pass)
	timed.call("roofed (the tunnel's span)",func(at: Vector3) -> void: world.ground.roofed(at))
	timed.call("column_at",func(at: Vector3) -> void: TerrainEdits.column_at(at.x,at.z))
	timed.call("liquid_at (the water model)",func(at: Vector3) -> void: world.ground.liquid_at(TerrainEdits.column_at(at.x,at.z)))
	timed.call("authority.water (the edits)",func(at: Vector3) -> void: world.authority.water(TerrainEdits.column_at(at.x,at.z)))
	timed.call("cell_at (the generator's cell)",func(at: Vector3) -> void: world.cell_at(at.x,at.z))
	timed.call("chunk key made (coord and string)",func(at: Vector3) -> void: ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(at)))
	timed.call("chunk key kept (key_at)",func(at: Vector3) -> void: ChunkRuntimeCoordinator.key_at(at.x,at.z))
	timed.call("cell_at and live_lava",func(at: Vector3) -> void: TerrainAsh.live_lava(world,world.cell_at(at.x,at.z)))
	timed.call("water_level_at (whole)",func(at: Vector3) -> void: world.water_level_at(at))
	timed.call("lava_at (whole)",func(at: Vector3) -> void: world.lava_at(at))
	timed.call("water level then lava, apart",func(at: Vector3) -> void:
		var level := world.water_level_at(at)
		var _swims := NAN if is_nan(level) or world.lava_at(at) else level)
	timed.call("swim_level_at (together)",func(at: Vector3) -> void: world.swim_level_at(at))
	timed.call("bed ray: query made anew, fish excluded",func(at: Vector3) -> void:
		space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,at.y+1.0,at.z),Vector3(at.x,at.y+1.0-FishSwim.BED_DEPTH,at.z),FishSwim.BED_MASK,[rid])))
	timed.call("bed ray: one query, nothing excluded",func(at: Vector3) -> void:
		reused.from = Vector3(at.x,at.y+1.0,at.z)
		reused.to = Vector3(at.x,at.y+1.0-FishSwim.BED_DEPTH,at.z)
		space.intersect_ray(reused))
	var empty_us: float = costs["an empty call (the loop)"]
	var lines := []
	for label: String in costs: lines.append("%s %.3f" % [label,float(costs[label])-(0.0 if label=="an empty call (the loop)" else empty_us)])
	print("BENCH FISH READS: %d fish places x %d rounds; us a call less the loop's: %s" % [places.size(),COST_ROUNDS,"; ".join(lines)])
	return true

## What a fish's slide costs (--slide-costs), µs a call over COST_ROUNDS
## rounds of every fish held still, each moved a swim tick's way along its
## facing and put back: its node's move_and_slide, and a motion test of a
## body of its own made in the physics server (its sphere, the walls' mask,
## no node; one test when nothing is hit) with the putting back timed alone.
## False without a fish at the place (nothing to slide).
func _slide_costs(spawner: FishSpawner) -> bool:
	spawner.set_physics_process(false)
	var fish: Array = spawner.fishes.values().filter(func(body: Variant) -> bool: return FishSpawner.alive(body))
	if fish.is_empty():
		print("BENCH FISH: CHECK FAILED, no fish swims here (--at=)")
		return false
	for body: Variant in fish:
		(body as Fish).set_physics_process(false)
		(body as Fish).set_process(false)
	await physics_frame
	var delta := 1.0/float(Engine.physics_ticks_per_second)
	var space := (fish[0] as Fish).get_world_3d().space
	var bodies: Array[RID] = []
	var shapes: Array[RID] = []
	for body: Variant in fish:
		var one := body as Fish
		var shape := PhysicsServer3D.sphere_shape_create()
		PhysicsServer3D.shape_set_data(shape,maxf(one.swim.back(),one.swim.belly()))
		var made := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(made,PhysicsServer3D.BODY_MODE_KINEMATIC)
		PhysicsServer3D.body_add_shape(made,shape)
		PhysicsServer3D.body_set_collision_layer(made,0)
		PhysicsServer3D.body_set_collision_mask(made,FishSwim.WALL_MASK)
		PhysicsServer3D.body_set_space(made,space)
		PhysicsServer3D.body_set_state(made,PhysicsServer3D.BODY_STATE_TRANSFORM,one.global_transform)
		bodies.append(made)
		shapes.append(shape)
	await physics_frame
	var params := PhysicsTestMotionParameters3D.new()
	params.recovery_as_collision = true
	var result := PhysicsTestMotionResult3D.new()
	var calls := fish.size()*COST_ROUNDS
	var costs := {}
	var hits := [0]
	var from := Time.get_ticks_usec()
	for round_index in range(COST_ROUNDS):
		for body: Variant in fish:
			var one := body as Fish
			var at := one.global_position
			one.global_position = at
	costs["putting a node back"] = float(Time.get_ticks_usec()-from)/float(calls)
	from = Time.get_ticks_usec()
	for round_index in range(COST_ROUNDS):
		for body: Variant in fish:
			var one := body as Fish
			var at := one.global_position
			one.velocity = one.swim.forward()*one.swim.pace_of(FishSwim.SWIM)
			one.move_and_slide()
			one.global_position = at
	costs["move_and_slide and putting back"] = float(Time.get_ticks_usec()-from)/float(calls)
	from = Time.get_ticks_usec()
	for round_index in range(COST_ROUNDS):
		for index in range(fish.size()):
			var one := fish[index] as Fish
			var place := one.global_transform
			params.from = place
			params.motion = one.swim.forward()*one.swim.pace_of(FishSwim.SWIM)*delta
			if PhysicsServer3D.body_test_motion(bodies[index],params,result): hits[0] += 1
			else: place.origin += params.motion
	costs["a server body's motion test"] = float(Time.get_ticks_usec()-from)/float(calls)
	for index in range(bodies.size()):
		PhysicsServer3D.free_rid(bodies[index])
		PhysicsServer3D.free_rid(shapes[index])
	var lines := []
	for label: String in costs: lines.append("%s %.3f" % [label,float(costs[label])])
	print("BENCH FISH SLIDE: %d fish x %d rounds (%d tests hit a wall); us a call: %s" % [fish.size(),COST_ROUNDS,hits[0],"; ".join(lines)])
	return true

## A state of the node split: their pictures shown or hidden, their ticks
## and frames run or held.
func _split_state(fish: Array, spawner: FishSpawner, state: String) -> void:
	if is_instance_valid(spawner._bodies): spawner._bodies.set_physics_process(state!=STILL)
	for body: Variant in fish:
		if not FishSpawner.alive(body): continue
		# A body: its picture and what hangs on its anchor (its light) are all of it
		# that shows (its keeper's ticks above).
		if body is FishBody:
			body.picture.visible = state==SHOWN
			if is_instance_valid(body.stand_in): body.stand_in.visible = state==SHOWN
			continue
		var one := body as Fish
		# The whole fish (its picture by its flock or its sprite, and its light).
		one.visible = state==SHOWN
		one.set_physics_process(state!=STILL)
		one.set_process(state!=STILL and one.flock==null)

## The mean wall time of SPLIT_FRAMES frames (ms).
func _frame_ms() -> float:
	var from := Time.get_ticks_usec()
	for frame in range(SPLIT_FRAMES): await process_frame
	return float(Time.get_ticks_usec()-from)/1000.0/float(SPLIT_FRAMES)

## The split of FishSwim.profile: µs per fish tick of each part less its
## laps' own cost.
func _parts(lap_us: float, ticked: int) -> Dictionary:
	var parts := {}
	for part: StringName in [&"here",&"evade",&"loops",&"ahead",&"keep_in",&"aim",&"move_and_slide",&"after",&"snap",&"jump"]:
		if not FishSwim.profile.has(part): continue
		parts[part] = maxf(0.0,float(FishSwim.profile[part])-lap_us*float(FishSwim.laps[part]))/float(maxi(ticked,1))
	return parts

static func _sum(parts: Dictionary, names: Array[StringName]) -> float:
	var total := 0.0
	for part: StringName in names: total += float(parts.get(part,0.0))
	return total

## A step and its override running it through `super`, as the native swim's
## GDScript side does.
class PlainStep:
	func step(_delta: float) -> void:
		pass

class OverStep extends PlainStep:
	func step(delta: float) -> void:
		super(delta)

## What the override's one more call costs (µs), over CALL_ROUNDS calls.
func _call_cost() -> float:
	var plain := PlainStep.new()
	var over := OverStep.new()
	var from := Time.get_ticks_usec()
	for index in range(CALL_ROUNDS): plain.step(0.0)
	var mid := Time.get_ticks_usec()
	for index in range(CALL_ROUNDS): over.step(0.0)
	return float((Time.get_ticks_usec()-mid)-(mid-from))/float(CALL_ROUNDS)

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
			var at := FishSpawner.place_of(body)
			var t0 := Time.get_ticks_usec()
			var level := world.water_level_at(at)
			var t1 := Time.get_ticks_usec()
			world.lava_at(at)
			var t2 := Time.get_ticks_usec()
			var top := level if not is_nan(level) else at.y
			world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,top,at.z),Vector3(at.x,top-FishSwim.BED_DEPTH,at.z),FishSwim.BED_MASK))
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
