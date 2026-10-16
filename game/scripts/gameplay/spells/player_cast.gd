class_name PlayerCast
extends RefCounted
## The body's part of casting (spells v1, Documentation/plan/spells.md §3,
## §4, §7.1), built like PlayerStrike: a stepped cast clip whose "contact"
## frame releases the spell (the release callable, called with the hand) and
## whose "cancel" frame hands the body back. It owns the sprite while it runs
## (stride and overlays wait). A phase that roots holds the body through
## `action_locked` like the strike (the body's physics runs on: gravity,
## pushes); it never stops the body's tick.
##
## Fail closed: `ready_for` names what is missing before anything is paid
## (Codex 2026-10-16: the slash pays first and fires at once without a clip;
## a spell does neither). v1 casts the one-shot archetypes; the charge (in,
## hold, release) and the slow hold walk come with the spells that use them.

## The one-shot clip states per cast archetype; a flick alternates hands.
const FLICK := "cast_flick_"
const SLAM := "cast_slam"
const FIRST_HAND := "right"
## Archetypes this body can play today.
const ONE_SHOT: Array[String] = ["flick","slam"]
## Why a cast cannot start (RiftToolMagic shows it).
const NOT_NOW := "busy"
const NO_CLIP := "art"
const COMING := "coming"
## Where the spell leaves the body while no hand anchor is known: above the
## feet (m, the slash's height) and ahead of them toward the cast (m).
const HAND_M := 0.55
const HAND_AHEAD_M := 0.35

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
var active := false
var spec: SpellSpec
var hand := ""
var direction := ""
var next_hand := FIRST_HAND
var heading := Vector3.ZERO
var _state := ""
var _elapsed := 0.0
var _release := Callable()
var _contact_at := 0.0
var _cancel_at := 0.0

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

## The running clip's animation name.
func clip() -> String:
	return _state+"_"+direction

## "" when a cast of `cast_spec` toward `world_direction` can start now, else
## why not (NOT_NOW, NO_CLIP, COMING). Nothing is changed.
func ready_for(cast_spec: SpellSpec, world_direction: Vector3) -> String:
	if cast_spec==null or not cast_spec.cast in ONE_SHOT: return COMING
	if not player.controls_enabled or not player.is_on_floor() or player.jump_active or player.jump_landing \
			or player.fall_active or player.fall_landing or player.step_hop_active or player.step_land_active \
			or player.sitting or player.scripted or player.status.staggered or player.strike.active:
		return NOT_NOW
	if player.action_locked and not (active and not locked()): return NOT_NOW
	if not world_direction.is_finite() or Vector2(world_direction.x,world_direction.z).length_squared()<=0.0001: return NOT_NOW
	var state := _state_for(cast_spec)
	return "" if _playable(state,player.facing_for_world_direction(world_direction)) else NO_CLIP

## Starts the cast; false (and nothing changed) when `ready_for` refuses.
## `release` is called with the hand at the contact frame.
func begin(cast_spec: SpellSpec, world_direction: Vector3, release: Callable) -> bool:
	if not ready_for(cast_spec,world_direction).is_empty(): return false
	finish()
	spec = cast_spec
	heading = Vector3(world_direction.x,0.0,world_direction.z).normalized()
	_state = _state_for(cast_spec)
	direction = player.facing_for_world_direction(world_direction)
	player.facing = direction
	hand = next_hand if cast_spec.cast=="flick" else ""
	if cast_spec.cast=="flick": next_hand = "left" if next_hand=="right" else "right"
	active = true
	player.action_locked = cast_spec.move_in("release")==SpellSpec.ROOT
	_elapsed = 0.0
	_contact_at = player.phase_seconds(clip(),[0,int(_phases(_state).contact)-1])
	_cancel_at = player.phase_seconds(clip(),[0,int(_phases(_state).cancel)-1])
	_release = release
	if player.action_locked:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
	player.clips.interrupt()
	player.visual.speed_scale = 1.0
	player.visual.stop()
	player.visual.play(clip())
	player.visual.set_frame_and_progress(0,0)
	return true

## Before the "cancel" frame the cast holds the body (when it roots).
func locked() -> bool:
	return active and _elapsed<_cancel_at

## One physics tick (Player._read_held_input, beside the strike).
func update(delta: float, move_input: bool) -> void:
	if not active: return
	# A jump, a fall or a scripted state took the sprite: the cast is over.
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

## The world point the spell leaves the body from (the hand). Until the cast
## clips carry hand anchors, a point above the feet toward the cast.
func hand_point() -> Vector3:
	return player.global_position+Vector3.UP*HAND_M+heading*HAND_AHEAD_M

## Ends the cast; one cut short before its contact frame releases nothing.
func finish() -> void:
	if not active: return
	active = false
	player.action_locked = false
	hand = ""
	direction = ""
	_state = ""
	spec = null
	_release = Callable()

func reset() -> void:
	finish()
	next_hand = FIRST_HAND

func _state_for(cast_spec: SpellSpec) -> String:
	return FLICK+next_hand if cast_spec.cast=="flick" else SLAM

## The clip of `state` toward `facing` exists, plays once and names its phases.
func _playable(state: String, facing: String) -> bool:
	var frames: SpriteFrames = player.visual.sprite_frames if player.visual!=null else null
	var animation := state+"_"+facing
	return frames!=null and frames.has_animation(animation) and not frames.get_animation_loop(animation) \
		and _phases(state).has("contact") and _phases(state).has("cancel")

func _phases(state: String) -> Dictionary:
	return AssetCatalog.clip_phases("characters",_character,state)
