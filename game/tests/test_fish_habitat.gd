extends SceneTree
## Where wild fish live (fish F3, creatures.md §8.1c; user 2026-10-25),
## headless:
##   * FishHabitat's plan on a real world's generator: the same for a chunk
##     on every call and every generator of the seed; 0 to 3 groups a chunk
##     by its share of water; each group's kind fits the water and climate
##     of its anchor cell (fish.json's waters table), never ice, a frozen
##     brook or lava; deep water for the rare ones, alone; the group sizes,
##     the schools, about half the groups in the first form, each fish's
##     size within SIZE_SPREAD; the cave kinds only in a cave's water and
##     only they there, the special kinds only in special water; every fish
##     inside its group's chunk (a neighbour's ground may not be built yet);
##   * a cave's fish libraries are asked for at its mounting and hold its
##     director's readiness until they are loaded (a loader on threads);
##   * every planned group's form names an export (the director's roots),
##     read from fish.json without building a library (regression: the
##     first form's folder was found by building its kind's library on the
##     main thread while the chunk's plan was made, before the loader);
##   * FishSpawner on SwimStage (the real app): a group's fish come into the
##     lake settled in their band, at their size; a spot on dry ground or
##     over ground with no collision yet (no bed found) stays empty (lava is the plan's and FishSwim's, read by a generated world's
##     lava_at, which the stage does not answer); a second spawn adds none;
##     eviction frees them.
## Run with `--fixed-fps 60`.

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The overworld's seed and the square of chunks its plan is read over
## (from -SCAN to SCAN-1 each way); a cave's seed and how many caves of each
## tier are looked through for one with a lake.
const SEED := "7341"
## The plan memory's check: another world's seed, a changed coordinate, a row of chunks.
const OTHER_SEED := "1"
const MUTATED_X := 99999.0
const MEMORY_ROW := 1000
const SCAN := 24
const CAVE_SEED := "1"
const CAVES := 8
## Chunks whose plan is made twice (determinism) and the least groups the
## form share is read on, with its tolerance.
const TWICE := 60
const FORM_GROUPS := 40
const FORM_TOLERANCE := 0.15
## Real time a threaded loader is given for a cave's fish libraries (ms).
const LOAD_MSEC := 20000
## A height's tolerance (m) and the ticks a spawned fish is watched.
const HEIGHT_TOLERANCE := 0.03
const SETTLE_TICKS := 30
## The stage group: its kind, the members in the lake and the spots that stay empty.
const STAGE_KIND := "fish_rudd"

## A cave world without its tree: its generator set to the cave.
class CaveWorld extends GeneratedWorld:
	pass

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_roots()
	_check_plan()
	_check_plan_memory()
	var cave := _check_cave()
	if cave!=null: await _check_cave_loading(cave)
	await _start()
	if failures==0: await _check_spawner()
	await _end()

# --- the plan ---------------------------------------------------------------------

## A chunk's plan is kept (performance, user 2026-10-26: the ring ahead and
## the residency read it twice; Codex): a kept plan is the plan, a caller's
## copy changed does not change it, another world's generator keeps its own,
## and at most FishHabitat.PLAN_MEMORY plans are kept.
func _check_plan_memory() -> void:
	var generator := _generator(SEED)
	var other := _generator(OTHER_SEED)
	var coord: ChunkCoord = null
	for x in range(SCAN):
		coord = ChunkCoord.create(x,0)
		if not FishHabitat._plan(generator,coord).is_empty(): break
	var fresh := FishHabitat._plan(generator,coord)
	var first := FishHabitat.plan(generator,coord)
	(first[0].members as Array)[0].x = MUTATED_X
	var again := FishHabitat.plan(generator,coord)
	check(not fresh.is_empty() and str(again)==str(fresh),"a kept plan is the plan, a caller's changed copy leaves it as it was")
	check(str(FishHabitat.plan(other,coord))==str(FishHabitat._plan(other,coord)),"another world's generator keeps its own plans")
	for x in range(FishHabitat.PLAN_MEMORY+1): FishHabitat.plan(generator,ChunkCoord.create(x,MEMORY_ROW))
	check(FishHabitat._plans.size()<=FishHabitat.PLAN_MEMORY,"at most %d plans are kept (%d)" % [FishHabitat.PLAN_MEMORY,FishHabitat._plans.size()])

