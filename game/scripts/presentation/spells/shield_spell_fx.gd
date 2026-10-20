class_name ShieldSpellFx
extends RefCounted
## The Rissschild's bubble, light, arcs and bursting splinters.

const SHIELD_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield.gdshader")
const SHIELD_NEAR_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield_near.gdshader")
## The bubble's radius and lift over the ground (m), and its real light.
const SHIELD_RADIUS := 1.15
const SHIELD_LIFT := 0.1
const SHIELD_LIGHT_RANGE := 2.6
const SHIELD_LIGHT_ENERGY := 0.8
## The strength of its crackling arcs, and the break's time and flash share.
const SHIELD_ARCS_SHARE := 0.45
const BREAK_SECONDS := 0.3
const BREAK_FLASH := 0.25
## Splinters at the hit (PixelParticles preset, scale and strength).
const SPLINTERS := "chunks"
const SPLINTER_SCALE := 2.5
const SPLINTER_STRENGTH := 2.0
## A heading must have this squared length; its hit direction tilts up.
const HEADING_MIN_SQUARED := 0.0001
const HIT_UP := 0.3
const SOUND_SHIELD_RAISE := &"sfx_spl_shield_raise"
const SOUND_SHIELD_LOOP := &"sfx_spl_shield_loop"
const SOUND_SHIELD_PARRY := &"sfx_spl_shield_parry"
const SOUND_SHIELD_BLOCK := &"sfx_spl_shield_block"
const SOUND_SHIELD_BREAK := &"sfx_spl_shield_break"
const LOOP_SHIELD := "spell_shield_%d"

var world: Node3D
var _sounds: SpellSound
var _shell: MeshInstance3D
var _shell_light: OmniLight3D
var _shell_arcs: SpellLightning
var _breaking: float = 0.0
var _shield_flashes: int = 0

func _init(sounds: SpellSound) -> void:
	_sounds = sounds

## The bubble round the figure standing at `at`, facing `heading` (its break
## comes from there), in `element`'s colours while raised.
func shield(at: Vector3, element: String, heading: Vector3 = Vector3.FORWARD) -> void:
	if world==null or _breaking>0.0: return
	var centre := at+Vector3.UP*(SHIELD_RADIUS+SHIELD_LIFT)
	if not is_instance_valid(_shell):
		var look := RiftFx.style(element)
		_shell = SpellBubbleMesh.make_bubble(world,SHIELD_RADIUS,look,SHIELD_SHADER,SHIELD_NEAR_SHADER)
		# It goes with the views by the figure's feet under it.
		SpellBubbleMesh.paint(_shell,"foot_below",SHIELD_RADIUS+SHIELD_LIFT)
		_shell_light = OmniLight3D.new()
		_shell_light.omni_range = SHIELD_LIGHT_RANGE
		_shell_light.light_color = look.mid
		_shell_light.shadow_enabled = false
		_shell.add_child(_shell_light)
		EffectLights.want(_shell_light,SHIELD_LIGHT_ENERGY)
		_shell_arcs = SpellLightning.crackling(world,centre,element,SHIELD_RADIUS,false)
		_sounds.play(SOUND_SHIELD_RAISE,centre)
		_sounds.start_loop(LOOP_SHIELD,SOUND_SHIELD_LOOP,_shell,SpellSound.FADE_IN_S)
		_shield_flashes = _shell_arcs.flashes
	_shell.global_position = centre
	if is_instance_valid(_shell_arcs):
		_shell_arcs.hold(centre,SHIELD_ARCS_SHARE)
		_shell_arcs.foot = at
		_sounds.swell(LOOP_SHIELD,_shell_arcs.flashes!=_shield_flashes)
		_shield_flashes = _shell_arcs.flashes
	if heading.length_squared()>HEADING_MIN_SQUARED: SpellBubbleMesh.paint(_shell,"hit_dir",Vector3(heading.x,HIT_UP,heading.z).normalized())

## The bubble goes: at once when lowered; broken by a hit, it flashes and
## bursts away from the hit's side, splinters flying, sounding as it answered
## the hit (`answer`: SpellAuthority.GUARD_PARRY or GUARD_BLOCK; none when
## the pool ran dry). Its arcs stop either way.
func end_shield(broken: bool, answer: String = "") -> void:
	if not is_instance_valid(_shell): return
	_stop_arcs()
	_sounds.stop_loop(LOOP_SHIELD)
	if broken and _breaking<=0.0:
		if answer==SpellAuthority.GUARD_PARRY: _sounds.play(SOUND_SHIELD_PARRY,_shell.global_position)
		elif answer==SpellAuthority.GUARD_BLOCK: _sounds.play(SOUND_SHIELD_BLOCK,_shell.global_position)
		_sounds.play(SOUND_SHIELD_BREAK,_shell.global_position)
		_breaking = BREAK_SECONDS
		var material := _shell.material_override as ShaderMaterial
		SpellBubbleMesh.paint(_shell,"flash",1.0)
		var footfalls := Footfalls.of(_shell)
		if footfalls!=null and footfalls.particles!=null:
			var look := {"core":material.get_shader_parameter("core"),"mid":material.get_shader_parameter("mid"),"edge":material.get_shader_parameter("edge")}
			var hit: Vector3 = material.get_shader_parameter("hit_dir")
			footfalls.particles.emit(SPLINTERS,_shell.global_position+hit*SHIELD_RADIUS,[look.core,look.mid,look.edge],SPLINTER_SCALE,hit,SPLINTER_STRENGTH)
		return
	if not broken: _drop_shell()

## A breaking bubble flashes, bursts away and goes.
func tick(delta: float) -> void:
	if _breaking<=0.0: return
	_breaking -= delta
	if is_instance_valid(_shell):
		var done := 1.0-clampf(_breaking/BREAK_SECONDS,0.0,1.0)
		SpellBubbleMesh.paint(_shell,"flash",1.0 if done<BREAK_FLASH else 0.0)
		SpellBubbleMesh.paint(_shell,"break_t",clampf((done-BREAK_FLASH)/(1.0-BREAK_FLASH),0.0,1.0))
	if _breaking<=0.0: _drop_shell()

func _stop_arcs() -> void:
	if is_instance_valid(_shell_arcs): _shell_arcs.stop()
	_shell_arcs = null

func _drop_shell() -> void:
	_stop_arcs()
	_sounds.stop_loop(LOOP_SHIELD)
	if is_instance_valid(_shell_light): EffectLights.want(_shell_light,0.0)
	if is_instance_valid(_shell): _shell.queue_free()
	_shell = null
	_breaking = 0.0

## The bubble and its arcs go at once.
func clear() -> void:
	_drop_shell()
