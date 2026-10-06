extends SceneTree
## Ancient stage review captures (not a test, not promo footage): the real app
## on the Ancients' test stage (AncientStage), the Ancient spawned through the
## script API (AncientActor), time fixed.
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_ancient_stage.gd -- [mode] [ancient=sylvaroth] [--steady]
## --steady: a steady shot (AncientStage.steady: no view tremor, the player
## left out of the blows).
##   sheets    per clip one sheet: rows = the eight directions, columns = poses,
##             each cell the game render round the Ancient at 1 texel = 1 px
##             (night and noon), plus an overview of the stage
##   strides   per gait and direction a walk through the API, one cell per
##             pose at a fixed camera (the planted foot must stay on its spot)
##   contact   consecutive game frames of a walk, cropped round the feet (the
##             ground contact frame by frame: cover, shadows, prints)
##   blows     per clip that acts on the world (library.json abilities) a
##             strip of stills at a fixed camera: each blow as it lands, a
##             moment later and after the clip (the dent, the scarred cover,
##             the rocking props; a Slime and a Moosling stand in reach)
##   sequence  the promo choreography through the API only (hidden, crystal
##             pulses, emerge, awaken, walk toward the camera, idle; only the
##             Ancient visible, user 2026-10-01), every frame saved plus events.json
## Writes artifacts/ancient-stage/<ancient>_<clip>_<night|noon>.png, overview_*.png,
## strides_<gait>_<direction>.png, contact_<direction>.png, blows_<clip>.png,
## sequence/f_NNNNN.png + events.json.

const VIEWPORT := Vector2i(1280,800)
## Ortho height at which one sprite texel (0.030 m) is one screen pixel.
const SHEET_ZOOM := 24.0
const SEQUENCE_ZOOM := 16.0
const NIGHT := 1380
const NOON := 720
## Sheet cell round the Ancient's feet (px at SHEET_ZOOM): width, height above
## and below the feet (the FX canvas reaches round it).
const CELL := Vector2i(560,440)
const CELL_BELOW := 180
## The frame size those hold (px); a figure in a bigger frame gets a cell as
## much bigger.
const CELL_FRAME := 320.0
const SETTLE_FRAMES := 120
const POSE_FRAMES := 2
## Sequence beats (frames at 60 fps).
const PULSES := 3
const PULSE_S := 1.2
const WALK_TOWARD_M := 4.0
const IDLE_FRAMES := 240
## The Rifthollow stands this far screen-down of the Ancient's spot (m),
## dropped from LIFT_M onto the ground; the overview frames both.
const PLAYER_BELOW_M := 8.0
const LIFT_M := 1.0
const OVERVIEW_SHIFT_M := 4.0
## Strides mode: directions walked, the walk's length (m), the cell round the
## start (px at SHEET_ZOOM; shifted STRIDE_SHIFT_PX toward the walked side, the
## feet below the cell's centre) and the sheet's width.
const STRIDE_DIRECTIONS := ["east","south"]
const STRIDE_WALK_M := 6.0
const STRIDE_CELL := Vector2i(640,440)
const STRIDE_SHIFT_PX := 110.0
const STRIDE_FEET_BELOW_CENTRE := 90
const STRIDE_COLUMNS := 8
const STRIDE_MAX_CELLS := 160
## Contact mode: frames skipped after the walk begins, frames saved, the cell
## round the feet (px, CONTACT_BELOW of it under them) and the sheet's width.
const CONTACT_FIRST := 150
const CONTACT_FRAMES := 48
const CONTACT_CELL := Vector2i(200,120)
const CONTACT_BELOW := 50
const CONTACT_COLUMNS := 6
## Blows mode: the view (ortho height), the frames after a blow and after the
## clip that are shot, the stills' size, and where the two creatures stand
## (screen metres from the Ancient: right, down).
const BLOWS_ZOOM := 20.0
const BLOW_AFTER_FRAMES := 14
const CLIP_AFTER_FRAMES := 90
const BLOW_CELL := Vector2i(640,400)
const BLOW_GUESTS := {"slime":Vector2(1.6,3.2),"moosling":Vector2(-1.8,2.6)}
const START_WAIT_MSEC := 180000
const FPS := 60

