class_name SpellSound
extends RefCounted
## Generic playback and loop shaping; keys carry the caster's SpellFx id.

## Loops fade in at once and swell by SWELL_DB and SWELL_PITCH,
## settling over SWELL_S.
const FADE_IN_S := 0.05
const SWELL_DB := 4.0
const SWELL_PITCH := 0.06
const SWELL_S := 0.15
const MSEC_PER_S := 1000.0
## A rift strike's leader crackles under its strike, this much under the
## spells' mix (dB; user 2026-10-23: a quiet crackle before the main stroke).
const LIGHTNING_LEADER := &"sfx_spl_lightning_leader"
const LEADER_DB := -8.0

var world: Node3D
var _owner_id: int
## When each loop last swelled (ms, by its key).
var _swells: Dictionary = {}

func _init(owner_id: int) -> void:
	_owner_id = owner_id

## The director of the caster's world (null without one: tests, tools).
func _audio() -> AudioDirector:
	return AudioDirector.of(world) if world!=null else null

## `id` at `at` in the world, `volume_db` above or under its mix.
func play(id: StringName, at: Vector3, volume_db: float = 0.0) -> void:
	var audio := _audio()
	if audio!=null: audio.play(id,at,volume_db)

## This caster's key of the loop `key` (another caster's loops are its own).
func loop_key(key: String) -> StringName:
	return StringName(key % _owner_id)

func stop_loop(key: String) -> void:
	_swells.erase(key)
	var audio := _audio()
	if audio!=null: audio.stop_loop(loop_key(key))

## The loop `key` swells now when `kick`, and settles over SWELL_S.
func swell(key: String, kick: bool) -> void:
	var now := Time.get_ticks_msec()
	if kick: _swells[key] = now
	var audio := _audio()
	if audio==null or not _swells.has(key): return
	var left := clampf(1.0-(now-int(_swells[key]))/MSEC_PER_S/SWELL_S,0.0,1.0)
	audio.shape_loop(loop_key(key),SWELL_DB*left,1.0+SWELL_PITCH*left)

## Sets this caster's loop volume and pitch.
func shape(key: String, volume_db: float, pitch: float) -> void:
	var audio := _audio()
	if audio!=null: audio.shape_loop(loop_key(key),volume_db,pitch)

## Starts this caster's loop at its node, with the take's fade and offset.
func start_loop(key: String, id: StringName, at: Node3D, fade_in_s: float = FADE_IN_S, from_s: float = 0.0) -> void:
	var audio := _audio()
	if audio!=null: audio.start_loop(loop_key(key),id,at,0.0,fade_in_s,from_s)
