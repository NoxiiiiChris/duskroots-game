class_name BeastFlight
extends RefCounted
## The flight of a beast ult from its release to its end (ults,
## Documentation/plan/ults.md; user 2026-10-18): it roars where it formed
## (roar_s), rushes at its target (speed_mps, turning at most homing_deg a
## second toward the aim; level over the ground, its anchor fly_m over it,
## rising over what stands in its way: it looks AHEAD_STEPS steps ahead and
## slows where it could not climb over what it sees in time, so it never
## passes through a wall), bites when it reaches its target, its
## aim point or the end of its range (bite_s), bursts, and then bolts rise
## from the ground round the burst one after another (rise_count, the first
## rise_from_s after the burst, then every rise_every_s), on the spots of a
## sunflower pattern turned by the way it was let go.
##
## Pure simulation: no scene and no random draw. The run (LightningBeast)
## hands it each tick the aim, whether the head touches its target, and the
## ground under the head and at its steps ahead, and resolves the events it returns:
## {event: "roared"}, {event: "moved", from, to}, {event: "bite", at},
## {event: "burst", at}, {event: "rise", index, at}, {event: "done"}. Its state
## is plain values (position, heading, phase, ages, counts), so a run can be
## sent and rebuilt.

enum Phase {ROAR, RUSH, BITE, RISE, DONE}

## A run ends after this long whatever happens (s of the world's time).
const MAX_SECONDS := 12.0
## A point aimed at (no creature) counts as reached this close (m, level).
const ARRIVE_M := 0.6
## How fast its anchor rises over what stands in its way and sinks back (m/s).
const CLIMB_MPS := 14.0
const SINK_MPS := 6.0
## It looks for what stands in its way at AHEAD_STEPS points AHEAD_M apart
## along its heading.
const AHEAD_M := 2.5
const AHEAD_STEPS := 3
## What it still has to rise before it counts as over a thing (m).
const RISE_TOLERANCE_M := 0.01
## The rising bolts' sunflower pattern: the golden angle (radians).
const GOLDEN_ANGLE := 2.39996323
## The run lingers this long after its last rising bolt (s).
const LINGER_S := 0.6

var spec: SpellSpec
var position := Vector3.ZERO
var heading := Vector3.RIGHT
## The way it was let go (the rising bolts' pattern turns with it).
var launch_heading := Vector3.RIGHT
var phase := Phase.ROAR
var age := 0.0
var phase_age := 0.0
var flown := 0.0
var rises := 0
## Where it bit and where it burst (the ground there), whether it bit its
## target (touching it; not at the end of its range or at a point).
var bite_at := Vector3.ZERO
var burst_at := Vector3.ZERO
var bit_target := false

func _init(beast_spec: SpellSpec, from: Vector3, toward: Vector3) -> void:
	spec = beast_spec
	position = from
	heading = _level(toward)
	launch_heading = heading

## The ground spot of rising bolt `index` of `count` round `centre` within
## `radius` m, the pattern turned by `way` (level).
static func rise_spot(centre: Vector3, way: Vector3, index: int, count: int, radius: float) -> Vector3:
	var turned := _level(way).rotated(Vector3.UP,float(index)*GOLDEN_ANGLE)
	return centre+turned*radius*sqrt((float(index)+0.5)/float(maxi(count,1)))

