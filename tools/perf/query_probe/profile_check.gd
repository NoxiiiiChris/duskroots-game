extends SceneTree
## Checks a reader of the GL timestamps: a viewport's measured render time.
## Run it with and without `--gpu-profile` (the frame profile's switch).

const BOXES := 400
const SETTLE_FRAMES := 90

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0.0, 34.0, 44.0)
	camera.look_at(Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -40.0, 0.0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var box := BoxMesh.new()
	for index in range(BOXES):
		var instance := MeshInstance3D.new()
		instance.mesh = box
		instance.position = Vector3(float(index % 20) * 3.0 - 30.0, 0.5, float(index / 20) * 3.0 - 30.0)
		world.add_child(instance)
	var viewport_rid: RID = root.get_viewport_rid()
	for frame in range(SETTLE_FRAMES): await process_frame
	print("CHECK before: viewport gpu %.3f ms, cpu %.3f ms" % [
		RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid),
		RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)])
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	for frame in range(SETTLE_FRAMES): await process_frame
	print("CHECK measuring: viewport gpu %.3f ms, cpu %.3f ms" % [
		RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid),
		RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)])
	quit(0)
