class_name WorldInteractionState
extends RefCounted
## R3 local authority substrate, deliberately not connected to saves or ENet.
## Actor location, selected tool and visibility are trusted adapter inputs.
## Intent fields are untrusted. No awaits/signals occur inside the transaction.

const CAPACITY := 128
const REPLAY_CAPACITY := 64
var _config: WorldGenerationConfig
var _targets: Dictionary = {}
var _replays: Dictionary = {}
var _revision: int = 0

func _init(config: WorldGenerationConfig = null) -> void:
	_config = WorldGenerationConfig.from_data(config.as_data()) if config!=null else null

func register_target(id: String, address: WorldAddress, elevation_mm: int) -> bool:
	if _config==null or not WorldContract.token(id) or _targets.has(id) or _targets.size()>=CAPACITY: return false
	if address==null or not address.valid(_config) or elevation_mm< -1000000 or elevation_mm>1000000: return false
	_targets[id] = {"address":address.as_data(_config),"elevation_mm":elevation_mm,"revision":0,"enabled":false}
	return true

func target(id: String) -> Dictionary:
	return _targets.get(id,{}).duplicate(true)

func snapshot() -> Dictionary:
	return {"revision":_revision,"targets":_targets.duplicate(true)}

func replay_count() -> int:
	return _replays.size()

func reject(reason: String) -> Dictionary:
	return {"accepted":false,"reason":reason,"world_revision":_revision}

func apply(data: Variant, actor_id: String, actor_address: WorldAddress,
		actor_offset: Vector2, actor_elevation_mm: int, tool_id: String,
		line_of_sight: bool, range_mm: int = 3000) -> Dictionary:
	if _config==null or not WorldContract.token(actor_id): return reject("invalid_authority_context")
	var intent := WorldMutationIntent.from_data(data,_config)
	if intent==null: return reject("invalid_intent")
	var replay_key := actor_id+"/"+intent.request_id
	var fingerprint := intent.fingerprint(_config)
	if _replays.has(replay_key):
		var cached: Dictionary = _replays[replay_key]
		return cached.result.duplicate(true) if cached.fingerprint==fingerprint else reject("request_conflict")
	if not _targets.has(intent.target_id): return reject("unknown_target")
	var record: Dictionary = _targets[intent.target_id]
	var address := WorldAddress.from_data(record.address,_config)
	if intent.address.key(_config)!=address.key(_config): return reject("address_mismatch")
	if intent.expected_revision!=record.revision: return reject("stale_revision")
	if actor_address==null or not actor_address.valid(_config) or not actor_offset.is_finite(): return reject("invalid_actor_position")
	var size: float = _config.get_value("cell_metres")
	if actor_offset.x<0 or actor_offset.y<0 or actor_offset.x>=size or actor_offset.y>=size: return reject("invalid_actor_position")
	if actor_elevation_mm< -1000000 or actor_elevation_mm>1000000: return reject("invalid_actor_position")
	if actor_address.world_id!=address.world_id or actor_address.surface_id!=address.surface_id: return reject("unreachable_surface")
	# R3 supports interaction on one ready level only. Connector reach is M3 work.
	if absi(actor_elevation_mm-int(record.elevation_mm))>250: return reject("unreachable_height")
	if range_mm<1 or range_mm>5000: return reject("invalid_range")
	var delta: Variant = WorldCoordinates.to_local(address,actor_address,int(record.elevation_mm)-actor_elevation_mm,_config)
	if delta==null: return reject("out_of_range")
	delta -= Vector3(actor_offset.x,0,actor_offset.y)
	if delta.length_squared()>pow(float(range_mm)/1000.0,2): return reject("out_of_range")
	if tool_id!="spike_probe": return reject("tool_unavailable")
	if not line_of_sight: return reject("occluded")
	if _revision>=WorldMutationIntent.MAX_REVISION or int(record.revision)>=WorldMutationIntent.MAX_REVISION: return reject("revision_exhausted")
	# Copy -> validate complete candidate -> publish once. No partial state change.
	var next := record.duplicate(true)
	next.enabled = intent.enabled
	next.revision += 1
	_targets[intent.target_id] = next
	_revision += 1
	var result := {"accepted":true,"reason":"applied","target_id":intent.target_id,
		"target_revision":next.revision,"world_revision":_revision,"enabled":next.enabled}
	_replays[replay_key] = {"fingerprint":fingerprint,"result":result.duplicate(true)}
	while _replays.size()>REPLAY_CAPACITY: _replays.erase(_replays.keys()[0])
	return result