## Each form names its own export folder, the first form the plain one, and
## naming them builds no library.
func _check_roots() -> void:
	var built := Creature._libraries.size()
	var named := true
	for kind: String in Fish.kinds():
		var forms: Array = Fish.traits_of(kind).forms
		for index in range(forms.size()):
			var root := Fish.root_of(kind,str(forms[index]))
			var want := Fish.RUNTIME % [kind,Fish.FIRST_FORM if index==0 else Fish.FORM_FOLDER % str(forms[index])]
			named = named and root==want and Creature.library_exists(root)
	check(named,"each form names its own export folder, the first form the plain one")
	check(Creature._libraries.size()==built,"naming them builds no library (%d built)" % (Creature._libraries.size()-built))

func _generator(seed_text: String) -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)

func _check_plan() -> void:
	var generator := _generator(SEED)
	var other := _generator(SEED)
	var field := TerracedWorldGenerator.Field.new(generator)
	var waters_seen := {}
	var kinds_seen := {}
	var groups := 0
	var firsts := 0
	var fits := true
	var sizes := true
	var inside := true
	var counts := true
	var roots := true
	var same := true
	var cells := generator.chunk_cells()
	var index := 0
	for cy in range(-SCAN,SCAN):
		for cx in range(-SCAN,SCAN):
			var coord := ChunkCoord.create(cx,cy)
			var plan := FishHabitat.plan(generator,coord)
			if index<TWICE and plan.size()>0:
				same = same and var_to_str(plan)==var_to_str(FishHabitat.plan(generator,coord)) and var_to_str(plan)==var_to_str(FishHabitat.plan(other,coord))
				index += 1
			var water_cells := FishHabitat.waters_of(generator,coord).size()
			var most := 0 if water_cells<FishHabitat.MIN_WATER_CELLS else clampi(ceili(float(water_cells)/float(cells*cells)*FishHabitat.MAX_GROUPS),1,FishHabitat.MAX_GROUPS)
			if plan.size()>most:
				counts = false
				push_error("chunk %s plans %d groups for %d water cells" % [coord.key(),plan.size(),water_cells])
			for group: Dictionary in plan:
				groups += 1
				var kind := str(group.kind)
				var traits := Fish.traits_of(kind)
				var cell: Vector2i = group.cell
				var water := FishHabitat.water_of(field,cell.x,cell.y)
				waters_seen[group.water] = true
				kinds_seen[kind] = true
				var climates: Array = traits.climates
				var ok: bool = not water.is_empty() and water.water==group.water and (traits.waters as Array).has(water.water) \
					and (climates.is_empty() or climates.has(water.climate)) and (not bool(traits.deep) or bool(water.deep)) \
					and water.water!=FishHabitat.CAVE
				var span: Array = traits.group
				var members: Array = group.members
				ok = ok and members.size()>=int(span[0]) and members.size()<=int(span[1]) and (not bool(traits.rare) or members.size()==1)
				ok = ok and (traits.forms as Array).has(group.form)
				if not ok and fits: push_error("chunk %s: %s in %s (%s) does not fit" % [coord.key(),kind,water,members.size()])
				fits = fits and ok
				if str(group.form)==str((traits.forms as Array)[0]): firsts += 1
				var chunk_m := float(cells)*generator.cell_metres()
				for member: Dictionary in members:
					sizes = sizes and absf(float(member.size)-1.0)<=FishHabitat.SIZE_SPREAD+0.0001
					var local := Vector2(float(member.x),float(member.z))-Vector2(cx,cy)*chunk_m
					inside = inside and local.x>0.0 and local.y>0.0 and local.x<chunk_m and local.y<chunk_m
				roots = roots and Creature.library_exists(Fish.root_of(kind,str(group.form)))
	check(same,"a chunk plans the same fish on every call and every generator of the seed")
	check(counts,"a chunk holds 0 to %d groups by its share of water" % FishHabitat.MAX_GROUPS)
	check(groups>=FORM_GROUPS,"the overworld plans fish (%d groups over %d chunks)" % [groups,4*SCAN*SCAN])
	check(fits,"each group's kind fits its anchor's water and climate, its size, its form; never ice, lava or a frozen brook")
	check(sizes,"each fish's size lies within %.2f of its kind's" % FishHabitat.SIZE_SPREAD)
	check(inside,"each fish lies inside its group's chunk")
	check(roots,"every planned group's form names an export")
	var share := float(firsts)/float(maxi(groups,1))
	print("FISH HABITAT PLAN: %d groups over %d chunks; waters %s; kinds %s; first form %.2f" % [groups,4*SCAN*SCAN,waters_seen.keys(),kinds_seen.keys(),share])
	check(groups<FORM_GROUPS or absf(share-FishHabitat.FIRST_FORM_SHARE)<=FORM_TOLERANCE,"about half the groups wear their kind's first form (%.2f)" % share)
	check(waters_seen.has(FishHabitat.LAKE) and waters_seen.has(FishHabitat.STREAM),"lakes and brooks hold fish (%s; kinds %s)" % [waters_seen.keys(),kinds_seen.keys()])
	check(not kinds_seen.has("fish_cave_tetra") and not kinds_seen.has("fish_cave_loach"),"the overworld never plans a cave kind")

