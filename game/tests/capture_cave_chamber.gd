extends SceneTree
## Warden chamber review (A4.8 spawn sites, review tool, not a test): the
## real game, started on stone; the nearest rift is opened as a medium (or
## `--tier`) cave of `--element` and the player is set into the chamber
## (CaveChamber), beside its centre toward the camera.
##   chamber_heap   the pillars and the warden resting as a heap (held)
##   chamber_close  the same, closer
##   chamber_awake  the warden put together, a few seconds after waking
## With --lit an unshadowed review light hangs over the chamber (the cave is
## near black: the pillars' look reads in it; never part of the game).
## A boss hall (layout version 2, the blockout of the A4.8 boss rooms) is
## shot instead from its anteroom (seal), from inside the hall (inside) and
## zoomed out (wide) with the room's own cut, inside_dark without the review
## light, awake with the warden awake. A flame room's planned lava channel is
## marked on its cells (orange; a review marker until the channel becomes
## real lava). --rift=N opens the Nth nearest rift instead (another cave).
## Usage: Godot --path game --script res://tests/capture_cave_chamber.gd -- [--element=earth] [--tier=1|2] [--lit] [--rift=N] [--tag=<name>]
## Writes artifacts/caves/<tag>_<shot>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const VIEWPORT := Vector2i(1280,800)
const SETTLE_FRAMES := 40
const NOON := 720
const SEARCH_RINGS := 4
## The player stands this far from the chamber's centre toward the camera (m).
const STAND := 3.2
const CLOSE_ZOOM := 14.5
## Seconds the warden takes to put itself together before the last shot.
const AWAKE_SECONDS := 3.5
const VISIT_LIFT := 0.2
## The review light: its height over the chamber's floor (m), reach and energy.
const LIT_HEIGHT := 5.0
const LIT_RANGE := 16.0
const LIT_ENERGY := 2.5
const VISIT_SECONDS := 60
## A boss hall: the player stands INSIDE (m) past the seal for the inside
## shots; the wide shots take the farthest zoom; the review light reaches the
## whole hall; the lava marks lie this far over the floor (m).
const INSIDE := 3.0
const WIDE_ZOOM := 24.0
const ROOM_LIT_HEIGHT := 9.0
const ROOM_LIT_RANGE := 30.0
const LAVA_MARK_LIFT := 0.05
const LAVA_MARK := Color("ff6a1e")

var app: Node
var directory := ""
var tag := "chamber"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var element := "earth"
	var tier := 1
	var lit := false
	var nth := 0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--element="): element = argument.trim_prefix("--element=")
		elif argument.begins_with("--tier="): tier = clampi(int(argument.trim_prefix("--tier=")),1,2)
		elif argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument.begins_with("--rift="): nth = maxi(int(argument.trim_prefix("--rift=")),0)
		elif argument=="--lit": lit = true
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/caves")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not await CoverSpot.start_in(self,app,"stone"):
		push_error("The world did not get ready")
		quit(1)
		return
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	if app.tool!=null: app.tool.hide()
	var world: GeneratedWorld = app.world_root
	var rift := _nearest(world.runtime.generator,app.player.position,nth)
	if rift.is_empty():
		push_error("No rift within %d regions" % SEARCH_RINGS)
		quit(1)
		return
	var through := rift.duplicate()
	through.tier = tier
	through.element = element
	if not app.spaces.enter(through):
		push_error("The rift did not open")
		quit(1)
		return
	while app.spaces.busy(): await process_frame
	app.player.controls_enabled = false
	for layer: Node in app.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false
	var residents: Node = app.mobs.residents
	var chamber: Dictionary = residents.chamber if residents!=null else {}
	if chamber.is_empty():
		push_error("The cave has no chamber")
		quit(1)
		return
	print("cave ",through.id," tier ",tier," ",element," chamber room ",chamber.room," radius ",chamber.radius," pillars ",(chamber.pillars as Array).size())
	if chamber.has("props"):
		await _boss_room(residents,chamber,lit)
		quit(0)
		return
	var out := CardinalFacing.screen_to_world(Vector2.DOWN)
	var stand := (chamber.centre as Vector2)+Vector2(out.x,out.z).normalized()*STAND
	# The heap is held from its first frame on: the player beside it would wake it.
	var hold := func() -> void:
		if is_instance_valid(residents.warden): residents.warden.process_mode = Node.PROCESS_MODE_DISABLED
	await _visit(stand,int(chamber.level),hold)
	for i in range(SETTLE_FRAMES):
		hold.call()
		await physics_frame
	var warden: Node = residents.warden
	if lit:
		var lamp := OmniLight3D.new()
		lamp.omni_range = LIT_RANGE
		lamp.light_energy = LIT_ENERGY
		lamp.shadow_enabled = false
		lamp.position = Vector3((chamber.centre as Vector2).x,float(chamber.level)*CaveLayout.STEP+LIT_HEIGHT,(chamber.centre as Vector2).y)
		app.world_root.add_child(lamp)
	app.focus = Vector3((chamber.centre as Vector2).x,float(chamber.level)*CaveLayout.STEP,(chamber.centre as Vector2).y)
	await _shoot("chamber_heap")
	var zoom: float = app.zoom_target
	app.zoom_target = CLOSE_ZOOM
	await _shoot("chamber_close")
	app.zoom_target = zoom
	if is_instance_valid(warden):
		warden.process_mode = Node.PROCESS_MODE_INHERIT
		await create_timer(AWAKE_SECONDS).timeout
		if is_instance_valid(warden): warden.process_mode = Node.PROCESS_MODE_DISABLED
		await _shoot("chamber_awake")
	quit(0)

