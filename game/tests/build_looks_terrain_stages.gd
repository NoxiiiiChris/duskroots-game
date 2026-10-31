extends RefCounted
## The rift tool on natural ground in the build look review
## (capture_build_looks.gd, split out of it 2026-10-27 when the water stage
## came; a review tool, not a test): the wall stage and the water stage
## (A4.8 part 8 package 8). Shares the capture's figure, aim and shot helpers.

## The wall stage: the least height of the natural wall (steps: a railed
## cliff, TerrainContourWalls.CLIFF_LEVELS), how far it is searched round the
## start and the figure's distance before and beside its foot (columns); the
## points tried from the foot back into its rock (half columns) until the aim
## meets its drawn face, and the camera's size for the wall's shots.
const WALL_MIN_STEPS := 6
const WALL_SEARCH := 120
const WALL_STAND := 3
const WALL_ASIDE := 3
const WALL_TRIES := 6
const WALL_ZOOM := 8.0
## The water stage: how far from the land the lake's edge is looked for
## (columns), how far into the water and to each side the deepest bed is
## looked for (twice that in, columns), where the figure stands (columns
## back from the shore, on dry land, and beside), how far into the aimed
## cell (cell widths) the pointer lies behind the glass block, and the zoom.
const WATER_SEARCH := 24
## How far inland from the shore the figure is first set down (m), and the
## field cells round the start searched for a lake's shore (rings of 2 m).
const WATER_LAND_M := 1.5
const SHORE_RINGS := 200
const WATER_INTO := 4
const WATER_STAND := 3
const WATER_ASIDE := 2
const WATER_GLASS_INTO := 0.3
const WATER_ZOOM := 8.0
## Frames the camera is given to reach a new zoom before the pointer is held
## on a point (the held screen point would drift over the world meanwhile).
const ZOOM_FRAMES := 120
## The sweep (user 2026-10-27: every position checked pixel by pixel): the
## crop's side round the aimed point (viewport px, saved at the window's
## full resolution), the frames waited on each point, the steps along a
## face (half columns each side), the heights tried up a wall (share of its
## height) and the depths tried into a top from its brink (share of a column).
const SWEEP_CROP := 160
const SWEEP_FRAMES := 12
const SWEEP_ALONG := 4
const SWEEP_HEIGHTS: Array[float] = [0.15,0.5,0.85]
const SWEEP_DEPTHS: Array[float] = [0.08,0.5,0.92]

## The capture (capture_build_looks.gd): its app, world and helpers.
var capture: SceneTree

func _init(owner: SceneTree) -> void:
	capture = owner

