extends SceneTree
## A4 diagnostic captures (not a test): the soft/hard switch while building
## (user bug 2026-09-27). Builds soft, overbuilds hard, cuts in the other
## style and photographs each step close up. 1280x720, fixed time.
## Godot --path game --script res://tests/capture_a4_stylemix.gd -- [tag]
## Writes artifacts/a4-review/<tag>_<shot>.png.

var app: Node
var tool: RiftTool
var directory := ""
var tag := "stylemix"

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
	directory = ProjectSettings.globalize_path("res://../artifacts/a4-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 780
	app.player.controls_enabled = false
	tool = app.tool
	var world: DuskrootWorld = app.session.world
	world.credit_matter("local",{"earth":2000,"stone":2000})
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0,right.z).normalized()
	var toward: Vector3 = -app.camera.global_transform.basis.z
	toward = Vector3(toward.x,0,toward.z).normalized()
	app.zoom_target = 9.0
	app.camera.size = 9.0
	for i in range(60): await process_frame
	var origin := TerrainEdits.column_at(feet.x+toward.x*2.0-right.x*7.0,feet.z+toward.z*2.0-right.z*7.0)
	# Stand in front of the area (toward the camera) so it is in view.
	var middle := (Vector2(origin)+Vector2(6,5))*TerrainEdits.COLUMN_METRES
	var stand := Vector3(middle.x,feet.y,middle.y)-toward*5.5
	var hit: Dictionary = app.world_root.terrain_ray(stand.x,stand.z,app.player.get_rid())
	app.player.global_position = (hit.position if not hit.is_empty() else stand)+Vector3.UP*0.1
	for i in range(90): await process_frame
	_point_at(app.player.global_position+right*6.0)
	await _stroke(0,"soft","earth",origin,Vector2i(8,6),4)
	await _shot("1_soft_block")
	await _stroke(0,"hard","stone",origin+Vector2i(4,2),Vector2i(8,6),6)
	await _shot("2_hard_overbuild")
	await _stroke(1,"hard","",origin+Vector2i(1,1),Vector2i(3,3),3)
	await _shot("3_hard_cut_in_soft")
	await _stroke(1,"soft","",origin+Vector2i(7,4),Vector2i(3,3),3)
	await _shot("4_soft_cut_in_hard")
	await _stroke(0,"soft","earth",origin+Vector2i(1,1),Vector2i(3,3),5)
	await _shot("5_soft_refill")
	print("A4 stylemix done")
	quit(0)

## One lasso stroke over a filled rectangle from the ground at `start`.
func _stroke(mode: int, style: String, material: String, start: Vector2i, size: Vector2i, steps: int) -> void:
	tool.set_action(["shape","dissolve","fight"][mode])
	tool.set_template(0)
	tool.style = style
	if not material.is_empty(): tool.set_material(material)
	tool.steps = steps
	tool.target_column = start
	tool._begin()
	for y in range(size.y):
		for x in range(size.x): tool.strokes.extend(start+Vector2i(x if y%2==0 else size.x-1-x,y))
	tool.strokes.extend(start+Vector2i(0,size.y-1))
	tool.strokes.extend(start+Vector2i(0,1))
	tool._end()
	print("Stroke ",["shape","dissolve"][mode]," ",style," -> ",tool.last_result.get("ok",false)," ",tool.last_result.get("reason",""))
	for i in range(600):
		await process_frame
		if app.world_root.edits_settled(): break

func _point_at(point: Vector3) -> void:
	var screen: Vector2 = app.camera.unproject_position(point)
	app.tool.aimer.pointer = RiftToolAim.Pointer.HELD
	Input.warp_mouse(screen)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	Input.parse_input_event(motion)

func _shot(name: String) -> void:
	for i in range(30): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
