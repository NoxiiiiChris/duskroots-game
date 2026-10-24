class_name CaveFinds
extends RefCounted
## What a natural cave holds (A4.8 caves, user 2026-10-10): its finds (ore
## veins, crystals in the rift's element, glowing fungi and plants), the
## light islands they make, the spots on its walls and the spots over open
## floor where a thread may hang. Built once per cave from the world seed,
## the rift's id and the cave's layout, so the server and every client hold
## the same list and a revisit, a reconnect or a load never rolls it again.
## Pure data, read-only after create.
##
## A find stands on one edit column and is a prop of its chunk
## (WorldPropField.place_finds). A mined vein is gone for good: its key lies
## in the cave's removed set (TerrainEdits), like every dissolved prop.
##
## Ores by depth (plan/world.md §3.2, user 2026-10-10): copper everywhere,
## iron from the second storey on, silver rare and in the lower half,
## Dämmererz only on the last storey of a hard cave.

const ORE := "ore"
const CRYSTAL := "crystal"
const FUNGUS := "fungus"
const PLANT := "plant"
const COPPER := "copper"
const IRON := "iron"
const SILVER := "silver"
const DUSK_ORE := "dusk_ore"
const ORES := [COPPER,IRON,SILVER,DUSK_ORE]
## Ore veins per cave by tier (from, to) and the units one vein yields.
const VEINS := [Vector2i(2,3),Vector2i(4,6),Vector2i(8,12)]
const UNITS := Vector2i(4,16)
## From the second storey on a vein is iron with this share, in the lower
## half silver with that one; a hard cave's last storey holds DUSK_VEINS of
## Dämmererz.
const IRON_SHARE := 0.55
const SILVER_SHARE := 0.2
const DUSK_VEINS := Vector2i(1,2)
## The share of halls and of side chambers that hold a light island (a
## crystal, a fungus or a plant); descents stay dark.
const HALL_LIGHT_SHARE := 0.5
const SIDE_LIGHT_SHARE := 1.0/3.0
## How far a find's light keeps the dark off (m): the island a lurking
## hunter backs away from. Dämmererz glows weakly; the way back's gate
## (the arrival hall) is an island of its own.
const LIGHT := {CRYSTAL:4.0,FUNGUS:3.0,PLANT:3.0}
const DUSK_LIGHT := 2.0
const GATE_LIGHT := 4.0
const GATE := "gate"
## Finds keep this far from the arrival and the way back (m).
const ARRIVAL_CLEAR := 3.0
## A wall find stands this far inside its cell from the wall's face (m):
## clear of the rock's rounded relief, which reaches into the cell.
const WALL_INSET := 0.75
## Thread spots per room by its kind.
const THREADS := {CaveLayout.HALL:2,CaveLayout.SIDE:1}
const KEY := "find:%s:%d,%d"
const CHUNK := ChunkRuntimeCoordinator.CHUNK_METRES

var layout: CaveLayout
## [{key, kind, ore ("" unless a vein), element, x, z (m), cell, level
## (steps), room, storey, units (a vein's yield), light (m, 0: none), normal
## (the wall's it stands at, ZERO on open floor), seed}] in build order.
var finds: Array[Dictionary] = []
## Spots on the cave's walls: [{x, z (m, on the wall's face), normal (into
## the cave), cell (the floor cell before it), level, room, storey}].
var walls: Array[Dictionary] = []
## Spots over open floor (every neighbour is floor) where a thread may hang
## above the picture: [{x, z, cell, level, room, storey}].
var threads: Array[Dictionary] = []
var _by_key := {}
var _by_chunk := {}

## The finds of `cave` (its id and element are the layout's), or null.
static func create(seed: WorldSeed, cave: CaveLayout) -> CaveFinds:
	if seed==null or cave==null or cave.id.is_empty(): return null
	var result := CaveFinds.new()
	result.layout = cave
	var rng := RandomNumberGenerator.new()
	rng.seed = seed.domain_hash("cave-finds","%s|%d" % [cave.id,cave.tier]).substr(0,15).hex_to_int()
	result._build(rng)
	return result

func by_key(key: String) -> Dictionary:
	return _by_key.get(key,{})

## The finds standing in a chunk.
func in_chunk(chunk: Vector2i) -> Array:
	return _by_chunk.get(chunk,[])

static func chunk_of(find: Dictionary) -> Vector2i:
	return Vector2i(floori(float(find.x)/CHUNK),floori(float(find.z)/CHUNK))

