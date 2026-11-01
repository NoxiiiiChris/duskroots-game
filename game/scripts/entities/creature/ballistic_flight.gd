class_name BallisticFlight
extends RefCounted
## A thrown thing's flight under gravity (ProjectileSpec flight "ballistic";
## the spell's bolt v2, users 2026-10-21 and 2026-10-24): from its hand on
## the low arc that meets the point aimed at (BallisticPath; the point pulled
## in to its range and its reach), each physics step cut into straight
## pieces of at most SEGMENT_M. On each piece what is solid ends it first;
## every creature it meets before is struck once, in the order met, each
## taking `falloff` less than the one before (it pierces); it ends where its
## way on the ground reaches its range (no time cap, user 2026-10-24). Where
## it meets the ground it may go on (an element's ground behaviour, user
## 2026-10-21: earth bounces once and rolls about 1.5 m, striking on its way):
## `bounces` more hops, then it rolls `roll_m` along the ground, up and down
## its slope, slowing to a stop; once it met the ground its range no longer
## ends it. Where its flat arc would be stopped short of its aim by
## something solid (an edge it grazes), it takes the lowest arc that clears,
## slower and higher, still meeting the aim (`cleared`; user 2026-10-24).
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
## What counts as ground to hop off or roll on (a normal this upright; a
## steeper face is a wall and ends it), the aim's own rule.
const GROUND_NORMAL_Y := CombatAim.WALL_NORMAL_Y
## A hop keeps this share of its speed into the ground (back up) and of its
## speed along it; a roll starts with the same share of its speed along it,
## at least MIN_ROLL_MPS.
const BOUNCE_KEEP := 0.35
const SKID_KEEP := 0.6
const MIN_ROLL_MPS := 0.5
## A hop starts this far off the ground (it does not meet it again at once);
## a rolling thing's middle lies ROLL_LIFT_M over the ground, which it looks
## for ROLL_PROBE_M above and below its way.
const HOP_LIFT_M := 0.01
const ROLL_LIFT_M := 0.12
const ROLL_PROBE_M := 0.4
## A flat arc ending more than CLEAR_SLACK_M short of its aim on the ground
## plane counts as stopped short; a lifted arc rises LIFT_STEP_DEG at a time
## from the flat one's angle, up to LIFT_MOST_DEG.
const CLEAR_SLACK_M := 0.25
const LIFT_STEP_DEG := 3.0
const LIFT_MOST_DEG := 75.0

## Its hand: its range is measured from here.
var hand := Vector3.ZERO
## Where its current arc starts (the hand, or the ground it hopped off).
var start := Vector3.ZERO
## The point it was aimed at, pulled in to its range and its reach.
var aim := Vector3.ZERO
## Its current arc's velocity as it starts.
var launch := Vector3.ZERO
## Downward, m/s².
var gravity := 0.0
var range_m := 0.0
var falloff := 0.0
## Hops left, and how far it rolls once it has none.
var bounces := 0
var roll_m := 0.0
## Seconds flown on its current arc, and metres of its whole way.
var seconds := 0.0
var path_m := 0.0
## It met the ground (its range no longer ends it).
var grounded := false
## It rolls: where it is, its way on the ground, the speed it started
## rolling with, seconds rolled and metres rolled.
var rolling := false
var at := Vector3.ZERO
var roll_way := Vector3.ZERO
var roll_speed := 0.0
var roll_s := 0.0
var rolled_m := 0.0
## Instance ids of the creatures it struck, each once, in the order struck.
var struck: Array[int] = []

## The flight at `speed` under `gravity_mps2` from `from` toward `aim`
## (pulled in to `range_metres` and the arc's reach), piercing with
## `pierce_falloff`, hopping `hops` times off the ground and then rolling
## `roll_metres`; `fallback`: its way on the ground when the aim gives none.
static func aimed(from: Vector3, aim: Vector3, speed: float, gravity_mps2: float, range_metres: float, pierce_falloff: float, fallback: Vector3,
		hops: int = 0, roll_metres: float = 0.0) -> BallisticFlight:
	var flight := BallisticFlight.new()
	flight.hand = from
	flight.start = from
	flight.gravity = gravity_mps2
	flight.range_m = range_metres
	flight.falloff = clampf(pierce_falloff,0.0,1.0)
	flight.bounces = maxi(hops,0)
	flight.roll_m = maxf(roll_metres,0.0)
	flight.aim = BallisticPath.reachable(from,aim,speed,gravity_mps2,range_metres)
	var velocity: Variant = BallisticPath.launch_velocity(from,flight.aim,speed,gravity_mps2,fallback)
	flight.launch = velocity if velocity is Vector3 else BallisticPath.ground_way(fallback)*speed
	return flight

