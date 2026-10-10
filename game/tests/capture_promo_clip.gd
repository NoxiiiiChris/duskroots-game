extends SceneTree
## Promo clip capture for the TikTok channel (not a test): a scripted scene in
## the real game, rendered offscreen in portrait 1080x1920 by a second camera
## that mirrors the game camera, saved frame by frame. Run it with a fixed
## frame rate so game time advances exactly one frame per saved image.
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_promo_clip.gd -- <clip> [shot=<name>] [seed=1] [minute=<clip default>] [stride=1]
## Clips (their choreography in tests/promo/promo_<clip>.gd):
## waterfall (a quiet night beside a waterfall in the stone country; needs
## the A4.7 connected water and seed 1); rifthollow (clip 05 trailer, one
## shot per run: shot=<name>, see promo_rifthollow.gd SHOTS); sylvaroth (clip
## 06, the Ancient on its test stage, one camera per run: shot=<name>, see
## promo_sylvaroth.gd CAMERAS); elemental (the earth elemental's
## whole test fight against the player dummy on its test stage); scout.
## Binding for every clip (user 2026-09-29): no HUD, no world UI labels, the
## rift tool away; mobs off unless the clip is about one.
## Clips 01, 02 and 04 (terraform, Dämmerkodex, Moosling) are archived
## outside the project.
## Writes artifacts/promo/<clip>/f_00000.png ... and events.json (frame of each
## beat, and an optional per-frame screen track, for the edit); ffmpeg /
## Remotion take over from there.

const SIZE := Vector2i(1080,1920)
## The game window keeps the same 9:16 frustum at half size (fits any screen).
const WINDOW := Vector2i(540,960)
## Per clip: choreography, time of day (minutes), ortho height (m) and whether
## it keeps mobs ("mobs": true). The waterfall at 14 m keeps fall and player
## clear of the portrait edges (TikTok's buttons sit on the right).
const CLIPS := {
	"waterfall":{"script":preload("res://tests/promo/promo_waterfall.gd"),"minute":1380,"zoom":14.0},
	# Location scout: one wide still per candidate spot (tests/promo/promo_scout.gd).
	"scout":{"script":preload("res://tests/promo/promo_scout.gd"),"minute":600,"zoom":18.0},
	# Clip 05 trailer: each shot sets its own time and zoom (promo_rifthollow.gd).
	"rifthollow":{"script":preload("res://tests/promo/promo_rifthollow.gd"),"minute":600,"zoom":11.33},
	# Clip 06: the Ancient's performance on its test stage ("stage": the world
	# is that stage instead of a seed), one camera per run (promo_sylvaroth.gd).
	"sylvaroth":{"script":preload("res://tests/promo/promo_sylvaroth.gd"),"minute":1380,"zoom":19.2,"stage":AncientStage.ID},
	# Test fight of the earth elemental against the player dummy on the
	# elementals' test stage (promo_elemental.gd).
	"elemental":{"script":preload("res://tests/promo/promo_elemental.gd"),"minute":1185,"zoom":15.168,"stage":ElementalStage.ID},
}
## World UI (Label3D prompts, tags) moves to this render layer, which the
## portrait camera does not draw; swept every UI_SWEEP_FRAMES frames.
const PROMO_HIDDEN_LAYER := 1<<19
const UI_SWEEP_FRAMES := 15
## How fast a tracked frame follows its target (0..1 per frame).
const FRAME_SMOOTH := 0.06
## Frame rate the capture runs at. It only labels events.json: pass the
## same value to --fixed-fps, or Remotion mis-times every beat.
const FPS := 60
## A loaded machine (other captures, builds) misses the world's 10 s start
## deadline; the capture holds the deadline off and waits this long instead.
const START_WAIT_MSEC := 180000
const SETTLE_FRAMES := 240
## Writes per frame before a missing PNG is reported.
const SAVE_TRIES := 3
## PNG frames are compressed by worker threads (on the main thread a long
## clip ran at 2 frames per second); with more than this many waiting the
## capture waits for the oldest (memory: one frame is 8 MB).
const MAX_PENDING_SAVES := 48
## Hops toward the spot so streaming keeps the ground resident (as capture_terrain_spots).
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
## Real-time wait for the player to land after the hops.
const LAND_WAIT_MSEC := 60000
const LAND_POLL_SECONDS := 0.2

