extends Node3D

const Player = preload("res://scripts/gameplay/player.gd")
const Bindings = preload("res://scripts/gameplay/input_bindings.gd")
const DuskrootSession = preload("res://scripts/presentation/duskroot_session.gd")
const DuskrootHud = preload("res://scripts/presentation/duskroot_hud.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
const AnimationShowcase = preload("res://scripts/presentation/animation_showcase.gd")
const Flashlight = preload("res://scripts/presentation/flashlight.gd")
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
const DUSKROOT_LOGO := preload("res://art/references/game_style/main_logo.png")
# Equal XYZ components give true orthographic isometry (35.264° elevation).
const CAMERA_OFFSET := Vector3(22,22,22)
# Zoom (user 2026-09-29): scaled with the player's frame (4.2 -> 3.4 m) so
# the Rifthollow keeps its screen size; the world shows 1.24x larger.
const CAMERA_DEFAULT_SIZE := 21.0
const CAMERA_MIN_SIZE := 14.5
const CAMERA_MAX_SIZE := 24.0
const CAMERA_ZOOM_STEP := 1.2
const CAMERA_ZOOM_SMOOTHING := 10.0
var world_root: WorldRoot
var player: CharacterBody3D
var camera: Camera3D
var flashlight: Node3D
var environment_settings: Environment
var hud: DuskrootHud
var tool: RiftTool
var tool_hud: RiftToolHud
## The Ancient trace in E range (A3 teaser), else null.
var near_trace: Node3D
var fusion: FusionPanel
## A4: base gameplay (E at doors/cores/chests, respawn, homes) and its panels.
var base: BaseController
var core_panel: CorePanel
var chest_panel: ChestPanel
## Pixel particle engine of the open world (A3 feedback) and footstep puffs.
var particles: PixelParticles
## The view shakes under heavy footfalls and impacts (Footfalls).
var tremor: CameraTremor
var menu: Control
var menu_scrim: ColorRect
var menu_items: Control
## Column the current screen adds its entries to (menu_button).
var menu_target: Control
var diagnostics: Label
var ui_layer: CanvasLayer
## The rift tool HUD and its artefact panels (paused with the world).
var tool_layer: CanvasLayer
var started := false
var menu_open := true
var diagnostic_time := 0.0
var focus := Vector3.ZERO
var session: DuskrootSession
var music: MusicDirector
var audio: AudioDirector
var ambience: AmbienceDirector
var sun: DirectionalLight3D
var zoom_target := CAMERA_DEFAULT_SIZE
var animation_showcase
var ui_layout_updates := 0
var _ui_layout_queued := false
var world_ready := false
var last_safe_position := Vector3.ZERO
var mobs: MobDirector
## Application settings: loaded and applied before any other service.
var settings: DuskrootSettings
var settings_menu: SettingsMenu
var settings_path := SettingsStore.DEFAULT_PATH
## Local world catalogue and the world currently open (null: none, or an
## unsaved developer/test world opened through begin()).
var catalogue: WorldCatalogue
var catalogue_root := WorldCatalogue.DEFAULT_ROOT
var descriptor: WorldDescriptor
## Seed of the unsaved developer/test world (open_world(null)); "" keeps the
## world's default. `--seed=<text>` sets it at launch (captures, --play).
var developer_seed := ""
## Developer/test start in a biome (--spawn-biome=<biome>, review tools).
var developer_spawn_biome := ""
## Test stage of the unsaved developer world (AncientStage, promo/dev only):
## `--stage=ancient` at launch, or a script sets it before open_world(null).
var developer_stage := ""
## The Ancient that stage is laid out for (`--ancient=<id>`, or a script sets
## it before open_world(null); empty: AncientStage's default).
var developer_ancient := ""
var ancient_stage: AncientStage
var world_menu: WorldMenu
var backdrop: SpaceBackdrop
## Observable application state (single owner: this script):
## title -> worlds -> loading -> playing, and back to title on exit.
var app_state := "startup"
## Every load request gets a new epoch; readiness from an older request can
## never activate gameplay.
var load_epoch := 0
var load_error := ""
## The open load request (A4.95): four phases with real counters. Play starts
## only when it has finished; the loading screen reads nothing else.
var load_job: LoadJob
## The player stands on verified spawn ground while the job still runs.
var _spawn_placed := false
## Running from the title on: the world's shaders drawn once, and the prop
## textures loaded on threads (LocalLoadJob waits for both before a reveal).
var warmup: RenderWarmup
var shared_preload: SharedPreload

func _ready() -> void:
	# Keep the project identifier stable for existing user:// saves.
	get_window().title = "Duskroots"
	Bindings.install()
	# Settings first: controls, audio and display are applied before the
	# world, the player, audio playback or the menu exist.
	# Test runners (SceneTree scripts) never read or write the player's file.
	if get_tree().get_script()!=null and settings_path==SettingsStore.DEFAULT_PATH:
		settings_path = "user://duskroot_test_runs/settings.cfg"
	settings = DuskrootSettings.new()
	add_child(settings)
	# Test runners assert English texts on any machine.
	if get_tree().get_script()!=null: DuskrootLocale.forced = "en"
	DuskrootLocale.install()
	settings.start(settings_path,[LocaleSettingsAdapter.new(),InputSettingsAdapter.new(),AudioSettingsAdapter.new(),DisplaySettingsAdapter.new(get_window())])
	if get_tree().get_script()!=null and catalogue_root==WorldCatalogue.DEFAULT_ROOT:
		catalogue_root = "user://duskroot_test_runs/worlds"
	catalogue = WorldCatalogue.new(catalogue_root)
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
	# Hard, stepped pixel shadow edges (user decision 2026-09-27, A4): no
	# blur (project filter quality "Hard"), and the shadow range fitted to
	# the iso view (camera 38 m out, at most ~80 m of ground in view) so the
	# shadow map spends its texels on what is visible.
	sun.shadow_blur = 0.0
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	# No world exists at launch: the title, world list and loading screen
	# sit on a calm space backdrop.
	backdrop = SpaceBackdrop.new()
	add_child(backdrop)
	build_ui()
	settings_menu = SettingsMenu.new()
	add_child(settings_menu)
	settings_menu.configure(self,settings)
	world_menu = WorldMenu.new()
	add_child(world_menu)
	world_menu.configure(self)
	# The Duskroot full-frame filter was removed (user decision 2026-09-26); proper
	# post-processing comes later, see Documentation/domains/art-and-presentation/post-processing.md.
	session = DuskrootSession.new()
	add_child(session)
	session.configure(self)
	animation_showcase = AnimationShowcase.new()
	add_child(animation_showcase)
	animation_showcase.configure(self)
	get_tree().auto_accept_quit = false
	music = MusicDirector.new()
	add_child(music)
	tremor = CameraTremor.new()
	tremor.configure(camera,func() -> Vector3: return focus)
	add_child(tremor)
	audio = AudioDirector.new()
	add_child(audio)
	ambience = AmbienceDirector.new()
	add_child(ambience)
	ambience.configure(audio)
	app_state = "title"
	shared_preload = SharedPreload.new()
	add_child(shared_preload)
	warmup = RenderWarmup.new()
	add_child(warmup)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): developer_seed = WorldDescriptor.seed_from_input(argument.trim_prefix("--seed="))
		if argument.begins_with("--spawn-biome="): developer_spawn_biome = argument.trim_prefix("--spawn-biome=")
		if argument.begins_with("--stage="): developer_stage = argument.trim_prefix("--stage=")
		if argument.begins_with("--ancient="): developer_ancient = argument.trim_prefix("--ancient=")
	show_menu()
	music.play_title()
	# The player's frames load while the title shows (about a second, once
	# for every world opened later), not inside a world's start.
	get_tree().process_frame.connect(Player.shared_sprite_frames,CONNECT_ONE_SHOT)
	if "--play" in OS.get_cmdline_user_args():
		begin()
	if "--capture" in OS.get_cmdline_user_args():
		capture_scene()

