class_name PlayerTumble
extends RefCounted
## A fall that costs half the figure's health or more throws it onto its
## back (user 2026-10-08): it goes down as it does when it dies, lies for a
## moment and gets up again, the same clip run backwards, about 1.2 s in
## all. The body is held meanwhile (action_locked, no drift). The session
## decides the fall's damage (FallDamage); this only shows it and yields to
## a death (PlayerFate.die).

const CLIP := "death"
## The clip runs at this pace (it is thrown down, it does not sink: 0.55 s
## each way), and the figure lies this long (s) beyond the clip's own last
## pose before it gets up.
const PACE := 2.0
const LIE_SECONDS := 0.1
enum Phase {NONE,FALLING,LYING,RISING}

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var phase := Phase.NONE
var _elapsed := 0.0

func _init(owner: CharacterBody3D) -> void:
	player = owner

func active() -> bool:
	return phase!=Phase.NONE

## The figure goes down where it landed.
func begin() -> void:
	if active() or player.fate.active(): return
	player.strike.finish()
	player.cast.finish()
	player.stop_sitting()
	player.clips.interrupt()
	player.fall_watch.reset_state()
	if player.jump_landing: player.jump_phase = PlayerPhases.Jump.NONE
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	player.jump_motion = Vector3.ZERO
	if not player.moves.play(CLIP,PACE): return
	player.action_locked = true
	phase = Phase.FALLING
	_elapsed = 0.0

## Called every physics frame while active.
func update(delta: float) -> void:
	_elapsed += delta
	match phase:
		Phase.FALLING:
			if player.moves.clip_done():
				phase = Phase.LYING
				_elapsed = 0.0
		Phase.LYING:
			if _elapsed>=LIE_SECONDS:
				phase = Phase.RISING
				player.moves.play(CLIP,PACE,true)
		Phase.RISING:
			if player.moves.clip_done(): end()

## Back to normal play (also when the figure dies or is reset).
func end() -> void:
	if not active(): return
	phase = Phase.NONE
	player.action_locked = false
