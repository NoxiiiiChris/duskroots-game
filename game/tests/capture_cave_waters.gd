extends "res://tests/capture_tunnels.gd"
## Cave waters review tool (A4.8 cave waters; not a test): MOCKUPS in a real
## cave for the user's decisions before anything is built. Caves have no
## liquid source yet, so the basins are dug by direct edits and the liquid is
## laid into the water model's state by hand (as capture_underground_water's
## cave stage); the shapes are placeholders for the look, not the generation.
##   lake_shore, lake_lit      a lake in part of a low hall, a dry shore round
##                             it, shallow at the rim and deep in the middle
##   lake_far                  the figure across the hall: what the cave keeps
##                             of the lake once the light has left it
##   spring_shore, spring_lit  water welling out at a wall's foot, running as
##                             a stream across the floor into the lake
##   chamber_shore, chamber_lit  a side chamber flooded as a whole
##   lava_dark, lava_dark_far  a lava pool in a deep room, its glow only
##   lava_light, lava_light_far  the same with a real warm light over it
## "_lit": under a plain white review lamp (not the game's look).
## Usage: Godot --path game --script res://tests/capture_cave_waters.gd -- [--biome=<biome>] [--tier=<0..2>]
## Writes artifacts/cave_waters/<shot>.png (1280x800).

## A lake's radius as a share of its hall's, how far its centre lies toward
## the far wall (share of the hall's radius), its deepest bed under the
## water (steps) and its outline's lobes (amplitudes of 3 and 5 round).
const LAKE_SHARE := 0.5
const LAKE_TOWARD := -0.15
const LAKE_DEEP := 6
const LAKE_LOBES := Vector2(0.12,0.07)
## The bed falls one step per this many metres in from the shore.
const BED_METRES := 0.5
## A flooded side chamber: the share of its radius under water.
const CHAMBER_SHARE := 0.8
## A lava pool: radius share and the least radius (m), its bed under the
## melt (steps).
const LAVA_SHARE := 0.42
const LAVA_LEAST := 2.6
const LAVA_DEEP := 2
## The spring's stream: width (columns) and its bed under the floor (steps).
const SPRING_WIDTH := 2
const SPRING_BED := 1
## The figure stands this far (m) outside a pool's rim, on dry floor found
## within FLOOR_SEARCH columns and LEVEL_SLACK steps of the pool's floor;
## for the "_far" shots between FAR_METRES (from, to) beyond its rim, out of
## the figure's own light (7 m).
const SHORE_METRES := 1.5
const SHORE_STAND := 3
const FLOOR_SEARCH := 12
const LEVEL_SLACK := 3
const FAR_METRES := Vector2(7.5,12.0)
const NO_SPOT := Vector2i(2147483647,2147483647)
## The mock lava light: colour, energy, range over the pool's radius, height
## over the melt (m).
const LAVA_LIGHT_COLOUR := Color(1.0,0.52,0.2)
const LAVA_LIGHT_ENERGY := 1.6
const LAVA_LIGHT_REACH := 4.0
const LAVA_LIGHT_LIFT := 1.0
## The review lamp over a pool (m).
const REVIEW_LIFT := 5.0
const REVIEW_RANGE := 16.0
const MAX_STEPS := 80

var up_dir := Vector2i(0,-1)
## Every column under a mockup's liquid (no stand there).
var wet := {}

func run() -> void:
	var biome := "grass"
	var want_tier := 2
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
		elif argument.begins_with("--tier="): want_tier = int(argument.trim_prefix("--tier="))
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
	var rift := {}
	for tier: int in [want_tier,2,1,0]:
		rift = _find(world.runtime.generator,app.player.position,tier,TerrainRifts.GROUND)
		if not rift.is_empty(): break
	if rift.is_empty():
		push_error("No rift found")
		quit(1)
		return
	# The rift with its interact prompt, before the way in (a bug report of
	# the user's, 2026-10-17: the prompt drawn behind the tear).
	var origin: Vector3 = rift.origin
	var side := CardinalFacing.screen_to_world(Vector2.LEFT)*2.2
	await _visit(Vector2(origin.x+side.x,origin.z+side.z),roundi(origin.y/STEP))
	await _shoot("rift_prompt")
	if (await _hall(rift)).is_empty():
		quit(1)
		return
	await _mockups()
	quit(0)

