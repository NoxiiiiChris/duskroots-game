class_name PlayerSwim
extends RefCounted
## Swimming (movement package II, user 2026-10-23). The body swims where
## the water over the ground under it is at least SWIM_DEPTH deep (chest
## high: a lake, a filled pit, a cave lake; never lava or a pond, which the
## world names "pond": a lava pool of the water model has a level too),
## floats with its feet FLOAT_DEPTH under the surface, rides over a
## submerged step ahead of it, moves at
## SPEED_SHARE of the walk speed and at SPRINT_SHARE with the sprint key,
## whose stamina the authority charges (PlayerVitalsState). It stands again
## where the ground rises under STAND_DEPTH, and the jump key pushes it out
## onto a bank up to KICK_HEIGHT over the surface (Hochziehen stays locked
## until A6). No drowning, no cost but the fast swim's stamina.
## The decision is the body's own: the gait the world names is overruled
## ("swim" while it swims, "wade" while it stands in deep water's gait).
## Reads the body's water level (App, read_ground), its place, intent and
## phases and the physics space; writes its gait and speed factor, its
## vertical speed while it floats and, at a push, the jump. Transient
## movement state: sent with the body's motion, never saved.

## Water over the ground from which the body swims, and up to which it
## stands again (m); short of SWIM_DEPTH it also stands where the ground
## ahead along its way (AHEAD_SHARE of its radius further) is that shallow,
## so a submerged step it swims at is walked up, not bumped into.
const SWIM_DEPTH := 1.1
const STAND_DEPTH := 1.0
const AHEAD_SHARE := 1.5
## The body's feet lie this far under the surface while it floats (m); it
## rises or sinks there at FLOAT_RATE of the distance per second, at most
## FLOAT_SPEED.
const FLOAT_DEPTH := 1.0
const FLOAT_RATE := 6.0
const FLOAT_SPEED := 2.5
## Swim speeds as shares of the walk speed: plain and with the sprint key.
const SPEED_SHARE := WorldGait.SWIM_SPEED
const SPRINT_SHARE := 0.85
## A floating body keeps its feet this far over the ground ahead of it when
## that ground lies higher than its float depth but under the water (m).
const RIDE_CLEARANCE := 0.02
## The world's gaits that are never swum in: lava and ponds (WorldGait).
const NO_SWIM_GAITS: Array[String] = ["pond"]
## The push out: a bank up to this high over the surface (m), looked for
## this far ahead along the input (m), cleared by this much (m), and left
## at this share of the walk speed.
const KICK_HEIGHT := 1.0
const KICK_REACH := 0.45
const KICK_CLEARANCE := 0.15
const KICK_SPEED_SHARE := 0.8
## What the ground under the water is read on, and how deep at most (m).
const GROUND_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
const GROUND_REACH := 20.0
## A ground this upright takes a pushed-out body.
const BANK_NORMAL := 0.7
## The rift tool works in deep water once the tread-water clips are built
## and approved (user 2026-10-23: everything is allowed there with clips of
## its own); until then it rests while the body swims (RiftTool).
const TOOL_IN_WATER := false
const GAIT := "swim"
const STANDING_GAIT := "wade"

## The owning player (player.gd has no class_name, so it stays untyped).
var player
## The body swims.
var active := false
## The body is in the air from a push out of the water: no cliff rail holds
## it (a bank over a dug pit is a cliff from the pit's floor; the water
## lifts the body, KICK_HEIGHT is the rule), until the push lands.
var pushing := false
# The ground ahead along the way while it lies under the water, else NAN.
var _ahead := NAN

func _init(owner: CharacterBody3D) -> void:
	player = owner

