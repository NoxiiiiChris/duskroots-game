extends RefCounted
## GPU-only local curve diagnostic. No production consumer or far picking claim.
const CurveProfile = preload("res://scripts/world/curve_presentation_system.gd")
const TerrainShader = preload("res://scripts/world/spike_curve_terrain.gdshader")
const Spike = preload("res://scripts/world/render_spike.gd")
const Player = preload("res://scripts/gameplay/player.gd")
const SIZE := Vector2i(960,640)
const MARKER := Vector3(0,0,-18)
var tree: SceneTree
var check: Callable
var output: String
var viewport: SubViewport
var scene: Node3D
var camera: Camera3D
var fixture: Node3D
var terrain_material: ShaderMaterial
var ground: StaticBody3D
var player: CharacterBody3D
var profile := CurveProfile.subtle_default()
var report: Dictionary = {"samples":[],"production_activation":false,"far_picking":"NOT_RUN","combined_raster_lighting_postprocess":"NOT_RUN"}
var curved_images: Dictionary = {}

func settle() -> void:
	for i in range(8):
		await tree.physics_frame
		await RenderingServer.frame_post_draw

func capture(label: String) -> Image:
	await settle()
	var image := viewport.get_texture().get_image()
	check.call(image.save_png(output+"/curve-"+label+".png")==OK,"Curve capture: "+label)
	return image

func marker_centroid(image: Image) -> Dictionary:
	var sum := Vector2.ZERO
	var count := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var colour := image.get_pixel(x,y)
			if colour.r>0.7 and colour.g<0.2 and colour.b<0.2:
				sum += Vector2(x+0.5,y+0.5)
				count += 1
	return {"pixels":count,"centre":sum/count if count else Vector2(INF,INF)}

func curve_enabled(enabled: bool) -> bool:
	if not fixture.set_curve(profile if enabled else null): return false
	for key in profile.as_data():
		terrain_material.set_shader_parameter(key,profile.as_data()[key])
	terrain_material.set_shader_parameter("strength",profile.as_data().strength if enabled else 0.0)
	return true

func collision_snapshot() -> Array:
	var result: Array = []
	for record in fixture.objects:
		result.append([record.body.get_rid(),record.body.global_transform,record.root.global_transform,record.body.get_child(0).shape.get_rid()])
	result.append([ground.get_rid(),ground.global_transform,ground.get_child(0).shape.get_rid()])
	return result

func floor_hit() -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(MARKER+Vector3.UP*5,MARKER-Vector3.UP*5)
	return scene.get_world_3d().direct_space_state.intersect_ray(query)

func check_marker(image: Image, enabled: bool, label: String) -> void:
	var measured := marker_centroid(image)
	var expected := camera.unproject_position(profile.project_point(MARKER,Vector3.ZERO) if enabled else MARKER)
	var error: float = measured.centre.distance_to(expected)
	check.call(measured.pixels>=8 and error<=0.35,"Curve GPU marker agrees with CPU vertex projection within 0.35px: "+label+" / "+str(error))
	report.samples.append({"case":label,"marker_pixels":measured.pixels,"measured_screen":measured.centre,"expected_screen":expected,"error_pixels":error,"drop_metres":profile.drop(MARKER,Vector3.ZERO) if enabled else 0.0})

func sample_rgb(image: Image, point: Vector2) -> Vector3:
	var total := Vector3.ZERO
	for y in range(-1,2):
		for x in range(-1,2):
			var colour := image.get_pixel(roundi(point.x)+x,roundi(point.y)+y)
			total += Vector3(colour.r,colour.g,colour.b)
	return total/9

