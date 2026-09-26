class_name AncientTraces
extends RefCounted
## Ancient trace props (A3 teaser, alpha-plan §14.3) — MOCKUP candidates for
## the user's review (2026-09-26): rare world finds that hint at one Ancient.
## Same language as the rift remnants: real low-poly geometry with the banded
## pixel shader plus flat pixel-art ground details. Not placed in the world
## until the user picks the look.

const SHADER := preload("res://art/shaders/fx/rift_focus.gdshader")
## Per trace: Ancient, three tones (core/mid/edge).
const KINDS := {
	"root":{"ancient":"sylvaroth","tones":[Color("b08a5a"),Color("6e4a2a"),Color("3a2616")],"accent":Color("7ec45a")},
	"footprint":{"ancient":"gaiathyr","tones":[Color("9a9aa4"),Color("5c5c68"),Color("2c2c36")],"accent":Color("d8a860")},
	"spiral":{"ancient":"nerevyth","tones":[Color("a8d8e8"),Color("4a8ab0"),Color("1c3a5a")],"accent":Color("e6fff7")},
	"vent":{"ancient":"pyrathos","tones":[Color("4a4048"),Color("2a2228"),Color("120c10")],"accent":Color("ff8a3a")},
	"frozen":{"ancient":"iskariel","tones":[Color("f0fbff"),Color("9ccfee"),Color("3a6a9a")],"accent":Color("8a8e96")},
	"meteor":{"ancient":"astravae","tones":[Color("5a5068"),Color("2e2838"),Color("141018")],"accent":Color("e6d2ff")},
}

static func _material(tones: Array, glow: float = 0.0) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter("core",tones[0])
	result.set_shader_parameter("mid",tones[1])
	result.set_shader_parameter("edge",tones[2])
	result.set_shader_parameter("glow",glow)
	return result

static func _part(root: Node3D, mesh: Mesh, material: Material, at: Vector3, rotation: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = rotation
	node.scale = scale
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(node)
	return node

static func _cylinder(top: float, bottom: float, height: float, sides: int = 6) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

static func make(kind: String, seed_value: int) -> Node3D:
	var spec: Dictionary = KINDS[kind]
	var root := Node3D.new()
	root.name = "AncientTrace_"+kind
	root.set_meta("ancient",spec.ancient)
	var body := _material(spec.tones)
	var accent := _material([Color(spec.accent).lightened(0.4),spec.accent,Color(spec.accent).darkened(0.5)],0.5)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	match kind:
		"root":
			# Two giant root arches breaking out of the ground, moss on top.
			for i in range(2):
				var yaw := i*1.9+random.randf()*0.4
				for k in range(5):
					var t := k/4.0
					var at := Vector3(cos(yaw)*(t*1.6-0.8),sin(t*PI)*0.7+0.05,sin(yaw)*(t*1.6-0.8))
					_part(root,_cylinder(0.14-0.02*absf(t-0.5),0.16,0.55),body,at,Vector3(0,-yaw,PI*0.5-(t-0.5)*1.4))
				_part(root,_box(Vector3(0.3,0.06,0.18)),accent,Vector3(0,0.78,0)+Vector3(cos(yaw),0,sin(yaw))*0.05,Vector3(0,-yaw,0))
		"footprint":
			# A basalt slab pressed into the ground by one colossal three-toed foot.
			_part(root,_box(Vector3(2.0,0.12,1.5)),body,Vector3(0,0.04,0))
			_part(root,_box(Vector3(0.9,0.06,0.7)),_material([spec.tones[1],spec.tones[2],Color.BLACK]),Vector3(0,0.09,0.15))
			for k in range(3):
				_part(root,_box(Vector3(0.24,0.06,0.34)),_material([spec.tones[1],spec.tones[2],Color.BLACK]),Vector3((k-1)*0.34,0.09,-0.42),Vector3(0,(k-1)*0.25,0))
			_part(root,_box(Vector3(0.05,0.02,0.9)),accent,Vector3(0.62,0.11,0.1),Vector3(0,0.4,0))
		"spiral":
			# Water-worn standing stone with a glowing spiral groove.
			_part(root,_cylinder(0.22,0.34,1.3,7),body,Vector3(0,0.65,0),Vector3(0.08,0,0.05))
			for k in range(8):
				var angle := k*0.9
				_part(root,_box(Vector3(0.1,0.05,0.05)),accent,Vector3(cos(angle)*0.31,0.25+k*0.12,sin(angle)*0.31),Vector3(0,-angle,0))
		"vent":
			# Obsidian cracked mound, ember light only inside the cracks.
			_part(root,_cylinder(0.25,0.8,0.55,7),body,Vector3(0,0.27,0))
			for k in range(4):
				var angle := k*PI*0.5+random.randf()*0.4
				_part(root,_box(Vector3(0.06,0.3,0.5)),accent,Vector3(cos(angle)*0.35,0.28,sin(angle)*0.35),Vector3(0,-angle,0.9))
			_part(root,_cylinder(0.12,0.12,0.05,7),accent,Vector3(0,0.56,0))
		"frozen":
			# A broken ruin pillar shard held in a clear ice crystal.
			_part(root,_box(Vector3(0.28,0.9,0.28)),_material([Color("b8bcc4"),Color("8a8e96"),Color("4a4e56")]),Vector3(0,0.5,0),Vector3(0.2,0.3,0.15))
			var ice := RiftFx.octahedron(0.5,1.1)
			_part(root,ice,body,Vector3(0,0.35,0),Vector3(0,0.4,0.1))
			for k in range(3):
				var angle := k*2.1
				_part(root,RiftFx.octahedron(0.15,0.4),body,Vector3(cos(angle)*0.55,0.1,sin(angle)*0.55),Vector3(0.3,angle,0.2))
		"meteor":
			# A dark star-iron shard half sunk in a small crater, faint violet veins.
			_part(root,_cylinder(0.9,1.0,0.08,9),_material([Color("6a5a48"),Color("4a3e30"),Color("2a2018")]),Vector3(0,0.02,0))
			_part(root,RiftFx.octahedron(0.35,0.55),body,Vector3(0,0.25,0),Vector3(0.5,0.3,0.4))
			for k in range(5):
				var angle := k*1.25
				_part(root,_box(Vector3(0.03,0.03,0.25)),accent,Vector3(cos(angle)*0.2,0.3+random.randf()*0.15,sin(angle)*0.2),Vector3(0.3,-angle,0))
	return root
