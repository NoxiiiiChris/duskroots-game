class_name SpellFx
extends RefCounted
## What casting shows beside the body (spells v1, Documentation/plan/spells.md
## §5): the rift focus growing at the hands while a charge is held, the
## discharge's beam along its line for a few beats, and the Rissschild's shell
## round the figure while it is raised, flashing when it breaks. Rift energy is
## real geometry with pixel-quantised shaders (RiftFx, the shield's own shell
## shader); what glows gives real light through EffectLights. Presentation
## only: nothing here decides a hit. One per caster (RiftToolMagic).

const SHIELD_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield.gdshader")
## The focus's scale from a charge just begun to a full one.
const CHARGE_SCALE := Vector2(0.35,1.2)
## The charge's light: range (m) and energy from no charge to a full one.
const CHARGE_LIGHT_RANGE := 2.2
const CHARGE_LIGHT_ENERGY := Vector2(0.3,1.1)
## How long the discharge's beam stays (s) and its light.
const BEAM_SECONDS := 0.3
const BEAM_LIGHT_RANGE := 3.0
const BEAM_LIGHT_ENERGY := 1.4
## The shell: radius (m), its middle above the feet (m), its light.
const SHIELD_RADIUS := 0.75
const SHIELD_LIFT := 0.85
const SHIELD_LIGHT_RANGE := 2.4
const SHIELD_LIGHT_ENERGY := 0.7
## A break's flash: how long the shell stays wide (s) before it is gone.
const BREAK_SECONDS := 0.2
const SPHERE_SEGMENTS := 16
const SPHERE_RINGS := 8

var world: Node3D
var _focus: Node3D
var _focus_light: OmniLight3D
var _shell: MeshInstance3D
var _shell_light: OmniLight3D
var _breaking := 0.0
## [node, seconds left] of beams and lights still shown.
var _beams: Array = []

## The focus at `at` for a charge of `share` (0..1) in `element`'s colours.
func charge(at: Vector3, share: float, element: String) -> void:
	if world==null: return
	if not is_instance_valid(_focus):
		_focus = RiftFx.make_focus(element)
		_focus.top_level = true
		world.add_child(_focus)
		_focus_light = _light(_focus,RiftFx.style(element).mid,CHARGE_LIGHT_RANGE)
	_focus.global_position = at
	_focus.scale = Vector3.ONE*lerpf(CHARGE_SCALE.x,CHARGE_SCALE.y,clampf(share,0.0,1.0))
	EffectLights.want(_focus_light,lerpf(CHARGE_LIGHT_ENERGY.x,CHARGE_LIGHT_ENERGY.y,clampf(share,0.0,1.0)))

func end_charge() -> void:
	if is_instance_valid(_focus_light): EffectLights.want(_focus_light,0.0)
	if is_instance_valid(_focus): _focus.queue_free()
	_focus = null

## The discharge's beam from `from` to `to` in `element`'s colours.
func beam(from: Vector3, to: Vector3, element: String) -> void:
	if world==null: return
	var node := RiftFx.make_beam(element)
	node.top_level = true
	world.add_child(node)
	RiftFx.update_beam(node,from,to)
	var light := _light(node,RiftFx.style(element).mid,BEAM_LIGHT_RANGE)
	light.global_position = from.lerp(to,0.5)
	EffectLights.want(light,BEAM_LIGHT_ENERGY)
	_beams.append([node,BEAM_SECONDS])

## The shell round the feet at `at` in `element`'s colours while raised.
func shield(at: Vector3, element: String) -> void:
	if world==null: return
	if not is_instance_valid(_shell):
		_shell = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = SHIELD_RADIUS
		sphere.height = SHIELD_RADIUS*2.0
		sphere.radial_segments = SPHERE_SEGMENTS
		sphere.rings = SPHERE_RINGS
		_shell.mesh = sphere
		var material := ShaderMaterial.new()
		material.shader = SHIELD_SHADER
		var look := RiftFx.style(element)
		for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
		_shell.material_override = material
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.top_level = true
		world.add_child(_shell)
		_shell_light = _light(_shell,look.mid,SHIELD_LIGHT_RANGE)
		EffectLights.want(_shell_light,SHIELD_LIGHT_ENERGY)
		_breaking = 0.0
	_shell.global_position = at+Vector3.UP*SHIELD_LIFT

## The shell goes: at once when lowered, with a short flash when it broke on a hit.
func end_shield(broken: bool) -> void:
	if not is_instance_valid(_shell): return
	if broken and _breaking<=0.0:
		_breaking = BREAK_SECONDS
		(_shell.material_override as ShaderMaterial).set_shader_parameter("flash",1.0)
		return
	_drop_shell()

## One frame: beams fade out, a breaking shell goes.
func tick(delta: float) -> void:
	for entry: Array in _beams.duplicate():
		entry[1] = float(entry[1])-delta
		if float(entry[1])<=0.0 or not is_instance_valid(entry[0]):
			_beams.erase(entry)
			if is_instance_valid(entry[0]): (entry[0] as Node).queue_free()
	if _breaking>0.0:
		_breaking -= delta
		if _breaking<=0.0: _drop_shell()

## Everything shown goes at once (the world closes, the tool rests).
func clear() -> void:
	end_charge()
	_drop_shell()
	for entry: Array in _beams:
		if is_instance_valid(entry[0]): (entry[0] as Node).queue_free()
	_beams.clear()

func _drop_shell() -> void:
	if is_instance_valid(_shell_light): EffectLights.want(_shell_light,0.0)
	if is_instance_valid(_shell): _shell.queue_free()
	_shell = null
	_breaking = 0.0

func _light(parent: Node3D, colour: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = reach
	light.light_color = colour
	light.shadow_enabled = false
	parent.add_child(light)
	return light