## As `aimed`, in `space` (steps of `tick_s`, `solid_mask` solid): where the
## flat arc would be stopped short of its aim, the lowest lifted arc that
## reaches it (none that does: the flat arc, which then meets what stops it).
## A flight and its preview both take it, so they agree for the same scene.
static func cleared(space: PhysicsDirectSpaceState3D, tick_s: float, solid_mask: int, from: Vector3, aim: Vector3, speed: float, gravity_mps2: float,
		range_metres: float, pierce_falloff: float, fallback: Vector3, hops: int = 0, roll_metres: float = 0.0) -> BallisticFlight:
	var flight := aimed(from,aim,speed,gravity_mps2,range_metres,pierce_falloff,fallback,hops,roll_metres)
	var across := Vector2(flight.aim.x-from.x,flight.aim.z-from.z).length()
	if space==null or gravity_mps2<=BallisticPath.EPSILON or across<=CLEAR_SLACK_M or not flight._stopped_short(flight.launch,space,tick_s,solid_mask,across): return flight
	var angle := atan2(flight.launch.y,Vector2(flight.launch.x,flight.launch.z).length())+deg_to_rad(LIFT_STEP_DEG)
	while angle<=deg_to_rad(LIFT_MOST_DEG):
		var lifted: Variant = BallisticPath.launch_at(from,flight.aim,angle,gravity_mps2)
		if lifted is Vector3 and not flight._stopped_short(lifted,space,tick_s,solid_mask,across):
			flight.launch = lifted
			return flight
		angle += deg_to_rad(LIFT_STEP_DEG)
	return flight

## Whether an arc from its hand launched at `velocity`, traced without hops
## or roll, ends on something solid more than CLEAR_SLACK_M short of
## `across` (its aim on the ground plane).
func _stopped_short(velocity: Vector3, space: PhysicsDirectSpaceState3D, tick_s: float, solid_mask: int, across: float) -> bool:
	var probe := BallisticFlight.new()
	probe.hand = hand
	probe.start = hand
	probe.aim = aim
	probe.gravity = gravity
	probe.range_m = range_m
	probe.launch = velocity
	var way := probe.trace(space,tick_s,solid_mask)
	return bool(way.solid) and probe._across(way.end)<across-CLEAR_SLACK_M

## Its velocity now.
func velocity() -> Vector3:
	if rolling: return roll_way*_roll_speed_now()
	return BallisticPath.velocity_at(launch,gravity,seconds)

## One step of `delta` seconds in `space` (null: nothing is solid):
## {"at": where it is after it, "ended": whether it ends there, "solid":
## whether something solid ended it, "normal": the face it ended on (zero
## without one), "struck": [{body, at, share}], the
## creatures it met on the way in the order met, where, and the share of its
## blow each takes}. `creatures`: (from, to) -> the creatures on that piece
## in the order met (an empty Callable: none).
func advance(space: PhysicsDirectSpaceState3D, delta: float, solid_mask: int, creatures: Callable) -> Dictionary:
	if rolling: return _roll(space,delta,solid_mask,creatures)
	var met: Array[Dictionary] = []
	if launch.length()<=BallisticPath.EPSILON and gravity<=BallisticPath.EPSILON:
		return {"at":start,"ended":true,"solid":false,"struck":met}
	var began := seconds
	var points := BallisticPath.pieces(start,launch,gravity,seconds,seconds+delta,SEGMENT_M)
	var piece_s := delta/float(points.size()-1)
	seconds += delta
	for index in range(1,points.size()):
		var from := points[index-1]
		var to := points[index]
		var ends := false
		# Its way on the ground ends at its range until it met the ground, its
		# way along the arc at MAX_PATH_SHARE times it.
		var across_from := _across(from)
		var across_to := _across(to)
		if not grounded and across_to>=range_m and across_to>across_from:
			to = from.lerp(to,clampf((range_m-across_from)/(across_to-across_from),0.0,1.0))
			ends = true
		ends = _cap(from,to) or ends
		to = _capped(from,to)
		var solid := {}
		if space!=null and not from.is_equal_approx(to): solid = space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,solid_mask))
		var stop: Vector3 = solid.position if not solid.is_empty() else to
		_meet(from,stop,creatures,met)
		path_m += from.distance_to(stop)
		if solid.is_empty():
			if ends: return {"at":stop,"ended":true,"solid":false,"struck":met}
			continue
		var normal: Vector3 = solid.normal
		if normal.y<GROUND_NORMAL_Y: return {"at":stop,"ended":true,"solid":true,"normal":normal,"struck":met}
		grounded = true
		# On the ground it hops on or rolls, where its element does.
		var share := from.distance_to(stop)/from.distance_to(to) if not from.is_equal_approx(to) else 0.0
		var moving := BallisticPath.velocity_at(launch,gravity,began+(float(index-1)+share)*piece_s)
		var into := moving.dot(normal)
		var along := moving-normal*into
		if bounces>0:
			bounces -= 1
			start = stop+normal*HOP_LIFT_M
			launch = along*SKID_KEEP-normal*into*BOUNCE_KEEP
			seconds = 0.0
			return {"at":start,"ended":false,"solid":false,"struck":met}
		var way := Vector3(along.x,0.0,along.z)
		if roll_m<=0.0 or way.length()<=BallisticPath.EPSILON: return {"at":stop,"ended":true,"solid":true,"normal":normal,"struck":met}
		rolling = true
		at = stop+Vector3.UP*ROLL_LIFT_M
		roll_way = way.normalized()
		roll_speed = maxf(way.length()*SKID_KEEP,MIN_ROLL_MPS)
		roll_s = 0.0
		rolled_m = 0.0
		return {"at":at,"ended":false,"solid":false,"struck":met}
	return {"at":points[points.size()-1],"ended":false,"solid":false,"struck":met}

