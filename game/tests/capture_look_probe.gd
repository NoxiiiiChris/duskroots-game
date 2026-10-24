extends SceneTree
## Look probe (visual-finish.md §16.11; a review tool, not a test): scene 1,
## the forest edge by the lake (LookProbeStage), or scene 2 with
## --scene=cave, the cave hall (LookProbeCave), under the game's camera, sun
## and atmosphere, drawn into an off-screen picture of the user's full-screen
## size (default 2940x1837, the step High there) and saved per shot. A small
## window stays on top (a covered window stops drawing on macOS).
## Shots (user 2026-10-18): scene 1 dusk (the blue hour), night, rain (night
## with rain) and day (the leaf dapples), and since 2026-10-23 the shore at
## dusk and at night (the mirror twins) and the storm by day and at night
## (LookProbeLook.SHOTS, some with their own focus and zoom), variants
## LookProbeLook; scene 2 wide, lava and crystals (LookProbeCave.SHOTS, each
## its own focus and zoom), variants LookProbeCaveLook. "today" is the game
## as it stands. Stills stand on the probe's pinned clocks; --frames=<n>
## lets them run and saves n frames per shot and variant (run Godot with
## --fixed-fps <fps> for an even clock).
## Usage: Godot --path game --script res://tests/capture_look_probe.gd --
##   [--scene=cave] [--shots=dusk,night,rain,day] [--variants=today,probe]
##   [--tag=<name>] [--size=2940x1837] [--zoom=21] [--pan=<frames>]
##   [--plan=night:today,probe;dusk:probe] (each shot its own variants)
##   [--frames=<n>] [--from=<s>] (a sequence from the clocks' time s)
## Writes artifacts/look-probe/<tag>/<shot>_<variant>.png; with --pan the
## camera also glides PAN_METRES to the right over that many frames, saved
## as <shot>_<variant>_pan/frame_NNN.png (the shimmer A/B 1 is about).

const SHOTS: Array[String] = ["dusk","night","rain","day"]
## A still's clocks (clouds, caustics: s; the storm keeps its variant's moment).
const STILL_TIME := 0.0
const PICTURE := Vector2i(2940,1837)
const WINDOW := Vector2i(480,300)
const ZOOM := 21.0
const SETTLE_FRAMES := 12
const VARIANTS: Array[String] = ["today","probe"]
const PAN_METRES := 1.5

var app: Node
var stage: LookProbeStage
var look: LookProbeLook
var cave: LookProbeCave
var cave_look: LookProbeCaveLook
var picture: SubViewport
var camera: Camera3D
var view: LookProbeView

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var in_cave := OS.get_cmdline_user_args().has("--scene=cave")
	var known: Array = LookProbeCave.SHOTS.keys() if in_cave else LookProbeLook.SHOTS.keys()
	var shots: Array[String] = []
	shots.assign(known)
	var variants: Array[String] = VARIANTS.duplicate()
	var tag := "probe"
	var size := PICTURE
	var zoom := ZOOM
	var zoomed := false
	var pan := 0
	var frames := 0
	var from := 0.0
	var plan := {}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			shots.clear()
			for shot: String in argument.trim_prefix("--shots=").split(","): if known.has(shot): shots.append(shot)
		elif argument.begins_with("--variants="):
			variants.clear()
			for name: String in argument.trim_prefix("--variants=").split(","): variants.append(name)
		elif argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument.begins_with("--size="):
			var parts := argument.trim_prefix("--size=").split("x")
			if parts.size()==2: size = Vector2i(int(parts[0]),int(parts[1]))
		elif argument.begins_with("--zoom="):
			zoom = float(argument.trim_prefix("--zoom="))
			zoomed = true
		elif argument.begins_with("--pan="): pan = int(argument.trim_prefix("--pan="))
		elif argument.begins_with("--frames="): frames = int(argument.trim_prefix("--frames="))
		elif argument.begins_with("--from="): from = float(argument.trim_prefix("--from="))
		elif argument.begins_with("--plan="):
			# shot:variant,variant;shot:variant,... (each shot its own variants)
			plan.clear()
			for part: String in argument.trim_prefix("--plan=").split(";"):
				var pair := part.split(":")
				if pair.size()==2 and known.has(pair[0]): plan[pair[0]] = Array(pair[1].split(","))
	root.size = WINDOW
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	var started := Time.get_ticks_msec()
	if in_cave: await _build_cave()
	else: _build_forest(tag)
	print("Look probe built in %d ms" % (Time.get_ticks_msec()-started))
	_build_picture(size)
	var directory := ProjectSettings.globalize_path("res://../artifacts/look-probe/"+tag)
	DirAccess.make_dir_recursive_absolute(directory)
	if plan.is_empty():
		for shot: String in shots: plan[shot] = variants
	for shot: String in plan:
		var centre := LookProbeCave.focus(shot) if in_cave else LookProbeLook.focus(shot)
		var own_zoom := float(LookProbeCave.SHOTS[shot]["zoom"]) if in_cave else LookProbeLook.zoom(shot)
		var shot_zoom := zoom if zoomed or own_zoom<=0.0 else own_zoom
		for name: String in plan[shot]:
			app.focus = centre
			app.place_camera()
			app.camera.size = shot_zoom
			_pin(in_cave,STILL_TIME,false)
			view.apply(picture,cave_look.apply(shot,name) if in_cave else look.apply(shot,name))
			for i in range(SETTLE_FRAMES):
				_follow_camera()
				await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%s.png" % [directory,shot,name]
			picture.get_texture().get_image().save_png(path)
			print("Captured ",path)
			if pan>0: await _pan("%s/%s_%s_pan" % [directory,shot,name],pan,centre)
			if frames>0: await _sequence("%s/%s_%s_frames" % [directory,shot,name],frames,in_cave,from)
	quit(0)

