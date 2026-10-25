extends SceneTree
## Launch kit review tool (spells improvement plan, package 4a; not a test):
## the element bolt cast in the running game on a generated test world, its
## ring drawing in round the hand and its launch (the hand's light, the puff,
## the ground's answer, the after-glow, the camera's kick, the figure's
## recoil) per element, in the game's own camera at its default and its
## closest zoom; every frame of a shot kept for GIFs. A pause of real time
## lies between shots (the shared flash limiter counts per second). Run in a
## window with a fixed frame rate (the beat follows the frames):
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_bolt_launch.gd -- --out=<dir> [--elements=flame,frost] [--zooms=z21,z14] [--scale=2]
## Writes <dir>/<zoom>/<element>/f<frame>.png and beside them shot.json: the
## frame the bolt left the hand, the frames the figure's drawing was jolted
## back and the hand it threw with.

const SEED := "1"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const SETTLE_FRAMES := 120
const VIEW := Vector2i(1440,900)
const ZOOMS := {"z21":21.0,"z14":14.5}
## Frames shot per cast: its wind-up, its launch and its after-glow.
const FRAMES := 54
## Real time between two shots (ms), frames waited for a look to load, and
## how far from the figure the bolt is aimed (m, to the screen's right).
const PAUSE_MS := 1100
const LOAD_FRAMES := 300
const AIM_M := 4.0
const HANDS: Array[String] = ["right","left"]
## The world's clock as every shot starts (noon), so all share one light.
const SHOT_MINUTE := 720

var out := ""
var scale := 1
var elements: Array[String] = ["flame","frost","water","earth","nature","sun","moon","star"]
var zooms: Array[String] = ["z21","z14"]
var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--scale="): scale = clampi(int(arg.trim_prefix("--scale=")),1,2)
		if arg.begins_with("--elements="):
			elements.clear()
			for element: String in arg.trim_prefix("--elements=").split(","): elements.append(element)
		if arg.begins_with("--zooms="):
			zooms.clear()
			for zoom: String in arg.trim_prefix("--zooms=").split(","):
				if ZOOMS.has(zoom): zooms.append(zoom)
	if out.is_empty():
		push_error("capture_bolt_launch: --out=<dir> is needed")
		quit(1)
		return
	# On the sharpest screen (a Retina beside a plain main screen), out of
	# the way of the main one.
	var screen := DisplayServer.get_primary_screen()
	for index in range(DisplayServer.get_screen_count()):
		if DisplayServer.screen_get_scale(index)>DisplayServer.screen_get_scale(screen): screen = index
	DisplayServer.window_set_current_screen(screen)
	root.size = VIEW*scale
	DisplayServer.window_set_size(VIEW*scale)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not str(app.catalogue_root).begins_with("user://duskroot_test_runs"):
		push_error("capture_bolt_launch: not a test run root")
		quit(1)
		return
	var created: Dictionary = app.catalogue.create("Bolt Launch %d" % Time.get_ticks_msec(),SEED)
	app.open_world(created.descriptor,elements[0])
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.world_ready or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	for frame in range(SETTLE_FRAMES): await process_frame
	# Keys typed into this window meanwhile never reach the game (K opened the
	# Rissgeflecht in a shot): the capture drives it in code only.
	for action: StringName in InputMap.get_actions(): InputMap.action_erase_events(action)
	var tool: Node = app.tool
	var magic: RiftToolMagic = tool.magic
	var spells := magic.authority()
	if spells==null:
		push_error("capture_bolt_launch: no spells in this world")
		quit(1)
		return
	spells.unlocked = true
	spells.free = true
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	tool.wheel.choose(ModeWheel.SPELLS,"element_bolt")
	tool.aimer.pointer = RiftToolAim.Pointer.HELD
	for zoom: String in zooms:
		app.zoom_target = float(ZOOMS[zoom])
		app.camera.size = float(ZOOMS[zoom])
		for frame in range(10): await process_frame
		for element: String in elements: await _shoot(magic,tool,zoom,element)
	print("BOLT LAUNCH CAPTURED: %s" % out)
	quit(0)

## One cast of `element`'s bolt toward the screen's right, every frame of its
## wind-up, launch and after-glow saved.
func _shoot(magic: RiftToolMagic, tool: Node, zoom: String, element: String) -> void:
	tool.wheel.choose(ModeWheel.ELEMENT,element)
	var kind := SpellKinds.of(SpellBook.spec("element_bolt"))
	for frame in range(LOAD_FRAMES):
		if kind.ready(magic,element): break
		await process_frame
	OS.delay_msec(PAUSE_MS)
	app.session.world.state.minute = SHOT_MINUTE
	var camera: Camera3D = app.camera
	var right: Vector3 = camera.global_basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	var aim: Vector3 = app.player.global_position+right*AIM_M
	tool.aimer.held_at = camera.unproject_position(aim)
	await process_frame
	# The elements take turns (right, left), so both hands are seen, each
	# element always with the same.
	app.player.cast.next_hand = HANDS[elements.find(element)%HANDS.size()]
	magic.press()
	var hand: String = app.player.cast.hand
	var folder := out.path_join(zoom).path_join(element)
	DirAccess.make_dir_recursive_absolute(folder)
	var launcher: BoltLaunchFx = magic.fx._bolt_fx()
	var figure: PlayerFigure = app.player.figure
	var launched := -1
	var jolted: Array[int] = []
	for frame in range(FRAMES):
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(folder.path_join("f%02d.png" % frame))
		if launched<0 and launcher._beats_left>0: launched = frame
		if figure.recoil_texels()!=Vector2.ZERO: jolted.append(frame)
		await process_frame
	var shot := FileAccess.open(folder.path_join("shot.json"),FileAccess.WRITE)
	shot.store_string(JSON.stringify({"launch":launched,"recoil":jolted,"hand":hand}))
	shot.close()