var app: Node
var ancient_id := "sylvaroth"
var directory := ""
## The review camera: the game camera's view, centred on `look_at_point`
## (the game camera follows the player).
var eye := Camera3D.new()
var look_at_point := Vector3.ZERO

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var mode := "sheets"
	var steady := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("ancient="): ancient_id = argument.trim_prefix("ancient=")
		elif argument=="--steady": steady = true
		elif not argument.begins_with("--"): mode = argument
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/ancient-stage")
	DirAccess.make_dir_recursive_absolute(directory+"/sequence")
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = AncientStage.ID
	app.developer_ancient = ancient_id
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC:
		app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
	if not app.world_ready:
		push_error("Stage did not start: "+str(app.world_root.failure))
		quit(1)
		return
	print("Stage ready after %d ms at %s" % [Time.get_ticks_msec()-waiting,app.world_root.spawn_anchor])
	app.begin()
	app.session.time_frozen = true
	app.player.controls_enabled = false
	app.ui_layer.hide()
	for node: Variant in [app.hud,app.tool_hud,app.flashlight,app.tool]:
		if node!=null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visible = false
	if steady: AncientStage.steady(app)
	var spot := AncientStage.spot(app)
	var actor := AncientActor.spawn(app,ancient_id,spot,"south",mode=="sequence")
	if actor==null:
		push_error("No runtime export for "+ancient_id)
		quit(1)
		return
	app.player.position = actor.global_position+CardinalFacing.screen_to_world(Vector2(0,PLAYER_BELOW_M))+Vector3.UP*LIFT_M
	app.player.facing = "north"
	root.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	# The promo shot shows only the Ancient (user 2026-10-01).
	app.player.visible = mode!="sequence"
	match mode:
		"sequence": await _sequence(actor)
		"strides": await _strides(actor)
		"contact": await _contact(actor)
		"blows": await _blows(actor)
		_: await _sheets(actor)
	quit(0)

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

func _sheets(actor: AncientActor) -> void:
	for pass_minute: int in [NIGHT,NOON]:
		var tag := "night" if pass_minute==NIGHT else "noon"
		_look(actor.global_position+CardinalFacing.screen_to_world(Vector2(0,OVERVIEW_SHIFT_M)),SHEET_ZOOM,pass_minute)
		actor.play(str(actor.runtime.idle_clip))
		await _frames(SETTLE_FRAMES)
		root.get_texture().get_image().save_png("%s/overview_%s.png" % [directory,tag])
		_look(actor.global_position,SHEET_ZOOM,pass_minute)
		await _frames(SETTLE_FRAMES)
		var grown := float(actor.data.frame_size[1])/CELL_FRAME
		var cell := Vector2i(Vector2(CELL)*grown)
		var below := roundi(CELL_BELOW*grown)
		for clip: String in actor.clips():
			var poses: int = actor.data.timing_ms[clip].size()
			var sheet := Image.create(cell.x*poses,cell.y*OctantFacing.DIRECTIONS.size(),false,Image.FORMAT_RGBA8)
			for row in range(OctantFacing.DIRECTIONS.size()):
				for column in range(poses):
					actor.play(clip)
					actor.face(OctantFacing.DIRECTIONS[row])
					actor.hold(column)
					await _frames(POSE_FRAMES)
					# The review camera looks at the feet: they sit at the image centre.
					var shot := root.get_texture().get_image()
					var feet := Vector2(shot.get_size())*0.5
					var from := Vector2i(roundi(feet.x)-cell.x/2,roundi(feet.y)-(cell.y-below))
					sheet.blit_rect(shot,Rect2i(from,cell),Vector2i(column*cell.x,row*cell.y))
			sheet.save_png("%s/%s_%s_%s.png" % [directory,ancient_id,clip,tag])
			print("sheet %s %s" % [clip,tag])

