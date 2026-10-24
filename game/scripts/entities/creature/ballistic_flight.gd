class_name BallisticFlight
extends RefCounted
## A thrown thing's flight under gravity (ProjectileSpec flight "ballistic";
## the spell's bolt v2, users 2026-10-21 and 2026-10-24): from its hand on
## the low arc that meets the point aimed at (BallisticPath; the point pulled
## in to its range and its reach), each physics step cut into straight
## pieces of at most SEGMENT_M. On each piece what is solid ends it first;
## every creature it meets before is struck once, in the order met, each
## taking `falloff` less than the one before (it pierces); it ends where its
## way on the ground reaches its range (no time cap, user 2026-10-24).
## `trace` takes the very same steps without a projectile and without
## creatures (they never end a piercing flight): the preview lands where the
## flight ends for the same scene. Serialisable values only.

## The longest straight piece of the arc one swept test takes (m).
const SEGMENT_M := 0.25
## Its way along the arc never exceeds this many times its range: a fall
## into a gap with no ground under it ends too (fail-safe, not a time cap).
const MAX_PATH_SHARE := 3.0
## The most steps a trace takes (its way ends long before at any speed the
## spells allow; a fail-safe against a flight that does not move).
const MAX_TRACE_STEPS := 4096

var start := Vector3.ZERO
## The point it was aimed at, pulled in to its range and its reach.
var aim := Vector3.ZERO
## Its velocity as it leaves the hand.
var launch := Vector3.ZERO
## Downward, m/s².
var gravity := 0.0
var range_m := 0.0
var falloff := 0.0
## Seconds flown and metres of its way along the arc.
var seconds := 0.0
var path_m := 0.0
## Instance ids of the creatures it struck, each once, in the order struck.
var struck: Array[int] = []

## The flight at `speed` under `gravity_mps2` from `from` toward `aim`
## (pulled in to `range_metres` and the arc's reach), piercing with
## `pierce_falloff`; `fallback`: its way on the ground when the aim gives none.
static func aimed(from: Vector3, aim: Vector3, speed: float, gravity_mps2: float, range_metres: float, pierce_falloff: float, fallback: Vector3) -> BallisticFlight:
	var flight := BallisticFlight.new()
	flight.start = from
	flight.gravity = gravity_mps2
	flight.range_m = range_metres
	flight.falloff = clampf(pierce_falloff,0.0,1.0)
	flight.aim = BallisticPath.reachable(from,aim,speed,gravity_mps2,range_metres)
	var velocity: Variant = BallisticPath.launch_velocity(from,flight.aim,speed,gravity_mps2,fallback)
	flight.launch = velocity if velocity is Vector3 else BallisticPath.ground_way(fallback)*speed
	return flight

## Its velocity now.
func velocity() -> Vector3:
	return BallisticPath.velocity_at(launch,gravity,seconds)

## One step of `delta` seconds in `space` (null: nothing is solid):
## {"at": where it is after it, "ended": whether it ends there, "solid":
## whether something solid ended it, "struck": [{body, at, share}], the
## creatures it met on the way in the order met, where, and the share of its
## blow each takes}. `creatures`: (from, to) -> the creatures on that piece
## in the order met (an empty Callable: none).
func advance(space: PhysicsDirectSpaceState3D, delta: float, solid_mask: int, creatures: Callable) -> Dictionary:
	var met: Array[Dictionary] = []
	if launch.length()<=BallisticPath.EPSILON and gravity<=BallisticPath.EPSILON:
		return {"at":start,"ended":true,"solid":false,"struck":met}
	var points := BallisticPath.pieces(start,launch,gravity,seconds,seconds+delta,SEGMENT_M)
	seconds += delta
	for index in range(1,points.size()):
		var from := points[index-1]
		var to := points[index]
		var ends := false
		# Its way on the ground ends at its range, its way along the arc at
		# MAX_PATH_SHARE times it.
		var across_from := _across(from)
		var across_to := _across(to)
		if across_to>=range_m and across_to>across_from:
			to = from.lerp(to,clampf((range_m-across_from)/(across_to-across_from),0.0,1.0))
			ends = true
		var length := from.distance_to(to)
		var longest := range_m*MAX_PATH_SHARE
		if path_m+length>=longest:
			if length>0.0: to = from.lerp(to,clampf((longest-path_m)/length,0.0,1.0))
			ends = true
		var solid := {}
		if space!=null and not from.is_equal_approx(to): solid = space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,solid_mask))
		var stop: Vector3 = solid.position if not solid.is_empty() else to
		if creatures.is_valid():
			for body: Node3D in creatures.call(from,stop):
				if body.get_instance_id() in struck: continue
				met.append({"body":body,"at":from.lerp(stop,MobProjectile.share_to(from,stop,body)),"share":pow(1.0-falloff,struck.size())})
				struck.append(body.get_instance_id())
		path_m += from.distance_to(stop)
		if not solid.is_empty() or ends: return {"at":stop,"ended":true,"solid":not solid.is_empty(),"struck":met}
	return {"at":points[points.size()-1],"ended":false,"solid":false,"struck":met}

## Its whole way in `space`, steps of `tick_s`, with nothing but what is
## solid: {"end": where it ends, "solid": whether something solid ends it,
## "points": where it is at its start and after each step}. Changes this
## flight (trace a fresh one).
func trace(space: PhysicsDirectSpaceState3D, tick_s: float, solid_mask: int) -> Dictionary:
	var points := PackedVector3Array([start])
	for step in range(MAX_TRACE_STEPS):
		var moved := advance(space,tick_s,solid_mask,Callable())
		points.append(moved.at)
		if moved.ended: return {"end":moved.at,"solid":moved.solid,"points":points}
	return {"end":points[points.size()-1],"solid":false,"points":points}

## How far `point` lies from its start on the ground plane (m).
func _across(point: Vector3) -> float:
	return Vector2(point.x-start.x,point.z-start.z).length()
