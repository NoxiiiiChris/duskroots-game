class_name AppWorldLoad
extends RefCounted
## A world's way in and out of the application: the load request behind the
## loading screen, the services a world needs, and closing it again. The App
## keeps the state (world_root, player, load_job, load_epoch, app_state).

const Player = preload("res://scripts/gameplay/player.gd")

var app: DuskrootApp
## The player stands on verified spawn ground while the job still runs.
var _spawn_placed := false

func _init(host: DuskrootApp) -> void:
	app = host

## Load request: builds the world, player and session for `target` (null:
## an unsaved developer/test world) behind the loading screen. Gameplay
## starts only when this request's readiness barrier passes.
func open_world(target: WorldDescriptor, element: String = "") -> bool:
	if app.world_root!=null: close_world(false)
	app.load_epoch += 1
	app.load_error = ""
	app.descriptor = target
	app.app_state = "loading"
	app.world_root = app.create_world()
	var world_root := app.world_root
	# The request counts from here: this is the player's confirmation.
	app.load_job = LocalLoadJob.create(world_root,app.load_epoch,target!=null,warm_sources())
	if world_root is GeneratedWorld: world_root.behind_loading_screen = true
	app.quality_adapter.bind(world_root as GeneratedWorld)
	if world_root is GeneratedWorld and target!=null:
		world_root.seed_text = target.seed
		world_root.edits_folder = app.catalogue.folder_for(target.world_id)+"/"+WorldCatalogue.EDITS_FOLDER
	elif world_root is GeneratedWorld and app.developer_seed!="":
		world_root.seed_text = app.developer_seed
	if world_root is GeneratedWorld: world_root.spawn_biome = app.developer_spawn_biome
	var stage := world_root is GeneratedWorld and target==null and app.developer_stage==AncientStage.ID
	var chamber := world_root is GeneratedWorld and target==null and app.developer_stage==ElementalStage.ID
	var lake := world_root is GeneratedWorld and target==null and app.developer_stage==FishStage.ID
	if stage: AncientStage.configure(world_root)
	if chamber: ElementalStage.configure(world_root)
	if lake: FishStage.configure(world_root)
	app.add_child(world_root)
	if stage: AncientStage.prepare(world_root,app)
	if chamber: ElementalStage.prepare(world_root,app)
	if world_root.has_signal("fallback_activated"):
		world_root.fallback_activated.connect(_on_world_fallback)
	if world_root.has_signal("spawn_anchor_found"):
		world_root.spawn_anchor_found.connect(_on_spawn_anchor)
	app.player = Player.new()
	var player := app.player
	player.name = "LocalRifthollow"
	PhysicsRate.actor(player)
	app.add_child(player)
	player.actor_id = app.session.actor_id
	app.session.voice_player(player)
	app.player_input = LocalPlayerInput.attach(player)
	# Its physics body follows every placement at once (the world's start just below too).
	PlacementWatch.follow(player,false)
	# Physics waits for verified spawn ground; see DuskrootApp._physics_process.
	player.stillness.hold_physics(PlayerStillness.LOADING)
	reset_position()
	world_root.set_focus(player.position)
	# A world still searching its anchor is read once it has it
	# (_on_spawn_anchor): a read here would wait for the search's worker.
	if not (world_root is GeneratedWorld and world_root.anchor_pending()): player.read_ground(world_root)
	app.focus = player.position+Vector3(0,0,-1)
	app.place_camera()
	app.hud.player = player
	var opened: Dictionary = app.session.open(target,app.catalogue,element)
	if not opened.ok:
		_fail_load(str(opened.message))
		return false
	if world_root is GeneratedWorld:
		app.mobs = MobDirector.new()
		app.mobs.name = "Mobs"
		app.add_child(app.mobs)
		app.mobs.configure(world_root,player,app.session.world)
		# The reveal waits for the start's creature libraries too (MobDirector.counters).
		app.load_job.warm_sources.append(app.mobs)
		configure_edit_authority()
	if stage: app.ancient_stage = AncientStage.attach(app)
	if chamber: app.elemental_stage = ElementalStage.attach(app)
	if lake: app.fish_stage = FishStage.attach(app)
	app.spaces.open()
	if target!=null:
		app.menu_open = true
		app.menu_scrim.show()
		app.menu.show()
		app.world_menu.show_loading(target)
	return true

