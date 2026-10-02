class_name PlayerSeat
extends RefCounted
## Sitting down on the spot (sit key; user 2026-09-30). Three variants:
## the ground sit, the rest (knees hugged; at night or after a long sprint)
## and the edge sit (hips on a drop just ahead, the legs dangle over it).
## Each plays <variant>_down, holds the loop and stands up through its up
## clip; the body stays blocked (Player.sitting) until the up clip is done.
## The edge sit shifts only the sprite onto the edge, never the body.

## The rest replaces the ground sit from this night factor on.
const REST_NIGHT_FROM := 0.5
## Sprinting this long without a break tires the player...
const TIRED_SPRINT_SECONDS := 6.0
## ...and the rest stays the chosen sit for this long after it.
const TIRED_SECONDS := 20.0
## A drop at least this deep counts as an edge to sit on.
const EDGE_MIN_DROP := 0.75
## The edge may lie this far ahead of the feet (cliff rims step down before
## the drop: measured 0.4-0.7 m on mountain cliffs, 2026-09-30).
const EDGE_REACH := 1.0
const EDGE_PROBE_STEP := 0.1
const EDGE_PROBE_LIFT := 0.5
## Rim steps down to this depth still carry the seat (the lip before the drop).
const EDGE_LIP_STEP := 0.3
## Ground rising more than this ahead is a slope or wall, no edge.
const EDGE_WALL_RISE := 0.25
const EDGE_PROBE_DEPTH := 17.0
const UP_CLIPS := {"sit":"sit_up","rest":"sit_up","sit_edge":"sit_edge_up"}
enum Phase {NONE,DOWN,HOLD,UP}

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
var variant := ""
var phase := Phase.NONE
var night := 0.0
## Where the figure sits relative to the body (the edge sit's lip); the
## Player applies it to the sprite.
var offset := Vector3.ZERO
var _elapsed := 0.0
# Stand requested while still sitting down: the up clip follows the down clip.
var _stand_queued := false
var _sprint_streak := 0.0
var _tired := 0.0

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

## Tracks sprinting every physics frame (the rest after a long sprint).
func track_sprint(delta: float, sprinting: bool) -> void:
	_sprint_streak = _sprint_streak+delta if sprinting else 0.0
	if _sprint_streak>=TIRED_SPRINT_SECONDS: _tired = TIRED_SECONDS
	_tired = maxf(0.0,_tired-delta)

## Chooses the variant and starts sitting down; false when no clip fits.
func begin() -> bool:
	var edge := _edge_ahead()
	var wanted := "sit_edge" if not edge.is_empty() else ("rest" if night>=REST_NIGHT_FROM or _tired>0.0 else "sit")
	if not _has(wanted+"_down") or not _has(wanted) or not _has(UP_CLIPS[wanted]):
		return false
	variant = wanted
	phase = Phase.DOWN
	_elapsed = 0.0
	_stand_queued = false
	player.body_event.emit(&"sit")
	# The hips sit on the lip: the sprite moves there (offset), the body stays.
	offset = _forward(player.facing)*float(edge[0])+Vector3.UP*float(edge[1]) if not edge.is_empty() else Vector3.ZERO
	return true

## Starts standing up (movement input or the sit key again).
func stand() -> void:
	if phase==Phase.DOWN:
		_stand_queued = true
	elif phase==Phase.HOLD:
		phase = Phase.UP
		_elapsed = 0.0
		player.body_event.emit(&"rise")

## Ends at once (scripted states, sleep, tool actions take the body).
func clear() -> void:
	phase = Phase.NONE
	variant = ""
	offset = Vector3.ZERO

## Shows the current frame; false once the up clip has played (sitting ends).
func update(delta: float) -> bool:
	_elapsed += delta
	match phase:
		Phase.DOWN:
			if _play_once(variant+"_down"): return true
			phase = Phase.UP if _stand_queued else Phase.HOLD
			_elapsed = 0.0
			if _stand_queued: player.body_event.emit(&"rise")
			return update(0.0)
		Phase.HOLD:
			player.play_directional_state(variant,1.0)
			return true
		Phase.UP:
			if _play_once(UP_CLIPS[variant]): return true
	clear()
	return false

## Plays a one-shot clip by elapsed time; false once it is over.
func _play_once(state: String) -> bool:
	var clip: String = state+"_"+player.facing
	var remaining := _elapsed
	for index in range(player.visual.sprite_frames.get_frame_count(clip)):
		var seconds: float = player.clip_frame_seconds(clip,index)
		if remaining<seconds:
			if player.visual.animation!=clip: player.visual.animation = clip
			player.visual.pause()
			player.visual.set_frame_and_progress(index,0.0)
			return true
		remaining -= seconds
	return false

## The seat on a drop ahead: [distance, lip height relative to the feet], or
## [] without one. The facing is tried first, then its two neighbouring
## octants (the sitter turns to the drop found).
func _edge_ahead() -> Array:
	var index := OctantFacing.DIRECTIONS.find(player.facing)
	for turn: int in [0,-1,1]:
		var facing: String = OctantFacing.DIRECTIONS[posmod(index+turn,8)]
		var edge := _edge_along(facing)
		if not edge.is_empty():
			player.facing = facing
			return edge
	return []

func _edge_along(facing: String) -> Array:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var forward := _forward(facing)
	var feet: Vector3 = player.global_position
	var seat := [0.0,0.0]
	var distance := 0.0
	while distance<=EDGE_REACH+0.001:
		var probe := feet+forward*distance
		var query := PhysicsRayQueryParameters3D.create(probe+Vector3.UP*EDGE_PROBE_LIFT,probe+Vector3.DOWN*EDGE_PROBE_DEPTH,
			PhysicsLayers.GROUND|PhysicsLayers.CLIFFS|PhysicsLayers.STRUCTURES,[player.get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return []   # nothing below (not resident): no edge
		var rise := (hit.position as Vector3).y-feet.y
		if rise>EDGE_WALL_RISE:
			return []   # a slope or wall ahead
		if rise<=-EDGE_MIN_DROP:
			return seat
		if rise>=-EDGE_LIP_STEP:
			seat = [distance,rise]
		distance += EDGE_PROBE_STEP
	return []

func _forward(facing: String) -> Vector3:
	return player.movement_vector(OctantFacing.screen_vector(facing),false).normalized()

func _has(state: String) -> bool:
	return player.visual.sprite_frames.has_animation(state+"_"+player.facing)
