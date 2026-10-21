class_name TerrainWaterCourse
extends RefCounted
## One course of the water model (TerrainWater, A4.8; split out 2026-10-01):
## the liquid of a source followed column by column over the current
## terrain. It crosses the flat at its level to the nearest lower column (a
## band of the flat along its way is wet, bounded by the flat's banks; at
## most FLAT_CAP columns are searched) and drops to it (a step, a cascade or
## a fall). It takes every open way (user 2026-10-02): every other way off
## the flat that lies at most SPREAD columns further than the nearest starts
## an arm of its own (a side channel at bed level that leads downhill, a pit
## beside the stream), at most WAYS per flat and MAX_ARMS per course; an arm
## ends where it runs into another arm's water (merge). Dug ground level
## with the water and joined to it stands under it too (a level channel
## fills from wall to wall). In a hollow it fills the pit when the pit was
## dug (a column below its natural ground, up to POOL_CAP columns under
## water) and flows on from its rim, over the ground level with it; a pool
## never rises above the flat that feeds it (full: water does not climb):
## the pit then stands level with that flat and the water takes the flat's
## other ways. A natural hollow ends the course in a puddle (no damming: the
## water never rises over natural ground). It ends at a lake (mouth), where
## it comes back to its own trace below the diversion (rejoin), at another
## stream of its liquid (join: that stream carries the water on, and
## TerrainWater brings a dried one back from there), at the other liquid
## still flowing, a lake for lava (meet), or after COURSE_COLUMNS (about
## 128 m, like the generator's streams).
## It walks places (TerrainWaterPlaces: a column's open top and its tunnel
## hollows, A4.8 underground water): a hollow is dug ground, so a tunnel
## that leads down from the water fills like a pit, and water that reaches
## a lower mouth runs out of it on the land.
## Reads the terrain through its TerrainWater; pure data, headless.

## Columns of one flat searched for its way down, columns a dug pit may hold
## under water (a larger one swallows the course), and a course's reach.
const FLAT_CAP := 256
const POOL_CAP := 1024
const COURSE_COLUMNS := 256
## Water crossing a flat covers the way through it and the flat within this
## many columns of it (a band about as wide as a generator stream's bed); a
## course ending in a natural hollow leaves a puddle of the flat within
## HOLLOW_REACH columns of where it came in (the generator's end basin; a
## course starts at most a cell and TerrainWater.NEAR columns before the
## ground that blocks its bed, so the puddle reaches the block).
const STREAM_HALF := 3
const HOLLOW_REACH := TerrainWater.CELL_COLUMNS+TerrainWater.NEAR
## Arms one course may run (its first way and every way that branches off);
## the ways off one flat, and how many columns further than the nearest a
## way may lie.
const MAX_ARMS := 16
const WAYS := 8
const SPREAD := 8
## How a course ends (a source's "ends").
const END_LIMIT := "limit"
const END_MOUTH := "mouth"
const END_JOIN := "join"
const END_REJOIN := "rejoin"
const END_MEET := "meet"
const END_HOLLOW := "hollow"
const END_CAP := "cap"
const END_LAKE := "lake"
const END_MERGE := "merge"
const END_FULL := "full"
## "No arm" (a column no arm has crossed).
const NO_ARM := -1
const NONE := Vector3i(2147483647,2147483647,2147483647)
const NO_WATER := TerrainEdits.NO_WATER
## Offsets to the places round a way (same layer: z unchanged).
const DIRS3 := [Vector3i(1,0,0),Vector3i(0,1,0),Vector3i(-1,0,0),Vector3i(0,-1,0)]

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
## place -> the arm that crossed it last, and -> the arm that wet it first.
var _visited := {}
var _wet_by := {}
## The arm being run (its index in `_arms`), the course's arms in the order
## they run ([front, level, distance, cap]) and the columns they start at
## (each way is queued once); the earliest trace index an arm came back at
## (-1: none); the liquid's flag (TerrainWater.FLAG_LAVA or none).
var _arm := 0
var _arms := []
var _starts := {}
var _rejoin := -1
var _flag := 0
## The source's pools a fill met at its rim (_push_rim): place -> its
## surface.
var _pooled := {}

## Runs one course from `front` (places) at `level` into `into`. context:
## {lava, lake, own, upstream} (see the members). Returns the earliest trace
## index an arm came back at, or -1.
static func run(source: TerrainWater, front: Array, level: int, context: Dictionary, into: Dictionary) -> int:
	var course := TerrainWaterCourse.new()
	course.water = source
	course.result = into
	course.lava = bool(context.lava)
	course.lake = int(context.lake)
	course.own = context.own
	course.upstream = context.upstream
	return course._run(front,level)

