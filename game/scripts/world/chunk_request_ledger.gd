class_name ChunkRequestLedger
extends RefCounted
## Immutable through its public API. Local provenance, never serialized authority.

const VERSION := 1
const CONTRACT := "r4-chunk-request-ledger-v1"
const MAX_EPOCH: int = 2147483647
const FIELDS := ["contract", "version", "ledger_epoch", "previous", "current", "started", "kept", "resolved", "cancelled", "active_tickets", "deferred_keys", "ledger_key"]
const CHECKPOINT_FIELDS := ["ledger_epoch", "ledger_key", "current", "active_tickets"]
const TICKET_FIELDS := ["chunk_key", "ticket_id", "first_epoch", "first_plan_key"]
var _data: Dictionary = {}

static func bootstrap(source: Variant, version: Variant = VERSION) -> ChunkRequestLedger:
	if not WorldContract.integer(version, VERSION, VERSION): return null
	if not (source is ChunkStreamingPlan) or not source.valid(): return null
	return _wrap(_derive({}, source))

static func advance(previous: Variant, current: Variant, version: Variant = VERSION) -> ChunkRequestLedger:
	if not WorldContract.integer(version, VERSION, VERSION): return null
	if not (previous is ChunkRequestLedger) or not (current is ChunkStreamingPlan): return null
	if not previous.valid() or not current.valid(): return null
	var snapshot: Dictionary = previous.as_data()
	if snapshot.ledger_epoch >= MAX_EPOCH: return null
	return _wrap(_derive(_checkpoint(snapshot), current))

static func _wrap(data: Dictionary) -> ChunkRequestLedger:
	if data.is_empty(): return null
	var result := ChunkRequestLedger.new()
	result._data = data
	return result

static func _checkpoint(data: Dictionary) -> Dictionary:
	return {"ledger_epoch":data.ledger_epoch, "ledger_key":data.ledger_key,
		"current":data.current.duplicate(true), "active_tickets":data.active_tickets.duplicate(true)}

