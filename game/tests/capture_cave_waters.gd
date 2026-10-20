extends "res://tests/capture_tunnels.gd"
## Cave waters review tool (A4.8 cave waters; not a test): shots of the
## generated waters in a real cave, entered through its rift as in play. It
## looks for the nearest ground rift of the tier and element asked for whose
## cave (CaveLayout.create: CaveWaters) holds what the shots need, and stands
## the figure on dry floor beside each:
##   lake_shore, lake_lit        a lake in a hall, its dry shore; deep middle
##   lake_far                    across the hall: the memory grey it keeps
##   chamber_shore, chamber_lit  a side chamber's lake (when the cave has one)
##   spring_shore, spring_lit    a spring at a wall's foot and its brook
##   lava_shore, lava_far        a lava pool with its own warm light and the
##                               ash round it; from further off its island
##   lava_unlit                  lava_shore without the pool's own light
##   lava_lit                    the same under the review lamp
##   lava_spring                 a flame cave's lava spring into its pool
## "_lit": under a plain white review lamp (not the game's look). The shots
## carry the cave's element and tier as their prefix.
## Usage: Godot --path game --script res://tests/capture_cave_waters.gd -- [--element=<rift element|other>] [--tier=<0..2>] [--biome=<biome>]
## Writes artifacts/cave_waters/<element>_t<tier>_<shot>.png (1280x800).

## Rift regions searched round the start for a fitting cave.
const RIFT_RINGS := 14
## The figure stands this many cells off the water's edge, toward the
## camera, and for the "_far" shots FAR_CELLS (from, to) off the lake's
## middle; a lava shot stands LAVA_CELLS off the pool's well.
const SHORE_CELLS := 1
const FAR_CELLS := Vector2i(4,6)
const LAVA_CELLS := Vector2i(2,5)
const SPRING_CELLS := 2
## The review lamp over a pool (m).
const REVIEW_LIFT := 5.0
const REVIEW_RANGE := 16.0
const NO_CELL := Vector2i(2147483647,2147483647)
## Frames a far stand waits for its chunk at most.
const RESIDENT_FRAMES := 1200
## A stand behind the liquid scores past every one in front of it.
const FAR_SCORE := 1000.0
const OTHER := "other"
const OWN_ELEMENTS := [CaveWaters.WATER,CaveWaters.FLAME,CaveWaters.FROST]

var camera_side := Vector2.DOWN
var field: TerracedWorldGenerator.Field

func run() -> void:
	var biome := "grass"
	var tier := 2
	var element := OTHER
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
		elif argument.begins_with("--tier="): tier = int(argument.trim_prefix("--tier="))
		elif argument.begins_with("--element="): element = argument.trim_prefix("--element=")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/cave_waters")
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
	var rift := _fitting(tier,element)
	if rift.is_empty():
		push_error("No rift of tier %d element %s with fitting waters" % [tier,element])
		quit(1)
		return
	prefix = "%s_t%d_" % [element,tier]
	if (await _hall(rift)).is_empty():
		quit(1)
		return
	var up3 := CardinalFacing.screen_to_world(Vector2.UP)
	camera_side = -Vector2(up3.x,up3.z).normalized()
	field = TerracedWorldGenerator.Field.new(world.runtime.generator)
	var waters: CaveWaters = world.cave.waters
	print("cave ",world.cave.id," tier ",world.cave.tier," element ",world.cave.element," lakes ",waters.lakes.size()," traces ",waters.traces.size()," pools ",waters.pools.size())
	var lamp := _lamp()
	lamp.hide()
	await _lakes(waters,lamp)
	await _springs(waters,lamp)
	await _lava(waters,lamp)
	quit(0)

