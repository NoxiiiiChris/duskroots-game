class_name FishLeap
extends RefCounted
## A jumper's leap (fish F2, user 2026-10-24/25; its mind decides when,
## FishBrain): the jump clip's takeoff pose brings it to the surface, it
## flies a ballistic arc under the world's gravity with its belly
## FishSwim.JUMP_LENGTHS body lengths over the surface at the top, on at its
## jump clip's pace, and dives back in with the entry pose. User 2026-10-29
## (fixes): it leaps only with water to swim in under its whole way and no
## body within its reach of that way; each tick in the air moves at the
## tick's mean speed (the arc's top holds whatever the tick); in the air as
## in the water it closes on no body past its edge; where the water is gone
## under it in flight it never dives into the air: it falls to the ground
## and lies there, stranded. Its phase is its swim's `jump`.

## Its way is read for water this often (m): finer than a terrain column's
## corner a diagonal leap cuts, or a stream bed's edge inside a column.
const ARC_STEP_M := 0.05

const PlayerScript := preload("res://scripts/gameplay/player.gd")

## Its fish, and its swim read through it (never held: a swim holds its
## leap, and two RefCounted holding each other are never freed; Codex
## 2026-10-29).
var fish: FishBody
var swim: FishSwim:
	get: return fish.swim
var _ms := 0.0
var _vy := 0.0

func _init(owner: FishBody) -> void:
	fish = owner

## Whether it may leap now: a jumper, swimming near the surface, with water
## that takes it where it comes down and its snout where its leap ends,
## water under the whole way between and no body within its reach of it.
func can_jump() -> bool:
	if not swim.jumper() or swim.jump!=FishSwim.Jump.NONE or swim.aground or fish.wanted_mode==FishSwim.REST: return false
	var at := fish.global_position
	var water := swim.column(at)
	if is_nan(water.x) or water.x-at.y>swim.length(): return false
	var ahead := swim.forward()
	var entry_s := float(fish.data.timing_ms[FishSwim.JUMP_CLIP][int(swim.table.jump.entry)])/1000.0
	var end := at+ahead*(travel()+swim.length()*0.5)
	return _clear_way(at,end) and swim.takes(at+ahead*(travel()-swim.pace_of(FishSwim.JUMP_CLIP)*entry_s)) and swim.takes(end) and _water_under(at,end)

## How far a whole leap carries it on the ground plane (m): the takeoff, the
## arc and the entry at its jump clip's pace, and a tick more for each.
func travel() -> float:
	var timing: Array = fish.data.timing_ms[FishSwim.JUMP_CLIP]
	var seconds := (float(timing[int(swim.table.jump.takeoff)])+float(timing[int(swim.table.jump.entry)]))/1000.0+air_seconds()
	return swim.pace_of(FishSwim.JUMP_CLIP)*(seconds+float(FishSwim.JUMP_TICK_RESERVE)/Engine.physics_ticks_per_second)

## Leaps (false when it may not, can_jump).
func start() -> bool:
	if not can_jump(): return false
	swim.loops.halt()
	swim.jump = FishSwim.Jump.TAKEOFF
	_ms = 0.0
	fish.show_pose(FishSwim.JUMP_CLIP,int(swim.table.jump.takeoff))
	return true

## The upward speed (m/s) its leap leaves the surface with, and its time in
## the air (s): its belly JUMP_LENGTHS body lengths over the surface at the top.
func leave_speed() -> float:
	return sqrt(2.0*PlayerScript.GRAVITY*(swim.length()*FishSwim.JUMP_LENGTHS+swim.belly()))

func air_seconds() -> float:
	return 2.0*leave_speed()/PlayerScript.GRAVITY

