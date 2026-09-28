extends SceneTree
## A4 review captures (not a test): a base built through the real
## authorities: rift core with plot pylons and boundary line, a house (stone
## brick walls, door, window, stepped gable roof), chest and fence; the
## radial with the Bauten ring, the core and chest panels, the home cutaway
## with its note, and the matter echo after a fall. 1280x800, fixed time.
## Godot --path game --script res://tests/capture_a4_review.gd -- [tag]
## Writes artifacts/a4-review/<tag>_<shot>.png.

var app: Node
var tool: RiftTool
var world: GeneratedWorld
var directory := ""
var tag := "a4"
var serial := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,800)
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
	tool = app.tool
	world = app.world_root
	var authority: DuskrootWorld = app.session.world
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = 900
	authority.credit_matter("local",gains)
	for shape: String in MaterialRegistry.DISCOVERABLE_SHAPES: authority.learn_shape("local",shape)
	app.zoom_target = 12.0
	app.camera.size = 12.0
	for i in range(60): await process_frame
	var feet: Vector3 = app.player.global_position
	var home := TerrainEdits.column_at(feet.x,feet.z)+Vector2i(-6,-16)
	# Flat ground for the base: level a 22 x 14 column area.
	var floor := world.authority.height(home+Vector2i(5,4))
	await _stand(home+Vector2i(6,12))
	var targets := []
	for z in range(-2,12):
		for x in range(-4,18): targets.append([home.x+x,home.y+z,floor])
	_terrain(targets.slice(0,150),"level","earth")
	_terrain(targets.slice(150),"level","earth")
	await _settle()
	# Rift core beside the house.
	var core := _structure("place",{"kind":"core","column":[home.x+14,home.y+4],"rot":0})
	print("core ",core.ok," ",core.reason)
	# Walls 2.5 m (stone brick), a door gap at the front (+z), a window at the side (+x).
	var walls := []
	var door := home+Vector2i(4,7)
	var window := home+Vector2i(9,3)
	for z in range(0,8):
		for x in range(0,10):
			if x in [0,9] or z in [0,7]:
				var column := home+Vector2i(x,z)
				if column in StructureLayer.footprint("door",door,0): continue
				walls.append([column.x,column.y,floor+(4 if column==window else 10)])
	_terrain(walls,"fill","stone_brick","hard")
	await _settle()
	print("door ",_structure("place",{"kind":"door","column":[door.x,door.y],"rot":0}).ok)
	print("window ",_structure("place",{"kind":"window","column":[window.x,window.y],"rot":1}).ok)
	# Stepped gable roof over walls and room (ridge along x).
	var own := {}
	for z in range(0,8):
		for x in range(0,10): own[home+Vector2i(x,z)] = true
	var depth := RiftToolStroke._inset(own,[Vector2i(0,1),Vector2i(0,-1)])
	var roof := []
	for cell: Vector2i in own: roof.append([cell.x,cell.y,floor+10,1+int(depth.get(cell,0))])
	var plates := _structure("plates",{"cells":roof,"material":"dark_planks"})
	print("roof ",plates.ok," ",plates.reason," ",plates.get("skipped",""))
	var chest := _structure("place",{"kind":"chest","column":[home.x+2,home.y+2],"rot":0})
	print("chest ",chest.ok," ",chest.reason)
	var fence := []
	for x in range(-3,4): fence.append([home.x+x,home.y+10])
	for z in range(4,11): fence.append([home.x-3,home.y+z])
	print("fence ",_structure("place",{"kind":"fence","cells":fence,"rot":0}).ok)
	await _settle()
	# 1) Outside, Shape mode: pylons and the boundary line.
	tool.set_mode(0)
	await _stand(home+Vector2i(6,13))
	await _shot("1_base_outside")
	# 2) Radial with the Bauten ring.
	tool.radial_open = true
	await _shot("2_radial_bauten")
	tool.radial_open = false
	# 3) Placing: a door ghost at the cursor.
	tool.set_build("door")
	tool.target_column = home+Vector2i(12,9)
	tool.target_level = world.authority.height(tool.target_column)
	tool.ghosts.clear()
	await _shot("3_ghost_door",false)
	tool.set_template(0)
	# 4) Core panel (hover the upgrade socket).
	await _stand(home+Vector2i(14,7))
	app.core_panel.open(str(core.placed[0]) if core.ok else "")
	for i in range(20): await process_frame
	app.core_panel.focus = 3
	await _shot("4_core_panel")
	app.core_panel.close()
	# 5) Chest panel with some matter stored.
	await _stand(home+Vector2i(2,4))
	if chest.ok:
		_structure("chest",{"id":chest.placed[0],"material":"stone","amount":120})
		_structure("chest",{"id":chest.placed[0],"material":"planks","amount":40})
		_structure("chest",{"id":chest.placed[0],"material":"essence","amount":6})
		app.chest_panel.open(str(chest.placed[0]))
		for i in range(20): await process_frame
		await _shot("5_chest_panel")
		app.chest_panel.close()
	# 6) Inside the house: cutaway and the home note.
	await _stand(home+Vector2i(5,4))
	for i in range(10): await process_frame
	print("home ",app.base.at_home," room ",app.base.room.get("cells",[]).size())
	await _shot("6_home_cutaway")
	# 7) A fall: the echo stays, the player is back at the core.
	await _stand(home+Vector2i(12,11))
	authority.damage_player("local",1000.0)
	for i in range(30): await physics_frame
	await _stand(home+Vector2i(12,13))
	await _shot("7_echo")
	# 8) Depth rule: right in front of the front wall (never sinks into it).
	await _stand(home+Vector2i(6,8))
	await _shot("8_depth_front")
	# 9) Behind the house: hidden, see-through silhouette only.
	await _stand(home+Vector2i(5,-1))
	await _shot("9_depth_behind")
	# 10) The door mid-swing (five hard frames + settle, dust).
	await _stand(home+Vector2i(4,9))
	_structure("door",{"id":_door_id(door)})
	for i in range(4): await process_frame
	await _shot("10_door_swing",false)
	# 11) The fusion altar mid-fusion (stone + wood, a known recipe).
	await _stand(home+Vector2i(8,13))
	app.fusion.open()
	for i in range(12): await process_frame
	app.fusion.slots.assign(["stone","wood"])
	app.fusion.fuse_once()
	app.fusion.fusing = true
	for i in range(6): await process_frame
	await _shot("11_fusion_altar",false)
	app.fusion.fusing = false
	app.fusion.close()
	print("A4 review done")
	quit(0)

