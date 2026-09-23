class_name ChunkStreamingPlan
extends RefCounted
## Bounded operational target sets, without lifecycle or production side effects.

const VERSION := 1
const CONTRACT := "r4-chunk-streaming-plan-v1"
const FIELDS := ["contract", "version", "world_id", "config", "config_identity", "center_key", "resident_keys", "required_keys", "request_keys", "retain_keys", "evict_keys", "plan_key"]
var _data: Dictionary = {}

static func create(config: Variant, world: Variant, center: Variant, resident_by_key: Variant, version: Variant = VERSION) -> ChunkStreamingPlan:
	if not WorldContract.integer(version, VERSION, VERSION): return null
	if not (config is WorldGenerationConfig) or not (center is ChunkCoord): return null
	if not config.valid() or not center.valid() or not WorldContract.token(world): return null
	if typeof(resident_by_key) != TYPE_DICTIONARY: return null
	var capacity: int = config.get_value("max_live_chunks")
	if resident_by_key.size() > capacity: return null
	var residents: Array[String] = []
	var retain: Array[String] = []
	var evict: Array[String] = []
	var unload: int = config.get_value("unload_radius")
	for key: Variant in resident_by_key:
		var coord: Variant = resident_by_key[key]
		if typeof(key) != TYPE_STRING or not (coord is ChunkCoord): return null
		if not coord.valid() or key != world + "/" + coord.key(): return null
		# Exact world/coordinate keys make aliased duplicate coordinates impossible.
		residents.append(key)
		var distance: int = maxi(absi(coord.x - center.x), absi(coord.y - center.y))
		if distance <= unload: retain.append(key)
		else: evict.append(key)
	var required: Array[String] = []
	var requests: Array[String] = []
	var target: Dictionary = {}
	for key: String in retain: target[key] = true
	var radius: int = config.get_value("active_radius")
	# Bounds are checked before constructing even the domain-edge candidates.
	for x in range(maxi(-ChunkCoord.LIMIT, center.x - radius), mini(ChunkCoord.LIMIT, center.x + radius) + 1):
		for y in range(maxi(-ChunkCoord.LIMIT, center.y - radius), mini(ChunkCoord.LIMIT, center.y + radius) + 1):
			var key: String = world + "/" + ChunkCoord.create(x, y).key()
			required.append(key)
			target[key] = true
			if not resident_by_key.has(key): requests.append(key)
	if target.size() > capacity: return null
	residents.sort()
	required.sort()
	requests.sort()
	retain.sort()
	evict.sort()
	var config_identity: String = config.identity()
	var center_key: String = world + "/" + center.key()
	var result := ChunkStreamingPlan.new()
	result._data = {"contract":CONTRACT, "version":VERSION, "world_id":world,
		"config":config.as_data(), "config_identity":config_identity, "center_key":center_key,
		"resident_keys":residents, "required_keys":required, "request_keys":requests,
		"retain_keys":retain, "evict_keys":evict,
		"plan_key":JSON.stringify([CONTRACT, VERSION, world, config_identity, center_key, residents]).sha256_text()}
	return result

static func _coord_from_key(value: Variant, world: String) -> ChunkCoord:
	if typeof(value) != TYPE_STRING or value.length() > 95: return null
	var prefix := world + "/"
	if not value.begins_with(prefix): return null
	var axes: PackedStringArray = value.substr(prefix.length()).split(",")
	if axes.size() != 2: return null
	var coord := ChunkCoord.from_strings(axes[0], axes[1])
	if coord == null or value != prefix + coord.key(): return null
	return coord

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

func valid() -> bool:
	if not WorldContract.exact_keys(_data, FIELDS): return false
	if _data.contract != CONTRACT or not WorldContract.integer(_data.version, VERSION, VERSION): return false
	if not WorldContract.token(_data.world_id): return false
	var config := WorldGenerationConfig.from_data(_data.config)
	if config == null or not _exact(_data.config, config.as_data()): return false
	var center := _coord_from_key(_data.center_key, _data.world_id)
	if center == null or typeof(_data.resident_keys) != TYPE_ARRAY: return false
	if _data.resident_keys.size() > config.get_value("max_live_chunks"): return false
	var residents: Dictionary = {}
	for key: Variant in _data.resident_keys:
		var coord := _coord_from_key(key, _data.world_id)
		if coord == null or residents.has(key): return false
		residents[key] = coord
	# Recompute every set and its capacity, not merely the provenance hash.
	var expected := create(config, _data.world_id, center, residents, _data.version)
	return expected != null and _exact(_data, expected._data)

func plan_key() -> String:
	return _data.plan_key if valid() else ""

func as_data() -> Dictionary:
	return _data.duplicate(true) if valid() else {}
