extends SceneTree
## Underground water and lava (A4.8, world.md §3.2 row "Underground water
## and lava"), headless on the generator, the natural field, edit columns,
## hollows and TerrainWater (no scene; a bare GeneratedWorld for the bodies):
##   * places: a hollow is joined to a neighbour's open top below its
##     ceiling and to a neighbour's hollow it overlaps, never through ground;
##   * a corridor dug from a lake's shore under a mound, below the lake's
##     level, fills to the lake's level (a gate in a tunnel);
##   * a corridor with a dip and a bump fills through them and the water
##     stands on in the open trench beyond its far mouth (water stands level
##     through a tunnel's dips);
##   * a corridor dug down from a side channel of a stream fills to the bed's
##     level, the stream keeps its bed below; with lava the same;
##   * a corridor sealed off from the channel by ground stays dry and leaves
##     the stream as it was;
##   * every state reached step by step equals the one solved fresh (a
##     reload), the hollows filled in again bring the old water back;
##   * the mesher draws the corridor's water inside it;
##   * the authority digs a corridor into a lake's water (no refusal), its
##     result names the water moved; a body in the corridor wades in it.

const SEED := "1"
## The mound raised over a corridor (steps above the water's level), the
## corridor's length (columns) and how deep under the lake's level its
## floor lies (steps).
const MOUND := 24
const CORRIDOR := 10
const GATE_DEPTH := 4
## A corridor with a dip and a bump: floors under the lake's level (steps),
## then the open trench beyond its far mouth (columns, floor under the lake).
const BEND := [4,4,6,6,5,6,6,4,3,3]
const TRENCH := 4
const TRENCH_DEPTH := 2
## The corridor from a stream's side channel sinks one step a column.
const SINK := 1
const HEIGHT := TerrainHollows.HEIGHT
const REVISION := 1
const EDIT_MARGIN := ChunkRuntimeCoordinator.EDIT_MARGIN
const STEP := TerrainEdits.STEP_METRES
const COLUMN := TerrainEdits.COLUMN_METRES
const NEAR := 0.05
const ACTOR := "digger"
const TICK := 100

