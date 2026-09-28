extends SceneTree
## A1 review captures (not a test): terrain v5 in the real app plus edits made
## through the world's edit authority (soft mound, hard wall and pit, a
## trench dug from a lake that floods). Fixed time, 1280x720.
## Usage: Godot --path game --script res://tests/capture_a1_review.gd -- [tag] [seed]
## Writes artifacts/a1-review/<tag>_<shot>.png.

var app: Node
var world: GeneratedWorld
var directory := ""
var tag := "a1"
var serial := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed := "1"
	var positional := []
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): positional.append(argument)
	if positional.size()>0: tag = positional[0]
	if positional.size()>1: seed = positional[1]
	root.size = Vector2i(1280,720)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.catalogue_root = "user://duskroot_test_runs/a1_review_worlds"
	app.catalogue = WorldCatalogue.new(app.catalogue_root)
	var created: Dictionary = app.catalogue.create("A1 Review "+str(Time.get_ticks_msec()),seed)
	app.open_world(created.descriptor,"flame")
	for i in range(900):
		await process_frame
		if app.world_ready: break
	world = app.world_root
	directory = ProjectSettings.globalize_path("res://../artifacts/a1-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.player.controls_enabled = false
	for shot: Array in [["noon",720,22.0],["evening",1110,22.0],["night",1380,22.0],["noon_close",720,12.0]]:
		await _shot(shot[0],shot[1],shot[2])
	# Edits on the spawn clearing, 3-5 m around the player.
	var feet: Vector3 = app.player.global_position
	var home := TerrainEdits.column_at(feet.x,feet.z)
	for i in range(4): _edit("raise",home+Vector2i(-8,-4),5,"soft")
	for i in range(3): _edit("raise",home+Vector2i(0,7),3,"hard")
	for x in range(-2,3): for i in range(2): _edit("raise",home+Vector2i(x*2,10),2,"hard")
	for i in range(4): _edit("lower",home+Vector2i(8,-3),4,"hard")
	for i in range(3): _edit("lower",home+Vector2i(8,4),5,"soft")
	await _settle()
	await _shot("edits",720,14.0)
	await _shot("edits_night",1380,14.0)
	# Lake: dig a trench inland from the nearest bank; it floods.
	var bank := _find_bank(home)
	if bank.x!=999999:
		var target := (Vector2(bank)+Vector2(0.5,0.5))*0.5
		await _hop(Vector3(target.x-3.0,0,target.y))
		var surface := world.authority.water(bank+Vector2i(1,0))
		for k in range(0,10):
			var column := bank-Vector2i(k,0)
			var guard := 0
			while world.authority.height(column)>=surface-1 and guard<12:
				_edit("lower",column,2,"soft")
				guard += 1
		await _settle()
		await _shot("flood",720,14.0)
	print("A1 review done")
	quit(0)

func _edit(op: String, center: Vector2i, size: int, style: String) -> void:
	serial += 1
	# Captures bypass the rate limit by spacing intents on the authority clock.
	world.authority.gate.clock = func() -> int: return serial*100
	var result := world.submit_edit({"intent_id":"review:%d" % serial,"actor":"local","op":op,"center":[center.x,center.y],
		"size":size,"style":style,"base_revision":world.authority.revision()})
	if not result.ok: print("edit refused: ",result.reason," at ",center)

func _settle() -> void:
	for i in range(600):
		await process_frame
		if world.edits_settled(): break
	print("edit rebuild %.1f ms, submit-to-swap %.1f ms" % [world.last_rebuild_ms,world.last_edit_latency_ms])

func _shot(name: String, minute: int, size: float) -> void:
	app.session.world.state.minute = minute
	app.zoom_target = size
	app.camera.size = size
	for i in range(90): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)

## A dry column whose east neighbour is lake water, nearest to `home`.
func _find_bank(home: Vector2i) -> Vector2i:
	var natural := world.authority.natural
	for radius in range(8,400,4):
		for x in range(-radius,radius+1,2):
			for y: int in [-radius,radius]:
				for at: Vector2i in [home+Vector2i(x,y),home+Vector2i(y,x)]:
					var here := natural.column(at)
					var east := natural.column(at+Vector2i(1,0))
					if here.y==TerrainEdits.NO_WATER and east.y!=TerrainEdits.NO_WATER and here.x<=east.y+2: return at
	return Vector2i(999999,0)

func _hop(target: Vector3) -> void:
	var guard := 0
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5 and guard<400:
		guard += 1
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),10.0)
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		for i in range(30): await physics_frame
	for i in range(300):
		await process_frame
		if world.runtime.settled() and i>60: break
	# A long hop can leave the world briefly re-streaming (not READY).
	for i in range(900):
		if world.status=="READY": break
		await process_frame
	var hit := world.terrain_ray(target.x,target.z,app.player.get_rid())
	if not hit.is_empty():
		app.player.position = hit.position+Vector3.UP*0.1
		app.last_safe_position = app.player.position
	await process_frame
