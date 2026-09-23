class_name ChunkRequestBatchPlan
extends RefCounted
## Pure prioritized request partition. Selection grants no execution or admission.

const VERSION := 1
const CONTRACT := "r4-chunk-request-batch-plan-v1"
const FIELDS := ["contract", "version", "source", "selected_keys", "deferred_keys", "batch_key"]
var _data: Dictionary = {}

static func create(source: Variant, version: Variant = VERSION) -> ChunkRequestBatchPlan:
	if not WorldContract.integer(version, VERSION, VERSION): return null
	if not (source is ChunkStreamingPlan) or not source.valid(): return null
	var snapshot: Dictionary = source.as_data()
	var data := _partition(snapshot)
	if data.is_empty(): return null
	var result := ChunkRequestBatchPlan.new()
	result._data = data
	return result

static func _coord(value: Variant, world: String) -> ChunkCoord:
	if typeof(value) != TYPE_STRING or value.length() > 95: return null
	var prefix := world + "/"
	if not value.begins_with(prefix): return null
	var axes: PackedStringArray = value.substr(prefix.length()).split(",")
	if axes.size() != 2: return null
	var coord := ChunkCoord.from_strings(axes[0], axes[1])
	if coord == null or value != prefix + coord.key(): return null
	return coord

static func _before(a: Array, b: Array) -> bool:
	for index in range(4):
		if a[index] != b[index]: return a[index] < b[index]
	return false

static func _partition(source: Dictionary) -> Dictionary:
	# Only called with a fully validated public source snapshot.
	var center := _coord(source.center_key, source.world_id)
	if center == null: return {}
	var ranked: Array = []
	for key: String in source.request_keys:
		var coord := _coord(key, source.world_id)
		if coord == null: return {}
		var dx := absi(coord.x - center.x)
		var dy := absi(coord.y - center.y)
		ranked.append([maxi(dx, dy), dx + dy, coord.x, coord.y, key])
	ranked.sort_custom(_before)
	var selected: Array[String] = []
	var deferred: Array[String] = []
	for index in range(ranked.size()):
		if index < source.config.jobs_per_frame: selected.append(ranked[index][4])
		else: deferred.append(ranked[index][4])
	return {"contract":CONTRACT, "version":VERSION, "source":source.duplicate(true),
		"selected_keys":selected, "deferred_keys":deferred,
		"batch_key":JSON.stringify([CONTRACT, VERSION, source.plan_key]).sha256_text()}

static func _exact(actual: Variant, expected: Variant) -> bool:
	if typeof(actual) != typeof(expected): return false
	if typeof(actual) == TYPE_DICTIONARY:
		if not WorldContract.exact_keys(actual, expected.keys()): return false
		for key: Variant in expected:
			if not _exact(actual[key], expected[key]): return false
		return true
	if typeof(actual) == TYPE_ARRAY:
		if actual.size() != expected.size(): return false
		for index in range(expected.size()):
			if not _exact(actual[index], expected[index]): return false
		return true
	return actual == expected

static func _source_valid(value: Variant) -> bool:
	if not WorldContract.exact_keys(value, ChunkStreamingPlan.FIELDS): return false
	if not WorldContract.token(value.world_id): return false
	if not WorldContract.integer(value.version, ChunkStreamingPlan.VERSION, ChunkStreamingPlan.VERSION): return false
	var config := WorldGenerationConfig.from_data(value.config)
	if config == null: return false
	var center := _coord(value.center_key, value.world_id)
	if center == null or typeof(value.resident_keys) != TYPE_ARRAY: return false
	if value.resident_keys.size() > config.get_value("max_live_chunks"): return false
	var residents: Dictionary = {}
	for key: Variant in value.resident_keys:
		var coord := _coord(key, value.world_id)
		if coord == null or residents.has(key): return false
		residents[key] = coord
	var rebuilt := ChunkStreamingPlan.create(config, value.world_id, center, residents, value.version)
	return rebuilt != null and _exact(value, rebuilt.as_data())

func valid() -> bool:
	if not WorldContract.exact_keys(_data, FIELDS): return false
	if not WorldContract.integer(_data.version, VERSION, VERSION): return false
	if not _source_valid(_data.source): return false
	return _exact(_data, _partition(_data.source))

func batch_key() -> String:
	return _data.batch_key if valid() else ""

func as_data() -> Dictionary:
	return _data.duplicate(true) if valid() else {}
