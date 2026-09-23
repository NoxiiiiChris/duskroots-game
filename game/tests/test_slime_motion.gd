extends SceneTree
const Lab = preload("res://scenes/slime_lab.tscn")
var checks := 0
var failures: Array[String] = []
var lab: Node3D
var actor: SlimeMotion
var capture := false
var report_root := "res://../artifacts/slime/2026-09-12-v1"

func _initialize() -> void:
	call_deferred("run")

func verify(condition: bool,message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func reset() -> void:
	lab.reset_actor()
	actor.set_physics_process(false)
	actor.locomotion_enabled = false
	actor.contact_targets = [lab.target]
	actor.desired_direction = Vector3.RIGHT
	lab.target.global_position = Vector3(.2,0,0)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report-root="): report_root = arg.trim_prefix("--report-root=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(report_root))
	capture = "--capture-slime" in OS.get_cmdline_user_args()
	lab = Lab.instantiate()
	root.add_child(lab)
	actor = lab.slime
	lab.set_physics_process(false)
	actor.set_physics_process(false)
	await physics_frame
	verify(actor.visual.sprite_frames.get_animation_names().size()==32,"exactly 32 clips")
	var frame_count := 0
	for clip: String in actor.data.timing_ms:
		for direction: String in actor.data.directions:
			var name := clip+"_"+direction
			var frames: SpriteFrames = actor.visual.sprite_frames
			verify(frames.has_animation(name),"clip exists: "+name)
			verify(frames.get_animation_loop(name)==(clip in ["idle","walk"]),"loop: "+name)
			verify(frames.get_frame_count(name)==actor.data.timing_ms[clip].size(),"frame count: "+name)
			for i in frames.get_frame_count(name):
				frame_count += 1
				verify(frames.get_frame_texture(name,i).get_size()==Vector2(96,96),"canvas: "+name)
				verify(is_equal_approx(frames.get_frame_duration(name,i)/frames.get_animation_speed(name)*1000,float(actor.data.timing_ms[clip][i])),"timing: "+name)
	verify(frame_count==416,"416 native frames loaded")
	reset()
	var die_on_contact := func(_target: Node3D): actor.kill()
	actor.contact_hit.connect(die_on_contact)
	actor.request_attack(Vector3.RIGHT)
	actor.advance(.9)
	verify(actor.dead and actor.falling_after_death,"death inside contact callback stops attack immediately")
	verify(not actor.marker_log.has("impact"),"no later attack marker after lethal contact callback")
	actor.contact_hit.disconnect(die_on_contact)
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.35)
	var phase := actor.time_ms
	actor.request_walk(Vector3.FORWARD)
	verify(is_equal_approx(phase,actor.time_ms),"direction change preserves phase")
	verify(actor.height_px>0,"walk has visual flight")
	actor.request_walk(Vector3.ZERO)
	verify(actor.state=="walk","stop waits for landing")
	actor.advance(.8)
	verify(actor.state=="idle" and is_zero_approx(actor.height_px),"stop lands then idles")
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.35)
	verify(actor.request_attack(Vector3.FORWARD),"attack accepted while walk flies")
	verify(actor.state=="walk" and actor.attack_pending,"attack waits for contact")
	actor.advance(.35)
	verify(actor.state=="attack","attack begins at contact")
	var committed := actor.committed_direction
	verify(not actor.request_attack(Vector3.LEFT),"busy attack not restarted")
	actor.request_walk(Vector3.LEFT)
	verify(actor.committed_direction==committed,"attack direction stays locked")
	for delta in [.016,1.3]:
		reset()
		actor.request_attack(Vector3.RIGHT)
		var total := 0.0
		while total<1.4:
			actor.advance(delta)
			total += delta
		verify(lab.hit_count==1,"one target hit with timestep "+str(delta))
		for marker in ["anticipation","takeoff","active_start","impact","active_end","recovery_end"]:
			verify(actor.marker_log.count(marker)==1,"exactly once marker "+marker+" dt="+str(delta))
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(1.3)
	verify(lab.hit_count==0,"walk never hits")
	for mode in ["idle","walk","attack"]:
		reset()
		if mode=="walk": actor.request_walk(Vector3.RIGHT)
		elif mode=="attack": actor.request_attack(Vector3.RIGHT)
		actor.advance(.50)
		var before := actor.height_px
		actor.kill()
		verify(actor.dead and not actor.attack_pending,"immediate logical death: "+mode)
		verify(not actor.register_hit(lab.target),"no damage after death: "+mode)
		verify(is_equal_approx(actor.height_px,before),"death does not teleport down: "+mode)
		actor.advance(.016)
		if before>0: verify(actor.height_px>0 and actor.height_px<before,"controlled fall: "+mode)
		actor.advance(1.0)
		actor.advance(2.0)
		verify(actor.state=="death" and actor.visual.frame==15,"death holds puddle: "+mode)
		actor.advance(5.0)
		verify(actor.visual.frame==15,"death cannot revive: "+mode)
	reset()
	actor.locomotion_enabled = true
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.15)
	verify(actor.position.length()<.001,"no sliding during walk preparation")
	actor.advance(.2)
	verify(actor.position.x>.1,"movement concentrated in flight")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.1,3,4)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(.8,1,0)
	lab.add_child(wall)
	await physics_frame
	reset()
	actor.locomotion_enabled = true
	actor.request_attack(Vector3.RIGHT)
	actor.advance(1.1)
	verify(actor.position.x<.4,"visual hop cannot pass wall")
	wall.queue_free()
	if capture and DisplayServer.get_name()!="headless":
		lab.set_physics_process(true)
		var output := ProjectSettings.globalize_path(report_root+"/engine-captures-v2")
		DirAccess.make_dir_recursive_absolute(output)
		for clip: String in actor.data.timing_ms:
			for direction: String in actor.data.directions:
				reset()
				actor.facing = direction
				lab.select_clip(clip)
				lab.target.visible = false
				actor.set_physics_process(true)
				await create_timer(.55).timeout
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(output+"/"+clip+"_"+direction+".png")
				await create_timer(actor.duration_ms()/1000.0).timeout
				actor.set_physics_process(false)
	if "--capture-grid" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		reset()
		actor.facing = "south"
		actor.render_pose()
		lab.target.visible = false
		var output := ProjectSettings.globalize_path(report_root+"/engine-grid")
		DirAccess.make_dir_recursive_absolute(output)
		for factor in [1,2,4]:
			lab.set_zoom(factor)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output+"/slime-%dx.png" % factor)
	var report := {"checks":checks,"failures":failures,"mode":DisplayServer.get_name(),"graphical_playback_32_clips":capture and DisplayServer.get_name()!="headless"}
	var suffix := "graphical" if capture else "headless" if DisplayServer.get_name()=="headless" else "graphical-functional"
	var path := report_root+"/godot-"+suffix+".json"
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify(report))
	lab.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
