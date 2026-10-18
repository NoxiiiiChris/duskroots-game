class_name RiftweaveInput
extends RefCounted
## What an input event means on the open Rissgeflecht (user 2026-10-12 and
## 2026-10-15): the stick, the pad's cross, the arrows and the movement keys
## move the focus from node to node; the shoulder buttons or Q / E change the
## strand; the left stick's press jumps to the core; A, Enter or a left click
## set a stage, X, Backspace or a right click take one back; Y or Space turn
## the detail page's panel; the right stick, the mouse wheel and Page Up / Down
## scroll between the stops; K, Esc or B close.
## A held stick acts once until it is let go (an axis repeats its press).
## Pure translation: the screen acts on the answer.

enum Act {NONE, CLOSE, MOVE, STRAND, CORE, TAKE, REFUND, SCROLL, POINT, TURN}

## A stick counts as pushed beyond PUSH and as let go below RELEASE.
const PUSH := 0.6
const RELEASE := 0.3
const MOVES := {"move_left":Vector2.LEFT,"move_right":Vector2.RIGHT,"move_up":Vector2.UP,"move_down":Vector2.DOWN}
const CROSS := {JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT,JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN}

var _left := Vector2.ZERO
var _left_held := false
var _right_y := 0.0
var _right_held := false

## [act, value]: a direction (MOVE), +1/-1 (STRAND, SCROLL) or a point (POINT, TAKE and REFUND by mouse).
func read(event: InputEvent) -> Array:
	if event.is_action_pressed("riftweave") or event.is_action_pressed("menu") or event.is_action_pressed("tool_cancel"):
		return [Act.CLOSE,null]
	if event is InputEventJoypadMotion:
		return _axis(event)
	if event is InputEventJoypadButton and event.pressed:
		var button := (event as InputEventJoypadButton).button_index
		if CROSS.has(button): return [Act.MOVE,CROSS[button]]
		match button:
			JOY_BUTTON_LEFT_SHOULDER: return [Act.STRAND,-1]
			JOY_BUTTON_RIGHT_SHOULDER: return [Act.STRAND,1]
			JOY_BUTTON_LEFT_STICK: return [Act.CORE,null]
			JOY_BUTTON_A: return [Act.TAKE,null]
			JOY_BUTTON_X: return [Act.REFUND,null]
			JOY_BUTTON_Y: return [Act.TURN,null]
		return [Act.NONE,null]
	if event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		match mouse.button_index:
			MOUSE_BUTTON_WHEEL_UP: return [Act.SCROLL,-1]
			MOUSE_BUTTON_WHEEL_DOWN: return [Act.SCROLL,1]
			MOUSE_BUTTON_LEFT: return [Act.TAKE,mouse.position]
			MOUSE_BUTTON_RIGHT: return [Act.REFUND,mouse.position]
		return [Act.NONE,null]
	if event is InputEventMouseMotion:
		return [Act.POINT,(event as InputEventMouseMotion).position]
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_ENTER,KEY_KP_ENTER: return [Act.TAKE,null]
			KEY_BACKSPACE: return [Act.REFUND,null]
			KEY_PAGEUP: return [Act.SCROLL,-1]
			KEY_PAGEDOWN: return [Act.SCROLL,1]
		match key.physical_keycode:   # by place, like the input icons
			KEY_Q: return [Act.STRAND,-1]
			KEY_E: return [Act.STRAND,1]
			KEY_SPACE: return [Act.TURN,null]
	for action: String in MOVES:
		if event.is_action_pressed(action): return [Act.MOVE,MOVES[action]]
	return [Act.NONE,null]

func _axis(event: InputEventJoypadMotion) -> Array:
	match event.axis:
		JOY_AXIS_LEFT_X: _left.x = event.axis_value
		JOY_AXIS_LEFT_Y: _left.y = event.axis_value
		JOY_AXIS_RIGHT_Y: _right_y = event.axis_value
		_: return [Act.NONE,null]
	if event.axis==JOY_AXIS_RIGHT_Y:
		if _right_held and absf(_right_y)<RELEASE: _right_held = false
		if not _right_held and absf(_right_y)>PUSH:
			_right_held = true
			return [Act.SCROLL,1 if _right_y>0.0 else -1]
		return [Act.NONE,null]
	if _left_held and _left.length()<RELEASE: _left_held = false
	if not _left_held and _left.length()>PUSH:
		_left_held = true
		return [Act.MOVE,_left.normalized()]
	return [Act.NONE,null]
