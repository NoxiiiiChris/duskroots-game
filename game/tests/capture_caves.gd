extends SceneTree
## Cave review (A4.8 caves, review tool, not a test): the real game, started
## in one biome; the player is taken to the nearest rift of a tier and
## steps through it and back.
##   rift_day, rift_night  the rift gate on the terrain
##   pull_1..6             the rift draws the figure in, pose by pose
##   sog_out_1..3          the Riss-Sog closing on the overworld
##   sog_in_1..3           the Riss-Sog opening the cave
##   throw_1..6            the cave's rift throws the figure out, pose by pose
##   cave_arrival          the arrival hall in the cave view, with the way back
##   cave_wide             the same from further out
##   cave_hall, cave_deep  the next hall and the cave's deepest room
##   back                  the overworld again after stepping back
## With --memory only the discovery look is shot, once per given strength
## (shares of CaveMemory.GLOW): the player has walked from the arrival toward
## the next hall and looks back at what the light has left.
##   memory_<n>
## With --finds only the cave's finds are shot (CaveFinds): the player
## stands beside one find of each ore and kind the cave holds.
##   find_<ore or kind>
## With --pieces the creatures stay in the picture and rift remnants and
## pixel particles stand round the rift at PIECE_RINGS, so the passage's
## shots show them going with the Riss-Sog (A4.8, user 2026-10-16).
## Usage: Godot --path game --script res://tests/capture_caves.gd -- [--tier=0|1|2] [--mount=ground|wall] [--biome=<biome>] [--tag=<name>] [--memory=1,2,4] [--finds] [--pieces]
## Writes artifacts/caves/<tag>_<shot>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const VIEWPORT := Vector2i(1280,800)
const SETTLE_FRAMES := 40
const NOON := 720
const NIGHT := 1380
## Regions searched round the player for the rift (rings).
const SEARCH_RINGS := 6
## The player stands this far (m) from the rift's centre, toward the camera's
## left; the wide shot's zoom.
const STAND := 2.2
const WIDE_ZOOM := 24.0
## Seconds into the Riss-Sog's closing and opening at which it is shot.
const SOG_SHOTS := [0.25,0.5,0.75]
## A visited room: the player is set this far over its floor (m) and the
## ground may take this long to stream in (s).
const VISIT_LIFT := 0.2
const VISIT_SECONDS := 60
## The discovery shots: the player stands this far (m) from the arrival.
const MEMORY_WALK := 13.0
## The find shots: the player stands this far (m) from the find, and the zoom.
const FIND_STAND := 1.6
const FIND_ZOOM := 9.0
## Looks at a find's place until its ground is there.
const FIND_VISITS := 20
## --pieces: remnants this far (m) from the rift, on the screen's left and
## right, and the particles' colours and preset, emitted every frame there.
const PIECE_RINGS: Array[float] = [4.0,8.0,12.0,16.0]
const PIECE_COLOURS: Array[Color] = [Color("f6e7b8"),Color("8fe07a")]
const PIECE_PARTICLES := "sparkle"
## Height (m) over the rift the ground under a piece is searched from.
const PIECE_RAY_LIFT := 40.0

