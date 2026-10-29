class_name InputBindings
extends RefCounted

const BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E], "sprint": [KEY_SHIFT], "menu": [KEY_ESCAPE],
	"jump": [KEY_SPACE], "sit": [KEY_C], "emote_wave": [KEY_V],
	"save_session":[KEY_F5],
	"zoom_in":[KEY_EQUAL], "zoom_out":[KEY_MINUS],
	# Mode wheel (A4.8 part 6, user 2026-10-09): Tab switches to the next mode,
	# a held key shows the full matter list.
	"wheel_mode_next":[KEY_TAB], "wheel_matter":[KEY_G],
	# Rift tool: Graben's width before a drag and its slope while dragging
	# (A4.8 part 8: the size keys serve Graben only).
	"tool_size_up":[KEY_BRACKETRIGHT], "tool_size_down":[KEY_BRACKETLEFT],
	# Matter memory (A3): the fusion panel.
	"tool_fusion":[KEY_F],
	# A4: rotate the piece or furniture being placed.
	"tool_rotate":[KEY_R],
	# A4.5 QOL (user 2026-09-28): the 0.5 m grid around the cursor.
	"tool_grid":[KEY_N],
	# The Rissgeflecht (user 2026-10-15); on the pad Back held, see RiftTool.
	"riftweave":[KEY_K],
	# The ult key (user 2026-10-18; on the pad LB held with RB: RiftTool).
	"tool_ult":[KEY_X],
	# The rift wings' dive (user 2026-10-29 after the second play test): held,
	# the wings fold; let go, they open by themselves.
	"fly_dive":[KEY_CTRL]
}

## Ctrl + key (macOS also Cmd + key), matched by the key's label so that
## Z stays Z on a German keyboard (A4.5 undo / redo, user 2026-09-28).
const CTRL_BINDINGS := {"tool_undo":[KEY_Z], "tool_redo":[KEY_Y]}

## The tool's two buttons (A4.8 part 8, build-rework.md §2.10): left uses
## (places in Bauen), right is the second button, whose meaning the mode
## decides (Bauen breaks, Magie switches the layer, Kampf leaves it free);
## the mouse wheel turns the entries.
const MOUSE_BINDINGS := {
	"tool_use": [MOUSE_BUTTON_LEFT],
	"tool_second": [MOUSE_BUTTON_RIGHT],
	"wheel_entry_prev": [MOUSE_BUTTON_WHEEL_UP],
	"wheel_entry_next": [MOUSE_BUTTON_WHEEL_DOWN],
	# A4.5 pipette (user 2026-09-28; pad: LB held + Y, RiftTool).
	"tool_pick": [MOUSE_BUTTON_MIDDLE]
}

## Ctrl + mouse button (macOS also Cmd): the camera zoom left the plain wheel
## to the mode wheel (user 2026-10-04); `=` and `-` stay on zoom_in /
## zoom_out. Actions of their own, because the settings rewrite the key and
## mouse events of the rebindable zoom_in / zoom_out without modifiers.
const CTRL_MOUSE_BINDINGS := {"zoom_wheel_in":[MOUSE_BUTTON_WHEEL_UP], "zoom_wheel_out":[MOUSE_BUTTON_WHEEL_DOWN]}

## Controller defaults (not remappable yet): the left stick moves, face
## buttons act; the rift tool uses RT and the right stick aims (RiftTool).
## LT is the second button, the twin of the right mouse button (A4.8 part 8,
## build-rework.md §6.3: it breaks in Bauen); the mode wheel (user
## 2026-10-09, moved 2026-10-18): d-pad up the next mode, d-pad down the
## next layer, forward only as Tab and right click are; d-pad left/right
## turns the entries, L3 held shows the matter list; Graben's width and slope
## are LB held + d-pad up/down.
const JOY_AXES := {
	"move_left": [JOY_AXIS_LEFT_X,-1.0], "move_right": [JOY_AXIS_LEFT_X,1.0],
	"move_up": [JOY_AXIS_LEFT_Y,-1.0], "move_down": [JOY_AXIS_LEFT_Y,1.0],
	"tool_use": [JOY_AXIS_TRIGGER_RIGHT,1.0], "tool_second": [JOY_AXIS_TRIGGER_LEFT,1.0],
	# The rift wings' dive on the pad (user 2026-10-29): LT, which the tool
	# leaves alone in flight (RiftToolInput).
	"fly_dive": [JOY_AXIS_TRIGGER_LEFT,1.0]
}
const JOY_BUTTONS := {
	"wheel_entry_prev": [JOY_BUTTON_DPAD_LEFT], "wheel_entry_next": [JOY_BUTTON_DPAD_RIGHT],
	"wheel_mode_next": [JOY_BUTTON_DPAD_UP], "wheel_layer_next": [JOY_BUTTON_DPAD_DOWN],
	"wheel_matter": [JOY_BUTTON_LEFT_STICK],
	"jump": [JOY_BUTTON_A], "interact": [JOY_BUTTON_X], "sit": [JOY_BUTTON_Y],
	"sprint": [JOY_BUTTON_RIGHT_SHOULDER], "menu": [JOY_BUTTON_START],
	# Back: short press opens the fusion panel, held 0.5 s toggles the grid
	# (A4.5 QOL, RiftTool); an open fusion panel closes on press.
	"tool_back": [JOY_BUTTON_BACK],
	# A4: drop a started stroke (keyboard: Esc through "menu").
	"tool_cancel": [JOY_BUTTON_B],
	"tool_rotate": [JOY_BUTTON_LEFT_SHOULDER],
	# A4.5 QOL (user 2026-09-28): LB held is the chord key: + d-pad left/right
	# undo / redo, + d-pad up/down Graben's width and slope, + Y pipette;
	# LB alone rotates a piece on release.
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
	for action: String in CTRL_MOUSE_BINDINGS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for button: int in CTRL_MOUSE_BINDINGS[action]:
			for command: bool in ([false,true] if OS.get_name()=="macOS" else [false]):
				var event := InputEventMouseButton.new()
				event.button_index = button
				event.ctrl_pressed = not command
				event.meta_pressed = command
				if not InputMap.action_has_event(action,event): InputMap.action_add_event(action,event)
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

## True for a mouse wheel notch.
static func is_wheel(event: InputEvent) -> bool:
	return event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]

## True for a wheel notch with Ctrl (or Cmd) held: the camera zoom. A plain
## notch belongs to the mode wheel, whatever the zoom actions are bound to.
static func is_wheel_zoom(event: InputEvent) -> bool:
	if not is_wheel(event): return false
	var button := event as InputEventMouseButton
	return button.ctrl_pressed or button.meta_pressed

## The camera zoom `event` asks for: -1 in, 1 out, 0 none. Keys and mouse
## buttons bound to zoom_in / zoom_out zoom; the wheel zooms only with Ctrl /
## Cmd (zoom_wheel_in / zoom_wheel_out), whatever else it is bound to.
static func zoom_step(event: InputEvent) -> int:
	if is_wheel(event):
		if not is_wheel_zoom(event): return 0
		return -1 if event.is_action_pressed("zoom_wheel_in") else (1 if event.is_action_pressed("zoom_wheel_out") else 0)
	return -1 if event.is_action_pressed("zoom_in") else (1 if event.is_action_pressed("zoom_out") else 0)
