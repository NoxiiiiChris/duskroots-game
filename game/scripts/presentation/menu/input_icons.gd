class_name InputIcons
extends RefCounted
## Input icons for menus and hint lines (A4.95). Two approved pixel atlases in
## `assets/runtime/ui/input_icons/v1` (rune stone: floating menus and hint
## lines, ink: codex pages) are indexed by the game's binding strings:
## "key:<physical keycode>", "mouse:<button>", per pad family
## "<xbox|ps|switch>/joy_button:<n>" and "/joy_axis:<n>" (triggers), plus the
## generic "pad/joy_stick:left|right" and "pad/joy_button:7|8" (stick presses).
## Callers pass the binding without the pad prefix; the family is picked here.
## A missing index, atlas or icon fails closed: null, or the text cap of node().

const FOLDER := "res://assets/runtime/ui/input_icons/v1/"
const INDEX_FILE := "index.json"
const ATLAS_EXTENSION := ".png"
const STYLE_RUNE_STONE := "rune_stone"
const STYLE_INK := "ink"
const STYLES := [STYLE_RUNE_STONE,STYLE_INK]
const VARIANT_NORMAL := "normal"
const VARIANT_FOCUS := "focus"
const VARIANT_PRESSED := "pressed"
const VARIANT_LOCKED := "locked"
const PAD_XBOX := "xbox"
const PAD_PLAYSTATION := "ps"
const PAD_SWITCH := "switch"
## Prefix of the icons shared by every pad family.
const PAD_GENERIC := "pad"
const PLAYSTATION_NAMES := ["playstation","ps3","ps4","ps5","dualshock","dualsense"]
const SWITCH_NAMES := ["nintendo","switch","joy-con","joycon"]
const STICK_LEFT := "joy_stick:left"
const STICK_RIGHT := "joy_stick:right"

## Icon cell used for caps while the index is unavailable.
const DEFAULT_CELL := 16
## Generous bound for any atlas coordinate read from the index.
const MAX_COORDINATE := 65536

## Text cap where the atlas has no icon: face, shade (thicker bottom edge),
## outline and text colour per style.
const CAP_COLOURS := {
	STYLE_RUNE_STONE: {"face":Color("3a4767"),"shade":Color("27304a"),"outline":Color("0c1022"),"text":Color("6ff2e0")},
	STYLE_INK: {"face":Color("efdfb6"),"shade":Color("b8996a"),"outline":Color("4e2f18"),"text":Color("5a3319")},
}
const CAP_FONT_SIZE := 11
const CAP_OUTLINE := 1
const CAP_SHADE := 2
const CAP_PADDING := 3

## Validated index: {"cell","slot","variants","icons"} (icons: id -> Rect2i of
## the first variant); empty when the index is missing or malformed.
static var _index: Dictionary = {}
static var _index_loaded := false
static var _atlases: Dictionary = {}
static var _textures: Dictionary = {}

## The icon of `input` ("key:65", "mouse:2", "joy_button:0", "joy_axis:5",
## "joy_stick:left") as an AtlasTexture, or null when the index has none. Joy
## inputs look up `<pad>/…` first (pad "" = the connected pad), then `pad/…`.
static func texture(input: String, style: String = STYLE_RUNE_STONE, variant: String = VARIANT_NORMAL, pad: String = "") -> Texture2D:
	var id := _resolve(input,pad)
	if id=="": return null
	var key := "%s|%s|%s" % [style,variant,id]
	if not _textures.has(key): _textures[key] = _make(id,style,variant)
	return _textures[key]

static func has(input: String, pad: String = "") -> bool:
	return _resolve(input,pad)!=""

## Pad family from the joypad's reported name; Xbox is the default.
static func pad_family(joy_name: String) -> String:
	var lower := joy_name.to_lower()
	for hint: String in PLAYSTATION_NAMES:
		if lower.contains(hint): return PAD_PLAYSTATION
	for hint: String in SWITCH_NAMES:
		if lower.contains(hint): return PAD_SWITCH
	return PAD_XBOX

## Family of the first connected joypad (Xbox when none is connected).
static func connected_pad() -> String:
	var pads := Input.get_connected_joypads()
	return pad_family(Input.get_joy_name(pads[0])) if not pads.is_empty() else PAD_XBOX

