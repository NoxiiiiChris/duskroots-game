class_name BlowHold
extends RefCounted
## Mobs do not strike each other on purpose (user 2026-10-01): a creature
## holds a blow while another stands in it. Never for long (user 2026-10-02):
## after WAIT_SECONDS it circles its target to the side away from whoever
## stands in the way until the blow is clear, so no two creatures block each
## other for good and no bystander shields the target.

## How long a blow is held before the creature moves round (s).
const WAIT_SECONDS := 0.6

## Seconds the blow has been held, and the side it circles to (the sign of
## _across).
var held := 0.0
var side := 1.0
## The physics frame of the last clear(): a hold that was not asked about for
## a step (the target left, a cooldown ran) is over.
var _asked := 0

## Whether nobody stands in `blow` (WorldImpacts keys, `source` the body that
## deals it) at a target `to_target` away; counts the time it is held.
func clear(blow: Dictionary, to_target: Vector3, delta: float) -> bool:
	var source: Node3D = blow.source
	var frame := Engine.get_physics_frames()
	if frame-_asked>1: held = 0.0
	_asked = frame
	var impacts := WorldImpacts.of(source)
	var blockers: Array[Node3D] = []
	if impacts!=null: blockers = impacts.bystanders(blow)
	if blockers.is_empty():
		held = 0.0
		return true
	if held<=0.0: side = -1.0 if _across(to_target).dot(blockers[0].global_position-source.global_position)>0.0 else 1.0
	held += delta
	return false

## The ground direction round a target `to_target` away once the blow was
## held for WAIT_SECONDS; zero while it still waits.
func sidestep(to_target: Vector3) -> Vector3:
	return _across(to_target)*side if held>=WAIT_SECONDS else Vector3.ZERO

static func _across(to_target: Vector3) -> Vector3:
	return Vector3(-to_target.z,0.0,to_target.x).normalized()
