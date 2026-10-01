class_name TerracedWorldGenerator
extends RefCounted
## Terrain v6 (2026-09-29, alpha-plan §3.2; v5 worlds are dropped): relief
## per biome on a 0.25 m step grid. Fractal Brownian motion (fBm) of Simplex
## noise gives the continuous height: a continent layer, rolling hills
## (flattened in swamp and desert climates) and mountains inside a
## low-frequency mountain mask. Cliffs come from banding that height: inside
## cliff zones (mountains, rarer lowland zones) it snaps down to whole bands
## (6 m in mountains, 2.5 m in the lowlands), so each band edge is one clean
## wall instead of a staircase. Passes (corridors along the zero lines of
## their own noise) keep a gentler continuous slope, in mountains cut into
## walkable rock steps, so most cliff lines have a way up within a few dozen
## metres; cliffs shrink smoothly into them. Plateaus keep a little micro
## relief.
## Every seed samples the noise at its own far-away domain offset: Simplex is
## 0 at the origin for any seed, so without it every world spawned on the
## same flat 2 m meadow.
## Climate fields pick biomes; lakes keep the cell grid as their shore (frozen
## in snow); rounded ponds and puddles are placed per chunk; streams run from
## springs down to the lakes in a bed one step deep (TerrainStreams). The
## stone mountains hold ash fields of uneven ground whose lava runs on the
## same traces into lava lakes (TerrainStreams, a second liquid).
## Pure data: no scene, asset or global RNG owner. Noise objects live per call.

## Distance (m) of a ground point from the world's spawn (landmarks and lava
## keep clear of it).
static func from_spawn(point: Vector2) -> float:
	return point.distance_to(Vector2(SPAWN.x,SPAWN.z))

## Rules version (WorldDescriptor.GENERATOR_VERSION counts the world format
## it belongs to: v6 relief = descriptor 2; 7 = v6 with massifs, passes,
## rock stairs, landmarks and basins = descriptor 3). CONTRACT names the v6
## relief and seeds its noise, so a seed keeps its landscape across rules
## versions.
const VERSION := 7
const CONTRACT := "r6-terrain-v6"
const STEP_MM := 250
## The world's spawn point (WorldRoot.SPAWN; landmarks keep clear of it).
const SPAWN := Vector3(0.0,0.1,5.0)
## TerrainSpots.near: any level.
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
## Mountains (user 2026-09-29: a massif about every 600-800 m, each with its
## own height): peak height inside the mask, from x to y by the massif noise
## (natural peaks of about 8-40 m); the mask blends in over a band of the mask
## noise, raised on high continent.
const MOUNTAIN_METRES := Vector2(6.0,40.0)
const MASSIF_SPREAD := Vector2(-0.35,0.35)
const MOUNTAIN_SHAPE := 1.1
const MASK_LOW := -0.05
const MASK_HIGH := 0.45
const MASK_CONTINENT := 0.35
## How fast the mountain mask turns ground into cliff zones (mask x gain).
const MASK_CLIFF_GAIN := 2.0
## Cliff bands: lowland cliffs 2.5 m (1.5-3 m with the micro relief), mountain
## cliffs 6 m (4-8 m). Lowland cliff zones cover a smoothstep band of their
## noise (rare).
const LOWLAND_BAND := 2.5
const MOUNTAIN_BAND := 6.0
const CLIFF_ZONE_LOW := 0.2
const CLIFF_ZONE_HIGH := 0.4
## Bands follow the smooth relief (the mountain and hill noise's first
## SMOOTH_OCTAVES), so walls run in calm lines and small dips never become
## band-deep pits.
const SMOOTH_OCTAVES := 2
## Passes (user 2026-09-29 "passes and steps"): where the pass noise is within
## x of zero they are whole, fading out by y. Inside, the mountains keep the
## smooth relief (a gentler slope) and mountain ground snaps to STAIR_METRES
## rock steps (walked or jumped: at most a jump per 2 m cell on steep ground).
const PASS_WIDTH := Vector2(0.065,0.115)
const STAIR_METRES := 0.5
## Rock stairs (same decision): where the stair noise, read at the wall point
## uphill, is within x of zero (fading out by y), the ground below a wall
## climbs to its edge at STAIR_GRADE (m per m) in STAIR_METRES steps (user
## 2026-09-29: steps up to 1 m, jumped), so most walls have a way up every few
## dozen metres. The slope is probed
## across the neighbour cells; flatter ground than MIN_SLOPE has no wall
## ahead.
const STAIR_WIDTH := Vector2(0.11,0.18)
const STAIR_GRADE := 0.35
const MIN_SLOPE := 0.02
## Hollows (the smooth relief curving up by x..y per m, its Laplacian) get
## stairs all round, so no hollow becomes a pit without a way out.
const HOLLOW_CURVE := Vector2(0.004,0.012)
const MICRO_METRES := 0.5
## Natural ground stays below this (edits reach TerrainEdits.MAX_HEIGHT);
## the rare taller summit is cut flat here.
const PEAK_METRES := 40.0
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
## Noise domain offsets per seed lie within this many metres of the origin.
const DOMAIN_SPAN := 50000
const LAYERS := ["continent","detail","temperature","moisture","grove","mountain_mask","mountain","massif","cliff_zone","passes","stairs","micro","ash","ash_relief"]
## Noise per layer: wavelength (m) and fBm octaves.
const LAYER_NOISE := {"continent":Vector2(800,3),"detail":Vector2(160,5),"temperature":Vector2(700,3),"moisture":Vector2(550,3),
	"grove":Vector2(100,2),"mountain_mask":Vector2(750,2),"mountain":Vector2(350,4),"massif":Vector2(900,1),
	"cliff_zone":Vector2(420,2),"passes":Vector2(100,2),"stairs":Vector2(60,1),"micro":Vector2(40,2),"ash":Vector2(90,2),
	"ash_relief":Vector2(14,2)}