## Input event -> binding string without pad prefix ("" when it has none).
static func input_of_event(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key!=null:
		var code: int = key.physical_keycode if key.physical_keycode!=KEY_NONE else key.keycode
		return "key:%d" % code if code!=KEY_NONE else ""
	var click := event as InputEventMouseButton
	if click!=null: return "mouse:%d" % click.button_index
	var button := event as InputEventJoypadButton
	if button!=null: return "joy_button:%d" % button.button_index
	var motion := event as InputEventJoypadMotion
	if motion!=null:
		match motion.axis:
			JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT: return "joy_axis:%d" % motion.axis
			JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y: return STICK_LEFT
			JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y: return STICK_RIGHT
	return ""

## Inputs of an InputMap action's events of one device class, in InputMap
## order, without duplicates: keyboard and mouse (pad false) or joypad (true).
static func action_inputs(action: String, pad: bool) -> Array[String]:
	var result: Array[String] = []
	if not InputMap.has_action(action): return result
	for event: InputEvent in InputMap.action_get_events(action):
		var on_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
		if on_pad!=pad: continue
		var input := input_of_event(event)
		if input!="" and not input in result: result.append(input)
	return result

## The icon at `scale` times its atlas size (nearest, never stretched by a
## container), or the text cap where the atlas has none.
static func node(input: String, style: String = STYLE_RUNE_STONE, variant: String = VARIANT_NORMAL, pad: String = "", scale: int = 1) -> Control:
	var icon := texture(input,style,variant,pad)
	if icon==null: return cap(SettingsSchema.input_label(input),style)
	var rect := TextureRect.new()
	rect.name = "InputIcon"
	rect.texture = icon
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.custom_minimum_size = icon.get_size()*maxi(scale,1)
	return rect

## A small stone/ink key with `text` on it: outline, face and a thicker shade
## along the bottom edge in the style's colours.
static func cap(text: String, style: String = STYLE_RUNE_STONE) -> Control:
	var colours: Dictionary = CAP_COLOURS.get(style,CAP_COLOURS[STYLE_RUNE_STONE])
	var outline := PanelContainer.new()
	outline.name = "InputCap"
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	outline.custom_minimum_size = Vector2(cell(),cell())
	var frame := StyleBoxFlat.new()
	frame.bg_color = colours["outline"]
	frame.set_content_margin_all(CAP_OUTLINE)
	outline.add_theme_stylebox_override("panel",frame)
	var face := PanelContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = colours["face"]
	plate.border_color = colours["shade"]
	plate.border_width_bottom = CAP_SHADE
	plate.content_margin_left = CAP_PADDING
	plate.content_margin_right = CAP_PADDING
	face.add_theme_stylebox_override("panel",plate)
	outline.add_child(face)
	var label := MenuStyle.note(text,CAP_FONT_SIZE,colours["text"])
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	face.add_child(label)
	return outline

## Height of one icon cell (the index' `cell`).
static func cell() -> int:
	return int(_data().get("cell",DEFAULT_CELL))

## The atlas image of a style, or null when it cannot be loaded.
static func atlas(style: String) -> Texture2D:
	if not style in STYLES: return null
	if not _atlases.has(style):
		var path := FOLDER+style+ATLAS_EXTENSION
		var loaded: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		if loaded==null: push_warning("InputIcons: atlas %s is missing." % path)
		_atlases[style] = loaded
	return _atlases[style]

## Validated copy of an index.json text; empty when it is not usable. Numbers
## must be whole and non-negative, every variant name unique, every icon a
## plain {x, y, w}.
static func parse_index(text: String) -> Dictionary:
	if text=="": return {}
	var root: Variant = JSON.parse_string(text)
	if typeof(root)!=TYPE_DICTIONARY: return {}
	var cell_size := _whole(root.get("cell"))
	var slot := _whole(root.get("slot"))
	var raw_variants: Variant = root.get("variants")
	var raw_icons: Variant = root.get("icons")
	if cell_size<=0 or slot<=0: return {}
	if typeof(raw_variants)!=TYPE_ARRAY or raw_variants.is_empty(): return {}
	if typeof(raw_icons)!=TYPE_DICTIONARY or raw_icons.is_empty(): return {}
	var variants: Array[String] = []
	for variant: Variant in raw_variants:
		if typeof(variant)!=TYPE_STRING or variant in variants: return {}
		variants.append(variant)
	var icons := {}
	for id: Variant in raw_icons:
		var entry: Variant = raw_icons[id]
		if typeof(id)!=TYPE_STRING or typeof(entry)!=TYPE_DICTIONARY: return {}
		var left := _whole(entry.get("x"))
		var top := _whole(entry.get("y"))
		var width := _whole(entry.get("w"))
		if left<0 or top<0 or width<=0: return {}
		icons[id] = Rect2i(left,top,width,cell_size)
	return {"cell":cell_size,"slot":slot,"variants":variants,"icons":icons}

## The validated index, read once (empty and one warning when unusable).
static func _data() -> Dictionary:
	if _index_loaded: return _index
	_index_loaded = true
	var path := FOLDER+INDEX_FILE
	_index = parse_index(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	if _index.is_empty(): push_warning("InputIcons: %s is missing or malformed; no input icons." % path)
	return _index

## Binding id in the index: pad inputs prefer the family, then the generic one.
static func _resolve(input: String, pad: String) -> String:
	var icons: Dictionary = _data().get("icons",{})
	if icons.is_empty(): return ""
	if input.begins_with("joy_"):
		var specific := "%s/%s" % [pad if pad!="" else connected_pad(),input]
		if icons.has(specific): return specific
		var generic := "%s/%s" % [PAD_GENERIC,input]
		return generic if icons.has(generic) else ""
	return input if icons.has(input) else ""

static func _make(id: String, style: String, variant: String) -> Texture2D:
	var data := _data()
	var step: int = (data["variants"] as Array).find(variant)
	var sheet := atlas(style)
	if step<0 or sheet==null: return null
	var base: Rect2i = (data["icons"] as Dictionary)[id]
	var region := Rect2i(base.position+Vector2i(step*int(data["slot"]),0),base.size)
	if not Rect2i(Vector2i.ZERO,Vector2i(sheet.get_size())).encloses(region):
		push_warning("InputIcons: %s (%s) lies outside the %s atlas." % [id,variant,style])
		return null
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = Rect2(region)
	return result

## A non-negative whole number read from JSON (it parses as float), else -1.
static func _whole(value: Variant) -> int:
	match typeof(value):
		TYPE_INT: return value if value>=0 else -1
		TYPE_FLOAT: return int(value) if value>=0.0 and value<=MAX_COORDINATE and value==floorf(value) else -1
	return -1
