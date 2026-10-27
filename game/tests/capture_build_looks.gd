extends SceneTree
## Build rework look review (A4.8 part 8, package 5; a review tool, not a
## test): the real game with blocks laid by direct intents and drawn with
## the structure shaders (dr_world_structure.gdshaderinc), for the user's
## review of the look.
##   --stage=surface  surface_blocks (a wall, a tower, glass, a stair step,
##                    a slope, a half block, a row of materials and the four
##                    ore blocks on open land at noon), surface_ores (the
##                    ore blocks close up), surface_sog (the
##                    Riss-Sog's raster closing round the figure, set as
##                    WorldSpaces sets it), surface_tunnel (a tunnel dug
##                    under the land with blocks in it, opened by a pit at
##                    its near end, the figure inside by the mouth: the
##                    game's own tunnel view through the land and the tower
##                    over it)
##   --stage=cave     cave_blocks (blocks in a corridor dug from a cave's
##                    first hall, a Dämmerstein pillar glowing and lighting
##                    among them, the figure beside them: the cave cut 1.5 m
##                    over its floor), cave_memory (the figure back in the
##                    hall, out of its light's reach: the blocks in the
##                    remembered grey)
##   --stage=tool     the rift tool's ghosts on the surface (package 6d,
##                    build-rework.md §2.11) with its HUD, aimed by a held
##                    pointer at a small site: tool_block, tool_stair,
##                    tool_slope (the ghost on the ground's top), tool_row
##                    (a drawn row of planks), tool_break (a right click
##                    held on a wall's top band: it breaks on, a cell each
##                    beat, through the shot's wait), tool_dig (Graben's
##                    track at the wall)
##   --stage=wall     a natural cliff wall facing the camera (package 8): the
##                    crystal on the aimed face and the cell projected on the
##                    drawn rock, wall_place, wall_break (a right click held
##                    through the shot's wait: it breaks on into the wall),
##                    wall_top (its crown), wall_floor (the ground before
##                    it); --biome=stone or snow finds walls
##   --stage=cave_tool  the cave stage with Graben's preview in the corridor:
##                    cave_tool_tool_dig (its frames, cut 1.5 m over the
##                    floor by the cave cut)
## surface_tunnel_lit and cave_blocks_lit: the same under a plain review
## lamp (tunnels and caves are near black; never part of the game).
## The home's cut, a cellar's cut and the lamps at night were the subject of
## capture_a45_review.gd (it drove the lasso and left with the build rework,
## A4.8 part 8; git history keeps it).
## Usage: Godot --path game --script res://tests/capture_build_looks.gd -- --stage=<stage> [--biome=<biome>]
## Writes artifacts/build_rework/<stage>_<shot>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const VIEWPORT := Vector2i(1280,800)
const SETTLE_FRAMES := 40
## A shot also waits this long (s): a window kept on top runs its frames
## fast, and the tunnel's dark and view open over time (DepthCutaway).
const SETTLE_SECONDS := 2.5
const SETTLE_LIMIT := 600
const NOON := 720
const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
const ACTOR := "local"
const VISIT_LIFT := 0.2
const VISIT_SECONDS := 60
const SEARCH_RINGS := 6
const DIRS: Array[Vector2i] = [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
## The camera's size for the shots, and for the shot from the hall.
const ZOOM := 11.0
const FAR_ZOOM := 14.0
## The ore blocks' close-up: the camera's size and the figure's row (columns
## from the site's back edge, in front of the ore blocks).
const ORE_ZOOM := 5.0
const ORE_STAND := 8
## A block is a plate two steps thick, a half block one (build-rework.md §2.3).
const BLOCK := 2
const HALF := 1
## Matter credited for the review's blocks (each buildable material).
const CREDIT := 4000
## Intents an actor may send per gate window (IntentGate), with room to spare.
const BURST := 15
## The surface site: its size (columns), the most its ground may rise or
## fall (steps), how far the search looks (columns), the figure's stand-off
## toward the camera from its middle (columns on both axes).
const SITE := Vector2i(12,8)
const SITE_SLOPE := 3
const SITE_SEARCH := 40
const SITE_STAND := 4
## Standing props this near (m) the site's middle are hidden: the view stays free.
const CLEAR := 14.0
## The Riss-Sog shot: the raster's reach round the figure (m).
const SOG_REACH := 1.5
## The tunnel under the site: its floor below the site's lowest ground
## (steps; a tunnel is TerrainHollows.HEIGHT high and keeps the rest as its
## roof), its width and length (columns).
const TUNNEL_DEPTH := 14
const TUNNEL_WIDTH := 3
const TUNNEL_LENGTH := 10
## The pit that opens the tunnel's near end: columns along and across it.
const TUNNEL_MOUTH := Vector2i(4,5)
## The cave's corridor: width and length (columns); how far in the blocks
## stand and the figure beside them, and how far back into the hall the
## figure walks (columns from the wall); a wall's least height (steps).
const CORRIDOR_WIDTH := 5
const CORRIDOR_LENGTH := 14
const CORRIDOR_BLOCKS := 9
const CORRIDOR_STAND := 5
const HALL_BACK := 8
const WALL_STEPS := 12
## The review lamp: its height over the floor (m), range (m) and energy.
const LAMP_LIFT := 1.4
const LAMP_RANGE := 9.0
const LAMP_ENERGY := 1.6
## The tool's shots: frames a held pointer waits on a spot, and the drawn
## row's length (columns).
const AIM_FRAMES := 6
const TOOL_ROW := 5
const TOOL_ZOOM := 6.0
## The tool stage's layout round the figure: the wall's length (columns) and
## its distance up the screen (m), the ghosts' spot left of the figure (m).
const TOOL_WALL := 6
const TOOL_WALL_AWAY := 1.6
const TOOL_BESIDE := 2.6
## The wall stage: the least height of the natural wall (steps: a railed
## cliff, TerrainContourWalls.CLIFF_LEVELS), how far it is searched round
## the start and the figure's distance before its foot (columns).
const WALL_MIN_STEPS := 6
const WALL_SEARCH := 120
const WALL_STAND := 3
const WALL_ASIDE := 3
## Points tried from the wall's foot back into its rock (half columns) until
## the aim meets its drawn face, and the camera's size for the wall's shots.
const WALL_TRIES := 6
const WALL_ZOOM := 8.0
## The cave's tool shots aim this share of the way from the figure to the
## blocks.
const TOOL_CAVE_AHEAD := 0.5
## Not found.
const NOWHERE := Vector2i(2147483647,2147483647)

var app: Node
var world: GeneratedWorld
var directory := ""
var stage := "surface"
var serial := 0
var _sent := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var biome := "grass"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): stage = argument.trim_prefix("--stage=")
		elif argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/build_rework")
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
	app.zoom_target = ZOOM
	_hide_ui()
	world = app.world_root
	var gains := {}
	for id: String in MaterialRegistry.BUILDABLE: gains[id] = CREDIT
	app.session.world.credit_matter(ACTOR,gains)
	if stage in ["cave","cave_tool"]: await _cave()
	elif stage=="tool": await _tool_stage()
	elif stage=="wall": await _wall_stage()
	else: await _surface()
	quit(0)

