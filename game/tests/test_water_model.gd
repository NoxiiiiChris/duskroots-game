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
##   * a solid piece on the bed turns the water like filled ground; which
##     pieces do (user 2026-10-02): plates on the ground and wall-like
##     pieces, not fences, chests or a plate with a gap beneath;
##   * a trench dug from a lake below its level fills to the lake's level,
##     and keeps its water when the ground beside it is edited later;
##   * a stream led into another's bed joins it, and brings that stream back
##     where its own water was cut off further up;
##   * every open way: a side channel at bed level that leads downhill
##     carries an arm of its own and the stream keeps its bed; a pit dug
##     beside the bed, joined to it, fills, one with a bank left between
##     stays dry; a level dead-end channel fills from wall to wall;
##   * lava follows the same rules: a pit dug into a lava stream's bed fills
##     with lava and the stream comes back below it;
##   * lava led into water ends on it: no column holds both liquids, the
##     meeting points are noted (crust and steam), undoing brings both back;
##   * the fill animation's record: a pit's fresh pool rises as one surface
##     (WaterFill.plan), a load fills nothing;
##   * water never climbs, and a course stays within its reach;
##   * edits saved and loaded give the same water (it is recomputed);
##   * round brook steps: where a higher bed bows into the next cell, the
##     ground there lies on the higher bed (a body on it is in the brook).

const SEED := "1"
## The pits lie PIT_CELLS apart from the stream's cell FIRST_PIT on (the
## stream: WaterScenes.trace).
const FIRST_PIT := 4
const PIT_CELLS := 6
## A lake gate trench: its length inland (columns) and floor below the
## lake's level (steps); the later edit beside it: this many columns to its
## side, at its inland end.
const GATE_COLUMNS := 8
const GATE_STEPS := 4
const GATE_SIDE := 3
## A fence of solid pieces: the ring of cells this far (Chebyshev) round the
## stream's spring.
const FENCE_CELLS := 3
## At most JOIN_TRIES pairs of streams are tried for a join.
const JOIN_TRIES := 24
## A pit beside the bed this many columns from the cell's middle leaves a
## bank's column between itself and the bed (WaterScenes.PIT_JOINED: none).
const PIT_APART := 6
## The pieces of the dam check stand this many columns apart.
const DAM_SPACING := 4
## Edits beside water with no way to it (W2): the banks edited beside a
## stream's and beside ponds' water, and the pond cells searched for them.
const APART_BANKS := 4
const APART_PONDS := 24
const TRACE_CELLS := WaterScenes.TRACE_CELLS
const REVISION := WaterScenes.REVISION

