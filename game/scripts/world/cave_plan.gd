class_name CavePlan
extends RefCounted
## The plan of the cave behind a rift (A4.8, user 2026-10-20): its layout
## with its waters (CaveLayout.create), its finds, the warden's chamber and
## the spawns of its creatures. Made on a worker when the player steps into
## the rift (Job), so the frame of the key holds none of it: on the main
## thread it took 42.1 of that frame's 52.1 ms (release build, rift r.-2.4,
## seed 1, flame, tier 2). The rift's pull and the Riss-Sog cover the wait;
## WorldSpaces swaps the cave in only once the plan stands.
##
## The same pure function of the seed and the rift (id, tier, element) on
## any thread (test_cave_plan compares a worker's plan with the main
## thread's): every part is made from the seed alone, with its own
## generators and containers, and read-only once the plan is handed over.

const NO_TASK := -1

var layout: CaveLayout
var finds: CaveFinds
## CaveChamber.of: the warden's chamber ({} without one).
var chamber: Dictionary = {}
## CaveSpawns.plan.
var spawns: Array[Dictionary] = []
## Whether a worker made it (not the main thread).
var on_worker := false

## The plan of the cave behind the rift `id` at `tier`, its rift standing at
## `origin` (x, z in m) in the overworld, at the layout version saved with
## the cave (CaveVersion); null when no cave can be made of it.
static func make(seed: WorldSeed, id: String, tier: int, element: String, origin: Vector2, version: int = CaveLayout.VERSION) -> CavePlan:
	var cave := CaveLayout.create(seed,id,tier,element,version)
	if cave==null: return null
	# Set before the finds, as the space set it before asking for them.
	cave.origin = origin
	var plan := CavePlan.new()
	plan.layout = cave
	plan.finds = CaveFinds.create(seed,cave)
	plan.chamber = CaveChamber.of(seed,plan.finds)
	plan.spawns = CaveSpawns.plan(seed,plan.finds)
	plan.on_worker = OS.get_thread_caller_id()!=OS.get_main_thread_id()
	return plan

static func _make_into(seed: WorldSeed, id: String, tier: int, element: String, origin: Vector2, version: int, into: Array) -> void:
	into.append(make(seed,id,tier,element,origin,version))

## A plan being made on a worker, polled by its owner every frame (as
## SpawnSearch is) and waited for when the owner closes.
class Job:
	extends RefCounted
	var _task := CavePlan.NO_TASK
	## The worker's plan once it is done: [CavePlan or null].
	var _made: Array = []

	static func start(seed: WorldSeed, id: String, tier: int, element: String, origin: Vector2, version: int = CaveLayout.VERSION) -> Job:
		var job := Job.new()
		job._task = WorkerThreadPool.add_task(CavePlan._make_into.bind(seed,id,tier,element,origin,version,job._made),true,"Cave plan")
		return job

	## Whether the worker is done (the plan is then taken with `take`).
	func done() -> bool:
		return _task==CavePlan.NO_TASK or WorkerThreadPool.is_task_completed(_task)

	## The finished plan (null: no cave could be made of the rift); ends the
	## job. Waits for a worker still running.
	func take() -> CavePlan:
		shut()
		return _made[0] if not _made.is_empty() else null

	## Waits for a running worker and ends the job.
	func shut() -> void:
		if _task!=CavePlan.NO_TASK: WorkerThreadPool.wait_for_task_completion(_task)
		_task = CavePlan.NO_TASK
