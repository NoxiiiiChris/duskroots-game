extends SceneTree
## Structure chunks through the world's jobs (A4.8 part 8, build-rework.md
## §2.9, performance rule 7), headless, with a slice of 0 (one item a step):
##   * an admitted chunk is built over several jobs outside the tree (a
##     block, a collision row a step) and comes in whole in the last one,
##     its mesh and its collision together; it is walkable only then; one
##     evicted before its terrain came in frees its build;
##   * an edit keeps the chunk's old root until its new one swaps in; a newer
##     edit discards a build on its way, an eviction and a door's swing too
##     (its root is freed);
##   * an edit rebuilds the chunks within LOOK_REACH of it, its own first;
##   * a new cut swaps its chunks and its globals in in one job, the caps of
##     the ground in front of a cellar inside its chunk, and the rift tool's
##     rays follow the cut shown; a cut shown at once sets the globals in the
##     call; a terrain swap under the cut rebuilds the caps it shows (a pit
##     takes its crown) and sends a build that read the old ground again; a
##     chunk admitted but not resident joins a cut's batch and keeps a build
##     when a newer cut closes it;
##   * a lamp built outside the tree lights once its chunk is in;
##   * rebuild_all reaches a resident chunk that had no root; a chunk left
##     empty loses its root.

const SEED := "1"
const ACTOR := "tester"
## Plate levels (steps): the blocks' bottom, their thickness.
const LEVEL := 40
const THICK := 2
## A home's room and floor, the land round it (steps; a cellar).
const LOW := Vector2i(10,10)
const HIGH := Vector2i(13,12)
const FLOOR := 20
const LAND := 40
const GROUND_MARGIN := 20
## A column in the middle of chunk (0, 0) and one beside its +x edge.
const MIDDLE := Vector2i(16,16)
const EDGE := Vector2i(StructureLayer.CHUNK_COLUMNS-1,16)
## A chunk far from everything here.
const FAR := Vector2i(5,5)
## Rows of blocks a chunk's first build lays (one collision row each).
const ROWS := 4
## Jobs a test lets run at most (a guard against a build that never ends).
const MAX_JOBS := 10000
## A hair (m) for a crown's centre.
const HAIR := 0.01

