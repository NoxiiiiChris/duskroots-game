extends SceneTree
## A kind loads ahead of residency (KindsAhead, 2026-10-15): the director
## owns what the chunks within a ring beyond the resident area plan before
## any of them is resident. Seed 1's plan, walked out and back by the
## streaming centre: every library a resident chunk asks for, a Slime site's
## forms too, was owned by the ring before (nothing noted as unplanned), on
## the way out (a first encounter) and back after the kinds left behind were
## released (a return); the ring owns exactly what its chunks plan; a Slime
## site's biome before its chunk is resident is the one its resident cell
## carries; without the ring every residency request is noted (the guard is
## red); a request that waits for its load in a run with loader threads is
## noted with its wait, one that finds its library held is not; the ring's
## fish plans are made on workers, the same as the main thread's; a cave and a
## fallen-back world lay no ring; the world's reveal waits for the start's
## libraries (the director as a source of the load's warm-up). Headless:
## Godot --headless --path game --script res://tests/test_kinds_ahead.gd

const SEED := "1"
## The streaming centre's walk (chunks along x from the start) and back.
const OUT_CHUNKS := 8
const BACK_CHUNKS := 16
## A start inside the world, away from its edge.
const START := Vector2i(0,0)
## The kinds left behind are released while the walk turns (s past the grace).
const RELEASE_AFTER_S := CreatureLibraries.GRACE_S*2.0
## A library whose library.json names no frames: its threaded load ends FAILED,
## after a wait (the wait's note).
const PROBE_FOLDER := "user://kinds_ahead_probe_%d/"
## How long the ring may wait for its workers' fish plans (ms).
const WORKERS_WAIT_MSEC := 20000

var failures: Array[String] = []
## Checks made (the full suite reads the summary line, tools/check.py).
var checks := 0

## Seed 1's world without its tree: the generator, the natural field and the
## streaming centre a test sets; a resident chunk's cells are the
## generator's own (TerrainPresenter: a surface's biome is its cell's).
class PlanWorld extends GeneratedWorld:
	func cell_at(x: float, z: float) -> Dictionary:
		return runtime.generator.cell(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES))

func _initialize() -> void:
	call_deferred("run")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func _world() -> PlanWorld:
	var world := PlanWorld.new()
	world.configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	world.runtime = ChunkRuntimeCoordinator.new(world.chunk_manager,SEED)
	world.authority = TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(world.runtime.generator))
	return world

func _director(world: PlanWorld) -> MobDirector:
	var director := MobDirector.new()
	director.world = world
	director.fragments.configure(director)
	director.fishes.configure(director)
	return director

func _free(director: MobDirector) -> void:
	director.ahead.clear()
	# A director that never entered the tree never took its parts in.
	for part: Node in [director.frame_loader,director.fragments,director.fishes]:
		if part.get_parent()==null: part.free()
	director.free()

## The roots the chunks within `reach` of `centre` plan (the director's own plan; a site's forms by
## its resident cell's biome).
func _planned(director: MobDirector, centre: Vector2i, reach: int) -> Dictionary:
	var roots := {}
	for x in range(centre.x-reach,centre.x+reach+1):
		for y in range(centre.y-reach,centre.y+reach+1):
			var coord := ChunkCoord.create(x,y)
			for entry: Dictionary in director.chunk_plan(ChunkRuntimeCoordinator.key_for(coord),coord):
				for root: String in entry.roots: roots[root] = true
				if not entry.has("site"): continue
				var site: Dictionary = entry.site
				for root: String in MobDirector.group_roots(site,director.biome_at(Vector3(site.x,0.0,site.z))): roots[root] = true
	return roots

## One step of the streaming centre: the ring follows, the chunks within the
## active radius become resident (in the world's order: after the ring had a
## frame), those past the unload radius leave.
func _step(director: MobDirector, world: PlanWorld, centre: Vector2i, resident: Dictionary) -> void:
	world.runtime.center = ChunkCoord.create(centre.x,centre.y)
	director._process(0.0)
	var active := int(world.runtime.config.get_value("active_radius"))
	var unload := int(world.runtime.config.get_value("unload_radius"))
	for key: String in resident.keys():
		var at: ChunkCoord = resident[key]
		if maxi(absi(at.x-centre.x),absi(at.y-centre.y))<=unload: continue
		resident.erase(key)
		(world.terrain[key] as Node).free()
		world.terrain.erase(key)
		director._on_chunk_evicted(key)
	for x in range(centre.x-active,centre.x+active+1):
		for y in range(centre.y-active,centre.y+active+1):
			var coord := ChunkCoord.create(x,y)
			var key := ChunkRuntimeCoordinator.key_for(coord)
			if resident.has(key): continue
			resident[key] = coord
			world.terrain[key] = Node.new()
			director._on_chunk_resident(key,coord)
	# The frames until the next move: the ring plans what is still waiting (KindsAhead.budget_usec).
	while director.ahead.pending()>0: director._process(0.0)