## A natural cliff wall near the start facing the camera (package 8, user
## 2026-10-27): the tool aimed into it with the crystal on the face and the
## cell projected on the drawn rock, placing (wall_place), under the
## Riss-Sog's raster closing round the aimed point (wall_sog), refused for
## want of stock (wall_refused: the only red), breaking under a held right
## click (wall_break), on its crown (wall_top) and on the ground before it
## (wall_floor).
func wall() -> void:
	var app: Node = capture.app
	var world: GeneratedWorld = capture.world
	capture._free_edits()
	var feet: Vector3 = app.player.position
	var up := _screen_dir(Vector2.UP)
	var foot := _cliff(TerrainEdits.column_at(feet.x,feet.z),up)
	if foot==capture.NOWHERE:
		push_error("No natural wall facing the camera near the start")
		return
	var floor := world.authority.height(foot)
	var crown := world.authority.height(foot+up)
	# The figure stands before the wall and off to the screen's right, so it
	# hides nothing it aims at.
	var right := _screen_dir(Vector2.RIGHT)
	var stand := foot-up*WALL_STAND+right*WALL_ASIDE
	await capture._stand(stand,world.authority.height(stand))
	capture._clear((Vector2(foot)+Vector2(0.5,0.5))*capture.COLUMN)
	await capture._settle()
	capture._show_tool()
	app.zoom_target = WALL_ZOOM
	var tool: RiftTool = app.tool
	tool.set_action(ModeWheel.BUILD)
	tool.set_material("stone")
	# The wall's drawn face: tried from the foot back into the rock, half
	# way up, until the tool's anchor is a side face.
	var face := Vector2.ZERO
	for back in range(WALL_TRIES):
		face = (Vector2(foot)+Vector2(0.5,0.5)+Vector2(up)*(0.5+float(back)*0.5))*float(capture.COLUMN)
		await capture._aim(Vector3(face.x,(float(floor)+float(crown-floor)*0.5)*capture.STEP,face.y))
		if tool.anchor!=null and tool.anchor.face==FaceAnchor.Face.SIDE: break
	await capture._shoot("wall_place")
	if tool.anchor!=null:
		var point := tool.anchor.point
		CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4(point.x,point.z,capture.SOG_REACH,WorldSpaces.SOG_BAND))
		await capture._shoot("wall_sog")
		CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	# The stock held nothing for one shot: the block is refused.
	var held: Callable = world.builds.amount_of
	world.builds.amount_of = func(_actor: String, _id: String) -> int: return 0
	await capture._shoot("wall_refused")
	world.builds.amount_of = held
	# The floor before the wall once before the break, the same points the
	# sweep reads after it.
	var floor_points: Array[Vector3] = []
	for depth: float in SWEEP_DEPTHS:
		var before := (Vector2(foot)+Vector2(0.5,0.5)+Vector2(up)*(0.5-depth))*float(capture.COLUMN)
		for at: Vector2 in _along(before,right): floor_points.append(Vector3(at.x,float(floor)*capture.STEP,at.y))
	await sweep("floor_pre",floor_points)
	await capture._aim(Vector3(face.x,(float(floor)+float(crown-floor)*0.5)*capture.STEP,face.y))
	tool.begin_break()
	await capture._shoot("wall_break")
	tool.end_break()
	await capture._aim(capture._on_floor(foot+up,crown))
	await capture._shoot("wall_top")
	await capture._aim(capture._on_floor(foot,floor))
	await capture._shoot("wall_floor")
	# The sweep: up the wall's face at SWEEP_HEIGHTS (the hole the break
	# left among them), over its crown from the brink in, over the floor
	# before it, and over two blocks before it (tops and the sides facing
	# the camera).
	var face_points: Array[Vector3] = []
	for share: float in SWEEP_HEIGHTS:
		for at: Vector2 in _along(face,right): face_points.append(Vector3(at.x,(float(floor)+float(crown-floor)*share)*capture.STEP,at.y))
	await sweep("face",face_points)
	var crown_points: Array[Vector3] = []
	for depth: float in SWEEP_DEPTHS:
		var brink := (Vector2(foot+up)+Vector2(0.5,0.5)+Vector2(up)*(depth-0.5))*float(capture.COLUMN)
		for at: Vector2 in _along(brink,right): crown_points.append(Vector3(at.x,float(crown)*capture.STEP,at.y))
	await sweep("crown",crown_points)
	await sweep("floor",floor_points)
	var low := foot-up*2-right*2
	var tall := low-right
	await capture._plates([[low.x,low.y,world.authority.height(low),capture.BLOCK]],"stone")
	await capture._plates([[tall.x,tall.y,world.authority.height(tall),capture.BLOCK],[tall.x,tall.y,world.authority.height(tall)+capture.BLOCK,capture.BLOCK]],"stone_brick")
	await capture._settle()
	var block_points: Array[Vector3] = []
	for cell: Array in [[low,1],[tall,2]]:
		var column: Vector2i = cell[0]
		var top: int = world.authority.height(column)+capture.BLOCK*int(cell[1])
		var middle := (Vector2(column)+Vector2(0.5,0.5))*float(capture.COLUMN)
		for depth: float in SWEEP_DEPTHS:
			var on_top := middle+Vector2(up)*(depth-0.5)*float(capture.COLUMN)
			block_points.append(Vector3(on_top.x,float(top)*capture.STEP,on_top.y))
		var side := middle-Vector2(up)*0.5*float(capture.COLUMN)
		for share: float in SWEEP_HEIGHTS:
			block_points.append(Vector3(side.x,(float(world.authority.height(column))+float(top-world.authority.height(column))*share)*capture.STEP,side.y))
	await sweep("blocks",block_points)

