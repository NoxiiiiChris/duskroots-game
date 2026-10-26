class_name TerrainStreams
extends RefCounted
## Streams (A4.7, alpha-plan §3.2 "Streams approach" and "Streams build",
## user 2026-09-29; natural courses A4.8, user 2026-10-06): regional traces.
## Every 64 m region may hold one spring on high ground (none in deserts),
## every TORRENT_REGION_CELLS region one torrent's spring high up (a longer
## stream with more water: the mountains' main streams); from it the
## water runs cell by cell the way the terrain leads it (TerrainStreamRoute:
## one way on per cell, never up a terrain level), to a lake, into a hollow
## or to its length limit, where it ends in a pond. A trace depends on its
## spring only, so every chunk that asks sees the same streams; traces that
## come to the same cell run on as one, and the water gathered in a cell
## (its volume) makes the stream below a confluence wider
## (TerrainStreamWidth: rill, brook, wide stream). A brook that runs into a
## desert seeps away in a pond; a torrent crosses it. The rivers themselves
## are the lowland's channels at the lakes' level (TerrainRivers): the
## streams run down into them as into a lake.
## The generator cuts stream cells one 0.25 m step into the ground (the bed);
## basins widen it (user 2026-09-29, "water bodies connected"): where a
## stream ends outside a lake, and at the foot of every fall of
## FALL_BASIN_STEPS or more (a plunge pool; also under falls stacked cell
## after cell that drop that far only together, user 2026-10-01), the cells
## around sink to the bed, so one water surface fills stream and basin.
## TerrainContourStream fills the bed with water, its cascades and
## waterfalls.
## Lava (fragment mobs, user 2026-09-30: "look at how the water does it")
## is a second liquid on the same traces: the ash fields have their own
## springs, and a lava trace stays inside its field (on cells whose eight
## neighbours are ash too, so a rim of cracked ash always surrounds the lava;
## it turns away from other ground and water), runs at most LAVA_MAX_CELLS and
## always ends in a lava lake, a wider, rounded basin (the user wanted real
## lakes in hollows of uneven ground; a boss hall's channel ends in none: its
## record's `basin` is false, CaveBossChannel). Its cells carry `lava`; the generator
## sinks their bed deeper (TerracedWorldGenerator.LAVA_BED_STEPS). Water
## never enters the ash: a water trace turns away from it or ends before it
## in a pond.
## Pure and deterministic; traces and region indexes are memoised behind a
## mutex so streaming workers share them (a cache, not state: the server and
## every client compute the same).

