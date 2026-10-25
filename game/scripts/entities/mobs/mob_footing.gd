class_name MobFooting
extends RefCounted
## Where a mob can stand (user decision 2026-09-28): mobs walk on terrain and
## on structure plates and floors like the player. Mob bodies do not collide
## with walkable ground; they snap onto it. Cliffs and solid pieces block them
## by collision (PhysicsLayers.MOB_MASK); a plate edge too tall to climb and
## too low to pass under blocks them through `guard`. Pure queries on a
## physics space, so the same rules run on a server.

## Highest rise a mob steps or hops up: just below a terrain cliff, so plates
## climb exactly like terrain steps.
const CLIMB := (TerrainContourMesher.CLIFF_LEVELS-0.5)*TerrainEdits.STEP_METRES
## Free height a mob needs to walk under a plate: the tallest mob body (the
## large slime, SlimeMotion.BODY_HEIGHT x its SlimeBrain.SIZES scale, 0.97 m).
const HEADROOM := 1.0
## The headroom probe starts this far above the feet (ground snap tolerance).
const FOOT := 0.05
## Lowest point probed, the same range as GeneratedWorld.terrain_ray.
const RAY_FLOOR := -50.0
const MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
## Moves shorter than this (squared metres) are not guarded.
const MIN_MOTION := 0.000001
## A gap narrower than the body is walked over like solid ground (the
## player's rule since 2026-10-23, every mob's since 2026-10-25): the ground
## under the body's middle lies more than BRIDGE_DEPTH (m) below its level,
## yet rims stand at that level on both sides of it along x or along z, read
## at BRIDGE_REACH of the body's radius out from its middle.
const BRIDGE_DEPTH := 0.05
const BRIDGE_REACH := 0.95

## The ground a mob standing at height `from_y` reaches at (x, z):
## {"position": Vector3} to stand on, {"blocked": true} when a structure fills
## the way (too tall to climb, too low to pass under), {} when there is none.
static func probe(space: PhysicsDirectSpaceState3D, x: float, z: float, from_y: float, exclude: Array[RID] = []) -> Dictionary:
	# Nothing between feet and head: the mob keeps to its own level, so it
	# walks under a plate instead of up onto it.
	var head := _ray(space,Vector3(x,from_y+FOOT,z),Vector3(x,from_y+HEADROOM,z),exclude)
	var top := from_y+(CLIMB if not head.is_empty() else HEADROOM)
	var down := _ray(space,Vector3(x,top,z),Vector3(x,RAY_FLOOR,z),exclude)
	if down.is_empty(): return {}
	# A ray that starts inside a structure reports a zero normal.
	if down.normal==Vector3.ZERO: return {"blocked":true}
	return {"position":down.position}

## Whether a body of `radius` standing at `level` over (x, z) stands over a
## gap narrower than itself (the rims on both sides of it along x or z are at
## its level): it is held there. `ground` is the mob's probe (x, z, from_y).
static func bridged(ground: Callable, x: float, z: float, level: float, radius: float) -> bool:
	if not ground.is_valid(): return false
	var reach := radius*BRIDGE_REACH
	for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
		var held := true
		for side: float in [1.0,-1.0]:
			var rim: Dictionary = ground.call(x+axis.x*reach*side,z+axis.y*reach*side,level)
			if not rim.has("position") or float(rim.position.y)<level-BRIDGE_DEPTH:
				held = false
				break
		if held: return true
	return false

## Undoes the part of a horizontal move from `before` that took the body's
## leading edge (`radius` ahead) into a structure it can neither climb nor
## pass under; slides along such an edge axis by axis. `ground` is the mob's
## probe (x, z, from_y). Returns the horizontal motion that was kept.
static func guard(body: Node3D, before: Vector3, radius: float, ground: Callable) -> Vector3:
	var moved := body.global_position-before
	moved.y = 0.0
	if moved.length_squared()<=MIN_MOTION or not ground.is_valid(): return moved
	for option: Vector3 in [moved,Vector3(moved.x,0,0),Vector3(0,0,moved.z)]:
		if option.length_squared()<=MIN_MOTION: continue
		var edge := before+option+option.normalized()*radius
		if not (ground.call(edge.x,edge.z,before.y) as Dictionary).has("blocked"):
			body.global_position = Vector3(before.x+option.x,body.global_position.y,before.z+option.z)
			return option
	body.global_position = Vector3(before.x,body.global_position.y,before.z)
	return Vector3.ZERO

static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,MASK,exclude)
	query.hit_from_inside = true
	return space.intersect_ray(query)
