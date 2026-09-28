extends Node3D
## Neuro lab (not part of the game): one Fadenfuchs in a small arena, driven by
## brain A (classic), B (bio) or C (mushroom), with the brain inspector and
## world overlays. Interactive: WASD move (screen relative), Shift sprint,
## F rift blast, N day/night, T skip one game day, 1/2/3 brain, R reset.
## Capture: Godot --path game res://prototype/neuro/neuro_lab.tscn -- --capture
## writes artifacts/neuro-prototype/lab_<shot>.png and quits.

const Sim := preload("res://prototype/neuro/simulation/neuro_sim.gd")
const Arena := preload("res://prototype/neuro/sensors/neuro_arena.gd")
const Profile := preload("res://prototype/neuro/neural/brain_profile.gd")
const Puppet := preload("res://prototype/neuro/creatures/fox_puppet.gd")
const Inspector := preload("res://prototype/neuro/debug/brain_inspector.gd")
const Overlay := preload("res://prototype/neuro/debug/arena_overlay.gd")
const TimeSystem := preload("res://scripts/gameplay/time_system.gd")

const KINDS := {KEY_1: "classic", KEY_2: "bio", KEY_3: "mushroom"}
const TITLES := {"classic": "A  CLASSIC FSM (omniscient, today's fox)", "bio": "B  BIO-INSPIRED (senses, drives, place memory)", "mushroom": "C  MUSHROOM BODY (sparse code memory, Ache looming)"}
const WALL := [Vector2(-8.0, 4.0), Vector2(4.0, 4.0)]
const WALL_HEIGHT := 1.2
const PLAYER_START := Vector2(0.0, 10.0)
const WALK := 1.9
const SPRINT := 3.9
const CAMERA_OFFSET := Vector3(22, 22, 22)
const CAMERA_SIZE := 17.0
const GROUND_TEXTURE := "res://assets/runtime/world/pack/terrain/grass_top.png"
const WALL_TEXTURE := "res://assets/runtime/world/pack/terrain/stone_side.png"
const DAY_MINUTE := 480.0
const NIGHT_MINUTE := 1380.0
const CAPTURE_SIZE := Vector2i(1280, 800)
const CAPTURE_STEPS_PER_FRAME := 4
## The camera stays near the fox and leans toward the player at most this far;
## FOCUS_SHIFT keeps the fox clear of the inspector panel.
const FOCUS_REACH := 5.0
const FOCUS_SHIFT := Vector3(-3.0, 0.0, 3.0)
const HELP := "WASD move · Shift sprint · F blast · N night · T +1 day · 1/2/3 brain · R reset"
## Capture shots: brain, script, seconds of simulation before the picture.
const SHOTS := [
	{"name": "wall_A", "kind": "classic", "script": "wall", "at": 3.0},
	{"name": "wall_B", "kind": "bio", "script": "wall", "at": 3.0},
	{"name": "blast_A", "kind": "classic", "script": "blast", "at": 4.4},
	{"name": "blast_B", "kind": "bio", "script": "blast", "at": 4.4},
	{"name": "sneak_A", "kind": "classic", "script": "sneak", "at": 4.6},
	{"name": "sneak_B", "kind": "bio", "script": "sneak", "at": 4.6},
	{"name": "memory_B", "kind": "bio", "script": "memory", "at": 36.0},
	{"name": "memory_C", "kind": "mushroom", "script": "memory", "at": 36.0},
]

var sim: RefCounted
var kind := "bio"
var fox_node: Fadenfuchs
var player_mesh := MeshInstance3D.new()
var inspector := Inspector.new()
var overlay := Overlay.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var capture := false
var shot_index := 0
var skipped_day := false
var taking := false

func _ready() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	if capture: get_window().size = CAPTURE_SIZE
	_build_world()
	add_child(inspector)
	add_child(overlay)
	fox_node = Puppet.create(self)
	if capture: _start_shot()
	else: _reset("bio")

func _build_world() -> void:
	var world_environment := WorldEnvironment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_environment.environment = environment
	add_child(world_environment)
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	ground.material_override = _textured(GROUND_TEXTURE, Vector3(20.0, 20.0, 1.0))
	add_child(ground)
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	var a: Vector2 = WALL[0]
	var b: Vector2 = WALL[1]
	box.size = Vector3(a.distance_to(b), WALL_HEIGHT, 0.4)
	wall.mesh = box
	wall.material_override = _textured(WALL_TEXTURE, Vector3(6.0, 1.0, 1.0))
	wall.position = Vector3((a.x+b.x)*0.5, WALL_HEIGHT*0.5, (a.y+b.y)*0.5)
	add_child(wall)
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	player_mesh.mesh = capsule
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("2a2f3a")
	player_mesh.material_override = body
	add_child(player_mesh)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	add_child(camera)

func _textured(path: String, scale: Vector3) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(path)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_scale = scale
	return material

func _reset(brain_kind: String, minute: float = DAY_MINUTE) -> void:
	kind = brain_kind
	sim = Sim.new()
	sim.arena.walls.append(WALL)
	sim.arena.minute = minute
	sim.add_fox("fox", Vector2.ZERO, kind, 7)
	sim.arena.add_player("p1", PLAYER_START)
	skipped_day = false

