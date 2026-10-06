extends SceneTree
## Locomotion review captures of a creature that walks by its gaits (not a
## test; locomotion quality rule, user 2026-10-01/02): the real game on the
## small grass stage (AncientStage's world, without an Ancient), the creature
## led by script instead of its own mind. creature=rifthollow leads the
## player itself: the script holds its keys (PlayerLead), its physics moves
## it as in the game.
## Usage: Godot --path game --script res://tests/capture_gait_review.gd -- [mode] [creature=<id>] [--cover]
## The standing cover is hidden so the feet show on the bare ground; --cover
## keeps it (the feet in the grass, the trail).
##   strides   per gait and direction: out of the stance, the loop, a curve to
##             the left, the stop; one cell per pose. Each row of the sheet
##             keeps its view fixed on the ground, so a planted foot must stay
##             on the same pixels from cell to cell (default)
##   contact   consecutive game frames of a walk and a trot at a fixed view
##             (a mob's body steps on with each pose and stands still between)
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

## The player led like a creature's GaitWalker: `lead` holds the keys of the
## way (and the sprint for a run).
class PlayerLead extends RefCounted:
	const MOVES := {"move_left":Vector2.LEFT,"move_right":Vector2.RIGHT,"move_up":Vector2.UP,"move_down":Vector2.DOWN}
	const SPRINT := "sprint"
	var player: CharacterBody3D
	var stride: PlayerStride
	var runtime: Dictionary:
		get: return stride.runtime
	var clip: String:
		get: return stride.clip
	var pose: int:
		get: return stride.pose
	var facing: String:
		get: return stride.shown_facing
		set(value):
			player.facing = value
			stride.rest()

	func _init(led: CharacterBody3D) -> void:
		player = led
		stride = led.stride

	func resting() -> bool:
		return stride.phase==PlayerStride.Phase.REST

	func looping() -> bool:
		return stride.phase==PlayerStride.Phase.LOOP

	func speed_of(gait_name: String) -> float:
		return float(runtime.gaits[gait_name].speed_mps)

	func lead(way: Vector3, gait_name: String, _look: Vector3 = Vector3.ZERO) -> void:
		for action: String in MOVES: Input.action_release(action)
		Input.action_release(SPRINT)
		if way.is_zero_approx() or gait_name.is_empty(): return
		var screen := CardinalFacing.world_to_screen(way).normalized()
		for action: String in MOVES:
			var strength := screen.dot(MOVES[action])
			if strength>0.01: Input.action_press(action,strength)
		if gait_name=="run": Input.action_press(SPRINT)

## The player's scenario names a pose in which a standing foot moved this far (m).
const SLIDE_SHOWN_M := 0.01
## The player's states the grass stage can show (no water, no snow).
const PLAYER_ROLES := ["walk","run"]
const PLAYER := "rifthollow"

var app: Node
var kind := "moosling"
## What leads the creature (its GaitWalker, or a PlayerLead) and its motion data.
var walker: Variant
var data: Dictionary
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
	if kind==PLAYER:
		walker = PlayerLead.new(creature)
		data = creature.stride.data
		creature.controls_enabled = true
	else:
		walker = creature.walker
		data = creature.data
	root.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	var zoom: float = VIEWPORT.y*float(data.pixel_size)/TEXEL_PX
	app.zoom_target = zoom
	app.camera.size = zoom
	look_at_point = creature.global_position
	await _frames(SETTLE_FRAMES)
	match mode:
		"contact": await _contact(creature)
		"scenario":
			if kind==PLAYER: await _player_scenario(creature)
			else: await _scenario(creature)
		_: await _strides(creature)
	quit(0)

