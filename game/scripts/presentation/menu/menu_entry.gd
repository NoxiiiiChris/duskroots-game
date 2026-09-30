class_name MenuEntry
extends Button
## One floating menu entry: plain text without a panel. Focus and hover are
## one state (the pointer takes focus), shown as the gold accent, a soft
## blue glow and the HUD gem arrow before the text. Keyboard, controller and
## mouse therefore always agree on which entry Enter/A/click activates.

const GEM_GAP := 8

var gem: TextureRect
## Soft blue halo behind the focused text (Button draws no font shadow).
var glow: TextureRect
static var _glow_texture: GradientTexture2D
var accent := MenuStyle.ACCENT
## Sound on press: a click, the softer back knock for Back entries, none for
## entries that sound on their own (MenuOption steps).
var press_sound := &"sfx_ui_click"
const NAV_ACTIONS := ["ui_up","ui_down","ui_left","ui_right","ui_focus_next","ui_focus_prev"]
var idle := MenuStyle.IDLE
var _pulse := 0.0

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
	add_theme_constant_override("outline_size",0)
	add_theme_constant_override("shadow_offset_x",0)
	add_theme_constant_override("shadow_offset_y",0)
	gem = TextureRect.new()
	gem.name = "Gem"
	gem.texture = MenuStyle._scaled(MenuStyle.GEM,2)
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.visible = false
	add_child(gem)
	glow = TextureRect.new()
	glow.name = "Glow"
	glow.texture = _halo()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.show_behind_parent = true
	glow.visible = false
	add_child(glow)
	mouse_entered.connect(func() -> void: if not disabled and is_visible_in_tree(): grab_focus())
	mouse_entered.connect(func() -> void: if not disabled: _sfx(&"sfx_ui_hover"))
	focus_entered.connect(_on_focus_sound)
	pressed.connect(func() -> void: _sfx(&"sfx_ui_back" if name.ends_with("Back") else press_sound))
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	resized.connect(_place_gem)
	_restyle()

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

## Entry colour (element choice uses element tints for idle and accent).
func tint(idle_colour: Color, accent_colour: Color) -> void:
	idle = idle_colour
	accent = accent_colour
	_restyle()

func _notification(what: int) -> void:
	if what==NOTIFICATION_ENTER_TREE: _restyle()

func _restyle() -> void:
	var active := has_focus() and not disabled
	var colour := accent if active else (MenuStyle.DISABLED if disabled else idle)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(key,colour)
	add_theme_color_override("font_disabled_color",MenuStyle.DISABLED)
	if gem!=null:
		gem.visible = active
		glow.visible = active
		_place_gem()

static func _halo() -> GradientTexture2D:
	if _glow_texture!=null: return _glow_texture
	var gradient := Gradient.new()
	gradient.set_color(0,MenuStyle.GLOW)
	gradient.set_color(1,Color(MenuStyle.GLOW,0.0))
	gradient.add_point(0.45,Color(MenuStyle.GLOW,MenuStyle.GLOW.a*0.55))
	_glow_texture = GradientTexture2D.new()
	_glow_texture.gradient = gradient
	_glow_texture.fill = GradientTexture2D.FILL_RADIAL
	_glow_texture.fill_from = Vector2(0.5,0.5)
	_glow_texture.fill_to = Vector2(1.0,0.5)
	_glow_texture.width = 128
	_glow_texture.height = 32
	return _glow_texture

func _place_gem() -> void:
	if glow!=null:
		var text_width := get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_font_size("font_size")).x
		var left := 0.0
		if alignment==HORIZONTAL_ALIGNMENT_CENTER: left = (size.x-text_width)*0.5
		glow.position = Vector2(left-22,-8)
		glow.size = Vector2(text_width+44,size.y+16)
	if gem==null or gem.texture==null: return
	gem.position = Vector2(-gem.texture.get_width()-GEM_GAP,round((size.y-gem.texture.get_height())*0.5))

func _process(delta: float) -> void:
	if gem==null or not gem.visible: return
	# A slow breath on the gem, like the HUD accents.
	_pulse += delta
	gem.modulate.a = 0.8+0.2*sin(_pulse*3.0)
