extends SceneTree
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
# Frozen independent Python integer/Fraction oracle; no engine-produced goldens.
const GOLDENS = {"square": {"coords": [[-55, -1], [-54, -1], [-55, 0], [-54, 0]], "hash": "9c991fe3696a5bf3cd9c6e04585180bf196596c1c71faf50418a12f93afce7ab"}, "vertical": {"coords": [[-1, -490], [0, -490]], "hash": "15fcb02f32874765563056bc2764425c3d236b7071e95082c3f856dbc8a683b0"}, "equality": {"coords": [[26, -99], [27, -99]], "hash": "45a682cae9dd8655fb808027f8f118c482ce6bb6e133226e85baea60e646db01"}, "far": {"coords": [[7000000000000, -6999999999948], [7000000000001, -6999999999948], [7000000000000, -6999999999947], [7000000000001, -6999999999947]], "hash": "2797ad17d52c53441aca9383fec602759932bde1ddbbdad16d883c9f91ef228d"}, "minmin": {"coords": [[-8796093022200, -8796093022176], [-8796093022199, -8796093022176], [-8796093022200, -8796093022175], [-8796093022199, -8796093022175]], "hash": "5defc592962b1a8c7f10f67478a80fb279d375ac20d2155cbc185aa7fe0e8314"}, "minmax": {"coords": [[-8796093022200, 8796093022175], [-8796093022199, 8796093022175], [-8796093022200, 8796093022176], [-8796093022199, 8796093022176]], "hash": "25d0ae30441d4351ae83f502e243802dc6654c977c01fc8e3ce7708f91de977b"}, "maxmin": {"coords": [[8796093022206, -8796093022168], [8796093022207, -8796093022168], [8796093022206, -8796093022167], [8796093022207, -8796093022167]], "hash": "2ab845911d1680a0cc8c2572b548cf5a09d58d6113700ccd99852a75aea305b9"}, "maxmax": {"coords": [[8796093022206, 8796093022199], [8796093022207, 8796093022199], [8796093022206, 8796093022200], [8796093022207, 8796093022200]], "hash": "74ce0c5dcbf34c1c3ed9a745d801161363c11c914180e6a05545162a5f2dea1c"}, "unresolved_neighbor": {"coords": [[26, -99], [27, -99], [26, -98], [27, -98]], "hash": "6aa7024d5fd737db07583093159de2fc18df947ff558fa2b6244527164bfaa57"}}
var checks := 0
var failures := 0
var cfg := WorldGenerationConfig.from_data({"chunk_cells":8})
var seed := WorldSeed.create("18446744073709551615")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else: print("PASS: " + message)

func cell(data: TerrainContourConnectivity, x: int, y: int, config: WorldGenerationConfig) -> Dictionary:
	return data.cell(WorldAddress.from_cells("overworld", x,y,"ground",config))

func rows(data: TerrainContourConnectivity, coords: Array, config: WorldGenerationConfig) -> Array:
	var result: Array = []
	for pos: Array in coords: result.append(cell(data,pos[0],pos[1],config))
	return result

func count_status(patch: Dictionary, status: String) -> int:
	var count := 0
	for point: Dictionary in patch.points:
		for slot: Dictionary in point.context:
			if slot.status == status: count += 1
	return count

func permutations(values: Array) -> Array:
	if values.is_empty(): return [[]]
	var result: Array = []
	for index in range(values.size()):
		var rest := values.duplicate()
		var first: Variant = rest.pop_at(index)
		for tail: Array in permutations(rest): result.append([first]+tail)
	return result

