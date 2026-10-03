extends SceneTree
## Locomotion review captures of a creature that walks by its gaits (not a
## test; locomotion quality rule, user 2026-10-01/02): the real game on the
## small grass stage (AncientStage's world, without an Ancient), the creature
## led by script instead of its own mind.
## Usage: Godot --path game --script res://tests/capture_gait_review.gd -- [mode] [creature=<id>] [--cover]
## The standing cover is hidden so the feet show on the bare ground; --cover
## keeps it (the feet in the grass, the trail).
##   strides   per gait and direction: out of the stance, the loop, a curve to
##             the left, the stop; one cell per pose. Each row of the sheet
##             keeps its view fixed on the ground, so a planted foot must stay
##             on the same pixels from cell to cell (default)
##   contact   consecutive game frames of a walk and a trot at a fixed view
##             (the body steps on with each pose and stands still between)
##   scenario  no image: leads the creature through its gaits, turns and
##             changes and prints what its walk does (a smoke run)
## Writes artifacts/gait-review/<creature>/strides_<gait>_<direction>[_cover].png,
## contact_<gait>.png.

const VIEWPORT := Vector2i(1280,800)
const NOON := 720
const FPS := 60
const START_WAIT_MSEC := 180000
const SETTLE_FRAMES := 90
## Frames the creature settles after it was set back to its home.
const RESET_FRAMES := 30
## The creature's home: this far screen-down of the stage's spot (m), on the
## open glade.
const HOME_DOWN_M := 3.0
## Screen pixels per sprite texel in the sheets.
const TEXEL_PX := 2.0
const STRIDE_DIRECTIONS := ["east","south","south-east"]
## Strides mode: loop poses walked before and after the curve, the cells per
## sheet row and the cell's margin round the creature's frame and its way
## (px).
const STRIDE_CYCLES := 2
const STRIDE_COLUMNS := 4
const STRIDE_MARGIN := 24
const STRIDE_MAX_CELLS := 96
## Where the creature's ground point sits in a cell: this share of its frame
## above the cell's lower edge (strides), below the cell's upper edge (contact).
const STRIDE_GROUND_SHARE := 1.0/3.0
const CONTACT_GROUND_SHARE := 0.75
## A stride walk is given up after this many game frames (a blocked creature).
const STRIDE_MAX_FRAMES := 3600
## The world's beat (s per pose): what a row's view must cover.
const BEAT_S := 0.1
## Contact mode: the gaits shown, frames skipped after the walk begins,
## frames saved and the sheet's width.
const CONTACT_GAITS := ["walk","trot"]
const CONTACT_FIRST := 40
const CONTACT_FRAMES := 36
const CONTACT_COLUMNS := 6

var app: Node
var kind := "moosling"
var directory := ""
var eye := Camera3D.new()
var look_at_point := Vector3.ZERO
## The standing cover stays (else it is hidden: the feet on the bare ground).
var cover := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var mode := "strides"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("creature="): kind = argument.trim_prefix("creature=")
		elif argument=="--cover": cover = true
		elif not argument.begins_with("--"): mode = argument
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/gait-review/"+kind)
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = AncientStage.ID
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC:
		app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
	if not app.world_ready:
		push_error("Stage did not start: "+str(app.world_root.failure))
		quit(1)
		return
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	app.ui_layer.hide()
	for node: Variant in [app.hud,app.tool_hud,app.flashlight,app.tool]:
		if node!=null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visible = false
	var creature := _spawn(AncientStage.spot(app)+CardinalFacing.screen_to_world(Vector2(0,HOME_DOWN_M)))
	if creature==null:
		push_error("No led creature of kind "+kind)
		quit(1)
		return
	root.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	var zoom: float = VIEWPORT.y*float(creature.data.pixel_size)/TEXEL_PX
	app.zoom_target = zoom
	app.camera.size = zoom
	look_at_point = creature.global_position
	await _frames(SETTLE_FRAMES)
	match mode:
		"contact": await _contact(creature)
		"scenario": await _scenario(creature)
		_: await _strides(creature)
	quit(0)

