class_name LineSpellFx
extends RefCounted
## A discharge's hand crackle, charge runes, strike and ground smoke.

const RUNES_SHADER := preload("res://art/shaders/fx/dr_fx_charge_runes.gdshader")
## The runes' count, inner and outer ring (m), quad (m) and ground lift (m).
const RUNES := 5
const RUNES_INNER := 0.5
const RUNES_OUTER := 0.72
const RUNES_QUAD := 1.6
const RUNES_LIFT := 0.04
## Slack at a rune's charge threshold, so a beat on its edge still lights it.
const RUNE_SHARE_SLACK := 0.0001
const SOUND_CHARGE := &"sfx_spl_discharge_charge"
const SOUND_RUNE := &"sfx_spl_discharge_rune"
const SOUND_FULL := &"sfx_spl_discharge_full"
const SOUND_RELEASE := &"sfx_spl_discharge_release"
const SOUND_RISER := &"sfx_spl_discharge_riser"
const LOOP_CHARGE := "spell_charge_%d"
const LOOP_RISER := "spell_riser_%d"

## The charge rises in volume and pitch, then trembles at full charge.
const CHARGE_VOLUME_DB := Vector2(-8.0,0.0)
const CHARGE_PITCH := Vector2(0.85,1.2)
const FULL_TREMOLO_DB := 4.0
const FULL_TREMOLO_HZ := 6.0

## The rift smoke bursting where it strikes the ground, who owns it, its clip.
const SMOKE_ROOT := "res://assets/runtime/spells/rift_smoke/v1/"
const SMOKE_ROLE := "spell_smoke"
const SMOKE_CLIP := "burst"

var world: Node3D
var _sounds: SpellSound
var _crackle: SpellLightning
var _runes: MeshInstance3D
var _runes_lit: int = 0
## Strikes stay here until they go by themselves, or clear takes them.
var _strikes: Array[SpellLightning] = []

func _init(sounds: SpellSound) -> void:
	_sounds = sounds

## How many of a charge's runes glow at `share` (0..1) when a release gives
## `least` at least: the first from `least` on, the last at a full charge.
static func runes_lit(share: float, least: float) -> int:
	var lit := 0
	for rune in range(RUNES):
		if share>=lerpf(least,1.0,float(rune)/float(RUNES-1))-RUNE_SHARE_SLACK: lit += 1
	return lit

## A charge of `share` (0..1; a release gives `least` at least): lightning
## crackles round the hand at `hand`, the runes glow at the feet at `feet`.
func charge(hand: Vector3, feet: Vector3, share: float, least: float, element: String) -> void:
	if world==null: return
	if not is_instance_valid(_runes): _runes = _rune_quad(RiftFx.style(element))
	_runes.global_position = feet+Vector3.UP*RUNES_LIFT
	if not is_instance_valid(_crackle):
		_crackle = SpellLightning.crackling(world,hand,element)
		# Its sounds stand with the runes at the caster's feet (the crackle's
		# node stays at the origin: its vertices are world points).
		_sounds.start_loop(LOOP_CHARGE,SOUND_CHARGE,_runes,SpellSound.FADE_IN_S)
		_sounds.start_loop(LOOP_RISER,SOUND_RISER,_runes,0.0)
	_crackle.hold(hand,share)
	_crackle.foot = feet
	var lit := runes_lit(share,least)
	if lit>_runes_lit: _sounds.play(SOUND_FULL if lit>=RUNES else SOUND_RUNE,feet)
	_runes_lit = lit
	_shape_charge(share,lit>=RUNES)
	var material := _runes.material_override as ShaderMaterial
	material.set_shader_parameter("lit",float(lit))
	material.set_shader_parameter("full",1.0 if lit>=RUNES else 0.0)

## The charge's loop rises with its `share` and trembles once it is `full`.
func _shape_charge(share: float, full: bool) -> void:
	var volume := lerpf(CHARGE_VOLUME_DB.x,CHARGE_VOLUME_DB.y,share)
	if full: volume -= FULL_TREMOLO_DB*(0.5+0.5*sin(Time.get_ticks_msec()/SpellSound.MSEC_PER_S*TAU*FULL_TREMOLO_HZ))
	_sounds.shape(LOOP_CHARGE,volume,lerpf(CHARGE_PITCH.x,CHARGE_PITCH.y,share))

func end_charge() -> void:
	_sounds.stop_loop(LOOP_CHARGE)
	_sounds.stop_loop(LOOP_RISER)
	_runes_lit = 0
	if is_instance_valid(_crackle): _crackle.stop()
	_crackle = null
	if is_instance_valid(_runes): _runes.queue_free()
	_runes = null

## The discharge strikes from `from` to `to` as rift lightning, its ring on
## the `ground` height under `to` (NAN: none); its return stroke's signal (a
## null signal without a world).
func lightning(from: Vector3, to: Vector3, element: String, ground: float = NAN) -> Signal:
	if world==null: return Signal()
	var strike := SpellLightning.strike(world,from,to,element,ground)
	_keep(strike)
	# Its leader crackles; it sounds with its return stroke (user 2026-10-23).
	_sounds.play(SpellSound.LIGHTNING_LEADER,from,SpellSound.LEADER_DB)
	strike.struck.connect(_sounds.play.bind(SOUND_RELEASE,from),CONNECT_ONE_SHOT)
	return strike.struck

## The flat quad a charge's runes are drawn on, in `look`'s tones.
func _rune_quad(look: Dictionary) -> MeshInstance3D:
	var runes := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(RUNES_QUAD,RUNES_QUAD)
	runes.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = RUNES_SHADER
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
	material.set_shader_parameter("size",RUNES_QUAD)
	material.set_shader_parameter("inner",RUNES_INNER)
	material.set_shader_parameter("outer",RUNES_OUTER)
	material.set_shader_parameter("texel",SpellBubbleMesh.SHIELD_TEXEL)
	runes.material_override = material
	runes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	runes.top_level = true
	world.add_child(runes)
	return runes

## Keeps `strike` until it goes by itself (the ones gone are dropped here).
func _keep(strike: SpellLightning) -> void:
	for index in range(_strikes.size()-1,-1,-1):
		if not is_instance_valid(_strikes[index]) or _strikes[index].is_queued_for_deletion(): _strikes.remove_at(index)
	_strikes.append(strike)

## Rift smoke bursts on the ground under the discharge's end.
func smoke(sprites: SpellSprites, to: Vector3, ground: float, heading: Vector3) -> void:
	if not is_nan(ground): sprites.play(SMOKE_ROOT,SMOKE_CLIP,Vector3(to.x,ground,to.z),heading,SpellSprites.Depth.GROUNDED)

## The charge and every strike still on show go at once.
func clear() -> void:
	if _crackle!=null or _runes!=null: end_charge()
	for strike: SpellLightning in _strikes:
		if is_instance_valid(strike) and not strike.is_queued_for_deletion(): strike.stop()
	_strikes.clear()
