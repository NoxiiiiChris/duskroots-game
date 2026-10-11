class_name PlayerScriptedMoves
extends RefCounted
## The moves that take the player's body out of its own physics, moved out
## of player.gd (2026-10-10, player simulation plan P6):
##   * scripted moves (A4.5: bed, seat, rope ladder; user pose approval
##     2026-09-28): BaseController places the body and plays the approved
##     clips (lie_down, sleep, get_up, climb, climb_exit, the chair's). The
##     body's physics rests (PlayerStillness.SCRIPTED) and every other
##     action is held (action_locked) from `begin` to `end`;
##   * the animation showcase (the laboratory): one clip on a body that
##     stands still, its physics running.
## The body owns the state (scripted, showcase_active, showcase_clip); this
## writes it, the body's place and velocity and the sprite's clip. Nothing
## here runs inside the body's tick: the base drives a scripted move per
## drawn frame while the tick rests, and the tick shows the showcase's clip.

## The owning player (player.gd has no class_name, so it stays untyped).
var player

func _init(owner: CharacterBody3D) -> void:
	player = owner

func begin(at: Vector3, face: String) -> void:
	# Before the lock: ending a strike or a sit releases action_locked.
	player.strike.finish()
	player.stop_sitting()
	player.clips.interrupt()
	player.scripted = true
	player.action_locked = true
	player.velocity = Vector3.ZERO
	player.fall_watch.forget()
	player.stillness.hold_physics(PlayerStillness.SCRIPTED)
	player.position = at
	player.facing = face

## Plays a directional clip of the scripted state; `backwards` for climbing
## down; speed 0 holds the current pose.
func play(state: String, speed: float = 1.0, backwards: bool = false) -> bool:
	var clip: String = player.directional_animation(state)
	if player.visual==null or player.visual.sprite_frames==null or not player.visual.sprite_frames.has_animation(clip): return false
	if speed<=0.0:
		if player.visual.animation!=clip: player.visual.play(clip)
		player.visual.speed_scale = 0.0
		return true
	player.visual.speed_scale = speed
	# Same clip: play()/play_backwards() resume from the current frame.
	if backwards: player.visual.play_backwards(clip)
	else: player.visual.play(clip)
	return true

## Last frame reached of a one-shot scripted clip.
func clip_done() -> bool:
	return player.visual!=null and not player.visual.is_playing()

func end(at: Vector3) -> void:
	player.scripted = false
	player.action_locked = false
	player.position = at
	player.velocity = Vector3.ZERO
	player.figure.set_depth_radius(player.SPRITE_DEPTH_RADIUS)
	player.stillness.release_physics(PlayerStillness.SCRIPTED)
	# The physics (and with it the clip layer) paused: start it fresh.
	player.clips.interrupt()
	player.play_directional_state("idle",1.0)

func open_showcase(clip: String) -> bool:
	if player.visual==null or player.visual.sprite_frames==null or not player.visual.sprite_frames.has_animation(clip):
		return false
	# The laboratory owns only transient presentation state. Entering it always
	# leaves gameplay actions in a clean local state and never touches DuskrootWorld.
	player.strike.finish()
	player.seat.clear()
	player.action_locked = false
	player.jump_phase = PlayerPhases.Jump.NONE
	player.reset_fall_state()
	player.sitting = false
	player.showcase_active = true
	player.showcase_clip = clip
	player.velocity = Vector3.ZERO
	player.visual.speed_scale = 1.0
	player.visual.play(clip)
	player.visual.set_frame_and_progress(0,0)
	return true

func close_showcase() -> void:
	if not player.showcase_active:
		return
	player.showcase_active = false
	player.showcase_clip = ""
	player.play_directional_state("idle",1.0)
