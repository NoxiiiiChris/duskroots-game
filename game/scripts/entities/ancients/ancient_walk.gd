class_name AncientWalk
extends RefCounted
## How an Ancient walks (AncientActor's gaits: library.json runtime.gaits, a
## start out of the stance, the loop, a stop after a foot strike; user
## 2026-10-01): it faces the way in quarter turns, starts its gait with its
## strides fitted to the distance, and the body moves only when the pose
## changes, by the distance its planted foot travels in that pose (travel_m),
## so the feet never slide. Plain data stepped by the actor's clock: the actor
## starts its clips, this tells it which and how far its body goes.

## Walk phases: turning toward the way, the gait's start, its loop, its stop.
enum Phase {NONE, TURN, START, LOOP, STOP}
## Distance (m) at which a walk point counts as reached.
const ARRIVE_M := 0.02
## A walk shorter than this (m) is no step: the Ancient stays.
const MIN_WALK_M := 0.15
## A walk fits its strides to the distance: every stride may stretch by at
## most this factor before another half cycle is added, and shrink to no less
## than MIN_STRIDE before a gait with a shorter start and stop is taken (the
## feet slide by what the stride differs from 1).
const MAX_STRIDE_STRETCH := 1.3
const MIN_STRIDE := 0.75
## Shortest pose time the pace of a pose divides by (s).
const MIN_POSE_S := 0.001

var phase := Phase.NONE
var path: Array[Vector3] = []
## The clip it plays once the walk is over.
var after := ""
var gait_name := ""
var gait: Dictionary = {}
var loop_left := 0
var stride := 1.0
## Where its body went in the last pose (its feet's heading).
var heading := Vector3.ZERO
var _actor: AncientActor

func _init(owner: AncientActor) -> void:
	_actor = owner

func walking() -> bool:
	return phase!=Phase.NONE

## Ends a walk where it is (without `arrived`).
func halt() -> void:
	phase = Phase.NONE
	path.clear()
	stand()

## Walks the points, then plays `then` (the idle clip when it names none),
## in the gait `with_gait` (runtime.gaits, "": the default one).
func begin(points: Array, then: String, with_gait: String) -> void:
	path.clear()
	for point: Vector3 in points: path.append(point)
	after = then if _actor.data.timing_ms.has(then) else str(_actor.runtime.idle_clip)
	gait_name = with_gait if _actor.runtime.gaits.has(with_gait) else str(_actor.runtime.default_gait)
	set_out()

## Faces the way (quarter turns while it is two or more octants off), then
## starts the gait with its strides fitted to the distance.
func set_out() -> void:
	var to := path[0]-_actor.global_position
	to.y = 0.0
	var wanted := OctantFacing.from_world(to,_actor.facing) if to.length()>ARRIVE_M else _actor.facing
	var count := OctantFacing.DIRECTIONS.size()
	var off := posmod(OctantFacing.DIRECTIONS.find(wanted)-OctantFacing.DIRECTIONS.find(_actor.facing)+count/2,count)-count/2
	# The widest turn clip that does not turn past the way.
	var turn := ""
	for candidate: String in _actor.runtime.turns:
		var steps := int(_actor.runtime.turns[candidate])
		if absi(off)>=absi(steps) and signi(off)==signi(steps) and (turn.is_empty() or absi(steps)>absi(int(_actor.runtime.turns[turn]))): turn = candidate
	if not turn.is_empty():
		phase = Phase.TURN
		_actor.start_clip(turn)
		return
	_actor.facing = wanted
	var needed := _way_travel()
	if needed<MIN_WALK_M or not _fit_gait(needed):
		arrive()
		return
	if gait.has("start"):
		phase = Phase.START
		_actor.start_clip(str(gait.start))
	else: enter_loop()

## Picks the gait for a way of `needed` stride metres and fits its strides:
## the wanted gait, or for a way too short for its start and stop the gait
## whose start and stop are shortest. False when no gait travels.
func _fit_gait(needed: float) -> bool:
	var gaits: Dictionary = _actor.runtime.gaits
	var names: Array = gaits.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _edges_travel(gaits[a])<_edges_travel(gaits[b]))
	names.push_front(gait_name)
	var fitted := false
	for name: String in names:
		var candidate: Dictionary = gaits[name]
		var half := _clip_travel(str(candidate.loop))*0.5
		if half<=0.0: continue
		var edges := _edges_travel(candidate)
		var halves := maxi(0 if edges>0.0 else 1,floori((needed-edges)/half))
		if needed/(edges+half*halves)>MAX_STRIDE_STRETCH: halves += 1
		var fit := needed/(edges+half*halves)
		# The first gait that fits; else the one that shrinks least.
		if fitted and fit<=stride: continue
		fitted = true
		gait = candidate
		stride = fit
		loop_left = halves*int(_actor.data.timing_ms[str(candidate.loop)].size()*0.5)
		if fit>=MIN_STRIDE: break
	return fitted

