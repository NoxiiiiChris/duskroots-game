class_name FishMover
extends RefCounted
## A fish's movement against the walls without a node (fish-manager.md,
## package 3, point 3): what Creature.slide does for a fish, move_and_slide of a
## floating CharacterBody3D (layer 0, mask FishSwim.WALL_MASK, one sphere, the
## engine's defaults otherwise), on a body of its own in the physics server.
## Copied step by step, in the engine's float order, from this build's
## scene/3d/physics/character_body_3d.cpp (move_and_slide,
## _move_and_slide_floating, _set_collision_direction) and physics_body_3d.cpp
## (move_and_collide); tests/test_fish_mover.gd holds the two side by side.
##
## It owns its server body and shape: `release()` frees them (and the
## predelete does, should the mover be dropped without it).

## The engine's CharacterBody3D defaults a fish keeps: safe_margin (m),
## max_slides, wall_min_slide_angle (degrees).
const MARGIN := 0.001
const MAX_SLIDES := 6
const MIN_SLIDE_DEGREES := 15.0
## The engine's own constants: FLOOR_ANGLE_THRESHOLD (rad) added to the stop
## angle, CMP_EPSILON (m) added to the margin below which a stopped slide
## puts its step back.
const ANGLE_THRESHOLD := 0.01
const CMP_EPSILON := 0.00001
## A motion test reports this many collisions (MotionParameters' default).
const MAX_COLLISIONS := 1

## The stop angle and the step length the engine compares with: its real_t is
## a float, its constants doubles.
static var _stop_angle: float = _single(MIN_SLIDE_DEGREES*_single(PI/180.0))+ANGLE_THRESHOLD
static var _put_back_below: float = _single(MARGIN)+CMP_EPSILON

## Where the fish is and how fast it goes (m, m/s) after the last `slide`.
var position := Vector3.ZERO
var velocity := Vector3.ZERO

var _body := RID()
var _shape := RID()
var _params := PhysicsTestMotionParameters3D.new()
var _result := PhysicsTestMotionResult3D.new()
## The normal of the wall last touched (the node keeps it between slides).
var _wall_normal := Vector3.ZERO

## A mover for a fish of `radius` (m) in `space` (a World3D's space); null for a
## space that is not valid or a radius that is not positive.
static func create(space: RID, radius: float) -> FishMover:
	if not space.is_valid() or radius<=0.0: return null
	var mover := new()
	mover._shape = PhysicsServer3D.sphere_shape_create()
	PhysicsServer3D.shape_set_data(mover._shape,radius)
	mover._body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(mover._body,PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_add_shape(mover._body,mover._shape)
	PhysicsServer3D.body_set_collision_layer(mover._body,0)
	PhysicsServer3D.body_set_collision_mask(mover._body,FishSwim.WALL_MASK)
	PhysicsServer3D.body_set_space(mover._body,space)
	mover._params.margin = MARGIN
	mover._params.max_collisions = MAX_COLLISIONS
	mover._params.recovery_as_collision = true
	return mover

## Moves the fish from `from_place` by `from_velocity` (m/s) over `delta` (s),
## over the physics ticks `span` stands for (Creature.slide: a middle fish's
## tick goes as far as its ticks would have), and leaves its new place in
## `position` and its velocity in `velocity`. True when it touched a wall (as
## move_and_slide returns). A released mover stays where it is and touches
## nothing.
func slide(from_place: Vector3, from_velocity: Vector3, span: int, delta: float) -> bool:
	position = from_place
	velocity = from_velocity
	if not _body.is_valid(): return false
	if span==1: return _slide_floating(delta)
	velocity *= float(span)
	var collided := _slide_floating(delta)
	velocity /= float(span)
	return collided

## Frees its server body and shape; the mover moves nothing after.
func release() -> void:
	if _body.is_valid(): PhysicsServer3D.free_rid(_body)
	if _shape.is_valid(): PhysicsServer3D.free_rid(_shape)
	_body = RID()
	_shape = RID()

## CharacterBody3D::_move_and_slide_floating: slides along the wall it meets
## up to MAX_SLIDES times, a head-on one (within the stop angle) stops it.
## The velocity stays whatever the slides do to the motion.
func _slide_floating(delta: float) -> bool:
	var motion := velocity*delta
	var touched := false
	var first_slide := true
	for iteration in range(MAX_SLIDES):
		_params.from = Transform3D(Basis(),position)
		_params.motion = motion
		var collided := PhysicsServer3D.body_test_motion(_body,_params,_result)
		var travel := _result.get_travel()
		position += travel
		if collided:
			touched = true
			_take_wall_normal()
			var remainder := _result.get_remainder()
			if remainder.is_zero_approx():
				motion = Vector3.ZERO
				break
			if _single(acos(_wall_normal.dot(-velocity.normalized())))<_stop_angle:
				motion = Vector3.ZERO
				if travel.length()<_put_back_below: position -= travel
			elif first_slide:
				motion = remainder.slide(_wall_normal).normalized()*(motion.length()-travel.length())
			else:
				motion = remainder.slide(_wall_normal)
			if motion.dot(velocity)<=0.0: motion = Vector3.ZERO
		if not collided or motion.is_zero_approx(): break
		first_slide = false
	# move_and_slide adds the platform velocity when it touched nothing: zero for
	# a fish (no wall is a platform), which still turns a -0 component into +0.
	if not touched: velocity += Vector3.ZERO
	return touched

## CharacterBody3D::_set_collision_direction in floating mode: every collision
## is a wall, the deepest one (the last of equal depth) gives the normal.
func _take_wall_normal() -> void:
	var deepest := -1.0
	for index in range(_result.get_collision_count()-1,-1,-1):
		var depth := _result.get_collision_depth(index)
		if depth>deepest:
			deepest = depth
			_wall_normal = _result.get_collision_normal(index)

## `value` rounded to the engine's float (its real_t).
static func _single(value: float) -> float:
	return Vector3(value,0.0,0.0).x

func _notification(what: int) -> void:
	if what!=NOTIFICATION_PREDELETE: return
	# Written out: in a RefCounted's predelete the script calls none of its own methods.
	if _body.is_valid(): PhysicsServer3D.free_rid(_body)
	if _shape.is_valid(): PhysicsServer3D.free_rid(_shape)
