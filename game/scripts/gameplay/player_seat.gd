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
## The edge may lie this far ahead of the feet.
const EDGE_REACH := 0.55
const EDGE_PROBE_STEP := 0.1
const EDGE_PROBE_LIFT := 0.5
## Deep enough for the deepest dig (A4.8: 16 m); no hit at all is no edge.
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
	var wanted := "sit_edge" if edge>=0.0 else ("rest" if night>=REST_NIGHT_FROM or _tired>0.0 else "sit")
	if not _has(wanted+"_down") or not _has(wanted) or not _has(UP_CLIPS[wanted]):
		return false
	variant = wanted
	phase = Phase.DOWN
	_elapsed = 0.0
	_stand_queued = false
	player.body_sound.emit(&"sit")
	player.visual.position = player.movement_vector(OctantFacing.screen_vector(player.facing),false).normalized()*edge if edge>0.0 else Vector3.ZERO
	return true

## Starts standing up (movement input or the sit key again).
func stand() -> void:
	if phase==Phase.DOWN:
		_stand_queued = true
	elif phase==Phase.HOLD:
		phase = Phase.UP
		_elapsed = 0.0
		player.body_sound.emit(&"rise")

## Ends at once (scripted states, sleep, tool actions take the body).
func clear() -> void:
	phase = Phase.NONE
	variant = ""
	if player.visual!=null: player.visual.position = Vector3.ZERO

## Shows the current frame; false once the up clip has played (sitting ends).
func update(delta: float) -> bool:
	_elapsed += delta
	match phase:
		Phase.DOWN:
			if _play_once(variant+"_down"): return true
			phase = Phase.UP if _stand_queued else Phase.HOLD
			_elapsed = 0.0
			if _stand_queued: player.body_sound.emit(&"rise")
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

## Distance to a drop straight ahead within EDGE_REACH, or -1 without one.
func _edge_ahead() -> float:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var forward: Vector3 = player.movement_vector(OctantFacing.screen_vector(player.facing),false).normalized()
	var feet: Vector3 = player.global_position
	var last_solid := 0.0
	var distance := EDGE_PROBE_STEP
	while distance<=EDGE_REACH+0.001:
		var probe := feet+forward*distance
		var query := PhysicsRayQueryParameters3D.create(probe+Vector3.UP*EDGE_PROBE_LIFT,probe+Vector3.DOWN*EDGE_PROBE_DEPTH,
			PhysicsLayers.GROUND|PhysicsLayers.CLIFFS|PhysicsLayers.STRUCTURES,[player.get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return -1.0   # nothing below (not resident): no edge
		if (hit.position as Vector3).y<feet.y-EDGE_MIN_DROP:
			return last_solid
		if (hit.position as Vector3).y>feet.y+EDGE_PROBE_LIFT*0.5:
			return -1.0   # a wall ahead, no drop
		last_solid = distance
		distance += EDGE_PROBE_STEP
	return -1.0

func _has(state: String) -> bool:
	return player.visual.sprite_frames.has_animation(state+"_"+player.facing)