## At the tick's start, after the world named the ground (read_ground):
## whether the body swims, its gait and its speed factor.
func update() -> void:
	if pushing and not player.jump_active: pushing = false
	var level: float = NAN if str(player.gait) in NO_SWIM_GAITS else player.water_level
	var at: Vector3 = player.global_position
	var depth := NAN if is_nan(level) else level-_ground_under(at,level)
	_ahead = NAN if is_nan(level) else _ground_ahead(level)
	if active and (is_nan(depth) or depth<=STAND_DEPTH or (depth<SWIM_DEPTH and level-_ahead<=STAND_DEPTH)):
		leave()
	elif not active and not is_nan(depth) and depth>=SWIM_DEPTH and player.global_position.y<level and not (player.jump_active and player.velocity.y>0.0):
		_enter()
	if active:
		player.gait = GAIT
		player.terrain_speed_scale = SPRINT_SHARE if player.sprinting() else SPEED_SHARE
	elif player.gait==GAIT:
		player.gait = STANDING_GAIT
		player.terrain_speed_scale = WorldGait.SPEED[STANDING_GAIT]

## The vertical speed of a floating body: toward its float depth, or over
## the submerged ground ahead where that lies higher.
func vertical_speed() -> float:
	var target: float = player.water_level-FLOAT_DEPTH
	if not is_nan(_ahead): target = maxf(target,_ahead+RIDE_CLEARANCE)
	return clampf((target-player.global_position.y)*FLOAT_RATE,-FLOAT_SPEED,FLOAT_SPEED)

## Out of the water's hold (a stand, a push, a teleport: PlayerFall.forget).
func leave() -> void:
	active = false
	pushing = false
	_ahead = NAN

## The jump key while swimming: a push out onto the bank ahead along the
## input, if one lies within KICK_HEIGHT over the surface and the raised
## body fits there. True when the body pushed off.
func kick() -> bool:
	var wanted: Vector3 = player.desired_motion
	if not active or wanted.length_squared()<PlayerStep.MIN_MOTION_SQ: return false
	var heading := Vector3(wanted.x,0.0,wanted.z).normalized()
	var at: Transform3D = player.global_transform
	var rise: float = player.water_level+KICK_HEIGHT+KICK_CLEARANCE-at.origin.y
	if rise<=0.0 or player.test_move(at,Vector3.UP*rise): return false
	var raised := at.translated(Vector3.UP*rise)
	var forward := heading*KICK_REACH
	if player.test_move(raised,forward): return false
	var landing := KinematicCollision3D.new()
	var over := raised.translated(forward)
	if not player.test_move(over,Vector3.DOWN*rise,landing) or landing.get_normal().y<BANK_NORMAL: return false
	var top: float = (over.origin+landing.get_travel()).y
	# Only ground the body could stand on, higher than its feet: a bank, or
	# a shallow shelf.
	if player.water_level-top>=STAND_DEPTH or top-at.origin.y<=PlayerStep.STEP_MIN: return false
	var vertical := sqrt(2.0*player.GRAVITY*(top-at.origin.y+KICK_CLEARANCE))
	if not player.jump.kick(vertical,heading*player.walk_speed()*KICK_SPEED_SHARE): return false
	leave()
	pushing = true
	return true

func _enter() -> void:
	# Into the water: what held it on the ground is gone, a jump or a fall
	# ends in the water (no landing, no fall: the water takes it).
	player.fall_watch.forget()
	player.wedged = false
	if player.jump_active:
		player.jump_phase = PlayerPhases.Jump.NONE
		player.jump_motion = Vector3.ZERO
	player.fall_watch.reset_state()
	active = true

## The height of the ground ahead along the body's way while it lies under
## the surface `level`, else NAN (no way wanted; a bank over the water reads
## as no ground: it is pushed onto, never ridden or stood up to).
func _ground_ahead(level: float) -> float:
	var wanted: Vector3 = player.desired_motion
	if wanted.length_squared()<PlayerStep.MIN_MOTION_SQ: return NAN
	var ahead: Vector3 = player.global_position+Vector3(wanted.x,0.0,wanted.z).normalized()*player.BODY_RADIUS*AHEAD_SHARE
	var ground := _ground_under(ahead,level)
	return ground if ground<level else NAN

## The height of the ground under `at`, read down from the surface
## (`level` - GROUND_REACH when none lies within reach; ground over the
## surface is not met, the ray starts inside it).
func _ground_under(at: Vector3, level: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x,level,at.z),Vector3(at.x,level-GROUND_REACH,at.z),GROUND_MASK,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return level-GROUND_REACH if hit.is_empty() else (hit.position as Vector3).y
