class_name LookProbeRain
extends Node3D
## Rain for the look probe's rain shot (visual-finish.md §16.5 W5/W6,
## §16.6 R4/R6, §16.11): drops falling in a box round the focus
## (dr_probe_rain.gdshader on a MultiMesh), and the wet world: darker,
## glossier ground, soft reflection streaks of the pooled lights, splashes
## and rings on the water (dr_probe_wet.gdshaderinc in the terrain and water
## shaders, through the probe_wet globals). Everything from the variant.

const RAIN_SHADER := preload("res://art/shaders/probe/dr_probe_rain.gdshader")
## The box of drops round the focus (m) and its height.
const SIDE := 36.0
const HEIGHT := 9.0
const SEED := 7
## Streak lights: the four strongest pooled lights.
const STREAKS := 4
## A light's streak takes its energy up to this (a strike's burst would
## flood the lake instead of streaking it).
const STREAK_ENERGY_CAP := 2.0

var drops: MultiMeshInstance3D
var material: ShaderMaterial

func setup() -> void:
	material = ShaderMaterial.new()
	material.shader = RAIN_SHADER
	drops = MultiMeshInstance3D.new()
	drops.name = "Drops"
	drops.material_override = material
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The drops move in the shader: keep the box from being culled.
	drops.extra_cull_margin = HEIGHT
	add_child(drops)

## Rain on (`look.rain`) or a dry world; `pooled` the lights the pool keeps.
func apply(look: Dictionary, pooled: Array[Dictionary]) -> void:
	var raining := bool(look.rain)
	var wet := float(look.wetness) if raining else 0.0
	var mirror := float(look.water_mirror)
	LookProbeLook.set_global("probe_wet",Vector4(wet,1.0 if raining else 0.0,float(look.streak_length),float(look.streak_width)))
	LookProbeLook.set_global("probe_mirror",mirror)
	streaks(look,pooled)
	drops.visible = raining
	if not raining: return
	if drops.multimesh==null or drops.multimesh.instance_count!=int(look.drops): drops.multimesh = _drops(int(look.drops))
	material.set_shader_parameter("colour",look.drop_colour)
	material.set_shader_parameter("opacity",float(look.drop_opacity))
	material.set_shader_parameter("speed",float(look.drop_speed))
	material.set_shader_parameter("height",HEIGHT)
	material.set_shader_parameter("slant",look.drop_slant)

## The soft streaks of the four strongest `pooled` lights on wet ground and
## calm water (none while it is dry and the water mirrors nothing).
func streaks(look: Dictionary, pooled: Array[Dictionary]) -> void:
	var streaking := bool(look.rain) or float(look.water_mirror)>0.0
	var lights := pooled.duplicate()
	lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.energy)>float(b.energy))
	for i in range(STREAKS):
		var light: Dictionary = lights[i] if i<lights.size() and streaking else {}
		var at: Vector3 = light.get("position",Vector3.ZERO)
		var strength := minf(float(light.get("energy",0.0)),STREAK_ENERGY_CAP)*float(look.streak_strength)
		var colour: Color = light.get("colour",Color.BLACK)
		LookProbeLook.set_global("probe_streak_light%d" % i,Vector4(at.x,at.y,at.z,strength))
		LookProbeLook.set_global("probe_streak_colour%d" % i,Vector4(colour.r,colour.g,colour.b,1.0))

func _drops(count: int) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.instance_count = count
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var low := LookProbeStage.CENTRE-Vector3(SIDE*0.5,0.0,SIDE*0.5)
	for i in range(count):
		var at := low+Vector3(rng.randf()*SIDE,HEIGHT,rng.randf()*SIDE)
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
		multimesh.set_instance_custom_data(i,Color(rng.randf(),0.0,0.0,0.0))
	return multimesh