var checks := 0
var failures := 0
var scenes: WaterScenes
var natural: TerrainNaturalField
var _clock := 0
var _stand := Vector3.ZERO

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	scenes = WaterScenes.create(SEED)
	natural = scenes.natural
	_places()
	var shore: Variant = scenes.shore()
	check(shore!=null,"A lake shore near the spawn to dig from")
	if shore!=null:
		_lake_tunnel(shore)
		_bend(shore)
		_authority(shore)
	var trace := scenes.trace()
	check(not trace.is_empty(),"Seed %s: a stream near the spawn" % SEED)
	if not trace.is_empty():
		_stream_tunnel(trace,"stream")
		_sealed(trace)
	var lava := scenes.trace(true)
	if not lava.is_empty(): _stream_tunnel(lava,"lava stream")
	print("UNDERGROUND WATER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A water over `edits` that walks `hollows`.
func _water(edits: TerrainEdits, hollows: TerrainHollows) -> TerrainWater:
	var water := scenes.water(edits)
	water.hollows = hollows
	return water

## The joins of places on hand-set columns: A holds a hollow [10, 20]; east
## of it open ground at 15, south a hollow [18, 28], west solid ground, north
## a hollow [22, 30] (no overlap).
func _places() -> void:
	var edits := TerrainEdits.new()
	var hollows := TerrainHollows.new()
	var a := Vector2i(64,64)
	var tall := Vector3i(40,TerrainEdits.HARD,TerrainEdits.NO_WATER)
	for column: Vector2i in [a,a+Vector2i(0,1),a+Vector2i(-1,0),a+Vector2i(0,-1)]: edits.set_column(column,tall,REVISION)
	edits.set_column(a+Vector2i(1,0),Vector3i(15,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	hollows.set_spans(a,PackedInt32Array([10,20]),REVISION)
	hollows.set_spans(a+Vector2i(0,1),PackedInt32Array([18,28]),REVISION)
	hollows.set_spans(a+Vector2i(0,-1),PackedInt32Array([22,30]),REVISION)
	var water := _water(edits,hollows)
	var place := Vector3i(a.x,a.y,10)
	var joined := TerrainWaterPlaces.joined(water,place)
	var expected := [TerrainWaterPlaces.top(a+Vector2i(1,0)),Vector3i(a.x,a.y+1,18)]
	check(joined.size()==2 and joined.has(expected[0]) and joined.has(expected[1]),"A hollow joins the open ground below its ceiling and the hollow it overlaps, nothing through ground (%s)" % str(joined))
	check(TerrainWaterPlaces.joined(water,expected[0]).has(place),"The open ground beside it joins the hollow back")
	check(TerrainWaterPlaces.mouth(water,a) and TerrainWaterPlaces.mouth(water,a+Vector2i(1,0)) and not TerrainWaterPlaces.mouth(water,a+Vector2i(-1,0)),"A mouth is where a hollow meets open air")
	check(TerrainWaterPlaces.joined(water,TerrainWaterPlaces.top(a)).size()==4,"An open top keeps its four neighbours' tops")

## Raises the mound over a corridor of `length` columns from `start` toward
## `dir` (and one column each side, and `beyond` columns past its end) to
## `top`, and digs the corridor with `floors` (one per column).
static func _corridor(edits: TerrainEdits, hollows: TerrainHollows, start: Vector2i, dir: Vector2i, floors: Array, top: int, beyond: int = 1, width: int = 1) -> Array[Vector3i]:
	var across := Vector2i(absi(dir.y),absi(dir.x))
	var places: Array[Vector3i] = []
	for i in range(floors.size()+beyond):
		for k in range(-1,width+1): edits.set_column(start+dir*i+across*k,Vector3i(top,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	for i in range(floors.size()):
		for k in range(width):
			var column := start+dir*i+across*k
			hollows.set_spans(column,PackedInt32Array([int(floors[i]),int(floors[i])+HEIGHT]),REVISION)
			places.append(Vector3i(column.x,column.y,int(floors[i])))
	return places

## How many of `places` hold a pool at `level` (lava: of lava).
static func _pooled(water: TerrainWater, places: Array, level: int, lava: bool = false) -> int:
	var count := 0
	for place: Vector3i in places:
		var value: Variant = water.below.get(place)
		if value==null: continue
		var held: Vector4i = value
		if held.z&TerrainWater.FLAG_POOL and held.x==level and (held.z&TerrainWater.FLAG_LAVA!=0)==lava: count += 1
	return count

## The state equals the one solved fresh from the same terrain (a reload).
func _fresh(water: TerrainWater, edits: TerrainEdits, hollows: TerrainHollows, name: String) -> void:
	var again := _water(edits,hollows)
	again.solve_all()
	check(again.columns==water.columns and again.below==water.below and again.dry==water.dry and again.meets==water.meets,
		"%s: the state equals the one solved fresh (%d / %d columns, %d / %d hollow places)" % [name,water.columns.size(),again.columns.size(),water.below.size(),again.below.size()])

static func _ended(water: TerrainWater, end: String) -> bool:
	for ends: Array in water.ends().values():
		if ends.has(end): return true
	return false

## A corridor dug from the lake's shore under a mound, below its level,
## fills to the lake's level; filled in again, the water is gone.
func _lake_tunnel(shore: Dictionary) -> void:
	var edits := TerrainEdits.new()
	var hollows := TerrainHollows.new()
	var level: int = shore.level
	var floors := []
	for i in range(CORRIDOR): floors.append(level-GATE_DEPTH)
	var water := _water(edits,hollows)
	var places := _corridor(edits,hollows,shore.column,shore.inland,floors,level+MOUND)
	var changed := []
	for place: Vector3i in places: changed.append(TerrainWaterPlaces.column_of(place))
	water.update(changed+_mound_columns(edits))
	check(_pooled(water,places,level)==places.size(),"A corridor dug from a lake below its level fills to the lake's level (%d of %d places)" % [_pooled(water,places,level),places.size()])
	check(_ended(water,TerrainWaterCourse.END_LAKE) or _ended(water,TerrainWaterCourse.END_FULL),"Its course ends full at the lake's level, nothing runs on (%s)" % str(water.ends().values()))
	check(water.columns.is_empty(),"The mound over it stays dry (%d columns wet)" % water.columns.size())
	_fresh(water,edits,hollows,"lake corridor")
	for column: Vector2i in changed: hollows.set_spans(column,PackedInt32Array(),REVISION+1)
	water.update(changed)
	check(water.below.is_empty() and water.columns.is_empty(),"The corridor filled in again leaves no water (%d hollow places)" % water.below.size())
	_fresh(water,edits,hollows,"lake corridor filled in")

## Every edited column (the mound's).
static func _mound_columns(edits: TerrainEdits) -> Array:
	var result := []
	for owner: Vector2i in edits.chunks:
		for local: Vector2i in edits.chunks[owner].columns: result.append(owner*TerrainEdits.CHUNK_COLUMNS+local)
	return result

## A corridor with a dip and a bump fills through them, and the open
## trench beyond its far mouth fills to the lake's level.
func _bend(shore: Dictionary) -> void:
	var edits := TerrainEdits.new()
	var hollows := TerrainHollows.new()
	var level: int = shore.level
	var start: Vector2i = shore.column
	var dir: Vector2i = shore.inland
	var floors := []
	for depth: int in BEND: floors.append(level-depth)
	var places := _corridor(edits,hollows,start,dir,floors,level+MOUND,0)
	var trench := []
	for i in range(BEND.size(),BEND.size()+TRENCH):
		var column := start+dir*i
		edits.set_column(column,Vector3i(level-TRENCH_DEPTH,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
		trench.append(column)
	var water := _water(edits,hollows)
	water.solve_all()
	var deepest := level
	for place: Vector3i in places:
		var value: Variant = water.below.get(place)
		deepest = mini(deepest,(value as Vector4i).x if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL else TerracedWorldGenerator.ANY_LEVEL)
	check(deepest==level,"A corridor with a dip and a bump stands full to the lake's level all through (lowest surface %d, lake %d)" % [deepest,level])
	var wet := 0
	for column: Vector2i in trench:
		var value: Variant = water.at(column)
		if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL and (value as Vector4i).x==level: wet += 1
	check(wet==trench.size(),"The open trench beyond its far mouth fills to the lake's level (%d of %d columns)" % [wet,trench.size()])

## A corridor dug down from a stream's side channel under a mound fills to
## the bed's level and the stream keeps its bed below the channel; built
## step by step in either order (channel first, corridor first) the state
## is the same and equals the one solved fresh.
func _stream_tunnel(trace: Array, name: String) -> void:
	var lava := name.begins_with("lava")
	var at := mini(WaterScenes.WAYS_AT,trace.size()-3)
	check(at>=1,"%s: a trace long enough for a side channel with a stretch below it (%d cells)" % [name,trace.size()])
	if at<1: return
	var cell: Vector2i = trace[at]
	var dir := scenes.open_side(cell)
	check(dir!=Vector2i.ZERO,"%s: open ground beside it for the side channel" % name)
	if dir==Vector2i.ZERO: return
	var bed := scenes.field.level(cell.x,cell.y)
	var built := {}
	for corridor_first: bool in [false,true]:
		var edits := TerrainEdits.new()
		var hollows := TerrainHollows.new()
		var water := _water(edits,hollows)
		var places: Array[Vector3i] = []
		for part in range(2):
			if (part==0)!=corridor_first:
				var channel := WaterScenes.apply(edits,scenes.channel_plan(cell,dir))
				water.update(channel)
				continue
			var start := cell*TerrainContourMesher.CELL_COLUMNS+WaterScenes.MIDDLE+dir*(WaterScenes.SIDE_COLUMNS+1)
			var across := Vector2i(absi(dir.y),absi(dir.x))
			var floors := []
			for i in range(CORRIDOR): floors.append(bed-SINK*(i+1))
			var before := _mound_columns(edits)
			places = _corridor(edits,hollows,start-across,dir,floors,bed+MOUND,1,2)
			var changed := []
			for column: Vector2i in _mound_columns(edits):
				if not before.has(column): changed.append(column)
			water.update(changed)
		var order := "corridor first" if corridor_first else "channel first"
		check(_pooled(water,places,bed,lava)==places.size(),"%s, %s: a corridor dug down from its side channel fills to the bed's level (%d of %d places)" % [name,order,_pooled(water,places,bed,lava),places.size()])
		var dry_below := 0
		for k in range(at+2,trace.size()):
			if water.dry.has(trace[k]): dry_below += 1
		check(dry_below==0,"%s, %s: the stream keeps its bed below (%d of %d cells dry)" % [name,order,dry_below,trace.size()-at-2])
		_fresh(water,edits,hollows,"%s, %s" % [name,order])
		if built.is_empty():
			built = {"columns":water.columns,"below":water.below,"dry":water.dry}
		else:
			check(built.columns==water.columns and built.below==water.below and built.dry==water.dry,"%s: either order gives the same water" % name)
		if lava or corridor_first: continue
		_mesh(water,edits,hollows,places,bed)
		_bodies(edits,hollows,places,bed)

## The same corridor with a column of ground left between it and the side
## channel stays dry, and the stream's water is as without it.
func _sealed(trace: Array) -> void:
	var cell: Vector2i = trace[WaterScenes.WAYS_AT]
	var dir := scenes.open_side(cell)
	if dir==Vector2i.ZERO: return
	var edits := TerrainEdits.new()
	var hollows := TerrainHollows.new()
	var bed := scenes.field.level(cell.x,cell.y)
	WaterScenes.apply(edits,scenes.channel_plan(cell,dir))
	var start := cell*TerrainContourMesher.CELL_COLUMNS+WaterScenes.MIDDLE+dir*(WaterScenes.SIDE_COLUMNS+1)
	var across := Vector2i(absi(dir.y),absi(dir.x))
	# The first column of the mound stays ground: the corridor starts behind it.
	for k in range(-2,2): edits.set_column(start+across*k,Vector3i(bed+MOUND,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	var floors := []
	for i in range(CORRIDOR): floors.append(bed-SINK*(i+1))
	_corridor(edits,hollows,start+dir-across,dir,floors,bed+MOUND,1,2)
	var water := _water(edits,hollows)
	water.solve_all()
	var plain := _water(edits,TerrainHollows.new())
	plain.solve_all()
	check(water.below.is_empty(),"A corridor sealed off by ground stays dry (%d places wet)" % water.below.size())
	check(water.columns==plain.columns and water.dry==plain.dry,"It leaves the stream as it was (%d / %d columns)" % [water.columns.size(),plain.columns.size()])

## The mesher draws the corridor's water: a still surface at the bed's
## level over every corridor column.
func _mesh(water: TerrainWater, edits: TerrainEdits, hollows: TerrainHollows, places: Array, level: int) -> void:
	var place: Vector3i = places[places.size()/2]
	var column := TerrainWaterPlaces.column_of(place)
	var chunk := TerrainEdits.chunk_of(column)
	var window := water.window(chunk,EDIT_MARGIN)
	window[TerrainContourMesher.HOLLOWS] = hollows.window(chunk,EDIT_MARGIN)
	var ring := scenes.generator.cells_around(ChunkCoord.create(chunk.x,chunk.y),3)
	var mesh := TerrainContourMesher.mesh(ring,chunk.x*8,chunk.y*8,scenes.generator.edge_seed(),TerrainWater.merge_pools(edits.window(chunk,EDIT_MARGIN),window),[],window)
	check(window.has(TerrainWater.BELOW),"The water window carries the corridor's water")
	var y := float(level)*STEP+TerrainContourMesher.WATER_SURFACE
	var drawn := 0
	var inside := 0
	for at: Vector3i in places:
		var c := TerrainWaterPlaces.column_of(at)
		if TerrainEdits.chunk_of(c)!=chunk: continue
		inside += 1
		# A full hollow's surface stands just under its ceiling.
		var at_y := minf(y,float(at.z+HEIGHT)*STEP-TerrainHollowMesh.FULL_GAP)
		if mesh.surfaces.has("water") and _covers(mesh.surfaces.water.vertices,at_y,(c.x+0.5)*COLUMN,(c.y+0.5)*COLUMN): drawn += 1
	check(inside>0 and drawn==inside,"The corridor's water is drawn inside it at its level, under the ceiling where it is full (%d of %d columns)" % [drawn,inside])

## A level triangle of `faces` at height `y` spans the point (x, z) (its
## bounds, as test_hollows.gd reads faces).
static func _covers(faces: PackedVector3Array, y: float, x: float, z: float) -> bool:
	for i in range(0,faces.size(),3):
		var low := faces[i].min(faces[i+1]).min(faces[i+2])
		var high := faces[i].max(faces[i+1]).max(faces[i+2])
		if absf(low.y-y)>NEAR or absf(high.y-y)>NEAR: continue
		if low.x<=x and high.x>=x and low.z<=z and high.z>=z: return true
	return false

## A body in the corridor wades in its water, at the pool's surface; one on
## the mound above stands dry.
func _bodies(edits: TerrainEdits, hollows: TerrainHollows, places: Array, level: int) -> void:
	var world := GeneratedWorld.new()
	world.edits = edits
	var authority := TerrainEditAuthority.create(edits,natural)
	authority.hollows = hollows
	world.authority = authority
	world.ground = WorldGround.create(world)
	world.water = _water(edits,hollows)
	world.water.solve_all()
	var place: Vector3i = places[places.size()/2]
	var feet := _feet(TerrainWaterPlaces.column_of(place),place.z)
	var above := _feet(TerrainWaterPlaces.column_of(place),authority.height(TerrainWaterPlaces.column_of(place)))
	check(WorldGait.at(world,feet)=="wade" and is_equal_approx(WorldGait.water_level(world,feet),float(level)*STEP),"A body in the corridor wades in its water at its surface (%s, %.2f m)" % [WorldGait.at(world,feet),WorldGait.water_level(world,feet)])
	check(WorldGait.at(world,above)!="wade" and is_nan(WorldGait.water_level(world,above)) and not world.ground.lava_at(feet),"A body on the mound above stands dry, and the corridor's water does not burn")
	world.free()

static func _feet(column: Vector2i, step: int) -> Vector3:
	return Vector3((column.x+0.5)*COLUMN,float(step)*STEP,(column.y+0.5)*COLUMN)

func _tick() -> int:
	_clock += TICK
	return _clock

## The authority digs a corridor into the lake's water from under a mound:
## nothing is refused, the result names the water it moved.
func _authority(shore: Dictionary) -> void:
	var edits := TerrainEdits.new()
	var authority := TerrainEditAuthority.create(edits,natural)
	authority.actor_position = func(_actor: String) -> Variant: return _stand
	authority.gate.clock = _tick
	var water := scenes.water(edits)
	authority.liquids = water
	check(water.hollows==authority.hollows,"The authority hands its hollows to the water model")
	var level: int = shore.level
	var start: Vector2i = shore.column
	var dir: Vector2i = shore.inland
	var floors := []
	for i in range(CORRIDOR): floors.append(level-GATE_DEPTH)
	_corridor(edits,TerrainHollows.new(),start,dir,floors,level+MOUND)
	edits.revision = REVISION
	var targets := []
	for i in range(CORRIDOR): targets.append([(start+dir*i).x,(start+dir*i).y,level-GATE_DEPTH])
	_stand = _feet(start+dir*(CORRIDOR/2),level+MOUND)
	var result := authority.submit({"intent_id":"u1","actor":ACTOR,"op":TerrainHollowOps.OP,"center":[start.x,start.y],"size":1,"style":"hard",
		"base_revision":authority.revision(),"targets":targets})
	check(bool(result.ok),"A corridor dug into a lake's water is not refused (%s)" % str(result.get("reason","")))
	if not bool(result.ok): return
	check((result.flowed as Array).has(start) and water.below.size()==CORRIDOR,"Its result names the water it moved, the corridor holds the lake's water (%d places)" % water.below.size())