## Leaves the open world (optionally saving first) and frees everything the
## load request created. Returns false if a requested save failed.
func close_world(save: bool) -> bool:
	if save and app.started and app.session.save_enabled and not app.session.save_session():
		return false
	app.load_epoch += 1
	if app.load_job!=null: app.load_job.cancel()
	app.load_job = null
	_spawn_placed = false
	app.set_world_paused(false)
	app.started = false
	app.world_ready = false
	var dip := WorldLightDip.of(app,false)
	if dip!=null: dip.clear()
	if app.riftweave!=null:
		app.riftweave.close()   # gives back the tool layer
		app.riftweave.configure(app,app.riftweave.tree,AppCamera.DEFAULT_SIZE)   # the next world starts afresh
	app.camera_shift = Vector3.ZERO
	for panel: ArtefactPanel in [app.core_panel,app.chest_panel]:
		if panel!=null and panel.visible: panel.hide()
	app.spaces.close()
	for node: Node in [app.base,app.mobs,app.player,app.world_root,app.ancient_stage,app.elemental_stage,app.fish_stage]:
		if node!=null and is_instance_valid(node):
			app.remove_child(node)
			node.queue_free()
	app.mobs = null
	app.ancient_stage = null
	app.elemental_stage = null
	app.fish_stage = null
	app.base = null
	app.player = null
	app.player_input = null
	app.world_root = null
	app.hud.player = null
	app.hud.forget_progress()
	app.hud.hide()
	app.session.close()
	app.descriptor = null
	app.app_state = "title"
	app.backdrop.show()
	app.music.play_title()
	app.audio.follow(null,null)
	app.audio.stop_all_loops()
	app.ambience.clear()
	return true

## The local host feeds the terrain edit authority its actor and occupants.
func configure_edit_authority() -> void:
	var world_root := app.world_root
	var authority: TerrainEditAuthority = world_root.authority
	if authority==null: return
	authority.actor_position = func(actor: String) -> Variant:
		return app.player.global_position if app.player!=null and is_instance_valid(app.player) and actor==app.player.actor_id else null
	authority.occupants = func() -> Array: return ActorContact.occupants(app.get_tree(),app.player)
	# The rift tool (A2) replaces the punch and the A1 developer brush.
	app.tool = RiftTool.new()
	app.tool.name = "RiftTool"
	world_root.add_child(app.tool)
	app.particles = PixelParticles.new()
	world_root.add_child(app.particles)
	var footfalls := Footfalls.new()
	footfalls.configure(app,app.particles)
	world_root.add_child(footfalls)
	# Every ability's blow is resolved here (damage, knockback, dents) and shown by the footfalls.
	var impacts := WorldImpacts.new()
	impacts.configure(world_root,app.player,app.session.world)
	world_root.add_child(impacts)
	footfalls.watch(impacts)
	world_root.add_child(FootstepDust.create(app,footfalls))
	world_root.add_child(LiquidWake.create(app,app.particles))
	# The world's creatures simulated by their distance to the players.
	world_root.add_child(SimTiers.create(func() -> Array: return [app.player.global_position] if is_instance_valid(app.player) and app.started else []))
	# The fish's pictures, one MultiMesh per export (fish-manager.md).
	world_root.add_child(FishFlock.create())
	world_root.add_child(PlayerBodyFx.create(app,app.particles))
	if world_root is GeneratedWorld:
		var world_sounds := WorldSounds.new()
		world_sounds.configure(app,world_root)
		world_root.add_child(world_sounds)
		var liquid_sounds := LiquidSounds.new()
		liquid_sounds.configure(app)
		liquid_sounds.world = world_root
		world_root.add_child(liquid_sounds)
		var ruin_sounds := RuinSounds.new()
		ruin_sounds.configure(app)
		world_root.add_child(ruin_sounds)
	app.tool.configure(app)
	app.tool_hud.configure(app.tool)
	app.wheel_hud.configure(app.tool)
	app.base = BaseController.new()
	app.base.name = "Base"
	app.add_child(app.base)
	app.base.configure(app)

