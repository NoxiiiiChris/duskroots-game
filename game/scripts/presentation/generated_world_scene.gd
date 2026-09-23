class_name GeneratedWorldScene
extends "res://scripts/presentation/app.gd"
## Opt-in technical scene; never the production menu or save/catalogue pipeline.

var slice_banner: Label
var released := false
var safety_resets := 0

func create_world() -> WorldRoot:
	return GeneratedWorld.new()

func _ready() -> void:
	super._ready()
	get_window().title = "Duskroots · Technical terrain prototype"
	player.set_physics_process(false)
	player.controls_enabled = false
	session.save_enabled = false
	session.time_frozen = true
	# Attribute terrain memory after existing player/HUD assets have loaded.
	(world_root as GeneratedWorld).baseline_memory = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	# No menu/save route is exposed. Constructor creates no file or save read.
	slice_banner = label("",18)
	slice_banner.name = "TechnicalPrototypeNotice"
	slice_banner.position = Vector2(20,12)
	slice_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(slice_banner)
	_update_notice()

func show_menu() -> void:
	# Invoked virtually by base _ready before any has_save/menu construction.
	menu_open = true
	player.controls_enabled = false
	menu.hide()
	menu_scrim.hide()
	hud.show()

func begin() -> void:
	if not released: return
	super.begin()

func resume() -> void:
	if not released: return
	super.resume()

func reset_position() -> void:
	player.reset_local_animation_state()
	player.velocity = Vector3.ZERO
	var world := world_root as GeneratedWorld
	if world!=null and world.status=="READY":
		player.position = world.ready_spawn
		player.bounds = Vector4(-15,31,-15,31)
	else:
		player.position = BootstrapWorld.SPAWN
		player.bounds = BootstrapWorld.BOUNDS

func _physics_process(_delta: float) -> void:
	var world := world_root as GeneratedWorld
	if not released:
		if world.status=="COLLISION_READY": world.prepare_spawn(player)
		if world.status in ["READY","FAILED_FALLBACK"]:
			reset_position()
			player.set_physics_process(true)
			released = true
			begin()
		return
	if world.status=="READY":
		# A safety net for unexpected collider loss; never reach the legacy y<-5 reset.
		var hit := world.terrain_ray(player.position.x,player.position.z,player.get_rid())
		if hit.is_empty() or player.position.y<float(hit.position.y)-0.25:
			player.set_physics_process(false)
			player.controls_enabled = false
			world.fail("Ground safety check failed")
			released = false
			safety_resets += 1

func _process(delta: float) -> void:
	super._process(delta)
	_update_notice()

func _update_notice() -> void:
	if slice_banner==null: return
	var world := world_root as GeneratedWorld
	slice_banner.text = "TECHNICAL TERRAIN PROTOTYPE · temporary 3D terrain · no pixel-art / R3 acceptance\nSeed 1 · %s · %d/9 chunks · WASD / Shift / Space / click · Esc exits · no saves" % [world.status,world.runtime.residents.size()]
	if not world.failure.is_empty(): slice_banner.text += "\nSAFE NEUTRAL FALLBACK: "+world.failure

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_tree().quit()
		return
	if event.is_action_pressed("save_session") or event.is_action_pressed("animation_showcase"):
		get_viewport().set_input_as_handled()
		return
	if released: super._unhandled_input(event)

func capture_scene() -> void:
	# Base --capture is deliberately not used: the slice probe waits for readiness.
	pass
