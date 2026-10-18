class_name TerrainWater
extends RefCounted
## The water of edited terrain (A4.8 part 1, user 2026-09-30, alpha-plan
## "Water behaviour when editing"): a deterministic settled state computed
## from the current terrain (the natural ground, the players' edit columns
## and the solid building pieces), never stored. The server and every client
## compute the same from the same world, and undoing an edit brings the old
## course back.
##   * Digging diverts streams: a generator stream (a TerrainStreams trace)
##     whose cells an edit comes near is followed on the 0.5 m columns from
##     its last untouched cell (TerrainWaterCourse); below the diversion its
##     old bed dries, unless the course comes back to it or another source's
##     water joins it there (it then runs on as generated).
##   * Dug pits fill from a stream or a fall up to their rim (the lowest
##     column round them), then the water flows on from there; a pit never
##     fills higher than the ground its water came over (it stands level
##     with that and the water takes its other ways).
##   * Channels dug from a lake carry its water: a lake is an unlimited source
##     at its level (it never drops); a pit joined to it fills to its level, a
##     channel down to lower ground carries a stream (a lake gate). The
##     ground level with the lake stays its dry shore.
##   * No damming: filled ground turns the water to the next lowest way;
##     where there is none the course ends in a puddle, as the generator's
##     streams end in a hollow.
##   * Walls and plates count as high ground (`blocked`; doors, windows,
##     stairs and the home core with them); fences and furniture stand in
##     the water (user 2026-10-02).
##   * Lava follows the same rules (user 2026-09-30: "wie Wasser, überall");
##     a liquid ends where it meets the other still flowing, and where both
##     come to the same ground the water takes it and the lava ends on it
##     (`meets`: it cools to a crust there, steam rises).
## Every source (a diverted trace, a lake gate) is solved from the terrain
## alone; what one source's result depends on of another's is followed until
## nothing changes (_resolve): a trace comes back where another source joins
## its dried bed, a course crosses the other liquid's bed only where that
## has dried, and lava ends on the columns another source's water holds.
## Water runs downhill, so these dependencies never circle and the state is
## the same whatever the order of the edits, and the same after a reload
## (solve_all).
## Tunnels (A4.8 underground water): the courses walk places
## (TerrainWaterPlaces), a column's open top and its hollows; a hollow fills
## as a dug pit does, a lake beside a hollow's mouth is a gate, and water
## that reaches a lower mouth runs out on the land. The open tops' water is
## `columns` as before, the hollows' is `below`.
## Main-thread owned (TerrainNaturalField); pure data, headless.

## A trace cell counts as touched when a changed column lies within this
## many columns of it.
const NEAR := 1
const CELL_COLUMNS := TerrainContourMesher.CELL_COLUMNS
## A column's water, Vector4i(level, ground, flags, distance): flowing water
## rides its ground (level = ground), a pool stands at its surface; distance
## counts the columns from the course's source (the fill animation's order).
## flags: FLAG_POOL, FLAG_LAVA and the flow direction index << DIR_SHIFT
## (0 still, 1..DIRECTIONS the directions from +x round to +z; DIR_MASK
## holds it).
const FLAG_POOL := 1
const FLAG_LAVA := 2
const DIR_SHIFT := 2
const DIRECTIONS := 8
const DIR_MASK := 15
## A flow shorter than this (squared) has no direction.
const STILL := 0.0001
const DIRS4 := StructureLayer.DIRS
const NONE := Vector2i(2147483647,2147483647)
const HIGH := 2147483647
## The window's key of the tunnels' liquid (`window`).
const BELOW := "below"
## Source keys of lake gates (TerrainStreams keys the traces).
const GATE_PREFIX := "g"
## A plate or a wall-like piece within this many steps above a column's
## ground holds the water back (StructureLayer.blocks_ground, the `blocked`
## hook).
const BLOCK_STEPS := 1
## A source is solved at most this often in one update (its dependencies run
## downhill; more would mean a tie on a flat).
const RESOLVE_ROUNDS := 4

