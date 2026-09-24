extends SceneTree

const Spike = preload("res://scripts/world/render_spike.gd")
const ShadowProbe = preload("res://tests/render_spike_shadow_probe.gd")
const PixelProbe = preload("res://tests/render_spike_pixel_probe.gd")
const CurveProbe = preload("res://tests/render_spike_curve_probe.gd")
const CurveRasterProbe = preload("res://tests/render_spike_curve_raster_probe.gd")
var checks := 0
var failures := 0
var app
var spike
var output := ""
var traversal_samples: Array[Dictionary] = []
var render_samples: Dictionary = {}
var render_comparison: Array[Dictionary] = []
const LIGHT_PROBES := {
	"plateau":Vector3(-8,3,-3), "ramp":Vector3(-6,1.5,2),
	"bridge":Vector3(3,3,-4), "roof":Vector3(1,4.1,3),
	"ground_tree":Vector3(7,2.4,1), "plateau_tree":Vector3(-7,5.4,-5),
}

func _initialize() -> void:
	output = ProjectSettings.globalize_path("res://../artifacts/render-spike/latest")
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
	else: print("PASS: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func walk_segment(start: Vector3, destination: Vector3, mode: String, label: String) -> void:
	app.player.position = start
	app.player.velocity = Vector3.ZERO
	await frames(12)
	var delta: Vector3 = destination-start
	var screen_input: Vector2 = CardinalFacing.world_to_screen(Vector3(delta.x,0,delta.z).normalized())
	var input := Vector3(screen_input.x,0,screen_input.y)
	var actions: Array[String] = []
	if input.x>0.1: actions.append("move_right")
	if input.x< -0.1: actions.append("move_left")
	if input.z>0.1: actions.append("move_down")
	if input.z< -0.1: actions.append("move_up")
	for action in actions: Input.action_press(action)
	var samples: Array[Vector3] = []
	var floor_misses := 0
	var max_step := 0.0
	var missing_input_ticks := 0
	var external_missing_input_ticks := 0
	var injected_release_observed := false
	var injected_release_recovered := false
	var input_interruptions: Array[Dictionary] = []
	var previous: Vector3 = app.player.position
	for i in range(600):
		await physics_frame
		var point: Vector3 = app.player.position
		# A focus change can clear a one-shot synthetic hold. Exercise that state
		# explicitly, then restore only this test's owned actions every tick.
		if i==4:
			for action in actions: Input.action_release(action)
		var missing: Array[String] = []
		for action in actions:
			if not Input.is_action_pressed(action): missing.append(action)
		if not missing.is_empty():
			missing_input_ticks += 1
			if i!=4: external_missing_input_ticks += 1
			if input_interruptions.size()<8:
				input_interruptions.append({"tick":i,"injected_control":i==4,"missing_actions":missing,"controls_enabled":app.player.controls_enabled,"action_locked":app.player.action_locked,"window_focused":root.has_focus(),"position":point})
		if i==4: injected_release_observed = missing.size()==actions.size()
		for action in actions: Input.action_press(action)
		if i==4: injected_release_recovered = actions.all(func(action: String) -> bool: return Input.is_action_pressed(action))
		samples.append(point)
		max_step = maxf(max_step,point.distance_to(previous))
		previous = point
		if not app.player.is_on_floor(): floor_misses += 1
		if Vector2(point.x-destination.x,point.z-destination.z).length()<0.12: break
	for action in actions: Input.action_release(action)
	await frames(6)
	var final: Vector3 = app.player.position
	check(Vector2(final.x-destination.x,final.z-destination.z).length()<0.2,label+" reaches destination: "+mode+" / "+str(final))
	check(absf(final.y-destination.y)<0.06,label+" finishes on intended elevation: "+mode)
	check(floor_misses==0 and max_step<0.2,label+" continuous grounded contact without teleport/jump: "+mode+" misses="+str(floor_misses))
	check(injected_release_observed and injected_release_recovered,label+" test-owned input recovers from explicit release control: "+mode)
	traversal_samples.append({"mode":mode,"segment":label,"samples":samples,"floor_misses":floor_misses,"max_step_metres":max_step,"missing_input_ticks":missing_input_ticks,"external_missing_input_ticks":external_missing_input_ticks,"input_interruptions":input_interruptions,"input_policy":"reassert_owned_actions_each_physics_tick"})
	await capture(mode+"-"+label)

func capture(label: String) -> void:
	if not "--visual" in OS.get_cmdline_user_args(): return
	await frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(output+"/"+label+".png")
	check(error==OK,"Real renderer capture "+label)
	var samples: Dictionary = {}
	for name: String in LIGHT_PROBES:
		var screen: Vector2 = app.camera.unproject_position(LIGHT_PROBES[name])
		var center := Vector2i(screen.round())
		var colour := Vector3.ZERO
		for y in range(-1,2):
			for x in range(-1,2):
				var value := image.get_pixelv(center+Vector2i(x,y))
				colour += Vector3(value.r,value.g,value.b)/9.0
		samples[name] = colour
	render_samples[label] = samples

func compare_lighting() -> void:
	if not "--visual" in OS.get_cmdline_user_args(): return
	# Fixed 3x3 interior probes, same camera/light/palette, tolerance 16/255
	# per averaged channel allows raster/shadow-map edges, not large dark wedges.
	for label: String in ["overview","light-7.0","light-4.0","light--5.0"]:
		for name: String in LIGHT_PROBES:
			var reference: Vector3 = render_samples["reference_3d-"+label][name]
			var sprite: Vector3 = render_samples["spatial_2d-"+label][name]
			var difference: Vector3 = (reference-sprite).abs()
			var error := maxf(difference.x,maxf(difference.y,difference.z))
			render_comparison.append({"view":label,"probe":name,"reference":reference,"sprite":sprite,"max_channel_error":error})
			check(error<=16.0/255.0,"Light/height pixel equivalence "+label+" / "+name+" error="+str(error))
	var response := 0.0
	for name: String in LIGHT_PROBES:
		var a: Vector3 = render_samples["spatial_2d-light-7.0"][name]
		var b: Vector3 = render_samples["spatial_2d-light--5.0"][name]
		response = maxf(response,(a-b).length())
	check(response>0.02,"Moving light produces a measurable sprite response: "+str(response))

func check_interactions() -> void:
	check(spike.configure_interactions(app.world_root.generation_config,app.world_root.origin_address,
		app.world_root.get_node("BootstrapSurface")),"Configure isolated two-level semantic interaction")
	await frames(4)
	var lower_cursor: Vector2 = app.camera.unproject_position(Vector3(4,0.7,-3))
	var upper_cursor: Vector2 = app.camera.unproject_position(Vector3(4,3.7,-3))
	for mode: String in Spike.MODES:
		spike.switch_mode(mode)
		var next_enabled := mode=="reference_3d"
		app.player.position = Vector3(4,0.1,-1.5)
		app.player.velocity = Vector3.ZERO
		await frames(12)
		var lower_pick: Dictionary = spike.pick_target(lower_cursor,app.camera,app.player)
		var upper_pick: Dictionary = spike.pick_target(upper_cursor,app.camera,app.player)
		check(lower_pick.get("target_id")=="probe-lower" and upper_pick.get("target_id")=="probe-upper","HEIGHT-02 camera rays identify distinct same-XZ objects: "+mode)
		var before: Dictionary = spike.interaction_state.snapshot()
		var upper_revision: int = spike.interaction_state.target("probe-upper").revision
		var result: Dictionary = spike.interact_screen(upper_cursor,app.camera,app.player,"local-player",mode+"-wrong-level",upper_revision,"spike_probe")
		check(not result.accepted and result.reason=="unreachable_surface" and spike.interaction_state.snapshot()==before,"HEIGHT-02 ground actor cannot mutate upper target: "+mode+" / "+str(result))
		var lower_revision: int = spike.interaction_state.target("probe-lower").revision
		result = spike.interact_screen(lower_cursor,app.camera,app.player,"local-player",mode+"-missing-tool",lower_revision,"none")
		check(not result.accepted and spike.interaction_state.snapshot()==before,"HEIGHT-02 missing tool cannot mutate either target: "+mode)
		# A server-side line-of-sight obstacle does not intersect the camera ray.
		var wall := StaticBody3D.new()
		wall.position = Vector3(4,0.8,-2.2)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.4,1.2,0.2)
		collision.shape = shape
		wall.add_child(collision)
		app.add_child(wall)
		await frames(3)
		result = spike.interact_screen(lower_cursor,app.camera,app.player,"local-player",mode+"-occluded",lower_revision,"spike_probe")
		check(not result.accepted and result.reason=="occluded" and spike.interaction_state.snapshot()==before,"HEIGHT-02 actual actor visibility ray blocks an otherwise pickable target: "+mode+" / "+str(result))
		wall.queue_free()
		await frames(3)
		result = spike.interact_screen(lower_cursor,app.camera,app.player,"local-player",mode+"-lower",lower_revision,"spike_probe",next_enabled)
		check(result.accepted and spike.interaction_state.target("probe-lower").enabled==next_enabled and spike.interaction_state.target("probe-upper")==before.targets["probe-upper"],"HEIGHT-02 lower click commits only lower target: "+mode+" / "+str(result))
		var committed: Dictionary = spike.interaction_state.snapshot()
		var replay: Dictionary = spike.interact_screen(lower_cursor,app.camera,app.player,"local-player",mode+"-lower",lower_revision,"spike_probe",next_enabled)
		check(replay==result and spike.interaction_state.snapshot()==committed,"HEIGHT-02 repeated actual click cannot double-commit: "+mode)
		await capture(mode+"-interaction-lower")
		app.player.position = Vector3(4,3.1,-4.5)
		app.player.velocity = Vector3.ZERO
		await frames(12)
		result = spike.interact_screen(upper_cursor,app.camera,app.player,"local-player",mode+"-upper",upper_revision,"spike_probe",next_enabled)
		check(result.accepted and spike.interaction_state.target("probe-upper").enabled==next_enabled and spike.interaction_state.target("probe-lower")==committed.targets["probe-lower"],"HEIGHT-02 upper actor commits only upper target: "+mode+" / "+str(result))
		await capture(mode+"-interaction-upper")
	check(spike.pick_target(Vector2(NAN,0),app.camera,app.player).is_empty(),"Nonfinite screen aim rejects before physics")
	check(spike.pick_target(Vector2(-10,-10),app.camera,app.player).is_empty(),"Outside viewport aim rejects before physics")