const REGION_CELLS := 32
## Spring: the highest of SPRING_TRIES hashed cells of a region, at least
## SPRING_MIN_STEPS above the lakes, taken with SPRING_CHANCE ("medium").
const SPRING_TRIES := 4
const SPRING_MIN_STEPS := 12
const SPRING_CHANCE := 0.8
const NO_SPRING := ["desert",TerrainAsh.BIOME]
## Trace length limits (cells): shorter traces are dropped, longer ones end
## in a pond (at the latest TerrainStreamRoute.BRIDGE_CELLS before the
## limit, _run).
const MIN_CELLS := 6
const MAX_CELLS := 62
## A region reads the trace cells within RIM cells of it: the side cells of
## a wide stream (TerrainStreamWidth.REACH) and the rim of a basin or a lava
## lake reach that far, and a fall's pool one cell further up its trace.
const RIM := 3
## Regions around a region whose springs can reach it (a trace runs at most
## MAX_CELLS - 1 cells from a spring inside its own region, so with the rim
## it ends at most REACH regions away). LAVA_MAX_CELLS + LAVA_LAKE_CELLS
## must stay within MAX_CELLS.
const REACH := (MAX_CELLS-1+RIM+REGION_CELLS-1)/REGION_CELLS
## Torrents (user 2026-10-06: springs in the mountains, brooks that join):
## one spring per region of TORRENT_REGION_CELLS, the highest of
## TORRENT_TRIES hashed cells at least TORRENT_MIN_STEPS above the lakes,
## taken with TORRENT_CHANCE. A torrent runs up to TORRENT_CELLS; its water
## counts TORRENT_WEIGHT per cell from TORRENT_START on (a brook's 1 from
## 0), so it is a brook right below its spring and a wide stream soon after.
const TORRENT_REGION_CELLS := 128
const TORRENT_TRIES := 10
const TORRENT_MIN_STEPS := 24
const TORRENT_CHANCE := 0.75
const TORRENT_CELLS := 192
const TORRENT_REACH := (TORRENT_CELLS-1+RIM+TORRENT_REGION_CELLS-1)/TORRENT_REGION_CELLS
const TORRENT_WEIGHT := 2
const TORRENT_START := 24
const TORRENT_SALT := 0x61f3
## A brook seeps away after this many cells of desert in a row.
const DESERT_CELLS := 5
const DESERT := "desert"
## Salt of the spring roll.
const SPRING_SALT := 0x51
## Basins: the cells around a basin's centre (Chebyshev BASIN_CELLS) whose
## terrain lies from the centre's up to BASIN_RISE steps above it sink to the
## centre's bed (stream cells only at the centre's level); a drop of
## FALL_BASIN_STEPS or more gets one at its foot, and so does the last of
## several falls (drops of FALL_STEPS or more, one cell after the other)
## that drop that far together.
const BASIN_CELLS := 1
const BASIN_RISE := 2
const FALL_BASIN_STEPS := 4
const FALL_STEPS := 2
## Banks keep their level apart from every bed within this many cells
## (level_of).
const BANK_REACH := 2
## Lava springs: the highest inner-ash cell (lava_ground) of LAVA_TRIES
## hashed cells of a region, at least LAVA_MIN_STEPS high, taken with
## LAVA_CHANCE (own salt). A lava trace keeps even its spring alone (lava
## wells up) and runs at most LAVA_MAX_CELLS.
const LAVA_TRIES := 8
const LAVA_MIN_STEPS := 0
const LAVA_CHANCE := 0.9
const LAVA_SALT := 0x1a7a
const LAVA_MAX_CELLS := 40
## Lava lakes: cells within LAVA_LAKE_CELLS (Chebyshev) of the trace's end,
## rounded to dx*dx+dy*dy <= LAVA_LAKE_REACH_SQ, the outermost of them
## dropped by LAVA_LAKE_THIN (hashed, an uneven shore), over ground up to
## BASIN_RISE steps above the end like a water basin (user 2026-09-30: the
## rim mostly within a jump, so a player who falls in can climb out).
const LAVA_LAKE_CELLS := 2
const LAVA_LAKE_REACH_SQ := 5
const LAVA_LAKE_THIN := 0.35
## A trace record may carry its own lava lake as "lake": Vector2i(cells,
## reach squared) (a cave's pools, CaveWaterPlan); without it the above.
const LAVA_LAKE := Vector2i(LAVA_LAKE_CELLS,LAVA_LAKE_REACH_SQ)
## Lava keeps this far (m) from the world's spawn: no spring there, and a
## trace ends before it (a new player never starts beside lava).
const LAVA_SPAWN_CLEAR := 48.0
const NONE := Vector2i(2147483647,2147483647)

var _salt := 0
## region -> {cells, hollow (ends in a hollow)}: water and lava traces.
var _traces := {}
var _lava_traces := {}
## spring cell -> {cells, hollow, lava}: the depth forms' traces.
var _site_traces := {}
## torrent region -> {cells, hollow, ...}: the torrents' traces.
var _torrent_traces := {}
var _regions := {}
## Guards the five memos above. A key being computed holds its flight (a
## Mutex its computing thread keeps locked) in place of its value (_claim).
var _lock := Mutex.new()
## How many traces and regions were computed (tests: none of them twice).
var computed := 0

## A memo's value under `key`, or null when the caller has claimed the key:
## it computes the value and hands it to _publish, and every other thread
## that asks meanwhile waits here for it instead of computing the same
## (2026-10-11: four chunk tasks starting together each ran the same 114
## traces). No thread waits in a circle: a region reads traces only, and a
## trace reads the terrain alone.
func _claim(memo: Dictionary, key: Variant) -> Variant:
	while true:
		_lock.lock()
		var cached: Variant = memo.get(key)
		if cached==null:
			var flight := Mutex.new()
			flight.lock()
			memo[key] = flight
			computed += 1
			_lock.unlock()
			return null
		_lock.unlock()
		if not cached is Mutex: return cached
		# Another thread computes it: wait until it has published, read again.
		(cached as Mutex).lock()
		(cached as Mutex).unlock()
	return null

