extends SceneTree
## A4.5 higher levels, floors and furnishing (alpha-plan §7.2) plus the QOL
## supply rules (§15), headless: plate data v2 (soft/natural flags, save/load,
## lazily generated natural plates stored only once touched), surfaces over
## terrain and plates, 6 m overhangs, cutting and swapping plate steps,
## swapping terrain tops, stairs and rope ladders finding their rise,
## furniture rules (own plot, learned special pieces, pictures on walls),
## homes per floor (upper floor over a ladder, cellar), chests feeding
## building (memory first, nearest chest next), drawing into the memory and
## the quick-store.

const ROOT := "user://duskroot_test_runs/a45_structures"
var checks := 0
var failures := 0
var positions := {}
var matter := {"a":{},"b":{}}
var energy := {"a":1000.0,"b":1000.0}
var known := {"a":[]}
var clock := [0]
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
	format_checks()
	surface_checks()
	carve_checks()
	terrain_swap_checks()
	rising_checks()
	furniture_checks()
	floor_checks()
	supply_checks()
	_wipe(ROOT)
	print("A4.5 STRUCTURE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)

func tick() -> int:
	clock[0] += 100
	return int(clock[0])

## Two players on flattened ground of seed 1 (x -30..30, z -20..20).
func setup() -> void:
	var gen := TerracedWorldGenerator.create(WorldSeed.create("1"),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE))
	terrain = TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(gen))
	terrain.actor_position = func(actor: String) -> Variant: return positions.get(actor)
	terrain.gate.clock = tick
	layer = StructureLayer.new()
	builds = StructureAuthority.create(layer,terrain)
	builds.gate.clock = tick
	builds.charge = func(actor: String, costs: Dictionary) -> bool: return _debit(actor,costs)
	builds.credit = func(actor: String, gains: Dictionary) -> void: _credit(actor,gains)
	builds.amount_of = func(actor: String, id: String) -> int: return int(matter[actor].get(id,0))
	builds.energy = func(actor: String, steps: int) -> bool:
		if float(energy[actor])<float(steps): return false
		energy[actor] = float(energy[actor])-float(steps)
		return true
	builds.knows_piece = func(actor: String, piece: String) -> bool: return piece in known.get(actor,[])
	builds.element_of = func(_actor: String) -> String: return "frost"
	terrain.locked = builds.terrain_locked
	terrain.ceiling = builds.terrain_ceiling
	terrain.cost_check = func(intent: Dictionary, _planned: Dictionary, summary: Dictionary) -> String:
		if not builds.supply.pay(str(intent.actor),summary.built): return "material"
		_credit(str(intent.actor),summary.dissolved)
		return ""
	for actor: String in ["a","b"]:
		for id: String in MaterialRegistry.IDS.slice(1): matter[actor][id] = 500
	var high := -999
	for z in range(-20,20):
		for x in range(-30,30): high = maxi(high,terrain.natural.column(Vector2i(x,z)).x)
	flat = high+1
	# The flattening builds a lot of earth.
	matter.a.earth = 100000
	for origin_x in range(-30,30,20):
		for band in range(-20,20,20):
			positions["a"] = Vector3((origin_x+10)*0.5,flat*0.25,(band+10)*0.5)
			var targets := []
			for z in range(band,band+20):
				for x in range(origin_x,origin_x+20): targets.append([x,z,flat])
			var result := terrain.submit({"intent_id":"flat:%d:%d" % [origin_x,band],"actor":"a","op":"set","center":[origin_x+10,band+10],"size":1,
				"style":"hard","base_revision":terrain.revision(),"targets":targets,"fit":"level","material":"earth"})
			if not result.ok: push_error("Flatten failed: "+str(result.reason))
	positions["a"] = Vector3(0.25,flat*0.25,0.25)
	positions["b"] = Vector3(0.25,flat*0.25,0.25)
	matter.a.earth = 500

func _debit(actor: String, costs: Dictionary) -> bool:
	for id: String in costs:
		if int(matter[actor].get(id,0))<int(costs[id]): return false
	for id: String in costs: matter[actor][id] = int(matter[actor].get(id,0))-int(costs[id])
	return true

func _credit(actor: String, gains: Dictionary) -> void:
	for id: String in gains: matter[actor][id] = int(matter[actor].get(id,0))+int(gains[id])

