extends SceneTree
## A2 review captures (not a test): the rift tool in the real app — the
## crystal on the cursor, the radial of templates, a filled lasso, stairs, a
## wall and a levelled patch, and the element slashes. Prints the edit
## latency (accepted intent -> swapped terrain). Fixed time, 1280x720.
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
	app.zoom_target = 12.0
	app.camera.size = 12.0
	for i in range(60): await process_frame
	# 1) The crystal on the cursor (Shape).
	tool.set_mode(0)
	_point_at(feet+right*2.2-toward*1.2)
	for i in range(3): await process_frame
	var on_screen: Vector2 = app.camera.unproject_position(tool.focus.global_position)
	print("Crystal offset from cursor: %.1f px" % on_screen.distance_to(tool.get_viewport().get_mouse_position()))
	await _shot("crystal_cursor")
	# 2) Radial of templates.
	tool.radial_open = true
	await _shot("radial")
	tool.radial_open = false
	# 3) Strokes: a filled lasso (+1 m), stairs, a wall and a levelled patch.
	app.session.world.player_vitals("local").rift_energy = 100.0
	var cells := _loop(TerrainEdits.column_at(feet.x+right.x*3.0-toward.x*2.0,feet.z+right.z*3.0-toward.z*2.0),Vector2i(12,10))
	await _stroke(0,"free",4,cells,"lasso_16m2")
	await _stroke(0,"stairs",4,_line(TerrainEdits.column_at(feet.x-right.x*2.0-toward.x*1.0,feet.z-right.z*2.0-toward.z*1.0),Vector2i(-1,0),10,3),"stairs")
	await _stroke(0,"wall",6,_line(TerrainEdits.column_at(feet.x-right.x*4.0+toward.x*3.0,feet.z-right.z*4.0+toward.z*3.0),Vector2i(1,0),12,1),"wall")
	await _stroke(1,"level",0,_loop(TerrainEdits.column_at(feet.x+toward.x*4.0,feet.z+toward.z*4.0),Vector2i(8,8)),"level")
	# A big fill (7 x 7 m, 196 columns) for the latency number: the first
	# clear side of the player.
	for origin: Vector2 in [Vector2(1.5,-3.5),Vector2(-8.5,-3.5),Vector2(-3.5,1.5),Vector2(-3.5,-8.5)]:
		await _stroke(0,"free",2,_loop(TerrainEdits.column_at(feet.x+origin.x,feet.z+origin.y),Vector2i(14,14)),"big_fill",false)
		if tool.last_result.get("ok",false): break
	_point_at(feet+right*2.8-toward*2.8)
	await _shot("strokes")
	# 4) The element slashes (Fight).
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

## A closed rectangle loop of `size` columns starting at `start`.
func _loop(start: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(size.x): cells.append(start+Vector2i(x,0))
	for y in range(1,size.y): cells.append(start+Vector2i(size.x-1,y))
	for x in range(size.x-2,-1,-1): cells.append(start+Vector2i(x,size.y-1))
	for y in range(size.y-2,0,-1): cells.append(start+Vector2i(0,y))
	return cells

## An open stroke `length` columns along `direction`, `width` columns wide.
func _line(start: Vector2i, direction: Vector2i, length: int, width: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var side := Vector2i(direction.y,direction.x)
	for w in range(width):
		var row: Array[Vector2i] = []
		for i in range(length): row.append(start+direction*i+side*w)
		if w%2==1: row.reverse()
		cells.append_array(row)
	return cells

func _stroke(mode: int, template: String, steps: int, cells: Array[Vector2i], name: String, shoot: bool = true) -> void:
	tool.set_mode(mode)
	tool.set_template(RiftTool.TEMPLATES.find(template))
	tool.steps = maxi(RiftTool.MIN_STEPS,steps)
	var started := 0
	# Props block edits: shift the stroke to a clear spot nearby.
	for shift: Vector2i in [Vector2i.ZERO,Vector2i(0,4),Vector2i(0,-4),Vector2i(4,0),Vector2i(-4,0),Vector2i(4,4),Vector2i(-4,-4),Vector2i(4,-4),Vector2i(-4,4)]:
		tool.target_column = cells[0]+shift
		tool._begin()
		for cell: Vector2i in cells.slice(1): tool._extend(cell+shift)
		started = Time.get_ticks_usec()
		tool._end()
		if tool.last_result.get("ok",false): break
	if not tool.last_result.get("ok",false): print("Stroke ",name," rejected: ",tool.last_result)
	for i in range(600):
		await process_frame
		if app.world_root.edits_settled(): break
	print("Stroke %s: %d cells, visible after %.0f ms (world latency %.0f ms)" % [name,cells.size(),
		(Time.get_ticks_usec()-started)/1000.0,app.world_root.last_edit_latency_ms])
	if shoot: await _shot(name)

func _point_at(point: Vector3) -> Vector2:
	var screen: Vector2 = app.camera.unproject_position(point)
	Input.warp_mouse(screen)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	Input.parse_input_event(motion)
	return screen

func _shot(name: String, settle: bool = true) -> void:
	if settle:
		for i in range(45): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