var app: Node
var directory := ""
var tag := "cave"
## --pieces: the ground points round the rift where particles rise.
var piece_spots: Array[Vector3] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var tier := 0
	var mount := ""
	var memory := PackedFloat64Array()
	var biome := "grass"
	var finds := false
	var pieces := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--tier="): tier = int(argument.trim_prefix("--tier="))
		elif argument.begins_with("--mount="): mount = argument.trim_prefix("--mount=")
		elif argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
		elif argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument=="--finds": finds = true
		elif argument=="--pieces": pieces = true
		elif argument.begins_with("--memory="): memory = argument.trim_prefix("--memory=").split_floats(",")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/caves")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		quit(1)
		return
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	for node: Variant in [app.hud,app.tool_hud,app.tool]:
		if node!=null: node.hide()
	if app.mobs!=null and not pieces: app.mobs.visible = false
	var world: GeneratedWorld = app.world_root
	var rift := _find(world.runtime.generator,app.player.position,tier,mount)
	if rift.is_empty():
		push_error("No rift of tier %d (%s) within %d regions" % [tier,mount,SEARCH_RINGS])
		quit(1)
		return
	print("rift ",rift.id," tier ",rift.tier," ",rift.element," ",rift.mount," at ",rift.origin," size ",rift.size)
	var origin: Vector3 = rift.origin
	var foot := origin.y-(TerrainRifts.WALL_HEIGHT if rift.mount==TerrainRifts.WALL else 0.0)
	var side := CardinalFacing.screen_to_world(Vector2.LEFT)*STAND
	if rift.mount==TerrainRifts.WALL: side = (rift.normal as Vector3)*STAND
	# Set there in one piece: hopping over high ground ends in a deadly drop
	# where the rift lies low.
	await _visit({"centre":Vector2(origin.x+side.x,origin.z+side.z),"level":foot/CaveLayout.STEP})
	app.focus = app.player.position
	if pieces: _place_pieces(world,origin)
	var passage := memory.is_empty() and not finds
	if passage:
		await _shoot("rift_day")
		app.session.world.state.minute = NIGHT
		await _shoot("rift_night")
		app.session.world.state.minute = NOON
		for i in range(SETTLE_FRAMES): await process_frame
	var spaces: WorldSpaces = app.spaces
	if not spaces.enter(rift):
		push_error("The rift did not open")
		quit(1)
		return
	if passage:
		await _poses("pull",WorldSpaces.PULLING)
		await _sog("sog_out",WorldSpaces.CLOSING)
	while spaces._state!=WorldSpaces.OPENING: await process_frame
	if passage:
		await _sog("sog_in",WorldSpaces.OPENING)
		await _poses("throw",WorldSpaces.THROWING)
	while spaces.busy(): await process_frame
	app.player.controls_enabled = false
	if not memory.is_empty():
		await _remember(memory)
		quit(0)
		return
	if finds:
		await _finds()
		quit(0)
		return
	await _shoot("cave_arrival")
	var zoom: float = app.zoom_target
	app.zoom_target = WIDE_ZOOM
	await _shoot("cave_wide")
	app.zoom_target = zoom
	var layout: CaveLayout = (app.world_root as GeneratedWorld).cave
	if layout.rooms.size()>1:
		await _visit(layout.rooms[1])
		await _shoot("cave_hall")
	var deepest: Dictionary = layout.rooms[0]
	for room: Dictionary in layout.rooms:
		if int(room.level)<int(deepest.level): deepest = room
	if deepest!=layout.rooms[0] and deepest!=layout.rooms[mini(1,layout.rooms.size()-1)]:
		await _visit(deepest)
		await _shoot("cave_deep")
	await _visit(layout.rooms[0])
	spaces.leave()
	while spaces.busy(): await process_frame
	await _shoot("back")
	quit(0)

## The nearest rift of `tier` (and `mount`, "" any) round a position.
func _find(generator: TerracedWorldGenerator, around: Vector3, tier: int, mount: String) -> Dictionary:
	var rifts := generator.rift_sites()
	var metres := generator.cell_metres()
	var home := rifts.region_of(floori(around.x/metres),floori(around.z/metres))
	var best := {}
	var nearest := INF
	for dy in range(-SEARCH_RINGS,SEARCH_RINGS+1):
		for dx in range(-SEARCH_RINGS,SEARCH_RINGS+1):
			var rift := rifts.site(generator,home+Vector2i(dx,dy))
			if int(rift.kind)==TerrainRifts.NONE or int(rift.tier)!=tier or (not mount.is_empty() and rift.mount!=mount): continue
			var distance := (rift.centre as Vector2).distance_to(Vector2(around.x,around.z))
			if distance<nearest:
				nearest = distance
				best = rift
	return best

## The discovery look: the player walks from the arrival toward the next hall
## and is shot there at each strength.
func _remember(strengths: PackedFloat64Array) -> void:
	var layout: CaveLayout = (app.world_root as GeneratedWorld).cave
	var spaces: WorldSpaces = app.spaces
	var from: Vector2 = layout.rooms[0].centre
	var to: Vector2 = layout.rooms[mini(1,layout.rooms.size()-1)].centre
	# Along the straight line, as far as it stays on carved ground.
	var end := from
	for metre in range(int(MEMORY_WALK)+1):
		var point := from+(to-from).limit_length(float(metre))
		if layout.level(floori(point.x/CaveLayout.CELL),floori(point.y/CaveLayout.CELL))>=CaveLayout.ROCK_STEPS: continue
		spaces.memory.visit(point)
		end = point
	await _visit({"centre":end,"level":layout.level(floori(end.x/CaveLayout.CELL),floori(end.y/CaveLayout.CELL))})
	for node: Variant in [app.hud,app.tool_hud,app.wheel_hud,app.tool]:
		if node!=null: node.hide()
	for index in range(strengths.size()):
		CaveMemory.show(spaces.memory,strengths[index])
		await _shoot("memory_%d" % (index+1))

