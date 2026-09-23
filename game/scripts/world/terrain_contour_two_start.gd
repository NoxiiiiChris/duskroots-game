class_name TerrainContourTwoStart
extends RefCounted
## Minimum hops from two supplied starts; ties never select a path.

const Adjacency = preload("res://scripts/world/terrain_contour_adjacency.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const VERSION := 1
const CONTRACT := "r4-two-start-v1"
var _adjacency: TerrainContourAdjacency

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourTwoStart:
	if version != VERSION: return null
	var adjacency := Adjacency.create(seed, config, world)
	if adjacency == null: return null
	var result := TerrainContourTwoStart.new()
	result._adjacency = adjacency
	return result

func valid() -> bool:
	return _adjacency != null and _adjacency.valid()

func identity() -> String:
	return (CONTRACT + "|" + _adjacency.identity()).sha256_text() if valid() else ""

func query(input: Variant, start_segment_keys: Variant, hop_limit: Variant) -> Dictionary:
	if not valid() or typeof(start_segment_keys) != TYPE_ARRAY or typeof(hop_limit) != TYPE_INT: return {}
	if start_segment_keys.size() != 2 or hop_limit < 0 or hop_limit > 15: return {}
	for key: Variant in start_segment_keys:
		if typeof(key) != TYPE_STRING: return {}
	if start_segment_keys[0] == start_segment_keys[1]: return {}
	if not WorldContract.exact_keys(input, ["contract","version","identity","square_key","index_key","source","segments","points","owners"]): return {}
	if not Incidence._exact(input.contract, Adjacency.CONTRACT) or not Incidence._exact(input.version, Adjacency.VERSION) or not Incidence._exact(input.identity, _adjacency.identity()): return {}
	# Validate every observation once, even beyond either start's bounded reach.
	var source := _adjacency.index(input.source)
	if source.is_empty() or not Incidence._exact(input, source): return {}
	var segments: Dictionary = {}
	for segment: Dictionary in source.segments: segments[segment.key] = segment
	var starts: Array = start_segment_keys.duplicate()
	starts.sort()
	for key: String in starts:
		if not segments.has(key): return {}
	var distances: Array[Dictionary] = []
	for start: String in starts: distances.append(_distances(segments, start, hop_limit))
	var layers: Array = []
	for distance in range(hop_limit+1): layers.append([])
	for key: String in Components._keys(segments):
		var first: int = distances[0].get(key, hop_limit+1)
		var second: int = distances[1].get(key, hop_limit+1)
		var distance := mini(first, second)
		if distance > hop_limit: continue
		var nearest: Array[String] = []
		if first == distance: nearest.append(starts[0])
		if second == distance: nearest.append(starts[1])
		layers[distance].append({"segment_key":key,"nearest_start_keys":nearest})
	return {"contract":CONTRACT,"version":VERSION,"identity":identity(),
		"square_key":source.square_key,"index_key":source.index_key,
		"query_key":(identity()+"|"+source.index_key+"|"+"|".join(starts)+"|"+str(hop_limit)).sha256_text(),
		"source":source,"start_segment_keys":starts,"hop_limit":hop_limit,"layers":layers}

static func _distances(segments: Dictionary, start: String, limit: int) -> Dictionary:
	var distances: Dictionary = {start:0}
	var frontier: Array = [start]
	for distance in range(1, limit+1):
		var next: Array = []
		for key: String in frontier:
			for neighbor: Dictionary in segments[key].adjacent:
				if distances.has(neighbor.segment_key): continue
				distances[neighbor.segment_key] = distance
				next.append(neighbor.segment_key)
		frontier = next
	return distances
