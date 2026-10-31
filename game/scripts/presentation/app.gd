class_name DuskrootApp
extends Node3D
## The application root: it builds the services at launch, owns the state the
## rest of the game reads through it, and runs the title, pause and play flow.
## A world's load and close (AppWorldLoad), the camera (AppCamera), the light
## (AppAtmosphere), the layers (AppUi) and the input order (AppInput) are its parts.

const Player = preload("res://scripts/gameplay/player.gd")
const Bindings = preload("res://scripts/gameplay/input_bindings.gd")
const DuskrootSession = preload("res://scripts/presentation/duskroot_session.gd")
const DuskrootHud = preload("res://scripts/presentation/duskroot_hud.gd")
const DUSKROOT_LOGO := preload("res://art/references/game_style/main_logo.png")
var world_load: AppWorldLoad = AppWorldLoad.new(self)
var camera_rig: AppCamera = AppCamera.new(self)
var atmosphere: AppAtmosphere = AppAtmosphere.new(self)
var ui: AppUi = AppUi.new(self)
var input_router: AppInput = AppInput.new(self)
var world_root: WorldRoot
var player: CharacterBody3D
## This machine's movement input, a child of `player` (LocalPlayerInput).
var player_input: LocalPlayerInput
var camera: Camera3D
var environment_settings: Environment
var hud: DuskrootHud
var tool: RiftTool
var tool_hud: RiftToolHud
var wheel_hud: ModeWheelHud
## The emote wheel (V held; speech-bubbles.md).
var emote_wheel: EmoteWheel
var mob_bars: MobBars
## The Ancient trace in E range (A3 teaser), else null.
var near_trace: Node3D
var fusion: FusionPanel
## A4: base gameplay (E at doors/cores/chests, respawn, homes) and its panels.
var base: BaseController
var core_panel: CorePanel
var chest_panel: ChestPanel
## The Rissgeflecht (plan progression.md §6.2) on a layer of its own between
## the tool's and the HUD's; while it is open the HUD and the tool layer hide.
var riftweave: RiftweaveScreen
var riftweave_layer: CanvasLayer
## The camera's shift while the Rissgeflecht frames the figure (RiftweaveFraming).
var camera_shift := Vector3.ZERO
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
var display_adapter: DisplaySettingsAdapter
var ui_layer: CanvasLayer
## The rift tool HUD and its artefact panels (paused with the world).
var tool_layer: CanvasLayer
var started := false
var menu_open := true
var diagnostic_time := 0.0
var focus := Vector3.ZERO
var session: DuskrootSession
## The overworld and the caves behind its rifts (A4.8).
var spaces: WorldSpaces
var music: MusicDirector
var audio: AudioDirector
var ambience: AmbienceDirector
var sun: DirectionalLight3D
var zoom_target := AppCamera.DEFAULT_SIZE
var quality_adapter: GraphicsQualitySettingsAdapter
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
## The elementals' test stage (`--stage=elemental`, ElementalStage).
var elemental_stage: ElementalStage
## The fish's review stage (`--stage=fish`, FishStage).
var fish_stage: FishStage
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
## Running from the title on: the world's shaders drawn once, and the prop
## textures loaded on threads (LocalLoadJob waits for both before a reveal).
var warmup: RenderWarmup
var shared_preload: SharedPreload

func _ready() -> void:
	# Keep the project identifier stable for existing user:// saves.
	get_window().title = "Duskroot"
	Bindings.install()
	# Only the actors are drawn between the physics ticks (PhysicsRate).
	PhysicsRate.apply(self)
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
	var numbers_adapter := DamageNumbersSettingsAdapter.new()
	quality_adapter = GraphicsQualitySettingsAdapter.new()
	display_adapter = DisplaySettingsAdapter.new(get_window())
	var hud_sizes := HudScaleSettingsAdapter.new()
	var spells_adapter := SpellsDevSettingsAdapter.new()
	var voice_adapter := VoiceSettingsAdapter.new()
	settings.start(settings_path,[LocaleSettingsAdapter.new(),numbers_adapter,InputSettingsAdapter.new(),AudioSettingsAdapter.new(),display_adapter,quality_adapter,
		hud_sizes,spells_adapter,voice_adapter])
	if get_tree().get_script()!=null and catalogue_root==WorldCatalogue.DEFAULT_ROOT:
		catalogue_root = "user://duskroot_test_runs/worlds"
	catalogue = WorldCatalogue.new(catalogue_root)
	camera_rig.build()
	atmosphere.build()
	# No world exists at launch: the title, world list and loading screen
	# sit on a calm space backdrop.
	backdrop = SpaceBackdrop.new()
	add_child(backdrop)
	ui.build()
	ui.bind_hud_sizes(hud_sizes)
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
	session.emoted.connect(_on_emoted)
	spells_adapter.bind(session)
	voice_adapter.bind(session)
	spaces = WorldSpaces.create(self)
	add_child(spaces)
	get_tree().auto_accept_quit = false
	music = MusicDirector.new()
	add_child(music)
	tremor = CameraTremor.new()
	tremor.configure(camera,func() -> Vector3: return focus)
	add_child(tremor)
	audio = AudioDirector.new()
	add_child(audio)
	# Found by DamageNumbers.of(); the settings' value reaches it through the adapter.
	var damage_numbers := DamageNumbers.new()
	add_child(damage_numbers)
	numbers_adapter.bind(damage_numbers)
	ambience = AmbienceDirector.new()
	add_child(ambience)
	ambience.configure(audio)
	app_state = "title"
	shared_preload = SharedPreload.new()
	add_child(shared_preload)
	warmup = RenderWarmup.new()
	# The screens' canvas shaders are drawn behind the backdrop only, and a
	# subject leaves the moment the backdrop does.
	warmup.covered = func() -> bool: return backdrop.visible
	backdrop.visibility_changed.connect(warmup.check_cover)
	add_child(warmup)
	# Every walking body's physics body follows its placements at once.
	PlacementWatch.of(self)
	# Creature libraries nobody owns any more are released (CreatureLibraries).
	CreatureLibraries.start(self)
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

