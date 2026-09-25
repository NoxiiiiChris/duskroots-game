class_name TerracedWorldGenerator
extends RefCounted
## Terrain v5 (2026-09-24, alpha-plan §3.1): fractal Brownian motion (fBm)
## of Simplex noise, quantised to a 0.25 m step grid (v4 used 0.5 m). A low-frequency continent layer and a five-octave detail
## layer give coarse landmasses and fine relief at once; a plateau curve inside
## each 2 m band turns the steps into readable terraces and real cliffs.
## Every seed samples the noise at its own far-away domain offset: Simplex is
## 0 at the origin for any seed, so without it every world spawned on the
## same flat 2 m meadow.
## Climate fields pick biomes; lakes keep the cell grid as their shore (frozen
## in snow); rounded ponds and puddles are placed per chunk.
## Pure data: no scene, asset or global RNG owner. Noise objects live per call.

const VERSION := 5
const CONTRACT := "r5-terrace-v5"
const STEP_MM := 250
const STEP_METRES := 0.25
const BAND_STEPS := 8
const BAND_METRES := 2.0
## Plateau curve exponent inside a band: above 1 keeps the lower part of each
## band flat and packs its rise into 0.25 m steps toward the band top, so
## edges mix fine steps, 1.0 m ledges and 1.5-2 m cliffs (user choice B).
const PLATEAU := 3.5
## Ramps bridge ledges and cliffs from 1.0 m up to 1.5 m (in steps).
const MIN_RAMP_RISE := 4
const MAX_RAMP_RISE := 6
## Noise domain offsets per seed lie within this many metres of the origin.
const DOMAIN_SPAN := 50000
## Continuous height (m) below which lakes form; lake surfaces sit at step 0.
const WATER_METRES := 0.0
const DEEP_METRES := 1.4
const RAMP_ODDS := 4
## Biomes generated in the world ("magic" is built but not generated yet).
const BIOMES := ["grass","grove","forest","stone","snow","desert","swamp"]
const DIRS := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}
const OPPOSITE := {"n":"s","e":"w","s":"n","w":"e"}
const SIDES := {"n":["e","w"],"s":["e","w"],"e":["n","s"],"w":["n","s"]}
const POOL_SPECS := {"pond":{"min":1.4,"max":3.2},"puddle":{"min":0.4,"max":1.1}}

var _seed: WorldSeed
var _world := ""
var _config: WorldGenerationConfig
var _metres := 2.0
var _seeds := {}
var _offset := Vector2.ZERO

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld") -> TerracedWorldGenerator:
	if seed==null or WorldSeed.create(seed.value)==null or config==null or not config.valid() or not WorldContract.token(world): return null
	var generator := TerracedWorldGenerator.new()
	generator._seed = WorldSeed.create(seed.value)
	generator._world = world
	generator._config = WorldGenerationConfig.from_data(config.as_data())
	generator._metres = float(config.get_value("cell_metres"))
	for layer: String in ["continent","detail","temperature","moisture","grove"]:
		# Seven hex digits fit a positive int; one integer seed per noise layer.
		generator._seeds[layer] = generator._seed.domain_hash("terrain-noise",CONTRACT+"|"+world+"|"+layer).substr(0,7).hex_to_int()
	var domain := generator._seed.domain_hash("terrain-domain",CONTRACT+"|"+world)
	generator._offset = Vector2(domain.substr(0,7).hex_to_int()%(DOMAIN_SPAN*2)-DOMAIN_SPAN,
		domain.substr(7,7).hex_to_int()%(DOMAIN_SPAN*2)-DOMAIN_SPAN)
	return generator

func valid() -> bool:
	return _seed!=null and _config!=null and _config.valid() and _seeds.size()==5

func identity() -> String:
	if not valid(): return ""
	return _seed.domain_hash("generator",CONTRACT+"|"+str(VERSION)+"|"+_world+"|"+_config.identity())

