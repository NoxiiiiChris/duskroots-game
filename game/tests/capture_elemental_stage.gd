extends SceneTree
## Review captures of an elemental on its test stage (ElementalStage; not
## headless: it reads back frames). One scene per part of its fight, a
## frame at every 100 ms beat:
##   Godot --path game --fixed-fps 60 --script res://tests/capture_elemental_stage.gd [-- [--element=flame] scene ...]
## Writes artifacts/elemental-stage/<scene>/f_NNN.png (another element than
## earth: <element>_<scene>; tools/blender_pixel/elementals/stage_gifs.py
## turns each scene into a GIF). Scenes: wake, blow, slam, throw, columns
## (its element's far attack), shell (its near one), rush, phase, blow2,
## columns2, leave, death; none named: all of them. With --measure it saves
## no frame and plays the whole fight in order for a reading on the renderer
## (the player kept alive, its library loaded ahead through the loader); at
## its end it prints what came past the loader and what was placed late.

const VIEWPORT := Vector2i(1280,800)
## Ortho heights: one sprite texel is one screen pixel, and the wide view of
## a whole attack.
const CLOSE_ZOOM := 6.32
const WIDE_ZOOM := 12.64
const NOON := 720
const NIGHT := 1380
const SETTLE_FRAMES := 90
## A frame is saved every BEAT_FRAMES game frames; a scene runs TAIL_FRAMES
## past its end and at most MAX_FRAMES.
const BEAT_FRAMES := 6
const TAIL_FRAMES := 36
const MAX_FRAMES := 900
const START_WAIT_MSEC := 180000
const FPS := 60
const FAR_AWAY_M := 30.0
const SCENES := ["wake","blow","slam","throw","columns","shell","rush","phase","blow2","columns2","leave","death"]
const NIGHT_SCENES := ["throw","columns","shell","columns2"]
const CLOSE_SCENES := ["wake","slam","shell","phase","death"]
const MEASURE_ARGUMENT := "--measure"
## Who keeps the elemental's library in a capture (CreatureLibraries).
const ROLE := "capture"

var app: Node
var actor: ElementalActor
var element := ElementalStage.ELEMENT
var directory := ""
var eye := Camera3D.new()
var look_at_point := Vector3.ZERO

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var wanted: Array = []
	for argument: String in OS.get_cmdline_user_args():
		if argument in SCENES: wanted.append(argument)
		if argument.begins_with(ElementalStage.ELEMENT_ARGUMENT): element = argument.trim_prefix(ElementalStage.ELEMENT_ARGUMENT)
	var measuring := MEASURE_ARGUMENT in OS.get_cmdline_user_args()
	if wanted.is_empty() and not measuring: wanted = SCENES.duplicate()
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/elemental-stage")
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = ElementalStage.ID
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC:
		await process_frame
	if not app.world_ready:
		push_error("Stage did not start: "+str(app.world_root.failure))
		quit(1)
		return
	app.begin()
	app.session.time_frozen = true
	app.player.controls_enabled = false
	app.ui_layer.hide()
	for node: Variant in [app.hud,app.tool_hud,app.tool]:
		if node!=null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visible = false
	# Its library is loaded ahead through the loader, as the stage does.
	var loaded := [false]
	ElementalActor.when_loaded(app,element,func() -> void: loaded[0] = true,self,ROLE)
	while not bool(loaded[0]): await process_frame
	if CreatureFrameLoader.failed_roots.has(ElementalActor.data_root(element)):
		push_error("The elemental's library failed to load")
		quit(1)
		return
	actor = ElementalStage.build(app,element)
	if actor==null:
		push_error("No runtime export for the elemental")
		quit(1)
		return
	app.player.facing = "north"
	root.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	# Every scene starts from the fight it needs; the order keeps the phases.
	for scene: String in SCENES:
		var shown := scene in wanted
		match scene:
			"wake": await _shoot(scene,shown,func() -> void: _player(3.0),func() -> bool: return actor.state=="ready")
			"blow","blow2": await _attack(scene,shown,"blow",3.6,func() -> bool: return actor.state=="ready" and actor.hands.home() and "catch" in _seen)
			"slam": await _attack(scene,shown,"slam",1.1)
			"throw": await _attack(scene,shown,"throw",5.0)
			"columns","columns2": await _attack(scene,shown,actor.fight.arts.far(),4.5,func() -> bool:
				return actor.state=="ready" and _count(ElementalArtsEarth.COLUMN_EFFECT)==0 and _count(ElementalArtsFlame.EMBER_EFFECT)==0)
			"shell": await _attack(scene,shown,actor.fight.arts.near(),2.0)
			"rush": await _attack(scene,shown,"rush",3.0)
			"phase": await _shoot(scene,shown,func() -> void:
				_ready_at(3.0)
				actor.take_hit(actor.entity.health-actor.entity.health_max*ElementalActor.PHASE_TWO_SHARE+1.0,app.player.global_position),
				func() -> bool: return actor.phase==2 and actor.state=="ready")
			"leave": await _shoot(scene,shown,func() -> void:
				_ready_at(3.0)
				_player(FAR_AWAY_M),func() -> bool: return actor.state=="rest")
			"death": await _shoot(scene,shown,func() -> void:
				_player(3.0)
				actor.set_state("ready")
				actor.take_hit(actor.entity.health_max,app.player.global_position),func() -> bool: return actor.state=="dead")
	print("CAPTURE LOADER unannounced=[%s] late=[%s] placed_late=[%s]" % [", ".join(CreatureFrameLoader.unannounced),
		", ".join(CreatureFrameLoader.late),", ".join(ActorContact.placed_late)])
	quit(0)

