extends SceneTree
## Terrain v6 generator and its water (A4.7 phase-end test, user 2026-09-30:
## "terrain + water"), headless, on the generator's data only: a seed gives
## the same world every time, heights stay under the edit limit, the spawn is
## open and not boxed in, and the water is connected: every stream runs
## downhill into a lake, a basin or its length limit, every tall fall and
## every stack of falls has a plunge pool, every dry cell stands above the
## beds of the stream cells
## round it and level with no bed within two cells (so no water spills flat
## onto a bank, hangs over lower ground beside its bed or reaches a terrace
## along a level ledge); a stream reaching a lake keeps
## its mouth cell there (user 2026-09-30: one surface where they meet).

const SEEDS := ["1","2","3"]
## Cells checked per seed: a square of AREA_CELLS around the spawn; the
## determinism check compares SAME_CELLS of it with a second generator.
const AREA_CELLS := 128
const SAME_CELLS := 48
## The spawn's walkable area (cells joined by steps of at most CLIMB_STEPS,
## a jump) must hold at least OPEN_CELLS around it.
const CLIMB_STEPS := 4
const OPEN_CELLS := 1000
## Stream regions round the spawn's whose traces are read for stacked falls.
const STACK_REGIONS := 6

var checks := 0
var failures := 0
## Streams reaching a lake, and plunge pools under stacked falls, over all
## seeds (their checks must not pass vacuously).
var mouths_total := 0
var stacks_total := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	for seed_text: String in SEEDS:
		var generator := _generator(seed_text)
		var field := TerracedWorldGenerator.Field.new(generator)
		var low := Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()))-Vector2i.ONE*(AREA_CELLS/2)
		var area := Rect2i(low,Vector2i.ONE*AREA_CELLS)
		_same_world(seed_text,generator,field,area)
		_heights(seed_text,field,area)
		_spawn(seed_text,generator,field)
		_streams(seed_text,generator,field,area)
		_stacks(seed_text,generator,field)
		_banks(seed_text,field,area)
	check(_generator("1").identity()!=_generator("2").identity(),"Different seeds give different generator identities")
	check(mouths_total>0,"Streams reach lakes on the test seeds (%d mouths)" % mouths_total)
	check(stacks_total>0,"Stacked falls end in plunge pools on the test seeds (%d)" % stacks_total)
	print("TERRAIN V6 TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _generator(seed_text: String) -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)

## A second generator of the same seed, read in the opposite order, gives the
## same identity, levels and kinds.
func _same_world(seed_text: String, generator: TerracedWorldGenerator, field: TerracedWorldGenerator.Field, area: Rect2i) -> void:
	var other := _generator(seed_text)
	check(other.identity()==generator.identity(),"Seed %s: same identity from a second generator" % seed_text)
	var other_field := TerracedWorldGenerator.Field.new(other)
	var differ := 0
	for y in range(area.end.y-1,area.end.y-1-SAME_CELLS,-1):
		for x in range(area.end.x-1,area.end.x-1-SAME_CELLS,-1):
			var a := other_field.cell(x,y)
			var b := field.cell(x,y)
			if a.level!=b.level or a.kind!=b.kind or a.has("stream")!=b.has("stream"): differ += 1
	check(differ==0,"Seed %s: a second generator gives the same cells (%d differ)" % [seed_text,differ])

func _heights(seed_text: String, field: TerracedWorldGenerator.Field, area: Rect2i) -> void:
	var highest := 0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x): highest = maxi(highest,field.level(x,y))
	check(highest<=TerrainEdits.MAX_HEIGHT,"Seed %s: terrain stays under the edit limit (highest %d steps)" % [seed_text,highest])

