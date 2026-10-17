extends SceneTree
## Tunnel review tool (A4.8 tunnels, package 1: the hollow layer; not a
## test): the real game with test hollows dug by direct intents, for the
## user's review of the look (floor, walls, ceiling, the mouth cut square).
##   --stage=cave     cave_before, cave_mouth (a corridor into a hall's wall,
##                    seen in the cave view), cave_cross (a second corridor
##                    across it); "_lit": the same under a plain review lamp
##   --stage=surface  surface_before, surface_mouth (a corridor into a
##                    cliff), surface_cut (the same with everything more than
##                    CUT_METRES over its floor hidden, as the tunnel view of
##                    package 2 will), surface_shaft, surface_shaft_cut (dug
##                    down onto it from above: the break-through), surface_pit
##                    (a plain dug pit: its freed walls follow the same rule)
##   --stage=surface_walk, --stage=cave_walk  (package 2: bodies, view and
##                    light) the figure walks into a long corridor: walk_0
##                    before the mouth, then walk_<columns in>, drawn with
##                    the game's own tunnel view and light (no cut, no lamp)
##   --stage=dig, --stage=cave_dig  (package 3: the tool Graben, driven by
##                    the real pointer) dig_aim (the crystal on the wall),
##                    dig_drag (a corridor's preview, sloping down), dig_done,
##                    dig_chamber (a closed loop's preview), dig_chamber_done;
##                    "_lit": the same under the plain review lamp
## Usage: Godot --path game --script res://tests/capture_tunnels.gd -- --stage=<stage> [--biome=<biome>]
## Writes artifacts/tunnels/<shot>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const VIEWPORT := Vector2i(1280,800)
const SETTLE_FRAMES := 40
const SETTLE_LIMIT := 600
const NOON := 720
const SEARCH_RINGS := 6
const VISIT_LIFT := 0.2
const VISIT_SECONDS := 60
const DIRS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## The corridor: columns wide and long, the player's stand-off before the
## wall (columns), a wall's least height over the floor (steps).
const WIDTH := 3
const LENGTH := 12
const STAND := 4
const WALL_STEPS := 12
## How far to each side of a wall rift (columns) a cliff is looked for.
const SIDE_FROM := 6
const SIDE_TO := 40
## The crossing corridor starts this far in; the shaft is dug this far in.
const CROSS_AT := 6
const SHAFT_AT := 8
## The dug pit: columns across, steps deep, columns before the player.
const PIT_COLUMNS := 8
const PIT_STEPS := 10
const PIT_AWAY := 3
## What the surface shots hide above the corridor's floor (m).
const CUT_METRES := 1.5
## The walk: the corridor's length (columns, dug in two strokes) and how
## far in (columns; negative: before the mouth) each shot is taken.
const WALK_LENGTH := 24
const WALK_STOPS := [-4,1,4,8,14,22]
const ACTOR := "local"
## Standing props this near (m) the mouth are hidden: the view stays free.
const CLEAR := 9.0
## The camera's size for the shots (closer than the game's default).
const ZOOM := 11.0
## The review light of the "_lit" shots (no game light: the tunnel's own
## light is package 2): how far in (columns), its height over the floor (m),
## range (m) and energy.
const LIGHT_AT := 5
const LIGHT_LIFT := 1.4
const LIGHT_RANGE := 9.0
const LIGHT_ENERGY := 1.6
## Graben's shots: the aim's height on the wall (m), the corridor's length
## and the chamber's side (columns), the chamber's offset beside the first
## corridor (columns), frames the pointer is held for.
const DIG_AIM_LIFT := 1.2
const DIG_LENGTH := 10
const DIG_CHAMBER := 6
const DIG_CHAMBER_AWAY := 9
const DIG_POINT_FRAMES := 40
## Graben's shots: the figure stands DIG_ASIDE columns to one side of the
## first wall, the corridor and the chamber start DIG_CORRIDOR_AWAY and
## DIG_CHAMBER_AWAY columns to the other.
const DIG_ASIDE := 6
const DIG_CORRIDOR_AWAY := 5

