class_name TerracedWorldGenerator
extends RefCounted
## Terrain v6 (2026-09-29, alpha-plan §3.2; v5 worlds are dropped): relief
## per biome on a 0.25 m step grid. Fractal Brownian motion (fBm) of Simplex
## noise gives the continuous height: a continent layer, rolling hills
## (flattened in swamp and desert climates) and mountains inside a
## low-frequency mountain mask. Cliffs come from banding that height: inside
## cliff zones (mountains, rarer lowland zones) it snaps down to whole bands
## (6 m in mountains, 2.5 m in the lowlands), so each band edge is one clean
## wall instead of a staircase; ramp zones keep the continuous slope, so every
## cliff line fades into a way up somewhere, and cliffs shrink smoothly where
## the zones meet. Plateaus keep a little micro relief.
## Every seed samples the noise at its own far-away domain offset: Simplex is
## 0 at the origin for any seed, so without it every world spawned on the
## same flat 2 m meadow.
## Climate fields pick biomes; lakes keep the cell grid as their shore (frozen
## in snow); rounded ponds and puddles are placed per chunk; streams run from
## springs down to the lakes in a bed one step deep (TerrainStreams).
## Pure data: no scene, asset or global RNG owner. Noise objects live per call.

## Rules version (WorldDescriptor.GENERATOR_VERSION counts the world format
## it belongs to: v6 relief = descriptor 2).
const VERSION := 6
const CONTRACT := "r6-terrain-v6"
const STEP_MM := 250
## open_point_near: any level.
const ANY_LEVEL := -2147483648
const STEP_METRES := 0.25
## Shading band of the tops (TerrainContourMesher.shade): 2 m.
const BAND_STEPS := 8
## v6 relief (metres; user 2026-09-29, §3.2). Continent and hills everywhere,
## hills flattened by up to HILL_FLATTEN in swamp and desert climates.
const CONTINENT_METRES := 6.0
const BASE_METRES := 2.2
const HILL_METRES := 3.2
const HILL_FLATTEN := 0.8
## Mountains: peak height inside the mask; the mask blends in over a band of
## the mask noise, raised on high continent.
const MOUNTAIN_METRES := 22.0
const MOUNTAIN_SHAPE := 1.3
const MASK_LOW := 0.02
const MASK_HIGH := 0.3
const MASK_CONTINENT := 0.35
## How fast the mountain mask turns ground into cliff zones (mask x gain).
const MASK_CLIFF_GAIN := 2.0
## Cliff bands: lowland cliffs 2.5 m (1.5-3 m with the micro relief), mountain
## cliffs 6 m (4-8 m). Lowland cliff zones cover a smoothstep band of their
## noise (rare), ramp zones one of theirs (a way up every few dozen metres).
const LOWLAND_BAND := 2.5
const MOUNTAIN_BAND := 6.0
const CLIFF_ZONE_LOW := 0.2
const CLIFF_ZONE_HIGH := 0.4
const RAMP_ZONE_LOW := 0.22
const RAMP_ZONE_HIGH := 0.42
const MICRO_METRES := 0.5
## Natural ground stays below this (edits reach TerrainEdits.MAX_HEIGHT).
const PEAK_METRES := 30.0
## Biomes (v6): stone and snow are mountain biomes: stone inside the mask
## (or above STONE_METRES), snow on its tops and on cold mountains.
const STONE_MASK := 0.45
const STONE_METRES := 9.0
const SNOW_METRES := 17.0
const COLD := -0.42
## Flat climates (fraction of the hills removed): desert and swamp tendencies.
const DESERT_HEAT := Vector2(0.12,0.28)
const DESERT_DRY := Vector2(-0.15,0.0)
const SWAMP_WET := Vector2(0.2,0.35)
## Ramps bridge ledges and cliffs from 1.0 m up to 1.5 m (in steps).
const MIN_RAMP_RISE := 4
const MAX_RAMP_RISE := 6
## Noise domain offsets per seed lie within this many metres of the origin.
const DOMAIN_SPAN := 50000
const LAYERS := ["continent","detail","temperature","moisture","grove","mountain_mask","mountain","cliff_zone","ramp_zone","micro"]
## Noise per layer: wavelength (m) and fBm octaves.
const LAYER_NOISE := {"continent":Vector2(800,3),"detail":Vector2(160,5),"temperature":Vector2(700,3),"moisture":Vector2(550,3),
	"grove":Vector2(100,2),"mountain_mask":Vector2(1400,2),"mountain":Vector2(350,4),"cliff_zone":Vector2(420,2),
	"ramp_zone":Vector2(110,2),"micro":Vector2(40,2)}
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
## Stream bed depth (steps).
const BED_STEPS := 1
## Climates without ponds or puddles (desert; snow freezes open ground).
const NO_POOLS := ["desert","snow"]
## Salt of the stream springs and meanders (with the world's micro seed).
const STREAM_SALT := 0x7a3d

