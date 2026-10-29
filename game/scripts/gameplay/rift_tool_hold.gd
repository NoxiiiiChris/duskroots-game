class_name RiftToolHold
extends RefCounted
## A held right click in Bauen (A4.8 part 8 package 8, user 2026-10-27:
## holding breaks on and on, in every direction, at a fixed pace; it replaces
## the row a drag broke): the aimed cell breaks at once, then every cell the
## aim moves onto, at most one every BREAK_INTERVAL_S; held still it goes on
## into the face the last break laid open once that face is drawn and
## collides. Each cell is its own intent (RiftToolBreak.submit), sent live;
## the whole hold is one undo step (WorldUndo's gesture) and one solve of the
## water (WorldEditing.hold_water, released once, Codex 2026-10-27).
## While the aimed cell's chunk is rebuilt the hold waits
## (WorldEditing.settling): what collides there is the old state, and the
## structures' build of the chunk is not restarted under it. A refused cell
## is said once and not sent again until the aim moves on; the intent gate's
## "rate" waits a beat and tries the cell again. Only the hold's first
## accepted cell confirms with the tool's cue (user 2026-10-29); the cells
## after it sound with their own break, a refusal still knocks. Every way out ends the hold
## (`finish`): the release or a lost one, Esc or pad B, another mode, a menu
## or a panel, an undo, the body's hands taken.

## Seconds between two breaks (above the intent gate's 0.05 s an intent).
const BREAK_INTERVAL_S := 0.18

var tool: RiftTool
## The open hold's gesture id ("" while none).
var gesture := ""
## Test hooks: (face) -> result, breaking `face`; (column) -> bool, whether
## `column`'s chunk is still rebuilt; () -> void, the tool's cue for the last
## result. Empty: the tool's own (an empty
## Callable, not a default lambda: one that reads a member keeps this object
## alive).
var breaks := Callable()
var settling := Callable()
var cue := Callable()
## Seconds until the next break may go.
var _wait := 0.0
## The aimed cell last refused (its anchor) and the reason last said.
var _refused: FaceAnchor = null
var _said := ""
## Whether the hold's first accepted cell has confirmed.
var _confirmed := false

func active() -> bool:
	return not gesture.is_empty()

## The press: opens the hold and breaks the aimed cell at once.
func begin() -> void:
	if active(): finish()
	gesture = tool.intent_id("hold")
	WorldEditing.hold_water(tool.world,gesture)
	_wait = 0.0
	_refused = null
	_said = ""
	_confirmed = false
	tick(0.0)

## While held (RiftTool._process, after the aim): the aimed cell once the
## pace and its chunk allow.
func tick(delta: float) -> void:
	if not active(): return
	_wait = maxf(0.0,_wait-delta)
	var face := tool.anchor
	if face==null or _wait>0.0: return
	if _settling(face.column): return
	if face.same(_refused): return
	var result: Dictionary = breaks.call(face) if breaks.is_valid() else _break(face)
	_wait = BREAK_INTERVAL_S
	if bool(result.get("ok",false)):
		_refused = null
		_said = ""
		if not _confirmed:
			_confirmed = true
			tool.last_result = result
			_cue()
		return
	var reason := str(result.get("reason",""))
	if reason=="rate": return
	_refused = face
	if reason!=_said:
		_said = reason
		tool.last_result = result
		tool.say(tool.reason_text(reason))
		_cue()

## Ends the hold (every way out): the water held back is solved once; what
## broke stays broken.
func finish() -> void:
	if not active(): return
	var owner := gesture
	gesture = ""
	WorldEditing.release_water(tool.world,owner)

func _settling(column: Vector2i) -> bool:
	if settling.is_valid(): return bool(settling.call(column))
	return WorldEditing.settling(tool.world,column)

func _cue() -> void:
	if cue.is_valid(): cue.call()
	else: tool.result_sound()

## One cell broken inside the hold's undo step.
func _break(face: FaceAnchor) -> Dictionary:
	tool.last_result = {}
	tool.world.undo.begin(tool.actor(),gesture)
	tool.breaker.submit(face,false)
	tool.world.undo.end()
	return tool.last_result