var app: Node
var world: GeneratedWorld
var directory := ""
var serial := 0
## World y of the cut the next shots are drawn with; none while INF.
var cut := INF
## Put before every shot's name.
var prefix := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage := "cave"
	var biome := "grass"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): stage = argument.trim_prefix("--stage=")
		elif argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/tunnels")
	DirAccess.make_dir_recursive_absolute(directory)
	RenderingServer.frame_pre_draw.connect(_apply_cut)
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
	app.zoom_target = ZOOM
	_hide_ui()
	world = app.world_root
	var mount := TerrainRifts.WALL if stage.begins_with("surface") else TerrainRifts.GROUND
	var rift := {}
	for tier in range(CaveLayout.TIER_COUNT):
		rift = _find(world.runtime.generator,app.player.position,tier,mount)
		if not rift.is_empty(): break
	if rift.is_empty():
		push_error("No rift found")
		quit(1)
		return
	prefix = stage+"_" if stage.ends_with("_walk") or stage=="cave_dig" else ""
	if stage=="surface": await _surface(rift)
	elif stage=="surface_walk":
		var cliff := await _cliff(rift,WALK_LENGTH-1)
		if not cliff.is_empty(): await _walk(cliff.wall,cliff.dir,cliff.level)
	elif stage=="cave_walk":
		var hall := await _hall(rift)
		if not hall.is_empty(): await _walk(hall.wall,hall.dir,hall.level)
	elif stage=="dig":
		var face := await _cliff(rift,LENGTH-1)
		if not face.is_empty(): await _dig_shots(face.wall,face.dir,face.level)
	elif stage=="cave_dig":
		var room := await _hall(rift)
		if not room.is_empty(): await _dig_shots(room.wall,room.dir,room.level)
	else: await _cave(rift)
	quit(0)

func _apply_cut() -> void:
	if cut!=INF: CutawayGlobals.put(CutawayGlobals.CAVE_CUT,cut)

## A corridor into the wall of the cave's first hall, then one across it.
func _cave(rift: Dictionary) -> void:
	var hall := await _hall(rift)
	if hall.is_empty(): return
	var wall: Vector2i = hall.wall
	var dir: Vector2i = hall.dir
	var level: int = hall.level
	await _stand(wall-dir*STAND,level)
	await _shoot("cave_before")
	await _dig(_cells(wall,dir,WIDTH,LENGTH,level))
	await _shoot("cave_mouth")
	var lamp := _light(wall+dir*LIGHT_AT,level)
	await _shoot("cave_mouth_lit")
	lamp.hide()
	var across := Vector2i(-dir.y,dir.x)
	await _dig(_cells(wall+dir*CROSS_AT-across*(LENGTH/2),across,WIDTH,LENGTH,level))
	await _shoot("cave_cross")
	lamp.show()
	await _shoot("cave_cross_lit")

## Enters the rift's cave: {wall, dir, level} of its first hall's far wall,
## {} when the cave did not open.
func _hall(rift: Dictionary) -> Dictionary:
	var origin: Vector3 = rift.origin
	var side := CardinalFacing.screen_to_world(Vector2.LEFT)*2.2
	await _visit(Vector2(origin.x+side.x,origin.z+side.z),roundi(origin.y/STEP))
	var spaces: WorldSpaces = app.spaces
	if not spaces.enter(rift):
		push_error("The rift did not open")
		return {}
	while spaces._state!=WorldSpaces.OPENING: await process_frame
	while spaces.busy(): await process_frame
	app.player.controls_enabled = false
	app.zoom_target = ZOOM
	_hide_ui()
	world = app.world_root
	_free_edits()
	var layout: CaveLayout = world.cave
	var room: Dictionary = layout.rooms[0]
	var centre := TerrainEdits.column_at((room.centre as Vector2).x,(room.centre as Vector2).y)
	var level := int(room.level)
	var heading := _far_wall(centre,level)
	var dir: Vector2i = heading.dir
	var wall: Vector2i = centre+dir*int(heading.steps)
	print("wall ",wall," dir ",dir," level ",level)
	return {"wall":wall,"dir":dir,"level":level}

