class_name TerrainStreams
extends RefCounted
## Streams (A4.7, alpha-plan §3.2 "Streams approach" and "Streams build",
## user 2026-09-29): regional traces. Every 64 m region may hold one spring
## on high ground (none in deserts); from it the water runs cell by cell to
## the lowest neighbour not yet visited (lower terrace level first, then
## lower continuous height plus a small hashed meander). On a flat terrace it
## may run on at the same level (up to FLAT_CELLS) to find the next edge down;
## it ends at a lake, in a hollow or at the length limit. A trace
## depends on its region only, so every chunk that asks sees the same
## streams; traces that meet share their cells and edges (a merged stream is
## wider).
## The generator cuts stream cells one 0.25 m step into the ground (the bed);
## basins widen it (user 2026-09-29, "water bodies connected"): where a
## stream ends in a hollow, and at the foot of every fall of FALL_BASIN_STEPS
## or more (a plunge pool; also under falls stacked cell after cell that
## drop that far only together, user 2026-10-01), the cells around sink to
## the bed, so one water surface fills stream and basin.
## TerrainContourStream fills the bed with water, its cascades and
## waterfalls.
## Lava (fragment mobs, user 2026-09-30: "look at how the water does it")
## is a second liquid on the same traces: the ash fields have their own
## springs, and a lava trace stays inside its field (on cells whose eight
## neighbours are ash too, so a rim of cracked ash always surrounds the lava;
## it ends before other ground or water), runs at most LAVA_MAX_CELLS and
## always ends in a lava lake, a wider, rounded basin (the user wanted real
## lakes in hollows of uneven ground). Its cells carry `lava`; the generator
## sinks their bed deeper (TerracedWorldGenerator.LAVA_BED_STEPS). Water
## never enters the ash: a water trace ends before it in a basin.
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
## Trace length limits (cells): shorter traces are dropped, longer ones end.
const MIN_CELLS := 6
const MAX_CELLS := 64
## Most cells a trace runs on one level in a row before it ends there.
const FLAT_CELLS := 16
## Regions around a region whose springs can reach it (a trace runs at most
## MAX_CELLS - 1 cells from a spring inside its own region, so it ends at most
## REACH regions away, with a cell to spare for a basin's rim: _basins).
## LAVA_MAX_CELLS + LAVA_LAKE_CELLS must stay within MAX_CELLS.
const REACH := (MAX_CELLS+REGION_CELLS-1)/REGION_CELLS
## Meander: hashed height offset (m) added to the next-cell choice; on one
## level, going on straight counts this much (m) lower, so a trace crossing
## a flat terrace does not loop.
const MEANDER_METRES := 0.6
const MOMENTUM_METRES := 0.5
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
## Lava springs: the highest inner-ash cell (_lava_ground) of LAVA_TRIES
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
var _regions := {}
var _lock := Mutex.new()

## The generator is passed per call (no reference back to it, so the two
## never hold each other).
static func create(salt: int) -> TerrainStreams:
	var result := TerrainStreams.new()
	result._salt = salt&TerrainBare.MASK
	return result

