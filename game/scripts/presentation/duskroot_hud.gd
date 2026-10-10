class_name DuskrootHud
extends Control

const Clock = preload("res://scripts/gameplay/time_system.gd")
const HudBar = preload("res://scripts/presentation/duskroot_hud_bar.gd")
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
const ICON_SHADER = preload("res://art/shaders/ui/dr_ui_icon.gdshader")
const AVATAR_SHADER = preload("res://art/shaders/ui/dr_ui_avatar.gdshader")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
const Fade = preload("res://scripts/presentation/duskroot_ui_fade_controller.gd")
const HudEffects = preload("res://scripts/presentation/duskroot_hud_effects.gd")
const NATIVE_SIZE := UiScale.HUD_DESIGN
const MARGIN := 16
## Native rows below the bars: status effects, location, clock + heading.
const EFFECTS_ROW_Y := 66
const LOCATION_ROW_Y := 80
const CLOCK_ROW_Y := 98
const FACING_LABELS := {
	"north":"N", "north-east":"NE", "east":"E", "south-east":"SE",
	"south":"S", "south-west":"SW", "west":"W", "north-west":"NW"
}
const BAR_COLOURS := [Color("d93b55"),Color("26c7a3"),Color("587fff")]
const FRAMES := [
	preload("res://art/2d/ui/hq_v3/bar_frame.png"),
	preload("res://art/2d/ui/hq_v3/bar_frame.png"),
	preload("res://art/2d/ui/hq_v3/bar_frame.png")
]
const ICONS := [
	preload("res://art/2d/ui/hq_v3/heart.png"),
	preload("res://art/2d/ui/hq_v3/lightning.png"),
	preload("res://art/2d/ui/hq_v3/moon.png")
]
enum Corner { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }
var owner_app: Node
var player: Node
var corner := Corner.BOTTOM_LEFT
var pixel_viewport: SubViewport
var output_layer: CanvasLayer
var output: TextureRect
var panel: Control
var avatar_ring: TextureRect
var avatar: TextureRect
var avatar_material: ShaderMaterial
var name_label: Label
var time_label: Label
var coordinates_label: Label
var heading_label: Label
var bars: Array[Control] = []
var effects_row: HudEffects
var layout_size := Vector2(NATIVE_SIZE)*2
var pixel_scale := 2
var last_state: Dictionary = {}
var active_night_factor := 0.0
var fade_controller := Fade.new()
var hover_rect := Rect2()
var portrait_texture_updates := 0
const XP_WIDTH := 104.0
var level_label: Label
var xp_back: ColorRect
var xp_fill: ColorRect
var _seen_level := -1
var _seen_xp := -1
var entity_revision_seen := -1
var element_seen := ""
var layout_updates := 0
var _portrait_source_frames: SpriteFrames
var _last_night_factor := -1.0
var _last_glow_pulse := -1.0
var _last_glow_tuning: Dictionary = {}
var _layout_queued := false

func update_hover(pointer: Vector2, delta: float) -> void:
	fade_controller.set_hovered(hover_rect.has_point(pointer))
	output.modulate.a = fade_controller.advance(delta)

func configure(app: Node, followed_player: Node) -> void:
	owner_app = app
	player = followed_player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	build()

