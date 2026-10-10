class_name PlayerStep
extends RefCounted
## Climbing a terrain step, moved out of player.gd (2026-10-10, player
## simulation plan P6): a body that walked into a step within STEP_UP is
## lifted onto it, or hops onto it where the figure's jump clip has a
## "step" phase. Movement code, moved as it was.
## Reads: the slide contacts of this tick's move, whether the body is
## grounded or wedged, the jump phase, the cliff rails, test moves from the
## body's place. Writes: the body's place (the lift) or its vertical speed
## and step_phase with its timers (the hop), which the body still owns.
## It also tells whether the body is wedged on the rims of a narrow hole
## (`update_wedged`; the body owns `wedged`).
## In the tick it runs right after move_and_slide, the wedge check first,
## with the horizontal motion the tick asked for, and before the bounds,
## the shadow and the fall update.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
## Terrain steps up to this height are climbed without a ramp (0.5 m steps by
## walking; 1.0 m ledges from a jump). Cliff rails stay out of reach.
const STEP_UP := 0.55
## A step is hopped, not teleported: the hop clears the step by this margin (m).
const STEP_HOP_CLEARANCE := 0.12
## A hop counts as landed no sooner than this after it began (s).
const HOP_MIN_SECONDS := 0.05

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

## After move_and_slide: wedged when two or more ground contacts, none of
## them floor, add up to a floor normal and the body is not rising.
func update_wedged() -> void:
	player.wedged = false
	if player.is_on_floor() or player.velocity.y>0.0: return
	var sum := Vector3.ZERO
	var contacts := 0
	for index in range(player.get_slide_collision_count()):
		var hit: KinematicCollision3D = player.get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&(PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES): continue
		sum += hit.get_normal()
		contacts += 1
	player.wedged = contacts>=2 and sum.length()>0.01 and sum.normalized().y>=cos(player.floor_max_angle)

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
## fits and lands on a floor. Only ground-layer walls count (not props/mobs).
func climb(motion: Vector3) -> bool:
	if motion.length_squared()<0.000001 or not (player.is_on_wall() or player.wedged): return false
	# Wedged on rims: stepping out over the lower rim is always worth a try.
	var blocked: bool = player.wedged
	for index in range(player.get_slide_collision_count()):
		var hit: KinematicCollision3D = player.get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&(PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES): continue
		# A wall, or a rim edge above the feet too steep to stand on (the
		# capsule rounds against the lip of a narrow hole, A4).
		var normal := hit.get_normal()
		if absf(normal.y)<0.3 or (normal.y<cos(player.floor_max_angle) and hit.get_position().y>player.global_position.y+0.02):
			blocked = true
	if not blocked: return false
	# Far enough that the capsule base clears the step edge, not its rim.
	var forward := motion.normalized()*maxf(motion.length(),0.2)
	# A step under a cliff's rail is part of the cliff.
	if CliffRails.blocks(player,forward): return false
	var raised: Transform3D = player.global_transform.translated(Vector3.UP*STEP_UP)
	if player.test_move(player.global_transform,Vector3.UP*STEP_UP) or player.test_move(raised,forward): return false
	var landing := KinematicCollision3D.new()
	var moved := raised.translated(forward)
	if not player.test_move(moved,Vector3.DOWN*(STEP_UP+0.05),landing) or landing.get_normal().y<0.7: return false
	var step_height: float = (moved.origin+landing.get_travel()).y-player.global_position.y
	if hop_available() and step_height>0.05:
		# A short real hop instead of a teleport; the horizontal motion carries on.
		player.velocity.y = sqrt(2.0*player.GRAVITY*(step_height+STEP_HOP_CLEARANCE))
		player.step_phase = PlayerPhases.Step.HOP
		player.step_hop_elapsed = 0.0
		return true
	player.global_position = moved.origin+landing.get_travel()
	return true

func hop_available() -> bool:
	return player.has_directional_clip("jump") and AssetCatalog.clip_phases("characters",_character,"jump").has("step")
