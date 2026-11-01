extends SceneTree
## Falling effects review tool (spells improvement plan, package 4b; not a
## test): in the running game on a generated test world, Erdstoß's and
## Bruchwelle's chunks thrown up, hopping and rolling out, and Glutatem's fire
## balls falling from the hands and rolling on the ground (user 2026-10-24),
## in the game's own camera at its default and its closest zoom; every frame
## of a shot kept for GIFs. A pause of real time lies between shots (the
## shared flash limiter counts per second). Run in a window with a fixed frame
## rate (the beat follows the frames):
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_spell_fall.gd -- --out=<dir> [--spells=earth_thrust,ember_breath,break_wave] [--zooms=z21,z14]
## Writes <dir>/<zoom>/<spell>/f<frame>.png.

const SEED := "1"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const SETTLE_FRAMES := 120
const VIEW := Vector2i(1440,900)
const ZOOMS := {"z21":21.0,"z14":14.5}
## Per spell: the frames shot, how far ahead it is aimed (m, to the screen's
## right) and how long a held one is held (frames; 0: a one-shot).
const SHOTS := {
	"earth_thrust":{"frames":72,"aim_m":2.5,"hold":0},
	"ember_breath":{"frames":110,"aim_m":3.0,"hold":72},
	"break_wave":{"frames":84,"aim_m":4.0,"hold":0},
}
## The element a spell of the caster's own element is cast in.
const ELEMENT := "flame"
## Real time between two shots (ms), frames waited for a look to load or a
## spell to cool down, and the world's clock as every shot starts (noon: one
## light for all).
const PAUSE_MS := 1100
const LOAD_FRAMES := 300
const COOL_FRAMES := 600
const SHOT_MINUTE := 720

var out := ""
var spells: Array[String] = ["earth_thrust","ember_breath","break_wave"]
var zooms: Array[String] = ["z21","z14"]
var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--spells="):
			spells.clear()
			for spell: String in arg.trim_prefix("--spells=").split(","):
				if SHOTS.has(spell): spells.append(spell)
		if arg.begins_with("--zooms="):
			zooms.clear()
			for zoom: String in arg.trim_prefix("--zooms=").split(","):
				if ZOOMS.has(zoom): zooms.append(zoom)
	if out.is_empty():
		push_error("capture_spell_fall: --out=<dir> is needed")
		quit(1)
		return
	# On the sharpest screen (a Retina beside a plain main screen), out of
	# the way of the main one.
	var screen := DisplayServer.get_primary_screen()
	for index in range(DisplayServer.get_screen_count()):
		if DisplayServer.screen_get_scale(index)>DisplayServer.screen_get_scale(screen): screen = index
	DisplayServer.window_set_current_screen(screen)
	root.size = VIEW
	DisplayServer.window_set_size(VIEW)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not str(app.catalogue_root).begins_with("user://duskroot_test_runs"):
		push_error("capture_spell_fall: not a test run root")
		quit(1)
		return
	var created: Dictionary = app.catalogue.create("Spell Fall %d" % Time.get_ticks_msec(),SEED)
	app.open_world(created.descriptor,ELEMENT)
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.world_ready or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	for frame in range(SETTLE_FRAMES): await process_frame
	# Keys typed into this window meanwhile never reach the game: the capture
	# drives it in code only.
	for action: StringName in InputMap.get_actions(): InputMap.action_erase_events(action)
	var tool: Node = app.tool
	var magic: RiftToolMagic = tool.magic
	var authority := magic.authority()
	if authority==null:
		push_error("capture_spell_fall: no spells in this world")
		quit(1)
		return
	authority.unlocked = true
	authority.free = true
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	tool.wheel.choose(ModeWheel.ELEMENT,ELEMENT)
	tool.aimer.pointer = RiftToolAim.Pointer.HELD
	for zoom: String in zooms:
		app.zoom_target = float(ZOOMS[zoom])
		app.camera.size = float(ZOOMS[zoom])
		for frame in range(10): await process_frame
		for spell: String in spells: await _shoot(magic,tool,zoom,spell)
	print("SPELL FALL CAPTURED: %s" % out)
	quit(0)

## One cast of `spell` toward the screen's right, every frame of it saved; a
## held one keeps the use action pressed (the tool lets go when it is not,
## RiftToolMagic) and is let go after its hold.
func _shoot(magic: RiftToolMagic, tool: Node, zoom: String, spell: String) -> void:
	tool.wheel.choose(ModeWheel.SPELLS,spell)
	var kind := SpellKinds.of(SpellBook.spec(spell))
	for frame in range(LOAD_FRAMES):
		if kind.ready(magic,ELEMENT): break
		await process_frame
	# A spell cast in the shot before may still cool down (Glutatem's).
	for frame in range(COOL_FRAMES):
		if magic.ready_share(spell)>=1.0: break
		await process_frame
	OS.delay_msec(PAUSE_MS)
	app.session.world.state.minute = SHOT_MINUTE
	var shot: Dictionary = SHOTS[spell]
	var camera: Camera3D = app.camera
	var right: Vector3 = camera.global_basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	tool.aimer.held_at = camera.unproject_position(app.player.global_position+right*float(shot.aim_m))
	await process_frame
	if int(shot.hold)>0: Input.action_press("tool_use")
	magic.press()
	var folder := out.path_join(zoom).path_join(spell)
	DirAccess.make_dir_recursive_absolute(folder)
	for frame in range(int(shot.frames)):
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(folder.path_join("f%03d.png" % frame))
		if frame+1==int(shot.hold): Input.action_release("tool_use")
		await process_frame
