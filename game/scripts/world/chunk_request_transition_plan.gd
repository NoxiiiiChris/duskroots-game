class_name ChunkRequestTransitionPlan
extends RefCounted
## Non-chainable declarative snapshot comparison; no runtime cancellation authority.

const VERSION := 1
const CONTRACT := "r4-chunk-request-transition-plan-v1"
const FIELDS := ["contract", "version", "previous", "current", "resolved_keys", "keep_keys", "cancel_keys", "new_request_keys", "deferred_keys", "transition_key"]
var _data: Dictionary = {}

static func create(previous: Variant, current: Variant, version: Variant = VERSION) -> ChunkRequestTransitionPlan:
	if not WorldContract.integer(version, VERSION, VERSION): return null
	if not (previous is ChunkRequestBatchPlan) or not (current is ChunkStreamingPlan): return null
	if not previous.valid() or not current.valid(): return null
	var data := _partition(previous.as_data(), current.as_data())
	if data.is_empty(): return null
	var result := ChunkRequestTransitionPlan.new()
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

static func _partition(previous: Dictionary, current: Dictionary) -> Dictionary:
	# Only validated public snapshots reach this pure derivation.
	if previous.source.world_id != current.world_id: return {}
	if previous.source.config_identity != current.config_identity: return {}
	if not _exact(previous.source.config, current.config): return {}
	var resolved: Array[String] = []
	var keep: Array[String] = []
	var cancel: Array[String] = []
	for key: String in previous.selected_keys:
		if key in current.resident_keys: resolved.append(key)
		elif key in current.request_keys: keep.append(key)
		else: cancel.append(key)
	resolved.sort()
	keep.sort()
	cancel.sort()
	var center := _coord(current.center_key, current.world_id)
	if center == null: return {}
	var ranked: Array = []
	for key: String in current.request_keys:
		if key in keep: continue
		var coord := _coord(key, current.world_id)
		if coord == null: return {}
		var dx := absi(coord.x - center.x)
		var dy := absi(coord.y - center.y)
		ranked.append([maxi(dx, dy), dx + dy, coord.x, coord.y, key])
	ranked.sort_custom(_before)
	var new_requests: Array[String] = []
	var deferred: Array[String] = []
	for index in range(ranked.size()):
		if index < current.config.jobs_per_frame: new_requests.append(ranked[index][4])
		else: deferred.append(ranked[index][4])
	return {"contract":CONTRACT, "version":VERSION,
		"previous":previous.duplicate(true), "current":current.duplicate(true),
		"resolved_keys":resolved, "keep_keys":keep, "cancel_keys":cancel,
		"new_request_keys":new_requests, "deferred_keys":deferred,
		"transition_key":JSON.stringify([CONTRACT, VERSION, previous.batch_key, current.plan_key]).sha256_text()}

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

static func _rebuild_stream(value: Variant) -> ChunkStreamingPlan:
	if not WorldContract.exact_keys(value, ChunkStreamingPlan.FIELDS): return null
	if not WorldContract.token(value.world_id): return null
	if not WorldContract.integer(value.version, ChunkStreamingPlan.VERSION, ChunkStreamingPlan.VERSION): return null
	var config := WorldGenerationConfig.from_data(value.config)
	if config == null: return null
	var center := _coord(value.center_key, value.world_id)
	if center == null or typeof(value.resident_keys) != TYPE_ARRAY: return null
	if value.resident_keys.size() > config.get_value("max_live_chunks"): return null
	var residents: Dictionary = {}
	for key: Variant in value.resident_keys:
		var coord := _coord(key, value.world_id)
		if coord == null or residents.has(key): return null
		residents[key] = coord
	var rebuilt := ChunkStreamingPlan.create(config, value.world_id, center, residents, value.version)
	return rebuilt if rebuilt != null and _exact(value, rebuilt.as_data()) else null

func valid() -> bool:
	if not WorldContract.exact_keys(_data, FIELDS): return false
	if not WorldContract.integer(_data.version, VERSION, VERSION): return false
	if not WorldContract.exact_keys(_data.previous, ChunkRequestBatchPlan.FIELDS): return false
	var old_stream := _rebuild_stream(_data.previous.source)
	if old_stream == null: return false
	var previous := ChunkRequestBatchPlan.create(old_stream)
	if previous == null or not _exact(_data.previous, previous.as_data()): return false
	var current := _rebuild_stream(_data.current)
	if current == null: return false
	return _exact(_data, _partition(previous.as_data(), current.as_data()))

func transition_key() -> String:
	return _data.transition_key if valid() else ""

func as_data() -> Dictionary:
	return _data.duplicate(true) if valid() else {}
