extends SceneTree
## Lightning look review tool (spells improvement plan, package 3; not a
## test): the Rissentladung's strike over dark and over light ground, a strike
## from the sky and a hand's crackle in the standard look (LightningLook; the
## user picked it on this tool's stills of 2026-10-23, where looks stood side
## by side), in the game's own camera (App.CAMERA_OFFSET, orthographic) at its
## default and its closest zoom. Each
## shot is one strike alone (the shared flash limiter counts per screen; a
## pause of real time lies between shots), every frame of its half second
## kept for GIFs. Run in a window with a fixed frame rate (the beat follows
## the frames):
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_spell_lightning.gd -- --out=<dir> [--scale=2]
## Writes <dir>/<zoom>/<look>_<shot>/f<frame>.png (1440x900, or twice that with --scale=2).

const AppScript := preload("res://scripts/presentation/app.gd")
## The base window (project.godot) and the zooms (App: default, closest).
const VIEW := Vector2i(1440,900)
const ZOOMS := {"z21":AppScript.CAMERA_DEFAULT_SIZE,"z14":AppScript.CAMERA_MIN_SIZE}
## Frames shot per strike: its half second and two beats after.
const FRAMES := 42
## Real time between two shots, so the flash limiter's second has passed (ms).
const PAUSE_MS := 1100
## The figure's hand over the ground (m) and a discharge's length at full charge.
const HAND_M := 0.55
const STRIKE_M := 8.0
## A strike from the sky starts this high (m), as Bruchwelle's.
const SKY_M := 7.0
## The grounds: dark grass and snow (unshaded stand-ins).
const DARK := Color8(46,54,40)
const LIGHT := Color8(214,222,226)
const GROUND_M := 40.0
## The cast element of the shots (the rift spells take the caster's element).
const ELEMENT := "star"
## The crackle's charge share.
const CHARGE := 0.8
## One seed per shot, so a look's shots stay the same from run to run.
const SEED := 20261023

var out := ""
var scale := 1
var camera: Camera3D
var world: Node3D

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--scale="): scale = clampi(int(arg.trim_prefix("--scale=")),1,2)
	if out.is_empty():
		push_error("capture_spell_lightning: --out=<dir> is needed")
		quit(1)
		return
	root.size = VIEW*scale
	DisplayServer.window_set_size(VIEW*scale)
	world = Node3D.new()
	root.add_child(world)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(camera)
	camera.current = true
	_ground(Vector3(-GROUND_M*0.5,0.0,0.0),DARK)
	_ground(Vector3(GROUND_M*0.5,0.0,0.0),LIGHT)
	var looks := {"standard":LightningLook.standard()}
	for zoom: String in ZOOMS:
		camera.size = float(ZOOMS[zoom])
		for look_id: String in looks:
			for shot: String in ["dark","light","sky","crackle"]:
				await _shoot(zoom,look_id,looks[look_id],shot)
	print("SPELL LIGHTNING CAPTURED: %s" % out)
	quit(0)

## One shot: the camera over its spot, one strike or crackle in `look`, every
## frame of its life saved.
func _shoot(zoom: String, look_id: String, look: LightningLook, shot: String) -> void:
	OS.delay_msec(PAUSE_MS)
	var focus := Vector3(-GROUND_M*0.25 if shot!="light" else GROUND_M*0.25,0.0,0.0)
	camera.position = focus+AppScript.CAMERA_OFFSET
	camera.look_at(focus,Vector3.UP)
	var right: Vector3 = camera.global_basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	var hand := focus-right*STRIKE_M*0.5+Vector3.UP*HAND_M
	var bolt := SpellLightning.new()
	bolt._setup(ELEMENT,true)
	bolt.look = look
	bolt._apply_look()
	bolt._random.seed = SEED+hash(shot)
	match shot:
		"sky":
			bolt.from = focus+Vector3.UP*SKY_M
			bolt.to = focus
			bolt.ground_y = 0.0
		"crackle":
			bolt.crackle = true
			bolt.from = focus+Vector3.UP*HAND_M
			bolt.share = CHARGE
		_:
			bolt.from = hand
			bolt.to = hand+right*STRIKE_M
			bolt.ground_y = 0.0
	bolt.foot = Vector3(bolt.to.x,0.0,bolt.to.z) if not bolt.crackle else focus
	world.add_child(bolt)
	bolt._jump()
	var folder := out.path_join(zoom).path_join("%s_%s" % [look_id,shot])
	DirAccess.make_dir_recursive_absolute(folder)
	for frame in range(FRAMES):
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(folder.path_join("f%02d.png" % frame))
		await process_frame
		if not is_instance_valid(bolt): break
	if is_instance_valid(bolt): bolt.stop()
	await process_frame

## A flat unshaded ground of `colour` centred on `at`.
func _ground(at: Vector3, colour: Color) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_M,GROUND_M)
	ground.mesh = plane
	var soil := StandardMaterial3D.new()
	soil.albedo_color = colour
	soil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ground.material_override = soil
	ground.position = at
	world.add_child(ground)