var _seen: Array[String] = []

## One forced attack from its home, the player `ahead` m in front of it.
func _attack(scene: String, shown: bool, attack: String, ahead: float, done: Callable = Callable()) -> void:
	await _shoot(scene,shown,func() -> void:
		_ready_at(ahead)
		actor.set_state(attack),done if done.is_valid() else func() -> bool: return actor.state=="ready")

## Sets the elemental hovering on its home facing south, the player `ahead`
## m in front of it, healed, and holds its own attacks back.
func _ready_at(ahead: float) -> void:
	actor.global_position = actor.home
	actor.facing = "south"
	actor.contact.reset()
	actor.fight.pause_left = float(MAX_FRAMES)
	actor.set_state("ready")
	_player(ahead)

func _player(ahead: float) -> void:
	var at := actor.home+GaitMotion.ground_offset("south",0.0,ahead,1.0)
	app.player.global_position = Vector3(at.x,actor.contact.ground_y(at.x,at.z),at.z)
	app.player.velocity = Vector3.ZERO
	_heal()

func _heal() -> void:
	var vitals: PlayerVitalsState = app.session.world.vitals.get(app.player.actor_id)
	vitals.health = vitals.health_max

## The ground effects of spec `spec_id` under the world.
func _count(spec_id: String) -> int:
	return app.world_root.get_children().filter(func(node: Node) -> bool: return node is GroundEffect and (node as GroundEffect).spec.id==spec_id).size()

## Plays a scene: `begin` starts it, it ends TAIL_FRAMES after `done`; a
## frame is saved at every beat when it is `shown`.
func _shoot(scene: String, shown: bool, begin: Callable, done: Callable) -> void:
	var close := scene in CLOSE_SCENES
	var focus := actor.home+(Vector3.ZERO if close else CardinalFacing.screen_to_world(Vector2(0.0,2.0)))
	_look(focus,CLOSE_ZOOM if close else WIDE_ZOOM,NIGHT if scene in NIGHT_SCENES else NOON)
	if shown:
		DirAccess.make_dir_recursive_absolute(directory+"/"+_folder(scene))
		await _frames(SETTLE_FRAMES)
	_seen.clear()
	var watch := func(next: String) -> void: _seen.append(next)
	actor.state_changed.connect(watch)
	begin.call()
	var ended := -1
	var saved := 0
	for frame in range(MAX_FRAMES):
		await _frame()
		# The player stays alive through every scene (a figure of fire's burns and
		# puddles would kill it in the scenes before the one shown).
		_heal()
		if shown and frame%BEAT_FRAMES==0:
			root.get_texture().get_image().save_png("%s/%s/f_%03d.png" % [directory,_folder(scene),saved])
			saved += 1
		if ended<0 and done.call(): ended = frame
		if ended>=0 and frame-ended>=(TAIL_FRAMES if shown else 0): break
	actor.state_changed.disconnect(watch)
	print("scene %s: %d frames%s" % [scene,saved,"" if ended>=0 else " (did not end)"])

## A scene's folder: another element than earth carries its name.
func _folder(scene: String) -> String:
	return scene if element==ElementalStage.ELEMENT else element+"_"+scene

func _frames(count: int) -> void:
	for i in range(count): await _frame()

## One game frame; an occluded window is drawn by hand (macOS skips it).
func _frame() -> void:
	await process_frame
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,1.0/FPS)

func _look(at: Vector3, zoom: float, minute: int) -> void:
	app.session.world.state.minute = minute
	app.zoom_target = zoom
	app.camera.size = zoom
	look_at_point = at
	_mirror()

func _mirror() -> void:
	var camera: Camera3D = app.camera
	eye.projection = camera.projection
	eye.size = camera.size
	eye.near = camera.near
	eye.far = camera.far
	eye.environment = camera.environment
	eye.attributes = camera.attributes
	eye.global_transform = Transform3D(camera.global_transform.basis,look_at_point+app.CAMERA_OFFSET)
