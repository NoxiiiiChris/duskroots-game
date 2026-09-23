extends RefCounted
## GPU-only LIGHT-02/03/04 diagnostic using the actual spike sprite/proxy path.
## Separate World3D: no production camera, lighting, art, or save mutation.

const Spike = preload("res://scripts/world/render_spike.gd")
const SIZE := Vector2i(640,400)
const CONTRAST_MIN := 0.08
const EDGE_TOLERANCE_METRES := 0.20
var tree: SceneTree
var check: Callable
var output: String
var viewport: SubViewport
var scene: Node3D
var camera: Camera3D
var fixture
var report: Dictionary = {"length":[],"offscreen":[],"roof":[]}

func settle() -> void:
	# Physics can catch up several ticks before a single GPU frame. Count real
	# completed render frames after creating/changing an isolated viewport.
	for i in range(8):
		await tree.physics_frame
		await RenderingServer.frame_post_draw

func capture(label: String) -> Image:
	await settle()
	var image := viewport.get_texture().get_image()
	check.call(image.save_png(output+"/shadow-"+label+".png")==OK,"Shadow diagnostic capture: "+label)
	return image

func patch_colour(image: Image, point: Vector3) -> Vector3:
	var pixel := Vector2i(camera.unproject_position(point).round())
	if pixel.x<1 or pixel.y<1 or pixel.x>=SIZE.x-1 or pixel.y>=SIZE.y-1:
		return Vector3(INF,INF,INF)
	var value := Vector3.ZERO
	for y in range(-1,2):
		for x in range(-1,2):
			var colour := image.get_pixelv(pixel+Vector2i(x,y))
			value += Vector3(colour.r,colour.g,colour.b)/9.0
	return value

func contrast(shadow: Image, control: Image, point: Vector3) -> float:
	var a := patch_colour(shadow,point)
	var b := patch_colour(control,point)
	return -INF if not a.is_finite() or not b.is_finite() else (b-a).dot(Vector3.ONE)/3.0

func shadows(enabled: bool) -> void:
	fixture.apply_mode()
	if enabled: return
	for record: Dictionary in fixture.objects:
		# SHADOWS_ONLY -> OFF would expose the proxy! Hide it in 2D/control.
		if fixture.mode=="spatial_2d" or record.kind=="roof" and fixture.roof_hidden:
			record.reference.visible = false
		else:
			record.reference.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reset_fixture(mode: String) -> void:
	if is_instance_valid(fixture):
		fixture.free()
	fixture = Spike.new()
	scene.add_child(fixture)
	check.call(fixture.load_contract(),"Shadow fixture validates original bake hashes: "+mode)
	fixture.mode = mode

func tower(count: int, location: Vector3) -> void:
	# Reuse unchanged sprites at their real pivots; no scaling/regeneration.
	for i in range(count):
		check.call(fixture.add_object("object",location+Vector3.UP*1.4*i),"Add isolated height diagnostic segment")

func ground_shadow_end() -> float:
	var end := 0.0
	for record: Dictionary in fixture.objects:
		for vertex: Vector3 in record.reference.mesh.get_faces():
			var p: Vector3 = record.root.to_global(vertex)
			# Fixed light ray (-1,-1,0): intersect y=0 -> (x-y,0,z).
			end = maxf(end,-(p.x-p.y))
	return end

func projected_bounds_x() -> Vector2:
	var result := Vector2(INF,-INF)
	for record: Dictionary in fixture.objects:
		for vertex: Vector3 in record.reference.mesh.get_faces():
			var x := camera.unproject_position(record.root.to_global(vertex)).x
			result.x = minf(result.x,x)
			result.y = maxf(result.y,x)
	return result

func test_lengths(mode: String) -> void:
	var previous := 0.0
	for count in [1,2,3]:
		reset_fixture(mode)
		tower(count,Vector3.ZERO)
		var expected := ground_shadow_end()
		var shadow := await capture(mode+"-height-"+str(count))
		shadows(false)
		var control := await capture(mode+"-height-"+str(count)+"-no-shadow")
		var measured := 0.0
		var samples: Array[Dictionary] = []
		var valid_samples := true
		for step in range(20,ceili((expected+0.75)*20.0)):
			var distance := step*0.05
			var delta := contrast(shadow,control,Vector3(-distance,0,0))
			valid_samples = valid_samples and is_finite(delta)
			if delta>CONTRAST_MIN: measured = distance
			samples.append({"distance":distance,"contrast":delta})
		check.call(valid_samples,"LIGHT-02 every measured receiver sample is inside viewport: "+mode)
		check.call(absf(measured-expected)<=EDGE_TOLERANCE_METRES,"LIGHT-02 actual shadow edge follows projected geometry: "+mode+" height="+str(count*1.4)+" expected="+str(expected)+" measured="+str(measured))
		check.call(measured>previous+1.0,"LIGHT-02 increased height extends shadow: "+mode)
		var beyond := contrast(shadow,control,Vector3(-expected-0.5,0,0))
		check.call(is_finite(beyond) and beyond<0.02,"LIGHT-02 beyond predicted edge remains lit: "+mode)
		report.length.append({"mode":mode,"height":count*1.4,"expected_extent":expected,"measured_extent":measured,"samples":samples})
		previous = measured

