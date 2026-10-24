class_name PlayerUnstuck
extends RefCounted
## The fail-safe for a body caught in the world (movement package II, user
## 2026-10-23; "bruchsicher", user 2026-10-14): a body that has not moved for
## STUCK_SECONDS while its input asks it to, and that is wedged or overlaps
## what it collides with, hops onto the nearest free place along a short
## arc with the step hop's clip. A body that walks into a wall is neither
## wedged nor overlapping: it never hops. A wedged body hops no higher than
## a step and never past a cliff's rail; an overlapping one (a state no walk
## should reach) takes the nearest free place within REACH_UP and under the
## ceiling. Moved anywhere by another hand during the hop (a passage, a
## ladder, a respawn), it gives the hop up (PlayerFall.forget).
## Reads the body's input, phases and place and the physics space; writes,
## while it hops, the body's place, velocity, step phase and support.

## How long a caught body asks to move without moving before it hops (s),
## and what counts as not moving in a tick (m).
const STUCK_SECONDS := 0.5
const STILL_METRES := 0.002
## The places tried: rings round the body (m), DIRECTIONS on each, the
## first along the input; ground is read from the highest the body may
## reach down to REACH_DOWN under it.
const RINGS: Array[float] = [0.4,0.7,1.0,1.4]
const DIRECTIONS := 12
const REACH_UP := 2.0
const REACH_DOWN := 0.6
## What a place stands on, and how upright.
const FLOOR_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
const FLOOR_NORMAL := 0.7
## The hop: its top over the higher end (m) and its length (s).
const HOP_CLEARANCE := 0.25
const HOP_SECONDS := 0.35
## The body's height when its shape tells none (m).
const BODY_HEIGHT := 1.6

## The owning player (player.gd has no class_name, so it stays untyped).
var player
## Hops made (tests read it).
var hops := 0
var _still := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
# Seconds into the running hop; below zero while none runs.
var _elapsed := -1.0

func _init(owner: CharacterBody3D) -> void:
	player = owner

func hopping() -> bool:
	return _elapsed>=0.0

## Ends a running hop and the count (a reset, a respawn, a scripted move).
func reset() -> void:
	_elapsed = -1.0
	_still = 0.0

## After the body's own move from `before`: counts the time it asked to move
## and did not, and starts the hop once it is caught.
func watch(before: Vector3, delta: float) -> void:
	if not _may():
		_still = 0.0
		return
	if player.global_position.distance_to(before)>=STILL_METRES:
		_still = 0.0
		return
	_still += delta
	if _still<STUCK_SECONDS: return
	# Checked once per STUCK_SECONDS: a body pressed into a wall stays unchecked between.
	_still = 0.0
	var overlapping := PlayerStep.overlaps(player,player.global_position)
	if not (overlapping or player.wedged): return
	var found := _free_place(REACH_UP if overlapping else PlayerStep.STEP_UP,not overlapping)
	if found.is_empty(): return
	_from = player.global_position
	_to = found.place
	_elapsed = 0.0
	hops += 1
	if player.steps.hop_available():
		player.step_phase = PlayerPhases.Step.HOP
		player.step_hop_elapsed = 0.0

## Instead of the body's move while it hops: it follows the arc from where
## it was caught to the free place, a parabola whose top lies HOP_CLEARANCE
## over the higher end; it lands with the step's landing.
func fly(delta: float) -> void:
	_elapsed += delta
	player.step_hop_elapsed += delta
	var share := clampf(_elapsed/HOP_SECONDS,0.0,1.0)
	var top := maxf(_from.y,_to.y)+HOP_CLEARANCE
	var control := 2.0*top-0.5*(_from.y+_to.y)
	var at := _from.lerp(_to,share)
	at.y = (1.0-share)*(1.0-share)*_from.y+2.0*share*(1.0-share)*control+share*share*_to.y
	player.velocity = (at-player.global_position)/delta
	player.global_position = at
	if share<1.0: return
	# A rescue is no fall; it ends the hop.
	player.fall_watch.forget()
	player.velocity = Vector3.ZERO
	player.support_y = _to.y
	if player.step_hop_active:
		player.step_phase = PlayerPhases.Step.LAND
		player.step_land_elapsed = 0.0

func _may() -> bool:
	return player.move_input and player.controls_enabled and not (player.action_locked or player.sitting or player.scripted
		or player.status.staggered or player.jump_active or player.step_hop_active or player.fate.active() or player.swim.active)

## The nearest free place on ground round the body: {"place": Vector3}, or
## empty. `up`: how much higher than the body it may lie (m); `railed`: a
## cliff's rail holding the way toward it rules it out.
func _free_place(up: float, railed: bool) -> Dictionary:
	var at: Vector3 = player.global_position
	var wanted: Vector3 = player.desired_motion
	var first := atan2(wanted.z,wanted.x) if wanted.length_squared()>PlayerStep.MIN_MOTION_SQ else 0.0
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	# Never through a ceiling: the room over the body bounds how high it reaches.
	var height := _body_height()
	var over := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*height,at+Vector3.UP*(height+up),FLOOR_MASK,[player.get_rid()]))
	if not over.is_empty(): up = minf(up,(over.position as Vector3).y-at.y-height)
	for ring: float in RINGS:
		for turn in range(DIRECTIONS):
			# Along the input first, then alternately to either side of it.
			var step := ceili(turn/2.0)*(1 if turn%2==1 else -1)
			var angle := first+float(step)*TAU/float(DIRECTIONS)
			var way := Vector3(cos(angle),0.0,sin(angle))*ring
			var column := at+way
			if column.x<player.bounds.x or column.x>player.bounds.y or column.z<player.bounds.z or column.z>player.bounds.w: continue
			var query := PhysicsRayQueryParameters3D.create(column+Vector3.UP*up,column+Vector3.DOWN*REACH_DOWN,FLOOR_MASK,[player.get_rid()])
			var hit := space.intersect_ray(query)
			if hit.is_empty() or (hit.normal as Vector3).y<FLOOR_NORMAL: continue
			var place: Vector3 = hit.position
			if PlayerStep.overlaps(player,place): continue
			if railed and CliffRails.blocks(player,way): continue
			return {"place":place}
	return {}

func _body_height() -> float:
	var owners: PackedInt32Array = player.get_shape_owners()
	if owners.is_empty(): return BODY_HEIGHT
	var capsule := player.shape_owner_get_shape(owners[0],0) as CapsuleShape3D
	return capsule.height if capsule!=null else BODY_HEIGHT
