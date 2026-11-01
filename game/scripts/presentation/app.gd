extends Node3D

const Player = preload("res://scripts/gameplay/player.gd")
const Bindings = preload("res://scripts/gameplay/input_bindings.gd")
const DuskrootSession = preload("res://scripts/presentation/duskroot_session.gd")
const DuskrootHud = preload("res://scripts/presentation/duskroot_hud.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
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
## In flight the camera aims this share of the way from the figure down to
## the ground under it (user 2026-10-29: the height stays readable; a third
## after the second play test, the figure nearer the middle) and follows at
## this rate (1/s; twice the ground's, the figure flies fast).
const CAMERA_FLIGHT_GROUND_SHARE := 1.0/3.0
const CAMERA_FLIGHT_FOLLOW_RATE := 9.0
## Between the tool layer (110) and the HUD's and menus' (120).
const RIFTWEAVE_LAYER := 115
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
var zoom_target := CAMERA_DEFAULT_SIZE
var quality_adapter: GraphicsQualitySettingsAdapter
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
## The elementals' test stage (`--stage=elemental`, ElementalStage).
var elemental_stage: ElementalStage
## The fish's review stage (`--stage=fish`, FishStage).
var fish_stage: FishStage
## The Firnhauer's test stage (`--stage=firnhauer`, FirnhauerStage).
var firnhauer_stage: FirnhauerStage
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
	bind_hud_sizes(hud_sizes)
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
	quality_adapter.bind(world_root as GeneratedWorld)
	if world_root is GeneratedWorld and target!=null:
		world_root.seed_text = target.seed
		world_root.edits_folder = catalogue.folder_for(target.world_id)+"/"+WorldCatalogue.EDITS_FOLDER
	elif world_root is GeneratedWorld and developer_seed!="":
		world_root.seed_text = developer_seed
	if world_root is GeneratedWorld: world_root.spawn_biome = developer_spawn_biome
	var stage := world_root is GeneratedWorld and target==null and developer_stage==AncientStage.ID
	var chamber := world_root is GeneratedWorld and target==null and developer_stage==ElementalStage.ID
	var lake := world_root is GeneratedWorld and target==null and developer_stage==FishStage.ID
	var herd := world_root is GeneratedWorld and target==null and developer_stage==FirnhauerStage.ID
	if stage: AncientStage.configure(world_root)
	if chamber: ElementalStage.configure(world_root)
	if lake: FishStage.configure(world_root)
	if herd: FirnhauerStage.configure(world_root)
	add_child(world_root)
	if stage: AncientStage.prepare(world_root,self)
	if chamber: ElementalStage.prepare(world_root,self)
	if herd: FirnhauerStage.prepare(world_root,self)
	if world_root.has_signal("fallback_activated"):
		world_root.fallback_activated.connect(_on_world_fallback)
	if world_root.has_signal("spawn_anchor_found"):
		world_root.spawn_anchor_found.connect(_on_spawn_anchor)
	player = Player.new()
	player.name = "LocalRifthollow"
	PhysicsRate.actor(player)
	add_child(player)
	player.actor_id = session.actor_id
	session.voice_player(player)
	player_input = LocalPlayerInput.attach(player)
	# Its physics body follows every placement at once (the world's start just below too).
	PlacementWatch.follow(player,false)
	# Physics waits for verified spawn ground; see _physics_process.
	player.stillness.hold_physics(PlayerStillness.LOADING)
	reset_position()
	world_root.set_focus(player.position)
	# A world still searching its anchor is read once it has it
	# (_on_spawn_anchor): a read here would wait for the search's worker.
	if not (world_root is GeneratedWorld and world_root.anchor_pending()): player.read_ground(world_root)
	focus = player.position+Vector3(0,0,-1)
	place_camera()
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
		# The reveal waits for the start's creature libraries too (MobDirector.counters).
		load_job.warm_sources.append(mobs)
		_configure_edit_authority()
	if stage: ancient_stage = AncientStage.attach(self)
	if chamber: elemental_stage = ElementalStage.attach(self)
	if lake: fish_stage = FishStage.attach(self)
	if herd: firnhauer_stage = FirnhauerStage.attach(self)
	spaces.open()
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
	# A held spell ends with the pause (its release would be lost meanwhile).
	if still and tool!=null and is_instance_valid(tool): tool.magic.drop()
	# A stage keeps its mobs off (AncientStage.attach, ElementalStage.attach, FishStage.attach, FirnhauerStage.attach).
	for node: Variant in [session,spaces,world_root,player,mobs if ancient_stage==null and elemental_stage==null and fish_stage==null and firnhauer_stage==null else null,base,tool_layer]:
		if node!=null and is_instance_valid(node):
			(node as Node).process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT

## True while a tool-owned panel (fusion, core, chest) or the Rissgeflecht has the input.
func panel_open() -> bool:
	for panel: Variant in [fusion,core_panel,chest_panel,riftweave]:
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
	var dip := WorldLightDip.of(self,false)
	if dip!=null: dip.clear()
	if riftweave!=null:
		riftweave.close()   # gives back the tool layer
		riftweave.configure(self,riftweave.tree,CAMERA_DEFAULT_SIZE)   # the next world starts afresh
	camera_shift = Vector3.ZERO
	for panel: ArtefactPanel in [core_panel,chest_panel]:
		if panel!=null and panel.visible: panel.hide()
	spaces.close()
	for node: Node in [base,mobs,player,world_root,ancient_stage,elemental_stage,fish_stage,firnhauer_stage]:
		if node!=null and is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	mobs = null
	ancient_stage = null
	elemental_stage = null
	fish_stage = null
	firnhauer_stage = null
	base = null
	player = null
	player_input = null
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
		return player.global_position if player!=null and is_instance_valid(player) and actor==player.actor_id else null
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
	# The world's creatures simulated by their distance to the players.
	world_root.add_child(SimTiers.create(func() -> Array: return [player.global_position] if is_instance_valid(player) and started else []))
	# The fish's pictures, one MultiMesh per export (fish-manager.md).
	world_root.add_child(FishFlock.create())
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
	wheel_hud.configure(tool)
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
	player.reset_local_animation_state()
	player.position = world_root.spawn_point()
	player.bounds = world_root.play_bounds()
	player.safe_spawn = player.position
	player.velocity = Vector3.ZERO
	last_safe_position = player.position
	player.reset_physics_interpolation()

## The world found its spawn anchor (on a worker, SpawnSearch): the waiting
## player is parked over it, as open_world parks them.
func _on_spawn_anchor() -> void:
	if world_ready or _spawn_placed or player==null: return
	reset_position()
	world_root.set_focus(player.position)
	player.read_ground(world_root)
	focus = player.position+Vector3(0,0,-1)
	place_camera()

func _on_world_fallback() -> void:
	if world_ready: reset_position()

func _physics_process(_delta: float) -> void:
	if world_root==null or player==null:
		return
	if not world_ready:
		_advance_load()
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
		player.stillness.release_physics(PlayerStillness.LOADING)
	if load_job!=null and not load_job.done(): return
	world_ready = true
	if world_root is GeneratedWorld: world_root.behind_loading_screen = false
	_world_ready_reached(load_epoch)

## The 3D world behind the loading screen is not drawn while it is still
## put together (2026-10-11): the backdrop covers it, and its draws took the
## frame's time from the load. From the warm-up phase on it is drawn again,
## so its shaders compile and its meshes are on the GPU before the reveal.
func _hide_loading_world() -> void:
	var hidden := app_state=="loading" and backdrop.visible and load_job!=null and load_job.running() \
		and not load_job.phase_done(LoadJob.SURROUNDINGS)
	var view := get_viewport()
	if view.disable_3d!=hidden: view.disable_3d = hidden

## What must be loaded and drawn before a world is revealed (LocalLoadJob).
func warm_sources() -> Array:
	return [shared_preload,warmup]

func place_camera() -> void:
	camera.position = focus + camera_shift + CAMERA_OFFSET
	camera.look_at(focus+camera_shift,Vector3.UP)

func _process(delta: float) -> void:
	if load_job!=null: load_job.poll()
	_hide_loading_world()
	if started and player!=null:
		# The camera follows the figure where it is drawn (PhysicsRate).
		var drawn := player.get_global_transform_interpolated().origin
		var aim := drawn
		var flying: bool = player.flight.active and not is_nan(player.flight.ground_y)
		if flying: aim.y = lerpf(drawn.y,player.flight.ground_y,CAMERA_FLIGHT_GROUND_SHARE)
		focus = focus.lerp(aim+Vector3(0,0,-1),1.0-exp(-(CAMERA_FLIGHT_FOLLOW_RATE if flying else 4.5)*delta))
		var ult_framing := UltFraming.of(self,false)
		if riftweave!=null and riftweave.framing.active():
			# The Rissgeflecht frames the figure: its zoom and a shift, in steps.
			camera.size = riftweave.framing.size(zoom_target)
			var axes := camera.global_transform.basis
			camera_shift = riftweave.framing.shift(axes.x,axes.y,camera.size,drawn,focus)
		elif ult_framing!=null and ult_framing.active():
			# An ult's moment keeps its whole spell in the picture (UltFraming).
			var view := get_viewport().get_visible_rect().size
			var axes := camera.global_transform.basis
			ult_framing.frame(zoom_target,axes.x,axes.y,focus,view.x/maxf(view.y,1.0))
			camera.size = ult_framing.size if ult_framing.active() else zoom_target
			camera_shift = ult_framing.shift
		else:
			camera.size = lerpf(camera.size,zoom_target,1.0-exp(-CAMERA_ZOOM_SMOOTHING*delta))
			camera_shift = Vector3.ZERO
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
		if riftweave!=null and riftweave.is_open(): return   # the screen owns the input
		if event.is_action_pressed("riftweave") and not panel_open():
			if riftweave!=null and riftweave.open(): get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("jump"):
			player_input.press(PlayerIntent.JUMP)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and base!=null and base.interact():
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and mobs!=null and mobs.interact():
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and spaces.interact():
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("interact") and near_trace!=null and is_instance_valid(near_trace) and tool!=null \
				and tool.read_trace(player.actor_id,str(near_trace.get_meta("ancient",""))):
			player.clips.play_gesture("interact")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("sit"):
			player_input.press(PlayerIntent.SIT)
			get_viewport().set_input_as_handled()
			return
		# V tapped waves, V held opens the emote wheel; its release decides (EmoteWheel).
		if event.is_action_pressed("emote_wave"):
			emote_wheel.night = session.night_now()
			emote_wheel.press()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_released("emote_wave"):
			var choice := emote_wheel.release()
			if choice==EmoteWheel.WAVE: player.clips.play_gesture("wave")
			elif not choice.is_empty(): session.send_emote(choice)
			get_viewport().set_input_as_handled()
			return
		var zoom := InputBindings.zoom_step(event)
		if zoom!=0:
			set_zoom_target(CAMERA_ZOOM_STEP*zoom)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("menu") and started:
		audio.play(&"sfx_ui_menu_close" if menu_open else &"sfx_ui_menu_open")
		if menu_open:
			resume()
		else:
			show_menu()
		get_viewport().set_input_as_handled()

## An accepted emote shows over its actor, called in its voice: the local
## player's figure today (the bodies of other players come with A5).
func _on_emoted(event: EmoteEvent) -> void:
	if player==null or event.actor_id!=session.actor_id: return
	OverheadBubbles.of(player,OverheadBubbles.PLAYER_HEAD).emote(event.emote_id,OverheadBubbles.EMOTE,session.night_now())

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
## A cave (A4.8, user 2026-10-09, light "mittel"): near black, lit by the
## figure's glow and what else shines.
const CAVE_BACKGROUND := Color("050608")
const CAVE_AMBIENT := Color("0d1018")
const CAVE_AMBIENT_ENERGY := 0.06

func apply_atmosphere(night_factor: float) -> void:
	if environment_settings == null or sun == null:
		return
	# Underground the cave's dark takes the sky's place (WorldSpaces.darkness:
	# it comes and goes with the Riss-Sog).
	var dark := spaces.darkness() if spaces!=null else 0.0
	# Deep in a tunnel on the surface the same dark closes in (TunnelDepth).
	var generated := world_root as GeneratedWorld
	if generated!=null and generated.structure_view!=null: dark = maxf(dark,generated.structure_view.depth_view.tunnel_dark)
	var daylight := 1.0-clampf(night_factor,0.0,1.0)
	# Night follows the Codex moonlit mood (visuals v2 C): slate-blue, readable
	# surfaces, never black; the rift glow and lanterns stay the warm accents.
	environment_settings.background_color = Color("0a1026").lerp(Color("687b78"),daylight)
	environment_settings.ambient_light_color = NIGHT_AMBIENT.lerp(Color("87959b"),daylight)
	environment_settings.ambient_light_energy = lerpf(NIGHT_AMBIENT_ENERGY,0.5,daylight)
	sun.light_energy = lerpf(MOON_ENERGY,0.58,daylight)*(1.0-dark)
	# A visible sun draws its shadow map and a light pass over every mesh
	# each frame, energy or not: in full dark (a cave, deep in a tunnel) it
	# is hidden. The shader variants stay the same (it is shadowed).
	sun.visible = sun.light_energy>0.0
	if dark>0.0:
		environment_settings.background_color = environment_settings.background_color.lerp(CAVE_BACKGROUND,dark)
		environment_settings.ambient_light_color = environment_settings.ambient_light_color.lerp(CAVE_AMBIENT,dark)
		environment_settings.ambient_light_energy = lerpf(environment_settings.ambient_light_energy,CAVE_AMBIENT_ENERGY,dark)
		night_factor = maxf(night_factor,dark)
	sun.light_color = MOON_COLOR.lerp(Color("ffd8ad"),daylight)
	sun.rotation_degrees.x = -lerpf(LIGHT_MIN_ELEVATION,LIGHT_MAX_ELEVATION,daylight)
	SpriteSunShadow.light_travel = -sun.basis.z
	# Cliff rock shades its faces against the sun in steps (terrain_cliff.gdshader).
	RenderingServer.global_shader_parameter_set("sun_direction",sun.basis.z)
	# Water foam and waterfall spray shimmer faintly at night (user 2026-09-29).
	RenderingServer.global_shader_parameter_set("night_factor",clampf(night_factor,0.0,1.0))
	WaterfallSpray.set_night(night_factor)
	if player != null:
		player.glow.set_night_factor(night_factor)
		player.glow.set_depth(dark)
	if world_root != null:
		world_root.set_night_factor(night_factor)
	# A moment's darkening (an ult's storm) dims what this set (WorldLightDip).
	var dip := WorldLightDip.of(self,false)
	if dip!=null: dip.apply(environment_settings,sun)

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

## Every HUD segment takes its size from the graphics settings (user 2026-10-16).
func bind_hud_sizes(sizes: HudScaleSettingsAdapter) -> void:
	sizes.bind(HudScaleSettingsAdapter.VITALS,hud,&"vitals_size")
	sizes.bind(HudScaleSettingsAdapter.CLOCK,hud,&"clock_size")
	sizes.bind(HudScaleSettingsAdapter.WHEEL,wheel_hud,&"hud_size")
	sizes.bind(HudScaleSettingsAdapter.WHEEL,emote_wheel,&"hud_size")
	sizes.bind(HudScaleSettingsAdapter.BARS,mob_bars,&"hud_size")
	sizes.bind(HudScaleSettingsAdapter.TOOL,tool_hud,&"hud_size")
	for panel: ArtefactPanel in [fusion,core_panel,chest_panel]: sizes.bind(HudScaleSettingsAdapter.PANELS,panel,&"hud_size")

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
	wheel_hud = ModeWheelHud.new()
	wheel_hud.name = "ModeWheelHud"
	tool_layer.add_child(wheel_hud)
	emote_wheel = EmoteWheel.new()
	emote_wheel.name = "EmoteWheel"
	tool_layer.add_child(emote_wheel)
	mob_bars = MobBars.new()
	mob_bars.name = "MobBars"
	mob_bars.app = self
	tool_layer.add_child(mob_bars)
	tool_layer.move_child(mob_bars,0)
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
	riftweave_layer = CanvasLayer.new()
	riftweave_layer.name = "RiftweaveLayer"
	riftweave_layer.layer = RIFTWEAVE_LAYER
	add_child(riftweave_layer)
	riftweave = RiftweaveScreen.new()
	riftweave.name = "RiftweaveScreen"
	riftweave_layer.add_child(riftweave)
	riftweave.configure(self,RiftweaveTree.load_default(),CAMERA_DEFAULT_SIZE)
	# The HUD and the tool's layer hide while it is open (user 2026-10-15).
	riftweave.opened.connect(func() -> void:
		hud.hide()
		tool_layer.hide())
	riftweave.closed.connect(func() -> void:
		tool_layer.show()
		if started and not menu_open: hud.show())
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
	# Shown by the setting (DisplaySettingsAdapter.SHOW_FPS) or the flag.
	var forced := "--debug-ui" in OS.get_cmdline_user_args()
	diagnostics.visible = forced or display_adapter.show_fps
	diagnostics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display_adapter.fps_shown = func(shown: bool) -> void: diagnostics.visible = forced or shown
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
	# The tool layer's segments draw in physical pixels at their own sizes
	# (user 2026-10-16: whole pixels like the vitals panel).
	if tool_layer!=null: UiScale.apply_layer(tool_layer,get_viewport())
	var screen := Vector2(canvas)
	menu.position = Vector2.ZERO
	menu.size = screen
	var logo := menu_items.find_child("TitleLogo",true,false) as TextureRect
	if logo != null:
		logo.custom_minimum_size = TitleScreen.logo_size(screen,DUSKROOT_LOGO)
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
