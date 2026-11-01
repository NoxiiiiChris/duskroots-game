class_name MenuStyle
extends RefCounted
## Floating menu look (user decision 2026-09-24, mockup variant A): no panels;
## entries are Rubik text drifting in space. The focused or hovered entry is
## the "Runenstein" (user 2026-10-25): letters lit from within in stepped
## rift bands, a floating rune stone before them (MenuEntry, MenuMarker).
## Pixel pieces stand on the HUD grid (TEXEL).

const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
## Slider sound: at most one tick per this many milliseconds while dragging.
const SLIDER_TICK_MS := 80

const IDLE := Color("cec8b2")
const DIM := Color("96968c")
const ACCENT := Color("e1c682")
const GLOW := Color(0.47,0.67,1.0,0.55)
const BRONZE := Color("b87a40")
const ERROR := Color("ffb49a")
const DISABLED := Color(0.59,0.59,0.55,0.45)
## Entries (Runenstein): slate when idle, pale rift-white when lit, the rift
## colour of their bands and of the marker's rune, the engraved edge.
const ENTRY_IDLE := Color("b2acc6")
const ENTRY_LIT := Color("e2fff6")
const ENTRY_DISABLED := Color(0.36,0.345,0.455,0.59)
const RIFT := Color("6ff2e0")
const ENGRAVE := Color("050918")
## Canvas units per texel of the menu's pixel pieces: the HUD's grid (4
## physical pixels at 1080p).
const TEXEL := 2

## Sizes on the logical GUI canvas (UiScale keeps it >= 960x540).
const ENTRY_SIZE := 22
const SMALL_SIZE := 17
const NOTE_SIZE := 14
const HEADING_SIZE := 15
const TITLE_SIZE := 26

static func heading(text: String) -> Label:
	var label := note(text,HEADING_SIZE,DIM)
	label.add_theme_font_override("font",Typography.SCREEN_BOLD)
	label.uppercase = true
	return label

static func title(text: String) -> Label:
	var label := note(text,TITLE_SIZE,ACCENT)
	label.add_theme_font_override("font",Typography.SCREEN_BOLD)
	return label

static func note(text: String, size: int = NOTE_SIZE, colour: Color = DIM) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_override("font",Typography.SCREEN_REGULAR)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",colour)
	label.add_theme_color_override("font_shadow_color",Color(0,0,0,0.6))
	label.add_theme_constant_override("shadow_offset_x",0)
	label.add_theme_constant_override("shadow_offset_y",2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Transparent style: floating components never draw a panel.
static func empty() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()

## Bronze underline for text fields and the slider track.
static func underline(colour: Color, width: int = 2) -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = colour
	line.thickness = width
	line.grow_begin = 0
	line.grow_end = 0
	return line

static func field(text: String, placeholder: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.placeholder_text = placeholder
	edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	edit.custom_minimum_size = Vector2(320,40)
	edit.add_theme_font_override("font",Typography.SCREEN_BOLD)
	edit.add_theme_font_size_override("font_size",SMALL_SIZE+1)
	edit.add_theme_color_override("font_color",IDLE)
	edit.add_theme_color_override("font_placeholder_color",DIM)
	edit.add_theme_color_override("caret_color",ACCENT)
	edit.add_theme_color_override("selection_color",Color(0.47,0.67,1.0,0.35))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.03,0.04,0.09,0.45)
	normal.border_color = BRONZE.darkened(0.2)
	normal.border_width_bottom = 2
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	var focus := normal.duplicate() as StyleBoxFlat
	# Opaque enough that the glow only shows around the field, not through it.
	focus.bg_color = Color(0.03,0.04,0.09,0.92)
	focus.border_color = ACCENT
	focus.shadow_color = GLOW
	focus.shadow_size = 6
	edit.add_theme_stylebox_override("normal",normal)
	edit.add_theme_stylebox_override("focus",focus)
	edit.add_theme_stylebox_override("read_only",normal)
	edit.focus_entered.connect(func() -> void: edit.add_theme_color_override("font_color",ACCENT))
	edit.focus_exited.connect(func() -> void: edit.add_theme_color_override("font_color",IDLE))
	edit.mouse_entered.connect(func() -> void: if edit.is_visible_in_tree(): edit.grab_focus())
	return edit
