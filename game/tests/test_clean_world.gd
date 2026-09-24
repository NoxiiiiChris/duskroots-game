extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func all_nodes(node: Node) -> Array[Node]:
	var result: Array[Node] = [node]
	for child in node.get_children():
		result.append_array(all_nodes(child))
	return result

func capture(label: String) -> void:
	if not "--visual" in OS.get_cmdline_user_args():
		return
	await frames(4)
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	# Runners must archive latest into their phase directory after inspection.
	# Never overwrite a previous phase's evidence from a later regression run.
	var folder := ProjectSettings.globalize_path("res://../artifacts/rebaseline/latest-clean-world")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder+"/"+label+".png")==OK,"Graphical clean-world capture: "+label)

func run() -> void:
	var app = Node3D.new()
	app.set_script(load("res://tests/fixtures/bootstrap_app.gd"))
	root.add_child(app)
	await frames(5)
	check(app.world_root==null and app.player==null and app.backdrop.visible,"The title shows space; no world exists before a load request")
	await capture("title-day")
	app.begin()
	var deadline := Time.get_ticks_msec()+20000
	while not app.started and Time.get_ticks_msec()<deadline: await physics_frame
	app.session.save_enabled = false
	app.session.time_frozen = true
	check(app.world_root is WorldRoot,"Production scene creates typed WorldRoot")
	check(app.world_root.get_child_count()==1,"WorldRoot owns only one bootstrap surface")
	var ground: Node = app.world_root.get_child(0)
	check(ground is StaticBody3D and ground.get_child_count()==2,"Bootstrap is exactly a collision body plus shape and mesh")
	check(ground.get_node("GroundCollision").shape.size==WorldRoot.SURFACE_SIZE,"Collision dimensions match the declared bootstrap")
	check(ground.get_node("NeutralSurface").mesh.size==WorldRoot.SURFACE_SIZE,"Visual and collision dimensions agree")
	var bodies := 0
	var forbidden: Array[String] = []
	for node in all_nodes(app):
		if node is StaticBody3D:
			bodies += 1
		var script: Script = node.get_script()
		var path := script.resource_path if script!=null else ""
		if path.get_file() in ["valley.gd","sprite_showcase.gd","sprite_actor.gd","farming_presenter.gd"] or node is Label3D:
			forbidden.append(str(node.get_path()))
	check(bodies==1,"No hidden house, station, prop or bridge collider exists")
	check(forbidden.is_empty(),"Main scene contains no forbidden world scripts, fixture actors or signs: "+str(forbidden))
	for file: String in ["res://scripts/presentation/app.gd","res://scripts/presentation/duskroot_session.gd"]:
		var source := FileAccess.get_file_as_string(file)
		for removed: String in ["valley.gd","sprite_showcase.gd","farming_presenter.gd"]:
			check(not source.contains(removed),"Live composition has no removed preload: "+file.get_file()+" / "+removed)
	app.session.world.state.minute = 720
	await frames(8)
	check(app.player.is_on_floor() and absf(app.player.position.y)<0.02,"Spawn settles on ready ground")
	check(app.hud.visible and app.hud.output_layer.visible,"Clean gameplay enables both HUD layers")
	check(app.hud.output.size==Vector2(app.hud.NATIVE_SIZE)*app.hud.pixel_scale,"HUD output has nonzero native dimensions without resize or corner changes")
	var target: Vector3 = app.player.global_position+Vector3(4,0,-2)
	var screen: Vector2 = app.camera.unproject_position(target)
	var aim: Vector3 = app.cursor_ground_direction(screen)
	check(aim.normalized().dot(Vector3(4,0,-2).normalized())>0.999,"Cursor aim ray hits neutral surface at expected heading")
	check(app.player.start_jump(),"Grounded bootstrap accepts jump")
	# The Rifthollow crouches on the ground before the impulse.
	while app.player.jump_windup: await physics_frame
	await frames(10)
	check(app.player.position.y>0.3,"Jump has real vertical physics above bootstrap")
	await capture("jump-day")
	await frames(90)
	check(app.player.is_on_floor() and not app.player.jump_active,"Jump lands and clears active state")
	app.reset_position()
	await frames(6)
	await capture("gameplay-day")
	app.session.world.state.minute = 1140
	await create_timer(0.3).timeout
	await capture("gameplay-night")
	for position: Vector3 in [Vector3(-24,0.1,-22),Vector3(24,0.1,-22),Vector3(-24,0.1,20),Vector3(24,0.1,20)]:
		app.player.position = position
		app.player.velocity = Vector3.ZERO
		await frames(8)
		check(app.player.is_on_floor() and app.player.position.y> -0.02,"Every playable boundary corner has ready collision: "+str(position))
	print("CLEAN WORLD: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
