extends SceneTree
## Tunnel mode mockups (A4.8 caves, question sheets for the user; a throwaway
## review tool, not a test): the real game with corridors drawn as ghosts or
## cut for real by free edits, so widths, slopes and previews are judged in
## the cave view and on the surface before the mode is built.
##   --stage=cave     preview_a|b|c|c_down (three ghost looks of one corridor),
##                    width_all, width_10|15|20 (real cuts 1.0, 1.5, 2.0 m wide)
##   --stage=slope    slope_<n> (a real cut falling or rising n steps per column)
##   --stage=surface  surface_before, surface_cut, surface_inside (an open cut
##                    into a cliff), surface_lid, surface_lid_inside (the same
##                    under a lid of plates)
## Usage: Godot --path game --script res://tests/capture_tunnel_mock.gd -- --stage=<stage> [--slope=<n>] [--biome=<biome>]
## Writes artifacts/tunnel-mockups/<shot>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const VIEWPORT := Vector2i(1280,800)
const SETTLE_FRAMES := 40
const NOON := 720
const SEARCH_RINGS := 6
const VISIT_LIFT := 0.2
const VISIT_SECONDS := 60
const DIRS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## The mock corridor: columns long, the player's stand-off before the wall
## (columns), standing height (m), a wall's least height over the floor (steps).
const LENGTH := 10
const STAND := 4
const HEADROOM := 2.0
const WALL_STEPS := 8
const GOLD := Color(0.88,0.78,0.51,0.95)
const TINT := Color(0.55,0.85,0.95)

var app: Node
var world: GeneratedWorld
var directory := ""
var serial := 0
var ghost: MeshInstance3D
var crystal: Node3D

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage := "cave"
	var slope := -1
	var biome := "grass"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): stage = argument.trim_prefix("--stage=")
		elif argument.begins_with("--slope="): slope = int(argument.trim_prefix("--slope="))
		elif argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/tunnel-mockups")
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
	_hide_ui()
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = 4000
	app.session.world.credit_matter("local",gains)
	world = app.world_root
	var mount := TerrainRifts.WALL if stage=="surface" else TerrainRifts.GROUND
	var rift := {}
	for tier in range(CaveLayout.TIER_COUNT):
		rift = _find(world.runtime.generator,app.player.position,tier,mount)
		if not rift.is_empty(): break
	if rift.is_empty():
		push_error("No rift found")
		quit(1)
		return
	var origin: Vector3 = rift.origin
	if stage=="surface":
		await _surface(rift)
		quit(0)
		return
	var side := CardinalFacing.screen_to_world(Vector2.LEFT)*2.2
	await _visit(Vector2(origin.x+side.x,origin.z+side.z),roundi(origin.y/STEP))
	var spaces: WorldSpaces = app.spaces
	if not spaces.enter(rift):
		push_error("The rift did not open")
		quit(1)
		return
	while spaces._state!=WorldSpaces.OPENING: await process_frame
	while spaces.busy(): await process_frame
	app.player.controls_enabled = false
	_hide_ui()
	world = app.world_root
	_free_edits()
	var layout: CaveLayout = world.cave
	var room: Dictionary = layout.rooms[0]
	var centre := TerrainEdits.column_at((room.centre as Vector2).x,(room.centre as Vector2).y)
	var level := int(room.level)
	var heading := _far_wall(centre,level)
	var wall: Vector2i = centre+heading.dir*int(heading.steps)
	var dir: Vector2i = heading.dir
	var across := Vector2i(-dir.y,dir.x)
	print("wall ",wall," dir ",dir," level ",level)
	await _stand(wall-dir*STAND,level)
	if stage=="slope":
		await _cut(_cells(wall,dir,3,LENGTH+4,level,slope))
		await _stand(wall+dir*5,level+slope*5)
		await _shoot("slope_%d" % slope)
		quit(0)
		return
	_make_ghost()
	for look: String in ["a","b","c"]:
		_draw(look,wall,dir,3,LENGTH,level,0)
		await _shoot("preview_"+look)
	_draw("c",wall,dir,3,LENGTH,level,-1)
	await _shoot("preview_c_down")
	ghost.hide()
	crystal.hide()
	var widths := {2:-8,3:0,4:8}
	var starts := {}
	for width: int in widths:
		starts[width] = _wall_from(centre+across*int(widths[width]),dir,level)
		await _cut(_cells((starts[width] as Vector2i)-dir*2,dir,width,LENGTH+2,level,0))
	await _shoot("width_all")
	for width: int in widths:
		var start: Vector2i = starts[width]
		await _stand(start+dir*4,level)
		await _shoot("width_%d" % (width*5))
	quit(0)

