class_name TerrainContourComponents
extends RefCounted
## Patch-scoped segment membership; incomplete context never proves a curve end.

const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const VERSION := 1
const CONTRACT := "r4-components-v1"
var _incidence: TerrainContourIncidence

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> TerrainContourComponents:
	if version != VERSION: return null
	var incidence := Incidence.create(seed, config, world)
	if incidence == null: return null
	var result := TerrainContourComponents.new()
	result._incidence = incidence
	return result

func valid() -> bool:
	return _incidence != null and _incidence.valid()

func identity() -> String:
	return (CONTRACT + "|" + _incidence.identity()).sha256_text() if valid() else ""

static func _keys(records: Dictionary) -> Array:
	var result: Array = records.keys()
	result.sort()
	return result

func membership(input: Variant) -> Dictionary:
	if not valid() or not WorldContract.exact_keys(input, ["contract", "version", "identity", "patch_key", "cell_keys", "cells", "corners", "edges", "segments", "points", "unresolved"]): return {}
	if not Incidence._exact(input.contract, Incidence.CONTRACT) or not Incidence._exact(input.version, Incidence.VERSION) or not Incidence._exact(input.identity, _incidence.identity()): return {}
	# One bounded reconstruction validates all records, including absent references.
	var source := _incidence.assemble(input.cells)
	if source.is_empty() or not Incidence._exact(input, source): return {}
	var segments: Dictionary = {}
	var points: Dictionary = {}
	for segment: Dictionary in source.segments: segments[segment.key] = segment
	for point: Dictionary in source.points: points[point.key] = point
	var seen: Dictionary = {}
	var components: Dictionary = {}
	for segment: Dictionary in source.segments:
		if seen.has(segment.key): continue
		var pending: Array = [segment.key]
		seen[segment.key] = true
		var members: Dictionary = {}
		var endpoints: Dictionary = {}
		var owners: Dictionary = {}
		var context_points: Dictionary = {}
		while not pending.is_empty():
			var key: String = pending.pop_back()
			var member: Dictionary = segments[key]
			members[key] = true
			owners[member.owner_address] = true
			for endpoint: String in member.endpoint_keys:
				endpoints[endpoint] = true
				var point: Dictionary = points[endpoint]
				for slot: Dictionary in point.context:
					if slot.status != "regular": context_points[endpoint] = true
				for neighbor: String in point.segment_keys:
					if seen.has(neighbor): continue
					seen[neighbor] = true
					pending.append(neighbor)
		var member_keys := _keys(members)
		var component_key: String = (identity() + "|" + source.patch_key + "|" + "|".join(member_keys)).sha256_text()
		components[component_key] = {"key":component_key, "segment_keys":member_keys,
			"point_keys":_keys(endpoints), "cell_keys":_keys(owners),
			"context_point_keys":_keys(context_points)}
	var ordered: Array = []
	for key: String in _keys(components): ordered.append(components[key])
	return {"contract":CONTRACT, "version":VERSION, "identity":identity(),
		"source":source, "components":ordered}
