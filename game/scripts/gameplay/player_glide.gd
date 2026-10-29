class_name PlayerGlide
extends RefCounted
## The glide (movement package II, user 2026-10-01 and 2026-10-24): a soft
## sinking that brakes a fall. Holding the jump key while the body falls at
## least MIN_HEIGHT over the ground opens it; it sinks at SINK_SPEED, flies
## at most SPEED_SHARE of the walk speed and turns slowly (TURN_DEG_PER_S),
## a faster take-off braked to that within EASE_SECONDS, and drains
## ENERGY_PER_SECOND of rift energy while it lasts. Letting go of the key,
## an empty pool, water or the ground end it; the body then falls as ever,
## the fall counted from where the glide ended (no fall damage for the way
## glided). Locked until A6 (MovementUnlocks).
## Reads the body's intent, place, velocity, status and unlocks and the
## physics space; writes, while it glides, the body's horizontal and
## vertical speed, its facing and the fall's top. Transient movement state:
## sent with the body's motion, never saved.

## The sink speed (m/s; user 2026-10-27 after the play test: 1.0, the glide
## reached too little with 2.0 of 2026-10-24); a faster fall is braked to it
## at SINK_BRAKE (m/s^2), a slower one falls on to it.
const SINK_SPEED := 1.0
const SINK_BRAKE := 40.0
## The glide's ground speed as a share of the walk speed (user: 50 %), the
## turn of its heading toward the input (degrees per second), and the time
## a take-off's speed takes to come to the glide's (s).
const SPEED_SHARE := 0.5
const TURN_DEG_PER_S := 90.0
const EASE_SECONDS := 0.5
## Rift energy a second of gliding takes (user: 6).
const ENERGY_PER_SECOND := 6.0
## It opens only this high over the ground under the body (m); ground is
## looked for down to GROUND_REACH under the feet (none: high enough).
const MIN_HEIGHT := 1.5
const GROUND_REACH := 40.0
const GROUND_MASK := PhysicsLayers.GROUND|PhysicsLayers.CLIFFS|PhysicsLayers.STRUCTURES
## The glide's clips: `<CLIP>_<look>_in` opens it, `<CLIP>_<look>` holds it.
const CLIP := "glide"
## Slower than this (m/s) the glide has no heading of its own.
const STILL_SPEED := 0.05

## The owning player (player.gd has no class_name, so it stays untyped).
var player
## The glide's clip must exist (a missing clip fails closed); a test of the
## mechanics alone clears it.
var needs_clips := true
## Which look the figure shows: its pose set and its rift lightning
## (GlideLightning). "threads", the umbrella of rift threads, is the glide's
## (user 2026-10-27, on the effects of both); "wings" stays for a later
## flight (user 2026-10-27; reviews show it with `look`).
var look := "threads"
var active := false
## Seconds glided in the running glide (the clip reads it).
var elapsed := 0.0
## Glides opened (tests read it).
var opened := 0

func _init(owner: CharacterBody3D) -> void:
	player = owner

## At the tick's start: whether the body glides on, or opens a glide.
func update(delta: float) -> void:
	if active:
		if not _holds() or not player.spend_rift(ENERGY_PER_SECOND*delta):
			stop()
			return
		elapsed += delta
		# The fall counts from here: no fall damage for the way glided.
		player.fall_watch.hold_top()
		return
	if _may() and _high_enough() and player.rift_energy()>0.0 and player.spend_rift(ENERGY_PER_SECOND*delta):
		active = true
		elapsed = 0.0
		opened += 1
		player.fall_watch.hold_top()

## The umbrella is out (the look reads it as it reads the flight's wings).
func spread() -> bool:
	return active

## Ends the glide; the body falls on. A jump it glided out of goes on with
## the glide's motion, not its take-off's (Codex 2026-10-24).
func stop() -> void:
	if active and player.jump_active: player.jump_motion = Vector3(player.velocity.x,0.0,player.velocity.z)
	active = false
	elapsed = 0.0

## Step 2 while it glides: the ground speed. Its heading turns toward the
## held input (`direction`, screen axes) at TURN_DEG_PER_S; its speed comes
## to the glide's with input, to none without, within EASE_SECONDS.
func steer(direction: Vector2, delta: float) -> void:
	var current := Vector2(player.velocity.x,player.velocity.z)
	var speed := current.length()
	var wanted := CardinalFacing.screen_to_world(direction.limit_length(1.0))
	var want := Vector2(wanted.x,wanted.z)
	var glide_speed: float = player.walk_speed()*SPEED_SHARE
	var target := glide_speed*want.length()
	var heading := current/speed if speed>STILL_SPEED else (want.normalized() if want.length_squared()>0.0 else Vector2.ZERO)
	if want.length_squared()>0.0 and heading!=Vector2.ZERO:
		var turn := heading.angle_to(want)
		heading = heading.rotated(clampf(turn,-deg_to_rad(TURN_DEG_PER_S)*delta,deg_to_rad(TURN_DEG_PER_S)*delta))
	# Faster than the glide: braked from a run's speed within EASE_SECONDS;
	# slower: on to it (or to a stop) within the same.
	var rate: float = (maxf(player.run_speed(),speed)-glide_speed)/EASE_SECONDS if speed>target else glide_speed/EASE_SECONDS
	speed = move_toward(speed,target,rate*delta)
	var motion := heading*speed
	player.velocity.x = motion.x
	player.velocity.z = motion.y
	if speed>STILL_SPEED: player.facing = player.facing_for_world_direction(Vector3(heading.x,0.0,heading.y))

## Step 3 while it glides: the vertical speed.
func vertical(delta: float) -> float:
	var falling: float = player.velocity.y
	if falling>-SINK_SPEED: return maxf(falling-player.GRAVITY*delta,-SINK_SPEED)
	return move_toward(falling,-SINK_SPEED,SINK_BRAKE*delta)

func _may() -> bool:
	var unlocks: MovementUnlocks = player.unlocks
	if unlocks==null or not unlocks.glide: return false
	if player.grounded() or player.velocity.y>=0.0 or player.jump_windup: return false
	if player.ledge.active() or player.unstuck.hopping() or player.swim.active or player.fate.active() or player.flight.active: return false
	# The flight's opening press held, or its caught fall: no umbrella.
	if player.flight.arming>=0.0 or player.flight.catching: return false
	if not _holds(): return false
	return not needs_clips or (player.has_directional_clip(clip()) and player.has_directional_clip(opening()))

## The glide's held clip and its opening (without the facing).
func clip() -> String:
	return CLIP+"_"+look

func opening() -> String:
	return clip()+"_in"

## What a running glide needs each tick: the held key and a free body in
## the air.
func _holds() -> bool:
	if not player.controls_enabled or not player.intent.jump_held: return false
	if player.action_locked or player.sitting or player.scripted or player.status.staggered: return false
	return not (player.grounded() or player.swim.active or player.ledge.active() or player.fate.active())

func _high_enough() -> bool:
	var feet: Vector3 = player.global_position
	var query := PhysicsRayQueryParameters3D.create(feet,feet+Vector3.DOWN*GROUND_REACH,GROUND_MASK,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or feet.y-(hit.position as Vector3).y>=MIN_HEIGHT
