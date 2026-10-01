class_name TerrainWaterCourse
extends RefCounted
## One course of the water model (TerrainWater, A4.8; split out 2026-10-01):
## the liquid of a source followed column by column over the current
## terrain. It crosses the flat at its level to the nearest lower column (a
## band of the flat along its way is wet, bounded by the flat's banks; at
## most FLAT_CAP columns are searched) and drops to it (a step, a cascade or
## a fall). In a hollow it fills the pit when the pit was dug (a column
## below its natural ground, up to POOL_CAP columns under water) and flows
## on from its rim; a natural hollow ends it in a puddle (no damming: the
## water never rises over natural ground). It ends at a lake or, for water,
## at ground at a lake's level (mouth), where it comes back to its own trace
## below the diversion (rejoin), at another stream of its liquid (join: that
## stream carries the water on, and TerrainWater brings a dried one back
## from there), at the other liquid still flowing, a lake for lava (meet),
## or after COURSE_COLUMNS (about 128 m, like the generator's streams).
## Reads the terrain through its TerrainWater; pure data, headless.

## Columns of one flat searched for its way down, columns a dug pit may hold
## under water (a larger one swallows the course), and a course's reach.
const FLAT_CAP := 256
const POOL_CAP := 1024
const COURSE_COLUMNS := 256
## Water crossing a flat covers the way through it and the flat within this
## many columns of it (a band about as wide as a generator stream's bed); a
## course ending in a natural hollow leaves a puddle of the flat within
## HOLLOW_REACH columns of where it came in (the generator's end basin).
const STREAM_HALF := 3
const HOLLOW_REACH := 3
## How a course ends (a source's "ends").
const END_LIMIT := "limit"
const END_MOUTH := "mouth"
const END_JOIN := "join"
const END_REJOIN := "rejoin"
const END_MEET := "meet"
const END_HOLLOW := "hollow"
const END_CAP := "cap"
const END_LAKE := "lake"
const NONE := TerrainWater.NONE
const NO_WATER := TerrainEdits.NO_WATER

var water: TerrainWater
## The source's result (TerrainWater._blank) the course writes into.
var result: Dictionary
var lava := false
## A gate's lake level (its lake is no way and its pits fill up to it), else
## NO_WATER.
var lake := NO_WATER
## cell -> trace index: the trace's untouched cells below the diversion,
## where the course comes back; its cells above the diversion (no stream to
## join).
var own := {}
var upstream := {}
var _visited := {}

## Runs one course from `front` (columns) at `level` into `into`. context:
## {lava, lake, own, upstream} (see the members). Returns {end, rejoin (the
## trace index it came back at, or -1)}.
static func run(source: TerrainWater, front: Array, level: int, context: Dictionary, into: Dictionary) -> Dictionary:
	var course := TerrainWaterCourse.new()
	course.water = source
	course.result = into
	course.lava = bool(context.lava)
	course.lake = int(context.lake)
	course.own = context.own
	course.upstream = context.upstream
	return course._run(front,level)

func _run(front: Array, level: int) -> Dictionary:
	var distance := 0
	var flag := TerrainWater.FLAG_LAVA if lava else 0
	front.sort()
	while distance<COURSE_COLUMNS and not front.is_empty():
		var flat := _flat(front,level)
		var order: Array = flat.order
		var depth: Dictionary = flat.depth
		var outlet: Vector2i = flat.outlet
		for column: Vector2i in order: _visited[column] = true
		if flat.from!=NONE:
			var target: Vector2i = outlet if outlet!=NONE else flat.end_at
			var towards := Vector2(target)
			for column: Vector2i in _band(flat):
				var ground := water.height(column)
				_wet(column,Vector4i(ground,ground,flag|(TerrainWater.direction_index(towards-Vector2(column))<<TerrainWater.DIR_SHIFT),distance+int(depth[column])))
		if flat.end!="": return _end(flat.end,flat.end_at,int(flat.rejoin))
		if outlet!=NONE:
			distance += int(depth.get(flat.from,0))+1
			front = [outlet]
			level = water.height(outlet)
			continue
		# A closed flat: a dug pit fills; a natural hollow (or a pit too large
		# to fill) ends the course in a puddle where it came in.
		var pool := _fill(order,level)
		if pool.end==END_CAP or not bool(pool.dug):
			for column: Vector2i in order:
				if int(depth[column])>HOLLOW_REACH: continue
				var ground := water.height(column)
				_wet(column,Vector4i(ground,ground,flag,distance+int(depth[column])))
			return _end(END_CAP if pool.end==END_CAP else END_HOLLOW,NONE,-1)
		var surface: int = pool.surface
		var region: Dictionary = pool.region
		for column: Vector2i in region:
			_visited[column] = true
			var ground := water.height(column)
			if ground<surface: _wet(column,Vector4i(surface,ground,TerrainWater.FLAG_POOL|flag,distance))
		# Level with the surface from the pool to the spill, the water runs
		# over the ground.
		var spill: Vector2i = pool.spill
		var back: Dictionary = pool.from
		var at := spill
		while at!=NONE and region.has(at) and water.height(at)>=surface:
			var ground := water.height(at)
			_wet(at,Vector4i(ground,ground,flag|(TerrainWater.direction_index(Vector2(spill-at))<<TerrainWater.DIR_SHIFT),distance))
			at = back.get(at,NONE)
		if pool.end!="": return _end(pool.end,spill,int(pool.rejoin))
		distance += 1
		front = [spill]
		level = surface
	return _end(END_LIMIT,NONE,-1)

