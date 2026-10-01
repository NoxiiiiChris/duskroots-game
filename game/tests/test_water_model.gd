extends SceneTree
## Water model (A4.8 part 1, user 2026-09-30; exit criteria "headless water
## tests" and "save/load exact"), headless on the generator, the natural
## field, edit columns and TerrainWater alone (no scene, no authority):
##   * a pit dug into a stream's bed fills and the stream comes back to its
##     bed below it (no dry cell further down);
##   * the same edits give the same water in either order, and every state
##     reached step by step equals the one solved fresh from its edits (a
##     reload);
##   * undoing the edits brings every stream back (no course, no dry cell);
##   * no damming: a bed filled above its banks makes no pool, the water
##     goes round it or ends before it; a stream with no way on ends in a
##     puddle and its bed below, basins included, runs dry;
##   * a solid piece on the bed turns the water like filled ground;
##   * a trench dug from a lake below its level fills to the lake's level,
##     and keeps its water when the ground beside it is edited later;
##   * a stream led into another's bed joins it, and brings that stream back
##     where its own water was cut off further up;
##   * lava follows the same rules: a pit dug into a lava stream's bed fills
##     with lava and the stream comes back below it;
##   * water never climbs, and a course stays within its reach;
##   * edits saved and loaded give the same water (it is recomputed).

const SEED := "1"
## A stream near the spawn: at least TRACE_CELLS long, its first
## TRACE_CELLS cells on dry ground; the pits lie PIT_CELLS apart from
## FIRST_PIT on.
const TRACE_CELLS := 16
const REGIONS := 4
const FIRST_PIT := 4
const PIT_CELLS := 6
## A pit: its half size (columns) and depth (steps); a fill: steps above the
## banks.
const PIT_HALF := 2
const PIT_STEPS := 4
const FILL_STEPS := 1
## A lake gate trench: its length inland (columns) and floor below the
## lake's level (steps); the later edit beside it: this many columns to its
## side, at its inland end.
const GATE_COLUMNS := 8
const GATE_STEPS := 4
const GATE_SIDE := 3
const SHORE_SEARCH := 200
## A fence of solid pieces: the ring of cells this far (Chebyshev) round the
## stream's spring.
const FENCE_CELLS := 3
## A join: two streams within JOIN_CELLS cells, the first at least JOIN_DROP
## steps above the second there, both at least JOIN_MARGIN cells from their
## ends; the second is cut off JOIN_BLOCK cells further up. At most
## JOIN_TRIES pairs are tried.
const JOIN_CELLS := 5
const JOIN_DROP := 2
const JOIN_MARGIN := 3
const JOIN_BLOCK := 4
const JOIN_TRIES := 24
## A lava stream to edit: at least this many cells long.
const LAVA_CELLS := 8
## Edit revision of the test's columns.
const REVISION := 1

