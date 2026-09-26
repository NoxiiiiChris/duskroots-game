extends SceneTree
## A3 teaser mockup captures (not a test): the six Ancient trace candidates
## (AncientTraces) side by side next to the player, at play zoom and close.
## Usage: Godot --path game --script res://tests/capture_a3_traces.gd
## Writes artifacts/a3-mockups/traces_<shot>.png.

var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,720)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	for i in range(900):
		await process_frame
		if app.world_ready: break
	var directory := ProjectSettings.globalize_path("res://../artifacts/a3-mockups")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 780
	app.player.controls_enabled = false
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0,right.z).normalized()
	var toward: Vector3 = -app.camera.global_transform.basis.z
	toward = Vector3(toward.x,0,toward.z).normalized()
	var index := 0
	for kind: String in AncientTraces.KINDS:
		var node := AncientTraces.make(kind,11+index)
		var spot := feet+toward*(3.4+(index/3)*2.8)+right*((index%3)-1)*3.0
		var hit: Dictionary = app.world_root.terrain_ray(spot.x,spot.z,app.player.get_rid())
		node.position = hit.position if not hit.is_empty() else spot
		app.world_root.add_child(node)
		index += 1
	for zoom: float in [14.0,9.0]:
		app.zoom_target = zoom
		app.camera.size = zoom
		for i in range(60): await process_frame
		await RenderingServer.frame_post_draw
		var path := directory+"/traces_zoom%d.png" % int(zoom)
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	quit(0)
