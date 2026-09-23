extends RefCounted

const BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E], "sprint": [KEY_SHIFT], "menu": [KEY_ESCAPE],
	"jump": [KEY_SPACE], "sit": [KEY_C], "animation_showcase": [KEY_F6],
	"save_session":[KEY_F5],
	"zoom_in":[KEY_EQUAL, KEY_KP_ADD], "zoom_out":[KEY_MINUS, KEY_KP_SUBTRACT]
}

const MOUSE_BINDINGS := {
	"punch": [MOUSE_BUTTON_LEFT],
	"zoom_in": [MOUSE_BUTTON_WHEEL_UP],
	"zoom_out": [MOUSE_BUTTON_WHEEL_DOWN]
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
