class_name SpawnSearch
extends RefCounted
## The search for a world's spawn anchor (TerrainSpots.near round
## WorldRoot.SPAWN) on a worker (performance package 6b, 2026-10-11): on the
## main thread it held the call that opens a world for more than a second
## before the loading screen moved. The anchor is the same pure function of
## the generator; the world streams nothing until it has it (the chunks'
## prop plans read the anchor's clearing). Searches that hang on the anchor
## (the starter creature's spot) run on the same worker after it (`also`).
## Polled and waited for by its owner, as RiftGates does.

const NO_TASK := -1
## The anchor's name among the results.
const ANCHOR := "anchor"

var _generator: TerracedWorldGenerator
var _task := NO_TASK
## name -> Callable(generator, anchor) -> Vector3, asked until the task starts.
var _also := {}
## The worker's answer (one entry once it is done): name -> Vector3.
var _found: Array[Dictionary] = []

## Asks for the search; its task starts with the first poll, so whoever is
## configured in the frame the world opens can still add a search (`also`).
func request(generator: TerracedWorldGenerator) -> void:
	shut()
	_generator = generator

## Adds a search that needs the anchor; false once the task has started.
func also(name: String, search: Callable) -> bool:
	if _generator==null or _task!=NO_TASK: return false
	_also[name] = search
	return true

func running() -> bool:
	return _generator!=null

## The results once the search is done (then it is over): {ANCHOR: the
## anchor, and each added search by its name}; an empty dictionary while it
## still runs.
func poll() -> Dictionary:
	if _generator==null: return {}
	if _task==NO_TASK:
		_found = []
		_task = WorkerThreadPool.add_task(_search.bind(_generator,_also.duplicate(),_found),true,"Spawn anchor")
		return {}
	if not WorkerThreadPool.is_task_completed(_task): return {}
	shut()
	return _found[0]

## Waits for a running search and ends it (the world closes).
func shut() -> void:
	if _task!=NO_TASK: WorkerThreadPool.wait_for_task_completion(_task)
	_task = NO_TASK
	_generator = null
	_also = {}

static func _search(generator: TerracedWorldGenerator, also_searched: Dictionary, into: Array[Dictionary]) -> void:
	var anchor := TerrainSpots.near(generator,WorldRoot.SPAWN)
	var results := {ANCHOR:anchor}
	for name: String in also_searched: results[name] = (also_searched[name] as Callable).call(generator,anchor)
	into.append(results)