## Runs the course's arms, the first from `front` at `level` (water does not
## rise above where it comes from: its pool's cap), then every arm that
## branched off, up to MAX_ARMS.
func _run(front: Array, level: int) -> int:
	front.sort()
	_flag = TerrainWater.FLAG_LAVA if lava else 0
	_arms = [[front,level,0,level]]
	while _arm<_arms.size():
		var arm: Array = _arms[_arm]
		# An arm whose way holds water already (another arm took it meanwhile)
		# is that arm's.
		if _arm==0 or not result.columns.has(arm[0][0]): _run_arm(arm[0],int(arm[1]),int(arm[2]),int(arm[3]))
		_arm += 1
	return _rejoin

## Runs one arm from `front` at `level`, `distance` columns from the source;
## its pool rises at most to `cap`. It crosses at most COURSE_COLUMNS columns
## and as many flats.
func _run_arm(front: Array, level: int, distance: int, cap: int) -> void:
	# The flats the arm came down from ([front, level, distance, cap], the
	# last one feeds the flat being crossed): searched again when the pit
	# below one stands full.
	var feeders := []
	var flats := 0
	while distance<COURSE_COLUMNS and flats<COURSE_COLUMNS and not front.is_empty():
		flats += 1
		var flat := _flat(front,level)
		var order: Array = flat.order
		var depth: Dictionary = flat.depth
		var ways: Array = flat.ways
		if not ways.is_empty():
			# The band along every way, then the dug ground level with it.
			for way: Dictionary in ways:
				for column: Vector3i in _band(flat,way.from): _flow(column,way.at,distance+int(depth[column]))
			_still(flat,distance)
			# The first way carries the arm on; every other one starts an arm
			# or ends there. A pool below rises at most to this flat.
			var first: Dictionary = ways[0]
			for index in range(ways.size()):
				var way: Dictionary = ways[index]
				if str(way.end)!="": _end(way.end,way.at,int(way.rejoin))
				elif index>0 and not _starts.has(way.at) and _arms.size()<MAX_ARMS:
					# Once: a flat searched again finds its ways again.
					_starts[way.at] = true
					_arms.append([[way.at],TerrainWaterPlaces.ground(water,way.at),distance+int(depth[way.from])+1,level])
			if str(first.end)!="": return
			feeders.append([front,level,distance,cap])
			distance += int(depth[first.from])+1
			front = [first.at]
			cap = level
			level = TerrainWaterPlaces.ground(water,first.at)
			continue
		for column: Vector3i in order: _visited[column] = _arm
		# A closed flat: a dug pit fills. Where the water cannot rise (a
		# natural hollow, a pit too large to fill, a flat already level with
		# what feeds it: full with nothing under the water) the course ends
		# in a puddle where it came in.
		var pool := _fill(order,level,cap)
		var surface: int = pool.surface
		var region: Dictionary = pool.region
		var puddle: bool = pool.end==END_CAP or not bool(pool.dug)
		if not puddle:
			var under := 0
			for column: Vector3i in region:
				_visited[column] = _arm
				var ground := TerrainWaterPlaces.ground(water,column)
				if ground>=surface: continue
				_wet(column,Vector4i(surface,ground,TerrainWater.FLAG_POOL|_flag,distance))
				under += 1
			puddle = pool.end==END_FULL and under==0
		if puddle:
			for column: Vector3i in order:
				if int(depth[column])<=HOLLOW_REACH: _flow(column,column,distance+int(depth[column]))
			_end(END_CAP if pool.end==END_CAP else END_HOLLOW,NONE,-1)
			return
		if pool.end!="":
			_end(pool.end,NONE,-1)
			# A full pit stands level with the flat that feeds it: the water
			# takes that flat's other ways.
			if pool.end!=END_FULL or feeders.is_empty(): return
			var feeder: Array = feeders.pop_back()
			front = feeder[0]
			level = feeder[1]
			distance = feeder[2]
			cap = feeder[3]
			continue
		# The water leaves the pool over the ground level with its surface:
		# from the pool's edge on, as over a flat (its ways are that flat's).
		var back: Dictionary = pool.from
		var edge: Vector3i = pool.spill
		while back.has(edge) and TerrainWaterPlaces.ground(water,back[edge])>=surface: edge = back[edge]
		distance += 1
		front = [edge]
		level = surface
	_end(END_LIMIT,NONE,-1)