## Stores a claimed key's value and lets the waiting threads go on. Every
## computation makes its result read-only as its last step (_region, _run):
## one that broke off on a script error hands back an empty dictionary that
## is not (a debug build's typed default), or nothing. Such a value is not
## kept; the key is free again and the next asker computes it, as before
## the single flight. Nothing may fail between _claim and _publish: the
## computation is a function of its own, called from the claiming one.
func _publish(memo: Dictionary, key: Variant, value: Variant) -> void:
	_lock.lock()
	var flight: Mutex = memo[key]
	if value is Dictionary and (value as Dictionary).is_read_only(): memo[key] = value
	else: memo.erase(key)
	_lock.unlock()
	flight.unlock()

## The generator is passed per call (no reference back to it, so the two
## never hold each other).
static func create(salt: int) -> TerrainStreams:
	var result := TerrainStreams.new()
	result._salt = salt&TerrainBare.MASK
	return result

## Stream cells of the region holding `at`: Vector2i -> {count (traces
## through it; basin and side cells count as one), out / in: {neighbour:
## traces along that edge}, volume (the water gathered in a trace cell: the
## cells its traces have run, TerrainStreamWidth) and floor (the ground
## level its bed is cut from, _run), in basins, side cells and trace cells
## cut through a rise bed (the absolute bed level, steps), centres (the stream cells whose
## water the cell holds: it holds water while one of them does,
## TerrainWater), pour (the direction a fall pours in, Vector2i; absent in a
## still basin) and along (a side cell: the way its trace cell's water
## runs), and lava (true) on lava cells}. A trace's
## last cell in a lake counts too (the mouth, user 2026-09-30: the stream
## reaches the lake's water instead of stopping at a sand strip): its bed
## lies below the lake's surface. Memoised and read-only: shared by every
## worker.
func region_cells(generator: TerracedWorldGenerator, at: Vector2i) -> Dictionary:
	var region := region_of(at)
	var cached: Variant = _claim(_regions,region)
	if cached!=null: return cached
	var result: Variant = _region(generator,region)
	_publish(_regions,region,result)
	return result if result is Dictionary else {}

