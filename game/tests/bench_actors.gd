extends SceneTree
## World actors' cost review (performance of the world's actors, review tool,
## not a test; user 2026-10-26): the real game on a developer seed, the
## player at its start or at `--at=x,z` (play_fish_water.gd's --probe names
## the places it stutters), then every creature in the world (Creature: the
## slimes, fragment mobs, Moosling, Fadenfuchs, fish, Elementals, Ancients)
## is counted by its kind and its ticks are taken over and timed by kind
## for SAMPLE_FRAMES frames (the creature's own and those of its parts below
## it: a slime's brain), as are those of every other node running a script's
## tick (the world's systems: the wake, the particles, the cover, the
## directors, the HUD) by its class, and the frame rate is read with everything, with
## the creatures hidden and still, and with the ground cover, the props and
## the water's wake each switched off in turn, every kind of creature too.
## The rate is read uncapped (no vsync: a window kept at 60 Hz snaps between
## 60 and 30 fps, so a small saving could look like a doubling).
## `--wake-parts` reads only the rates with the water's wake running, still,
## and still with one of its two halves run by hand (its sources published,
## or the bodies followed without publishing them).
## `--quick` stops after the times (the rate read before and after them).
## Usage: Godot --path game --script res://tests/bench_actors.gd -- [--seed=<digits>] [--at=<x>,<z>] [--wake-parts] [--quick]
## Prints the counts (also by their distance from the player) and the times
## (ms per frame, summed over a kind). `--no-sim-tiers` (SimTiers.OFF_SWITCH)
## reads it with every creature at full rate, `--no-fish-cap`
## (FishSpawner.OFF_SWITCH) with every planned fish swimming.

const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const WAIT_MSEC := 180000
## Frames the world is given to settle round the player, timed, and read for
## the rate.
const SETTLE_FRAMES := 600
## Then frames the loaded chunks must hold still for (the world is whole).
const STILL_FRAMES := 300
## The creatures are counted within these ground distances of the player (m).
const RINGS_M := [16.0,24.0,32.0,48.0,64.0]
const SAMPLE_FRAMES := 600
const RATE_FRAMES := 300
## The tiers' own times are printed under this name.
const TIERS := "system SimTiers"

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
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC: await process_frame
	if not app.world_ready:
		print("BENCH ACTORS: the world did not get ready")
		quit(1)
		return
	app.begin()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var world: GeneratedWorld = app.world_root
	if not is_nan(at.x):
		var stand := Vector3(at.x,0.0,at.y)
		stand.y = float(world.authority.height(TerrainEdits.column_at(stand.x,stand.z)))*TerrainEdits.STEP_METRES
		await CoverSpot.go(self,app,stand)
	for i in range(SETTLE_FRAMES): await process_frame
	# The world round the player is whole: its chunk count holds still.
	var held_from := Time.get_ticks_msec()
	var count := -1
	var still := 0
	while still<STILL_FRAMES and Time.get_ticks_msec()-held_from<WAIT_MSEC:
		await process_frame
		still = still+1 if world.terrain.size()==count else 0
		count = world.terrain.size()
	var kinds := _kinds()
	var counts := []
	for kind: String in kinds: counts.append("%s %d" % [kind,(kinds[kind].actors as Array).size()])
	print("BENCH ACTORS: the player at %s, %d chunks loaded; %s" % [app.player.global_position,world.terrain.size(),", ".join(counts)])
	var rings := []
	for reach: float in RINGS_M:
		var within := 0
		for kind: String in kinds:
			for actor: Variant in kinds[kind].actors:
				if is_instance_valid(actor) and Vector2((actor as Node3D).global_position.x-app.player.global_position.x,(actor as Node3D).global_position.z-app.player.global_position.z).length()<=reach: within += 1
		rings.append("%d within %.0f m" % [within,reach])
	print("BENCH ACTORS: creatures %s" % ", ".join(rings))
	# Their simulation tiers now (SimTiers; all near when it is off).
	var tiers := [0,0,0]
	var groups := 0
	for kind: String in kinds:
		for actor: Variant in kinds[kind].actors:
			if not is_instance_valid(actor): continue
			var placed: SimTiers.Placement = (actor as Creature).sim_tier
			tiers[placed.tier if placed!=null else SimTiers.Tier.NEAR] += 1
			if placed!=null and placed.tier==SimTiers.Tier.NEAR and (actor as Creature).sim_group()!=null: groups += 1
	print("BENCH ACTORS: tiers %d near (%d of them in a group), %d middle, %d frozen" % [tiers[0],groups,tiers[1],tiers[2]])
	print("BENCH ACTORS: everything %s" % await _rate())
	if "--wake-parts" in OS.get_cmdline_user_args():
		await _wake_parts(world.get_node("LiquidWake") as LiquidWake)
		quit(0)
		return
	var ticked := kinds.duplicate()
	var systems := _systems(kinds)
	for system: String in systems: ticked["system "+system] = systems[system]
	await _time(ticked)
	if "--quick" in OS.get_cmdline_user_args():
		print("BENCH ACTORS: everything again %s" % await _rate())
		quit(0)
		return
	var creatures := []
	for kind: String in kinds: creatures.append_array(kinds[kind].actors)
	print("BENCH ACTORS: creatures hidden and still %s" % await _without(creatures))
	for kind: String in kinds: print("BENCH ACTORS: %s hidden and still %s" % [kind,await _without(kinds[kind].actors)])
	var cover: Array[Node] = []
	var props: Array[Node] = []
	for body: Node in world.terrain.values():
		for child: Node in body.get_children():
			if child.name.begins_with("GroundCover"): cover.append(child)
			elif child.name.begins_with("Prop_"): props.append(child)
	print("BENCH ACTORS: ground cover hidden (%d) %s" % [cover.size(),await _without(cover)])
	print("BENCH ACTORS: props hidden (%d) %s" % [props.size(),await _without(props)])
	var wake := world.get_node_or_null("LiquidWake")
	if wake!=null: print("BENCH ACTORS: water wake still %s" % await _without([wake],false))
	quit(0)

