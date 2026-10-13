class_name DrawnFrames
extends RefCounted
## The frames that were drawn, counted for what must have been on a drawn
## frame before it counts (RenderWarmup's materials, LocalLoadJob's reveal).
##
## A process frame can pass without a draw: the engine skips it while no
## window can draw (macOS: covered, minimised, on another Space; its counter
## of drawn frames then stands still), and a run without a display never
## draws. Neither may hold a load. After IDLE_LIMIT process frames without a
## draw the window counts as idle, once for everything that waits, and
## process frames count instead until a frame is drawn again. What counted
## while idle was not drawn: `idle()` says so, and its user draws it later.
##
## This device's presentation only. Main thread only.

## Process frames without a draw after which the window counts as idle.
const IDLE_LIMIT := 240
const UNREAD := -1

## The engine's counters; a test gives its own.
var drawn_source: Callable = Engine.get_frames_drawn
var process_source: Callable = Engine.get_process_frames
## Whether this run draws at all (without a display every process frame
## counts, and nothing compiles either).
var draws := DisplaySettingsAdapter.has_display()

var _count := 0
var _drawn := UNREAD
var _process := UNREAD
## The process frame at which a draw was last seen.
var _draw_process := 0
var _idle := false

## The frames that count as drawn so far; never decreases.
func count() -> int:
	_read()
	return _count

## Whether the window draws nothing now: what counts then was not drawn.
func idle() -> bool:
	_read()
	return _idle

func _read() -> void:
	var process: int = process_source.call()
	if process==_process: return
	var passed := 0 if _process==UNREAD else process-_process
	_process = process
	if not draws:
		_count += passed
		return
	var drawn: int = drawn_source.call()
	if _drawn==UNREAD:
		_drawn = drawn
		_draw_process = process
	elif drawn!=_drawn:
		_count += drawn-_drawn
		_drawn = drawn
		_draw_process = process
		_idle = false
	elif process-_draw_process>=IDLE_LIMIT:
		_idle = true
		_count += passed
