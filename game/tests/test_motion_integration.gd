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
	var revision := str(Loader.entry("characters","rifthollow").get("motion_revision","unknown"))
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

## A4 (user 2026-09-27): never wedge in a hole narrower than the capsule.
## Two blocks leave a 0.5 m slot (one terrain column), 1 m deep, across
## the walking direction (screen right is world -z).
func wedge_checks() -> void:
	var blocks: Array[StaticBody3D] = []
	for side: float in [-1.0,1.0]:
		var body := StaticBody3D.new()
		body.collision_layer = PhysicsLayers.GROUND
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(20.0,1.0,2.0)
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(20.0,0.5,5.0+side*1.25)
		app.add_child(body)
		blocks.append(body)
	await physics_frame
	app.player.position = Vector3(20.0,1.6,5.0)
	app.player.velocity = Vector3.ZERO
	await frames(60)
	check(app.player.position.y>0.8 and app.player.grounded(),"A capsule on the two rims of a narrow slot counts as standing (y %.2f)" % app.player.position.y)
	await frames(20)
	var before: float = app.player.position.y
	check(app.player.start_jump(),"Jumping works from the rims of a narrow slot")
	await frames(20)
	check(app.player.position.y>before+0.2,"The jump lifts the player off the rims")
	await frames(60)
	app.player.position = Vector3(20.0,1.6,5.0)
	app.player.velocity = Vector3.ZERO
	await frames(60)
	Input.action_press("move_right")
	await frames(60)
	Input.action_release("move_right")
	check(absf(app.player.position.z-5.0)>0.6 and app.player.position.y>0.9,"Walking across frees the player from a narrow slot (z %.2f, y %.2f)" % [app.player.position.z,app.player.position.y])
	for body: StaticBody3D in blocks: body.queue_free()
	await frames(4)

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
	# Clip lengths come from the registry (Blender pipeline metadata), never from guesses.
	var entry: Dictionary = Loader.entry("characters","rifthollow")
	var expected := {}
	for state: String in ["idle","walk","run","jump","sprint_jump","fall"]:
		var authored: Dictionary = entry.clips.get(state+"_south",{})
		var total := 0.0
		for ms in authored.get("frame_durations_ms",[]): total += float(ms)/1000.0
		expected[state] = [authored.get("frames",[]).size(),total]
	for state: String in expected:
		for d: String in DIRECTIONS:
			var clip := state+"_"+d
			check(sf.has_animation(clip) and sf.get_frame_count(clip)==int(expected[state][0]) and int(expected[state][0])>=6,"Authored frame count: "+clip)
			var duration := 0.0
			for i in range(sf.get_frame_count(clip)):
				duration += sf.get_frame_duration(clip,i)/sf.get_animation_speed(clip)
			check(absf(duration-float(expected[state][1]))<0.00001,"Exact weighted duration: "+clip)
	var metadata := {"test":{"fps":10,"loop":true,"frames":[],"frame_durations_ms":[0]}}
	var paths := {"test":[sf.get_frame_texture("idle_south",0).resource_path]}
	check(not Builder.sequence_validation_errors(metadata,paths,Vector2(192,192)).is_empty(),"Zero duration fails closed")
	metadata.test.frame_durations_ms = [100,100]
	check(not Builder.sequence_validation_errors(metadata,paths,Vector2(192,192)).is_empty(),"Mismatched duration count fails closed")
	app.player.visual.play("walk_east")
	app.player.visual.set_frame_and_progress(5,0.4)
	app.player.play_locomotion("run_north")
	# 8-frame walk -> 6-frame sprint: the step phase maps proportionally (5.4/8 -> 4.05/6).
	check(app.player.visual.frame==4 and absf(app.player.visual.frame_progress-0.05)<0.001,"Walk/sprint direction transition preserves anatomical step phase")
	app.player.play_locomotion("walk_west")
	check(app.player.visual.frame==5 and is_equal_approx(app.player.visual.frame_progress,0.4),"Sprint/walk transition preserves anatomical step phase")
	app.player.play_directional_state("idle",1.0)
	# Punch clips are not authored yet (user decision 2026-09-24): a real click
	# must fail closed without locking movement or advancing the hand.
	var point: Vector2 = app.camera.unproject_position(app.player.global_position+app.player.movement_vector(Vector2.RIGHT,false)*0.5)
	await mouse(true,point)
	await mouse(false,point)
	check(starts.is_empty() and not app.player.attack_active and not app.player.action_locked and app.player.next_attack_hand=="left","Without punch clips a click starts no strike and locks nothing")
	var jump_phases: Dictionary = entry.get("clip_phases",{}).get("jump",{})
	var sprint_phases: Dictionary = entry.get("clip_phases",{}).get("sprint_jump",{})
	check(jump_phases.has("ground") and not sprint_phases.has("ground"),"Normal jump crouches on the ground; sprint jump keeps its momentum")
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
		if running:
			check(absf(app.player.visual.speed_scale*app.player.cycle_speed(state)-speed)<0.15,"Run playback keeps the feet planted at the intended movement speed")
		else:
			# Walk is capped at 12 fps (pixel-art cadence, user decision 2026-09-25).
			check(is_equal_approx(app.player.visual.speed_scale,app.player.max_locomotion_rate("walk")) and app.player.visual.speed_scale*app.player.cycle_speed(state)<speed,"Walk playback is capped at the pixel-art 12 fps cadence")
		await capture("sprint-east" if running else "walk-east")
		check(app.player.start_jump(),"Jump starts from locomotion")
		check(app.player.jump_state==("sprint_jump" if running else "jump"),"Correct normal/sprint jump state")
		var phases: Dictionary = sprint_phases if running else jump_phases
		var landing_first := int(phases.landing[0])
		var landing_last := int(phases.landing[1])
		if not running:
			check(app.player.jump_windup and is_zero_approx(app.player.velocity.y),"The impulse waits for the ground crouch")
			var windup_ticks := 0
			while app.player.jump_windup and windup_ticks<60:
				check(app.player.is_on_floor() and app.player.visual.frame<=int(phases.ground[1]),"Crouch frames play on the ground")
				await physics_frame
				windup_ticks += 1
			var crouch := float(windup_ticks)/Engine.physics_ticks_per_second
			check(not app.player.jump_windup and crouch>0.15 and crouch<0.25 and app.player.velocity.y>0.0,"Impulse follows after the authored crouch ("+str(crouch)+" s)")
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
			if app.player.jump_active: check(app.player.visual.frame<landing_first,"No airborne landing frame")
			if app.player.visual.frame==landing_first:
				grounded_landing = app.player.is_on_floor()
				if captures and not landing_captured:
					await capture("landing-"+str(running))
					landing_captured = true
			ticks += 1
		check(grounded_landing and seen.has(landing_last),"Ground contact precedes landing and recovery")
		check(seen.has(int(phases.rise_hold)) and seen.has(int(phases.fall_hold)),"Airborne holds are driven by the physics")
		check(maximum_y>0.85 and maximum_y<1.15,"Jump height remains consistent with velocity 7 / gravity 24")
		await frames(3)
		check(not app.player.jump_active and not app.player.jump_landing,"Jump cleanly exits after recovery")
	# Ledge falls: dropped from a height without a jump, landing chosen by height.
	var fall_phases: Dictionary = entry.get("clip_phases",{}).get("fall",{})
	for drop: float in [0.4,1.2,2.6]:
		app.player.position = Vector3(0,0.1+drop,5)
		app.player.velocity = Vector3.ZERO
		var seen_fall := {}
		var saw_fall_clip := false
		var heavy := false
		var landed := false
		var t := 0
		while t<240:
			await physics_frame
			t += 1
			if app.player.fall_active or app.player.fall_landing:
				saw_fall_clip = saw_fall_clip or str(app.player.visual.animation).begins_with("fall_")
				seen_fall[app.player.visual.frame] = true
				heavy = heavy or app.player.fall_heavy
			if app.player.is_on_floor() and not app.player.fall_active and not app.player.fall_landing and t>5:
				landed = true
				break
		var expect_landing := drop>=float(fall_phases.min_height)
		var expect_heavy := drop>=float(fall_phases.heavy_height)
		var land_span: Array = fall_phases.land_heavy if expect_heavy else fall_phases.land_light
		check(landed,"Drop %.1f m lands and returns to normal control" % drop)
		if drop<0.5:
			check(not seen_fall.has(int(fall_phases.land_light[0])) and not seen_fall.has(int(fall_phases.land_heavy[0])),"Low drop %.1f m plays no landing" % drop)
		else:
			check(saw_fall_clip and seen_fall.has(int(fall_phases.hold)),"Drop %.1f m shows the held fall pose" % drop)
			check(expect_landing and seen_fall.has(int(land_span[1])) and heavy==expect_heavy,"Drop %.1f m plays the %s landing" % [drop,"heavy" if expect_heavy else "light"])
	# Full authored one-shots/loops in the real game's existing lab state.
	if captures:
		for state: String in expected:
			for d: String in DIRECTIONS:
				print("MOTION CAPTURE: ",state,"_",d)
				app.player.open_animation_showcase(state+"_"+d)
				await create_timer(float(expected[state][1])+0.08).timeout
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
	await wedge_checks()
	var report := {"checks":checks,"failures":failures,"attacks_started":starts,"attacks_ended":ends,"character":"rifthollow","graphical":captures,"physics":{"walk_speed":app.player.walk_speed(),"run_speed":app.player.run_speed(),"gravity":app.player.GRAVITY,"jump_velocity":app.player.JUMP_VELOCITY}}
	var file := FileAccess.open(output+("/graphical.json" if captures else "/headless.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	print("MOTION INTEGRATION: ",checks," checks; ",failures," failures")
	completed = true
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
