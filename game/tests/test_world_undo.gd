extends SceneTree
## A4.5 undo / redo (alpha-plan §15, WorldUndo), headless: a recorded tool
## step (terrain, plates, pieces, dissolved props) goes back and forward
## exactly with its matter and rift energy; 20 steps per actor; a new step
## clears redo; refused without partial changes when someone changed the
## area since, something built since would clash, it would bury an occupant,
## the material or energy is missing, or the step took a world find.

var checks := 0
var failures := 0
var positions := {}
var matter := {"a":{},"b":{}}
var energy := {"a":100.0,"b":100.0}
var occupants: Array = []
var clock := [0]
var terrain: TerrainEditAuthority
var layer: StructureLayer
var builds: StructureAuthority
var undo: WorldUndo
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
	setup()
	terrain_checks()
	stack_checks()
	structure_checks()
	refusal_checks()
	prop_checks()
	print("UNDO TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func tick() -> int:
	clock[0] += 100
	return int(clock[0])

## Two players on flattened ground of seed 1, matter and energy ledgers.
func setup() -> void:
	var gen := TerracedWorldGenerator.create(WorldSeed.create("1"),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE))
	terrain = TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(gen))
	terrain.actor_position = func(actor: String) -> Variant: return positions.get(actor)
	terrain.gate.clock = tick
	terrain.occupants = func() -> Array: return occupants
	layer = StructureLayer.new()
	builds = StructureAuthority.create(layer,terrain)
	builds.gate.clock = tick
	builds.charge = func(actor: String, costs: Dictionary) -> bool: return _debit(actor,costs)
	builds.credit = func(actor: String, gains: Dictionary) -> void: _credit(actor,gains)
	builds.amount_of = func(actor: String, id: String) -> int: return int(matter[actor].get(id,0))
	terrain.locked = builds.terrain_locked
	terrain.ceiling = builds.terrain_ceiling
	# Terrain costs: built steps from the ledger, dissolved matter back, one
	# energy per removed step.
	terrain.cost_check = func(intent: Dictionary, _planned: Dictionary, summary: Dictionary) -> String:
		var actor: String = intent.actor
		if float(energy[actor])<float(summary.removed_steps): return "energy"
		if not _debit(actor,summary.built): return "material"
		energy[actor] = float(energy[actor])-float(summary.removed_steps)
		_credit(actor,summary.dissolved)
		return ""
	undo = WorldUndo.create(builds)
	undo.gate.clock = tick
	undo.matter_of = func(actor: String) -> Dictionary: return matter[actor]
	undo.energy_of = func(actor: String) -> float: return float(energy[actor])
	undo.settle = func(actor: String, change: Dictionary, amount: float) -> String:
		var costs := {}
		for id: String in change:
			if int(change[id])<0: costs[id] = -int(change[id])
		if amount<0.0 and float(energy[actor])<-amount: return "energy"
		if not _debit(actor,costs): return "material"
		for id: String in change:
			if int(change[id])>0: matter[actor][id] = int(matter[actor].get(id,0))+int(change[id])
		energy[actor] = float(energy[actor])+amount
		return ""
	for actor: String in ["a","b"]:
		for id: String in MaterialRegistry.IDS.slice(1): matter[actor][id] = 500
	var high := -999
	for z in range(-12,12):
		for x in range(-12,12): high = maxi(high,terrain.natural.column(Vector2i(x,z)).x)
	flat = high+1
	positions["a"] = Vector3(0.25,flat*0.25,0.25)
	positions["b"] = Vector3(0.25,flat*0.25,0.25)
	var targets := []
	for z in range(-12,12):
		for x in range(-12,12): targets.append([x,z,flat])
	var result := terrain.submit({"intent_id":"flat","actor":"b","op":"set","center":[0,0],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":targets,"fit":"level"})
	if not result.ok: push_error("Flatten failed: "+str(result.reason))

func _debit(actor: String, costs: Dictionary) -> bool:
	for id: String in costs:
		if int(matter[actor].get(id,0))<int(costs[id]): return false
	for id: String in costs: matter[actor][id] = int(matter[actor].get(id,0))-int(costs[id])
	return true

func _credit(actor: String, gains: Dictionary) -> void:
	for id: String in gains: matter[actor][id] = int(matter[actor].get(id,0))+int(gains[id])

func _next() -> String:
	_serial += 1
	return "u:%d" % _serial

## One terrain stroke of `actor` on `cells` to height `top` as one step.
func stroke(actor: String, cells: Array[Vector2i], top: int, fit: String, material: String = "stone") -> Dictionary:
	var targets := []
	for cell: Vector2i in cells: targets.append([cell.x,cell.y,top])
	var intent := {"intent_id":_next(),"actor":actor,"op":"set","center":[cells[0].x,cells[0].y],"size":1,"style":"hard",
		"base_revision":terrain.revision(),"targets":targets,"fit":fit}
	if fit!="cut": intent["material"] = material
	undo.begin(actor)
	var result := terrain.submit(intent)
	undo.end()
	return result

func structure(actor: String, op: String, fields: Dictionary) -> Dictionary:
	var intent := {"intent_id":_next(),"actor":actor,"op":op,"base_revision":builds.revision()}
	intent.merge(fields)
	undo.begin(actor)
	var result := builds.submit(intent)
	undo.end()
	return result

func back(actor: String, op: String = "undo") -> Dictionary:
	return undo.submit({"intent_id":_next(),"actor":actor,"op":op})

func terrain_checks() -> void:
	var cells: Array[Vector2i] = [Vector2i(2,2),Vector2i(3,2)]
	var stone := int(matter.a.stone)
	check(stroke("a",cells,flat+3,"fill").ok and terrain.height(Vector2i(2,2))==flat+3 and int(matter.a.stone)==stone-6,"A raise stroke builds 6 stone steps")
	var result := back("a")
	check(result.ok and terrain.height(Vector2i(2,2))==flat and terrain.height(Vector2i(3,2))==flat,"Undo puts the ground back")
	check(int(matter.a.stone)==stone,"Undo gives the stone back")
	check((result.changed as Array).size()==2,"Undo reports the columns to re-mesh")
	check(back("a","redo").ok and terrain.height(Vector2i(3,2))==flat+3 and int(matter.a.stone)==stone-6,"Redo builds it again and charges again")
	back("a")
	var power := float(energy.a)
	var dug := stroke("a",[Vector2i(5,5)],flat-4,"cut")
	check(dug.ok and float(energy.a)==power-4.0,"A cut costs energy")
	check(back("a").ok and float(energy.a)==power and terrain.height(Vector2i(5,5))==flat,"Undoing a cut refunds its energy and fills the hole")
	energy["a"] = 1.0
	check(back("a","redo").reason=="energy" and terrain.height(Vector2i(5,5))==flat,"Redo without the energy is refused, nothing changes")
	energy["a"] = 100.0
	check(back("a","redo").ok and terrain.height(Vector2i(5,5))==flat-4,"Redo with energy digs again")
	# Dissolved matter must be there to undo a cut.
	var taken: Dictionary = matter.a.duplicate()
	for id: String in matter.a: matter.a[id] = 0
	check(back("a").reason=="material" and terrain.height(Vector2i(5,5))==flat-4,"Undo without the dissolved matter is refused")
	matter["a"] = taken
	check(back("a").ok,"With the matter back the undo passes")

func stack_checks() -> void:
	for i in range(WorldUndo.DEPTH+2): stroke("a",[Vector2i(-8+i%10,-8+int(i/10.0))],flat+1,"fill")
	var count := 0
	while back("a").ok: count += 1
	check(count==WorldUndo.DEPTH,"An actor keeps its last 20 steps")
	check(back("a").reason=="nothing","Nothing left to undo")
	check(back("a","redo").ok,"The undone steps can be redone")
	stroke("a",[Vector2i(9,9)],flat+1,"fill")
	check(back("a","redo").reason=="nothing","A new step clears redo")
	check(undo.submit({"intent_id":"x","actor":"a"}).reason=="invalid" and undo.submit({"intent_id":"y","actor":"a","op":"wipe"}).reason=="invalid","Malformed intents are refused")
	var same := {"intent_id":_next(),"actor":"a","op":"undo"}
	check(undo.submit(same).ok and undo.submit(same).reason=="duplicate","A duplicate undo changes nothing")
	check(back("b").reason=="nothing","Steps are per actor")
	undo.clear()
	check(not undo.can_undo("a") and not undo.can_redo("a"),"clear() forgets every step")

func structure_checks() -> void:
	var planks := int(matter.a.planks)
	var built := structure("a","plates",{"cells":[[0,6,flat,2],[1,6,flat,2]],"material":"planks"})
	check(built.ok and layer.has_plate(Vector2i(0,6),flat) and int(matter.a.planks)==planks-4,"Plates are built as one step")
	var result := back("a")
	check(result.ok and not layer.has_plate(Vector2i(0,6),flat) and int(matter.a.planks)==planks,"Undo removes the plates and refunds them")
	check((result.chunks as Array).has(StructureLayer.chunk_of(Vector2i(0,6))),"Undo reports the structure chunks to rebuild")
	check(back("a","redo").ok and layer.plate(Vector2i(1,6),flat).y==2,"Redo puts them back")
	var wood := int(matter.a.wood)
	var fence := structure("a","place",{"kind":"fence","column":[4,8],"rot":0})
	check(fence.ok and int(matter.a.wood)<wood,"A fence is placed")
	var id: String = fence.placed[0]
	check(back("a").ok and layer.piece(id).is_empty() and int(matter.a.wood)==wood,"Undo takes the piece away with its full cost back")
	check(back("a","redo").ok and not layer.piece(id).is_empty(),"Redo places it again")
	var removed := structure("a","remove",{"ids":[id]})
	check(removed.ok and layer.piece(id).is_empty(),"Dissolving the piece is a step")
	check(back("a").ok and not layer.piece(id).is_empty() and int(matter.a.wood)<wood,"Undoing a removal brings the piece back and takes the refund")

func refusal_checks() -> void:
	# Someone else changes the stroke's column since.
	stroke("a",[Vector2i(-4,4)],flat+2,"fill")
	var stone := int(matter.a.stone)
	stroke("b",[Vector2i(-4,4)],flat+3,"fill")
	check(back("a").reason=="changed" and terrain.height(Vector2i(-4,4))==flat+3 and int(matter.a.stone)==stone,"Undo is refused after someone else changed the area")
	undo.clear()
	# Something built since on top of the ground an undo would lower.
	stroke("a",[Vector2i(-6,4)],flat+2,"fill")
	var fence := builds.submit({"intent_id":_next(),"actor":"b","op":"place","base_revision":builds.revision(),"kind":"fence","column":[-6,4],"rot":0,"level":flat+2})
	check(fence.ok and back("a").reason=="changed" and terrain.height(Vector2i(-6,4))==flat+2,"Undo is refused under a piece built since")
	undo.clear()
	# A hole dug and someone standing in it: refilling would bury them.
	stroke("a",[Vector2i(-8,-4)],flat-8,"cut")
	occupants = [{"position":Vector3(-3.75,(flat-8)*0.25,-1.75),"radius":0.35}]
	check(back("a").reason=="occupied" and terrain.height(Vector2i(-8,-4))==flat-8,"Undo never buries an occupant")
	occupants = []
	check(back("a").ok,"Once they left the undo passes")
	undo.clear()

func prop_checks() -> void:
	var edits := terrain.edits
	undo.begin("a")
	edits.remove(Vector2i(0,0),"flora:test/1,1",terrain.revision()+1)
	undo.end()
	var result := back("a")
	check(result.ok and not edits.is_removed(Vector2i(0,0),"flora:test/1,1") and (result.regrow as Array).size()==1,"Undo brings a dissolved prop back")
	result = back("a","redo")
	check(result.ok and edits.is_removed(Vector2i(0,0),"flora:test/1,1") and (result.removed_props as Array).has("flora:test/1,1"),"Redo dissolves it again")
	undo.begin("a")
	edits.remove(Vector2i(0,0),"rift:0,0",terrain.revision()+1)
	undo.end()
	check(back("a").reason=="find" and edits.is_removed(Vector2i(0,0),"rift:0,0"),"A step that took a rift remnant stays (find taken)")
