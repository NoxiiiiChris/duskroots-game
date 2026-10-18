class_name LookProbeTwins
extends Node3D
## Shadow twins (visual-finish.md §16.11, "Light shadows"): every caster near
## the pooled lights (the figure, the props in reach) gets up to two ground
## silhouettes, one per nearest light that reaches it, drawn by
## dr_probe_twin.gdshader in a box round the shadow's reach. Only lights the
## pool keeps cast twins; SpriteSunShadow and ContactShadow stay as they are.

const TWIN_SHADER := preload("res://art/shaders/probe/dr_probe_twin.gdshader")
## Twins per caster.
const PER_CASTER := 2
## The box reaches this far past the caster's card (m) and below its feet.
const MARGIN := 0.6
const BELOW := 0.8

var twins: Array[MeshInstance3D] = []

## Lays the twins for `casters` (Dictionaries: foot, texture, size_m,
## anchor_uv, height_m) from `pooled` lights; `look` gives the darkness.
func lay(casters: Array[Dictionary], pooled: Array[Dictionary], camera_right: Vector3, look: Dictionary) -> void:
	for twin: MeshInstance3D in twins: twin.queue_free()
	twins.clear()
	if not bool(look.twins): return
	for caster: Dictionary in casters:
		var foot: Vector3 = caster.foot
		var near: Array[Dictionary] = []
		for light: Dictionary in pooled:
			var at: Vector3 = light.position
			var flat := Vector2(at.x-foot.x,at.z-foot.z).length()
			if flat<0.2 or flat>float(light.range)*float(look.twin_reach): continue
			near.append(light)
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a.position as Vector3).distance_squared_to(foot)<(b.position as Vector3).distance_squared_to(foot))
		for i in range(mini(near.size(),PER_CASTER)): _twin(caster,near[i],camera_right,look)

func _twin(caster: Dictionary, light: Dictionary, camera_right: Vector3, look: Dictionary) -> void:
	var foot: Vector3 = caster.foot
	var at: Vector3 = light.position
	var away := Vector3(foot.x-at.x,0.0,foot.z-at.z).normalized()
	var across := (camera_right-away*camera_right.dot(away))
	across.y = 0.0
	across = across.normalized() if across.length()>0.01 else Vector3(-away.z,0.0,away.x)
	var size: Vector2 = caster.size_m
	var height := float(caster.height_m)
	var flat := Vector2(at.x-foot.x,at.z-foot.z).length()
	var lift := at.y-foot.y
	var reach := float(light.range)
	if lift>height: reach = minf(reach,flat*height/(lift-height))
	var far := foot+away*reach
	var spread := size.x*(1.0+reach/maxf(flat,0.5))
	var low := foot.min(far)-Vector3(spread,BELOW,spread)-Vector3.ONE*MARGIN
	var high := foot.max(far)+Vector3(spread,height,spread)+Vector3.ONE*MARGIN
	var twin := MeshInstance3D.new()
	twin.name = "Twin"
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	twin.mesh = box
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = TWIN_SHADER
	material.set_shader_parameter("card",caster.texture)
	material.set_shader_parameter("light_at",at)
	material.set_shader_parameter("foot",foot)
	material.set_shader_parameter("across",across)
	material.set_shader_parameter("card_size",size)
	material.set_shader_parameter("anchor",caster.anchor_uv)
	material.set_shader_parameter("flip",bool(caster.flip))
	material.set_shader_parameter("body_radius",float(caster.radius_m))
	material.set_shader_parameter("box_low",low)
	material.set_shader_parameter("box_high",high)
	material.set_shader_parameter("darkness",float(look.twin_darkness))
	material.set_shader_parameter("range",float(light.range))
	material.set_shader_parameter("falloff",float(look.soft_exponent))
	material.set_shader_parameter("tint",look.twin_tint)
	twin.material_override = material
	add_child(twin)
	twin.global_position = (low+high)*0.5
	twin.scale = high-low
	twins.append(twin)