func test_offscreen(mode: String) -> void:
	var contrasts: Array[float] = []
	reset_fixture(mode)
	tower(3,Vector3.ZERO)
	var initial_bodies: Array = fixture.bodies.duplicate()
	var location := Vector3.ZERO
	for margin in [-8.0,8.0]:
		var initial := projected_bounds_x()
		var metres_per_pixel: float = camera.size/SIZE.y
		var shift: Vector3 = camera.basis.x*(SIZE.x+margin-initial.x)*metres_per_pixel
		# Move the same caster nodes through the edge, including their real
		# collision/proxy transforms and explicit sprite position-map origin.
		for record: Dictionary in fixture.objects:
			record.root.position += shift
			record.sprite.material_override.set_shader_parameter("object_origin",record.root.global_position)
		location += shift
		shadows(true)
		check.call(fixture.bodies==initial_bodies,"LIGHT-03 moving caster retains identical spatial bodies: "+mode)
		var bounds := projected_bounds_x()
		check.call(absf(bounds.x-(SIZE.x+margin))<0.1,"LIGHT-03 caster is positioned at exact viewport edge: "+mode)
		check.call(bounds.x>SIZE.x if margin>0 else bounds.x<SIZE.x and bounds.y>SIZE.x,"LIGHT-03 offscreen/edge-crossing geometry bound: "+mode)
		var probe := location+Vector3(-3.7,0,0)
		var shadow := await capture(mode+"-offscreen-"+str(int(margin)))
		shadows(false)
		var control := await capture(mode+"-offscreen-"+str(int(margin))+"-no-shadow")
		var delta := contrast(shadow,control,probe)
		check.call(delta>CONTRAST_MIN,"LIGHT-03 visible receiver retains offscreen caster shadow: "+mode+" / "+str(delta))
		contrasts.append(delta)
		report.offscreen.append({"mode":mode,"edge_margin_pixels":margin,"projected_bounds_x":bounds,"probe":probe,"probe_screen":camera.unproject_position(probe),"contrast":delta})
	check.call(absf(contrasts[0]-contrasts[1])<0.04,"LIGHT-03 no abrupt shadow loss across viewport edge: "+mode)

func roof_hit() -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(0,7,0),Vector3(0,-1,0))
	return scene.get_world_3d().direct_space_state.intersect_ray(query)

func test_roof(mode: String) -> void:
	reset_fixture(mode)
	check.call(fixture.add_object("roof",Vector3.ZERO),"Add isolated roof using existing bake/proxy")
	var roof: Dictionary = fixture.objects[0]
	await settle()
	var before := roof_hit()
	var visible := await capture(mode+"-roof-visible")
	fixture.set_roof_hidden(true)
	var hidden := await capture(mode+"-roof-hidden")
	var after := roof_hit()
	check.call(not before.is_empty() and not after.is_empty() and before.rid==after.rid and before.position.is_equal_approx(after.position),"LIGHT-04 roof hiding retains actual collision ray result: "+mode)
	check.call(roof.reference.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not roof.sprite.visible,"LIGHT-04 hidden roof uses invisible shadow proxy: "+mode)
	# Roof projects a shadow well left of its visible footprint at this sun angle.
	var probe := Vector3(-5,0,0)
	shadows(false)
	var control := await capture(mode+"-roof-hidden-no-shadow")
	var visible_delta := contrast(visible,control,probe)
	var hidden_delta := contrast(hidden,control,probe)
	check.call(visible_delta>CONTRAST_MIN and hidden_delta>CONTRAST_MIN and absf(visible_delta-hidden_delta)<0.02,"LIGHT-04 visible/hidden roof keeps the same real shadow: "+mode+" / "+str([visible_delta,hidden_delta]))
	var silhouette_change := (patch_colour(visible,Vector3(0,4.1,0))-patch_colour(hidden,Vector3(0,4.1,0))).length()
	check.call(silhouette_change>0.08,"LIGHT-04 roof actually disappears from the rendered image: "+mode)
	fixture.set_roof_hidden(false)
	var restored := await capture(mode+"-roof-restored")
	check.call((patch_colour(visible,Vector3(0,4.1,0))-patch_colour(restored,Vector3(0,4.1,0))).length()<0.02,"LIGHT-04 roof visibility restore is reversible: "+mode)
	report.roof.append({"mode":mode,"visible_shadow_contrast":visible_delta,"hidden_shadow_contrast":hidden_delta,"silhouette_change":silhouette_change,"collision_unchanged":not before.is_empty() and not after.is_empty() and before.rid==after.rid})

func run(scene_tree: SceneTree, directory: String, assertion: Callable) -> Dictionary:
	tree = scene_tree
	output = directory
	check = assertion
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(viewport)
	scene = Node3D.new()
	viewport.add_child(scene)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.15,0.15,0.15)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.12
	scene.add_child(environment)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60,60)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.65,0.65,0.65)
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ground.material_override = material
	scene.add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	scene.add_child(sun)
	sun.look_at(Vector3(-1,-1,0),Vector3.UP)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10
	# Orthographic directional shadows use the camera range, not the light's
	# maximum distance. Default far=4000 loses these metre-scale shadows.
	camera.near = 1.0
	camera.far = 80.0
	camera.position = Vector3.ONE*20
	scene.add_child(camera)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true
	for mode: String in Spike.MODES:
		await test_lengths(mode)
		await test_offscreen(mode)
		await test_roof(mode)
	viewport.queue_free()
	await tree.process_frame
	report["contrast_min"] = CONTRAST_MIN
	report["edge_tolerance_metres"] = EDGE_TOLERANCE_METRES
	report["receiver"] = "isolated neutral plane; not production terrain or the depth-mapped receiver gate"
	return report