func cancel_load() -> void:
	if app.app_state!="loading": return
	close_world(false)
	app.world_menu.show_list()

func _fail_load(message: String) -> void:
	var failed := app.descriptor
	app.load_error = message
	app.audio.play(&"sfx_ui_error")
	close_world(false)
	app.menu_open = true
	app.menu_scrim.show()
	app.menu.show()
	app.world_menu.show_failed(failed,message)

func world_ready_reached(epoch: int) -> void:
	if epoch!=app.load_epoch or app.app_state!="loading": return
	app.app_state = "playing"
	app.backdrop.hide()
	app.world_menu.close()
	app.music.enter_world()
	app.audio.stop_all_loops()
	app.audio.follow(app.player,app.camera)
	app.begin()

func reset_position() -> void:
	var player := app.player
	player.reset_local_animation_state()
	player.position = app.world_root.spawn_point()
	player.bounds = app.world_root.play_bounds()
	player.safe_spawn = player.position
	player.velocity = Vector3.ZERO
	app.last_safe_position = player.position
	player.reset_physics_interpolation()

## The world found its spawn anchor (on a worker, SpawnSearch): the waiting
## player is parked over it, as open_world parks them.
func _on_spawn_anchor() -> void:
	if app.world_ready or _spawn_placed or app.player==null: return
	reset_position()
	app.world_root.set_focus(app.player.position)
	app.player.read_ground(app.world_root)
	app.focus = app.player.position+Vector3(0,0,-1)
	app.place_camera()

func _on_world_fallback() -> void:
	if app.world_ready: reset_position()

## One step of the open load request: the player is placed as soon as the
## spawn ground is verified; play starts when the job has finished every
## phase, so nothing loads in after the reveal.
func advance() -> void:
	# A catalogue world never falls back to the bootstrap floor: the request
	# fails visibly with retry/back instead (LocalLoadJob.fail_on_fallback).
	if app.load_job!=null and app.load_job.state==LoadJob.State.FAILED:
		_fail_load(DuskrootLocale.t("MSG_WORLD_PREPARE")+app.load_job.error)
		return
	if not _spawn_placed:
		app.world_root.prepare_spawn_for(app.player)
		if not app.world_root.is_ready_for_play(): return
		_spawn_placed = true
		reset_position()
		app.focus = app.player.position+Vector3(0,0,-1)
		app.place_camera()
		app.player.stillness.release_physics(PlayerStillness.LOADING)
	if app.load_job!=null and not app.load_job.done(): return
	app.world_ready = true
	if app.world_root is GeneratedWorld: app.world_root.behind_loading_screen = false
	world_ready_reached(app.load_epoch)

## The 3D world behind the loading screen is not drawn while it is still
## put together (2026-10-11): the backdrop covers it, and its draws took the
## frame's time from the load. From the warm-up phase on it is drawn again,
## so its shaders compile and its meshes are on the GPU before the reveal.
func hide_loading_world() -> void:
	var hidden := app.app_state=="loading" and app.backdrop.visible and app.load_job!=null and app.load_job.running() \
		and not app.load_job.phase_done(LoadJob.SURROUNDINGS)
	var view := app.get_viewport()
	if view.disable_3d!=hidden: view.disable_3d = hidden

## What must be loaded and drawn before a world is revealed (LocalLoadJob).
func warm_sources() -> Array:
	return [app.shared_preload,app.warmup]