var generator: TerracedWorldGenerator
var natural: TerrainNaturalField
var edits: TerrainEdits
## The tunnels (the edit authority's; null: none).
var hollows: TerrainHollows
## (column: Vector2i, ground: int) -> bool: a wall or plate stands on the
## column's ground (StructureLayer.blocks_ground); () -> Array of the columns
## that may hold one (every source near them is solved at a load).
var blocked := func(_column: Vector2i, _ground: int) -> bool: return false
var blockers := func() -> Array: return []
## The composed state: column -> Vector4i (see above), and the generator
## stream cells whose water is gone (cell -> true; basin cells beside a dried
## stream included).
var columns := {}
var dry := {}
## The liquid in tunnels: hollow place (Vector3i column x, column z, the
## span's floor; TerrainWaterPlaces) -> Vector4i as in `columns`. A pool's
## level may lie above the hollow's ceiling: the hollow is full.
var below := {}
## Where the two liquids meet: the columns of the other liquid a course
## ended on (TerrainWaterCourse END_MEET, column -> true); the lava there
## cools to a crust and steam rises (presentation, at meet_level).
var meets := {}
## What the last update changed (the fill animation, WaterFill): column ->
## its water before (Vector4i, null: none), cell -> whether it was dry
## before. Empty after a load (solve_all): nothing fills then.
var before := {}
var dry_before := {}
## The same for the tunnels' places: place -> its liquid before (null: none).
var below_before := {}
## How many of `columns` hold lava (the cover's ash layer asks before it
## looks round a point, WorldGround.lava_near).
var lava_columns := 0
## The generator's field of the current solve (TerrainWaterCourse reads it).
var field: TerracedWorldGenerator.Field
## source key -> {columns, dry (its trace's cells), cells (the 2 m cells its
## course read), joins (stream cells its water joins), meets (columns of the
## other liquid it ended on), ends (the ways its courses
## ended, each kind once), lava, and its definition: trace (the
## TerrainStreams record) or gate ({columns, level})}.
var _sources := {}
## Indexes, each -> {source key: true}: 2 m cell read, column held, trace
## cell dried, stream cell joined, meeting column, cell of a source's trace.
var _by_cell := {}
var _holders := {}
var _dry_marks := {}
var _join_marks := {}
var _meet_marks := {}
var _trace_cells := {}
## cell -> whether it was dry before the source being resolved changed it.
var _dry_was := {}

static func create(source: TerracedWorldGenerator, natural_field: TerrainNaturalField, terrain_edits: TerrainEdits) -> TerrainWater:
	if source==null or natural_field==null or terrain_edits==null: return null
	var result := TerrainWater.new()
	result.generator = source
	result.natural = natural_field
	result.edits = terrain_edits
	result.field = TerracedWorldGenerator.Field.new(source)
	return result

## Solves every source near the stored edits and solid pieces (a world load
## or reload).
func solve_all() -> Array[Vector2i]:
	for key: String in _sources.keys(): _drop(key)
	var changed: Array = blockers.call()
	for owner: Vector2i in edits.chunks:
		for local: Vector2i in edits.chunks[owner].columns: changed.append(owner*TerrainEdits.CHUNK_COLUMNS+local)
	if hollows!=null:
		for owner: Vector2i in hollows.chunks:
			for local: Vector2i in hollows.chunks[owner].columns: changed.append(owner*TerrainEdits.CHUNK_COLUMNS+local)
	var result := update(changed)
	before.clear()
	dry_before.clear()
	below_before.clear()
	return result

