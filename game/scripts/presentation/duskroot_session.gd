class_name DuskrootSession
extends Node

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Saves = preload("res://scripts/persistence/save_system.gd")
const Clock = preload("res://scripts/gameplay/time_system.gd")
var world := World.new()
var saver: RefCounted
var app: Node3D
var save_enabled := false
var request_id := 0
var day_seen := 1
var time_frozen := false
var save_status := "Local Duskroot session · no autosave"
var save_failed := false
var weather_particles: CPUParticles3D

func configure(owner_app: Node3D) -> void:
	app = owner_app
	saver = Saves.new(Saves.DEFAULT_PATH)
	weather_particles = CPUParticles3D.new()
	weather_particles.amount = 70
	weather_particles.lifetime = 0.8
	weather_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	weather_particles.emission_box_extents = Vector3(10,0.1,10)
	weather_particles.direction = Vector3(0,-1,0)
	weather_particles.initial_velocity_min = 7
	weather_particles.initial_velocity_max = 10
	weather_particles.gravity = Vector3(0,-3,0)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.02,0.24,0.02)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b8d3d4")
	drop.material = mat
	weather_particles.mesh = drop
	weather_particles.emitting = false
	app.add_child(weather_particles)

func _process(delta: float) -> void:
	if app==null:
		return
	var showcase_open: bool = app.animation_showcase!=null and app.animation_showcase.is_open()
	if app.started and not showcase_open:
		world.set_position("local",app.player.position)
		# The development panel can hold the authority clock still without
		# freezing movement or presentation.
		if not time_frozen:
			world.tick(delta)
			day_transition()
	# The PlayerEntity owns the element; presentation follows it.
	var record: Entity = world.player_entity("local")
	if record!=null and app.player!=null: app.player.apply_element(record.primary_element)
	if app.hud != null:
		app.hud.refresh(world,self)
	# Authority clock drives presentation. Neither lighting nor UI owns time.
	app.apply_atmosphere(Clock.night_factor(int(world.state.minute)))
	weather_particles.position = app.player.position+Vector3(0,7,0)
	weather_particles.emitting = app.started and world.state.weather=="rain"

func _physics_process(delta: float) -> void:
	if app==null or app.player==null:
		return
	if app.player.stamina_spender.is_null():
		app.player.stamina_spender = func(cost: float) -> bool: return world.spend_stamina("local",cost)
	var wants: bool = app.started and app.world_ready and not app.menu_open and app.player.wants_sprint()
	app.player.sprint_allowed = world.exert("local",delta,wants)
	var vitals: PlayerVitalsState = world.player_vitals("local")
	if vitals!=null and not vitals.alive():
		# Minimal defeat rule until the combat milestone defines penalties.
		world.rest("local")
		app.reset_position()
		save_status = "You collapsed and woke at the start."

func handle_input(event: InputEvent) -> bool:
	if not app.started or app.menu_open:
		return false
	if event.is_action_pressed("save_session"):
		save_session()
		return true
	return false

func day_transition() -> void:
	if day_seen==world.state.day:
		return
	day_seen = int(world.state.day)
	world.rest("local")
	app.player.stop_sleep()
	app.reset_position()
	if save_enabled:
		save_session()

func start_session() -> void:
	# Existing saves are never overwritten by a new unsaved local session.
	save_enabled = not saver.has_save()
	save_status = "Not saved yet · F5 to save" if save_enabled else "Local session · existing save protected"
	app.begin()

func save_session() -> bool:
	if not save_enabled:
		# The bottom hint bar is gone, so this has to reach the clock panel
		# instead of a transient line nobody would see.
		save_status = "Local session: existing saves are protected. Load the Duskroot session from the menu to save progress."
		return false
	var response: Dictionary = saver.save_game(world.state)
	save_failed = not response.ok
	save_status = response.message
	return response.ok

func load_session() -> void:
	var response: Dictionary = saver.load_game()
	if not response.ok:
		save_status = response.message
		return
	# Local Duskroot ownership is explicit. Future co-op snapshots require identity design.
	if response.state.players.size()!=1 or not response.state.players.has("local"):
		save_status = "This save requires a co-op session; local loading is refused."
		return
	world.state = response.state
	world.reset_runtime()
	if app.mobs!=null: app.mobs.reload_from_authority()
	request_id = 0
	day_seen = int(world.state.day)
	save_enabled = true
	save_status = response.message
	app.reset_position()
	app.begin()
