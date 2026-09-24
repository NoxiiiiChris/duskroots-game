extends SceneTree

const Loader = preload("res://scripts/assets/asset_loader.gd")
const Builder = preload("res://scripts/presentation/sprite_animation_system.gd")
const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
var app
var checks := 0
var failures := 0
var starts: Array = []
var ends: Array = []
var captures := false
var output := ""
var completed := false

func _initialize() -> void:
	captures = "--capture-motion" in OS.get_cmdline_user_args()
	var revision := str(Loader.entry("characters","duskroot_default").get("motion_revision","unknown"))
	output = ProjectSettings.globalize_path("res://../artifacts/motion-"+revision.trim_prefix("quality_"))
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
	else:
		print("PASS: "+message)

func capture(label: String) -> void:
	if not captures:
		return
	await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(output+"/"+label+".png")

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func mouse(pressed: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	event.global_position = point
	root.push_input(event,true)
	await process_frame
	await process_frame

func run() -> void:
	root.close_requested.connect(func(): push_error("MOTION INTERRUPTED: window close requested before completion"))
	# Flat bootstrap floor keeps speed/jump-height measurements terrain-independent.
	app = Node3D.new()
	app.set_script(load("res://tests/fixtures/bootstrap_app.gd"))
	app.tree_exiting.connect(func():
		if not completed: push_error("MOTION INTERRUPTED: application exited before completion"))
	root.add_child(app)
	app.session.save_enabled = false
	app.begin()
	await frames(10)
	app.player.attack_started.connect(func(hand: String,direction: String): starts.append([hand,direction]))
	app.player.attack_ended.connect(func(hand: String,direction: String,cancelled: bool): ends.append([hand,direction,cancelled]))
	var sf: SpriteFrames = app.player.visual.sprite_frames
	var expected := {"idle":2.4,"walk":0.8,"run":0.56,"jump":0.6,"sprint_jump":0.45,"sleep":3.6,"punch_left":0.46,"punch_right":0.46}
	for state: String in expected:
		for d: String in DIRECTIONS:
			var clip := state+"_"+d
			check(sf.has_animation(clip) and sf.get_frame_count(clip)==8,"Eight real frames: "+clip)
			var duration := 0.0
			for i in range(sf.get_frame_count(clip)):
				duration += sf.get_frame_duration(clip,i)/sf.get_animation_speed(clip)
			check(absf(duration-float(expected[state]))<0.00001,"Exact weighted duration: "+clip)
	var metadata := {"test":{"fps":10,"loop":true,"frames":[],"frame_durations_ms":[0]}}
	var paths := {"test":[sf.get_frame_texture("idle_south",0).resource_path]}
	check(not Builder.sequence_validation_errors(metadata,paths,Vector2(256,256)).is_empty(),"Zero duration fails closed")
	metadata.test.frame_durations_ms = [100,100]
	check(not Builder.sequence_validation_errors(metadata,paths,Vector2(256,256)).is_empty(),"Mismatched duration count fails closed")
	app.player.visual.play("walk_east")
	app.player.visual.set_frame_and_progress(5,0.4)
	app.player.play_locomotion("run_north")
	check(app.player.visual.frame==5 and is_equal_approx(app.player.visual.frame_progress,0.4),"Walk/sprint direction transition preserves anatomical step phase")
	app.player.play_locomotion("walk_west")
	check(app.player.visual.frame==5 and is_equal_approx(app.player.visual.frame_progress,0.4),"Sprint/walk transition preserves anatomical step phase")
	app.player.play_directional_state("idle",1.0)
	# Exercise actual viewport dispatch, rather than calling the input handler directly.
	var point: Vector2 = app.camera.unproject_position(app.player.global_position+app.player.movement_vector(Vector2.RIGHT,false)*0.5)
	await mouse(true,point)
	check(starts.size()==1 and starts[0][0]=="left","First real left click starts exactly one left strike")
	var first_direction: String = app.player.facing
	for i in range(3):
		await mouse(false,point)
		await mouse(true,point)
	check(starts.size()==1 and app.player.next_attack_hand=="right","Rapid clicks are dropped without advancing alternation")
	Input.action_press("move_up")
	await frames(2)
	check(app.player.facing==first_direction and Vector2(app.player.velocity.x,app.player.velocity.z).is_zero_approx(),"Attack locks facing and movement until its end")
	Input.action_release("move_up")
	await create_timer(0.8).timeout
	check(starts.size()==1 and ends.size()==1 and not app.player.attack_active,"Held mouse cannot repeat; animation_finished emits one end")
	await mouse(false,point)
	await mouse(true,point)
	check(starts.size()==2 and starts[1][0]=="right","Next accepted click starts only the right hand")
	await mouse(false,point)
	await create_timer(0.55).timeout
	await frames(2)
	check(not app.player.action_locked and str(app.player.visual.animation).begins_with("idle_"),"Strike returns to normal idle")
	var count := starts.size()
	app.show_menu()
	await process_frame
	await mouse(true,Vector2(10,10))
	await mouse(false,Vector2(10,10))
	check(starts.size()==count,"Menu-consumed click does not attack")
	app.resume()
	# A normal GUI Control consuming the click also blocks the unhandled route.
	var panel := Control.new()
	panel.position = app.ui_layer.transform.affine_inverse()*point-Vector2(35,35)
	panel.size = Vector2(70,70)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	app.ui_layer.add_child(panel)
	await process_frame
	await mouse(true,point)
	await mouse(false,point)
	check(starts.size()==count,"GUI-consumed click never reaches attack")
	panel.queue_free()
	await process_frame
	for d: String in CardinalFacing.DIRECTIONS:
		var v := Vector2.UP.rotated(CardinalFacing.DIRECTIONS.find(d)*TAU/4.0)
		var world_direction: Vector3 = app.player.movement_vector(v,false)
		for hand: String in ["left","right"]:
			check(app.player.next_attack_hand==hand and app.player.start_punch(world_direction),"Start "+hand+" toward "+d)
			check(app.player.facing==d and app.player.visual.animation=="punch_"+hand+"_"+d,"Anatomical hand/direction mapping: "+hand+" "+d)
			await create_timer(0.2).timeout
			await capture("attack-"+hand+"-"+d)
			await create_timer(0.4).timeout
			check(not app.player.attack_active and not app.player.action_locked,"Complete "+hand+" "+d)
	# Local displacement measures at both unchanged physics speeds.
	for running: bool in [false,true]:
		app.player.position = Vector3(0,0.1,5)
		app.player.velocity = Vector3.ZERO
		await frames(8)
		Input.action_press("move_right")
		if running: Input.action_press("sprint")
		# Let the eased start reach full speed before measuring.
		await frames(24)
		var before: Vector3 = app.player.position
		var elapsed := 0.0
		for i in range(24):
			await physics_frame
			elapsed += 1.0/Engine.physics_ticks_per_second
		var distance := Vector2(app.player.position.x-before.x,app.player.position.z-before.z).length()
		var speed: float = app.player.run_speed() if running else app.player.walk_speed()
		check(absf(distance/elapsed-speed)<0.2,"Measured movement speed remains "+str(speed))
		var state := "run" if running else "walk"
		check(absf(app.player.visual.speed_scale*app.player.cycle_speed(state)-speed)<0.15,"Playback rate keeps the feet planted at the intended movement speed")
		await capture("sprint-east" if running else "walk-east")
		check(app.player.start_jump(),"Jump starts from locomotion")
		check(app.player.jump_state==("sprint_jump" if running else "jump"),"Correct normal/sprint jump state")
		Input.action_release("move_right")
		Input.action_release("sprint")
		var maximum_y: float = app.player.position.y
		var grounded_landing := false
		var seen := {}
		var ticks := 0
		var landing_captured := false
		while (app.player.jump_active or app.player.jump_landing) and ticks<180:
			await physics_frame
			seen[app.player.visual.frame] = true
			maximum_y = maxf(maximum_y,app.player.position.y)
			if app.player.jump_active: check(app.player.visual.frame<6,"No airborne landing frame")
			if app.player.visual.frame==6:
				grounded_landing = app.player.is_on_floor()
				if captures and not landing_captured:
					await capture("landing-"+str(running))
					landing_captured = true
			ticks += 1
		check(grounded_landing and seen.has(7),"Ground contact precedes landing and recovery")
		check(maximum_y>0.85 and maximum_y<1.15,"Jump height remains consistent with velocity 7 / gravity 24")
		await frames(3)
		check(not app.player.jump_active and not app.player.jump_landing,"Jump cleanly exits after recovery")
	# Full authored one-shots/loops in the real game's existing lab state.
	if captures:
		for state: String in expected:
			for d: String in DIRECTIONS:
				print("MOTION CAPTURE: ",state,"_",d)
				app.player.open_animation_showcase(state+"_"+d)
				await create_timer(float(expected[state])+0.08).timeout
				if d in ["east","west","north"]: await capture("clip-"+state+"-"+d)
		app.player.close_animation_showcase()
		# Freeze only the player's animation clock for exact E/W frame captures;
		# render through the real camera, floor, occlusion and glow at supported zoom.
		var previous_zoom: float = app.zoom_target
		app.zoom_target = app.CAMERA_MIN_SIZE
		app.camera.size = app.zoom_target
		for state: String in ["walk","run"]:
			for d: String in ["east","west"]:
				app.player.open_animation_showcase(state+"_"+d)
				app.player.set_physics_process(false)
				for i in range(8):
					app.player.visual.pause()
					app.player.visual.set_frame_and_progress(i,0.0)
					app.player.sync_occlusion()
					app.player.sync_white_sprite_glow()
					await capture("side-frame-"+state+"-"+d+"-"+str(i))
				app.player.set_physics_process(true)
		app.player.close_animation_showcase()
		app.zoom_target = previous_zoom
		app.camera.size = previous_zoom
	var report := {"checks":checks,"failures":failures,"attacks_started":starts,"attacks_ended":ends,"graphical":captures,"physics":{"walk_speed":app.player.walk_speed(),"run_speed":app.player.run_speed(),"gravity":app.player.GRAVITY,"jump_velocity":app.player.JUMP_VELOCITY}}
	var file := FileAccess.open(output+("/graphical.json" if captures else "/headless.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	print("MOTION INTEGRATION: ",checks," checks; ",failures," failures")
	completed = true
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