func _physics_process(_delta: float) -> void:
	if capture:
		for i in range(CAPTURE_STEPS_PER_FRAME): _scripted_step()
		return
	# Keys are polled directly: the lab runs without the game's InputBindings.
	var screen := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var sprint := Input.is_key_pressed(KEY_SHIFT)
	var world := CardinalFacing.screen_to_world(screen.normalized())
	var p: Vector2 = sim.arena.players.p1.pos
	sim.arena.move_player("p1", sim.arena.constrain(p, p+Vector2(world.x, world.z)*(SPRINT if sprint else WALK)*Sim.STEP), Sim.STEP, sprint)
	sim.step()

func _unhandled_input(event: InputEvent) -> void:
	if capture or not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.keycode
	if KINDS.has(key): _reset(KINDS[key], sim.arena.minute)
	elif key==KEY_R: _reset(kind)
	elif key==KEY_F: sim.arena.emit_noise(sim.arena.players.p1.pos, Arena.BLAST_LOUDNESS)
	elif key==KEY_N: sim.arena.minute = NIGHT_MINUTE if sim.arena.minute<NIGHT_MINUTE-60.0 else DAY_MINUTE
	elif key==KEY_T: sim.arena.advance_minutes(float(TimeSystem.END_OF_DAY))

func _process(_delta: float) -> void:
	var fox: Dictionary = sim.foxes[0]
	Puppet.present(fox_node, fox)
	var p: Vector2 = sim.arena.players.p1.pos
	player_mesh.position = Vector3(p.x, 0.8, p.y)
	var lean: Vector2 = ((p-fox.pos)*0.5).limit_length(FOCUS_REACH)
	var focus := Vector3(fox.pos.x+lean.x, 0.0, fox.pos.y+lean.y)+FOCUS_SHIFT
	camera.position = focus+CAMERA_OFFSET
	camera.look_at(focus, Vector3.UP)
	var night := TimeSystem.night_factor(int(sim.arena.minute))
	sun.light_energy = lerpf(1.1, 0.12, night)
	environment.background_color = Color("1b2433").lerp(Color("06080d"), night)
	environment.ambient_light_color = Color("87959b").lerp(Color("2b3550"), night)
	environment.ambient_light_energy = lerpf(0.5, 0.25, night)
	overlay.redraw(sim, fox, Profile.FOX)
	var footer := "%s   %s   distance %.1f m" % [TimeSystem.time_label(int(sim.arena.minute)), "" if capture else HELP, (fox.pos as Vector2).distance_to(p)]
	inspector.show_brain(TITLES[kind], fox.brain.debug(), footer)

## Capture scripts: the same situations for each brain, then a screenshot.
func _start_shot() -> void:
	var shot: Dictionary = SHOTS[shot_index]
	_reset(shot.kind)
	match shot.script:
		"wall": sim.arena.players.p1.pos = Vector2(-10.0, 6.0)
		"blast": sim.arena.players.p1.pos = Vector2(-7.0, -6.0)
		"sneak": sim.arena.players.p1.pos = Vector2(9.0, -9.0)
		"memory": sim.arena.players.p1.pos = Vector2(12.0, -12.0)
	sim.arena.players.p1.trail = [[sim.arena.players.p1.pos, 0.0]]

func _scripted_step() -> void:
	if taking or shot_index>=SHOTS.size(): return
	var shot: Dictionary = SHOTS[shot_index]
	var t: float = sim.arena.time
	if t>=float(shot.at):
		taking = true
		set_physics_process(false)
		_take.call_deferred(shot.name)
		return
	var p: Vector2 = sim.arena.players.p1.pos
	var fox_pos: Vector2 = sim.foxes[0].pos
	var next := p
	var sprint := false
	match shot.script:
		"wall":
			next = p+Vector2(SPRINT*Sim.STEP, 0.0)
			sprint = true
		"blast":
			if absf(t-2.0)<Sim.STEP*0.5 or absf(t-3.5)<Sim.STEP*0.5: sim.arena.emit_noise(p, Arena.BLAST_LOUDNESS)
		"sneak":
			if p.distance_to(fox_pos)>1.5: next = p.move_toward(fox_pos, WALK*Sim.STEP)
		"memory":
			# Three sprint scares, then one game day away, then watch from afar.
			var scaring := t<24.0 and fmod(t, 8.0)<4.0
			next = p.move_toward(fox_pos if scaring else Vector2(12.0, -12.0), SPRINT*Sim.STEP)
			sprint = scaring
			if t>=30.0 and not skipped_day:
				skipped_day = true
				sim.arena.advance_minutes(float(TimeSystem.END_OF_DAY))
				sim.arena.minute = DAY_MINUTE
	sim.arena.move_player("p1", next, Sim.STEP, sprint)
	sim.step()

func _take(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../artifacts/neuro-prototype").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("lab_%s.png" % name))
	shot_index += 1
	if shot_index>=SHOTS.size():
		get_tree().quit()
		return
	_start_shot()
	taking = false
	set_physics_process(true)
