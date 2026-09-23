extends SceneTree

const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
const Contours = preload("res://scripts/world/terrain_contour_data.gd")
const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
# Independent manually enumerated boundary-incidence table, not the source algorithm.
const PAIRS := {1:[0,3],2:[0,1],3:[1,3],4:[1,2],6:[0,2],7:[2,3],8:[2,3],9:[0,2],11:[1,2],12:[1,3],13:[0,1],14:[0,3]}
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
	return WorldAddress.from_cells("overworld",x,y,"ground",config)

func segments_at(cell: Dictionary, level: int) -> Array:
	for record: Dictionary in cell.levels:
		if record.level_mm == level: return record.segments
	return []

func verify_cell(cell: Dictionary, addr: WorldAddress, cfg: WorldGenerationConfig) -> bool:
	if cell.is_empty() or cell.levels.size() != cell.source.contours.size(): return false
	for index in range(cell.levels.size()):
		var level: Dictionary = cell.levels[index]
		var source: Dictionary = cell.source.contours[index]
		if level.level_mm != source.level_mm: return false
		if source.equal_mask != 0:
			if level.status != "equality_unresolved" or not level.segments.is_empty(): return false
		elif source.mask in [5,10]:
			if level.status != "saddle_unresolved" or not level.segments.is_empty(): return false
		else:
			if level.status != "regular" or level.segments.size() != 1: return false
			var segment: Dictionary = level.segments[0]
			if segment.owner_address != addr.key(cfg) or segment.owner_chunk != addr.chunk.key(): return false
			if segment.key != cell.identity+"/"+addr.key(cfg)+"/"+str(level.level_mm): return false
			if segment.endpoint_keys.size() != 2 or segment.endpoint_keys[0] >= segment.endpoint_keys[1]: return false
			var expected: Array = []
			for edge_index: int in PAIRS[source.mask]:
				for point: Dictionary in cell.source.edges[edge_index].crossings:
					if point.level_mm == level.level_mm and point.kind == "point": expected.append(point.key)
			expected.sort()
			if segment.endpoint_keys != expected: return false
	return true

