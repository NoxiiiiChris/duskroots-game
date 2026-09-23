class_name WorldMutationIntent
extends RefCounted
## Minimal R3 semantic intent. No client position, authority or tool grant.
## set_enabled is a diagnostic verb, not farming/resource/gameplay integration.

const MAX_REVISION := 2147483647
var request_id := ""
var target_id := ""
var address: WorldAddress
var expected_revision: int = 0
var enabled := false

static func from_data(data: Variant, config: WorldGenerationConfig) -> WorldMutationIntent:
	if not WorldContract.exact_keys(data,["request_id","target_id","address","expected_revision","verb","enabled"]): return null
	if not WorldContract.token(data.request_id) or not WorldContract.token(data.target_id): return null
	if data.verb!="set_enabled" or typeof(data.enabled)!=TYPE_BOOL: return null
	if not WorldContract.integer(data.expected_revision,0,MAX_REVISION): return null
	var location := WorldAddress.from_data(data.address,config)
	if location==null: return null
	var intent := WorldMutationIntent.new()
	intent.request_id = data.request_id
	intent.target_id = data.target_id
	intent.address = location
	intent.expected_revision = data.expected_revision
	intent.enabled = data.enabled
	return intent

func as_data(config: WorldGenerationConfig) -> Dictionary:
	if not WorldContract.token(request_id) or not WorldContract.token(target_id) or address==null or not address.valid(config): return {}
	if expected_revision<0 or expected_revision>MAX_REVISION: return {}
	return {"request_id":request_id,"target_id":target_id,"address":address.as_data(config),
		"expected_revision":expected_revision,"verb":"set_enabled","enabled":enabled}

func fingerprint(config: WorldGenerationConfig) -> String:
	return JSON.stringify(as_data(config)).sha256_text()
