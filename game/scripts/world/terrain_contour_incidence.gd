class_name TerrainContourIncidence
extends RefCounted
## Bounded observations and incidence. Missing context never proves a curve end.

const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
const VERSION := 1
const CONTRACT := "r4-incidence-v1"
var _connectivity: TerrainContourConnectivity
var _config: WorldGenerationConfig

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourIncidence:
	if version != VERSION: return null
	var connectivity := Connectivity.create(seed, config, world)
	if connectivity == null: return null
	var result := TerrainContourIncidence.new()
	result._connectivity = connectivity
	result._config = WorldGenerationConfig.from_data(config.as_data())
	return result

func valid() -> bool:
	return _connectivity != null and _connectivity.valid() and _config != null and _config.valid()

func identity() -> String:
	return (CONTRACT + "|" + _connectivity.identity()).sha256_text() if valid() else ""

static func _exact(value: Variant, expected: Variant) -> bool:
	# Traverse only the bounded expected shape, never arbitrary input descendants.
	if typeof(value) != typeof(expected): return false
	if typeof(expected) == TYPE_DICTIONARY:
		if not WorldContract.exact_keys(value, expected.keys()): return false
		for key: Variant in expected:
			if not _exact(value[key], expected[key]): return false
		return true
	if typeof(expected) == TYPE_ARRAY:
		if value.size() != expected.size(): return false
		for index in range(expected.size()):
			if not _exact(value[index], expected[index]): return false
		return true
	return value == expected

static func _observe(records: Dictionary, record: Dictionary) -> bool:
	if records.has(record.key) and not _exact(records[record.key], record): return false
	records[record.key] = record
	return true

static func _ordered(records: Dictionary) -> Array:
	var keys: Array = records.keys()
	keys.sort()
	var result: Array = []
	for key: String in keys: result.append(records[key])
	return result

func _context(edge: Dictionary, point: Dictionary, cells: Dictionary) -> Array:
	var x: int = edge.start.x.to_int()
	var y: int = edge.start.y.to_int()
	var positions: Array = [[x, y-1], [x, y]] if edge.axis == "x" else [[x-1, y], [x, y]]
	var result: Array = []
	var world: String = cells.values()[0].source.tile.address.world_id
	for position: Array in positions:
		var address := WorldAddress.from_cells(world, position[0], position[1], "ground", _config)
		var key := "" if address == null else address.key(_config)
		var status := "domain_boundary" if address == null else "patch_boundary"
		if cells.has(key):
			status = ""
			for level: Dictionary in cells[key].levels:
				if level.level_mm != point.level_mm: continue
				status = level.status
				if status == "regular":
					if level.segments.size() != 1 or point.key not in level.segments[0].endpoint_keys: return []
			if status.is_empty(): return []
		result.append({"x":str(position[0]), "y":str(position[1]), "address":key, "status":status})
	return result

func assemble(input: Variant) -> Dictionary:
	if not valid() or typeof(input) != TYPE_ARRAY: return {}
	if input.size() not in [1, 2, 4]: return {}
	var cells: Dictionary = {}
	var positions: Array = []
	# Validate identity/address first, before bounded upstream evaluation.
	for supplied: Variant in input:
		if not WorldContract.exact_keys(supplied, ["contract","version","identity","source","levels"]): return {}
		if not _exact(supplied.contract, Connectivity.CONTRACT) or not _exact(supplied.version, Connectivity.VERSION) or not _exact(supplied.identity, _connectivity.identity()): return {}
		if typeof(supplied.source) != TYPE_DICTIONARY or typeof(supplied.source.get("tile")) != TYPE_DICTIONARY: return {}
		var address := WorldAddress.from_data(supplied.source.tile.get("address"), _config)
		if address == null: return {}
		var key := address.key(_config)
		if cells.has(key): return {}
		cells[key] = supplied
		positions.append(address.global_cells(_config))
	var min_x: int = positions[0][0]
	var min_y: int = positions[0][1]
	var max_x := min_x
	var max_y := min_y
	for position: Array in positions:
		min_x = mini(min_x, position[0])
		min_y = mini(min_y, position[1])
		max_x = maxi(max_x, position[0])
		max_y = maxi(max_y, position[1])
	if max_x-min_x > 1 or max_y-min_y > 1 or (max_x-min_x+1)*(max_y-min_y+1) != cells.size(): return {}
	var cell_keys: Array = cells.keys()
	cell_keys.sort()
	for key: String in cell_keys:
		var address := WorldAddress.from_data(cells[key].source.tile.address, _config)
		var expected := _connectivity.cell(address)
		if expected.is_empty() or not _exact(cells[key], expected): return {}
		cells[key] = expected

	var corners: Dictionary = {}
	var edges: Dictionary = {}
	var segments: Dictionary = {}
	var points: Dictionary = {}
	var unresolved: Array = []
	for key: String in cell_keys:
		var cell: Dictionary = cells[key]
		for corner: Dictionary in cell.source.corners:
			if not _observe(corners, corner): return {}
		for edge: Dictionary in cell.source.edges:
			if not _observe(edges, edge): return {}
		for level: Dictionary in cell.levels:
			if level.status != "regular":
				unresolved.append({"address":key, "level_mm":level.level_mm, "status":level.status})
			for segment: Dictionary in level.segments:
				if segments.has(segment.key): return {}
				segments[segment.key] = segment
				for endpoint: String in segment.endpoint_keys:
					var found := false
					for edge: Dictionary in cell.source.edges:
						for crossing: Dictionary in edge.crossings:
							if crossing.kind != "point" or crossing.key != endpoint: continue
							if found or crossing.t[0] <= 0 or crossing.t[0] >= crossing.t[1]: return {}
							found = true
							if not points.has(endpoint):
								points[endpoint] = {"key":endpoint, "edge_key":edge.key,
									"crossing":crossing, "segment_keys":[], "context":[]}
							var point: Dictionary = points[endpoint]
							if point.edge_key != edge.key or not _exact(point.crossing, crossing): return {}
							point.segment_keys.append(segment.key)
					if not found: return {}
	for point: Dictionary in points.values():
		point.segment_keys.sort()
		point.context = _context(edges[point.edge_key], point.crossing, cells)
		if point.context.size() != 2: return {}
	return {"contract":CONTRACT, "version":VERSION, "identity":identity(),
		"patch_key":(identity()+"|"+"|".join(cell_keys)).sha256_text(), "cell_keys":cell_keys,
		"cells":_ordered(cells), "corners":_ordered(corners), "edges":_ordered(edges),
		"segments":_ordered(segments), "points":_ordered(points), "unresolved":unresolved}