## Notes in the result how a way of the course ended (each kind of end
## once), the stream cell it joined, the other liquid's column it met and
## the trace index it came back at.
func _end(end: String, at: Vector3i, rejoin: int) -> void:
	if not (result.ends as Array).has(end): (result.ends as Array).append(end)
	if end==END_JOIN: result.joins[TerrainWater.cell_of(TerrainWaterPlaces.column_of(at))] = true
	if end==END_MEET and at!=NONE: result.meets[at] = true
	if rejoin>=0 and (_rejoin<0 or rejoin<_rejoin): _rejoin = rejoin

## Wets a place with water flowing over its ground toward the place
## `towards` (itself: still), `distance` columns from the source.
func _flow(column: Vector3i, towards: Vector3i, distance: int) -> void:
	var ground := TerrainWaterPlaces.ground(water,column)
	_wet(column,Vector4i(ground,ground,_flag|(TerrainWater.direction_index(Vector2(towards.x-column.x,towards.y-column.y))<<TerrainWater.DIR_SHIFT),distance))

## The columns of a flat the water covers on its way from the front to
## `from` (where it leaves the flat or ends): the way and the flat within
## STREAM_HALF columns of it, joined to the way (no lone wet column); the
## band stays in the way's layer (places of the same z).
static func _band(flat: Dictionary, from: Vector3i) -> Array:
	var order: Array = flat.order
	var parent: Dictionary = flat.parent
	var depth: Dictionary = flat.depth
	var way := {}
	var at := from
	while not way.has(at):
		way[at] = true
		at = parent.get(at,at)
	var near := {}
	for column: Vector3i in order:
		for dy in range(-STREAM_HALF,STREAM_HALF+1):
			for dx in range(-STREAM_HALF,STREAM_HALF+1):
				if way.has(column+Vector3i(dx,dy,0)): near[column] = true
	var joined := way.duplicate()
	var queue: Array = way.keys()
	while not queue.is_empty():
		var column: Vector3i = queue.pop_back()
		for step: Vector3i in DIRS3:
			var next: Vector3i = column+step
			if joined.has(next) or not near.has(next) or not depth.has(next): continue
			joined[next] = true
			queue.append(next)
	var covered := []
	for column: Vector3i in order:
		if joined.has(column): covered.append(column)
	return covered

## Dug ground of a flat that is joined to its water through dug ground
## stands under it too (still water: a level channel or basin fills from
## wall to wall).
func _still(flat: Dictionary, distance: int) -> void:
	var depth: Dictionary = flat.depth
	var queue := []
	for column: Vector3i in flat.order:
		if result.columns.has(column): queue.append(column)
	while not queue.is_empty():
		var column: Vector3i = queue.pop_back()
		for next: Vector3i in TerrainWaterPlaces.joined(water,column):
			if not depth.has(next) or result.columns.has(next) or not TerrainWaterPlaces.dug(water,next): continue
			_flow(next,next,distance+int(depth[next]))
			queue.append(next)

## The flat at `level` reachable from `front`, nearest first (at most
## FLAT_CAP columns), and the ways off it, nearest first (at most WAYS, none
## more than SPREAD columns further than the first; lower columns beside each
## other are one way): {order, depth (column -> steps from the front), parent
## (column -> the one it was reached from), ways ([{at (the lower column, or
## where the course ends), from (the flat column the water leaves from), end
## ("" or how the course ends there), rejoin}, ...])}.
func _flat(front: Array, level: int) -> Dictionary:
	var out := {"order":[],"depth":{},"parent":{},"ways":[]}
	var depth: Dictionary = out.depth
	var parent: Dictionary = out.parent
	var ways: Array = out.ways
	var taken := {}
	var queue := []
	for column: Vector3i in front:
		if depth.has(column): continue
		depth[column] = 0
		parent[column] = column
		queue.append(column)
	var head := 0
	while head<queue.size():
		var at: Vector3i = queue[head]
		head += 1
		if not ways.is_empty() and int(depth[at])>int(depth[ways[0].from])+SPREAD: break
		(out.order as Array).append(at)
		_read(at)
		for next: Vector3i in TerrainWaterPlaces.joined(water,at):
			if depth.has(next) or taken.has(next): continue
			var end := ""
			_read(next)
			var ground := TerrainWaterPlaces.ground(water,next)
			# Higher ground is the flat's bank; so is the ground level with a
			# gate's lake (its shore: only what was dug below it takes the water).
			if ground>level or (ground==level and level==lake): continue
			var on_flat := false
			if int(_wet_by.get(next,_arm))!=_arm:
				# Another arm's water at this level or below: the arms merge.
				end = END_MERGE
			elif _crossed(next):
				# The arm's own: its way down or its pool, or this flat (crossed
				# before: a flat searched again, the ground a pool spilt over).
				if ground<level: continue
				on_flat = true
			else:
				# Fresh ground (another arm's dry ground too).
				if _own_lake(next): continue
				end = _ends(next,ground)
				on_flat = end=="" and ground==level
			if on_flat:
				if queue.size()<FLAT_CAP:
					depth[next] = int(depth[at])+1
					parent[next] = at
					queue.append(next)
				continue
			# A way off the flat; beside one already found it is the same way.
			var known := false
			for dy in range(-1,2):
				for dx in range(-1,2): known = known or taken.has(next+Vector3i(dx,dy,0))
			taken[next] = true
			if known or ways.size()>=WAYS: continue
			ways.append({"at":next,"from":at,"end":end,"rejoin":int(own.get(TerrainWater.cell_of(TerrainWaterPlaces.column_of(next)),-1)) if end==END_REJOIN else -1})
	return out