## The nearest ground rift of `tier` and `element` (OTHER: any but the
## elements with waters of their own) whose cave holds a lake (or, in a
## flame cave, a lava pool), {} without one.
func _fitting(tier: int, element: String) -> Dictionary:
	var generator: TerracedWorldGenerator = world.runtime.generator
	var seed := WorldSeed.create(world.seed_text)
	var rifts := generator.rift_sites()
	var metres := generator.cell_metres()
	var around: Vector3 = app.player.position
	var home := rifts.region_of(floori(around.x/metres),floori(around.z/metres))
	var found: Array[Dictionary] = []
	for dy in range(-RIFT_RINGS,RIFT_RINGS+1):
		for dx in range(-RIFT_RINGS,RIFT_RINGS+1):
			var rift := rifts.site(generator,home+Vector2i(dx,dy))
			if int(rift.kind)==TerrainRifts.NONE or int(rift.tier)!=tier or rift.mount!=TerrainRifts.GROUND: continue
			var own := str(rift.get("element",""))
			if (element==OTHER and OWN_ELEMENTS.has(own)) or (element!=OTHER and own!=element): continue
			found.append(rift)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.centre as Vector2).distance_to(Vector2(around.x,around.z))<(b.centre as Vector2).distance_to(Vector2(around.x,around.z)))
	for rift: Dictionary in found:
		var cave := CaveLayout.create(seed,str(rift.id),int(rift.tier),str(rift.get("element","")))
		if cave==null or cave.waters==null: continue
		var holds := not cave.waters.pools.is_empty() if element==CaveWaters.FLAME else not cave.waters.lakes.is_empty()
		if holds: return rift
	return {}

## The cave's lakes: the first hall lake from its shore, from across the hall,
## and the first side chamber's lake.
func _lakes(waters: CaveWaters, lamp: OmniLight3D) -> void:
	var hall := {}
	var side := {}
	for lake: Dictionary in waters.lakes:
		if str(lake.kind)=="hall" and hall.is_empty(): hall = lake
		if str(lake.kind)=="side" and side.is_empty(): side = lake
	if not hall.is_empty():
		var cells: Dictionary = hall.cells
		if await _stand_cell(_beside(cells,SHORE_CELLS,SHORE_CELLS+2)):
			await _shoot("lake_shore")
			await _lit(lamp,_middle(cells),int(hall.level),"lake_lit")
		if await _stand_cell(_beside(cells,FAR_CELLS.x,FAR_CELLS.y)): await _shoot("lake_far")
	if not side.is_empty() and await _stand_cell(_beside(side.cells,SHORE_CELLS,SHORE_CELLS+3)):
		await _shoot("chamber_shore")
		await _lit(lamp,_middle(side.cells),int(side.level),"chamber_lit")

## The first water spring: the figure beside its brook.
func _springs(waters: CaveWaters, lamp: OmniLight3D) -> void:
	for record: Dictionary in waters.traces:
		if bool(record.lava) or (record.cells as Array).size()<2: continue
		var cells := {}
		for cell: Vector2i in record.cells: cells[cell] = true
		print("spring from ",record.cells[0]," to ",record.cells[-1]," cells ",(record.cells as Array).size())
		if await _stand_cell(_beside(cells,SPRING_CELLS,SPRING_CELLS+2)):
			await _shoot("spring_shore")
			await _lit(lamp,_middle(cells),field.level(record.cells[0].x,record.cells[0].y),"spring_lit")
		return

## The first lava pool with its own light, near and from further off, and a
## flame cave's lava spring.
func _lava(waters: CaveWaters, lamp: OmniLight3D) -> void:
	if waters.pools.is_empty(): return
	var pool: Dictionary = waters.pools[0]
	var well := {pool.cell:true}
	print("lava lights in the world: ",_lights())
	var rings := []
	for ring in range(1,6):
		var counts := Vector3i.ZERO
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at: Vector2i = (pool.cell as Vector2i)+Vector2i(dx,dy)
				counts += Vector3i(int(world.cave.carved(at.x,at.y)),int(_bare(at)),int(_dry(at)))
		rings.append(counts)
	print("lava ring cells (carved, bare, dry) by distance 1..5: ",rings)
	if await _stand_cell(_beside(well,LAVA_CELLS.x,LAVA_CELLS.x+2)):
		print("lava lights beside the pool: ",_lights())
		await _shoot("lava_shore")
		# The same without the pool's own light: what the light adds.
		var lights := _lava_lights()
		for light: CaveLavaLight in lights:
			light.set_process(false)
			light.visible = false
		await _shoot("lava_unlit")
		for light: CaveLavaLight in lights: light.set_process(true)
		await _lit(lamp,pool.centre,int(pool.level),"lava_lit")
	if await _stand_cell(_beside(well,LAVA_CELLS.y,LAVA_CELLS.y+2)): await _shoot("lava_far")
	for record: Dictionary in waters.traces:
		if not bool(record.lava) or (record.cells as Array).size()<2: continue
		var cells := {}
		for cell: Vector2i in record.cells: cells[cell] = true
		if await _stand_cell(_beside(cells,LAVA_CELLS.x,LAVA_CELLS.x+2)): await _shoot("lava_spring")
		return