## The finds still standing: without those `edits` lists as removed.
func left(edits: TerrainEdits) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for find: Dictionary in finds:
		if edits==null or not edits.is_removed(chunk_of(find),str(find.key)): result.append(find)
	return result

## The cave's light islands: [{centre (m), radius (m), source (a find's key,
## GATE or a lava pool's key)}], of the finds still standing, the way back's
## gate and the lava pools' light (CaveWaters.pools).
func lights(edits: TerrainEdits) -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"centre":layout.exit_centre,"radius":GATE_LIGHT,"source":GATE}]
	if layout.waters!=null:
		for pool: Dictionary in layout.waters.pools: result.append({"centre":pool.centre,"radius":float(pool.radius),"source":str(pool.key)})
	for find: Dictionary in left(edits):
		if float(find.light)>0.0: result.append({"centre":Vector2(find.x,find.z),"radius":float(find.light),"source":str(find.key)})
	return result

func _build(rng: RandomNumberGenerator) -> void:
	var storeys := int(CaveLayout.TIERS[layout.tier].storeys)
	# room -> its floor cells at walls ([cell, side]) and its open ones.
	var edges := {}
	var open := {}
	var by_storey := {}
	for index in range(layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		# A boss hall and its anteroom hold none (their room plan brings its own).
		if int(room.kind) in [CaveLayout.LANDING,CaveLayout.BOSS,CaveLayout.ANTE]: continue
		_survey(index,room,edges,open)
		if not by_storey.has(int(room.storey)): by_storey[int(room.storey)] = []
		by_storey[int(room.storey)].append(index)
	var taken := {}
	# Ore veins: handed out storey by storey from the deepest up, so depth pays.
	var veins := rng.randi_range(VEINS[layout.tier].x,VEINS[layout.tier].y)
	var dusk := rng.randi_range(DUSK_VEINS.x,DUSK_VEINS.y) if layout.tier==CaveLayout.TIER_COUNT-1 else 0
	for vein in range(veins):
		var storey := storeys-1-vein%storeys
		var ore := COPPER
		if storey==storeys-1 and vein/storeys<dusk: ore = DUSK_ORE
		elif storey>=1:
			var roll := rng.randf()
			if storey*2>=storeys and roll<SILVER_SHARE: ore = SILVER
			elif roll<SILVER_SHARE+IRON_SHARE: ore = IRON
		var rooms: Array = by_storey.get(storey,[])
		if rooms.is_empty(): continue
		var units := rng.randi_range(UNITS.x,UNITS.y)
		# A room whose walls are taken (a lake's, a stream's or the lava's
		# reach) passes the vein to the next of its storey.
		var first := rng.randi_range(0,rooms.size()-1)
		for offset in range(rooms.size()):
			if _at_wall(rng,int(rooms[(first+offset)%rooms.size()]),edges,taken,ORE,ore,units,DUSK_LIGHT if ore==DUSK_ORE else 0.0): break
	# Light islands: a crystal at a wall, a fungus or a plant on open floor.
	for index: int in edges:
		var room: Dictionary = layout.rooms[index]
		var share := HALL_LIGHT_SHARE if int(room.kind)==CaveLayout.HALL else SIDE_LIGHT_SHARE
		var roll := rng.randf()
		var pick := rng.randi_range(0,2)
		if roll>=share: continue
		if pick==0: _at_wall(rng,index,edges,taken,CRYSTAL,"",0,LIGHT[CRYSTAL])
		else: _on_floor(rng,index,open,taken,FUNGUS if pick==1 else PLANT)
	for index: int in edges:
		var room: Dictionary = layout.rooms[index]
		for entry: Array in edges[index]:
			var cell: Vector2i = entry[0]
			var side: Vector2i = entry[1]
			if taken.has(cell): continue
			var face := (Vector2(cell)+Vector2(0.5,0.5)+Vector2(side)*0.5)*CaveLayout.CELL
			walls.append({"x":face.x,"z":face.y,"normal":-Vector2(side),"cell":cell,"level":layout.level(cell.x,cell.y),"room":index,"storey":int(room.storey)})
		var free: Array = (open[index] as Array).filter(func(cell: Vector2i) -> bool: return not taken.has(cell))
		for thread in range(int(THREADS[int(room.kind)])):
			if free.is_empty(): break
			var cell: Vector2i = free.pop_at(rng.randi_range(0,free.size()-1))
			var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
			threads.append({"x":middle.x,"z":middle.y,"cell":cell,"level":layout.level(cell.x,cell.y),"room":index,"storey":int(room.storey)})

## Sorts a room's floor cells (those on its own level, off every liquid's
## reach: CaveWaters.wet) into the ones at a wall and the open ones, row by
## row.
func _survey(index: int, room: Dictionary, edges: Dictionary, open: Dictionary) -> void:
	edges[index] = []
	open[index] = []
	var centre: Vector2 = room.centre
	var reach := float(room.radius)*(1.0+CaveLayout.WOBBLE)
	var low := Vector2i(floori((centre.x-reach)/CaveLayout.CELL),floori((centre.y-reach)/CaveLayout.CELL))
	var high := Vector2i(floori((centre.x+reach)/CaveLayout.CELL),floori((centre.y+reach)/CaveLayout.CELL))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			if not layout.carved(x,y) or layout.level(x,y)!=int(room.level): continue
			if layout.waters!=null and layout.waters.wet(Vector2i(x,y)): continue
			var middle := (Vector2(x,y)+Vector2(0.5,0.5))*CaveLayout.CELL
			if middle.distance_to(centre)>reach: continue
			if middle.distance_to(layout.exit_centre)<ARRIVAL_CLEAR or middle.distance_to(layout.arrival)<ARRIVAL_CLEAR: continue
			var sides := layout.wall_sides(x,y)
			if not sides.is_empty():
				(edges[index] as Array).append([Vector2i(x,y),sides[0]])
				continue
			var level := true
			for dy in range(-1,2):
				for dx in range(-1,2):
					if not layout.carved(x+dx,y+dy) or layout.level(x+dx,y+dy)!=int(room.level): level = false
			if level: (open[index] as Array).append(Vector2i(x,y))

## A find at the foot of one of the room's walls that face the view
## (TerrainRifts.VIEW_SIDE; user 2026-10-10), none (false) when every such
## cell is taken.
func _at_wall(rng: RandomNumberGenerator, index: int, edges: Dictionary, taken: Dictionary, kind: String, ore: String, units: int, light: float) -> bool:
	var free: Array = []
	for entry: Array in edges[index]:
		var at_cell: Vector2i = entry[0]
		if taken.has(at_cell): continue
		# Only at a wall whose face looks at the camera, so the find is seen whole.
		for wall: Vector2i in layout.wall_sides(at_cell.x,at_cell.y):
			if -wall.x*TerrainRifts.VIEW_SIDE.x-wall.y*TerrainRifts.VIEW_SIDE.y>0:
				free.append([at_cell,wall])
				break
	var roll := rng.randi()
	if free.is_empty(): return false
	var entry: Array = free[roll%free.size()]
	var cell: Vector2i = entry[0]
	var side: Vector2i = entry[1]
	var at := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL+Vector2(side)*(CaveLayout.CELL*0.5-WALL_INSET)
	_add(rng,index,cell,taken,kind,ore,units,light,at,-Vector2(side))
	return true

func _on_floor(rng: RandomNumberGenerator, index: int, open: Dictionary, taken: Dictionary, kind: String) -> void:
	var free: Array = (open[index] as Array).filter(func(cell: Vector2i) -> bool: return not taken.has(cell))
	var roll := rng.randi()
	if free.is_empty(): return
	var cell: Vector2i = free[roll%free.size()]
	_add(rng,index,cell,taken,kind,"",0,LIGHT[kind],(Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL,Vector2.ZERO)

func _add(rng: RandomNumberGenerator, index: int, cell: Vector2i, taken: Dictionary, kind: String, ore: String, units: int, light: float, at: Vector2, normal: Vector2) -> void:
	taken[cell] = true
	# The middle of the edit column it stands on.
	var column := TerrainEdits.column_at(at.x,at.y)
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	var find := {"key":KEY % [kind if ore.is_empty() else ore,cell.x,cell.y],"kind":kind,"ore":ore,"element":layout.element,
		"x":middle.x,"z":middle.y,"cell":cell,"level":layout.level(cell.x,cell.y),"room":index,"storey":int(layout.rooms[index].storey),
		"units":units,"light":light,"normal":normal,"seed":rng.randi()}
	finds.append(find)
	_by_key[find.key] = find
	var chunk := chunk_of(find)
	if not _by_chunk.has(chunk): _by_chunk[chunk] = []
	(_by_chunk[chunk] as Array).append(find)
