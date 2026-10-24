extends SceneTree
## Mode wheel review captures (not a test): the wheel in every mode and
## layer, collapsed, with the held matter list and with the height gauge of a
## drawn stroke. Fixed time. Usage:
## Godot --path game --script res://tests/capture_mode_wheel.gd -- [tag] [--lang=de|en]
## Writes artifacts/mode-wheel/<tag>_<shot>.png (the frame) and
## <tag>_<shot>_wheel.png (the lower right corner, as drawn).

const CaptureStart := preload("res://tests/capture_start.gd")
const SEED := "mode-wheel"
const WINDOW := Vector2i(1728,1080)
## The corner cut out for the close view (screen px).
const CORNER := Vector2i(1000,720)
const STOCK := 240
## Frames after a switch: the names of all modes or layers still show.
const HINT_FRAMES := 20
const SETTLE_FRAMES := 45
const COLLAPSE_FRAMES := 200

var app: Node
var tool: RiftTool
var directory := ""
var tag := "wheel"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--lang="): DuskrootLocale.forced = argument.trim_prefix("--lang=")
		elif not argument.begins_with("--"): tag = argument
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# The app's display settings size the window at start.
	root.size = WINDOW
	app.developer_seed = WorldDescriptor.seed_from_input(SEED)
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("world fell back: %s" % app.world_root.failure)
		quit(1)
		return
	app.begin()
	directory = ProjectSettings.globalize_path("res://../artifacts/mode-wheel")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 780
	app.player.controls_enabled = false
	tool = app.tool
	var world: DuskrootWorld = app.session.world
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = STOCK
	world.credit_matter("local",gains)
	world.learn_shape("local","stairs")
	world.learn_shape("local","wall")
	for i in range(60): await process_frame
	_point_at(app.player.global_position+Vector3(2.0,0,0.5))
	var wheel := tool.wheel
	# Bauen, layer by layer.
	tool.set_action("shape")
	wheel.set_mode(0)
	await _shot("01_bauen_werk",HINT_FRAMES)
	for name: String in ["02_bauen_vorlage","03_bauen_material","04_bauen_bauten"]:
		wheel.switch_layer(1)
		tool.dial.sync()
		if name=="02_bauen_vorlage": tool.dial.choose(ModeWheel.TEMPLATE,"stairs")
		if name=="04_bauen_bauten": tool.dial.choose(ModeWheel.BUILDS,"door")
		await _shot(name,HINT_FRAMES)
	# An undiscovered shape under the pointer.
	wheel.layer[ModeWheel.BUILD] = 1
	tool.dial.choose(ModeWheel.TEMPLATE,"ramp")
	await _shot("05_bauen_unbekannte_form")
	# Dissolving: Material, Bauten and Einrichten dimmed in place.
	tool.dial.choose(ModeWheel.TEMPLATE,"free")
	tool.set_action("dissolve")
	wheel.layer[ModeWheel.BUILD] = 0
	wheel.touch()
	await _shot("06_bauen_aufloesen")
	tool.set_action("shape")
	# A drawn stroke: the band is the height gauge.
	wheel.layer[ModeWheel.BUILD] = 2
	tool.dial.choose(ModeWheel.MATERIAL,"stone")
	tool.dial.choose(ModeWheel.TEMPLATE,"free")
	tool.steps = 6
	for i in range(10): await process_frame
	if tool.target_column!=null:
		var start: Vector2i = tool.target_column
		tool._begin()
		for x in range(5): tool.strokes.extend(start+Vector2i(x,0))
		for y in range(4): tool.strokes.extend(start+Vector2i(4,y))
		await _shot("07_strich_hoehe",HINT_FRAMES)
		tool.drop_stroke()
	# Matter: the held full list.
	Input.action_press("wheel_matter")
	await _shot("08_materieliste",HINT_FRAMES)
	Input.action_release("wheel_matter")
	# Kampf, Magie, Binden.
	for name: String in ["09_kampf","10_magie","11_binden"]:
		wheel.switch_mode(1)
		tool.dial.sync()
		await _shot(name,HINT_FRAMES)
	wheel.set_mode(1)
	wheel.turn(1)
	await _shot("12_kampf_fokusform_kommt")
	# At rest: hub and chosen entry.
	wheel.set_mode(0)
	wheel.layer[ModeWheel.BUILD] = 2
	await _shot("13_eingeklappt",COLLAPSE_FRAMES)
	print("Mode wheel captures done")
	for node: Node in root.get_children():
		if node is AudioStreamPlayer: (node as AudioStreamPlayer).stop()
	for i in range(30): await process_frame
	quit(0)

func _point_at(point: Vector3) -> void:
	var ground: Dictionary = app.world_root.terrain_ray(point.x,point.z,app.player.get_rid())
	var at: Vector3 = ground.position if not ground.is_empty() else point
	var screen: Vector2 = app.camera.unproject_position(at)
	app.tool.aimer.pointer = RiftToolAim.Pointer.HELD
	Input.warp_mouse(screen)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	Input.parse_input_event(motion)

func _shot(name: String, frames: int = SETTLE_FRAMES) -> void:
	tool.wheel.touch()
	for i in range(frames): await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := directory+"/"+tag+"_"+name
	image.save_png(path+".png")
	var corner := Rect2i(image.get_size()-CORNER,CORNER).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	image.get_region(corner).save_png(path+"_wheel.png")
	print("Captured ",path)