func create_world() -> WorldRoot:
	return GeneratedWorld.new()

## Load request: builds the world, player and session for `target` (null:
## an unsaved developer/test world) behind the loading screen. Gameplay
## starts only when this request's readiness barrier passes.
func open_world(target: WorldDescriptor, element: String = "") -> bool:
	if world_root!=null: close_world(false)
	load_epoch += 1
	load_error = ""
	descriptor = target
	app_state = "loading"
	world_root = create_world()
	# The request counts from here: this is the player's confirmation.
	load_job = LocalLoadJob.create(world_root,load_epoch,target!=null,warm_sources())
	if world_root is GeneratedWorld: world_root.behind_loading_screen = true
	if world_root is GeneratedWorld and target!=null:
		world_root.seed_text = target.seed
		world_root.edits_folder = catalogue.folder_for(target.world_id)+"/"+WorldCatalogue.EDITS_FOLDER
	elif world_root is GeneratedWorld and developer_seed!="":
		world_root.seed_text = developer_seed
	if world_root is GeneratedWorld: world_root.spawn_biome = developer_spawn_biome
	var stage := world_root is GeneratedWorld and target==null and developer_stage==AncientStage.ID
	if stage: AncientStage.configure(world_root)
	add_child(world_root)
	if stage: AncientStage.prepare(world_root,self)
	if world_root.has_signal("fallback_activated"):
		world_root.fallback_activated.connect(_on_world_fallback)
	player = Player.new()
	player.name = "LocalRifthollow"
	add_child(player)
	# Physics waits for verified spawn ground; see _physics_process.
	player.set_physics_process(false)
	player.controls_enabled = false
	reset_position()
	world_root.set_focus(player.position)
	player.read_ground(world_root)
	focus = player.position+Vector3(0,0,-1)
	place_camera()
	flashlight = Flashlight.new()
	flashlight.name = "DuskrootFlashlight"
	add_child(flashlight)
	flashlight.configure(self,player,camera)
	hud.player = player
	var opened: Dictionary = session.open(target,catalogue,element)
	if not opened.ok:
		_fail_load(str(opened.message))
		return false
	if world_root is GeneratedWorld:
		mobs = MobDirector.new()
		mobs.name = "Mobs"
		add_child(mobs)
		mobs.configure(world_root,player,session.world)
		_configure_edit_authority()
	if stage: ancient_stage = AncientStage.attach(self)
	if target!=null:
		menu_open = true
		menu_scrim.show()
		menu.show()
		world_menu.show_loading(target)
	return true