## The creature as the game builds it, standing at `at`, led by this script.
func _spawn(at: Vector3) -> CharacterBody3D:
	var hit: Dictionary = app.mobs.ground.call(at.x,at.z,at.y+2.0)
	var spot: Vector3 = hit.get("position",at)
	match kind:
		PLAYER:
			app.player.global_position = spot
			return app.player
		"moosling":
			var moosling := Moosling.new()
			app.world_root.add_child(moosling)
			moosling.global_position = spot
			moosling.configure(Entity.create("review@moosling","moosling",1,AncientRegistry.fragment_element("moosling"),"wild",40.0),app.player,app.mobs.ground,1)
			moosling.walker.lead(Vector3.ZERO,"")
			return moosling
		"fadenfuchs":
			var fox := Fadenfuchs.new()
			fox.configure(Entity.create("review@fadenfuchs","fadenfuchs",1,"frost","wild",40.0),app.player,app.mobs.ground,1)
			app.world_root.add_child(fox)
			fox.global_position = spot
			fox.walker.lead(Vector3.ZERO,"")
			return fox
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
	walker.lead(Vector3.ZERO,"")
	for i in range(FPS):
		if walker.resting(): break
		await _frame()
	creature.global_position = home
	if kind!=PLAYER: creature.contact.reset()
	walker.facing = direction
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
	var frame := Vector2i(int(data.frame_size[0]),int(data.frame_size[1]))*int(TEXEL_PX)
	for gait: String in walker.runtime.gaits:
		if kind==PLAYER and not gait in PLAYER_ROLES: continue
		var loop_poses: int = data.timing_ms[str(walker.runtime.gaits[gait].loop)].size()
		# A row's view covers what the creature travels in its cells.
		var reach := int(walker.speed_of(gait)*BEAT_S*STRIDE_COLUMNS/float(data.pixel_size)*TEXEL_PX)
		var cell := frame+Vector2i(reach,reach)+Vector2i(STRIDE_MARGIN,STRIDE_MARGIN)*2
		for direction: String in STRIDE_DIRECTIONS:
			await _reset(creature,home,direction)
			var left: String = OctantFacing.DIRECTIONS[posmod(OctantFacing.DIRECTIONS.find(direction)-1,OctantFacing.DIRECTIONS.size())]
			var cells: Array[Image] = []
			var shown := ""
			var loops := 0
			var curved := false
			var anchor := creature.global_position
			walker.lead(_way(direction),gait)
			var waited := 0
			while cells.size()<STRIDE_MAX_CELLS and waited<STRIDE_MAX_FRAMES:
				waited += 1
				await _frame()
				if walker.resting() and not cells.is_empty(): break
				var key := "%s/%d/%s" % [walker.clip,walker.pose,walker.facing]
				if key==shown or walker.resting(): continue
				shown = key
				if walker.looping(): loops += 1
				# The script: two cycles, a curve to the left, two more, the stop.
				if not curved and loops>=STRIDE_CYCLES*loop_poses:
					curved = true
					loops = 0
					walker.lead(_way(left),gait)
				elif curved and loops>=STRIDE_CYCLES*loop_poses: walker.lead(Vector3.ZERO,"")
				# A new row keeps its view where the creature stands at its start
				# (one frame more: the frame at hand was drawn with the row before's view).
				if cells.size()%STRIDE_COLUMNS==0:
					anchor = creature.global_position
					look_at_point = anchor
					await _frame()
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
	var frame := Vector2i(int(data.frame_size[0]),int(data.frame_size[1]))*int(TEXEL_PX)
	for gait: String in CONTACT_GAITS:
		if not walker.runtime.gaits.has(gait): continue
		await _reset(creature,home,"east")
		walker.lead(_way("east"),gait)
		await _frames(CONTACT_FIRST)
		look_at_point = creature.global_position
		var anchor := look_at_point
		var reach := int(walker.speed_of(gait)*CONTACT_FRAMES/float(FPS)/float(data.pixel_size)*TEXEL_PX)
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
		walker.lead(step[1],step[2],step[4] if step.size()>4 else Vector3.ZERO)
		var from: Vector3 = creature.global_position
		var ticks := Engine.get_physics_frames()
		for i in range(int(step[3])):
			await _frame()
			var key := "%s %s" % [walker.clip if not walker.resting() else "(rest: "+str(creature.shown_clip)+")",walker.facing]
			if key!=shown: print("   %s" % key)
			shown = key
		print("   moved %.2f m in %.2f s" % [creature.global_position.distance_to(from),float(Engine.get_physics_frames()-ticks)/Engine.physics_ticks_per_second])

## Leads the player through its gaits (walk and run), turns by an octant out
## of a strike and between two, the gait changes, a reversal, stops and turns
## on the spot, and prints every pose its stride shows: how long it was
## shown, how far the body moved meanwhile and whether a foot that stands in
## two poses in a row moved on the ground (the slide).
func _player_scenario(player: CharacterBody3D) -> void:
	var home := player.global_position
	var steps := [["walk east",_way("east"),"walk",70],["turn to south-east",_way("south-east"),"walk",50],
		["turn to east",_way("east"),"walk",30],["turn to north-east",_way("north-east"),"walk",40],
		["into the run",_way("north-east"),"run",60],["turn to east running",_way("east"),"run",40],
		["back to the walk",_way("east"),"walk",50],["reverse to the west",_way("west"),"walk",70],
		["stand",Vector3.ZERO,"",40],["set out south (a turn on the spot first)",_way("south"),"walk",60],
		["stand",Vector3.ZERO,"",40],["run north",_way("north"),"run",60],
		["run on to the south (the skid turn)",_way("south"),"run",60],["stand (the skid)",Vector3.ZERO,"",50]]
	await _reset(player,home,"east")
	var shown := ""
	var since := Engine.get_physics_frames()
	var at := player.global_position
	var planted := float(walker.runtime.foot_planted_m)
	var feet: Array[Vector3] = []
	for step: Array in steps:
		print("-- %s" % step[0])
		walker.lead(step[1],step[2])
		var slid := 0.0
		for i in range(int(step[3])):
			await physics_frame
			var key := "%s %d %s" % [walker.clip if not walker.resting() else "(rest)",walker.pose,walker.facing]
			if key==shown: continue
			var now := Engine.get_physics_frames()
			var spots: Array[Vector3] = player.stride.foot_spots()
			var moved := 0.0
			for foot in range(mini(feet.size(),spots.size())):
				if absf(feet[foot].y)<=planted and absf(spots[foot].y)<=planted:
					moved = maxf(moved,Vector2(spots[foot].x-feet[foot].x,spots[foot].z-feet[foot].z).length())
			print("   %-28s after %3d ms, %.3f m%s" % [key,int((now-since)*1000.0/Engine.physics_ticks_per_second),player.global_position.distance_to(at),
				"" if moved<SLIDE_SHOWN_M else "   (a standing foot moved %.0f mm)" % (moved*1000.0)])
			slid = maxf(slid,moved)
			feet = spots
			shown = key
			since = now
			at = player.global_position
		print("   a standing foot moved at most %.0f mm" % (slid*1000.0))
	walker.lead(Vector3.ZERO,"")
