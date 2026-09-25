class_name ChunkManager
extends RefCounted
## Bounded lifecycle interface. Queue scheduling/generation/persistence are R4.

enum Stage { REQUESTED, DATA_READY, READY }
const MAX_TOKEN: int = 2147483647
var config: WorldGenerationConfig
var _requests: Dictionary = {}
var _next_token: int = 0

func _init(settings: WorldGenerationConfig = null) -> void:
	config = settings

func request(world: String, coord: ChunkCoord) -> int:
	if config==null or not config.valid() or not WorldContract.token(world) or coord==null or not coord.valid(): return 0
	var key := world+"/"+coord.key()
	if _next_token>=MAX_TOKEN: return 0
	if not _requests.has(key) and _requests.size()>=config.get_value("max_live_chunks"): return 0
	_next_token += 1
	_requests[key] = {"token":_next_token,"stage":Stage.REQUESTED,"hash":""}
	return _next_token

func accept_data(chunk: WorldChunkState, token: int) -> bool:
	if chunk==null or not chunk.valid(config): return false
	var key := chunk.world_id+"/"+chunk.coord.key()
	if not _requests.has(key) or _requests[key].token!=token or _requests[key].stage!=Stage.REQUESTED: return false
	_requests[key].hash = chunk.base_hash(config)
	_requests[key].stage = Stage.DATA_READY
	return true

## Same stage transition as accept_data for a chunk that its generation
## worker already validated and hashed against this manager's config (keeps
## ~15 ms of validation and hashing off the main thread per chunk).
func accept_verified(chunk: WorldChunkState, token: int, valid: bool, hash: String) -> bool:
	if chunk==null or not valid or hash.is_empty(): return false
	var key := chunk.world_id+"/"+chunk.coord.key()
	if not _requests.has(key) or _requests[key].token!=token or _requests[key].stage!=Stage.REQUESTED: return false
	_requests[key].hash = hash
	_requests[key].stage = Stage.DATA_READY
	return true

func mark_collision_ready(key: String, token: int) -> bool:
	if config==null or not config.valid(): return false
	if not _requests.has(key) or _requests[key].token!=token or _requests[key].stage!=Stage.DATA_READY: return false
	_requests[key].stage = Stage.READY
	return true

func can_traverse(key: String) -> bool:
	return config!=null and config.valid() and _requests.has(key) and _requests[key].stage==Stage.READY

func cancel(key: String, token: int) -> bool:
	if not _requests.has(key) or _requests[key].token!=token: return false
	_requests.erase(key)
	return true

func token_for(key: String) -> int:
	return int(_requests[key].token) if _requests.has(key) else 0

func live_count() -> int:
	return _requests.size()