func test_modes() -> void:
	var before := collision_snapshot()
	var hit_before := floor_hit()
	check.call(not hit_before.is_empty() and hit_before.rid==ground.get_rid(),"Curve far logical floor ray hits unchanged collider")
	var config := WorldGenerationConfig.new()
	var address := WorldAddress.from_cells("overworld",0,-18,"ground",config)
	var state := WorldInteractionState.new(config)
	check.call(state.register_target("curve-reference",address,0),"Curve diagnostic retains independently owned semantic address")
	var semantic_before := state.snapshot()
	for mode in Spike.MODES:
		check.call(fixture.switch_mode(mode) and curve_enabled(false),"Curve starts disabled in diagnostic mode: "+mode)
		var flat := await capture(mode+"-flat")
		check_marker(flat,false,mode+"-flat")
		check.call(curve_enabled(true),"Curve enables atomically: "+mode)
		var curved := await capture(mode+"-curved")
		curved_images[mode] = curved
		check_marker(curved,true,mode+"-curved")
		var marker_motion: Vector2 = marker_centroid(curved).centre-marker_centroid(flat).centre
		check.call(marker_motion.y>0.5 and marker_motion.y<1.5 and absf(marker_motion.x)<0.35,"Subtle curve has a measured ~1px marker displacement, not a disabled effect")
		for edge: Vector2i in [Vector2i(0,0),Vector2i(480,0),Vector2i(959,0),Vector2i(0,320),Vector2i(959,320),Vector2i(0,639),Vector2i(480,639),Vector2i(959,639)]:
			check.call(curved.get_pixelv(edge).r>0.05,"Extended diagnostic terrain covers view edge, no small-world rim: "+str(edge))
		check.call(flat.get_data()!=curved.get_data(),"Curve has a real rendered effect: "+mode)
		check.call(collision_snapshot()==before and state.snapshot()==semantic_before,"Curve leaves collider identities/transforms and semantic snapshot unchanged: "+mode)
		var hit_after := floor_hit()
		check.call(not hit_after.is_empty() and hit_after.rid==hit_before.rid and hit_after.position.is_equal_approx(hit_before.position),"Curve leaves real far physics ray unchanged: "+mode)
		check.call(player.is_on_floor() and absf(player.position.y)<0.03,"Curve preserves real player floor contact in flat near field: "+mode)
		for record in fixture.objects:
			var amount := profile.drop(record.root.position,Vector3.ZERO)
			check.call(is_equal_approx(record.reference.position.y,-amount) and is_equal_approx(record.sprite.material_override.get_shader_parameter("curve_drop"),amount),"Curve shifts reference/shadow and sprite by identical foot-anchor drop")
		var prior_drop: float = fixture.objects[-1].sprite.material_override.get_shader_parameter("curve_drop")
		check.call(not fixture.set_curve(CurveProfile.new()) and not fixture.set_curve(profile,Vector3(NAN,0,0)) and is_equal_approx(fixture.objects[-1].sprite.material_override.get_shader_parameter("curve_drop"),prior_drop),"Invalid curve/focus rejected without partial visual mutation")
		check.call(curve_enabled(false),"Curve disables reversibly: "+mode)
		var restored := await capture(mode+"-restored")
		check_marker(restored,false,mode+"-restored")
		check.call(flat.get_data()==restored.get_data(),"Curve restores original flat environment pixels exactly: "+mode)
		check.call(curve_enabled(true) and curve_enabled(false),"Curve can round-trip without rebuilding objects")
		var repeated := await capture(mode+"-repeat-restored")
		check.call(restored.get_data()==repeated.get_data(),"Curve repeated enable/disable is bitwise reversible: "+mode)
	var colour_probes: Array = []
	for record in fixture.objects:
		for height in ([0.3,2.4,3.2] if record.kind=="tree" else [0.7]):
			var visual_point: Vector3 = profile.project_point(record.root.position,Vector3.ZERO)+Vector3.UP*height
			var screen := camera.unproject_position(visual_point)
			var reference := sample_rgb(curved_images.reference_3d,screen)
			var sprite := sample_rgb(curved_images.spatial_2d,screen)
			var delta := (reference-sprite).abs()
			var error := maxf(delta.x,maxf(delta.y,delta.z))
			check.call(error<=16.0/255.0,"Curve shifted sprite interior agrees with rendered reference: "+str(visual_point)+" / "+str(error))
			colour_probes.append({"point":visual_point,"screen":screen,"reference_rgb":reference,"sprite_rgb":sprite,"max_channel_delta":error})
	report["sprite_reference_probes"] = colour_probes
	check.call(collision_snapshot()==before and state.snapshot()==semantic_before,"All curve transitions preserve simulation and domain state")
	report["profile"] = profile.as_data()
	report["logical_address"] = address.as_data(config)
	report["physics_marker_y"] = hit_before.get("position",Vector3(INF,INF,INF)).y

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
	environment.environment.background_color = Color.BLACK
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.8
	scene.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60,-25,0)
	sun.light_energy = 0.6
	scene.add_child(sun)
	var terrain := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(128,128)
	plane.subdivide_width = 255
	plane.subdivide_depth = 255
	terrain.mesh = plane
	terrain.extra_cull_margin = 8
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = TerrainShader
	terrain_material.set_shader_parameter("probe_enabled",true)
	terrain.material_override = terrain_material
	scene.add_child(terrain)
	ground = StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(128,0.2,128)
	collision.shape = shape
	collision.position.y = -0.1
	ground.add_child(collision)
	scene.add_child(ground)
	fixture = Spike.new()
	scene.add_child(fixture)
	check.call(fixture.load_contract(),"Curve fixture validates unchanged bake hashes")
	for entry in [["tree",Vector3(-8,0,-16)],["tree",Vector3(8,0,-16)],["object",Vector3(2,0,0)]]:
		check.call(fixture.add_object(entry[0],entry[1]),"Curve uses existing reference/sprite object")
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 32
	camera.near = 1
	camera.far = 150
	scene.add_child(camera)
	var focus := Vector3(0,-1,-8)
	camera.position = focus+Vector3.ONE.normalized()*55
	camera.look_at(focus)
	camera.current = true
	player = Player.new()
	player.position = Vector3(-2,0.1,2)
	scene.add_child(player)
	await settle()
	check.call(player.visual_assets_ready and player.is_on_floor(),"Curve loads original player art and real collision")
	await capture("player-flat-near")
	# Keep physics active, hide animated art only for exact environment equality.
	player.visible = false
	await test_modes()
	viewport.queue_free()
	await tree.process_frame
	report["scope"] = "128m view-covering diagnostic plane, not a world bound; subtle local profile, flat radius 8m, marker drop 0.06m at 18m; no production integration, far picking, foundations, moving curve/raster/shadow or rebase acceptance"
	return report
