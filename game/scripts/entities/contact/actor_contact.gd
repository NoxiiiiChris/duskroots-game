class_name ActorContact
extends RefCounted
## How a creature's body meets the world, one rule for every mob (user
## 2026-10-01): it stands on the ground under it, also when a rift edit moves
## that ground; it hops up steps and falls down drops instead of jumping with
## them; it wades and trudges as slowly as the player (WorldGait), keeps out of
## lava or burns in it, and blocks terrain edits by its real body radius.
## Pure rules on the body's place and the world's queries (MobFooting,
## WorldRoot), so the same runs on a host; what is seen and heard follows its
## signals (Footfalls.follow) and its lift().

## The body came down: `drop` m below where it left the ground (0 or less
## after a hop up); `hopped` after a hop, else after a fall.
signal touched_down(drop: float, hopped: bool)
## The body stepped from dry ground into water.
signal entered_water

const PlayerScript := preload("res://scripts/gameplay/player.gd")
## Every body that stands in the world (terrain edits ask them all) and its
## radius there (m).
const GROUP := "world_actors"
const RADIUS_META := "body_radius"
enum Air {NONE, WINDUP, JUMP, FALL}
## A rise ahead or a drop of at least STEP_MIN (m) is hopped or fallen (a
## rise as far as MobFooting lets the body climb). A smaller step is eased by
## the sprite at EASE_M_PER_S: slower than a landing reads to the ground
## cover (GroundCoverField.LAND_SPEED), so an eased step presses no crater. A
## rise that was not hopped is eased over at most STEP_MIN; the rest snaps.
const STEP_MIN := 0.4
const EASE_M_PER_S := 1.5
## A hop looks this far beyond the body's edge (m), gathers for HOP_WINDUP_S,
## clears the step by HOP_CLEARANCE (m) and moves at least HOP_MIN_SPEED (m/s).
const HOP_LOOKAHEAD := 0.32
const HOP_WINDUP_S := 0.1
const HOP_CLEARANCE := 0.15
const HOP_MIN_SPEED := 1.6
## How far beyond its body a creature looks for lava ahead (m).
const LAVA_LOOKAHEAD := 0.3
## A step into water counts after this long on dry ground (s): no splashing
## along a shoreline, none for a body set down in water.
const DRY_S := 1.0

var body: CharacterBody3D
var radius: float
## (x, z, from_y) -> Dictionary: the MobFooting ground (MobDirector.ground).
var ground: Callable
## A flier off the ground: it follows the ground below without hops, falls
## or eased steps, and does not wade.
var aloft := false
var air := Air.NONE
## The sprite's feet in the air (world y), its fall speed (m/s), the time in
## the phase (s) and where it left the ground.
var air_y := 0.0
var air_vy := 0.0
var air_time := 0.0
var air_start_y := 0.0
var _hop_motion := Vector3.ZERO
var _ease := 0.0
var _wet := false
var _dry_s := 0.0

func _init(owner_body: CharacterBody3D, body_radius: float, ground_probe: Callable) -> void:
	body = owner_body
	radius = body_radius
	ground = ground_probe
	body.add_to_group(GROUP)
	body.set_meta(RADIUS_META,radius)

## The world the body lives in (null outside one: tools, stages without it).
func _world() -> WorldRoot:
	return WorldRoot.of(body)

func ground_y(x: float, z: float) -> float:
	if not ground.is_valid(): return body.global_position.y
	var hit: Dictionary = ground.call(x,z,body.global_position.y)
	return float(hit.position.y) if hit.has("position") else body.global_position.y

## Keeps the body's footing after a horizontal move from `before`
## (MobFooting.guard); returns the motion that was kept.
func guard(before: Vector3) -> Vector3:
	return MobFooting.guard(body,before,radius,ground)

func airborne() -> bool:
	return air==Air.JUMP or air==Air.FALL

## The body was set down somewhere else (a spawn, a teleport): on the ground
## there, nothing to ease or to fall.
func reset() -> void:
	air = Air.NONE
	_ease = 0.0
	_dry_s = 0.0

## The ground velocity the body takes this step for the wanted one: none
## while it gathers for a hop, the hop's own while it is in the air.
func steer(wanted: Vector2) -> Vector2:
	match air:
		Air.WINDUP: return Vector2.ZERO
		Air.JUMP: return Vector2(_hop_motion.x,_hop_motion.z)
	return wanted