## A4.5 QOL real pause (alpha-plan §15, user 2026-09-28): in single player
## the pause menu stops the world (session clock and echo decay, terrain
## streaming, player, mobs, base, the tool layer and their animations); the
## chest, core and fusion panels alone never pause it. With a network peer
## (co-op, A5) the world keeps running.
func set_world_paused(paused: bool) -> void:
	var still := paused and multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	# The stage keeps its mobs off (AncientStage.attach).
	for node: Variant in [session,world_root,player,flashlight,mobs if ancient_stage==null else null,base,tool_layer]:
		if node!=null and is_instance_valid(node):
			(node as Node).process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT

## True while a tool-owned panel (fusion, core, chest) has the input.
func panel_open() -> bool:
	for panel: Variant in [fusion,core_panel,chest_panel]:
		if panel!=null and panel.is_open(): return true
	return false

## Leaves the open world (optionally saving first) and frees everything the
## load request created. Returns false if a requested save failed.
func close_world(save: bool) -> bool:
	if save and started and session.save_enabled and not session.save_session():
		return false
	load_epoch += 1
	if load_job!=null: load_job.cancel()
	load_job = null
	_spawn_placed = false
	set_world_paused(false)
	started = false
	world_ready = false
	if animation_showcase!=null and animation_showcase.is_open(): animation_showcase.close()
	for panel: ArtefactPanel in [core_panel,chest_panel]:
		if panel!=null and panel.visible: panel.hide()
	for node: Node in [base,mobs,flashlight,player,world_root,ancient_stage]:
		if node!=null and is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	mobs = null
	ancient_stage = null
	base = null
	flashlight = null
	player = null
	world_root = null
	hud.player = null
	hud.forget_progress()
	hud.hide()
	session.close()
	descriptor = null
	app_state = "title"
	backdrop.show()
	music.play_title()
	audio.follow(null,null)
	audio.stop_all_loops()
	ambience.clear()
	return true