## A boss hall's blockout: from the anteroom, inside and wide, each with the
## room's cut in its three variants, dark once, the warden awake once.
func _boss_room(residents: Node, chamber: Dictionary, lit: bool) -> void:
	var layout: CaveLayout = app.world_root.cave
	var centre: Vector2 = chamber.centre
	var floor := float(chamber.level)*CaveLayout.STEP
	print("template ",chamber.template," props ",(chamber.props as Array).size()," lava cells ",(chamber.lava as Array).size()," seal ",chamber.seal)
	var hold := func() -> void:
		if is_instance_valid(residents.warden): residents.warden.process_mode = Node.PROCESS_MODE_DISABLED
	_mark_lava(chamber,floor)
	var lamp: OmniLight3D = null
	if lit:
		lamp = OmniLight3D.new()
		lamp.omni_range = ROOM_LIT_RANGE
		lamp.light_energy = LIT_ENERGY
		lamp.shadow_enabled = false
		lamp.position = Vector3(centre.x,floor+ROOM_LIT_HEIGHT,centre.y)
		app.world_root.add_child(lamp)
	var ante: Dictionary = layout.rooms[layout.ante]
	var hall_focus := Vector3(centre.x,floor,centre.y)
	var seal_focus := Vector3(centre.x,floor,centre.y).lerp(Vector3(layout.seal_centre.x,floor,layout.seal_centre.y),0.5)
	var zoom: float = app.zoom_target
	await _visit(ante.centre,int(chamber.level),hold)
	await _shot_at("seal",hold,seal_focus,zoom)
	await _visit(layout.seal_centre+layout.seal_inward*INSIDE,int(chamber.level),hold)
	await _shot_at("inside",hold,hall_focus,zoom)
	await _shot_at("wide",hold,hall_focus,WIDE_ZOOM)
	if lamp!=null:
		lamp.queue_free()
		_frame(hall_focus,zoom)
		await _shoot("inside_dark")
	var warden: Node = residents.warden
	if is_instance_valid(warden):
		warden.process_mode = Node.PROCESS_MODE_INHERIT
		await create_timer(AWAKE_SECONDS).timeout
		if is_instance_valid(warden): warden.process_mode = Node.PROCESS_MODE_DISABLED
		_frame(hall_focus,zoom)
		await _shoot("awake")
	app.set_process(true)

## Holds the app's camera on `focus` at `size` (the app would follow the
## player each frame).
func _frame(focus: Vector3, size: float) -> void:
	app.set_process(false)
	app.focus = focus
	app.camera.size = size
	app.place_camera()

## A shot from where the player stands once the view has settled, the camera
## held on `focus` at `size`.
func _shot_at(where: String, hold: Callable, focus: Vector3, size: float) -> void:
	for frame in range(SETTLE_FRAMES):
		hold.call()
		await physics_frame
	_frame(focus,size)
	await _shoot(where)

## Orange floor marks on a flame room's planned lava cells (review only).
func _mark_lava(chamber: Dictionary, floor: float) -> void:
	var colour := StandardMaterial3D.new()
	colour.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	colour.albedo_color = LAVA_MARK
	for cell: Vector2i in chamber.get("lava",[]):
		var mark := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE*CaveLayout.CELL
		plane.material = colour
		mark.mesh = plane
		var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
		mark.position = Vector3(middle.x,floor+LAVA_MARK_LIFT,middle.y)
		app.world_root.add_child(mark)

## The `nth` nearest rift of any tier round a position ({} without one).
func _nearest(generator: TerracedWorldGenerator, around: Vector3, nth: int = 0) -> Dictionary:
	var rifts := generator.rift_sites()
	var metres := generator.cell_metres()
	var home := rifts.region_of(floori(around.x/metres),floori(around.z/metres))
	var found: Array[Dictionary] = []
	for dy in range(-SEARCH_RINGS,SEARCH_RINGS+1):
		for dx in range(-SEARCH_RINGS,SEARCH_RINGS+1):
			var rift := rifts.site(generator,home+Vector2i(dx,dy))
			if int(rift.kind)!=TerrainRifts.NONE: found.append(rift)
	var at := Vector2(around.x,around.z)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.centre as Vector2).distance_to(at)<(b.centre as Vector2).distance_to(at))
	return found[nth] if nth<found.size() else {}

## Sets the player onto a floor (no hops) and waits for the ground round it.
func _visit(centre: Vector2, level: int, each: Callable = func() -> void: pass) -> void:
	var target := Vector3(centre.x,float(level)*CaveLayout.STEP+VISIT_LIFT,centre.y)
	var world: GeneratedWorld = app.world_root
	var deadline := Time.get_ticks_msec()+VISIT_SECONDS*1000
	app.player.set_physics_process(false)
	while Time.get_ticks_msec()<deadline:
		app.player.position = target
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = target
		world.set_focus(target)
		each.call()
		await physics_frame
		if world.runtime.settled() and world.jobs_idle() and world.edits_settled(): break
	app.player.fall_watch.forget()
	app.player.set_physics_process(true)

func _shoot(shot: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var file := "%s/%s_%s.png" % [directory,tag,shot]
	root.get_texture().get_image().save_png(file)
	print("Captured ",file)
