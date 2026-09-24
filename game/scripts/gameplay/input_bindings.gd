class_name InputBindings
extends RefCounted

const BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E], "sprint": [KEY_SHIFT], "menu": [KEY_ESCAPE],
	"jump": [KEY_SPACE], "sit": [KEY_C], "animation_showcase": [KEY_F6],
	"save_session":[KEY_F5],
	"zoom_in":[KEY_EQUAL], "zoom_out":[KEY_MINUS]
}

const MOUSE_BINDINGS := {
	"punch": [MOUSE_BUTTON_LEFT],
	"zoom_in": [MOUSE_BUTTON_WHEEL_UP],
	"zoom_out": [MOUSE_BUTTON_WHEEL_DOWN]
}

## Controller defaults (not remappable yet): left stick and d-pad move,
## face buttons act. The attack stays mouse-aimed.
const JOY_AXES := {
	"move_left": [JOY_AXIS_LEFT_X,-1.0], "move_right": [JOY_AXIS_LEFT_X,1.0],
	"move_up": [JOY_AXIS_LEFT_Y,-1.0], "move_down": [JOY_AXIS_LEFT_Y,1.0]
}
const JOY_BUTTONS := {
	"move_left": [JOY_BUTTON_DPAD_LEFT], "move_right": [JOY_BUTTON_DPAD_RIGHT],
	"move_up": [JOY_BUTTON_DPAD_UP], "move_down": [JOY_BUTTON_DPAD_DOWN],
	"jump": [JOY_BUTTON_A], "interact": [JOY_BUTTON_X], "sit": [JOY_BUTTON_Y],
	"sprint": [JOY_BUTTON_RIGHT_SHOULDER], "menu": [JOY_BUTTON_START]
}

static func install() -> void:
	for action: String in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in BINDINGS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for button: int in MOUSE_BINDINGS.get(action,[]):
			var event := InputEventMouseButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
	for action: String in MOUSE_BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for button: int in MOUSE_BINDINGS[action]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
	for action: String in JOY_AXES:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXES[action][0]
		motion.axis_value = JOY_AXES[action][1]
		if not InputMap.action_has_event(action,motion): InputMap.action_add_event(action,motion)
	for action: String in JOY_BUTTONS:
		for button: int in JOY_BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			if not InputMap.action_has_event(action,event): InputMap.action_add_event(action,event)
