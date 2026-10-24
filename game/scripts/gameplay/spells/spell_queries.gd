class_name SpellQueries
extends RefCounted
## Scene queries shared by spell gameplay and its predicted impact. The
## optional caster supplies its ground reference.

## What is solid to a discharge, and supports a ground mark (SpellSprites).
const SOLID_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES

var _world: World3D
var _caster: Node3D

func _init(world: World3D, caster: Node3D = null) -> void:
	_world = world
	_caster = caster

## The first solid point along the strike, or null without a hit.
func first_solid(from: Vector3, to: Vector3) -> Variant:
	var hit := first_hit(from,to,SOLID_MASK,[])
	return hit.position if not hit.is_empty() else null

## The first physics body along a ray; areas never stop a spell.
func first_hit(from: Vector3, to: Vector3, mask: int, exclude: Array[RID]) -> Dictionary:
	if _world==null or not from.is_finite() or not to.is_finite() or from.is_equal_approx(to): return {}
	return _world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,mask,exclude))

## The supporting ground's height in this vertical span (m), NAN over a gap.
func ground_under(at: Vector3, above: float, below: float) -> float:
	var hit := first_hit(at+Vector3.UP*above,at-Vector3.UP*below,SOLID_MASK,[])
	return float((hit.position as Vector3).y) if not hit.is_empty() else NAN

## A bolt's way under gravity without a projectile (BallisticFlight.trace:
## the very steps, pieces and solid mask of its flight): {"end", "solid",
## "points"}, from `from` toward `aim` in `element` (its speed, gravity,
## hops and roll; over an edge its flat arc would graze the lowest arc that
## clears, BallisticFlight.cleared), `heading` its way when the aim gives none. Creatures never
## end it (it pierces them), so it ends where the bolt breaks in this scene.
func bolt_way(from: Vector3, aim: Vector3, heading: Vector3, spec: SpellSpec, element: String) -> Dictionary:
	var space := _world.direct_space_state if _world!=null else null
	var tick := 1.0/float(Engine.physics_ticks_per_second)
	var flight := BallisticFlight.cleared(space,tick,MobProjectile.SOLID_MASK,from,aim,spec.for_element("speed_mps",element),spec.for_element("gravity_mps2",element),
		spec.value("range_m"),spec.value("pierce_falloff"),heading,int(spec.for_element("bounces",element)),spec.for_element("roll_m",element))
	return flight.trace(space,tick,MobProjectile.SOLID_MASK)

## The caster's ground reference for the sloping line (rays alone use the
## ground below the hand; no nearby ground keeps the usual hand lift).
func hand_lift(from: Vector3, above: float, below: float) -> float:
	if is_instance_valid(_caster): return from.y-_caster.global_position.y
	var ground := ground_under(from,above,below)
	return from.y-ground if is_finite(ground) else PlayerCast.HAND_M