func _door_id(column: Vector2i) -> String:
	for value: Dictionary in world.structures.pieces_at(column):
		if value.kind=="door": return str(value.id)
	return ""

func _intent_id() -> String:
	serial += 1
	return "capture:%d" % serial

func _terrain(targets: Array, fit: String, material: String, style: String = "hard") -> Dictionary:
	var first: Array = targets[0]
	var result: Dictionary = world.submit_edit({"intent_id":_intent_id(),"actor":"local","op":"set","center":[first[0],first[1]],"size":1,
		"style":style,"base_revision":world.authority.revision(),"targets":targets,"fit":fit,"material":material})
	print("terrain ",fit," ",result.ok," ",result.reason)
	return result

func _structure(op: String, fields: Dictionary) -> Dictionary:
	var intent := {"intent_id":_intent_id(),"actor":"local","op":op,"base_revision":world.builds.revision()}
	intent.merge(fields)
	return world.submit_structure(intent)

func _settle() -> void:
	for i in range(600):
		await process_frame
		if world.edits_settled(): break

## Puts the player on a column's ground and lets the camera follow.
func _stand(column: Vector2i) -> void:
	var spot := Vector3((column.x+0.5)*0.5,0,(column.y+0.5)*0.5)
	var hit: Dictionary = world.terrain_ray(spot.x,spot.z,app.player.get_rid())
	app.player.global_position = (hit.position if not hit.is_empty() else spot)+Vector3.UP*0.1
	app.player.velocity = Vector3.ZERO
	for i in range(40): await physics_frame

func _shot(name: String, settle: bool = true) -> void:
	if settle:
		for i in range(30): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
