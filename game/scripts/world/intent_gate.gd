class_name IntentGate
extends RefCounted
## Replay and flood guard of the world authorities (terrain edits, structures,
## undo): every intent id passes once (the last SEEN_LIMIT ids are
## remembered) and an actor sends at most RATE_LIMIT intents per
## RATE_WINDOW_MSEC. Each authority owns its own gate.

const RATE_WINDOW_MSEC := 1000
const RATE_LIMIT := 20
const SEEN_LIMIT := 4096

var clock := func() -> int: return Time.get_ticks_msec()
var _seen := {}
var _order: Array[String] = []
var _rate := {}

## "" when the intent may pass, else "duplicate" or "rate".
func check(id: String, actor: String) -> String:
	if _seen.has(id): return "duplicate"
	_seen[id] = true
	_order.append(id)
	if _order.size()>SEEN_LIMIT: _seen.erase(_order.pop_front())
	var now: int = clock.call()
	var recent: Array = _rate.get(actor,[])
	while not recent.is_empty() and now-int(recent[0])>=RATE_WINDOW_MSEC: recent.pop_front()
	if recent.size()>=RATE_LIMIT:
		_rate[actor] = recent
		return "rate"
	recent.append(now)
	_rate[actor] = recent
	return ""
