extends SceneTree
## Building and breaking in tunnels (A4.8 part 8, build-rework.md §2.4-§2.6),
## headless on the terrain edit authority and the structure authority wired
## as GeneratedWorld wires them (locked, guarded):
##   * a block lies on a tunnel's floor or hangs under its ceiling; one in the
##     middle of a chamber's air holds on nothing ("unsupported"); one that
##     reaches into the ceiling's rock is refused;
##   * a prop on the land blocks a block on the land, not one in the tunnel
##     under it;
##   * a niche (a hollow with its own ceiling) is carved out of solid ground;
##     one under too thin a roof breaks through; one under a chest is carved
##     while the ground under the chest stays, refused where it would break
##     through to it or take the tunnel floor a chest stands on (Codex
##     2026-10-20);
##   * the hollow schema takes a ceiling only for hollows, above the floor and
##     at most a tunnel's height;
##   * a closed room in a surface tunnel with a door is a home (its rock is
##     the ceiling, its floor a candidate floor of the plot), on a floor of
##     blocks too, which is the floor a body standing on it is on.

const SEED := "1"
const ACTOR := "builder"
## Ground height of the test area (steps) and the tunnels under it.
const TOP := 40
const FLOOR := 20
const CEILING := 30
const AREA := 16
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
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	authority.locked = builds.terrain_locked
	authority.guarded = builds.terrain_guarded
	authority.bears = builds.terrain_bears
	for z in range(AREA):
		for x in range(AREA): authority.edits.set_column(Vector2i(x,z),Vector3i(TOP,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	_blocks(builds)
	_props(builds)
	_niches(builds)
	_schema(builds)
	_home(builds)
	builds.release()
	print("BUILD TUNNEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _tick() -> int:
	_clock += TICK
	return _clock

## Hollows of a tunnel's height laid straight into the store; the edit
## revision moves with them, as TerrainHollowOps moves it.
static func _chamber(builds: StructureAuthority, low: Vector2i, high: Vector2i) -> void:
	var next := builds.revision()+1
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1): builds.terrain.hollows.set_spans(Vector2i(x,z),PackedInt32Array([FLOOR,CEILING]),next)
	builds.terrain.edits.revision = maxi(builds.terrain.edits.revision,next)

func _block(builds: StructureAuthority, column: Vector2i, bottom: int) -> Dictionary:
	_ids += 1
	return builds.submit({"intent_id":"p%d" % _ids,"actor":ACTOR,"op":"plates","base_revision":builds.revision(),
		"cells":[[column.x,column.y,bottom,2]],"material":"stone"})

func _hollow(builds: StructureAuthority, target: Array) -> Dictionary:
	_ids += 1
	return builds.terrain.submit({"intent_id":"h%d" % _ids,"actor":ACTOR,"op":TerrainHollowOps.OP,"center":[target[0],target[1]],"size":1,
		"style":"hard","base_revision":builds.terrain.revision(),"targets":[target]})

func _blocks(builds: StructureAuthority) -> void:
	_chamber(builds,Vector2i(4,4),Vector2i(6,6))
	var floor_block := _block(builds,Vector2i(5,5),FLOOR)
	check(floor_block.ok and builds.layer.has_plate(Vector2i(5,5),FLOOR),"A block lies on a tunnel's floor: %s" % [floor_block.reason])
	var in_rock := _block(builds,Vector2i(4,4),CEILING-1)
	check(not in_rock.ok and in_rock.reason=="occupied_structure","A block never reaches into the ceiling's rock: %s" % [in_rock.reason])
	_chamber(builds,Vector2i(8,4),Vector2i(10,6))
	var floating := _block(builds,Vector2i(9,5),FLOOR+4)
	check(not floating.ok and floating.reason=="unsupported","A block in the middle of a chamber's air holds on nothing: %s" % [floating.reason])
	var hanging := _block(builds,Vector2i(9,5),CEILING-2)
	check(hanging.ok,"A block hangs under the tunnel's ceiling: %s" % [hanging.reason])
	var beside := _block(builds,Vector2i(8,5),FLOOR+4)
	check(beside.ok,"A block beside the tunnel's wall holds from the side: %s" % [beside.reason])

func _props(builds: StructureAuthority) -> void:
	var column := Vector2i(4,6)
	builds.prop_blocked = func(at: Vector2i) -> bool: return at==column
	var on_land := _block(builds,column,TOP)
	check(not on_land.ok and on_land.reason=="occupied_structure","A prop on the land blocks a block there: %s" % [on_land.reason])
	var below := _block(builds,column,FLOOR)
	check(below.ok,"A block in the tunnel under the prop is built: %s" % [below.reason])
	builds.prop_blocked = func(_at: Vector2i) -> bool: return false

func _chest(column: Vector2i) -> Dictionary:
	return {"id":"chest:%d:%d:%d" % [column.x,TOP,column.y],"kind":"chest","column":column,"level":TOP,"rot":0,"owner":ACTOR,"data":{"matter":{}}}

func _niches(builds: StructureAuthority) -> void:
	var hollows := builds.terrain.hollows
	var deep := Vector2i(12,2)
	var niche := _hollow(builds,[deep.x,deep.y,10,12])
	check(niche.ok and hollows.spans(deep)==PackedInt32Array([10,12]) and builds.terrain.height(deep)==TOP,"A niche is carved out of solid ground: %s" % [niche.reason])
	var thin := Vector2i(12,3)
	var through := _hollow(builds,[thin.x,thin.y,TOP-3,TOP-1])
	check(through.ok and hollows.spans(thin).is_empty() and builds.terrain.height(thin)==TOP-3,"Under too thin a roof a niche breaks through to its floor")
	var housed := Vector2i(12,4)
	builds.layer.put_piece(_chest(housed),builds.revision()+1)
	var under := _hollow(builds,[housed.x,housed.y,10,12])
	check(under.ok and hollows.spans(housed)==PackedInt32Array([10,12]) and builds.terrain.height(housed)==TOP,
		"A niche under a chest is carved, the ground under the chest stays: %s" % [under.reason])
	var risky := Vector2i(12,5)
	builds.layer.put_piece(_chest(risky),builds.revision()+1)
	var refused := _hollow(builds,[risky.x,risky.y,TOP-3,TOP-1])
	check(not refused.ok and refused.reason=="protected" and builds.terrain.height(risky)==TOP,"A niche never breaks through under a chest: %s" % [refused.reason])
	# A tunnel's floor a chest stands on stays; a bare tunnel's floor sinks.
	var standing := Vector2i(13,4)
	var bare := Vector2i(13,5)
	_chamber(builds,standing,bare)
	builds.layer.put_piece({"id":"chest:13:%d:4" % FLOOR,"kind":"chest","column":standing,"level":FLOOR,"rot":0,"owner":ACTOR,"data":{"matter":{}}},builds.revision()+1)
	var held := _hollow(builds,[standing.x,standing.y,FLOOR-2,FLOOR])
	check(not held.ok and held.reason=="protected" and hollows.spans(standing)==PackedInt32Array([FLOOR,CEILING]),
		"A niche never takes the tunnel floor a chest stands on: %s" % [held.reason])
	var sunk := _hollow(builds,[bare.x,bare.y,FLOOR-2,FLOOR])
	check(sunk.ok and hollows.spans(bare)==PackedInt32Array([FLOOR-2,CEILING]),"A bare tunnel's floor sinks by the niche: %s" % [sunk.reason])

func _schema(builds: StructureAuthority) -> void:
	var column := Vector2i(13,2)
	check(_hollow(builds,[column.x,column.y,12,12]).reason=="invalid","A ceiling must lie above its floor")
	check(_hollow(builds,[column.x,column.y,0,TerrainHollows.HEIGHT+1]).reason=="invalid","A niche is at most a tunnel high")
	_ids += 1
	var cut := builds.terrain.submit({"intent_id":"s%d" % _ids,"actor":ACTOR,"op":"set","fit":"cut","center":[column.x,column.y],"size":1,
		"style":"hard","base_revision":builds.terrain.revision(),"targets":[[column.x,column.y,TOP-2,TOP]]})
	check(cut.reason=="invalid","Only a hollow names a ceiling")

func _home(builds: StructureAuthority) -> void:
	var core := {"id":"core:3:%d:3" % TOP,"kind":"core","column":Vector2i(3,3),"level":TOP,"rot":0,"owner":ACTOR,
		"data":{"stage":1,"paid":{},"distrust":[]}}
	builds.layer.put_piece(core,builds.revision()+1)
	# A room of two by two columns under the land, its doorway a door in the
	# east wall; rock all round.
	_chamber(builds,Vector2i(2,10),Vector2i(3,11))
	_chamber(builds,Vector2i(4,10),Vector2i(4,11))
	var door := {"id":"door:4:%d:10" % FLOOR,"kind":"door","column":Vector2i(4,10),"level":FLOOR,"rot":1,"owner":ACTOR,"data":{"open":false}}
	builds.layer.put_piece(door,builds.revision()+1)
	var room := HousingRooms.room_at(builds,Vector2i(2,10),FLOOR)
	check(not room.is_empty() and int(room.get("doors",0))==1 and int(room.get("ceiling",0))==CEILING,"A closed room in a surface tunnel is a home under its rock: %s" % [room])
	var listed := HousingRooms.rooms_in(builds,builds.layer.piece(str(core.id)))
	check(listed.any(func(found: Dictionary) -> bool: return int(found.floor)==FLOOR),"The plot's rooms list the tunnel home")
	# A floor of blocks laid in the same room, a door on it (Codex 2026-10-20).
	var next := builds.revision()+1
	for z in range(10,12):
		for x in range(2,4): builds.layer.put_plate(Vector2i(x,z),FLOOR,StructureLayer.make_plate(MaterialRegistry.index_of("stone"),2,next),next)
	var raised := FLOOR+2
	builds.layer.put_piece({"id":"door:4:%d:10" % raised,"kind":"door","column":Vector2i(4,10),"level":raised,"rot":1,"owner":ACTOR,"data":{"open":false}},next)
	var feet := Vector3(2.5*TerrainEdits.COLUMN_METRES,float(raised)*TerrainEdits.STEP_METRES,10.5*TerrainEdits.COLUMN_METRES)
	check(HousingRooms.floor_at(builds,feet)==raised,"A body on the blocks stands on their floor, not the tunnel's: %d" % [HousingRooms.floor_at(builds,feet)])
	var upper := HousingRooms.room_at(builds,Vector2i(2,10),raised)
	check(not upper.is_empty() and int(upper.get("floor",0))==raised,"The room on the floor of blocks is a home: %s" % [upper])
