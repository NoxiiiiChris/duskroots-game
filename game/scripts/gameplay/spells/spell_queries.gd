class_name SpellQueries
extends RefCounted
## Scene queries shared by spell gameplay and its predicted impact. The
## optional caster supplies its ground reference and creature exemptions.

## What is solid to a discharge, and supports a ground mark (SpellSprites).
const SOLID_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES

var _world: World3D
var _caster: Node3D
var _tree: SceneTree

func _init(world: World3D, caster: Node3D = null) -> void:
	_world = world
	_caster = caster
	_tree = caster.get_tree() if is_instance_valid(caster) and caster.is_inside_tree() else Engine.get_main_loop() as SceneTree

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

## The level bolt's first stop: its own solid mask, then the same swept
## creature selection and centre projection used in the bolt's flight (MobProjectile).
func bolt_end(from: Vector3, heading: Vector3, spec: SpellSpec) -> Vector3:
	var flat := Vector3(heading.x,0.0,heading.z).normalized()
	var to := from+flat*spec.value("range_m")
	var hit := first_hit(from,to,MobProjectile.SOLID_MASK,[])
	var stop: Vector3 = hit.position if not hit.is_empty() else to
	var caster: Node3D = _caster if is_instance_valid(_caster) else null
	# The live bolt sweeps one speed-sized physics step at a time. Sweeping
	# the whole range at once would project a creature to its centre even
	# when the live bolt breaks earlier, within its hit reach of that centre.
	var seconds := 1.0/float(Engine.physics_ticks_per_second)
	var step := spec.value("speed_mps")*seconds
	var reach := from.distance_to(stop)
	var flown := 0.0
	var age := 0.0
	var before := from
	while flown<reach:
		age += seconds
		flown = minf(flown+step,reach)
		var next := from+flat*flown
		var body := MobProjectile.first_creature_in(_tree,caster,before,next,spec.value("hit_reach_m"),spec.value("hit_height_m"))
		if body!=null: return before.lerp(next,MobProjectile.share_to(before,next,body))
		if age>=MobProjectile.MAX_SECONDS: return next
		before = next
	return stop

## The caster's ground reference for the sloping line (rays alone use the
## ground below the hand; no nearby ground keeps the usual hand lift).
func hand_lift(from: Vector3, above: float, below: float) -> float:
	if is_instance_valid(_caster): return from.y-_caster.global_position.y
	var ground := ground_under(from,above,below)
	return from.y-ground if is_finite(ground) else PlayerCast.HAND_M