var _seed: WorldSeed
var _world := ""
var _config: WorldGenerationConfig
var _metres := 2.0
var _seeds := {}
var _offset := Vector2.ZERO
var _streams: TerrainStreams

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld") -> TerracedWorldGenerator:
	if seed==null or WorldSeed.create(seed.value)==null or config==null or not config.valid() or not WorldContract.token(world): return null
	var generator := TerracedWorldGenerator.new()
	generator._seed = WorldSeed.create(seed.value)
	generator._world = world
	generator._config = WorldGenerationConfig.from_data(config.as_data())
	generator._metres = float(config.get_value("cell_metres"))
	for layer: String in LAYERS:
		# Seven hex digits fit a positive int; one integer seed per noise layer.
		generator._seeds[layer] = generator._seed.domain_hash("terrain-noise",CONTRACT+"|"+world+"|"+layer).substr(0,7).hex_to_int()
	var domain := generator._seed.domain_hash("terrain-domain",CONTRACT+"|"+world)
	generator._offset = Vector2(domain.substr(0,7).hex_to_int()%(DOMAIN_SPAN*2)-DOMAIN_SPAN,
		domain.substr(7,7).hex_to_int()%(DOMAIN_SPAN*2)-DOMAIN_SPAN)
	generator._streams = TerrainStreams.create(int(generator._seeds["micro"])^STREAM_SALT)
	return generator

