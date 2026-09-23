extends "res://tests/render_spike_curve_probe.gd"
## One shared GPU fixture: moving raster camera over a fixed subtle local curve.
## Reuse unchanged diagnostic terrain, player, sprites and collision setup.
const PixelProjection = preload("res://scripts/world/world_pixel_projection.gd")
const OFFSETS := [Vector2(0.25,0.25),Vector2(0.49,0.49),Vector2(0.75,0.75),Vector2(1,1),Vector2(1.25,1.25),Vector2(-0.25,0.25),Vector2(-0.75,0.75),Vector2(-1,1),Vector2(3,-2)]

func capture(label: String) -> Image:
	return await super.capture("combined-player-flat-near" if label=="player-flat-near" else label)

func aligned_difference(baseline: Image, current: Image, shift: Vector2i) -> Dictionary:
	var changed := 0
	var maximum := 0.0
	var compared := 0
	# Same 16px disocclusion exclusion and 1/255 tolerance as the planar probe.
	# Includes terrain/sprite edges; never masks away the measured silhouettes.
	for y in range(16,SIZE.y-16):
		for x in range(16,SIZE.x-16):
			var a := baseline.get_pixel(x,y)
			var b := current.get_pixel(x-shift.x,y+shift.y)
			var delta := maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))
			maximum = maxf(maximum,delta)
			if delta>1.0/255.0+0.00001: changed += 1
			compared += 1
	return {"changed_pixels":changed,"compared_pixels":compared,"max_channel_delta":maximum}

func near_hit() -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(-2,5,2),Vector3(-2,-5,2))
	query.exclude = [player.get_rid()]
	return scene.get_world_3d().direct_space_state.intersect_ray(query)

func test_modes() -> void:
	var projection := PixelProjection.create(32,1)
	camera.size = projection.camera_size(SIZE.y)
	var focus := projection.snap_focus(Vector3(0,-1,-8))
	var pose := projection.camera_pose(focus)
	camera.transform = pose
	check.call(fixture.switch_mode("spatial_2d") and curve_enabled(false),"Combined fixture selects existing sprite mode, curve disabled")
	var flat := await capture("combined-flat")
	var before := collision_snapshot()
	var hit := near_hit()
	check.call(not hit.is_empty() and hit.rid==ground.get_rid(),"Combined near-field ray hits logical ground")
	var config := WorldGenerationConfig.new()
	var state := WorldInteractionState.new(config)
	check.call(state.register_target("combined-near",WorldAddress.from_cells("overworld",2,0,"ground",config),0),"Combined near target has independent semantic identity")
	var semantic := state.snapshot()
	check.call(curve_enabled(true),"Combined subtle curve enabled")
	var baseline := await capture("combined-curved")
	check_marker(baseline,true,"combined-curved")
	var expected := camera.unproject_position(profile.project_point(MARKER,Vector3.ZERO))
	var disabled_error: float = marker_centroid(flat).centre.distance_to(expected)
	var wrong_focus := camera.unproject_position(profile.project_point(MARKER,Vector3(0,0,-8)))
	var wrong_focus_error: float = marker_centroid(baseline).centre.distance_to(wrong_focus)
	check.call(disabled_error>0.35,"Combined disabled-curve control fails the same 0.35px projection contract")
	check.call(wrong_focus_error>0.35,"Combined wrong-CPU-focus control fails the same 0.35px projection contract")
	check.call(flat.get_data()!=baseline.get_data(),"Combined curve produces real GPU pixel changes")
	var raw_changed := 0
	var raster_changed := 0
	var samples: Array = []
	for snapped in [false,true]:
		for index in range(OFFSETS.size()):
			var offset: Vector2 = OFFSETS[index]
			var requested: Vector3 = focus+(PixelProjection.RIGHT*offset.x+PixelProjection.UP*offset.y)/projection.pixels_per_metre()
			var displayed: Vector3 = projection.snap_focus(requested) if snapped else requested
			camera.transform = projection.camera_pose(requested) if snapped else Transform3D(pose.basis,displayed+PixelProjection.TOWARD*30)
			var displacement := projection.screen_plane(displayed-focus)*projection.pixels_per_metre()
			var label := "combined-"+("raster-" if snapped else "raw-")+str(index)
			var frame := await capture(label)
			check_marker(frame,true,label)
			var difference := aligned_difference(baseline,frame,Vector2i(displacement.round()))
			difference.merge({"snapped":snapped,"requested_pixels":offset,"displayed_pixels":displacement,"capture":"curve-"+label+".png"})
			samples.append(difference)
			if snapped:
				raster_changed += difference.changed_pixels
				check.call((displacement-displacement.round()).length()<0.005,"Combined camera displacement stays on integer raster: "+label)
				check.call(difference.changed_pixels==0,"Combined aligned curved image has zero changed pixels: "+label+" / "+str(difference.changed_pixels))
			else: raw_changed += difference.changed_pixels
			var current_hit := near_hit()
			check.call(collision_snapshot()==before and state.snapshot()==semantic,"Combined moving camera preserves collision roots/shapes and semantic snapshot")
			check.call(not current_hit.is_empty() and current_hit.rid==hit.rid and current_hit.position==hit.position,"Combined near-field physics ray remains exact")
			check.call(profile.drop(player.position,Vector3.ZERO)==0 and player.is_on_floor() and absf(player.position.y)<0.03,"Combined original player retains flat near-field floor contact")
	check.call(raw_changed>0,"Combined fractional-camera control detects actual curved-scene raster changes: "+str(raw_changed))
	for record in fixture.objects:
		var amount := profile.drop(record.root.position,Vector3.ZERO)
		check.call(is_equal_approx(record.reference.position.y,-amount) and is_equal_approx(record.sprite.material_override.get_shader_parameter("curve_drop"),amount),"Combined sprites and invisible references retain CPU foot-anchor displacement")
	camera.transform = pose
	var curved_restored := await capture("combined-camera-restored")
	check.call(curved_restored.get_data()==baseline.get_data(),"Combined camera restores curved pixels bitwise")
	check.call(curve_enabled(false),"Combined curve disables")
	var restored := await capture("combined-flat-restored")
	check.call(restored.get_data()==flat.get_data() and camera.transform==pose,"Combined camera and curve restore flat pixels and pose exactly")
	check.call(curve_enabled(true) and curve_enabled(false),"Combined repeated curve round-trip succeeds")
	var repeated := await capture("combined-repeat-restored")
	check.call(repeated.get_data()==flat.get_data() and collision_snapshot()==before and state.snapshot()==semantic,"Combined repeated restoration retains exact pixels, collision and semantic state")
	report.merge({"profile":profile.as_data(),"camera_samples":samples,"raw_changed_pixels_sum":raw_changed,"raster_changed_pixels_sum":raster_changed,"disabled_curve_error_pixels":disabled_error,"wrong_cpu_focus_error_pixels":wrong_focus_error,"curve_focus":Vector3.ZERO,"native_ppm":32,"integer_zoom":1})

func run(scene_tree: SceneTree, directory: String, assertion: Callable) -> Dictionary:
	var result: Dictionary = await super.run(scene_tree,directory,assertion)
	result["scope"] = "Test-only spatial_2d; 32 PPM / 1x, fixed local subtle curve focus, 18 settled camera offsets. Static diagnostic sun without shadows. No production follow/smooth zoom, moving curve focus, lighting sweep, shadows, post-process, rebase, far picking, broad foundations, hardware or human art acceptance. Full ART-03 NOT_RUN."
	return result
