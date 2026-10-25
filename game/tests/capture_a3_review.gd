extends SceneTree
## A3 review captures (not a test): built columns per material (look variant
## C) with a layered block, the matter memory list, the radial with its
## material ring, the fusion panel and the three rift remnant kinds. Fixed
## time, 1280x720. Usage:
## Godot --path game --script res://tests/capture_a3_review.gd -- [tag]
## Writes artifacts/a3-review/<tag>_<shot>.png.

var app: Node
var tool: RiftTool
var directory := ""
var tag := "a3"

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
	directory = ProjectSettings.globalize_path("res://../artifacts/a3-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 780
	app.player.controls_enabled = false
	tool = app.tool
	var world: DuskrootWorld = app.session.world
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = 240
	world.credit_matter("local",gains)
	for shape: String in MaterialRegistry.DISCOVERABLE_SHAPES: world.learn_shape("local",shape)
	world.learn_recipe("local","glass")
	world.learn_recipe("local","brick")
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0,right.z).normalized()
	var toward: Vector3 = -app.camera.global_transform.basis.z
	toward = Vector3(toward.x,0,toward.z).normalized()
	app.zoom_target = 14.0
	app.camera.size = 14.0
	for i in range(60): await process_frame
	# 1) A row of 2x2 blocks, 1 m high, one per material; then a layered one.
	var origin := TerrainEdits.column_at(feet.x-right.x*3.5-toward.x*1.5,feet.z-right.z*3.5-toward.z*1.5)
	var step := Vector2i(roundi(right.x*3.0),roundi(right.z*3.0))
	var row := Vector2i(roundi(-toward.x*3.0),roundi(-toward.z*3.0))
	var index := 0
	for id: String in MaterialRegistry.BUILDABLE:
		var at := origin+step*(index%5)+row*(index/5)
		await _block(at,id,4)
		index += 1
	var layered := origin+step*4+row
	await _block(layered,"earth",4)
	await _block(layered,"stone",6)
	world.spend_matter("local",{"stone":200})
	tool.set_action("shape")
	tool.set_material("stone")
	_point_at(feet+right*2.0)
	await _shot("materials")
	# 1b) Ghost preview of a raised area (stroke held, not released).
	tool.set_material("brick")
	tool.steps = 6
	var ghost := origin+row*3
	tool.target_column = ghost
	tool._begin()
	for cell: Vector2i in _rect(ghost,Vector2i(6,4)): tool.strokes.extend(cell)
	tool.ghosts.clear()
	tool.ghosts.update()
	await _shot("ghost_preview",false)
	tool._cancel()
	# 1b') Dissolve ghost: the whole cut volume (stroke held).
	tool.set_action("dissolve")
	tool.steps = 4
	tool.target_column = origin-row*2
	tool._begin()
	for cell: Vector2i in _rect(origin-row*2,Vector2i(6,4)): tool.strokes.extend(cell)
	tool.ghosts.clear()
	tool.ghosts.update()
	await _shot("dissolve_preview",false)
	tool._cancel()
	# 1c) Dissolve burst (particles mid-flight).
	tool.set_action("dissolve")
	tool.steps = 2
	var pit := origin-row*2
	tool.target_column = pit
	tool._begin()
	for cell: Vector2i in _rect(pit,Vector2i(6,4)): tool.strokes.extend(cell)
	tool._end()
	for i in range(6): await process_frame
	print("Dissolve result ",tool.last_result.get("ok",false)," ",tool.last_result.get("reason","")," particles ",app.particles.active)
	await _shot("dissolve_particles",false)
	tool.set_action("shape")
	# 3) Fusion panel.
	app.fusion.open()
	world.learn_recipe("local","ice_frozen")
	app.fusion.slots.assign(["sand","element:flame"])
	await _shot("fusion")
	app.fusion.close()
	# 4) The three remnant kinds next to the player (look review).
	for k in range(3):
		var kind: String = WorldRemnants.KINDS[k]
		var node := RiftFx.make_remnant(kind,17+k,["nature","earth","frost"][k])
		var spot := feet+toward*1.8+right*(k-1)*1.4
		var hit: Dictionary = app.world_root.terrain_ray(spot.x,spot.z,app.player.get_rid())
		node.position = hit.position if not hit.is_empty() else spot
		app.world_root.add_child(node)
	app.zoom_target = 8.0
	app.camera.size = 8.0
	tool.lore_card = {"ancient":"sylvaroth","line":3,"time":7.0}
	await _shot("remnants")
	# 5) The six Ancient trace props (pipeline art) in a row, the nearest
	# with its [E] prompt, and the lore card E shows.
	tool.lore_card = {}
	var catalogue: WorldPropCatalog = app.world_root.props
	var slot := 0
	for id: String in ["trace_root","trace_footprint","trace_spiral","trace_vent","trace_frozen","trace_meteor"]:
		var prop := catalogue.by_id(id)
		if prop.is_empty():
			print("Trace missing in catalogue: ",id)
			continue
		var spot := feet+toward*5.0+right*(slot-2.5)*2.8
		var hit: Dictionary = app.world_root.terrain_ray(spot.x,spot.z,app.player.get_rid())
		var node := WorldPropScatter.build({"prop":prop,"x":spot.x,"z":spot.z,"flip":false,"key":"capture_"+id},hit.position.y if not hit.is_empty() else feet.y)
		AncientTrace.attach(node,["sylvaroth","gaiathyr","nerevyth","pyrathos","iskariel",""][slot],WorldPropScatter.row_metres(prop)*float((prop.texture as Texture2D).get_height()))
		app.world_root.add_child(node)
		slot += 1
	app.zoom_target = 14.0
	app.camera.size = 14.0
	tool.read_trace("local","pyrathos")
	await _shot("traces")
	print("A3 review done")
	quit(0)

## Builds a 2x2 block of `id` up to `steps` above the ground at `at`.
func _block(at: Vector2i, id: String, steps: int) -> void:
	tool.set_action("shape")
	tool.set_template(0)
	tool.set_material(id)
	tool.steps = steps
	tool.target_column = at
	tool._begin()
	tool.base_level = app.world_root.authority.natural.column(at).x
	for cell: Vector2i in [at+Vector2i(1,0),at+Vector2i(1,1),at+Vector2i(0,1)]: tool.strokes.extend(cell)
	tool._end()
	if not tool.last_result.get("ok",false): print("Block ",id," rejected: ",tool.last_result.get("reason",""))
	for i in range(600):
		await process_frame
		if app.world_root.edits_settled(): break

## Serpentine rows covering a `size` rectangle from `start` (a filled stroke).
func _rect(start: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(size.y):
		for x in range(size.x): cells.append(start+Vector2i(x if y%2==0 else size.x-1-x,y))
	return cells

func _point_at(point: Vector3) -> void:
	var screen: Vector2 = app.camera.unproject_position(point)
	app.tool.aimer.pointer = RiftToolAim.Pointer.HELD
	Input.warp_mouse(screen)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	Input.parse_input_event(motion)

func _shot(name: String, settle: bool = true) -> void:
	if settle:
		for i in range(45): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