## The lake shore nearest the start (package 8, user 2026-10-27: under
## water a right click breaks the bed, Shift + right click scoops), the
## figure on the land aiming at the bed: water_bed (the bed's cell projected
## through the water), water_scoop (the water gathered, nothing edited),
## water_glass (a glass block standing in the water before the aimed cell,
## the pointer on the cell's far part behind it), water_break (a right click
## held on another bed cell: it digs on while the water is held back) and
## water_filled (let go: the water fills the hole). Ponds are no lake water
## (TerrainPools: a look of their own), so the stage looks for a lake.
func water() -> void:
	var app: Node = capture.app
	var world: GeneratedWorld = capture.world
	capture._free_edits()
	# The shots hide the mobs, they still attack: held still for this stage
	# (the figure took blows, fell and woke at the spawn).
	if app.mobs!=null: app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
	var shore_at: Variant = _lake_shore(world.runtime.generator,app.player.position)
	if shore_at==null:
		push_error("No lake shore near the start")
		return
	var inland: Vector2 = shore_at.inland
	var land: Vector2 = (shore_at.at as Vector2)+inland*WATER_LAND_M
	var land_column := TerrainEdits.column_at(land.x,land.y)
	await capture._stand(land_column,world.authority.height(land_column))
	print("lake shore ",shore_at," land ",land," player ",app.player.position)
	# Into the lake from the land: its shore is the last dry column.
	var up := Vector2i(-roundi(inland.x),-roundi(inland.y))
	var right := Vector2i(-up.y,up.x)
	var shore := TerrainEdits.column_at(land.x,land.y)
	var found := false
	for step in range(WATER_SEARCH):
		if _wet(world,shore+up):
			found = true
			break
		shore += up
	if not found:
		push_error("No water from the shore's land side")
		return
	# The bed: the deepest water near the shore (nearest of equals) with
	# water on the camera's side too, so the view meets the bed, not a rim.
	var bed := shore+up
	var deepest := 0
	for k in range(1,WATER_INTO*2+1):
		for j in range(-WATER_INTO,WATER_INTO+1):
			var column := shore+up*k+right*j
			if not _wet(world,column) or not _wet(world,column+Vector2i(1,0)) or not _wet(world,column+Vector2i(0,1)): continue
			var depth := world.authority.water(column)-world.authority.height(column)
			if depth>deepest:
				deepest = depth
				bed = column
	var stand := shore-up*WATER_STAND+right*WATER_ASIDE
	await capture._stand(stand,world.authority.height(stand))
	print("water shore ",shore," bed ",bed," stand ",stand," player ",app.player.position)
	capture._clear((Vector2(bed)+Vector2(0.5,0.5))*capture.COLUMN)
	await capture._settle()
	capture._show_tool()
	app.zoom_target = WATER_ZOOM
	for i in range(ZOOM_FRAMES): await capture.process_frame
	var tool: RiftTool = app.tool
	tool.set_action(ModeWheel.BUILD)
	tool.set_material("stone")
	await capture._aim(capture._on_floor(bed,world.authority.height(bed)))
	print("water bed ",bed," water ",world.authority.water(bed)," top ",world.authority.height(bed)," anchor ",tool.anchor.key() if tool.anchor!=null else "none")
	await capture._shoot("water_bed")
	await capture._aim(capture._on_floor(bed,world.authority.height(bed)))
	tool.scoop()
	print("scoop ",tool.last_result.get("ok",false)," ",tool.last_result.get("reason","")," ",tool.last_result.get("matter",{}))
	for column: Vector2i in [bed,tool.anchor.air_column if tool.anchor!=null else bed]:
		print("scoop reads ",column," top ",world.authority.height(column)," water ",world.authority.water(column)," spans ",world.authority.hollows.spans(column),
			" model ",world.authority.liquids.at(column) if world.authority.liquids!=null else null," depth ",TerrainScoop.depth_at(world.authority,column,world.authority.height(column)))
	await capture._shoot("water_scoop")
	# A glass block on the bed before the aimed cell (toward the camera).
	var front := bed-up
	await capture._plates([[front.x,front.y,world.authority.height(front),capture.BLOCK]],"glass")
	await capture._settle()
	var far: Vector2 = (Vector2(bed)+Vector2(0.5,0.5)+Vector2(up)*WATER_GLASS_INTO)*capture.COLUMN
	await capture._aim(Vector3(far.x,float(world.authority.height(bed))*capture.STEP,far.y))
	print("water glass anchor ",tool.anchor.key() if tool.anchor!=null else "none")
	await capture._shoot("water_glass")
	var dig := bed+right if _wet(world,bed+right) else bed
	await capture._aim(capture._on_floor(dig,world.authority.height(dig)))
	tool.begin_break()
	await capture._shoot("water_break")
	tool.end_break()
	await capture._settle()
	print("water dug ",dig," top ",world.authority.height(dig)," water ",world.authority.water(dig))
	await capture._shoot("water_filled")
	# The sweep: the bed round the aimed cell, the shore's edge into the
	# water, the glass block's faces and the filled hole.
	var bed_points: Array[Vector3] = []
	for depth: float in SWEEP_DEPTHS:
		var row := (Vector2(bed)+Vector2(0.5,0.5)+Vector2(up)*(depth-0.5))*float(capture.COLUMN)
		for at: Vector2 in _along(row,right): bed_points.append(Vector3(at.x,float(world.authority.height(bed))*capture.STEP,at.y))
	await sweep("bed",bed_points)
	var shore_points: Array[Vector3] = []
	for depth: float in SWEEP_DEPTHS:
		for column: Vector2i in [shore,shore+up]:
			var row := (Vector2(column)+Vector2(0.5,0.5)+Vector2(up)*(depth-0.5))*float(capture.COLUMN)
			for at: Vector2 in _along(row,right): shore_points.append(Vector3(at.x,float(world.authority.height(column))*capture.STEP,at.y))
	await sweep("shore",shore_points)
	var glass_points: Array[Vector3] = []
	var glass_middle := (Vector2(front)+Vector2(0.5,0.5))*float(capture.COLUMN)
	var glass_top: int = world.authority.height(front)+capture.BLOCK
	glass_points.append(Vector3(glass_middle.x,float(glass_top)*capture.STEP,glass_middle.y))
	var glass_side := glass_middle-Vector2(up)*0.5*float(capture.COLUMN)
	for share: float in SWEEP_HEIGHTS: glass_points.append(Vector3(glass_side.x,(float(world.authority.height(front))+float(capture.BLOCK)*share)*capture.STEP,glass_side.y))
	var hole := (Vector2(dig)+Vector2(0.5,0.5))*float(capture.COLUMN)
	glass_points.append(Vector3(hole.x,float(world.authority.height(dig))*capture.STEP,hole.y))
	await sweep("glass_hole",glass_points)

