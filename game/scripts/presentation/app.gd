extends Node3D

const Player = preload("res://scripts/gameplay/player.gd")
const Bindings = preload("res://scripts/gameplay/input_bindings.gd")
const DuskrootSession = preload("res://scripts/presentation/duskroot_session.gd")
const DuskrootHud = preload("res://scripts/presentation/duskroot_hud.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
const AnimationShowcase = preload("res://scripts/presentation/animation_showcase.gd")
const PostProcess = preload("res://scripts/presentation/post_process.gd")
const Flashlight = preload("res://scripts/presentation/flashlight.gd")
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
const DUSKROOT_LOGO := preload("res://art/references/game_style/main_logo.png")
# Equal XYZ components give true orthographic isometry (35.264° elevation).
const CAMERA_OFFSET := Vector3(22,22,22)
const CAMERA_DEFAULT_SIZE := 26.0
const CAMERA_MIN_SIZE := 18.0
const CAMERA_MAX_SIZE := 30.0
const CAMERA_ZOOM_STEP := 1.5
const CAMERA_ZOOM_SMOOTHING := 10.0
var world_root: WorldRoot
var player: CharacterBody3D
var camera: Camera3D
var post_process: CanvasLayer
var flashlight: Node3D
var environment_settings: Environment
var hud: DuskrootHud
var menu: PanelContainer
var menu_scrim: ColorRect
var menu_items: VBoxContainer
var menu_scroll: ScrollContainer
var diagnostics: Label
var ui_layer: CanvasLayer
var started := false
var menu_open := true
var diagnostic_time := 0.0
var focus := Vector3.ZERO
var session: DuskrootSession
var sun: DirectionalLight3D
var zoom_target := CAMERA_DEFAULT_SIZE
var animation_showcase
var ui_layout_updates := 0
var _ui_layout_queued := false
var world_ready := false
var last_safe_position := Vector3.ZERO
var mobs: MobDirector

func _ready() -> void:
	# Keep the project identifier stable for existing user:// saves.
	get_window().title = "Duskroots"
	Bindings.install()
	world_root = create_world()
	add_child(world_root)
	if world_root.has_signal("fallback_activated"):
		world_root.fallback_activated.connect(_on_world_fallback)
	player = Player.new()
	player.name = "LocalRifthollow"
	add_child(player)
	# Physics waits for verified spawn ground; see _physics_process.
	player.set_physics_process(false)
	reset_position()
	world_root.set_focus(player.position)
	player.terrain_speed_scale = world_root.speed_scale_at(player.position)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_DEFAULT_SIZE
	camera.far = 180.0
	add_child(camera)
	focus = Vector3(0,0,-3)
	place_camera()
	camera.make_current()
	var environment := WorldEnvironment.new()
	environment_settings = Environment.new()
	environment_settings.background_mode = Environment.BG_COLOR
	environment_settings.background_color = Color("687b78")
	environment_settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment_settings.ambient_light_color = Color("87959b")
	environment_settings.ambient_light_energy = 0.20
	environment_settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = environment_settings
	add_child(environment)
	sun = DirectionalLight3D.new()
	# Shadows fall in front of upright sprites (never parallel to their
	# camera-facing quads) and stay readable.
	sun.rotation_degrees = Vector3(-55,SUN_YAW_DEGREES,0)
	sun.light_color = Color("66708a")
	sun.light_energy = 0.06
	sun.shadow_enabled = true
	# Low bias: sprite shadows must touch their feet (no peter-panning gap).
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	add_child(sun)
	flashlight = Flashlight.new()
	flashlight.name = "DuskrootFlashlight"
	add_child(flashlight)
	flashlight.configure(self,player,camera)
	build_ui()
	post_process = PostProcess.new()
	post_process.name = "GlobalPostProcess"
	add_child(post_process)
	session = DuskrootSession.new()
	add_child(session)
	session.configure(self)
	if world_root is GeneratedWorld:
		mobs = MobDirector.new()
		mobs.name = "Mobs"
		add_child(mobs)
		mobs.configure(world_root,player,session.world)
	animation_showcase = AnimationShowcase.new()
	add_child(animation_showcase)
	animation_showcase.configure(self)
	get_tree().auto_accept_quit = false
	show_menu()
	if "--play" in OS.get_cmdline_user_args():
		begin()
	if "--capture" in OS.get_cmdline_user_args():
		capture_scene()

func create_world() -> WorldRoot:
	return GeneratedWorld.new()

func reset_position() -> void:
	if animation_showcase!=null and animation_showcase.is_open():
		animation_showcase.close()
	player.reset_local_animation_state()
	player.position = world_root.spawn_point()
	player.bounds = world_root.play_bounds()
	player.safe_spawn = player.position
	player.velocity = Vector3.ZERO
	last_safe_position = player.position

func _on_world_fallback() -> void:
	if world_ready: reset_position()

func _physics_process(_delta: float) -> void:
	if not world_ready:
		world_root.prepare_spawn_for(player)
		if world_root.is_ready_for_play():
			world_ready = true
			reset_position()
			focus = player.position+Vector3(0,0,-1)
			place_camera()
			player.set_physics_process(true)
		return
	world_root.set_focus(player.position)
	player.terrain_speed_scale = world_root.speed_scale_at(player.position)
	# Streaming can lag a sprinting player; never let them walk off loaded ground.
	if world_root.has_ground(player.position):
		last_safe_position = player.position
	else:
		player.position = last_safe_position
		player.velocity = Vector3.ZERO

func place_camera() -> void:
	camera.position = focus + CAMERA_OFFSET
	camera.look_at(focus,Vector3.UP)

func _process(delta: float) -> void:
	if started:
		focus = focus.lerp(player.position+Vector3(0,0,-1),1.0-exp(-4.5*delta))
		camera.size = lerpf(camera.size,zoom_target,1.0-exp(-CAMERA_ZOOM_SMOOTHING*delta))
		place_camera()
	diagnostic_time += delta
	if diagnostic_time > 0.5:
		diagnostic_time = 0
		diagnostics.text = "DUSKROOT   •   %d FPS" % Engine.get_frames_per_second()

func _unhandled_input(event: InputEvent) -> void:
	if animation_showcase!=null and animation_showcase.is_open():
		animation_showcase.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if started and not menu_open and event.is_action_pressed("animation_showcase"):
		animation_showcase.open()
		get_viewport().set_input_as_handled()
		return
	if session.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if started and not menu_open:
		if event.is_action_pressed("jump"):
			player.start_jump()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and mobs!=null and mobs.interact():
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("sit"):
			player.toggle_sit()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.is_action_pressed("punch"):
			var mouse_event := event as InputEventMouseButton
			player.start_punch(cursor_ground_direction(mouse_event.position))
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("zoom_in"):
			set_zoom_target(-CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("zoom_out"):
			set_zoom_target(CAMERA_ZOOM_STEP)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("menu") and started:
		if menu_open:
			resume()
		else:
			show_menu()
		get_viewport().set_input_as_handled()

func set_zoom_target(delta_size: float) -> void:
	zoom_target = clampf(zoom_target+delta_size,CAMERA_MIN_SIZE,CAMERA_MAX_SIZE)

func cursor_ground_direction(screen_position: Vector2) -> Vector3:
	if camera==null or player==null:
		return Vector3.ZERO
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_direction := camera.project_ray_normal(screen_position)
	var ray_end := ray_origin+ray_direction*camera.far
	var query := PhysicsRayQueryParameters3D.create(ray_origin,ray_end,0xffffffff,[player.get_rid()])
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var target: Vector3
	if not hit.is_empty():
		target = hit.position
	else:
		# Empty map space still has a deterministic aiming direction. The fallback
		# intersects the horizontal plane through the player's feet.
		if absf(ray_direction.y)<0.0001:
			return Vector3.ZERO
		var distance := (player.global_position.y-ray_origin.y)/ray_direction.y
		if distance<=0.0:
			return Vector3.ZERO
		target = ray_origin+ray_direction*distance
	var result := target-player.global_position
	result.y = 0.0
	return result

## Light travels screen right-and-down (world +X under the isometric camera).
const SUN_YAW_DEGREES := -90.0
## Sun/moon elevation range; a floor keeps terraces from casting endless dusk shadows.
const LIGHT_MIN_ELEVATION := 38.0
const LIGHT_MAX_ELEVATION := 62.0
const NIGHT_AMBIENT := Color("4a62a8")
const NIGHT_AMBIENT_ENERGY := 0.72
const MOON_COLOR := Color("9fb4e6")
const MOON_ENERGY := 0.42

func apply_atmosphere(night_factor: float) -> void:
	if environment_settings == null or sun == null:
		return
	var daylight := 1.0-clampf(night_factor,0.0,1.0)
	# Night follows the Codex moonlit mood (visuals v2 C): slate-blue, readable
	# surfaces, never black; the rift glow and lanterns stay the warm accents.
	environment_settings.background_color = Color("0a1026").lerp(Color("687b78"),daylight)
	environment_settings.ambient_light_color = NIGHT_AMBIENT.lerp(Color("87959b"),daylight)
	environment_settings.ambient_light_energy = lerpf(NIGHT_AMBIENT_ENERGY,0.5,daylight)
	sun.light_energy = lerpf(MOON_ENERGY,0.58,daylight)
	sun.light_color = MOON_COLOR.lerp(Color("ffd8ad"),daylight)
	sun.rotation_degrees.x = -lerpf(LIGHT_MIN_ELEVATION,LIGHT_MAX_ELEVATION,daylight)
	SpriteSunShadow.light_travel = -sun.basis.z
	if player != null:
		player.set_night_glow_factor(night_factor)
	if flashlight != null:
		flashlight.set_night_factor(night_factor)
	if world_root != null:
		world_root.set_night_factor(night_factor)

func panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(12)
	style.set_content_margin_all(20)
	style.border_color = Color("b88a5c")
	style.set_border_width_all(1)
	style.shadow_color = Color(0.12,0.07,0.04,0.34)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0,3)
	return style

func label(text: String, size: int, color: Color = Color("f3e9cc")) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size",maxi(18,size))
	result.add_theme_font_override("font",Typography.SCREEN_BOLD if size >= 20 else Typography.SCREEN_REGULAR)
	result.add_theme_color_override("font_color",color)
	return result

func panel(parent: Node, at: Vector2, width: float) -> VBoxContainer:
	var container := PanelContainer.new()
	container.position = at
	container.custom_minimum_size.x = width
	container.add_theme_stylebox_override("panel",panel_style(Color(0.15,0.11,0.08,0.95)))
	parent.add_child(container)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	container.add_child(column)
	return column

func build_ui() -> void:
	var layer := CanvasLayer.new()
	ui_layer = layer
	# Keep glyph coverage intact: world grain/sharpening must not erase text.
	layer.layer = 120
	add_child(layer)
	hud = DuskrootHud.new()
	hud.name = "DuskrootHud"
	hud.configure(self,player)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.hide()
	menu_scrim = ColorRect.new()
	menu_scrim.color = Color(0.02,0.04,0.03,0.36)
	# This CanvasLayer owns a logical integer-scaled canvas; explicit dimensions
	# come from layout_pixel_ui(), so opposite anchors must stay equal.
	menu_scrim.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	menu_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_scrim.z_index = 9
	layer.add_child(menu_scrim)
	menu_scrim.hide()
	# Developer diagnostics remain separate from the player HUD.
	diagnostics = label("",13,Color("c9ceb5"))
	diagnostics.visible = "--debug-ui" in OS.get_cmdline_user_args()
	diagnostics.position = Vector2(28,28)
	hud.add_child(diagnostics)
	menu = PanelContainer.new()
	menu.position = Vector2(350,190)
	menu.custom_minimum_size = Vector2(UiScale.PANEL_WIDTH,0)
	menu.z_index = 10
	menu.add_theme_stylebox_override("panel",panel_style(Color(0.12,0.08,0.06,0.99)))
	layer.add_child(menu)
	menu_scroll = ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.follow_focus = true
	menu.add_child(menu_scroll)
	menu_items = VBoxContainer.new()
	menu_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_items.add_theme_constant_override("separation",13)
	menu_scroll.add_child(menu_items)
	get_viewport().size_changed.connect(request_pixel_ui_layout)
	request_pixel_ui_layout()

func request_pixel_ui_layout() -> void:
	if _ui_layout_queued or not is_inside_tree():
		return
	_ui_layout_queued = true
	call_deferred("_flush_pixel_ui_layout")

func _flush_pixel_ui_layout() -> void:
	_ui_layout_queued = false
	layout_pixel_ui()

func layout_pixel_ui() -> void:
	if ui_layer == null or menu == null:
		return
	var render_size := UiScale.render_size(get_viewport())
	var canvas := UiScale.gui_canvas(render_size)
	UiScale.apply_layer(ui_layer,get_viewport(),UiScale.gui_scale(render_size))
	var screen := Vector2(canvas)
	var logo := menu_items.get_node_or_null("TitleLogo") as TextureRect
	if logo != null:
		logo.custom_minimum_size.y = 100 if canvas.y < 700 else 225
	menu.custom_minimum_size.x = UiScale.panel_width(canvas)
	menu_scroll.custom_minimum_size = Vector2(menu.custom_minimum_size.x-40,minf(menu_items.get_combined_minimum_size().y,maxf(120,canvas.y-72)))
	menu.reset_size()
	UiScale.center(menu,canvas)
	menu_scrim.size = screen
	ui_layout_updates += 1

func menu_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 46
	button.add_theme_font_size_override("font_size",20)
	button.add_theme_color_override("font_color",Color("213d36"))
	button.add_theme_color_override("font_focus_color",Color("213d36"))
	button.add_theme_color_override("font_hover_color",Color("213d36"))
	button.add_theme_stylebox_override("normal",panel_style(Color("e4d2a0")))
	button.add_theme_stylebox_override("hover",panel_style(Color("f3e2b4")))
	button.add_theme_stylebox_override("focus",panel_style(Color("b9cead")))
	for style_name: String in ["normal","hover","focus"]:
		var style := button.get_theme_stylebox(style_name).duplicate() as StyleBoxFlat
		style.content_margin_top = 9
		style.content_margin_bottom = 9
		button.add_theme_stylebox_override(style_name,style)
	button.pressed.connect(callback)
	menu_items.add_child(button)
	return button

func show_menu() -> void:
	menu_open = true
	player.controls_enabled = false
	hud.hide()
	menu_scrim.show()
	menu.show()
	menu.position.y = 100 if not started else 190
	for child in menu_items.get_children():
		menu_items.remove_child(child)
		child.queue_free()
	if not started:
		var logo := TextureRect.new()
		logo.name = "TitleLogo"
		logo.texture = DUSKROOT_LOGO
		logo.custom_minimum_size = Vector2(300,100 if UiScale.gui_canvas(get_window().size).y < 700 else 225)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_items.add_child(logo)
	else:
		menu_items.add_child(label("A MOMENT TO REST",17,Color("e1c682")))
	menu_items.add_child(label("Small paths.\nNew beginnings." if not started else "A world taking shape.",36 if not started else 26))
	var description := label("Explore the clean playable foundation.\nWorld content and farming are not available yet.",17)
	menu_items.add_child(description)
	var first := menu_button("Continue" if started else ("Continue Duskroot" if session.saver.has_save() else "Start Duskroot"),resume if started else show_element_choice)
	if started:
		menu_button("Return to spawn",restart)
		if session.save_enabled:
			menu_button("Save session",session.save_session)
			if session.save_failed:
				menu_button("Quit without saving…",confirm_unsaved_quit)
	if session.saver.has_save():
		menu_button("Load last Duskroot session",confirm_load if started else session.load_session)
	menu_button("Credits",show_credits)
	menu_button("Save & quit" if started and session.save_enabled else "Quit",quit_game)
	first.grab_focus()
	request_pixel_ui_layout()

const ELEMENT_NAMES := {"shadow":"Shadow","light":"Light","flame":"Flame","frost":"Frost","storm":"Storm","nature":"Nature"}
const ELEMENT_LINES := {"shadow":"Quiet, deep and patient.","light":"Clear, warm and steady.","flame":"Bright, quick and fierce.",
	"frost":"Calm, sharp and enduring.","storm":"Restless, loud and swift.","nature":"Rooted, growing and kind."}

## New game: the player picks one of the six base elements. It colours the
## rift cracks and the HUD and is stored with the character; only a later
## evolution can change it.
func show_element_choice() -> void:
	for child in menu_items.get_children():
		menu_items.remove_child(child)
		child.queue_free()
	menu_items.add_child(label("CHOOSE YOUR ELEMENT",20,Color("e1c682")))
	menu_items.add_child(label("It colours your rift and stays with you.",17))
	var first: Button = null
	for element_id: String in Entity.BASE_ELEMENTS:
		var button := menu_button("%s · %s" % [ELEMENT_NAMES[element_id],ELEMENT_LINES[element_id]],choose_element.bind(element_id))
		button.name = "Element_"+element_id
		button.add_theme_color_override("font_color",ElementMatrix.palette(element_id).hud)
		if first==null: first = button
	menu_button("Back",show_menu)
	if first!=null: first.grab_focus()
	request_pixel_ui_layout()

func choose_element(element_id: String) -> void:
	if not session.world.choose_player_element("local",element_id): return
	player.apply_element(element_id)
	session.start_session()

func show_credits() -> void:
	for child in menu_items.get_children():
		menu_items.remove_child(child)
		child.queue_free()
	menu_items.add_child(label("DUSKROOT",28))
	menu_items.add_child(label("An original Duskroot world in progress.\nBuilt with Godot Engine 4.5.2 (MIT).\nGodot: godotengine.org/license\nConcept art: AI-generated pitch references.",17))
	menu_button("Back",show_menu).grab_focus()
	request_pixel_ui_layout()

func begin() -> void:
	started = true
	resume()

func resume() -> void:
	menu_open = false
	menu_scrim.hide()
	menu.hide()
	player.controls_enabled = true
	hud.show()

func confirm_load() -> void:
	for child in menu_items.get_children():
		menu_items.remove_child(child)
		child.queue_free()
	menu_items.add_child(label("Reload the last Duskroot session?\nCurrent unsaved changes will be discarded.",20))
	menu_button("Load saved session",session.load_session)
	menu_button("Cancel",show_menu).grab_focus()
	request_pixel_ui_layout()

func quit_game() -> void:
	if started and session.save_enabled and not session.save_session():
		show_menu()
		return
	get_tree().quit()

func confirm_unsaved_quit() -> void:
	for child in menu_items.get_children():
		menu_items.remove_child(child)
		child.queue_free()
	menu_items.add_child(label("Quit without saving?\nChanges since the last good save will be lost.",20))
	menu_button("Quit and discard unsaved changes",func(): get_tree().quit())
	menu_button("Keep playing",show_menu).grab_focus()
	request_pixel_ui_layout()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and session!=null:
		quit_game()

func restart() -> void:
	reset_position()
	begin()

func capture_scene() -> void:
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../artifacts/milestone-2.png")
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Screenshot failed: %s" % error_string(error))
	else:
		print("Rendered capture: ",path)
	get_tree().quit(0 if error == OK else 1)
