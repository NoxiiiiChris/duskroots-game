extends SceneTree
## Phase A4 structure layer (alpha-plan §7.1), headless: the structure
## authority (schema, duplicates, stale revisions, costs and 100 % refunds),
## rift cores and plots (one core per player, plot gap, stage upgrades with
## level and material), co-op protection between two players (trust on by
## default, switched off by the owner: no building, dissolving, terrain
## edits or chest use on the plot; doors and echoes stay open to everyone),
## doors with lintels, plates with support and overhang, chests, the matter
## echo, terrain protection hooks, and exact save/load of the region files.

const ROOT := "user://duskroot_test_runs/structures"
var checks := 0
var failures := 0
var positions := {}
var matter := {}
var levels := {"a":1,"b":1}
var minute := [0]
## Rate-limit clock (ms): every intent is 100 ms after the last.
var minute_clock := [0]
var terrain: TerrainEditAuthority
var layer: StructureLayer
var builds: StructureAuthority
var flat := 0
var _serial := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if OS.has_environment("DK_VERBOSE"): print("CHECK ",ok," ",message)
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_wipe(ROOT)
	setup()
	schema_checks()
	core_checks()
	piece_checks()
	plate_checks()
	housing_checks()
	protection_checks()
	echo_checks()
	persistence_checks()
	_wipe(ROOT)
	print("STRUCTURE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)

## Two players on flattened ground of seed 1 with a matter ledger.
func setup() -> void:
	var gen := TerracedWorldGenerator.create(WorldSeed.create("1"),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE))
	terrain = TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(gen))
	terrain.actor_position = func(actor: String) -> Variant: return positions.get(actor)
	terrain.clock = func() -> int:
		minute_clock[0] += 100
		return int(minute_clock[0])
	layer = StructureLayer.new()
	builds = StructureAuthority.create(layer,terrain)
	builds.clock = func() -> int:
		minute_clock[0] += 100
		return int(minute_clock[0])
	builds.charge = func(actor: String, costs: Dictionary) -> bool:
		var have: Dictionary = matter[actor]
		for id: String in costs:
			if int(have.get(id,0))<int(costs[id]): return false
		for id: String in costs: have[id] = int(have.get(id,0))-int(costs[id])
		return true
	builds.credit = func(actor: String, gains: Dictionary) -> void:
		var have: Dictionary = matter[actor]
		for id: String in gains: have[id] = int(have.get(id,0))+int(gains[id])
	builds.amount_of = func(actor: String, id: String) -> int: return int(matter[actor].get(id,0))
	builds.level_of = func(actor: String) -> int: return int(levels[actor])
	builds.minutes = func() -> int: return int(minute[0])
	terrain.locked = builds.terrain_locked
	terrain.ceiling = builds.terrain_ceiling
	for actor: String in ["a","b"]:
		matter[actor] = {}
		for id: String in MaterialRegistry.IDS.slice(1): matter[actor][id] = 500
	# Flat ground: every column from -60..60 x -24..24 levelled to one height.
	var high := -999
	for z in range(-24,24):
		for x in range(-60,60): high = maxi(high,terrain.natural.column(Vector2i(x,z)).x)
	flat = high+1
	for origin_x in range(-60,60,20):
		positions["a"] = Vector3((origin_x+10)*0.5,flat*0.25,0)
		for band in range(-24,24,24):
			var targets := []
			for z in range(band,band+24):
				for x in range(origin_x,origin_x+20):
					if Vector2((x+0.5)*0.5,(z+0.5)*0.5).distance_to(Vector2(positions.a.x,0))<=9.9: targets.append([x,z,flat])
			var result := terrain.submit({"intent_id":"flat:%d:%d" % [origin_x,band],"actor":"a","op":"set","center":[origin_x+10,0],"size":1,
				"style":"hard","base_revision":terrain.revision(),"targets":targets,"fit":"level"})
			if not result.ok: push_error("Flatten failed: "+str(result.reason))
	positions["a"] = Vector3(0.25,flat*0.25,0.25)
	positions["b"] = Vector3(0.25,flat*0.25,0.25)

func intent(actor: String, op: String, fields: Dictionary, base: int = -1) -> Dictionary:
	_serial += 1
	var result := {"intent_id":"s:%d" % _serial,"actor":actor,"op":op,"base_revision":base if base>=0 else builds.revision()}
	result.merge(fields)
	return result