# --- The surface ---------------------------------------------------------------------

func _surface() -> void:
	_free_edits()
	var feet: Vector3 = app.player.position
	var site := _flat_site(TerrainEdits.column_at(feet.x,feet.z))
	if site==NOWHERE:
		push_error("No free, even site near the start")
		return
	var middle := site+SITE/2
	var stand := middle+Vector2i(SITE_STAND,SITE_STAND)
	await _stand(stand,world.authority.height(stand))
	_clear((Vector2(middle)+Vector2(0.5,0.5))*COLUMN)
	print("site ",site," stand ",stand)
	# A wall of stone brick three blocks high, a planks tower five high on
	# its end, glass two high, a stair step, a slope, a half block and a row
	# of single blocks of other materials.
	var wall: Array[Vector2i] = []
	for x in range(0,8): wall.append(site+Vector2i(x,0))
	await _stack(wall,"stone_brick",3)
	await _stack([site+Vector2i(9,0),site+Vector2i(10,0),site+Vector2i(9,1),site+Vector2i(10,1)],"planks",5)
	await _stack([site+Vector2i(2,3),site+Vector2i(3,3),site+Vector2i(4,3)],"glass",2)
	await _shaped(site+Vector2i(6,3),"stone",StructureLayer.SHAPE_STAIR,0)
	await _shaped(site+Vector2i(7,3),"stone",StructureLayer.SHAPE_STAIR,1)
	await _shaped(site+Vector2i(9,3),"cobblestone",StructureLayer.SHAPE_SLOPE,0)
	await _shaped(site+Vector2i(10,3),"cobblestone",StructureLayer.SHAPE_SLOPE,1)
	await _layer([site+Vector2i(0,3)],"cobblestone",HALF)
	var row := ["stone","cobblestone","dark_planks","birch_planks","sandstone","crystal_stone","basalt","brick","ice"]
	for index in range(row.size()): await _layer([site+Vector2i(index,6)],str(row[index]),BLOCK)
	# The ore blocks (package 7), two high behind the row.
	var ores := ["copper_block","iron_block","silver_block","dusk_stone"]
	for index in range(ores.size()): await _stack([site+Vector2i(1+index*2,5)],str(ores[index]),2)
	await _settle()
	await _shoot("blocks")
	# The ore blocks close up, the figure in front of them.
	var near := site+Vector2i(4,ORE_STAND)
	await _stand(near,world.authority.height(near))
	app.zoom_target = ORE_ZOOM
	await _shoot("ores")
	app.zoom_target = ZOOM
	await _stand(stand,world.authority.height(stand))
	var at: Vector3 = app.player.position
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4(at.x,at.z,SOG_REACH,WorldSpaces.SOG_BAND))
	await _shoot("sog")
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	await _tunnel(site)

