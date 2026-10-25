class_name ActorWater
extends RefCounted
## Water deeper than a body stands in, for every creature that stands
## through an ActorContact (movement package II, the mobs' part; user
## 2026-10-23/24/25): only a water form (a creature at home in WATER: the
## water Slime) goes in by itself and floats at the surface, SURFACE_SHARE
## of its height under it, hopping there as on land; any other body a shove
## carries in floats sunk, SINK_SHARE of its height under (head and back
## out), and paddles to the nearest bank at PADDLE_SPEED (m/s): its kind
## walks there with its walk clip (paddling, shore_way). It rises or sinks
## to its float height at FLOAT_RATE of the gap a second, at most
## FLOAT_SPEED (m/s), as the player does (PlayerSwim). Deep water's lids and
## the rails over it (PhysicsLayers.DEEP_WATER) stand open while a shove
## carries a body, while it swims or stands in a lid it came out through,
## and for a water form always.
## Pure rules on the body's place and the world's queries (WorldRoot), so
## the same runs on a host. Transient: rebuilt from the body's place.

const SINK_SHARE := 2.0/3.0
const SURFACE_SHARE := 0.15
const PADDLE_SPEED := 0.6
const FLOAT_RATE := 6.0
const FLOAT_SPEED := 2.5
## Water of these gaits holds no swimmer (WorldGait: lava pools and ponds).
const NO_SWIM_GAITS: Array[String] = ["pond"]
## A bank is looked for in rings SHORE_STEP (m) apart out to SHORE_REACH,
## SHORE_DIRECTIONS on each, one whose way there through the water is free of
## what the body meets (a rock, a wall); a body that found none floats where
## it is (and looks again every SHORE_RETRY_S).
const SHORE_STEP := 0.5
const SHORE_REACH := 16.0
const SHORE_DIRECTIONS := 16
const SHORE_RETRY_S := 1.0
## The way to a bank is tested this much short of the last ring before it
## (m): the bank's wall may stand right behind that ring. It is tested with a
## body WAY_SLIM as wide as the body's own, so that what the body presses
## against blocks no way along it or away from it.
const WAY_SHORT := 0.1
const WAY_SLIM := 0.8
## A bank the body comes no SHORE_PROGRESS (m) nearer within SHORE_STUCK_S
## (something on it holds it off) is given up and the next one looked for;
## the last SHORE_REFUSED given up are not taken again (all forgotten when
## none is left, and ashore).
const SHORE_PROGRESS := 0.1
const SHORE_STUCK_S := 2.0
const SHORE_REFUSED := 8
## The height of a body whose shape tells none, as a share of its radius.
const HEIGHT_PER_RADIUS := 2.0
## The tint line of a body that does not swim (dr_creature_water's default).
const DRY_LINE := -10000.0
## A body that is no water form looks this far beyond its edge (m) and takes
## no step into water deeper than it stands in (a filled pit has no lids).
const DEEP_LOOKAHEAD := 0.3

## The contact it belongs to, held weakly (the contact holds this; two strong
## references would keep both alive after the body is gone).
var contact: ActorContact:
	get: return _contact.get_ref() as ActorContact
var _contact: WeakRef
## The body floats in water deeper than it stands in, at `float_y` (world y).
var swimming := false
var float_y := NAN
# Deep water's lids stand open for the body.
var _open := false
# The bank a paddling body heads for (NAN while it has none), and when it
# looks again.
var _shore := Vector3(NAN,NAN,NAN)
var _shore_retry := 0.0
# The banks given up, the nearest it came to the one it heads for, and how
# long it may take to come nearer.
var _refused: Array[Vector3] = []
var _nearest := INF
var _stuck_left := 0.0

func _init(owner_contact: ActorContact) -> void:
	_contact = weakref(owner_contact)

## Whether the body paddles ashore: it swims and water is not its home (a
## water form swims by its own mind).
func paddling() -> bool:
	return swimming and not ActorContact.WATER in contact.at_ease

