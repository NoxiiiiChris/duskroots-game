class_name PlayerStep
extends RefCounted
## Climbing a terrain step, moved out of player.gd (2026-10-10, player
## simulation plan P6): a body that walked into a step within STEP_UP is
## lifted onto it, or hops onto it where the figure's jump clip has a
## "step" phase.
## Reads: the slide contacts of this tick's move, whether the body is
## grounded, wedged or bridged, the jump phase, the cliff rails, test moves
## and rays from the body's place. Writes: the body's place (the lift, the
## hold over a gap, the travel taken back) or its vertical speed and
## step_phase with its timers (the hop), which the body still owns.
## It also tells whether the body is wedged on the rims of a narrow hole
## (`update_wedged`; the body owns `wedged`) and whether it stands over a gap
## narrower than itself (`update_bridged`; the body owns `bridged` and
## `support_y`).
## In the tick it runs right after move_and_slide: the travel first, then
## the gap, the wedge and the step with the horizontal motion the tick asked
## for, before the bounds, the shadow and the fall update.
## Movement package II (user 2026-10-23): a step is climbed only toward the
## input and only onto higher ground; a gap narrower than the body is walked
## over like solid ground (no hop, no sinking); a tick never carries the body
## farther over the ground than it asked for.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
## Terrain steps up to this height are climbed without a ramp (0.5 m steps by
## walking; 1.0 m ledges from a jump). Cliff rails stay out of reach.
const STEP_UP := 0.55
## A step is hopped, not teleported: the hop clears the step by this margin (m).
const STEP_HOP_CLEARANCE := 0.12
## A hop counts as landed no sooner than this after it began (s).
const HOP_MIN_SECONDS := 0.05
## How far ahead the raised body is tested past a step's edge (m): enough
## that the capsule base clears the edge, not its rim.
const STEP_PROBE := 0.2
## A landing at most this much higher than the body is no step (m).
const STEP_MIN := 0.05
## A contact counts as blocking the way only when its face turns against the
## input's heading by more than this (the dot of their ground directions):
## a face the body walks along is no step to climb.
const CLIMB_FACING := 0.3
## A contact with a normal this flat is a wall (its y below this).
const WALL_NORMAL := 0.3
## A rim edge above the feet by more than this is a rim met (m).
const RIM_ABOVE := 0.02
## A floor this upright sets the level a gap is walked over at.
const SUPPORT_NORMAL := 0.9
## Ground under the body's middle lower than its support by more than this
## is a gap (m).
const BRIDGE_DEPTH := 0.05
## A gap's walls are read this far under the support (m).
const BRIDGE_PROBE := 0.05
## The ray down for a gap starts this far over the support (m).
const BRIDGE_RAY_FROM := 0.3
## What a gap's walls and floor are read on.
const BRIDGE_MASK := PhysicsLayers.GROUND|PhysicsLayers.CLIFFS|PhysicsLayers.STRUCTURES
## A tick's move may carry the body over the ground farther than it asked
## for by this share and this much (m): the last step of a slide along a
## face. What the solver adds beyond it, pushing the body out along a
## face's edge, is taken back where the shorter place is free.
const TRAVEL_SLACK := 0.03
const TRAVEL_EPS := 0.0005
## A place is tested free this far up (m), off the floor it stands on, with
## the body's capsule this much thinner and shorter (m), so that a face it
## only touches (a wall it walks along, a corner it is pressed into) is no
## overlap.
const FREE_LIFT := 0.02
const FREE_INSET := 0.02
const FREE_HITS := 1
## A motion shorter than this (squared metres) has no direction.
const MIN_MOTION_SQ := 0.000001

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

## After move_and_slide: wedged when two or more ground contacts, none of
## them floor, add up to a floor normal and the body is neither rising nor
## held over a gap.
func update_wedged() -> void:
	player.wedged = false
	if player.bridged or player.is_on_floor() or player.velocity.y>0.0: return
	var sum := Vector3.ZERO
	var contacts := 0
	for index in range(player.get_slide_collision_count()):
		var hit: KinematicCollision3D = player.get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&(PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES): continue
		sum += hit.get_normal()
		contacts += 1
	player.wedged = contacts>=2 and sum.length()>0.01 and sum.normalized().y>=cos(player.floor_max_angle)

