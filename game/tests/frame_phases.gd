extends Node
## Where a frame's time went, for the measuring tools (2026-10-11): the
## engine's own monitors (Performance.TIME_PROCESS and the like) are the
## slowest step of the last second, set once a second, so they say nothing
## about one frame. This node stamps the frame's phases itself:
##   * physics scripts: from the tree's physics_frame signal to this node's
##     _physics_process, which runs last (every node's _physics_process);
##   * physics server: from there to the next physics step or to the
##     process step (the servers' step, their queries, the navigation);
##   * process scripts: from the caller's frame() (called on the tree's
##     process_frame signal) to this node's _process, which runs last (every
##     node's _process, the world's streaming step among them);
##   * flush: from there to the RenderingServer's frame_pre_draw (the freed
##     nodes of the frame, the deferred calls);
##   * render: from frame_pre_draw to frame_post_draw (drawing and the
##     buffer swap);
##   * idle: from there to the next step (the frame's end).
## Add it to the root, call frame() once per process_frame: it returns the
## phases (ms) since the call before, summed over the physics steps between.

## Runs after every other node in both steps.
const LAST := 1000000
const PHYSICS_SCRIPTS := "physics scripts"
const PHYSICS_SERVER := "physics server"
const PROCESS_SCRIPTS := "process scripts"
const FLUSH := "flush"
const RENDER := "render"
const IDLE := "idle"
const PHASES: Array[String] = [PHYSICS_SCRIPTS,PHYSICS_SERVER,PROCESS_SCRIPTS,FLUSH,RENDER,IDLE]

enum Stamp {NONE,PHYSICS_END,PROCESS_END,DRAW_BEGIN,DRAW_END}
## The phase that ends at a step's begin, by the stamp before it.
const BEFORE_STEP := {Stamp.PHYSICS_END:PHYSICS_SERVER,Stamp.PROCESS_END:FLUSH,Stamp.DRAW_BEGIN:RENDER,Stamp.DRAW_END:IDLE}

var _sums := {}
var _last := Stamp.NONE
var _stamp := 0
var _begin := 0

func _ready() -> void:
	name = "FramePhases"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = LAST
	process_physics_priority = LAST
	for phase: String in PHASES: _sums[phase] = 0
	get_tree().physics_frame.connect(_step_begins)
	RenderingServer.frame_pre_draw.connect(_draw_begins)
	RenderingServer.frame_post_draw.connect(_draw_ends)

## The time since the last stamp goes to the phase that ran after it.
func _step_begins() -> void:
	var now := Time.get_ticks_usec()
	if BEFORE_STEP.has(_last): _sums[BEFORE_STEP[_last]] += now-_stamp
	_last = Stamp.NONE
	_begin = now

func _physics_process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_sums[PHYSICS_SCRIPTS] += now-_begin
	_stamp = now
	_last = Stamp.PHYSICS_END

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_sums[PROCESS_SCRIPTS] += now-_begin
	_stamp = now
	_last = Stamp.PROCESS_END

func _draw_begins() -> void:
	var now := Time.get_ticks_usec()
	if _last==Stamp.PROCESS_END: _sums[FLUSH] += now-_stamp
	_stamp = now
	_last = Stamp.DRAW_BEGIN

func _draw_ends() -> void:
	var now := Time.get_ticks_usec()
	if _last==Stamp.DRAW_BEGIN: _sums[RENDER] += now-_stamp
	_stamp = now
	_last = Stamp.DRAW_END

## Call on process_frame: closes the phases before the process step and
## returns them (ms), then starts anew.
func frame() -> Dictionary:
	_step_begins()
	var result := {}
	for phase: String in PHASES:
		result[phase] = float(_sums[phase])/1000.0
		_sums[phase] = 0
	return result