static func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5
	noise.frequency = frequency
	noise.seed = seed_value
	return noise

## Per-call memo and noise objects, so rules stay pure and thread-local.
class Field:
	var owner: TerracedWorldGenerator
	var continent: FastNoiseLite
	var detail: FastNoiseLite
	var temperature: FastNoiseLite
	var moisture: FastNoiseLite
	var grove: FastNoiseLite
	var heights := {}
	var raw := {}
	var levels := {}
	var water := {}
	var biomes := {}
	var candidates := {}
	var ramps := {}

	func _init(generator: TerracedWorldGenerator) -> void:
		owner = generator
		continent = TerracedWorldGenerator._noise(generator._seeds.continent,1.0/800.0,3)
		detail = TerracedWorldGenerator._noise(generator._seeds.detail,1.0/160.0,5)
		temperature = TerracedWorldGenerator._noise(generator._seeds.temperature,1.0/700.0,3)
		moisture = TerracedWorldGenerator._noise(generator._seeds.moisture,1.0/550.0,3)
		grove = TerracedWorldGenerator._noise(generator._seeds.grove,1.0/100.0,2)

	## Continuous terrain height in metres at a world position.
	func height_at(x: float, z: float) -> float:
		x += owner._offset.x
		z += owner._offset.y
		return continent.get_noise_2d(x,z)*6.0+detail.get_noise_2d(x,z)*4.5+2.2

	## Height at the cell's north-west vertex (the cell's sample point).
	func height(x: int, y: int) -> float:
		var key := Vector2i(x,y)
		if not heights.has(key): heights[key] = height_at(x*owner._metres,y*owner._metres)
		return heights[key]

	## Terraced steps: whole 2 m bands, plateau-shaped 0.5 m steps inside.
	func raw_steps(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if raw.has(key): return raw[key]
		var h := maxf(height(x,y),WATER_METRES)
		var band := floori(h/BAND_METRES)
		var inside := h/BAND_METRES-band
		raw[key] = band*BAND_STEPS+mini(BAND_STEPS-1,floori(pow(inside,PLATEAU)*BAND_STEPS))
		return raw[key]

	static func _despeckle(own: int, a: int, b: int) -> int:
		return maxi(a,b) if own>maxi(a,b) else (mini(a,b) if own<mini(a,b) else own)

	## Height in 0.25 m steps; one-cell spikes, pits, ridges and trenches removed.
	func level(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if levels.has(key): return levels[key]
		var own := raw_steps(x,y)
		if not is_water(x,y):
			for axis: Array in [["n","s"],["e","w"]]:
				own = _despeckle(own,raw_steps(x+DIRS[axis[0]].x,y+DIRS[axis[0]].y),raw_steps(x+DIRS[axis[1]].x,y+DIRS[axis[1]].y))
		levels[key] = maxi(own,0)
		return levels[key]

	func is_water(x: int, y: int) -> bool:
		var key := Vector2i(x,y)
		if not water.has(key): water[key] = height(x,y)<WATER_METRES
		return water[key]

	## Deep water keeps a full ring of wadeable water around it.
	func is_deep(x: int, y: int) -> bool:
		if not is_water(x,y) or WATER_METRES-height(x,y)<DEEP_METRES: return false
		for dx in range(-1,2):
			for dy in range(-1,2):
				if not is_water(x+dx,y+dy): return false
		return true

	## Climate biome of a cell, ignoring water (lakes take it for ice).
	func climate(x: int, y: int) -> String:
		var key := Vector2i(x,y)
		if biomes.has(key): return biomes[key]
		var wx := (x+0.5)*owner._metres+owner._offset.x
		var wz := (y+0.5)*owner._metres+owner._offset.y
		var h := height(x,y)
		var t := temperature.get_noise_2d(wx,wz)-h*0.03
		var m := moisture.get_noise_2d(wx,wz)
		var result := "grass"
		if h>8.5 or t<-0.42: result = "snow"
		elif h>5.5: result = "stone"
		elif t>0.22 and m<-0.05: result = "desert"
		elif m>0.3 and h<2.0: result = "swamp"
		elif m>0.08: result = "forest"
		if result in ["grass","forest"] and grove.get_noise_2d(wx,wz)>0.52: result = "grove"
		biomes[key] = result
		return result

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
				if rise<MIN_RAMP_RISE or rise>MAX_RAMP_RISE or is_water(x+d.x,y+d.y): continue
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

	## Surface biome: lakes are water/ice, banks next to open water are beach.
	func biome(x: int, y: int) -> String:
		var own := climate(x,y)
		if is_water(x,y): return "ice" if own=="snow" else "water"
		if own!="snow":
			for dir: String in DIRS:
				if is_water(x+DIRS[dir].x,y+DIRS[dir].y): return "beach"
		return own

	func cell(x: int, y: int) -> Dictionary:
		var kind := "ground"
		var surface := biome(x,y)
		if surface=="ice": kind = "ice"
		elif is_deep(x,y): kind = "water_deep"
		elif is_water(x,y): kind = "water_shallow"
		elif not ramp(x,y).is_empty(): kind = "ramp"
		var dir := ramp(x,y)
		var rise := 0
		if not dir.is_empty(): rise = level(x+DIRS[dir].x,y+DIRS[dir].y)-level(x,y)
		return {"x":x,"y":y,"level":level(x,y),"kind":kind,"dir":dir,"rise":rise,"biome":surface}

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

## Cells of a chunk plus `ring` cells around it (Vector2i -> cell), for the
## contour mesher: two rings make terrace/shore outlines exact at seams.
func cells_around(coord: ChunkCoord, ring: int) -> Dictionary:
	var result := {}
	if not valid() or coord==null or not coord.valid(): return result
	var size: int = _config.get_value("chunk_cells")
	var field := Field.new(self)
	for y in range(coord.y*size-ring,coord.y*size+size+ring):
		for x in range(coord.x*size-ring,coord.x*size+size+ring):
			result[Vector2i(x,y)] = field.cell(x,y)
	return result

## Seed for presentation noise (edge wobble), stable per world.
func edge_seed() -> int:
	return int(_seeds.get("detail",0))^0x5bd1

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

## Distance (m) from each of the chunk's 9x9 cell corners to the nearest
## dry cell, capped at SHORE_REACH cells. Lakes keep the cell grid as their
## outline; the water and ice shaders band by this distance. Shared corners
## match the neighbour chunk exactly. Empty when the chunk has no lake.
const SHORE_REACH := 4

func shore_distances(coord: ChunkCoord) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if not valid() or coord==null or not coord.valid(): return result
	var size: int = _config.get_value("chunk_cells")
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
			var best := float(SHORE_REACH)*_metres
			for cy in range(vy-SHORE_REACH,vy+SHORE_REACH):
				for cx in range(vx-SHORE_REACH,vx+SHORE_REACH):
					if field.is_water(cx,cy): continue
					# Distance from the vertex to the dry cell's square.
					var dx := maxf(maxf(float(cx-vx),0.0),float(vx-cx-1))*_metres
					var dy := maxf(maxf(float(cy-vy),0.0),float(vy-cy-1))*_metres
					best = minf(best,sqrt(dx*dx+dy*dy))
			result.append(best)
	return result

## Ponds and puddles owned by a chunk: centre, radius, shape phases, level.
## Each lies on dry, flat, level ground of one terrace.
func pools(coord: ChunkCoord) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not valid() or coord==null or not coord.valid(): return result
	var size: int = _config.get_value("chunk_cells")
	var chunk_m := size*_metres
	var field := Field.new(self)
	for index in range(4):
		var digest := _seed.domain_hash("terrain-pool",CONTRACT+"|"+_world+"|"+coord.key()+"/"+str(index))
		var kind := "pond" if index==0 else "puddle"
		var roll := digest.substr(0,4).hex_to_int()/65536.0
		var biome := field.climate(coord.x*size+size/2,coord.y*size+size/2)
		# No pools in deserts; snow freezes open ground, so none there either.
		if biome=="desert" or biome=="snow": continue
		var chance := (0.45 if biome=="swamp" else 0.16) if kind=="pond" else (0.2 if biome=="swamp" else 0.3)
		if roll>=chance: continue
		var spec: Dictionary = POOL_SPECS[kind]
		var radius: float = spec.min+digest.substr(4,4).hex_to_int()/65536.0*(spec.max-spec.min)
		var margin := radius*1.3+0.5
		var x: float = coord.x*chunk_m+margin+digest.substr(8,4).hex_to_int()/65536.0*(chunk_m-2.0*margin)
		var z: float = coord.y*chunk_m+margin+digest.substr(12,4).hex_to_int()/65536.0*(chunk_m-2.0*margin)
		var level := -1
		var fits := true
		for gy in range(floori((z-radius*1.3)/_metres),floori((z+radius*1.3)/_metres)+1):
			for gx in range(floori((x-radius*1.3)/_metres),floori((x+radius*1.3)/_metres)+1):
				var info := field.cell(gx,gy)
				if info.kind!="ground" or info.biome=="beach" or (level>=0 and info.level!=level): fits = false
				level = int(info.level)
		if not fits: continue
		var overlaps := false
		for other: Dictionary in result:
			if Vector2(x-other.x,z-other.z).length()<radius*1.3+float(other.radius)*1.3+0.4: overlaps = true
		if overlaps: continue
		result.append({"x":x,"z":z,"radius":radius,"kind":kind,"level":level,
			"phase":Vector3(digest.substr(16,4).hex_to_int()/65536.0,digest.substr(20,4).hex_to_int()/65536.0,
				digest.substr(24,4).hex_to_int()/65536.0)*TAU})
	return result

## Rounded, lobed pool outline shared by the pool shaders and gameplay:
## negative inside, positive outside (in radius units).
static func pool_distance(pool: Dictionary, x: float, z: float) -> float:
	var offset := Vector2(x-float(pool.x),z-float(pool.z))
	var angle := offset.angle()
	var phase: Vector3 = pool.phase
	var shape := 1.0+0.16*sin(3.0*angle+phase.x)+0.09*sin(5.0*angle+phase.y)+0.06*sin(2.0*angle+phase.z)
	return offset.length()/float(pool.radius)-shape

## Nearest cell centre in a grass biome whose (2*clear+1)^2 neighbourhood is
## dry, flat and level, at least `avoid_radius` metres from `avoid`. Searches
## densely nearby, then on a coarser grid further out.
func open_point_near(position: Vector3, max_ring: int = 160, clear: int = 2, avoid: Vector3 = Vector3.ZERO, avoid_radius: float = 0.0) -> Vector3:
	if not valid(): return position
	var cx := floori(position.x/_metres)
	var cy := floori(position.z/_metres)
	var field := Field.new(self)
	var ring := 0
	while ring<=max_ring:
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var centre := Vector2((cx+dx+0.5)*_metres,(cy+dy+0.5)*_metres)
				if avoid_radius>0.0 and centre.distance_to(Vector2(avoid.x,avoid.z))<avoid_radius: continue
				if field.climate(cx+dx,cy+dy)=="grass" and _open(field,cx+dx,cy+dy,clear):
					return Vector3(centre.x,float(field.level(cx+dx,cy+dy)*STEP_MM)/1000.0,centre.y)
		ring += 1 if ring<24 else 4
	return position

static func _open(field: Field, x: int, y: int, radius: int) -> bool:
	var own := field.level(x,y)
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			var cell := field.cell(x+dx,y+dy)
			if cell.kind!="ground" or cell.biome=="beach" or int(cell.level)!=own: return false
	return true
