class_name LightningBeat
extends RefCounted
## A lightning visual's next beat, built in parts over the frames before it
## shows (ults, Documentation/plan/ults.md: the Dragon-Storm's head and its
## burst are thousands of points a beat, which built in one frame would cost
## that frame its time).
##
## Its owner plans the beat for the moment it will show (`start`), adds its
## parts as jobs (`add`: each one makes strips and returns them), lets every
## frame build its share (`work_frame`: what is left over the frames still to
## come, BUDGET_US at least) and takes the mesh when the beat shows
## (`finish`: what is left is built then). All on the main thread; nothing
## here touches the scene tree.

## What a frame spends at least (µs), what a job is taken to cost before one
## was timed (µs), how fast the mean of the timed jobs follows them (share),
## the shortest frame reckoned with (s).
const BUDGET_US := 1200
const JOB_GUESS_US := 300.0
const JOB_MEAN := 0.2
const MIN_FRAME_S := 1.0/240.0

## Whether a beat is planned and not shown yet.
var planned := false
var _builder: LightningRibbons.Builder
var _jobs: Array[Callable] = []
var _job_us := JOB_GUESS_US

## A new beat seen along `facing`, relative to `origin`; `random` wavers the
## widths of strips that waver.
func start(facing: Vector3, origin: Vector3, random: RandomNumberGenerator) -> void:
	_builder = LightningRibbons.Builder.new(facing,origin,random)
	_jobs = []
	planned = true

## A part of the beat: `job` makes its strips and returns them.
func add(job: Callable) -> void:
	_jobs.append(job)

## How many parts are still to build.
func left() -> int:
	return _jobs.size()

## A frame's share, `beat_left` s before the beat shows at `delta` s a frame.
func work_frame(beat_left: float, delta: float) -> void:
	var frames := ceili(beat_left/maxf(delta,MIN_FRAME_S))+1
	work(maxi(BUDGET_US,ceili(float(_jobs.size())*_job_us/float(frames))))

## Parts are built until `budget_us` µs are spent (all of them for a negative
## budget); each one timed feeds the mean a job is reckoned at.
func work(budget_us: int) -> void:
	var started := Time.get_ticks_usec()
	var last := started
	while not _jobs.is_empty():
		var job: Callable = _jobs.pop_front()
		var strips: Array = job.call()
		_builder.add(strips)
		var now := Time.get_ticks_usec()
		_job_us = lerpf(_job_us,float(now-last),JOB_MEAN)
		last = now
		if budget_us>=0 and now-started>=budget_us: return

## The beat shows: what is left is built; its mesh (null when it draws nothing).
func finish() -> ArrayMesh:
	if _builder==null: return null
	work(-1)
	planned = false
	return _builder.mesh()
