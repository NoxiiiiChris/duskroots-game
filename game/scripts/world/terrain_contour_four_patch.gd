class_name TerrainContourFourPatch
extends RefCounted
## Exactly four full leaves in one 4x4 square; no global curve conclusions.

const Composition = preload("res://scripts/world/terrain_contour_composition.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const VERSION := 1
const CONTRACT := "r4-four-patch-v1"
var _composition: TerrainContourComposition

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourFourPatch:
	if version != VERSION: return null
	var composition := Composition.create(seed, config, world)
	if composition == null: return null
	var result := TerrainContourFourPatch.new()
	result._composition = composition
	return result

func valid() -> bool:
	return _composition != null and _composition.valid()

func identity() -> String:
	return (CONTRACT + "|" + _composition.identity()).sha256_text() if valid() else ""

func compose(input: Variant) -> Dictionary:
	if not valid() or typeof(input) != TYPE_ARRAY or input.size() != 2: return {}
	var pairs: Dictionary = {}; var sources: Dictionary = {}; var bounds: Array = []
	for supplied: Variant in input:
		if not WorldContract.exact_keys(supplied, ["contract","version","identity","pair_key","sources","interface_edges","points","components"]): return {}
		if not Incidence._exact(supplied.contract, Composition.CONTRACT) or not Incidence._exact(supplied.version, Composition.VERSION) or not Incidence._exact(supplied.identity, _composition.identity()): return {}
		if typeof(supplied.sources) != TYPE_ARRAY or supplied.sources.size() != 2: return {}
		var expected := _composition.compose(supplied.sources)
		if expected.is_empty() or not Incidence._exact(supplied, expected): return {}
		if pairs.has(expected.pair_key): return {}
		pairs[expected.pair_key] = expected
		for leaf: Dictionary in expected.sources:
			var key: String = leaf.source.patch_key
			if sources.has(key): return {}
			sources[key] = leaf
			bounds.append(_composition._bounds(leaf.source))
	if sources.size() != 4: return {}
	var min_x: int = bounds[0][0]; var min_y: int = bounds[0][1]
	for bound: Array in bounds:
		min_x = mini(min_x, bound[0]); min_y = mini(min_y, bound[1])
	var occupied: Dictionary = {}
	for bound: Array in bounds:
		var dx: int = bound[0]-min_x; var dy: int = bound[1]-min_y
		if dx not in [0,2] or dy not in [0,2]: return {}
		occupied[str(dx)+","+str(dy)] = true
	if occupied.size() != 4: return {}
	var patch_keys := Components._keys(sources)
	var square_key: String = (identity()+"|"+"|".join(patch_keys)).sha256_text()
	var ordered_sources: Array = []
	var cells: Dictionary = {}; var corners: Dictionary = {}; var edges: Dictionary = {}
	var segments: Dictionary = {}; var points: Dictionary = {}; var members: Dictionary = {}
	var interface_edges: Dictionary = {}
	for patch_key: String in patch_keys:
		var envelope: Dictionary = sources[patch_key]
		ordered_sources.append(envelope)
		var source: Dictionary = envelope.source
		for i in range(4):
			var key: String = source.cell_keys[i]
			if cells.has(key): return {}
			cells[key] = source.cells[i]
		for corner: Dictionary in source.corners:
			if not Incidence._observe(corners, corner): return {}
		for edge: Dictionary in source.edges:
			if edges.has(edge.key): interface_edges[edge.key] = true
			if not Incidence._observe(edges, edge): return {}
		for segment: Dictionary in source.segments:
			if segments.has(segment.key): return {}
			segments[segment.key] = segment
		for point: Dictionary in source.points:
			if not points.has(point.key):
				points[point.key] = point.duplicate(true)
			else:
				var combined: Dictionary = points[point.key]
				if combined.edge_key != point.edge_key or not Incidence._exact(combined.crossing, point.crossing): return {}
				for key: String in point.segment_keys:
					if key in combined.segment_keys: return {}
					combined.segment_keys.append(key)
		for member: Dictionary in envelope.components:
			if members.has(member.key): return {}
			members[member.key] = member
	if cells.size() != 16 or interface_edges.size() != 8: return {}
	# Reconcile only supplied levels; source envelopes remain unchanged.
	# Neither alternative decomposition nor an enlarged incidence patch is queried.
	for point: Dictionary in points.values():
		point.segment_keys.sort()
		var context := _composition._components._incidence._context(edges[point.edge_key], point.crossing, cells)
		if context.size() != 2: return {}
		var observations: Array = []
		for envelope: Dictionary in ordered_sources: observations.append_array(envelope.source.points)
		for envelope: Dictionary in pairs.values(): observations.append_array(envelope.points)
		for original: Dictionary in observations:
			if original.key != point.key: continue
			for i in range(2):
				var old: Dictionary = original.context[i]
				var fresh: Dictionary = context[i]
				if old.x != fresh.x or old.y != fresh.y or old.address != fresh.address: return {}
				if old.status == "patch_boundary" and cells.has(old.address):
					if fresh.status not in ["regular","equality_unresolved","saddle_unresolved"]: return {}
				elif old.status != fresh.status: return {}
		point.context = context
	var point_members: Dictionary = {}
	for key: String in members:
		for endpoint: String in members[key].point_keys:
			if not point_members.has(endpoint): point_members[endpoint] = []
			point_members[endpoint].append(key)
	var seen: Dictionary = {}; var groups: Dictionary = {}
	for key: String in Components._keys(members):
		if seen.has(key): continue
		var pending: Array = [key]; seen[key] = true
		var group: Dictionary = {}; var segment_keys: Dictionary = {}
		var point_keys: Dictionary = {}; var owners: Dictionary = {}; var context_points: Dictionary = {}
		while not pending.is_empty():
			var current: String = pending.pop_back()
			group[current] = true
			var member: Dictionary = members[current]
			for segment: String in member.segment_keys: segment_keys[segment] = true
			for owner: String in member.cell_keys: owners[owner] = true
			for endpoint: String in member.point_keys:
				point_keys[endpoint] = true
				for slot: Dictionary in points[endpoint].context:
					if slot.status != "regular": context_points[endpoint] = true
				for neighbor: String in point_members[endpoint]:
					if seen.has(neighbor): continue
					seen[neighbor] = true; pending.append(neighbor)
		var member_keys := Components._keys(group)
		var group_key: String = (identity()+"|"+square_key+"|"+"|".join(member_keys)).sha256_text()
		groups[group_key] = {"key":group_key,"member_component_keys":member_keys,
			"segment_keys":Components._keys(segment_keys),"point_keys":Components._keys(point_keys),
			"cell_keys":Components._keys(owners),"context_point_keys":Components._keys(context_points)}
	return {"contract":CONTRACT,"version":VERSION,"identity":identity(),"square_key":square_key,
		"patch_keys":patch_keys,"sources":Incidence._ordered(pairs),"interface_edges":Components._keys(interface_edges),
		"points":Incidence._ordered(points),"components":Incidence._ordered(groups)}