## After move_and_slide: the move carries the body no farther over the
## ground than `motion` (m, the ground motion the tick asked for) and the
## slack. A longer way is the solver pushing the body out along a face's
## edge (GodotPhysics3D, a capsule against the terrain's faces); the body
## keeps the asked part of it where that place is free, else the solver's.
## True when it took the travel back.
func keep_travel(before: Vector3, motion: Vector3) -> bool:
	var travel := Vector2(player.global_position.x-before.x,player.global_position.z-before.z)
	var allowed := Vector2(motion.x,motion.z).length()*(1.0+TRAVEL_SLACK)+TRAVEL_EPS
	if travel.length()<=allowed: return false
	var kept := travel.normalized()*allowed
	var at := Vector3(before.x+kept.x,player.global_position.y,before.z+kept.y)
	if overlaps(player,at):
		# Pushed while it dipped over a gap: the place on its support.
		var support: float = player.support_y
		if is_nan(support) or support<=at.y or support-at.y>STEP_UP: return false
		at.y = support
		if overlaps(player,at): return false
	player.global_position = at
	return true

## Before the move: the velocity a cliff's rail leaves the body
## (CliffRails.hold: it holds only from below, the body drops from every
## edge); over or onto a gap narrower than the body it stands on the rims'
## level, and pushed out of deep water it is lifted by the water: no rail
## holds it then.
func rails(velocity: Vector3, delta: float) -> Vector3:
	if player.bridged or player.swim.pushing or narrow_gap_ahead(Vector3(velocity.x,0.0,velocity.z).normalized()*player.BODY_RADIUS): return velocity
	return CliffRails.hold(player,velocity,delta)

## After the travel: whether the body stands over a gap narrower than itself
## (user 2026-10-23: walked over like solid ground). The level it walked
## from is its support; over such a gap the body is held on it, rails do not
## hold it and gravity does not pull it in. A body that jumps, hops or rises
## in the air loses its support; one on upright floor sets it anew (a ramp
## keeps it).
func update_bridged() -> void:
	player.bridged = false
	if (player.jump_active and not player.jump_windup) or player.step_hop_active or (player.velocity.y>0.0 and not player.is_on_floor()):
		player.support_y = NAN
		return
	var at: Vector3 = player.global_position
	if player.is_on_floor() and player.get_floor_normal().y>=SUPPORT_NORMAL and not _over_gap(at,at.y):
		player.support_y = at.y
		return
	var support: float = player.support_y
	# Come down onto a gap (a landing, a jump at a wall): the rims it rests
	# on tell the level.
	if is_nan(support) or absf(at.y-support)>STEP_UP: support = _rim_level(at)
	player.support_y = support
	if is_nan(support) or not _over_gap(at,support) or not _narrow(at,support): return
	if at.y<support and not player.test_move(player.global_transform,Vector3.UP*(support-at.y)):
		player.global_position.y = support
	player.velocity.y = 0.0
	player.bridged = true

## Before the move: true when the ground `ahead` (m, from the body's middle)
## is a gap narrower than the body on its support. The rails round such a
## gap do not hold the body that walks onto it (a hole it cannot fall into
## is no cliff).
func narrow_gap_ahead(ahead: Vector3) -> bool:
	var support: float = player.support_y
	if is_nan(support) or ahead.length_squared()<MIN_MOTION_SQ: return false
	var at: Vector3 = player.global_position+ahead
	return _over_gap(at,support) and _narrow(at,support)

## After the body has moved by its own motion: `motion` is the ground motion
## the tick asked for (m).
func update(motion: Vector3, delta: float) -> void:
	if player.grounded() and not player.jump_active and not player.step_hop_active:
		climb(motion)
	if player.step_hop_active:
		player.step_hop_elapsed += delta
		if player.grounded() and player.velocity.y<=0.0 and player.step_hop_elapsed>HOP_MIN_SECONDS:
			player.step_phase = PlayerPhases.Step.LAND
			player.step_land_elapsed = 0.0

## Lifts the body onto a terrain step it walked into, if the raised body
## fits and lands on a floor higher than it stands. Only ground-layer walls
## facing against the input count (not props/mobs, not a face walked along);
## the step is tested along the input, never along the body's momentum.
func climb(motion: Vector3) -> bool:
	var wanted: Vector3 = player.desired_motion
	if motion.length_squared()<MIN_MOTION_SQ or wanted.length_squared()<MIN_MOTION_SQ or not (player.is_on_wall() or player.wedged): return false
	var heading := Vector2(wanted.x,wanted.z).normalized()
	# Wedged on rims: stepping out over the lower rim is always worth a try.
	var blocked: bool = player.wedged
	for index in range(player.get_slide_collision_count()):
		var hit: KinematicCollision3D = player.get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&(PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES): continue
		# A wall, or a rim edge above the feet too steep to stand on (the
		# capsule rounds against the lip of a narrow hole, A4), that faces
		# against the way the player wants to go.
		var normal := hit.get_normal()
		var against := Vector2(normal.x,normal.z).normalized().dot(heading)<-CLIMB_FACING
		if against and (absf(normal.y)<WALL_NORMAL or (normal.y<cos(player.floor_max_angle) and hit.get_position().y>player.global_position.y+RIM_ABOVE)):
			blocked = true
	if not blocked: return false
	var forward := Vector3(heading.x,0.0,heading.y)*maxf(motion.length(),STEP_PROBE)
	# A step under a cliff's rail is part of the cliff.
	if CliffRails.blocks(player,forward): return false
	var raised: Transform3D = player.global_transform.translated(Vector3.UP*STEP_UP)
	if player.test_move(player.global_transform,Vector3.UP*STEP_UP) or player.test_move(raised,forward): return false
	var landing := KinematicCollision3D.new()
	var moved := raised.translated(forward)
	if not player.test_move(moved,Vector3.DOWN*(STEP_UP+0.05),landing) or landing.get_normal().y<0.7: return false
	var step_height: float = (moved.origin+landing.get_travel()).y-player.global_position.y
	# Level or lower ground ahead is no step: the body walks on.
	if step_height<=STEP_MIN: return false
	if hop_available():
		# A short real hop instead of a teleport; the horizontal motion carries on.
		player.velocity.y = sqrt(2.0*player.GRAVITY*(step_height+STEP_HOP_CLEARANCE))
		player.step_phase = PlayerPhases.Step.HOP
		player.step_hop_elapsed = 0.0
		return true
	player.global_position = moved.origin+landing.get_travel()
	return true