var checks := 0
var failures := 0
var _revision := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_residency()
	_edits()
	_reach()
	_cut()
	_cancel()
	_lamp()
	_reload()
	print("STRUCTURE CHUNK TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A world with no streaming (not in the tree) and its presenter in the tree,
## the chunks round (0, 0) resident; the land a cellar's ground.
func _world() -> GeneratedWorld:
	var world := GeneratedWorld.new()
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(world.edits,TerrainNaturalField.create(generator))
	for z in range(LOW.y-GROUND_MARGIN,HIGH.y+GROUND_MARGIN):
		for x in range(LOW.x-GROUND_MARGIN,HIGH.x+GROUND_MARGIN):
			var room := x>=LOW.x and x<=HIGH.x and z>=LOW.y and z<=HIGH.y
			authority.edits.set_column(Vector2i(x,z),Vector3i(FLOOR if room else LAND,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	world.authority = authority
	world.builds = StructureAuthority.create(world.structures,authority)
	var view := StructurePresenter.new()
	root.add_child(view)
	view.configure(world)
	view.slice_usec = 0
	world.structure_view = view
	for cy in range(-1,2):
		for cx in range(-1,2): world.terrain[_key(Vector2i(cx,cy))] = true
	return world

func _close(world: GeneratedWorld) -> void:
	world.jobs.clear()
	world.structure_view.free()
	world.builds.release()
	world.free()

static func _key(chunk: Vector2i) -> String:
	return ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))

func _plate(world: GeneratedWorld, column: Vector2i, bottom: int = LEVEL) -> Vector3i:
	_revision += 1
	world.structures.put_plate(column,bottom,StructureLayer.make_plate(MaterialRegistry.index_of("stone"),THICK,0),_revision)
	return Vector3i(column.x,bottom,column.y)

func _piece(world: GeneratedWorld, kind: String, column: Vector2i, data: Dictionary) -> Dictionary:
	_revision += 1
	var value := {"id":"%s:%d:%d:%d" % [kind,column.x,LEVEL,column.y],"kind":kind,"column":column,"level":LEVEL,"rot":0,"owner":ACTOR,"data":data}
	world.structures.put_piece(value,_revision)
	return value

## Runs the waiting jobs one by one (at most `limit`); how many ran.
func _run(world: GeneratedWorld, limit: int = MAX_JOBS) -> int:
	var ran := 0
	while not world.jobs.waiting.is_empty() and ran<limit:
		var entry: Dictionary = world.jobs.waiting.pop_front()
		(entry.job as Callable).call()
		ran += 1
	return ran

static func _shapes(root: Node3D) -> int:
	var count := 0
	for body: String in ["Body","Pieces"]:
		if root.has_node(body): count += root.get_node(body).get_child_count()
	return count

func _residency() -> void:
	var world := _world()
	var view := world.structure_view
	var key := _key(Vector2i.ZERO)
	# Four blocks on four rows: their collision comes a row a step.
	for z in range(ROWS): _plate(world,MIDDLE+Vector2i(0,z))
	_piece(world,"chest",MIDDLE+Vector2i(2,0),{})
	var ground := StaticBody3D.new()
	ground.set_meta("staging",false)
	view.admit(Vector2i.ZERO,key)
	check(not view._chunks.has(key) and world.jobs.waiting.size()==1,"an admitted chunk is not built in the frame it arrives: one job waits")
	check(not world._settled_chunk(key,ground),"and it is not walkable while its structures build (Codex 2026-10-23)")
	var ran := 0
	var shown_at := -1
	while not world.jobs.waiting.is_empty() and ran<MAX_JOBS:
		_run(world,1)
		ran += 1
		if shown_at<0 and view._chunks.has(key): shown_at = ran
	check(ran>=ROWS*2 and shown_at==ran,"it is built over %d jobs (a block, a collision row a step) and comes in with the last one (%d)" % [ran,shown_at])
	check(world._settled_chunk(key,ground),"then it is walkable")
	var chunk: Node3D = view._chunks.get(key)
	check(chunk!=null and chunk.is_inside_tree() and chunk.has_node("Mesh") and _shapes(chunk)>ROWS and chunk.has_node("Chest"),
		"its mesh, its pieces and its collision come in together")
	# A chunk that leaves before its terrain came in takes its build along.
	var early := _key(Vector2i(0,1))
	_plate(world,Vector2i(MIDDLE.x,StructureLayer.CHUNK_COLUMNS+2))
	view.admit(Vector2i(0,1),early)
	_run(world,1)
	var partial: Node3D = (view._builds[early] as StructureChunkBuild).root
	world.jobs.drop(early)
	view.evicted(early)
	check(not view.building(early) and not is_instance_valid(partial),"a chunk evicted before its terrain came in frees its build")
	ground.free()
	_close(world)

func _edits() -> void:
	var world := _world()
	var view := world.structure_view
	var key := _key(Vector2i.ZERO)
	_plate(world,MIDDLE)
	view.admit(Vector2i.ZERO,key)
	_run(world)
	var before: Node3D = view._chunks.get(key)
	var added := _plate(world,MIDDLE+Vector2i(1,0))
	world.structures_changed.emit({"plates":[added]})
	check(view._chunks.get(key)==before and not world.jobs.waiting.is_empty(),"an edit's chunk keeps its old root while its new one is built")
	_run(world,1)
	check(view._chunks.get(key)==before,"also after a step")
	_run(world)
	var after: Node3D = view._chunks.get(key)
	check(after!=null and after!=before and not before.is_inside_tree(),"the new root comes in and the old one leaves the tree in the same job")
	# A newer edit discards the build on its way.
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(2,0))]})
	_run(world,1)
	var partial: Node3D = (view._builds[key] as StructureChunkBuild).root
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(3,0))]})
	check(not is_instance_valid(partial),"a newer edit frees the root of the build on its way")
	_run(world)
	check(view._chunks.get(key)!=after and view._builds.is_empty(),"and its own build comes in")
	# An eviction frees the build on its way.
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(4,0))]})
	_run(world,1)
	partial = (view._builds[key] as StructureChunkBuild).root
	world.jobs.drop(key)
	view.evicted(key)
	check(not is_instance_valid(partial) and not view._chunks.has(key) and not view._builds.has(key),"an eviction frees the build on its way and the chunk's root")
	_run(world)
	# A door swung while a build of its chunk is on its way: that build goes,
	# the one after it holds the door as it is now.
	view.admit(Vector2i.ZERO,key)
	_run(world)
	var door := _piece(world,"door",MIDDLE+Vector2i(0,4),{"open":false})
	world.structures_changed.emit({"placed":[door.id]})
	_run(world)
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(5,0))]})
	_run(world,1)
	partial = (view._builds[key] as StructureChunkBuild).root
	door.data.open = true
	world.structures_changed.emit({"piece":door})
	var again: StructureChunkBuild = view._builds.get(key)
	check(not is_instance_valid(partial) and again!=null and again.held,"a door's swing sends a build on its way again, held back")
	# An edit while it swings: the build that replaces it stays held back.
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(1,1))]})
	var replaced: StructureChunkBuild = view._builds.get(key)
	check(replaced!=again and replaced.held,"a build replacing it stays held back (Codex 2026-10-23)")
	# The door swung back before the first swing ended: the newest lets go.
	var first_swing: int = view._swings[key]
	door.data.open = false
	world.structures_changed.emit({"piece":door})
	var second_swing: int = view._swings[key]
	var swinging: Node3D = view._chunks.get(key)
	_run(world)
	var last: StructureChunkBuild = view._builds.get(key)
	check(last!=null and last.done() and last.held and view._chunks.get(key)==swinging,"done, it waits while the door swings")
	view._swung(Vector2i.ZERO,first_swing)
	check(view._chunks.get(key)==swinging and view.building(key),"the first swing's end does not let it go while the second plays")
	view._swung(Vector2i.ZERO,second_swing)
	check(view._chunks.get(key)!=swinging and not view.building(key),"the newest swing's end does")
	# A door swung with no build on its way: a build an edit starts while it
	# swings is held back too.
	door.data.open = true
	world.structures_changed.emit({"piece":door})
	check(not view.building(key),"a swing alone starts no build")
	var swing: int = view._swings[key]
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(1,2))]})
	var during: StructureChunkBuild = view._builds.get(key)
	swinging = view._chunks.get(key)
	_run(world)
	check(during!=null and during.held and during.done() and view._chunks.get(key)==swinging,"a build started while a door swings waits for the swing")
	view._swung(Vector2i.ZERO,swing)
	check(view._chunks.get(key)!=swinging and not view.building(key),"and comes in once it has played")
	# A chunk left empty loses its root.
	var removed: Array = []
	for at: Vector3i in world.structures.plates_in(Vector2i.ZERO).keys():
		_revision += 1
		world.structures.remove_plate(Vector2i(at.x,at.z),at.y,_revision)
		removed.append(at)
	_revision += 1
	world.structures.remove_piece(str(door.id),_revision)
	world.structures_changed.emit({"plates":removed,"removed_pieces":[door]})
	_run(world)
	check(not view._chunks.has(key),"a chunk left empty has no root")
	_close(world)