## After the horizontal move: the body takes the ground's height. Walking
## along `move` toward a rise it can climb, it hops (unless `may_hop` is off:
## a creature that hops by its own clips, an attack that must not break
## off); a drop makes it fall; smaller steps the sprite eases.
func settle(delta: float, move: Vector3 = Vector3.ZERO, may_hop: bool = true) -> void:
	var previous := body.global_position.y
	var here := ground_y(body.global_position.x,body.global_position.z)
	body.global_position.y = here
	_ease = move_toward(_ease,0.0,EASE_M_PER_S*delta)
	_watch_water(delta)
	if aloft:
		air = Air.NONE
		return
	match air:
		Air.NONE:
			if may_hop and move.length_squared()>0.0 and _gather(here,move): return
			var fell := previous-here
			if fell>=STEP_MIN:
				air = Air.FALL
				air_vy = 0.0
				air_time = 0.0
				air_y = previous
				air_start_y = previous
			else: _ease = maxf(_ease+fell,-STEP_MIN)
		Air.WINDUP:
			air_y = here
			air_time += delta
			if air_time>=HOP_WINDUP_S:
				air = Air.JUMP
				air_time = 0.0
		Air.JUMP, Air.FALL:
			air_time += delta
			air_vy -= PlayerScript.GRAVITY*delta
			air_y += air_vy*delta
			if air_vy<0.0 and air_y<=here: _land(here)

## Begins a hop when the ground ahead rises by a step the body can climb; it
## flies on at the pace it had, at least HOP_MIN_SPEED.
func _gather(here: float, move: Vector3) -> bool:
	var reach := move.normalized()*(radius+HOP_LOOKAHEAD)
	var ahead := body.global_position+reach
	var rise := ground_y(ahead.x,ahead.z)-here
	if rise<STEP_MIN or rise>MobFooting.CLIMB: return false
	# A step that is part of a cliff (or has a rock on it) is a wall: no hop.
	if body.test_move(body.global_transform,reach): return false
	air = Air.WINDUP
	air_time = 0.0
	air_y = here
	air_start_y = here
	air_vy = sqrt(2.0*PlayerScript.GRAVITY*(rise+HOP_CLEARANCE))
	_hop_motion = move.normalized()*maxf(HOP_MIN_SPEED,Vector2(body.velocity.x,body.velocity.z).length())
	return true

func _land(here: float) -> void:
	var hopped := air==Air.JUMP
	air = Air.NONE
	air_y = here
	touched_down.emit(air_start_y-here,hopped)

## How far the sprite stands above the body (m): in the air of a hop or a
## fall, or easing after a small step (negative while it catches up a rise).
func lift() -> float:
	return (maxf(0.0,air_y-body.global_position.y) if airborne() else 0.0)+_ease

## Share of its speed the ground leaves the body: the player's rule
## (WorldGait: wading, a pond or lava, trudging through snow and swamp).
func pace() -> float:
	var in_world := _world()
	if in_world==null or aloft or air!=Air.NONE: return 1.0
	return float(WorldGait.SPEED.get(in_world.gait_at(body.global_position),1.0))

## Standing in lava (the player's rule, WorldRoot.lava_at).
func in_lava() -> bool:
	var in_world := _world()
	return in_world!=null and in_world.lava_at(body.global_position)

## Lava ground just beyond the body's edge along `direction`; a body already
## in lava is free to walk (it must get out).
func lava_ahead(direction: Vector3) -> bool:
	var in_world := _world() as GeneratedWorld
	if in_world==null or direction.length_squared()<=0.0 or in_world.lava_cell(body.global_position.x,body.global_position.z): return false
	var ahead := body.global_position+Vector3(direction.x,0.0,direction.z).normalized()*(radius+LAVA_LOOKAHEAD)
	return in_world.lava_cell(ahead.x,ahead.z)

func _watch_water(delta: float) -> void:
	var wet := not aloft and GroundSurface.is_water(_world() as GeneratedWorld,body.global_position)
	if not wet: _dry_s += delta
	elif not _wet:
		if _dry_s>=DRY_S: entered_water.emit()
		_dry_s = 0.0
	_wet = wet