## Continuous height (m) below which lakes form; lake surfaces sit at step 0.
const WATER_METRES := 0.0
const DEEP_METRES := 1.4
## Biomes generated in the world ("magic" is built but not generated yet).
const BIOMES := ["grass","grove","forest","stone","snow","desert","swamp",TerrainAsh.BIOME]
const DIRS := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}
## Stream bed depth (steps): water one step, lava two (sunk between its
## banks, user 2026-09-29).
const BED_STEPS := 1
const LAVA_BED_STEPS := 2
## Salt of the stream springs and meanders (with the world's micro seed).
const STREAM_SALT := 0x7a3d

var _seed: WorldSeed
var _world := ""
var _config: WorldGenerationConfig
var _metres := 2.0
var _seeds := {}
var _offset := Vector2.ZERO
var _streams: TerrainStreams
var _landmarks := TerrainLandmarks.new()
## A test stage (AncientStage, user 2026-09-30): every cell takes this climate
## biome ("" = the normal climate rules); set before the first chunk.
var forced_climate := ""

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
	var stage := "" if forced_climate.is_empty() else "|climate:"+forced_climate
	return _seed.domain_hash("generator",CONTRACT+"|"+str(VERSION)+"|"+_world+"|"+_config.identity()+stage)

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
	var massif: FastNoiseLite
	var cliff_zone: FastNoiseLite
	var passes: FastNoiseLite
	var stairs: FastNoiseLite
	var micro: FastNoiseLite
	## The mountain and hill noise's first SMOOTH_OCTAVES, and their share of
	## the full noise's amplitude (fBm normalises by the sum of the octave gains).
	var mountain_low: FastNoiseLite
	var detail_low: FastNoiseLite
	var mountain_scale := 1.0
	var detail_scale := 1.0
	## The generator's cell size and noise domain offset (read per cell).
	var metres := 2.0
	var offset := Vector2.ZERO
	var ash: FastNoiseLite
	var ash_relief: FastNoiseLite
	var shapes := {}
	var reliefs := {}
	var smooths := {}
	var landmarks := {}
	## Stream cells per stream region (TerrainStreams.region_cells), so the
	## hot path skips its lock.
	var stream_regions := {}
	var raw := {}
	var levels := {}
	var beds := {}
	var water := {}
	var lakes := {}
	var biomes := {}

	func _init(generator: TerracedWorldGenerator) -> void:
		owner = generator
		metres = generator._metres
		offset = generator._offset
		for layer: String in LAYERS:
			var spec: Vector2 = LAYER_NOISE[layer]
			set(layer,TerracedWorldGenerator._noise(generator._seeds[layer],1.0/spec.x,int(spec.y)))
		mountain_low = _low_noise(generator,"mountain")
		detail_low = _low_noise(generator,"detail")
		mountain_scale = _gains(SMOOTH_OCTAVES)/_gains(int((LAYER_NOISE["mountain"] as Vector2).y))
		detail_scale = _gains(SMOOTH_OCTAVES)/_gains(int((LAYER_NOISE["detail"] as Vector2).y))

	static func _low_noise(generator: TerracedWorldGenerator, layer: String) -> FastNoiseLite:
		var spec: Vector2 = LAYER_NOISE[layer]
		return TerracedWorldGenerator._noise(generator._seeds[layer],1.0/spec.x,SMOOTH_OCTAVES)

	static func _gains(octaves: int) -> float:
		return 2.0-pow(0.5,octaves-1)

	## Relief shape at the cell's north-west vertex (the cell's sample point):
	## Vector4(continuous height m, mountain mask 0..1, cliffiness 0..1,
	## natural ground m). The ground: inside cliff zones the height snaps down
	## to its band of the smooth relief (lowland and mountain bands blended by
	## the mask), so a band edge is one wall; micro relief keeps plateaus
	## alive; mountain passes snap to rock steps, and rock stairs climb to the
	## walls (_stairs).
	func shape(x: int, y: int) -> Vector4:
		var key := Vector2i(x,y)
		var cached: Variant = shapes.get(key)
		if cached!=null: return cached
		var at := _point(x,y)
		var relief := _relief(x,y)
		var mask := relief.w
		var zone := smoothstep(CLIFF_ZONE_LOW,CLIFF_ZONE_HIGH,cliff_zone.get_noise_2d(at.x,at.y))
		# Without mountains or a cliff zone a pass changes nothing.
		var way := 0.0 if mask<=0.0 and zone<=0.0 else 1.0-smoothstep(PASS_WIDTH.x,PASS_WIDTH.y,absf(passes.get_noise_2d(at.x,at.y)))
		var h := relief.x+detail.get_noise_2d(at.x,at.y)*_hills(relief)
		if relief.z>0.0:
			var rise := mountain.get_noise_2d(at.x,at.y)
			if way>0.0: rise = lerpf(rise,mountain_low.get_noise_2d(at.x,at.y)*mountain_scale,way)
			h += _peaks(rise,relief.z)
		var cliffs := clampf(mask*MASK_CLIFF_GAIN+zone,0.0,1.0)*(1.0-way)*(1.0-relief.y)
		var ground := h
		if h>=WATER_METRES and cliffs>0.0:
			var parts := _smooth_parts(x,y)
			var smooth := parts.x
			# Mountain tiers stand on the lowland's own bands, never below them;
			# the next edge up is the lower of the next tier and the next
			# lowland band.
			var lowland := floorf(parts.y/LOWLAND_BAND)*LOWLAND_BAND
			var tier := floorf(smooth/MOUNTAIN_BAND)*MOUNTAIN_BAND
			var band := lerpf(floorf(smooth/LOWLAND_BAND)*LOWLAND_BAND,maxf(tier,lowland),mask)
			var next := tier+MOUNTAIN_BAND if tier>=lowland else minf(tier+MOUNTAIN_BAND,lowland+LOWLAND_BAND)
			var edge := lerpf(floorf(smooth/LOWLAND_BAND+1.0)*LOWLAND_BAND,next,mask)
			ground = _stairs(x,y,smooth,edge,lerpf(h,band,cliffs)+micro.get_noise_2d(at.x,at.y)*MICRO_METRES*cliffs,cliffs)
		if way*mask>0.0 and h>=WATER_METRES: ground = lerpf(ground,floorf(ground/STAIR_METRES)*STAIR_METRES,way*mask)
		var result := Vector4(h,mask,cliffs,ground)
		shapes[key] = result
		return result

	## The cell's centre in the noise domain (climate and the ash relief).
	func _centre(x: int, y: int) -> Vector2:
		return Vector2((x+0.5)*metres+offset.x,(y+0.5)*metres+offset.y)

	## The cell's sample point in the noise domain.
	func _point(x: int, y: int) -> Vector2:
		return Vector2(x*metres+offset.x,y*metres+offset.y)

	## Vector4(base height m, flatness 0..1 (swamp and desert climates),
	## mountain height m, mountain mask 0..1) at the cell's sample point.
	func _relief(x: int, y: int) -> Vector4:
		var key := Vector2i(x,y)
		var cached: Variant = reliefs.get(key)
		if cached!=null: return cached
		var at := _point(x,y)
		var land := continent.get_noise_2d(at.x,at.y)
		var mask := smoothstep(MASK_LOW,MASK_HIGH,mountain_mask.get_noise_2d(at.x,at.y)+land*MASK_CONTINENT)
		var heat := temperature.get_noise_2d(at.x,at.y)
		var wet := moisture.get_noise_2d(at.x,at.y)
		var desert := smoothstep(DESERT_HEAT.x,DESERT_HEAT.y,heat)*(1.0-smoothstep(DESERT_DRY.x,DESERT_DRY.y,wet))
		var flat := maxf(desert,smoothstep(SWAMP_WET.x,SWAMP_WET.y,wet))*(1.0-mask)
		var tall := lerpf(MOUNTAIN_METRES.x,MOUNTAIN_METRES.y,smoothstep(MASSIF_SPREAD.x,MASSIF_SPREAD.y,massif.get_noise_2d(at.x,at.y)))*mask
		var result := Vector4(land*CONTINENT_METRES+BASE_METRES,flat,tall,mask)
		reliefs[key] = result
		return result

	static func _hills(relief: Vector4) -> float:
		return HILL_METRES*(1.0-HILL_FLATTEN*relief.y)

	## Vector2(smooth relief m, its lowland part without the mountains) at the
	## cell's sample point: hills and mountains of their first octaves only.
	func _smooth_parts(x: int, y: int) -> Vector2:
		var key := Vector2i(x,y)
		var cached: Variant = smooths.get(key)
		if cached!=null: return cached
		var relief := _relief(x,y)
		var at := _point(x,y)
		var lowland := relief.x+detail_low.get_noise_2d(at.x,at.y)*detail_scale*_hills(relief)
		var peaks := 0.0 if relief.z<=0.0 else _peaks(mountain_low.get_noise_2d(at.x,at.y)*mountain_scale,relief.z)
		var result := Vector2(lowland+peaks,lowland)
		smooths[key] = result
		return result

	static func _peaks(rise: float, tall: float) -> float:
		return pow(maxf(rise*0.5+0.5,0.0),MOUNTAIN_SHAPE)*tall

	## The ground with the rock stairs (STAIR_WIDTH): below the next band edge
	## uphill (the smooth relief's slope across the neighbour cells) the ground
	## climbs to it at STAIR_GRADE where the stair noise at the wall point is
	## near zero; so a stair runs straight up to its wall.
	func _stairs(x: int, y: int, smooth: float, edge: float, ground: float, cliffs: float) -> float:
		if edge<=smooth: return ground
		var east := _smooth_parts(x+1,y).x
		var west := _smooth_parts(x-1,y).x
		var south := _smooth_parts(x,y+1).x
		var north := _smooth_parts(x,y-1).x
		var up := Vector2(east-west,south-north)/(2.0*metres)
		var slope := up.length()
		if slope<MIN_SLOPE: return ground
		var run := (edge-smooth)/slope
		var ramp := floorf((edge-run*STAIR_GRADE)/STAIR_METRES)*STAIR_METRES
		if ramp<=ground: return ground
		var wall := _point(x,y)+up/slope*run
		var zone := 1.0-smoothstep(STAIR_WIDTH.x,STAIR_WIDTH.y,absf(stairs.get_noise_2d(wall.x,wall.y)))
		var curve := (east+west+south+north-4.0*smooth)/(metres*metres)
		zone = maxf(zone,smoothstep(HOLLOW_CURVE.x,HOLLOW_CURVE.y,curve))
		return lerpf(ground,ramp,zone*cliffs)

	## Continuous terrain height (m) at the cell's sample point.
	func height(x: int, y: int) -> float:
		return shape(x,y).x

	## Height in whole 0.25 m steps with the landmarks (TerrainLandmarks)
	## standing on it.
	func raw_steps(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		var cached: Variant = raw.get(key)
		if cached!=null: return cached
		# Lakes keep their water; landmarks stand on dry ground only.
		var natural := natural_steps(x,y)
		var result := natural if is_water(x,y) else maxi(natural,owner._landmarks.steps_at(owner,x,y,landmarks))
		raw[key] = result
		return result

	## Height in whole 0.25 m steps before landmarks (the natural ground of
	## shape).
	func natural_steps(x: int, y: int) -> int:
		var ground := shape(x,y).w
		if climate(x,y)==TerrainAsh.BIOME:
			var at := _centre(x,y)
			ground += TerrainAsh.relief(ash.get_noise_2d(at.x,at.y),ash_relief.get_noise_2d(at.x,at.y))
		return floori(clampf(ground,WATER_METRES,PEAK_METRES)/STEP_METRES)

	static func _despeckle(own: int, a: int, b: int) -> int:
		return maxi(a,b) if own>maxi(a,b) else (mini(a,b) if own<mini(a,b) else own)

	## Height in 0.25 m steps with the stream beds cut in.
	func level(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		var cached: Variant = beds.get(key)
		if cached!=null: return cached
		var own := terrain_level(x,y)
		var cells := _stream_cells(x,y)
		# A bed below lake level is none: the lake fills the cell (holds_lake).
		if cells.has(key): own = maxi(_bed(x,y),0)
		elif (not cells.is_empty() or _region_edge(x,y)) and not is_water(x,y):
			# Banks: dry ground level with a neighbouring bed rises a step, so
			# stream water never runs out flat to a cell border (user
			# 2026-09-29: angular overflow); a mouth's bed is at lake level.
			# Inside a region without streams no neighbour holds a bed.
			var raised := false
			for dy in range(-1,2):
				for dx in range(-1,2):
					if not raised and (dx!=0 or dy!=0) and not stream_info(x+dx,y+dy).is_empty() and not is_water(x+dx,y+dy) and maxi(_bed(x+dx,y+dy),0)==own: raised = true
			if raised: own += BED_STEPS
		beds[key] = own
		return own

	## The bed of a stream cell (steps): BED_STEPS (lava: LAVA_BED_STEPS)
	## below its terrain, basins sunk to their centre's. Water at or below lake
	## level is the lake's (holds_lake); level() never cuts below lake level.
	func _bed(x: int, y: int) -> int:
		var info := stream_info(x,y)
		return int(info.get("bed",terrain_level(x,y)-(LAVA_BED_STEPS if info.has("lava") else BED_STEPS)))

	## Traces through a cell (0: no stream); in a lake only a stream's mouth
	## cell (TerrainStreams.region_cells).
	func stream(x: int, y: int) -> int:
		return int(stream_info(x,y).get("count",0))

	## The cell's stream data (TerrainStreams.region_cells), empty without.
	func stream_info(x: int, y: int) -> Dictionary:
		return _stream_cells(x,y).get(Vector2i(x,y),{})

	## Whether a cell lies on its stream region's rim (a neighbour belongs to
	## another region).
	static func _region_edge(x: int, y: int) -> bool:
		var local := Vector2i(posmod(x,TerrainStreams.REGION_CELLS),posmod(y,TerrainStreams.REGION_CELLS))
		return mini(local.x,local.y)==0 or maxi(local.x,local.y)==TerrainStreams.REGION_CELLS-1

	## The stream cells of the region holding a cell.
	func _stream_cells(x: int, y: int) -> Dictionary:
		var region := Vector2i(floori(float(x)/TerrainStreams.REGION_CELLS),floori(float(y)/TerrainStreams.REGION_CELLS))
		var cells: Variant = stream_regions.get(region)
		if cells==null:
			cells = owner._streams.region_cells(owner,Vector2i(x,y))
			stream_regions[region] = cells
		return cells

	## Height in 0.25 m steps before the stream beds; one-cell spikes, pits,
	## ridges and trenches removed.
	func terrain_level(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		var cached: Variant = levels.get(key)
		if cached!=null: return cached
		var own := raw_steps(x,y)
		if not is_water(x,y):
			own = _despeckle(own,raw_steps(x,y-1),raw_steps(x,y+1))
			own = _despeckle(own,raw_steps(x+1,y),raw_steps(x-1,y))
		var result := maxi(own,0)
		levels[key] = result
		return result

	## Whether the lake's water fills a cell: a lake cell, or a stream cell
	## whose bed lies at or would lie below lake level (a mouth, a channel or
	## basin at lake level). All water at lake level is the lake's (user
	## 2026-09-30: one surface, no two waters meeting flush); a stream reaches
	## it over a step, as a cascade. Its ground keeps its biome.
	func holds_lake(x: int, y: int) -> bool:
		var key := Vector2i(x,y)
		var cached: Variant = lakes.get(key)
		if cached!=null: return cached
		var info := stream_info(x,y)
		var result := is_water(x,y) or (not info.is_empty() and not info.has("lava") and _bed(x,y)<=0)
		lakes[key] = result
		return result

	func is_water(x: int, y: int) -> bool:
		var key := Vector2i(x,y)
		var cached: Variant = water.get(key)
		if cached!=null: return cached
		var result := shape(x,y).x<WATER_METRES
		water[key] = result
		return result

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
		if not owner.forced_climate.is_empty():
			biomes[key] = owner.forced_climate
			return owner.forced_climate
		var at := _centre(x,y)
		var wx := at.x
		var wz := at.y
		var h := height(x,y)
		var t := temperature.get_noise_2d(wx,wz)-h*0.03
		var m := moisture.get_noise_2d(wx,wz)
		var result := "grass"
		var rocky := shape(x,y).y>STONE_MASK or h>STONE_METRES
		if h>SNOW_METRES or (rocky and t<COLD): result = "snow"
		elif rocky: result = TerrainAsh.BIOME if TerrainAsh.is_ash(ash.get_noise_2d(wx,wz)) else "stone"
		elif t>0.22 and m<-0.05: result = "desert"
		elif m>0.3 and h<2.0: result = "swamp"
		elif m>0.08: result = "forest"
		if result in ["grass","forest"] and grove.get_noise_2d(wx,wz)>0.52: result = "grove"
		biomes[key] = result
		return result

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
		elif holds_lake(x,y): kind = "ice" if climate(x,y)=="snow" else "water_shallow"
		var result := {"x":x,"y":y,"level":level(x,y),"kind":kind,"biome":surface}
		# The climate picks the bed under the water (TerrainBare.LAKE_BEDS).
		if kind!="ground": result["climate"] = climate(x,y)
		if stream(x,y)>0:
			# Traces through the cell and along its edges (TerrainContourStream;
			# the rock walls stay flat where it falls, TerrainContourWalls).
			var info := stream_info(x,y)
			result["stream"] = info.count
			result["in"] = info.in
			result["out"] = info.out
			if info.has("pour"): result["pour"] = info.pour
			# Lava (TerrainStreams): the same bed and surfaces, its own look.
			if info.has("lava"): result["lava"] = true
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
			chunk.tiles.append(tile)
	return chunk if chunk.valid(_config) else null

## The world's stream network (traces per region; review tools).
func stream_network() -> TerrainStreams:
	return _streams

## The world's landmark sites (review tools).
func landmark_sites() -> TerrainLandmarks:
	return _landmarks

## Size (m) of a generator cell.
func cell_metres() -> float:
	return _metres

## Cells per chunk side.
func chunk_cells() -> int:
	return _config.get_value("chunk_cells")

## A stable hex digest of this world for a rule's `kind` and `key` (pools).
func digest(kind: String, key: String) -> String:
	return _seed.domain_hash(kind,CONTRACT+"|"+_world+"|"+key)

## A hash salt of this world for a rule's own `salt` (landmarks).
func world_salt(salt: int) -> int:
	return (int(_seeds["micro"])^salt)&TerrainBare.MASK