## The source's result depends on the terrain (and the dry state) of every
## cell its course read.
func _read(column: Vector3i) -> void:
	result.cells[TerrainWater.cell_of(TerrainWaterPlaces.column_of(column))] = true

## Whether the arm being run has crossed a column before, or the column
## holds the source's water already (an earlier course of the source counts
## as the arm's own).
func _crossed(column: Vector3i) -> bool:
	return result.columns.has(column) or int(_visited.get(column,NO_ARM))==_arm

## Whether a column is the water of a gate's own lake (no way for it).
func _own_lake(column: Vector3i) -> bool:
	return lake!=NO_WATER and TerrainWaterPlaces.lake(water,column)!=NO_WATER

## How a course ends on reaching `column` (its ground at `ground`, at or
## below the course's level), "" when it goes on: a lake's water (lava meets
## it), another source's water (lava meets it: the water wins, it runs on as
## if the lava were not there and the lava ends on it), its own trace below
## the diversion (never its cells above it), a generator stream of its liquid
## in that stream's bed (never a basin's cell, nor a cell the edits
## touched, TerrainWater.touched_trace), or the other liquid where it still
## flows (its dried bed is ground like any other). In a hollow only the
## other liquid ends it (no lake, stream or trace lies there).
func _ends(column: Vector3i, ground: int) -> String:
	if TerrainWaterPlaces.lake(water,column)!=NO_WATER: return END_MEET if lava else END_MOUTH
	if lava:
		var held: Variant = TerrainWaterPlaces.held(water,column)
		if held!=null and (held as Vector4i).z&TerrainWater.FLAG_LAVA==0: return END_MEET
	if not TerrainWaterPlaces.is_top(column): return ""
	var cell := TerrainWater.cell_of(TerrainWaterPlaces.column_of(column))
	var field := water.field
	if own.has(cell): return END_REJOIN
	if upstream.has(cell): return ""
	var info := field.stream_info(cell.x,cell.y)
	if info.is_empty() or TerrainStreams.basin_only(info) or water.touched_trace(cell): return ""
	if info.has("lava")!=lava: return "" if water.dry.has(cell) else END_MEET
	return END_JOIN if ground<=field.level(cell.x,cell.y) else ""

