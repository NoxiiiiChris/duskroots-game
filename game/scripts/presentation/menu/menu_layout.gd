class_name MenuLayout
extends RefCounted
## Screen layouts for the floating menus. Every screen is rebuilt inside the
## app's full-canvas `menu_items` root: a centred column, or the world view
## split (planet left, list right), plus a key-hint line at the bottom.

const COLUMN_WIDTH := 460
const HINT_MARGIN := 18
const HINT_HEIGHT := 20

static func clear(root: Control) -> void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()

## Centred column; `top` > 0 pins it that far below the top edge instead.
static func column(root: Control, width: int = COLUMN_WIDTH, separation: int = 12, top: int = 0) -> VBoxContainer:
	var holder: Container = CenterContainer.new() if top<=0 else MarginContainer.new()
	holder.name = "ColumnHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if top>0:
		holder.add_theme_constant_override("margin_top",top)
		holder.add_theme_constant_override("margin_bottom",HINT_MARGIN+24)
	root.add_child(holder)
	var box := VBoxContainer.new()
	box.name = "Column"
	box.custom_minimum_size.x = width
	box.add_theme_constant_override("separation",separation)
	if top>0: box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(box)
	return box

## Two floating halves: [left, right] columns, both vertically centred.
static func split(root: Control, left_width: int = 380, right_width: int = 360) -> Array:
	var holder := CenterContainer.new()
	holder.name = "SplitHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	var row := HBoxContainer.new()
	row.name = "Split"
	row.add_theme_constant_override("separation",56)
	holder.add_child(row)
	var left := VBoxContainer.new()
	left.name = "Left"
	left.custom_minimum_size.x = left_width
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation",6)
	var right := VBoxContainer.new()
	right.name = "Right"
	right.custom_minimum_size.x = right_width
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation",10)
	row.add_child(left)
	row.add_child(right)
	return [left,right]

## Key hints along the bottom edge, e.g. "[Enter] choose  ·  [Esc] back";
## `items` come from HintLine (item() or its presets).
static func hints(root: Control, items: Array) -> HintLine:
	var line := HintLine.new(items)
	line.name = "Hints"
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_top = -HINT_MARGIN-HINT_HEIGHT
	line.offset_bottom = -HINT_MARGIN
	# A taller line (a cap with a wide font) grows upward, never off the screen.
	line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(line)
	return line

## A floating entry added to `parent`.
static func entry(parent: Node, text: String, callback: Callable, size: int = MenuStyle.ENTRY_SIZE) -> MenuEntry:
	var button := MenuEntry.new(text,size)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

## Row of entries side by side (tabs, footers, dialog answers).
static func row(parent: Node, separation: int = 36) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",separation)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(line)
	return line

## Label on the left, control on the right (settings rows).
static func setting_row(parent: Node, caption: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",16)
	parent.add_child(line)
	var label := MenuStyle.note(caption,MenuStyle.SMALL_SIZE,MenuStyle.IDLE)
	label.custom_minimum_size.x = 190
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(label)
	return line

## The calm fade between two screens (A4.95, no rift glow): `host` darkens,
## `then` builds the next screen at the darkest point, the dark lifts again.
## The veil is a child of `host`, so clearing the screen below leaves it.
const FADE_COLOUR := Color("05060f")
const FADE_ALPHA := 0.85
const FADE_HALF_SECONDS := 0.25

static func fade_through(host: Control, then: Callable) -> void:
	var veil := ColorRect.new()
	veil.name = "FadeVeil"
	veil.color = Color(FADE_COLOUR,0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(veil)
	var tween := veil.create_tween()
	tween.tween_property(veil,"color:a",FADE_ALPHA,FADE_HALF_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(then)
	tween.tween_property(veil,"color:a",0.0,FADE_HALF_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(veil.queue_free)

## Floating planet: a slow vertical drift, as if it hangs in space.
static func float_gently(node: Control, amplitude: float = 5.0, seconds: float = 3.2) -> void:
	var tween := node.create_tween().set_loops()
	tween.tween_property(node,"position:y",amplitude,seconds).as_relative().set_trans(Tween.TRANS_SINE)
	tween.tween_property(node,"position:y",-amplitude,seconds).as_relative().set_trans(Tween.TRANS_SINE)