## Stride metres of a gait's start and stop together.
func _edges_travel(of_gait: Dictionary) -> float:
	var stops: Array = of_gait.get("stops",[])
	return _clip_travel(str(of_gait.get("start","")))+(_clip_travel(str(stops[0])) if not stops.is_empty() else 0.0)

func enter_loop() -> void:
	if loop_left<=0:
		leave_loop()
		return
	phase = Phase.LOOP
	_actor.start_clip(str(gait.loop),true)

## A pose of the loop is over: false while the loop goes on, true when its
## last half cycle is done and it left the loop (leave_loop).
func loop_pose_done() -> bool:
	loop_left -= 1
	if loop_left>0: return false
	leave_loop()
	return true

## Out of the loop after its last half cycle: the stop that begins on the
## strike the loop would show next, else the walk ends there.
func leave_loop() -> void:
	var loop := str(gait.loop)
	var data := _actor.data
	var next: int = (_actor.pose+1)%data.timing_ms[loop].size() if _actor.clip==loop else 0
	var strike := str(data.frame_semantics[loop][next])
	for stop: String in gait.get("stops",[]):
		if str(data.frame_semantics[stop][0])==strike:
			phase = Phase.STOP
			_actor.start_clip(stop,true)
			return
	arrive()

func arrive() -> void:
	if not path.is_empty():
		var goal := path[path.size()-1]
		_actor.global_position = Vector3(goal.x,_actor.global_position.y,goal.z)
		path.clear()
	phase = Phase.NONE
	stand()
	_actor.start_clip(after)
	# Deferred: a walk too short to take ends inside walk_path, before the
	# caller awaits the signal.
	_actor.arrived.emit.call_deferred()

## Whether something solid stands in the way of `step`; the walk then ends
## where the Ancient stands, through the gait's stop.
func _blocked(step: Vector3) -> bool:
	if step.is_zero_approx() or not _actor.test_move(_actor.global_transform,step): return false
	path.assign([_actor.global_position])
	# In place up to the next foot strike, where the stop begins.
	var half := maxi(1,int(_actor.data.timing_ms[_actor.clip].size()*0.5))
	loop_left = half-_actor.pose%half if phase==Phase.LOOP else 0
	stand()
	_actor.blocked.emit.call_deferred(_actor.global_position)
	return true

func stand() -> void:
	_actor.velocity = Vector3.ZERO
	heading = Vector3.ZERO

## Moves the body `metres` of stride along the way; the facing follows it.
func travel(metres: float) -> void:
	var left := metres*stride
	var before := _actor.global_position
	while left>0.0 and not path.is_empty():
		var to := path[0]-_actor.global_position
		to.y = 0.0
		if to.length()>ARRIVE_M: _actor.facing = OctantFacing.from_world(to,_actor.facing)
		var reach := left*_gain_of(_actor.facing)
		if to.length()<=reach+ARRIVE_M:
			if _blocked(to): return
			_actor.global_position = Vector3(path[0].x,_actor.global_position.y,path[0].z)
			left -= to.length()/_gain_of(_actor.facing)
			# The last point is kept for the arrival.
			if path.size()>1: path.pop_front()
			else: left = 0.0
		else:
			var step := to.normalized()*reach
			if _blocked(step): return
			_actor.global_position += step
			left = 0.0
	heading = _actor.global_position-before
	heading.y = 0.0
	# The pace of this pose, for what reads an actor's speed (cover particles).
	_actor.velocity = heading/maxf(float(_actor.data.timing_ms[_actor.clip][_actor.pose])/1000.0,MIN_POSE_S)

## A played clip that carries the body (runtime.travel_clips: a leap) moves
## it `metres` the way it faces; something solid in the way keeps it there.
func carry(metres: float) -> void:
	var step := _actor.ground_offset(0.0,metres)
	if step.is_zero_approx() or _actor.test_move(_actor.global_transform,step): return
	_actor.global_position += step
	# The way it lands along (its limbs' footfalls).
	heading = step

## Stride metres the way to the last point needs.
func _way_travel() -> float:
	var needed := 0.0
	var from := _actor.global_position
	var way := _actor.facing
	for point: Vector3 in path:
		var to := point-from
		to.y = 0.0
		way = OctantFacing.from_world(to,way)
		needed += to.length()/_gain_of(way)
		from = point
	return needed

func _clip_travel(clip_name: String) -> float:
	return GaitMotion.clip_travel(_actor.data,clip_name)

func _gain_of(direction: String) -> float:
	return _actor.gain_of(direction)