func _reach() -> void:
	var world := _world()
	var view := world.structure_view
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE)]})
	var queued: Array = world.jobs.waiting.map(func(entry: Dictionary) -> String: return entry.chunk)
	check(queued==[_key(Vector2i.ZERO)],"an edit in the middle of a chunk rebuilds that chunk alone: %s" % [queued])
	_run(world)
	world.structures_changed.emit({"plates":[_plate(world,EDGE)]})
	queued = world.jobs.waiting.map(func(entry: Dictionary) -> String: return entry.chunk)
	check(queued.size()==2 and queued[0]==_key(Vector2i.ZERO) and queued.has(_key(Vector2i(1,0))),
		"one at its edge also the chunk beside it, its own first: %s" % [queued])
	check(view._builds.size()==2,"each with a build of its own")
	_close(world)

func _cut() -> void:
	var world := _world()
	var view := world.structure_view
	var cutaway := view.cutaway
	# Blocks in two chunks the cut reaches; both come in with its globals.
	var near := Vector2i(StructureLayer.CHUNK_COLUMNS+2,HIGH.y)
	_plate(world,MIDDLE,LAND)
	_plate(world,near,LAND)
	for chunk: Vector2i in [Vector2i.ZERO,Vector2i(1,0)]: view.admit(chunk,_key(chunk))
	_run(world)
	CutawayGlobals.put(&"cutaway_rect",Vector4.ZERO)
	var before := {}
	for key: String in view._chunks: before[key] = view._chunks[key]
	var later := Vector2i(-1,1)
	world.terrain.erase(_key(later))
	cutaway.set_room({"low":LOW,"high":HIGH,"floor":FLOOR})
	var wanted := cutaway.cut
	check(not wanted.is_empty() and int(wanted.reach)>0 and cutaway._shown.is_empty(),"a cellar's cut is wanted, not shown yet")
	# A chunk of the cut admitted while it waits joins its batch.
	world.terrain[_key(later)] = true
	var pending := view._batch.pending
	view.admit(later,_key(later))
	check((view._builds[_key(later)] as StructureChunkBuild).batch==view._batch and view._batch.pending==pending+1,
		"a chunk admitted while the cut waits joins its batch (Codex 2026-10-23)")
	check(CutawayGlobals.value(&"cutaway_rect",Vector4.ZERO)==Vector4.ZERO,"its globals wait for its chunks")
	var front := HIGH+Vector2i.ONE*(1+int(wanted.reach))
	var top := float(FLOOR+StructureCutaway.CUT_STEPS)*TerrainEdits.STEP_METRES
	var over := Vector3((front.x+0.5)*TerrainEdits.COLUMN_METRES,top+HAIR*10.0,(front.y+0.5)*TerrainEdits.COLUMN_METRES)
	check(not cutaway.hides(over),"the rift tool's rays meet what it would hide while it waits (Codex 2026-10-23)")
	var ran := 0
	var changed_at := {}
	var shown_at := -1
	while not world.jobs.waiting.is_empty() and ran<MAX_JOBS:
		_run(world,1)
		ran += 1
		for key: String in before:
			if not changed_at.has(key) and view._chunks.get(key)!=before[key]: changed_at[key] = ran
		if shown_at<0 and not cutaway._shown.is_empty(): shown_at = ran
	check(ran>1 and changed_at.size()==2 and changed_at.values().all(func(at: int) -> bool: return at==shown_at),
		"its chunks swap in with its globals in one job: %s at %d of %d" % [changed_at,shown_at,ran])
	check(CutawayGlobals.value(&"cutaway_rect",Vector4.ZERO)==StructureCutaway.globals_of(wanted)[&"cutaway_rect"] and cutaway.hides(over),
		"then its globals are set and the rays pass through it")
	var home: Node3D = view._chunks.get(_key(Vector2i.ZERO))
	var caps: MeshInstance3D = home.get_node_or_null(StructureChunkBuild.CAPS_NODE) if home!=null else null
	check(caps!=null and _crown_at(caps,front,top),"the land cut in front of the cellar is crowned inside its chunk")
	# A swap beyond the cut leaves the caps; the pit's swap takes its crown.
	world.authority.edits.set_column(front,Vector3i(FLOOR,TerrainEdits.HARD,TerrainEdits.NO_WATER),2)
	cutaway.ground_swapped(FAR)
	check(home.get_node_or_null(StructureChunkBuild.CAPS_NODE)==caps,"a terrain swap beyond the cut leaves its caps")
	cutaway.ground_swapped(StructureLayer.chunk_of(front))
	var recapped: MeshInstance3D = home.get_node_or_null(StructureChunkBuild.CAPS_NODE)
	check(recapped!=null and recapped!=caps and not _crown_at(recapped,front,top),"the pit's terrain swap takes its crown at once")
	# A build on its way that read the ground for its caps before a swap is
	# built again: it would bring a stale crown in.
	world.structures_changed.emit({"plates":[_plate(world,MIDDLE+Vector2i(1,0),LAND)]})
	var going: StructureChunkBuild = view._builds.get(_key(Vector2i.ZERO))
	while going!=null and not going.read_caps() and not world.jobs.waiting.is_empty(): _run(world,1)
	check(going!=null and going.read_caps() and view._builds.get(_key(Vector2i.ZERO))==going,"a build reads the caps' ground")
	cutaway.ground_swapped(StructureLayer.chunk_of(front))
	check(view._builds.get(_key(Vector2i.ZERO))!=going and view.building(_key(Vector2i.ZERO)),"a terrain swap after that sends it on its way again")
	_run(world)
	# A cut shown at once: the globals go in the call.
	cutaway.set_room({"low":LOW,"high":HIGH,"floor":FLOOR+1})
	cutaway.set_room({},true)
	check(cutaway._shown.is_empty() and cutaway.cut.is_empty() and CutawayGlobals.value(&"cutaway_rect",Vector4.ONE)==Vector4.ZERO,
		"a cut let go at once leaves the globals in the call, a cut still waiting with it")
	_run(world)
	check(cutaway._shown.is_empty() and not view._chunks.get(_key(Vector2i.ZERO)).has_node(StructureChunkBuild.CAPS_NODE),"and its chunks follow without caps")
	_close(world)