## The way to the bank it paddles to (ground plane, unit), ZERO without one.
func shore_way() -> Vector3:
	if not paddling() or is_nan(_shore.x): return Vector3.ZERO
	var way := _shore-contact.body.global_position
	way.y = 0.0
	return way.normalized() if way.length_squared()>0.0001 else Vector3.ZERO

## Whether a step along `direction` (ground plane; `beyond`: one longer than
## DEEP_LOOKAHEAD, m) would take a body that is no water form into water
## deeper than it stands in: it does not take it by itself (deep water's lids
## hold it where the generator made a lake; a filled pit has none).
func deep_ahead(direction: Vector3, beyond: float = 0.0) -> bool:
	# A flier aloft passes over it.
	if contact.aloft or swimming or ActorContact.WATER in contact.at_ease or direction.length_squared()<=0.0: return false
	var along := Vector3(direction.x,0.0,direction.z).normalized()
	var ahead := contact.body.global_position+along*(contact.radius+maxf(DEEP_LOOKAHEAD,beyond))
	# Dry ground ahead (the most of every step) needs no ray.
	if is_nan(swim_level(ahead)): return false
	return not _stands_at(ahead)

## The world height the creature's sprite is tinted under (dr_creature_water):
## the surface while it swims, DRY_LINE (far below everything) else.
func surface_line() -> float:
	return float_y+float_depth() if swimming else DRY_LINE

## The bank it paddles to (NAN without one).
func shore() -> Vector3:
	return _shore

## The body's height (its capsule's, else HEIGHT_PER_RADIUS of its radius).
func height() -> float:
	var body := contact.body
	for owner_id: int in body.get_shape_owners():
		var capsule := body.shape_owner_get_shape(owner_id,0) as CapsuleShape3D
		if capsule!=null: return capsule.height
	return contact.radius*HEIGHT_PER_RADIUS

## How far under the surface the body floats (m).
func float_depth() -> float:
	return height()*(SURFACE_SHARE if ActorContact.WATER in contact.at_ease else SINK_SHARE)

## The level of water a body could swim in at `at`, NAN where there is none
## (dry, lava, a pond).
func swim_level(at: Vector3) -> float:
	var in_world := WorldRoot.of(contact.body)
	if in_world==null: return NAN
	var level := in_world.water_level_at(at)
	if is_nan(level) or in_world.lava_at(at) or in_world.gait_at(at) in NO_SWIM_GAITS: return NAN
	return level

## In the contact's settle, with the ground `here` under the body: whether it
## floats, its float height and, paddling, the bank it heads for.
func update(here: float, delta: float) -> void:
	var was := swimming
	var level := NAN if contact.aloft else swim_level(contact.body.global_position)
	swimming = not is_nan(level) and level-float_depth()>here
	float_y = level-float_depth() if swimming else NAN
	if not paddling():
		_shore = Vector3(NAN,NAN,NAN)
		if not swimming: _refused.clear()
		return
	_shore_retry -= delta
	# A new swim, a bank gone, or none yet: it looks (again).
	if not was or (is_nan(_shore.x) and _shore_retry<=0.0) or (not is_nan(_shore.x) and not _stands_at(_shore)): _find_shore()
	elif not is_nan(_shore.x) and _held_off(delta):
		push_warning("ActorWater: %s came no nearer to the bank at %s in %.0f s; it heads for another" % [contact.body.name,_shore,SHORE_STUCK_S])
		_refused.append(_shore)
		if _refused.size()>SHORE_REFUSED: _refused.pop_front()
		_find_shore()

## Whether deep water's lids should stand open for the body: a shove carries
## it, it swims, the water is its home, it is still in the air after a
## shove, or it stands in a lid it came out through.
func wanted() -> bool:
	return not contact.aloft and (swimming or ActorContact.WATER in contact.at_ease or contact.shoved() \
		or (_open and contact.airborne()) or _in_lid())

func is_open() -> bool:
	return _open