## A cave's lake holds only the cave kinds; returns the cave.
func _check_cave() -> CaveLayout:
	var seed := WorldSeed.create(CAVE_SEED)
	var cave: CaveLayout = null
	for tier in range(CaveLayout.TIER_COUNT):
		for index in range(CAVES):
			var found := CaveLayout.create(seed,"r.%d.%d" % [index*3+1,-index],tier)
			if found!=null and found.waters.lakes.any(func(lake: Dictionary) -> bool: return (lake.cells as Dictionary).size()>=FishHabitat.MIN_WATER_CELLS):
				cave = found
				break
		if cave!=null: break
	check(cave!=null,"a cave with a lake")
	if cave==null: return null
	var generator := _generator(CAVE_SEED)
	generator.cave = cave
	generator.cave_id = cave.id
	var chunks := {}
	for cell: Vector2i in cave.cells(): chunks[Vector2i(floori(float(cell.x)/generator.chunk_cells()),floori(float(cell.y)/generator.chunk_cells()))] = true
	var kinds := {}
	var roots: Array[String] = []
	for chunk: Vector2i in chunks:
		for group: Dictionary in FishHabitat.plan(generator,ChunkCoord.create(chunk.x,chunk.y)):
			kinds[group.kind] = group.water
			var root := Fish.root_of(str(group.kind),str(group.form))
			if not roots.has(root): roots.append(root)
	check(not kinds.is_empty() and kinds.keys().all(func(kind: String) -> bool: return kind in ["fish_cave_tetra","fish_cave_loach"]) \
		and kinds.values().all(func(water: String) -> bool: return water==FishHabitat.CAVE),"a cave's water holds only the cave kinds (%s)" % kinds)
	var started := Time.get_ticks_usec()
	var named := FishHabitat.cave_roots(generator)
	print("FISH HABITAT CAVE: %d chunks, %d fish libraries named in %.1f ms" % [chunks.size(),named.size(),(Time.get_ticks_usec()-started)/1000.0])
	named.sort()
	roots.sort()
	check(named==roots,"the cave's fish libraries are those of its planned groups (%s)" % [named])
	return cave

## A cave director's readiness waits for its waters' fish (Codex 2026-10-26):
## asked for at the mounting under its AHEAD_ROLE, not loaded at once by a
## loader on threads, loaded within LOAD_MSEC.
func _check_cave_loading(cave: CaveLayout) -> void:
	var world := CaveWorld.new()
	world.configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	world.runtime = ChunkRuntimeCoordinator.new(world.chunk_manager,CAVE_SEED)
	world.runtime.generator.cave = cave
	world.runtime.generator.cave_id = cave.id
	var director := MobDirector.new()
	director.world = world
	director.fishes.configure(director)
	root.add_child(director.frame_loader)
	director.frame_loader.threaded = true
	# As MobDirector.configure does for a cave.
	var roots := director.fishes.ask_cave(MobDirector.AHEAD_ROLE)
	director._ahead.append_array(roots)
	var owned := not roots.is_empty() and roots.all(func(root_path: String) -> bool: return CreatureLibraries.owned_by(root_path,director,MobDirector.AHEAD_ROLE))
	check(owned and not director.creatures_loaded(),"a cave's fish libraries are asked for at its mounting and hold its readiness (%d)" % roots.size())
	var waited := Time.get_ticks_msec()
	while not director.creatures_loaded() and Time.get_ticks_msec()-waited<LOAD_MSEC: await process_frame
	check(director.creatures_loaded(),"its readiness comes once they are loaded (%d ms)" % (Time.get_ticks_msec()-waited))
	CreatureLibraries.disown_role(director,MobDirector.AHEAD_ROLE)
	director.ahead.clear()
	director.frame_loader.queue_free()
	await process_frame
	for part: Node in [director.fragments,director.fishes]: part.free()
	director.free()
	world.free()