## The creature as the game builds it, standing at `at`, led by this script.
func _spawn(at: Vector3) -> CharacterBody3D:
	var hit: Dictionary = app.mobs.ground.call(at.x,at.z,at.y+2.0)
	var spot: Vector3 = hit.get("position",at)
	match kind:
		"moosling":
			var moosling := Moosling.new()
			app.world_root.add_child(moosling)
			moosling.global_position = spot
			moosling.configure(Entity.create("review@moosling","moosling",1,AncientRegistry.fragment_element("moosling"),"wild",40.0),app.player,app.mobs.ground,1)
			moosling.walker.lead(Vector3.ZERO,"")
			return moosling
	return null

func _frames(count: int) -> void:
	for i in range(count): await _frame()

## One game frame; an occluded window is drawn by hand (macOS skips it).
func _frame() -> void:
	await process_frame
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,1.0/FPS)

func _mirror() -> void:
	var camera: Camera3D = app.camera
	eye.projection = camera.projection
	eye.size = camera.size
	eye.near = camera.near
	eye.far = camera.far
	eye.environment = camera.environment
	eye.attributes = camera.attributes
	eye.global_transform = Transform3D(camera.global_transform.basis,look_at_point+app.CAMERA_OFFSET)

func _way(direction: String) -> Vector3:
	return CardinalFacing.screen_to_world(OctantFacing.screen_vector(direction))

## Sets the creature down at `home`, at rest, facing `direction`.
func _reset(creature: CharacterBody3D, home: Vector3, direction: String) -> void:
	creature.walker.lead(Vector3.ZERO,"")
	for i in range(FPS):
		if creature.walker.resting(): break
		await _frame()
	creature.global_position = home
	creature.contact.reset()
	creature.walker.facing = direction
	look_at_point = home
	if not cover: _bare_ground()
	await _frames(RESET_FRAMES)

## Hides the standing cover grown so far.
func _bare_ground() -> void:
	for body: Node in app.world_root.terrain.values():
		for child: Node in body.get_children():
			if child is Node3D and str(child.name).begins_with(GroundCover.NAME): (child as Node3D).visible = false

func _pixel(world: Vector3, shot: Image) -> Vector2i:
	return Vector2i(eye.unproject_position(world)*Vector2(shot.get_size())/Vector2(root.get_visible_rect().size))

func _strides(creature: CharacterBody3D) -> void:
	var home := creature.global_position
	var frame := Vector2i(int(creature.data.frame_size[0]),int(creature.data.frame_size[1]))*int(TEXEL_PX)
	for gait: String in creature.walker.runtime.gaits:
		var loop_poses: int = creature.data.timing_ms[str(creature.walker.runtime.gaits[gait].loop)].size()
		# A row's view covers what the creature travels in its cells.
		var reach := int(creature.walker.speed_of(gait)*BEAT_S*STRIDE_COLUMNS/float(creature.data.pixel_size)*TEXEL_PX)
		var cell := frame+Vector2i(reach,reach)+Vector2i(STRIDE_MARGIN,STRIDE_MARGIN)*2
		for direction: String in STRIDE_DIRECTIONS:
			await _reset(creature,home,direction)
			var left: String = OctantFacing.DIRECTIONS[posmod(OctantFacing.DIRECTIONS.find(direction)-1,OctantFacing.DIRECTIONS.size())]
			var cells: Array[Image] = []
			var shown := ""
			var loops := 0
			var curved := false
			var anchor := creature.global_position
			creature.walker.lead(_way(direction),gait)
			var waited := 0
			while cells.size()<STRIDE_MAX_CELLS and waited<STRIDE_MAX_FRAMES:
				waited += 1
				await _frame()
				var walker: GaitWalker = creature.walker
				if walker.resting() and not cells.is_empty(): break
				var key := "%s/%d/%s" % [walker.clip,walker.pose,walker.facing]
				if key==shown or walker.resting(): continue
				shown = key
				if walker.phase==GaitWalker.Phase.LOOP: loops += 1
				# The script: two cycles, a curve to the left, two more, the stop.
				if not curved and loops>=STRIDE_CYCLES*loop_poses:
					curved = true
					loops = 0
					creature.walker.lead(_way(left),gait)
				elif curved and loops>=STRIDE_CYCLES*loop_poses: creature.walker.lead(Vector3.ZERO,"")
				# A new row keeps its view where the creature stands at its start.
				if cells.size()%STRIDE_COLUMNS==0:
					anchor = creature.global_position
					look_at_point = anchor
				await _frame()
				var shot := root.get_texture().get_image()
				var feet := _pixel(anchor,shot)
				# The cell is centred on the middle of the row's way.
				var ahead := Vector2i(OctantFacing.screen_vector(walker.facing)*float(reach)/2.0)
				cells.append(shot.get_region(Rect2i(feet+ahead-Vector2i(cell.x/2,cell.y-int(frame.y*STRIDE_GROUND_SHARE)-reach/2),cell)))
			var rows := ceili(float(cells.size())/STRIDE_COLUMNS)
			var sheet := Image.create(cell.x*STRIDE_COLUMNS,cell.y*rows,false,Image.FORMAT_RGBA8)
			for index in range(cells.size()):
				sheet.blit_rect(cells[index],Rect2i(Vector2i.ZERO,cell),Vector2i(index%STRIDE_COLUMNS,index/STRIDE_COLUMNS)*cell)
			sheet.save_png("%s/strides_%s_%s%s.png" % [directory,gait,direction,"_cover" if cover else ""])
			print("strides %s %s: %d poses, %.2f m" % [gait,direction,cells.size(),creature.global_position.distance_to(home)])

