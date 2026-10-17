class_name SpellFx
extends RefCounted
## What casting shows beside the body (spells v1, Documentation/plan/spells.md
## §5; the user's look of 2026-10-17): lightning crackling at the hands while
## a charge is held and the discharge striking as procedural rift lightning
## (SpellLightning), the Rissschild as a dome of rune cells round the figure
## that breaks away from its hit, and Glutatem breathed as the shader fire of
## the flame elemental (ElementalFireCard, effect BREATH). Rift energy is
## geometry with pixel-quantised shaders; what glows gives real light through
## EffectLights. Presentation only: nothing here decides a hit. One per
## caster (RiftToolMagic).

const SHIELD_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield.gdshader")
## The dome: radius (m), its mesh's segments, its light.
const SHIELD_RADIUS := 0.85
const SHIELD_SEGMENTS := 24
const SHIELD_RINGS := 8
const SHIELD_LIGHT_RANGE := 2.6
const SHIELD_LIGHT_ENERGY := 0.8
const SHIELD_LIGHT_HEIGHT := 0.6
## A break: the whole dome flashes for the first share, then its cells fall
## away from the hit over BREAK_SECONDS.
const BREAK_SECONDS := 0.3
const BREAK_FLASH := 0.25
## Splinters where it breaks (PixelParticles preset, scale, strength).
const SPLINTERS := "chunks"
const SPLINTER_SCALE := 2.5
const SPLINTER_STRENGTH := 2.0
## The breath's fire: the flame elemental's heats (sRGB rim to heart) and
## light, its texel size, how far its card reaches beyond the jet (m).
const BREATH_HEATS := [[150,30,20],[214,52,28],[255,112,36],[255,158,48],[255,196,72]]
const BREATH_GLOW := 1.0
const BREATH_TEXEL := 0.0079
const BREATH_LIGHT := Color8(255,196,72)
const BREATH_LIGHT_RANGE := 4.0
const BREATH_LIGHT_ENERGY := 1.3
const BREATH_MARGIN_M := 0.6

var world: Node3D
var _crackle: SpellLightning
var _shell: MeshInstance3D
var _shell_light: OmniLight3D
var _breaking := 0.0
var _breath: ElementalFireCard
var _seed := RandomNumberGenerator.new()

## Lightning crackles round the hand at `at` for a charge of `share` (0..1).
func charge(at: Vector3, share: float, element: String) -> void:
	if world==null: return
	if not is_instance_valid(_crackle): _crackle = SpellLightning.crackling(world,at,element)
	_crackle.hold(at,share)

func end_charge() -> void:
	if is_instance_valid(_crackle): _crackle.stop()
	_crackle = null

## The discharge strikes from `from` to `to` as rift lightning.
func lightning(from: Vector3, to: Vector3, element: String) -> void:
	if world==null: return
	SpellLightning.strike(world,from,to,element)

## The dome round the feet at `at`, facing `heading` (its break comes from
## there), in `element`'s colours while raised.
func shield(at: Vector3, element: String, heading: Vector3 = Vector3.FORWARD) -> void:
	if world==null or _breaking>0.0: return
	if not is_instance_valid(_shell):
		_shell = MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = SHIELD_RADIUS
		dome.height = SHIELD_RADIUS
		dome.is_hemisphere = true
		dome.radial_segments = SHIELD_SEGMENTS
		dome.rings = SHIELD_RINGS
		_shell.mesh = dome
		var material := ShaderMaterial.new()
		material.shader = SHIELD_SHADER
		var look := RiftFx.style(element)
		for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
		_shell.material_override = material
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.top_level = true
		world.add_child(_shell)
		_shell_light = OmniLight3D.new()
		_shell_light.omni_range = SHIELD_LIGHT_RANGE
		_shell_light.light_color = look.mid
		_shell_light.shadow_enabled = false
		_shell_light.position = Vector3.UP*SHIELD_LIGHT_HEIGHT
		_shell.add_child(_shell_light)
		EffectLights.want(_shell_light,SHIELD_LIGHT_ENERGY)
	_shell.global_position = at
	if heading.length_squared()>0.0001:
		(_shell.material_override as ShaderMaterial).set_shader_parameter("hit_dir",Vector3(heading.x,0.3,heading.z).normalized())

