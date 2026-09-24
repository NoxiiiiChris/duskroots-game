extends SceneTree

const TimeSystem = preload("res://scripts/gameplay/time_system.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: " + description)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func dispatch_action(scene: Node, action: String) -> void:
	var pressed := InputEventAction.new()
	pressed.action = action
	pressed.pressed = true
	scene._unhandled_input(pressed)
	var released := InputEventAction.new()
	released.action = action
	released.pressed = false
	scene._unhandled_input(released)

func has_key_binding(action: String, keycode: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return true
	return false

func has_mouse_binding(action: String, button: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button:
			return true
	return false

func walk_to(scene: Node, target: Vector3) -> bool:
	for i in range(400):
		var remaining: Vector3 = target-scene.player.position
		remaining.y = 0
		if remaining.length()<0.4:
			for action: String in ["move_left","move_right","move_up","move_down"]:
				Input.action_release(action)
			return true
		var screen_input: Vector2 = CardinalFacing.world_to_screen(remaining.normalized())
		var input := Vector3(screen_input.x,0,screen_input.y)
		Input.action_press("move_right",maxf(0,input.x))
		Input.action_press("move_left",maxf(0,-input.x))
		Input.action_press("move_down",maxf(0,input.z))
		Input.action_press("move_up",maxf(0,-input.z))
		await physics_frame
	for action: String in ["move_left","move_right","move_up","move_down"]:
		Input.action_release(action)
	print("Route blocked toward ",target," at ",scene.player.position)
	return false

func run() -> void:
	var scene = Node3D.new()
	scene.set_script(load("res://tests/fixtures/bootstrap_app.gd"))
	root.add_child(scene)
	await frames(4)
	check(not scene.started and scene.menu.visible,"Fresh launch shows title; movement is disabled")
	check(scene.player==null and scene.world_root==null,"The title has no world and no player to move")
	check(scene.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"Camera uses orthographic projection")
	check(is_equal_approx(scene.camera.size,scene.CAMERA_DEFAULT_SIZE),"Camera starts at the default zoom")
	scene.begin()
	var deadline := Time.get_ticks_msec()+20000
	while not scene.started and Time.get_ticks_msec()<deadline: await physics_frame
	check(TimeSystem.night_factor(scene.session.world.state.minute)>0.99,"Dawn starts with a dark atmosphere fade")
	check(has_key_binding("zoom_in",KEY_EQUAL) and has_key_binding("zoom_out",KEY_MINUS),"Plus and minus keys are bound to zoom")
	check(has_mouse_binding("zoom_in",MOUSE_BUTTON_WHEEL_UP) and has_mouse_binding("zoom_out",MOUSE_BUTTON_WHEEL_DOWN),"Mouse wheel is bound to zoom")
	var toward: Vector3 = (scene.camera.position-scene.focus).normalized()
	check(absf(toward.x-toward.y)<0.001 and absf(toward.y-toward.z)<0.001,"True isometric equal-axis camera")
	var diagonal: Vector3 = scene.player.movement_vector(Vector2(1,1),false)
	check(absf(diagonal.length()-scene.player.walk_speed())<0.001,"Diagonal movement does not exceed walk speed")
	check(scene.player.movement_vector(Vector2.ZERO,true)==Vector3.ZERO,"Zero input stops horizontal motion")
	var right: Vector3 = scene.player.movement_vector(Vector2.RIGHT,false)
	check(right.dot(scene.camera.global_basis.x)>scene.player.walk_speed()-0.01,"Right input follows screen-right camera axis")
	var up: Vector3 = scene.player.movement_vector(Vector2.UP,false)
	check(up.dot(scene.camera.global_basis.y)>0,"Up input projects toward screen top")
	check(absf(scene.player.movement_vector(Vector2.RIGHT,true).length()-scene.player.run_speed())<0.001,"Sprint uses bounded speed")
	await frames(3)
	scene.session.world.state.minute = 1140
	# Flashlight intensity is intentionally delta-smoothed. A wall-clock wait keeps
	# this integration assertion stable on fast headless physics frames.
	await create_timer(0.12).timeout
	check(scene.flashlight.cone.visible and scene.flashlight.current_intensity>0.1,"Night automatically enables the compact Duskroot flashlight cone")
	check(scene.flashlight.target.distance_to(scene.player.global_position)<=9.01,"Flashlight cone target remains within the compact presentation range")
	scene.session.world.state.minute = 720
	await frames(50)
	check(not scene.flashlight.cone.visible,"Daylight fades the automatic flashlight cone out")
	var default_zoom: float = scene.camera.size
	dispatch_action(scene,"zoom_in")
	check(is_equal_approx(scene.zoom_target,scene.CAMERA_DEFAULT_SIZE-scene.CAMERA_ZOOM_STEP),"Zoom-in changes only the bounded camera target")
	scene._process(0.016)
	check(scene.camera.size<default_zoom and scene.camera.size>scene.zoom_target,"Camera zoom interpolates instead of jumping")
	await frames(30)
	check(absf(scene.camera.size-scene.zoom_target)<0.05,"Camera reaches the requested zoom smoothly")
	for i in range(32):
		dispatch_action(scene,"zoom_in")
	check(is_equal_approx(scene.zoom_target,scene.CAMERA_MIN_SIZE),"Zoom-in clamps at the close camera limit")
	await frames(30)
	check(absf(scene.camera.size-scene.CAMERA_MIN_SIZE)<0.05,"Close camera limit is applied")
	for i in range(32):
		dispatch_action(scene,"zoom_out")
	check(is_equal_approx(scene.zoom_target,scene.CAMERA_MAX_SIZE),"Zoom-out clamps at the distant camera limit")
	await frames(30)
	check(absf(scene.camera.size-scene.CAMERA_MAX_SIZE)<0.15,"Distant camera limit is applied")
	var blocked_zoom: float = scene.zoom_target
	scene.show_menu()
	dispatch_action(scene,"zoom_in")
	check(is_equal_approx(scene.zoom_target,blocked_zoom),"Pause menu blocks accidental zoom input")
	scene.resume()
	scene.animation_showcase.open()
	dispatch_action(scene,"zoom_in")
	check(is_equal_approx(scene.zoom_target,blocked_zoom),"Animation Lab blocks accidental zoom input")
	scene.animation_showcase.close()
	var before: Vector3 = scene.player.position
	Input.action_press("move_right")
	await frames(60)
	Input.action_release("move_right")
	check(scene.player.position.distance_to(before)>1,"Real physics moves player from input")
	scene.show_menu()
	await frames(2)
	before = scene.player.position
	Input.action_press("move_right")
	await frames(10)
	Input.action_release("move_right")
	check(scene.player.position.distance_to(before)<0.02,"Local menu prevents movement")
	scene.resume()
	# Former house/stream coordinates are now ordinary traversable empty ground.
	scene.player.position = Vector3(-8,0.1,1)
	scene.player.velocity = Vector3.ZERO
	Input.action_press("move_up")
	Input.action_press("move_right")
	await frames(190)
	Input.action_release("move_up")
	Input.action_release("move_right")
	check(scene.player.position.z<-4.0,"Former house footprint is traversable without a hidden wall")
	scene.player.position = Vector3(8.5,0.3,-9)
	scene.player.velocity = Vector3.ZERO
	Input.action_press("move_right")
	Input.action_press("move_down")
	await frames(225)
	Input.action_release("move_right")
	Input.action_release("move_down")
	check(scene.player.position.x>14.6 and scene.player.is_on_floor(),"Former bridge footprint has continuous bootstrap collision")
	scene.player.position = Vector3(8.5,0.1,3)
	scene.player.velocity = Vector3.ZERO
	Input.action_press("move_right")
	Input.action_press("move_down")
	await frames(130)
	Input.action_release("move_right")
	Input.action_release("move_down")
	check(scene.player.position.x>12,"Former stream bank no longer blocks empty-world traversal")
	scene.player.position = Vector3(-8,0.1,-6)
	scene.focus = scene.player.position
	scene.place_camera()
	await frames(3)
	check(not scene.player.occluded_outline.visible,"Removed house cannot leave an invisible occluder")
	var occluder := StaticBody3D.new()
	occluder.collision_layer = 2
	occluder.position = scene.player.position+scene.CAMERA_OFFSET.normalized()*5.2
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5,5,5)
	blocker.shape = shape
	occluder.add_child(blocker)
	scene.add_child(occluder)
	await frames(3)
	check(scene.player.occluded_outline.visible,"Isolated test collider still activates preserved occlusion silhouette")
	occluder.queue_free()
	await frames(3)
	scene.restart()
	check(scene.player.position.distance_to(Vector3(0,0.1,5))<0.01,"Restart restores spawn")
	var route_ok := true
	var route := [Vector3(-8,0,0.5),Vector3(0,0,0.5),Vector3(0,0,-9),Vector3(-8,0,-9),Vector3(-8,0,-13),Vector3(-8,0,-9),Vector3(2.7,0,-9),Vector3(2.7,0,-0.5),Vector3(7,0,-0.5),Vector3(7,0,-0.8),Vector3(7,0,-0.5),Vector3(9.5,0,-0.5),Vector3(9.5,0,-9),Vector3(16,0,-9),Vector3(17,0,-15)]
	for destination: Vector3 in route:
		if not await walk_to(scene,destination):
			route_ok = false
			break
		await frames(2)
	check(route_ok,"Complete walk traverses the neutral bootstrap without teleporting")
	scene.player.position = Vector3(200,0,-200)
	await frames(2)
	check(scene.player.position.x<=24 and scene.player.position.z>=-22,"World bounds contain movement")
	print("FOUNDATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
