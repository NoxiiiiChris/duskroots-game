extends SceneTree
## Engine probe (see project.godot): a plain 3D scene with a shadowed sun and
## some hundred draw calls; prints the median frame of eight seconds.

const BOXES := 400
const WARM_FRAMES := 300
const SECONDS := 8.0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0.0,34.0,44.0)
	camera.look_at(Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0,-40.0,0.0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160.0,160.0)
	plane.subdivide_width = 255
	plane.subdivide_depth = 255
	ground.mesh = plane
	world.add_child(ground)
	var box := BoxMesh.new()
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for index in range(BOXES):
		var instance := MeshInstance3D.new()
		instance.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Color.from_hsv(random.randf(),0.5,0.9)
		instance.material_override = material
		instance.position = Vector3(random.randf_range(-60.0,60.0),0.5+random.randf_range(0.0,4.0),random.randf_range(-60.0,60.0))
		world.add_child(instance)
	for frame in range(WARM_FRAMES): await process_frame
	var times := PackedFloat32Array()
	var began := Time.get_ticks_usec()
	var last := began
	while Time.get_ticks_usec()-began<int(SECONDS*1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now-last)/1000.0)
		last = now
	times.sort()
	print("PROBE %s: median %.2f ms, p95 %.2f ms, %d frames, %d draw calls" % [Engine.get_version_info().string,times[times.size()/2],times[int(times.size()*0.95)],
		times.size(),int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	quit(0)
