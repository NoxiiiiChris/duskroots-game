class_name LookProbeEmbers
extends Node3D
## Embers rising over the cave's lava pool (look probe scene 2,
## visual-finish.md §16.11, user 2026-10-18): a MultiMesh of tiny
## camera-facing quads (dr_probe_ember.gdshader) scattered over the pool's
## surface. It stands on the pool, so the embers go with the pool's ground
## under the cave view. Their number, size, rise, strength and colours come
## from the variant (LookProbeCaveLook).

const EMBER_SHADER := preload("res://art/shaders/probe/dr_probe_ember.gdshader")
const SEED := 23
## An ember lives between these (s) and starts within this share of the
## pool's radius.
const LIFE := Vector2(1.6,3.2)
const SPREAD := 0.85
## The bounds reach this far beyond the quads (m): the shader lifts them.
const CULL_MARGIN := 2.5

var embers: MultiMeshInstance3D
var material: ShaderMaterial

func setup() -> void:
	material = ShaderMaterial.new()
	material.shader = EMBER_SHADER
	embers = MultiMeshInstance3D.new()
	embers.name = "Embers"
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.material_override = material
	embers.extra_cull_margin = CULL_MARGIN
	add_child(embers)

## Scatters the variant's embers over the pool round `centre` (on its
## surface) of `radius` m; `frozen_time` pins their clock (below 0: none).
func lay(centre: Vector3, radius: float, look: Dictionary, frozen_time: float) -> void:
	var count := int(look.embers)
	visible = count>0
	if count<=0: return
	global_position = centre
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.instance_count = count
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	for i in range(count):
		var angle := rng.randf()*TAU
		var reach := sqrt(rng.randf())*radius*SPREAD
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(cos(angle)*reach,0.0,sin(angle)*reach)))
		multimesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf_range(LIFE.x,LIFE.y),rng.randf_range(0.4,1.0)))
	embers.multimesh = multimesh
	material.set_shader_parameter("colour",look.ember_colour)
	material.set_shader_parameter("cool_colour",look.ember_cool)
	material.set_shader_parameter("strength",float(look.ember_strength))
	material.set_shader_parameter("size",float(look.ember_size))
	material.set_shader_parameter("rise",float(look.ember_rise))
	material.set_shader_parameter("frozen_time",frozen_time)
