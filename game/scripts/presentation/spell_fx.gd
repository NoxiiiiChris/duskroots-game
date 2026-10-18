class_name SpellFx
extends RefCounted
## What casting shows beside the body (spells v1, Documentation/plan/spells.md
## §5; the user's look of 2026-10-17): lightning crackling at the hands while
## a charge is held and the discharge striking as procedural rift lightning
## (SpellLightning), the Rissschild as a bubble round the whole figure that
## floats just above the ground (user 2026-10-18) and bursts from its hit, and
## Glutatem breathed as the shader fire of
## the flame elemental (ElementalFireCard, effect BREATH), and Bruchwelle as a
## mix (user 2026-10-18): a thick rift bolt from above, a dome over its circle
## that flashes and bursts, its ring running out to the rim. Rift energy is
## geometry with pixel-quantised shaders; what glows gives real light through
## EffectLights. Presentation only: nothing here decides a hit. One per
## caster (RiftToolMagic).

const SHIELD_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield.gdshader")
const DOME_SHADER := preload("res://art/shaders/fx/dr_fx_rift_dome.gdshader")
## The bubble: its radius (m; the figure reads 1.75 m and its head stands
## about 2.1 m up in the world), how far its bottom floats over the ground,
## the texel it is drawn in (the spell clips' texel: 2 x 0.0079 m), its
## mesh's segments and how much larger the mesh is than the bubble (its
## polygon must cover the round outline the shader draws), its light.
const SHIELD_RADIUS := 1.15
const SHIELD_LIFT := 0.1
const SHIELD_TEXEL := 0.0158
const SHIELD_SEGMENTS := 24
const SHIELD_RINGS := 12
const SHIELD_MESH_MARGIN := 1.04
const SHIELD_LIGHT_RANGE := 2.6
const SHIELD_LIGHT_ENERGY := 0.8
## A break: the whole bubble flashes for the first share, then it bursts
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
## Bruchwelle: how high over its target the bolt starts (m); its dome shows
## for WAVE_SECONDS, flashing for the first share, bursting from the top
## after WAVE_BURST; dust breaks up round the rim at WAVE_RIM puffs once the
## bolt's ring gets there (s), each this big and strong (PixelParticles dust).
const WAVE_SKY_M := 7.0
const WAVE_SECONDS := 0.5
const WAVE_FLASH := 0.2
const WAVE_BURST := 0.5
const WAVE_RIM := 10
const WAVE_RIM_AT_S := SpellLightning.RING_RUN_S
const WAVE_DUST := "dust"
const WAVE_DUST_SCALE := 1.5
const WAVE_DUST_STRENGTH := 1.3

var world: Node3D
var _crackle: SpellLightning
var _shell: MeshInstance3D
var _shell_light: OmniLight3D
var _breaking := 0.0
var _breath: ElementalFireCard
## Bruchwelle's domes on show: {dome, age, rim (points), look, dusted}.
var _waves: Array[Dictionary] = []
## The strikes on show (the discharge's, Bruchwelle's), so clear() takes them.
var _strikes: Array[SpellLightning] = []
var _seed := RandomNumberGenerator.new()

## Lightning crackles round the hand at `at` for a charge of `share` (0..1).
func charge(at: Vector3, share: float, element: String) -> void:
	if world==null: return
	if not is_instance_valid(_crackle): _crackle = SpellLightning.crackling(world,at,element)
	_crackle.hold(at,share)

func end_charge() -> void:
	if is_instance_valid(_crackle): _crackle.stop()
	_crackle = null

## The discharge strikes from `from` to `to` as rift lightning, its ring on
## the `ground` height under `to` (NAN: none).
func lightning(from: Vector3, to: Vector3, element: String, ground: float = NAN) -> void:
	if world==null: return
	_keep(SpellLightning.strike(world,from,to,element,ground))

## The bubble round the figure standing at `at`, facing `heading` (its break
## comes from there), in `element`'s colours while raised.
func shield(at: Vector3, element: String, heading: Vector3 = Vector3.FORWARD) -> void:
	if world==null or _breaking>0.0: return
	if not is_instance_valid(_shell):
		var look := RiftFx.style(element)
		_shell = _bubble(SHIELD_RADIUS,look,SHIELD_SHADER)
		_shell_light = OmniLight3D.new()
		_shell_light.omni_range = SHIELD_LIGHT_RANGE
		_shell_light.light_color = look.mid
		_shell_light.shadow_enabled = false
		_shell.add_child(_shell_light)
		EffectLights.want(_shell_light,SHIELD_LIGHT_ENERGY)
	_shell.global_position = at+Vector3.UP*(SHIELD_RADIUS+SHIELD_LIFT)
	if heading.length_squared()>0.0001:
		(_shell.material_override as ShaderMaterial).set_shader_parameter("hit_dir",Vector3(heading.x,0.3,heading.z).normalized())

