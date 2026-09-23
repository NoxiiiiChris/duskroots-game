class_name TerrainContourConnectivity
extends RefCounted
## Undirected sample-edge incidence only, never geometry or surface traversal.

const Contours = preload("res://scripts/world/terrain_contour_data.gd")
const VERSION := 1
const CONTRACT := "r4-connectivity-v1"
const EDGE_CORNERS := [[0, 1], [1, 2], [3, 2], [0, 3]]
var _contours: TerrainContourData
var _config: WorldGenerationConfig

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourConnectivity:
	if version != VERSION: return null
	var contours := Contours.create(seed, config, world)
	if contours == null: return null
	var result := TerrainContourConnectivity.new()
	result._contours = contours
	result._config = WorldGenerationConfig.from_data(config.as_data())
	return result

func valid() -> bool:
	return _contours != null and _contours.valid() and _config != null and _config.valid()

func identity() -> String:
	return (CONTRACT + "|" + _contours.identity()).sha256_text() if valid() else ""

static func classify_heights(heights: Variant) -> Dictionary:
	var source := Contours.classify_heights(heights)
	if source.is_empty(): return {}
	var levels: Array[Dictionary] = []
	for contour: Dictionary in source.levels:
		var status := "regular"
		var pairs: Array = []
		if contour.equal_mask != 0:
			status = "equality_unresolved"
		elif contour.mask in [5, 10]:
			status = "saddle_unresolved"
		else:
			var crossing_edges: Array[int] = []
			for index in range(4):
				var edge: Array = EDGE_CORNERS[index]
				if (heights[edge[0]] > contour.level_mm) != (heights[edge[1]] > contour.level_mm):
					crossing_edges.append(index)
			# Reject inconsistent upstream semantics rather than publishing partial data.
			if crossing_edges.size() != 2: return {}
			pairs.append(crossing_edges)
		levels.append({"level_mm":contour.level_mm, "status":status, "edge_pairs":pairs})
	return {"levels":levels}

func cell(address: WorldAddress) -> Dictionary:
	if not valid(): return {}
	var source := _contours.cell(address)
	if source.is_empty(): return {}
	var heights: Array = []
	for corner: Dictionary in source.corners: heights.append(corner.height_mm)
	var classification := classify_heights(heights)
	if classification.is_empty(): return {}
	var levels: Array[Dictionary] = []
	for level: Dictionary in classification.levels:
		var segments: Array[Dictionary] = []
		for pair: Array in level.edge_pairs:
			var endpoints: Array[String] = []
			for edge_index: int in pair:
				var matches: Array[String] = []
				for crossing: Dictionary in source.edges[edge_index].crossings:
					if crossing.level_mm == level.level_mm and crossing.kind == "point":
						matches.append(crossing.key)
				if matches.size() != 1: return {}
				endpoints.append(matches[0])
			if endpoints[0] == endpoints[1]: return {}
			endpoints.sort()
			segments.append({"key":identity()+"/"+address.key(_config)+"/"+str(level.level_mm),
				"endpoint_keys":endpoints, "owner_address":address.key(_config),
				"owner_chunk":address.chunk.key()})
		levels.append({"level_mm":level.level_mm, "status":level.status, "segments":segments})
	return {"contract":CONTRACT, "version":VERSION, "identity":identity(),
		"source":source, "levels":levels}
