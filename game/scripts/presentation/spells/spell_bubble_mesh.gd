class_name SpellBubbleMesh
extends RefCounted
## The shared round mesh and multipass paint of a shield or pressure wave.

## A spell clip's texel (2 x 0.0079 m), the sphere's segments and rings,
## and the mesh margin covering the round outline drawn by the shader.
const SHIELD_TEXEL := 0.0158
const SHIELD_SEGMENTS := 24
const SHIELD_RINGS := 12
const SHIELD_MESH_MARGIN := 1.04

## A bubble of rift energy (dr_fx_rift_bubble, drawn by `shader`, then by
## `near_shader` when given: the Rissschild's far side, then its near side) of
## `radius` m in `look`'s tones, in the world: the Rissschild and Bruchwelle's
## wave.
static func make_bubble(world: Node3D, radius: float, look: Dictionary, shader: Shader, near_shader: Shader = null) -> MeshInstance3D:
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
	if near_shader!=null:
		var near := material.duplicate() as ShaderMaterial
		near.shader = near_shader
		near.render_priority = material.render_priority+1
		material.next_pass = near
	bubble.material_override = material
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.top_level = true
	world.add_child(bubble)
	return bubble

## Sets the shader parameter `key` of `bubble` on every pass it is drawn in.
static func paint(bubble: MeshInstance3D, key: StringName, value: Variant) -> void:
	var material := bubble.material_override as ShaderMaterial
	while material!=null:
		material.set_shader_parameter(key,value)
		material = material.next_pass as ShaderMaterial

## A wave of full `radius` m open to the share `open` of it: the shader's
## round and the mesh scaled alike, so its depth stays its own.
static func open_wave(dome: MeshInstance3D, radius: float, open: float) -> void:
	paint(dome,"radius",radius*open)
	dome.scale = Vector3.ONE*open
