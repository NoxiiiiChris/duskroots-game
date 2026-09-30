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
## or more (a plunge pool), the cells around sink to the bed, so one water
## surface fills stream and basin. TerrainContourStream fills the bed with
## water, its cascades and waterfalls.
## Pure and deterministic; traces and region indexes are memoised behind a
## mutex so streaming workers share them (a cache, not state: the server and
## every client compute the same).

const REGION_CELLS := 32
## Spring: the highest of SPRING_TRIES hashed cells of a region, at least
## SPRING_MIN_STEPS above the lakes, taken with SPRING_CHANCE ("medium").
const SPRING_TRIES := 4
const SPRING_MIN_STEPS := 12
const SPRING_CHANCE := 0.8
const NO_SPRING := ["desert"]
## Trace length limits (cells): shorter traces are dropped, longer ones end.
const MIN_CELLS := 6
const MAX_CELLS := 64
## Most cells a trace runs on one level in a row before it ends there.
const FLAT_CELLS := 16
## Regions around a region whose springs can reach it (a trace runs at most
## MAX_CELLS - 1 cells from a spring inside its own region, so it ends at most
## REACH regions away, with a cell to spare for a basin's rim: _basins).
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
## FALL_BASIN_STEPS or more gets one at its foot.
const BASIN_CELLS := 1
const BASIN_RISE := 2
const FALL_BASIN_STEPS := 4
const NONE := Vector2i(2147483647,2147483647)

var _salt := 0
## region -> {cells, hollow (ends in a hollow)}.
var _traces := {}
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
## that edge}, and in basins bed (the absolute bed level, steps) and pour (the
## direction a fall pours in, Vector2i; absent in a still basin)}. A trace's
## last cell in a lake counts too (the mouth, user 2026-09-30: the stream
## reaches the lake's water instead of stopping at a sand strip): its bed
## lies below the lake's surface. Memoised and read-only: shared by every
## worker.
func region_cells(generator: TerracedWorldGenerator, at: Vector2i) -> Dictionary:
	var region := Vector2i(floori(float(at.x)/REGION_CELLS),floori(float(at.y)/REGION_CELLS))
	_lock.lock()
	var cached: Variant = _regions.get(region)
	_lock.unlock()
	if cached!=null: return cached
	var result := {}
	var low := region*REGION_CELLS
	var area := Rect2i(low,Vector2i(REGION_CELLS,REGION_CELLS))
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var record := _trace(generator,region+Vector2i(dx,dy))
			var cells: Array = record.cells
			for i in range(cells.size()):
				var cell: Vector2i = cells[i]
				var last := i==cells.size()-1
				if not area.has_point(cell): continue
				var info: Dictionary = result.get(cell,{"count":0,"out":{},"in":{}})
				info.count += 1
				if i>0: info.in[cells[i-1]] = int(info.in.get(cells[i-1],0))+1
				if not last: info.out[cells[i+1]] = int(info.out.get(cells[i+1],0))+1
				result[cell] = info
	_basins(generator,region,area,result)
	for info: Dictionary in result.values():
		(info.in as Dictionary).make_read_only()
		(info.out as Dictionary).make_read_only()
		info.make_read_only()
	result.make_read_only()
	_lock.lock()
	_regions[region] = result
	_lock.unlock()
	return result

## The basins of the traces that can reach a region, into its cells: at the
## end of a trace in a hollow and at the foot of each fall.
func _basins(generator: TerracedWorldGenerator, region: Vector2i, area: Rect2i, result: Dictionary) -> void:
	var field: TerracedWorldGenerator.Field = null
	var near := area.grow(BASIN_CELLS)
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var record := _trace(generator,region+Vector2i(dx,dy))
			var cells: Array = record.cells
			for i in range(cells.size()):
				var cell: Vector2i = cells[i]
				if not near.has_point(cell): continue
				if field==null: field = TerracedWorldGenerator.Field.new(generator)
				var above: Vector2i = cells[i-1] if i>0 else cell
				var foot := i>0 and field.terrain_level(above.x,above.y)-field.terrain_level(cell.x,cell.y)>=FALL_BASIN_STEPS
				var end := i==cells.size()-1 and bool(record.hollow)
				if (foot or end) and not field.is_water(cell.x,cell.y): _basin(field,cell,cell-above,area,result)