## A region's stream cells (region_cells), computed.
func _region(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	var result := {}
	var area := Rect2i(region*REGION_CELLS,Vector2i(REGION_CELLS,REGION_CELLS))
	var wide := area.grow(RIM)
	var records := _reaching(generator,region)
	# The trace cells of the region and of the rim a wide stream reaches over.
	var traced := {}
	for record: Dictionary in records:
		var lava := bool(record.lava)
		var cells: Array = record.cells
		for i in range(cells.size()):
			var cell: Vector2i = cells[i]
			if not wide.has_point(cell): continue
			var info: Dictionary = traced.get(cell,{"count":0,"out":{},"in":{},"volume":0,"floor":int(record.floors[i])})
			info.count += 1
			info.floor = mini(int(info.floor),int(record.floors[i]))
			info.volume += int(record.start)+int(record.weight)*(i+1)
			if i>0: info.in[cells[i-1]] = int(info.in.get(cells[i-1],0))+1
			if i<cells.size()-1: info.out[cells[i+1]] = int(info.out.get(cells[i+1],0))+1
			if lava: info.lava = true
			traced[cell] = info
	if not traced.is_empty():
		# Own field: the streams read terrain levels only, never the carved bed.
		var field := TerracedWorldGenerator.Field.new(generator)
		for cell: Vector2i in traced:
			var info: Dictionary = traced[cell]
			# Cut through a rise: the bed lies deeper than a step below the ground.
			if int(info.floor)<field.terrain_level(cell.x,cell.y) and not field.is_water(cell.x,cell.y):
				info.bed = int(info.floor)-(TerracedWorldGenerator.LAVA_BED_STEPS if info.has("lava") else TerracedWorldGenerator.BED_STEPS)
			if area.has_point(cell): result[cell] = info
		TerrainStreamWidth.widen(field,traced,area,result)
		_basins(field,records,traced,area,result)
	for info: Dictionary in result.values():
		(info.in as Dictionary).make_read_only()
		(info.out as Dictionary).make_read_only()
		if info.has("centres"): (info.centres as Array).make_read_only()
		info.make_read_only()
	result.make_read_only()
	return result

## The traces that can reach a region: of the springs within REACH regions
## (water, lava, depth forms) and of the torrents within TORRENT_REACH
## torrent regions, empty ones left out; in a cave every trace of its waters
## (CaveWaters.traces, planned and read-only before the first query).
func _reaching(generator: TerracedWorldGenerator, region: Vector2i) -> Array:
	if generator.cave!=null: return generator.cave.waters.traces if generator.cave.waters!=null else []
	var result := []
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			for record: Dictionary in _records(generator,region+Vector2i(dx,dy)):
				if not (record.cells as Array).is_empty(): result.append(record)
	var home := torrent_region_of(region*REGION_CELLS)
	for dy in range(-TORRENT_REACH,TORRENT_REACH+1):
		for dx in range(-TORRENT_REACH,TORRENT_REACH+1):
			var record := _torrent_trace(generator,home+Vector2i(dx,dy))
			if not (record.cells as Array).is_empty(): result.append(record)
	return result

## The basins of the traces `records` into a region's cells: at the end of a
## trace outside a lake (every lava trace's end: its lake) and at the foot
## of each fall. A fall is the drop between the cells' beds (`traced`: the
## trace cells near the region with the floor all their traces cut), so a
## trace that falls into another's deeper bed gets its pool too.
func _basins(field: TerracedWorldGenerator.Field, records: Array, traced: Dictionary, area: Rect2i, result: Dictionary) -> void:
	for record: Dictionary in records:
		var lava := bool(record.lava)
		var size := lake_of(record)
		var near := area.grow(size.x if lava else BASIN_CELLS)
		var cells: Array = record.cells
		var floors: Array = record.floors
		var reaches := false
		for cell: Vector2i in cells: reaches = reaches or near.has_point(cell)
		if not reaches: continue
		# The drop (steps) of the falls stacked right above a cell.
		var stacked := 0
		# Whether the cell above got a pool of its own.
		var pooled := false
		for i in range(cells.size()):
			var cell: Vector2i = cells[i]
			var above: Vector2i = cells[i-1] if i>0 else cell
			var floor := _floor(traced,cell,floors[i])
			var drop := _floor(traced,above,floors[maxi(i-1,0)])-floor
			# A tall fall has its own pool: the stack starts anew below it.
			stacked = stacked+drop if drop>=FALL_STEPS and drop<FALL_BASIN_STEPS else 0
			var last := i==cells.size()-1
			var onward := mini(i+1,cells.size()-1)
			var stack_foot := stacked>=FALL_BASIN_STEPS and floor-_floor(traced,cells[onward],floors[onward])<FALL_STEPS
			var lake := last and (lava or bool(record.hollow)) and bool(record.get("basin",true))
			var pool := (drop>=FALL_BASIN_STEPS or stack_foot or lake) and not field.is_water(cell.x,cell.y)
			if pool and near.has_point(cell): _basin(field,cell,floor,cell-above,pooled,lava,size if lake and lava else Vector2i.ZERO,area,result)
			pooled = pool

## The ground level a trace cell's bed is cut from: the lowest of all its
## traces (`traced`), or one trace's `own` off the region's rim.
static func _floor(traced: Dictionary, cell: Vector2i, own: int) -> int:
	var info: Variant = traced.get(cell)
	return own if info==null else int((info as Dictionary).floor)

## One basin around `centre` (its bed cut from the level `floor`) into the
## region's cells; `pour` the direction
## its fall pours in (ZERO: a still basin). Under a pool (`under_pool`: the
## cell above has its own) the basin keeps off the cells beside that pool,
## so the upper pool's water has a bank there and falls over its lip only.
## Lava basins lie on lava ground
## only (lava_ground), water basins never on ash; a lava lake (`lake`: its
## cells and reach squared, ZERO for none) is wider and rounded.
func _basin(field: TerracedWorldGenerator.Field, centre: Vector2i, floor: int, pour: Vector2i, under_pool: bool, lava: bool, size: Vector2i, area: Rect2i, result: Dictionary) -> void:
	var bed := floor-(TerracedWorldGenerator.LAVA_BED_STEPS if lava else TerracedWorldGenerator.BED_STEPS)
	var lake := size!=Vector2i.ZERO
	var reach := size.x if lake else BASIN_CELLS
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var at := centre+Vector2i(dx,dy)
			if not area.has_point(at) or field.is_water(at.x,at.y): continue
			if under_pool and at!=centre and maxi(absi(dx+pour.x),absi(dy+pour.y))<=1: continue
			if not TerrainStreamRoute.own_ground(field,at,lava) or (lake and not _lake_cell(dx,dy,at,size.y)): continue
			var level := field.terrain_level(at.x,at.y)
			if level<floor or level>floor+BASIN_RISE: continue
			var info: Dictionary = result.get(at,{"count":1,"out":{},"in":{}})
			# A trace above the floor keeps its own bed, so it never runs
			# uphill out of the basin; it falls into it instead. So does a
			# wide stream's side cell whose own trace cell lies above it.
			if level>floor and (not basin_only(info) or (info.has("along") and int(info.bed)>bed)): continue
			info.bed = mini(int(info.get("bed",bed)),bed)
			if pour!=Vector2i.ZERO: info.pour = pour
			if lava: info.lava = true
			var centres: Array = info.get("centres",[])
			if not centres.has(centre): centres.append(centre)
			info.centres = centres
			result[at] = info

## Whether a stream cell is only a basin's or a wide stream's side cell (no
## trace runs through it).
static func basin_only(info: Dictionary) -> bool:
	return (info.in as Dictionary).is_empty() and (info.out as Dictionary).is_empty()

## Whether offset (dx, dy) of a lava lake's centre (cell `at`) belongs to the
## lake reaching `reach_sq`: inside the rounded outline, the outermost ring
## thinned by hash.
func _lake_cell(dx: int, dy: int, at: Vector2i, reach_sq: int = LAVA_LAKE_REACH_SQ) -> bool:
	var reach := dx*dx+dy*dy
	if reach>reach_sq: return false
	return reach<reach_sq or hash01(at,_salt^LAVA_SALT)>=LAVA_LAKE_THIN

## A trace's lava lake: Vector2i(cells, reach squared) (LAVA_LAKE unless the
## record names its own).
static func lake_of(record: Dictionary) -> Vector2i:
	return record.get("lake",LAVA_LAKE)

## The trace of a region's water (or `lava`) spring: cells from the spring
## down, empty without one. The last cell is a lake cell, a hollow, the edge
## of its ground (water before the ash, lava before any other ground) or a
## length limit.
func trace(generator: TerracedWorldGenerator, region: Vector2i, lava: bool = false) -> Array:
	return _trace(generator,region,lava).cells

func _trace(generator: TerracedWorldGenerator, region: Vector2i, lava: bool = false) -> Dictionary:
	var memo := _lava_traces if lava else _traces
	var cached: Variant = _claim(memo,region)
	if cached!=null: return cached
	var record: Variant = _spring_run(generator,region,lava)
	_publish(memo,region,record)
	return record

func _spring_run(generator: TerracedWorldGenerator, region: Vector2i, lava: bool) -> Dictionary:
	# Own field: traces read terrain levels only, never the carved bed.
	var field := TerracedWorldGenerator.Field.new(generator)
	return _run(field,_spring(field,region,lava),lava,{},"%s%d,%d" % ["l" if lava else "w",region.x,region.y])

## The trace of a torrent region's spring (empty without one).
func _torrent_trace(generator: TerracedWorldGenerator, torrent_region: Vector2i) -> Dictionary:
	var cached: Variant = _claim(_torrent_traces,torrent_region)
	if cached!=null: return cached
	var record: Variant = _torrent_run(generator,torrent_region)
	_publish(_torrent_traces,torrent_region,record)
	return record

func _torrent_run(generator: TerracedWorldGenerator, torrent_region: Vector2i) -> Dictionary:
	var field := TerracedWorldGenerator.Field.new(generator)
	return _run(field,_torrent_spring(field,torrent_region),false,{},"t%d,%d" % [torrent_region.x,torrent_region.y],true)

## The traces springing in a region: its water and lava springs' and those
## of the depth forms there (TerrainDepths.springs; one per spring cell, the
## first form's, so a trace's key names one trace). The torrents have their
## own regions (_torrent_trace).
func _records(generator: TerracedWorldGenerator, region: Vector2i) -> Array:
	var result := [_trace(generator,region,false),_trace(generator,region,true)]
	var seen := {}
	for spring: Array in generator.depth_sites().springs(generator,region):
		if seen.has(spring[0]): continue
		seen[spring[0]] = true
		result.append(_site_trace(generator,spring))
	return result

## The trace of a depth form's spring [cell, form centre, radius to keep
## out of]: an outflow starts beside its lake, whose water cells it keeps
## out of, so it runs away from it.
func _site_trace(generator: TerracedWorldGenerator, spring: Array) -> Dictionary:
	var start: Vector2i = spring[0]
	var cached: Variant = _claim(_site_traces,start)
	if cached!=null: return cached
	var record: Variant = _site_run(generator,spring)
	_publish(_site_traces,start,record)
	return record

func _site_run(generator: TerracedWorldGenerator, spring: Array) -> Dictionary:
	var start: Vector2i = spring[0]
	var field := TerracedWorldGenerator.Field.new(generator)
	var blocked := {}
	var avoid := float(spring[2])
	if avoid>0.0:
		var centre: Vector2 = spring[1]
		var middle := Vector2i(floori(centre.x/field.metres),floori(centre.y/field.metres))
		var reach := ceili(avoid/field.metres)+1
		for dy in range(-reach,reach+1):
			for dx in range(-reach,reach+1):
				if field.is_water(middle.x+dx,middle.y+dy): blocked[middle+Vector2i(dx,dy)] = true
	return _run(field,start,false,blocked,"s%d,%d" % [start.x,start.y])

## A trace from `spring` (NONE: empty) the way the terrain leads it
## (TerrainStreamRoute.next), cells in `blocked` kept out of: {key (stable
## per spring), cells, floors (per cell the ground level its bed is cut
## from: the lowest of the trace's last TerrainStreamRoute.BRIDGE_CELLS
## cells, so the bed never rises where the way crosses a low rise), hollow
## (ends outside a lake: in a pond), lava, torrent, and how its water counts
## in a cell's volume: start and weight per cell}, read-only. A trace that
## has run its length (or a brook in the desert) ends on the next cell that
## is not cut through a rise, so the water of a trace sharing its bed never
## climbs out of it.
func _run(field: TerracedWorldGenerator.Field, spring: Vector2i, lava: bool, blocked: Dictionary, key: String, torrent: bool = false) -> Dictionary:
	var cells := []
	var floors := []
	var limit := (LAVA_MAX_CELLS if lava else (TORRENT_CELLS if torrent else MAX_CELLS))-TerrainStreamRoute.BRIDGE_CELLS
	if spring!=NONE and not blocked.has(spring):
		var at := spring
		var levels := []
		var desert := 0
		while true:
			var level := field.terrain_level(at.x,at.y)
			levels.append(level)
			var floor := level
			for k in range(maxi(levels.size()-1-TerrainStreamRoute.BRIDGE_CELLS,0),levels.size()): floor = mini(floor,levels[k])
			cells.append(at)
			floors.append(floor)
			desert = desert+1 if field.climate(at.x,at.y)==DESERT else 0
			var spent := cells.size()>=limit or (desert>=DESERT_CELLS and not torrent and not lava)
			if field.is_water(at.x,at.y) or (spent and floor==level) or cells.size()>=limit+TerrainStreamRoute.BRIDGE_CELLS: break
			at = TerrainStreamRoute.next(field,_salt,at,lava,blocked)
			if at==NONE: break
		# The hard cap can stop a trace inside a cut rise: drop that unfinished
		# cut so the trace ends on a cell at its own ground level.
		while cells.size()>1 and int(floors[-1])<int(levels[cells.size()-1]):
			cells.pop_back()
			floors.pop_back()
		if not lava and cells.size()<MIN_CELLS:
			cells = []
			floors = []
	var end: Vector2i = cells[-1] if not cells.is_empty() else NONE
	var record := {"key":key,"cells":cells,"floors":floors,"hollow":end!=NONE and not field.is_water(end.x,end.y),"lava":lava,"torrent":torrent,
		"start":TORRENT_START if torrent else 0,"weight":TORRENT_WEIGHT if torrent else 1}
	record.make_read_only()
	return record

## The traces that can pass through the region holding `at` (every spring
## within reach: water, lava, depth forms and torrents), empty ones left out:
## [{key, cells, hollow, lava, ...}, ...] (TerrainWater re-routes them).
func traces_around(generator: TerracedWorldGenerator, at: Vector2i) -> Array:
	return _reaching(generator,region_of(at))

## A region's water spring (SPRING_TRIES cells, high enough, not in
## NO_SPRING climates) or lava spring (LAVA_TRIES cells on ash), or NONE.
func _spring(field: TerracedWorldGenerator.Field, region: Vector2i, lava: bool) -> Vector2i:
	var salt := _salt^LAVA_SALT if lava else _salt
	if hash01(region,salt^SPRING_SALT)>=(LAVA_CHANCE if lava else SPRING_CHANCE): return NONE
	var best := NONE
	var best_level := (LAVA_MIN_STEPS if lava else SPRING_MIN_STEPS)-1
	for i in range(LAVA_TRIES if lava else SPRING_TRIES):
		# Two hashes per try: x and z inside the region.
		var offset := Vector2i(mini(int(hash01(region,salt+i*2+1)*REGION_CELLS),REGION_CELLS-1),
			mini(int(hash01(region,salt+i*2+2)*REGION_CELLS),REGION_CELLS-1))
		var at := region*REGION_CELLS+offset
		# The cheap climate test first: most regions hold no ash.
		if lava and not lava_ground(field,at): continue
		var level := field.terrain_level(at.x,at.y)
		if level<=best_level or field.is_water(at.x,at.y): continue
		if lava or not NO_SPRING.has(field.climate(at.x,at.y)):
			best = at
			best_level = level
	return best

## A torrent region's spring: the highest of TORRENT_TRIES hashed cells, high
## enough and not in NO_SPRING climates, or NONE.
func _torrent_spring(field: TerracedWorldGenerator.Field, torrent_region: Vector2i) -> Vector2i:
	var salt := _salt^TORRENT_SALT
	if hash01(torrent_region,salt^SPRING_SALT)>=TORRENT_CHANCE: return NONE
	var best := NONE
	var best_level := TORRENT_MIN_STEPS-1
	for i in range(TORRENT_TRIES):
		var offset := Vector2i(mini(int(hash01(torrent_region,salt+i*2+1)*TORRENT_REGION_CELLS),TORRENT_REGION_CELLS-1),
			mini(int(hash01(torrent_region,salt+i*2+2)*TORRENT_REGION_CELLS),TORRENT_REGION_CELLS-1))
		var at := torrent_region*TORRENT_REGION_CELLS+offset
		var level := field.terrain_level(at.x,at.y)
		if level<=best_level or field.is_water(at.x,at.y) or NO_SPRING.has(field.climate(at.x,at.y)): continue
		if not TerrainStreamRoute.own_ground(field,at,false): continue
		best = at
		best_level = level
	return best

## Whether lava may lie on a cell: inner ash (_inner_ash), no water, clear
## of the spawn.
static func lava_ground(field: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
	return _inner_ash(field,at) and not field.is_water(at.x,at.y) and not _near_spawn(field,at)

## Whether a cell and its eight neighbours are ash.
static func _inner_ash(field: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
	for dy in range(-1,2):
		for dx in range(-1,2):
			if field.climate(at.x+dx,at.y+dy)!=TerrainAsh.BIOME: return false
	return true

## Whether a cell's centre lies within LAVA_SPAWN_CLEAR of the spawn.
static func _near_spawn(field: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
	return TerracedWorldGenerator.from_spawn((Vector2(at)+Vector2(0.5,0.5))*field.metres)<LAVA_SPAWN_CLEAR

## Deterministic value in [0, 1] of a cell and a salt (TerrainBare's hash
## constants, integer lattice).
static func hash01(at: Vector2i, salt: int) -> float:
	var qx := ((at.x^salt)&TerrainBare.MASK)*TerrainBare.HASH_X&TerrainBare.MASK
	var qy := ((at.y+salt)&TerrainBare.MASK)*TerrainBare.HASH_Y&TerrainBare.MASK
	return float(((qx^qy)*TerrainBare.HASH_X)&TerrainBare.MASK)*TerrainBare.HASH_SCALE

## A cell's level with the stream beds cut in (Field.level memoises it): a
## stream cell's bed, unless it lies in water (a mouth keeps the lake's bed;
## a bed at or below the water's level holds the lake's water,
## Field.holds_lake). Banks (user 2026-09-29: angular overflow; 2026-10-01:
## at a cascade the lower cell's bank stood level with the bed above it and
## the water spread onto it): dry ground at or below a neighbouring bed (its
## eight neighbours) rises a step above the highest such bed, so a stream's
## water never runs out flat onto ground level with it and never hangs over
## lower ground beside it; and no dry ground within BANK_REACH cells of a
## bed lies exactly at that bed's level (it rises a step), so the smoothed
## terrain never joins a bed to a terrace by a level ledge. Inside a region
## without streams no cell lies that near a bed.
static func level_of(field: TerracedWorldGenerator.Field, x: int, y: int) -> int:
	var own := field.terrain_level(x,y)
	var cells := cells_of(field,x,y)
	if cells.has(Vector2i(x,y)): return own if field.is_water(x,y) else bed_of(field,x,y)
	if (cells.is_empty() and not region_edge(x,y)) or field.is_water(x,y): return own
	var bank := own
	var beds := {}
	for dy in range(-BANK_REACH,BANK_REACH+1):
		for dx in range(-BANK_REACH,BANK_REACH+1):
			if (dx==0 and dy==0) or field.stream_info(x+dx,y+dy).is_empty() or field.is_water(x+dx,y+dy): continue
			var bed := bed_of(field,x+dx,y+dy)
			beds[bed] = true
			if bed>=own and maxi(absi(dx),absi(dy))==1: bank = maxi(bank,bed+TerracedWorldGenerator.BED_STEPS)
	while beds.has(bank): bank += TerracedWorldGenerator.BED_STEPS
	return bank

## The bed of a stream cell (steps): BED_STEPS (lava: LAVA_BED_STEPS) below
## its terrain, basins sunk to their centre's.
static func bed_of(field: TerracedWorldGenerator.Field, x: int, y: int) -> int:
	var info := field.stream_info(x,y)
	return int(info.get("bed",field.terrain_level(x,y)-(TerracedWorldGenerator.LAVA_BED_STEPS if info.has("lava") else TerracedWorldGenerator.BED_STEPS)))

## The torrent region of a cell.
static func torrent_region_of(at: Vector2i) -> Vector2i:
	return Vector2i(floori(float(at.x)/TORRENT_REGION_CELLS),floori(float(at.y)/TORRENT_REGION_CELLS))

## The stream region of a cell.
static func region_of(at: Vector2i) -> Vector2i:
	return Vector2i(floori(float(at.x)/REGION_CELLS),floori(float(at.y)/REGION_CELLS))

## Whether a cell lies on its stream region's rim (a cell within BANK_REACH
## belongs to another region).
static func region_edge(x: int, y: int) -> bool:
	var local := Vector2i(posmod(x,REGION_CELLS),posmod(y,REGION_CELLS))
	return mini(local.x,local.y)<BANK_REACH or maxi(local.x,local.y)>=REGION_CELLS-BANK_REACH

## The stream cells of the region holding a cell, memoised in the field (so
## its hot path skips the network's lock).
static func cells_of(field: TerracedWorldGenerator.Field, x: int, y: int) -> Dictionary:
	var region := region_of(Vector2i(x,y))
	var cells: Variant = field.stream_regions.get(region)
	if cells==null:
		cells = field.owner.stream_network().region_cells(field.owner,Vector2i(x,y))
		field.stream_regions[region] = cells
	return cells
