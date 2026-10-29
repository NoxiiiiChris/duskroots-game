class_name WorldJobs
extends RefCounted
## The world's main-thread jobs (split out of GeneratedWorld, 2026-10-11): a
## chunk's stages (visual, floor, sides), its props and creatures, edit
## swaps, and the cover's builds, run one after the other inside a budget of
## the frame. A job belongs to a chunk; evicting the chunk drops its waiting
## jobs, so a job only ever runs while its chunk is still admitted.

## Main-thread job budget per frame while playing / while loading.
const FRAME_BUDGET_USEC := 3000
const LOADING_BUDGET_USEC := 12000
## Frames in a row that may run no job because the streaming step alone
## spent the budget (run).
const JOBLESS_FRAMES := 2
## The name the cover's builds run under (the start of their jobs' names,
## GroundCoverQueue).
const COVER := "cover"
## A frame that ran a physics tick leaves the world's admission and jobs to
## the next frame (2026-10-29, release lake walk: 55 of the 57 engine
## iterations over 16.7 ms had a tick, 49 of them a world step over 1 ms as
## well), which
## gets the yielded budget on top, so as much runs a second. Only where
## frames without a tick come between ticks: a tick frame after a tick frame
## never yields (at 30 fps and below every frame ticks), and only in play
## (READY, no loading screen). The developer switch leaves it out (a
## reading's comparison).
const TICK_YIELD_SWITCH := "--no-tick-yield"

## Whether a tick frame yields at all (the developer switch).
static var tick_yield := not (TICK_YIELD_SWITCH in OS.get_cmdline_user_args())

var world: GeneratedWorld
## Waiting jobs in run order: {name, chunk, job} (queue).
var waiting: Array[Dictionary] = []
var _jobless_frames := 0
## The physics frames counted at the last step (-1: none yet), whether that
## frame ticked, and the budget a yielding frame handed on (µs).
var _physics_frames := -1
var _ticked_before := false
var _carried_usec := 0

static func create(owner_world: GeneratedWorld) -> WorldJobs:
	var jobs := WorldJobs.new()
	jobs.world = owner_world
	return jobs

## Queues a job of the chunk `chunk` (its key); `first` runs it before the
## waiting ones (edit swaps).
func queue(name: String, chunk: String, job: Callable, first: bool = false) -> void:
	waiting.insert(0 if first else waiting.size(),{"name":name,"chunk":chunk,"job":job})

## Drops the waiting jobs of a chunk that leaves.
func drop(chunk: String) -> void:
	waiting = waiting.filter(func(entry: Dictionary) -> bool: return entry.chunk!=chunk)

func clear() -> void:
	waiting.clear()

## The waiting jobs of the chunks that reach within `metres` of `centre`.
func within(centre: Vector3, metres: float) -> int:
	if waiting.is_empty(): return 0
	var low := ChunkRuntimeCoordinator.coord_for_position(centre-Vector3(metres,0.0,metres))
	var high := ChunkRuntimeCoordinator.coord_for_position(centre+Vector3(metres,0.0,metres))
	var near := {}
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1): near[ChunkRuntimeCoordinator.key_for(ChunkCoord.create(x,y))] = true
	var count := 0
	for entry: Dictionary in waiting:
		if near.has(entry.chunk): count += 1
	return count

## Whether this frame leaves admission and jobs to the next (TICK_YIELD_SWITCH;
## asked once a frame, before them).
func yields() -> bool:
	return yields_after(Engine.get_physics_frames())

## yields() with the physics frames counted so far given (tests).
func yields_after(frames: int) -> bool:
	var ticked := _physics_frames>=0 and frames!=_physics_frames
	_physics_frames = frames
	var yielding := tick_yield and ticked and not _ticked_before and world.status=="READY" and not world.behind_loading_screen
	_ticked_before = ticked
	if yielding: _carried_usec = FRAME_BUDGET_USEC
	return yielding

## This frame's job budget (µs): play's, with what a yielding frame handed
## on, or the loading screen's.
func budget_usec() -> int:
	return FRAME_BUDGET_USEC+_carried_usec if world.status=="READY" and not world.behind_loading_screen else LOADING_BUDGET_USEC

## Runs waiting jobs while the frame budget lasts (counted from `since`, the
## start of the world's step); it is checked before each job, so a frame
## whose streaming step already spent it runs none (at most JOBLESS_FRAMES in
## a row, then one job runs all the same); a frame after a yielding one has
## its budget on top (yields). Returns the slowest job as [name, ms] for
## diagnostics.
func run(since: int) -> Array:
	var budget := budget_usec()
	_carried_usec = 0
	var slowest := ["",0.0]
	var ran := 0
	# Ground cover builds only run once the world is READY (measured
	# 2026-09-29: ~0.4 s of a 3.4 s start, quadrants built twice while the
	# neighbours load) and then only in frames without other jobs (terrain,
	# collision and props settle first); the nearest quadrant comes first.
	var covers := world.status=="READY"
	while not waiting.is_empty() or (covers and world.cover.has_work()):
		if Time.get_ticks_usec()-since>=budget and (ran>0 or _jobless_frames<JOBLESS_FRAMES):
			if ran==0: _jobless_frames += 1
			return slowest
		var entry: Dictionary = waiting.pop_front() if not waiting.is_empty() else world.cover.next_build()
		var job: Callable = entry.job
		var started := Time.get_ticks_usec()
		job.call()
		ran += 1
		var ms := (Time.get_ticks_usec()-started)/1000.0
		if ms>float(slowest[1]): slowest = [entry.name,ms]
		if world.status=="FAILED_FALLBACK": break
	_jobless_frames = 0
	return slowest