## Picks the rooms, digs every basin and channel, lays the liquid, shoots.
func _mockups() -> void:
	var layout: CaveLayout = world.cave
	print("cave ",layout.id," tier ",layout.tier," element ",layout.element," rooms ",layout.rooms.size())
	var up3 := CardinalFacing.screen_to_world(Vector2.UP)
	var best := -2.0
	for dir: Vector2i in DIRS:
		var along := Vector2(dir).dot(Vector2(up3.x,up3.z).normalized())
		if along>best:
			best = along
			up_dir = dir
	var picks := _pick_rooms(layout)
	print("picks ",picks)
	var lake := _pool(layout.rooms[int(picks.lake)],LAKE_SHARE,0.0,LAKE_DEEP,LAKE_TOWARD)
	var chamber := {} if int(picks.chamber)<0 else _pool(layout.rooms[int(picks.chamber)],CHAMBER_SHARE,0.0,LAKE_DEEP,0.0)
	var lava := _pool(layout.rooms[int(picks.lava)],LAVA_SHARE,LAVA_LEAST,LAVA_DEEP,LAKE_TOWARD)
	var spring := _spring(lake)
	# Every edit lies within the authority's reach of the figure's feet.
	for pool: Dictionary in [lake,chamber,lava]:
		if pool.is_empty(): continue
		await _stand(TerrainEdits.column_at(float(pool.centre.x),float(pool.centre.y)),int(pool.level))
		await _cut(pool.beds,"soft")
	if not spring.is_empty():
		await _stand(spring.path[(spring.path as Array).size()/2],int(lake.level))
		await _cut(spring.beds,"hard")
	_lay_all(lake,chamber,lava,spring)
	await _settle()
	for pool: Dictionary in [lake,chamber,lava,spring]: wet.merge(pool.get("beds",{}))
	var lamp := _lamp()
	lamp.hide()
	var camera_side := Vector2(-up_dir)
	# The lake, then what is kept of it from across the hall.
	if await _stand_on(_shore(lake,camera_side),int(lake.level)):
		await _shoot("lake_shore")
		await _lit(lamp,lake,"lake_lit")
	if not spring.is_empty() and await _stand_on(_floor_near(spring.foot-up_dir*2+Vector2i(-up_dir.y,up_dir.x)*SHORE_STAND,int(lake.level)),int(lake.level)):
		await _shoot("spring_shore")
		await _lit(lamp,lake,"spring_lit")
	if await _stand_on(_far(lake),int(lake.level)): await _shoot("lake_far")
	if not chamber.is_empty():
		var room: Dictionary = layout.rooms[int(picks.chamber)]
		var mouth := ((layout.rooms[int(room.from)].centre as Vector2)-(room.centre as Vector2)).normalized()
		if await _stand_on(_shore(chamber,mouth),int(chamber.level)):
			await _shoot("chamber_shore")
			await _lit(lamp,chamber,"chamber_lit")
	var glow := OmniLight3D.new()
	glow.light_color = LAVA_LIGHT_COLOUR
	glow.light_energy = LAVA_LIGHT_ENERGY
	glow.omni_range = float(lava.radius)+LAVA_LIGHT_REACH
	glow.shadow_enabled = false
	glow.light_specular = 0.0
	glow.position = Vector3(float(lava.centre.x),float(int(lava.level)-1)*STEP+LAVA_LIGHT_LIFT,float(lava.centre.y))
	world.add_child(glow)
	glow.hide()
	if await _stand_on(_shore(lava,camera_side),int(lava.level)):
		await _shoot("lava_dark")
		glow.show()
		await _shoot("lava_light")
	if await _stand_on(_far(lava),int(lava.level)):
		glow.show()
		await _shoot("lava_light_far")
		glow.hide()
		await _shoot("lava_dark_far")

