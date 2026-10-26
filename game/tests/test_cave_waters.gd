extends SceneTree
## Cave waters (A4.8, user 2026-10-17/18), headless:
##   * the plan: the same seed, rift, tier and element give the same waters;
##     per tier and element the counts the user chose (lakes and springs
##     0-1 / 1 / 2, a hard cave's lava pool in its lower half, a water cave
##     one more of each and at least one lake, a flame cave lava pools and
##     lava springs and no water, a frost cave's lakes frozen); no lake, pool
##     or spring in a landing, no liquid in the arrival hall, the warden's
##     chamber (but for a flame boss hall's lava channel, CaveBossChannel,
##     not counted as a spring) or round the arrival and the way back; water
##     and lava apart.
##   * the floor the generator cuts of it: every dry cell walked to from the
##     arrival; lakes as surface lakes (their own water table, a rim to wade,
##     a deep middle in some); the cracked ash round every lava cell; frozen
##     lakes are ice; no river current in a cave.
##   * the cave keeps off its waters: no find, wall spot, thread, spawn site
##     or pillar on a wet cell (a boss room's pieces off every liquid, the ash
##     ring beside the channel carries them), still four pillars or more; the lava pools
##     are light islands.
##   * the water model in a cave: a pit beside a lake fills to its level
##     (a frozen one's too), a pit dug at a lava pool's rim fills with lava,
##     a pit in a brook's bed fills from it; a second solve is the same.

const SEED := "1"
const ELEMENTS := ["","water","flame","frost"]
## Caves per tier and element, and how many of them have their floor walked
## on the generator.
const CAVES := 8
const WALKED := 3
## Shares of the wanted counts a sample places at least (a cave with too few
## rooms of a kind places fewer, never more).
const PLACED := 0.8
## A hard cave's or a flame cave's share that holds a lava pool.
const POOLED := 0.85

