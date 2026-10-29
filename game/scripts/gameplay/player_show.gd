class_name PlayerShow
extends RefCounted
## Step 6 of the player's tick (split out of player.gd 2026-10-24): who owns
## the sprite this tick (a fate, a tumble, a ledge climb, a flight, a glide, the air
## poses, the seat, the
## strike, the cast, the stagger, or the gait with its overlays), and the
## feet set down where the pose shown has them.
## Reads the body's phases and this tick's move; writes the sprite's clip,
## `sitting` once a seat lets go, and the feet.

## Sprinting shows the run once the body is this much faster than a walk
## (and from a stand, and for as long as the run is shown).
const RUN_FROM_PACE := 1.15
## How far off the ground the feet count while the body is in the air (m).
const AIR_FEET_LIFT := 1.0

## The owning player (player.gd has no class_name, so it stays untyped).
var player
# The feet were off the ground last step (they set down again without a footfall).
var _feet_lifted := true

func _init(owner: CharacterBody3D) -> void:
	player = owner

## Who owns the sprite this tick: `moved` is the body's move this tick,
## `actual` its real velocity after it, `moving` whether that counts as
## moving.
func sprite(delta: float, moved: Vector3, actual: Vector3, moving: bool) -> void:
	# Jumps, falls, hops, sleep and sitting own the sprite: the clip
	# layer starts fresh when locomotion returns.
	if player.jump_active or player.jump_landing or player.fall_active or player.fall_landing or player.step_hop_active \
			or player.step_land_active or player.sitting or player.action_locked or player.status.staggered \
			or player.ledge.active() or player.glide.active or player.flight.active or player.flight.catching or player.flight.landing>=0.0:
		player.clips.interrupt()
	if not player.ledge.active(): player.air_poses.end_ledge()
	if player.fate.active():
		player.fate.update(delta)
	elif player.tumble.active():
		player.tumble.update(delta)
	elif player.ledge.active():
		player.air_poses.ledge()
	elif player.flight.active:
		player.air_poses.flight()
	elif player.flight.catching and player.flight.flaring():
		player.air_poses.flare()
	elif player.flight.landing>=0.0 and player.air_poses.flight_land(delta):
		pass   # the flight's touch-down plays out (PlayerAirPoses ends it)
	elif player.glide.active:
		player.air_poses.glide()
	elif player.jump_active or player.jump_landing:
		player.air_poses.jump(delta)
	elif player.fall_active or player.fall_landing:
		player.air_poses.fall(delta)
	elif player.step_hop_active or player.step_land_active:
		player.air_poses.step(delta)
	elif player.sitting:
		if not player.seat.update(delta):
			player.sitting = false
	elif player.strike.active:
		pass   # the strike clip plays out (PlayerStrike ends it)
	elif player.cast.active:
		# A charge's hold (and its walk) is shown by the cast; a timed clip plays out.
		player.cast.show(delta,moved,Vector2(actual.x,actual.z).length(),moving and player.move_input)
	elif player.status.staggered and player.play_directional_state("stagger",1.0):
		pass   # stunned: the stagger loop (StatusFeedback circles the stars)
	elif not player.action_locked:
		# The gait under the feet while the key is held and the body moves. A
		# sprint out of a walk shows the run only once the body is actually
		# faster than a walk; a reversal or a slowed body keeps the run.
		var pace := Vector2(actual.x,actual.z).length()
		var fast: bool = player.sprinting() and (pace>player.walk_speed()*RUN_FROM_PACE or player.stride.state()!="walk")
		var role: String = player.clips.gait_state(player.gait,fast) if moving and player.move_input else ""
		var walking: bool = player.stride.walk(delta,moved,role,player.facing,pace)
		var state: String = player.stride.state() if walking else (role if not role.is_empty() else player.clips.idle_state(player.gait))
		# An overlay (a gesture, an idle variant) shows over the figure's gait or stance.
		if not player.clips.present(state,delta) and not walking:
			var animation: String = player.directional_animation(state)
			if player.visual.animation!=animation or not player.visual.is_playing():
				player.visual.play(animation)
			player.visual.speed_scale = 1.0

## The feet where the pose shown has them: each sets down by itself (its
## print, its dust or splash, the surface's step). In the air, seated or
## afloat they touch nothing, and they come back down without a footfall
## (the landing has its own sound, FootstepDust).
func feet() -> void:
	if player.feet==null: return
	var airborne: bool = not player.grounded() or player.jump_active or player.step_hop_active
	var standing: bool = player.visual.visible and not player.sitting and not player.gait in player.NO_FEET_GAITS
	var heading := CardinalFacing.screen_to_world(OctantFacing.screen_vector(player.stride.shown_facing))
	player.feet.place(player.stride.foot_spots(),_floor_y,heading,standing,_feet_lifted,AIR_FEET_LIFT if airborne else 0.0)
	_feet_lifted = airborne or not standing

## The ground under a foot: the floor the body stands on (the feet are a step apart at most).
func _floor_y(_x: float, _z: float) -> float:
	return player.global_position.y