## An open cut into the cliff beside a wall rift, then the same under plates.
func _surface(rift: Dictionary) -> void:
	_free_edits()
	var origin: Vector3 = rift.origin
	var normal: Vector3 = rift.normal
	var dir := Vector2i(-signi(roundi(normal.x)),0) if absf(normal.x)>=absf(normal.z) else Vector2i(0,-signi(roundi(normal.z)))
	var across := Vector2i(-dir.y,dir.x)
	var base := TerrainEdits.column_at(origin.x+normal.x*2.0,origin.z+normal.z*2.0)
	await _visit((Vector2(base)+Vector2(0.5,0.5))*COLUMN,roundi((origin.y-TerrainRifts.WALL_HEIGHT)/STEP))
	var level := world.authority.height(base)
	var wall := base
	# Beside the rift, where the cliff stands high for the cut's whole length.
	for side: int in [6,-6,8,-8,10,-10,12,-12]:
		var from: Vector2i = base+across*side
		var found := _wall_from(from,dir,world.authority.height(from))
		if absi(world.authority.height(from)-level)>2: continue
		if found!=from and (found-from).length()<12 and world.authority.height(found+dir*6)>=level+WALL_STEPS:
			wall = found
			break
	if wall==base:
		push_error("No cliff beside the rift")
		return
	await _stand(wall-dir*STAND,level)
	level = world.authority.height(wall-dir*STAND)
	print("cliff ",wall," dir ",dir," level ",level," top ",world.authority.height(wall+dir*2))
	await _shoot("surface_before")
	var cells := _cells(wall,dir,3,LENGTH+4,level,0)
	var tops := {}
	for column: Vector2i in cells: tops[column] = world.authority.height(column)
	await _cut(cells)
	await _shoot("surface_cut")
	await _stand(wall+dir*5,level)
	await _shoot("surface_inside")
	var lid := []
	var bottom := level+roundi(HEADROOM/STEP)+2
	for column: Vector2i in cells:
		if int(tops[column])>=bottom+2: lid.append([column.x,column.y,bottom,mini(int(tops[column])-bottom,StructureLayer.MAX_THICKNESS)])
	serial += 1
	var built: Dictionary = world.submit_structure({"intent_id":"mock:%d" % serial,"actor":"local","op":"plates","base_revision":world.builds.revision(),
		"cells":lid,"material":"stone","style":"soft"})
	print("lid ",built.ok," ",built.reason," cells ",lid.size())
	await _settle()
	await _shoot("surface_lid_inside")
	await _stand(wall-dir*STAND,level)
	await _shoot("surface_lid")

func _hide_ui() -> void:
	for node: Variant in [app.hud,app.tool_hud,app.wheel_hud,app.tool]:
		if node==null: continue
		node.hide()
		if node.get_parent() is CanvasLayer: (node.get_parent() as CanvasLayer).hide()
	if app.mobs!=null: app.mobs.visible = false

## Mock edits cost nothing.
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

## A corridor's columns and floors: {column: floor step}.
func _cells(start: Vector2i, dir: Vector2i, width: int, length: int, level: int, slope: int) -> Dictionary:
	var across := Vector2i(-dir.y,dir.x)
	var cells := {}
	for along in range(length):
		for side in range(-(width/2),-(width/2)+width):
			cells[start+dir*along+across*side] = level+slope*maxi(0,along)
	return cells