## The local host feeds the terrain edit authority its actor and occupants.
func _configure_edit_authority() -> void:
	var authority: TerrainEditAuthority = world_root.authority
	if authority==null: return
	authority.actor_position = func(actor: String) -> Variant:
		return player.global_position if actor=="local" and player!=null and is_instance_valid(player) else null
	authority.occupants = func() -> Array: return ActorContact.occupants(get_tree(),player)
	# The rift tool (A2) replaces the punch and the A1 developer brush.
	tool = RiftTool.new()
	tool.name = "RiftTool"
	world_root.add_child(tool)
	particles = PixelParticles.new()
	world_root.add_child(particles)
	var footfalls := Footfalls.new()
	footfalls.configure(self,particles)
	world_root.add_child(footfalls)
	# Every ability's blow is resolved here (damage, knockback, dents) and shown by the footfalls.
	var impacts := WorldImpacts.new()
	impacts.configure(world_root,player,session.world)
	world_root.add_child(impacts)
	footfalls.watch(impacts)
	world_root.add_child(FootstepDust.create(self,footfalls))
	world_root.add_child(LiquidWake.create(self,particles))
	world_root.add_child(PlayerBodyFx.create(self,particles))
	if world_root is GeneratedWorld:
		var world_sounds := WorldSounds.new()
		world_sounds.configure(self,world_root)
		world_root.add_child(world_sounds)
		var liquid_sounds := LiquidSounds.new()
		liquid_sounds.configure(self)
		liquid_sounds.world = world_root
		world_root.add_child(liquid_sounds)
		var ruin_sounds := RuinSounds.new()
		ruin_sounds.configure(self)
		world_root.add_child(ruin_sounds)
	tool.configure(self)
	tool_hud.configure(tool)
	base = BaseController.new()
	base.name = "Base"
	add_child(base)
	base.configure(self)

func cancel_load() -> void:
	if app_state!="loading": return
	close_world(false)
	world_menu.show_list()

func _fail_load(message: String) -> void:
	var failed := descriptor
	load_error = message
	audio.play(&"sfx_ui_error")
	close_world(false)
	menu_open = true
	menu_scrim.show()
	menu.show()
	world_menu.show_failed(failed,message)

func _world_ready_reached(epoch: int) -> void:
	if epoch!=load_epoch or app_state!="loading": return
	app_state = "playing"
	backdrop.hide()
	world_menu.close()
	music.enter_world()
	audio.stop_all_loops()
	audio.follow(player,camera)
	begin()

func exit_to_title() -> void:
	if not close_world(true):
		show_menu()
		return
	show_menu()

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
	if world_root==null or player==null:
		return
	if not world_ready:
		_advance_load()
		return
	world_root.set_focus(player.position)
	player.read_ground(world_root)
	# Streaming can lag a sprinting player; never let them walk off loaded ground.
	if world_root.has_ground(player.position):
		last_safe_position = player.position
	else:
		player.position = last_safe_position
		player.velocity = Vector3.ZERO

## One step of the open load request: the player is placed as soon as the
## spawn ground is verified; play starts when the job has finished every
## phase, so nothing loads in after the reveal.
func _advance_load() -> void:
	# A catalogue world never falls back to the bootstrap floor: the request
	# fails visibly with retry/back instead (LocalLoadJob.fail_on_fallback).
	if load_job!=null and load_job.state==LoadJob.State.FAILED:
		_fail_load(DuskrootLocale.t("MSG_WORLD_PREPARE")+load_job.error)
		return
	if not _spawn_placed:
		world_root.prepare_spawn_for(player)
		if not world_root.is_ready_for_play(): return
		_spawn_placed = true
		reset_position()
		focus = player.position+Vector3(0,0,-1)
		place_camera()
		player.set_physics_process(true)
	if load_job!=null and not load_job.done(): return
	world_ready = true
	if world_root is GeneratedWorld: world_root.behind_loading_screen = false
	_world_ready_reached(load_epoch)

## What must be loaded and drawn before a world is revealed (LocalLoadJob).
func warm_sources() -> Array:
	return [shared_preload,warmup]

func place_camera() -> void:
	camera.position = focus + CAMERA_OFFSET
	camera.look_at(focus,Vector3.UP)