## The rooms the mockups use: {lake, chamber, lava} (room indexes; chamber
## -1 without a side chamber to flood). Never the arrival hall; never the
## deepest hall of a medium or hard cave (the warden's chamber).
func _pick_rooms(layout: CaveLayout) -> Dictionary:
	var deepest := -1
	for index in range(1,layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		if int(room.kind)==CaveLayout.HALL and (deepest<0 or int(room.level)<int(layout.rooms[deepest].level)): deepest = index
	var reserved := deepest if layout.tier>=1 else -1
	var lake := -1
	var lava := -1
	var chamber := -1
	for index in range(1,layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		if index==reserved or int(room.kind)==CaveLayout.LANDING: continue
		if int(room.kind)==CaveLayout.HALL and (lake<0 or int(room.level)<int(layout.rooms[lake].level)): lake = index
	for index in range(1,layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		if index==reserved or index==lake or int(room.kind)==CaveLayout.LANDING: continue
		if int(room.kind)==CaveLayout.SIDE and (chamber<0 or int(room.storey)<int(layout.rooms[chamber].storey)): chamber = index
	for index in range(1,layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		if index in [reserved,lake,chamber] or int(room.kind)==CaveLayout.LANDING: continue
		if lava<0 or int(room.level)<int(layout.rooms[lava].level): lava = index
	if lake<0: lake = deepest if deepest>0 else 0
	if lava<0: lava = lake
	return {"lake":lake,"chamber":chamber,"lava":lava}

## A pool in `room`: its rounded outline round a centre moved `toward` of the
## room's radius to the far wall, `share` of the room's radius wide (at least
## `least` m); the floor's columns inside sink under the liquid's level (one
## step under the floor), deeper toward the middle, to at most `deep` steps
## under it. {centre (m), radius (m), level (the floor's steps), beds
## (column -> bed steps)}, {} without a room.
func _pool(room: Dictionary, share: float, least: float, deep: int, toward: float) -> Dictionary:
	if room.is_empty(): return {}
	var level := int(room.level)
	var radius := maxf(float(room.radius)*share,least)
	var centre: Vector2 = (room.centre as Vector2)+Vector2(up_dir)*float(room.radius)*toward
	var phase := float(room.phase)
	var reach := ceili(radius*(1.0+LAKE_LOBES.x+LAKE_LOBES.y)/COLUMN)+1
	var middle := TerrainEdits.column_at(centre.x,centre.y)
	var beds := {}
	for dz in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var column := middle+Vector2i(dx,dz)
			var offset := (Vector2(column)+Vector2(0.5,0.5))*COLUMN-centre
			var rim := radius*(1.0+LAKE_LOBES.x*sin(3.0*offset.angle()+phase)+LAKE_LOBES.y*sin(5.0*offset.angle()+phase*1.7))
			var inside := rim-offset.length()
			if inside<=0.0 or world.authority.height(column)!=level: continue
			beds[column] = level-1-clampi(1+floori(inside/BED_METRES),1,deep)
	print("pool in room level ",level," r ",radius," columns ",beds.size())
	return {"centre":centre,"radius":radius,"level":level,"beds":beds}

## A spring at the far wall's foot beyond `lake`, its stream channel down to
## the lake's rim: {foot (column), beds (column -> bed), path (columns from
## the wall in order)}, {} without a wall.
func _spring(lake: Dictionary) -> Dictionary:
	if lake.is_empty(): return {}
	var level := int(lake.level)
	var from := TerrainEdits.column_at(float(lake.centre.x),float(lake.centre.y))
	var wall := _wall_from(from,up_dir,level)
	if wall==from: return {}
	var across := Vector2i(-up_dir.y,up_dir.x)
	var beds := {}
	var path: Array[Vector2i] = []
	var at := wall-up_dir
	for i in range(MAX_STEPS):
		if (lake.beds as Dictionary).has(at): break
		for side in range(SPRING_WIDTH):
			var column := at+across*side
			if world.authority.height(column)==level: beds[column] = level-SPRING_BED
		path.append(at)
		at -= up_dir
	return {"foot":wall-up_dir,"beds":beds,"path":path}

## Lowers the columns to their beds by one direct edit.
func _cut(beds: Dictionary, style: String) -> void:
	if beds.is_empty(): return
	var targets := []
	for column: Vector2i in beds: targets.append([column.x,column.y,int(beds[column])])
	serial += 1
	var result: Dictionary = world.submit_edit({"intent_id":"cavewater:%d" % serial,"actor":ACTOR,"op":"set","center":[targets[0][0],targets[0][1]],"size":1,
		"style":style,"base_revision":world.authority.revision(),"targets":targets,"fit":"cut"})
	print("cut ",result.ok," ",result.reason," columns ",targets.size())
	await _settle()

## Lays every mockup's liquid into the model's state by hand (caves have no
## source yet) and re-meshes their chunks.
func _lay_all(lake: Dictionary, chamber: Dictionary, lava: Dictionary, spring: Dictionary) -> void:
	var water: TerrainWater = world.water
	water.columns.clear()
	water.below.clear()
	var chunks := {}
	for pair: Array in [[lake,0],[chamber,0],[lava,TerrainWater.FLAG_LAVA]]:
		var pool: Dictionary = pair[0]
		if pool.is_empty(): continue
		var flag := TerrainWater.FLAG_POOL|int(pair[1])
		for column: Vector2i in pool.beds:
			water.columns[column] = Vector4i(int(pool.level)-1,int(pool.beds[column]),flag,0)
			chunks[TerrainEdits.chunk_of(column)] = true
	if not spring.is_empty():
		var flow := TerrainWater.direction_index(Vector2(-up_dir))<<TerrainWater.DIR_SHIFT
		var along := 0
		var across := Vector2i(-up_dir.y,up_dir.x)
		for at: Vector2i in spring.path:
			for side in range(SPRING_WIDTH):
				var column: Vector2i = at+across*side
				if not (spring.beds as Dictionary).has(column): continue
				var bed := int(spring.beds[column])
				water.columns[column] = Vector4i(bed,bed,flow,along)
				chunks[TerrainEdits.chunk_of(column)] = true
			along += 1
	for chunk: Vector2i in chunks:
		var coord := ChunkCoord.create(chunk.x,chunk.y)
		world.rebuilds.mark_dirty(ChunkRuntimeCoordinator.key_for(coord),world.rebuilds.all_cells(coord))

## A dry floor column on a pool's shore, `side` of its centre (a unit
## vector), NO_SPOT without one.
func _shore(pool: Dictionary, side: Vector2) -> Vector2i:
	if pool.is_empty(): return NO_SPOT
	var at: Vector2 = (pool.centre as Vector2)+side*(float(pool.radius)+SHORE_METRES)
	return _floor_near(TerrainEdits.column_at(at.x,at.y),int(pool.level))

## The nearest dry floor column to `target` within FLOOR_SEARCH columns that
## lies within LEVEL_SLACK steps of `level` with its four neighbours walkable
## (no wall, no pool): NO_SPOT without one.
func _floor_near(target: Vector2i, level: int) -> Vector2i:
	for ring in range(FLOOR_SEARCH+1):
		for dz in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dz))!=ring: continue
				var column := target+Vector2i(dx,dz)
				if _dry_floor(column,level): return column
	return NO_SPOT

func _dry_floor(column: Vector2i, level: int) -> bool:
	if wet.has(column) or absi(world.authority.height(column)-level)>LEVEL_SLACK: return false
	for side: Vector2i in DIRS:
		if wet.has(column+side) or absi(world.authority.height(column+side)-world.authority.height(column))>CaveLayout.WALK_STEPS: return false
	return true

## A dry floor column FAR_METRES beyond a pool's rim (outside the figure's
## light), the one nearest the camera's side: NO_SPOT without one.
func _far(pool: Dictionary) -> Vector2i:
	if pool.is_empty(): return NO_SPOT
	var centre: Vector2 = pool.centre
	var inner := float(pool.radius)+FAR_METRES.x
	var outer := float(pool.radius)+FAR_METRES.y
	var middle := TerrainEdits.column_at(centre.x,centre.y)
	var reach := ceili(outer/COLUMN)
	var best := NO_SPOT
	var best_side := -INF
	for dz in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var column := middle+Vector2i(dx,dz)
			var offset := (Vector2(column)+Vector2(0.5,0.5))*COLUMN-centre
			if offset.length()<inner or offset.length()>outer or not _dry_floor(column,int(pool.level)): continue
			var side := offset.normalized().dot(Vector2(-up_dir))
			if side>best_side:
				best_side = side
				best = column
	return best

## The figure on `column` (its own floor), false for NO_SPOT.
func _stand_on(column: Vector2i, level: int) -> bool:
	if column==NO_SPOT:
		print("no floor to stand on near level ",level)
		return false
	await _stand(column,world.authority.height(column))
	return true

## The review lamp over a pool for one shot.
func _lit(lamp: OmniLight3D, pool: Dictionary, shot: String) -> void:
	lamp.position = Vector3(float(pool.centre.x),float(pool.level)*STEP+REVIEW_LIFT,float(pool.centre.y))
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