func intent(actor: String, op: String, fields: Dictionary) -> Dictionary:
	_serial += 1
	var result := {"intent_id":"a45:%d" % _serial,"actor":actor,"op":op,"base_revision":builds.revision()}
	result.merge(fields)
	return result

func edit(actor: String, targets: Array, fit: String, material: String = "stone") -> Dictionary:
	_serial += 1
	var first: Array = targets[0]
	var fields := {"intent_id":"a45t:%d" % _serial,"actor":actor,"op":"set","center":[first[0],first[1]],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":targets,"fit":fit}
	if fit!="cut": fields["material"] = material
	return terrain.submit(fields)

func stand(actor: String, column: Vector2i, level: int = -2147483648) -> void:
	positions[actor] = Vector3((column.x+0.5)*0.5,float(level if level!=-2147483648 else flat)*0.25,(column.y+0.5)*0.5)

# --- Plate data v2 ---------------------------------------------------------------------

func format_checks() -> void:
	var soft := StructureLayer.make_plate(MaterialRegistry.index_of("stone"),3,7,true)
	var natural := StructureLayer.make_plate(MaterialRegistry.index_of("stone"),2,8,false,true)
	check(StructureLayer.is_soft(soft) and not StructureLayer.is_natural(soft) and StructureLayer.is_natural(natural),"Plates carry soft and natural flags")
	var store := StructureLayer.new()
	store.put_plate(Vector2i(100,100),flat+4,soft,1)
	# Generated natural plates of an untouched chunk stay out of the file.
	var far := Vector2i(40,40)
	store.natural_source = func(chunk: Vector2i) -> Dictionary:
		return {Vector3i(chunk.x*32+1,flat+6,chunk.y*32+1):natural} if chunk==far else {}
	check(store.plate(Vector2i(far.x*32+1,far.y*32+1),flat+6)==natural,"Natural plates appear when their chunk is asked for")
	check(store.flush(ROOT).ok,"Plate regions are written")
	var loaded := StructureLayer.new()
	check(loaded.load_folder(ROOT).ok and loaded.plate(Vector2i(100,100),flat+4)==soft,"Save/load keeps the soft flag (format v2)")
	check(not loaded.has_plate(Vector2i(far.x*32+1,far.y*32+1),flat+6),"Untouched natural plates are not saved (they regenerate)")
	# Touching the chunk takes its natural plates into the file.
	store.remove_plate(Vector2i(far.x*32+1,far.y*32+1),flat+6,2)
	store.put_plate(Vector2i(far.x*32+2,far.y*32+1),flat+6,natural,2)
	check(store.flush(ROOT).ok,"The touched chunk is written")
	var again := StructureLayer.new()
	again.natural_source = store.natural_source
	check(again.load_folder(ROOT).ok and not again.has_plate(Vector2i(far.x*32+1,far.y*32+1),flat+6)
		and StructureLayer.is_natural(again.plate(Vector2i(far.x*32+2,far.y*32+1),flat+6)),"A touched chunk keeps its natural plates as saved (a dissolved one stays gone)")

# --- Surfaces, overhang, cut and swap -----------------------------------------------------

func surface_checks() -> void:
	stand("a",Vector2i(-20,-12))
	var column := Vector2i(-20,-14)
	check(builds.submit(intent("a","plates",{"cells":[[column.x,column.y,flat,1]],"material":"planks"})).ok,"A floor plate on the ground")
	# A plate 2.5 m up held by a wall beside it.
	check(edit("a",[[-21,-14,flat+10]],"fill").ok,"A wall beside it")
	check(builds.submit(intent("a","plates",{"cells":[[column.x,column.y,flat+10,1]],"material":"planks"})).ok,"A plate 2.5 m up rests on the wall's side")
	var runs := builds.runs(column)
	check(runs.size()==2 and runs[0].y==flat+1 and runs[1]==Vector2i(flat+10,flat+11),"Runs join the ground plate with the terrain and list the upper plate")
	var upper := builds.surface(column,flat+11)
	check(int(upper.top)==flat+11 and not bool(upper.gap),"On the upper level the surface is the plate top")
	var lower := builds.surface(column,flat+2)
	check(int(lower.top)==flat+1 and int(lower.ceiling)==flat+10,"Below it the floor plate is the surface, the upper plate its ceiling")
	check(builds.top_material(column,flat+11)=="planks","The top material of a plate top")
	# 6 m overhang (A4.5): 14 cells out from a wall, 12 are held.
	check(edit("a",[[-12,-18,flat+10]],"fill").ok,"A support pillar")
	var strip := []
	for x in range(-11,3): strip.append([x,-18,flat+9,1])
	stand("a",Vector2i(-5,-17))
	var result := builds.submit(intent("a","plates",{"cells":strip,"material":"planks"}))
	check(result.ok and (result.plates as Array).size()==12 and result.skipped=="unsupported","Plates reach 6 m (12 columns) out from their support")

func carve_checks() -> void:
	stand("a",Vector2i(10,-12))
	var column := Vector2i(10,-14)
	check(builds.submit(intent("a","plates",{"cells":[[column.x,column.y,flat,4]],"material":"planks","style":"soft"})).ok,"A soft plate 1 m thick")
	var planks := int(matter.a.planks)
	var power := float(energy.a)
	var cut := builds.submit(intent("a","cut",{"cells":[[column.x,column.y,flat+1,flat+3]]}))
	check(cut.ok and int(cut.steps)==2 and float(energy.a)==power-2.0 and int(matter.a.planks)==planks+2,"Cutting two plate steps costs energy and returns them")
	check(layer.plate(column,flat).y==1 and layer.plate(column,flat+3).y==1 and StructureLayer.is_soft(layer.plate(column,flat+3)),"The cut splits the plate, both parts keep its look")
	var group := layer.plate(column,flat).z
	check(layer.plate(column,flat+3).z==group,"Both parts stay one group")
	# Swap (QOL): the plate turns into stone in place, no energy.
	check(builds.submit(intent("a","plates",{"cells":[[column.x+1,column.y,flat,3]],"material":"planks"})).ok,"A second plate")
	var stone := int(matter.a.stone)
	planks = int(matter.a.planks)
	power = float(energy.a)
	var swap := builds.submit(intent("a","swap",{"cells":[[column.x+1,column.y,flat+1,flat+3]],"material":"stone"}))
	check(swap.ok and int(matter.a.stone)==stone-2 and int(matter.a.planks)==planks+2 and float(energy.a)==power,"A swap costs the new material, returns the old 1:1, no energy")
	var bottom := layer.plate(column+Vector2i(1,0),flat)
	var top := layer.plate(column+Vector2i(1,0),flat+1)
	check(bottom.y==1 and MaterialRegistry.id_of(bottom.x)=="planks" and top.y==2 and MaterialRegistry.id_of(top.x)=="stone" and top.z==bottom.z,"The swapped steps become a stone plate on the rest, same group")
	matter.a.stone = 1
	var short := builds.submit(intent("a","swap",{"cells":[[column.x,column.y,flat,flat+1]],"material":"stone"}))
	check(short.ok and MaterialRegistry.id_of(layer.plate(column,flat).x)=="stone","A one-step swap fits one stone")
	check(not builds.submit(intent("a","swap",{"cells":[[column.x,column.y+2,flat,flat+1]],"material":"stone"})).ok,"Nothing to swap there")
	matter.a.stone = 500

func terrain_swap_checks() -> void:
	stand("a",Vector2i(-2,10))
	var column := Vector2i(-2,12)
	check(edit("a",[[column.x,column.y,flat+2]],"fill","stone").ok,"Two stone steps on the ground")
	var brick := int(matter.a.brick)
	var stone := int(matter.a.stone)
	_serial += 1
	var result := terrain.submit({"intent_id":"swap:%d" % _serial,"actor":"a","op":"swap","center":[column.x,column.y],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":[[column.x,column.y,0]],"material":"brick","steps":3})
	check(result.ok and terrain.height(column)==flat+2,"A terrain swap keeps the height")
	check(terrain.material_at(column,flat+2)=="brick" and terrain.material_at(column,flat)=="brick","The top three steps are brick now")
	check(int(matter.a.brick)==brick-3 and int(matter.a.stone)==stone+2 and int(matter.a.earth)>=1,"Brick paid, stone and the earth step below returned")
	_serial += 1
	var again := terrain.submit({"intent_id":"swap:%d" % _serial,"actor":"a","op":"swap","center":[column.x,column.y],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":[[column.x,column.y,0]],"material":"brick","steps":2})
	check(not again.ok,"A top that already is the material is left out")

# --- Stairs and ladders ----------------------------------------------------------------

func rising_checks() -> void:
	stand("a",Vector2i(20,10))
	var terrace := []
	for z in range(8,11):
		for x in range(21,24): terrace.append([x,z,flat+6])
	check(edit("a",terrace,"fill").ok,"A terrace 1.5 m high")
	var planks := int(matter.a.planks)
	var stairs := builds.submit(intent("a","place",{"kind":"stairs","column":[18,9],"rot":0,"level":flat}))
	check(stairs.ok and int(stairs.piece.data.rise)==6 and StructureLayer.piece_footprint(stairs.piece).size()==3,"Stairs find their rise to the terrace (3 columns, 1.5 m)")
	check(int(matter.a.planks)==planks-6,"Stairs cost 2 planks per step")
	check(StructureLayer.exit_of(stairs.piece).column==Vector2i(21,9) and int(StructureLayer.exit_of(stairs.piece).level)==flat+6,"The stairs lead onto the terrace")
	check(builds.submit(intent("a","place",{"kind":"stairs","column":[18,14],"rot":0,"level":flat})).reason=="no_landing","Stairs without a landing and no fallback are refused")
	var wood := int(matter.a.wood)
	var ladder := builds.submit(intent("a","place",{"kind":"ladder","column":[22,11],"rot":3,"level":flat}))
	check(ladder.ok and int(ladder.piece.data.rise)==6,"A rope ladder hangs on the terrace edge")
	check(int(matter.a.wood)==wood-3 and int(matter.a.fibre)==497,"A ladder costs 1 wood + 1 fibre per 0.5 m")

# --- Furniture ---------------------------------------------------------------------------

func furniture_checks() -> void:
	stand("a",Vector2i(0,0))
	check(builds.submit(intent("a","place",{"kind":"table","column":[2,4],"rot":0,"level":flat})).reason=="own_plot","Furniture needs the builder's own plot")
	var core := builds.submit(intent("a","place",{"kind":"core","column":[0,0],"rot":0}))
	check(core.ok,"A core for the plot")
	var planks := int(matter.a.planks)
	var bed := builds.submit(intent("a","place",{"kind":"bed","column":[3,4],"rot":1,"level":flat}))
	check(bed.ok and StructureLayer.piece_footprint(bed.piece).size()==6 and int(matter.a.planks)==planks-12 and int(matter.a.fibre)==497-4,"A bed covers 2 x 3 columns and costs 12 planks + 4 fibre")
	check(layer.beds().size()==1,"Beds are indexed")
	check(builds.submit(intent("a","place",{"kind":"crystal_lamp","column":[6,4],"rot":0,"level":flat})).reason=="unknown_piece","Special pieces need to be learned first")
	known["a"] = ["crystal_lamp"]
	var lamp := builds.submit(intent("a","place",{"kind":"crystal_lamp","column":[6,4],"rot":0,"level":flat}))
	check(lamp.ok and str(lamp.piece.data.element)=="frost","A learned crystal lamp takes the builder's element")
	check(builds.near_light(Vector3(3.25,flat*0.25,2.25)) and not builds.near_light(Vector3(20,flat*0.25,20)),"Lights keep mobs away within their radius")
	check(builds.submit(intent("a","place",{"kind":"picture","column":[8,4],"rot":0,"level":flat})).reason=="no_wall","A picture needs a wall behind it")
	stand("b",Vector2i(1,1))
	check(builds.submit(intent("b","place",{"kind":"chair","column":[7,6],"rot":0,"level":flat})).reason=="own_plot","A trusted player may build but not furnish another's plot")

# --- Floors and homes --------------------------------------------------------------------

func floor_checks() -> void:
	# A house on a's plot (x -10..-3, z 2..8): walls 5 m, a 1 m door, a middle
	# floor with a hole for the ladder, a roof.
	stand("a",Vector2i(-6,5))
	matter.a.stone = 5000
	var walls := []
	var gap := StructureLayer.footprint("door",Vector2i(-6,8),0)
	for z in range(2,9):
		for x in range(-10,-2):
			if (x in [-10,-3] or z in [2,8]) and not Vector2i(x,z) in gap: walls.append([x,z,flat+20])
	check(edit("a",walls,"fill").ok,"The house walls")
	check(builds.submit(intent("a","place",{"kind":"door","column":[-6,8],"rot":0,"level":flat})).ok,"Its door")
	var middle := []
	for z in range(3,8):
		for x in range(-9,-3): middle.append([x,z,flat+10,1])
	check(builds.submit(intent("a","plates",{"cells":middle,"material":"planks"})).ok,"The middle floor")
	var roof := []
	for z in range(2,9):
		for x in range(-10,-2): roof.append([x,z,flat+20,1])
	check(builds.submit(intent("a","plates",{"cells":roof,"material":"planks"})).ok,"The roof")
	var ground := HousingRooms.room_at(builds,Vector2i(-6,5),flat)
	check(not ground.is_empty() and int(ground.ceiling)==flat+10,"The ground floor is a home under the middle floor")
	check(HousingRooms.room_at(builds,Vector2i(-6,5),flat+11).is_empty(),"The upper floor without a way up is no home")
	check(builds.submit(intent("a","cut",{"cells":[[-8,4,flat+10,flat+11]]})).ok,"A hole is cut into the middle floor")
	check(not HousingRooms.room_at(builds,Vector2i(-6,5),flat+11).is_empty(),"An opening down to a home already links the upper floor")
	check(builds.submit(intent("a","place",{"kind":"ladder","column":[-8,4],"rot":0,"level":flat})).ok,"A ladder up through the hole")
	var upper := HousingRooms.room_at(builds,Vector2i(-6,5),flat+11)
	check(not upper.is_empty() and int(upper.floor)==flat+11 and int(upper.doors)==0,"The upper floor is a home through the ladder")
	check(HousingRooms.floor_at(builds,Vector3(-2.75,(flat+11)*0.25,2.75))==flat+11,"Standing on the middle floor is being on the upper floor")
	var core := builds.plot_at(Vector2i(-6,5))
	check(HousingRooms.rooms_in(builds,core).size()>=2,"The core counts a home per floor")

# --- Chests feeding building (QOL) -------------------------------------------------------

func supply_checks() -> void:
	stand("a",Vector2i(2,-2))
	var near := builds.submit(intent("a","place",{"kind":"chest","column":[3,-3],"rot":0}))
	var far := builds.submit(intent("a","place",{"kind":"chest","column":[9,-3],"rot":0}))
	check(near.ok and far.ok,"Two chests on the plot")
	check(builds.submit(intent("a","chest",{"id":near.placed[0],"material":"glass","amount":10})).ok
		and builds.submit(intent("a","chest",{"id":far.placed[0],"material":"glass","amount":10})).ok,"Glass stored in both")
	matter.a.glass = 3
	check(builds.supply.available("a","glass")==23,"What a player can build with counts its plot's chests")
	check(builds.supply.pay("a",{"glass":8}),"A cost larger than the memory is paid")
	check(int(matter.a.glass)==0 and int(layer.piece(near.placed[0]).data.matter.get("glass",0))==5 and int(layer.piece(far.placed[0]).data.matter.get("glass",0))==10,
		"The memory pays first, then the nearest chest")
	check(not builds.supply.pay("a",{"glass":16}) and builds.supply.available("a","glass")==15,"Short of matter: nothing is taken")
	stand("a",Vector2i(40,20))
	check(builds.supply.available("a","glass")==0,"Away from the plot the chests do not feed")
	stand("a",Vector2i(2,-2))
	stand("b",Vector2i(2,-1))
	check(builds.supply.available("b","glass")==int(matter.b.glass)+15,"A trusted player on the plot is fed too")
	builds.submit(intent("a","trust",{"id":layer.core_of("a").id,"target":"b","trusted":false}))
	check(builds.supply.available("b","glass")==int(matter.b.glass),"An untrusted player is not")
	check(builds.supply.draw_to_memory("a",{"glass":4}) and int(matter.a.glass)==4,"Fusion draws a shortfall into the memory")
	# Quick-store: all but 20 of every material, nearby into chests that hold it.
	matter.a.stone = 100
	matter.a.glass = 50
	var stash := builds.submit(intent("a","stash",{"id":near.placed[0],"keep":20,"nearby":true}))
	check(stash.ok and int(matter.a.stone)==20 and int(matter.a.glass)==20,"The quick-store keeps 20 of every material")
	check(int(layer.piece(near.placed[0]).data.matter.stone)==80,"New materials go into the opened chest")
	check(int(layer.piece(far.placed[0]).data.matter.glass)>=40 or int(layer.piece(near.placed[0]).data.matter.glass)>=30,"A material goes to a chest that already holds it")
	check(builds.submit(intent("a","stash",{"id":near.placed[0],"keep":20,"nearby":false})).reason=="nothing","Nothing above the minimum: nothing to store")
