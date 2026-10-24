extends SceneTree
## Undo and redo of building (A4.8 part 8, build-rework.md §2.6), headless on
## the terrain edit authority, the structure authority and WorldUndo (no
## scene). WorldUndo checks the state a step would bring back through
## BuildSpace:
##   * a plate stroke and a placed chest go back and come again (the first
##     plate and piece undo test);
##   * a plate inside a tunnel comes back with redo (it lies in the tunnel's
##     air, not in the ground the old check saw above it);
##   * a dug hollow that would close again over a plate built in it since, or
##     over somebody standing in it, is refused ("changed", "occupied");
##   * raised ground with a plate built on it since does not sink again
##     ("changed"), as before;
##   * a removed chest whose foot lies in air but whose body would reach into
##     a tunnel's ceiling does not come back ("changed"), and stairs aimed at
##     a tunnel's floor never climb up through its rock ("no_landing").

const SEED := "1"
const ACTOR := "builder"
## Columns of the test row lie this far apart (no neighbour touches another).
const SPACING := 3
## A hollow's floor and ceiling under the natural top (steps).
const HOLLOW_DEPTH := 14
const HOLLOW_ROOF := 4
## The gates' clock steps this far (ms) per intent: no rate limit in a test.
const TICK := 100

var checks := 0
var failures := 0
var _clock := 0
var _ids := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	var feet := Vector3(0.0,0.0,0.0)
	authority.actor_position = func(_actor: String) -> Variant: return feet
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	var undo := WorldUndo.create(builds)
	undo.gate.clock = _tick
	_plate_stroke(builds,undo,_column(0))
	_chest(builds,undo,_column(1))
	_plate_in_tunnel(builds,undo,_column(2))
	_closing_over_plate(builds,undo,_column(3))
	_closing_over_body(builds,undo,_column(4))
	_sinking_under_plate(builds,undo,_column(5))
	_chest_under_ceiling(builds,undo,Vector2i(5,5))
	_stairs_in_rock(builds,Vector2i(2,8))
	builds.release()
	print("BUILD UNDO TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _tick() -> int:
	_clock += TICK
	return _clock

static func _column(index: int) -> Vector2i:
	return Vector2i(2+index*SPACING,2)

func _step(undo: WorldUndo, op: String) -> Dictionary:
	_ids += 1
	return undo.submit({"intent_id":"u%d" % _ids,"actor":ACTOR,"op":op})

static func _stone(thickness: int, revision: int) -> Vector4i:
	return StructureLayer.make_plate(MaterialRegistry.index_of("stone"),thickness,revision)

## A hollow of the test under a column's natural top: [floor, ceiling].
static func _hollow_of(builds: StructureAuthority, column: Vector2i) -> PackedInt32Array:
	var top := builds.terrain.height(column)
	return PackedInt32Array([top-HOLLOW_DEPTH,top-HOLLOW_ROOF])

func _plate_stroke(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	var top := builds.terrain.height(column)
	undo.begin(ACTOR)
	_ids += 1
	var built := builds.submit({"intent_id":"p%d" % _ids,"actor":ACTOR,"op":"plates","base_revision":builds.revision(),
		"cells":[[column.x,column.y,top,2]],"material":"stone"})
	check(built.ok and undo.end(),"A plate stroke is one undo step: %s" % [built.reason])
	check(builds.layer.has_plate(column,top),"The plate stands on the ground")
	check(_step(undo,"undo").ok and not builds.layer.has_plate(column,top),"Undo takes the plate back")
	check(_step(undo,"redo").ok and builds.layer.plate(column,top).y==2,"Redo brings it again")

func _chest(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	undo.begin(ACTOR)
	_ids += 1
	var placed := builds.submit({"intent_id":"c%d" % _ids,"actor":ACTOR,"op":"place","base_revision":builds.revision(),
		"kind":"chest","column":[column.x,column.y],"rot":0})
	check(placed.ok and undo.end(),"A placed chest is one undo step: %s" % [placed.reason])
	var id: String = (placed.placed as Array)[0] if placed.ok else ""
	check(_step(undo,"undo").ok and builds.layer.piece(id).is_empty(),"Undo takes the chest back")
	check(_step(undo,"redo").ok and not builds.layer.piece(id).is_empty(),"Redo places it again")

func _plate_in_tunnel(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	var held := _hollow_of(builds,column)
	builds.terrain.hollows.set_spans(column,held,builds.revision()+1)
	undo.begin(ACTOR)
	var next := builds.revision()+1
	builds.layer.put_plate(column,held[0],_stone(2,next),next)
	check(undo.end(),"A block on a tunnel's floor is one undo step")
	check(_step(undo,"undo").ok and not builds.layer.has_plate(column,held[0]),"Undo takes the block back")
	var forth := _step(undo,"redo")
	check(forth.ok and builds.layer.has_plate(column,held[0]),"Redo brings the block back into the tunnel: %s" % [forth.reason])

func _closing_over_plate(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	var held := _hollow_of(builds,column)
	undo.begin(ACTOR)
	builds.terrain.hollows.set_spans(column,held,builds.revision()+1)
	check(undo.end(),"A dug hollow is one undo step")
	# Built in it since, outside the step.
	var next := builds.revision()+1
	builds.layer.put_plate(column,held[0],_stone(2,next),next)
	var back := _step(undo,"undo")
	check(not back.ok and back.reason=="changed","A hollow never closes over a block built in it: %s" % [back.reason])
	check(builds.terrain.hollows.spans(column)==held,"The hollow stays")
	builds.layer.remove_plate(column,held[0],builds.revision()+1)
	check(_step(undo,"undo").ok and builds.terrain.hollows.spans(column).is_empty(),"Once the block is gone the hollow closes")

func _closing_over_body(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	var held := _hollow_of(builds,column)
	undo.begin(ACTOR)
	builds.terrain.hollows.set_spans(column,held,builds.revision()+1)
	check(undo.end(),"Another dug hollow")
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	var standing := Vector3(middle.x,held[0]*TerrainEdits.STEP_METRES,middle.y)
	builds.terrain.occupants = func() -> Array: return [{"position":standing,"radius":0.3}]
	var back := _step(undo,"undo")
	check(not back.ok and back.reason=="occupied","A hollow never closes over somebody in it: %s" % [back.reason])
	builds.terrain.occupants = func() -> Array: return []
	check(_step(undo,"undo").ok,"Without anybody in it the hollow closes")

func _sinking_under_plate(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	var top := builds.terrain.height(column)
	undo.begin(ACTOR)
	builds.terrain.edits.set_column(column,Vector3i(top+4,TerrainEdits.HARD,TerrainEdits.NO_WATER),builds.revision()+1)
	check(undo.end(),"Raised ground is one undo step")
	var next := builds.revision()+1
	builds.layer.put_plate(column,top+4,_stone(2,next),next)
	var back := _step(undo,"undo")
	check(not back.ok and back.reason=="changed","Ground with a block built on it since does not sink again: %s" % [back.reason])

## Codex 2026-10-18: the whole piece, not only its foot, must lie in air.
func _chest_under_ceiling(builds: StructureAuthority, undo: WorldUndo, column: Vector2i) -> void:
	var level := builds.terrain.height(column)
	_ids += 1
	var placed := builds.submit({"intent_id":"c%d" % _ids,"actor":ACTOR,"op":"place","base_revision":builds.revision(),
		"kind":"chest","column":[column.x,column.y],"rot":0})
	var id: String = (placed.placed as Array)[0] if placed.ok else ""
	undo.begin(ACTOR)
	_ids += 1
	var removed := builds.submit({"intent_id":"r%d" % _ids,"actor":ACTOR,"op":"remove","base_revision":builds.revision(),"ids":[id]})
	check(placed.ok and removed.ok and undo.end(),"A chest removed in one undo step")
	# Since then the ground rose round it with a hollow whose ceiling cuts
	# through where the chest stood: its foot is air, its body would be rock.
	var next := builds.revision()+1
	builds.terrain.edits.set_column(column,Vector3i(level+10,TerrainEdits.HARD,TerrainEdits.NO_WATER),next)
	builds.terrain.hollows.set_spans(column,PackedInt32Array([level-4,level+1]),next)
	var back := _step(undo,"undo")
	check(not back.ok and back.reason=="changed","A chest never comes back into a tunnel's ceiling: %s" % [back.reason])
	check(builds.layer.piece(id).is_empty(),"The chest stays gone")

## Codex 2026-10-18: stairs aimed at a tunnel's floor never climb through rock.
func _stairs_in_rock(builds: StructureAuthority, anchor: Vector2i) -> void:
	var top := builds.terrain.height(anchor)
	var floor := top-HOLLOW_DEPTH
	var next := builds.revision()+1
	for i in range(12):
		var column := anchor+Vector2i(i,0)
		builds.terrain.edits.set_column(column,Vector3i(top,TerrainEdits.HARD,TerrainEdits.NO_WATER),next)
		builds.terrain.hollows.set_spans(column,PackedInt32Array([floor,top-HOLLOW_ROOF]),next)
	_ids += 1
	var placed := builds.submit({"intent_id":"s%d" % _ids,"actor":ACTOR,"op":"place","base_revision":builds.revision(),
		"kind":"stairs","column":[anchor.x,anchor.y],"rot":0,"level":floor+1})
	check(not placed.ok and placed.reason=="no_landing","Stairs never climb up through a tunnel's ceiling: %s" % [placed.reason])
	_ids += 1
	var ladder := builds.submit({"intent_id":"l%d" % _ids,"actor":ACTOR,"op":"place","base_revision":builds.revision(),
		"kind":"ladder","column":[anchor.x,anchor.y],"rot":0,"level":floor+1})
	check(not ladder.ok,"Nor does a ladder: %s" % [ladder.reason])