## A step of its leap in `water` (the column under it, FishSwim._here).
func step(delta: float, water: Vector2) -> void:
	var at := fish.global_position
	var poses: Dictionary = swim.table.jump
	var timing: Array = fish.data.timing_ms[FishSwim.JUMP_CLIP]
	var gravity: float = PlayerScript.GRAVITY
	_ms += delta*1000.0
	var glide := swim.forward()*swim.pace_of(FishSwim.JUMP_CLIP)
	# The tick's rise or fall: in the air its mean speed over the tick.
	var move_vy := 0.0
	match swim.jump:
		FishSwim.Jump.TAKEOFF:
			# Up to the surface within the takeoff pose, then out of the water.
			var surface := water.x if not is_nan(water.x) else at.y
			var left_ms := maxf(float(timing[int(poses.takeoff)])-_ms,delta*1000.0)
			_vy = (surface-at.y)/(left_ms/1000.0)
			move_vy = _vy
			if _ms>=float(timing[int(poses.takeoff)]):
				swim.jump = FishSwim.Jump.AIR
				move_vy = leave_speed()-gravity*delta*0.5
				_vy = leave_speed()-gravity*delta
				swim.left_water.emit(Vector3(at.x,surface,at.z))
		FishSwim.Jump.AIR:
			move_vy = _vy-gravity*delta*0.5
			_vy -= gravity*delta
			# The rise held, the top for its own pose round the apex, the fall held.
			var apex_vy: float = gravity*float(timing[int(poses.apex)])*0.5/1000.0
			var pose := int(poses.rise_hold) if _vy>apex_vy else (int(poses.apex) if _vy>=-apex_vy else int(poses.fall_hold))
			fish.show_pose(FishSwim.JUMP_CLIP,pose)
			if _vy<0.0 and not is_nan(water.x) and at.y<=water.x:
				swim.jump = FishSwim.Jump.ENTRY
				_ms = 0.0
				fish.show_pose(FishSwim.JUMP_CLIP,int(poses.entry))
				swim.entered_water.emit(Vector3(at.x,water.x,at.z))
			elif _vy<0.0 and is_nan(water.x) and _lands(at,move_vy*delta): return
		FishSwim.Jump.ENTRY:
			# Back under, its dive slowed to its rise rate; then it swims on.
			_vy = maxf(_vy,-swim.pace_of(FishSwim.SWIM)*FishSwim.RISE_SHARE)
			if _ms>=float(timing[int(poses.entry)]):
				swim.jump = FishSwim.Jump.NONE
				_vy = 0.0
			move_vy = _vy
	# It closes on no body past its edge; in the water (rising to the surface,
	# diving back in) its snout keeps to it.
	var flat := swim._hold_off(Vector2(glide.x,glide.z),swim._evade(at,water).fronts)
	if swim.jump!=FishSwim.Jump.AIR: flat = swim._keep_in(at,flat,delta)
	fish.velocity = Vector3(flat.x,move_vy,flat.y)
	fish.slide()
	if swim.jump==FishSwim.Jump.ENTRY: swim._clear_bed()

## Over ground the water left in its flight: it falls until its belly is on
## the ground (`drop` this tick, m) and lies there, its leap over (its next
## step finds it aground). Returns whether it came down.
func _lands(at: Vector3, drop: float) -> bool:
	var ground := swim._bed_at(at,at.y+swim.back())
	if is_nan(ground) or at.y+drop-swim.belly()>ground: return false
	swim.jump = FishSwim.Jump.NONE
	_vy = 0.0
	fish.velocity = Vector3.ZERO
	fish.global_position.y = ground+swim.belly()
	return true

## Water under its way from `from` to `to`, read each ARC_STEP_M: a
## surface over a bed below it (no dry ground between, no lava).
func _water_under(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(Vector2(to.x-from.x,to.z-from.z).length()/ARC_STEP_M)
	for index in range(1,steps):
		var water := swim.column(from.lerp(to,float(index)/float(steps)))
		if is_nan(water.x) or water.x<=water.y: return false
	return true

## No body seen within its reach (its length past the body's edge) of its
## way from `from` to `to`: the player and ActorContact's bodies.
func _clear_way(from: Vector3, to: Vector3) -> bool:
	var bodies: Array = FishSwim._actors(fish.node.get_tree()).duplicate() if fish.node.is_inside_tree() else []
	bodies.append(fish.player)
	var start := Vector2(from.x,from.z)
	var end := Vector2(to.x,to.z)
	for other: Variant in bodies:
		if not is_instance_valid(other): continue
		var near := other as Node3D
		if near==null or near==fish.node or not near.is_visible_in_tree(): continue
		var radius: float = PlayerScript.BODY_RADIUS if near==fish.player else float(near.get_meta(ActorContact.RADIUS_META,0.0))
		var place := Vector2(near.global_position.x,near.global_position.z)
		if place.distance_to(Geometry2D.get_closest_point_to_segment(place,start,end))<=swim.length()+radius: return false
	return true