## Holds the pointer on each of `points` in turn and saves a crop of the
## frame round it (<stage>_sweep_<group>_<index>.png, the window's own
## pixels), printing what the tool read there (anchor, state, verdict).
func sweep(group: String, points: Array[Vector3]) -> void:
	var app: Node = capture.app
	var tool: RiftTool = app.tool
	for index in range(points.size()):
		await capture._aim(points[index])
		for i in range(SWEEP_FRAMES): await capture.process_frame
		await RenderingServer.frame_post_draw
		var image: Image = capture.root.get_texture().get_image()
		var view: Vector2 = capture.root.get_visible_rect().size
		var scale := float(image.get_width())/view.x
		var centre: Vector2 = app.camera.unproject_position(points[index])*scale
		var side := roundi(float(SWEEP_CROP)*scale)
		var corner := Vector2i(clampi(roundi(centre.x)-side/2,0,image.get_width()-side),clampi(roundi(centre.y)-side/2,0,image.get_height()-side))
		var file := "%s/%s_sweep_%s_%02d.png" % [capture.directory,capture.stage,group,index]
		image.get_region(Rect2i(corner,Vector2i(side,side))).save_png(file)
		var anchor := tool.anchor
		print("sweep %s %02d at %s anchor %s state %d verdict '%s' %s" % [group,index,points[index],anchor.key() if anchor!=null else "none",
			tool.ghosts._state(),tool.ghosts.verdict,_hit_text(tool)])

