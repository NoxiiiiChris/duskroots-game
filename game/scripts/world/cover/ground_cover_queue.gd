class_name GroundCoverQueue
extends RefCounted
## The cover's build queue (split out of GroundCoverField, 2026-10-11): the
## quadrants waiting for their cover, the ones whose tufts grow on workers,
## and the swap of a grown quadrant's node. A build is planned on the main
## thread, grown on a worker and finished on the main thread
## (GroundCoverBuild, performance package 4); the world runs the steps as
## jobs in its frame budget (next_build), the nearest quadrant first.
##
## The main thread's part is cut into short jobs (2026-10-27): the world
## checks its budget before a job, so a long one ran past it (cover jobs of
## up to 6.8 ms against 3 ms in play). Measured (bench_cover.gd): a
## quadrant's height grid, its rays, took 1.2 of its 1.8 ms at a lake, a
## layered set's columns up to 1.5 ms at the snow and ash of the start. So a
## quadrant is read a band of GRID_ROWS_PER_JOB grid rows a job, then its
## other inputs, then each layered set's columns a band of LAYER_ROWS_PER_JOB
## rows a job, then planned; a layer's mesh arrays are made on the worker
## (GroundCoverBuild.grow).
##
## In play one quadrant grows at a time. Behind the loading screen several
## do (GROWING_WHILE_LOADING): 49 quadrants at one a frame held the reveal
## for half a second after the world was READY. A quadrant's cover is a
## pure function of its inputs, so the order they finish in changes nothing.

const QUADRANT_METRES := GroundCoverField.QUADRANT_METRES
const SIGNATURE_META := GroundCoverField.SIGNATURE_META
## Quadrants growing on workers at once: in play, and behind the loading
## screen (the frame there has the time to plan and finish several).
const GROWING_IN_PLAY := 1
const GROWING_WHILE_LOADING := 4
## Rows of a quadrant's height grid read in one job (of grid_nodes, 22).
const GRID_ROWS_PER_JOB := 8
## Rows of a layered set's columns read in one job (of layer_rows, 22).
const LAYER_ROWS_PER_JOB := 11
const NONE := -1
## The names the cover's jobs run under (WorldJobs, the world step's
## diagnostics): a band of grid rows, the other inputs with the signature, a
## band of a layered set's columns, the plan, a grown quadrant's nodes.
const ROWS_JOB := WorldJobs.COVER+" rows"
const INPUTS_JOB := WorldJobs.COVER+" inputs"
const LAYER_JOB := WorldJobs.COVER+" layer"
const PLAN_JOB := WorldJobs.COVER+" plan"
const FINISH_JOB := WorldJobs.COVER+" finish"

var world: GeneratedWorld
var _queued: Dictionary = {}         # "chunk key|quadrant" -> [body, origin, quadrant, only when changed]
var _centres: Dictionary = {}        # "chunk key|quadrant" -> quadrant centre (x, z)
## The quadrants whose tufts grow on workers, in the order they were
## started: {id, task, plan, out, body, quadrant, signature, centre}.
var _growing: Array[Dictionary] = []
## The quadrant being read for its plan, {} without one: {id, key, body,
## origin, quadrant, when_changed, centre, grid, row (the grid's next one);
## once the grid is read also read (its GroundCoverInputs), signature,
## layers (the layered sets whose columns are still to read, the one read
## now last), layer_row (that set's next row) and columns (set -> its
## layer's columns)}.
var _reading: Dictionary = {}
## The layers each built quadrant's cover was grown with: its id ->
## [origin, surfaces]. Kept with the world, since the trail forgets them
## when another world enters the tree (tell_trail).
var _layers: Dictionary = {}

## Queues the cover of a chunk's quadrants (all four by default). With
## `when_changed` a quadrant is rebuilt only if what a neighbour can change
## about it did (GroundCoverInputs.signature); a queued plain build stays one.
func queue(body: StaticBody3D, coord: ChunkCoord, quadrants: Array = [0,1,2,3], when_changed: bool = false) -> void:
	var key: String = body.get_meta("chunk_key")
	for quadrant: int in quadrants:
		var origin := Vector2((coord.x*2+quadrant%2)*QUADRANT_METRES,(coord.y*2+quadrant/2)*QUADRANT_METRES)
		var id := _id(key,quadrant)
		_queued[id] = [body,origin,quadrant,when_changed and (not _queued.has(id) or bool(_queued[id][3]))]
		_centres[id] = origin+Vector2.ONE*QUADRANT_METRES*0.5

## Drops the queued builds of an evicted chunk (its body is freed, so a
## queued job could no longer be called).
func forget(key: String) -> void:
	for quadrant in range(4):
		_queued.erase(_id(key,quadrant))
		_centres.erase(_id(key,quadrant))
		_layers.erase(_id(key,quadrant))
	if _reading.get("key","")==key: _reading = {}

