class_name ChunkRuntimeCoordinator
extends RefCounted
## Owns issuance/admission. Frozen ChunkManager remains the lifecycle engine.

const PROFILE := {"version":1,"chunk_cells":8,"cell_metres":2.0,"max_surfaces":1,
	"active_radius":1,"unload_radius":2,"max_live_chunks":9,"jobs_per_frame":1,"local_cell_limit":256}
var config := WorldGenerationConfig.from_data(PROFILE)
var manager: ChunkManager
var seed: WorldSeed
var ledger: ChunkRequestLedger
var residents: Dictionary = {}
var tokens: Dictionary = {}
var pending: Dictionary = {}
var issued: Dictionary = {}
var run_generation := 1
var generated := 0
var failed := ""
var last_ms := 0.0
var peak_ms := 0.0

func _init(owner_manager: ChunkManager, seed_text: String = "1") -> void:
	manager = owner_manager
	seed = WorldSeed.create(seed_text)
	if manager==null or seed==null or manager.config==null or not WorldGenerationResultBatch.exact(manager.config.as_data(),PROFILE):
		failed = "Invalid slice configuration"

func next() -> Dictionary:
	if not failed.is_empty() or not pending.is_empty() or residents.size()==9: return {}
	var start := Time.get_ticks_usec()
	var plan := ChunkStreamingPlan.create(config,"overworld",ChunkCoord.create(0,0),residents)
	if plan==null:
		abort("Streaming plan rejected")
		return {}
	ledger = ChunkRequestLedger.bootstrap(plan) if ledger==null else ChunkRequestLedger.advance(ledger,plan)
	var envelope := ChunkGenerationRequestEnvelope.create(ledger,seed)
	if envelope==null:
		abort("Request envelope rejected")
		return {}
	var source: Dictionary = envelope.as_data()
	if source.requests.size()!=1:
		abort("Expected exactly one started request")
		return {}
	var request: Dictionary = source.requests[0]
	if issued.has(request.request_key):
		abort("Request already executed")
		return {}
	var coord := ChunkCoord.from_strings(request.chunk_coord.x,request.chunk_coord.y)
	var token := manager.request("overworld",coord)
	if token==0:
		abort("Manager capacity or token exhausted")
		return {}
	tokens[request.chunk_key] = token
	issued[request.request_key] = true
	var batch := WorldGenerationResultBatch.create(envelope)
	if batch==null:
		abort("Generation result rejected")
		return {}
	generated += batch.generation_calls
	if not admit(batch,envelope,token,run_generation):
		abort("Admission rejected")
		return {}
	var data: Dictionary = batch.as_data(envelope)
	last_ms = (Time.get_ticks_usec()-start)/1000.0
	peak_ms = maxf(peak_ms,last_ms)
	return {"row":data.results[0],"token":token,"run":run_generation}

func admit(batch: WorldGenerationResultBatch, expected: ChunkGenerationRequestEnvelope, token: int, generation: int) -> bool:
	if generation!=run_generation or not failed.is_empty() or batch==null or expected==null or ledger==null: return false
	if not batch.valid(expected): return false
	var source: Dictionary = expected.as_data()
	if source.ledger.ledger_key!=ledger.ledger_key() or source.generator.seed!=seed.value: return false
	if not WorldGenerationResultBatch.exact(source.generator.config,config.as_data()): return false
	var data: Dictionary = batch.as_data(expected)
	if data.results.size()!=1: return false
	var request: Dictionary = data.results[0].request
	var key: String = request.chunk_key
	if not issued.has(request.request_key) or tokens.get(key,0)!=token or pending.has(key) or residents.has(key): return false
	var current: Dictionary = ledger.as_data()
	if not current.active_tickets.has(request.ticket) or not current.started.has(request.ticket): return false
	var chunk := batch.chunk_at(0,expected)
	if chunk==null or chunk.world_id!="overworld" or chunk.generation_identity!=source.generator.generation_identity: return false
	if not manager.accept_data(chunk,token): return false
	pending[key] = {"coord":chunk.coord,"request_key":request.request_key,"token":token,"run":generation}
	return true

func collision_ready(key: String, token: int, generation: int) -> bool:
	if generation!=run_generation or not failed.is_empty() or not pending.has(key) or tokens.get(key,0)!=token: return false
	if pending[key].run!=generation or pending[key].token!=token: return false
	if not manager.mark_collision_ready(key,token): return false
	residents[key] = pending[key].coord
	pending.erase(key)
	return true

func abort(reason: String) -> void:
	failed = reason
	run_generation += 1
	for key: String in tokens:
		manager.cancel(key,tokens[key])
	tokens.clear()
	pending.clear()
	residents.clear()
