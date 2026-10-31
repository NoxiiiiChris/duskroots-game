class_name RiftToolInput
extends RefCounted
## The rift tool's input events (split from RiftTool in A4.8 part 8 by the
## ~600-line rule, before package 6 reworks them): one event of the active
## tool is read once (RiftTool._input sets it handled). The use button begins
## and ends a stroke or a blow; the second button (right click) breaks in
## Bauen (A4.8 part 8) and switches the layer in Magie, once per press or
## per pull of the pad's LT; Kampf leaves it free. The keys and the pad's
## chords reach undo, pick, grid, fusion, Graben's size and rotation, and the
## rest goes to the wheel (RiftToolWheel.handle). It keeps the state of the
## pad's chord, of the second button and of a held Back.

## Back (N / pad Back) held this long shows the grid (a short press opens the
## fusion panel); held on to RIFTWEAVE_HOLD it opens the Rissgeflecht (user
## 2026-10-15).
const GRID_HOLD := 0.5
const RIFTWEAVE_HOLD := 1.2

var tool: RiftTool
## Pad LB was held for a chord (undo/redo, a stroke): no rotation on release.
var chorded := false
## The second button is down: an analog trigger sends many events per pull,
## the button acts once.
var second_held := false
## Seconds Back has been held (-1: not held), and whether its hold fired.
var back_time := -1.0
var back_fired := false

func _init(owner_tool: RiftTool) -> void:
	tool = owner_tool

## The player flies on the rift wings (PlayerFlight).
func _flying() -> bool:
	var player: Variant = tool.app.get("player") if tool.app!=null else null
	var flyer: Variant = (player as Object).get("flight") if player is Object else null
	return flyer is PlayerFlight and (flyer as PlayerFlight).active