## Opens or closes deep water's lids for the body.
func open(opened: bool) -> void:
	if opened==_open: return
	_open = opened
	var body := contact.body
	if opened: body.collision_mask &= ~PhysicsLayers.DEEP_WATER
	# Only a body that still walks gets them back (a flier took off meanwhile).
	elif body.collision_mask&PhysicsLayers.CLIFFS: body.collision_mask |= PhysicsLayers.DEEP_WATER

## The nearest place the body can stand on round it that it can paddle to
## and has not given up: rings out from it, the nearest first, in a fixed
## order (the same on every host).
func _find_shore() -> void:
	_shore = Vector3(NAN,NAN,NAN)
	_shore_retry = SHORE_RETRY_S
	_nearest = INF
	_stuck_left = SHORE_STUCK_S
	var at := contact.body.global_position
	var ring := SHORE_STEP
	while ring<=SHORE_REACH:
		for index in range(SHORE_DIRECTIONS):
			var angle := TAU*float(index)/float(SHORE_DIRECTIONS)
			var along := Vector3(cos(angle),0.0,sin(angle))
			var spot := at+along*ring
			if _given_up(spot) or not _stands_at(spot) or not _way_free(along*(ring-SHORE_STEP)): continue
			_shore = Vector3(spot.x,at.y,spot.z)
			return
		ring += SHORE_STEP
	push_warning("ActorWater: %s found no bank within %.0f m of %s; it floats where it is" % [contact.body.name,SHORE_REACH,at])
	# None left: the banks given up are tried again with the next look.
	_refused.clear()

## Whether `spot` lies at a bank the body gave up.
func _given_up(spot: Vector3) -> bool:
	for refused: Vector3 in _refused:
		if Vector2(spot.x-refused.x,spot.z-refused.z).length()<SHORE_STEP: return true
	return false

## Whether the body's way through the water along `way` (to the last ring
## before a bank, short of the bank's wall) is free of what it meets.
func _way_free(way: Vector3) -> bool:
	var reach := way.length()-contact.radius-WAY_SHORT
	if reach<=0.0: return true
	var body := contact.body
	var slim := CapsuleShape3D.new()
	slim.radius = contact.radius*WAY_SLIM
	slim.height = maxf(height(),slim.radius*2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slim
	query.transform = Transform3D(Basis.IDENTITY,body.global_position+Vector3.UP*slim.height*0.5)
	query.motion = way.normalized()*reach
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	# [1, 1]: the whole way is free.
	return body.get_world_3d().direct_space_state.cast_motion(query)[1]>=1.0

## Whether the body has come no SHORE_PROGRESS nearer to its bank within
## SHORE_STUCK_S.
func _held_off(delta: float) -> bool:
	var gap := Vector2(_shore.x-contact.body.global_position.x,_shore.z-contact.body.global_position.z).length()
	if gap<_nearest-SHORE_PROGRESS:
		_nearest = gap
		_stuck_left = SHORE_STUCK_S
		return false
	_stuck_left -= delta
	return _stuck_left<=0.0

## Whether the body could stand at `spot` (x, z): ground under it, no deeper
## water there than it stands in, and no lava. A swimmer reaches from its float
## height (wherever the body is this step: a wave, a bank's edge).
func _stands_at(spot: Vector3) -> bool:
	if not contact.ground.is_valid(): return false
	var hit: Dictionary = contact.ground.call(spot.x,spot.z,float_y if swimming else contact.body.global_position.y)
	if not hit.has("position"): return false
	var floor_at: Vector3 = hit.position
	var in_world := WorldRoot.of(contact.body)
	if in_world!=null and in_world.lava_at(floor_at): return false
	var level := swim_level(floor_at)
	return is_nan(level) or level-float_depth()<=floor_at.y

## A body that stands in a lid (it came out of the water through one) keeps
## the lids open until it has left it.
func _in_lid() -> bool:
	if not _open: return false
	var body := contact.body
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = PhysicsLayers.DEEP_WATER
	query.exclude = [body.get_rid()]
	for owner_id: int in body.get_shape_owners():
		query.shape = body.shape_owner_get_shape(owner_id,0)
		query.transform = body.global_transform*body.shape_owner_get_transform(owner_id)
		if not body.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return true
	return false
