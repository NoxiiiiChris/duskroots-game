class_name TerrainContourHopDistance
extends RefCounted
## Minimum hops inside one supplied index; absent keys imply no world coverage.

const Adjacency = preload("res://scripts/world/terrain_contour_adjacency.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const VERSION := 1
const CONTRACT := "r4-hop-distance-v1"
var _adjacency: TerrainContourAdjacency

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourHopDistance:
	if version != VERSION: return null
	var adjacency := Adjacency.create(seed, config, world)
	if adjacency == null: return null
	var result := TerrainContourHopDistance.new()
	result._adjacency = adjacency
	return result

func valid() -> bool:
	return _adjacency != null and _adjacency.valid()

func identity() -> String:
	return (CONTRACT + "|" + _adjacency.identity()).sha256_text() if valid() else ""

func query(input: Variant, start_segment_key: Variant, hop_limit: Variant) -> Dictionary:
	if not valid() or typeof(start_segment_key) != TYPE_STRING or typeof(hop_limit) != TYPE_INT: return {}
	if hop_limit < 0 or hop_limit > 15: return {}
	if not WorldContract.exact_keys(input, ["contract","version","identity","square_key","index_key","source","segments","points","owners"]): return {}
	if not Incidence._exact(input.contract, Adjacency.CONTRACT) or not Incidence._exact(input.version, Adjacency.VERSION) or not Incidence._exact(input.identity, _adjacency.identity()): return {}
	# Exactly one reconstruction; compare every supplied observation before traversal.
	var source := _adjacency.index(input.source)
	if source.is_empty() or not Incidence._exact(input, source): return {}
	var segments: Dictionary = {}
	for segment: Dictionary in source.segments: segments[segment.key] = segment
	if not segments.has(start_segment_key): return {}
	var layers: Array = [[start_segment_key]]
	var seen: Dictionary = {start_segment_key:true}
	for distance in range(1, hop_limit+1):
		var next: Dictionary = {}
		for key: String in layers[distance-1]:
			for neighbor: Dictionary in segments[key].adjacent:
				if seen.has(neighbor.segment_key): continue
				seen[neighbor.segment_key] = true
				next[neighbor.segment_key] = true
		layers.append(Components._keys(next))
	return {"contract":CONTRACT,"version":VERSION,"identity":identity(),
		"square_key":source.square_key,"index_key":source.index_key,
		"query_key":(identity()+"|"+source.index_key+"|"+start_segment_key+"|"+str(hop_limit)).sha256_text(),
		"source":source,"start_segment_key":start_segment_key,"hop_limit":hop_limit,"layers":layers}