func hop_available() -> bool:
	return player.has_directional_clip("jump") and AssetCatalog.clip_phases("characters",_character,"jump").has("step")

## True when the ground at `at` lies lower than `level` by more than
## BRIDGE_DEPTH.
func _over_gap(at: Vector3, level: float) -> bool:
	var hit := _ray(Vector3(at.x,level+BRIDGE_RAY_FROM,at.z),Vector3(at.x,level-BRIDGE_DEPTH,at.z))
	return hit.is_empty()

## True when the gap at `at` is narrower than the body along x or z: its
## walls, read just under `level`, lie closer together than the body is
## wide.
func _narrow(at: Vector3, level: float) -> bool:
	var middle := Vector3(at.x,level-BRIDGE_PROBE,at.z)
	var width: float = 2.0*player.BODY_RADIUS
	for axis: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
		var across := 0.0
		for side: float in [1.0,-1.0]:
			var hit := _ray(middle,middle+axis*side*width)
			across += width if hit.is_empty() else middle.distance_to(hit.position)
		if across<width: return true
	return false

## The highest ground contact of this tick's move from just under the
## body's place up to a step over it (the rims of a gap it rests on), or NAN.
func _rim_level(at: Vector3) -> float:
	var level := NAN
	for index in range(player.get_slide_collision_count()):
		var hit: KinematicCollision3D = player.get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&BRIDGE_MASK: continue
		var y := hit.get_position().y
		if y>=at.y-BRIDGE_DEPTH and y<=at.y+STEP_UP and (is_nan(level) or y>level): level = y
	return level

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,BRIDGE_MASK,[player.get_rid()])
	query.hit_back_faces = true
	return player.get_world_3d().direct_space_state.intersect_ray(query)

## True when `body`'s shape standing at `at` (its origin), lifted FREE_LIFT
## off the floor it stands on and thinned by FREE_INSET, overlaps anything it
## collides with.
static func overlaps(body: CharacterBody3D, at: Vector3) -> bool:
	var query := free_query(body,at)
	return query!=null and not body.get_world_3d().direct_space_state.intersect_shape(query,FREE_HITS).is_empty()

## Where `body`'s shape standing at `at` (as overlaps() reads it) touches
## what it collides with: the points on those colliders, at most `most`.
static func touched(body: CharacterBody3D, at: Vector3, most: int) -> PackedVector3Array:
	var found := PackedVector3Array()
	var query := free_query(body,at)
	if query==null: return found
	var pairs := body.get_world_3d().direct_space_state.collide_shape(query,most)
	# Pairs of points: on the query's shape, then on the collider.
	for i in range(1,pairs.size(),2): found.append(pairs[i])
	return found

## The query of `body`'s shape standing at `at`, lifted FREE_LIFT and
## thinned by FREE_INSET (null without a shape).
static func free_query(body: CharacterBody3D, at: Vector3) -> PhysicsShapeQueryParameters3D:
	var owners := body.get_shape_owners()
	if owners.is_empty(): return null
	var owner_id: int = owners[0]
	var query := PhysicsShapeQueryParameters3D.new()
	var shape: Shape3D = body.shape_owner_get_shape(owner_id,0)
	var capsule := shape as CapsuleShape3D
	if capsule!=null:
		var thinner := CapsuleShape3D.new()
		thinner.radius = capsule.radius-FREE_INSET
		thinner.height = capsule.height-2.0*FREE_INSET
		shape = thinner
	query.shape = shape
	query.transform = Transform3D(body.global_transform.basis,at+Vector3.UP*FREE_LIFT)*body.shape_owner_get_transform(owner_id)
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	return query