## One basin around `centre` into the region's cells; `pour` the direction
## its fall pours in (ZERO: a still basin).
func _basin(field: TerracedWorldGenerator.Field, centre: Vector2i, pour: Vector2i, area: Rect2i, result: Dictionary) -> void:
	var floor := field.terrain_level(centre.x,centre.y)
	var bed := floor-TerracedWorldGenerator.BED_STEPS
	for dy in range(-BASIN_CELLS,BASIN_CELLS+1):
		for dx in range(-BASIN_CELLS,BASIN_CELLS+1):
			var at := centre+Vector2i(dx,dy)
			if not area.has_point(at) or field.is_water(at.x,at.y): continue
			var level := field.terrain_level(at.x,at.y)
			if level<floor or level>floor+BASIN_RISE: continue
			var info: Dictionary = result.get(at,{"count":1,"out":{},"in":{}})
			# A trace above the floor keeps its own bed, so it never runs
			# uphill out of the basin; it falls into it instead.
			var traced := not ((info.in as Dictionary).is_empty() and (info.out as Dictionary).is_empty())
			if traced and level>floor: continue
			info.bed = mini(int(info.get("bed",bed)),bed)
			if pour!=Vector2i.ZERO: info.pour = pour
			result[at] = info

## The trace of a region's spring: cells from the spring down, empty without
## one. The last cell is a lake cell, a hollow or a length limit.
func trace(generator: TerracedWorldGenerator, region: Vector2i) -> Array:
	return _trace(generator,region).cells

func _trace(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	_lock.lock()
	var cached: Variant = _traces.get(region)
	_lock.unlock()
	if cached!=null: return cached
	# Own field: traces read terrain levels only, never the carved bed.
	var field := TerracedWorldGenerator.Field.new(generator)
	var cells := []
	var spring := _spring(field,region)
	var hollow := false
	if spring!=NONE:
		var at := spring
		var visited := {at:true}
		var flat := 0
		cells.append(at)
		while cells.size()<MAX_CELLS:
			var heading: Vector2i = at-(cells[-2] as Vector2i) if cells.size()>1 else Vector2i.ZERO
			var next := _next(field,at,visited,heading)
			if next==NONE:
				hollow = true
				break
			flat = flat+1 if field.terrain_level(next.x,next.y)==field.terrain_level(at.x,at.y) else 0
			if flat>FLAT_CELLS: break
			cells.append(next)
			visited[next] = true
			at = next
			if field.is_water(at.x,at.y): break
		if cells.size()<MIN_CELLS: cells = []
	var record := {"cells":cells,"hollow":hollow}
	record.make_read_only()
	_lock.lock()
	_traces[region] = record
	_lock.unlock()
	return record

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

func _spring(field: TerracedWorldGenerator.Field, region: Vector2i) -> Vector2i:
	if hash01(region,_salt^SPRING_SALT)>=SPRING_CHANCE: return NONE
	var best := NONE
	var best_level := SPRING_MIN_STEPS-1
	for i in range(SPRING_TRIES):
		# Two hashes per try: x and z inside the region.
		var offset := Vector2i(mini(int(hash01(region,_salt+i*2+1)*REGION_CELLS),REGION_CELLS-1),
			mini(int(hash01(region,_salt+i*2+2)*REGION_CELLS),REGION_CELLS-1))
		var at := region*REGION_CELLS+offset
		var level := field.terrain_level(at.x,at.y)
		if level>best_level and not field.is_water(at.x,at.y) and not NO_SPRING.has(field.climate(at.x,at.y)):
			best = at
			best_level = level
	return best

## Deterministic value in [0, 1] of a cell and a salt (TerrainBare's hash
## constants, integer lattice).
static func hash01(at: Vector2i, salt: int) -> float:
	var qx := ((at.x^salt)&TerrainBare.MASK)*TerrainBare.HASH_X&TerrainBare.MASK
	var qy := ((at.y+salt)&TerrainBare.MASK)*TerrainBare.HASH_Y&TerrainBare.MASK
	return float(((qx^qy)*TerrainBare.HASH_X)&TerrainBare.MASK)*TerrainBare.HASH_SCALE
