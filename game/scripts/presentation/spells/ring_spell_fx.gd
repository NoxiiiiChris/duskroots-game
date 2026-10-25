class_name RingSpellFx
extends RefCounted
## Bruchwelle's strike, opening pressure wave, hail and rim dust.

const DOME_SHADER := preload("res://art/shaders/fx/dr_fx_rift_dome.gdshader")
## Bolt height (m); the wave opens from WAVE_FROM over WAVE_OPEN_S and goes
## after WAVE_SECONDS. Its hail strikes every WAVE_BOLT_EVERY_S inside
## WAVE_BOLTS_OUT of the radius, each with a WAVE_BOLT_RING m ring.
const WAVE_SKY_M := 7.0
const WAVE_FROM := 0.15
const WAVE_OPEN_S := 0.25
const WAVE_SECONDS := 0.35
const WAVE_BOLTS := 5
const WAVE_BOLTS_OUT := 0.8
const WAVE_BOLT_EVERY_S := 0.06
const WAVE_BOLT_RING := 0.5
const SOUND_WAVE_STRIKE := &"sfx_spl_wave_strike"
const SOUND_WAVE_HAIL := &"sfx_spl_wave_hail"

## The dust bursting round the rim: its library, who owns it, its clips (in
## turn), how many round the rim and within how long after the ring gets
## there they start (s; a fixed spread, no random draw).
const DUST_ROOT := "res://assets/runtime/spells/break_dust/v1/"
const DUST_ROLE := "spell_dust"
const DUST_CLIPS: Array[String] = ["burst_a","burst_b"]
const DUST_BURSTS := 20
const DUST_SPREAD_S := 0.1
const DUST_STAGGER := 0.37

var world: Node3D
var _sounds: SpellSound
## Waves on show: {dome, age, radius, element, bolts: [{at, ground, time}]}.
var _waves: Array[Dictionary] = []
var _strikes: Array[SpellLightning] = []
var _seed: RandomNumberGenerator

func _init(sounds: SpellSound, seed: RandomNumberGenerator) -> void:
	_sounds = sounds
	_seed = seed

## Bruchwelle strikes `target` (on the ground) over a circle of `radius` m;
## `ground_at` (a point -> the ground's height under it, NAN over a gorge)
## sets its hail of bolts down on the ground inside the circle. Its strike's
## return stroke's signal (a null signal without a world).
func break_wave(target: Vector3, radius: float, element: String, ground_at: Callable = Callable()) -> Signal:
	if world==null: return Signal()
	var strike := SpellLightning.strike(world,target+Vector3.UP*WAVE_SKY_M,target,element,target.y,radius)
	_keep(strike)
	# Its strike's leader crackles (the hail's do not), and its strike and its
	# hail sound with their return strokes (user 2026-10-23).
	_sounds.play(SpellSound.LIGHTNING_LEADER,target,SpellSound.LEADER_DB)
	strike.struck.connect(_sounds.play.bind(SOUND_WAVE_STRIKE,target),CONNECT_ONE_SHOT)
	var look := RiftFx.style(element)
	var dome := SpellBubbleMesh.make_bubble(world,radius,look,DOME_SHADER)
	dome.global_position = target
	SpellBubbleMesh.open_wave(dome,radius,WAVE_FROM)
	var bolts: Array[Dictionary] = []
	for index in range(WAVE_BOLTS):
		# Spread round the circle (each in its own sector), at a random reach.
		var turn := TAU*(float(index)+_seed.randf())/float(WAVE_BOLTS)
		var at := target+Vector3.RIGHT.rotated(Vector3.UP,turn)*radius*WAVE_BOLTS_OUT*sqrt(_seed.randf())
		var ground: float = ground_at.call(at) if ground_at.is_valid() else target.y
		bolts.append({"at":at,"ground":ground,"time":WAVE_BOLT_EVERY_S*float(index+1)})
	_waves.append({"dome":dome,"age":0.0,"radius":radius,"element":element,"bolts":bolts})
	return strike.struck

## Waves open, their remaining bolts strike, and the domes go on time.
func tick(delta: float) -> void:
	for wave: Dictionary in _waves.duplicate():
		wave.age = float(wave.age)+delta
		var dome: MeshInstance3D = wave.dome
		var bolts: Array[Dictionary] = wave.bolts
		while not bolts.is_empty() and float(wave.age)>=float(bolts[0].time):
			var bolt: Dictionary = bolts.pop_front()
			var at: Vector3 = bolt.at
			var ground: float = bolt.ground
			var down := Vector3(at.x,ground if not is_nan(ground) else (dome.global_position.y if is_instance_valid(dome) else at.y),at.z)
			if world==null: continue
			var hail := SpellLightning.strike(world,down+Vector3.UP*WAVE_SKY_M,down,str(wave.element),ground,WAVE_BOLT_RING,false)
			_keep(hail)
			hail.struck.connect(_sounds.play.bind(SOUND_WAVE_HAIL,down),CONNECT_ONE_SHOT)
		if float(wave.age)>=WAVE_SECONDS or not is_instance_valid(dome):
			if is_instance_valid(dome): dome.queue_free()
			if bolts.is_empty(): _waves.erase(wave)
			continue
		SpellBubbleMesh.open_wave(dome,float(wave.radius),lerpf(WAVE_FROM,1.0,clampf(float(wave.age)/WAVE_OPEN_S,0.0,1.0)))

## Keeps `strike` until it goes by itself (the ones gone are dropped here).
func _keep(strike: SpellLightning) -> void:
	for index in range(_strikes.size()-1,-1,-1):
		if not is_instance_valid(_strikes[index]) or _strikes[index].is_queued_for_deletion(): _strikes.remove_at(index)
	_strikes.append(strike)

## Dust bursts round the rim of `radius` m round `target` as the ring gets
## there, each on the ground under it, facing out of the circle.
func dust(sprites: SpellSprites, target: Vector3, radius: float, ground_at: Callable) -> void:
	for burst in range(DUST_BURSTS):
		var out := Vector3.RIGHT.rotated(Vector3.UP,TAU*burst/DUST_BURSTS)
		var spot := target+out*radius
		var ground: float = ground_at.call(spot)
		if is_nan(ground): continue
		sprites.play(DUST_ROOT,DUST_CLIPS[burst%DUST_CLIPS.size()],Vector3(spot.x,ground,spot.z),out,SpellSprites.Depth.GROUNDED,false,
			SpellLightning.ring_out_s()+fmod(burst*DUST_STAGGER,1.0)*DUST_SPREAD_S)

## The waves and every strike still on show go at once.
func clear() -> void:
	for wave: Dictionary in _waves:
		if is_instance_valid(wave.dome): (wave.dome as Node).queue_free()
	_waves.clear()
	for strike: SpellLightning in _strikes:
		if is_instance_valid(strike) and not strike.is_queued_for_deletion(): strike.stop()
	_strikes.clear()