static func _hex(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING or value.length() != 64: return false
	for i in range(64):
		var code: int = value.unicode_at(i)
		if not (code >= 48 and code <= 57 or code >= 97 and code <= 102): return false
	return true

static func _coord(value: Variant, world: String) -> ChunkCoord:
	if typeof(value) != TYPE_STRING or value.length() > 95: return null
	var prefix := world + "/"
	if not value.begins_with(prefix): return null
	var axes: PackedStringArray = value.substr(prefix.length()).split(",")
	if axes.size() != 2: return null
	var coord := ChunkCoord.from_strings(axes[0], axes[1])
	return coord if coord != null and value == prefix + coord.key() else null

static func _exact(actual: Variant, expected: Variant) -> bool:
	if typeof(actual) != typeof(expected): return false
	if typeof(actual) == TYPE_DICTIONARY:
		if not WorldContract.exact_keys(actual, expected.keys()): return false
		for key: Variant in expected:
			if not _exact(actual[key], expected[key]): return false
		return true
	if typeof(actual) == TYPE_ARRAY:
		if actual.size() != expected.size(): return false
		for i in range(expected.size()):
			if not _exact(actual[i], expected[i]): return false
		return true
	return actual == expected

static func _stream(value: Variant) -> ChunkStreamingPlan:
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

static func _ticket_id(world: String, key: String, epoch: int, plan_key: String) -> String:
	return JSON.stringify([CONTRACT, VERSION, world, key, epoch, plan_key]).sha256_text()

static func _tickets_valid(value: Variant, source: Dictionary, epoch: int) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() > source.config.max_live_chunks: return false
	if value.size() > source.request_keys.size(): return false
	var last := ""
	var ids: Dictionary = {}
	var issued := 0
	for ticket: Variant in value:
		if not WorldContract.exact_keys(ticket, TICKET_FIELDS): return false
		if _coord(ticket.chunk_key, source.world_id) == null: return false
		if ticket.chunk_key <= last or ticket.chunk_key not in source.request_keys: return false
		if not WorldContract.integer(ticket.first_epoch, 1, epoch): return false
		if not _hex(ticket.first_plan_key) or not _hex(ticket.ticket_id): return false
		if ticket.first_epoch == epoch:
			if ticket.first_plan_key != source.plan_key: return false
			issued += 1
		if ticket.ticket_id != _ticket_id(source.world_id, ticket.chunk_key, ticket.first_epoch, ticket.first_plan_key): return false
		if ids.has(ticket.ticket_id): return false
		ids[ticket.ticket_id] = true
		last = ticket.chunk_key
	return issued <= source.config.jobs_per_frame

static func _ticket_before(a: Dictionary, b: Dictionary) -> bool:
	return a.chunk_key < b.chunk_key

static func _projection(tickets: Array) -> Array:
	var rows: Array = []
	for ticket: Dictionary in tickets:
		rows.append([ticket.chunk_key, ticket.ticket_id, ticket.first_epoch, ticket.first_plan_key])
	return rows

static func _key(data: Dictionary) -> String:
	var prior: Array = []
	if not data.previous.is_empty():
		prior = [data.previous.ledger_epoch, data.previous.ledger_key,
			data.previous.current.plan_key, _projection(data.previous.active_tickets)]
	return JSON.stringify([CONTRACT, VERSION, data.ledger_epoch, prior, data.current.plan_key,
		_projection(data.started), _projection(data.kept), _projection(data.resolved),
		_projection(data.cancelled), _projection(data.active_tickets), data.deferred_keys]).sha256_text()

static func _derive(previous: Dictionary, current: ChunkStreamingPlan) -> Dictionary:
	# Internal inputs have already been completely validated through public APIs.
	var source := current.as_data()
	var epoch := 1
	var kept: Array[Dictionary] = []
	var resolved: Array[Dictionary] = []
	var cancelled: Array[Dictionary] = []
	var kept_keys: Dictionary = {}
	if not previous.is_empty():
		if previous.ledger_epoch >= MAX_EPOCH: return {}
		if previous.current.world_id != source.world_id: return {}
		if previous.current.config_identity != source.config_identity: return {}
		if not _exact(previous.current.config, source.config): return {}
		epoch = previous.ledger_epoch + 1
		for ticket: Dictionary in previous.active_tickets:
			if ticket.chunk_key in source.resident_keys: resolved.append(ticket.duplicate(true))
			elif ticket.chunk_key in source.request_keys:
				kept.append(ticket.duplicate(true))
				kept_keys[ticket.chunk_key] = true
			else: cancelled.append(ticket.duplicate(true))
	# Reuse the complete PUBLIC Batch order, including deferred requests.
	var batch := ChunkRequestBatchPlan.create(current)
	if batch == null: return {}
	var ranked := batch.as_data()
	if not _exact(ranked.source, source): return {}
	var started: Array[Dictionary] = []
	var deferred: Array[String] = []
	for key: String in ranked.selected_keys + ranked.deferred_keys:
		if kept_keys.has(key): continue
		if started.size() < source.config.jobs_per_frame:
			started.append({"chunk_key":key, "ticket_id":_ticket_id(source.world_id, key, epoch, source.plan_key),
				"first_epoch":epoch, "first_plan_key":source.plan_key})
		else: deferred.append(key)
	started.sort_custom(_ticket_before)
	var active: Array[Dictionary] = kept + started
	active.sort_custom(_ticket_before)
	if not _tickets_valid(active, source, epoch): return {}
	var data := {"contract":CONTRACT, "version":VERSION, "ledger_epoch":epoch,
		"previous":previous.duplicate(true), "current":source,
		"started":started, "kept":kept, "resolved":resolved, "cancelled":cancelled,
		"active_tickets":active, "deferred_keys":deferred, "ledger_key":""}
	data.ledger_key = _key(data)
	return data

func valid() -> bool:
	if not WorldContract.exact_keys(_data, FIELDS): return false
	if not WorldContract.integer(_data.version, VERSION, VERSION): return false
	if not WorldContract.integer(_data.ledger_epoch, 1, MAX_EPOCH): return false
	if typeof(_data.previous) != TYPE_DICTIONARY: return false
	var current := _stream(_data.current)
	if current == null: return false
	var prior: Dictionary = _data.previous
	if _data.ledger_epoch == 1:
		if not prior.is_empty(): return false
	else:
		if not WorldContract.exact_keys(prior, CHECKPOINT_FIELDS): return false
		if not WorldContract.integer(prior.ledger_epoch, 1, MAX_EPOCH - 1): return false
		if prior.ledger_epoch != _data.ledger_epoch - 1 or not _hex(prior.ledger_key): return false
		var old_stream := _stream(prior.current)
		if old_stream == null or not _tickets_valid(prior.active_tickets, old_stream.as_data(), prior.ledger_epoch): return false
		# Epoch1 has a complete derivable origin. Later history is intentionally absent.
		if prior.ledger_epoch == 1:
			var origin := _derive({}, old_stream)
			if origin.is_empty() or not _exact(prior, _checkpoint(origin)): return false
	var expected := _derive(prior, current)
	return not expected.is_empty() and _exact(_data, expected)

func as_data() -> Dictionary:
	return _data.duplicate(true) if valid() else {}

func ledger_key() -> String:
	return _data.ledger_key if valid() else ""