func valid() -> bool:
	return _seed!=null and _config!=null and _config.valid() and _seeds.size()==LAYERS.size()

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
	var mountain_mask: FastNoiseLite
	var mountain: FastNoiseLite
	var cliff_zone: FastNoiseLite
	var ramp_zone: FastNoiseLite
	var micro: FastNoiseLite
	var shapes := {}
	var raw := {}
	var levels := {}
	var beds := {}
	var water := {}
	var biomes := {}
	var candidates := {}
	var ramps := {}

	func _init(generator: TerracedWorldGenerator) -> void:
		owner = generator
		for layer: String in LAYERS:
			var spec: Vector2 = LAYER_NOISE[layer]
			set(layer,TerracedWorldGenerator._noise(generator._seeds[layer],1.0/spec.x,int(spec.y)))

	## Relief shape at a world position: Vector3(continuous height m,
	## mountain mask 0..1, cliffiness 0..1).
	func shape_at(x: float, z: float) -> Vector3:
		x += owner._offset.x
		z += owner._offset.y
		var land := continent.get_noise_2d(x,z)
		var mask := smoothstep(MASK_LOW,MASK_HIGH,mountain_mask.get_noise_2d(x,z)+land*MASK_CONTINENT)
		var heat := temperature.get_noise_2d(x,z)
		var wet := moisture.get_noise_2d(x,z)
		var desert := smoothstep(DESERT_HEAT.x,DESERT_HEAT.y,heat)*(1.0-smoothstep(DESERT_DRY.x,DESERT_DRY.y,wet))
		var flat := maxf(desert,smoothstep(SWAMP_WET.x,SWAMP_WET.y,wet))*(1.0-mask)
		var peaks := pow(maxf(mountain.get_noise_2d(x,z)*0.5+0.5,0.0),MOUNTAIN_SHAPE)*MOUNTAIN_METRES*mask
		var h := land*CONTINENT_METRES+BASE_METRES+detail.get_noise_2d(x,z)*HILL_METRES*(1.0-HILL_FLATTEN*flat)+peaks
		var zone := smoothstep(CLIFF_ZONE_LOW,CLIFF_ZONE_HIGH,cliff_zone.get_noise_2d(x,z))
		var ramp_share := smoothstep(RAMP_ZONE_LOW,RAMP_ZONE_HIGH,ramp_zone.get_noise_2d(x,z))
		var cliffs := clampf(mask*MASK_CLIFF_GAIN+zone,0.0,1.0)*(1.0-ramp_share)*(1.0-flat)
		return Vector3(h,mask,cliffs)

	## Relief shape at the cell's north-west vertex (the cell's sample point).
	func shape(x: int, y: int) -> Vector3:
		var key := Vector2i(x,y)
		if not shapes.has(key): shapes[key] = shape_at(x*owner._metres,y*owner._metres)
		return shapes[key]

	## Continuous terrain height (m) at the cell's sample point.
	func height(x: int, y: int) -> float:
		return shape(x,y).x

	## Height in whole 0.25 m steps: inside cliff zones the continuous height
	## snaps down to its band (lowland and mountain bands blended by the
	## mask), so a band edge is one wall; micro relief keeps plateaus alive.
	func raw_steps(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if raw.has(key): return raw[key]
		var relief := shape(x,y)
		var h := relief.x
		var band := lerpf(floorf(h/LOWLAND_BAND)*LOWLAND_BAND,floorf(h/MOUNTAIN_BAND)*MOUNTAIN_BAND,relief.y)
		var stepped := lerpf(h,band,relief.z)
		stepped += micro.get_noise_2d(x*owner._metres+owner._offset.x,y*owner._metres+owner._offset.y)*MICRO_METRES*relief.z
		raw[key] = floori(clampf(stepped,WATER_METRES,PEAK_METRES)/STEP_METRES)
		return raw[key]

	static func _despeckle(own: int, a: int, b: int) -> int:
		return maxi(a,b) if own>maxi(a,b) else (mini(a,b) if own<mini(a,b) else own)

	## Height in 0.25 m steps with the stream beds cut in.
	func level(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		if beds.has(key): return beds[key]
		var own := terrain_level(x,y)
		# The bed may cut below lake level: there its water meets the lake flush.
		if stream(x,y)>0: own -= BED_STEPS
		beds[key] = own
		return own

	## Traces through a cell (0: no stream); lakes carry none.
	func stream(x: int, y: int) -> int:
		return 0 if is_water(x,y) else owner._streams.count(owner,Vector2i(x,y))

	## Height in 0.25 m steps before the stream beds; one-cell spikes, pits,
	## ridges and trenches removed.
	func terrain_level(x: int, y: int) -> int:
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
		var rocky := shape(x,y).y>STONE_MASK or h>STONE_METRES
		if h>SNOW_METRES or (rocky and t<COLD): result = "snow"
		elif rocky: result = "stone"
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
		if not is_water(x,y) and stream(x,y)==0:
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

	## Surface biome: lakes are water/ice, banks next to open water are beach;
	## swamp banks stay swamp (mud and reeds to the water, user 2026-09-29).
	func biome(x: int, y: int) -> String:
		var own := climate(x,y)
		if is_water(x,y): return "ice" if own=="snow" else "water"
		if own!="swamp" and bank(x,y): return "beach"
		return own

	## Dry ground beside open water (not frozen): a lake's bank.
	func bank(x: int, y: int) -> bool:
		if is_water(x,y) or climate(x,y)=="snow": return false
		for dir: String in DIRS:
			if is_water(x+DIRS[dir].x,y+DIRS[dir].y): return true
		return false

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
		var result := {"x":x,"y":y,"level":level(x,y),"kind":kind,"dir":dir,"rise":rise,"biome":surface}
		if stream(x,y)>0:
			# Traces through the cell and along its edges (TerrainContourStream;
			# the rock walls stay flat where it falls, TerrainContourWalls).
			var info: Dictionary = owner._streams.region_cells(owner,Vector2i(x,y))[Vector2i(x,y)]
			result["stream"] = info.count
			result["in"] = info.in
			result["out"] = info.out
		return result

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
	# A stream that ends on land fills a pond there.
	for y in range(coord.y*size,coord.y*size+size):
		for x in range(coord.x*size,coord.x*size+size):
			var end := _streams.pond(field,Vector2i(x,y))
			if not end.is_empty(): result.append(end)
	for index in range(4):
		var digest := _seed.domain_hash("terrain-pool",CONTRACT+"|"+_world+"|"+coord.key()+"/"+str(index))
		var kind := "pond" if index==0 else "puddle"
		var roll := digest.substr(0,4).hex_to_int()/65536.0
		var biome := field.climate(coord.x*size+size/2,coord.y*size+size/2)
		# No pools in deserts; snow freezes open ground, so none there either.
		if NO_POOLS.has(biome): continue
		var chance := (0.45 if biome=="swamp" else 0.16) if kind=="pond" else (0.2 if biome=="swamp" else 0.3)
		if roll>=chance: continue
		var spec: Dictionary = POOL_SPECS[kind]
		var radius: float = spec.min+digest.substr(4,4).hex_to_int()/65536.0*(spec.max-spec.min)
		var margin := radius*1.3+0.5
		var x: float = coord.x*chunk_m+margin+digest.substr(8,4).hex_to_int()/65536.0*(chunk_m-2.0*margin)
		var z: float = coord.y*chunk_m+margin+digest.substr(12,4).hex_to_int()/65536.0*(chunk_m-2.0*margin)
		var level := ANY_LEVEL
		var fits := true
		for gy in range(floori((z-radius*1.3)/_metres),floori((z+radius*1.3)/_metres)+1):
			for gx in range(floori((x-radius*1.3)/_metres),floori((x+radius*1.3)/_metres)+1):
				var info := field.cell(gx,gy)
				if info.kind!="ground" or info.has("stream") or field.bank(gx,gy) or (level!=ANY_LEVEL and info.level!=level): fits = false
				level = int(info.level)
		if not fits: continue
		var overlaps := false
		for other: Dictionary in result:
			if Vector2(x-other.x,z-other.z).length()<radius*1.3+float(other.radius)*1.3+0.4: overlaps = true
		if overlaps: continue
		result.append({"x":x,"z":z,"radius":radius,"kind":kind,"level":level,"look":pond_look(biome) if kind=="pond" else "",
			"phase":Vector3(digest.substr(16,4).hex_to_int()/65536.0,digest.substr(20,4).hex_to_int()/65536.0,
				digest.substr(24,4).hex_to_int()/65536.0)*TAU})
	return result

## Pond water look: murky in the swamp, the lakes' clear water elsewhere
## (user 2026-09-29).
static func pond_look(biome: String) -> String:
	return "murky" if biome=="swamp" else "clear"

## The world's stream network (traces per region; review tools).
func stream_network() -> TerrainStreams:
	return _streams

## Size (m) of a generator cell.
func cell_metres() -> float:
	return _metres

## Rounded, lobed pool outline shared by the pool shaders and gameplay:
## negative inside, positive outside (in radius units).
static func pool_distance(pool: Dictionary, x: float, z: float) -> float:
	var offset := Vector2(x-float(pool.x),z-float(pool.z))
	var angle := offset.angle()
	var phase: Vector3 = pool.phase
	var shape := 1.0+0.16*sin(3.0*angle+phase.x)+0.09*sin(5.0*angle+phase.y)+0.06*sin(2.0*angle+phase.z)
	return offset.length()/float(pool.radius)-shape

## Nearest cell centre in a grass biome whose (2*clear+1)^2 neighbourhood is
## dry, flat and level, at least `avoid_radius` metres from `avoid`, on
## `level` (0.25 m steps) unless it is ANY_LEVEL. Searches densely nearby,
## then on a coarser grid further out.
func open_point_near(position: Vector3, max_ring: int = 160, clear: int = 2, avoid: Vector3 = Vector3.ZERO, avoid_radius: float = 0.0, level: int = ANY_LEVEL) -> Vector3:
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
				if level!=ANY_LEVEL and field.level(cx+dx,cy+dy)!=level: continue
				if field.climate(cx+dx,cy+dy)=="grass" and _open(field,cx+dx,cy+dy,clear):
					return Vector3(centre.x,float(field.level(cx+dx,cy+dy)*STEP_MM)/1000.0,centre.y)
		ring += 1 if ring<24 else 4
	return position

static func _open(field: Field, x: int, y: int, radius: int) -> bool:
	var own := field.level(x,y)
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			var cell := field.cell(x+dx,y+dy)
			if cell.kind!="ground" or field.bank(x+dx,y+dy) or int(cell.level)!=own: return false
	return true