## A chunk admitted (its terrain's visual in, GeneratedWorld._admit) and not
## resident yet when a cut changes: it joins the cut's batch; a newer cut
## closing the batch while it holds the chunk's finished build builds it
## again, and the chunk is walkable only once that is in (Codex 2026-10-23).
func _cancel() -> void:
	var world := _world()
	var view := world.structure_view
	var later := Vector2i(0,1)
	var key := _key(later)
	_plate(world,Vector2i(MIDDLE.x,StructureLayer.CHUNK_COLUMNS+2),LAND)
	view.admit(later,key)
	view.cutaway.set_room({"low":LOW,"high":HIGH,"floor":FLOOR})
	var held: StructureChunkBuild = view._builds.get(key)
	check(held!=null and held.batch==view._batch,"a chunk admitted but not resident joins the cut's batch")
	while not world.jobs.waiting.is_empty() and not (view._builds.get(key) as StructureChunkBuild).parked: _run(world,1)
	check((view._builds.get(key) as StructureChunkBuild).parked and view._batch.open,"its build waits for the batch")
	view.cutaway.set_room({},true)
	check(view.building(key) and not (view._builds.get(key) as StructureChunkBuild).parked,"a newer cut builds it again instead of leaving it without a build")
	_run(world)
	var ground := StaticBody3D.new()
	ground.set_meta("staging",false)
	check(view._chunks.has(key) and world._settled_chunk(key,ground),"and it comes in, walkable then")
	ground.free()
	_close(world)

