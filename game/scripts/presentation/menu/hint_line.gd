class_name HintLine
extends HBoxContainer
## Key-hint line along the bottom of a menu screen (A4.95): the icons of the
## inputs followed by what they do, "[Enter] choose  ·  [Esc] back". Items name
## inputs semantically (INPUTS); the line shows the keyboard or the pad set of
## the device the player used last and swaps all lines when that changes.
## Items without an input on the current device are left out.

const GROUP := &"hint_lines"
const DEVICE_KEYBOARD := "keyboard"
const DEVICE_PAD := "pad"
## A stick or trigger must move farther than this to count as pad use.
const PAD_MOTION_THRESHOLD := 0.5
const SEPARATOR := "  ·  "
## Pixels between the icons of one item, and between its icons and its text.
const ICON_GAP := 2
const TEXT_GAP := 6

## Semantic input -> binding strings per device (built from the engine's constants).
const INPUTS := {
	"accept": {DEVICE_KEYBOARD: ["key:%d" % KEY_ENTER],DEVICE_PAD: ["joy_button:%d" % JOY_BUTTON_A]},
	"cancel": {DEVICE_KEYBOARD: ["key:%d" % KEY_ESCAPE],DEVICE_PAD: ["joy_button:%d" % JOY_BUTTON_B]},
	"delete": {DEVICE_KEYBOARD: ["key:%d" % KEY_DELETE],DEVICE_PAD: []},
	"change": {DEVICE_KEYBOARD: ["key:%d" % KEY_LEFT,"key:%d" % KEY_RIGHT],DEVICE_PAD: ["joy_button:%d" % JOY_BUTTON_DPAD_LEFT,"joy_button:%d" % JOY_BUTTON_DPAD_RIGHT]},
	"up_down": {DEVICE_KEYBOARD: ["key:%d" % KEY_UP,"key:%d" % KEY_DOWN],DEVICE_PAD: ["joy_button:%d" % JOY_BUTTON_DPAD_UP,"joy_button:%d" % JOY_BUTTON_DPAD_DOWN]},
}

## Translation keys (data/localization/ui.json) of the hint words.
const WORD_CHOOSE := "HINT_WORD_CHOOSE"
const WORD_BACK := "HINT_WORD_BACK"
const WORD_CONTINUE := "HINT_WORD_CONTINUE"
const WORD_PLAY := "HINT_WORD_PLAY"
const WORD_DELETE := "HINT_WORD_DELETE"
const WORD_CANCEL := "HINT_WORD_CANCEL"
const WORD_CHANGE := "HINT_WORD_CHANGE"

## The device the player used last; shared by every line.
static var device: String = DEVICE_KEYBOARD

var _items: Array = []
var _shown: Array[String] = []

func _init(items: Array = []) -> void:
	_items = items.duplicate(true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation",0)
	# Menus are also shown while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	add_to_group(GROUP)
	rebuild()

## One hint: `inputs` are INPUTS names, `text` the translated word.
static func item(inputs: Array, text: String) -> Dictionary:
	return {"inputs":inputs,"text":text}

static func menu() -> Array[Dictionary]:
	return [item(["accept"],_word(WORD_CHOOSE)),item(["cancel"],_word(WORD_BACK))]

static func back() -> Array[Dictionary]:
	return [item(["accept","cancel"],_word(WORD_BACK))]

static func pause() -> Array[Dictionary]:
	return [item(["accept"],_word(WORD_CHOOSE)),item(["cancel"],_word(WORD_CONTINUE))]

static func worlds() -> Array[Dictionary]:
	return [item(["accept"],_word(WORD_PLAY)),item(["delete"],_word(WORD_DELETE)),item(["cancel"],_word(WORD_BACK))]

static func loading() -> Array[Dictionary]:
	return [item(["cancel"],_word(WORD_CANCEL))]

static func settings() -> Array[Dictionary]:
	return [item(["change"],_word(WORD_CHANGE)),item(["accept"],_word(WORD_CHOOSE)),item(["cancel"],_word(WORD_BACK))]

## Device an event shows the player is using ("" when it says nothing).
static func device_of_event(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key!=null: return DEVICE_KEYBOARD if key.pressed else ""
	var click := event as InputEventMouseButton
	if click!=null: return DEVICE_KEYBOARD if click.pressed else ""
	var button := event as InputEventJoypadButton
	if button!=null: return DEVICE_PAD if button.pressed else ""
	var motion := event as InputEventJoypadMotion
	if motion!=null and absf(motion.axis_value)>PAD_MOTION_THRESHOLD: return DEVICE_PAD
	return ""

## Binding strings of the semantic `names` on `on_device`.
static func inputs_for(names: Array, on_device: String) -> Array[String]:
	var result: Array[String] = []
	for named: Variant in names:
		if not INPUTS.has(named):
			push_warning("HintLine: unknown input name %s." % named)
			continue
		for input: String in (INPUTS[named] as Dictionary).get(on_device,[]): result.append(input)
	return result

## Redraw the items for the current device.
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_shown.clear()
	var first := true
	for entry: Dictionary in _items:
		var inputs := inputs_for(entry["inputs"],device)
		if inputs.is_empty(): continue
		if not first: add_child(_separator())
		first = false
		add_child(_item_node(inputs,str(entry["text"])))
		_shown.append_array(inputs)

## Flat list of the binding strings currently shown.
func shown_inputs() -> Array:
	return _shown.duplicate()

func _input(event: InputEvent) -> void:
	note_event(get_tree(),event)

## What an input event says about the device in use, for every reader of
## `device` (hint lines, world prompts): a change redraws all hint lines.
static func note_event(tree: SceneTree, event: InputEvent) -> void:
	var used := device_of_event(event)
	if used=="" or used==device: return
	device = used
	if tree!=null: tree.call_group(GROUP,&"rebuild")

func _item_node(inputs: Array[String], text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",TEXT_GAP)
	var icons := HBoxContainer.new()
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icons.add_theme_constant_override("separation",ICON_GAP)
	for input: String in inputs: icons.add_child(InputIcons.node(input))
	line.add_child(icons)
	line.add_child(_note(text))
	return line

func _separator() -> Label:
	return _note(SEPARATOR)

func _note(text: String) -> Label:
	var label := MenuStyle.note(text,MenuStyle.NOTE_SIZE,MenuStyle.DIM)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

static func _word(key: String) -> String:
	return DuskrootLocale.t(key)
