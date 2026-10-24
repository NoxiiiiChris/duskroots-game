class_name PlayerStrike
extends RefCounted
## The strike combo of the rift tool's fight mode (user 2026-09-30; replaces
## the old punch): alternating hands, each strike a stepped clip whose
## "contact" frame releases the element slash and its hit (the release
## callable, called with the hand) and whose "cancel" frame hands the body
## back: from there movement or the next strike cuts it short. The body stops
## for the strike. Missing clips fail closed (no strike, no release).

const FIRST_HAND := "right"

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
var active := false
var hand := ""
var direction := ""
var next_hand := FIRST_HAND
var _elapsed := 0.0
var _release := Callable()
# Phase times of the running strike (seconds from its start).
var _contact_at := 0.0
var _cancel_at := 0.0

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

func clip() -> String:
	return "strike_"+hand+"_"+direction

func start(world_direction: Vector3, release: Callable) -> bool:
	if not player.controls_enabled or not player.is_on_floor() or player.jump_active or player.jump_landing \
			or player.fall_active or player.fall_landing or player.step_hop_active or player.step_land_active \
			or player.sitting or player.scripted or player.status.staggered or (player.cast!=null and player.cast.active):
		return false
	if player.action_locked and not (active and not locked()):
		return false
	if not world_direction.is_finite() or Vector2(world_direction.x,world_direction.z).length_squared()<=0.0001:
		return false
	var facing: String = player.facing_for_world_direction(world_direction)
	var state := "strike_"+next_hand
	var frames: SpriteFrames = player.visual.sprite_frames if player.visual!=null else null
	if frames==null or not frames.has_animation(state+"_"+facing) or frames.get_animation_loop(state+"_"+facing) \
			or not _phases(state).has("contact") or not _phases(state).has("cancel"):
		return false
	finish()
	player.facing = facing
	direction = facing
	hand = next_hand
	next_hand = "left" if hand=="right" else "right"
	active = true
	player.action_locked = true
	_elapsed = 0.0
	_contact_at = player.phase_seconds(clip(),[0,int(_phases(state).contact)-1])
	_cancel_at = player.phase_seconds(clip(),[0,int(_phases(state).cancel)-1])
	_release = release
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	player.clips.interrupt()
	player.visual.speed_scale = 1.0
	player.visual.stop()
	player.visual.play(clip())
	player.visual.set_frame_and_progress(0,0)
	return true

## Before the "cancel" frame the strike holds the body.
func locked() -> bool:
	return active and _elapsed<_cancel_at

func update(delta: float, move_input: bool) -> void:
	if not active: return
	# A jump, a sit or a scripted state took the sprite: the strike is over.
	if player.visual.animation!=clip():
		finish()
		return
	_elapsed += delta
	if _release.is_valid() and _elapsed>=_contact_at:
		var release := _release
		_release = Callable()
		release.call(hand)
	if not locked():
		player.action_locked = false
		if move_input: finish()

## Ends the strike; a strike cut short before its contact frame releases nothing.
func finish() -> void:
	if not active: return
	active = false
	player.action_locked = false
	hand = ""
	direction = ""
	_release = Callable()

func reset() -> void:
	finish()
	next_hand = FIRST_HAND

func _phases(state: String) -> Dictionary:
	return AssetCatalog.clip_phases("characters",_character,state)