## The dome goes: at once when lowered; broken by a hit, it flashes and its
## cells fall away from the hit's side, splinters flying.
func end_shield(broken: bool) -> void:
	if not is_instance_valid(_shell): return
	if broken and _breaking<=0.0:
		_breaking = BREAK_SECONDS
		var material := _shell.material_override as ShaderMaterial
		material.set_shader_parameter("flash",1.0)
		var footfalls := Footfalls.of(_shell)
		if footfalls!=null and footfalls.particles!=null:
			var look := {"core":material.get_shader_parameter("core"),"mid":material.get_shader_parameter("mid"),"edge":material.get_shader_parameter("edge")}
			var hit: Vector3 = material.get_shader_parameter("hit_dir")
			footfalls.particles.emit(SPLINTERS,_shell.global_position+hit*SHIELD_RADIUS,[look.core,look.mid,look.edge],SPLINTER_SCALE,hit,SPLINTER_STRENGTH)
		return
	if not broken: _drop_shell()

## Glutatem's fire from `hand` along `heading`, `reach` m long and `arc_deg`
## wide, while it is breathed.
func breath(hand: Vector3, heading: Vector3, reach: float, arc_deg: float, ground_y: float) -> void:
	if world==null: return
	if not is_instance_valid(_breath):
		var size := reach+BREATH_MARGIN_M
		_breath = ElementalFireCard.create_with(BREATH_HEATS,BREATH_GLOW,BREATH_TEXEL,BREATH_LIGHT,BREATH_LIGHT_RANGE,BREATH_LIGHT_ENERGY,
			ElementalFireCard.BREATH,Rect2(-size,-size,size*2.0,size*2.0+hand.y-ground_y),hand.y-ground_y)
		_breath.top_level = true
		world.add_child(_breath)
		_breath.set_fire(&"seed",_seed.randf_range(0.0,100.0))
		_breath.shine(1.0)
	var flat := Vector3(heading.x,0.0,heading.z).normalized()
	var spread_texels := tan(deg_to_rad(arc_deg*0.5))*reach/BREATH_TEXEL
	_breath.global_position = Vector3(hand.x,ground_y,hand.z)
	_breath.set_fire(&"seg_a",hand)
	_breath.set_fire(&"seg_b",hand+flat*reach)
	_breath.set_fire(&"spread",spread_texels)
	_breath.set_fire(&"foot_drop",hand.y-ground_y)

func end_breath() -> void:
	if is_instance_valid(_breath):
		_breath.shine(0.0)
		_breath.queue_free()
	_breath = null

## One frame: a breaking dome falls away and goes.
func tick(delta: float) -> void:
	if _breaking<=0.0: return
	_breaking -= delta
	if is_instance_valid(_shell):
		var material := _shell.material_override as ShaderMaterial
		var done := 1.0-clampf(_breaking/BREAK_SECONDS,0.0,1.0)
		material.set_shader_parameter("flash",1.0 if done<BREAK_FLASH else 0.0)
		material.set_shader_parameter("break_t",clampf((done-BREAK_FLASH)/(1.0-BREAK_FLASH),0.0,1.0))
	if _breaking<=0.0: _drop_shell()

## Everything shown goes at once (the world closes, the tool rests).
func clear() -> void:
	end_charge()
	end_breath()
	_drop_shell()

func _drop_shell() -> void:
	if is_instance_valid(_shell_light): EffectLights.want(_shell_light,0.0)
	if is_instance_valid(_shell): _shell.queue_free()
	_shell = null
	_breaking = 0.0