func run() -> void:
	var data := Connectivity.create(seed,cfg)
	var assembly := Incidence.create(seed,cfg)
	check(assembly != null and assembly.valid(), "Configured assembly")
	check(assembly.identity() == "77c99ddfe8958c3bb6ebaa301a347cacf5925893c40a438b12518ce1726ece35", "Independent assembly identity")
	for name: String in GOLDENS:
		var vector: Dictionary = GOLDENS[name]
		var source := rows(data,vector.coords,cfg)
		var patch := assembly.assemble(source)
		check(not patch.is_empty(), "Accepted independent patch " + name)
		if patch.is_empty(): continue
		check(JSON.stringify(patch).sha256_text() == vector.hash, "Independent complete envelope golden " + name)
		check(not patch.segments.is_empty() and not patch.points.is_empty(), "Nonempty evidence " + name)
		if name in ["minmin","minmax","maxmin","maxmax"]:
			check(count_status(patch,"domain_boundary") > 0, "Actual extreme outer edge crossing " + name)
		for permutation: Array in permutations(source):
			check(assembly.assemble(permutation) == patch, "Permutation-invariant assembly " + name)
		var reversed_coords: Array = vector.coords.duplicate(true)
		reversed_coords.reverse()
		check(Incidence.create(seed,cfg).assemble(rows(Connectivity.create(seed,cfg),reversed_coords,cfg)) == patch, "Fresh reverse reconstruction " + name)
		for segment: Dictionary in patch.segments:
			check(segment.owner_address in patch.cell_keys, "Existing cell ownership retained " + name)
		for point: Dictionary in patch.points:
			check(point.segment_keys.size() in [1,2], "Shared endpoints keep one/two distinct segments " + name)
			check(not point.has("closed") and not point.has("terminal"), "No closure/termination claim " + name)
	var square_source := rows(data,GOLDENS.square.coords,cfg)
	var square := assembly.assemble(square_source)
	check(square.corners.size() == 9 and square.edges.size() == 12, "2x2 shares full edge/corner records")
	check(square.segments.size() == 2 and square.points.size() == 3, "Independent square topology: two segments, three points")
	check(count_status(square,"patch_boundary") == 2, "Only two missing external contexts")
	var shared: Array = []
	for point: Dictionary in square.points:
		if point.segment_keys.size() == 2: shared.append(point)
	check(shared.size() == 1 and shared[0].crossing.level_mm == -1250 and shared[0].crossing.t == [1,3], "Nonempty negative N/S seam shares exact rational point")
	check(square.segments[0].owner_chunk != square.segments[1].owner_chunk, "Distinct ownership across N/S chunk seam")
	var vertical := assembly.assemble(rows(data,GOLDENS.vertical.coords,cfg))
	shared.clear()
	for point: Dictionary in vertical.points:
		if point.segment_keys.size() == 2: shared.append(point)
	check(shared.size() == 1 and shared[0].crossing.t == [7,10], "Nonempty E/W seam exact 7/10")
	var unresolved := assembly.assemble(rows(data,GOLDENS.unresolved_neighbor.coords,cfg))
	check(count_status(unresolved,"equality_unresolved") == 1 and unresolved.unresolved.size() == 1, "Real unresolved neighbor distinguished from patch boundary")
	var singleton := assembly.assemble([cell(data,27,-99,cfg)])
	check(count_status(singleton,"patch_boundary") == 2 and count_status(singleton,"equality_unresolved") == 0, "Omitted neighbor is unknown context, not inferred unresolved")
	var coincident := assembly.assemble([cell(data,-204,-369,cfg)])
	check(coincident.segments.is_empty() and coincident.points.is_empty() and coincident.unresolved.size() > 0, "Coincident interval produces observations only")
	var corner_patch := assembly.assemble(rows(data,[[25,-100],[26,-100],[25,-99],[26,-99]],cfg))
	var center_count := 0
	for corner: Dictionary in corner_patch.corners:
		if corner.x == "26" and corner.y == "-99": center_count += 1
	check(center_count == 1 and corner_patch.corners.size() == 9, "Exact equal corner deduplicated across four cells")
	# All signed outermost corners and partition seams, including nonempty known cuts.
	for size in [8,16,32,64]:
		var config := WorldGenerationConfig.from_data({"chunk_cells":size})
		var src := Connectivity.create(seed,config)
		var adapter := Incidence.create(seed,config)
		for coords: Array in [GOLDENS.square.coords,GOLDENS.vertical.coords,[[size-1,size-1],[size,size-1],[size-1,size],[size,size]]]:
			var patch := adapter.assemble(rows(src,coords,config))
			check(not patch.is_empty(), "Partition seam accepted " + str(size))
			if coords == GOLDENS.vertical.coords: check(patch.segments.size() == 2 and patch.points.size() == 3, "Nonempty seam at partition " + str(size))
		var low: int = -ChunkCoord.LIMIT*size
		var high: int = (ChunkCoord.LIMIT+1)*size-2
		for x in [low,high]:
			for y in [low,high]:
				var patch := adapter.assemble(rows(src,[[x,y],[x+1,y],[x,y+1],[x+1,y+1]],config))
				check(not patch.is_empty() and patch.corners.size() == 9 and patch.edges.size() == 12, "Signed extreme closed corners " + str([size,x,y]))
	# Membership rejects all unsupported shapes before attempting neighboring samples.
	for coords: Array in [[],[[-55,0],[-55,0]],[[-55,0],[-54,1]],[[-55,0],[-54,0],[-55,1]],[[-55,0],[-54,0],[-53,0],[-52,0]],[[-55,0],[-55,2]],[[-55,0],[-54,0],[-55,1],[-53,1]],[[-55,0],[-54,0],[-55,1],[-54,1],[-53,1]]]:
		check(assembly.assemble(rows(data,coords,cfg)).is_empty(), "Reject invalid membership " + str(coords))
	for bad: Variant in [null,{},true,"cells",42,[null],[{}],[[]]]:
		check(assembly.assemble(bad).is_empty(), "Malformed outer input fails closed " + str(bad))
	var original := cell(data,-55,0,cfg)
	for field: String in original:
		var bad := original.duplicate(true); bad.erase(field)
		check(assembly.assemble([bad]).is_empty(), "Missing envelope field " + field)
	for replacement: Variant in [2,1.0,true,"1"]:
		var bad := original.duplicate(true); bad.version = replacement
		check(assembly.assemble([bad]).is_empty(), "Reject version/type " + str(replacement))
	for path: Array in [["source","corners",0,"height_mm"],["source","edges",0,"delta_mm"],["source","edges",0,"crossings",0,"t",0],["source","tile","variant"],["levels",0,"segments",0,"owner_chunk"],["levels",0,"segments",0,"endpoint_keys",0]]:
		var bad := original.duplicate(true)
		var target: Variant = bad
		for i in range(path.size()-1): target = target[path[i]]
		target[path[-1]] = 999 if typeof(target[path[-1]]) == TYPE_INT else "tampered"
		check(assembly.assemble([bad]).is_empty(), "Reject manipulated source/segment " + str(path))
	var bad := original.duplicate(true); bad.levels[0].segments.append(bad.levels[0].segments[0].duplicate(true))
	check(assembly.assemble([bad]).is_empty(), "Duplicate segment fails closed")
	bad = original.duplicate(true); bad.source.corners[0].height_mm = float(bad.source.corners[0].height_mm)
	check(assembly.assemble([bad]).is_empty(), "Numeric equality cannot bypass strict integer types")
	bad = original.duplicate(true); bad.source.extra = []
	check(assembly.assemble([bad]).is_empty(), "Unexpected source keys fail closed")
	bad = original.duplicate(true); bad.source.tile.address.cell_x = -1
	check(assembly.assemble([bad]).is_empty(), "Invalid addressed membership fails closed")
	var mixed := square_source.duplicate(true); mixed[0].source.edges[2].delta_mm += 1
	check(assembly.assemble(mixed).is_empty(), "Inconsistent shared full edge record fails closed")
	mixed = square_source.duplicate(true); mixed[0].source.corners[2].height_mm += 1
	check(assembly.assemble(mixed).is_empty(), "Inconsistent shared corner fails closed")
	for foreign: TerrainContourConnectivity in [Connectivity.create(WorldSeed.create("1"),cfg),Connectivity.create(seed,WorldGenerationConfig.from_data({"chunk_cells":16})),Connectivity.create(seed,cfg,"foreign")]:
		var foreign_cfg := foreign._config
		var foreign_world: String = foreign._contours._world
		var other := foreign.cell(WorldAddress.from_cells(foreign_world,-54,0,"ground",foreign_cfg))
		check(assembly.assemble([original,other]).is_empty(), "Mixed factory identity fails closed")
	check(Incidence.create(null,cfg) == null and Incidence.create(seed,null) == null, "Invalid factory null inputs")
	check(Incidence.create(seed,cfg,"bad/world") == null and Incidence.create(seed,cfg,"overworld",2) == null, "Invalid world/version")
	check(Incidence.new().identity() == "" and Incidence.new().assemble(square_source).is_empty(), "Unconfigured assembly fails closed")
	for i in range(20):
		seed.domain_hash("visual",str(i)); seed.domain_hash("resources",str(i))
	check(assembly.assemble(square_source) == square, "Random domains do not perturb incidence")
	square_source[0].source.corners[0].height_mm = 999
	square.points[0].context.clear()
	check(JSON.stringify(assembly.assemble(rows(data,GOLDENS.square.coords,cfg))).sha256_text() == GOLDENS.square.hash, "Caller/result mutations isolated")
	seed.value = "1"; cfg._data.chunk_cells = 16
	check(assembly.identity() == "77c99ddfe8958c3bb6ebaa301a347cacf5925893c40a438b12518ce1726ece35", "Factory snapshots caller seed/config")
	print("TERRAIN CONTOUR INCIDENCE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