## Seed 1 walked out and back: nothing a resident chunk asked for was missing from the ring.
func walk() -> void:
	CreatureLibraries.clear()
	KindsAhead.forget_notes()
	var world := _world()
	var director := _director(world)
	var resident := {}
	var reach := int(world.runtime.config.get_value("active_radius"))+KindsAhead.RINGS
	var centre := START
	_step(director,world,centre,resident)
	var first := _planned(director,centre,reach)
	var owned := true
	for root: String in first: owned = owned and CreatureLibraries.owned_by(root,director,KindsAhead.ROLE)
	_check(owned and director.ahead.planned.size()==(2*reach+1)*(2*reach+1),"the ring owns what the %d chunks round the centre plan (%d libraries)" % [director.ahead.planned.size(),first.size()])
	for step in range(OUT_CHUNKS):
		centre.x += 1
		_step(director,world,centre,resident)
	_check(KindsAhead.unplanned.is_empty(),"on the way out every library a resident chunk asked for was owned ahead (a first encounter; unplanned: %s)" % ", ".join(KindsAhead.unplanned))
	# The ring owns exactly what its chunks plan: the kinds of the start that nothing near plans now
	# are let go, and released after the grace.
	var now_planned := _planned(director,centre,reach)
	var exact := true
	var left: Array[String] = []
	for root: String in first.keys()+now_planned.keys():
		exact = exact and CreatureLibraries.owned_by(root,director,KindsAhead.ROLE)==now_planned.has(root)
		if not now_planned.has(root) and not left.has(root): left.append(root)
	_check(exact,"the ring owns exactly what its chunks plan now (%d libraries, %d left behind)" % [now_planned.size(),left.size()])
	CreatureLibraries.sweep(1000.0,true)
	CreatureLibraries.sweep(1000.0+RELEASE_AFTER_S,true)
	var released := left.all(func(root: String) -> bool: return CreatureLibraries.released.has(root))
	_check(not left.is_empty() and released,"what only the start planned is released after the grace (%s)" % ", ".join(left))
	for step in range(BACK_CHUNKS):
		centre.x -= 1
		_step(director,world,centre,resident)
	_check(KindsAhead.unplanned.is_empty(),"on the way back every released kind was owned again before its chunk was resident (a return; unplanned: %s)" % ", ".join(KindsAhead.unplanned))
	_check(KindsAhead.waits.is_empty(),"a headless run never waits for a load (waits: %s)" % ", ".join(KindsAhead.waits))
	# A Slime site's biome before its chunk is resident is the one its resident
	# cell carries: the generated chunk's surface there (TerrainPresenter._cells).
	var sites := 0
	var same := 0
	for x in range(START.x-BACK_CHUNKS,START.x+OUT_CHUNKS+1):
		for y in range(START.y-reach,START.y+reach+1):
			var coord := ChunkCoord.create(x,y)
			var site := SlimeHabitat.site(world.runtime.seed,coord)
			if site.is_empty(): continue
			sites += 1
			var cell := Vector2i(floori(float(site.x)/TerrainPresenter.CELL_METRES),floori(float(site.z)/TerrainPresenter.CELL_METRES))
			var surface := ""
			for generated: Surface in world.runtime.generator.generate(coord).surfaces:
				if Vector2i(coord.x*8+int(generated.address.cell_x),coord.y*8+int(generated.address.cell_y))==cell: surface = generated.material_id
			if director.planned_biome(Vector3(site.x,0.0,site.z))==surface and not surface.is_empty(): same += 1
	_check(sites>0 and same==sites,"a Slime site's biome before its chunk is resident is the one its cell carries (%d of %d sites)" % [same,sites])
	director.clear()
	_check(director.ahead.planned.is_empty() and not first.keys().any(func(root: String) -> bool: return CreatureLibraries.owned_by(root,director,KindsAhead.ROLE)),
		"a cleared director lets go of its ring")
	for key: String in world.terrain: (world.terrain[key] as Node).free()
	world.terrain.clear()
	_free(director)
	world.free()