## The figure walks into a corridor dug at `wall` along `dir`: the game's
## own tunnel view and light.
func _walk(wall: Vector2i, dir: Vector2i, level: int) -> void:
	await _stand(wall-dir*STAND,level)
	level = world.authority.height(wall-dir*STAND)
	_clear((Vector2(wall-dir*STAND)+Vector2(0.5,0.5))*COLUMN)
	# The mouth opens where the ground first rises over the figure's floor.
	for back in range(STAND):
		if world.authority.height(wall-dir)>level: wall -= dir
	await _dig(_cells(wall,dir,WIDTH,WALK_LENGTH/2,level))
	await _stand(wall+dir*(WALK_LENGTH/2-2),level)
	await _dig(_cells(wall+dir*(WALK_LENGTH/2),dir,WIDTH,WALK_LENGTH-WALK_LENGTH/2,level))
	for stop: int in WALK_STOPS:
		await _stand(wall+dir*stop,level)
		await _shoot("walk_%d" % (stop-WALK_STOPS[0]))
		print("stop ",stop," in a hollow ",world.ground.roofed(app.player.position)," dark ",world.structure_view.depth_view.tunnel_dark)

## A corridor into the cliff beside a wall rift, then a shaft dug down onto it.
func _surface(rift: Dictionary) -> void:
	var cliff := await _cliff(rift,LENGTH-1)
	if cliff.is_empty(): return
	var wall: Vector2i = cliff.wall
	var dir: Vector2i = cliff.dir
	var level: int = cliff.level
	await _surface_shots(wall,dir,level)

## The cliff beside a wall rift that stands high for `deep` columns in (else
## for its mouth): {wall, dir, level}, {} without one.
func _cliff(rift: Dictionary, deep_first: int) -> Dictionary:
	_free_edits()
	var origin: Vector3 = rift.origin
	var normal: Vector3 = rift.normal
	var dir := Vector2i(-signi(roundi(normal.x)),0) if absf(normal.x)>=absf(normal.z) else Vector2i(0,-signi(roundi(normal.z)))
	var across := Vector2i(-dir.y,dir.x)
	var base := TerrainEdits.column_at(origin.x+normal.x*2.0,origin.z+normal.z*2.0)
	await _visit((Vector2(base)+Vector2(0.5,0.5))*COLUMN,roundi((origin.y-TerrainRifts.WALL_HEIGHT)/STEP))
	var level := world.authority.height(base)
	var wall := base
	# Beside the rift, where the cliff stands high for the corridor's whole length.
	# The whole corridor under a roof if such a place is near, else its mouth.
	for deep: int in [deep_first,2]:
		for reach in range(SIDE_FROM,SIDE_TO):
			for side: int in [reach,-reach]:
				var from: Vector2i = base+across*side
				var found := _wall_from(from,dir,world.authority.height(from))
				if wall!=base or absi(world.authority.height(from)-level)>2: continue
				if found!=from and (found-from).length()<12 and world.authority.height(found+dir*deep)>=level+WALL_STEPS: wall = found
	if wall==base:
		push_error("No cliff beside the rift")
		return {}
	return {"wall":wall,"dir":dir,"level":level}

