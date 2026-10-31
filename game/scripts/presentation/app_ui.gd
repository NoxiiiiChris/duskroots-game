class_name AppUi
extends RefCounted
## The application's layers and panels: built once at launch, and the pixel
## layout that follows the window. The App keeps the references.

const DuskrootHud = preload("res://scripts/presentation/duskroot_hud.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
## Between the tool layer (110) and the HUD's and menus' (120).
const RIFTWEAVE_LAYER := 115

var app: DuskrootApp
var _layout_queued := false

func _init(host: DuskrootApp) -> void:
	app = host

## Every HUD segment takes its size from the graphics settings (user 2026-10-16).
func bind_hud_sizes(sizes: HudScaleSettingsAdapter) -> void:
	sizes.bind(HudScaleSettingsAdapter.VITALS,app.hud,&"vitals_size")
	sizes.bind(HudScaleSettingsAdapter.CLOCK,app.hud,&"clock_size")
	sizes.bind(HudScaleSettingsAdapter.WHEEL,app.wheel_hud,&"hud_size")
	sizes.bind(HudScaleSettingsAdapter.WHEEL,app.emote_wheel,&"hud_size")
	sizes.bind(HudScaleSettingsAdapter.BARS,app.mob_bars,&"hud_size")
	sizes.bind(HudScaleSettingsAdapter.TOOL,app.tool_hud,&"hud_size")
	for panel: ArtefactPanel in [app.fusion,app.core_panel,app.chest_panel]: sizes.bind(HudScaleSettingsAdapter.PANELS,panel,&"hud_size")

func build() -> void:
	var layer := CanvasLayer.new()
	app.ui_layer = layer
	# Keep glyph coverage intact: world grain/sharpening must not erase text.
	layer.layer = 120
	app.add_child(layer)
	_build_tool_layer()
	_build_riftweave()
	_build_hud(layer)
	_build_menu_root(layer)
	app.get_viewport().size_changed.connect(request_layout)
	request_layout()

func _build_tool_layer() -> void:
	var tool_layer := CanvasLayer.new()
	app.tool_layer = tool_layer
	tool_layer.name = "RiftToolLayer"
	tool_layer.layer = 110
	app.add_child(tool_layer)
	app.tool_hud = RiftToolHud.new()
	app.tool_hud.name = "RiftToolHud"
	tool_layer.add_child(app.tool_hud)
	app.wheel_hud = ModeWheelHud.new()
	app.wheel_hud.name = "ModeWheelHud"
	tool_layer.add_child(app.wheel_hud)
	app.emote_wheel = EmoteWheel.new()
	app.emote_wheel.name = "EmoteWheel"
	tool_layer.add_child(app.emote_wheel)
	app.mob_bars = MobBars.new()
	app.mob_bars.name = "MobBars"
	app.mob_bars.app = app
	tool_layer.add_child(app.mob_bars)
	tool_layer.move_child(app.mob_bars,0)
	app.fusion = FusionPanel.new()
	app.fusion.name = "FusionPanel"
	tool_layer.add_child(app.fusion)
	app.fusion.configure(app)
	app.core_panel = CorePanel.new()
	app.core_panel.name = "CorePanel"
	tool_layer.add_child(app.core_panel)
	app.core_panel.configure(app)
	app.chest_panel = ChestPanel.new()
	app.chest_panel.name = "ChestPanel"
	tool_layer.add_child(app.chest_panel)
	app.chest_panel.configure(app)

func _build_riftweave() -> void:
	app.riftweave_layer = CanvasLayer.new()
	app.riftweave_layer.name = "RiftweaveLayer"
	app.riftweave_layer.layer = RIFTWEAVE_LAYER
	app.add_child(app.riftweave_layer)
	app.riftweave = RiftweaveScreen.new()
	app.riftweave.name = "RiftweaveScreen"
	app.riftweave_layer.add_child(app.riftweave)
	app.riftweave.configure(app,RiftweaveTree.load_default(),AppCamera.DEFAULT_SIZE)
	# The HUD and the tool's layer hide while it is open (user 2026-10-15).
	app.riftweave.opened.connect(func() -> void:
		app.hud.hide()
		app.tool_layer.hide())
	app.riftweave.closed.connect(func() -> void:
		app.tool_layer.show()
		if app.started and not app.menu_open: app.hud.show())

func _build_hud(layer: CanvasLayer) -> void:
	var hud := DuskrootHud.new()
	app.hud = hud
	hud.name = "DuskrootHud"
	hud.configure(app,app.player)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.hide()
	var scrim := ColorRect.new()
	app.menu_scrim = scrim
	scrim.color = Color(0.02,0.03,0.07,0.62)
	# This CanvasLayer owns a logical integer-scaled canvas; explicit dimensions
	# come from layout(), so opposite anchors must stay equal.
	scrim.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.z_index = 9
	layer.add_child(scrim)
	scrim.hide()
	# Developer diagnostics remain separate from the player HUD.
	var diagnostics := _label("",13,Color("c9ceb5"))
	app.diagnostics = diagnostics
	# Shown by the setting (DisplaySettingsAdapter.SHOW_FPS) or the flag.
	var forced := "--debug-ui" in OS.get_cmdline_user_args()
	diagnostics.visible = forced or app.display_adapter.show_fps
	diagnostics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.display_adapter.fps_shown = func(shown: bool) -> void: diagnostics.visible = forced or shown
	diagnostics.position = Vector2(28,28)
	hud.add_child(diagnostics)

## Floating menus (redesign 2026-09-24): a full-canvas root without any
## panel; every screen builds its own layout inside `menu_items`.
func _build_menu_root(layer: CanvasLayer) -> void:
	var menu := Control.new()
	app.menu = menu
	menu.name = "MenuRoot"
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.z_index = 10
	menu.theme = Typography.THEME
	layer.add_child(menu)
	var items := Control.new()
	app.menu_items = items
	items.name = "MenuContent"
	items.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(items)

func _label(text: String, size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size",maxi(18,size))
	result.add_theme_font_override("font",Typography.SCREEN_BOLD if size >= 20 else Typography.SCREEN_REGULAR)
	result.add_theme_color_override("font_color",color)
	return result

func request_layout() -> void:
	if _layout_queued or not app.is_inside_tree():
		return
	_layout_queued = true
	call_deferred("_flush_layout")

func _flush_layout() -> void:
	_layout_queued = false
	layout()

func layout() -> void:
	if app.ui_layer == null or app.menu == null:
		return
	var view := app.get_viewport()
	var render_size := UiScale.render_size(view)
	var canvas := UiScale.gui_canvas(render_size)
	UiScale.apply_layer(app.ui_layer,view,UiScale.gui_scale(render_size))
	# The tool layer's segments draw in physical pixels at their own sizes
	# (user 2026-10-16: whole pixels like the vitals panel).
	if app.tool_layer!=null: UiScale.apply_layer(app.tool_layer,view)
	var screen := Vector2(canvas)
	app.menu.position = Vector2.ZERO
	app.menu.size = screen
	var logo := app.menu_items.find_child("TitleLogo",true,false) as TextureRect
	if logo != null:
		logo.custom_minimum_size = TitleScreen.logo_size(screen,app.DUSKROOT_LOGO)
	app.menu_scrim.size = screen
