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
## Climate fields pick biomes; lakes keep the cell grid as their shore
## (frozen where the snow climate reaches their surface, Field.frost) over
## real, stepped beds below it (A4.8, user 2026-09-30: visible through the
## water); rounded ponds and puddles are placed per chunk;
## streams run from springs down to the lakes in a bed one step deep
## (TerrainStreams). The stone mountains hold ash fields of uneven ground
## whose lava runs on the same traces into lava lakes (TerrainStreams, a
## second liquid). Depth forms (TerrainDepths: gorges, craters, sinkholes,
## mountain lakes) carve the ground after the despeckle; ground below the
## lakes' level holds groundwater, a crater or mountain lake its own level.
## Pure data: no scene, asset or global RNG owner. Noise objects live per call.

## Distance (m) of a ground point from the world's spawn (landmarks and lava
## keep clear of it).
static func from_spawn(point: Vector2) -> float:
	return point.distance_to(Vector2(SPAWN.x,SPAWN.z))

## Rules version (WorldDescriptor.GENERATOR_VERSION counts the world format
## it belongs to: v6 relief = descriptor 2; 7 = v6 with massifs, passes,
## rock stairs, landmarks and basins = descriptor 3; 8 = depth forms, lake
## beds and the water model of A4.8 = descriptor 4, user 2026-09-30).
## CONTRACT names the v6 relief and seeds its noise, so a seed keeps its
## landscape across rules versions.
const VERSION := 8
const CONTRACT := "r6-terrain-v6"
const STEP_MM := 250
## The world's spawn point (WorldRoot.SPAWN; landmarks keep clear of it).
const SPAWN := Vector3(0.0,0.1,5.0)
## TerrainSpots.near: any level.
const ANY_LEVEL := -2147483648
const STEP_METRES := 0.25
## Shading band of the tops (TerrainContourMesher.shade): 2 m.
const BAND_STEPS := 8
## Natural ground stays below this (edits reach TerrainEdits.MAX_HEIGHT);
## the rare taller summit is cut flat here.
const PEAK_METRES := 40.0
## Biomes (v6): stone and snow are mountain biomes: stone inside the mask
## (or above STONE_METRES), snow on its tops and on cold mountains.
const STONE_MASK := 0.45
const STONE_METRES := 9.0
const SNOW_METRES := 17.0
const COLD := -0.42
## The temperature falls this much per metre of height.
const LAPSE := 0.03
## Frost margin (Field.frost) of water above the snow line.
const FROZEN := 1.0
## Noise domain offsets per seed lie within this many metres of the origin.
const DOMAIN_SPAN := 50000
const LAYERS := ["continent","detail","temperature","moisture","grove","mountain_mask","mountain","massif","cliff_zone","passes","stairs","micro","ash","ash_relief",
	"warp","form","ridge","valley","table","ladder","flank","erosion","outlier","river","river_warp","river_bed"]
## Noise per layer: wavelength (m) and fBm octaves.
const LAYER_NOISE := {"continent":Vector2(800,3),"detail":Vector2(160,5),"temperature":Vector2(700,3),"moisture":Vector2(550,3),
	"grove":Vector2(100,2),"mountain_mask":Vector2(750,2),"mountain":Vector2(350,4),"massif":Vector2(900,1),
	"cliff_zone":Vector2(420,2),"passes":Vector2(100,2),"stairs":Vector2(60,1),"micro":Vector2(40,2),"ash":Vector2(90,2),
	"ash_relief":Vector2(14,2),"warp":Vector2(260,2),"form":Vector2(1000,1),"ridge":Vector2(300,1),"valley":Vector2(170,2),
	"table":Vector2(320,3),"ladder":Vector2(170,1),"flank":Vector2(240,1),"erosion":Vector2(1300,2),"outlier":Vector2(260,2),
	"river":Vector2(640,1),"river_warp":Vector2(150,2),"river_bed":Vector2(110,1)}