## One find of each ore and kind the cave holds, the player beside it.
func _finds() -> void:
	var world: GeneratedWorld = app.world_root
	var shot := {}
	app.zoom_target = FIND_ZOOM
	for node: Variant in [app.hud,app.tool_hud,app.wheel_hud,app.tool]:
		if node!=null: node.hide()
	for find: Dictionary in world.finds.finds:
		var label := str(find.ore) if str(find.kind)==CaveFinds.ORE else str(find.kind)
		if shot.has(label): continue
		shot[label] = true
		# Beside it on the screen where the floor allows, so the figure hides nothing.
		var out: Vector2 = find.normal
		for side: Vector2 in [Vector2.LEFT,Vector2.RIGHT]:
			var way := CardinalFacing.screen_to_world(side)
			var beside := Vector2(find.x,find.z)+Vector2(way.x,way.z).normalized()*FIND_STAND
			var cell := Vector2i(floori(beside.x/CaveLayout.CELL),floori(beside.y/CaveLayout.CELL))
			if world.cave.level(cell.x,cell.y)!=int(find.level): continue
			out = Vector2(way.x,way.z).normalized()
			break
		var stand := {"centre":Vector2(find.x,find.z)+out*FIND_STAND,"level":int(find.level)}
		await _visit(stand)
		# A far room's ground may only start to stream in after the first look.
		for attempt in range(FIND_VISITS):
			if not world.cell_at(app.player.position.x,app.player.position.z).is_empty(): break
			for frame in range(SETTLE_FRAMES): await physics_frame
			await _visit(stand)
		app.focus = Vector3(find.x,float(int(find.level))*CaveLayout.STEP,find.z)
		print("find ",find.key," units ",find.units," light ",find.light," storey ",find.storey)
		await _shoot("find_"+label)

## Sets the player onto a room's floor (no hops: a cave's rooms lie far
## below each other) and waits for the ground to stream in round them.
func _visit(room: Dictionary) -> void:
	var centre: Vector2 = room.centre
	var target := Vector3(centre.x,float(room.level)*CaveLayout.STEP+VISIT_LIFT,centre.y)
	var world: GeneratedWorld = app.world_root
	var deadline := Time.get_ticks_msec()+VISIT_SECONDS*1000
	app.player.set_physics_process(false)
	while Time.get_ticks_msec()<deadline:
		app.player.position = target
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = target
		world.set_focus(target)
		await physics_frame
		if world.runtime.settled() and world.jobs_idle() and world.edits_settled(): break
	app.player.fall_watch.forget()
	app.player.set_physics_process(true)

## Shoots the running Riss-Sog at SOG_SHOTS while the spaces are in `state`.
## --pieces: remnants round the rift on the screen's left and right.
func _place_pieces(world: GeneratedWorld, rift: Vector3) -> void:
	for side: Vector2 in [Vector2.LEFT,Vector2.RIGHT]:
		var way := CardinalFacing.screen_to_world(side)
		for index in range(PIECE_RINGS.size()):
			var at := rift+Vector3(way.x,0.0,way.z).normalized()*PIECE_RINGS[index]
			var hit := world.terrain_ray(at.x,at.z,RID(),rift.y+PIECE_RAY_LIFT)
			if hit.is_empty(): continue
			var remnant := RiftFx.make_remnant("cache",index+1,"earth")
			world.add_child(remnant)
			remnant.global_position = hit.position
			piece_spots.append(hit.position)

func _sog(shot: String, state: int) -> void:
	var started := Time.get_ticks_msec()
	for index in range(SOG_SHOTS.size()):
		while app.spaces._state==state and (Time.get_ticks_msec()-started)/1000.0<float(SOG_SHOTS[index]):
			for spot: Vector3 in piece_spots: app.particles.emit(PIECE_PARTICLES,spot,PIECE_COLOURS)
			await process_frame
		if app.spaces._state!=state: return
		await _save("%s_%d" % [shot,index+1])

## Shoots every pose of the figure's clip while the spaces are in `state`
## (nothing when the runtime lacks the clip: the state never comes).
func _poses(shot: String, state: int) -> void:
	while app.spaces.busy() and app.spaces._state<state: await process_frame
	var last := -1
	while app.spaces._state==state:
		var pose := int(app.player.visual.frame)
		if pose==last:
			await process_frame
			continue
		last = pose
		await _save("%s_%d" % [shot,pose+1])

func _shoot(shot: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await _save(shot)

func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "%s/%s_%s.png" % [directory,tag,shot]
	root.get_texture().get_image().save_png(file)
	print("Captured ",file," (player at ",app.player.position,")")
