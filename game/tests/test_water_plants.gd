extends SceneTree
## Water plants (user 2026-10-04 and 2026-10-08), on the generator's data
## only: the catalogue holds them for every habitat; a seed gives the same
## plants every time and whatever the order of the chunks; every plant
## stands where its habitat and its own depth range allow (bank plants in
## the shallows and on the wet bank, floating plants on still open water,
## submerged plants under the surface of a lake or river), frozen water
## carries the snow biome's bank plants only, the special waters' plants
## stand in special waters only, lava and puddles carry none; a plant under
## water moves with the swell and one in running water with the current;
## a pond's floating leaves lie inside its outline and clear of each other;
## and the test seeds show every habitat and every kind of water.

const SEEDS := ["1","2","3"]
## Chunks searched per seed (a square of this radius round the origin) and
## the wet ones judged among them.
const SEARCH := 18
const JUDGED := 48
const KINDS := ["lake","pond","brook","bank"]

var pond_leaves := 0
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var catalog := WorldPropCatalog.load_default()
	check(catalog.errors.is_empty(),"the catalogue loads without errors: "+", ".join(catalog.errors))
	check(catalog.has_water_plants(),"the catalogue holds water plants")
	var habitats := {}
	var kinds := {}
	var special := 0
	var frozen := 0
	var total := 0
	var wet := 0
	for seed_text: String in SEEDS:
		var plants := _plants(seed_text,catalog)
		var again := _plants(seed_text,catalog)
		check(plants!=null,"seed %s: water plants are made" % seed_text)
		if plants==null: continue
		var judged := 0
		for coord: ChunkCoord in _chunks():
			if judged>=JUDGED: break
			var found := plants.candidates(coord)
			if found.is_empty(): continue
			judged += 1
			wet += 1
			total += found.size()
			# The second set reads its chunks in the opposite order.
			check(_ids(found)==_ids(again.candidates(coord)),"seed %s chunk %s: the same plants on every read" % [seed_text,coord.key()])
			var ponds := plants.ponds_of(coord)
			_judge_ponds(found,ponds,"seed %s chunk %s" % [seed_text,coord.key()])
			for candidate: Dictionary in found:
				var water := plants.spot(candidate.x,candidate.z,ponds)
				var place := "seed %s %s (%.1f, %.1f) %s" % [seed_text,candidate.key,candidate.x,candidate.z,candidate.prop.id]
				_judge(candidate,water,place,plants.near_shore(TerrainEdits.column_at(candidate.x,candidate.z)))
				habitats[candidate.habitat] = true
				if not water.is_empty():
					kinds[water.kind] = true
					if water.frozen: frozen += 1
				if candidate.prop.special_water: special += 1
		check(judged>0,"seed %s: wet chunks with water plants near the origin" % seed_text)
		# Reading the chunks backwards gives the same plants (no order, no state).
		var first: ChunkCoord = _chunks()[0]
		again.candidates(_chunks()[-1])
		check(_ids(plants.candidates(first))==_ids(again.candidates(first)),"seed %s: the order of the chunks does not matter" % seed_text)
	for habitat: String in WorldWaterPlants.HABITATS:
		check(habitats.has(habitat),"the seeds show the habitat "+habitat)
	for kind: String in KINDS:
		check(kinds.has(kind),"the seeds show plants of the water kind "+kind)
	check(pond_leaves>0,"the seeds show floating leaves on a pond")
	print("WATER PLANTS: %d plants in %d wet chunks (%.1f per chunk), %d special, %d at frozen water" % [total,wet,float(total)/maxf(1.0,float(wet)),special,frozen])
	print("WATER PLANT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## One plant against the natural water at its spot; `shore`: dry ground is near.
func _judge(candidate: Dictionary, water: Dictionary, place: String, shore: bool) -> void:
	var prop: Dictionary = candidate.prop
	check(not water.is_empty(),place+": stands at water")
	if water.is_empty(): return
	var depth: float = water.depth
	var fits: Vector2 = prop.water_depth
	check(prop.layer==WorldPropCatalog.WATER_LAYER and prop.habitat==candidate.habitat,place+": a water plant of its habitat")
	check(prop.biomes.has(water.biome) and candidate.biome==water.biome,place+": grows in the biome "+str(water.biome))
	check(depth>=fits.x and depth<=fits.y,place+": water %.2f m within its range %s" % [depth,fits])
	check(not prop.special_water or water.special,place+": a special water's plant in special water")
	match str(candidate.habitat):
		WorldWaterPlants.BANK:
			check(depth<=WorldWaterPlants.BANK_DEPTH and not (water.kind=="pond"),place+": a bank plant in the shallows or on the bank")
			check(water.kind!="lake" or shore,place+": a bank plant in a lake keeps to the shore")
		WorldWaterPlants.AFLOAT:
			check(water.still and not water.frozen and depth>=WorldWaterPlants.AFLOAT_DEPTH,place+": floats on still open water")
		WorldWaterPlants.BED:
			check(water.kind=="lake" and not water.frozen,place+": stands under open water of a lake or river")
	if water.frozen:
		check(candidate.habitat==WorldWaterPlants.BANK and water.biome==WorldWaterPlants.FROZEN_BIOME,place+": frozen water carries the snow's bank plants only")
	# How the water moves it: the swell under water, the current in running
	# water, the surface waves in still open water (W0), else the wind.
	var motion := WorldWaterPlants.motion_of(candidate)
	var open: bool = depth>0.0 and not water.frozen
	var wanted := WorldWaterPlants.SWELL if candidate.habitat==WorldWaterPlants.BED else ("" if not open else (WorldWaterPlants.WAVES if water.still else WorldWaterPlants.FLOW))
	check(motion==wanted,place+": moved by '%s'" % wanted)

## A pond's floating leaves lie wholly on its water and clear of each
## other (user 2026-10-09: small ponds carry only what fits into them).
func _judge_ponds(found: Array[Dictionary], ponds: Array[Dictionary], place: String) -> void:
	var lying: Array[Dictionary] = []
	for candidate: Dictionary in found:
		if candidate.habitat!=WorldWaterPlants.AFLOAT or int(candidate.water.pond)<0: continue
		pond_leaves += 1
		check(WorldWaterPlants.fits_pond(ponds[int(candidate.water.pond)],candidate.prop,candidate.x,candidate.z),"%s %s: floats inside its pond's outline" % [place,candidate.prop.id])
		var reach := WorldPropScatter.ground_rect(candidate.prop).size.x*0.5
		for other: Dictionary in lying:
			check(Vector2(candidate.x-other.x,candidate.z-other.z).length()>=reach+float(other.reach),"%s %s: clear of the pond's other leaves" % [place,candidate.prop.id])
		lying.append({"x":candidate.x,"z":candidate.z,"reach":reach})

func _plants(seed_text: String, catalog: WorldPropCatalog) -> WorldWaterPlants:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	return WorldWaterPlants.create(WorldSeed.create(seed_text),catalog,TerracedWorldGenerator.Field.new(generator),TerrainNaturalField.create(generator))

## The searched chunks, nearest the origin first.
func _chunks() -> Array[ChunkCoord]:
	var result: Array[ChunkCoord] = []
	for ring in range(SEARCH+1):
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(y))==ring: result.append(ChunkCoord.create(x,y))
	return result

static func _ids(candidates: Array[Dictionary]) -> Array:
	return candidates.map(func(candidate: Dictionary) -> String: return "%s@%.3f,%.3f/%s" % [candidate.prop.id,candidate.x,candidate.z,candidate.key])
