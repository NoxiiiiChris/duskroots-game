extends SceneTree
## A4.5 review captures (not a test), built through the real authorities: a
## natural rock form, a two-storey house (stone brick walls, plank middle
## floor, flat roof) with a rope ladder up, a cellar with a ladder down, all
## furniture, open stairs to a terrace with a soft overhang (plate look B);
## the per-floor cutaway, the cellar dither, lights at night, the Rifthollow
## climbing and asleep, and the QOL tools (swap template, stroke dimensions,
## grid, reach ring, quick-store sockets, undo). 1280x800.
## Godot --path game --script res://tests/capture_a45_review.gd -- [tag]
## Writes artifacts/a45-review/<tag>_<shot>.png.

var app: Node
var tool: RiftTool
var world: GeneratedWorld
var directory := ""
var tag := "a45"
var serial := 0
var home := Vector2i.ZERO
var floor := 0
## "probe": no images, diagnostics only (runs headless).
var probe := false
## Scene shots keep the cursor this far beside the player (inside reach).
const CURSOR_BESIDE := 1.5

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument=="probe": probe = true
		elif not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,800)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	for i in range(900):
		await process_frame
		if app.world_ready: break
	print("world ",world_status()," after ",app.world_root.ready_msec," ms")
	directory = ProjectSettings.globalize_path("res://../artifacts/a45-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 780
	tool = app.tool
	world = app.world_root
	var authority: DuskrootWorld = app.session.world
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = 2000
	authority.credit_matter("local",gains)
	for shape: String in MaterialRegistry.DISCOVERABLE_SHAPES: authority.learn_shape("local",shape)
	for piece: String in MaterialRegistry.SPECIAL_PIECES: authority.learn_piece("local",piece)
	app.zoom_target = 12.0
	app.camera.size = 12.0
	for i in range(60): await process_frame
	await _natural_form()
	var feet: Vector3 = app.player.global_position
	home = _free_site(TerrainEdits.column_at(feet.x,feet.z)+Vector2i(-6,-16))
	floor = world.authority.height(home+Vector2i(6,4))+1
	await _build_base()
	if probe:
		for z in range(0,10):
			for x in range(0,14):
				if (x in [0,13] or z in [0,9]) and world.authority.height(home+Vector2i(x,z))!=floor+20: print("  wall low ",Vector2i(x,z)," ",world.authority.height(home+Vector2i(x,z))-floor)
		_diagnose(home+Vector2i(6,5),floor+11)
	await _outside_shots()
	await _inside_shots()
	if probe:
		quit(0)
		return
	await _tool_shots()
	print("A4.5 review done")
	quit(0)

# --- Building ---------------------------------------------------------------------

## 1) The nearest natural rock form (NaturalPlates) around the spawn.
func _natural_form() -> void:
	var feet: Vector3 = app.player.global_position
	var centre := StructureLayer.chunk_of(TerrainEdits.column_at(feet.x,feet.z))
	var best := Vector2i.ZERO
	var found := false
	for radius in range(0,5):
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if found or maxi(absi(dx),absi(dy))!=radius: continue
				for key: Vector3i in world.structures.plates_in(centre+Vector2i(dx,dy)):
					if StructureLayer.is_natural(world.structures.plate(Vector2i(key.x,key.z),key.y)):
						best = Vector2i(key.x,key.z)
						found = true
						break
	print("natural form ",found," at ",best)
	if not found: return
	await _stand(best+Vector2i(6,6))
	await _shot("01_natural_form")

## The first site near `start` whose building area (x -8..28, z -8..20)
## holds no plate: natural rock forms would stand in the walls.
func _free_site(start: Vector2i) -> Vector2i:
	for step in range(0,12):
		for offset: Vector2i in [Vector2i(0,-step*6),Vector2i(-step*6,0),Vector2i(step*6,0),Vector2i(0,step*6)]:
			var site := start+offset
			var clean := true
			var low := StructureLayer.chunk_of(site+Vector2i(-8,-8))
			var high := StructureLayer.chunk_of(site+Vector2i(28,20))
			for cy in range(low.y,high.y+1):
				for cx in range(low.x,high.x+1):
					for key: Vector3i in world.structures.plates_in(Vector2i(cx,cy)):
						if key.x>=site.x-8 and key.x<=site.x+28 and key.z>=site.y-8 and key.z<=site.y+20: clean = false
			if clean:
				print("site ",site," offset ",offset)
				return site
	return start

func _build_base() -> void:
	# Flat ground for everything: x -6..26, z -6..16 (in blocks within reach).
	for bz in range(-6,17,12):
		for bx in range(-6,27,12):
			_hover(home+Vector2i(bx+6,bz+6))
			var targets := []
			for z in range(bz,mini(bz+12,17)):
				for x in range(bx,mini(bx+12,27)): targets.append([home.x+x,home.y+z,floor])
			_terrain(targets,"level","earth")
	await _settle()
	_hover(home+Vector2i(7,12))
	var core := _structure("place",{"kind":"core","column":[home.x+7,home.y+14],"rot":0})
	print("core ",core.ok," ",core.reason)
	# House: stone brick walls 5 m, a door gap (two columns) at the front (+z).
	var walls := []
	var door := home+Vector2i(6,9)
	var gap := StructureLayer.footprint("door",door,0)
	for z in range(0,10):
		for x in range(0,14):
			if (x in [0,13] or z in [0,9]) and not home+Vector2i(x,z) in gap: walls.append([home.x+x,home.y+z,floor+20])
	_hover(home+Vector2i(6,5))
	_terrain(walls,"fill","stone_brick")
	# Cellar pit 4 x 4, 3 m deep, under the ground floor.
	var pit := []
	for z in range(2,6):
		for x in range(8,12): pit.append([home.x+x,home.y+z,floor-12])
	_terrain(pit,"cut","earth")
	await _settle()
	print("door ",_structure("place",{"kind":"door","column":[door.x,door.y],"rot":0,"level":floor}).ok)
	# Cellar lid (flush with the floor), open over its ladder column.
	var lid := []
	for z in range(2,6):
		for x in range(8,12):
			if Vector2i(x,z)!=Vector2i(8,3): lid.append([home.x+x,home.y+z,floor-1,1])
	print("lid ",_report(_structure("plates",{"cells":lid,"material":"planks"})))
	# Middle floor (2.5 m up), open over the ladder column; flat roof.
	var middle := []
	for z in range(1,9):
		for x in range(1,13):
			if Vector2i(x,z)!=Vector2i(3,3): middle.append([home.x+x,home.y+z,floor+10,1])
	print("middle ",_report(_structure("plates",{"cells":middle,"material":"planks"})))
	for entry: Array in middle:
		var at := Vector2i(entry[0],entry[1])
		if world.structures.plate(at,floor+10)==Vector4i.ZERO:
			print("  middle missing ",at-home," ground ",world.authority.height(at)-floor," pieces ",world.structures.pieces_at(at).size()," prop ",world.builds.prop_blocked.call(at))
	var roof := []
	for z in range(0,10):
		for x in range(0,14): roof.append([home.x+x,home.y+z,floor+20,1])
	_hover(home+Vector2i(6,11))
	print("roof ",_report(_structure("plates",{"cells":roof,"material":"dark_planks"})))
	_hover(home+Vector2i(5,5))
	print("ladder up ",_report(_structure("place",{"kind":"ladder","column":[home.x+3,home.y+3],"rot":0,"level":floor})))
	print("ladder down ",_report(_structure("place",{"kind":"ladder","column":[home.x+8,home.y+3],"rot":2,"level":floor-12})))
	await _breathe()
	# Furniture on the ground floor (own plot).
	var pieces := [["bed",Vector2i(2,5),1],["table",Vector2i(5,6),0],["chair",Vector2i(7,6),0],["shelf",Vector2i(12,6),1],
		["rug",Vector2i(5,2),0],["plant",Vector2i(1,1),0],["lamp",Vector2i(12,1),0],["lantern",Vector2i(12,8),0],
		["crystal_lamp",Vector2i(1,8),0],["rift_shelf",Vector2i(4,8),1]]
	for entry: Array in pieces:
		var at: Vector2i = home+(entry[1] as Vector2i)
		print(entry[0]," ",_report(_structure("place",{"kind":entry[0],"column":[at.x,at.y],"rot":entry[2],"level":floor})))
	for rot in range(4):
		var picture := _structure("place",{"kind":"picture","column":[home.x+4,home.y+1],"rot":rot,"level":floor})
		if picture.ok:
			print("picture rot ",rot)
			break
	# The authorities take at most 20 intents per second from one actor.
	await _breathe()
	# Terrace 1.5 m with open stairs up from the camera side (-z) and a soft
	# overhang beyond it.
	_hover(home+Vector2i(16,6))
	var terrace := []
	for z in range(2,5):
		for x in range(17,20): terrace.append([home.x+x,home.y+z,floor+6])
	_terrain(terrace,"fill","stone")
	await _settle()
	print("stairs ",_report(_structure("place",{"kind":"stairs","column":[home.x+18,home.y+7],"rot":3,"level":floor})))
	var ledge := []
	for z in range(2,5):
		for x in range(20,23): ledge.append([home.x+x,home.y+z,floor+3,3])
	print("overhang ",_report(_structure("plates",{"cells":ledge,"material":"stone","style":"soft"})))
	await _settle()

# --- Shots -----------------------------------------------------------------------------

func _outside_shots() -> void:
	tool.set_mode(0)
	await _stand(home+Vector2i(8,13))
	await _shot("02_house_outside")
	await _stand(home+Vector2i(18,8))
	await _shot("03_stairs_overhang")

func _inside_shots() -> void:
	# Ground floor: cutaway, furniture (day).
	await _stand(home+Vector2i(6,4))
	print("home ",app.base.at_home," room ",app.base.room.get("cells",[]).size())
	await _shot("04_ground_floor_day")
	# Night: the lamps are lit.
	app.session.world.state.minute = 1320
	for i in range(40): await process_frame
	await _shot("05_ground_floor_night")
	app.session.world.state.minute = 780
	# Upper floor: cutaway per floor.
	await _stand_on(home+Vector2i(6,5),floor+11)
	print("upper home ",app.base.at_home," room ",app.base.room.get("cells",[]).size())
	_diagnose(home+Vector2i(6,5),floor+11)
	await _shot("06_upper_floor")
	# Cellar: the camera-side ground dithered.
	await _stand_on(home+Vector2i(10,4),floor-12)
	print("cellar home ",app.base.at_home," room ",app.base.room.get("cells",[]).size())
	await _shot("07_cellar_dither")
	# Climbing the rope ladder up.
	await _stand(home+Vector2i(2,3))
	var up := _piece_at(home+Vector2i(3,3),"ladder")
	if not up.is_empty():
		app.base._grab_ladder(str(up.id),false)
		app.player.position.y = float(floor)*TerrainEdits.STEP_METRES+1.2
		app.player.play_scripted("climb",1.0)
		for i in range(8): await process_frame
		await _shot("08_climb",false)
		app.base._let_go()
	# Asleep in the bed at night.
	await _stand(home+Vector2i(3,4))
	var bed := _piece_at(home+Vector2i(2,5),"bed")
	if not bed.is_empty():
		app.session.world.state.minute = 1300
		app.base._use_bed(str(bed.id))
		for i in range(240):
			await process_frame
			if str(app.base._bed.get("phase",""))=="asleep": break
		for i in range(6): await process_frame
		print("asleep home ",app.base.at_home," room ",app.base.room.get("cells",[]).size()," phase ",app.base._bed.get("phase",""))
		_diagnose(TerrainEdits.column_at(app.player.global_position.x,app.player.global_position.z),floor)
		await _shot("09_asleep",false)
		for i in range(240):
			await process_frame
			if app.base._bed.is_empty(): break
		app.session.world.state.minute = 780

func _tool_shots() -> void:
	await _stand(home+Vector2i(8,13))
	tool.set_mode(0)
	# The swap template on the radial.
	tool.set_template(RiftTool.TEMPLATES.find("swap"))
	tool.radial_open = true
	_point_at(app.player.global_position+Vector3(1.5,0,0))
	await _shot("10_radial_swap")
	tool.radial_open = false
	# Swap preview over the lawn in front of the house (stroke held).
	tool.set_material("sandstone")
	tool.steps = 2
	var lawn := home+Vector2i(1,11)
	await _stroke(lawn,Vector2i(5,3))
	await _shot("11_swap_preview",false)
	tool._cancel()
	# A free Shape stroke: live dimensions next to the crystal.
	tool.set_template(0)
	tool.set_material("stone")
	tool.steps = 4
	await _stroke(lawn,Vector2i(4,2))
	await _shot("12_stroke_dimensions",false)
	tool._cancel()
	# Undo: a raised bed built as one undo step (like a finished stroke),
	# then undone with the tool's binding.
	var bed := []
	for z in range(11,13):
		for x in range(1,5): bed.append([home.x+x,home.y+z,floor+4])
	world.undo.begin("local")
	_terrain(bed,"fill","stone")
	print("undo step ",world.undo.end())
	await _settle()
	await _shot("13_undo_before")
	tool.step_back(true)
	await _settle()
	await _shot("14_undo_after")
	# Grid on around the cursor on the path beside the house.
	tool.grid_on = true
	_point_at(_centre(home+Vector2i(15,12)))
	await _shot("15_grid")
	tool.grid_on = false
	# Out of reach: ring and grey crystal.
	_point_at(app.player.global_position+Vector3(-TerrainEditAuthority.REACH_METRES-CURSOR_BESIDE,0,0))
	await _shot("16_reach_ring")
	# Quick-store sockets on the chest lid (hover the left one).
	var chest := _structure("place",{"kind":"chest","column":[home.x+10,home.y+11],"rot":0,"level":floor})
	if chest.ok:
		await _stand(home+Vector2i(10,13))
		app.chest_panel.open(str(chest.placed[0]))
		for i in range(20): await process_frame
		for index in range(app.chest_panel._targets.size()):
			if app.chest_panel._targets[index].kind=="stash":
				# Store once (the chest fills), then hover the socket.
				app.chest_panel._stash(app.chest_panel._targets[index])
				app.chest_panel.focus = index
				break
		for i in range(10): await process_frame
		await _shot("17_chest_quickstore")
		app.chest_panel.close()

# --- Helpers ---------------------------------------------------------------------------

func world_status() -> String:
	var generated: GeneratedWorld = app.world_root
	return generated.status if generated.failure.is_empty() else generated.failure

func _diagnose(column: Vector2i, level: int) -> void:
	var feet: Vector3 = app.player.global_position
	print("  feet ",feet," step ",feet.y/TerrainEdits.STEP_METRES," floor_at ",HousingRooms.floor_at(world.builds,feet)-floor," column ",TerrainEdits.column_at(feet.x,feet.z)-home)
	var room := HousingRooms.enclosure(world.builds,column,level)
	print("  enclosure at ",column-home," level ",level-floor,": ",room.get("cells",[]).size()," doors ",room.get("doors",-1)," links ",room.get("links",[]))
	print("  room_at ",HousingRooms.room_at(world.builds,column,level).size()," cut ",world.structure_view.cutaway.cut)
	# Flood the floor like HousingRooms and name the first open neighbour.
	var seen := {column:true}
	var queue: Array[Vector2i] = [column]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in HousingRooms.NEIGHBOURS:
			var next: Vector2i = cell+step
			if seen.has(next): continue
			seen[next] = true
			var boundary := HousingRooms._boundary(world.builds,next,level)
			if not boundary.is_empty(): continue
			if HousingRooms._ceiling(world.builds.layer,next,level)==2147483647:
				print("  open at ",next-home," from ",cell-home," runs ",world.builds.runs(next)," floor ",floor)
				return
			queue.append(next)
	print("  flood closed: ",seen.size())

func _stroke(start: Vector2i, size: Vector2i) -> void:
	_point_at(_centre(start))
	for i in range(4): await process_frame
	tool.target_column = start
	tool.target_level = world.authority.height(start)
	tool._begin()
	for y in range(size.y):
		for x in range(size.x): tool._extend(start+Vector2i(x if y%2==0 else size.x-1-x,y))
	_point_at(_centre(start+size-Vector2i.ONE))
	tool.ghosts.clear()
	for i in range(4): await process_frame

func _piece_at(column: Vector2i, kind: String) -> Dictionary:
	for value: Dictionary in world.structures.pieces_at(column):
		if value.kind==kind: return value
	return {}

func _report(result: Dictionary) -> String:
	return "%s %s %s" % [result.ok,result.reason,result.get("skipped","")]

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

static func _centre(column: Vector2i) -> Vector3:
	return Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,0,(column.y+0.5)*TerrainEdits.COLUMN_METRES)