## Walks every gait in STRIDE_DIRECTIONS and saves one cell per pose shown
## (noon, camera fixed on the start): rows of STRIDE_COLUMNS cells.
func _strides(actor: AncientActor) -> void:
	var home := actor.global_position
	_look(home,SHEET_ZOOM,NOON)
	await _frames(SETTLE_FRAMES)
	for gait: String in actor.gaits():
		for direction: String in STRIDE_DIRECTIONS:
			actor.teleport(home)
			actor.play(str(actor.runtime.rest_clip))
			actor.face(direction)
			await _frames(POSE_FRAMES)
			var done := [false]
			actor.arrived.connect(func() -> void: done[0] = true,CONNECT_ONE_SHOT)
			actor.walk_to(home+CardinalFacing.screen_to_world(OctantFacing.screen_vector(direction))*STRIDE_WALK_M,str(actor.runtime.rest_clip),gait)
			var cells: Array[Image] = []
			var shown := ""
			while not done[0] and cells.size()<STRIDE_MAX_CELLS:
				await _frame()
				var key := "%s/%d" % [actor.clip,actor.pose]
				if key==shown: continue
				shown = key
				await _frame()
				var shot := root.get_texture().get_image()
				var shift := Vector2i(OctantFacing.screen_vector(direction)*STRIDE_SHIFT_PX)-Vector2i(0,STRIDE_FEET_BELOW_CENTRE)
				cells.append(shot.get_region(Rect2i((shot.get_size()-STRIDE_CELL)/2+shift,STRIDE_CELL)))
			var rows := ceili(float(cells.size())/STRIDE_COLUMNS)
			var sheet := Image.create(STRIDE_CELL.x*STRIDE_COLUMNS,STRIDE_CELL.y*rows,false,Image.FORMAT_RGBA8)
			for index in range(cells.size()):
				sheet.blit_rect(cells[index],Rect2i(Vector2i.ZERO,STRIDE_CELL),Vector2i(index%STRIDE_COLUMNS,index/STRIDE_COLUMNS)*STRIDE_CELL)
			sheet.save_png("%s/strides_%s_%s.png" % [directory,gait,direction])
			print("strides %s %s: %d poses, ended %.2f m from the goal line" % [gait,direction,cells.size(),actor.global_position.distance_to(home)-STRIDE_WALK_M])

## CONTACT_FRAMES consecutive game frames of a walk in each STRIDE_DIRECTIONS
## direction from CONTACT_FIRST on, each cropped round the feet (noon).
func _contact(actor: AncientActor) -> void:
	var home := actor.global_position
	await _frames(SETTLE_FRAMES)
	for direction: String in STRIDE_DIRECTIONS:
		actor.teleport(home)
		actor.play(str(actor.runtime.rest_clip))
		actor.face(direction)
		_look(home,SHEET_ZOOM,NOON)
		await _frames(SETTLE_FRAMES)
		actor.walk_to(home+CardinalFacing.screen_to_world(OctantFacing.screen_vector(direction))*STRIDE_WALK_M,str(actor.runtime.rest_clip))
		await _frames(CONTACT_FIRST)
		var sheet := Image.create(CONTACT_CELL.x*CONTACT_COLUMNS,CONTACT_CELL.y*ceili(float(CONTACT_FRAMES)/CONTACT_COLUMNS),false,Image.FORMAT_RGBA8)
		# The image read after a frame's signal is the frame drawn before it:
		# the Ancient stood where it was one physics step earlier.
		var stood := actor.global_position
		for index in range(CONTACT_FRAMES):
			await _frame()
			var shot := root.get_texture().get_image()
			var feet := Vector2i(eye.unproject_position(stood)*Vector2(shot.get_size())/Vector2(root.get_visible_rect().size))
			stood = actor.global_position
			sheet.blit_rect(shot,Rect2i(feet-Vector2i(CONTACT_CELL.x/2,CONTACT_CELL.y-CONTACT_BELOW),CONTACT_CELL),Vector2i(index%CONTACT_COLUMNS,index/CONTACT_COLUMNS)*CONTACT_CELL)
		sheet.save_png("%s/contact_%s.png" % [directory,direction])
		print("contact %s" % direction)