## The rates with the wake still, then still with its publishing alone and
## its following alone run by hand each physics tick.
func _wake_parts(wake: LiquidWake) -> void:
	print("BENCH ACTORS: wake still %s" % await _without([wake],false))
	wake.process_mode = Node.PROCESS_MODE_DISABLED
	var publish := func() -> void:
		wake.ripples.begin()
		wake.ripples.publish(LiquidRipples.clock())
	physics_frame.connect(publish)
	print("BENCH ACTORS: wake still, publishing by hand %s" % await _rate())
	physics_frame.disconnect(publish)
	var follow := func() -> void:
		var world := wake.app.world_root as GeneratedWorld
		var seen := {}
		wake.ripples.begin()
		wake._follow(world,wake.app.player,1.0,seen)
		for node: Node in get_nodes_in_group(LiquidWake.TRACKED):
			if not seen.has(node.get_instance_id()): wake._follow(world,node as Node3D,float(node.get_meta(LiquidWake.WEIGHT_META,1.0)),seen)
	physics_frame.connect(follow)
	print("BENCH ACTORS: wake still, following by hand %s" % await _rate())
	physics_frame.disconnect(follow)
	wake.process_mode = Node.PROCESS_MODE_INHERIT
	print("BENCH ACTORS: wake running again %s" % await _rate())

## Every creature in the tree by its kind (its script's class): {kind:
## {actors, ticking}}, ticking the nodes of it and below it that run a
## script's tick.
func _kinds() -> Dictionary:
	var kinds := {}
	for node: Node in root.find_children("*","Creature",true,false):
		var script: Script = node.get_script()
		var kind := str(script.get_global_name()) if script!=null else node.get_class()
		if not kinds.has(kind): kinds[kind] = {"actors":[],"ticking":[]}
		kinds[kind].actors.append(node)
		for part: Node in [node]+node.find_children("*","",true,false):
			if part.get_script()!=null and (part.has_method("_physics_process") or part.has_method("_process")): kinds[kind].ticking.append(part)
	return kinds

## Every other node running a script's tick by its class (outside the
## creatures of `kinds`), as _kinds().
func _systems(kinds: Dictionary) -> Dictionary:
	var inside := {}
	for kind: String in kinds:
		for part: Node in kinds[kind].ticking: inside[part] = true
	var systems := {}
	for node: Node in root.find_children("*","",true,false):
		var script: Script = node.get_script()
		# The tiers keep placing the creatures before they tick (SimTiers).
		if script==null or inside.has(node) or node is SimTiers or not (node.has_method("_physics_process") or node.has_method("_process")): continue
		var system := str(script.get_global_name())
		if system.is_empty(): system = script.resource_path.get_file()
		if not systems.has(system): systems[system] = {"actors":[],"ticking":[]}
		systems[system].actors.append(node)
		systems[system].ticking.append(node)
	return systems