## Pins the probe's clocks at `time` (or lets them run from it).
func _pin(in_cave: bool, time: float, running: bool) -> void:
	if in_cave: cave_look.pin(time,running)
	else: look.pin(time,running)

## `count` frames of the running clocks from `from` s, saved as
## frame_NNN.png (the storm's timeline, the clouds, the caustics, the gusts).
func _sequence(directory: String, count: int, in_cave: bool, from: float) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	_pin(in_cave,from,true)
	for i in range(count):
		_follow_camera()
		await process_frame
		await RenderingServer.frame_post_draw
		picture.get_texture().get_image().save_png("%s/frame_%03d.png" % [directory,i])
	_pin(in_cave,STILL_TIME,false)
	print("Captured frames ",directory)

func _build_forest(tag: String) -> void:
	stage = LookProbeStage.new()
	stage.name = "LookProbe"
	app.add_child(stage)
	stage.build()
	look = LookProbeLook.new()
	look.name = "ProbeLook"
	stage.add_child(look)
	look.setup(app,stage)
	look.mask_dump = ProjectSettings.globalize_path("res://../artifacts/look-probe/"+tag+"/mask_%s.png")

func _build_cave() -> void:
	cave = LookProbeCave.new()
	cave.name = "LookProbeCave"
	app.add_child(cave)
	await cave.build()
	cave_look = LookProbeCaveLook.new()
	cave_look.name = "ProbeCaveLook"
	cave.add_child(cave_look)
	cave_look.setup(app,cave)

## The camera glides PAN_METRES to the screen's right of `centre` over
## `frames` frames.
func _pan(directory: String, frames: int, centre: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	for i in range(frames):
		app.focus = centre+right*PAN_METRES*float(i)/float(maxi(frames-1,1))
		app.place_camera()
		_follow_camera()
		await process_frame
		await RenderingServer.frame_post_draw
		picture.get_texture().get_image().save_png("%s/frame_%03d.png" % [directory,i])
	print("Captured pan ",directory)

## The off-screen picture: the App's world through a twin of its camera.
func _build_picture(size: Vector2i) -> void:
	picture = SubViewport.new()
	picture.name = "ProbePicture"
	picture.size = size
	picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(picture)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	picture.add_child(camera)
	camera.make_current()
	view = LookProbeView.new()
	view.setup(camera)

func _follow_camera() -> void:
	camera.global_transform = app.camera.global_transform
	camera.size = app.camera.size
	camera.far = app.camera.far
	camera.near = app.camera.near
	view.frame(picture,camera)