## Plays every clip with blows where the Ancient stands (noon) and shoots each
## blow as it lands, BLOW_AFTER_FRAMES later, and the ground after the clip.
func _blows(actor: AncientActor) -> void:
	var home := actor.global_position
	_look(home+CardinalFacing.screen_to_world(Vector2(0,OVERVIEW_SHIFT_M)),BLOWS_ZOOM,NOON)
	app.player.visible = false
	var guests: Array[Node3D] = []
	for kind: String in BLOW_GUESTS:
		var at := home+CardinalFacing.screen_to_world(BLOW_GUESTS[kind])
		guests.append(_guest(kind,Vector3(at.x,home.y,at.z)))
	await _frames(SETTLE_FRAMES)
	for clip: String in actor.data.abilities:
		actor.teleport(home)
		actor.face("south")
		var cells: Array[Image] = []
		var landed := [0]
		var count := func(_blow: Dictionary, _report: Dictionary) -> void: landed[0] += 1
		actor.struck.connect(count)
		actor.play(clip)
		var seen := 0
		while not actor.is_done() and (not bool(actor.data.loop[clip]) or cells.size()<4):
			await _frame()
			if landed[0]==seen: continue
			seen = landed[0]
			await _frame()
			cells.append(_still())
			await _frames(BLOW_AFTER_FRAMES)
			cells.append(_still())
		actor.struck.disconnect(count)
		actor.play(str(actor.runtime.idle_clip))
		await _frames(CLIP_AFTER_FRAMES)
		cells.append(_still())
		var strip := Image.create(BLOW_CELL.x*cells.size(),BLOW_CELL.y,false,Image.FORMAT_RGBA8)
		for index in range(cells.size()): strip.blit_rect(cells[index],Rect2i(Vector2i.ZERO,BLOW_CELL),Vector2i(index*BLOW_CELL.x,0))
		strip.save_png("%s/blows_%s.png" % [directory,clip])
		print("blows %s: %d blows, %d stills" % [clip,landed[0],cells.size()])
	for guest: Node3D in guests: guest.queue_free()

func _still() -> Image:
	var shot := root.get_texture().get_image()
	shot.resize(BLOW_CELL.x,BLOW_CELL.y,Image.INTERPOLATE_NEAREST)
	return shot

## A creature as MobDirector builds it, with its AI, standing at `at`.
func _guest(kind: String, at: Vector3) -> Node3D:
	var entity := Entity.create("stage_"+kind,kind,1,"nature","wild",100000.0)
	var node: Node3D
	if kind=="slime":
		var slime := SlimeMotion.new()
		slime.collision_layer = PhysicsLayers.MOBS
		slime.collision_mask = PhysicsLayers.MOB_MASK
		app.world_root.add_child(slime)
		slime.global_position = at
		var brain := SlimeBrain.new()
		slime.add_child(brain)
		brain.configure(slime,entity,"normal",app.player,app.mobs.ground,1)
		node = slime
	else:
		var moosling := Moosling.new()
		app.world_root.add_child(moosling)
		moosling.global_position = at
		moosling.configure(entity,app.player,app.mobs.ground,1)
		node = moosling
	return node

## The promo choreography through the script API only, every game frame saved.
func _sequence(actor: AncientActor) -> void:
	_look(actor.global_position+CardinalFacing.screen_to_world(Vector2(0,OVERVIEW_SHIFT_M)),SEQUENCE_ZOOM,NIGHT)
	await _frames(SETTLE_FRAMES)
	var events: Array = []
	var frame := [0]
	var cues: Array = []
	actor.cue.connect(func(id: String, semantic: String, _at: Vector3) -> void: cues.append({"id":id,"semantic":semantic,"frame":frame[0]}))
	var step := func() -> void:
		await _frame()
		root.get_texture().get_image().save_png("%s/sequence/f_%05d.png" % [directory,frame[0]])
		frame[0] += 1
	events.append({"name":"pulses","frame":frame[0]})
	actor.pulse_crystal(PULSES,PULSE_S)
	for i in range(roundi(PULSES*PULSE_S*FPS)): await step.call()
	for clip: String in ["emerge","resonance_awaken"]:
		events.append({"name":clip,"frame":frame[0]})
		actor.play(clip)
		while not actor.is_done(): await step.call()
	events.append({"name":"walk","frame":frame[0]})
	var arrived := [false]
	actor.arrived.connect(func() -> void: arrived[0] = true,CONNECT_ONE_SHOT)
	actor.walk_to(actor.global_position+CardinalFacing.screen_to_world(Vector2(0,WALK_TOWARD_M)))
	while not arrived[0]: await step.call()
	events.append({"name":"idle","frame":frame[0]})
	for i in range(IDLE_FRAMES): await step.call()
	var file := FileAccess.open(directory+"/sequence/events.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"fps":FPS,"frames":frame[0],"events":events,"cues":cues},"\t"))
	file.close()
	print("Sequence: %d frames, %d cues" % [frame[0],cues.size()])