## Re-solves the sources a change of `changed` columns (edits, pieces) can
## reach. Returns the columns whose water may have changed (every column of
## the sources solved before and after, and one column of every generator
## stream cell that dried or came back), for the re-mesh.
func update(changed: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	before.clear()
	dry_before.clear()
	below_before.clear()
	if changed.is_empty(): return result
	field = TerracedWorldGenerator.Field.new(generator)
	var cells := {}
	var regions := {}
	for column: Vector2i in changed:
		var home := cell_of(column)
		for dy in range(-1,2):
			for dx in range(-1,2):
				var cell := home+Vector2i(dx,dy)
				cells[cell] = true
				regions[TerrainStreams.region_of(cell)] = cell
	# Sources whose course read these cells, traces passing them, lake gates.
	var queue := {}
	var seeds := changed.duplicate()
	for cell: Vector2i in cells:
		for key: String in _by_cell.get(cell,{}):
			var source: Dictionary = _sources[key]
			queue[key] = _definition(source)
			# A gate is found again from its places: the change may have
			# joined, split or closed it.
			if source.has("gate"):
				queue[key] = {}
				for place: Vector3i in source.gate.columns: seeds.append(TerrainWaterPlaces.column_of(place))
	# A basin beside the change: its trace too (touched_trace).
	var centres := _basin_centres(cells)
	for region: Vector2i in regions:
		for record: Dictionary in generator.stream_network().traces_around(generator,regions[region]):
			if not queue.has(record.key) and (_passes(record,cells) or _passes(record,centres)): queue[record.key] = {"trace":record}
	var gates := TerrainWaterGates.near(self,seeds)
	for key: String in gates: queue[key] = {"gate":gates[key]}
	for column: Vector2i in _resolve(queue): result.append(column)
	return result

## Solves the queued sources (key -> definition; {}: gone) lowest key first,
## and after each the sources its result reaches: the traces its water joins
## or no longer joins (they come back from there, or dry again), and the
## sources of the other liquid whose course read a cell that dried or filled
## again. Returns the columns to re-mesh (column -> true).
func _resolve(queue: Dictionary) -> Dictionary:
	var touched := {}
	var rounds := {}
	while not queue.is_empty():
		var keys := queue.keys()
		keys.sort()
		var key: String = keys[0]
		var definition: Dictionary = queue[key]
		queue.erase(key)
		rounds[key] = int(rounds.get(key,0))+1
		var old: Dictionary = _sources.get(key,{})
		_dry_was.clear()
		_note(touched,old)
		_drop(key)
		var solved := _solve(definition)
		if not solved.is_empty():
			_add(key,solved)
			_note(touched,solved)
		for cell: Vector2i in _differing(old.get("joins",{}),solved.get("joins",{})):
			for other: String in _trace_cells.get(cell,{}): _enqueue(queue,rounds,other,key)
		# Lava ends on water (TerrainWaterCourse._ends): where this source's
		# water came or went, the lava sources that read the cell follow.
		if not bool(solved.get("lava",old.get("lava",false))):
			for place: Vector3i in _differing(old.get("columns",{}),solved.get("columns",{})):
				for other: String in _by_cell.get(cell_of(TerrainWaterPlaces.column_of(place)),{}):
					if bool(_sources[other].lava): _enqueue(queue,rounds,other,key)
		for cell: Vector2i in _dry_was:
			if bool(_dry_was[cell])==dry.has(cell): continue
			touched[cell*CELL_COLUMNS] = true
			var lava := field.stream_info(cell.x,cell.y).has("lava")
			for other: String in _by_cell.get(cell,{}):
				if bool(_sources[other].lava)!=lava: _enqueue(queue,rounds,other,key)
	return touched

func _enqueue(queue: Dictionary, rounds: Dictionary, key: String, current: String) -> void:
	if key==current or queue.has(key) or not _sources.has(key) or int(rounds.get(key,0))>=RESOLVE_ROUNDS: return
	queue[key] = _definition(_sources[key])

## What a source is solved from again.
static func _definition(source: Dictionary) -> Dictionary:
	return {"gate":source.gate} if source.has("gate") else {"trace":source.trace}

## A source from its definition; empty when it holds and dries nothing.
func _solve(definition: Dictionary) -> Dictionary:
	var solved := {}
	if definition.has("gate"): solved = TerrainWaterGates.source(self,definition.gate)
	elif definition.has("trace"): solved = _trace_source(definition.trace)
	if solved.is_empty() or ((solved.columns as Dictionary).is_empty() and (solved.dry as Dictionary).is_empty()): return {}
	return solved

## The keys held by exactly one of two sets.
static func _differing(a: Dictionary, b: Dictionary) -> Array:
	var result := []
	for key: Variant in a:
		if not b.has(key): result.append(key)
	for key: Variant in b:
		if not a.has(key): result.append(key)
	return result

## Notes the columns of a source's places, its meeting places and one
## column per dry cell in `touched`.
static func _note(touched: Dictionary, solved: Dictionary) -> void:
	if solved.is_empty(): return
	for place: Vector3i in solved.columns: touched[Vector2i(place.x,place.y)] = true
	for place: Vector3i in solved.meets: touched[Vector2i(place.x,place.y)] = true
	for cell: Vector2i in solved.dry: touched[cell*CELL_COLUMNS] = true

## The window of the state around a chunk (chunk columns plus `margin`), a
## fresh dictionary for a worker: {columns: {column: Vector4i}, dry: {cell:
## true}, meets: {column: meet_level}} and, where tunnels hold liquid,
## BELOW: {place: Vector4i}; empty dictionaries without water there.
func window(chunk: Vector2i, margin: int) -> Dictionary:
	var result := {"columns":{},"dry":{},"meets":{}}
	if columns.is_empty() and dry.is_empty() and below.is_empty(): return result
	var low := chunk*TerrainEdits.CHUNK_COLUMNS-Vector2i(margin,margin)
	var high := chunk*TerrainEdits.CHUNK_COLUMNS+Vector2i(TerrainEdits.CHUNK_COLUMNS+margin-1,TerrainEdits.CHUNK_COLUMNS+margin-1)
	for column: Vector2i in columns:
		if column.x>=low.x and column.y>=low.y and column.x<=high.x and column.y<=high.y: result.columns[column] = columns[column]
	var held := {}
	for place: Vector3i in below:
		if place.x>=low.x and place.y>=low.y and place.x<=high.x and place.y<=high.y: held[place] = below[place]
	if not held.is_empty(): result[BELOW] = held
	for column: Vector2i in meets:
		if column.x>=low.x and column.y>=low.y and column.x<=high.x and column.y<=high.y: result.meets[column] = meet_level(column)
	var cell_low := cell_of(low)
	var cell_high := cell_of(high)
	for cell: Vector2i in dry:
		if cell.x>=cell_low.x and cell.y>=cell_low.y and cell.x<=cell_high.x and cell.y<=cell_high.y: result.dry[cell] = true
	return result

## An edit window (TerrainEdits.window) with the pools of a water window
## merged in as flood columns (the mesher draws them as flood water or, for
## lava, as a lava pool: TerrainContourWater): a pool column keeps its edit's
## height, style and layers, a natural one holds only the liquid
## (TerrainEdits.WATER_ONLY). A fresh dictionary when there are pools.
static func merge_pools(window: Dictionary, water: Dictionary) -> Dictionary:
	var flows: Dictionary = water.get("columns",{})
	var result := window
	for column: Vector2i in flows:
		var value: Vector4i = flows[column]
		if value.z&FLAG_POOL==0: continue
		if result==window: result = window.duplicate()
		var edit: Vector3i = result.get(column,Vector3i(value.y,TerrainEdits.WATER_ONLY,TerrainEdits.NO_WATER))
		result[column] = Vector3i(edit.x,edit.y,value.x)
	return result

## The water on a column: Vector4i (see above), or null for none.
func at(column: Vector2i) -> Variant:
	return columns.get(column)

## The liquid in the column's hollow whose floor is `floor`: Vector4i, or
## null for none.
func below_at(column: Vector2i, floor: int) -> Variant:
	return below.get(Vector3i(column.x,column.y,floor)) if not below.is_empty() else null

## How every source's courses ended (source key -> [TerrainWaterCourse.END_*,
## ...], each kind once; tests and review tools).
func ends() -> Dictionary:
	var result := {}
	for key: String in _sources: result[key] = _sources[key].ends
	return result

## The surface (steps) of the liquid on a meeting column as it stands now:
## a lake's level, the model's water, else the ground (a stream's bed).
func meet_level(column: Vector2i) -> int:
	var level := lake_level(column)
	if level!=TerrainEdits.NO_WATER: return level
	var held: Variant = columns.get(column)
	return (held as Vector4i).x if held!=null else height(column)

## The places that sources of both liquids hold (none in a solved state:
## the lava ends on the water). For tests only.
func contested() -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for column: Vector3i in _holders:
		var liquids := {}
		for key: String in _holders[column]: liquids[bool(_sources[key].lava)] = true
		if liquids.size()>1: result.append(column)
	return result

## The flow direction of a packed water value (ZERO: still).
static func direction(value: Vector4i) -> Vector2:
	var index := (value.z>>DIR_SHIFT)&DIR_MASK
	if index==0: return Vector2.ZERO
	return Vector2.from_angle(TAU*float(index-1)/float(DIRECTIONS))

static func direction_index(flow: Vector2) -> int:
	if flow.length_squared()<STILL: return 0
	return posmod(roundi(flow.angle()/(TAU/float(DIRECTIONS))),DIRECTIONS)+1

## The 2 m cell of a column.
static func cell_of(column: Vector2i) -> Vector2i:
	return Vector2i(floori(float(column.x)/CELL_COLUMNS),floori(float(column.y)/CELL_COLUMNS))

## Which of two waters a column keeps: a pool over flowing water, the higher
## pool, the earlier flow.
static func wins(value: Vector4i, old: Vector4i) -> bool:
	var pool := value.z&FLAG_POOL!=0
	var old_pool := old.z&FLAG_POOL!=0
	if pool!=old_pool: return pool
	if pool: return value.x>old.x
	return value.w<old.w

# --- terrain -------------------------------------------------------------------

## The height (steps) a course finds on a column: an edit's, else the
## natural ground at its lowest (TerrainNaturalField.low: where the rounded
## corner of a lower bed reaches into a column whose middle stands on the
## bank, a pit beside it drains there and the course runs on over it); HIGH
## under a solid piece.
func flow_height(column: Vector2i) -> int:
	var ground := edits.column(column).x if edits.has_column(column) else natural.low(column)
	return HIGH if blocked.call(column,ground) else ground

## Current height of a column (steps): an edit's, else the natural ground;
## HIGH under a solid piece.
func height(column: Vector2i) -> int:
	var ground := TerrainEditAuthority.height_of(edits,natural,column)
	return HIGH if blocked.call(column,ground) else ground

## A lake's water level on a column of natural lake water, else NO_WATER.
func lake_level(column: Vector2i) -> int:
	var level := natural.column(column).y
	return level if level!=TerrainEdits.NO_WATER and height(column)<level else TerrainEdits.NO_WATER

## A column dug below its natural ground.
func dug(column: Vector2i) -> bool:
	return edits.has_column(column) and edits.column(column).x<natural.column(column).x

## A cell with a changed column (an edit to another height, or a solid
## piece) within NEAR of its own.
func touched(cell: Vector2i) -> bool:
	var low := cell*CELL_COLUMNS-Vector2i(NEAR,NEAR)
	for y in range(low.y,low.y+CELL_COLUMNS+2*NEAR):
		for x in range(low.x,low.x+CELL_COLUMNS+2*NEAR):
			if _changed(Vector2i(x,y)): return true
	return false

## A trace cell is touched by a change near it or near a basin cell that
## holds its water (TerrainStreams "centres": a pit dug at the rim of a lava
## lake, a pond or a plunge pool lets its liquid out; Codex 2026-10-17). A
## wide stream's side cells (they run "along") are not basins: a change
## beside them touches the stream as before.
func touched_trace(cell: Vector2i) -> bool:
	if touched(cell): return true
	var reach := TerrainStreams.LAVA_LAKE_CELLS
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var other := cell+Vector2i(dx,dy)
			var info := field.stream_info(other.x,other.y)
			if _basin(info) and (info.centres as Array).has(cell) and touched(other): return true
	return false

## The stream cells whose basins lie on `cells` (cell -> true).
func _basin_centres(cells: Dictionary) -> Dictionary:
	var result := {}
	for cell: Vector2i in cells:
		var info := field.stream_info(cell.x,cell.y)
		if not _basin(info): continue
		for centre: Vector2i in info.centres: result[centre] = true
	return result

## Whether a stream cell is a basin's (no trace through it, not a wide
## stream's side cell).
static func _basin(info: Dictionary) -> bool:
	return info.has("centres") and not info.has("along") and TerrainStreams.basin_only(info)

func _changed(column: Vector2i) -> bool:
	var ground := natural.column(column).x
	if edits.has_column(column):
		var own := edits.column(column).x
		if own!=ground: return true
		ground = own
	return blocked.call(column,ground) or TerrainWaterPlaces.mouth(self,column)

## Whether a trace passes one of `cells`.
static func _passes(trace: Dictionary, cells: Dictionary) -> bool:
	for cell: Vector2i in trace.cells:
		if cells.has(cell): return true
	return false

# --- sources -------------------------------------------------------------------

static func _blank(lava: bool) -> Dictionary:
	return {"columns":{},"dry":{},"cells":{},"joins":{},"meets":{},"ends":[],"lava":lava}

## A generator trace with its edits: its untouched stretches keep their
## generated water; from the cell before each touched one a course runs on
## the columns; the bed below dries until the course comes back to it or
## another source's water joins it.
func _trace_source(trace: Dictionary) -> Dictionary:
	var cells: Array = trace.cells
	var key: String = trace.key
	var lava := bool(trace.lava)
	var result := _blank(lava)
	result.trace = trace
	var index := 0
	while index<cells.size():
		if not touched_trace(cells[index]):
			index += 1
			continue
		var start: Vector2i = cells[maxi(index-1,0)]
		var own := {}
		for k in range(index+1,cells.size()):
			if not touched_trace(cells[k]): own[cells[k]] = k
		var upstream := {}
		for k in range(index): upstream[cells[k]] = true
		var bed := field.level(start.x,start.y)
		var rejoin := TerrainWaterCourse.run(self,_bed_columns(start,bed),bed,{"lava":lava,"lake":TerrainEdits.NO_WATER,"own":own,"upstream":upstream},result)
		var until := cells.size() if rejoin<0 else rejoin
		for k in range(index+1,until):
			if own.has(cells[k]) and _joined(cells[k],key):
				until = k
				break
		for k in range(index,until): result.dry[cells[k]] = true
		index = until
	return result

## Whether another source's water joins the stream at a cell.
func _joined(cell: Vector2i, key: String) -> bool:
	for other: String in _join_marks.get(cell,{}):
		if other!=key: return true
	return false

## The open tops (places) of a generator stream cell at its bed level (the
## water's ground there), the lowest if none is.
func _bed_columns(cell: Vector2i, bed: int) -> Array:
	var result := []
	var lowest := HIGH
	for y in range(CELL_COLUMNS):
		for x in range(CELL_COLUMNS):
			var column := cell*CELL_COLUMNS+Vector2i(x,y)
			var own := height(column)
			if own<=bed: result.append(TerrainWaterPlaces.top(column))
			lowest = mini(lowest,own)
	if result.is_empty() and lowest!=HIGH:
		for y in range(CELL_COLUMNS):
			for x in range(CELL_COLUMNS):
				var column := cell*CELL_COLUMNS+Vector2i(x,y)
				if height(column)==lowest: result.append(TerrainWaterPlaces.top(column))
	return result

# --- composition ---------------------------------------------------------------

static func _mark(index: Dictionary, at: Variant, key: String) -> void:
	if not index.has(at): index[at] = {}
	index[at][key] = true

static func _unmark(index: Dictionary, at: Variant, key: String) -> void:
	var keys: Dictionary = index.get(at,{})
	keys.erase(key)
	if keys.is_empty(): index.erase(at)

func _add(key: String, solved: Dictionary) -> void:
	_sources[key] = solved
	for cell: Vector2i in solved.cells: _mark(_by_cell,cell,key)
	for cell: Vector2i in solved.joins: _mark(_join_marks,cell,key)
	for place: Vector3i in solved.meets:
		_mark(_meet_marks,place,key)
		if TerrainWaterPlaces.is_top(place): meets[TerrainWaterPlaces.column_of(place)] = true
	if solved.has("trace"):
		for cell: Vector2i in solved.trace.cells: _mark(_trace_cells,cell,key)
	for place: Vector3i in solved.columns:
		_mark(_holders,place,key)
		_compose(place)
	for cell: Vector2i in solved.dry:
		_mark(_dry_marks,cell,key)
		_compose_dry(cell)

func _drop(key: String) -> void:
	var solved: Dictionary = _sources.get(key,{})
	if solved.is_empty(): return
	_sources.erase(key)
	for cell: Vector2i in solved.cells: _unmark(_by_cell,cell,key)
	for cell: Vector2i in solved.joins: _unmark(_join_marks,cell,key)
	for place: Vector3i in solved.meets:
		_unmark(_meet_marks,place,key)
		if TerrainWaterPlaces.is_top(place) and not _meet_marks.has(place): meets.erase(TerrainWaterPlaces.column_of(place))
	if solved.has("trace"):
		for cell: Vector2i in solved.trace.cells: _unmark(_trace_cells,cell,key)
	for place: Vector3i in solved.columns:
		_unmark(_holders,place,key)
		_compose(place)
	for cell: Vector2i in solved.dry:
		_unmark(_dry_marks,cell,key)
		_compose_dry(cell)

## A place's water from every source holding it (`wins`, in key order): an
## open top's in `columns`, a hollow's in `below`.
func _compose(place: Vector3i) -> void:
	var keys: Array = _holders.get(place,{}).keys()
	var best: Variant = null
	keys.sort()
	for key: String in keys:
		var value: Vector4i = _sources[key].columns[place]
		if best==null or wins(value,best): best = value
	if not TerrainWaterPlaces.is_top(place):
		if not below_before.has(place): below_before[place] = below.get(place)
		if best==null: below.erase(place)
		else: below[place] = best
		return
	var column := TerrainWaterPlaces.column_of(place)
	var old: Variant = columns.get(column)
	if not before.has(column): before[column] = old
	if old!=null and (old as Vector4i).z&FLAG_LAVA: lava_columns -= 1
	if best==null:
		columns.erase(column)
		return
	columns[column] = best
	if (best as Vector4i).z&FLAG_LAVA: lava_columns += 1

## A generator stream cell is dry when every trace through it has lost its
## water there; a basin's cells beside it (no trace through them) are dry
## when every stream cell they lie round is (TerrainStreams "centres"). A
## bed at a lake's level keeps the lake's water (Field.holds_lake).
func _compose_dry(cell: Vector2i) -> void:
	var info := field.stream_info(cell.x,cell.y)
	var marks := (_dry_marks.get(cell,{}) as Dictionary).size()
	_set_dry(cell,marks>0 and marks>=maxi(int(info.get("count",0)),1))
	var reach := maxi(TerrainStreams.LAVA_LAKE_CELLS,TerrainStreamWidth.REACH)
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var other := cell+Vector2i(dx,dy)
			var basin := field.stream_info(other.x,other.y)
			var centres: Array = basin.get("centres",[])
			if not centres.has(cell) or not TerrainStreams.basin_only(basin): continue
			var empty := true
			for centre: Vector2i in centres: empty = empty and dry.has(centre)
			_set_dry(other,empty)

func _set_dry(cell: Vector2i, value: bool) -> void:
	value = value and not field.holds_lake(cell.x,cell.y)
	if dry.has(cell)==value: return
	if not _dry_was.has(cell): _dry_was[cell] = not value
	if not dry_before.has(cell): dry_before[cell] = not value
	if value: dry[cell] = true
	else: dry.erase(cell)
