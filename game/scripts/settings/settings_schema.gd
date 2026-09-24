class_name SettingsSchema
extends RefCounted
## Application settings schema (application-shell contract, 2026-09-12).
##
## One definition per setting: id ("category/key"), category, type, default,
## bounds or allowed values, and whether a change needs the timed display
## confirmation. Settings are independent of world saves, DuskrootWorld and
## WorldGenerationConfig. Only options with a real runtime consumer exist.

const VERSION := 1
const CATEGORIES := ["controls","graphics","audio"]

const WINDOW_MODES := ["windowed","fullscreen","exclusive_fullscreen"]
const WINDOW_SIZES := ["1280x800","1440x900","1600x900","1600x1000","1920x1080","1920x1200","2560x1440"]
const FPS_CAPS := [0,30,60,90,120,144,165,240]

## Gameplay actions the player may rebind (keyboard and mouse buttons).
## "menu" stays on Escape so a bad binding can never lock the player out;
## "punch" keeps its cursor-aimed mouse dispatch (one-click alternating-hand
## contract); the animation lab is a developer context.
const REBINDABLE := ["move_up","move_down","move_left","move_right","sprint","jump","interact","sit","zoom_in","zoom_out","save_session"]
const ACTION_LABELS := {"move_up":"Move up","move_down":"Move down","move_left":"Move left","move_right":"Move right",
	"sprint":"Run","jump":"Jump","interact":"Interact","sit":"Sit","zoom_in":"Zoom in","zoom_out":"Zoom out","save_session":"Quick save"}
## Inputs that can never be bound: Escape opens the menu and cancels capture;
## the left mouse button is the attack.
const RESERVED := ["key:%d" % KEY_ESCAPE,"mouse:%d" % MOUSE_BUTTON_LEFT]
const SLOTS := 2

static var _definitions: Array[Dictionary] = []

static func definitions() -> Array[Dictionary]:
	if not _definitions.is_empty(): return _definitions
	var result: Array[Dictionary] = []
	for action: String in REBINDABLE:
		result.append({"id":"controls/"+action,"category":"controls","type":"binding","default":default_binding(action),"label":ACTION_LABELS[action]})
	result.append({"id":"controls/stick_deadzone","category":"controls","type":"float","default":0.25,"min":0.05,"max":0.6,"label":"Stick deadzone"})
	result.append({"id":"graphics/window_mode","category":"graphics","type":"enum","default":"windowed","options":WINDOW_MODES,"confirm":true,"label":"Display mode"})
	result.append({"id":"graphics/window_size","category":"graphics","type":"enum","default":"1280x800","options":WINDOW_SIZES,"confirm":true,"label":"Window size"})
	result.append({"id":"graphics/monitor","category":"graphics","type":"int","default":0,"min":0,"max":7,"confirm":true,"label":"Monitor"})
	result.append({"id":"graphics/vsync","category":"graphics","type":"bool","default":true,"label":"VSync"})
	result.append({"id":"graphics/fps_cap","category":"graphics","type":"enum","default":0,"options":FPS_CAPS,"label":"Frame rate cap"})
	result.append({"id":"audio/master_volume","category":"audio","type":"float","default":0.8,"min":0.0,"max":1.0,"label":"Master volume"})
	result.append({"id":"audio/master_mute","category":"audio","type":"bool","default":false,"label":"Mute"})
	_definitions = result
	return _definitions

static func definition(id: String) -> Dictionary:
	for entry: Dictionary in definitions():
		if entry.id==id: return entry
	return {}

static func ids(category: String = "") -> PackedStringArray:
	var result := PackedStringArray()
	for entry: Dictionary in definitions():
		if category=="" or entry.category==category: result.append(entry.id)
	return result

static func defaults() -> Dictionary:
	var result := {}
	for entry: Dictionary in definitions(): result[entry.id] = _copy(entry.default)
	return result

static func requires_confirmation(id: String) -> bool:
	return bool(definition(id).get("confirm",false))

## Default binding slots of an action, from the installed defaults.
static func default_binding(action: String) -> Array:
	var slots := []
	for key: int in InputBindings.BINDINGS.get(action,[]): slots.append("key:%d" % key)
	for button: int in InputBindings.MOUSE_BINDINGS.get(action,[]): slots.append("mouse:%d" % button)
	slots = slots.slice(0,SLOTS)
	while slots.size()<SLOTS: slots.append("")
	return slots

## Sanitised copy of `value` for setting `id`, or null when it is invalid.
static func validate(id: String, value: Variant) -> Variant:
	var entry := definition(id)
	if entry.is_empty(): return null
	match str(entry.type):
		"bool":
			return value if typeof(value)==TYPE_BOOL else null
		"int":
			if typeof(value)!=TYPE_INT: return null
			return value if value>=int(entry.min) and value<=int(entry.max) else null
		"float":
			if typeof(value)!=TYPE_FLOAT and typeof(value)!=TYPE_INT: return null
			var number := float(value)
			if is_nan(number) or is_inf(number) or number<float(entry.min) or number>float(entry.max): return null
			return number
		"enum":
			for option: Variant in entry.options:
				if typeof(option)==typeof(value) and option==value: return value
			return null
		"binding":
			return valid_binding(value)
	return null

