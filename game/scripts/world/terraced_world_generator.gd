class_name TerracedWorldGenerator
extends RefCounted
## Terrain v3: stepped terraces on a 0.5 m height grid. Broad 1.5 m bands
## come from the R4 v1 height field plus a seeded detail term; small seeded
## mounds add 0.5 m steps inside a band, so edges are 0.5, 1.0, 1.5 m or
## more. Small steps are climbable, cliffs (>= 1.5 m) get deterministic
## ramps, water fills the lowest band. Pure data like v1: no scene, asset or
## global RNG owner.

const VERSION := 3
const CONTRACT := "r4-terrace-v3"
const STEP_MM := 500
const BAND_STEPS := 3
const BAND_MM := STEP_MM*BAND_STEPS
const BAND_MIN := -1
const BAND_MAX := 3
const DETAIL_CELLS := 10
const MOUND_CELLS := 6
## Mound field (0..1000) above which a cell rises one 0.5 m step.
const MOUND_THRESHOLD := 640
## Terrace value below which the lowest level holds water / deep water.
const WATER_MM := -400
const DEEP_MM := -900
const RAMP_ODDS := 4
const DIRS := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}
const OPPOSITE := {"n":"s","e":"w","s":"n","w":"e"}
const SIDES := {"n":["e","w"],"s":["e","w"],"e":["n","s"],"w":["n","s"]}

var _base: HierarchicalWorldGenerator
var _seed: WorldSeed
var _world := ""
var _config: WorldGenerationConfig

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld") -> TerracedWorldGenerator:
	var base := HierarchicalWorldGenerator.create(seed,config,world)
	if base==null: return null
	var generator := TerracedWorldGenerator.new()
	generator._base = base
	generator._seed = WorldSeed.create(seed.value)
	generator._world = world
	generator._config = WorldGenerationConfig.from_data(config.as_data())
	return generator

func valid() -> bool:
	return _base!=null and _base.valid()

func identity() -> String:
	if not valid(): return ""
	return _seed.domain_hash("generator",CONTRACT+"|"+str(VERSION)+"|"+_base.identity())