## Stream cells of the region holding `at`: Vector2i -> {count (traces
## through it; basin cells count as one), out / in: {neighbour: traces along
## that edge}, in basins bed (the absolute bed level, steps), centres (the
## stream cells whose basin the cell lies in: it holds water while one of
## them does, TerrainWater) and pour (the direction a fall pours in,
## Vector2i; absent in a still basin), and lava (true) on lava cells}. A
## trace's
## last cell in a lake counts too (the mouth, user 2026-09-30: the stream
## reaches the lake's water instead of stopping at a sand strip): its bed
## lies below the lake's surface. Memoised and read-only: shared by every
## worker.
func region_cells(generator: TerracedWorldGenerator, at: Vector2i) -> Dictionary:
	var region := region_of(at)
	_lock.lock()
	var cached: Variant = _regions.get(region)
	_lock.unlock()
	if cached!=null: return cached
	var result := {}
	var low := region*REGION_CELLS
	var area := Rect2i(low,Vector2i(REGION_CELLS,REGION_CELLS))
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			for record: Dictionary in _records(generator,region+Vector2i(dx,dy)):
				var lava := bool(record.lava)
				var cells: Array = record.cells
				for i in range(cells.size()):
					var cell: Vector2i = cells[i]
					var last := i==cells.size()-1
					if not area.has_point(cell): continue
					var info: Dictionary = result.get(cell,{"count":0,"out":{},"in":{}})
					info.count += 1
					if i>0: info.in[cells[i-1]] = int(info.in.get(cells[i-1],0))+1
					if not last: info.out[cells[i+1]] = int(info.out.get(cells[i+1],0))+1
					if lava: info.lava = true
					result[cell] = info
	_basins(generator,region,area,result)
	for info: Dictionary in result.values():
		(info.in as Dictionary).make_read_only()
		(info.out as Dictionary).make_read_only()
		if info.has("centres"): (info.centres as Array).make_read_only()
		info.make_read_only()
	result.make_read_only()
	_lock.lock()
	_regions[region] = result
	_lock.unlock()
	return result

## The basins of the traces that can reach a region, into its cells: at the
## end of a trace in a hollow (every lava trace's end: its lake) and at the
## foot of each fall.
func _basins(generator: TerracedWorldGenerator, region: Vector2i, area: Rect2i, result: Dictionary) -> void:
	var field: TerracedWorldGenerator.Field = null
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			for record: Dictionary in _records(generator,region+Vector2i(dx,dy)):
				var lava := bool(record.lava)
				var near := area.grow(LAVA_LAKE_CELLS if lava else BASIN_CELLS)
				var cells: Array = record.cells
				var reaches := false
				for cell: Vector2i in cells: reaches = reaches or near.has_point(cell)
				if not reaches: continue
				if field==null: field = TerracedWorldGenerator.Field.new(generator)
				# The drop (steps) of the falls stacked right above a cell.
				var stacked := 0
				# Whether the cell above got a pool of its own.
				var pooled := false
				for i in range(cells.size()):
					var cell: Vector2i = cells[i]
					var above: Vector2i = cells[i-1] if i>0 else cell
					var drop := field.terrain_level(above.x,above.y)-field.terrain_level(cell.x,cell.y)
					# A tall fall has its own pool: the stack starts anew below it.
					stacked = stacked+drop if drop>=FALL_STEPS and drop<FALL_BASIN_STEPS else 0
					var last := i==cells.size()-1
					var onward: Vector2i = cell if last else cells[i+1]
					var stack_foot := stacked>=FALL_BASIN_STEPS and field.terrain_level(cell.x,cell.y)-field.terrain_level(onward.x,onward.y)<FALL_STEPS
					var lake := last and (lava or bool(record.hollow))
					var pool := (drop>=FALL_BASIN_STEPS or stack_foot or lake) and not field.is_water(cell.x,cell.y)
					if pool and near.has_point(cell): _basin(field,cell,cell-above,pooled,lava,lake and lava,area,result)
					pooled = pool