## Runs the taken-over ticks right after the tiers placed the creatures
## (SimTiers ticks first), timed by kind.
class Ticker extends Node:
	var kinds: Dictionary
	var held: Dictionary
	## The tiers, run first and timed as their own system (null: none).
	var tiers: SimTiers
	var physics := {}
	var process := {}
	func _init() -> void:
		process_physics_priority = -999
		process_priority = -999
	func _physics_process(delta: float) -> void:
		if is_instance_valid(tiers):
			var began := Time.get_ticks_usec()
			tiers._physics_process(delta)
			physics[TIERS] = int(physics.get(TIERS,0))+Time.get_ticks_usec()-began
		for kind: String in kinds:
			for part: Variant in kinds[kind].ticking:
				if not is_instance_valid(part) or not held.has(part) or not held[part][0]: continue
				var from := Time.get_ticks_usec()
				part._physics_process(delta)
				physics[kind] = int(physics.get(kind,0))+Time.get_ticks_usec()-from
	func _process(delta: float) -> void:
		if is_instance_valid(tiers):
			var began := Time.get_ticks_usec()
			tiers._process(delta)
			process[TIERS] = int(process.get(TIERS,0))+Time.get_ticks_usec()-began
		for kind: String in kinds:
			for part: Variant in kinds[kind].ticking:
				if not is_instance_valid(part) or not held.has(part) or not held[part][1]: continue
				var from := Time.get_ticks_usec()
				part._process(delta)
				process[kind] = int(process.get(kind,0))+Time.get_ticks_usec()-from

## Takes the kinds' ticks over for SAMPLE_FRAMES frames (only the ticks
## that run in play: a part switched off stays off) and prints each kind's
## physics time per tick and process time per frame, then hands them back.
func _time(kinds: Dictionary) -> void:
	var held := {}
	for kind: String in kinds:
		for part: Variant in kinds[kind].ticking:
			if not is_instance_valid(part): continue
			var node := part as Node
			held[part] = [node.can_process() and node.is_physics_processing() and node.has_method("_physics_process"),
				node.can_process() and node.is_processing() and node.has_method("_process"),node.is_physics_processing(),node.is_processing()]
			node.set_physics_process(false)
			node.set_process(false)
	var ticker := Ticker.new()
	ticker.kinds = kinds
	ticker.held = held
	var found := root.find_children("*","SimTiers",true,false)
	if not found.is_empty():
		ticker.tiers = found[0] as SimTiers
		ticker.tiers.set_physics_process(false)
		ticker.tiers.set_process(false)
	root.add_child(ticker)
	for frame in range(SAMPLE_FRAMES): await physics_frame
	ticker.queue_free()
	if is_instance_valid(ticker.tiers):
		ticker.tiers.set_physics_process(true)
		ticker.tiers.set_process(true)
	kinds = kinds.duplicate()
	kinds[TIERS] = {"actors":ticker.tiers.get_children() if is_instance_valid(ticker.tiers) else [],"ticking":[]}
	for part: Variant in held:
		if not is_instance_valid(part): continue
		(part as Node).set_physics_process(held[part][2])
		(part as Node).set_process(held[part][3])
	var physics := ticker.physics
	var process := ticker.process
	var order: Array = kinds.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return int(physics.get(a,0))+int(process.get(a,0))>int(physics.get(b,0))+int(process.get(b,0)))
	for kind: String in order:
		if int(physics.get(kind,0))+int(process.get(kind,0))==0: continue
		print("BENCH ACTORS: %s (%d) physics %.3f ms per tick, process %.3f ms per frame" % [kind,(kinds[kind].actors as Array).size(),float(physics.get(kind,0))/1000.0/float(SAMPLE_FRAMES),float(process.get(kind,0))/1000.0/float(SAMPLE_FRAMES)])

## The rate with `nodes` stopped (and hidden, unless `hide` is false), then
## brought back as they were.
func _without(nodes: Array, hide: bool = true) -> String:
	var held := []
	for node: Variant in nodes:
		if not is_instance_valid(node): continue
		held.append([node,(node as Node).process_mode,(node as Node3D).visible if node is Node3D else true])
		(node as Node).process_mode = Node.PROCESS_MODE_DISABLED
		if hide and node is Node3D: (node as Node3D).visible = false
	var rate := await _rate()
	for entry: Array in held:
		if not is_instance_valid(entry[0]): continue
		(entry[0] as Node).process_mode = entry[1]
		if entry[0] is Node3D: (entry[0] as Node3D).visible = entry[2]
	return rate

## The mean rate, the mean and the worst frame over RATE_FRAMES frames and
## the engine's worst process and physics tick of the last second.
func _rate() -> String:
	var from := Time.get_ticks_usec()
	var last := from
	var worst := 0
	for i in range(RATE_FRAMES):
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst,now-last)
		last = now
	var spent := float(last-from)
	return "%.1f fps, %.1f ms mean, %.1f ms worst; ticks at most %.1f ms process, %.1f ms physics" % [
		float(RATE_FRAMES)/(spent/1000000.0),spent/1000.0/float(RATE_FRAMES),float(worst)/1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0]
