class_name PlayerFate
extends RefCounted
## Death and respawn of the player's figure (user 2026-09-30): the death
## clip, then the figure dissolves into rift pixels in steps (the sparks come
## from PlayerBodyFx on the "dissolve" event) and stays gone. The session
## respawns the body on its own timer and calls `arrive`: the figure
## assembles from rift pixels ("assemble") and plays the respawn clip. The
## body is held meanwhile (action_locked, no drift). The vitals authority
## decides the death and the session the respawn; this only follows them.

## Stepped dissolve and assembly (no smooth fade in the pixel look).
const DISSOLVE_SECONDS := 0.6
const ASSEMBLE_SECONDS := 0.4
const FADE_STEPS := 4
enum Phase {NONE,DYING,DISSOLVING,GONE,ARRIVING,RESPAWNING}

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var phase := Phase.NONE
var _elapsed := 0.0
var _clip_playing := false

func _init(owner: CharacterBody3D) -> void:
	player = owner

func active() -> bool:
	return phase!=Phase.NONE

## The body collapses where it stands.
func die() -> void:
	if active(): return
	player.tumble.end()
	player.strike.finish()
	player.cast.finish()
	player.stop_sitting()
	player.clips.interrupt()
	_hold()
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	player.jump_motion = Vector3.ZERO
	phase = Phase.DYING if player.play_directional_state("death",1.0) else Phase.GONE
	if phase==Phase.GONE: player.set_figure_dissolve(1.0)

## The respawn moved the body: the figure assembles on its next physics frame
## (the base waits for ground first).
func arrive() -> void:
	_hold()
	player.set_figure_dissolve(1.0)
	phase = Phase.ARRIVING

## Called every physics frame while active.
func update(delta: float) -> void:
	_elapsed += delta
	match phase:
		Phase.DYING:
			if not player.visual.is_playing():
				phase = Phase.DISSOLVING
				_elapsed = 0.0
				player.body_event.emit(&"dissolve")
		Phase.DISSOLVING:
			player.set_figure_dissolve(_step(_elapsed/DISSOLVE_SECONDS))
			if _elapsed>=DISSOLVE_SECONDS: phase = Phase.GONE
		Phase.ARRIVING:
			phase = Phase.RESPAWNING
			_elapsed = 0.0
			player.body_event.emit(&"assemble")
			_clip_playing = player.play_directional_state("respawn",1.0)
		Phase.RESPAWNING:
			player.set_figure_dissolve(1.0-_step(_elapsed/ASSEMBLE_SECONDS))
			if _elapsed>=ASSEMBLE_SECONDS and not (_clip_playing and player.visual.is_playing()):
				end()

## Back to normal play (also on a reset).
func end() -> void:
	phase = Phase.NONE
	player.action_locked = false
	player.set_figure_dissolve(0.0)

func _hold() -> void:
	player.action_locked = true
	_elapsed = 0.0

## A fraction snapped to FADE_STEPS steps.
static func _step(fraction: float) -> float:
	return clampf(floorf(fraction*FADE_STEPS)/FADE_STEPS,0.0,1.0)