var checks := 0
var failures := 0
var scenes: WaterScenes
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
	scenes = WaterScenes.create(SEED)
	natural = scenes.natural
	field = scenes.field
	var trace := scenes.trace()
	check(not trace.is_empty(),"Seed %s: a stream near the spawn to edit" % SEED)
	if not trace.is_empty():
		_pit(trace)
		_order(trace)
		_undo(trace)
		_piece(trace,_dam(trace))
		_fence(trace)
		_save_load(trace)
		_ways(trace)
		_apart(trace)
		_brook_steps(trace)
	_gate()
	_join()
	_lava()
	_meet()
	_dams()
	print("WATER MODEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A pit dug into the bed fills (pool columns there) and the stream comes
## back below it: the trace's cells from two below the pit on that the pit
## does not lie beside stay wet.
func _pit(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var cell: Vector2i = trace[FIRST_PIT]
	var changed := WaterScenes.apply(edits,scenes.pit_plan(cell))
	water.update(changed)
	# The pool stands where the pit's floor lies below its surface (a column
	# dug from a bank's foot may end level with it: its dry shore).
	var plan := scenes.pit_plan(cell)
	var pools := 0
	var surface := TerracedWorldGenerator.ANY_LEVEL
	for column: Vector2i in changed:
		var value: Variant = water.at(column)
		if value==null or not (value as Vector4i).z&TerrainWater.FLAG_POOL: continue
		pools += 1
		surface = maxi(surface,(value as Vector4i).x)
	var below := 0
	for column: Vector2i in changed:
		if int(plan[column])<surface: below += 1
	check(pools==below and pools*2>changed.size(),"A pit dug into a stream's bed fills (%d of %d columns below its surface, %d in all)" % [pools,below,changed.size()])
	# The cells the edit lies beside carry the course's water on their columns.
	var dry_below := 0
	for k in range(FIRST_PIT+2,TRACE_CELLS):
		if water.dry.has(trace[k]) and not water.touched_trace(trace[k]): dry_below += 1
	check(dry_below==0,"The stream comes back to its bed below the pit (%d cells dry)" % dry_below)
	check(_ended(water,TerrainWaterCourse.END_REJOIN),"The pit's course ends by coming back to its bed (%s)" % str(water.ends().values()))
	# The fill animation: the pit's pool was dry before and rises as one
	# surface; a load (the same edits solved fresh) fills nothing.
	var fill := WaterFill.plan(water)
	var rises := {}
	for column: Vector2i in changed: rises[(fill.get(column,Vector2(-1.0,-1.0)) as Vector2).y] = true
	check(rises.size()==1 and float(rises.keys()[0])>0.0,"The pit's fresh pool rises as one surface (rises %s m)" % str(rises.keys()))
	var loaded := scenes.water(edits)
	loaded.solve_all()
	check(WaterFill.plan(loaded).is_empty(),"A load fills nothing (%d columns planned)" % WaterFill.plan(loaded).size())
	_never_climbs(water,"pit")
	_fresh(water,edits,"pit")

## The same two pits in either order give the same water.
func _order(trace: Array) -> void:
	var states := []
	for reverse: bool in [false,true]:
		var edits := TerrainEdits.new()
		var water := scenes.water(edits)
		var cells := [trace[FIRST_PIT],trace[FIRST_PIT+PIT_CELLS]]
		if reverse: cells.reverse()
		for cell: Vector2i in cells: water.update(WaterScenes.apply(edits,scenes.pit_plan(cell)))
		states.append([water.columns,water.dry])
		_fresh(water,edits,"two pits (reversed: %s)" % reverse)
	check(states[0][0]==states[1][0] and states[0][1]==states[1][1],"The same edits give the same water in either order")

## Undoing the pits (the columns back to natural ground) brings every
## stream back: no course, no dry cell.
func _undo(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var changed := WaterScenes.apply(edits,scenes.pit_plan(trace[FIRST_PIT]))
	water.update(changed)
	check(not water.columns.is_empty(),"The pit gives the water model something to hold")
	for column: Vector2i in changed: edits.restore(column,[false,Vector3i.ZERO,PackedByteArray()],REVISION+1)
	water.update(changed)
	check(water.columns.is_empty() and water.dry.is_empty(),"Undoing the edits restores the streams (%d columns, %d dry cells left)" % [water.columns.size(),water.dry.size()])
	check(not WaterFill.drained(water).is_empty(),"The undone pit's pool drains away (WaterFill.drained)")

## No damming: a bed filled a step above its banks makes no pool; the
## water takes the next way round and comes back to its bed, or ends before
## the fill in a puddle; the filled cells hold no stream. Returns the state
## [columns, dry].
func _dam(trace: Array) -> Array:
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var changed := []
	for k in range(FIRST_PIT,FIRST_PIT+2): changed.append_array(WaterScenes.apply(edits,scenes.fill_plan(trace[k])))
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
	var water := scenes.water(edits)
	var solid := {}
	water.blocked = func(column: Vector2i, _ground: int) -> bool: return solid.has(column)
	water.blockers = func() -> Array: return solid.keys()
	for k in range(FIRST_PIT,FIRST_PIT+2):
		for column: Vector2i in WaterScenes.cell_columns(trace[k]): solid[column] = true
	water.update(solid.keys())
	check(water.columns==filled[0] and water.dry==filled[1],"A solid piece on the bed turns the water like filled ground (%d / %d columns, %d / %d dry cells)" % [water.columns.size(),(filled[0] as Dictionary).size(),water.dry.size(),(filled[1] as Dictionary).size()])
	_fresh(water,edits,"piece",water.blocked,water.blockers)
	var freed := solid.keys()
	solid.clear()
	water.update(freed)
	check(water.columns.is_empty() and water.dry.is_empty(),"Taking the piece away brings the stream back (%d columns, %d dry cells left)" % [water.columns.size(),water.dry.size()])

## Which pieces hold water back (user 2026-10-02; StructureLayer
## blocks_ground and dam_columns, the hooks GeneratedWorld gives the water
## model): the wall-like pieces and a plate on the ground; a fence, a chest
## and a plate with a gap beneath let it through.
func _dams() -> void:
	var layer := StructureLayer.new()
	var ground := 0
	var kinds := {"window":true,"door":true,"stairs":true,"core":true,"fence":false,"chest":false}
	var wrong := []
	var index := 0
	for kind: String in kinds:
		var column := Vector2i(index*DAM_SPACING,0)
		layer.put_piece({"id":kind,"kind":kind,"column":column,"rot":0,"level":ground,"owner":"","data":{"rise":2}},REVISION)
		if layer.blocks_ground(column,ground)!=bool(kinds[kind]) or layer.dam_columns().has(column)!=bool(kinds[kind]): wrong.append(kind)
		index += 1
	check(wrong.is_empty(),"Walls, doors, windows, stairs and the home core hold water back, fences and chests do not (wrong: %s)" % str(wrong))
	var on_ground := Vector2i(0,DAM_SPACING)
	var raised := Vector2i(DAM_SPACING,DAM_SPACING)
	layer.put_plate(on_ground,ground,StructureLayer.make_plate(1,1,0),REVISION)
	layer.put_plate(raised,ground+TerrainWater.BLOCK_STEPS,StructureLayer.make_plate(1,1,0),REVISION)
	check(layer.blocks_ground(on_ground,ground) and not layer.blocks_ground(raised,ground),"A plate on the ground holds water back, one with a gap beneath lets it pass")

## A stream fenced in by solid pieces (a closed ring of cells round its
## spring) has no way on: it ends in a puddle, makes no pool, and its bed
## outside the fence runs dry, the cells of its basins with it.
func _fence(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var solid := {}
	water.blocked = func(column: Vector2i, _ground: int) -> bool: return solid.has(column)
	water.blockers = func() -> Array: return solid.keys()
	var centre: Vector2i = trace[0]
	for dy in range(-FENCE_CELLS,FENCE_CELLS+1):
		for dx in range(-FENCE_CELLS,FENCE_CELLS+1):
			if maxi(absi(dx),absi(dy))!=FENCE_CELLS: continue
			for column: Vector2i in WaterScenes.cell_columns(centre+Vector2i(dx,dy)): solid[column] = true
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
	var water := scenes.water(edits)
	for cell: Vector2i in [trace[FIRST_PIT],trace[FIRST_PIT+PIT_CELLS]]: water.update(WaterScenes.apply(edits,scenes.pit_plan(cell)))
	var loaded := TerrainEdits.new()
	for owner: Vector2i in edits.chunks:
		var region := TerrainEdits.region_of(owner)
		var owned := {}
		for other: Vector2i in edits.chunks:
			if TerrainEdits.region_of(other)==region: owned[other] = edits.chunks[other]
		var decoded := TerrainEdits.decode(TerrainEdits.encode(region,owned))
		for chunk: Vector2i in decoded.chunks: loaded.chunks[chunk] = decoded.chunks[chunk]
	var again := scenes.water(loaded)
	again.solve_all()
	check(again.columns==water.columns and again.dry==water.dry,"Saved and loaded edits give the same water")

## Every open way (user 2026-10-02), at a stream cell with open banks: a
## side channel at bed level with a pit at its end carries an arm (the
## channel wet, the pit full, the stream still in its bed below); a level
## dead-end channel fills from wall to wall; a pit beside the bed that
## reaches it fills; a pit with a bank's columns left between stays dry.
func _ways(trace: Array) -> void:
	var at := WaterScenes.WAYS_AT
	var cell: Vector2i = trace[at]
	var dir := scenes.open_side(cell)
	check(dir!=Vector2i.ZERO,"A stream cell with open ground beside it for the side channel")
	if dir==Vector2i.ZERO: return
	var channel := scenes.channel_plan(cell,dir)
	var pit := scenes.channel_pit_plan(cell,dir)
	var joined := scenes.joined_plan(cell,dir)
	var cases := [
		{"name":"side channel with a pit","plan":scenes.arm_plan(cell,dir),"wet":channel.keys(),"pool":pit.keys(),"end":TerrainWaterCourse.END_FULL},
		{"name":"level dead-end channel","plan":channel,"wet":channel.keys(),"pool":[],"end":""},
		{"name":"pit joined to the bed","plan":joined,"wet":[],"pool":joined.keys(),"end":TerrainWaterCourse.END_FULL},
	]
	for case: Dictionary in cases:
		var solved := _solved([case.plan])
		var water: TerrainWater = solved.water
		var wet := 0
		for column: Vector2i in case.wet:
			if water.at(column)!=null: wet += 1
		var pools := 0
		for column: Vector2i in case.pool:
			var value: Variant = water.at(column)
			if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL: pools += 1
		check(wet==(case.wet as Array).size() and pools==(case.pool as Array).size(),"%s: the water takes the way (%d of %d columns wet, %d of %d under a pool)" % [case.name,wet,(case.wet as Array).size(),pools,(case.pool as Array).size()])
		var dry_below := 0
		for k in range(at+2,trace.size()):
			if water.dry.has(trace[k]): dry_below += 1
		check(dry_below==0,"%s: the stream keeps its bed below (%d cells dry)" % [case.name,dry_below])
		if str(case.end)!="": check(_ended(water,case.end),"%s: the arm ends %s (%s)" % [case.name,case.end,str(water.ends().values())])
		_never_climbs(water,case.name)
		_fresh(water,solved.edits,case.name)
	var apart := _solved([scenes.pit_plan(cell,dir*PIT_APART)])
	check((apart.water as TerrainWater).columns.is_empty() and (apart.water as TerrainWater).dry.is_empty(),"A pit with a bank left between it and the bed stays dry (%d columns wet)" % (apart.water as TerrainWater).columns.size())

## Water reacts only to what reaches it (W2, user 2026-10-23: a pit beside
## water with no connection changed it, a stream took another way after an
## edit that did not reach it). Beside a stream's and ponds' water
## (WaterScenes.banks): the bank raised, dug a step, under a solid piece, a
## pit right beside the water whose floor stays above it, and a deep pit
## with a bank row left between leave the water as generated (no course, no
## dry cell); so does a pit with the dry shore left between it and a lake.
func _apart(trace: Array) -> void:
	for kind: String in ["stream","pond"]:
		var cells: Array = trace.slice(1,TRACE_CELLS) if kind=="stream" else scenes.ponds(APART_PONDS)
		var banks := scenes.banks(cells).slice(0,APART_BANKS)
		check(banks.size()==APART_BANKS,"%s: %d banks beside its water to edit (%d found)" % [kind,APART_BANKS,banks.size()])
		var wrong := []
		var pits := 0
		var solid := {}
		for bank: Dictionary in banks:
			var column: Vector2i = bank.column
			var ground := natural.column(column).x
			var plans := {"raised":{column:ground+WaterScenes.FILL_STEPS},"dug a step":{column:ground-1},
				"shallow pit":scenes.bank_pit(bank,1,int(bank.bed)+1),"pit apart":scenes.bank_pit(bank,2,int(bank.bed)-WaterScenes.PIT_STEPS)}
			for name: String in plans:
				if (plans[name] as Dictionary).is_empty(): continue
				if name.contains("pit"): pits += 1
				var water: TerrainWater = _solved([plans[name]]).water
				if not water.columns.is_empty() or not water.dry.is_empty(): wrong.append("%s at %s" % [name,column])
			solid[column] = true
		var edits := TerrainEdits.new()
		var water := scenes.water(edits)
		water.blocked = func(column: Vector2i, _ground: int) -> bool: return solid.has(column)
		water.blockers = func() -> Array: return solid.keys()
		water.update(solid.keys())
		if not water.columns.is_empty() or not water.dry.is_empty(): wrong.append("pieces")
		check(pits>=APART_BANKS,"%s: pits beside its water to dig (%d)" % [kind,pits])
		check(wrong.is_empty(),"%s: edits beside its water with no way to it leave it as generated (changed by %s)" % [kind,str(wrong)])
	var shore: Variant = scenes.shore()
	if shore==null: return
	var step: Vector2i = shore.inland
	var across := Vector2i(absi(step.y),absi(step.x))
	# The pit's columns with no lake water beside them (the shore bends).
	var plan := {}
	var plain := scenes.water(TerrainEdits.new())
	for i in range(1,GATE_COLUMNS):
		for k in range(2):
			var column: Vector2i = (shore.column as Vector2i)+step*i+across*k
			if not TerrainWaterGates.beside_lake(plain,column): plan[column] = int(shore.level)-GATE_STEPS
	var lake: TerrainWater = _solved([plan]).water
	check(plan.size()>GATE_COLUMNS and natural.column(shore.column).x>=int(shore.level) and lake.columns.is_empty() and lake.dry.is_empty(),"A pit with the dry shore left between it and a lake stays dry (%d of %d columns wet)" % [lake.columns.size(),plan.size()])

## A trench dug from a lake's shore inland below its level fills to it, and
## keeps its water when the ground beside its inland end is dug later.
func _gate() -> void:
	var shore: Variant = scenes.shore()
	check(shore!=null,"A lake shore near the spawn to dig from")
	if shore==null: return
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var start: Vector2i = shore.column
	var step: Vector2i = shore.inland
	var level: int = shore.level
	var changed := WaterScenes.apply(edits,WaterScenes.gate_plan(shore,GATE_COLUMNS,GATE_STEPS))
	water.update(changed)
	check(_filled(water,changed,level)==changed.size(),"A trench dug from a lake fills to the lake's level (%d of %d columns)" % [_filled(water,changed,level),changed.size()])
	check(_ended(water,TerrainWaterCourse.END_LAKE),"The trench's water stands at its lake's level (%s)" % str(water.ends().values()))
	# A later edit beside the trench's inland end, away from the lake.
	var beside := start+step*(GATE_COLUMNS-1)+Vector2i(step.y,step.x)*GATE_SIDE
	edits.set_column(beside,Vector3i(natural.column(beside).x+WaterScenes.FILL_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION+1)
	water.update([beside])
	check(_filled(water,changed,level)==changed.size(),"The trench keeps its water when the ground beside it is edited (%d of %d columns)" % [_filled(water,changed,level),changed.size()])
	_fresh(water,edits,"lake trench")

## A stream led by a trench into another stream's bed joins it; when that
## stream is cut off further up, its bed runs dry down to the join and
## carries water again from there, whichever edit comes first.
func _join() -> void:
	var found := false
	var tries := 0
	for pair: Dictionary in scenes.pairs():
		if tries>=JOIN_TRIES: break
		var into: Array = pair.into.cells
		var trench := scenes.trench_plan(pair.from.cells[pair.at],into[pair.to])
		var block := {}
		for k in range(pair.to-WaterScenes.JOIN_BLOCK,pair.to-WaterScenes.JOIN_BLOCK+2): block.merge(scenes.fill_plan(into[k]))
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
		for k in range(pair.to-WaterScenes.JOIN_BLOCK+2,pair.to): dry_above = dry_above or forward.water.dry.has(into[k])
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
	var water := scenes.water(edits)
	for plan: Dictionary in plans: water.update(WaterScenes.apply(edits,plan))
	return {"water":water,"edits":edits}

## Lava follows the water's rules: a pit dug into a lava stream's bed fills
## with lava and the stream comes back to its bed below it.
func _lava() -> void:
	var trace := scenes.trace(true)
	check(not trace.is_empty(),"Seed %s: a lava stream near the spawn to edit" % SEED)
	if trace.is_empty(): return
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var at := trace.size()/2
	var changed := WaterScenes.apply(edits,scenes.pit_plan(trace[at]))
	water.update(changed)
	var pools := 0
	for column: Vector2i in changed:
		var value: Variant = water.at(column)
		if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL and (value as Vector4i).z&TerrainWater.FLAG_LAVA: pools += 1
	check(pools==changed.size(),"A pit dug into a lava stream's bed fills with lava (%d of %d columns)" % [pools,changed.size()])
	var dry_below := 0
	for k in range(at+2,trace.size()):
		if water.dry.has(trace[k]) and not water.touched_trace(trace[k]): dry_below += 1
	check(dry_below==0,"The lava stream comes back to its bed below the pit (%d cells dry, courses end %s)" % [dry_below,str(water.ends().values())])
	_never_climbs(water,"lava pit")
	_fresh(water,edits,"lava pit")

## Lava led into water (WaterScenes.lava_meet) ends on it: where both come
## to the same ground the water takes it (no column is both liquids'), the
## meeting points are noted, and the trench undone leaves no meeting point.
func _meet() -> void:
	var meet: Variant = scenes.lava_meet()
	check(meet!=null,"Seed %s: a lava stream near water to lead into it" % SEED)
	if meet==null: return
	var edits := TerrainEdits.new()
	var water := scenes.water(edits)
	var changed := WaterScenes.apply(edits,scenes.meet_plan(meet))
	water.update(changed)
	check(_ended(water,TerrainWaterCourse.END_MEET) and not water.meets.is_empty(),"Lava led into water meets it (%d meeting points, courses end %s)" % [water.meets.size(),str(water.ends().values())])
	check(water.contested().is_empty(),"No column holds both liquids (%d do)" % water.contested().size())
	_never_climbs(water,"lava meet")
	_fresh(water,edits,"lava meet")
	for column: Vector2i in changed: edits.restore(column,[false,Vector3i.ZERO,PackedByteArray()],REVISION+1)
	water.update(changed)
	check(water.columns.is_empty() and water.dry.is_empty() and water.meets.is_empty(),"The trench undone brings both streams back (%d columns, %d dry cells, %d meeting points)" % [water.columns.size(),water.dry.size(),water.meets.size()])

## A water's state reached step by step equals the one solved fresh from
## its edits (and pieces).
func _fresh(water: TerrainWater, edits: TerrainEdits, name: String, blocked: Variant = null, blockers: Variant = null) -> void:
	var again := scenes.water(edits)
	if blocked!=null: again.blocked = blocked
	if blockers!=null: again.blockers = blockers
	again.solve_all()
	check(again.columns==water.columns and again.dry==water.dry and again.meets==water.meets,"%s: the state equals the one solved fresh (%d / %d columns, %d / %d dry cells, %d / %d meeting points)" % [name,water.columns.size(),again.columns.size(),water.dry.size(),again.dry.size(),water.meets.size(),again.meets.size()])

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

## Round brook steps (2026-10-07): where a higher bed bows downstream into
## the next cell, TerrainNaturalField.bed_cell names the higher cell for the
## ground there, so WorldGait reads that bed's surface and a body standing
## on the tongue counts as in the brook; a lower bed never owns ground in a
## higher stream cell.
func _brook_steps(trace: Array) -> void:
	var step := TerrainContourMesher.CELL/float(TerrainContourMesher.FINE)
	var tongues := 0
	var wrong := 0
	for k in range(TRACE_CELLS):
		var home: Vector2i = trace[k]
		var own := int(field.cell(home.x,home.y).level)
		for j in range(TerrainContourMesher.FINE):
			for i in range(TerrainContourMesher.FINE):
				var point := Vector2(home*TerrainContourMesher.FINE+Vector2i(i,j))*step
				var owner := natural.bed_cell(point)
				if owner==TerrainNaturalField.NO_BED or owner==home: continue
				var level := int(field.cell(owner.x,owner.y).level)
				if level>own: tongues += 1
				elif level<own: wrong += 1
	check(tongues>0 and wrong==0,"Round brook steps: a higher bed's tongue in the next cell is read as that bed (%d samples), never a lower one (%d)" % [tongues,wrong])