func place(actor: String, kind: String, column: Vector2i, rot: int = 0) -> Dictionary:
	return builds.submit(intent(actor,"place",{"kind":kind,"column":[column.x,column.y],"rot":rot}))

func schema_checks() -> void:
	check(builds.submit({"op":"place"}).reason=="invalid","A malformed intent is refused")
	check(builds.submit(intent("a","place",{"kind":"castle","column":[0,0],"rot":0})).reason=="invalid","Unknown pieces are refused")
	check(builds.submit(intent("a","place",{"kind":"door","column":[0,0],"rot":7})).reason=="invalid","Rotations are 0..3")
	check(builds.submit(intent("a","plates",{"cells":[[0,0,flat,99]],"material":"planks"})).reason=="invalid","Plates are at most 16 steps thick")
	check(builds.submit(intent("a","plates",{"cells":[[0,0,flat,1]],"material":"water"})).reason=="invalid","Water is no building material")
	check(builds.submit(intent("ghost","place",{"kind":"door","column":[0,0],"rot":0})).reason=="unknown_actor","Unknown actors are refused")
	check(place("a","door",Vector2i(40,0)).reason=="range","Out-of-reach pieces are refused")
	var fields := {"kind":"fence","column":[3,3],"rot":0}
	var first := intent("a","place",fields)
	check(builds.submit(first).ok and builds.submit(first).reason=="duplicate","A duplicate intent changes nothing")
	check(builds.submit(intent("a","place",{"kind":"fence","column":[3,4],"rot":0},0)).reason=="stale","A stale intent changes nothing")
	var wood := int(matter.a.wood)
	var removed := builds.submit(intent("a","remove",{"ids":["fence:3:%d:3" % flat]}))
	check(removed.ok and int(matter.a.wood)==wood+1,"Dissolving a piece gives its cost back")

func core_checks() -> void:
	var before: Dictionary = matter.a.duplicate()
	var core := place("a","core",Vector2i(0,0))
	check(core.ok and layer.core_of("a").id==core.placed[0],"A player places a rift core")
	check(int(matter.a.stone)==int(before.stone)-30 and int(matter.a.glass)==int(before.glass)-10 and int(matter.a.essence)==int(before.essence)-5,"The core costs 30 stone, 10 glass, 5 essence")
	check(place("a","core",Vector2i(6,6)).reason=="one_core","One core per player")
	positions["b"] = Vector3(14.0,flat*0.25,0.25)
	check(place("b","core",Vector2i(28,0)).reason=="plot_overlap","Plots keep their gap (4 m between boundaries)")
	var b_core := place("b","core",Vector2i(-40,0)) if false else {}
	positions["b"] = Vector3(-20.0,flat*0.25,0.25)
	b_core = place("b","core",Vector2i(-41,0))
	check(b_core.ok,"A second player's core at a clear distance is placed")
	var own := layer.core_of("a")
	check(builds.plot_at(Vector2i(15,15)).id==own.id and builds.plot_at(Vector2i(16,0)).is_empty() and builds.plot_at(Vector2i(0,-16)).id==own.id,"A stage-1 plot covers 16 x 16 m around its core")
	# Upgrade: level 5 and material needed, and the bigger plot must keep its gap.
	positions["a"] = Vector3(0.25,flat*0.25,0.25)
	check(builds.submit(intent("a","upgrade",{"id":own.id})).reason=="level","Stage 2 needs level 5")
	levels["a"] = 5
	var up := builds.submit(intent("a","upgrade",{"id":own.id}))
	check(not up.ok and up.reason=="plot_overlap","An upgrade must keep the plot gap too")
	positions["b"] = Vector3(-20.0,flat*0.25,0.25)
	check(builds.submit(intent("b","remove",{"ids":[b_core.placed[0]]})).ok,"The owner dissolves their core")
	positions["b"] = Vector3(0.25,flat*0.25,0.25)
	up = builds.submit(intent("a","upgrade",{"id":own.id}))
	check(up.ok and int(layer.core_of("a").data.stage)==2 and builds.plot_at(Vector2i(23,0)).id==own.id,"Stage 2 grows the plot to 24 x 24 m")
	check(builds.submit(intent("a","upgrade",{"id":own.id})).reason=="level","Stage 3 needs level 15")