## The cave's lava lights standing in the world.
func _lights() -> int:
	return _lava_lights().size()

func _lava_lights() -> Array[CaveLavaLight]:
	var found: Array[CaveLavaLight] = []
	var open: Array[Node] = [world]
	while not open.is_empty():
		var node: Node = open.pop_back()
		if node is CaveLavaLight: found.append(node)
		open.append_array(node.get_children())
	return found

## A dry floor cell `from` to `to` cells (Chebyshev) off `cells` on the
## camera's side of their middle (the liquid lies behind the figure, in
## view), the one nearest that middle; else the one furthest toward the
## camera; NO_CELL without one.
func _beside(cells: Dictionary, from: int, to: int) -> Vector2i:
	var middle := _middle(cells)
	var best := NO_CELL
	var best_score := INF
	for cell: Vector2i in cells:
		for dy in range(-to,to+1):
			for dx in range(-to,to+1):
				var at := cell+Vector2i(dx,dy)
				if cells.has(at) or not _dry(at) or _distance(at,cells)<from: continue
				var offset := (Vector2(at)+Vector2(0.5,0.5))*CaveLayout.CELL-middle
				var side := offset.dot(camera_side)
				var score := offset.length() if side>0.0 else FAR_SCORE-side
				if score<best_score:
					best_score = score
					best = at
	return best

static func _distance(cell: Vector2i, cells: Dictionary) -> int:
	var nearest := 2147483647
	for other: Vector2i in cells: nearest = mini(nearest,maxi(absi(other.x-cell.x),absi(other.y-cell.y)))
	return nearest

## Whether the figure may stand on a cell: carved, no liquid on it or its
## four neighbours, none of the carved ones higher or lower than a step up
## (rock beside it is fine).
func _dry(cell: Vector2i) -> bool:
	if not _bare(cell): return false
	for side: Vector2i in DIRS:
		var next: Vector2i = cell+side
		if not world.cave.carved(next.x,next.y): continue
		if not _bare(next) or absi(field.level(next.x,next.y)-field.level(cell.x,cell.y))>CaveLayout.WALK_STEPS: return false
	return true

func _bare(cell: Vector2i) -> bool:
	var cave: CaveLayout = world.cave
	return cave.carved(cell.x,cell.y) and not field.is_water(cell.x,cell.y) and field.stream_info(cell.x,cell.y).is_empty() and not cave.waters.behind.has(cell)

static func _middle(cells: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for cell: Vector2i in cells: sum += (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
	return sum/maxf(float(cells.size()),1.0)

## The figure on the middle column of `cell`, false for NO_CELL.
func _stand_cell(cell: Vector2i) -> bool:
	if cell==NO_CELL:
		print("no dry floor to stand on")
		return false
	var column := TerrainEdits.column_at((float(cell.x)+0.5)*CaveLayout.CELL,(float(cell.y)+0.5)*CaveLayout.CELL)
	# The ground under the stand is resident first (a far jump: the runtime
	# reads settled before it has asked for the chunks round it).
	var at := Vector3((float(cell.x)+0.5)*CaveLayout.CELL,0.0,(float(cell.y)+0.5)*CaveLayout.CELL)
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(at))
	for frame in range(RESIDENT_FRAMES):
		if world.terrain.has(key): break
		app.player.position = Vector3(at.x,app.player.position.y,at.z)
		world.set_focus(app.player.position)
		await process_frame
	await _stand(column,world.authority.height(column))
	await _stand(column,world.authority.height(column))
	return true

## The review lamp over a point for one shot.
func _lit(lamp: OmniLight3D, centre: Vector2, level: int, shot: String) -> void:
	lamp.position = Vector3(centre.x,float(level)*STEP+REVIEW_LIFT,centre.y)
	lamp.show()
	await _shoot(shot)
	lamp.hide()

func _lamp() -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.omni_range = REVIEW_RANGE
	lamp.light_energy = LIGHT_ENERGY
	lamp.shadow_enabled = false
	world.add_child(lamp)
	return lamp