# --- the spawner on the stage -----------------------------------------------------

func _start() -> void:
	_stage = load(STAGE)
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.world_root.get_script()==_stage,"the stage is open and play has started")
	app.player.global_position = Vector3(56.0,0.0,56.0)

func _end() -> void:
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("FISH HABITAT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_spawner() -> void:
	var spawner := FishSpawner.new()
	spawner.player = app.player
	app.world_root.add_child(spawner)
	var lake := SwimStage.lake_rect().get_center()
	# Eviction goes by the chunk a fish swims in (they roam freely): the lake's.
	var lake_key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(lake.x,0.0,lake.y)))
	var forms: Array = Fish.traits_of(STAGE_KIND).forms
	var group := {"id":"fish@test:0","kind":STAGE_KIND,"form":str(forms[1]),"members":[
		{"spawn_id":"fish@test:0:0","x":lake.x-0.5,"z":lake.y,"size":1.0},
		{"spawn_id":"fish@test:0:1","x":lake.x+0.5,"z":lake.y,"size":1.0+FishHabitat.SIZE_SPREAD},
		{"spawn_id":"fish@test:0:2","x":lake.x,"z":lake.y+0.5,"size":1.0-FishHabitat.SIZE_SPREAD},
		{"spawn_id":"fish@test:0:3","x":4.0,"z":4.0,"size":1.0}]}
	# Over ground with no collision yet (its chunk's floor off): no bed, no fish.
	var floor_body := app.world_root.get_node("Chunk_%d_%d" % [floori(lake.x/ChunkRuntimeCoordinator.CHUNK_METRES),floori(lake.y/ChunkRuntimeCoordinator.CHUNK_METRES)]) as CollisionObject3D
	var layer := floor_body.collision_layer
	floor_body.collision_layer = 0
	await physics_frame
	var unbuilt := {"id":"fish@test:1","kind":STAGE_KIND,"form":str(forms[0]),"members":[{"spawn_id":"fish@test:1:0","x":lake.x,"z":lake.y,"size":1.0}]}
	check(spawner.spawn_group(lake_key,unbuilt).is_empty(),"over ground with no collision yet no fish comes (no bed is made up)")
	floor_body.collision_layer = layer
	await physics_frame
	var came := spawner.spawn_group(lake_key,group)
	check(came.size()==3,"the lake's fish come, the dry spot stays empty (%d came)" % came.size())
	var settled := true
	var sized := true
	for fish: Fish in came:
		var want := fish.swim.band_y(fish.swim.column(fish.global_position),fish.wanted_depth)
		settled = settled and absf(fish.global_position.y-want)<=HEIGHT_TOLERANCE and fish.form==str(forms[1])
		var member: Dictionary = (group.members as Array).filter(func(row: Dictionary) -> bool: return spawner.fishes.get(row.spawn_id)==fish)[0]
		sized = sized and is_equal_approx(fish.size,float(member.size)) and is_equal_approx(fish.swim.size,float(member.size))
	check(settled,"each comes settled in its band in its group's form")
	check(sized,"each at its own size")
	for tick in range(SETTLE_TICKS): await physics_frame
	var swimming := came.all(func(fish: Variant) -> bool: return is_instance_valid(fish) and not (fish as Fish).swim.aground and (fish as Fish).swim.takes((fish as Fish).global_position))
	check(swimming,"they swim on in the lake")
	check(spawner.spawn_group(lake_key,group).is_empty() and spawner.fishes.size()==3,"a second spawn of the group adds none")
	spawner.on_evicted(lake_key)
	await process_frame
	check(came.all(func(fish: Variant) -> bool: return not is_instance_valid(fish)) and spawner.fishes.is_empty() and spawner.chunk_spawns.is_empty(),"eviction frees the fish swimming in the chunk")
	spawner.queue_free()