var app: Node
var sub: SubViewport
var eye: Camera3D
var directory := ""
var clip := ""
## A shot of a multi-shot clip (frames in artifacts/promo/<clip>_<shot>/).
var shot := ""
var seed_text := "1"
var minute := -1
var stride := 1
var recording := false
var frame := 0
## Beats of the clip: [{name, frame}] (frame = saved-frame index).
var events: Array[Dictionary] = []
## World point the portrait frame centres on (null: the game camera's focus).
var frame_on: Variant = null
## Or a moving target the frame follows smoothly (returns a world point).
var frame_track := Callable()
## The one mob a clip keeps (every other mob is hidden and stopped).
var keep_mob: Node = null
## A node whose screen position is written per frame to events.json ("track"),
## with a height offset, so the edit can zoom onto it.
var track_node: Node3D = null
var track_lift := 0.0
var track: Array = []
## Worker tasks still writing a frame, oldest first.
var _saves: Array[int] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var positional := 0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("seed="): seed_text = argument.trim_prefix("seed=")
		elif argument.begins_with("shot="): shot = argument.trim_prefix("shot=")
		elif argument.begins_with("minute="): minute = int(argument.trim_prefix("minute="))
		elif argument.begins_with("stride="): stride = maxi(1,int(argument.trim_prefix("stride=")))
		elif not argument.begins_with("--") and positional==0:
			clip = argument
			positional += 1
	if not CLIPS.has(clip):
		push_error("Unknown clip "+clip)
		quit(1)
		return
	root.size = WINDOW
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/promo/"+clip+("_"+shot if shot!="" else ""))
	DirAccess.make_dir_recursive_absolute(directory)
	for file: String in DirAccess.get_files_at(directory):
		if file.ends_with(".png"): DirAccess.remove_absolute(directory+"/"+file)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await step()
	if CLIPS[clip].has("stage"): app.developer_stage = str(CLIPS[clip].stage)
	else: app.developer_seed = WorldDescriptor.seed_from_input(seed_text)
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC:
		await step()
	if not app.world_ready or app.world_root.status=="FAILED_FALLBACK":
		push_error("World did not start: "+str(app.world_root.failure))
		quit(1)
		return
	print("World ready after %d ms" % (Time.get_ticks_msec()-waiting))
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = minute if minute>=0 else int(CLIPS[clip].minute)
	app.player.controls_enabled = false
	# The script owns the tool: no stray mouse or key input reaches the game.
	for node: Node in [app,app.tool]:
		node.set_process_input(false)
		node.set_process_unhandled_input(false)
	# The rift tool's crystal stays out of the promo clips.
	app.tool.process_mode = Node.PROCESS_MODE_DISABLED
	app.tool.visible = false
	app.zoom_target = float(CLIPS[clip].zoom)
	app.camera.size = app.zoom_target
	# A calm stage: no creatures wander in (a slime off frame hit the player).
	if app.mobs!=null and not CLIPS[clip].get("mobs",false):
		app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
		app.mobs.visible = false
	# Binding for the promo clips (user 2026-09-29, until revoked): no HUD and
	# no tool HUD.
	for node: Variant in [app.hud,app.tool_hud]:
		if node!=null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visible = false
	_make_eye()
	var ok: bool = await CLIPS[clip].script.new(self).run()
	if not ok:
		push_error("Promo clip %s failed; no events.json written" % clip)
		quit(1)
		return
	_reap(true)
	var file := FileAccess.open(directory+"/events.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"clip":clip,"shot":shot,"fps":FPS,"frames":frame,"stride":stride,"events":events,"track":track},"\t"))
	file.close()
	print("Promo clip %s: %d frames in %s" % [clip,frame,directory])
	quit(0)

## The portrait camera: same world, same frustum, full resolution.
func _make_eye() -> void:
	sub = SubViewport.new()
	sub.size = SIZE
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.msaa_3d = root.msaa_3d
	sub.screen_space_aa = root.screen_space_aa
	sub.use_debanding = root.use_debanding
	sub.canvas_item_default_texture_filter = root.canvas_item_default_texture_filter
	root.add_child(sub)
	eye = Camera3D.new()
	sub.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	RenderingServer.frame_post_draw.connect(_save)

func _mirror() -> void:
	var camera: Camera3D = app.camera
	eye.projection = camera.projection
	eye.size = camera.size
	eye.keep_aspect = camera.keep_aspect
	eye.near = camera.near
	eye.far = camera.far
	eye.cull_mask = camera.cull_mask&~PROMO_HIDDEN_LAYER
	eye.environment = camera.environment
	eye.attributes = camera.attributes
	var basis := camera.global_transform.basis
	var offset := Vector3.ZERO
	if frame_track.is_valid():
		var target: Vector3 = frame_track.call()
		frame_on = target if frame_on==null else (frame_on as Vector3).lerp(target,FRAME_SMOOTH)
	if frame_on!=null:
		var to: Vector3 = frame_on-app.focus
		offset = basis.x*to.dot(basis.x)+basis.y*to.dot(basis.y)
	eye.global_transform = camera.global_transform.translated(offset)

## One game frame. macOS stops drawing a hidden or occluded window, which
## would freeze the mirror camera and skip frames: draw it by hand then.
func step() -> void:
	await process_frame
	if Engine.get_process_frames()%UI_SWEEP_FRAMES==0: sweep()
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,1.0/FPS)

