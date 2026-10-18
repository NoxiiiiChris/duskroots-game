class_name SpellAimPreview
extends RefCounted
## One small ground rune ring for a caster's predicted impact. The charge's
## shader already follows piece_discards at the node's ground position.

## Its own smaller ring, supporting quad and lift above the ground (m).
const INNER_M := 0.18
const OUTER_M := 0.28
const QUAD_M := 0.64
const LIFT_M := 0.04

var quad: MeshInstance3D
var _element: String = ""

## Every segment stays lit in the cast element's tones; no full-charge flash.
func show_at(world: Node3D, point: Vector3, element: String) -> void:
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
		var material := ShaderMaterial.new()
		material.shader = LineSpellFx.RUNES_SHADER
		material.set_shader_parameter("size",QUAD_M)
		material.set_shader_parameter("inner",INNER_M)
		material.set_shader_parameter("outer",OUTER_M)
		material.set_shader_parameter("texel",SpellBubbleMesh.SHIELD_TEXEL)
		material.set_shader_parameter("lit",float(LineSpellFx.RUNES))
		material.set_shader_parameter("full",0.0)
		quad.material_override = material
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.top_level = true
		world.add_child(quad)
		_element = ""
	if fresh or _element!=element:
		var material := quad.material_override as ShaderMaterial
		var look := RiftFx.style(element)
		for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
		_element = element
	quad.global_position = point+Vector3.UP*LIFT_M

## Hiding retires the quad too; a caster owns none while it aims at nothing.
func clear() -> void:
	if is_instance_valid(quad):
		quad.visible = false
		quad.queue_free()
	quad = null
	_element = ""