func _cut(cells: Dictionary) -> void:
	var targets := []
	for column: Vector2i in cells:
		if world.authority.height(column)>int(cells[column]): targets.append([column.x,column.y,int(cells[column])])
	if targets.is_empty(): return
	serial += 1
	var result: Dictionary = world.submit_edit({"intent_id":"mock:%d" % serial,"actor":"local","op":"set","center":[targets[0][0],targets[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":targets,"fit":"cut"})
	print("cut ",result.ok," ",result.reason," columns ",targets.size())
	await _settle()

func _settle() -> void:
	for i in range(600):
		await process_frame
		if world.edits_settled() and world.jobs_idle(): break

func _make_ghost() -> void:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.no_depth_test = true
	ghost = MeshInstance3D.new()
	ghost.material_override = look
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ghost)
	crystal = RiftFx.make_focus(str(app.player.element))
	root.add_child(crystal)

## One corridor as a ghost. Look a: the cut body up to the rock's top (what
## Dissolve shows today); b: a body of standing height; c: the floor's track
## with a frame of standing height every metre.
func _draw(look: String, start: Vector2i, dir: Vector2i, width: int, length: int, level: int, slope: int) -> void:
	var cells := _cells(start,dir,width,length,level,slope)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: Vector2i in cells:
		var floor_y := float(cells[column])*STEP+0.03
		var low := Vector2(column)*COLUMN
		RiftToolPreview.quad(mesh,low,low+Vector2(COLUMN,COLUMN),floor_y,Color(TINT,0.36))
		var top := floor_y
		if look=="a": top = float(world.authority.height(column))*STEP+0.03
		elif look=="b": top = floor_y+HEADROOM
		for side: Array in RiftToolPreview.SIDES:
			var next: Vector2i = column+side[0]
			if cells.has(next) or world.authority.height(next)<=int(cells[column])+1: continue
			RiftToolPreview.edge(mesh,low,side,COLUMN,0.05,floor_y+0.005,GOLD)
			if look=="c": continue
			RiftToolPreview.edge(mesh,low,side,COLUMN,0.05,top+0.005,GOLD)
			RiftToolPreview.wall(mesh,low,side,COLUMN,floor_y,top,Color(TINT.darkened(0.25),0.3))
	var across := Vector2(-dir.y,dir.x)
	var from := -(width/2)
	var middle := (Vector2(start)+Vector2(0.5,0.5)+across*(float(from)+float(width-1)*0.5))*COLUMN
	var half := across*float(width)*COLUMN*0.5
	if look=="c":
		for along in range(0,length+1,2):
			var at := middle+Vector2(dir)*COLUMN*(float(along)-0.5)
			var y := float(level+slope*maxi(0,mini(along,length-1)))*STEP+0.03
			var left := Vector3(at.x-half.x,y,at.y-half.y)
			var right := Vector3(at.x+half.x,y,at.y+half.y)
			var lift := Vector3(0.0,HEADROOM,0.0)
			_bar(mesh,left,left+lift,0.05,GOLD)
			_bar(mesh,right,right+lift,0.05,GOLD)
			_bar(mesh,left+lift,right+lift,0.05,GOLD)
	var mouth := middle-Vector2(dir)*COLUMN*0.8
	var hand: Vector3 = app.player.global_position+Vector3(0.0,1.0,0.0)
	var focus := Vector3(mouth.x,float(level)*STEP+1.0,mouth.y)
	_bar(mesh,hand,focus,0.04,Color(TINT,0.8))
	mesh.surface_end()
	ghost.mesh = mesh
	ghost.show()
	crystal.global_position = focus
	crystal.show()

## A thin bar from `a` to `b` (two crossed strips).
func _bar(mesh: ImmediateMesh, a: Vector3, b: Vector3, thickness: float, colour: Color) -> void:
	var along := (b-a).normalized()
	var u := along.cross(Vector3.UP)
	if u.length()<0.01: u = Vector3.RIGHT
	u = u.normalized()*thickness*0.5
	var v := along.cross(u).normalized()*thickness*0.5
	for side: Vector3 in [u,v]:
		for point: Vector3 in [a-side,b-side,b+side,a-side,b+side,a+side]:
			mesh.surface_set_color(colour)
			mesh.surface_add_vertex(point)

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
		app.last_safe_position = target
		space.set_focus(target)
		await physics_frame
		if space.runtime.settled() and space.jobs_idle() and space.edits_settled(): break
	app.player.fall_watch.forget()
	app.player.set_physics_process(true)

func _shoot(shot: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var file := "%s/%s.png" % [directory,shot]
	root.get_texture().get_image().save_png(file)
	print("Captured ",file," (player at ",app.player.position,")")