func run() -> void:
	var cfg := WorldGenerationConfig.from_data({"chunk_cells":8})
	var seed := WorldSeed.create("18446744073709551615")
	var data := Connectivity.create(seed,cfg)
	check(data != null and data.valid(), "Configured connectivity factory")
	check(data.identity() == "a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7", "Independent Python connectivity identity")
	for mask in range(16):
		var heights: Array = []
		for bit in range(4): heights.append(100 if mask & (1<<bit) else -100)
		var actual := Connectivity.classify_heights(heights)
		var expected: Array = []
		if mask in PAIRS:
			expected = [{"level_mm":0,"status":"regular","edge_pairs":[PAIRS[mask]]}]
		elif mask in [5,10]:
			expected = [{"level_mm":0,"status":"saddle_unresolved","edge_pairs":[]}]
		check(actual == {"levels":expected}, "Independent binary topology %d" % mask)
	# All 81 ternary sign/equality assignments, including plateau and equal edges.
	for a in [-100,0,100]:
		for b in [-100,0,100]:
			for c in [-100,0,100]:
				for d in [-100,0,100]:
					var hs := [a,b,c,d]
					if 0 not in hs: continue
					check(Connectivity.classify_heights(hs) == {"levels":[{"level_mm":0,"status":"equality_unresolved","edge_pairs":[]}]}, "Equality never guesses continuation " + str(hs))
	for hs in [[200,-100,200,-100],[100,-200,100,-200],[-200,100,-200,100],[-100,200,-100,200]]:
		check(Connectivity.classify_heights(hs).levels[0].status == "saddle_unresolved", "Unequal saddle magnitudes do not select bilinear diagonal " + str(hs))
	var wide := Connectivity.classify_heights([-2100,2100,2100,-2100])
	check(wide.levels.size() == 17 and wide.levels[0].level_mm == -2000 and wide.levels[-1].level_mm == 2000, "17-level bound and sorted negative levels")
	for record: Dictionary in wide.levels:
		check(record.status == "regular" and record.edge_pairs == [[0,2]], "Independent parallel incidence at level " + str(record.level_mm))
	var mixed := Connectivity.classify_heights([-250,500,500,-250])
	check(mixed.levels == [{"level_mm":-250,"status":"equality_unresolved","edge_pairs":[]},{"level_mm":0,"status":"regular","edge_pairs":[[0,2]]},{"level_mm":250,"status":"regular","edge_pairs":[[0,2]]},{"level_mm":500,"status":"equality_unresolved","edge_pairs":[]}], "Equality at extrema does not suppress other regular levels")
	for bad: Variant in [null,{},"0",[],[0,0,0],[0,0,0,0,0],[0.0,0,0,0],[true,0,0,0],["0",0,0,0],[2101,0,0,0],[-2101,0,0,0],[INF,0,0,0],[NAN,0,0,0],[9223372036854775807,0,0,0]]:
		check(Connectivity.classify_heights(bad).is_empty(), "Malformed sample data fails closed " + str(bad))
	check(Connectivity.new().identity() == "" and Connectivity.new().cell(address(0,0,cfg)).is_empty(), "Unconfigured object fails closed")
	check(Connectivity.create(null,cfg) == null and Connectivity.create(seed,null) == null, "Null factory input rejected")
	check(Connectivity.create(seed,cfg,"bad/world") == null and Connectivity.create(seed,cfg,"overworld",2) == null, "World/version validation")
	var bad_seed := WorldSeed.new()
	bad_seed.value = "01"
	var bad_cfg := WorldGenerationConfig.new()
	bad_cfg._data.chunk_cells = 7
	check(Connectivity.create(bad_seed,cfg) == null and Connectivity.create(seed,bad_cfg) == null, "Invalid seed/config rejected")
	check(data.cell(null).is_empty(), "Null address rejected")
	check(data.cell(WorldAddress.from_cells("other",0,0,"ground",cfg)).is_empty(), "Foreign world rejected")
	check(data.cell(WorldAddress.from_cells("overworld",0,0,"bridge",cfg)).is_empty(), "Non-ground surface rejected")
	var bad_addr := address(0,0,cfg)
	bad_addr.cell_x = 8
	check(data.cell(bad_addr).is_empty(), "Invalid local cell rejected")
	bad_addr = address(0,0,cfg)
	bad_addr.chunk.x = ChunkCoord.LIMIT+1
	check(data.cell(bad_addr).is_empty(), "Out-of-domain chunk rejected")
	var golden := data.cell(address(-55,0,cfg))
	var serialized := JSON.stringify(golden)
	check(serialized.sha256_text() == "30d82b2625b3d5de2357f55c6b2aa7f81ec4fdf35ee9cf9be04dfeeb8381f511", "Independent full connectivity envelope hash")
	check(JSON.stringify(golden.source).sha256_text() == "e47900dee1c3ae4088c3289c58f2873191849f0ccb2bdd31e75bb6856b08c91e", "Frozen independent source envelope golden unchanged")
	check(verify_cell(golden,address(-55,0,cfg),cfg), "Golden cell exact ownership and endpoint incidence")
	check(not golden.has("surfaces") and not golden.has("connectors") and not golden.has("traversable"), "No travel or geometry contract created")
	var neighbor := data.cell(address(-55,-1,cfg))
	var seg_a := segments_at(golden,-1250)
	var seg_b := segments_at(neighbor,-1250)
	check(seg_a.size() == 1 and seg_b.size() == 1, "Actual negative chunk seam has two regular incident segments")
	if seg_a.size() == 1 and seg_b.size() == 1:
		var key: String = golden.source.edges[0].crossings[0].key
		check(key in seg_a[0].endpoint_keys and key in seg_b[0].endpoint_keys, "Both segments reference identical nonempty seam endpoint")
		check(seg_a[0].key != seg_b[0].key and seg_a[0].owner_chunk == "-7,0" and seg_b[0].owner_chunk == "-7,-1", "Seam point owner does not steal adjacent segment ownership")
	var west := data.cell(address(-1,-490,cfg))
	var east := data.cell(address(0,-490,cfg))
	var vertical: Dictionary = east.source.edges[3].crossings[0]
	check(vertical.level_mm == -1750 and vertical.t == [7,10], "Independent vertical seam rational crossing golden")
	var west_segments := segments_at(west,-1750)
	var east_segments := segments_at(east,-1750)
	check(west_segments.size() == 1 and east_segments.size() == 1, "Actual E/W seam has regular segments on both sides")
	if west_segments.size() == 1 and east_segments.size() == 1:
		check(vertical.key in west_segments[0].endpoint_keys and vertical.key in east_segments[0].endpoint_keys, "Exact E/W seam endpoint shared")
		check(west_segments[0].owner_chunk == "-1,-62" and east_segments[0].owner_chunk == "0,-62" and west_segments[0].key != east_segments[0].key, "E/W seam segments have distinct cell ownership")
	for point in [[26,-99],[25,-99],[-204,-369]]:
		var cell := data.cell(address(point[0],point[1],cfg))
		check(cell.source == Contours.create(seed,cfg).cell(address(point[0],point[1],cfg)), "Exact endpoint/coincident source preserved " + str(point))
		check(verify_cell(cell,address(point[0],point[1],cfg),cfg), "Endpoint/coincident cases remain explicitly unresolved " + str(point))
		check(cell.levels.size() == 1 and cell.levels[0].status == "equality_unresolved" and cell.levels[0].segments.is_empty(), "Real equal corner/edge publishes no guessed segment " + str(point))
	# Partition/extreme checks use real generated cell envelopes and table oracle.
	for size in [8,16,32,64]:
		var config := WorldGenerationConfig.from_data({"chunk_cells":size})
		var current := Connectivity.create(seed,config)
		for coord in [[-1,-1],[0,0],[-7,11],[31,-32],[ChunkCoord.LIMIT-1,-ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,ChunkCoord.LIMIT-1]]:
			var x: int = (coord[0]+1)*size
			var y: int = (coord[1]+1)*size
			var cells: Array = []
			for offset in [[-1,-1],[0,-1],[0,0],[-1,0]]:
				var addr := address(x+offset[0],y+offset[1],config)
				var cell := current.cell(addr)
				cells.append(cell)
				check(verify_cell(cell,addr,config), "Independent incidence at seam/corner %d %s" % [size,addr.key(config)])
			check(cells[0].source.edges[1] == cells[1].source.edges[3] and cells[0].source.edges[2] == cells[3].source.edges[0], "Full E/W and N/S edge source parity " + str(coord))
			check(cells[0].source.corners[2] == cells[1].source.corners[3] and cells[0].source.corners[2] == cells[2].source.corners[0] and cells[0].source.corners[2] == cells[3].source.corners[1], "Four-way corner identity unchanged " + str(coord))
			var fresh := Connectivity.create(seed,config)
			check(fresh.cell(address(x,y,config)) == cells[2] and fresh.cell(address(x-1,y-1,config)) == cells[0], "Fresh reconstruction reverse order " + str(coord))
		for coord in [[ChunkCoord.LIMIT,ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,-ChunkCoord.LIMIT],[ChunkCoord.LIMIT,-ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,ChunkCoord.LIMIT]]:
			for offset in [0,size-1]:
				var addr := address(coord[0]*size+offset,coord[1]*size+offset,config)
				check(verify_cell(current.cell(addr),addr,config), "Closed domain extrema retain valid segment owners " + addr.key(config))
		check(current.cell(address(-55,0,config)).levels[0].status == "regular", "Chunk partition preserves regular incidence")
	for index in range(100):
		seed.domain_hash("visual",str(index))
		seed.domain_hash("resources",str(index))
		randf()
	check(JSON.stringify(data.cell(address(-55,0,cfg))) == serialized, "Random domains and engine RNG isolated")
	golden.source.corners[0].height_mm = 42
	golden.levels[0].segments.clear()
	check(JSON.stringify(data.cell(address(-55,0,cfg))) == serialized, "Nested output mutation cannot poison future calls")
	var mutable_addr := address(-55,0,cfg)
	var retained := data.cell(mutable_addr)
	mutable_addr.chunk.x = 100
	check(JSON.stringify(retained) == serialized, "Output retains no mutable caller address")
	seed.value = "1"
	cfg._data.chunk_cells = 16
	var cfg8 := WorldGenerationConfig.from_data({"chunk_cells":8})
	check(JSON.stringify(data.cell(address(-55,0,cfg8))) == serialized, "Factory seed/config snapshots isolated")
	check(data.identity() != Connectivity.create(seed,cfg8).identity() and data.identity() != Connectivity.create(WorldSeed.create("18446744073709551615"),cfg).identity(), "Seed/config versioned identities separate")
	check(Connectivity.create(seed,cfg8,"other").identity() != Connectivity.create(seed,cfg8).identity(), "World identity namespace separate")
	var generator := Generator.create(WorldSeed.create("18446744073709551615"),cfg8)
	check(generator.generate(ChunkCoord.create(0,0)).base_hash(cfg8) == "c1d67ff757b4a4a31cd28b4e11c035218410fb321ab3fcebd72683f5efc93bbd", "Frozen hierarchy independent chunk golden unchanged")
	var workers: Array[Thread] = []
	for index in range(2):
		var worker := Thread.new()
		var task := func() -> String: return JSON.stringify(data.cell(address(-55,0,cfg8)))
		var error := worker.start(task)
		check(error == OK, "Pure data test worker starts")
		if error == OK: workers.append(worker)
	for worker in workers: check(worker.wait_to_finish() == serialized, "Pure data worker agrees with serial; no production lifecycle claim")
	print("TERRAIN CONTOUR CONNECTIVITY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