func build() -> void:
	pixel_viewport = SubViewport.new()
	pixel_viewport.name = "NativePixels"
	pixel_viewport.size = NATIVE_SIZE
	pixel_viewport.transparent_bg = true
	pixel_viewport.disable_3d = true
	pixel_viewport.gui_disable_input = true
	pixel_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	pixel_viewport.snap_2d_transforms_to_pixel = true
	pixel_viewport.snap_2d_vertices_to_pixel = true
	add_child(pixel_viewport)
	panel = Control.new()
	panel.name = "FloatingHud"
	panel.size = Vector2(NATIVE_SIZE)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pixel_viewport.add_child(panel)
	panel.theme = Typography.THEME
	var font := Typography.SCREEN_REGULAR
	name_label = make_label("PLAYER NAME",Vector2(70,0),Typography.SCREEN_BOLD)
	name_label.name = "PlayerNamePlaceholder"
	level_label = make_label("LV 1",Vector2(152,0),Typography.SCREEN_BOLD)
	level_label.name = "Level"
	xp_back = ColorRect.new()
	xp_back.name = "ExperienceTrack"
	xp_back.position = Vector2(70,14)
	xp_back.size = Vector2(XP_WIDTH,2)
	xp_back.color = Color(0.05,0.05,0.07,0.85)
	xp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(xp_back)
	xp_fill = ColorRect.new()
	xp_fill.name = "Experience"
	xp_fill.position = xp_back.position
	xp_fill.size = Vector2(0,2)
	xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_fill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(xp_fill)
	# Only the supplied character is rendered here; world facing/rotation is
	# deliberately not copied. The upper-body shader clips behind the ring.
	avatar = TextureRect.new()
	avatar.name = "FixedUpperBody"
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.texture = null
	avatar.position = Vector2(0,0)
	avatar.size = Vector2(64,64)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar_material = ShaderMaterial.new()
	avatar_material.shader = AVATAR_SHADER
	avatar_material.set_shader_parameter("portrait_crop",Vector4(67.0/256.0,58.0/256.0,122.0/256.0,122.0/256.0))
	avatar.material = avatar_material
	panel.add_child(avatar)
	avatar_ring = make_texture(preload("res://art/2d/ui/hq_v3/portrait.png"),Vector2(0,0))
	avatar_ring.name = "PortraitFrame"
	var metal := ShaderMaterial.new()
	metal.shader = preload("res://art/shaders/ui/dr_ui_metal.gdshader")
	avatar_ring.material = metal
	for index in range(3):
		var icon := make_texture(ICONS[index],Vector2(70,18+index*16))
		icon.name = ["Heart","Lightning","Moon"][index]
		var polish := ShaderMaterial.new()
		polish.shader = ICON_SHADER
		polish.set_shader_parameter("rim_color",BAR_COLOURS[index].lightened(0.4))
		polish.set_shader_parameter("phase",float(index)*2.0)
		icon.material = polish
		var bar := HudBar.new()
		bar.name = ["HealthPlaceholder","EnergyPlaceholder","ManaPlaceholder"][index]
		bar.configure(BAR_COLOURS[index],[0.82,0.64,0.50][index],FRAMES[index])
		bar.position = Vector2(88,20+index*16)
		panel.add_child(bar)
		bars.append(bar)
	# Active buffs/debuffs right under the bars (fragment mobs, 2026-09-29).
	effects_row = HudEffects.new()
	effects_row.name = "StatusEffects"
	effects_row.position = Vector2(70,EFFECTS_ROW_Y)
	effects_row.size = Vector2(NATIVE_SIZE.x-70,HudEffects.CELL)
	effects_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effects_row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(effects_row)
	make_texture(preload("res://art/2d/ui/hq_v3/location.png"),Vector2(0,LOCATION_ROW_Y)).name = "Location"
	coordinates_label = make_label("X +0.0 Y +0.0 Z +0.0",Vector2(18,LOCATION_ROW_Y),font)
	coordinates_label.name = "Coordinates"
	make_texture(preload("res://art/2d/ui/hq_v3/clock.png"),Vector2(0,CLOCK_ROW_Y)).name = "Clock"
	time_label = make_label("DAY 01 · 06:00",Vector2(18,CLOCK_ROW_Y),font)
	time_label.name = "Time"
	make_texture(preload("res://art/2d/ui/hq_v3/compass.png"),Vector2(142,CLOCK_ROW_Y)).name = "Compass"
	heading_label = make_label("LOOK S",Vector2(160,CLOCK_ROW_Y),font)
	heading_label.name = "Heading"
	# This layer opts only the HUD out of the world's grain/sharpening and
	# logical canvas stretch. Menu and world rendering are untouched.
	output_layer = CanvasLayer.new()
	output_layer.name = "HudPixelOutput"
	output_layer.layer = 110
	add_child(output_layer)
	output = TextureRect.new()
	output.name = "IntegerNearestOutput"
	output.texture = pixel_viewport.get_texture()
	output.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	output.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	output.mouse_filter = Control.MOUSE_FILTER_IGNORE
	output_layer.add_child(output)
	visibility_changed.connect(sync_visibility)
	connect_viewport_layout_signal()
	sync_portrait_texture()
	sync_portrait_effects(true)
	request_layout()
	sync_visibility()