## Whether `caps` crown a column at height `y`: its centre vertex, facing up.
static func _crown_at(caps: MeshInstance3D, column: Vector2i, y: float) -> bool:
	var centre := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,y,(column.y+0.5)*TerrainEdits.COLUMN_METRES)
	for surface in range(caps.mesh.get_surface_count()):
		var arrays := caps.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index in range(points.size()):
			if normals[index].y>0.5 and points[index].distance_to(centre)<HAIR*2.0: return true
	return false

func _lamp() -> void:
	var world := _world()
	var view := world.structure_view
	var key := _key(Vector2i.ZERO)
	_piece(world,"lamp",MIDDLE,{})
	view.admit(Vector2i.ZERO,key)
	while not world.jobs.waiting.is_empty():
		_run(world,1)
		# Frames pass while the chunk is built.
		view.piece_view.update_lights(0.0)
	view.piece_view.update_lights(0.0)
	var chunk: Node3D = view._chunks.get(key)
	var lights := chunk.find_children("*","OmniLight3D",true,false) if chunk!=null else []
	check(lights.size()==1 and (lights[0] as OmniLight3D).visible,"a lamp built outside the tree lights once its chunk is in")
	_close(world)

func _reload() -> void:
	var world := _world()
	var view := world.structure_view
	var key := _key(Vector2i(-1,0))
	_plate(world,Vector2i(-2,MIDDLE.y))
	check(not view._chunks.has(key),"a chunk given a block without a word has no root")
	view.rebuild_all()
	_run(world)
	check(view._chunks.has(key),"rebuild_all reaches it (a reload brings structures where none stood)")
	_close(world)
