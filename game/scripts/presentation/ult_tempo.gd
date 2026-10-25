class_name UltTempo
extends Node
## The one writer of Engine.time_scale (ults, Documentation/plan/ults.md;
## user 2026-10-18: real slow motion while an ult forms and a real hit stop at
## its impact when nobody plays along, the picture only in co-op). Solo is the
## offline peer, as the real pause decides it (App.set_world_paused): a host
## with a network peer never slows its world, even before a client joins, so
## no client ever meets a slowed simulation (Codex 2026-10-18).
##
## Requests come by owner (a cast's id): `slow` holds a scale until `resume`,
## `hit_stop` holds HIT_STOP_SCALE for real seconds; the lowest scale of the
## requests in force applies, 1 without any. Every request ends by real time
## at the latest (a slow after MAX_SLOW_S), and the node puts the scale back
## to 1 when it leaves the tree, so no ult can leave the game slowed. Never
## below MIN_SCALE: no tick runs with a zero delta, and a step still moves the
## body (player_step's least motion). Presentation and pacing only: nothing
## here decides an outcome; the world simply runs slower.

const NODE_NAME := "UltTempo"
## The lowest scale it ever sets and the scale of a hit stop.
const MIN_SCALE := 0.05
const HIT_STOP_SCALE := 0.05
## A slow lasts at most this long (real s) whatever happens.
const MAX_SLOW_S := 4.0

## owner -> {scale, until_ms}
var _requests: Dictionary = {}

## The tempo of `node`'s tree (made under its root on first use).
static func of(node: Node) -> UltTempo:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as UltTempo
	if found==null:
		found = UltTempo.new()
		found.name = NODE_NAME
		found.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(found)
	return found

## Whether `node`'s game plays alone (the offline peer): only then the world slows.
static func solo(node: Node) -> bool:
	return node!=null and node.is_inside_tree() and node.multiplayer.multiplayer_peer is OfflineMultiplayerPeer

## The world runs at `scale` for `owner` until `resume` (MAX_SLOW_S at most);
## false in co-op, where the world never slows (the picture holds instead).
func slow(owner: int, scale: float) -> bool:
	if not solo(self): return false
	_requests[owner] = {"scale":clampf(scale,MIN_SCALE,1.0),"until_ms":Time.get_ticks_msec()+int(MAX_SLOW_S*1000.0)}
	_apply()
	return true

## `owner`'s slow ends.
func resume(owner: int) -> void:
	if _requests.erase(owner): _apply()

## The world nearly stops for `seconds` of real time for `owner` (a hit
## stop); false in co-op.
func hit_stop(owner: int, seconds: float) -> bool:
	if not solo(self): return false
	_requests[-owner-1] = {"scale":HIT_STOP_SCALE,"until_ms":Time.get_ticks_msec()+int(maxf(seconds,0.0)*1000.0)}
	_apply()
	return true

## Every request ends (a world closing).
func release_all() -> void:
	_requests.clear()
	_apply()

## The scale in force now (1 without requests).
func scale() -> float:
	var lowest := 1.0
	for request: Dictionary in _requests.values(): lowest = minf(lowest,float(request.scale))
	return lowest

func _process(_delta: float) -> void:
	if _requests.is_empty(): return
	_apply()

## Spent requests go (by real time), the lowest scale in force applies.
func _apply() -> void:
	var now := Time.get_ticks_msec()
	for owner: int in _requests.keys():
		if int(_requests[owner].until_ms)<=now: _requests.erase(owner)
	var wanted := scale() if solo(self) else 1.0
	if not is_equal_approx(Engine.time_scale,wanted): Engine.time_scale = wanted

func _exit_tree() -> void:
	_requests.clear()
	Engine.time_scale = 1.0