func piece_checks() -> void:
	# A wall along x with a two-column door gap: the door gets a lintel from the wall.
	var wall := []
	for x in range(4,10):
		if not x in [6,7]: wall.append([x,6,flat+10])
	var built := terrain.submit({"intent_id":"wall","actor":"a","op":"set","center":[6,6],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":wall,"fit":"fill","material":"stone_brick"})
	check(built.ok,"A wall with a gap is built")
	var door := place("a","door",Vector2i(6,6),0)
	check(door.ok and door.plates.size()==2,"A door in a wall gap gets a lintel up to the wall")
	check(StructureLayer.footprint("door",Vector2i(6,6),0)==[Vector2i(6,6),Vector2i(7,6)] and layer.pieces_at(Vector2i(7,6)).size()==1,"A door is two columns (1 m) wide along its wall")
	var lintel: Vector3i = door.plates[0]
	check(lintel.y==flat+8 and layer.plate(Vector2i(6,6),flat+8).y==2 and layer.plate(Vector2i(7,6),flat+8).y==2,"The lintel closes the gap above the 2 m door")
	check(place("a","door",Vector2i(6,6)).reason=="occupied_structure","Two pieces never share a column and height")
	var id: String = door.placed[0]
	check(builds.submit(intent("b","door",{"id":id})).ok and layer.piece(id).data.open,"Any player opens a door")
	var dug := terrain.submit({"intent_id":"dig-door","actor":"a","op":"set","center":[6,6],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":[[6,6,flat-4]],"fit":"cut"})
	check(not dug.ok and dug.reason=="protected","The ground under a piece cannot be dug away")
	# A chest stores matter amounts (no items) and gives them back.
	var chest := place("a","chest",Vector2i(2,2))
	check(chest.ok,"A chest is placed")
	var cid: String = chest.placed[0]
	var stone := int(matter.a.stone)
	check(builds.submit(intent("a","chest",{"id":cid,"material":"stone","amount":40})).ok and int(matter.a.stone)==stone-40 and int(layer.piece(cid).data.matter.stone)==40,"Stone is stored as an amount")
	check(builds.submit(intent("b","chest",{"id":cid,"material":"stone","amount":-15})).ok and int(matter.b.stone)==500+15-0 and int(layer.piece(cid).data.matter.stone)==25,"A trusted co-op player takes from the shared chest")
	check(builds.submit(intent("a","chest",{"id":cid,"material":"stone","amount":-999})).ok and int(layer.piece(cid).data.matter.get("stone",0))==0,"Taking more than stored takes what is there")
	check(builds.submit(intent("a","chest",{"id":cid,"material":"stone","amount":-1})).reason=="material","An empty chest gives nothing")

func plate_checks() -> void:
	# Four walls of a small room (hard columns 2.5 m high), then a roof.
	var targets := []
	for z in range(-10,-4):
		for x in range(-10,-4):
			if x in [-10,-5] or z in [-10,-5]: targets.append([x,z,flat+10])
	check(terrain.submit({"intent_id":"room","actor":"a","op":"set","center":[-7,-7],"size":1,"style":"hard","base_revision":terrain.revision(),
		"targets":targets,"fit":"fill","material":"stone"}).ok,"A room's walls are built")
	var roof := []
	for z in range(-10,-4):
		for x in range(-10,-4): roof.append([x,z,flat+10,1])
	var planks := int(matter.a.planks)
	var result := builds.submit(intent("a","plates",{"cells":roof,"material":"planks"}))
	check(result.ok and result.plates.size()==36 and int(matter.a.planks)==planks-36,"A roof plate is drawn over the walls (1 material per column)")
	# Overhang: a strip reaching 10 columns out holds only 6 (3 m).
	var strip := []
	for x in range(-4,6): strip.append([x,-8,flat+10,1])
	result = builds.submit(intent("a","plates",{"cells":strip,"material":"planks"}))
	check(result.ok and result.plates.size()==6 and result.skipped=="unsupported","Plates overhang at most 3 m from their support")
	var floating := builds.submit(intent("a","plates",{"cells":[[12,-12,flat+12,1]],"material":"planks"}))
	check(not floating.ok and floating.reason=="unsupported","A plate in the air is refused")
	var inside := builds.submit(intent("a","plates",{"cells":[[12,-12,flat-2,1]],"material":"planks"}))
	check(not inside.ok and inside.reason=="occupied_structure","A plate never lies inside the ground")
	# Terrain may not rise into a roof: the stroke stops below it.
	var raise := terrain.submit({"intent_id":"raise-roof","actor":"a","op":"set","center":[-7,-7],"size":1,"style":"hard","base_revision":terrain.revision(),
		"targets":[[-7,-7,flat+16]],"fit":"fill","material":"earth"})
	check(raise.ok and terrain.height(Vector2i(-7,-7))==flat+10,"Ground raised under a roof stops at its underside")
	# A stepped gable: dissolving the whole group returns everything.
	var gable := []
	for z in range(-10,-4):
		for x in range(-10,-4): gable.append([x,z,flat+11,1+mini(z+10,-5-z)])
	result = builds.submit(intent("a","plates",{"cells":gable,"material":"dark_planks"}))
	check(result.ok and result.plates.size()==36,"A stepped gable roof is placed on the flat roof")
	var group := layer.plate(Vector2i(-7,-7),flat+11).z
	var keys := []
	for key: Vector3i in layer.plate_group(Vector2i(-7,-7),group): keys.append([key.x,key.y,key.z])
	var dark := int(matter.a.dark_planks)
	var cost := 0
	for entry: Array in gable: cost += int(entry[3])
	result = builds.submit(intent("a","remove",{"plates":keys}))
	check(result.ok and keys.size()==36 and int(matter.a.dark_planks)==dark+cost,"Dissolving a roof group gives every step back")

## The walled room of plate_checks (-9..-6 inside, flat roof at +10, the
## column -7,-7 raised to the roof): no door, no home; a door cut into the
## wall makes it one.
func housing_checks() -> void:
	var inside := Vector2i(-8,-8)
	check(HousingRooms.room_at(builds,inside,flat).is_empty(),"A closed room without a door is no home")
	var cut := terrain.submit({"intent_id":"door-gap","actor":"a","op":"set","center":[-5,-7],"size":1,"style":"hard","base_revision":terrain.revision(),
		"targets":[[-5,-7,flat],[-5,-6,flat]],"fit":"level"})
	var door := place("a","door",Vector2i(-5,-7),1)
	check(cut.ok and door.ok,"A door is set into a gap in the wall")
	var room := HousingRooms.room_at(builds,inside,flat)
	check(not room.is_empty() and (room.cells as Array).size()==15 and not (room.cells as Array).has(Vector2i(-7,-7)) and int(room.doors)==1 and room.low==Vector2i(-9,-9) and room.high==Vector2i(-6,-6),"Walls, roof and a door make a home (a pillar inside is no floor)")
	check(HousingRooms.room_at(builds,Vector2i(-12,-12),flat).is_empty(),"Open ground is no home")
	var core := builds.plot_at(inside)
	check(not core.is_empty() and HousingRooms.rooms_in(builds,core).size()==1,"The core counts the homes on its plot")

func protection_checks() -> void:
	var own := layer.core_of("a")
	check(builds.trusted("b",own),"In co-op every player is trusted by default")
	check(place("b","fence",Vector2i(-2,3)).ok,"A trusted player builds on the plot")
	check(builds.submit(intent("b","trust",{"id":own.id,"target":"b","trusted":false})).reason=="protected","Only the owner changes trust")
	check(builds.submit(intent("a","trust",{"id":own.id,"target":"b","trusted":false})).ok and not builds.trusted("b",layer.core_of("a")),"The owner switches a player's trust off")
	check(place("b","fence",Vector2i(-2,4)).reason=="protected","An untrusted player cannot place on the plot")
	check(builds.submit(intent("b","plates",{"cells":[[-3,3,flat,1]],"material":"planks"})).reason=="protected","An untrusted player cannot draw plates on the plot")
	check(builds.submit(intent("b","remove",{"ids":["fence:-2:%d:3" % flat]})).reason=="protected","An untrusted player cannot dissolve pieces on the plot")
	var chest := ""
	for value: Dictionary in layer.pieces_at(Vector2i(2,2)): chest = value.id
	check(builds.submit(intent("b","chest",{"id":chest,"material":"stone","amount":5})).reason=="protected","An untrusted player cannot use the plot's chests")
	var edit := terrain.submit({"intent_id":"b-dig","actor":"b","op":"set","center":[1,1],"size":1,"style":"hard","base_revision":terrain.revision(),
		"targets":[[1,1,flat-2],[1,2,flat-2]],"fit":"cut"})
	check(not edit.ok and edit.reason=="protected" and terrain.height(Vector2i(1,1))==flat,"An untrusted player cannot dig on the plot")
	var brush := terrain.submit({"intent_id":"b-brush","actor":"b","op":"raise","center":[1,1],"size":1,"style":"soft","base_revision":terrain.revision()})
	check(not brush.ok and brush.reason=="protected","Brushes are refused on a foreign plot too")
	var door := ""
	for value: Dictionary in layer.pieces_at(Vector2i(6,6)): door = value.id
	check(builds.submit(intent("b","door",{"id":door})).ok,"Doors stay open to everyone")
	check(builds.submit(intent("b","remove",{"ids":[own.id]})).reason=="protected","Nobody but the owner dissolves a core")
	positions["b"] = Vector3(-14.0,flat*0.25,0.25)
	check(place("b","fence",Vector2i(-26,0)).ok,"Outside the plot the untrusted player builds freely")
	positions["b"] = Vector3(0.25,flat*0.25,0.25)
	check(builds.submit(intent("a","trust",{"id":own.id,"target":"b","trusted":true})).ok and place("b","fence",Vector2i(-2,4)).ok,"Trust switched back on lets the player build again")
	check(builds.respawn_core("b").id==own.id and builds.respawn_core("a").id==own.id,"Players respawn at their own core, else a core they are trusted on")

func echo_checks() -> void:
	var share := StructureAuthority.echo_share({"stone":123,"wood":9,"glass":10})
	check(share=={"stone":12,"glass":1},"An echo keeps 10 % of every material (rounded down)")
	var echo := builds.drop_echo("a",Vector3(3.2,flat*0.25,-1.2),share)
	check(not echo.is_empty() and layer.piece(echo.id).kind=="echo","Falling leaves a matter echo")
	var stone := int(matter.b.stone)
	check(builds.submit(intent("b","remove",{"ids":[echo.id]})).ok and int(matter.b.stone)==stone+12,"Anyone may take an echo")
	echo = builds.drop_echo("a",Vector3(3.2,flat*0.25,-1.2),share)
	minute[0] = StructureAuthority.ECHO_MINUTES-1
	check(builds.prune_echoes().is_empty(),"An echo stays for one game day")
	minute[0] = StructureAuthority.ECHO_MINUTES
	var gone := builds.prune_echoes()
	check(gone.size()==1 and layer.piece(echo.id).is_empty(),"After a game day the echo decays")

func persistence_checks() -> void:
	check(layer.has_unsaved() and layer.flush(ROOT).ok and not layer.has_unsaved(),"Structure regions are written with the save")
	var files := Array(DirAccess.get_files_at(ROOT))
	check(not files.is_empty() and files.all(func(name: String) -> bool: return name.ends_with(".dkst")),"Only region files, no temp files: %s" % [files])
	var loaded := StructureLayer.new()
	check(loaded.load_folder(ROOT).ok,"Saved structures load")
	var exact := loaded.revision==layer.revision and loaded.chunks.size()==layer.chunks.size()
	for owner: Vector2i in layer.chunks:
		var region := StructureLayer.region_of(owner)
		var mine := StructureLayer.encode(region,{owner:layer.chunks[owner]})
		var theirs := StructureLayer.encode(region,{owner:loaded.chunks.get(owner,{"revision":-1,"pieces":{},"plates":{}})})
		if mine!=theirs: exact = false
	check(exact,"Save/load is exact (every chunk re-encodes byte for byte)")
	check(loaded.core_of("a").id==layer.core_of("a").id and loaded.pieces_at(Vector2i(6,6)).size()==1 and loaded.plate_levels(Vector2i(-7,-7)).size()==1,"The indexes rebuild on load")
	var name: String = files[0]
	var bytes := FileAccess.get_file_as_bytes(ROOT+"/"+name)
	bytes[30] = bytes[30]^0x5a
	var file := FileAccess.open(ROOT+"/"+name,FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	check(not StructureLayer.new().load_folder(ROOT).ok,"A damaged structure file fails the load")
	var valid := {"id":"door:1:2:3","kind":"door","column":Vector2i(1,3),"level":2,"rot":0,"owner":"a","data":{"open":false}}
	check(StructureLayer.valid_piece(valid),"The piece schema accepts a door")
	var bad := valid.duplicate(true)
	bad.data["items"] = []
	check(not StructureLayer.valid_piece(bad),"Unknown piece fields are refused (no hidden inventories)")
