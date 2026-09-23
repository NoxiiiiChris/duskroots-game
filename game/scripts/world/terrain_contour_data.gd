class_name TerrainContourData
extends RefCounted
## Derived sample classification only. Never grants geometry or traversal readiness.

const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
const VERSION := 1
const CONTRACT := "r4-contours-v1"
const STEP_MM := 250
const HEIGHT_LIMIT := 2100
var _generator: HierarchicalWorldGenerator
var _config: WorldGenerationConfig
var _world := ""

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourData:
	if version != VERSION: return null
	var generator := Generator.create(seed, config, world)
	if generator == null: return null
	var result := TerrainContourData.new()
	result._generator = generator
	result._config = WorldGenerationConfig.from_data(config.as_data())
	result._world = world
	return result

func valid() -> bool:
	return _generator != null and _generator.valid() and _config != null and _config.valid() \
		and WorldContract.token(_world)

func identity() -> String:
	return (CONTRACT + "|" + _generator.identity()).sha256_text() if valid() else ""

static func _levels(low: int, high: int) -> Array[int]:
	var result: Array[int] = []
	var first := -ChunkCoord.floor_div(-low, STEP_MM)
	var last := ChunkCoord.floor_div(high, STEP_MM)
	for index in range(first, last + 1): result.append(index * STEP_MM)
	return result

static func classify_heights(heights: Variant) -> Dictionary:
	if typeof(heights) != TYPE_ARRAY or heights.size() != 4: return {}
	for height: Variant in heights:
		if not WorldContract.integer(height, -HEIGHT_LIMIT, HEIGHT_LIMIT): return {}
	var contours: Array[Dictionary] = []
	for level in _levels(heights.min(), heights.max()):
		var mask := 0
		var equal := 0
		for index in range(4):
			if heights[index] >= level: mask |= 1 << index
			if heights[index] == level: equal |= 1 << index
		var kind := "degenerate" if equal != 0 else "saddle_unresolved" if mask in [5, 10] else "regular"
		contours.append({"level_mm":level, "mask":mask, "equal_mask":equal, "kind":kind})
	return {"contour_id":"r4c1_band" if contours.is_empty() else "r4c1_contoured", "levels":contours}

func _corner(point: Dictionary) -> Dictionary:
	var x: int = point.x.to_int()
	var y: int = point.y.to_int()
	var size: int = _config.get_value("chunk_cells")
	# Only closed maximum vertices need clamping; never wrap to a different edge.
	var owner := ChunkCoord.create(mini(ChunkCoord.floor_div(x, size), ChunkCoord.LIMIT),
		mini(ChunkCoord.floor_div(y, size), ChunkCoord.LIMIT))
	return {"key":identity()+"/"+point.x+","+point.y, "x":point.x, "y":point.y,
		"height_mm":point.height_mm, "owner_chunk":owner.key()}

static func _fraction(numerator: int, denominator: int) -> Array[int]:
	if denominator < 0:
		numerator = -numerator
		denominator = -denominator
	var a := numerator
	var b := denominator
	while b != 0:
		var remainder := a % b
		a = b
		b = remainder
	@warning_ignore("integer_division")
	var n: int = numerator / a
	@warning_ignore("integer_division")
	var d: int = denominator / a
	return [n, d]

func _edge(start: Dictionary, end: Dictionary, axis: String) -> Dictionary:
	var key: String = start.key + "/" + axis
	var a: int = start.height_mm
	var b: int = end.height_mm
	var crossings: Array[Dictionary] = []
	for level in _levels(mini(a, b), maxi(a, b)):
		if a == b:
			crossings.append({"level_mm":level, "kind":"coincident", "start":start.key, "end":end.key})
		else:
			var t := _fraction(level - a, b - a)
			var location: String = start.key if t[0] == 0 else end.key if t[0] == t[1] else key + "/" + str(level)
			crossings.append({"level_mm":level, "kind":"point", "t":t, "key":location})
	return {"key":key, "axis":axis, "owner_chunk":start.owner_chunk,
		"start":start, "end":end, "delta_mm":b-a, "crossings":crossings}

func border(coord: ChunkCoord, side: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not valid(): return result
	var points := _generator.border(coord, side)
	for index in range(points.size() - 1):
		result.append(_edge(_corner(points[index]), _corner(points[index+1]),
			"y" if side in ["west", "east"] else "x"))
	return result

func _vertex(x: int, y: int) -> Dictionary:
	var address := WorldAddress.from_cells(_world, x, y, "ground", _config)
	if address != null: return _generator.sample(address)
	# The only caller adds 0/1 to a validated owned cell: a miss is the closed max.
	var size: int = _config.get_value("chunk_cells")
	var maximum: int = (ChunkCoord.LIMIT + 1) * size
	var cx := mini(ChunkCoord.floor_div(x, size), ChunkCoord.LIMIT)
	var cy := mini(ChunkCoord.floor_div(y, size), ChunkCoord.LIMIT)
	var coord := ChunkCoord.create(cx, cy)
	if x == maximum:
		return _generator.border(coord, "east")[y - cy*size]
	return _generator.border(coord, "south")[x - cx*size]

func cell(address: WorldAddress) -> Dictionary:
	if not valid() or address == null or not address.valid(_config): return {}
	if address.world_id != _world or address.surface_id != "ground": return {}
	var global := address.global_cells(_config)
	var corners: Array[Dictionary] = []
	var heights: Array = []
	for offset in [[0,0], [1,0], [1,1], [0,1]]:
		var point := _vertex(global[0]+offset[0], global[1]+offset[1])
		corners.append(_corner(point))
		heights.append(point.height_mm)
	var classification := classify_heights(heights)
	if classification.is_empty(): return {}
	var tile := TileDescriptor.new()
	tile.address = WorldAddress.from_data(address.as_data(_config), _config)
	tile.terrain_id = "lowland" if heights[0] < 0 else "upland"
	tile.material_id = "earth"
	tile.contour_id = classification.contour_id
	var edges: Array[Dictionary] = [
		_edge(corners[0], corners[1], "x"), _edge(corners[1], corners[2], "y"),
		_edge(corners[3], corners[2], "x"), _edge(corners[0], corners[3], "y")]
	return {"contract":CONTRACT, "version":VERSION, "identity":identity(),
		"generation_identity":_generator.identity(), "tile":tile.as_data(_config),
		"corners":corners, "edges":edges, "contours":classification.levels}