## Two slots of "key:<physical keycode>", "mouse:<button>" or "" (empty).
static func valid_binding(value: Variant) -> Variant:
	if typeof(value)!=TYPE_ARRAY or value.size()!=SLOTS: return null
	var result := []
	var any := false
	for slot: Variant in value:
		if typeof(slot)!=TYPE_STRING: return null
		if slot=="":
			result.append("")
			continue
		if not valid_input(slot) or slot in RESERVED or slot in result: return null
		result.append(slot)
		any = true
	return result if any else null

static func valid_input(text: String) -> bool:
	var parts := text.split(":")
	if parts.size()!=2 or not parts[1].is_valid_int(): return false
	var code := int(parts[1])
	match parts[0]:
		"key": return code>0 and code!=KEY_UNKNOWN and OS.get_keycode_string(code)!=""
		"mouse": return code>=MOUSE_BUTTON_LEFT and code<=MOUSE_BUTTON_XBUTTON2
	return false

## Input event -> binding string ("" when the event cannot be bound).
static func input_from_event(event: InputEvent) -> String:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		var text := "key:%d" % code
		return text if valid_input(text) and not text in RESERVED else ""
	if event is InputEventMouseButton and event.pressed:
		var text := "mouse:%d" % event.button_index
		return text if valid_input(text) and not text in RESERVED else ""
	return ""

static func event_from_input(text: String) -> InputEvent:
	if not valid_input(text): return null
	var code := int(text.split(":")[1])
	if text.begins_with("key:"):
		var key := InputEventKey.new()
		key.physical_keycode = code
		return key
	var button := InputEventMouseButton.new()
	button.button_index = code
	return button

## Layout-correct label: the physical key as printed on this keyboard.
static func input_label(text: String) -> String:
	if text=="": return "—"
	if not valid_input(text): return "?"
	var code := int(text.split(":")[1])
	if text.begins_with("key:"):
		var local: int = DisplayServer.keyboard_get_keycode_from_physical(code) if DisplayServer.get_name()!="headless" else KEY_NONE
		var name := OS.get_keycode_string(local if local!=KEY_NONE else code)
		return name if name!="" else OS.get_keycode_string(code)
	match code:
		MOUSE_BUTTON_RIGHT: return "Right mouse"
		MOUSE_BUTTON_MIDDLE: return "Middle mouse"
		MOUSE_BUTTON_WHEEL_UP: return "Wheel up"
		MOUSE_BUTTON_WHEEL_DOWN: return "Wheel down"
		MOUSE_BUTTON_WHEEL_LEFT: return "Wheel left"
		MOUSE_BUTTON_WHEEL_RIGHT: return "Wheel right"
		MOUSE_BUTTON_XBUTTON1: return "Mouse back"
		MOUSE_BUTTON_XBUTTON2: return "Mouse forward"
	return "Mouse %d" % code

## Actions (other than `except`) that already use `input`.
static func conflicts(values: Dictionary, input: String, except: String = "") -> PackedStringArray:
	var result := PackedStringArray()
	if input=="": return result
	for action: String in REBINDABLE:
		var id := "controls/"+action
		if id==except: continue
		if input in values.get(id,[]): result.append(id)
	return result

## Field validation plus cross-field binding uniqueness: an action whose
## input is already taken falls back to its default, and if that still
## collides every binding returns to defaults. Returns [values, issues].
static func sanitize(raw: Dictionary) -> Array:
	var values := defaults()
	var issues := PackedStringArray()
	for id: String in raw:
		if definition(id).is_empty():
			issues.append("Unknown setting ignored: "+id)
			continue
		var clean: Variant = validate(id,raw[id])
		if clean==null:
			issues.append("Invalid value for %s; using the default." % id)
		else:
			values[id] = clean
	var used := {}
	var collided := false
	for action: String in REBINDABLE:
		var id := "controls/"+action
		var taken := false
		for slot: String in values[id]:
			if slot!="" and used.has(slot): taken = true
		if taken:
			issues.append("Binding for %s collided; using the default." % action)
			values[id] = default_binding(action)
		for slot: String in values[id]:
			if slot=="": continue
			if used.has(slot): collided = true
			used[slot] = true
	if collided:
		issues.append("Bindings collided with defaults; all bindings reset.")
		for action: String in REBINDABLE: values["controls/"+action] = default_binding(action)
	return [values,issues]

static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if typeof(value)==TYPE_ARRAY or typeof(value)==TYPE_DICTIONARY else value