## A tunnel dug under the site's near half, along x below the tower: blocks
## in it, the figure inside.
func _tunnel(site: Vector2i) -> void:
	var cells: Array[Vector2i] = []
	var lowest := TerrainEdits.MAX_HEIGHT
	for along in range(TUNNEL_LENGTH):
		for side in range(TUNNEL_WIDTH):
			var column := site+Vector2i(2+along,1+side)
			cells.append(column)
			lowest = mini(lowest,world.authority.height(column))
	var floor := lowest-TUNNEL_DEPTH
	var targets := []
	for column: Vector2i in cells: targets.append([column.x,column.y,floor])
	serial += 1
	var dug: Dictionary = world.submit_edit({"intent_id":"looks:%d" % serial,"actor":ACTOR,"op":TerrainHollowOps.OP,"center":[targets[0][0],targets[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":targets})
	print("tunnel ",dug.ok," ",dug.reason," floor ",floor)
	await _settle()
	await _stand(site+Vector2i(5,2),floor)
	# A wall of three blocks across the tunnel's far end (away from the
	# camera), a row one block high beside the figure, a glass block.
	var across: Array[Vector2i] = []
	for side in range(TUNNEL_WIDTH): across.append(site+Vector2i(2,1+side))
	await _stack(across,"stone_brick",3,floor)
	await _stack([site+Vector2i(7,1),site+Vector2i(8,1)],"planks",1,floor)
	await _stack([site+Vector2i(7,3)],"glass",1,floor)
	await _settle()
	# Sealed, the tunnel is the cave's dark: what lights it is read out here.
	var glow: OmniLight3D = app.player.glow.light
	print("sealed: dark ",world.structure_view.depth_view.tunnel_dark," figure's light ",glow.visible," ",glow.light_energy," ",glow.omni_range,
		" lights reaching the figure ",_lights_near(app.player.position))
	# A pit at its near end opens it to the air, as a tunnel dug from the side
	# is: daylight reaches its first metres (TunnelDepth).
	var pit := []
	for along in range(TUNNEL_MOUTH.x):
		for side in range(TUNNEL_MOUTH.y): pit.append([site.x+2+TUNNEL_LENGTH+along,site.y+side,floor])
	serial += 1
	var opened: Dictionary = world.submit_edit({"intent_id":"looks:%d" % serial,"actor":ACTOR,"op":"set","center":[pit[0][0],pit[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":pit,"fit":"cut"})
	print("mouth ",opened.ok," ",opened.reason)
	await _settle()
	await _stand(site+Vector2i(TUNNEL_LENGTH,2),floor)
	_clear(Vector2(app.player.position.x,app.player.position.z))
	print("in a hollow ",world.ground.roofed(app.player.position)," view ",CutawayGlobals.value(CutawayGlobals.VIEW_BAND,Vector4.ZERO),
		" dark ",world.structure_view.depth_view.tunnel_dark)
	await _shoot("tunnel")
	var lamp := _lamp(_on_floor(site+Vector2i(6,2),floor))
	await _shoot("tunnel_lit")
	lamp.queue_free()

## The lights shown that reach within their range of `at`.
func _lights_near(at: Vector3) -> int:
	var count := 0
	for node: Node in root.find_children("*","OmniLight3D",true,false):
		var light := node as OmniLight3D
		if light.is_visible_in_tree() and light.global_position.distance_to(at)<light.omni_range: count += 1
	return count

## The low corner of a SITE of columns near `start` (and a margin round it)
## that is dry, even, bare of props, plates and hollows; NOWHERE without one.
func _flat_site(start: Vector2i) -> Vector2i:
	for ring in range(0,SITE_SEARCH,2):
		for dz in range(-ring,ring+1,2):
			for dx in range(-ring,ring+1,2):
				if maxi(absi(dx),absi(dz))!=ring: continue
				var site := start+Vector2i(dx,dz)-SITE/2
				if _even(site): return site
	return NOWHERE

func _even(site: Vector2i) -> bool:
	var low := TerrainEdits.MAX_HEIGHT
	var high := TerrainEdits.MIN_HEIGHT
	for z in range(-1,SITE.y+SITE_STAND+2):
		for x in range(-1,SITE.x+1):
			var column := site+Vector2i(x,z)
			var top := world.authority.height(column)
			if world.authority.water(column)!=TerrainEdits.NO_WATER or not world.authority.hollows.spans(column).is_empty(): return false
			if z<SITE.y+1 and (world.builds.prop_blocked.call(column) or not world.structures.plate_levels(column).is_empty()): return false
			low = mini(low,top)
			high = maxi(high,top)
	return high-low<=SITE_SLOPE

# --- The cave ----------------------------------------------------------------------------

func _cave() -> void:
	var rift := {}
	for tier in range(CaveLayout.TIER_COUNT):
		rift = _find(app.player.position,tier)
		if not rift.is_empty(): break
	if rift.is_empty():
		push_error("No ground rift found")
		return
	var origin: Vector3 = rift.origin
	var side := CardinalFacing.screen_to_world(Vector2.LEFT)*2.2
	await _visit(Vector2(origin.x+side.x,origin.z+side.z),roundi(origin.y/STEP))
	var spaces: WorldSpaces = app.spaces
	if not spaces.enter(rift):
		push_error("The rift did not open")
		return
	while spaces._state!=WorldSpaces.OPENING: await process_frame
	while spaces.busy(): await process_frame
	app.player.controls_enabled = false
	app.zoom_target = ZOOM
	_hide_ui()
	world = app.world_root
	_free_edits()
	var room: Dictionary = world.cave.rooms[0]
	var centre := TerrainEdits.column_at((room.centre as Vector2).x,(room.centre as Vector2).y)
	var level := int(room.level)
	var heading := _far_wall(centre,level)
	var dir: Vector2i = heading.dir
	var wall: Vector2i = centre+dir*int(heading.steps)
	var across := Vector2i(-dir.y,dir.x)
	print("wall ",wall," dir ",dir," level ",level)
	await _stand(wall-dir*2,level)
	var targets := []
	for along in range(CORRIDOR_LENGTH):
		for offset in range(-(CORRIDOR_WIDTH/2),CORRIDOR_WIDTH-CORRIDOR_WIDTH/2):
			var column: Vector2i = wall+dir*along+across*offset
			targets.append([column.x,column.y,level])
	serial += 1
	var dug: Dictionary = world.submit_edit({"intent_id":"looks:%d" % serial,"actor":ACTOR,"op":TerrainHollowOps.OP,"center":[targets[0][0],targets[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":targets})
	print("corridor ",dug.ok," ",dug.reason)
	await _settle()
	await _stand(wall+dir*CORRIDOR_STAND,level)
	var blocks: Vector2i = wall+dir*CORRIDOR_BLOCKS
	# A tower of four blocks (over the cut), a planks wall two high across
	# the corridor behind it, a glass block, a stair step and a slope.
	await _stack([blocks-across,blocks-across+dir],"stone_brick",4,level)
	var back: Array[Vector2i] = []
	for offset in range(-(CORRIDOR_WIDTH/2),CORRIDOR_WIDTH-CORRIDOR_WIDTH/2): back.append(blocks+dir*3+across*offset)
	await _stack(back,"planks",2,level)
	await _stack([blocks+across],"glass",1,level)
	await _shaped(blocks+across*2,"stone",StructureLayer.SHAPE_STAIR,0,level)
	await _shaped(blocks+across*2+dir,"cobblestone",StructureLayer.SHAPE_SLOPE,1,level)
	# A pillar of Dämmerstein, two high: its veins glow and light (package 7).
	await _stack([blocks+dir*2],"dusk_stone",2,level)
	await _settle()
	await _shoot("blocks")
	var lamp := _lamp(_on_floor(blocks-dir,level))
	await _shoot("blocks_lit")
	lamp.queue_free()
	if stage=="cave_tool":
		_show_tool()
		app.zoom_target = TOOL_ZOOM
		# Halfway from the figure to the blocks, on the corridor's floor.
		var ahead: Vector3 = app.player.position.lerp(_on_floor(blocks,level),TOOL_CAVE_AHEAD)
		var floor_point := Vector3(ahead.x,float(level)*STEP,ahead.z)
		app.tool.set_action(ModeWheel.DIG)
		await _aim(floor_point)
		await _shoot("tool_dig")
		return
	# Back into the hall, beyond the light's reach: the blocks are remembered.
	var hall := wall-dir
	for step in range(HALL_BACK):
		if world.authority.height(hall-dir)>level: break
		hall -= dir
	app.zoom_target = FAR_ZOOM
	await _stand(hall,level)
	print("hall stand ",hall," from the blocks ",(Vector2(blocks-hall)*COLUMN).length()," m")
	await _shoot("memory")

# --- The tool's ghosts (package 6d) ---------------------------------------------------

## A small site with a stone brick wall two blocks high, the tool and its HUD
## shown, aimed by a held pointer.
func _tool_stage() -> void:
	_free_edits()
	var feet: Vector3 = app.player.position
	var site := _flat_site(TerrainEdits.column_at(feet.x,feet.z))
	if site==NOWHERE:
		push_error("No free, even site near the start")
		return
	var middle := site+SITE/2
	await _stand(middle,world.authority.height(middle))
	_clear((Vector2(middle)+Vector2(0.5,0.5))*COLUMN)
	# Everything is laid out by the screen's directions round the figure: a
	# stone brick wall two blocks high above it, the ghosts to its left.
	var here: Vector3 = app.player.position
	var left := CardinalFacing.screen_to_world(Vector2.LEFT)
	var up := CardinalFacing.screen_to_world(Vector2.UP)
	var wall: Array[Vector2i] = []
	for index in range(TOOL_WALL):
		var at := here+up*TOOL_WALL_AWAY+left*(float(index)-float(TOOL_WALL)*0.5)*COLUMN
		var column := TerrainEdits.column_at(at.x,at.z)
		if not column in wall: wall.append(column)
	await _stack(wall,"stone_brick",2)
	await _settle()
	_show_tool()
	app.zoom_target = TOOL_ZOOM
	var tool: RiftTool = app.tool
	tool.set_action(ModeWheel.BUILD)
	tool.set_material("stone")
	var spot := here+left*TOOL_BESIDE
	var ground := TerrainEdits.column_at(spot.x,spot.z)
	var floor := world.authority.height(ground)
	await _aim(_on_floor(ground,floor))
	await _shoot("tool_block")
	tool.set_shape("stair")
	await _shoot("tool_stair")
	tool.set_shape("slope")
	await _shoot("tool_slope")
	# A row of planks: pressed on the ground, drawn leftward along the screen.
	tool.set_material("planks")
	await _aim(_on_floor(ground,floor))
	tool._begin()
	for index in range(1,TOOL_ROW):
		var at := spot+left*float(index)*COLUMN
		await _aim(Vector3(at.x,float(floor)*STEP,at.z))
	await _shoot("tool_row")
	tool.drop_stroke()
	# The wall's top band under a held right click (RiftToolHold).
	var top := world.authority.height(wall[0])+BLOCK*2
	await _aim(_on_floor(wall[0],top))
	tool.begin_break()
	await _shoot("tool_break")
	tool.end_break()
	tool.set_action(ModeWheel.DIG)
	await _aim(_on_floor(ground,floor))
	await _shoot("tool_dig")

## A natural cliff wall near the start facing the camera (package 8, user
## 2026-10-27): the tool aimed into it with the crystal on the face and the
## cell projected on the drawn rock, placing (wall_place), on its crown
## (wall_top) and breaking under a held right click (wall_break), and on the
## ground before it (wall_floor).
func _wall_stage() -> void:
	_free_edits()
	var feet: Vector3 = app.player.position
	var up3 := CardinalFacing.screen_to_world(Vector2.UP)
	var up := DIRS[0]
	for dir: Vector2i in DIRS:
		if Vector2(dir).dot(Vector2(up3.x,up3.z))>Vector2(up).dot(Vector2(up3.x,up3.z)): up = dir
	var foot := _cliff(TerrainEdits.column_at(feet.x,feet.z),up)
	if foot==NOWHERE:
		push_error("No natural wall facing the camera near the start")
		return
	var floor := world.authority.height(foot)
	var crown := world.authority.height(foot+up)
	# The figure stands before the wall and off to the screen's right, so it
	# hides nothing it aims at.
	var right3 := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var right := DIRS[0]
	for dir: Vector2i in DIRS:
		if Vector2(dir).dot(Vector2(right3.x,right3.z))>Vector2(right).dot(Vector2(right3.x,right3.z)): right = dir
	var stand := foot-up*WALL_STAND+right*WALL_ASIDE
	await _stand(stand,world.authority.height(stand))
	_clear((Vector2(foot)+Vector2(0.5,0.5))*COLUMN)
	await _settle()
	_show_tool()
	app.zoom_target = WALL_ZOOM
	var tool: RiftTool = app.tool
	tool.set_action(ModeWheel.BUILD)
	tool.set_material("stone")
	# The wall's drawn face: tried from the foot back into the rock, half
	# way up, until the tool's anchor is a side face.
	for back in range(WALL_TRIES):
		var face := (Vector2(foot)+Vector2(0.5,0.5)+Vector2(up)*(0.5+float(back)*0.5))*COLUMN
		await _aim(Vector3(face.x,(float(floor)+float(crown-floor)*0.5)*STEP,face.y))
		if tool.anchor!=null and tool.anchor.face==FaceAnchor.Face.SIDE: break
	await _shoot("wall_place")
	tool.begin_break()
	await _shoot("wall_break")
	tool.end_break()
	await _aim(_on_floor(foot+up,crown))
	await _shoot("wall_top")
	await _aim(_on_floor(foot,floor))
	await _shoot("wall_floor")

## The foot column of a natural wall at least WALL_MIN_STEPS high whose rock
## lies `up` of it, nearest `around` (NOWHERE when none within WALL_SEARCH).
func _cliff(around: Vector2i, up: Vector2i) -> Vector2i:
	var best := NOWHERE
	var nearest := INF
	for dz in range(-WALL_SEARCH,WALL_SEARCH+1):
		for dx in range(-WALL_SEARCH,WALL_SEARCH+1):
			var foot := around+Vector2i(dx,dz)
			var low := world.authority.height(foot)
			if world.authority.height(foot+up)-low<WALL_MIN_STEPS: continue
			# The ground before it stays low for the figure to stand on.
			if absi(world.authority.height(foot-up*WALL_STAND)-low)>SITE_SLOPE: continue
			# The rock runs on beside it: a wall's face, not a lone pillar.
			if world.authority.height(foot+up+DIRS[(DIRS.find(up)+1)%4])-low<WALL_MIN_STEPS: continue
			var distance := Vector2(foot-around).length()
			if distance<nearest:
				nearest = distance
				best = foot
	return best

## Shows the tool, its panel and the wheel again (the shots hide the HUD).
func _show_tool() -> void:
	for node: Variant in [app.tool_hud,app.wheel_hud,app.tool]:
		if node==null: continue
		node.show()
		if node.get_parent() is CanvasLayer: (node.get_parent() as CanvasLayer).show()
	app.tool.aimer.pointer = RiftToolAim.Pointer.HELD

## Holds the tool's pointer on the screen point of `point` for a few frames.
func _aim(point: Vector3) -> void:
	app.tool.aimer.held_at = app.camera.unproject_position(point)
	for i in range(AIM_FRAMES): await process_frame

func _find(around: Vector3, tier: int) -> Dictionary:
	var generator: TerracedWorldGenerator = world.runtime.generator
	var rifts := generator.rift_sites()
	var metres := generator.cell_metres()
	var home := rifts.region_of(floori(around.x/metres),floori(around.z/metres))
	var best := {}
	var nearest := INF
	for dy in range(-SEARCH_RINGS,SEARCH_RINGS+1):
		for dx in range(-SEARCH_RINGS,SEARCH_RINGS+1):
			var rift := rifts.site(generator,home+Vector2i(dx,dy))
			if int(rift.kind)==TerrainRifts.NONE or int(rift.tier)!=tier or rift.mount!=TerrainRifts.GROUND: continue
			var distance := (rift.centre as Vector2).distance_to(Vector2(around.x,around.z))
			if distance<nearest:
				nearest = distance
				best = rift
	return best

## The nearest wall of the room round `centre` that faces the view: {dir, steps}.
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

# --- Building ---------------------------------------------------------------------------

## `layers` blocks of `material` on each column, from the ground up (from
## step `base` when given: a tunnel's floor).
func _stack(columns: Array, material: String, layers: int, base: int = TerrainEdits.MIN_HEIGHT-1) -> void:
	var tops := {}
	for column: Vector2i in columns: tops[column] = base if base>=TerrainEdits.MIN_HEIGHT else world.authority.height(column)
	for layer in range(layers):
		var cells := []
		for column: Vector2i in columns: cells.append([column.x,column.y,int(tops[column]),BLOCK])
		var result := await _plates(cells,material)
		for column: Vector2i in columns: tops[column] = int(tops[column])+BLOCK
		if not result.ok: return

## One plate `thickness` steps thick of `material` on each column's ground.
func _layer(columns: Array, material: String, thickness: int) -> void:
	var cells := []
	for column: Vector2i in columns: cells.append([column.x,column.y,world.authority.height(column),thickness])
	await _plates(cells,material)

## A stair step or a slope facing DIRS[`dir`] on a column's ground (or on
## step `base`).
func _shaped(column: Vector2i, material: String, shape: int, dir: int, base: int = TerrainEdits.MIN_HEIGHT-1) -> void:
	var bottom := base if base>=TerrainEdits.MIN_HEIGHT else world.authority.height(column)
	await _plates([[column.x,column.y,bottom,StructureLayer.SHAPE_THICKNESS,shape,dir]],material)

func _plates(cells: Array, material: String) -> Dictionary:
	if _sent>=BURST: await _breathe()
	_sent += 1
	serial += 1
	var result: Dictionary = world.submit_structure({"intent_id":"looks:%d" % serial,"actor":ACTOR,"op":"plates","base_revision":world.builds.revision(),
		"cells":cells,"material":material})
	print("plates ",material," ",cells.size()," ",result.ok," ",result.reason," ",result.get("skipped",""))
	return result

## Lets the intent gate's window pass (IntentGate: 20 per second).
func _breathe() -> void:
	var until := Time.get_ticks_msec()+IntentGate.RATE_WINDOW_MSEC+100
	while Time.get_ticks_msec()<until: await process_frame
	_sent = 0

func _settle() -> void:
	for i in range(SETTLE_LIMIT):
		await process_frame
		if world.edits_settled() and world.jobs_idle(): break

## Review edits cost nothing.
func _free_edits() -> void:
	world.authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, _matter: Dictionary) -> String: return ""

# --- The figure and the shots ---------------------------------------------------------

func _stand(column: Vector2i, level: int) -> void:
	await _visit((Vector2(column)+Vector2(0.5,0.5))*COLUMN,level)

## Sets the player onto a floor and waits for the ground round them.
func _visit(centre: Vector2, level: int) -> void:
	var target := Vector3(centre.x,float(level)*STEP+VISIT_LIFT,centre.y)
	var deadline := Time.get_ticks_msec()+VISIT_SECONDS*1000
	app.player.set_physics_process(false)
	while Time.get_ticks_msec()<deadline:
		app.player.position = target
		app.player.velocity = Vector3.ZERO
		# A teleport: the physics body comes along at once (performance.md
		# section 8, rule 10).
		if app.player.is_inside_tree(): ActorContact.hold_body(app.player)
		app.last_safe_position = target
		world.set_focus(target)
		await physics_frame
		if world.runtime.settled() and world.jobs_idle() and world.edits_settled(): break
	app.player.fall_watch.forget()
	app.player.set_physics_process(true)

## The middle of a column's floor at `level` (world metres).
static func _on_floor(column: Vector2i, level: int) -> Vector3:
	return Vector3((column.x+0.5)*COLUMN,float(level)*STEP,(column.y+0.5)*COLUMN)

## A plain white lamp over a floor point, for the review only.
func _lamp(at: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.omni_range = LAMP_RANGE
	lamp.light_energy = LAMP_ENERGY
	lamp.position = at+Vector3.UP*LAMP_LIFT
	world.add_child(lamp)
	return lamp

## Hides the standing props round `centre` (trees before the build).
func _clear(centre: Vector2) -> void:
	for nodes: Array in world.prop_field._touch_cells.values():
		for node: Variant in nodes:
			if is_instance_valid(node) and Vector2((node as Node3D).position.x,(node as Node3D).position.z).distance_to(centre)<CLEAR: (node as Node3D).hide()

func _hide_ui() -> void:
	for node: Variant in [app.hud,app.tool_hud,app.wheel_hud,app.tool]:
		if node==null: continue
		node.hide()
		if node.get_parent() is CanvasLayer: (node.get_parent() as CanvasLayer).hide()
	if app.mobs!=null: app.mobs.visible = false

func _shoot(shot: String) -> void:
	var until := Time.get_ticks_msec()+int(SETTLE_SECONDS*1000.0)
	while Time.get_ticks_msec()<until: await process_frame
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var file := "%s/%s_%s.png" % [directory,stage,shot]
	root.get_texture().get_image().save_png(file)
	print("Captured ",file," (player at ",app.player.position,")")