func open_world(target: WorldDescriptor, element: String = "") -> bool:
	return world_load.open_world(target,element)

func close_world(save: bool) -> bool:
	return world_load.close_world(save)

func cancel_load() -> void:
	world_load.cancel_load()

func reset_position() -> void:
	world_load.reset_position()

func place_camera() -> void:
	camera_rig.place()

func apply_atmosphere(night_factor: float) -> void:
	atmosphere.apply(night_factor)

func request_pixel_ui_layout() -> void:
	ui.request_layout()

## A4.5 QOL real pause (alpha-plan §15, user 2026-09-28): in single player
## the pause menu stops the world (session clock and echo decay, terrain
## streaming, player, mobs, base, the tool layer and their animations); the
## chest, core and fusion panels alone never pause it. With a network peer
## (co-op, A5) the world keeps running.
func set_world_paused(paused: bool) -> void:
	var still := paused and multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	# A held spell ends with the pause (its release would be lost meanwhile).
	if still and tool!=null and is_instance_valid(tool): tool.magic.drop()
	# A stage keeps its mobs off (AncientStage.attach, ElementalStage.attach, FishStage.attach).
	for node: Variant in [session,spaces,world_root,player,mobs if ancient_stage==null and elemental_stage==null and fish_stage==null else null,base,tool_layer]:
		if node!=null and is_instance_valid(node):
			(node as Node).process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT

## True while a tool-owned panel (fusion, core, chest) or the Rissgeflecht has the input.
func panel_open() -> bool:
	for panel: Variant in [fusion,core_panel,chest_panel,riftweave]:
		if panel!=null and panel.is_open(): return true
	return false

func exit_to_title() -> void:
	if not close_world(true):
		show_menu()
		return
	show_menu()

func _physics_process(_delta: float) -> void:
	if world_root==null or player==null:
		return
	if not world_ready:
		world_load.advance()
		return
	# Between two spaces the player is held (WorldSpaces).
	if spaces.busy(): return
	world_root.set_focus(player.position)
	player.read_ground(world_root)
	# Streaming can lag a sprinting player; never let them walk off loaded ground.
	if world_root.has_ground(player.position):
		last_safe_position = player.position
	else:
		player.position = last_safe_position
		player.fall_watch.forget()
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()

func _process(delta: float) -> void:
	if load_job!=null: load_job.poll()
	world_load.hide_loading_world()
	if started and player!=null:
		camera_rig.follow(delta)
		var trace := AncientTrace.nearest(get_tree(),player.global_position)
		# Approaching a trace hushes the world for a moment (A8).
		if trace!=null and near_trace==null: audio.play(&"sfx_mys_trace_hush")
		near_trace = trace
	diagnostic_time += delta
	if diagnostic_time > 0.5:
		diagnostic_time = 0
		diagnostics.text = "DUSKROOT   •   %d FPS" % Engine.get_frames_per_second()

func _unhandled_input(event: InputEvent) -> void:
	input_router.route(event)

## An accepted emote shows over its actor, called in its voice: the local
## player's figure today (the bodies of other players come with A5).
func _on_emoted(event: EmoteEvent) -> void:
	if player==null or event.actor_id!=session.actor_id: return
	OverheadBubbles.of(player,OverheadBubbles.PLAYER_HEAD).emote(event.emote_id,OverheadBubbles.EMOTE,session.night_now())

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

func show_menu() -> void:
	if riftweave!=null: riftweave.close()   # a menu never opens over the Rissgeflecht
	if settings_menu!=null and settings_menu.is_open():
		settings.revert_pending()
		settings.cancel_draft()
		settings_menu.close()
	if world_menu!=null and world_menu.is_open() and app_state!="loading":
		world_menu.close()
	menu_open = true
	set_world_paused(started)
	if player!=null: player.stillness.block_input(PlayerStillness.MENU)
	hud.hide()
	# Title and world screens float in space; in-game menus darken the world.
	menu_scrim.visible = started
	menu.show()
	if not started: TitleScreen.show(self)
	else: PauseScreen.show(self)
	request_pixel_ui_layout()

func _save_from_menu() -> void:
	audio.play(&"sfx_ui_save" if session.save_session() else &"sfx_ui_error")
	show_menu()

func show_worlds() -> void:
	world_menu.show_list()

func show_settings() -> void:
	settings_menu.show_settings()

func show_credits() -> void:
	TitleScreen.show_credits(self)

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
	player.stillness.unblock_input(PlayerStillness.MENU)
	player.stillness.unblock_input(PlayerStillness.NOT_STARTED)
	hud.show()

func confirm_load() -> void:
	PauseScreen.confirm_reload(self)

func quit_game() -> void:
	if started and session.save_enabled and not session.save_session():
		show_menu()
		return
	get_tree().quit()

func confirm_unsaved_quit() -> void:
	PauseScreen.confirm_unsaved_quit(self)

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
