extends SceneTree

const Contours = preload("res://scripts/world/terrain_contour_data.gd")
const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else: print("PASS: " + message)

func address(x: int, y: int, config: WorldGenerationConfig) -> WorldAddress:
	return WorldAddress.from_cells("overworld", x, y, "ground", config)

func run() -> void:
	var config := WorldGenerationConfig.from_data({"chunk_cells":8})
	var seed := WorldSeed.create("18446744073709551615")
	var data := Contours.create(seed, config)
	check(data != null, "Factory accepts frozen generator inputs")
	check(data.identity() == "6146ae9980ef7b2ce15d053e55047a15ce12d7f11506a5b05a37fc93c612e6a3", "Independent Python derived identity golden")
	for mask in range(1,15):
		var heights: Array = []
		for bit in range(4): heights.append(100 if mask & (1 << bit) else -100)
		var result := Contours.classify_heights(heights)
		var expected_kind := "saddle_unresolved" if mask in [5,10] else "regular"
		check(result.levels == [{"level_mm":0,"mask":mask,"equal_mask":0,"kind":expected_kind}], "Exact contour mask %d without invented connectivity" % mask)
	for heights in [[-100,-100,-100,-100],[100,100,100,100]]:
		check(Contours.classify_heights(heights) == {"contour_id":"r4c1_band","levels":[]}, "Uniform off-level samples have no contour")
	check(Contours.classify_heights([0,0,0,0]).levels == [{"level_mm":0,"mask":15,"equal_mask":15,"kind":"degenerate"}], "Coincident level is explicitly degenerate")
	check(Contours.classify_heights([0,100,-100,-100]).levels == [{"level_mm":0,"mask":3,"equal_mask":1,"kind":"degenerate"}], "Exact corner equality uses >= mask and equality mask")
	check(Contours.classify_heights([-251,-249,-249,-251]).levels == [{"level_mm":-250,"mask":6,"equal_mask":0,"kind":"regular"}], "Negative level floor/ceil excludes nearby non-crossed levels")
	var widest := Contours.classify_heights([-2100,2100,-2100,2100])
	check(widest.levels.size() == 17 and widest.levels[0].level_mm == -2000 and widest.levels[16].level_mm == 2000, "Bounded context emits at most 17 levels")
	for bad: Variant in [null, {}, "0", [], [0,0,0], [0,0,0,0,0], [0.0,0,0,0], [true,0,0,0], ["0",0,0,0], [2101,0,0,0], [-2101,0,0,0], [INF,0,0,0], [9223372036854775807,0,0,0]]:
		check(Contours.classify_heights(bad).is_empty(), "Malformed or out-of-contract sample array fails closed " + str(bad))
	check(Contours.new().cell(address(0,0,config)).is_empty() and Contours.new().border(ChunkCoord.create(0,0),"east").is_empty(), "Unconfigured object fails closed")
	check(Contours.create(null,config) == null and Contours.create(seed,null) == null, "Missing factory inputs rejected")
	check(Contours.create(seed,config,"overworld",2) == null and Contours.create(seed,config,"bad/world") == null, "Unsupported version and malformed world rejected")
	var invalid_seed := WorldSeed.new()
	invalid_seed.value = "01"
	var invalid_config := WorldGenerationConfig.new()
	invalid_config._data.chunk_cells = 7
	check(Contours.create(invalid_seed,config) == null and Contours.create(seed,invalid_config) == null, "Malformed seed/config rejected")
	var invalid_coord := ChunkCoord.new()
	invalid_coord.x = ChunkCoord.LIMIT + 1
	check(data.border(null,"east").is_empty() and data.border(invalid_coord,"east").is_empty() and data.border(ChunkCoord.create(0,0),"bad").is_empty(), "Invalid border requests fail closed")
	check(data.cell(null).is_empty(), "Null cell rejected")
	check(data.cell(WorldAddress.from_cells("other",0,0,"ground",config)).is_empty(), "Foreign world rejected")
	check(data.cell(WorldAddress.from_cells("overworld",0,0,"bridge",config)).is_empty(), "Non-ground surface rejected")
	var malformed := address(0,0,config)
	malformed.cell_x = 8
	check(data.cell(malformed).is_empty(), "Mutated invalid local cell rejected")
	# Python SHA-256/unbounded integer oracle, independent from this implementation.
	var golden := data.cell(address(-55,0,config))
	var heights: Array = []
	for corner in golden.corners: heights.append(corner.height_mm)
	check(heights == [-1245,-1260,-1261,-1246], "Independent four-corner integer golden")
	check(golden.contours == [{"level_mm":-1250,"mask":9,"equal_mask":0,"kind":"regular"}], "Independent generated contour classification golden")
	check(golden.edges[0].crossings[0].t == [1,3] and golden.edges[2].crossings[0].t == [4,15], "Independent exact rational edge crossings")
	check(golden.tile.address == address(-55,0,config).as_data(config) and golden.tile.contour_id == "r4c1_contoured" and golden.tile.variant == 0, "Derived descriptor reuses existing addressed contract")
	check(not golden.has("surfaces") and not golden.has("connectors") and not golden.has("traversable"), "Classification envelope cannot grant traversal or connectors")
	var serialized := JSON.stringify(golden)
	check(serialized.sha256_text() == "e47900dee1c3ae4088c3289c58f2873191849f0ccb2bdd31e75bb6856b08c91e", "Independent complete cell-envelope hash golden")
	var exact := data.cell(address(26,-99,config))
	var prior := data.cell(address(25,-99,config))
	check(exact.edges[0].crossings[0].t == [0,1] and prior.edges[0].crossings[0].t == [1,1], "Exact endpoint fractions reduce to zero/one")
	check(exact.edges[0].crossings[0].key == prior.edges[0].crossings[0].key and exact.edges[0].crossings[0].key == exact.corners[0].key, "Shared contour endpoint uses a single corner identity")
	var coincident := data.cell(address(-204,-369,config))
	check(coincident.edges[0].crossings == [{"level_mm":250,"kind":"coincident","start":coincident.corners[0].key,"end":coincident.corners[1].key}], "Flat on-level edge emits an explicit coincident interval")
	var real_seam := data.border(ChunkCoord.create(-7,-1),"south")
	check(real_seam[1].crossings.size() == 1 and real_seam[1].crossings[0].t == [1,3] and real_seam == data.border(ChunkCoord.create(-7,0),"north"), "Nonempty real contour crossing matches across a chunk seam")
	for size in [8,16,32,64]:
		var cfg := WorldGenerationConfig.from_data({"chunk_cells":size})
		var contour := Contours.create(seed,cfg)
		for pair in [[-1,-1],[0,0],[-7,11],[31,-32],[ChunkCoord.LIMIT-1,-ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,ChunkCoord.LIMIT-1]]:
			var coord := ChunkCoord.create(pair[0],pair[1])
			var east := contour.border(coord,"east")
			var south := contour.border(coord,"south")
			check(east.size() == size and east == contour.border(ChunkCoord.create(coord.x+1,coord.y),"west"), "Identical full E/W edge records %d %s" % [size,coord.key()])
			check(south.size() == size and south == contour.border(ChunkCoord.create(coord.x,coord.y+1),"north"), "Identical full S/N edge records %d %s" % [size,coord.key()])
			var x: int = (coord.x+1)*size
			var y: int = (coord.y+1)*size
			var cells := [contour.cell(address(x-1,y-1,cfg)),contour.cell(address(x,y-1,cfg)),contour.cell(address(x,y,cfg)),contour.cell(address(x-1,y,cfg))]
			var corner: Dictionary = cells[0].corners[2]
			check(corner == cells[1].corners[3] and corner == cells[2].corners[0] and corner == cells[3].corners[1], "Four cells share exact corner and southeast owner %d %s" % [size,coord.key()])
			check(corner.owner_chunk == ChunkCoord.create(coord.x+1,coord.y+1).key(), "Unique corner publication owner %d %s" % [size,coord.key()])
			check(cells[0].edges[1] == cells[1].edges[3] and cells[0].edges[2] == cells[3].edges[0] and cells[0].edges[1] == east[size-1] and cells[0].edges[2] == south[size-1], "Cell/border classification parity across seams %d %s" % [size,coord.key()])
			var again := Contours.create(seed,cfg)
			check(again.cell(address(x,y,cfg)) == cells[2] and again.cell(address(x-1,y-1,cfg)) == cells[0], "Fresh instance / reversed generation order %d %s" % [size,coord.key()])
		for pair in [[ChunkCoord.LIMIT,ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,-ChunkCoord.LIMIT],[ChunkCoord.LIMIT,-ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,ChunkCoord.LIMIT]]:
			var coord := ChunkCoord.create(pair[0],pair[1])
			var end := contour.cell(address(coord.x*size+size-1,coord.y*size+size-1,cfg))
			check(not end.is_empty() and end.edges[1] == contour.border(coord,"east")[size-1] and end.edges[2] == contour.border(coord,"south")[size-1], "Closed domain extrema remain exact and bounded %d %s" % [size,coord.key()])
		check(contour.cell(address(-55,0,cfg)).contours == golden.contours, "Partition size preserves geometric contour classification %d" % size)
	for index in range(100):
		seed.domain_hash("visual",str(index))
		seed.domain_hash("resources",str(index))
		randf()
	check(JSON.stringify(data.cell(address(-55,0,config))) == serialized, "Random domains and global RNG cannot perturb contours")
	golden.corners[0].height_mm = 42
	golden.edges.clear()
	check(JSON.stringify(data.cell(address(-55,0,config))) == serialized, "Returned data mutation cannot poison later queries")
	seed.value = "1"
	config._data.chunk_cells = 16
	var cfg8 := WorldGenerationConfig.from_data({"chunk_cells":8})
	check(JSON.stringify(data.cell(address(-55,0,cfg8))) == serialized, "Factory snapshots caller seed/config")
	check(Contours.create(seed,cfg8).identity() != data.identity() and Contours.create(WorldSeed.create("18446744073709551615"),config).identity() != data.identity(), "Seed/config identity changes are explicit")
	check(Contours.create(seed,cfg8,"other").identity() != Contours.create(seed,cfg8).identity(), "World identity is namespaced")
	var generator := Generator.create(WorldSeed.create("18446744073709551615"),cfg8)
	check(generator.generate(ChunkCoord.create(0,0)).base_hash(cfg8) == "c1d67ff757b4a4a31cd28b4e11c035218410fb321ab3fcebd72683f5efc93bbd", "Frozen v1 output unchanged after contour queries")
	var workers: Array[Thread] = []
	for index in range(2):
		var worker := Thread.new()
		var task := func() -> String: return JSON.stringify(data.cell(address(-55,0,cfg8)))
		var error := worker.start(task)
		check(error == OK, "Independent data test worker starts")
		if error == OK: workers.append(worker)
	for worker in workers: check(worker.wait_to_finish() == serialized, "Test worker matches serial contour data")
	print("TERRAIN CONTOUR DATA: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