## One basin around `centre` into the region's cells; `pour` the direction
## its fall pours in (ZERO: a still basin). Under a pool (`under_pool`: the
## cell above has its own) the basin keeps off the cells beside that pool,
## so the upper pool's water has a bank there and falls over its lip only.
## Lava basins lie on lava ground
## only (_lava_ground), water basins never on ash; a lava lake (`lake`) is
## wider and rounded.
func _basin(field: TerracedWorldGenerator.Field, centre: Vector2i, pour: Vector2i, under_pool: bool, lava: bool, lake: bool, area: Rect2i, result: Dictionary) -> void:
	var floor := field.terrain_level(centre.x,centre.y)
	var bed := floor-(TerracedWorldGenerator.LAVA_BED_STEPS if lava else TerracedWorldGenerator.BED_STEPS)
	var reach := LAVA_LAKE_CELLS if lake else BASIN_CELLS
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var at := centre+Vector2i(dx,dy)
			if not area.has_point(at) or field.is_water(at.x,at.y): continue
			if under_pool and at!=centre and maxi(absi(dx+pour.x),absi(dy+pour.y))<=1: continue
			var own_ground := _lava_ground(field,at) if lava else field.climate(at.x,at.y)!=TerrainAsh.BIOME
			if not own_ground or (lake and not _lake_cell(dx,dy,at)): continue
			var level := field.terrain_level(at.x,at.y)
			if level<floor or level>floor+BASIN_RISE: continue
			var info: Dictionary = result.get(at,{"count":1,"out":{},"in":{}})
			# A trace above the floor keeps its own bed, so it never runs
			# uphill out of the basin; it falls into it instead.
			if not basin_only(info) and level>floor: continue
			info.bed = mini(int(info.get("bed",bed)),bed)
			if pour!=Vector2i.ZERO: info.pour = pour
			if lava: info.lava = true
			var centres: Array = info.get("centres",[])
			if not centres.has(centre): centres.append(centre)
			info.centres = centres
			result[at] = info

## Whether a stream cell is only a basin's (no trace runs through it).
static func basin_only(info: Dictionary) -> bool:
	return (info.in as Dictionary).is_empty() and (info.out as Dictionary).is_empty()

## Whether offset (dx, dy) of a lava lake's centre (cell `at`) belongs to the
## lake: inside the rounded outline, the outermost ring thinned by hash.
func _lake_cell(dx: int, dy: int, at: Vector2i) -> bool:
	var reach := dx*dx+dy*dy
	if reach>LAVA_LAKE_REACH_SQ: return false
	return reach<LAVA_LAKE_REACH_SQ or hash01(at,_salt^LAVA_SALT)>=LAVA_LAKE_THIN

## The trace of a region's water (or `lava`) spring: cells from the spring
## down, empty without one. The last cell is a lake cell, a hollow, the edge
## of its ground (water before the ash, lava before any other ground) or a
## length limit.
func trace(generator: TerracedWorldGenerator, region: Vector2i, lava: bool = false) -> Array:
	return _trace(generator,region,lava).cells

func _trace(generator: TerracedWorldGenerator, region: Vector2i, lava: bool = false) -> Dictionary:
	var memo := _lava_traces if lava else _traces
	_lock.lock()
	var cached: Variant = memo.get(region)
	_lock.unlock()
	if cached!=null: return cached
	# Own field: traces read terrain levels only, never the carved bed.
	var field := TerracedWorldGenerator.Field.new(generator)
	var record := _run(field,_spring(field,region,lava),lava,{},"%s%d,%d" % ["l" if lava else "w",region.x,region.y])
	_lock.lock()
	memo[region] = record
	_lock.unlock()
	return record

## The traces springing in a region: its water and lava springs' and those
## of the depth forms there (TerrainDepths.springs; one per spring cell, the
## first form's, so a trace's key names one trace).
func _records(generator: TerracedWorldGenerator, region: Vector2i) -> Array:
	var result := [_trace(generator,region,false),_trace(generator,region,true)]
	var seen := {}
	for spring: Array in generator.depth_sites().springs(generator,region):
		if seen.has(spring[0]): continue
		seen[spring[0]] = true
		result.append(_site_trace(generator,spring))
	return result

