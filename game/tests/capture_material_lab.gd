extends SceneTree

const SURFACES := ["wood","plank","plaster","stone","shingle","thatch","metal","cloth","foliage","ground"]
const Typography := preload("res://scripts/presentation/duskroot_typography.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,720)
	var world := Node3D.new()
	root.add_child(world)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("11172d")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("7380b5")
	environment.ambient_light_energy = 0.36
	environment_node.environment = environment
	world.add_child(environment_node)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.4
	camera.position = Vector3(6.8,6.8,8.8)
	camera.look_at_from_position(camera.position,Vector3(0,0,0),Vector3.UP)
	world.add_child(camera)
	camera.make_current()

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52,-38,0)
	key.light_color = Color("ffd2a0")
	key.light_energy = 1.15
	key.shadow_enabled = true
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-64,140,0)
	fill.light_color = Color("7386ca")
	fill.light_energy = 0.55
	world.add_child(fill)

	for index in range(SURFACES.size()):
		var name: String = SURFACES[index]
		var column := index%5
		var row := index/5
		var sample := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.15,1.15,1.15)
		sample.mesh = mesh
		sample.position = Vector3((column-2)*1.45,0.75,(row-0.5)*2.1)
		sample.material_override = load("res://art/3d/materials/surfaces/dr_world_%s.tres" % name)
		world.add_child(sample)
		var label := Label3D.new()
		label.text = name.to_upper()
		label.font = Typography.LORE_REGULAR
		label.font_size = 36
		label.modulate = Color("f4dfb5")
		label.outline_size = 8
		label.outline_modulate = Color("11172d")
		label.position = sample.position+Vector3(0,0.9,0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		world.add_child(label)

	for frame in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../artifacts/material-lab/duskroot-surfaces.png")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := root.get_texture().get_image().save_png(path)
	print("MATERIAL_LAB path=",path," error=",error)
	quit(0 if error==OK else 1)