func _process(delta: float) -> void:
	if load_job!=null: load_job.poll()
	if started and player!=null:
		focus = focus.lerp(player.position+Vector3(0,0,-1),1.0-exp(-4.5*delta))
		camera.size = lerpf(camera.size,zoom_target,1.0-exp(-CAMERA_ZOOM_SMOOTHING*delta))
		place_camera()
		var trace := AncientTrace.nearest(get_tree(),player.global_position)
		# Approaching a trace hushes the world for a moment (A8).
		if trace!=null and near_trace==null: audio.play(&"sfx_mys_trace_hush")
		near_trace = trace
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
	if settings_menu!=null and settings_menu.is_open():
		if event.is_action_pressed("menu"):
			settings_menu.back()
			get_viewport().set_input_as_handled()
		return
	if world_menu!=null and world_menu.is_open():
		if event.is_action_pressed("menu"):
			world_menu.back()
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
		if event.is_action_pressed("interact") and base!=null and base.interact():
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and mobs!=null and mobs.interact():
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and near_trace!=null and is_instance_valid(near_trace) and tool!=null \
				and tool.read_trace("local",str(near_trace.get_meta("ancient",""))):
			player.clips.play_gesture("interact")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("sit"):
			player.toggle_sit()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("emote_wave"):
			player.clips.play_gesture("wave")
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
		audio.play(&"sfx_ui_menu_close" if menu_open else &"sfx_ui_menu_open")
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
	# Cliff rock shades its faces against the sun in steps (terrain_cliff.gdshader).
	RenderingServer.global_shader_parameter_set("sun_direction",sun.basis.z)
	# Water foam and waterfall spray shimmer faintly at night (user 2026-09-29).
	RenderingServer.global_shader_parameter_set("night_factor",clampf(night_factor,0.0,1.0))
	WaterfallSpray.set_night(night_factor)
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
	tool_layer = CanvasLayer.new()
	tool_layer.name = "RiftToolLayer"
	tool_layer.layer = 110
	add_child(tool_layer)
	tool_hud = RiftToolHud.new()
	tool_hud.name = "RiftToolHud"
	tool_layer.add_child(tool_hud)
	fusion = FusionPanel.new()
	fusion.name = "FusionPanel"
	tool_layer.add_child(fusion)
	fusion.configure(self)
	core_panel = CorePanel.new()
	core_panel.name = "CorePanel"
	tool_layer.add_child(core_panel)
	core_panel.configure(self)
	chest_panel = ChestPanel.new()
	chest_panel.name = "ChestPanel"
	tool_layer.add_child(chest_panel)
	chest_panel.configure(self)
	hud = DuskrootHud.new()
	hud.name = "DuskrootHud"
	hud.configure(self,player)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.hide()
	menu_scrim = ColorRect.new()
	menu_scrim.color = Color(0.02,0.03,0.07,0.62)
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
	# Floating menus (redesign 2026-09-24): a full-canvas root without any
	# panel; every screen builds its own layout inside `menu_items`.
	menu = Control.new()
	menu.name = "MenuRoot"
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.z_index = 10
	menu.theme = Typography.THEME
	layer.add_child(menu)
	menu_items = Control.new()
	menu_items.name = "MenuContent"
	menu_items.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(menu_items)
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
	menu.position = Vector2.ZERO
	menu.size = screen
	var logo := menu_items.find_child("TitleLogo",true,false) as TextureRect
	if logo != null:
		logo.custom_minimum_size = Vector2(380,120 if canvas.y < 600 else 190)
	menu_scrim.size = screen
	ui_layout_updates += 1

## Starts a new floating screen: clears the menu and returns its centred
## column, which menu_button() fills.
func menu_screen(width: int = MenuLayout.COLUMN_WIDTH, top: int = 0) -> VBoxContainer:
	MenuLayout.clear(menu_items)
	menu_target = MenuLayout.column(menu_items,width,12,top)
	return menu_target

## A floating entry centred in the current column.
func menu_button(text: String, callback: Callable) -> MenuEntry:
	if menu_target==null or not is_instance_valid(menu_target): menu_screen()
	var entry := MenuLayout.entry(menu_target,text,callback)
	entry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return entry

func _centered_note(parent: Control, text: String, size: int = MenuStyle.SMALL_SIZE, colour: Color = MenuStyle.IDLE) -> Label:
	var line := MenuStyle.note(text,size,colour)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)
	return line