## CONTACT_FRAMES consecutive game frames of a led walk to the east at a
## fixed view.
func _contact(creature: CharacterBody3D) -> void:
	var home := creature.global_position
	var frame := Vector2i(int(creature.data.frame_size[0]),int(creature.data.frame_size[1]))*int(TEXEL_PX)
	for gait: String in CONTACT_GAITS:
		await _reset(creature,home,"east")
		creature.walker.lead(_way("east"),gait)
		await _frames(CONTACT_FIRST)
		look_at_point = creature.global_position
		var anchor := look_at_point
		var reach := int(creature.walker.speed_of(gait)*CONTACT_FRAMES/float(FPS)/float(creature.data.pixel_size)*TEXEL_PX)
		var cell := Vector2i(frame.x+reach,frame.y)
		var sheet := Image.create(cell.x*CONTACT_COLUMNS,cell.y*ceili(float(CONTACT_FRAMES)/CONTACT_COLUMNS),false,Image.FORMAT_RGBA8)
		await _frame()
		for index in range(CONTACT_FRAMES):
			await _frame()
			var shot := root.get_texture().get_image()
			var feet := _pixel(anchor,shot)
			sheet.blit_rect(shot,Rect2i(feet-Vector2i(frame.x/2,int(frame.y*CONTACT_GROUND_SHARE)),cell),Vector2i(index%CONTACT_COLUMNS,index/CONTACT_COLUMNS)*cell)
		sheet.save_png("%s/contact_%s.png" % [directory,gait])
		print("contact %s" % gait)

## Leads the creature through its gaits and prints each clip its walk shows.
func _scenario(creature: CharacterBody3D) -> void:
	var home := creature.global_position
	var steps := [["walk east",_way("east"),"walk",120],["curve to south-east",_way("south-east"),"walk",90],
		["into the trot",_way("south-east"),"trot",60],["into the sprint",_way("south-east"),"sprint",60],
		["back to the trot",_way("south-east"),"trot",60],["reverse to the north-west",_way("north-west"),"trot",150],
		["flee north",_way("north"),"flee",120],["stand",Vector3.ZERO,"",60],["look south",Vector3.ZERO,"",90,_way("south")],
		["look east",Vector3.ZERO,"",60,_way("east")]]
	await _reset(creature,home,"east")
	var shown := ""
	for step: Array in steps:
		print("-- %s" % step[0])
		creature.walker.lead(step[1],step[2],step[4] if step.size()>4 else Vector3.ZERO)
		var from: Vector3 = creature.global_position
		var ticks := Engine.get_physics_frames()
		for i in range(int(step[3])):
			await _frame()
			var walker: GaitWalker = creature.walker
			var key := "%s %s" % [walker.clip if not walker.resting() else "(rest: "+str(creature.shown_clip)+")",walker.facing]
			if key!=shown: print("   %s" % key)
			shown = key
		print("   moved %.2f m in %.2f s" % [creature.global_position.distance_to(from),float(Engine.get_physics_frames()-ticks)/Engine.physics_ticks_per_second])
