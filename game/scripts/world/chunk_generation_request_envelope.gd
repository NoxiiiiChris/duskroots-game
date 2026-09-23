class_name ChunkGenerationRequestEnvelope
extends RefCounted
## Immutable local data. No worker execution, wire input or historical authenticity.

const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
const VERSION := 1
const CONTRACT := "r4-chunk-generation-request-envelope-v1"
const FIELDS := ["contract", "version", "ledger", "generator", "requests"]
const GENERATOR_FIELDS := ["generator_contract", "generator_version", "seed", "world_id", "config", "config_identity", "generation_identity"]
var _data: Dictionary = {}

static func create(ledger: Variant, seed: Variant, version: Variant = VERSION, generator_version: Variant = 1) -> ChunkGenerationRequestEnvelope:
	if not WorldContract.integer(version, VERSION, VERSION) or not WorldContract.integer(generator_version, 1, 1): return null
	if not (ledger is ChunkRequestLedger) or not (seed is WorldSeed): return null
	if not ledger.valid() or WorldSeed.create(seed.value) == null: return null
	var snapshot: Dictionary = ledger.as_data()
	var data := _envelope(snapshot, seed.value)
	if data.is_empty(): return null
	var result := ChunkGenerationRequestEnvelope.new()
	result._data = data
	return result

static func _envelope(ledger: Dictionary, seed_text: Variant) -> Dictionary:
	var seed := WorldSeed.create(seed_text)
	if seed == null: return {}
	var config := WorldGenerationConfig.from_data(ledger.current.config)
	if config == null or not _exact(config.as_data(), ledger.current.config): return {}
	if config.identity() != ledger.current.config_identity: return {}
	var generator := Generator.create(seed, config, ledger.current.world_id, 1)
	if generator == null or not generator.valid(): return {}
	var identity := generator.identity()
	var snapshot := {"generator_contract":Generator.CONTRACT, "generator_version":1,
		"seed":seed.value, "world_id":ledger.current.world_id, "config":config.as_data(),
		"config_identity":config.identity(), "generation_identity":identity}
	var rows: Array[Dictionary] = []
	# Ledger owns selection and lexical order. No scheduling or extra admission here.
	for ticket: Dictionary in ledger.started:
		var coord := _coord(ticket.chunk_key, snapshot.world_id)
		if coord == null: return {}
		rows.append({"ticket":ticket.duplicate(true), "chunk_key":ticket.chunk_key,
			"chunk_coord":{"x":str(coord.x), "y":str(coord.y)},
			"request_key":JSON.stringify([CONTRACT, VERSION, ticket.ticket_id, identity, ticket.chunk_key]).sha256_text()})
	return {"contract":CONTRACT, "version":VERSION, "ledger":ledger.duplicate(true), "generator":snapshot, "requests":rows}

func valid() -> bool:
	if not WorldContract.exact_keys(_data, FIELDS): return false
	if not WorldContract.integer(_data.version, VERSION, VERSION): return false
	if not _ledger_valid(_data.ledger): return false
	if not WorldContract.exact_keys(_data.generator, GENERATOR_FIELDS): return false
	if not WorldContract.integer(_data.generator.generator_version, 1, 1): return false
	var expected := _envelope(_data.ledger, _data.generator.seed)
	return not expected.is_empty() and _exact(_data, expected)

func as_data() -> Dictionary:
	return _data.duplicate(true) if valid() else {}

# Accepted bounded duplication of frozen Ledger-v1 LOCAL step validation.
# Public Streaming/Batch reconstruction; never accesses another class's private API.
# Higher-epoch checkpoints do not prove historical factory origin or authenticity.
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
	return JSON.stringify([ChunkRequestLedger.CONTRACT, ChunkRequestLedger.VERSION, world, key, epoch, plan_key]).sha256_text()

static func _tickets_valid(value: Variant, source: Dictionary, epoch: int) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() > source.config.max_live_chunks: return false
	if value.size() > source.request_keys.size(): return false
	var last := ""
	var ids: Dictionary = {}
	var issued := 0
	for ticket: Variant in value:
		if not WorldContract.exact_keys(ticket, ChunkRequestLedger.TICKET_FIELDS): return false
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
	return JSON.stringify([ChunkRequestLedger.CONTRACT, ChunkRequestLedger.VERSION, data.ledger_epoch, prior, data.current.plan_key,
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
		if previous.ledger_epoch >= ChunkRequestLedger.MAX_EPOCH: return {}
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
	var data := {"contract":ChunkRequestLedger.CONTRACT, "version":ChunkRequestLedger.VERSION, "ledger_epoch":epoch,
		"previous":previous.duplicate(true), "current":source,
		"started":started, "kept":kept, "resolved":resolved, "cancelled":cancelled,
		"active_tickets":active, "deferred_keys":deferred, "ledger_key":""}
	data.ledger_key = _key(data)
	return data

static func _ledger_valid(data: Variant) -> bool:
	if not WorldContract.exact_keys(data, ChunkRequestLedger.FIELDS): return false
	if not WorldContract.integer(data.version, ChunkRequestLedger.VERSION, ChunkRequestLedger.VERSION): return false
	if not WorldContract.integer(data.ledger_epoch, 1, ChunkRequestLedger.MAX_EPOCH): return false
	if typeof(data.previous) != TYPE_DICTIONARY: return false
	var current := _stream(data.current)
	if current == null: return false
	var prior: Dictionary = data.previous
	if data.ledger_epoch == 1:
		if not prior.is_empty(): return false
	else:
		if not WorldContract.exact_keys(prior, ChunkRequestLedger.CHECKPOINT_FIELDS): return false
		if not WorldContract.integer(prior.ledger_epoch, 1, ChunkRequestLedger.MAX_EPOCH - 1): return false
		if prior.ledger_epoch != data.ledger_epoch - 1 or not _hex(prior.ledger_key): return false
		var old_stream := _stream(prior.current)
		if old_stream == null or not _tickets_valid(prior.active_tickets, old_stream.as_data(), prior.ledger_epoch): return false
	var expected := _derive(prior, current)
	if expected.is_empty() or not _exact(data, expected): return false
	if data.ledger_epoch == 1:
		var origin := ChunkRequestLedger.bootstrap(current)
		return origin != null and _exact(data, origin.as_data())
	if prior.ledger_epoch == 1:
		var origin := ChunkRequestLedger.bootstrap(_stream(prior.current))
		if origin == null: return false
		var snapshot := origin.as_data()
		for field: String in ChunkRequestLedger.CHECKPOINT_FIELDS:
			if not _exact(prior[field], snapshot[field]): return false
	return true

