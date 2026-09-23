extends RefCounted
## Settled albedo/raster evidence, separate from lighting, post-process and art QA.
const PixelProjection = preload("res://scripts/world/world_pixel_projection.gd")
const Spike = preload("res://scripts/world/render_spike.gd")
const Player = preload("res://scripts/gameplay/player.gd")
const SIZE := Vector2i(640,480)
const OFFSETS := [Vector2(0.25,0.25),Vector2(0.49,0.49),Vector2(0.75,0.75),Vector2(1,1),Vector2(1.25,1.25),Vector2(-0.25,0.25),Vector2(-0.75,0.75),Vector2(-1,1),Vector2(3,-2)]
var tree: SceneTree
var check: Callable
var output: String
var viewport: SubViewport
var scene: Node3D
var camera: Camera3D
var report: Dictionary = {"camera_samples":[],"player_samples":[],"production_activation":false}

func settle() -> void:
	for i in range(8):
		await tree.physics_frame
		await RenderingServer.frame_post_draw

func save_image(label: String) -> Image:
	var image := viewport.get_texture().get_image()
	check.call(image.save_png(output+"/pixel-"+label+".png")==OK,"Pixel probe capture: "+label)
	return image

func capture(label: String) -> Image:
	await settle()
	return save_image(label)

func image_difference(baseline: Image, current: Image, shift: Vector2i) -> Dictionary:
	var changed := 0
	var max_delta := 0.0
	var compared := 0
	# Compare common interior after the expected whole-pixel camera translation.
	# The border exclusion avoids viewport disocclusion, not object edges/seams.
	for y in range(16,SIZE.y-16):
		for x in range(16,SIZE.x-16):
			var a := baseline.get_pixel(x,y)
			var b := current.get_pixel(x-shift.x,y+shift.y)
			var delta := maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))
			max_delta = maxf(max_delta,delta)
			if delta>1.0/255.0+0.00001: changed += 1
			compared += 1
	return {"changed_pixels":changed,"compared_pixels":compared,"max_channel_delta":max_delta}

func test_camera() -> void:
	var raw_changed := 0
	var candidate_changed := 0
	for zoom in [1,2]:
		var projection := PixelProjection.create(32,zoom)
		camera.size = projection.camera_size(SIZE.y)
		var focus := projection.snap_focus(Vector3(0,1.5,0))
		camera.transform = projection.camera_pose(focus)
		var baseline := await capture("z"+str(zoom)+"-baseline")
		for snapped in [false,true]:
			for index in range(OFFSETS.size()):
				var offset: Vector2 = OFFSETS[index]
				var requested: Vector3 = focus+(PixelProjection.RIGHT*offset.x+PixelProjection.UP*offset.y)/projection.pixels_per_metre()
				var displayed: Vector3 = projection.snap_focus(requested) if snapped else requested
				camera.transform = Transform3D(Basis(PixelProjection.RIGHT,PixelProjection.UP,PixelProjection.TOWARD),displayed+PixelProjection.TOWARD*30)
				var displacement: Vector2 = projection.screen_plane(displayed-focus)*projection.pixels_per_metre()
				var label := "z"+str(zoom)+("-raster-" if snapped else "-raw-")+str(index)
				var frame := await capture(label)
				var difference := image_difference(baseline,frame,Vector2i(displacement.round()))
				difference.merge({"zoom":zoom,"snapped":snapped,"requested_offset":offset,"actual_offset":displacement,"capture":"pixel-"+label+".png"})
				report.camera_samples.append(difference)
				if snapped:
					candidate_changed += difference.changed_pixels
					check.call((displacement-displacement.round()).length()<0.005,"ART-03 candidate camera stays on integer display raster")
					check.call(difference.changed_pixels==0,"ART-03 aligned candidate frame has no changed raster pixels: "+label+" / "+str(difference.changed_pixels))
				else: raw_changed += difference.changed_pixels
	check.call(raw_changed>0,"ART-03 fractional-camera negative control detects real raster drift: "+str(raw_changed))
	report["raw_camera_result"] = "FAIL" if raw_changed>0 else "UNKNOWN"
	report["candidate_camera_result"] = "PASS" if candidate_changed==0 else "FAIL"
	report["raw_changed_pixels_sum"] = raw_changed
	report["candidate_changed_pixels_sum"] = candidate_changed

func test_player() -> void:
	var ground := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30,0.2,30)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = -0.1
	ground.add_child(collision)
	scene.add_child(ground)
	var player := Player.new()
	player.position = Vector3(-4,0.1,4)
	scene.add_child(player)
	var projection := PixelProjection.create(32,1)
	camera.size = projection.camera_size(SIZE.y)
	await settle()
	check.call(player.visual_assets_ready and player.is_on_floor(),"ART-03 real unchanged player loads active art and settles on collision")
	var start: Vector3 = player.position
	player.controls_enabled = true
	Input.action_press("move_right")
	Input.action_press("move_up")
	var floor_misses := 0
	var max_error := 0.0
	for i in range(60):
		await tree.physics_frame
		# Keep this automated hold owned by the test despite OS focus changes.
		Input.action_press("move_right")
		Input.action_press("move_up")
		await tree.process_frame
		var requested: Vector3 = player.position+Vector3(0,1.5,-1)
		var snapped := projection.snap_focus(requested)
		camera.transform = projection.camera_pose(requested)
		var error: Vector2 = projection.screen_plane(snapped-requested)*projection.pixels_per_metre()
		max_error = maxf(max_error,maxf(absf(error.x),absf(error.y)))
		if not player.is_on_floor(): floor_misses += 1
		report.player_samples.append({"position":player.position,"requested_focus":requested,"displayed_focus":snapped,"error_pixels":error})
		await RenderingServer.frame_post_draw
		if i in [0,15,30,45,59]: save_image("player-diagonal-"+str(i))
	Input.action_release("move_right")
	Input.action_release("move_up")
	player.controls_enabled = false
	var travel := projection.screen_plane(player.position-start)
	check.call(absf(travel.x)>0.5 and absf(travel.y)>0.25,"ART-03 actual input moves player diagonally in screen projection")
	check.call(floor_misses==0 and max_error<=0.505,"ART-03 actual follow keeps ground contact and <=half-pixel presentation correction")
	report["player_floor_misses"] = floor_misses
	report["player_max_correction_pixels"] = max_error
	report["player_travel_screen_metres"] = travel

func run(scene_tree: SceneTree, directory: String, assertion: Callable) -> Dictionary:
	tree = scene_tree
	output = directory
	check = assertion
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa = false
	tree.root.add_child(viewport)
	scene = Node3D.new()
	viewport.add_child(scene)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.1,0.1,0.15)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 1.0
	scene.add_child(environment)
	var fixture := Spike.new()
	scene.add_child(fixture)
	check.call(fixture.load_contract(),"ART-03 pixel fixture validates unchanged bake hashes")
	fixture.mode = "spatial_2d"
	for entry in [["tree",Vector3(-2,0,0)],["object",Vector3(1,0,1)],["object",Vector3(1,2,1)],["bed",Vector3(1,0,-1)],["roof",Vector3(0,0,-2)]]:
		check.call(fixture.add_object(entry[0],entry[1]),"ART-03 pixel fixture uses existing depth-mapped sprite")
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 1.0
	camera.far = 80.0
	scene.add_child(camera)
	camera.current = true
	await test_camera()
	await test_player()
	viewport.queue_free()
	await tree.process_frame
	report["scope"] = "32 native PPM, integer zoom 1/2, no lights/post-process; existing smooth camera/zoom not migrated; rebase phase not integrated"
	return report
