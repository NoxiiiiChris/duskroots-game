class_name GroundCoverQueue
extends RefCounted
## The cover's build queue (split out of GroundCoverField, 2026-10-11): the
## quadrants waiting for their cover, the ones whose tufts grow on workers,
## and the swap of a grown quadrant's node. A build is planned on the main
## thread, grown on a worker and finished on the main thread
## (GroundCoverBuild, performance package 4); the world runs the steps as
## jobs in its frame budget (next_build), the nearest quadrant first.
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
const NONE := -1

var world: GeneratedWorld
var _queued: Dictionary = {}         # "chunk key|quadrant" -> [body, origin, quadrant, only when changed]
var _centres: Dictionary = {}        # "chunk key|quadrant" -> quadrant centre (x, z)
## The quadrants whose tufts grow on workers, in the order they were
## started: {id, task, plan, out, body, quadrant, signature, centre}.
var _growing: Array[Dictionary] = []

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

static func _id(key: String, quadrant: int) -> String:
	return "%s|%d" % [key,quadrant]

## Whether cover is still to come: queued, or growing on a worker.
func has_queued() -> bool:
	return not _queued.is_empty() or not _growing.is_empty()

## Whether next_build has work for this frame: a grown quadrant to finish,
## or a queued one while a worker is free for it.
func has_work() -> bool:
	if _grown()!=NONE: return true
	return _growing.size()<_limit() and _startable()!=""

## Unbuilt quadrants whose centre lies within `metres` of `centre`.
func queued_within(centre: Vector2, metres: float) -> int:
	var count := 0
	for id: String in _centres:
		if (_centres[id] as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	for job: Dictionary in _growing:
		if (job.centre as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	return count

## The next step of the cover as a job: a grown quadrant's nodes, else the
## queued build nearest to the world focus (removed from the queue).
func next_build() -> Callable:
	var grown := _grown()
	if grown!=NONE: return _finish.bind(grown)
	var id := _startable()
	var job := _build.bindv([id]+_queued[id])
	_queued.erase(id)
	_centres.erase(id)
	return job

func clear_queue() -> void:
	_queued.clear()
	_centres.clear()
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

## Plans a quadrant's cover and lets its tufts grow on a worker (_finish
## takes them); with structures or paving in reach it is built at once.
func _build(id: String, body: StaticBody3D, origin: Vector2, quadrant: int, when_changed: bool) -> void:
	if not is_instance_valid(body) or world.terrain.get(str(body.get_meta("chunk_key")))!=body: return
	var read := GroundCoverInputs.read(world,body,origin,QUADRANT_METRES)
	var signature := GroundCoverInputs.signature(QUADRANT_METRES,read)
	if when_changed and body.has_meta(SIGNATURE_META+str(quadrant)) and int(body.get_meta(SIGNATURE_META+str(quadrant)))==signature: return
	var plan := GroundCoverBuild.plan(world,body,origin,QUADRANT_METRES,read)
	if not plan.threaded:
		_place(body,quadrant,signature,GroundCoverBuild.finish(plan,GroundCoverBuild.grow(plan)))
		return
	var out := {}
	_growing.append({"id":id,"task":WorkerThreadPool.add_task(_grow.bind(plan,out)),"plan":plan,"out":out,"body":body,"quadrant":quadrant,
		"signature":signature,"centre":origin+Vector2.ONE*QUADRANT_METRES*0.5})

## Worker: fills only its own `out`.
static func _grow(plan: Dictionary, out: Dictionary) -> void:
	out["grown"] = GroundCoverBuild.grow(plan)

## A grown quadrant's nodes, unless its chunk left meanwhile. A quadrant
## queued again while it grew (an edit) is simply built once more.
func _finish(index: int) -> void:
	var job: Dictionary = _growing[index]
	_growing.remove_at(index)
	WorkerThreadPool.wait_for_task_completion(job.task)
	if not is_instance_valid(job.body) or world.terrain.get(str(job.body.get_meta("chunk_key")))!=job.body: return
	_place(job.body,job.quadrant,job.signature,GroundCoverBuild.finish(job.plan,job.out.grown))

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