## The ring over frames (user 2026-10-26: a crossing's whole row planned in
## one frame was a hitch; Codex): with no time left a move plans one chunk a
## frame; a chunk about to be resident is planned and its
## kinds owned at once (nothing unplanned); the frames after it plan the rest.
func frames() -> void:
	CreatureLibraries.clear()
	KindsAhead.forget_notes()
	var world := _world()
	var director := _director(world)
	var centre := START
	var resident := {}
	_step(director,world,centre,resident)
	director.ahead.budget_usec = 0
	centre.x += 1
	# The new row's fish plans kept before (workers() reads the ring that waits for them).
	var reach_now := int(world.runtime.config.get_value("active_radius"))+KindsAhead.RINGS
	for y in range(centre.y-reach_now,centre.y+reach_now+1): FishHabitat.plan(world.runtime.generator,ChunkCoord.create(centre.x+reach_now,y))
	world.runtime.center = ChunkCoord.create(centre.x,centre.y)
	var before := director.ahead.planned.duplicate()
	director._process(0.0)
	var waiting := director.ahead.pending()
	var first_planned := director.ahead.planned.keys().filter(func(key: String) -> bool: return not before.has(key)).size()
	_check(first_planned==1 and waiting>0,"with no time left a move plans one chunk a frame (%d planned, %d waiting)" % [first_planned,waiting])
	# The resident area moves one chunk: its new row becomes resident before the ring planned it.
	var active := int(world.runtime.config.get_value("active_radius"))
	var arrived := 0
	for y in range(centre.y-active,centre.y+active+1):
		var coord := ChunkCoord.create(centre.x+active,y)
		var key := ChunkRuntimeCoordinator.key_for(coord)
		if resident.has(key): continue
		resident[key] = coord
		world.terrain[key] = Node.new()
		director._on_chunk_resident(key,coord)
		arrived += 1
	_check(arrived>0 and KindsAhead.unplanned.is_empty(),"a chunk about to be resident is planned at once: nothing unplanned (%d arrived; unplanned: %s)" % [arrived,", ".join(KindsAhead.unplanned)])
	var frames := 0
	while director.ahead.pending()>0 and frames<waiting+1:
		director._process(0.0)
		frames += 1
	var reach := int(world.runtime.config.get_value("active_radius"))+KindsAhead.RINGS
	_check(director.ahead.pending()==0 and director.ahead.planned.size()==(2*reach+1)*(2*reach+1),"the frames after it plan the rest (%d frames, %d chunks)" % [frames,director.ahead.planned.size()])
	director.clear()
	for key: String in world.terrain: (world.terrain[key] as Node).free()
	world.terrain.clear()
	_free(director)
	world.free()

## The ring's fish plans on workers (FishSpawner.prepare; 2026-10-29: a
## chunk's water scan on the main thread cost 5 to 8 ms a frame after every
## crossing): a move to chunks whose plans are not kept plans none of them in
## its frame and starts each one's plan on a worker; the frames after plan
## them all once the workers are done; the workers' plans are the main
## thread's; nothing unplanned, no task left behind.
func workers() -> void:
	CreatureLibraries.clear()
	KindsAhead.forget_notes()
	FishHabitat._plans.clear()
	var world := _world()
	var director := _director(world)
	var centre := START
	var resident := {}
	_step(director,world,centre,resident)
	var reach := int(world.runtime.config.get_value("active_radius"))+KindsAhead.RINGS
	# A move whose new row holds fish (its plans made here are not kept).
	var way := Vector2i.ZERO
	var row: Array[ChunkCoord] = []
	for side: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		row = _row(centre+side,side,reach)
		if row.any(func(coord: ChunkCoord) -> bool: return not FishHabitat._plan(world.runtime.generator,coord).is_empty()):
			way = side
			break
	_check(way!=Vector2i.ZERO,"a row next to the start holds fish")
	centre += way
	world.runtime.center = ChunkCoord.create(centre.x,centre.y)
	director._process(0.0)
	var planned_now := row.filter(func(coord: ChunkCoord) -> bool: return director.ahead.planned.has(ChunkRuntimeCoordinator.key_for(coord))).size()
	_check(planned_now==0 and director.fishes._making.size()==row.size() and director.ahead.pending()==row.size(),
		"a move plans no chunk before its fish plan is kept and makes the %d plans on workers (%d planned, %d made, %d waiting)" % [row.size(),planned_now,director.fishes._making.size(),director.ahead.pending()])
	var frames := 0
	var began := Time.get_ticks_msec()
	while director.ahead.pending()>0 and Time.get_ticks_msec()-began<WORKERS_WAIT_MSEC:
		director._process(0.0)
		frames += 1
	_check(director.ahead.pending()==0 and director.ahead.planned.size()==(2*reach+1)*(2*reach+1) and director.fishes._making.is_empty(),
		"the frames after it plan them once the workers are done (%d frames, %d chunks, %d tasks left)" % [frames,director.ahead.planned.size(),director.fishes._making.size()])
	var same := 0
	var fish := 0
	for coord: ChunkCoord in row:
		var kept := FishHabitat.plan(world.runtime.generator,coord)
		fish += kept.size()
		if var_to_str(kept)==var_to_str(FishHabitat._plan(world.runtime.generator,coord)): same += 1
	_check(same==row.size() and fish>0,"the workers' plans are the main thread's (%d of %d chunks, %d groups)" % [same,row.size(),fish])
	# The row becomes resident: nothing it asks for was missing from the ring.
	centre += way
	_step(director,world,centre,resident)
	_check(KindsAhead.unplanned.is_empty(),"nothing a resident chunk asked for was missing (unplanned: %s)" % ", ".join(KindsAhead.unplanned))
	director.clear()
	_check(director.fishes._making.is_empty(),"a cleared director leaves no fish plan task behind")
	for key: String in world.terrain: (world.terrain[key] as Node).free()
	world.terrain.clear()
	_free(director)
	world.free()