## The spawn spot is open dry ground, no landmark stands near it, and it
## is not boxed in by cliffs or water (within a square of AREA_CELLS around
## it).
func _spawn(seed_text: String, generator: TerracedWorldGenerator, field: TerracedWorldGenerator.Field) -> void:
	var spot := TerrainSpots.near(generator,TerracedWorldGenerator.SPAWN)
	check(spot!=TerracedWorldGenerator.SPAWN,"Seed %s: an open spawn spot exists" % seed_text)
	var start := Vector2i(floori(spot.x/generator.cell_metres()),floori(spot.z/generator.cell_metres()))
	var info := field.cell(start.x,start.y)
	check(info.kind=="ground" and not info.has("stream"),"Seed %s: the spawn stands on dry ground, off streams" % seed_text)
	var sites := generator.landmark_sites()
	var origin := Vector2(TerracedWorldGenerator.SPAWN.x,TerracedWorldGenerator.SPAWN.z)
	var region := Vector2i(floori(origin.x/generator.cell_metres()/TerrainLandmarks.REGION_CELLS),floori(origin.y/generator.cell_metres()/TerrainLandmarks.REGION_CELLS))
	var crowded := 0
	for landmark: Dictionary in sites.near(generator,region,{}):
		var centre: Vector2 = landmark.centre
		if centre.distance_to(origin)-float(landmark.reach)<TerrainLandmarks.SPAWN_CLEAR: crowded += 1
	check(crowded==0,"Seed %s: no landmark within %.0f m of the spawn" % [seed_text,TerrainLandmarks.SPAWN_CLEAR])
	var reach := Rect2i(start-Vector2i.ONE*(AREA_CELLS/2),Vector2i.ONE*AREA_CELLS)
	var open := {start:true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
			var next := at+dir
			if open.has(next) or not reach.has_point(next) or field.is_deep(next.x,next.y): continue
			if absi(field.level(next.x,next.y)-field.level(at.x,at.y))>CLIMB_STEPS: continue
			open[next] = true
			queue.append(next)
	check(open.size()>=OPEN_CELLS,"Seed %s: the spawn opens onto %d walkable cells (at least %d)" % [seed_text,open.size(),OPEN_CELLS])

## Every trace springing in the area's regions runs downhill (terrain and
## bed), ends in a lake (its last cell there part of the stream: the mouth),
## a basin in a hollow or at a limit, and has a plunge pool below every fall
## of TerrainStreams.FALL_BASIN_STEPS or more.
func _streams(seed_text: String, generator: TerracedWorldGenerator, field: TerracedWorldGenerator.Field, area: Rect2i) -> void:
	var network := generator.stream_network()
	var first := Vector2i(floori(float(area.position.x)/TerrainStreams.REGION_CELLS),floori(float(area.position.y)/TerrainStreams.REGION_CELLS))
	var last := Vector2i(floori(float(area.end.x-1)/TerrainStreams.REGION_CELLS),floori(float(area.end.y-1)/TerrainStreams.REGION_CELLS))
	var traces := 0
	var uphill := 0
	var unpooled := 0
	var dry_ends := 0
	var pools := 0
	var mouths := 0
	var cut_mouths := 0
	for ry in range(first.y,last.y+1):
		for rx in range(first.x,last.x+1):
			var cells := network.trace(generator,Vector2i(rx,ry))
			if cells.is_empty(): continue
			traces += 1
			var visited := {}
			for at: Vector2i in cells: visited[at] = true
			for i in range(1,cells.size()):
				var above: Vector2i = cells[i-1]
				var at: Vector2i = cells[i]
				if field.is_water(at.x,at.y): continue
				if field.terrain_level(at.x,at.y)>field.terrain_level(above.x,above.y) or field.level(at.x,at.y)>field.level(above.x,above.y): uphill += 1
				if field.terrain_level(above.x,above.y)-field.terrain_level(at.x,at.y)>=TerrainStreams.FALL_BASIN_STEPS:
					if field.stream_info(at.x,at.y).has("bed"): pools += 1
					else: unpooled += 1
			var end: Vector2i = cells[-1]
			if field.is_water(end.x,end.y):
				mouths += 1
				if field.stream(end.x,end.y)==0: cut_mouths += 1
			if not field.is_water(end.x,end.y) and cells.size()<TerrainStreams.MAX_CELLS and _hollow(field,end,visited) and not field.stream_info(end.x,end.y).has("bed"): dry_ends += 1
	check(traces>0,"Seed %s: streams run through the area (%d traces)" % [seed_text,traces])
	check(uphill==0,"Seed %s: streams never run uphill (%d steps up)" % [seed_text,uphill])
	check(unpooled==0,"Seed %s: every tall fall has a plunge pool (%d with, %d without)" % [seed_text,pools,unpooled])
	check(dry_ends==0,"Seed %s: every stream ending in a hollow ends in a basin (%d without)" % [seed_text,dry_ends])
	check(cut_mouths==0,"Seed %s: every stream reaching a lake keeps its mouth cell (%d of %d cut)" % [seed_text,cut_mouths,mouths])
	mouths_total += mouths

## Falls stacked cell after cell (TerrainStreams.FALL_STEPS or more each)
## that drop TerrainStreams.FALL_BASIN_STEPS only together end in a plunge
## pool too (user 2026-10-01), on the traces springing within STACK_REGIONS
## regions of the spawn (they are rarer than tall falls).
func _stacks(seed_text: String, generator: TerracedWorldGenerator, field: TerracedWorldGenerator.Field) -> void:
	var network := generator.stream_network()
	var home := TerrainStreams.region_of(Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres())))
	var pools := 0
	var unpooled := 0
	for ry in range(home.y-STACK_REGIONS,home.y+STACK_REGIONS+1):
		for rx in range(home.x-STACK_REGIONS,home.x+STACK_REGIONS+1):
			var cells := network.trace(generator,Vector2i(rx,ry))
			var stacked := 0
			for i in range(1,cells.size()):
				var above: Vector2i = cells[i-1]
				var at: Vector2i = cells[i]
				var drop := field.terrain_level(above.x,above.y)-field.terrain_level(at.x,at.y)
				stacked = stacked+drop if drop>=TerrainStreams.FALL_STEPS and drop<TerrainStreams.FALL_BASIN_STEPS else 0
				var onward: Vector2i = cells[i+1] if i<cells.size()-1 else at
				# The stack's foot: the next cell falls no further.
				if drop>=TerrainStreams.FALL_BASIN_STEPS or stacked<TerrainStreams.FALL_BASIN_STEPS or field.is_water(at.x,at.y): continue
				if field.terrain_level(at.x,at.y)-field.terrain_level(onward.x,onward.y)>=TerrainStreams.FALL_STEPS: continue
				if field.stream_info(at.x,at.y).has("bed"): pools += 1
				else: unpooled += 1
	check(unpooled==0,"Seed %s: every stack of falls has a plunge pool (%d with, %d without)" % [seed_text,pools,unpooled])
	stacks_total += pools