## What the aim's ray meets now (the same ray as RiftToolAim.update): the
## hit, its normal as read and the collider's layers, for the sweep's log.
func _hit_text(tool: RiftTool) -> String:
	var mouse: Vector2 = tool.aimer.held_at
	var camera: Camera3D = capture.app.camera
	var along := camera.project_ray_normal(mouse)
	var mask := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.CLIFFS
	var from := camera.project_ray_origin(mouse)
	var hit := tool.aimer.ray(from,along*200.0,mask)
	if hit.is_empty():
		# Nothing met through the cuts: what the bare ray meets, each layer on
		# its own, and whether the views hide it.
		var space := capture.root.get_world_3d().direct_space_state
		var parts: Array[String] = []
		for layer: int in [PhysicsLayers.GROUND,PhysicsLayers.STRUCTURES,PhysicsLayers.CLIFFS]:
			var bare := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+along*200.0,layer))
			if bare.is_empty(): parts.append("%d: none" % layer)
			else:
				var view: StructurePresenter = capture.world.structure_view
				parts.append("%d: %s cut %s depth %s" % [layer,bare.position,view.cutaway.hides(bare.position,layer==PhysicsLayers.STRUCTURES) if view!=null else false,
					view.depth_view.hides(bare.position) if view!=null else false])
		return "hit none (from %s along %s; bare %s)" % [from,along,", ".join(parts)]
	var collider := hit.collider as CollisionObject3D
	return "hit %s normal %s layers %d" % [hit.position,RiftToolAim.facing(hit.normal,along),collider.get_collision_layer() if collider!=null else -1]

## The points along a face from `centre` (x, z metres), SWEEP_ALONG half
## columns each way along `right`.
func _along(centre: Vector2, right: Vector2i) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for step in range(-SWEEP_ALONG,SWEEP_ALONG+1): result.append(centre+Vector2(right)*float(step)*0.5*float(capture.COLUMN))
	return result

## The lake shore nearest `around` with dry ground inland: {at (m),
## inland (unit, an axis), level (steps)}, or null (capture_water_edits.gd's
## search).
static func _lake_shore(generator: TerracedWorldGenerator, around: Vector3) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cell := TerrainPresenter.CELL_METRES
	var home := Vector2i(floori(around.x/cell),floori(around.z/cell))
	for ring in range(1,SHORE_RINGS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := home+Vector2i(dx,dy)
				if not field.lake_ground(at.x,at.y): continue
				for step: Vector2i in TerracedWorldGenerator.DIRS.values():
					# A lake, not a water hole: two cells of it inward.
					if not field.lake_ground(at.x-step.x*2,at.y-step.y*2): continue
					var dry := at+step
					var far := at+step*5
					if field.is_water(dry.x,dry.y) or field.is_water(far.x,far.y) or field.cell(dry.x,dry.y).has("stream"): continue
					if field.level(far.x,far.y)>field.level(dry.x,dry.y)+2: continue
					return {"at":(Vector2(at)+Vector2(0.5,0.5)+Vector2(step)*0.5)*cell,"inland":Vector2(step),"level":field.water_table(at.x,at.y)}
	return null

## True where water stands over the column's top (a lake's, a stream's).
static func _wet(world: GeneratedWorld, column: Vector2i) -> bool:
	var surface := world.authority.water(column)
	return surface!=TerrainEdits.NO_WATER and surface>world.authority.height(column)

## The column direction (capture.DIRS) nearest the screen's `direction`.
func _screen_dir(direction: Vector2) -> Vector2i:
	var on_ground := CardinalFacing.screen_to_world(direction)
	var best: Vector2i = capture.DIRS[0]
	for dir: Vector2i in capture.DIRS:
		if Vector2(dir).dot(Vector2(on_ground.x,on_ground.z))>Vector2(best).dot(Vector2(on_ground.x,on_ground.z)): best = dir
	return best

## The foot column of a natural wall at least WALL_MIN_STEPS high whose rock
## lies `up` of it, nearest `around` (capture.NOWHERE when none within
## WALL_SEARCH).
func _cliff(around: Vector2i, up: Vector2i) -> Vector2i:
	var world: GeneratedWorld = capture.world
	var dirs: Array[Vector2i] = capture.DIRS
	var best: Vector2i = capture.NOWHERE
	var nearest := INF
	for dz in range(-WALL_SEARCH,WALL_SEARCH+1):
		for dx in range(-WALL_SEARCH,WALL_SEARCH+1):
			var foot := around+Vector2i(dx,dz)
			var low := world.authority.height(foot)
			if world.authority.height(foot+up)-low<WALL_MIN_STEPS: continue
			# The ground before it stays low for the figure to stand on.
			if absi(world.authority.height(foot-up*WALL_STAND)-low)>capture.SITE_SLOPE: continue
			# The rock runs on beside it: a wall's face, not a lone pillar.
			if world.authority.height(foot+up+dirs[(dirs.find(up)+1)%4])-low<WALL_MIN_STEPS: continue
			var distance := Vector2(foot-around).length()
			if distance<nearest:
				nearest = distance
				best = foot
	return best