## The trace of a depth form's spring [cell, form centre, radius to keep
## out of]: an outflow starts beside its lake, whose water cells count as
## visited, so it runs away from it.
func _site_trace(generator: TerracedWorldGenerator, spring: Array) -> Dictionary:
	var start: Vector2i = spring[0]
	_lock.lock()
	var cached: Variant = _site_traces.get(start)
	_lock.unlock()
	if cached!=null: return cached
	var field := TerracedWorldGenerator.Field.new(generator)
	var visited := {}
	var avoid := float(spring[2])
	if avoid>0.0:
		var centre: Vector2 = spring[1]
		var middle := Vector2i(floori(centre.x/field.metres),floori(centre.y/field.metres))
		var reach := ceili(avoid/field.metres)+1
		for dy in range(-reach,reach+1):
			for dx in range(-reach,reach+1):
				if field.is_water(middle.x+dx,middle.y+dy): visited[middle+Vector2i(dx,dy)] = true
	var record := _run(field,start,false,visited,"s%d,%d" % [start.x,start.y])
	_lock.lock()
	_site_traces[start] = record
	_lock.unlock()
	return record

## A trace from `spring` (NONE: empty) down its lowest neighbours, cells in
## `visited` excluded: {key (stable per spring), cells, hollow (ends in a
## hollow), lava}, read-only.
func _run(field: TerracedWorldGenerator.Field, spring: Vector2i, lava: bool, visited: Dictionary, key: String) -> Dictionary:
	var cells := []
	var hollow := false
	var limit := LAVA_MAX_CELLS if lava else MAX_CELLS
	if spring!=NONE and not visited.has(spring):
		var at := spring
		visited[at] = true
		var flat := 0
		cells.append(at)
		while cells.size()<limit:
			var heading: Vector2i = at-(cells[-2] as Vector2i) if cells.size()>1 else Vector2i.ZERO
			var next := _next(field,at,visited,heading)
			# A liquid ends where its ground ends, as in a hollow.
			var own_ground := next!=NONE and (_lava_ground(field,next) if lava else field.climate(next.x,next.y)!=TerrainAsh.BIOME)
			if not own_ground:
				hollow = true
				break
			flat = flat+1 if field.terrain_level(next.x,next.y)==field.terrain_level(at.x,at.y) else 0
			if flat>FLAT_CELLS: break
			cells.append(next)
			visited[next] = true
			at = next
			if field.is_water(at.x,at.y): break
		if not lava and cells.size()<MIN_CELLS: cells = []
	var record := {"key":key,"cells":cells,"hollow":hollow,"lava":lava}
	record.make_read_only()
	return record

## The traces that can pass through the region holding `at` (every spring
## within REACH regions: water, lava and depth forms), empty ones left out:
## [{key, cells, hollow, lava}, ...] (TerrainWater re-routes them).
func traces_around(generator: TerracedWorldGenerator, at: Vector2i) -> Array:
	var region := region_of(at)
	var result := []
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			for record: Dictionary in _records(generator,region+Vector2i(dx,dy)):
				if not (record.cells as Array).is_empty(): result.append(record)
	return result

## The lowest neighbour not visited and not above the cell, or NONE; going
## on along `heading` is favoured.
func _next(field: TerracedWorldGenerator.Field, at: Vector2i, visited: Dictionary, heading: Vector2i) -> Vector2i:
	var best := NONE
	var best_level := field.terrain_level(at.x,at.y)
	var best_height := INF
	for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
		var other := at+dir
		if visited.has(other): continue
		var level := field.terrain_level(other.x,other.y)
		var height := field.height(other.x,other.y)+meander(other)-(MOMENTUM_METRES if dir==heading else 0.0)
		if level<best_level or (level==best_level and height<best_height):
			best = other
			best_level = level
			best_height = height
	return best

func meander(at: Vector2i) -> float:
	return (hash01(at,_salt)-0.5)*MEANDER_METRES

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
		if lava and not _lava_ground(field,at): continue
		var level := field.terrain_level(at.x,at.y)
		if level<=best_level or field.is_water(at.x,at.y): continue
		if lava or not NO_SPRING.has(field.climate(at.x,at.y)):
			best = at
			best_level = level
	return best

## Whether lava may lie on a cell: inner ash (_inner_ash), no water, clear
## of the spawn.
static func _lava_ground(field: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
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