## Reads one input event of the active tool; true when the tool used it.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion: tool.pad = false
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value)>0.3: tool.pad = true
	var handled := true
	if tool.using and (event.is_action_pressed("menu") or event.is_action_pressed("tool_cancel")):
		# A started stroke is dropped (user 2026-09-27): Esc or pad B; nothing
		# is built, the pause menu stays closed (A4.8 part 8: right click no
		# longer drops it, build-rework.md §2.10).
		tool._cancel()
		tool.say(DuskrootLocale.t("TOOL_CANCELLED"))
	elif tool.hold.active() and (event.is_action_pressed("menu") or event.is_action_pressed("tool_cancel")):
		# A hold breaking cell after cell ends; what broke stays broken.
		tool.end_break()
	elif event.is_action("tool_second") and not second_held and _flying():
		# In flight the second button is the pad's dive (LT, fly_dive; user
		# 2026-10-29): the resting tool leaves it alone, without a note.
		handled = false
	elif event.is_action_released("tool_second") and second_held:
		second_held = false
		if tool.terrain_mode(): tool.end_break()
	elif event.is_action("tool_second") and (tool.terrain_mode() or tool.wheel.mode_id()==ModeWheel.MAGIC):
		# Bauen breaks the face aimed at the press (a drawn row keeps the
		# button; Graben has nothing to break), Magie switches the layer.
		if event.is_action_pressed("tool_second") and not second_held:
			second_held = true
			if tool.terrain_mode() and _scooping(event):
				# LB held on the pad makes this a chord: no rotation on its release.
				if event is InputEventJoypadMotion or event is InputEventJoypadButton: chorded = true
				tool.scoop()
			elif tool.terrain_mode(): tool.begin_break()
			else: tool.dial.next_layer()
	elif event.is_action_pressed("tool_use"):
		chorded = chorded or Input.is_action_pressed("tool_chord")
		tool._begin()
	elif event.is_action_released("tool_use"):
		tool._end()
	elif event.is_action_pressed("tool_ult") or _ult_chord(event):
		# The ult key (user 2026-10-18: X, on the pad LB held with RB): the
		# equipped ult in Kampf and Magie (ults, Documentation/plan/ults.md).
		if event is InputEventJoypadButton: chorded = true
		tool.magic.ult()
	elif event.is_action_pressed("tool_undo") or (_chord(event) and event.is_action_pressed("wheel_entry_prev")):
		chorded = true
		tool.step_back(true)
	elif event.is_action_pressed("tool_redo") or (_chord(event) and event.is_action_pressed("wheel_entry_next")):
		chorded = true
		tool.step_back(false)
	elif event.is_action_pressed("tool_pick") or (event.is_action_pressed("sit") and Input.is_action_pressed("tool_chord")):
		chorded = true
		tool.pick()
	elif event.is_action_pressed("tool_grid"):
		tool.toggle_grid()
	elif event.is_action_pressed("tool_back"):
		back_time = 0.0
		back_fired = false
	elif event.is_action_released("tool_back"):
		# A short press opens the fusion panel (held: the grid, see hold).
		if back_time>=0.0 and not back_fired and tool.app.fusion!=null: tool.app.fusion.toggle()
		back_time = -1.0
	elif event.is_action_pressed("tool_size_up") or (_chord(event) and event.is_action_pressed("wheel_mode_next")):
		chorded = chorded or _chord(event)
		_size(1)
	elif event.is_action_pressed("tool_size_down") or (_chord(event) and event.is_action_pressed("wheel_layer_next")):
		chorded = chorded or _chord(event)
		_size(-1)
	elif event is InputEventJoypadButton and event.is_action_pressed("tool_chord"):
		chorded = false
		handled = false
	elif event is InputEventJoypadButton and event.is_action_released("tool_rotate"):
		if not chorded: tool.rotate_build()
		chorded = false
	elif event.is_action_pressed("tool_rotate") and not event is InputEventJoypadButton:
		tool.rotate_build()
	elif tool.using and InputBindings.is_wheel(event) and event.pressed and not InputBindings.is_wheel_zoom(event):
		# While a stroke is drawn the wheel turns no entry: Graben's slope, and
		# nothing for a row (its material stays).
		if tool.digging(): tool.digger.adjust_slope(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	else:
		handled = tool.dial.handle(event)
	return handled

## Back held (RiftTool._process): the grid at GRID_HOLD, the Rissgeflecht at
## RIFTWEAVE_HOLD. A second button whose release went elsewhere (a menu took
## it) is let go here, so its next press counts.
func hold(delta: float) -> void:
	if second_held and not Input.is_action_pressed("tool_second"):
		second_held = false
		tool.end_break()
	if back_time<0.0: return
	back_time += delta
	if back_time>=GRID_HOLD and not back_fired:
		back_fired = true
		tool.toggle_grid()
	var riftweave: Variant = tool.app.get("riftweave")   # the app wires its screen in with the world
	if back_time>=RIFTWEAVE_HOLD and back_fired and riftweave is RiftweaveScreen and not riftweave.is_open():
		back_time = -1.0
		if riftweave.open(): tool.toggle_grid()   # the grid of the first stage goes back

## The size keys: Graben's width before the drag and its slope while it is
## dragged (the pad's chord sends them too); nothing else has a size.
func _size(dir: int) -> void:
	if not tool.digging(): return
	if tool.using: tool.digger.adjust_slope(dir)
	else: tool.digger.adjust_width(dir)

## Whether the second button's press scoops water instead of breaking (user
## 2026-10-27): with the sprint key (Shift) held on the keyboard, with the
## chord key (LB) held on the pad, whose LT moves as an axis.
func _scooping(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton: return Input.is_action_pressed("tool_chord")
	return Input.is_action_pressed("sprint")

## True for a pad button pressed while the chord key (LB) is held.
func _chord(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and Input.is_action_pressed("tool_chord")

## Whether `event` is the pad's ult chord: RB (sprint) pressed while LB
## (the tool's chord key) is held, in a mode an ult is cast in.
func _ult_chord(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and event.is_action_pressed("sprint") and Input.is_action_pressed("tool_chord") and tool.ult_mode()