## Keeps world UI out of the picture and every mob but `keep_mob` away.
func sweep() -> void:
	for label: Node in root.find_children("*","Label3D",true,false):
		(label as Label3D).layers = PROMO_HIDDEN_LAYER
	if app==null or app.mobs==null or keep_mob==null: return
	for mob: Node in app.mobs.get_children():
		if mob!=keep_mob and mob is Node3D and mob.process_mode!=Node.PROCESS_MODE_DISABLED:
			mob.process_mode = Node.PROCESS_MODE_DISABLED
			(mob as Node3D).visible = false

func mark(name: String) -> int:
	events.append({"name":name,"frame":frame})
	return frame

func _save() -> void:
	if not recording: return
	if track_node!=null:
		var at := eye.unproject_position(track_node.global_position+Vector3.UP*track_lift)
		track.append([roundi(at.x),roundi(at.y)])
	if frame%stride==0:
		_saves.append(WorkerThreadPool.add_task(_write.bind(sub.get_texture().get_image(),"%s/f_%05d.png" % [directory,frame])))
		_reap(false)
	frame += 1

## Writes one frame (on a worker thread). A busy disk can fail a write:
## retry, and report a frame that stays missing.
func _write(image: Image, path: String) -> void:
	for attempt in range(SAVE_TRIES):
		if image.save_png(path)==OK: return
	push_error("Promo frame not saved: "+path)

## Frees finished frame writes; waits for the oldest while too many are
## pending, or for every one (`all`: before the capture ends).
func _reap(all: bool) -> void:
	while not _saves.is_empty() and (all or _saves.size()>MAX_PENDING_SAVES or WorkerThreadPool.is_task_completed(_saves[0])):
		WorkerThreadPool.wait_for_task_completion(_saves.pop_front())

## Waits (real time) until the ground under the player is streamed in and the
## player stands on it: a fixed frame rate runs frames faster than streaming.
func land() -> void:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec()-started<LAND_WAIT_MSEC:
		if app.world_root.has_ground(app.player.position) and app.player.is_on_floor(): return
		await create_timer(LAND_POLL_SECONDS).timeout
	print("Player did not land within %d ms" % LAND_WAIT_MSEC)

## A few steps through the player's own input path (the actions held).
func walk(actions: Array, frames: int) -> void:
	app.player.controls_enabled = true
	for action: String in actions: Input.action_press(action)
	for i in range(frames): await step()
	for action: String in actions: Input.action_release(action)
	app.player.controls_enabled = false

func hold(frames: int) -> void:
	for i in range(frames): await step()

## Hops the player there in steps so streaming keeps the ground resident (as capture_terrain_spots).
func go(target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.2:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await physics_frame