static func _id(key: String, quadrant: int) -> String:
	return "%s|%d" % [key,quadrant]

## Whether cover is still to come: queued, being read, or growing on a
## worker.
func has_queued() -> bool:
	return not _queued.is_empty() or not _reading.is_empty() or not _growing.is_empty()

## Whether next_build has work for this frame: a grown quadrant to finish,
## a quadrant being read, or a queued one while a worker is free for it.
func has_work() -> bool:
	if _grown()!=NONE or not _reading.is_empty(): return true
	return _growing.size()<_limit() and _startable()!=""

## Unbuilt quadrants whose centre lies within `metres` of `centre`.
func queued_within(centre: Vector2, metres: float) -> int:
	var count := 0
	for id: String in _centres:
		if (_centres[id] as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	for job: Dictionary in _growing:
		if (job.centre as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	if not _reading.is_empty() and (_reading.centre as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	return count

## The next step of the cover as a job {name, job}: a grown quadrant's
## nodes, else the next step of the quadrant being read (its grid's rows,
## its other inputs, a layered set's columns, its plan), else the start of
## the queued build nearest to the world focus (removed from the queue).
func next_build() -> Dictionary:
	var grown := _grown()
	if grown!=NONE: return {"name":FINISH_JOB,"job":_finish.bind(grown)}
	if _reading.is_empty():
		var id := _startable()
		var entry: Array = _queued[id]
		_reading = {"id":id,"key":id.get_slice("|",0),"body":entry[0],"origin":entry[1],"quadrant":entry[2],
			"when_changed":entry[3],"centre":_centres[id],"grid":GroundCover.unread_heights(entry[1],QUADRANT_METRES),"row":0}
		_queued.erase(id)
		_centres.erase(id)
	if int(_reading.row)<int(_reading.grid.nodes): return {"name":ROWS_JOB,"job":_read_rows}
	if not _reading.has("read"): return {"name":INPUTS_JOB,"job":_read_inputs}
	if not (_reading.layers as Array).is_empty(): return {"name":LAYER_JOB,"job":_read_layer}
	return {"name":PLAN_JOB,"job":_plan_read}

func clear_queue() -> void:
	_queued.clear()
	_centres.clear()
	_reading = {}
	# A started task is always waited for; its cover is dropped.
	for job: Dictionary in _growing: WorkerThreadPool.wait_for_task_completion(job.task)
	_growing.clear()

func _limit() -> int:
	return GROWING_WHILE_LOADING if world.behind_loading_screen else GROWING_IN_PLAY

## The first growing quadrant whose worker is done, NONE without one.
func _grown() -> int:
	for index in range(_growing.size()):
		if WorkerThreadPool.is_task_completed(_growing[index].task): return index
	return NONE

## The queued build nearest to the world focus that is not growing already
## (a quadrant queued again while it grows waits for its first build, so
## the later one is placed last), "" without one.
func _startable() -> String:
	var focus := Vector2(world.focus.x,world.focus.z)
	var id := ""
	var best := INF
	for key: String in _queued:
		var distance := (_centres[key] as Vector2).distance_squared_to(focus)
		if distance>=best or _is_growing(key): continue
		best = distance
		id = key
	return id

func _is_growing(id: String) -> bool:
	for job: Dictionary in _growing:
		if job.id==id: return true
	return false

## Reads the next band of the height grid of the quadrant being read; a
## quadrant whose chunk left meanwhile is dropped.
func _read_rows() -> void:
	if not _resident(_reading.body):
		_reading = {}
		return
	var to := mini(int(_reading.row)+GRID_ROWS_PER_JOB,int(_reading.grid.nodes))
	GroundCover.read_heights(world,_reading.body,_reading.grid,int(_reading.row),to)
	_reading.row = to

## The other inputs of the quadrant whose grid is read, and its signature:
## a quadrant queued `when_changed` whose signature stayed is dropped.
func _read_inputs() -> void:
	var body: Variant = _reading.body
	if not _resident(body):
		_reading = {}
		return
	var quadrant: int = _reading.quadrant
	var read := GroundCoverInputs.read(world,body,_reading.origin,QUADRANT_METRES,_reading.grid)
	var signature := GroundCoverInputs.signature(QUADRANT_METRES,read)
	if _reading.when_changed and (body as Node).has_meta(SIGNATURE_META+str(quadrant)) and int((body as Node).get_meta(SIGNATURE_META+str(quadrant)))==signature:
		_reading = {}
		return
	var layered := {}
	for cell: Variant in read.cells:
		if cell!=null and GroundCover.has_layer(cell[0]): layered[cell[0]] = true
	_reading.read = read
	_reading.signature = signature
	_reading.layers = layered.keys()
	_reading.layer_row = 0
	_reading.columns = {}

## The next band of rows of a layered set's columns of the quadrant being
## read; a set is done after its last row.
func _read_layer() -> void:
	if not _resident(_reading.body):
		_reading = {}
		return
	var layers: Array = _reading.layers
	var texture_set: String = layers.back()
	var rows := GroundCover.layer_rows(_reading.origin,QUADRANT_METRES)
	var from: int = _reading.layer_row
	var to := mini(from+LAYER_ROWS_PER_JOB,rows)
	if not (_reading.columns as Dictionary).has(texture_set): _reading.columns[texture_set] = {}
	GroundCover.read_layer_columns(world,texture_set,_reading.origin,QUADRANT_METRES,_reading.columns[texture_set],from,to)
	_reading.layer_row = to
	if to<rows: return
	layers.pop_back()
	_reading.layer_row = 0

## The plan of the quadrant read: its tufts grow on a worker (_finish takes
## them). A prop it read that left meanwhile (its chunk evicted, the prop
## freed; Codex 2026-10-27) sends the quadrant back to the queue to be read
## anew.
func _plan_read() -> void:
	var job := _reading
	_reading = {}
	if not _resident(job.body): return
	if not _props_alive(job.read.near):
		_requeue(job)
		return
	var body: StaticBody3D = job.body
	var quadrant: int = job.quadrant
	var plan := GroundCoverBuild.plan(world,body,job.origin,QUADRANT_METRES,job.read,job.columns)
	var out := {}
	_growing.append({"id":job.id,"task":WorkerThreadPool.add_task(_grow.bind(plan,out)),"plan":plan,"out":out,"body":body,"quadrant":quadrant,
		"signature":job.signature,"centre":job.centre})

## Whether every prop of a quadrant's read (GroundCoverInputs `near`) is
## still in the tree.
static func _props_alive(near: Array) -> bool:
	for prop: Variant in near:
		if not is_instance_valid(prop) or not (prop as Node).is_inside_tree(): return false
	return true

## Puts the quadrant being read back into the queue (as queue() does: a
## plain build already queued stays one).
func _requeue(job: Dictionary) -> void:
	var id: String = job.id
	_queued[id] = [job.body,job.origin,job.quadrant,bool(job.when_changed) and (not _queued.has(id) or bool(_queued[id][3]))]
	_centres[id] = job.centre

## Whether `body` (a chunk's, maybe freed) is still its chunk's resident body.
func _resident(body: Variant) -> bool:
	return is_instance_valid(body) and world.terrain.get(str((body as Node).get_meta("chunk_key")))==body

## Worker: fills only its own `out`.
static func _grow(plan: Dictionary, out: Dictionary) -> void:
	out["grown"] = GroundCoverBuild.grow(plan)

## A grown quadrant's nodes, unless its chunk left meanwhile. A quadrant
## queued again while it grew (an edit) is simply built once more.
func _finish(index: int) -> void:
	var job: Dictionary = _growing[index]
	_growing.remove_at(index)
	WorkerThreadPool.wait_for_task_completion(job.task)
	if not _resident(job.body): return
	_place(job.body,job.quadrant,job.signature,GroundCoverBuild.finish(job.plan,job.out.grown))
	built(job.id,job.plan.origin,job.out.grown.surfaces)

## A quadrant's cover was built with these layers (GroundCoverBuild.grow's
## "surfaces"; none: no layer lies there): the trail's prints lie where
## they do from now on (GroundCoverTrail.ground).
func built(id: String, origin: Vector2, surfaces: Array[Dictionary]) -> void:
	if surfaces.is_empty(): _layers.erase(id)
	else: _layers[id] = [origin,surfaces]
	GroundCover.trail().ground(origin,QUADRANT_METRES,surfaces)

## Tells the trail every built quadrant's layers again (GroundCoverField,
## when its world enters the tree: the one trail of every world was reset
## for it, and a quadrant built before is not built again).
func tell_trail() -> void:
	for entry: Array in _layers.values(): GroundCover.trail().ground(entry[0],QUADRANT_METRES,entry[1])

## Swaps a quadrant's cover for `node` (null: nothing grows there).
func _place(body: StaticBody3D, quadrant: int, signature: int, node: Node3D) -> void:
	body.set_meta(SIGNATURE_META+str(quadrant),signature)
	var old := body.get_node_or_null(GroundCover.NAME+str(quadrant))
	if old!=null:
		body.remove_child(old)
		old.queue_free()
	if node!=null:
		node.name = GroundCover.NAME+str(quadrant)
		body.add_child(node)
