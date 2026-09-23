class_name CurvePresentationSystem
extends RefCounted
## Bounded local presentation profile. No world identity, physics or save owner.
## Diagnostic consumer only; near interactions remain inside the flat region.

var _strength := NAN
var _flat_radius := NAN
var _radius_limit := NAN
var _max_drop := NAN

static func subtle_default() -> CurvePresentationSystem:
	# User direction: gently recede around the view, never imply a small planet.
	# These are local presentation bounds, not procedural world extents.
	return create(0.0006,8,64,1.5)

static func number(value: Variant, minimum: float, maximum: float) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) and value>=minimum and value<=maximum

static func create(strength: Variant, flat_radius: Variant, radius_limit: Variant, max_drop: Variant) -> CurvePresentationSystem:
	if not number(strength,0,0.1) or not number(flat_radius,5,32) or not number(radius_limit,5,128) or not number(max_drop,0,32): return null
	if radius_limit<=flat_radius: return null
	var result := CurvePresentationSystem.new()
	result._strength = strength
	result._flat_radius = flat_radius
	result._radius_limit = radius_limit
	result._max_drop = max_drop
	return result

func valid() -> bool:
	return number(_strength,0,0.1) and number(_flat_radius,5,32) and number(_radius_limit,5,128) and number(_max_drop,0,32) and _radius_limit>_flat_radius

func as_data() -> Dictionary:
	return {"strength":_strength,"flat_radius":_flat_radius,"radius_limit":_radius_limit,"max_drop":_max_drop} if valid() else {}

func copy() -> CurvePresentationSystem:
	return create(_strength,_flat_radius,_radius_limit,_max_drop) if valid() else null

func local_pair(point: Vector3, focus: Vector3) -> bool:
	return valid() and point.is_finite() and focus.is_finite() and point.length()<=8192 and focus.length()<=8192

func drop(point: Vector3, focus: Vector3) -> float:
	if not local_pair(point,focus): return NAN
	var distance := Vector2(point.x-focus.x,point.z-focus.z).length()
	var bend := maxf(0,minf(distance,_radius_limit)-_flat_radius)
	return minf(_max_drop,_strength*bend*bend)

func project_point(point: Vector3, focus: Vector3) -> Vector3:
	var displacement := drop(point,focus)
	var result := point-Vector3.UP*displacement
	return result if is_finite(displacement) and local_pair(result,focus) else Vector3(INF,INF,INF)

func unproject_point(point: Vector3, focus: Vector3) -> Vector3:
	var displacement := drop(point,focus)
	var result := point+Vector3.UP*displacement
	return result if is_finite(displacement) and local_pair(result,focus) else Vector3(INF,INF,INF)

func project_normal(point: Vector3, normal: Vector3, focus: Vector3) -> Vector3:
	if not local_pair(point,focus) or not normal.is_finite() or not is_equal_approx(normal.length_squared(),1.0): return Vector3(INF,INF,INF)
	var offset := Vector2(point.x-focus.x,point.z-focus.z)
	var distance := offset.length()
	var bend := maxf(0,distance-_flat_radius)
	var gradient := Vector2.ZERO
	# The flat/capped regions are horizontal; at a hard cap use the outer normal.
	if distance>_flat_radius and distance<_radius_limit and _strength*bend*bend<_max_drop:
		gradient = offset*(2*_strength*bend/distance)
	return Vector3(normal.x+gradient.x*normal.y,normal.y,normal.z+gradient.y*normal.y).normalized()
