class_name ConeSpellFx
extends RefCounted
## Glutatem's tongue, rolling fire balls, light and swelling loop.

## The flipbook library, beat (s), easing power and fixed spread of headings
## (shares of a turn). The library holds the clips and the stream's reach.
const BREATH_ROOT := "res://assets/runtime/spells/glutatem/v1/"
const BREATH_BEAT_S := 0.1
const BREATH_EASE := 1.6
const BREATH_SPREAD_STEP := 0.618
const BREATH_SPREAD_FROM := 0.3
## A ball's pivot over the ground as it rolls (m: its clips draw the ball's
## foot about 12 texels under the pivot; user 2026-10-24: they fall and roll).
const BREATH_REST_M := 0.12
## What glows gives real light, this far ahead of the hands (m).
const BREATH_LIGHT := Color8(255,196,72)
const BREATH_LIGHT_RANGE := 4.0
const BREATH_LIGHT_ENERGY := 1.3
const BREATH_LIGHT_AHEAD_M := 1.0
## No flame is sent along a heading shorter than this squared ground length.
const HEADING_MIN_SQUARED := 0.000001
const SOUND_BREATH_START := &"sfx_spl_breath_start"
const SOUND_BREATH_LOOP := &"sfx_spl_breath_loop"
const SOUND_BREATH_END := &"sfx_spl_breath_end"
const LOOP_BREATH := "spell_breath_%d"
## The breath take is quiet for its first 2.5 s; start where it is full.
const BREATH_LOOP_FROM_S := 2.75

var world: Node3D
var _sounds: SpellSound
var _breath_at: Vector3 = Vector3.ZERO
var _tongue: AnimatedSprite3D
var _tongue_sprites: SpellSprites
var _breath_light: OmniLight3D
var _breath_left: float = 0.0
var _balls: int = 0

func _init(sounds: SpellSound) -> void:
	_sounds = sounds

## Glutatem breathed from `hands` along `heading` for `delta` s more, drawn
## by `sprites`: the tongue licks at the hands, and on every beat the balls
## of the beat roll out, the clips in turn. Nothing shows while its library
## is not loaded.
func breath(sprites: SpellSprites, hands: Vector3, heading: Vector3, delta: float) -> void:
	if world==null or sprites==null: return
	var runtime := sprites.runtime_of(BREATH_ROOT)
	var flat := Vector3(heading.x,0.0,heading.z)
	if runtime.is_empty() or flat.length_squared()<HEADING_MIN_SQUARED: return
	flat = flat.normalized()
	var tongue := str(runtime.get("tongue_clip",""))
	if is_instance_valid(_tongue) and _tongue.visible: sprites.steer(_tongue,tongue,hands,flat)
	else:
		_tongue = sprites.loop(BREATH_ROOT,tongue,hands,flat)
		_tongue_sprites = sprites
	if not is_instance_valid(_breath_light):
		_breath_light = OmniLight3D.new()
		_breath_light.omni_range = BREATH_LIGHT_RANGE
		_breath_light.light_color = BREATH_LIGHT
		_breath_light.shadow_enabled = false
		world.add_child(_breath_light)
		_sounds.play(SOUND_BREATH_START,hands)
		_sounds.start_loop(LOOP_BREATH,SOUND_BREATH_LOOP,_breath_light,SpellSound.FADE_IN_S,BREATH_LOOP_FROM_S)
	_breath_at = hands
	_breath_light.global_position = hands+flat*BREATH_LIGHT_AHEAD_M
	EffectLights.want(_breath_light,BREATH_LIGHT_ENERGY)
	var clips: Array = runtime.get("ball_clips",[])
	if clips.is_empty(): return
	_breath_left -= delta
	_sounds.swell(LOOP_BREATH,_breath_left<=0.0)
	while _breath_left<=0.0:
		_breath_left += BREATH_BEAT_S
		for ball in range(int(runtime.get("balls_per_beat",0))):
			var turn := (fmod(float(_balls)*BREATH_SPREAD_STEP+BREATH_SPREAD_FROM,1.0)*2.0-1.0)*deg_to_rad(float(runtime.get("spread_deg",0.0)))
			sprites.fling(BREATH_ROOT,str(clips[_balls%clips.size()]),hands,flat.rotated(Vector3.UP,turn),float(runtime.get("start_m",0.0)),
				float(runtime.get("reach_m",0.0)),float(runtime.get("travel_s",0.0)),BREATH_EASE,BREATH_REST_M)
			_balls += 1

## The breath stops: the tongue goes, its light too; the balls already rolling
## play out.
func end_breath() -> void:
	if is_instance_valid(_breath_light):
		_sounds.stop_loop(LOOP_BREATH)
		_sounds.play(SOUND_BREATH_END,_breath_at)
	if is_instance_valid(_tongue) and is_instance_valid(_tongue_sprites): _tongue_sprites.let_go(_tongue)
	_tongue = null
	_tongue_sprites = null
	if is_instance_valid(_breath_light):
		EffectLights.want(_breath_light,0.0)
		_breath_light.queue_free()
	_breath_light = null
	_breath_left = 0.0
	_balls = 0

## The held breath ends; balls already rolling play out.
func clear() -> void:
	end_breath()
