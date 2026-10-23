class_name SpellAimPreview
extends RefCounted
## One small ground rune ring for a caster's predicted impact, under the
## build crystal floating over it (RiftTool; user 2026-10-18). The charge's
## shader already follows piece_discards at the node's ground position; a
## second pass (GHOST_SHADER) shows it faintly through what covers it, plainly
## translucent (user 2026-10-21: no see-through dithering).

const GHOST_SHADER := preload("res://art/shaders/fx/dr_fx_aim_runes_ghost.gdshader")

## Its own smaller ring, supporting quad and lift above the ground (m).
const INNER_M := 0.18
const OUTER_M := 0.28
const QUAD_M := 0.64
const LIFT_M := 0.04

var quad: MeshInstance3D
var _element: String = ""
var _lit := -1

## In the cast element's tones, every segment lit when the spell may be cast;
## while it cools down the segments light up in turn by `ready` (its share
## cooled down; user 2026-10-21: the cooldown at the cursor). No full-charge
## flash.
func show_at(world: Node3D, point: Vector3, element: String, ready: float = 1.0) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree() or not point.is_finite():
		clear()
		return
	if is_instance_valid(quad) and quad.get_parent()!=world: clear()
	var fresh: bool = not is_instance_valid(quad)
	if not is_instance_valid(quad):
		quad = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(QUAD_M,QUAD_M)
		quad.mesh = plane
		var material := _ring_material(LineSpellFx.RUNES_SHADER)
		# The ghost first, the ring over it where nothing covers it.
		var ghost := _ring_material(GHOST_SHADER)
		ghost.render_priority = material.render_priority-1
		material.next_pass = ghost
		quad.material_override = material
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.top_level = true
		world.add_child(quad)
		_element = ""
		_lit = -1
	if fresh or _element!=element:
		var look := RiftFx.style(element)
		var material := quad.material_override as ShaderMaterial
		while material!=null:
			for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
			material = material.next_pass as ShaderMaterial
		_element = element
	var lit := lit_segments(ready)
	if lit!=_lit:
		var material := quad.material_override as ShaderMaterial
		while material!=null:
			material.set_shader_parameter("lit",float(lit))
			material = material.next_pass as ShaderMaterial
		_lit = lit
	quad.global_position = point+Vector3.UP*LIFT_M

## The segments lit at `ready` (0..1): all only once it is whole.
static func lit_segments(ready: float) -> int:
	return clampi(floori(clampf(ready,0.0,1.0)*LineSpellFx.RUNES),0,LineSpellFx.RUNES)

## A ring pass with `shader`: every segment lit, no full-charge flash.
func _ring_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("size",QUAD_M)
	material.set_shader_parameter("inner",INNER_M)
	material.set_shader_parameter("outer",OUTER_M)
	material.set_shader_parameter("texel",SpellBubbleMesh.SHIELD_TEXEL)
	material.set_shader_parameter("lit",float(LineSpellFx.RUNES))
	material.set_shader_parameter("full",0.0)
	return material

## Hiding retires the quad too; a caster owns none while it aims at nothing.
func clear() -> void:
	if is_instance_valid(quad):
		quad.visible = false
		quad.queue_free()
	quad = null
	_element = ""
	_lit = -1
