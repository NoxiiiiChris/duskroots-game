class_name ChunkDepartures
extends RefCounted
## Chunks leave the world in two steps (performance plan section 6, item 3;
## the user, 2026-10-16). Before, every leaving chunk's body was freed in the
## frame its eviction was found, and the ring's trailing row leaves together
## as the walk crosses a chunk border: 5 or 6 bodies freed in one frame cost
## 6 to 8.9 ms (MEASURED 2026-10-16, release, 190 chunks: taking a body out
## of the tree a median 0.016 ms and at most 0.078 ms, freeing it a median
## 0.65 ms and at most 2.39 ms).
##
## Now a leaving body is taken out of the tree at once: it leaves every group
## (props, paving, traces, sounds), the physics space and the picture in that
## frame, so nothing the world asks for can find it any more. It is freed
## later, PER_FRAME bodies a frame.
##
## Fail-safe: whatever still waits is freed when the world falls back
## (`drain`), when it shuts, and when the world itself is freed (this object's
## predelete), so no body is left behind out of the tree; a parked world (a
## cave) keeps its waiting bodies until it runs again.

## Bodies freed a frame.
const PER_FRAME := 1

var _waiting: Array = []

## `body` leaves `parent` now and is freed in a later frame.
func leave(parent: Node, body: Node) -> void:
	if body.get_parent()==parent: parent.remove_child(body)
	_waiting.append(body)

## Frees the next PER_FRAME bodies (called once a frame).
func step() -> void:
	for count in range(mini(PER_FRAME,_waiting.size())):
		_free(_waiting.pop_front())

## Frees every body still waiting.
func drain() -> void:
	for body: Variant in _waiting: _free(body)
	_waiting.clear()

## Bodies still waiting to be freed (tests, readings).
func waiting() -> int:
	return _waiting.size()

## A body freed elsewhere meanwhile (Variant: a freed object passes no Node check) is skipped.
func _free(body: Variant) -> void:
	if is_instance_valid(body): (body as Node).free()

func _notification(what: int) -> void:
	if what!=NOTIFICATION_PREDELETE: return
	# Written out: in a RefCounted's predelete the script calls none of its own methods.
	for body: Variant in _waiting:
		if is_instance_valid(body): (body as Node).free()
	_waiting.clear()
