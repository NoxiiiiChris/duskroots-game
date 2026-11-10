extends SceneTree
## Review captures of the Firnhauer, its juvenile and its calf on their test stage (FirnhauerStage; not headless: it reads back
## frames). One sprite texel is one screen pixel. Shots: `stand` the rest pose in all eight directions by day and by
## night; `clips` a telling pose of each kind of clip, by day and by night where it glows; `walk` every gait as the
## mother walks it, a frame each 100 ms beat, the crystals stepping; `walk_juvenile` the same of the juvenile.
##   Godot --path game --fixed-fps 60 --script res://tests/capture_firnhauer_stage.gd -- --out=<folder> [stand clips walk walk_juvenile]
## `--biome=stone` shows them on another ground. Writes <folder>/<shot>.png and <folder>/<walk shot>_<gait>/f_NNN.png.
## An export that is not released yet is read on trial (the review comes before its release). Windowed, with the
## coord lock `measuring`.

const VIEWPORT := Vector2i(1280,800)
## One texel a screen pixel (library.json pixel_size).
const CLOSE_ZOOM := 6.32
const NOON := 720
const NIGHT := 1380
const SETTLE_FRAMES := 12
const FPS := 60
## The mother in the middle, the calf and the juvenile either side, the player in front between the juvenile's and
## the mother's effects, for scale (m).
const PLAYER_LEFT_M := 0.6
const PLAYER_BELOW_M := 2.4
const CALF_RIGHT_M := 3.7
const JUVENILE_LEFT_M := 3.7
const LIFT_M := 0.5
const START_WAIT_MSEC := 240000
const UNIT_WAIT_MSEC := 120000
## Frames saved of each gait, one per BEAT_FRAMES game frames; the frames it walks first to be in its loop.
const WALK_SAVES := 40
const BEAT_FRAMES := 6
const WALK_LEAD_FRAMES := 180
## Each clip's telling pose, as a share of its length; a clip marked true is shown by night too.
const CLIPS := [["idle",0.5,false],["graze",0.5,false],["scent",0.5,false],["alarm",0.5,false],["clear_patch",0.5,false],
	["snow_shower",0.5,false],["lying",0.5,true],["trumpet",0.5,true],["frost_breath",0.5,true],["ice_spikes",0.5,true],
	["ice_crust",0.5,true],["crack_star",0.5,false],["stomp",0.5,false],["tusk_swing_l",0.5,false],["charge",0.25,true],["exhausted",0.5,false],
	["death",0.9,false],["mount_up",0.5,false]]

var app: Node
var stage: FirnhauerStage
var eye := Camera3D.new()
var look_at_point := Vector3.ZERO
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shots := PackedStringArray()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="): directory = argument.trim_prefix("--out=")
		elif argument.begins_with("--biome="): FirnhauerStage.biome = argument.trim_prefix("--biome=")
		elif not argument.begins_with("--"): shots.append(argument)
	if directory.is_empty():
		push_error("--out=<folder> is needed")
		quit(1)
		return
	if shots.is_empty(): shots = PackedStringArray(["stand","clips","walk"])
	DirAccess.make_dir_recursive_absolute(directory)
	for kind: String in FirnhauerActor.KINDS:
		var export_root := str(FirnhauerActor.KINDS[kind])
		if CreatureSheets.holds(export_root): continue
		CreatureSheets.trial[export_root] = true
		print("%s is not released: read on trial" % kind)
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = FirnhauerStage.ID
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC: await process_frame
	if not app.world_ready:
		push_error("The stage did not start")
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
	stage = app.firnhauer_stage
	while (stage.mother==null or stage.calf==null or stage.juvenile==null) and Time.get_ticks_msec()-waiting<START_WAIT_MSEC: await process_frame
	if stage.mother==null or stage.calf==null or stage.juvenile==null:
		push_error("Mother, juvenile and calf did not come")
		quit(1)
		return
	print("Stage with mother, juvenile and calf after %d ms" % (Time.get_ticks_msec()-waiting))
	stage.tours.clear()
	stage._label.visible = false
	root.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	var centre: Vector3 = stage.mother.global_position
	look_at_point = centre+Vector3.UP
	if "walk" in shots: await _walk(stage.mother,"walk")
	if "walk_juvenile" in shots: await _walk(stage.juvenile,"walk_juvenile")
	_set_apart(centre)
	for actor: FirnhauerActor in [stage.mother,stage.calf,stage.juvenile]: actor.set_physics_process(false)
	if "stand" in shots: await _stand()
	if "clips" in shots: await _clips()
	quit(0)