func _surface_shots(wall: Vector2i, dir: Vector2i, level: int) -> void:
	var across := Vector2i(-dir.y,dir.x)
	await _stand(wall-dir*STAND,level)
	level = world.authority.height(wall-dir*STAND)
	_clear((Vector2(wall-dir*STAND)+Vector2(0.5,0.5))*COLUMN)
	print("cliff ",wall," dir ",dir," level ",level," top ",world.authority.height(wall+dir*2))
	await _shoot("surface_before")
	await _dig(_cells(wall,dir,WIDTH,LENGTH,level))
	await _shoot("surface_mouth")
	cut = float(level)*STEP+CUT_METRES
	await _shoot("surface_cut")
	var lamp := _light(wall+dir*LIGHT_AT,level)
	await _shoot("surface_cut_lit")
	lamp.hide()
	cut = INF
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	var shaft := []
	for column: Vector2i in _cells(wall+dir*SHAFT_AT,dir,WIDTH,WIDTH,level): shaft.append([column.x,column.y,level+TerrainHollows.HEIGHT])
	serial += 1
	var sunk: Dictionary = world.submit_edit({"intent_id":"tunnel:%d" % serial,"actor":ACTOR,"op":"set","center":[shaft[0][0],shaft[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":shaft,"fit":"cut"})
	print("shaft ",sunk.ok," ",sunk.reason," broke through ",(sunk.hollowed as Array).size())
	await _settle()
	await _shoot("surface_shaft")
	cut = float(level)*STEP+CUT_METRES
	await _shoot("surface_shaft_cut")
	lamp.show()
	await _shoot("surface_shaft_cut_lit")
	lamp.hide()
	cut = INF
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	# A plain dug pit before the cliff: its freed walls follow the same rule.
	var pit := []
	var corner := wall-dir*(STAND+PIT_AWAY)-across*(PIT_COLUMNS/2)
	for along in range(PIT_COLUMNS):
		for side in range(PIT_COLUMNS):
			var column: Vector2i = corner-dir*along+across*side
			pit.append([column.x,column.y,world.authority.height(column)-PIT_STEPS])
	serial += 1
	var dug: Dictionary = world.submit_edit({"intent_id":"tunnel:%d" % serial,"actor":ACTOR,"op":"set","center":[pit[0][0],pit[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":pit,"fit":"cut"})
	print("pit ",dug.ok," ",dug.reason)
	await _settle()
	await _shoot("surface_pit")
	cut = INF
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)

## Hides the standing props round `centre` (trees before the mouth).
func _clear(centre: Vector2) -> void:
	for nodes: Array in world.prop_field._touch_cells.values():
		for node: Variant in nodes:
			if is_instance_valid(node) and Vector2((node as Node3D).position.x,(node as Node3D).position.z).distance_to(centre)<CLEAR: (node as Node3D).hide()

## A plain white lamp inside the corridor, for the review only.
func _light(column: Vector2i, level: int) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.omni_range = LIGHT_RANGE
	lamp.light_energy = LIGHT_ENERGY
	lamp.position = Vector3((column.x+0.5)*COLUMN,float(level)*STEP+LIGHT_LIFT,(column.y+0.5)*COLUMN)
	world.add_child(lamp)
	return lamp

func _hide_ui() -> void:
	for node: Variant in [app.hud,app.tool_hud,app.wheel_hud,app.tool]:
		if node==null: continue
		node.hide()
		if node.get_parent() is CanvasLayer: (node.get_parent() as CanvasLayer).hide()
	if app.mobs!=null: app.mobs.visible = false

## Review edits cost nothing.
func _free_edits() -> void:
	world.authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, _matter: Dictionary) -> String: return ""

## The nearest wall of the room round `centre` that faces the view:
## {dir, steps}.
func _far_wall(centre: Vector2i, level: int) -> Dictionary:
	var up3 := CardinalFacing.screen_to_world(Vector2.UP)
	var up := Vector2(up3.x,up3.z).normalized()
	var best := {"dir":DIRS[0],"steps":1000}
	for dir: Vector2i in DIRS:
		if Vector2(dir).dot(up)<0.2: continue
		for steps in range(1,80):
			if world.authority.height(centre+dir*steps)>=level+WALL_STEPS:
				if steps<int(best.steps): best = {"dir":dir,"steps":steps}
				break
	return best

## The first column of rock along `dir` from `from`.
func _wall_from(from: Vector2i, dir: Vector2i, level: int) -> Vector2i:
	for steps in range(0,80):
		if world.authority.height(from+dir*steps)>=level+WALL_STEPS: return from+dir*steps
	return from

## A corridor's columns, each with its floor step.
func _cells(start: Vector2i, dir: Vector2i, width: int, length: int, level: int) -> Dictionary:
	var across := Vector2i(-dir.y,dir.x)
	var cells := {}
	for along in range(length):
		for side in range(-(width/2),-(width/2)+width): cells[start+dir*along+across*side] = level
	return cells

## Digs the hollows by one direct intent, from where the player stands.
func _dig(cells: Dictionary) -> void:
	var targets := []
	for column: Vector2i in cells: targets.append([column.x,column.y,int(cells[column])])
	serial += 1
	var result: Dictionary = world.submit_edit({"intent_id":"tunnel:%d" % serial,"actor":ACTOR,"op":TerrainHollowOps.OP,"center":[targets[0][0],targets[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":targets})
	print("hollow ",result.ok," ",result.reason," columns ",(result.hollowed as Array).size()," squared ",(result.changed as Array).size())
	await _settle()

func _settle() -> void:
	for i in range(SETTLE_LIMIT):
		await process_frame
		if world.edits_settled() and world.jobs_idle(): break

func _find(generator: TerracedWorldGenerator, around: Vector3, tier: int, mount: String) -> Dictionary:
	var rifts := generator.rift_sites()
	var metres := generator.cell_metres()
	var home := rifts.region_of(floori(around.x/metres),floori(around.z/metres))
	var best := {}
	var nearest := INF
	for dy in range(-SEARCH_RINGS,SEARCH_RINGS+1):
		for dx in range(-SEARCH_RINGS,SEARCH_RINGS+1):
			var rift := rifts.site(generator,home+Vector2i(dx,dy))
			if int(rift.kind)==TerrainRifts.NONE or int(rift.tier)!=tier or rift.mount!=mount: continue
			var distance := (rift.centre as Vector2).distance_to(Vector2(around.x,around.z))
			if distance<nearest:
				nearest = distance
				best = rift
	return best

func _stand(column: Vector2i, level: int) -> void:
	await _visit((Vector2(column)+Vector2(0.5,0.5))*COLUMN,level)

## Sets the player onto a floor and waits for the ground round them.
func _visit(centre: Vector2, level: int) -> void:
	var target := Vector3(centre.x,float(level)*STEP+VISIT_LIFT,centre.y)
	var space: GeneratedWorld = app.world_root
	var deadline := Time.get_ticks_msec()+VISIT_SECONDS*1000
	app.player.set_physics_process(false)
	while Time.get_ticks_msec()<deadline:
		app.player.position = target
		app.player.velocity = Vector3.ZERO
		# A teleport: the physics body comes along at once (performance.md
		# section 8, rule 10).
		if app.player.is_inside_tree(): ActorContact.hold_body(app.player)
		app.last_safe_position = target
		space.set_focus(target)
		await physics_frame
		if space.runtime.settled() and space.jobs_idle() and space.edits_settled(): break
	app.player.fall_watch.forget()
	app.player.set_physics_process(true)

## Graben through the tool itself: the pointer held on the wall's face, a
## corridor dragged toward a point DIG_LENGTH columns in with the slope one
## step down, then a closed loop for a chamber.
func _dig_shots(wall: Vector2i, dir: Vector2i, level: int) -> void:
	# The figure stands aside of the walls it aims at: the depth view hides a
	# band round it, and every work aims through what the view hides.
	var across := Vector2i(-dir.y,dir.x)
	var front := wall-dir*STAND
	var stand := front-across*DIG_ASIDE
	await _stand(stand,level)
	level = world.authority.height(stand)
	_clear((Vector2(stand)+Vector2(0.5,0.5))*COLUMN)
	wall = _wall_from(front+across*DIG_CORRIDOR_AWAY,dir,level)
	var tool: RiftTool = app.tool
	tool.show()
	tool.aimer.pointer = RiftToolAim.Pointer.HELD
	tool.set_action(ModeWheel.DIG)
	var face := (Vector2(wall)+Vector2(0.5,0.5)-Vector2(dir)*0.5)*COLUMN
	await _point(Vector3(face.x,float(level)*STEP+DIG_AIM_LIFT,face.y))
	print("dig aim ",tool.digger.aim.get("column")," floor ",tool.digger.aim.get("floor")," wall ",tool.digger.aim.get("wall"))
	await _shoot("dig_aim")
	tool._begin()
	tool.digger.adjust_slope(-1)
	await _point(_on_floor(wall+dir*DIG_LENGTH,level))
	print("dig plan ",tool.digger.plan().size()," columns, ",tool.digger.slope_text())
	await _shoot("dig_drag")
	var started := Time.get_ticks_usec()
	tool._end()
	print("dig result ",tool.last_result.get("ok")," ",tool.last_result.get("reason")," hollowed ",(tool.last_result.get("hollowed",[]) as Array).size(),
		" submit ",(Time.get_ticks_usec()-started)/1000.0," ms")
	await _settle()
	print("edit latency ",world.rebuilds.last_edit_latency_ms," ms")
	await _shoot("dig_done")
	var lamp := _light(wall+dir*LIGHT_AT,level)
	await _shoot("dig_done_lit")
	lamp.hide()
	# The chamber starts on the same cliff or hall wall, beside the corridor.
	var corner := _wall_from(front+across*DIG_CHAMBER_AWAY,dir,level)
	var side_face := (Vector2(corner)+Vector2(0.5,0.5)-Vector2(dir)*0.5)*COLUMN
	await _point(Vector3(side_face.x,float(level)*STEP+DIG_AIM_LIFT,side_face.y))
	print("chamber aim ",tool.digger.aim.get("column")," floor ",tool.digger.aim.get("floor")," wall ",tool.digger.aim.get("wall"))
	tool._begin()
	# The loop runs back toward the figure, in reach.
	var back := -across
	var loop: Array[Vector2i] = []
	for along in range(DIG_CHAMBER): loop.append(corner+dir*along)
	for side in range(1,DIG_CHAMBER): loop.append(corner+dir*(DIG_CHAMBER-1)+back*side)
	for along in range(DIG_CHAMBER-2,-1,-1): loop.append(corner+dir*along+back*(DIG_CHAMBER-1))
	for side in range(DIG_CHAMBER-2,0,-1): loop.append(corner+back*side)
	tool.path = loop
	await _point(_on_floor(loop[-1],int(tool.base_level)))
	print("chamber ",tool.digger.chamber()," ",tool.digger.plan().size()," columns")
	await _shoot("dig_chamber")
	tool._end()
	print("chamber result ",tool.last_result.get("ok")," ",tool.last_result.get("reason"))
	await _settle()
	await _shoot("dig_chamber_done")
	lamp.position = _on_floor(corner+dir*(DIG_CHAMBER/2)-across*(DIG_CHAMBER/2),level)+Vector3.UP*LIGHT_LIFT
	lamp.show()
	await _shoot("dig_chamber_done_lit")

## The middle of a column's floor at `level` (world metres).
static func _on_floor(column: Vector2i, level: int) -> Vector3:
	return Vector3((column.x+0.5)*COLUMN,float(level)*STEP,(column.y+0.5)*COLUMN)

## Holds the pointer over a world point and lets the tool aim.
func _point(at: Vector3) -> void:
	# The camera may still move: the point is held on the screen anew each frame.
	for i in range(DIG_POINT_FRAMES):
		(app.tool as RiftTool).aimer.held_at = app.camera.unproject_position(at)
		await process_frame

func _shoot(shot: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var file := "%s/%s%s.png" % [directory,prefix,shot]
	root.get_texture().get_image().save_png(file)
	print("Captured ",file," (player at ",app.player.position,")")