## Continuous height (m) below which lakes form; lake surfaces sit at step
## WATER_LEVEL, and all ground below it holds groundwater up to it (a crater
## or mountain lake keeps its own level, TerrainDepths).
const WATER_METRES := 0.0
const WATER_LEVEL := 0
## Lake beds (A4.8): the ground under a lake steps down in bands of
## BED_BAND steps with its continuous depth, at least one step below the
## water; water this many steps deep or more, ringed by water, is deep.
const BED_BAND := 2
const DEEP_STEPS := 6
## Banks (beach) lie beside open water at most this many steps above it.
const BANK_STEPS := 2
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
var _depths := TerrainDepths.new()
var _rifts := TerrainRifts.new()
## A test stage (AncientStage, user 2026-09-30): every cell takes this climate
## biome ("" = the normal climate rules); set before the first chunk.
var forced_climate := ""
## A cave's space (A4.8, user 2026-10-09): the cells are this layout's floors
## in solid rock, with no forms or landmarks; its lakes, streams and lava are
## its own (CaveWaters, the layout's; "" and null: the overworld); set before
## the first chunk.
var cave: CaveLayout
var cave_id := ""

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
	if cave!=null: stage += "|cave:%s|%d|w%d" % [cave_id,cave.tier,CaveWaters.VERSION]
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
	## The mountain and hill noise's first TerrainRelief.SMOOTH_OCTAVES, and
	## their share of the full noise's amplitude (fBm normalises by the sum of
	## the octave gains).
	var mountain_low: FastNoiseLite
	var detail_low: FastNoiseLite
	var mountain_scale := 1.0
	var detail_scale := 1.0
	## The generator's cell size and noise domain offset (read per cell).
	var metres := 2.0
	var offset := Vector2.ZERO
	var ash: FastNoiseLite
	var ash_relief: FastNoiseLite
	## The mountains' noise (TerrainMountains): the domain warp, the form
	## scores, ridges, valleys, table tops, the tier ladder's shift, the
	## flanks' steepness, how worn a massif is and the mask's outliers.
	var warp: FastNoiseLite
	var form: FastNoiseLite
	var ridge: FastNoiseLite
	var valley: FastNoiseLite
	var table: FastNoiseLite
	var ladder: FastNoiseLite
	var flank: FastNoiseLite
	var erosion: FastNoiseLite
	var outlier: FastNoiseLite
	## The rivers' noise (TerrainRivers): the channels' lines, their bends,
	## and the bed's depth and width along them; and how far a river lowered
	## the continuous height of a cell (m).
	var river: FastNoiseLite
	var river_warp: FastNoiseLite
	var river_bed: FastNoiseLite
	var river_cuts := {}
	## A cave's waters (null: none, or the overworld).
	var waters: CaveWaters
	var shapes := {}
	var reliefs := {}
	## The mountain per cell (TerrainRelief._relief) and the summits per grid
	## cell and kind (TerrainMountains._summit).
	var mountains := {}
	var summits := {}
	var smooths := {}
	var landmarks := {}
	## Depth sites per region (TerrainDepths.near) and the forms per cell.
	var depth_sites := {}
	var forms := {}
	var bases := {}
	## Stream cells per stream region (TerrainStreams.region_cells), so the
	## hot path skips its lock.
	var stream_regions := {}
	## The streams' potential and way on per cell and its meander noise
	## (TerrainStreamRoute).
	var stream_potentials := {}
	var stream_ways := {}
	var stream_meander: FastNoiseLite
	var raw := {}
	var levels := {}
	var beds := {}
	var water := {}
	var lakes := {}
	var biomes := {}

	func _init(generator: TerracedWorldGenerator) -> void:
		owner = generator
		waters = generator.cave.waters if generator.cave!=null else null
		metres = generator._metres
		offset = generator._offset
		for layer: String in LAYERS:
			var spec: Vector2 = LAYER_NOISE[layer]
			set(layer,TerracedWorldGenerator._noise(generator._seeds[layer],1.0/spec.x,int(spec.y)))
		mountain_low = _low_noise(generator,"mountain")
		detail_low = _low_noise(generator,"detail")
		mountain_scale = _gains(TerrainRelief.SMOOTH_OCTAVES)/_gains(int((LAYER_NOISE["mountain"] as Vector2).y))
		detail_scale = _gains(TerrainRelief.SMOOTH_OCTAVES)/_gains(int((LAYER_NOISE["detail"] as Vector2).y))

	static func _low_noise(generator: TerracedWorldGenerator, layer: String) -> FastNoiseLite:
		var spec: Vector2 = LAYER_NOISE[layer]
		return TerracedWorldGenerator._noise(generator._seeds[layer],1.0/spec.x,TerrainRelief.SMOOTH_OCTAVES)

	static func _gains(octaves: int) -> float:
		return 2.0-pow(0.5,octaves-1)

	## Relief shape at the cell's sample point (TerrainRelief.shape):
	## Vector4(continuous height m, mountain mask, cliffiness, natural ground m).
	func shape(x: int, y: int) -> Vector4:
		if owner.cave!=null:
			var floor := float(owner.cave.level(x,y))*STEP_METRES
			return Vector4(floor,0.0,0.0,floor)
		return TerrainRelief.shape(self,x,y)

	## The cell's centre in the noise domain (climate and the ash relief).
	func _centre(x: int, y: int) -> Vector2:
		return Vector2((x+0.5)*metres+offset.x,(y+0.5)*metres+offset.y)

	## Continuous terrain height (m) at the cell's sample point.
	func height(x: int, y: int) -> float:
		return shape(x,y).x

	## Height in whole 0.25 m steps with the landmarks (TerrainLandmarks)
	## standing on it.
	func raw_steps(x: int, y: int) -> int:
		if owner.cave!=null: return owner.cave.level(x,y)
		var key := Vector2i(x,y)
		var cached: Variant = raw.get(key)
		if cached!=null: return cached
		# Lakes keep their beds; landmarks stand on dry ground only.
		var natural := natural_steps(x,y)
		var result := natural if lake_ground(x,y) else maxi(natural,owner._landmarks.steps_at(owner,x,y,landmarks))
		raw[key] = result
		return result

	## Height in whole 0.25 m steps before landmarks (the natural ground of
	## shape); under a lake its bed, stepping down BED_BAND steps per band of
	## depth, at least one step below the water.
	func natural_steps(x: int, y: int) -> int:
		if owner.cave!=null: return owner.cave.level(x,y)
		var ground := shape(x,y).w
		if ground<WATER_METRES: return maxi(-maxi(1,(floori(-ground/STEP_METRES)/BED_BAND)*BED_BAND),TerrainEdits.MIN_HEIGHT)
		if climate(x,y)==TerrainAsh.BIOME:
			var at := _centre(x,y)
			ground += TerrainAsh.relief(ash.get_noise_2d(at.x,at.y),ash_relief.get_noise_2d(at.x,at.y))
		return floori(clampf(ground,WATER_METRES,PEAK_METRES)/STEP_METRES)

	static func _despeckle(own: int, a: int, b: int) -> int:
		return maxi(a,b) if own>maxi(a,b) else (mini(a,b) if own<mini(a,b) else own)

	## Height in 0.25 m steps with the stream beds cut in
	## (TerrainStreams.level_of).
	func level(x: int, y: int) -> int:
		var key := Vector2i(x,y)
		var cached: Variant = beds.get(key)
		if cached!=null: return cached
		var result := TerrainStreams.level_of(self,x,y)
		beds[key] = result
		return result

	## Traces through a cell (0: no stream); in a lake only a stream's mouth
	## cell (TerrainStreams.region_cells).
	func stream(x: int, y: int) -> int:
		return int(stream_info(x,y).get("count",0))

	## The cell's stream data (TerrainStreams.region_cells), empty without.
	func stream_info(x: int, y: int) -> Dictionary:
		return TerrainStreams.cells_of(self,x,y).get(Vector2i(x,y),{})

	## Height in 0.25 m steps before the depth forms: one-cell spikes, pits,
	## ridges and trenches removed (lake beds stay as generated, dry ground
	## stays at or above the lakes' level).
	func base_level(x: int, y: int) -> int:
		if owner.cave!=null: return owner.cave.level(x,y)
		var key := Vector2i(x,y)
		var cached: Variant = bases.get(key)
		if cached!=null: return cached
		var own := raw_steps(x,y)
		if not lake_ground(x,y):
			own = _despeckle(own,raw_steps(x,y-1),raw_steps(x,y+1))
			own = maxi(_despeckle(own,raw_steps(x+1,y),raw_steps(x-1,y)),WATER_LEVEL)
		bases[key] = own
		return own

	## Height in 0.25 m steps before the stream beds: the base level with the
	## depth forms (TerrainDepths) carved in, at most
	## TerrainDepths.MAX_DEPTH_STEPS below it, and their rims raised.
	func terrain_level(x: int, y: int) -> int:
		if owner.cave!=null: return owner.cave.level(x,y)
		var key := Vector2i(x,y)
		var cached: Variant = levels.get(key)
		if cached!=null: return cached
		var own := base_level(x,y)
		var form := form_at(x,y)
		if form.y!=TerrainDepths.NO_RAISE: own = maxi(own,form.y)
		if form.x!=TerrainDepths.NO_CARVE: own = mini(own,maxi(form.x,own-TerrainDepths.MAX_DEPTH_STEPS))
		var result := maxi(own,TerrainEdits.MIN_HEIGHT)
		levels[key] = result
		return result

	## TerrainDepths.shape_at of a cell: Vector3i(carve, raise, own water level).
	func form_at(x: int, y: int) -> Vector3i:
		if owner.cave!=null: return Vector3i(TerrainDepths.NO_CARVE,TerrainDepths.NO_RAISE,TerrainDepths.NO_TABLE)
		var key := Vector2i(x,y)
		var cached: Variant = forms.get(key)
		if cached!=null: return cached
		var result := owner._depths.shape_at(owner,x,y,depth_sites)
		forms[key] = result
		return result

	## The level (steps) water fills a cell's ground up to: a crater or
	## mountain lake's own, else the lakes' (groundwater).
	func water_table(x: int, y: int) -> int:
		# A cave holds no groundwater: its table lies under every floor but
		# its lakes' (CaveWaters).
		if owner.cave!=null: return waters.water_at(Vector2i(x,y)) if waters!=null else TerrainEdits.MIN_HEIGHT
		var own := form_at(x,y).z
		return own if own!=TerrainDepths.NO_TABLE else WATER_LEVEL

	## Whether the continuous height lies below the lakes' level: a natural
	## lake, whose bed is kept as generated.
	func lake_ground(x: int, y: int) -> bool:
		if owner.cave!=null: return false
		return shape(x,y).x<WATER_METRES

	## Whether water fills a cell: ground below its water level (a lake,
	## groundwater, a crater or mountain lake), or a stream cell whose bed lies
	## at or below it (a mouth, a channel or basin at the water's level). All
	## water at a lake's level is the lake's (user 2026-09-30: one surface, no
	## two waters meeting flush); a stream reaches it over a step, as a
	## cascade. Its ground keeps its biome.
	func holds_lake(x: int, y: int) -> bool:
		var key := Vector2i(x,y)
		var cached: Variant = lakes.get(key)
		if cached!=null: return cached
		var info := stream_info(x,y)
		var result := is_water(x,y) or (not info.is_empty() and not info.has("lava") and TerrainStreams.bed_of(self,x,y)<=water_table(x,y))
		lakes[key] = result
		return result

	## Whether a cell's ground lies below its water level (holds_lake without
	## the stream beds).
	func is_water(x: int, y: int) -> bool:
		var key := Vector2i(x,y)
		var cached: Variant = water.get(key)
		if cached!=null: return cached
		var result := terrain_level(x,y)<water_table(x,y)
		water[key] = result
		return result

	## Deep water (DEEP_STEPS or more) keeps a full ring of water around it.
	func is_deep(x: int, y: int) -> bool:
		if not is_water(x,y) or water_table(x,y)-terrain_level(x,y)<DEEP_STEPS: return false
		for dx in range(-1,2):
			for dy in range(-1,2):
				if not is_water(x+dx,y+dy): return false
		return true

	## Climate biome of a cell, ignoring water (the ground's own; a lake's ice
	## is decided at its surface, frost).
	func climate(x: int, y: int) -> String:
		var key := Vector2i(x,y)
		if biomes.has(key): return biomes[key]
		# A cave's rock, cracked ash round its lava (CaveWaters.ash).
		if owner.cave!=null: return TerrainAsh.BIOME if waters!=null and waters.ash(key) else CaveLayout.BIOME
		if not owner.forced_climate.is_empty():
			biomes[key] = owner.forced_climate
			return owner.forced_climate
		var at := _centre(x,y)
		var wx := at.x
		var wz := at.y
		var h := height(x,y)
		var t := temperature.get_noise_2d(wx,wz)-h*LAPSE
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
		if is_water(x,y): return "ice" if frozen(x,y) else "water"
		var own := climate(x,y)
		if own!="swamp" and bank(x,y): return "beach"
		return own

	## Whether a cell's water is frozen: the snow climate at the height of its
	## water's surface, not of the ground it lies in (user 2026-10-01: a
	## mountain lake at the snow line showed square ice patches, its cells
	## froze by their own heights). So a lake freezes as a whole, or along
	## the smooth line where the cold ends (frost).
	func frozen(x: int, y: int) -> bool:
		return frost(x,y)>=0.0

	## How far a cell's water lies inside the snow climate (0 and above:
	## frozen), in the units of the temperature noise and the mountain mask:
	## smooth across a lake, so the mesher draws the ice's edge between the
	## cells (TerrainContourField "frost").
	func frost(x: int, y: int) -> float:
		if owner.cave!=null: return FROZEN if waters!=null and waters.frozen(Vector2i(x,y)) else -FROZEN
		if not owner.forced_climate.is_empty(): return FROZEN if owner.forced_climate=="snow" else -FROZEN
		var surface := float(water_table(x,y))*STEP_METRES
		if surface>SNOW_METRES: return FROZEN
		var at := _centre(x,y)
		var cold := COLD-(temperature.get_noise_2d(at.x,at.y)-surface*LAPSE)
		return cold if surface>STONE_METRES else minf(cold,shape(x,y).y-STONE_MASK)

	## Dry ground beside open water (not frozen, and no snow ground), at most
	## BANK_STEPS above it: a lake's bank. A cave's shore stays its rock.
	func bank(x: int, y: int) -> bool:
		if owner.cave!=null: return false
		if is_water(x,y) or climate(x,y)=="snow" or terrain_level(x,y)>water_table(x,y)+BANK_STEPS: return false
		for dir: String in DIRS:
			var other: Vector2i = Vector2i(x,y)+DIRS[dir]
			if is_water(other.x,other.y) and not frozen(other.x,other.y): return true
		return false

	func cell(x: int, y: int) -> Dictionary:
		var kind := "ground"
		var surface := biome(x,y)
		if surface=="ice": kind = "ice"
		elif is_deep(x,y): kind = "water_deep"
		elif holds_lake(x,y): kind = "ice" if frozen(x,y) else "water_shallow"
		var result := {"x":x,"y":y,"level":level(x,y),"kind":kind,"biome":surface}
		# The climate picks the bed under the water (TerrainBare.LAKE_BEDS);
		# the water stands at its table's level over the bed.
		if kind!="ground":
			result["climate"] = climate(x,y)
			result["water"] = water_table(x,y)
			result["frost"] = frost(x,y)
			# A river's open water flows (TerrainRivers.current); a cave has none.
			if owner.cave==null and (kind=="water_shallow" or kind=="water_deep"):
				var current := TerrainRivers.current(self,x,y)
				if current!=Vector2.ZERO: result["current"] = current
		if stream(x,y)>0:
			# Traces through the cell and along its edges (TerrainContourStream;
			# the rock walls stay flat where it falls, TerrainContourWalls).
			var info := stream_info(x,y)
			result["stream"] = info.count
			result["in"] = info.in
			result["out"] = info.out
			if info.has("pour"): result["pour"] = info.pour
			if info.has("along"): result["along"] = info.along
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

## The world's landmark sites (review tools, depth forms keep clear of them).
func landmark_sites() -> TerrainLandmarks:
	return _landmarks

## The world's depth form sites (review tools, their streams).
func depth_sites() -> TerrainDepths:
	return _depths

## The world's rift sites (the gates to its caves; they change no terrain).
func rift_sites() -> TerrainRifts:
	return _rifts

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