## Notes how the course ended (and the stream cell it joined) in the result.
func _end(end: String, at: Vector2i, rejoin: int) -> Dictionary:
	(result.ends as Array).append(end)
	if end==END_JOIN: result.joins[TerrainWater.cell_of(at)] = true
	return {"end":end,"rejoin":rejoin}

## The columns of a flat the water covers: its way from the front to where
## it leaves the flat and the flat within STREAM_HALF columns of it, joined
## to the way (no lone wet column).
static func _band(flat: Dictionary) -> Array:
	var order: Array = flat.order
	var parent: Dictionary = flat.parent
	var depth: Dictionary = flat.depth
	var way := {}
	var at: Vector2i = flat.from
	while not way.has(at):
		way[at] = true
		at = parent.get(at,at)
	var near := {}
	for column: Vector2i in order:
		for dy in range(-STREAM_HALF,STREAM_HALF+1):
			for dx in range(-STREAM_HALF,STREAM_HALF+1):
				if way.has(column+Vector2i(dx,dy)): near[column] = true
	var joined := way.duplicate()
	var queue: Array = way.keys()
	while not queue.is_empty():
		var column: Vector2i = queue.pop_back()
		for step: Vector2i in TerrainWater.DIRS4:
			var next: Vector2i = column+step
			if joined.has(next) or not near.has(next) or not depth.has(next): continue
			joined[next] = true
			queue.append(next)
	var covered := []
	for column: Vector2i in order:
		if joined.has(column): covered.append(column)
	return covered

## The flat at `level` reachable from `front`, nearest first (at most
## FLAT_CAP columns), and the first way off it: {order, depth (column ->
## steps from the front), parent (column -> the one it was reached from),
## outlet (the nearest lower column, NONE), from (the flat column the water
## leaves from or ends at), end ("" or how the course ends there), end_at,
## rejoin}.
func _flat(front: Array, level: int) -> Dictionary:
	var out := {"order":[],"depth":{},"parent":{},"outlet":NONE,"from":NONE,"end":"","end_at":NONE,"rejoin":-1}
	var depth: Dictionary = out.depth
	var parent: Dictionary = out.parent
	var queue := []
	for column: Vector2i in front:
		if depth.has(column): continue
		depth[column] = 0
		parent[column] = column
		queue.append(column)
	var head := 0
	while head<queue.size():
		var at: Vector2i = queue[head]
		head += 1
		(out.order as Array).append(at)
		_read(at)
		for step: Vector2i in TerrainWater.DIRS4:
			var next: Vector2i = at+step
			if depth.has(next) or _visited.has(next): continue
			_read(next)
			var ground := water.height(next)
			if ground>level or _own_lake(next): continue
			var end := _ends(next,ground)
			if end!="":
				out.end = end
				out.end_at = next
				out.from = at
				if end==END_REJOIN: out.rejoin = own[TerrainWater.cell_of(next)]
				return out
			if ground<level:
				out.outlet = next
				out.from = at
				return out
			if queue.size()<FLAT_CAP:
				depth[next] = int(depth[at])+1
				parent[next] = at
				queue.append(next)
	return out

## The source's result depends on the terrain (and the dry state) of every
## cell its course read.
func _read(column: Vector2i) -> void:
	result.cells[TerrainWater.cell_of(column)] = true

## Whether a column is the water of a gate's own lake (no way for it).
func _own_lake(column: Vector2i) -> bool:
	return lake!=NO_WATER and water.lake_level(column)!=NO_WATER

## How a course ends on reaching `column` (its ground at `ground`, at or
## below the course's level), "" when it goes on: a lake's water (lava meets
## it), for water also natural ground at a lake's level (the ground water
## takes it; a dug pit there fills instead), its own trace below the
## diversion (never its cells above it), a generator stream of its liquid in
## that stream's bed (never a basin's cell, nor a cell the edits touched),
## or the other liquid where it still flows (its dried bed is ground like
## any other).
func _ends(column: Vector2i, ground: int) -> String:
	if water.lake_level(column)!=NO_WATER: return END_MEET if lava else END_MOUTH
	var cell := TerrainWater.cell_of(column)
	var field := water.field
	if not lava and lake==NO_WATER and not water.dug(column) and ground<=field.water_table(cell.x,cell.y): return END_MOUTH
	if own.has(cell): return END_REJOIN
	if upstream.has(cell): return ""
	var info := field.stream_info(cell.x,cell.y)
	if info.is_empty() or water.touched(cell) or TerrainStreams.basin_only(info): return ""
	if info.has("lava")!=lava: return "" if water.dry.has(cell) else END_MEET
	return END_JOIN if ground<=field.level(cell.x,cell.y) else ""

