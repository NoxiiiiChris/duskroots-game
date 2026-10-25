class_name BallisticPath
extends RefCounted
## A thrown thing's way under gravity (spells improvement plan, user
## 2026-10-21: real gravity, the launch solved so a flat arc meets the point
## aimed at, never a steep lob): the low root of the launch at a fixed speed,
## the farthest point it reaches along an aim, the point and the velocity at
## a time, and the arc cut into short straight pieces for a swept test. Pure
## and static (no node, no random draw), so a flight and its preview compute
## the same way from the same numbers (BallisticFlight).

## Below this a length, a speed or a gravity counts as none.
const EPSILON := 0.0001
## Halvings of the aim's line when the point aimed at lies beyond reach.
const REACH_HALVINGS := 20

## The launch velocity at `speed` from `from` whose low arc under `gravity`
## (m/s², downward) meets `aim`, or null when no arc at that speed reaches
## it. `fallback`: the way on the ground plane when the aim gives none (it
## lies right on `from`).
static func launch_velocity(from: Vector3, aim: Vector3, speed: float, gravity: float, fallback: Vector3) -> Variant:
	if speed<=EPSILON: return null
	var offset := aim-from
	var flat := Vector3(offset.x,0.0,offset.z)
	var across := flat.length()
	var rise := offset.y
	if offset.length()<=EPSILON: return ground_way(fallback)*speed
	if gravity<=EPSILON: return offset.normalized()*speed
	if across<=EPSILON:
		if rise<0.0: return Vector3.DOWN*speed
		return Vector3.UP*speed if speed*speed>=2.0*gravity*rise else null
	var speed_sq := speed*speed
	var room := speed_sq*speed_sq-gravity*(gravity*across*across+2.0*rise*speed_sq)
	if room<0.0: return null
	var angle := atan((speed_sq-sqrt(room))/(gravity*across))
	return flat/across*speed*cos(angle)+Vector3.UP*speed*sin(angle)

## The launch velocity at `angle` (radians over the ground plane) from `from`
## whose arc under `gravity` meets `aim`, its speed solved (a lifted arc is
## slower and higher; user 2026-10-24), or null when no arc at that angle
## meets it (the aim straight above or below, or above the angle's line).
static func launch_at(from: Vector3, aim: Vector3, angle: float, gravity: float) -> Variant:
	var offset := aim-from
	var flat := Vector3(offset.x,0.0,offset.z)
	var across := flat.length()
	if across<=EPSILON or gravity<=EPSILON: return null
	var lean := cos(angle)
	var room := 2.0*lean*lean*(across*tan(angle)-offset.y)
	if room<=EPSILON: return null
	var speed := sqrt(gravity*across*across/room)
	return flat/across*speed*lean+Vector3.UP*speed*sin(angle)

## The point aimed at, kept within `range_m` on the ground plane and within
## the reach of an arc at `speed` under `gravity`, along the aim's line from
## `from` (user 2026-10-21: beyond reach it is pulled in to the greatest reach
## along the aim).
static func reachable(from: Vector3, aim: Vector3, speed: float, gravity: float, range_m: float) -> Vector3:
	var offset := aim-from
	var across := Vector2(offset.x,offset.z).length()
	if across>range_m and across>EPSILON: offset *= range_m/across
	if launch_velocity(from,from+offset,speed,gravity,Vector3.FORWARD)!=null: return from+offset
	var near := 0.0
	var far := 1.0
	for halving in range(REACH_HALVINGS):
		var middle := (near+far)*0.5
		if launch_velocity(from,from+offset*middle,speed,gravity,Vector3.FORWARD)!=null: near = middle
		else: far = middle
	return from+offset*near

## Where an arc launched from `from` at `velocity` under `gravity` is after
## `seconds`.
static func at(from: Vector3, velocity: Vector3, gravity: float, seconds: float) -> Vector3:
	return from+velocity*seconds+Vector3.DOWN*(0.5*gravity*seconds*seconds)

## Its velocity after `seconds`.
static func velocity_at(velocity: Vector3, gravity: float, seconds: float) -> Vector3:
	return velocity+Vector3.DOWN*(gravity*seconds)

## The arc between `start_s` and `end_s` as points evenly spaced in time, so
## no straight piece between two of them is longer than `longest_m` (the
## first point at `start_s`, the last at `end_s`).
static func pieces(from: Vector3, velocity: Vector3, gravity: float, start_s: float, end_s: float, longest_m: float) -> PackedVector3Array:
	var fastest := maxf(velocity_at(velocity,gravity,start_s).length(),velocity_at(velocity,gravity,end_s).length())
	var count := maxi(1,ceili(fastest*maxf(end_s-start_s,0.0)/maxf(longest_m,EPSILON)))
	var points := PackedVector3Array()
	for index in range(count+1):
		points.append(at(from,velocity,gravity,lerpf(start_s,end_s,float(index)/count)))
	return points

## `direction` on the ground plane, a unit vector (FORWARD when it has none).
static func ground_way(direction: Vector3) -> Vector3:
	var flat := Vector3(direction.x,0.0,direction.z)
	return flat.normalized() if flat.length()>EPSILON else Vector3.FORWARD