func connect_viewport_layout_signal() -> void:
	var viewport := get_viewport()
	if viewport==null:
		call_deferred("connect_viewport_layout_signal")
		return
	if not viewport.size_changed.is_connected(request_layout):
		viewport.size_changed.connect(request_layout)
	# configure/build runs before app adds this Control to the tree. Its initial
	# request_layout was ignored; do not rely on a later window resize/corner edit.
	request_layout()

func make_texture(texture: Texture2D, at: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.position = at.round()
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(rect)
	return rect

func make_label(text: String, at: Vector2, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at.round()
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",10)
	label.add_theme_color_override("font_color",Color("f3ead2"))
	label.add_theme_color_override("font_shadow_color",Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",1)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	return label

func sync_visibility() -> void:
	if output_layer == null:
		return
	output_layer.visible = is_visible_in_tree()
	fade_controller.reset_fade()
	output.modulate.a = 1.0
	pixel_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED

func _process(delta: float) -> void:
	if not is_inside_tree():
		return
	if is_visible_in_tree():
		# Viewport mouse is logical; convert once into our physical HUD space.
		var pointer := get_viewport().get_stretch_transform()*get_viewport().get_mouse_position()
		update_hover(pointer,delta)
		sync_portrait_effects()

func request_layout() -> void:
	if _layout_queued or not is_inside_tree():
		return
	_layout_queued = true
	call_deferred("_flush_layout")

func _flush_layout() -> void:
	_layout_queued = false
	apply_layout()

func apply_layout() -> void:
	if output == null or not is_inside_tree():
		return
	# Invert root stretch for this CanvasLayer only. Screen output is native
	# pixels times an integer; 960x600 never receives a 2/3 font scale.
	UiScale.apply_layer(output_layer,get_viewport())
	var screen := Vector2(UiScale.render_size(get_viewport()))
	pixel_scale = UiScale.hud_scale(Vector2i(screen))
	layout_size = Vector2(NATIVE_SIZE)*pixel_scale
	var right := corner == Corner.TOP_RIGHT or corner == Corner.BOTTOM_RIGHT
	var top := corner == Corner.TOP_LEFT or corner == Corner.TOP_RIGHT
	output.position = Vector2(screen.x-layout_size.x-MARGIN if right else MARGIN, MARGIN if top else screen.y-layout_size.y-MARGIN).round()
	output.size = layout_size
	hover_rect = Rect2(output.position,output.size)
	layout_updates += 1

func set_corner(value: int) -> void:
	corner = clampi(value,Corner.TOP_LEFT,Corner.BOTTOM_RIGHT)
	request_layout()

func refresh(world: RefCounted, session: Node) -> void:
	if world == null or session == null or player == null:
		return
	var minute := int(world.state.minute)
	var at: Vector3 = player.position
	visible = bool(owner_app.started) and not bool(owner_app.menu_open)
	var next_night_factor := Clock.night_factor(minute)
	var next_state := {"minute":minute,"position":at,"facing":str(player.facing),"night_factor":next_night_factor}
	if last_state.get("minute")!=minute:
		time_label.text = "DAY %02d · %s" % [int(world.state.day),Clock.time_label(minute)]
	if last_state.get("position")!=at:
		coordinates_label.text = "X %+.1f Y %+.1f Z %+.1f" % [at.x,at.y,at.z]
	if last_state.get("facing")!=str(player.facing):
		heading_label.text = "LOOK %s" % FACING_LABELS.get(str(player.facing),"S")
	var vitals: PlayerVitalsState = world.player_vitals(player.actor_id) if world.has_method("player_vitals") else null
	if vitals!=null and last_state.get("vitals_revision",-1)!=vitals.revision:
		bars[0].set_value(vitals.health/vitals.health_max)
		bars[1].set_value(vitals.rift_energy/vitals.rift_energy_max)
		bars[2].set_value(vitals.stamina/vitals.stamina_max)
	next_state["vitals_revision"] = vitals.revision if vitals!=null else -1
	var running: StatusEffects = world.player_effects(player.actor_id) if world.has_method("player_effects") else null
	effects_row.show_effects(running.shown() if running!=null else [])
	var record: Entity = world.player_entity(player.actor_id) if world.has_method("player_entity") else null
	if record!=null and (record.entity_revision!=entity_revision_seen or record.primary_element!=element_seen):
		apply_entity_projection(PlayerEntity.projection(record))
		entity_revision_seen = record.entity_revision
		element_seen = record.primary_element
	active_night_factor = next_night_factor
	last_state = next_state
	sync_portrait_texture()

## Level, XP and the element accent (portrait ring, level text, XP bar).
func apply_entity_projection(view: Dictionary) -> void:
	if view.is_empty() or level_label==null: return
	_progress_sound(int(view.level),int(view.xp))
	var accent: Color = view.palette.get("hud",Color("f3ead2"))
	level_label.text = "LV %d" % int(view.level)
	level_label.add_theme_color_override("font_color",accent)
	var next := int(view.xp_next)
	xp_fill.size.x = XP_WIDTH if next<=0 else roundf(XP_WIDTH*float(view.xp)/float(next))
	xp_fill.color = accent
	if avatar_ring!=null: avatar_ring.modulate = Color.WHITE.lerp(accent,0.35)

## A closed world forgets its progress, so the next one starts silent.
func forget_progress() -> void:
	_seen_level = -1
	_seen_xp = -1

## Level-up and XP chimes; the first projection of a session stays silent.
func _progress_sound(level: int, xp: int) -> void:
	var audio: AudioDirector = owner_app.audio if owner_app!=null else null
	if audio!=null and _seen_level>=0:
		if level>_seen_level: audio.play(&"sfx_note_level_up")
		elif xp>_seen_xp: audio.play(&"sfx_note_xp")
	_seen_level = level
	_seen_xp = xp

func sync_portrait_texture() -> void:
	if player == null or player.visual == null or avatar == null:
		return
	var frames: SpriteFrames = player.visual.sprite_frames
	if frames == _portrait_source_frames:
		return
	_portrait_source_frames = frames
	avatar.texture = null
	avatar.visible = false
	if frames == null or not frames.has_animation("idle_south") or frames.get_frame_count("idle_south")<1:
		return
	var texture: Texture2D = frames.get_frame_texture("idle_south",0)
	if texture == null:
		return
	avatar.texture = texture
	avatar.visible = true
	portrait_texture_updates += 1

func sync_portrait_effects(force: bool = false) -> void:
	if player == null or avatar_material == null or avatar_ring == null:
		return
	var pulse := float(player.glow_pulse)
	if force or not is_equal_approx(_last_night_factor,active_night_factor):
		avatar_material.set_shader_parameter("night_factor",active_night_factor)
		avatar_ring.material.set_shader_parameter("night_factor",active_night_factor)
		_last_night_factor = active_night_factor
	if force or not is_equal_approx(_last_glow_pulse,pulse):
		avatar_material.set_shader_parameter("glow_pulse",pulse)
		avatar_ring.material.set_shader_parameter("glow_pulse",pulse)
		_last_glow_pulse = pulse
	if player.glow_tuning is Dictionary and (force or _last_glow_tuning!=player.glow_tuning):
		var tuning: Dictionary = player.glow_tuning
		for key: String in ["colour","body_colour","core_tint","body_tint"]:
			var uniform_name := "glow_colour" if key == "colour" else key
			if tuning.has(key):
				avatar_material.set_shader_parameter(uniform_name,tuning[key])
		_last_glow_tuning = tuning.duplicate(true)