## The ring's new row when its centre moved one chunk `way` to `centre`.
func _row(centre: Vector2i, way: Vector2i, reach: int) -> Array[ChunkCoord]:
	var row: Array[ChunkCoord] = []
	var across := Vector2i(absi(way.y),absi(way.x))
	for index in range(-reach,reach+1):
		var at := centre+way*reach+across*index
		row.append(ChunkCoord.create(at.x,at.y))
	return row

## Without the ring every residency request is noted: the guard is red on the code before it.
func guard() -> void:
	CreatureLibraries.clear()
	KindsAhead.forget_notes()
	var world := _world()
	var director := _director(world)
	var resident := {}
	KindsAhead.enabled = false
	_step(director,world,START,resident)
	KindsAhead.enabled = true
	_check(not KindsAhead.unplanned.is_empty(),"without the ring a resident chunk's requests are noted (%d)" % KindsAhead.unplanned.size())
	for key: String in world.terrain: (world.terrain[key] as Node).free()
	world.terrain.clear()
	_free(director)
	world.free()
	KindsAhead.forget_notes()

## A cave's director has its plan from the mounting, a fallen-back world streams nothing: no ring.
## A stage streams round its centre alone: its resident area is planned, nothing beyond.
func idle() -> void:
	CreatureLibraries.clear()
	var world := _world()
	var director := _director(world)
	world.runtime.center = ChunkCoord.create(START.x,START.y)
	world.cave = CaveLayout.new()
	director.ahead.follow()
	_check(director.ahead.planned.is_empty(),"a cave lays no ring")
	world.cave = null
	world.status = "FAILED_FALLBACK"
	director.ahead.follow()
	_check(director.ahead.planned.is_empty(),"a fallen-back world lays no ring")
	world.status = "LOADING"
	world.stage_biome = "grass"
	director.ahead.follow()
	var active := int(world.runtime.config.get_value("active_radius"))
	_check(director.ahead.planned.size()==(2*active+1)*(2*active+1),"a stage plans its resident area alone (%d chunks)" % director.ahead.planned.size())
	_free(director)
	world.free()