## The bubble goes: at once when lowered; broken by a hit, it flashes and
## bursts away from the hit's side, splinters flying.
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

## Bruchwelle strikes `target` (on the ground) over a circle of `radius` m.
func break_wave(target: Vector3, radius: float, element: String) -> void:
	if world==null: return
	_keep(SpellLightning.strike(world,target+Vector3.UP*WAVE_SKY_M,target,element,target.y,radius))
	var look := RiftFx.style(element)
	var dome := _bubble(radius,look,DOME_SHADER)
	dome.global_position = target
	var material := dome.material_override as ShaderMaterial
	material.set_shader_parameter("hit_dir",Vector3.UP)
	material.set_shader_parameter("flash",1.0)
	var rim: Array[Vector3] = []
	for index in range(WAVE_RIM):
		rim.append(target+Vector3.RIGHT.rotated(Vector3.UP,TAU*index/WAVE_RIM)*radius)
	_waves.append({"dome":dome,"age":0.0,"rim":rim,"look":look,"dusted":false})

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

## A bubble of rift energy (dr_fx_rift_bubble, drawn by `shader`) of `radius`
## m in `look`'s tones, in the world: the Rissschild's and Bruchwelle's dome.
func _bubble(radius: float, look: Dictionary, shader: Shader) -> MeshInstance3D:
	var bubble := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius*SHIELD_MESH_MARGIN
	sphere.height = radius*SHIELD_MESH_MARGIN*2.0
	sphere.radial_segments = SHIELD_SEGMENTS
	sphere.rings = SHIELD_RINGS
	bubble.mesh = sphere
	var material := ShaderMaterial.new()
	material.shader = shader
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
	material.set_shader_parameter("radius",radius)
	material.set_shader_parameter("texel",SHIELD_TEXEL)
	bubble.material_override = material
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.top_level = true
	world.add_child(bubble)
	return bubble

## One frame: a breaking bubble bursts away and goes; Bruchwelle's domes
## flash, burst from the top and go, dust breaking up round their rim.
func tick(delta: float) -> void:
	_tick_waves(delta)
	if _breaking<=0.0: return
	_breaking -= delta
	if is_instance_valid(_shell):
		var material := _shell.material_override as ShaderMaterial
		var done := 1.0-clampf(_breaking/BREAK_SECONDS,0.0,1.0)
		material.set_shader_parameter("flash",1.0 if done<BREAK_FLASH else 0.0)
		material.set_shader_parameter("break_t",clampf((done-BREAK_FLASH)/(1.0-BREAK_FLASH),0.0,1.0))
	if _breaking<=0.0: _drop_shell()

func _tick_waves(delta: float) -> void:
	for wave: Dictionary in _waves.duplicate():
		wave.age = float(wave.age)+delta
		var dome: MeshInstance3D = wave.dome
		if float(wave.age)>=WAVE_SECONDS or not is_instance_valid(dome):
			if is_instance_valid(dome): dome.queue_free()
			_waves.erase(wave)
			continue
		var done := float(wave.age)/WAVE_SECONDS
		var material := dome.material_override as ShaderMaterial
		material.set_shader_parameter("flash",1.0 if done<WAVE_FLASH else 0.0)
		material.set_shader_parameter("break_t",clampf((done-WAVE_BURST)/(1.0-WAVE_BURST),0.0,1.0))
		if not bool(wave.dusted) and float(wave.age)>=WAVE_RIM_AT_S:
			wave.dusted = true
			var footfalls := Footfalls.of(dome)
			if footfalls!=null and footfalls.particles!=null:
				var look: Dictionary = wave.look
				for point: Vector3 in wave.rim:
					footfalls.particles.emit(WAVE_DUST,point,[look.core,look.mid,look.edge],WAVE_DUST_SCALE,Vector3.ZERO,WAVE_DUST_STRENGTH)

## Everything shown goes at once (the world closes, the tool rests).
func clear() -> void:
	end_charge()
	end_breath()
	_drop_shell()
	for wave: Dictionary in _waves:
		if is_instance_valid(wave.dome): (wave.dome as Node).queue_free()
	_waves.clear()
	for strike: SpellLightning in _strikes:
		if is_instance_valid(strike) and not strike.is_queued_for_deletion(): strike.stop()
	_strikes.clear()

## Keeps `strike` until it goes by itself (the ones gone are dropped here).
func _keep(strike: SpellLightning) -> void:
	for index in range(_strikes.size()-1,-1,-1):
		if not is_instance_valid(_strikes[index]) or _strikes[index].is_queued_for_deletion(): _strikes.remove_at(index)
	_strikes.append(strike)

func _drop_shell() -> void:
	if is_instance_valid(_shell_light): EffectLights.want(_shell_light,0.0)
	if is_instance_valid(_shell): _shell.queue_free()
	_shell = null
	_breaking = 0.0
