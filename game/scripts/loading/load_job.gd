class_name LoadJob
extends RefCounted
## One load request as the loading screen sees it (A4.95): four phases with
## real counters, one progress value, cancel and failure. The screen knows
## only this class; a local world reads its counters in LocalLoadJob, and
## joining a server (A5) will be another job with the same interface.
##
## Phases finish in order and only at their counters: nothing here is timed
## or estimated. The owner polls once per frame; the shown progress never
## moves backwards, even when a counter does (work that turns up late).

signal phase_finished(phase: String)
signal finished
signal failed(message: String)

const TERRAIN := "terrain"
const SPAWN := "spawn"
const SURROUNDINGS := "surroundings"
const WARMUP := "warmup"
const PHASES: Array[String] = [TERRAIN,SPAWN,SURROUNDINGS,WARMUP]
## Each phase's share of the bar (menu codex mockup v3).
const WEIGHTS := {TERRAIN:0.55,SPAWN:0.1,SURROUNDINGS:0.2,WARMUP:0.15}

enum State { RUNNING, DONE, FAILED, CANCELLED }

var state := State.RUNNING
var error := ""
## The request this job belongs to (App.load_epoch): readiness of an older
## request never starts play.
var epoch := 0
## The player's confirmation ("Play" or "Create"); the start deadline counts
## from here, never from a prewarm before it.
var confirmed_usec := 0
var _counters := {}
var _finished := {}
var _shown := 0.0

func _init(request_epoch: int = 0, confirmed_at_usec: int = Time.get_ticks_usec()) -> void:
	epoch = request_epoch
	confirmed_usec = confirmed_at_usec

## The phase's real counters right now as (done, total). Overridden.
func _read(_phase: String) -> Vector2i:
	return Vector2i(0,1)

## A reason to fail the request, or "". Overridden.
func _failure() -> String:
	return ""

## Releases what the job holds when it ends early. Overridden.
func _release() -> void:
	pass

func running() -> bool:
	return state==State.RUNNING

func done() -> bool:
	return state==State.DONE

func belongs_to(request_epoch: int) -> bool:
	return epoch==request_epoch

## The first unfinished phase, "" once all are done.
func phase() -> String:
	for id: String in PHASES:
		if not _finished.get(id,false): return id
	return ""

func phase_done(id: String) -> bool:
	return _finished.get(id,false)

## (done, total) of a phase as last read; (0, 1) before it was reached.
func counters(id: String) -> Vector2i:
	return _counters.get(id,Vector2i(0,1))

## 0..1 over all phases by their weights; never decreases.
func progress() -> float:
	return _shown

## Reads the counters once (the owner calls it every frame).
func poll() -> void:
	if state!=State.RUNNING: return
	var problem := _failure()
	if problem!="":
		fail(problem)
		return
	var total := 0.0
	for id: String in PHASES:
		if _finished.get(id,false):
			total += float(WEIGHTS[id])
			continue
		var read := _read(id)
		read.y = maxi(1,read.y)
		read.x = clampi(read.x,0,read.y)
		_counters[id] = read
		if read.x<read.y:
			# Later phases wait: the bar shows the phase the load is in.
			total += float(WEIGHTS[id])*float(read.x)/float(read.y)
			break
		_finished[id] = true
		total += float(WEIGHTS[id])
		phase_finished.emit(id)
	_shown = clampf(maxf(_shown,total),0.0,1.0)
	if phase()=="":
		_shown = 1.0
		state = State.DONE
		finished.emit()

func fail(message: String) -> void:
	if state!=State.RUNNING: return
	state = State.FAILED
	error = message
	_release()
	failed.emit(message)

func cancel() -> void:
	if state!=State.RUNNING: return
	state = State.CANCELLED
	_release()