## Fills the pit under a closed flat (`bottom` at `level`) from its lowest
## rim up: the water rises to the next lowest column round it and spreads
## over columns level with its surface until a lower column lies beyond one
## (it spills there). {region (the columns under or level with the
## surface), surface, spill (the column it spills from or ends at), dug (a
## column under the water was dug), end ("" / how the course ends at the
## spill / END_CAP: more than POOL_CAP columns under the water / END_LAKE: a
## gate's pit reached its lake's level), rejoin, from (column -> the region
## column it was reached from)}. A flat level with the surface wider than
## FLAT_CAP columns takes the water over it (it spills at the flat's first
## column; the course crosses it).
func _fill(bottom: Array, level: int) -> Dictionary:
	var region := {}
	var dug := false
	var buckets := {}
	var heights: Array[int] = []
	var from := {}
	var submerged := 0
	var flush: Array[Vector2i] = []
	# Columns the course crossed before, beside the pit: under the risen
	# water they are part of it (they are no way out: it came from there).
	var crossed := {}
	for column: Vector2i in bottom:
		region[column] = true
		dug = dug or water.dug(column)
	for column: Vector2i in bottom: _push_rim(column,region,buckets,heights,from,crossed)
	var surface := level
	while not heights.is_empty():
		var lowest: int = heights[0]
		var bucket: Array = buckets[lowest]
		var at: Vector2i = bucket.pop_back()
		if bucket.is_empty():
			buckets.erase(lowest)
			heights.pop_front()
		if region.has(at): continue
		# Lower than the water: it spills over the column it came from.
		if lowest<surface or water.lake_level(at)!=NO_WATER: return _flooded(region,surface,from[at],dug,"",crossed,from)
		if lake!=NO_WATER and lowest>=lake: return _flooded(region,lake,at,true,END_LAKE,crossed,from)
		if lowest>surface:
			# The water rises: what was level with it is under it now.
			submerged += flush.size()
			for column: Vector2i in flush: dug = dug or water.dug(column)
			flush.clear()
			surface = lowest
		# Risen to a stream (its own bed below the diversion: it comes back
		# there) or the other liquid: it ends there.
		var end := _ends(at,lowest)
		if end!="": return _flooded(region,surface,at,dug,end,crossed,from)
		region[at] = true
		flush.append(at)
		if submerged>POOL_CAP: return _flooded(region,surface,at,dug,END_CAP,crossed,from)
		if flush.size()>FLAT_CAP: return _flooded(region,surface,flush[0],dug,"",crossed,from)
		_push_rim(at,region,buckets,heights,from,crossed)
	return _flooded(region,surface,NONE,dug,END_CAP,crossed,from)

## A fill's result; the crossed columns under its surface join its region
## (they are flooded too).
func _flooded(region: Dictionary, surface: int, spill: Vector2i, dug: bool, end: String, crossed: Dictionary, from: Dictionary) -> Dictionary:
	for column: Vector2i in crossed:
		if int(crossed[column])<surface: region[column] = true
	var rejoin: int = own.get(TerrainWater.cell_of(spill),-1) if end==END_REJOIN else -1
	return {"region":region,"surface":surface,"spill":spill,"dug":dug,"end":end,"rejoin":rejoin,"from":from}

## Queues the neighbours of a pit column by height (lowest first); a solid
## piece and a gate's own lake are walls (a gate's pits fill up to its
## level); columns the course crossed before are noted in `crossed` (column
## -> height), not queued.
func _push_rim(at: Vector2i, region: Dictionary, buckets: Dictionary, heights: Array[int], from: Dictionary, crossed: Dictionary) -> void:
	for step: Vector2i in TerrainWater.DIRS4:
		var next: Vector2i = at+step
		if region.has(next) or from.has(next) or crossed.has(next): continue
		if _visited.has(next):
			crossed[next] = water.height(next)
			continue
		_read(next)
		var ground := water.height(next)
		if ground==TerrainWater.HIGH or _own_lake(next): continue
		from[next] = at
		if not buckets.has(ground):
			buckets[ground] = []
			heights.insert(heights.bsearch(ground),ground)
		(buckets[ground] as Array).append(next)

## Keeps a column's water in the result: a pool over flowing water, the
## higher pool, the earlier flow (TerrainWater.wins).
func _wet(column: Vector2i, value: Vector4i) -> void:
	var old: Variant = result.columns.get(column)
	if old==null or TerrainWater.wins(value,old): result.columns[column] = value
