extends SceneTree
## A frame with a physics tick leaves the world's admission and jobs to the
## next frame (WorldJobs.yields, 2026-10-29: the frames over 16.7 ms were
## tick frames, most with a world step as well):
##   * a tick frame after a frame without one yields; a frame without a tick
##     and a tick frame after a tick frame (30 fps and below) do not;
##   * the frame after a yielding one runs with its budget on top, and only
##     once (WorldJobs.budget_usec; read, not timed: a loaded machine
##     oversleeps a timed job);
##   * never while loading, before READY or with the developer switch off.
## Headless: Godot --headless --path game --script res://tests/test_world_jobs.gd

var checks := 0
var failures: Array[String] = []

## A world whose cover never has work (only the queued jobs run).
class NoCover extends GroundCoverField:
	func has_work() -> bool:
		return false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func _world() -> GeneratedWorld:
	var world := GeneratedWorld.new()
	world.cover = NoCover.new()
	world.status = "READY"
	return world

## The answers of yields_after over a run of physics frame counts.
func _answers(jobs: WorldJobs, counts: Array[int]) -> Array[bool]:
	var answers: Array[bool] = []
	for count: int in counts: answers.append(jobs.yields_after(count))
	return answers

func order() -> void:
	var world := _world()
	var jobs := WorldJobs.create(world)
	# The counts a frame sees: no tick known yet, a tick, two frames without,
	# a tick, two tick frames in a row (two ticks in one of them), one without, a tick.
	var counts: Array[int] = [0,1,1,1,2,3,5,5,6]
	var want: Array[bool] = [false,true,false,false,true,false,false,false,true]
	var got := _answers(jobs,counts)
	check(got==want,"a tick frame after one without yields, a tick frame after a tick frame does not (%s)" % [got])
	_free(world)

func budget() -> void:
	var world := _world()
	var jobs := WorldJobs.create(world)
	jobs.yields_after(0)
	var plain := jobs.budget_usec()
	check(plain==WorldJobs.FRAME_BUDGET_USEC,"a frame's budget is play's (%d µs)" % plain)
	check(jobs.yields_after(1),"a tick frame yields")
	var carried := jobs.budget_usec()
	jobs.run(Time.get_ticks_usec())
	jobs.yields_after(1)
	var after := jobs.budget_usec()
	check(carried==2*WorldJobs.FRAME_BUDGET_USEC and after==WorldJobs.FRAME_BUDGET_USEC,"the frame after it runs with its budget on top, once (%d, then %d µs)" % [carried,after])
	world.behind_loading_screen = true
	check(jobs.budget_usec()==WorldJobs.LOADING_BUDGET_USEC,"behind the loading screen the budget is the loading one")
	world.behind_loading_screen = false
	_free(world)

func kept_out() -> void:
	var world := _world()
	var jobs := WorldJobs.create(world)
	world.behind_loading_screen = true
	check(_answers(jobs,[0,1,1,2] as Array[int]).count(true)==0,"no yield behind the loading screen")
	world.behind_loading_screen = false
	world.status = "COLLISION_READY"
	jobs = WorldJobs.create(world)
	check(_answers(jobs,[0,1,1,2] as Array[int]).count(true)==0,"no yield before the world is READY")
	world.status = "READY"
	WorldJobs.tick_yield = false
	jobs = WorldJobs.create(world)
	check(_answers(jobs,[0,1,1,2] as Array[int]).count(true)==0,"no yield with the developer switch off")
	WorldJobs.tick_yield = true
	_free(world)

func _free(world: GeneratedWorld) -> void:
	world.cover.free()
	world.free()

func run() -> void:
	order()
	budget()
	kept_out()
	print("WORLD JOBS TESTS: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
