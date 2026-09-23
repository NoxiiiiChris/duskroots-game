class_name TerrainContourComposition
extends RefCounted
## Exactly two full adjacent patches; all conclusions remain pair-scoped.

const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const VERSION := 1
const CONTRACT := "r4-composition-v1"
var _components: TerrainContourComponents
var _config: WorldGenerationConfig

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourComposition:
	if version != VERSION: return null
	var components := Components.create(seed, config, world)
	if components == null: return null
	var result := TerrainContourComposition.new()
	result._components = components
	result._config = WorldGenerationConfig.from_data(config.as_data())
	return result

func valid() -> bool:
	return _components != null and _components.valid() and _config != null and _config.valid()

func identity() -> String:
	return (CONTRACT + "|" + _components.identity()).sha256_text() if valid() else ""

func _bounds(source: Dictionary) -> Array:
	var xs: Array = []; var ys: Array = []
	for cell: Dictionary in source.cells:
		var address := WorldAddress.from_data(cell.source.tile.address, _config)
		var pos := address.global_cells(_config)
		if pos[0] not in xs: xs.append(pos[0])
		if pos[1] not in ys: ys.append(pos[1])
	xs.sort(); ys.sort()
	if xs.size() != 2 or ys.size() != 2 or xs[1]-xs[0] != 1 or ys[1]-ys[0] != 1: return []
	return [xs[0], ys[0]]

func compose(input: Variant) -> Dictionary:
	if not valid() or typeof(input) != TYPE_ARRAY or input.size() != 2: return {}
	var sources: Dictionary = {}
	var bounds: Array = []
	for supplied: Variant in input:
		if not WorldContract.exact_keys(supplied, ["contract","version","identity","source","components"]): return {}
		if not Incidence._exact(supplied.contract, Components.CONTRACT) or not Incidence._exact(supplied.version, Components.VERSION) or not Incidence._exact(supplied.identity, _components.identity()): return {}
		if typeof(supplied.source) != TYPE_DICTIONARY or typeof(supplied.source.get("cells")) != TYPE_ARRAY or supplied.source.cells.size() != 4: return {}
		var expected := _components.membership(supplied.source)
		if expected.is_empty() or not Incidence._exact(supplied, expected): return {}
		var patch_key: String = expected.source.patch_key
		if sources.has(patch_key): return {}
		var bound := _bounds(expected.source)
		if bound.is_empty(): return {}
		bounds.append(bound)
		sources[patch_key] = expected
	var dx: int = absi(bounds[0][0]-bounds[1][0])
	var dy: int = absi(bounds[0][1]-bounds[1][1])
	if not ((dx == 2 and dy == 0) or (dx == 0 and dy == 2)): return {}
	var patch_keys := Components._keys(sources)
	var pair_key: String = (identity()+"|"+"|".join(patch_keys)).sha256_text()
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
	if cells.size() != 8 or interface_edges.size() != 2: return {}
	# This frozen helper only reads supplied cell levels and address validity.
	# No assemble of eight cells, generation or external neighbor query occurs.
	for point: Dictionary in points.values():
		point.segment_keys.sort()
		var context := _components._incidence._context(edges[point.edge_key], point.crossing, cells)
		if context.size() != 2: return {}
		for envelope: Dictionary in ordered_sources:
			for original: Dictionary in envelope.source.points:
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
		var group_key: String = (identity()+"|"+pair_key+"|"+"|".join(member_keys)).sha256_text()
		groups[group_key] = {"key":group_key,"member_component_keys":member_keys,
			"segment_keys":Components._keys(segment_keys),"point_keys":Components._keys(point_keys),
			"cell_keys":Components._keys(owners),"context_point_keys":Components._keys(context_points)}
	return {"contract":CONTRACT,"version":VERSION,"identity":identity(),"pair_key":pair_key,
		"sources":ordered_sources,"interface_edges":Components._keys(interface_edges),
		"points":Incidence._ordered(points),"components":Incidence._ordered(groups)}