## Whether a trace's last cell is a hollow: no neighbour off the trace lies at
## or below it.
func _hollow(field: TerracedWorldGenerator.Field, at: Vector2i, visited: Dictionary) -> bool:
	var own := field.terrain_level(at.x,at.y)
	for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
		var other := at+dir
		if not visited.has(other) and field.terrain_level(other.x,other.y)<=own: return false
	return true

## Banks (TerrainStreams.level_of): a dry cell beside a stream cell stands
## above that cell's bed (the water would run out flat onto it: angular
## overflow, user 2026-09-29), and no dry cell within BANK_REACH cells of a
## bed lies level with it.
func _banks(seed_text: String, field: TerracedWorldGenerator.Field, area: Rect2i) -> void:
	var flat := 0
	var example := ""
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if field.stream(x,y)>0 or field.holds_lake(x,y): continue
			for dy in range(-TerrainStreams.BANK_REACH,TerrainStreams.BANK_REACH+1):
				for dx in range(-TerrainStreams.BANK_REACH,TerrainStreams.BANK_REACH+1):
					if (dx==0 and dy==0) or field.stream(x+dx,y+dy)==0 or field.is_water(x+dx,y+dy): continue
					var bed := field.level(x+dx,y+dy)
					var beside := maxi(absi(dx),absi(dy))==1
					if bed==field.level(x,y) or (beside and bed>field.level(x,y)):
						flat += 1
						if example=="": example = " e.g. (%d, %d)" % [x,y]
	check(flat==0,"Seed %s: every dry cell stands above the beds beside it and level with none near it (%d%s)" % [seed_text,flat,example])
