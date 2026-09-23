class_name TerrainContourAdjacency
extends RefCounted
## Direct adjacency inside one validated square. Degrees never prove curve ends.

const FourPatch = preload("res://scripts/world/terrain_contour_four_patch.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const VERSION := 1
const CONTRACT := "r4-adjacency-v1"
var _four_patch: TerrainContourFourPatch

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourAdjacency:
	if version != VERSION: return null
	var four_patch := FourPatch.create(seed, config, world)
	if four_patch == null: return null
	var result := TerrainContourAdjacency.new()
	result._four_patch = four_patch
	return result

func valid() -> bool:
	return _four_patch != null and _four_patch.valid()

func identity() -> String:
	return (CONTRACT + "|" + _four_patch.identity()).sha256_text() if valid() else ""

func index(input: Variant) -> Dictionary:
	if not valid() or not WorldContract.exact_keys(input, ["contract","version","identity","square_key","patch_keys","sources","interface_edges","points","components"]): return {}
	if not Incidence._exact(input.contract, FourPatch.CONTRACT) or not Incidence._exact(input.version, FourPatch.VERSION) or not Incidence._exact(input.identity, _four_patch.identity()): return {}
	if typeof(input.sources) != TYPE_ARRAY or input.sources.size() != 2: return {}
	var source := _four_patch.compose(input.sources)
	if source.is_empty() or not Incidence._exact(input, source): return {}
	var segments: Dictionary = {}; var leaf_members: Dictionary = {}; var groups: Dictionary = {}
	var owners: Dictionary = {}; var points: Dictionary = {}
	for pair: Dictionary in source.sources:
		for leaf: Dictionary in pair.sources:
			for segment: Dictionary in leaf.source.segments:
				if segments.has(segment.key): return {}
				segments[segment.key] = segment.duplicate(true)
			for member: Dictionary in leaf.components:
				for key: String in member.segment_keys:
					if leaf_members.has(key): return {}
					leaf_members[key] = member.key
	for group: Dictionary in source.components:
		for key: String in group.segment_keys:
			if groups.has(key) or not leaf_members.has(key) or leaf_members[key] not in group.member_component_keys: return {}
			groups[key] = group.key
	var segment_keys := Components._keys(segments)
	if Components._keys(leaf_members) != segment_keys or Components._keys(groups) != segment_keys: return {}
	for original: Dictionary in source.points:
		if points.has(original.key): return {}
		var point := original.duplicate(true)
		point.degree = point.segment_keys.size()
		if point.degree == 0: return {}
		for key: String in point.segment_keys:
			if not segments.has(key) or point.key not in segments[key].endpoint_keys: return {}
		points[point.key] = point
	for key: String in segment_keys:
		var segment: Dictionary = segments[key]
		var adjacent: Dictionary = {}
		for endpoint: String in segment.endpoint_keys:
			if not points.has(endpoint) or key not in points[endpoint].segment_keys: return {}
			for neighbor: String in points[endpoint].segment_keys:
				if neighbor == key: continue
				if groups[neighbor] != groups[key]: return {}
				if not adjacent.has(neighbor): adjacent[neighbor] = {"segment_key":neighbor,"point_keys":[]}
				adjacent[neighbor].point_keys.append(endpoint)
		segment.member_component_key = leaf_members[key]
		segment.component_key = groups[key]
		segment.adjacent = Incidence._ordered(adjacent)
		segment.degree = adjacent.size()
		var owner: String = segment.owner_address
		if not owners.has(owner): owners[owner] = {"key":owner,"owner_chunk":segment.owner_chunk,"segment_keys":[]}
		if owners[owner].owner_chunk != segment.owner_chunk: return {}
		owners[owner].segment_keys.append(key)
	# All lists are built from canonical lexical keys, including shared endpoints.
	return {"contract":CONTRACT,"version":VERSION,"identity":identity(),
		"square_key":source.square_key,"index_key":(identity()+"|"+source.square_key).sha256_text(),
		"source":source,"segments":Incidence._ordered(segments),
		"points":Incidence._ordered(points),"owners":Incidence._ordered(owners)}
