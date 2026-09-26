extends SceneTree
## A2 review captures (not a test): the rift tool in the real app — focus,
## brush preview, hybrid UI with the radial open, a drawn soft body and a hard
## area, and the element slashes. Fixed time, 1280x720.
## Usage: Godot --path game --script res://tests/capture_a2_review.gd -- [tag]
## Writes artifacts/a2-review/<tag>_<shot>.png.

var app: Node
var tool: RiftTool
var directory := ""
var tag := "a2"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,720)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	for i in range(900):
		await process_frame
		if app.world_ready: break
	directory = ProjectSettings.globalize_path("res://../artifacts/a2-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 780
	app.player.controls_enabled = false
	tool = app.tool
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0,right.z).normalized()
	var toward: Vector3 = -app.camera.global_transform.basis.z
	toward = Vector3(toward.x,0,toward.z).normalized()
	app.zoom_target = 11.0
	app.camera.size = 11.0
	for i in range(60): await process_frame
	# 1) Focus + disc preview (Shape, soft, size 4), mouse over a ground point.
	tool.set_mode(0)
	tool.size = 4
	_point_at(feet+right*2.2-toward*1.2)
	await _shot("shape_preview")
	# 2) Radial open at the cursor.
	tool.radial_open = true
	await _shot("radial")
	tool.radial_open = false
	# 3) A soft body (1 m) and a hard area drawn through the tool.
	app.session.world.player_vitals("local").rift_energy = 100.0
	tool.set_form(2)
	_draw_area(feet+right*1.5-toward*2.0,feet+right*4.0-toward*3.5,4)
	tool.toggle_style()
	tool.set_form(1)
	_draw_area(feet-right*4.0-toward*1.0,feet-right*2.0-toward*3.0,1)
	tool.set_mode(1)
	tool.toggle_style()
	tool.set_form(1)
	_draw_area(feet-right*1.0+toward*2.0,feet+right*1.5+toward*3.0,1)
	for i in range(240):
		await process_frame
		if app.world_root.edits_settled(): break
	tool.set_mode(0)
	_point_at(feet+right*2.8-toward*2.8)
	await _shot("bodies")
	# 4) The element slashes, one capture each (Fight mode).
	tool.set_mode(2)
	for element: String in ["flame","frost","storm","shadow","light","nature"]:
		# The session re-applies the authority's element every frame.
		app.session.world.player_entity("local").primary_element = element
		for i in range(4): await process_frame
		app.session.world.player_vitals("local").rift_energy = 100.0
		tool._cooldown = 0.0
		tool.target_point = feet+right*1.5-toward*0.5
		tool._slash()
		await create_timer(RiftFx.SLASH_SECONDS*0.45).timeout
		await _shot("slash_"+element,false)
	print("A2 review done")
	quit(0)

func _point_at(point: Vector3) -> void:
	var screen: Vector2 = app.camera.unproject_position(point)
	Input.warp_mouse(screen)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	Input.parse_input_event(motion)

func _draw_area(from: Vector3, to: Vector3, steps: int) -> void:
	tool.body_steps = steps
	tool.target_column = TerrainEdits.column_at(from.x,from.z)
	tool.anchor = tool.target_column
	tool.using = true
	tool.target_column = TerrainEdits.column_at(to.x,to.z)
	tool._end()

func _shot(name: String, settle: bool = true) -> void:
	if settle:
		for i in range(45): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
