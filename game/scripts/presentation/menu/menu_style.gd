class_name MenuStyle
extends RefCounted
## Floating menu look (user decision 2026-09-24, mockup variant A): no panels;
## entries are Rubik text drifting in space. The focused or hovered entry
## turns the HUD gold accent with a soft blue glow and the HUD gem arrow in
## front of it. Colours and pixel pieces come from the accepted HUD (hq_v3).

const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
## Slider sound: at most one tick per this many milliseconds while dragging.
const SLIDER_TICK_MS := 80
const GEM := preload("res://art/2d/ui/hq_v3/cap_left.png")
const GEM_BACK := preload("res://art/2d/ui/hq_v3/cap_right.png")
const BAR_FRAME := preload("res://art/2d/ui/hq_v3/bar_frame.png")

const IDLE := Color("cec8b2")
const DIM := Color("96968c")
const ACCENT := Color("e1c682")
const GLOW := Color(0.47,0.67,1.0,0.55)
const BRONZE := Color("b87a40")
const ERROR := Color("ffb49a")
const DISABLED := Color(0.59,0.59,0.55,0.45)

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

static func slider(value: float, low: float, high: float, step: float) -> HSlider:
	var slide := HSlider.new()
	slide.min_value = low
	slide.max_value = high
	slide.step = step
	slide.value = value
	slide.custom_minimum_size = Vector2(220,28)
	slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05,0.06,0.12,0.8)
	track.border_color = BRONZE.darkened(0.25)
	track.set_border_width_all(1)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var filled := StyleBoxFlat.new()
	filled.bg_color = Color("587fff")
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	var filled_focus := filled.duplicate() as StyleBoxFlat
	filled_focus.bg_color = ACCENT
	slide.add_theme_stylebox_override("slider",track)
	slide.add_theme_stylebox_override("grabber_area",filled)
	slide.add_theme_stylebox_override("grabber_area_highlight",filled_focus)
	slide.add_theme_stylebox_override("focus",empty())
	var gem := _scaled(GEM,2)
	slide.add_theme_icon_override("grabber",gem)
	slide.add_theme_icon_override("grabber_highlight",gem)
	slide.mouse_entered.connect(func() -> void: if slide.is_visible_in_tree(): slide.grab_focus())
	slide.value_changed.connect(func(_value: float) -> void:
		# A drag steps many times a second; tick at most every SLIDER_TICK_MS.
		var now := Time.get_ticks_msec()
		if now-int(slide.get_meta(&"sfx_tick",0))<SLIDER_TICK_MS: return
		slide.set_meta(&"sfx_tick",now)
		var audio := AudioDirector.of(slide)
		if audio!=null: audio.play(&"sfx_ui_slider"))
	return slide

static var _scaled_cache := {}
static func _scaled(texture: Texture2D, factor: int) -> Texture2D:
	var key := "%s@%d" % [texture.resource_path,factor]
	if _scaled_cache.has(key): return _scaled_cache[key]
	var image := texture.get_image()
	image.resize(image.get_width()*factor,image.get_height()*factor,Image.INTERPOLATE_NEAREST)
	var result := ImageTexture.create_from_image(image)
	_scaled_cache[key] = result
	return result
