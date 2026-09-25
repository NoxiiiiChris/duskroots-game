extends SceneTree
## World review captures (not a test): real app, streamed world, fixed time.
## Usage: Godot --path game --script res://tests/capture_world_review.gd -- [tag]
## Writes artifacts/world-review/<tag>_<shot>.png at 1280x720.

const SHOTS := [
	{"name":"noon","minute":720,"size":22.0},
	{"name":"evening","minute":1110,"size":22.0},
	{"name":"night","minute":1380,"size":22.0},
	{"name":"noon_close","minute":720,"size":12.0},
]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var tag := "review"
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,720)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	for i in range(600):
		await process_frame
		if app.world_ready: break
	var directory := ProjectSettings.globalize_path("res://../artifacts/world-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.player.controls_enabled = false
	for shot: Dictionary in SHOTS:
		app.session.world.state.minute = shot.minute
		app.zoom_target = shot.size
		app.camera.size = shot.size
		for i in range(90): await process_frame
		await RenderingServer.frame_post_draw
		var path: String = directory+"/"+tag+"_"+shot.name+".png"
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	# Lake shore: nearest deep-water cell (generator field, cheap), player on
	# the dry cell just south of its bank so water fills the upper screen.
	var generator = app.world_root.runtime.generator
	var spawn: Vector3 = app.player.position
	var lake := Vector2i(999999,0)
	for radius in range(4,160,2):
		for i in range(radius*8):
			var angle := TAU*i/(radius*8)
			var at := Vector2i(floori(spawn.x/2.0+cos(angle)*radius),floori(spawn.z/2.0+sin(angle)*radius))
			if generator.cell(at.x,at.y).get("kind","")=="water_deep":
				lake = at
				break
		if lake.x!=999999: break
	if lake.x!=999999:
		var shore := lake
		while str(generator.cell(shore.x,shore.y).get("kind","")).begins_with("water") or generator.cell(shore.x,shore.y).get("biome","")=="beach" and shore.y-lake.y<3:
			shore.y += 1
		# Hop there so streaming keeps the ground resident (the app pulls a
		# player on unloaded ground back to the last safe position).
		var target := Vector3(shore.x*2.0+1.0,float(generator.cell(shore.x,shore.y).level)*TerracedWorldGenerator.STEP_METRES+1.0,shore.y*2.0+1.0)
		while app.player.position.distance_to(target)>0.5:
			var next: Vector3 = app.player.position.move_toward(target,10.0)
			next.y = target.y+2.0
			app.player.position = next
			app.player.velocity = Vector3.ZERO
			app.last_safe_position = next
			for i in range(40): await physics_frame
		app.focus = app.player.position
		for shot: Dictionary in [{"name":"lake","minute":720,"size":16.0},{"name":"lake_night","minute":1380,"size":16.0}]:
			app.session.world.state.minute = shot.minute
			app.zoom_target = shot.size
			app.camera.size = shot.size
			for i in range(240): await process_frame
			await RenderingServer.frame_post_draw
			var path: String = directory+"/"+tag+"_"+shot.name+".png"
			root.get_texture().get_image().save_png(path)
			print("Captured ",path)
	quit(0)