## Its whole way in `space`, steps of `tick_s`, with nothing but what is
## solid: {"end": where it ends, "solid": whether something solid ends it,
## "normal": the face it ends on (zero in the air; a roll's end its ground's),
## "points": where it is at its start and after each step}. Changes this
## flight (trace a fresh one).
func trace(space: PhysicsDirectSpaceState3D, tick_s: float, solid_mask: int) -> Dictionary:
	var points := PackedVector3Array([start])
	for step in range(MAX_TRACE_STEPS):
		var moved := advance(space,tick_s,solid_mask,Callable())
		points.append(moved.at)
		if moved.ended: return {"end":moved.at,"solid":moved.solid,"normal":moved.get("normal",Vector3.ZERO),"points":points}
	return {"end":points[points.size()-1],"solid":false,"normal":Vector3.ZERO,"points":points}

## A rolling step: along its way on the ground, slowing evenly to a stop
## after roll_m, its middle ROLL_LIFT_M over the ground found under each
## next spot; a wall ends it, a drop with no ground under it sends it off
## falling (it rolls on what is left where it lands).
func _roll(space: PhysicsDirectSpaceState3D, delta: float, solid_mask: int, creatures: Callable) -> Dictionary:
	var met: Array[Dictionary] = []
	var stops_s := 2.0*roll_m/roll_speed
	roll_s = minf(roll_s+delta,stops_s)
	var reached := minf(roll_speed*roll_s-0.5*_slowing()*roll_s*roll_s,roll_m)
	var from := at
	var ahead := from+roll_way*(reached-rolled_m)
	var ground := {}
	if space!=null: ground = space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*ROLL_PROBE_M,ahead+Vector3.DOWN*ROLL_PROBE_M,solid_mask))
	if ground.is_empty() or (ground.normal as Vector3).y<GROUND_NORMAL_Y:
		rolling = false
		start = from
		launch = roll_way*_roll_speed_now()
		seconds = 0.0
		roll_m -= rolled_m
		return {"at":from,"ended":false,"solid":false,"struck":met}
	var to: Vector3 = (ground.position as Vector3)+Vector3.UP*ROLL_LIFT_M
	var ends := _cap(from,to) or roll_s>=stops_s
	to = _capped(from,to)
	var wall := {}
	if not from.is_equal_approx(to): wall = space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,solid_mask))
	var stop: Vector3 = wall.position if not wall.is_empty() else to
	_meet(from,stop,creatures,met)
	path_m += from.distance_to(stop)
	rolled_m = reached
	at = stop
	var face: Vector3 = wall.normal if not wall.is_empty() else (ground.normal as Vector3)
	return {"at":stop,"ended":ends or not wall.is_empty(),"solid":not wall.is_empty(),"normal":face if ends or not wall.is_empty() else Vector3.ZERO,"struck":met}

## The creatures on the piece from `from` to `stop` it did not strike yet,
## added to `met` in the order met with the share each takes.
func _meet(from: Vector3, stop: Vector3, creatures: Callable, met: Array[Dictionary]) -> void:
	if not creatures.is_valid(): return
	for body: Node3D in creatures.call(from,stop):
		if body.get_instance_id() in struck: continue
		met.append({"body":body,"at":from.lerp(stop,MobProjectile.share_to(from,stop,body)),"share":pow(1.0-falloff,struck.size())})
		struck.append(body.get_instance_id())

## Whether the piece from `from` to `to` reaches its longest way.
func _cap(from: Vector3, to: Vector3) -> bool:
	return path_m+from.distance_to(to)>=range_m*MAX_PATH_SHARE

## `to`, cut back so its way stays within its longest.
func _capped(from: Vector3, to: Vector3) -> Vector3:
	var length := from.distance_to(to)
	var left := range_m*MAX_PATH_SHARE-path_m
	return from.lerp(to,clampf(left/length,0.0,1.0)) if length>0.0 and length>left else to

## How fast a roll slows (m/s²): to a stop after roll_m.
func _slowing() -> float:
	return roll_speed*roll_speed/(2.0*roll_m) if roll_m>0.0 else 0.0

func _roll_speed_now() -> float:
	return maxf(roll_speed-_slowing()*roll_s,0.0)

## How far `point` lies from its hand on the ground plane (m).
func _across(point: Vector3) -> float:
	return Vector2(point.x-hand.x,point.z-hand.z).length()