func show_menu() -> void:
	if settings_menu!=null and settings_menu.is_open():
		settings.revert_pending()
		settings.cancel_draft()
		settings_menu.close()
	if world_menu!=null and world_menu.is_open() and app_state!="loading":
		world_menu.close()
	menu_open = true
	set_world_paused(started)
	if player!=null: player.controls_enabled = false
	hud.hide()
	# Title and world screens float in space; in-game menus darken the world.
	menu_scrim.visible = started
	menu.show()
	if not started:
		var column := menu_screen(MenuLayout.COLUMN_WIDTH)
		var logo := TextureRect.new()
		logo.name = "TitleLogo"
		logo.texture = DUSKROOT_LOGO
		logo.custom_minimum_size = Vector2(380,190)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(logo)
		var gap := Control.new()
		gap.custom_minimum_size.y = 18
		column.add_child(gap)
		var play := menu_button(tr("MENU_PLAY"),show_worlds)
		play.name = "PlayButton"
		menu_button(tr("MENU_SETTINGS"),show_settings).name = "SettingsButton"
		menu_button(tr("MENU_CREDITS"),show_credits).name = "CreditsButton"
		menu_button(tr("MENU_QUIT"),quit_game).name = "QuitButton"
		MenuLayout.hints(menu_items,tr("HINT_MENU"))
		play.grab_focus()
	else:
		var column := menu_screen()
		column.add_child(_heading_centered(tr("PAUSE_HEADING")))
		if descriptor!=null: _centered_note(column,descriptor.display_name,MenuStyle.TITLE_SIZE,MenuStyle.ACCENT)
		var first := menu_button(tr("PAUSE_CONTINUE"),resume)
		first.name = "ContinueButton"
		menu_button(tr("PAUSE_RESPAWN"),restart).name = "RespawnButton"
		if session.save_enabled:
			menu_button(tr("PAUSE_SAVE"),_save_from_menu).name = "SaveButton"
			if session.saver!=null and session.saver.has_save():
				menu_button(tr("PAUSE_RELOAD"),confirm_load).name = "ReloadButton"
		menu_button(tr("MENU_SETTINGS"),show_settings).name = "SettingsButton"
		if session.save_failed:
			menu_button(tr("PAUSE_QUIT_UNSAVED"),confirm_unsaved_quit).name = "QuitUnsaved"
		menu_button(tr("PAUSE_EXIT_SAVE") if session.save_enabled else tr("PAUSE_EXIT"),exit_to_title).name = "ExitToTitle"
		menu_button(tr("PAUSE_QUIT_SAVE") if session.save_enabled else tr("MENU_QUIT"),quit_game).name = "QuitButton"
		if session.save_status!="": _centered_note(column,session.save_status,MenuStyle.NOTE_SIZE,MenuStyle.DIM).name = "SaveStatus"
		MenuLayout.hints(menu_items,tr("HINT_PAUSE"))
		first.grab_focus()
	request_pixel_ui_layout()

func _heading_centered(text: String) -> Label:
	var heading := MenuStyle.heading(text)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return heading

func _save_from_menu() -> void:
	audio.play(&"sfx_ui_save" if session.save_session() else &"sfx_ui_error")
	show_menu()

func show_worlds() -> void:
	world_menu.show_list()

func show_settings() -> void:
	settings_menu.show_settings()

func show_credits() -> void:
	var column := menu_screen()
	column.add_child(_heading_centered(tr("MENU_CREDITS")))
	_centered_note(column,"DUSKROOT",MenuStyle.TITLE_SIZE,MenuStyle.ACCENT)
	_centered_note(column,tr("CREDITS_BODY"),MenuStyle.SMALL_SIZE,MenuStyle.IDLE)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	column.add_child(gap)
	menu_button(tr("COMMON_BACK"),show_menu).grab_focus()
	MenuLayout.hints(menu_items,tr("HINT_BACK"))
	request_pixel_ui_layout()

## Starts play in the open world. Without one (developer --play, tests) it
## opens an unsaved test world first; play starts when it is ready.
func begin() -> void:
	if world_root==null:
		open_world(null)
		return
	if not world_ready:
		return
	started = true
	app_state = "playing"
	backdrop.hide()
	resume()

func resume() -> void:
	set_world_paused(false)
	if player==null: return
	menu_open = false
	menu_scrim.hide()
	menu.hide()
	player.controls_enabled = true
	hud.show()

func confirm_load() -> void:
	var column := menu_screen()
	column.add_child(_heading_centered(tr("RELOAD_HEADING")))
	_centered_note(column,tr("RELOAD_BODY"))
	menu_button(tr("RELOAD_CONFIRM"),session.load_session).name = "ConfirmReload"
	menu_button(tr("COMMON_CANCEL"),show_menu).grab_focus()
	MenuLayout.hints(menu_items,tr("HINT_MENU"))
	request_pixel_ui_layout()

func quit_game() -> void:
	if started and session.save_enabled and not session.save_session():
		show_menu()
		return
	get_tree().quit()

func confirm_unsaved_quit() -> void:
	var column := menu_screen()
	column.add_child(_heading_centered(tr("QUIT_UNSAVED_HEADING")))
	_centered_note(column,tr("QUIT_UNSAVED_BODY"))
	menu_button(tr("QUIT_UNSAVED_CONFIRM"),func(): get_tree().quit()).name = "ConfirmQuitUnsaved"
	menu_button(tr("QUIT_UNSAVED_KEEP"),show_menu).grab_focus()
	MenuLayout.hints(menu_items,tr("HINT_MENU"))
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