func _set_apart(centre: Vector3) -> void:
	stage.mother.global_position = centre
	stage.juvenile.global_position = centre+CardinalFacing.screen_to_world(Vector2(-JUVENILE_LEFT_M,0.0))
	stage.juvenile.global_position.y = centre.y
	stage.juvenile.contact.reset()
	stage.calf.global_position = centre+CardinalFacing.screen_to_world(Vector2(CALF_RIGHT_M,0.0))
	stage.calf.global_position.y = centre.y
	stage.mother.contact.reset()
	stage.calf.contact.reset()
	app.player.position = centre+CardinalFacing.screen_to_world(Vector2(-PLAYER_LEFT_M,PLAYER_BELOW_M))+Vector3.UP*LIFT_M
	app.player.facing = "north"
	look_at_point = centre+Vector3.UP

func _stand() -> void:
	for minute: int in [NOON,NIGHT]:
		for facing: String in OctantFacing.DIRECTIONS:
			_show(stage.mother,"stance",0,facing)
			_show(stage.calf,"stance",0,facing)
			_show(stage.juvenile,"stance",0,facing)
			await _save("stand_%s_%s" % [_tag(minute),facing],minute)

func _clips() -> void:
	for row: Array in CLIPS:
		var clip: String = row[0]
		var ok := await _held(stage.mother,clip)
		if not ok:
			push_warning("no %s to show" % clip)
			continue
		_show(stage.mother,clip,int(float(stage.mother.data.timing_ms[clip].size())*float(row[1])),"south-east")
		_show(stage.calf,"stance",0,"south-east")
		if stage.juvenile.data.timing_ms.has(clip) and await _held(stage.juvenile,clip): _show(stage.juvenile,clip,int(float(stage.juvenile.data.timing_ms[clip].size())*float(row[1])),"south-east")
		else: _show(stage.juvenile,"stance",0,"south-east")
		await _save("clip_%s" % clip,NOON)
		if bool(row[2]): await _save("clip_%s_night" % clip,NIGHT)

## Its unit is held (it asks), or false after the wait.
func _held(actor: FirnhauerActor, clip: String) -> bool:
	var waiting := Time.get_ticks_msec()
	while not actor.want(clip) and Time.get_ticks_msec()-waiting<UNIT_WAIT_MSEC: await process_frame
	return actor.want(clip)

func _show(actor: FirnhauerActor, clip: String, pose: int, facing: String) -> void:
	actor.told_clip = clip
	actor.told_pose = pose
	actor.facing = facing
	actor.walker.facing = facing
	actor._place_feet(actor.walker.heading())

## `mother` walks every gait of hers round where she stands, the camera on her.
## `walking` walks every gait of its own round where it stands, the camera on it.
func _walk(walking: FirnhauerActor, shot: String) -> void:
	var centre := walking.global_position
	app.zoom_target = CLOSE_ZOOM
	app.camera.size = CLOSE_ZOOM
	for gait: String in walking.data.runtime.gaits:
		var folder := directory+"/"+shot+"_"+gait
		DirAccess.make_dir_recursive_absolute(folder)
		app.session.world.state.minute = NOON
		var unit_clip := gait
		await _held(walking,unit_clip)
		for frame in range(WALK_LEAD_FRAMES+WALK_SAVES*BEAT_FRAMES):
			var out := walking.global_position-centre
			out.y = 0.0
			var way := out.rotated(Vector3.UP,PI*0.5).normalized() if out.length()>0.1 else Vector3.RIGHT
			walking.walker.lead(way-out.normalized()*0.1 if out.length()>0.1 else way,gait)
			look_at_point = walking.global_position+Vector3.UP
			await _frame()
			if frame>=WALK_LEAD_FRAMES and (frame-WALK_LEAD_FRAMES)%BEAT_FRAMES==0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(folder+"/f_%03d.png" % ((frame-WALK_LEAD_FRAMES)/BEAT_FRAMES))
		walking.walker.lead(Vector3.ZERO,gait)
		while not walking.walker.resting(): await _frame()

func _frame() -> void:
	await process_frame
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,1.0/FPS)

func _save(shot: String, minute: int) -> void:
	app.session.world.state.minute = minute
	app.zoom_target = CLOSE_ZOOM
	app.camera.size = CLOSE_ZOOM
	for frame in range(SETTLE_FRAMES): await _frame()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory+"/"+shot+".png")

func _tag(minute: int) -> String:
	return "night" if minute==NIGHT else "noon"

func _mirror() -> void:
	var camera: Camera3D = app.camera
	eye.projection = camera.projection
	eye.size = camera.size
	eye.near = camera.near
	eye.far = camera.far
	eye.environment = camera.environment
	eye.attributes = camera.attributes
	eye.global_transform = Transform3D(camera.global_transform.basis,look_at_point+app.CAMERA_OFFSET)