var checks := 0
var failures := 0
var generator: TerracedWorldGenerator
var natural: TerrainNaturalField
var field: TerracedWorldGenerator.Field

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	generator = TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	natural = TerrainNaturalField.create(generator)
	field = TerracedWorldGenerator.Field.new(generator)
	var trace := _trace()
	check(not trace.is_empty(),"Seed %s: a stream near the spawn to edit" % SEED)
	if not trace.is_empty():
		_pit(trace)
		_order(trace)
		_undo(trace)
		_piece(trace,_dam(trace))
		_fence(trace)
		_save_load(trace)
	_gate()
	_join()
	_lava()
	print("WATER MODEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A pit dug into the bed fills (pool columns there) and the stream comes
## back below it: the trace's cells from two below the pit on stay wet.
func _pit(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var cell: Vector2i = trace[FIRST_PIT]
	var changed := _dig_pit(edits,cell)
	water.update(changed)
	var pools := 0
	for column: Vector2i in changed:
		var value: Variant = water.at(column)
		if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL: pools += 1
	check(pools==changed.size(),"A pit dug into a stream's bed fills (%d of %d columns)" % [pools,changed.size()])
	var dry_below := 0
	for k in range(FIRST_PIT+2,TRACE_CELLS):
		if water.dry.has(trace[k]): dry_below += 1
	check(dry_below==0,"The stream comes back to its bed below the pit (%d cells dry)" % dry_below)
	check(_ended(water,TerrainWaterCourse.END_REJOIN),"The pit's course ends by coming back to its bed (%s)" % str(water.ends().values()))
	_never_climbs(water,"pit")
	_fresh(water,edits,"pit")

## The same two pits in either order give the same water.
func _order(trace: Array) -> void:
	var states := []
	for reverse: bool in [false,true]:
		var edits := TerrainEdits.new()
		var water := TerrainWater.create(generator,natural,edits)
		var cells := [trace[FIRST_PIT],trace[FIRST_PIT+PIT_CELLS]]
		if reverse: cells.reverse()
		for cell: Vector2i in cells: water.update(_dig_pit(edits,cell))
		states.append([water.columns,water.dry])
		_fresh(water,edits,"two pits (reversed: %s)" % reverse)
	check(states[0][0]==states[1][0] and states[0][1]==states[1][1],"The same edits give the same water in either order")

## Undoing the pits (the columns back to natural ground) brings every
## stream back: no course, no dry cell.
func _undo(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var changed := _dig_pit(edits,trace[FIRST_PIT])
	water.update(changed)
	check(not water.columns.is_empty(),"The pit gives the water model something to hold")
	for column: Vector2i in changed: edits.restore(column,[false,Vector3i.ZERO,PackedByteArray()],REVISION+1)
	water.update(changed)
	check(water.columns.is_empty() and water.dry.is_empty(),"Undoing the edits restores the streams (%d columns, %d dry cells left)" % [water.columns.size(),water.dry.size()])

## No damming: a bed filled a step above its banks makes no pool; the
## water takes the next way round and comes back to its bed, or ends before
## the fill in a puddle; the filled cells hold no stream. Returns the state
## [columns, dry].
func _dam(trace: Array) -> Array:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var changed := []
	for k in range(FIRST_PIT,FIRST_PIT+2): changed.append_array(_fill_bed(edits,trace[k]))
	water.update(changed)
	check(_pools(water)==0,"No damming: a filled bed makes no pool (%d pool columns)" % _pools(water))
	check(_ended(water,TerrainWaterCourse.END_HOLLOW) or _ended(water,TerrainWaterCourse.END_REJOIN),"The dammed stream goes round or ends in a puddle (%s)" % str(water.ends().values()))
	check(water.dry.has(trace[FIRST_PIT]) and water.dry.has(trace[FIRST_PIT+1]),"The filled cells hold no stream")
	_basins(water,"dam")
	_never_climbs(water,"dam")
	_fresh(water,edits,"dam")
	return [water.columns,water.dry]

## A solid piece on the bed (TerrainWater.blocked) turns the water like
## filled ground (`filled`: _dam's state), and taking it away brings the
## stream back.
func _piece(trace: Array, filled: Array) -> void:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var solid := {}
	water.blocked = func(column: Vector2i, _ground: int) -> bool: return solid.has(column)
	water.blockers = func() -> Array: return solid.keys()
	for k in range(FIRST_PIT,FIRST_PIT+2):
		for column: Vector2i in _cell_columns(trace[k]): solid[column] = true
	water.update(solid.keys())
	check(water.columns==filled[0] and water.dry==filled[1],"A solid piece on the bed turns the water like filled ground (%d / %d columns, %d / %d dry cells)" % [water.columns.size(),(filled[0] as Dictionary).size(),water.dry.size(),(filled[1] as Dictionary).size()])
	_fresh(water,edits,"piece",water.blocked,water.blockers)
	var freed := solid.keys()
	solid.clear()
	water.update(freed)
	check(water.columns.is_empty() and water.dry.is_empty(),"Taking the piece away brings the stream back (%d columns, %d dry cells left)" % [water.columns.size(),water.dry.size()])

## A stream fenced in by solid pieces (a closed ring of cells round its
## spring) has no way on: it ends in a puddle, makes no pool, and its bed
## outside the fence runs dry, the cells of its basins with it.
func _fence(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var solid := {}
	water.blocked = func(column: Vector2i, _ground: int) -> bool: return solid.has(column)
	water.blockers = func() -> Array: return solid.keys()
	var centre: Vector2i = trace[0]
	for dy in range(-FENCE_CELLS,FENCE_CELLS+1):
		for dx in range(-FENCE_CELLS,FENCE_CELLS+1):
			if maxi(absi(dx),absi(dy))!=FENCE_CELLS: continue
			for column: Vector2i in _cell_columns(centre+Vector2i(dx,dy)): solid[column] = true
	water.update(solid.keys())
	check(_pools(water)==0,"No damming: a fenced-in stream makes no pool (%d pool columns)" % _pools(water))
	check(_ended(water,TerrainWaterCourse.END_HOLLOW) or _ended(water,TerrainWaterCourse.END_CAP),"The fenced-in stream ends in a puddle (%s)" % str(water.ends().values()))
	var wet_outside := 0
	for k in range(trace.size()):
		var cell: Vector2i = trace[k]
		var away := cell-centre
		if maxi(absi(away.x),absi(away.y))<=FENCE_CELLS: continue
		# Below a confluence the other stream's water runs on; at a lake's
		# level the bed holds the lake's.
		if int(field.stream_info(cell.x,cell.y).get("count",0))>1 or field.holds_lake(cell.x,cell.y): break
		if not water.dry.has(cell): wet_outside += 1
	check(wet_outside==0,"The bed outside the fence runs dry (%d cells still wet)" % wet_outside)
	_basins(water,"fence")
	_fresh(water,edits,"fence",water.blocked,water.blockers)

## A basin's cells beside a stream are dry exactly when every stream cell
## they lie round is (unless they hold a lake's water).
func _basins(water: TerrainWater, name: String) -> void:
	var wrong := 0
	var seen := {}
	for cell: Vector2i in water.dry:
		for dy in range(-TerrainStreams.LAVA_LAKE_CELLS,TerrainStreams.LAVA_LAKE_CELLS+1):
			for dx in range(-TerrainStreams.LAVA_LAKE_CELLS,TerrainStreams.LAVA_LAKE_CELLS+1):
				var other := cell+Vector2i(dx,dy)
				if seen.has(other): continue
				seen[other] = true
				var info := field.stream_info(other.x,other.y)
				var centres: Array = info.get("centres",[])
				if centres.is_empty() or not TerrainStreams.basin_only(info): continue
				var empty := true
				for centre: Vector2i in centres: empty = empty and water.dry.has(centre)
				# A bed at a lake's level keeps the lake's water.
				if (empty and not field.holds_lake(other.x,other.y))!=water.dry.has(other): wrong += 1
	check(wrong==0,"%s: basins are dry exactly with their streams (%d cells wrong)" % [name,wrong])

## Edits saved and loaded give the same water.
func _save_load(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	for cell: Vector2i in [trace[FIRST_PIT],trace[FIRST_PIT+PIT_CELLS]]: water.update(_dig_pit(edits,cell))
	var loaded := TerrainEdits.new()
	for owner: Vector2i in edits.chunks:
		var region := TerrainEdits.region_of(owner)
		var owned := {}
		for other: Vector2i in edits.chunks:
			if TerrainEdits.region_of(other)==region: owned[other] = edits.chunks[other]
		var decoded := TerrainEdits.decode(TerrainEdits.encode(region,owned))
		for chunk: Vector2i in decoded.chunks: loaded.chunks[chunk] = decoded.chunks[chunk]
	var again := TerrainWater.create(generator,natural,loaded)
	again.solve_all()
	check(again.columns==water.columns and again.dry==water.dry,"Saved and loaded edits give the same water")

## A trench dug from a lake's shore inland below its level fills to it, and
## keeps its water when the ground beside its inland end is dug later.
func _gate() -> void:
	var shore: Variant = _shore()
	check(shore!=null,"A lake shore near the spawn to dig from")
	if shore==null: return
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var start: Vector2i = shore.column
	var step: Vector2i = shore.inland
	var level: int = shore.level
	var changed := []
	for i in range(GATE_COLUMNS):
		var column := start+step*i
		edits.set_column(column,Vector3i(level-GATE_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
		changed.append(column)
	water.update(changed)
	check(_filled(water,changed,level)==changed.size(),"A trench dug from a lake fills to the lake's level (%d of %d columns)" % [_filled(water,changed,level),changed.size()])
	check(_ended(water,TerrainWaterCourse.END_LAKE),"The trench's water stands at its lake's level (%s)" % str(water.ends().values()))
	# A later edit beside the trench's inland end, away from the lake.
	var beside := start+step*(GATE_COLUMNS-1)+Vector2i(step.y,step.x)*GATE_SIDE
	edits.set_column(beside,Vector3i(natural.column(beside).x+FILL_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION+1)
	water.update([beside])
	check(_filled(water,changed,level)==changed.size(),"The trench keeps its water when the ground beside it is edited (%d of %d columns)" % [_filled(water,changed,level),changed.size()])
	_fresh(water,edits,"lake trench")

## A stream led by a trench into another stream's bed joins it; when that
## stream is cut off further up, its bed runs dry down to the join and
## carries water again from there, whichever edit comes first.
func _join() -> void:
	var found := false
	var tries := 0
	for pair: Dictionary in _pairs():
		if tries>=JOIN_TRIES: break
		var into: Array = pair.into.cells
		var trench := _trench_plan(pair.from.cells[pair.at],into[pair.to])
		var block := {}
		for k in range(pair.to-JOIN_BLOCK,pair.to-JOIN_BLOCK+2): block.merge(_fill_plan(into[k]))
		var clash := trench.is_empty()
		for column: Vector2i in trench: clash = clash or block.has(column)
		if clash: continue
		tries += 1
		# The cut-off alone dries the second stream's bed; with the trench it
		# is dry down to the join and wet again below it.
		var alone := _solved([block])
		var forward := _solved([trench,block])
		var dry_above := false
		var back_below := false
		for k in range(pair.to-JOIN_BLOCK+2,pair.to): dry_above = dry_above or forward.water.dry.has(into[k])
		for k in range(pair.to+1,into.size()): back_below = back_below or (alone.water.dry.has(into[k]) and not forward.water.dry.has(into[k]))
		if not dry_above or not back_below or not _ended(forward.water,TerrainWaterCourse.END_JOIN): continue
		found = true
		var backward := _solved([block,trench])
		check(forward.water.columns==backward.water.columns and forward.water.dry==backward.water.dry,"Join and cut-off give the same water in either order")
		_fresh(forward.water,forward.edits,"join")
		_fresh(backward.water,backward.edits,"join, cut off first")
		_never_climbs(forward.water,"join")
		break
	check(found,"A stream led into another's cut-off bed brings it back from the join (%d pairs tried)" % tries)

## A water solved step by step from edit plans ({column: height}) applied
## one after the other: {water, edits}.
func _solved(plans: Array) -> Dictionary:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	for plan: Dictionary in plans:
		for column: Vector2i in plan: edits.set_column(column,Vector3i(int(plan[column]),TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
		water.update(plan.keys())
	return {"water":water,"edits":edits}

## Lava follows the water's rules: a pit dug into a lava stream's bed fills
## with lava and the stream comes back to its bed below it.
func _lava() -> void:
	var trace := _lava_trace()
	check(not trace.is_empty(),"Seed %s: a lava stream near the spawn to edit" % SEED)
	if trace.is_empty(): return
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	var at := trace.size()/2
	var changed := _dig_pit(edits,trace[at])
	water.update(changed)
	var pools := 0
	for column: Vector2i in changed:
		var value: Variant = water.at(column)
		if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL and (value as Vector4i).z&TerrainWater.FLAG_LAVA: pools += 1
	check(pools==changed.size(),"A pit dug into a lava stream's bed fills with lava (%d of %d columns)" % [pools,changed.size()])
	var dry_below := 0
	for k in range(at+2,trace.size()):
		if water.dry.has(trace[k]): dry_below += 1
	check(dry_below==0,"The lava stream comes back to its bed below the pit (%d cells dry, courses end %s)" % [dry_below,str(water.ends().values())])
	_never_climbs(water,"lava pit")
	_fresh(water,edits,"lava pit")

## The nearest lava stream of at least LAVA_CELLS cells.
func _lava_trace() -> Array:
	var home := _home_region()
	for ring in range(REGIONS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var cells := generator.stream_network().trace(generator,home+Vector2i(dx,dy),true)
				if cells.size()>=LAVA_CELLS: return cells
	return []

## A water's state reached step by step equals the one solved fresh from
## its edits (and pieces).
func _fresh(water: TerrainWater, edits: TerrainEdits, name: String, blocked: Variant = null, blockers: Variant = null) -> void:
	var again := TerrainWater.create(generator,natural,edits)
	if blocked!=null: again.blocked = blocked
	if blockers!=null: again.blockers = blockers
	again.solve_all()
	check(again.columns==water.columns and again.dry==water.dry,"%s: the state equals the one solved fresh (%d / %d columns, %d / %d dry cells)" % [name,water.columns.size(),again.columns.size(),water.dry.size(),again.dry.size()])

## Whether one of a water's courses ended as `end`.
static func _ended(water: TerrainWater, end: String) -> bool:
	for ends: Array in water.ends().values():
		if ends.has(end): return true
	return false

static func _pools(water: TerrainWater) -> int:
	var pools := 0
	for column: Vector2i in water.columns:
		if (water.columns[column] as Vector4i).z&TerrainWater.FLAG_POOL: pools += 1
	return pools

## How many of `columns` hold a pool at `level`.
static func _filled(water: TerrainWater, columns: Array, level: int) -> int:
	var filled := 0
	for column: Vector2i in columns:
		var value: Variant = water.at(column)
		if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL and (value as Vector4i).x==level: filled += 1
	return filled

## Every flowing column (a course's first ones aside) has a wet neighbour
## reached before it at its level or above (water never climbs), and no
## course runs past its reach.
func _never_climbs(water: TerrainWater, name: String) -> void:
	var climbing := 0
	var farthest := 0
	for column: Vector2i in water.columns:
		var value: Vector4i = water.columns[column]
		farthest = maxi(farthest,value.w)
		if value.z&TerrainWater.FLAG_POOL or value.w==0: continue
		var fed := false
		for step: Vector2i in TerrainWater.DIRS4:
			var other: Variant = water.columns.get(column+step)
			if other!=null and (other as Vector4i).w<=value.w and (other as Vector4i).x>=value.x: fed = true
		if not fed: climbing += 1
	check(climbing==0,"%s: water never climbs (%d columns fed from below)" % [name,climbing])
	check(farthest<=TerrainWaterCourse.COURSE_COLUMNS+TerrainWaterCourse.FLAT_CAP,"%s: courses stay within their reach (%d columns)" % [name,farthest])

static func _cell_columns(cell: Vector2i) -> Array:
	var result := []
	for y in range(TerrainContourMesher.CELL_COLUMNS):
		for x in range(TerrainContourMesher.CELL_COLUMNS): result.append(cell*TerrainContourMesher.CELL_COLUMNS+Vector2i(x,y))
	return result

## A pit of (2 * PIT_HALF)^2 columns PIT_STEPS below the ground in a cell's
## middle; returns its columns.
func _dig_pit(edits: TerrainEdits, cell: Vector2i) -> Array:
	var centre := cell*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)
	var changed := []
	for dy in range(-PIT_HALF,PIT_HALF):
		for dx in range(-PIT_HALF,PIT_HALF):
			var column := centre+Vector2i(dx,dy)
			edits.set_column(column,Vector3i(natural.column(column).x-PIT_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
			changed.append(column)
	return changed

## A stream cell's columns raised FILL_STEPS above the highest ground round
## it, as an edit plan {column: height}; _fill_bed applies it and returns
## its columns.
func _fill_plan(cell: Vector2i) -> Dictionary:
	var bank := TerracedWorldGenerator.ANY_LEVEL
	for dy in range(-1,2):
		for dx in range(-1,2): bank = maxi(bank,field.level(cell.x+dx,cell.y+dy))
	var plan := {}
	for column: Vector2i in _cell_columns(cell): plan[column] = bank+FILL_STEPS
	return plan

func _fill_bed(edits: TerrainEdits, cell: Vector2i) -> Array:
	var plan := _fill_plan(cell)
	for column: Vector2i in plan: edits.set_column(column,Vector3i(int(plan[column]),TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	return plan.keys()

## A trench two columns wide from a stream cell to a lower one, as an edit
## plan {column: height}: its floor falls from a step below the first bed to
## the second bed and never rises (it cuts only; ground already lower stays).
func _trench_plan(from: Vector2i, to: Vector2i) -> Dictionary:
	var a := from*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)
	var b := to*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)
	var high := field.level(from.x,from.y)-1
	var low := field.level(to.x,to.y)
	var count := maxi(absi(b.x-a.x),absi(b.y-a.y))
	var plan := {}
	var floor := high
	for i in range(count+1):
		var t := float(i)/float(maxi(count,1))
		var middle := Vector2i(roundi(lerpf(a.x,b.x,t)),roundi(lerpf(a.y,b.y,t)))
		floor = mini(floor,roundi(lerpf(high,low,t)))
		for column: Vector2i in [middle,middle+Vector2i(1,0),middle+Vector2i(0,1),middle+Vector2i(1,1)]:
			if natural.column(column).x>floor: plan[column] = mini(int(plan.get(column,floor)),floor)
	return plan

## The nearest water stream whose first TRACE_CELLS cells lie on dry ground.
func _trace() -> Array:
	var home := _home_region()
	for ring in range(REGIONS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var cells := generator.stream_network().trace(generator,home+Vector2i(dx,dy))
				if cells.size()<TRACE_CELLS: continue
				var dry := true
				for k in range(TRACE_CELLS):
					if field.holds_lake(cells[k].x,cells[k].y): dry = false
				if dry: return cells
	return []

func _home_region() -> Vector2i:
	return Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()/TerrainStreams.REGION_CELLS),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()/TerrainStreams.REGION_CELLS))

## Pairs of water streams near the spawn that come close: [{from (trace
## record), at (its cell index), into (the other record), to (its cell
## index)}, ...], the first stream at least JOIN_DROP steps above the second
## there, in a fixed order.
func _pairs() -> Array:
	var records := {}
	var home := _home_region()*TerrainStreams.REGION_CELLS
	for dy in range(-REGIONS,REGIONS+1):
		for dx in range(-REGIONS,REGIONS+1):
			for record: Dictionary in generator.stream_network().traces_around(generator,home+Vector2i(dx,dy)*TerrainStreams.REGION_CELLS):
				if not bool(record.lava): records[record.key] = record
	var keys := records.keys()
	keys.sort()
	# cell -> [key, index] of the streams' middle cells on dry ground.
	var index := {}
	for key: String in keys:
		var cells: Array = records[key].cells
		for k in range(JOIN_BLOCK+JOIN_MARGIN,cells.size()-JOIN_MARGIN):
			var cell: Vector2i = cells[k]
			if int(field.stream_info(cell.x,cell.y).get("count",0))==1 and not field.holds_lake(cell.x,cell.y): index[cell] = [key,k]
	var result := []
	for key: String in keys:
		var cells: Array = records[key].cells
		for k in range(JOIN_MARGIN,cells.size()-JOIN_MARGIN):
			var cell: Vector2i = cells[k]
			if field.holds_lake(cell.x,cell.y): continue
			for dy in range(-JOIN_CELLS,JOIN_CELLS+1):
				for dx in range(-JOIN_CELLS,JOIN_CELLS+1):
					var other: Variant = index.get(cell+Vector2i(dx,dy))
					if other==null or other[0]==key or maxi(absi(dx),absi(dy))<2: continue
					if field.level(cell.x,cell.y)-field.level(cell.x+dx,cell.y+dy)<JOIN_DROP: continue
					result.append({"from":records[key],"at":k,"into":records[other[0]],"to":int(other[1])})
	return result

## The nearest natural lake column with dry, level ground inland:
## {column (the first column inland), inland (unit column step), level}.
func _shore() -> Variant:
	var centre := Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()))
	for ring in range(1,SHORE_SEARCH):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				if not field.lake_ground(at.x,at.y): continue
				for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
					var land := at+dir
					if field.is_water(land.x,land.y) or field.is_water(land.x+dir.x*3,land.y+dir.y*3) or not field.stream_info(land.x,land.y).is_empty(): continue
					# The lake's edge column toward the land, then inland.
					var column := at*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)
					var level := natural.column(column).y
					if level==TerrainEdits.NO_WATER: continue
					while natural.column(column).y!=TerrainEdits.NO_WATER: column += dir
					return {"column":column,"inland":dir,"level":level}
	return null