## Lets the intent rate window pass (IntentGate: 20 per second).
func _breathe() -> void:
	var until := Time.get_ticks_msec()+IntentGate.RATE_WINDOW_MSEC+100
	while Time.get_ticks_msec()<until: await process_frame

## Holds the player high above a column while building (within reach, never
## buried by the edits it submits).
func _hover(column: Vector2i) -> void:
	app.player.global_position = _centre(column)+Vector3.UP*40.0
	app.player.velocity = Vector3.ZERO

## Puts the player on a column's ground and lets the camera follow.
func _stand(column: Vector2i) -> void:
	var spot := _centre(column)
	var hit: Dictionary = world.terrain_ray(spot.x,spot.z,app.player.get_rid())
	app.player.global_position = (hit.position if not hit.is_empty() else spot)+Vector3.UP*0.1
	app.player.velocity = Vector3.ZERO
	for i in range(40): await physics_frame
	_point_at(app.player.global_position+Vector3(CURSOR_BESIDE,0,0))

## Puts the player on a floor at step `level` (a plate top or a pit floor).
func _stand_on(column: Vector2i, level: int) -> void:
	app.player.global_position = _centre(column)+Vector3.UP*(float(level)*TerrainEdits.STEP_METRES+0.1)
	app.player.velocity = Vector3.ZERO
	for i in range(40): await physics_frame

func _point_at(point: Vector3) -> void:
	var ground := world.terrain_ray(point.x,point.z,app.player.get_rid())
	var at: Vector3 = ground.position if not ground.is_empty() else point
	var screen: Vector2 = app.camera.unproject_position(at)
	Input.warp_mouse(screen)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	Input.parse_input_event(motion)

func _shot(name: String, settle: bool = true) -> void:
	print("%.1f s: shot %s" % [Time.get_ticks_msec()/1000.0,name])
	if probe: return
	if settle:
		for i in range(40): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