var checks := 0
var failures := 0
var seed := WorldSeed.create(SEED)

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var deep := 0
	var slowest := 0.0
	for element: String in ELEMENTS:
		for tier in range(CaveLayout.TIER_COUNT):
			var wanted := Vector3i.ZERO
			var placed := Vector3i.ZERO
			var pooled := 0
			for index in range(CAVES):
				var id := "r.%d.%d" % [index*3+1,-index]
				var label := "cave %s tier %d element '%s'" % [id,tier,element]
				var began := Time.get_ticks_usec()
				var cave := CaveLayout.create(seed,id,tier,element)
				slowest = maxf(slowest,float(Time.get_ticks_usec()-began)/1000.0)
				check(cave!=null and cave.waters!=null,label+": a layout with waters")
				if cave==null or cave.waters==null: continue
				var again := CaveLayout.create(seed,id,tier,element)
				check(_digest(cave.waters)==_digest(again.waters),label+": the same waters again")
				var rolls := _rolls(cave)
				wanted += rolls
				var counts := _counts(cave.waters)
				placed += counts
				pooled += 1 if not cave.waters.pools.is_empty() else 0
				check(counts.x<=rolls.x and counts.y<=rolls.y and counts.z<=rolls.z,label+": no more lakes, springs or pools than rolled (%s of %s)" % [counts,rolls])
				_rules(cave,label)
				_keep_off(cave,label)
				if index<WALKED: deep += _floor(cave,label)
			var name := "tier %d element '%s'" % [tier,element]
			check(placed.x>=floori(wanted.x*PLACED) and placed.y>=floori(wanted.y*PLACED) and placed.z>=floori(wanted.z*PLACED),name+": the sample places most of what it rolls (%s of %s)" % [placed,wanted])
			if element==CaveWaters.FLAME or tier==CaveLayout.TIER_COUNT-1: check(pooled>=floori(CAVES*POOLED),name+": nearly every cave holds a lava pool (%d of %d)" % [pooled,CAVES])
	check(deep>0,"some lake has a deep middle to swim in (%d deep cells)" % deep)
	print("  slowest plan of a cave: %.1f ms" % slowest)
	_model()
	print("CAVE WATER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## The counts the plan rolls for a cave (CaveWaterPlan.make's first rolls):
## Vector3i(lakes, springs and lava springs, lava pools).
static func _rolls(cave: CaveLayout) -> Vector3i:
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldSeed.create(SEED).domain_hash("cave-waters","%s|%d|%d" % [cave.id,cave.tier,CaveWaters.VERSION]).substr(0,15).hex_to_int()
	rng.randi()
	var lakes := rng.randi_range(CaveWaterPlan.LAKES[cave.tier].x,CaveWaterPlan.LAKES[cave.tier].y)
	var springs := rng.randi_range(CaveWaterPlan.SPRINGS[cave.tier].x,CaveWaterPlan.SPRINGS[cave.tier].y)
	var pools := rng.randi_range(CaveWaterPlan.LAVA_POOLS[cave.tier].x,CaveWaterPlan.LAVA_POOLS[cave.tier].y)
	if cave.element==CaveWaters.WATER: return Vector3i(maxi(lakes+CaveWaterPlan.WATER_EXTRA,1),springs+CaveWaterPlan.WATER_EXTRA,pools)
	if cave.element==CaveWaters.FLAME: return Vector3i(0,springs,rng.randi_range(CaveWaterPlan.FLAME_POOLS.x,CaveWaterPlan.FLAME_POOLS.y))
	return Vector3i(lakes,springs,pools)

static func _counts(waters: CaveWaters) -> Vector3i:
	var springs := 0
	for record: Dictionary in waters.traces:
		if not str(record.key).contains(":"+CaveWaterPlan.POOL+":") and not str(record.key).contains(":"+CaveBossChannel.KIND+":"): springs += 1
	return Vector3i(waters.lakes.size(),springs,waters.pools.size())

static func _digest(waters: CaveWaters) -> String:
	var parts := []
	for lake: Dictionary in waters.lakes: parts.append("L%d:%d:%s" % [int(lake.room),int(lake.level),var_to_str(lake.cells)])
	for record: Dictionary in waters.traces: parts.append("T%s:%s:%s" % [record.key,var_to_str(record.cells),var_to_str(record.floors)])
	for pool: Dictionary in waters.pools: parts.append("P%s:%s:%.2f" % [pool.key,pool.cell,float(pool.radius)])
	return "|".join(parts)

## The plan's rules on one cave.
func _rules(cave: CaveLayout, label: String) -> void:
	var waters := cave.waters
	var storeys := int(CaveLayout.TIERS[cave.tier].storeys)
	for lake: Dictionary in waters.lakes:
		check(int(cave.rooms[int(lake.room)].kind)!=CaveLayout.LANDING and int(lake.room)!=CaveSpawns.ARRIVAL_ROOM,label+": a lake in a hall or side chamber")
		check(bool(lake.frozen)==(cave.element==CaveWaters.FROST),label+": a lake frozen exactly in a frost cave")
	for pool: Dictionary in waters.pools:
		var room: Dictionary = cave.rooms[int(pool.room)]
		check(int(room.kind)!=CaveLayout.LANDING,label+": a lava pool in a hall or side chamber")
		check(cave.element==CaveWaters.FLAME or int(room.storey)*2>=storeys,label+": a hard cave's lava pool in its lower half")
	for record: Dictionary in waters.traces:
		var start: Vector2i = record.cells[0]
		check(not bool(record.lava) or cave.element==CaveWaters.FLAME or (record.cells as Array).size()==1,label+": lava springs only in a flame cave")
		check(bool(record.lava) or cave.element!=CaveWaters.FLAME,label+": no water in a flame cave")
		check(not _in_room(cave,start,CaveLayout.LANDING),label+": no spring in a landing")
	if cave.element==CaveWaters.FLAME: check(waters.lakes.is_empty(),label+": no lake in a flame cave")
	if cave.element==CaveWaters.WATER: check(not waters.lakes.is_empty(),label+": a water cave holds a lake")
	# The dry rooms: the arrival hall, the warden's chamber, the way in and out.
	var chamber := CaveChamber.of(seed,CaveFinds.create(seed,cave))
	var channel := {}
	for cell: Vector2i in waters.channel:
		for dy in range(-CaveWaterPlan.ASH_RING,CaveWaterPlan.ASH_RING+1):
			for dx in range(-CaveWaterPlan.ASH_RING,CaveWaterPlan.ASH_RING+1): channel[cell+Vector2i(dx,dy)] = true
	var wet := 0
	for cell: Vector2i in cave.cells():
		var at := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
		var dry_room := _room_cell(cave,cell,CaveSpawns.ARRIVAL_ROOM) or (not chamber.is_empty() and _room_cell(cave,cell,int(chamber.room)))
		var channelled := channel.has(cell) or (waters.behind.has(cell) and cave.in_boss(at))
		if waters.wet(cell) and not channelled and (dry_room or at.distance_to(cave.arrival)<CaveWaterPlan.ARRIVAL_CLEAR or at.distance_to(cave.exit_centre)<CaveWaterPlan.ARRIVAL_CLEAR): wet += 1
	check(wet==0,label+": no liquid reaches the arrival hall, the warden's chamber or the way in and out (%d cells)" % wet)
	# Water and lava never meet unedited.
	var near := 0
	for cell: Vector2i in waters.lava_zone:
		for dy in range(-CaveWaterPlan.ZONE_GAP,CaveWaterPlan.ZONE_GAP+1):
			for dx in range(-CaveWaterPlan.ZONE_GAP,CaveWaterPlan.ZONE_GAP+1):
				if waters.water_zone.has(cell+Vector2i(dx,dy)): near += 1
	check(near==0,label+": water keeps clear of the lava (%d cells near)" % near)

## Whether `cell` lies on the floor of room `index` (its disc, its level).
static func _room_cell(cave: CaveLayout, cell: Vector2i, index: int) -> bool:
	var room: Dictionary = cave.rooms[index]
	var at := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
	return cave.carved_level(cell.x,cell.y)==int(room.level) and at.distance_to(room.centre)<float(room.radius)*(1.0+CaveLayout.WOBBLE)

## Whether `cell` lies on the floor of a room of `kind`.
static func _in_room(cave: CaveLayout, cell: Vector2i, kind: int) -> bool:
	for index in range(cave.rooms.size()):
		if int(cave.rooms[index].kind)==kind and _room_cell(cave,cell,index): return true
	return false

## The finds, spawn sites and pillars keep off the waters.
func _keep_off(cave: CaveLayout, label: String) -> void:
	var waters := cave.waters
	var finds := CaveFinds.create(seed,cave)
	var wet := 0
	for find: Dictionary in finds.finds: wet += int(waters.wet(find.cell))
	for spot: Dictionary in finds.walls+finds.threads: wet += int(waters.wet(spot.cell))
	for spawn: Dictionary in CaveSpawns.plan(seed,finds):
		if str(spawn.kind)!=CaveSpawns.ERZKNACKER: wet += int(waters.wet_at(Vector2(spawn.x,spawn.z)))
	var chamber := CaveChamber.of(seed,finds)
	if not chamber.is_empty():
		for pillar: Vector2 in chamber.pillars: wet += int(waters.liquid(CaveLayout.cell_at(pillar)) if chamber.has("props") else waters.wet_at(pillar))
		check((chamber.pillars as Array).size()>=CaveChamber.PILLARS.x,label+": the warden's chamber keeps %d pillars or more (%d)" % [CaveChamber.PILLARS.x,(chamber.pillars as Array).size()])
	check(wet==0,label+": no find, wall spot, thread, spawn site or pillar on a wet cell (%d)" % wet)
	var sources := finds.lights(null).map(func(island: Dictionary) -> String: return str(island.source))
	for pool: Dictionary in waters.pools: check(sources.has(str(pool.key)),label+": a lava pool is a light island")

## The floor the generator cuts of the cave's waters; returns the lake cells
## deep enough to swim in.
func _floor(cave: CaveLayout, label: String) -> int:
	var generator := _generator(cave)
	var field := TerracedWorldGenerator.Field.new(generator)
	var waters := cave.waters
	var floors := {}
	var closed := waters.behind.duplicate()
	var deep := 0
	var faults := {"ash":0,"ice":0,"table":0,"current":0}
	for cell: Vector2i in cave.cells():
		floors[cell] = field.level(cell.x,cell.y)
		var info := field.cell(cell.x,cell.y)
		if info.has("current"): faults.current += 1
		var lava := field.stream_info(cell.x,cell.y).has("lava")
		if field.is_water(cell.x,cell.y) or lava: closed[cell] = true
		if field.is_water(cell.x,cell.y):
			if field.water_table(cell.x,cell.y)!=waters.water_at(cell): faults.table += 1
			if waters.frozen(cell) and str(info.kind)!="ice": faults.ice += 1
			if field.is_deep(cell.x,cell.y): deep += 1
		if lava:
			for dy in range(-1,2):
				for dx in range(-1,2):
					var other := cell+Vector2i(dx,dy)
					if cave.carved(other.x,other.y) and not field.stream_info(other.x,other.y).has("lava") and field.climate(other.x,other.y)!=TerrainAsh.BIOME: faults.ash += 1
	var seen := CaveWaterRoute.reached(cave,closed,floors,{})
	var lost := []
	for cell: Vector2i in cave.cells():
		if not closed.has(cell) and not seen.has(cell) and lost.size()<4: lost.append(cell)
	check(CaveWaterRoute.all_dry(cave.cells().size(),closed,floors,seen),label+": every dry cell of the cut floor is walked to from the arrival (lost: %s)" % [lost])
	check(faults.values().all(func(count: int) -> bool: return count==0),label+": lakes at their own table, frozen ones ice, ash round the lava, no current (%s)" % [faults])
	for lake: Dictionary in waters.lakes:
		var rim := 0
		for cell: Vector2i in lake.cells:
			if int(lake.level)-int(lake.cells[cell])<TerracedWorldGenerator.DEEP_STEPS: rim += 1
		check(rim>0,label+": a lake has a rim to wade")
	return deep

## A cave's own generator (GeneratedWorld's set-up).
func _generator(cave: CaveLayout) -> TerracedWorldGenerator:
	var generator := TerracedWorldGenerator.create(seed,WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	generator.cave = cave
	generator.cave_id = cave.id
	return generator

# --- the water model in a cave -----------------------------------------------

func _model() -> void:
	var lake := _find_cave("",func(cave: CaveLayout) -> bool: return not cave.waters.lakes.is_empty())
	var frozen := _find_cave(CaveWaters.FROST,func(cave: CaveLayout) -> bool: return not cave.waters.lakes.is_empty())
	var lava := _find_cave(CaveWaters.FLAME,func(cave: CaveLayout) -> bool: return not cave.waters.pools.is_empty())
	var brook := _find_cave("",func(cave: CaveLayout) -> bool: return cave.waters.traces.any(func(record: Dictionary) -> bool: return not bool(record.lava) and (record.cells as Array).size()>=3))
	check(lake!=null and frozen!=null and lava!=null and brook!=null,"a cave with a lake, a frozen lake, a lava pool and a brook")
	if lake!=null: _lake_pit(lake,"a lake")
	if frozen!=null: _lake_pit(frozen,"a frozen lake")
	if lava!=null: _lava_pit(lava)
	if brook!=null: _brook_pit(brook)

func _find_cave(element: String, wanted: Callable) -> CaveLayout:
	for tier in range(CaveLayout.TIER_COUNT-1,-1,-1):
		for index in range(CAVES):
			var cave := CaveLayout.create(seed,"r.%d.%d" % [index*3+1,-index],tier,element)
			if cave!=null and wanted.call(cave): return cave
	return null

## A pit dug in a dry cell beside the first lake, below its water: it fills
## to the lake's level (a lake gate), the same after a second solve.
func _lake_pit(cave: CaveLayout, name: String) -> void:
	var generator := _generator(cave)
	var natural := TerrainNaturalField.create(generator)
	var lake: Dictionary = cave.waters.lakes[0]
	var shore := Vector2i(2147483647,0)
	for cell: Vector2i in lake.cells:
		for side: Vector2i in CaveLayout.DIRS:
			var next: Vector2i = cell+side
			if shore.x==2147483647 and cave.carved(next.x,next.y) and not cave.waters.wet(next) and not (lake.cells as Dictionary).has(next) and cave.level(next.x,next.y)>int(lake.level): shore = next
	check(shore.x!=2147483647,name+": dry floor beside it")
	if shore.x==2147483647: return
	var plan := {}
	for column: Vector2i in WaterScenes.cell_columns(shore): plan[column] = int(lake.level)-WaterScenes.PIT_STEPS
	var held := _solve(generator,natural,plan)
	var filled := 0
	for column: Vector2i in plan:
		var value: Variant = held.water.at(column)
		if value!=null and (value as Vector4i).x==int(lake.level) and (value as Vector4i).z&TerrainWater.FLAG_LAVA==0: filled += 1
	check(filled>=plan.size()/2,name+": a pit dug beside it fills to its level (%d of %d columns)" % [filled,plan.size()])
	check(_same(held,generator,natural),name+": a second solve holds the same water")

## A pit dug in the dry cell beyond a lava pool's rim fills with lava.
func _lava_pit(cave: CaveLayout) -> void:
	var generator := _generator(cave)
	var natural := TerrainNaturalField.create(generator)
	var field := TerracedWorldGenerator.Field.new(generator)
	var pool: Dictionary = cave.waters.pools[0]
	var well: Vector2i = pool.cell
	var target := Vector2i(2147483647,0)
	for side: Vector2i in CaveLayout.DIRS:
		var rim: Vector2i = well+side
		var beyond: Vector2i = well+side*2
		if target.x==2147483647 and field.stream_info(rim.x,rim.y).has("lava") and cave.carved(beyond.x,beyond.y) and not field.stream_info(beyond.x,beyond.y).has("lava"): target = beyond
	check(target.x!=2147483647,"a lava pool: dry floor beyond its rim")
	if target.x==2147483647: return
	var plan := {}
	var bed := TerrainStreams.bed_of(field,well.x,well.y)
	for column: Vector2i in WaterScenes.cell_columns(target): plan[column] = bed-WaterScenes.PIT_STEPS
	var held := _solve(generator,natural,plan)
	var lava := 0
	for column: Vector2i in plan:
		var value: Variant = held.water.at(column)
		if value!=null and (value as Vector4i).z&TerrainWater.FLAG_LAVA!=0: lava += 1
	check(lava>0,"a lava pool: a pit dug at its rim fills with lava (%d of %d columns)" % [lava,plan.size()])
	check(_same(held,generator,natural),"a lava pool: a second solve holds the same lava")

## A pit dug into a brook's bed fills from it.
func _brook_pit(cave: CaveLayout) -> void:
	var generator := _generator(cave)
	var natural := TerrainNaturalField.create(generator)
	var field := TerracedWorldGenerator.Field.new(generator)
	var record: Dictionary = cave.waters.traces.filter(func(trace: Dictionary) -> bool: return not bool(trace.lava) and (trace.cells as Array).size()>=3)[0]
	var cell: Vector2i = record.cells[1]
	var plan := {}
	for column: Vector2i in WaterScenes.cell_columns(cell): plan[column] = TerrainStreams.bed_of(field,cell.x,cell.y)-WaterScenes.PIT_STEPS
	var held := _solve(generator,natural,plan)
	var filled := 0
	for column: Vector2i in plan:
		if held.water.at(column)!=null: filled += 1
	check(filled>0,"a brook: a pit dug into its bed fills from it (%d of %d columns)" % [filled,plan.size()])
	check(_same(held,generator,natural),"a brook: a second solve holds the same water")

## The water model over `plan` applied: {water, edits}.
static func _solve(generator: TerracedWorldGenerator, natural: TerrainNaturalField, plan: Dictionary) -> Dictionary:
	var edits := TerrainEdits.new()
	var water := TerrainWater.create(generator,natural,edits)
	water.update(WaterScenes.apply(edits,plan))
	return {"water":water,"edits":edits}

## Whether a fresh model over the same edits (a reload) holds the same.
static func _same(held: Dictionary, generator: TerracedWorldGenerator, natural: TerrainNaturalField) -> bool:
	var again := TerrainWater.create(generator,natural,held.edits)
	again.solve_all()
	return again.columns==(held.water as TerrainWater).columns