func check_maps() -> void:
	var right := Vector3(1,0,-1).normalized()
	var up := Vector3(-1,2,-1).normalized()
	for kind: String in spike.manifest.assets:
		var entry: Dictionary = spike.manifest.assets[kind]
		var directory: String = ProjectSettings.globalize_path(Spike.BAKE_ROOT+"/"+kind+"/")
		var albedo := Image.load_from_file(directory+"albedo.png")
		var normal := Image.load_from_file(directory+"normal.exr")
		var position := Image.load_from_file(directory+"position.exr")
		var height := Image.load_from_file(directory+"height.exr")
		var size := Vector2i(entry.size[0],entry.size[1])
		check(albedo.get_size()==size and normal.get_size()==size and position.get_size()==size and height.get_size()==size,"ART-01 aligned map dimensions: "+kind)
		var bad_mask := 0
		var bad_normal := 0
		var max_error := 0.0
		var max_height := 0.0
		for y in range(size.y):
			for x in range(size.x):
				var a := albedo.get_pixel(x,y)
				var n := normal.get_pixel(x,y)
				var p := position.get_pixel(x,y)
				var h := height.get_pixel(x,y)
				if not (a.a==n.a and a.a==p.a and a.a==h.a): bad_mask += 1
				if a.a<0.5: continue
				var vector := Vector3(n.r,n.g,n.b)*2.0-Vector3.ONE
				if absf(vector.length()-1)>0.005: bad_normal += 1
				var point := Vector3(p.r,p.g,p.b)
				var px: float = (point.dot(right)-entry.bounds[0])*entry.pixels_per_metre-0.5
				var py: float = (entry.bounds[3]-point.dot(up))*entry.pixels_per_metre-0.5
				max_error = maxf(max_error,maxf(absf(px-x),absf(py-y)))
				max_height = maxf(max_height,absf(h.r-p.g))
		check(bad_mask==0,"ART-01 exact silhouettes across all maps: "+kind)
		check(bad_normal==0,"ART-02 numeric normals retain unit length: "+kind)
		check(max_error<0.2,"ART-01 position projects to same raster within 0.2 px: "+kind+" / "+str(max_error))
		check(max_height<0.005,"Height and position are separate synchronized maps: "+kind)

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	# No world exists at the title: begin() opens the (unsaved) test world.
	app.begin()
	app.session.save_enabled = false
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	# A/B captures must share a fixed camera, not different points in follow lerp.
	# This disables only this fixture's presentation process, not player physics.
	app.set_process(false)
	app.focus = Vector3(0,0,-2)
	app.place_camera()
	spike = Spike.new()
	app.add_child(spike)
	var loaded: bool = spike.configure("reference_3d")
	check(loaded,"Isolated bake manifest and every artifact hash validate")
	if not loaded:
		app.queue_free()
		await process_frame
		quit(1)
		return
	check_maps()
	await frames(8)
	var initial_bodies: Array = spike.bodies.duplicate()
	var before: Dictionary = app.session.world.state.duplicate(true)
	for mode: String in Spike.MODES:
		# The prior mode ends with a different light position: restore the baseline.
		spike.moving_light.position = Vector3(4,4,2)
		spike.set_roof_hidden(false)
		check(spike.switch_mode(mode),"Reversible explicit renderer feature flag: "+mode)
		check(spike.bodies==initial_bodies,"Renderer swap retains identical spatial colliders: "+mode)
		app.player.position = Vector3(1,0.1,5)
		app.player.velocity = Vector3.ZERO
		await frames(8)
		await capture(mode+"-overview")
		# Space under the bridge and actual upper deck use the unchanged player.
		app.player.position = Vector3(2,0.1,-4)
		app.player.velocity = Vector3.ZERO
		await frames(12)
		check(app.player.is_on_floor() and absf(app.player.position.y)<0.03,"HEIGHT-01 real player stands below deck: "+mode)
		await capture(mode+"-under-bridge")
		app.player.position = Vector3(2,3.1,-4)
		app.player.velocity = Vector3.ZERO
		await frames(12)
		check(app.player.is_on_floor() and absf(app.player.position.y-3)<0.03,"HEIGHT-01 real player stands on deck: "+mode)
		await capture(mode+"-over-bridge")
		spike.set_roof_hidden(true)
		check(spike.bodies==initial_bodies and spike.objects[-1].reference.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"LIGHT-04 roof hide preserves collider and shadow policy: "+mode)
		await capture(mode+"-roof-hidden")
		spike.set_roof_hidden(false)
		await walk_segment(Vector3(-6,0.1,6),Vector3(-6,3,-2),mode,"ramp-up")
		await walk_segment(Vector3(-6,3.1,-2),Vector3(-6,0,6),mode,"ramp-down")
		await walk_segment(Vector3(2,0.1,-6),Vector3(2,0,-2),mode,"walk-under")
		await walk_segment(Vector3(-1,3.1,-4),Vector3(5,3,-4),mode,"walk-over")
		for location: Vector3 in [Vector3(7,3,4),Vector3(4,3,0),Vector3(-5,6,-1)]:
			spike.moving_light.position = location
			await capture(mode+"-light-"+str(location.x))
	compare_lighting()
	await check_interactions()
	var shadow_evidence: Dictionary = {"result":"NOT_RUN","reason":"GPU-only light cases require --visual"}
	var pixel_evidence: Dictionary = {"result":"NOT_RUN","reason":"GPU-only pixel cases require --visual"}
	var curve_evidence: Dictionary = {"result":"NOT_RUN","reason":"GPU-only curve cases require --visual"}
	var curve_raster_evidence: Dictionary = {"result":"NOT_RUN","reason":"GPU-only combined curve/raster cases require --visual"}
	if "--visual" in OS.get_cmdline_user_args():
		shadow_evidence = await ShadowProbe.new().run(self,output,check)
		var controls_before: bool = app.player.controls_enabled
		app.player.controls_enabled = false
		pixel_evidence = await PixelProbe.new().run(self,output,check)
		curve_evidence = await CurveProbe.new().run(self,output,check)
		curve_raster_evidence = await CurveRasterProbe.new().run(self,output,check)
		app.player.controls_enabled = controls_before
	check(app.session.world.state==before,"Isolated semantic probe does not mutate production world or persistence")
	var report := {"checks":checks,"failures":failures,"graphical":"--visual" in OS.get_cmdline_user_args(),"bake":Spike.BAKE_ROOT,"production_activation":false,
		"rendering_method":RenderingServer.get_current_rendering_method(),"rendering_driver":RenderingServer.get_current_rendering_driver_name(),
		"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name()}
	report["traversal"] = traversal_samples
	report["lighting_comparison"] = render_comparison
	report["interaction_state"] = spike.interaction_state.snapshot()
	report["shadow_cases"] = shadow_evidence
	report["pixel_cases"] = pixel_evidence
	report["curve_cases"] = curve_evidence
	report["curve_raster_cases"] = curve_raster_evidence
	var file := FileAccess.open(output+"/"+("graphical" if report.graphical else "headless")+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("RENDER SPIKE: %d checks, %d failures"%[checks,failures])
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
