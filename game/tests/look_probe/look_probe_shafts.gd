class_name LookProbeShafts
extends Node3D
## Light shafts through the broad crown at the forest edge, with dust in
## them (visual-finish.md §16.3 item 5, §16.11): a few quads from gaps in
## the canopy along the sun's (or moon's) way down to the ground
## (dr_probe_shaft.gdshader) and a MultiMesh of motes inside them
## (dr_probe_dust.gdshader). Their number, width, strength and colour come
## from the variant (LookProbeLook).

const SHAFT_SHADER := preload("res://art/shaders/probe/dr_probe_shaft.gdshader")
const DUST_SHADER := preload("res://art/shaders/probe/dr_probe_dust.gdshader")
## Gaps in the canopy: offsets from the crown's centre in shares of its
## radius (screen right, height), and each shaft's width share.
const GAPS := [Vector3(-0.55,0.15,1.0),Vector3(-0.1,0.35,0.7),Vector3(0.3,0.05,0.85),Vector3(0.62,-0.2,0.6)]
## The crown's centre height and radius as shares of the tree's quad.
const CROWN_HEIGHT := 0.55
const CROWN_RADIUS := 0.3
const MOTES_PER_SHAFT := 70
const CULL_MARGIN := 2.0
const SEED := 18

var shafts: Array[MeshInstance3D] = []
var dust: MultiMeshInstance3D
var material: ShaderMaterial
var dust_material: ShaderMaterial

func setup() -> void:
	material = ShaderMaterial.new()
	material.shader = SHAFT_SHADER
	dust_material = ShaderMaterial.new()
	dust_material.shader = DUST_SHADER
	for i in range(GAPS.size()):
		var shaft := MeshInstance3D.new()
		shaft.name = "Shaft_%d" % i
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		shaft.mesh = quad
		shaft.material_override = material
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The quad turns round its axis in the shader: keep it from being culled.
		shaft.extra_cull_margin = CULL_MARGIN
		add_child(shaft)
		shafts.append(shaft)
	dust = MultiMeshInstance3D.new()
	dust.name = "Dust"
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.material_override = dust_material
	add_child(dust)

## Lays the shafts from `tree`'s crown along `travel` (the light's way,
## normalised); `look` gives width, strength, colour and dust.
func lay(tree: Node3D, travel: Vector3, colour: Color, look: Dictionary) -> void:
	var on := bool(look.shafts) and float(look.shaft_strength)>0.0
	visible = on
	if not on: return
	var sprite := tree.get_child(0) as MeshInstance3D
	var quad := sprite.mesh as QuadMesh
	var centre := tree.global_position+Vector3(0.0,quad.size.y*CROWN_HEIGHT,0.0)
	var radius := quad.size.x*CROWN_RADIUS
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var drop := maxf(-travel.y,0.05)
	material.set_shader_parameter("colour",colour)
	material.set_shader_parameter("strength",float(look.shaft_strength))
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.instance_count = GAPS.size()*MOTES_PER_SHAFT
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE
	multimesh.mesh = mote
	for i in range(GAPS.size()):
		var gap: Vector3 = GAPS[i]
		var top := centre+right*gap.x*radius+Vector3.UP*gap.y*radius
		var length := top.y/drop
		var axis := travel*length
		var width := float(look.shaft_width)*gap.z
		var shaft := shafts[i]
		shaft.global_transform = Transform3D(Basis(Vector3.RIGHT*width,axis,Vector3.BACK),top+axis*0.5)
		for m in range(MOTES_PER_SHAFT):
			var along := rng.randf_range(0.15,0.9)
			var side := rng.randf_range(-0.35,0.35)*width
			var at := top+axis*along+right*side
			multimesh.set_instance_transform(i*MOTES_PER_SHAFT+m,Transform3D(Basis.IDENTITY,at))
			var profile := (1.0-absf(side)/(width*0.5))*sin(along*PI)
			multimesh.set_instance_custom_data(i*MOTES_PER_SHAFT+m,Color(rng.randf(),rng.randf(),rng.randf(),profile))
	dust.multimesh = multimesh
	dust.visible = bool(look.dust)
	dust_material.set_shader_parameter("colour",colour)
	dust_material.set_shader_parameter("strength",float(look.dust_strength))
