class_name PlayerJump
extends RefCounted
## The player's jump, moved out of player.gd (2026-10-10, player simulation
## plan P6): its start, the crouch on the ground before the impulse and the
## landing. Movement code, moved as it was. The body owns the state
## (jump_phase, jump_state, jump_motion and the timers); the airborne poses
## are PlayerAirPoses'.
## Reads: whether the body may act and is grounded, its velocity and the
## motion the tick wants (the take-off direction), the sprint and its
## stamina, the jump clip's phases.
## Writes: jump_phase, jump_state, jump_motion, the timers and the cooldown,
## the vertical speed (the impulse), the ground speed at a landing without
## input, the sprite's jump clip at the start.
## Order: `start` (and `kick`, out of deep water) acts with the tick's
## intent, before the tick; `wind_up` runs after the shove and before
## gravity; `land` after the fall update and before the fall is watched.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
const VELOCITY := 7.0
# Recovery after landing. Without it a held Space key retriggers on the first
# grounded frame and the character chain-hops.
const COOLDOWN := 0.15
## Frame layout of jump clips without registry "clip_phases": 0-3 timed take-off,
## 4 held while rising, 5 held while falling, 6-7 landing (the original contract).
const LEGACY_PHASES := {"takeoff":[0,3],"rise_hold":4,"fall_hold":5,"landing":[6,7]}

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

func start() -> bool:
	if not player.controls_enabled or player.action_locked or player.sitting or player.status.staggered or player.jump_active or player.jump_landing or player.jump_cooldown>0.0 or not player.grounded() or not player.has_directional_clip("jump"):
		return false
	player.jump_phase = PlayerPhases.Jump.AIR
	player.jump_pose_elapsed = 0.0
	player.jump_state = "sprint_jump" if player.sprinting() and Vector2(player.velocity.x,player.velocity.z).length()>player.walk_speed() and player.has_directional_clip("sprint_jump") and player.spend_stamina(PlayerVitalsState.SPRINT_JUMP_COST) else "jump"
	# Take off along the intended direction: a player pressed against a step
	# (eased velocity ~0) still jumps up onto it instead of straight up.
	var eased: Vector2 = player.status.without_push(Vector2(player.velocity.x,player.velocity.z))
	var current: Vector3 = Vector3(eased.x,0,eased.y)
	player.jump_motion = player.desired_motion if player.desired_motion.length()>current.length() else current
	# A clip with a ground phase crouches first; the impulse follows in
	# wind_up once that crouch has played (or the ground vanishes).
	if phases().has("ground"): player.jump_phase = PlayerPhases.Jump.WINDUP
	player.jump_windup_elapsed = 0.0
	if not player.jump_windup:
		player.velocity.y = VELOCITY
	player.play_directional_state(player.jump_state,1.0)
	player.visual.pause()
	return true

## A push out of deep water onto a bank (PlayerSwim, user 2026-10-23): the
## jump without its crouch, with the impulse `vertical` (m/s) that clears
## the bank and the take-off `motion` (m/s) toward it.
func kick(vertical: float, motion: Vector3) -> bool:
	if not player.controls_enabled or player.action_locked or player.status.staggered or player.jump_active or player.jump_landing or player.jump_cooldown>0.0 or not player.has_directional_clip("jump"):
		return false
	player.jump_phase = PlayerPhases.Jump.AIR
	player.jump_pose_elapsed = 0.0
	player.jump_windup_elapsed = 0.0
	player.jump_state = "jump"
	player.jump_motion = motion
	player.velocity.y = vertical
	player.play_directional_state(player.jump_state,1.0)
	player.visual.pause()
	return true

## The crouch before the impulse (only clips with a "ground" phase): the
## impulse follows once it has played, or when the ground vanishes.
func wind_up(delta: float) -> void:
	if not player.jump_windup: return
	player.jump_windup_elapsed += delta
	if player.jump_windup_elapsed>=ground_seconds() or not player.grounded():
		player.jump_phase = PlayerPhases.Jump.AIR
		player.jump_pose_elapsed = 0.0
		player.velocity.y = VELOCITY

## The body came down from its jump: the landing begins.
func land() -> void:
	if not (player.jump_active and not player.jump_windup and player.grounded() and player.velocity.y<=0.0): return
	if not player.move_input:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
	player.jump_motion = Vector3.ZERO
	player.jump_cooldown = COOLDOWN
	player.jump_phase = PlayerPhases.Jump.LANDING
	player.jump_landing_elapsed = 0.0

## The frame layout of the running jump's clip.
func phases() -> Dictionary:
	var layout := AssetCatalog.clip_phases("characters",_character,player.jump_state)
	return layout if not layout.is_empty() else LEGACY_PHASES

func ground_seconds() -> float:
	var layout := phases()
	return player.phase_seconds(player.jump_state+"_"+player.facing,layout.ground) if layout.has("ground") and player.visual!=null else 0.0