## Per-call memo so neighbourhood rules stay pure and thread-local.
class Field:
	var owner: TerracedWorldGenerator
	var regions := {}
	var details := {}
	var raw := {}
	var levels := {}
	var water := {}
	var mounds := {}
	var bands := {}
	var candidates := {}
	var ramps := {}

	func _init(generator: TerracedWorldGenerator) -> void:
		owner = generator

	func region(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if not regions.has(key): regions[key] = owner._base._region_height(x,y)
		return regions[key]

	func detail(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if not details.has(key):
			var digest := owner._seed.domain_hash("terrace-detail",CONTRACT+"|"+owner._world+"|"+str(x)+","+str(y))
			details[key] = digest.substr(0,7).hex_to_int()%17*250-2000
		return details[key]

	## Terrace value in mm at the cell's north-west vertex.
	func value(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if raw.has(key): return raw[key]
		var size := HierarchicalWorldGenerator.REGION_CELLS
		var rx := ChunkCoord.floor_div(x,size)
		var ry := ChunkCoord.floor_div(y,size)
		var height := HierarchicalWorldGenerator._blend(region(rx,ry),region(rx+1,ry),region(rx,ry+1),region(rx+1,ry+1),
			posmod(x,size),posmod(y,size),size)
		var dx := ChunkCoord.floor_div(x,DETAIL_CELLS)
		var dy := ChunkCoord.floor_div(y,DETAIL_CELLS)
		var fine := HierarchicalWorldGenerator._blend(detail(dx,dy),detail(dx+1,dy),detail(dx,dy+1),detail(dx+1,dy+1),
			posmod(x,DETAIL_CELLS),posmod(y,DETAIL_CELLS),DETAIL_CELLS)
		# Amplified so the v1 relief spans several 1.5 m terraces.
		raw[key] = ChunkCoord.floor_div(height*15+fine*12,8)
		return raw[key]

	func raw_band(x: int, y: int) -> int:
		return clampi(ChunkCoord.floor_div(value(x,y),BAND_MM),BAND_MIN,BAND_MAX)

	## One-cell pillars, pits, ridges and trenches are removed on both grids
	## so every edge has a readable run of at least two cells.
	static func _despeckle(own: int, a: int, b: int) -> int:
		return maxi(a,b) if own>maxi(a,b) else (mini(a,b) if own<mini(a,b) else own)

	func band(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if bands.has(key): return bands[key]
		var own := raw_band(x,y)
		for axis: Array in [["n","s"],["e","w"]]:
			own = _despeckle(own,raw_band(x+DIRS[axis[0]].x,y+DIRS[axis[0]].y),raw_band(x+DIRS[axis[1]].x,y+DIRS[axis[1]].y))
		bands[key] = own
		return own

	func mound(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if not mounds.has(key):
			var digest := owner._seed.domain_hash("terrace-mound",CONTRACT+"|"+owner._world+"|"+str(x)+","+str(y))
			mounds[key] = digest.substr(0,7).hex_to_int()%1001
		return mounds[key]

	func raw_steps(x: int, y: int) -> int:
		var mx := ChunkCoord.floor_div(x,MOUND_CELLS)
		var my := ChunkCoord.floor_div(y,MOUND_CELLS)
		var field := HierarchicalWorldGenerator._blend(mound(mx,my),mound(mx+1,my),mound(mx,my+1),mound(mx+1,my+1),
			posmod(x,MOUND_CELLS),posmod(y,MOUND_CELLS),MOUND_CELLS)
		# Water and its banks stay flat so shores read cleanly.
		var dry := not is_water(x,y)
		for dir: String in DIRS: dry = dry and not is_water(x+DIRS[dir].x,y+DIRS[dir].y)
		return band(x,y)*BAND_STEPS+(1 if dry and field>MOUND_THRESHOLD else 0)

	## Height in 0.5 m steps.
	func level(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if levels.has(key): return levels[key]
		var own := raw_steps(x,y)
		if not is_water(x,y):
			for axis: Array in [["n","s"],["e","w"]]:
				own = _despeckle(own,raw_steps(x+DIRS[axis[0]].x,y+DIRS[axis[0]].y),raw_steps(x+DIRS[axis[1]].x,y+DIRS[axis[1]].y))
		levels[key] = own
		return own

	func is_water(x: int, y: int) -> bool:
		var key := Vector2i(x,y)
		if not water.has(key): water[key] = band(x,y)==BAND_MIN and value(x,y)<WATER_MM
		return water[key]

	## Deep water keeps a full ring of wadeable water around it.
	func is_deep(x: int, y: int) -> bool:
		if not is_water(x,y) or value(x,y)>=DEEP_MM: return false
		for dx in range(-1,2):
			for dy in range(-1,2):
				if not is_water(x+dx,y+dy): return false
		return true

	## Direction a cell could ramp up to, before neighbour arbitration. Only
	## cliffs (1.0 to 1.5 m) get ramps; 0.5 m steps are simply climbed.
	func candidate(x: int, y: int) -> String:
		var key := Vector2i(x,y)
		if candidates.has(key): return candidates[key]
		var result := ""
		var own := level(x,y)
		if not is_water(x,y):
			for dir: String in DIRS:
				var d: Vector2i = DIRS[dir]
				var back: Vector2i = DIRS[OPPOSITE[dir]]
				var rise := level(x+d.x,y+d.y)-own
				if rise<2 or rise>BAND_STEPS or is_water(x+d.x,y+d.y): continue
				if level(x+back.x,y+back.y)!=own or is_deep(x+back.x,y+back.y): continue
				var sides_ok := true
				for side: String in SIDES[dir]:
					if level(x+DIRS[side].x,y+DIRS[side].y)>own: sides_ok = false
				if not sides_ok: continue
				var digest := owner._seed.domain_hash("terrace-ramp",CONTRACT+"|"+owner._world+"|"+str(x)+","+str(y))
				if digest.substr(0,7).hex_to_int()%RAMP_ODDS==0: result = dir
				break
		candidates[key] = result
		return result

	## Ramp direction or "". Perpendicular neighbour ramps cancel each other so
	## no shared edge ever has crossing heights.
	func ramp(x: int, y: int) -> String:
		var key := Vector2i(x,y)
		if ramps.has(key): return ramps[key]
		var dir := candidate(x,y)
		if not dir.is_empty():
			for side: String in SIDES[dir]:
				var other := candidate(x+DIRS[side].x,y+DIRS[side].y)
				if not other.is_empty() and other!=dir: dir = ""
		ramps[key] = dir
		return dir

	func biome(x: int, y: int) -> String:
		if is_water(x,y): return "water"
		if not ramp(x,y).is_empty(): return "dirt"
		var own := band(x,y)
		if own==BAND_MIN: return "sand"
		for dir: String in DIRS:
			if is_water(x+DIRS[dir].x,y+DIRS[dir].y): return "sand"
		# Bands alternate so neighbouring terraces read apart; forest floor crowns the top.
		if own>=BAND_MAX: return "forest_floor"
		return "meadow" if own==1 else "grass"

	func cell(x: int, y: int) -> Dictionary:
		var kind := "ground"
		if is_deep(x,y): kind = "water_deep"
		elif is_water(x,y): kind = "water_shallow"
		elif not ramp(x,y).is_empty(): kind = "ramp"
		var dir := ramp(x,y)
		var rise := 0
		if not dir.is_empty(): rise = level(x+DIRS[dir].x,y+DIRS[dir].y)-level(x,y)
		return {"x":x,"y":y,"level":level(x,y),"kind":kind,"dir":dir,"rise":rise,"biome":biome(x,y)}

func cell(x: int, y: int) -> Dictionary:
	return Field.new(self).cell(x,y) if valid() else {}

## Ring cells directly outside one chunk side (cliff/shore ownership).
## North/south rows include the diagonal corner cells.
func border(coord: ChunkCoord, side: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not valid() or coord==null or not coord.valid() or side not in ["west","east","north","south"]: return result
	var size: int = _config.get_value("chunk_cells")
	var field := Field.new(self)
	var span := range(-1,size+1) if side in ["north","south"] else range(size)
	for offset: int in span:
		var x := coord.x*size+(size if side=="east" else -1 if side=="west" else offset)
		var y := coord.y*size+(size if side=="south" else -1 if side=="north" else offset)
		result.append(field.cell(x,y))
	return result

func generate(coord: ChunkCoord) -> WorldChunkState:
	if not valid() or coord==null or not coord.valid(): return null
	var chunk := WorldChunkState.new()
	chunk.world_id = _world
	chunk.coord = ChunkCoord.create(coord.x,coord.y)
	chunk.generation_identity = identity()
	var size: int = _config.get_value("chunk_cells")
	var field := Field.new(self)
	for y in range(size):
		for x in range(size):
			var info := field.cell(coord.x*size+x,coord.y*size+y)
			var surface := Surface.new()
			surface.address = WorldAddress.create(_world,coord,x,y,"ground",_config)
			surface.elevation_mm = int(info.level)*STEP_MM
			surface.traversable = info.kind!="water_deep"
			surface.material_id = info.biome
			chunk.surfaces.append(surface)
			var tile := TileDescriptor.new()
			tile.address = WorldAddress.create(_world,coord,x,y,"ground",_config)
			tile.terrain_id = info.kind
			tile.material_id = info.biome
			tile.contour_id = "ramp_"+str(info.dir)+"_"+str(info.rise) if info.kind=="ramp" else "flat"
			chunk.tiles.append(tile)
	return chunk if chunk.valid(_config) else null

## Shore distance in metres at the chunk's 9x9 cell corners (capped at
## SHORE_REACH cells), for the water shader's depth bands. Shared corners
## match their neighbour chunk exactly. Empty when the chunk has no water.
const SHORE_REACH := 4

func shore_distances(coord: ChunkCoord) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if not valid() or coord==null or not coord.valid(): return result
	var size: int = _config.get_value("chunk_cells")
	var metres: float = _config.get_value("cell_metres")
	var field := Field.new(self)
	var wet := false
	for y in range(size):
		for x in range(size):
			wet = wet or field.is_water(coord.x*size+x,coord.y*size+y)
	if not wet: return result
	for j in range(size+1):
		for i in range(size+1):
			var vx := coord.x*size+i
			var vy := coord.y*size+j
			var best := float(SHORE_REACH)*metres
			for cy in range(vy-SHORE_REACH,vy+SHORE_REACH):
				for cx in range(vx-SHORE_REACH,vx+SHORE_REACH):
					if field.is_water(cx,cy): continue
					# Distance from the vertex to the dry cell's square.
					var dx := maxf(maxf(float(cx-vx),0.0),float(vx-cx-1))*metres
					var dy := maxf(maxf(float(cy-vy),0.0),float(vy-cy-1))*metres
					best = minf(best,sqrt(dx*dx+dy*dy))
			result.append(best)
	return result

## Centre of the nearest cell whose 5x5 neighbourhood is dry, flat and level.
func open_point_near(position: Vector3, max_ring: int = 48) -> Vector3:
	if not valid(): return position
	var metres: float = _config.get_value("cell_metres")
	var cx := floori(position.x/metres)
	var cy := floori(position.z/metres)
	var field := Field.new(self)
	for ring in range(max_ring+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				if _open(field,cx+dx,cy+dy,2):
					return Vector3((cx+dx+0.5)*metres,float(field.level(cx+dx,cy+dy)*STEP_MM)/1000.0,(cy+dy+0.5)*metres)
	return position

static func _open(field: Field, x: int, y: int, radius: int) -> bool:
	var own := field.level(x,y)
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			var cell := field.cell(x+dx,y+dy)
			if cell.kind!="ground" or int(cell.level)!=own: return false
	return true
