class_name LookProbeMist
extends Node3D
## Ground mist and haze near the focus (visual-finish.md §16.2 item 2,
## §16.11): a few horizontal world planes (dr_probe_mist.gdshader) above the
## ground, thickest over the lake and thinning out away from the focus, never
## full-screen layers. Density, colour and drift come from the variant.

const MIST_SHADER := preload("res://art/shaders/probe/dr_probe_mist.gdshader")
## Layers: height above the bank (m), share of the density, noise scale share.
const LAYERS := [Vector3(0.06,1.0,1.0),Vector3(0.3,0.7,0.8),Vector3(0.62,0.45,0.6)]
## The planes' side (m) round the focus.
const SIDE := 46.0
## The mist's own drift (m/s, dr_probe_mist.gdshader's), while the probe's
## shared wind is off.
const TODAY_DRIFT := Vector2(0.06,0.025)

var planes: Array[MeshInstance3D] = []

func setup() -> void:
	for i in range(LAYERS.size()):
		var plane := MeshInstance3D.new()
		plane.name = "Mist_%d" % i
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(SIDE,SIDE)
		plane.mesh = mesh
		var material := ShaderMaterial.new()
		material.shader = MIST_SHADER
		plane.material_override = material
		plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plane)
		planes.append(plane)

func apply(look: Dictionary, lake: Vector3, lake_radius: float) -> void:
	var on := bool(look.mist) and float(look.mist_density)>0.0
	visible = on
	if not on: return
	for i in range(planes.size()):
		var layer: Vector3 = LAYERS[i]
		var plane := planes[i]
		plane.global_position = Vector3(LookProbeStage.CENTRE.x,layer.x,LookProbeStage.CENTRE.z)
		var material := plane.material_override as ShaderMaterial
		material.set_shader_parameter("colour",look.mist_colour)
		material.set_shader_parameter("density",float(look.mist_density)*layer.y)
		material.set_shader_parameter("scale",float(look.mist_scale)*layer.z)
		material.set_shader_parameter("lake",Vector4(lake.x,lake.z,lake_radius,float(look.mist_lake)))
		material.set_shader_parameter("focus",Vector4(LookProbeStage.CENTRE.x,LookProbeStage.CENTRE.z,float(look.mist_reach),float(look.mist_rim)))
		material.set_shader_parameter("sky_share",float(look.mist_sky_share))
