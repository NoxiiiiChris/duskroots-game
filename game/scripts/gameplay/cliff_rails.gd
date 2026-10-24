class_name CliffRails
extends RefCounted
## The rail above a cliff wall holds a body only from the cliff's low side
## (user 2026-10-01: the player drops from every cliff, gorge and crater
## edge; nothing climbs a cliff wall without a way up). The terrain keeps the
## rails as bodies on PhysicsLayers.CLIFF_RAILS, one per side its cliffs drop
## toward (SIDES; TerrainPresenter.attach_sides), so a rail's body tells
## which side of it lies below. Mobs collide with the rails from both sides
## and so never walk off a cliff; a shove takes them out of a mob's way
## (ActorContact). The player's body does not collide with them: `hold` takes
## the part of its motion that would carry it into a rail from below.
## GodotPhysics has no one-way wall for this: a face without backface
## collision still stops a walking body that comes from behind (the motion
## cast is two-sided, only the contacts are not).
## Pure queries on a physics space, so the same runs on a host.

## The sides a cliff can drop toward (ground plane); a rail belongs to the
## one nearest its wall's low side (side_of).
const SIDES: Array[Vector3] = [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]
## A rail body's side (one of SIDES).
const SIDE_META := "low_side"
## The mesher sorts a cell's rails into SETS face lists: one per side, then
## at CLOSED the rails over a drop into deep water; they join deep water's
## lids (PhysicsLayers.DEEP_WATER): they hold every mob from both sides, the
## player drops into the water and swims (user 2026-10-23).
const CLOSED := 4
const SETS := 5
## Rail bodies read per step (the sides of the chunks round the body) and
## contacts read per body (a rail is a run of short faces).
const MAX_BODIES := 8
const MAX_CONTACTS := 16
## A contact whose normal lies flatter than this (its length on the ground
## plane) is a rail's top edge met from above: it holds nothing.
const MIN_LEVEL := 0.5
## Slower than this into a rail (m/s) the body is not moving into it.
const MIN_INTO := 0.001

## Index into SIDES of a wall whose low side lies along `normal` (x, z).
static func side_of(normal: Vector2) -> int:
	if absf(normal.x)>=absf(normal.y): return 0 if normal.x>=0.0 else 1
	return 2 if normal.y>=0.0 else 3

## The velocity `body` keeps this step out of `velocity`: where its shape
## would end in a rail on whose low side it stands, the motion into that
## rail is taken, so the body slides along it; in a corner it cannot slide
## out of, it stays. A body on a rail's high side passes, and so does one
## that has come through from above. The fall and the jump are never
## touched.
static func hold(body: CollisionObject3D, velocity: Vector3, delta: float) -> Vector3:
	var normals := _holding(body,velocity*delta)
	var kept := velocity
	for normal: Vector3 in normals:
		var into := kept.dot(normal)
		if into<-MIN_INTO: kept -= normal*into
	for normal: Vector3 in normals:
		if kept.dot(normal)<-MIN_INTO: return Vector3(0.0,velocity.y,0.0)
	return kept

## True when a rail holds `body` against `motion` (m).
static func blocks(body: CollisionObject3D, motion: Vector3) -> bool:
	for normal: Vector3 in _holding(body,motion):
		if motion.dot(normal)<0.0: return true
	return false

## The rails that hold `body` where `motion` (m) would take its shape: the
## direction out of each on the ground plane, toward the body. A rail holds
## the body when the contact lies on its low side.
static func _holding(body: CollisionObject3D, motion: Vector3) -> Array[Vector3]:
	var normals: Array[Vector3] = []
	var owners := body.get_shape_owners()
	if owners.is_empty() or not body.is_inside_tree(): return normals
	var owner_id: int = owners[0]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape_owner_get_shape(owner_id,0)
	query.collision_mask = PhysicsLayers.CLIFF_RAILS
	query.transform = (body.global_transform*body.shape_owner_get_transform(owner_id)).translated(motion)
	var space := body.get_world_3d().direct_space_state
	var rails := space.intersect_shape(query,MAX_BODIES)
	for rail: Dictionary in rails:
		# Rail by rail: its body tells the low side of its contacts.
		var others: Array[RID] = []
		for other: Dictionary in rails:
			if other.rid!=rail.rid: others.append(other.rid)
		query.exclude = others
		var side: Vector3 = (rail.collider as Node).get_meta(SIDE_META,Vector3.ZERO)
		# Pairs: the point on the body's shape, then the point on the rail.
		var points := space.collide_shape(query,MAX_CONTACTS)
		for index in range(0,points.size()-1,2):
			var out := points[index+1]-points[index]
			out.y = 0.0
			if out.length()<MIN_LEVEL*(points[index+1]-points[index]).length() or out.is_zero_approx(): continue
			out = out.normalized()
			if out.dot(side)>0.0: normals.append(out)
	return normals