## Fills the pit under a closed flat (`bottom` at `level`) from its lowest
## rim up: the water rises to the next lowest column round it and spreads
## over columns level with its surface until a lower column lies beyond one
## (it spills there). {region (the columns under or level with the
## surface), surface, spill (the column the water leaves over: beyond it
## lies a lower column, or one where the course ends), dug (a column under
## the water was dug), end ("" / END_CAP: more than POOL_CAP columns under
## the water / END_LAKE: a gate's pit reached its lake's level / END_FULL),
## from (column -> the region column it was reached from)}. A pool rises at
## most to `cap` (the flat that feeds it, a course's first flat its own
## level: END_FULL, also where nothing but walls stands round the pit). A
## flat level with the surface wider than FLAT_CAP columns takes the water
## over it (it spills at the flat's first column; the course crosses it).
func _fill(bottom: Array, level: int, cap: int) -> Dictionary:
	var region := {}
	var dug := false
	var buckets := {}
	var heights: Array[int] = []
	var from := {}
	var submerged := 0
	var flush: Array[Vector3i] = []
	# Columns the course crossed before, beside the pit: under the risen
	# water they are part of it (they are no way out: it came from there).
	# Its own pools among them are rims like any ground: one under the
	# water whose own surface stands as high is the same water, it joins the
	# pit and the pit rises on from its rims (a full pit beyond a bump, a
	# tunnel's dip: the water stands level through them); one standing lower
	# drains elsewhere and is crossed ground as before.
	var crossed := {}
	_pooled.clear()
	for column: Vector3i in bottom:
		region[column] = true
		dug = dug or TerrainWaterPlaces.dug(water,column)
	for column: Vector3i in bottom: _push_rim(column,region,buckets,heights,from,crossed)
	var surface := level
	while not heights.is_empty():
		var lowest: int = heights[0]
		var bucket: Array = buckets[lowest]
		var at: Vector3i = bucket.pop_back()
		if bucket.is_empty():
			buckets.erase(lowest)
			heights.pop_front()
		if region.has(at): continue
		if lowest<surface and _pooled.has(at):
			if int(_pooled[at])<surface:
				crossed[at] = lowest
				continue
			region[at] = true
			submerged += 1
			dug = dug or TerrainWaterPlaces.dug(water,at)
			if submerged>POOL_CAP: return _flooded(region,surface,at,dug,END_CAP,crossed,from)
			_push_rim(at,region,buckets,heights,from,crossed)
			continue
		# Lower than the water: it spills over the column it came from.
		if lowest<surface or TerrainWaterPlaces.lake(water,at)!=NO_WATER: return _flooded(region,surface,from[at],dug,"",crossed,from)
		if lake!=NO_WATER and lowest>=lake: return _flooded(region,lake,at,true,END_LAKE,crossed,from)
		if lowest>surface:
			# A pool stands at most level with the flat that feeds it.
			if lowest>cap: return _flooded(region,cap,NONE,dug,END_FULL,crossed,from)
			# The water rises: what was level with it is under it now.
			submerged += flush.size()
			for column: Vector3i in flush: dug = dug or TerrainWaterPlaces.dug(water,column)
			flush.clear()
			surface = lowest
		# Risen to a stream (its own bed below the diversion: it comes back
		# there) or the other liquid: the water leaves toward it.
		if _ends(at,lowest)!="": return _flooded(region,surface,from[at],dug,"",crossed,from)
		region[at] = true
		flush.append(at)
		if submerged>POOL_CAP: return _flooded(region,surface,at,dug,END_CAP,crossed,from)
		if flush.size()>FLAT_CAP: return _flooded(region,surface,flush[0],dug,"",crossed,from)
		_push_rim(at,region,buckets,heights,from,crossed)
	return _flooded(region,cap,NONE,dug,END_FULL,crossed,from)

## A fill's result; the crossed columns under its surface join its region
## (they are flooded too).
func _flooded(region: Dictionary, surface: int, spill: Vector3i, dug: bool, end: String, crossed: Dictionary, from: Dictionary) -> Dictionary:
	for column: Vector3i in crossed:
		if int(crossed[column])<surface: region[column] = true
	return {"region":region,"surface":surface,"spill":spill,"dug":dug,"end":end,"from":from}

## Queues the neighbours of a pit column by height (lowest first); a solid
## piece and a gate's own lake are walls (a gate's pits fill up to its
## level); columns the arm crossed before (_crossed) are noted in `crossed`
## (column -> height), not queued, but for the source's pools (`_pooled`).
func _push_rim(at: Vector3i, region: Dictionary, buckets: Dictionary, heights: Array[int], from: Dictionary, crossed: Dictionary) -> void:
	for next: Vector3i in TerrainWaterPlaces.joined(water,at):
		if region.has(next) or from.has(next) or crossed.has(next): continue
		var pooled := false
		if _crossed(next):
			var held: Variant = result.columns.get(next)
			if held==null or (held as Vector4i).z&TerrainWater.FLAG_POOL==0:
				crossed[next] = TerrainWaterPlaces.ground(water,next)
				continue
			pooled = true
			_pooled[next] = (held as Vector4i).x
		if not pooled: _read(next)
		var ground := TerrainWaterPlaces.ground(water,next)
		if ground==TerrainWater.HIGH or _own_lake(next): continue
		from[next] = at
		if not buckets.has(ground):
			buckets[ground] = []
			heights.insert(heights.bsearch(ground),ground)
		(buckets[ground] as Array).append(next)

## Keeps a column's water in the result: a pool over flowing water, the
## higher pool, the earlier flow (TerrainWater.wins).
func _wet(column: Vector3i, value: Vector4i) -> void:
	var old: Variant = result.columns.get(column)
	if old==null or TerrainWater.wins(value,old): result.columns[column] = value
	if not _wet_by.has(column): _wet_by[column] = _arm
	_visited[column] = _arm
