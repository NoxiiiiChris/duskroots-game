class_name MenuEntry
extends Button
## One floating menu entry: plain text without a panel. Focus and hover are
## one state (the pointer takes focus), so keyboard, controller and mouse
## always agree on which entry Enter/A/click activates. The look is the
## "Runenstein" (user 2026-10-25): an idle entry is slate text with an
## engraved edge below it; the focused one is lit from within, pale letters
## in two stepped rift bands, and the menu's rune stone floats before it
## (MenuMarker). The Button draws no text of its own (its font colours are
## clear): _draw paints edge, bands and letters, so they always line up.

## The rift bands round lit letters: [reach in canvas units, alpha], outer
## first; where they overlap their alphas add up.
const BANDS := [[2,0.10],[1,0.25]]
## Font outline size per canvas unit of reach: the text server strokes a
## quarter pixel per outline step.
const OUTLINE_PER_UNIT := 4
const ENGRAVE_OFFSET := Vector2(0,1)
const ENGRAVE_ALPHA := 0.9
const CLEAR := Color(0,0,0,0)
const NAV_ACTIONS := ["ui_up","ui_down","ui_left","ui_right","ui_focus_next","ui_focus_prev"]

var idle := MenuStyle.ENTRY_IDLE
var accent := MenuStyle.ENTRY_LIT
## Colour of the rift bands and of the marker's rune while this entry is lit.
var rift_colour := MenuStyle.RIFT
## Sound on press: a click, the softer back knock for Back entries, none for
## entries that sound on their own (value rows).
var press_sound := &"sfx_ui_click"

func _init(label_text: String = "", size: int = MenuStyle.ENTRY_SIZE) -> void:
	text = label_text
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	flat = true
	focus_mode = Control.FOCUS_ALL
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_theme_font_override("font",MenuStyle.Typography.SCREEN_BOLD)
	add_theme_font_size_override("font_size",size)
	for style: String in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(style,MenuStyle.empty())
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
		add_theme_color_override(key,CLEAR)
	add_theme_constant_override("outline_size",0)
	mouse_entered.connect(func() -> void: if not disabled and is_visible_in_tree(): grab_focus())
	mouse_entered.connect(func() -> void: if not disabled: _sfx(&"sfx_ui_hover"))
	focus_entered.connect(_on_focus_sound)
	pressed.connect(func() -> void: _sfx(&"sfx_ui_back" if name.ends_with("Back") else press_sound))
	focus_entered.connect(func() -> void: MenuMarker.follow(self))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

## Keyboard/controller navigation ticks; focus set by code (menu rebuilds)
## and by the pointer (it already ticked on mouse_entered) stays silent.
func _on_focus_sound() -> void:
	for action: String in NAV_ACTIONS:
		if Input.is_action_pressed(action):
			_sfx(&"sfx_ui_hover")
			return

func _sfx(id: StringName) -> void:
	if id==&"": return
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(id)

## Entry colours: idle text, lit text and the rift bands (and rune) round it.
func tint(idle_colour: Color, accent_colour: Color, band_colour: Color = MenuStyle.RIFT) -> void:
	idle = idle_colour
	accent = accent_colour
	rift_colour = band_colour
	queue_redraw()

## Lit: it has the focus and can be used.
func lit() -> bool:
	return has_focus() and not disabled

## The width of the text (canvas units).
func text_width() -> float:
	return get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_font_size("font_size")).x

## Where the text starts in the entry (canvas units).
func text_left() -> float:
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER: return (size.x-text_width())*0.5
		HORIZONTAL_ALIGNMENT_RIGHT: return size.x-text_width()
	return 0.0

func _draw() -> void:
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var at := Vector2(roundf(text_left()),roundf((size.y-font.get_height(font_size))*0.5+font.get_ascent(font_size)))
	if lit():
		for band: Array in BANDS:
			draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,int(band[0])*OUTLINE_PER_UNIT,Color(rift_colour,float(band[1])))
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,accent)
	elif disabled:
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,MenuStyle.ENTRY_DISABLED)
	else:
		draw_string(font,at+ENGRAVE_OFFSET,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(MenuStyle.ENGRAVE,ENGRAVE_ALPHA))
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,idle)