## A request that waits for its load in a run with loader threads is noted with its wait; one whose
## library is held already is not.
func waits() -> void:
	KindsAhead.forget_notes()
	var world := _world()
	var director := _director(world)
	root.add_child(director.frame_loader)
	var folder := PROBE_FOLDER % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder+CreatureFrameLoader.LIBRARY_FILE,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	var held := [false]
	director._ask("probe/0,0",[Moosling.DATA_ROOT] as Array[String],func() -> void: held[0] = true)
	_check(held[0] and KindsAhead.waits.is_empty(),"a request whose library is loaded runs at once and is not noted")
	director.frame_loader.threaded = true
	var answered := [false]
	director._ask("probe/0,0",[folder] as Array[String],func() -> void: answered[0] = true)
	_check(not answered[0] and KindsAhead.open.size()==1 and KindsAhead.report().contains("still waiting 1"),"a request still waiting is reported as such")
	var waited := Time.get_ticks_msec()
	while not answered[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	_check(answered[0] and KindsAhead.waits.size()==1 and KindsAhead.waits[0].begins_with(folder+"@probe/0,0: ") and KindsAhead.open.is_empty(),"a request that waited for its load is noted with its wait (%s)" % ", ".join(KindsAhead.waits))
	_check(KindsAhead.unplanned.has(folder+"@probe/0,0"),"and a root the ring did not hold is noted as unplanned")
	CreatureLibraries.release(folder)
	DirAccess.remove_absolute(folder+CreatureFrameLoader.LIBRARY_FILE)
	DirAccess.remove_absolute(folder)
	director.frame_loader.queue_free()
	await process_frame
	director.fragments.free()
	director.fishes.free()
	director.free()
	world.free()
	KindsAhead.forget_notes()

## The world's reveal waits for the start's creature libraries (2026-10-16): the director reads as a
## source of the load's warm-up phase; a ring not laid, a library loading or Slime sites whose forms are
## not named yet hold it, a library that failed does not (the reveal never hangs on it), and nothing
## holds it where no ring can be laid or the director is kept off (a stage). The App gives the load its
## director.
func start_gate() -> void:
	CreatureLibraries.clear()
	KindsAhead.forget_notes()
	var world := _world()
	var director := _director(world)
	_check(director.counters()==Vector2i.ZERO,"with no streaming centre nothing holds the reveal")
	world.runtime.center = ChunkCoord.create(START.x,START.y)
	var laid := director.counters()
	_check(director.ahead.centre!="","the reading lays the ring itself when the director's frame has not come yet")
	_check(laid.y>0 and laid.x==laid.y,"once its libraries are loaded the ring holds nothing (%s)" % str(laid))
	director.process_mode = Node.PROCESS_MODE_DISABLED
	_check(director.counters()==Vector2i.ZERO,"a director kept off (a stage) holds nothing")
	director.process_mode = Node.PROCESS_MODE_INHERIT
	var resident := {}
	_step(director,world,START,resident)
	director.ahead._sites["probe"] = {}
	_check(director.counters().y==laid.y+1,"Slime sites whose forms are not named yet hold the reveal")
	CreatureFrameLoader.failed_roots.append(SlimeMotion.DATA_ROOT)
	_check(director.counters()==laid,"unless the plain Slime failed: then they never will be")
	CreatureFrameLoader.failed_roots.erase(SlimeMotion.DATA_ROOT)
	director.ahead._sites.clear()
	root.add_child(director.frame_loader)
	director.frame_loader.threaded = true
	var folder := PROBE_FOLDER % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder+CreatureFrameLoader.LIBRARY_FILE,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	# A run with loader threads from here: the probe alone is planned (what the headless loader built is no
	# library of this loader's).
	director.ahead.planned = {"probe":[folder] as Array[String]}
	director.ahead._own()
	var loading := director.counters()
	_check(loading.x<loading.y,"a library still loading holds the reveal (%s)" % str(loading))
	# Released while the load waits (its waiting calls dropped), with the centre standing: asked anew.
	CreatureLibraries.release(folder)
	director.counters()
	_check(CreatureLibraries.owned_by(folder,director,KindsAhead.ROLE),"a library released while the reveal waits is asked anew, the centre standing (Codex read q)")
	var waited := Time.get_ticks_msec()
	while not director.frame_loader.loaded(folder) and Time.get_ticks_msec()-waited<20000: await process_frame
	_check(director.frame_loader.failed(folder) and director.counters().x==director.counters().y,"a library that failed counts as done: the reveal does not hang on it (%s)" % str(director.counters()))
	CreatureFrameLoader.failed_roots.erase(folder)
	KindsAhead.enabled = false
	_check(director.counters()==Vector2i.ZERO,"without the ring nothing holds the reveal")
	KindsAhead.enabled = true
	world.cave = CaveLayout.new()
	_check(director.counters()==Vector2i.ZERO,"a cave's ring holds nothing (its passage waits for its own libraries)")
	world.cave = null
	var app_source := FileAccess.get_file_as_string("res://scripts/presentation/app.gd")
	_check(app_source.contains("load_job.warm_sources.append(mobs)"),"the App gives the load its director as a source of the warm-up phase")
	director.ahead.planned.clear()
	director.ahead._own()
	CreatureLibraries.release(folder)
	DirAccess.remove_absolute(folder+CreatureFrameLoader.LIBRARY_FILE)
	DirAccess.remove_absolute(folder)
	for key: String in world.terrain: (world.terrain[key] as Node).free()
	world.terrain.clear()
	director.ahead.clear()
	director.frame_loader.queue_free()
	await process_frame
	director.fragments.free()
	director.fishes.free()
	director.free()
	world.free()
	KindsAhead.forget_notes()

func run() -> void:
	walk()
	frames()
	workers()
	guard()
	idle()
	await waits()
	await start_gate()
	CreatureLibraries.clear()
	print("KINDS AHEAD: %d checks, %d failures" % [checks,failures.size()])
	print("KINDS_AHEAD %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
