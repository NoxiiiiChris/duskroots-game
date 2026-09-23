class_name TerrainContourTwoStartCounts
extends RefCounted
## Counts supplied nearest-start rows; no new reachability or world coverage.

const TwoStart = preload("res://scripts/world/terrain_contour_two_start.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const VERSION := 1
const CONTRACT := "r4-two-start-counts-v1"
var _two_start: TerrainContourTwoStart

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourTwoStartCounts:
	if version != VERSION: return null
	var two_start := TwoStart.create(seed, config, world)
	if two_start == null: return null
	var result := TerrainContourTwoStartCounts.new()
	result._two_start = two_start
	return result

func valid() -> bool:
	return _two_start != null and _two_start.valid()

func identity() -> String:
	return (CONTRACT + "|" + _two_start.identity()).sha256_text() if valid() else ""

func summarize(input: Variant) -> Dictionary:
	if not valid() or not WorldContract.exact_keys(input, ["contract","version","identity","square_key","index_key","query_key","source","start_segment_keys","hop_limit","layers"]): return {}
	if not Incidence._exact(input.contract, TwoStart.CONTRACT) or not Incidence._exact(input.version, TwoStart.VERSION) or not Incidence._exact(input.identity, _two_start.identity()): return {}
	# One reconstruction validates every nested observation before any count.
	var source := _two_start.query(input.source, input.start_segment_keys, input.hop_limit)
	if source.is_empty() or not Incidence._exact(input, source): return {}
	var starts: Array = source.start_segment_keys
	var bins: Array = []
	for layer: Array in source.layers:
		var singles: Array = [{"start_segment_key":starts[0],"count":0}, {"start_segment_key":starts[1],"count":0}]
		var ties := 0
		for row: Dictionary in layer:
			if row.nearest_start_keys.size() == 2:
				ties += 1
			else:
				var index := 0 if row.nearest_start_keys[0] == starts[0] else 1
				singles[index].count += 1
		bins.append({"single_start_counts":singles,"tie_count":ties})
	return {"contract":CONTRACT,"version":VERSION,"identity":identity(),
		"square_key":source.square_key,"index_key":source.index_key,"query_key":source.query_key,
		"summary_key":(identity()+"|"+source.query_key).sha256_text(),"source":source,
		"start_segment_keys":starts.duplicate(),"hop_limit":source.hop_limit,"bins":bins}