## One tick of `delta` s: `aim` is where it hunts (the target's place, or the
## point aimed at when `aim_body` is false), `contact` whether the head
## touches its target now, `ground` the ground's height under the head and
## `ahead` at its steps ahead (AHEAD_M apart; NAN: none found). Returns the
## events of this tick.
func step(delta: float, aim: Vector3, aim_body: bool, contact: bool, ground: float, ahead: PackedFloat32Array) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase==Phase.DONE or not is_finite(delta) or delta<=0.0: return events
	age += delta
	phase_age += delta
	match phase:
		Phase.ROAR:
			if phase_age>=spec.value("roar_s"):
				_enter(Phase.RUSH)
				events.append({"event":"roared"})
		Phase.RUSH:
			_rush(delta,aim,aim_body,contact,ground,ahead,events)
		Phase.BITE:
			if phase_age>=spec.value("bite_s"):
				burst_at = bite_at
				_enter(Phase.RISE)
				events.append({"event":"burst","at":burst_at})
		Phase.RISE:
			var count := int(spec.value("rise_count"))
			while rises<count and phase_age>=spec.value("rise_from_s")+float(rises)*spec.value("rise_every_s"):
				events.append({"event":"rise","index":rises,"at":rise_spot(burst_at,launch_heading,rises,count,spec.value("burst_radius_m"))})
				rises += 1
			if rises>=count and phase_age>=spec.value("rise_from_s")+float(count-1)*spec.value("rise_every_s")+LINGER_S: _finish(events)
	if phase!=Phase.DONE and age>=MAX_SECONDS: _finish(events)
	return events

## The world time the run takes from its release to its end at most, for a
## run that hits nothing and flies its whole range (s).
func longest() -> float:
	return spec.value("roar_s")+spec.value("range_m")/maxf(spec.value("speed_mps"),0.001)+spec.value("bite_s")+spec.value("rise_from_s") \
		+spec.value("rise_every_s")*maxf(spec.value("rise_count")-1.0,0.0)+LINGER_S

func _rush(delta: float, aim: Vector3, aim_body: bool, contact: bool, ground: float, ahead: PackedFloat32Array, events: Array[Dictionary]) -> void:
	var to_aim := Vector3(aim.x-position.x,0.0,aim.z-position.z)
	if contact or (not aim_body and to_aim.length()<=ARRIVE_M) or flown>=spec.value("range_m"):
		# At its target it bites where the target stands; elsewhere on the
		# ground under its head.
		var floor_here := ground if not is_nan(ground) else position.y-spec.value("fly_m")
		bit_target = aim_body and contact
		_bite(aim if bit_target else Vector3(position.x,floor_here,position.z),events)
		return
	if to_aim.length_squared()>0.0001:
		var turn := heading.signed_angle_to(to_aim.normalized(),Vector3.UP)
		var most := deg_to_rad(spec.value("homing_deg"))*delta
		heading = heading.rotated(Vector3.UP,clampf(turn,-most,most)).normalized()
	var step := minf(_speed(ahead)*delta,spec.value("range_m")-flown)
	var from := position
	var next := position+heading*step
	var floor_y := ground if not is_nan(ground) else -INF
	for height: float in ahead:
		if not is_nan(height): floor_y = maxf(floor_y,height)
	if is_finite(floor_y):
		var goal := floor_y+spec.value("fly_m")
		next.y = move_toward(position.y,goal,(CLIMB_MPS if goal>position.y else SINK_MPS)*delta)
	position = next
	flown += step
	events.append({"event":"moved","from":from,"to":next})

## Its speed with the ground `ahead` (at its steps ahead): slowed where it
## could not climb over what stands there by the time it could get there
## (what a step sees may begin right past the step before it; at the first
## step it stops and rises first).
func _speed(ahead: PackedFloat32Array) -> float:
	var speed := spec.value("speed_mps")
	for index in range(ahead.size()):
		if is_nan(ahead[index]): continue
		var rise := ahead[index]+spec.value("fly_m")-position.y
		if rise>RISE_TOLERANCE_M: speed = minf(speed,CLIMB_MPS*AHEAD_M*float(index)/rise)
	return speed

func _bite(at: Vector3, events: Array[Dictionary]) -> void:
	bite_at = at
	_enter(Phase.BITE)
	events.append({"event":"bite","at":bite_at})

func _enter(next: Phase) -> void:
	phase = next
	phase_age = 0.0

func _finish(events: Array[Dictionary]) -> void:
	phase = Phase.DONE
	events.append({"event":"done"})

static func _level(way: Vector3) -> Vector3:
	var flat := Vector3(way.x,0.0,way.z)
	return flat.normalized() if flat.length_squared()>0.000001 else Vector3.RIGHT
