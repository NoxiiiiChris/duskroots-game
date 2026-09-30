class_name InputBindings
extends RefCounted

const BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E], "sprint": [KEY_SHIFT], "menu": [KEY_ESCAPE],
	"jump": [KEY_SPACE], "sit": [KEY_C], "emote_wave": [KEY_V], "animation_showcase": [KEY_F6],
	"save_session":[KEY_F5],
	"zoom_in":[KEY_EQUAL], "zoom_out":[KEY_MINUS],
	# Rift tool (A2): modes 1-5, brush size, soft/hard.
	"tool_mode_1":[KEY_1], "tool_mode_2":[KEY_2], "tool_mode_3":[KEY_3], "tool_mode_4":[KEY_4], "tool_mode_5":[KEY_5],
	"tool_size_up":[KEY_BRACKETRIGHT], "tool_size_down":[KEY_BRACKETLEFT], "tool_style":[KEY_H],
	# Matter memory (A3): the fusion panel.
	"tool_fusion":[KEY_F],
	# A4: rotate the piece being placed (Bauten ring).
	"tool_rotate":[KEY_R],
	# A4.5: lock the targeted level (toggle); held while dissolving a plate:
	# the plate's whole group instead of steps.
	"tool_level_lock":[KEY_Q], "tool_whole":[KEY_SHIFT],
	# A4.5: the furnishing ring (held, release picks; own plot only).
	"furnish_ring":[KEY_G],
	# A4.5 QOL (user 2026-09-28): the 0.5 m grid around the cursor.
	"tool_grid":[KEY_N]
}

## Ctrl + key (macOS also Cmd + key), matched by the key's label so that
## Z stays Z on a German keyboard (A4.5 undo / redo, user 2026-09-28).
const CTRL_BINDINGS := {"tool_undo":[KEY_Z], "tool_redo":[KEY_Y]}

const MOUSE_BINDINGS := {
	"tool_use": [MOUSE_BUTTON_LEFT],
	"tool_radial": [MOUSE_BUTTON_RIGHT],
	# A4.5 pipette (user 2026-09-28; pad: LB held + Y, RiftTool).
	"tool_pick": [MOUSE_BUTTON_MIDDLE],
	"zoom_in": [MOUSE_BUTTON_WHEEL_UP],
	"zoom_out": [MOUSE_BUTTON_WHEEL_DOWN]
}

## Controller defaults (not remappable yet): the left stick moves, face
## buttons act; the rift tool uses RT, holds its radial on LT, switches modes
## on d-pad left/right and sizes on d-pad up/down (user decision 2026-09-25:
## the d-pad no longer moves); the right stick aims (RiftTool).
const JOY_AXES := {
	"move_left": [JOY_AXIS_LEFT_X,-1.0], "move_right": [JOY_AXIS_LEFT_X,1.0],
	"move_up": [JOY_AXIS_LEFT_Y,-1.0], "move_down": [JOY_AXIS_LEFT_Y,1.0],
	"tool_use": [JOY_AXIS_TRIGGER_RIGHT,1.0], "tool_radial": [JOY_AXIS_TRIGGER_LEFT,1.0]
}
const JOY_BUTTONS := {
	"tool_mode_prev": [JOY_BUTTON_DPAD_LEFT], "tool_mode_next": [JOY_BUTTON_DPAD_RIGHT],
	"tool_size_up": [JOY_BUTTON_DPAD_UP], "tool_size_down": [JOY_BUTTON_DPAD_DOWN],
	"jump": [JOY_BUTTON_A], "interact": [JOY_BUTTON_X], "sit": [JOY_BUTTON_Y],
	"sprint": [JOY_BUTTON_RIGHT_SHOULDER], "menu": [JOY_BUTTON_START],
	# Back: short press opens the fusion panel, held 0.5 s toggles the grid
	# (A4.5 QOL, RiftTool); an open fusion panel closes on press.
	"tool_back": [JOY_BUTTON_BACK],
	# A4: drop a started stroke (keyboard: Esc through "menu", mouse: RMB).
	"tool_cancel": [JOY_BUTTON_B],
	"tool_rotate": [JOY_BUTTON_LEFT_SHOULDER],
	# A4.5 (user 2026-09-28): R3 locks the level, LB held dissolves a whole plate group.
	"tool_level_lock": [JOY_BUTTON_RIGHT_STICK], "tool_whole": [JOY_BUTTON_LEFT_SHOULDER],
	"furnish_ring": [JOY_BUTTON_LEFT_STICK],
	# A4.5 QOL (user 2026-09-28): LB held is the chord key: + d-pad left/right
	# undo / redo, + Y pipette; LB alone rotates a piece on release.
	"tool_chord": [JOY_BUTTON_LEFT_SHOULDER]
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
	for action: String in CTRL_BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in CTRL_BINDINGS[action]:
			for command: bool in ([false,true] if OS.get_name()=="macOS" else [false]):
				var event := InputEventKey.new()
				event.keycode = key
				event.ctrl_pressed = not command
				event.meta_pressed = command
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
		if not InputMap.has_action(action): InputMap.add_action(action)
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXES[action][0]
		motion.axis_value = JOY_AXES[action][1]
		if not InputMap.action_has_event(action,motion): InputMap.action_add_event(action,motion)
	for action: String in JOY_BUTTONS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for button: int in JOY_BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			if not InputMap.action_has_event(action,event): InputMap.action_add_event(action,event)
