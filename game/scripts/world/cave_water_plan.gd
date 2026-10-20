class_name CaveWaterPlan
extends RefCounted
## The rolls of a cave's waters (A4.8 cave waters, split out of CaveWaters):
## from the world seed, the rift's id and the cave's layout, in this order,
## lava pools (they want the lower half's rooms), lakes, lava springs and
## springs, each kept only where the floor still walks from the arrival to
## every dry cell; then the floor the generator cuts of it is walked too
## (_settle). Writes into its CaveWaters, which freezes them; the plan's own
## state is dropped after create. Pure data.
##
## Streams run on level floor only: the banks the overworld's rule raises
## beside a falling bed (TerrainStreams.level_of) would stand higher than a
## body steps in a cave's narrow passages. Lava keeps the walk's way round it;
## what of its room it cuts off lies behind it (its rim).

## Per tier (easy, medium, hard): lakes, springs and lava pools (from, to).
const LAKES := [Vector2i(0,1),Vector2i(1,1),Vector2i(2,2)]
const SPRINGS := [Vector2i(0,1),Vector2i(1,1),Vector2i(2,2)]
const LAVA_POOLS := [Vector2i(0,0),Vector2i(0,0),Vector2i(1,1)]
## Element rules: a water cave's extra lake and spring, a flame cave's lava
## pools per cave.
const WATER := CaveWaters.WATER
const FLAME := CaveWaters.FLAME
const FROST := CaveWaters.FROST
const WATER_EXTRA := 1
const FLAME_POOLS := Vector2i(1,2)
## About every third lake floods a whole side chamber that ends the way.
const CHAMBER_SHARE := 1.0/3.0
## Lake outlines: radius as a share of the room's and how far the centre
## lies off the room's centre, away from its passages (share of its radius);
## the outline's lobes (amplitudes of 3 and 5 round).
const HALL_LAKE := Vector2(0.55,0.3)
const SIDE_LAKE := Vector2(0.85,0.1)
const LOBES := Vector2(0.12,0.07)
const MIN_LAKE_CELLS := 4
## The water stands this many steps under the shore's floor; the bed lies
## DEPTHS[ring] steps under the water by the cell's ring from the shore (as a
## surface lake: a rim to wade, the deep middle swum in from DEEP_STEPS).
const SHORE_STEPS := 1
const DEPTHS := [2,4,TerracedWorldGenerator.DEEP_STEPS]
## Lakes of different levels keep this many cells apart (the mesher picks the
## highest water of a cell's 3x3 hood and joins lakes over 5x5).
const LAKE_GAP := 4
## A trace's liquid reaches this far (cells) round its cells: a wide stream's
## side cells, a basin, a lava lake (TerrainStreamWidth.REACH, LAVA_LAKE).
## The banks beside it change the ground
## BANK_REACH further, so a trace keeps GUARD cells off the dry rooms.
const REACH := TerrainStreamWidth.REACH
const GUARD := REACH+TerrainStreams.BANK_REACH
## The ash ring round cave lava (cells round its planned cells, as the
## cracked ash round the ash fields' lava), and the cells kept between a
## water zone and a lava zone (no natural contact: no crust, no steam).
const ASH_RING := 1
const ZONE_GAP := 2
## No liquid within this many metres of the arrival and the way back.
const ARRIVAL_CLEAR := 4.0
## Spring rolls per spring (the first half looks for one that runs into a
## lake), and the shortest ways kept (cells): a lava spring's, a spring's
## into a lake (a brook across a hall's floor, as the mockup the user chose),
## and into a pond TerrainStreams.MIN_CELLS.
const SPRING_TRIES := 8
const LAVA_SPRING_CELLS := 4
const LAKE_SPRING_CELLS := 3
## A cave's lava lake (TerrainStreams "lake": cells, reach squared): three
## cells across with its corners thinned, about the mockup's pool the user
## chose (the overworld's would fill a hall); its light reaches LIGHT_REACH
## (m) past its radius (user 2026-10-17: "Echtes warmes Licht").
const LAVA_LAKE := Vector2i(1,2)
const LIGHT_REACH := 4.0
const POOL := "pool"
const LAVA_SPRING := "lava-spring"
const SPRING := "spring"
const KEY := "cave:%s:%s:%d"
const NONE := Vector2i(2147483647,2147483647)

var waters: CaveWaters
var layout: CaveLayout
var _lava_closed := {}
var _room_of := {}
var _room_cells := {}
## Each carved cell's floor as the plan stands (a lake's bed where one lies),
## the walk's floor where a liquid changes it (a bed, a raised bank), and how
## many cells are carved.
var _floors := {}
var _over := {}
var _carved := 0
## Cells a trace keeps off: the dry rooms grown by GUARD.
var _guard := {}
## Cells a lava or a water trace keeps off (the other liquid's zone grown by
## REACH and ZONE_GAP).
var _off_lava := {}
var _off_water := {}
## The placed traces in order: [{record, kind, zone, closed (lava: the cells
## the walk keeps off), over (the walk's floors it changes)}].
var _items: Array[Dictionary] = []
## low_near's answers while the lakes stand as they are.
var _low := {}
var _salt := 0
var _warden := -1

## Plans the waters of `cave` from `seed`: lakes, pools and springs into the
## containers of `into`, read-only once CaveWaters has frozen them.
static func make(seed: WorldSeed, into: CaveWaters, cave: CaveLayout) -> void:
	var plan := CaveWaterPlan.new()
	plan.waters = into
	plan.layout = cave
	var rng := RandomNumberGenerator.new()
	rng.seed = seed.domain_hash("cave-waters","%s|%d|%d" % [cave.id,cave.tier,CaveWaters.VERSION]).substr(0,15).hex_to_int()
	plan._salt = rng.randi()&TerrainBare.MASK
	plan._build(rng)
	plan._settle(seed)

# --- the plan's own ground (CaveWaterRoute) ----------------------------------

## The floor of a cell as the plan stands (a lake's bed where one lies).
func floor_of(cell: Vector2i) -> int:
	return int(_floors.get(cell,CaveLayout.ROCK_STEPS))

func salt() -> int:
	return _salt

func in_room(cell: Vector2i) -> bool:
	return _room_of.has(cell)

## Whether a trace of `lava` may step from `at` to `next` as its `index`th
## cell: carved, off the dry rooms, on its own ground and clear of the other
## liquid, on level floor with no lower ground beside it (low_near); water
## also into a lake, lava only inside its room.
func passable(at: Vector2i, next: Vector2i, lava: bool, index: int) -> bool:
	if not layout.carved(next.x,next.y) or _guard.has(next): return false
	if not lava and waters.lake_water.has(next): return waters.water_ground(next)
	if floor_of(next)!=floor_of(at) or low_near(next,lava,_spread(index)): return false
	if lava: return int(_room_of.get(next,-1))==int(_room_of.get(at,-2)) and waters.lava_ground(next) and not _off_water.has(next)
	return waters.water_ground(next) and not _off_lava.has(next)

## Whether the banks round a liquid on `cell` and up to `spread` cells round
## it (a wide stream's side cells, a basin) would raise dry ground
## (TerrainStreams.level_of): carved ground off the lakes beside it at or
## below its bed, or within BANK_REACH exactly at its bed.
func low_near(cell: Vector2i, lava: bool, spread: int) -> bool:
	var key := Vector3i(cell.x,cell.y,spread*2+int(lava))
	var known: Variant = _low.get(key)
	if known!=null: return known
	var bed := floor_of(cell)-(TerracedWorldGenerator.LAVA_BED_STEPS if lava else TerracedWorldGenerator.BED_STEPS)
	var reach := spread+TerrainStreams.BANK_REACH
	var result := false
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var other := cell+Vector2i(dx,dy)
			if result or not _floors.has(other) or waters.lake_water.has(other): continue
			var own := int(_floors[other])
			result = own==bed or (own<bed and maxi(absi(dx),absi(dy))<=spread+1)
	_low[key] = result
	return result

## How far a trace cell's liquid spreads past it: over the side cells once
## its stream is wide (its gathered water, TerrainStreamWidth.VOLUMES).
static func _spread(index: int) -> int:
	return REACH if index+1>=int(TerrainStreamWidth.VOLUMES[0]) else 0

## Whether a trace of `lava` ends on `cell`: a lake (water), a lava lake's
## well (lava).
func ends_in(cell: Vector2i, lava: bool) -> bool:
	if not lava: return waters.lake_water.has(cell)
	for item: Dictionary in _items:
		if bool(item.record.lava) and (item.record.cells as Array)[-1]==cell: return true
	return false

## Cell -> the first trace of a liquid through it.
func trace_cells(lava: bool) -> Dictionary:
	var result := {}
	for item: Dictionary in _items:
		var record: Dictionary = item.record
		if bool(record.lava)!=lava: continue
		for cell: Vector2i in record.cells:
			if not result.has(cell): result[cell] = record
	return result

# --- the plan ----------------------------------------------------------------

func _build(rng: RandomNumberGenerator) -> void:
	_own_rooms()
	_warden = _warden_room()
	var dry := {}
	for cell: Vector2i in _floors:
		if _protected(cell): dry[cell] = true
	_guard = _grow(dry,GUARD)
	var tier := layout.tier
	var lakes_wanted := rng.randi_range(LAKES[tier].x,LAKES[tier].y)
	var springs_wanted := rng.randi_range(SPRINGS[tier].x,SPRINGS[tier].y)
	var pools_wanted := rng.randi_range(LAVA_POOLS[tier].x,LAVA_POOLS[tier].y)
	var lava_springs := 0
	if layout.element==WATER:
		lakes_wanted = maxi(lakes_wanted+WATER_EXTRA,1)
		springs_wanted += WATER_EXTRA
	elif layout.element==FLAME:
		lava_springs = springs_wanted
		lakes_wanted = 0
		springs_wanted = 0
		pools_wanted = rng.randi_range(FLAME_POOLS.x,FLAME_POOLS.y)
	# The pools first: they want the lower half's rooms the lakes would take.
	for index in range(pools_wanted): _add_pool(rng)
	for index in range(lakes_wanted): _add_lake(rng,rng.randf()<CHAMBER_SHARE)
	for index in range(lava_springs): _add_spring(rng,true)
	for index in range(springs_wanted): _add_spring(rng,false)

## The floors, and the room each carved cell lies deepest inside (rooms'
## discs, as CaveLayout._carve scores them) at that room's floor; passage
## cells belong to none.
func _own_rooms() -> void:
	for cell: Vector2i in layout.cells(): _floors[cell] = layout.carved_level(cell.x,cell.y)
	_carved = _floors.size()
	var scores := {}
	for index in range(layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		var reach := float(room.radius)*(1.0+CaveLayout.WOBBLE)
		var low := CaveLayout.cell_at((room.centre as Vector2)-Vector2(reach,reach))
		var high := CaveLayout.cell_at((room.centre as Vector2)+Vector2(reach,reach))
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var cell := Vector2i(x,y)
				if int(_floors.get(cell,CaveLayout.ROCK_STEPS))!=int(room.level) or not _floors.has(cell): continue
				var score := ((Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL-(room.centre as Vector2)).length()/reach
				if score>=1.0 or score>=float(scores.get(cell,2.0)): continue
				scores[cell] = score
				_room_of[cell] = index
	for cell: Vector2i in _room_of:
		var index := int(_room_of[cell])
		if not _room_cells.has(index): _room_cells[index] = []
		(_room_cells[index] as Array).append(cell)

## Whether no liquid may change a cell: the arrival hall, the warden's
## chamber and the ground round the arrival and the way back.
func _protected(cell: Vector2i) -> bool:
	var room := int(_room_of.get(cell,-1))
	if room==CaveSpawns.ARRIVAL_ROOM or (room>=0 and room==_warden): return true
	var at := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
	return at.distance_to(layout.arrival)<ARRIVAL_CLEAR or at.distance_to(layout.exit_centre)<ARRIVAL_CLEAR

## The warden's chamber (CaveChamber.of: the deepest hall of a medium or hard
## cave beyond the arrival), -1 without one.
func _warden_room() -> int:
	if layout.tier<CaveChamber.FROM_TIER: return -1
	var deepest := -1
	for index in range(layout.rooms.size()):
		var room: Dictionary = layout.rooms[index]
		if index==CaveSpawns.ARRIVAL_ROOM or int(room.kind)!=CaveLayout.HALL: continue
		if deepest<0 or int(room.level)<int(layout.rooms[deepest].level): deepest = index
	return deepest

## Rooms of `kind` a liquid may take: not the arrival hall, the warden's
## chamber or a room already holding one.
func _rooms(kind: int) -> Array[int]:
	var taken := {}
	for lake: Dictionary in waters.lakes: taken[int(lake.room)] = true
	for pool: Dictionary in waters.pools: taken[int(pool.room)] = true
	var result: Array[int] = []
	for index in range(1,layout.rooms.size()):
		if index!=_warden and int(layout.rooms[index].kind)==kind and not taken.has(index): result.append(index)
	return result

## Whether a room ends the way (no room beyond it).
func _leaf(index: int) -> bool:
	for room: Dictionary in layout.rooms:
		if int(room.from)==index: return false
	return true

## The way a room's passages leave it (unit; ZERO without one).
func _ways(index: int) -> Vector2:
	var room: Dictionary = layout.rooms[index]
	var sum := Vector2.ZERO
	for other_index in range(layout.rooms.size()):
		var other: Dictionary = layout.rooms[other_index]
		if other_index==int(room.from) or int(other.from)==index:
			sum += ((other.centre as Vector2)-(room.centre as Vector2)).normalized()
	return sum.normalized() if sum.length()>0.001 else Vector2.ZERO

## Whether the floor still walks from the arrival to every carved cell off
## the lakes, the lava and `closed`, with the walk's floors changed by `over`
## too; `seen` (out) gets the cells it reached.
func _walks(closed: Dictionary, over: Dictionary, seen: Dictionary = {}) -> bool:
	var shut := _lava_closed.duplicate()
	shut.merge(waters.lake_water)
	shut.merge(closed)
	var floors := _over.duplicate()
	floors.merge(over,true)
	seen.merge(CaveWaterRoute.reached(layout,shut,_floors,floors))
	return CaveWaterRoute.all_dry(_carved,shut,_floors,seen)

# --- lakes -------------------------------------------------------------------

## A lake: in a leaf side chamber (`side`, flooded whole) or the lowest free
## hall, else in the other kind; none where no room holds one.
func _add_lake(rng: RandomNumberGenerator, side: bool) -> void:
	var sides := _rooms(CaveLayout.SIDE).filter(_leaf)
	var halls := _rooms(CaveLayout.HALL)
	var candidates: Array = (sides+halls) if side else (halls+sides)
	var first: Array = sides if side else halls
	candidates.sort_custom(func(a: int, b: int) -> bool: return _before(a,b,first))
	for index: int in candidates:
		var lake := _lake_in(rng,index)
		if lake.is_empty(): continue
		waters.lakes.append(lake)
		for cell: Vector2i in lake.cells:
			waters.lake_water[cell] = int(lake.level)
			waters.lake_beds[cell] = int(lake.cells[cell])
			_floors[cell] = int(lake.cells[cell])
		_low.clear()
		_index()
		return

## Rooms of the wanted kind (`first`) first, then the lowest, then by index.
func _before(a: int, b: int, first: Array) -> bool:
	if first.has(a)!=first.has(b): return first.has(a)
	var la := int(layout.rooms[a].level)
	var lb := int(layout.rooms[b].level)
	return la<lb or (la==lb and a<b)

## The lake of room `index` (cells -> bed), or {} when its floor does not
## hold one or it would cut the dry walk.
func _lake_in(rng: RandomNumberGenerator, index: int) -> Dictionary:
	var room: Dictionary = layout.rooms[index]
	var side := int(room.kind)==CaveLayout.SIDE
	var share: Vector2 = SIDE_LAKE if side else HALL_LAKE
	var away := -_ways(index)
	var turn := rng.randf_range(0.0,TAU)
	if away==Vector2.ZERO: away = Vector2.from_angle(turn)
	var radius := float(room.radius)*share.x
	var centre: Vector2 = (room.centre as Vector2)+away*float(room.radius)*share.y
	var phase := rng.randf_range(0.0,TAU)
	var level := int(room.level)
	var water := level-SHORE_STEPS
	var own: Array = _room_cells.get(index,[])
	var cells := {}
	for cell: Vector2i in own:
		if _protected(cell) or waters.wet(cell): continue
		var offset := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL-centre
		var rim := radius*(1.0+LOBES.x*sin(3.0*offset.angle()+phase)+LOBES.y*sin(5.0*offset.angle()+phase*1.7))
		if offset.length()<rim: cells[cell] = true
	CaveWaterRoute.hold(cells,level,_floors)
	if cells.size()<MIN_LAKE_CELLS or _clashes(cells,water): return {}
	# Dry pockets of the room the lake would cut off flood with it.
	var seen := {}
	if not _walks(cells,{},seen):
		for cell: Vector2i in own:
			if not cells.has(cell) and not seen.has(cell) and not _protected(cell) and not waters.wet(cell): cells[cell] = true
		CaveWaterRoute.hold(cells,level,_floors)
		if _clashes(cells,water) or not _walks(cells,{}): return {}
	var beds := {}
	var rings := CaveWaterRoute.rings(cells)
	for cell: Vector2i in rings: beds[cell] = water-int(DEPTHS[mini(int(rings[cell]),DEPTHS.size())-1])
	return {"room":index,"level":water,"cells":beds,"frozen":layout.element==FROST,"kind":"side" if side else "hall"}

## Whether a lake at `water` would come too near another liquid: a lake of
## another level within LAKE_GAP, the lava within ZONE_GAP.
func _clashes(cells: Dictionary, water: int) -> bool:
	for cell: Vector2i in cells:
		if _off_lava.has(cell): return true
		for dy in range(-LAKE_GAP,LAKE_GAP+1):
			for dx in range(-LAKE_GAP,LAKE_GAP+1):
				var other := cell+Vector2i(dx,dy)
				if waters.lake_water.has(other) and int(waters.lake_water[other])!=water: return true
	return false

# --- lava --------------------------------------------------------------------

## A lava pool: a well in a free hall or side chamber of the cave's lower
## half (a flame cave: any) whose own floor carries the lava lake round it.
func _add_pool(rng: RandomNumberGenerator) -> void:
	var storeys := int(CaveLayout.TIERS[layout.tier].storeys)
	var candidates: Array[int] = _rooms(CaveLayout.HALL)+_rooms(CaveLayout.SIDE)
	candidates.sort()
	candidates = candidates.filter(func(index: int) -> bool: return layout.element==FLAME or int(layout.rooms[index].storey)*2>=storeys)
	_shuffle(rng,candidates)
	for index: int in candidates:
		for well: Vector2i in _wells(index):
			var cells: Array[Vector2i] = [well]
			if _place_lava(cells,POOL,index): return

## The room's cells whose floor carries the lava lake round them (LAVA_LAKE:
## carved, the room's level, off the dry rooms and the water), nearest its
## centre first.
func _wells(index: int) -> Array[Vector2i]:
	var room: Dictionary = layout.rooms[index]
	var reach := LAVA_LAKE.x
	var result: Array[Vector2i] = []
	for cell: Vector2i in _room_cells.get(index,[]):
		var holds := true
		for dy in range(-reach,reach+1):
			for dx in range(-reach,reach+1):
				var at := cell+Vector2i(dx,dy)
				if dx*dx+dy*dy>LAVA_LAKE.y: continue
				if int(_floors.get(at,CaveLayout.ROCK_STEPS))!=int(room.level) or _guard.has(at) or _off_water.has(at) or waters.lake_water.has(at): holds = false
		if holds: result.append(cell)
	var centre: Vector2 = room.centre
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := ((Vector2(a)+Vector2(0.5,0.5))*CaveLayout.CELL).distance_to(centre)
		var db := ((Vector2(b)+Vector2(0.5,0.5))*CaveLayout.CELL).distance_to(centre)
		return da<db or (da==db and (a.x<b.x or (a.x==b.x and a.y<b.y))))
	return result

## A lava trace (a pool's well or a lava spring's way) in `room`: its zone
## kept off every water zone; the dry walk keeps off its cells and its lava
## lake and steps over the banks it raises; the floor of its room it cuts
## off lies behind the lava (its rim: no find or creature stands there).
## False when it would cut off more.
func _place_lava(cells: Array[Vector2i], kind: String, room: int) -> bool:
	for cell: Vector2i in cells:
		if _guard.has(cell) or _off_water.has(cell): return false
	var end: Vector2i = cells[-1]
	var beds := {}
	for cell: Vector2i in cells: beds[cell] = floor_of(cell)-TerracedWorldGenerator.LAVA_BED_STEPS
	var reach := LAVA_LAKE.x
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var at := end+Vector2i(dx,dy)
			if dx*dx+dy*dy>LAVA_LAKE.y or not _floors.has(at) or waters.lake_water.has(at): continue
			var level := floor_of(at)-floor_of(end)
			if level>=0 and level<=TerrainStreams.BASIN_RISE: beds[at] = floor_of(end)-TerracedWorldGenerator.LAVA_BED_STEPS
	var over := CaveWaterRoute.banks(beds,waters.lake_water,_floors)
	var seen := {}
	var behind := {}
	if not _walks(beds,over,seen):
		var shut := _closed_with(beds)
		for cell: Vector2i in _floors:
			if shut.has(cell) or seen.has(cell): continue
			if int(_room_of.get(cell,-1))!=room or _protected(cell): return false
			behind[cell] = true
	var closed := beds.duplicate()
	closed.merge(behind)
	var zone := _grow(_as_set(cells),REACH)
	zone.merge(behind)
	var shared := ends_in(end,true)
	_items.append({"record":_record(kind,cells,true,true),"kind":kind,"zone":zone,"closed":closed,"over":over,"lava":beds})
	if not shared:
		var lake := (float(LAVA_LAKE.x)+0.5)*CaveLayout.CELL
		waters.pools.append({"room":room,"cell":end,"centre":(Vector2(end)+Vector2(0.5,0.5))*CaveLayout.CELL,
			"radius":lake+LIGHT_REACH,"key":KEY % [layout.id,"light",waters.pools.size()],"level":floor_of(end)})
	_index()
	return true

## The lakes, the lava and `extra`.
func _closed_with(extra: Dictionary) -> Dictionary:
	var result := _lava_closed.duplicate()
	result.merge(waters.lake_water)
	result.merge(extra)
	return result

# --- springs -----------------------------------------------------------------

## A spring at a wall's foot (`lava`: a lava spring) whose way runs across the
## floor to a lake or a pool, onto an earlier trace or into a pond.
func _add_spring(rng: RandomNumberGenerator, lava: bool) -> void:
	var all := _wall_feet(lava,false)
	var near := _far_first(_wall_feet(lava,true),lava)
	for attempt in range(SPRING_TRIES):
		# The first tries take the feet furthest from their room's lake or
		# pool (the longest brook across the floor), the rest are rolled.
		var from_near := attempt<SPRING_TRIES/2 and attempt<near.size()
		if not from_near and all.is_empty(): return
		var start: Vector2i = near[attempt] if from_near else all[rng.randi_range(0,all.size()-1)]
		var cells := CaveWaterRoute.way(self,start,lava)
		if cells.size()<(LAVA_SPRING_CELLS if lava else LAKE_SPRING_CELLS): continue
		if lava:
			if ends_in(cells[-1],true) and _place_lava(cells,LAVA_SPRING,int(_room_of.get(start,-1))): return
			continue
		var lake := waters.lake_water.has(cells[-1])
		if (from_near and not lake) or (not lake and (cells.size()<TerrainStreams.MIN_CELLS or low_near(cells[-1],false,TerrainStreams.BASIN_CELLS))): continue
		# The walk wades the brook's bed a step down.
		var over := {}
		for cell: Vector2i in cells:
			if not waters.lake_water.has(cell): over[cell] = floor_of(cell)-TerracedWorldGenerator.BED_STEPS
		if not _walks({},over): continue
		_items.append({"record":_record(SPRING,cells,false,not lake),"kind":SPRING,"zone":_grow(_as_set(cells),REACH),"over":over})
		_index()
		return

## Floor cells at the foot of a wall in a hall or side chamber, off the dry
## rooms, with no lower ground beside them: for lava in a room holding a
## pool (its ash ring too), for water off every liquid and clear of the lava
## (`near`: in a room holding a lake). In order, so a roll picks the same on every host.
func _wall_feet(lava: bool, near: bool) -> Array[Vector2i]:
	var rooms := {}
	for lake: Dictionary in waters.lakes: rooms[int(lake.room)] = true
	var lava_rooms := {}
	for pool: Dictionary in waters.pools: lava_rooms[int(pool.room)] = true
	var result: Array[Vector2i] = []
	for cell: Vector2i in _room_of:
		var room := int(_room_of[cell])
		if int(layout.rooms[room].kind)==CaveLayout.LANDING or _guard.has(cell) or low_near(cell,lava,0): continue
		if (lava and not lava_rooms.has(room)) or (not lava and near and not rooms.has(room)): continue
		if (waters.water_zone.has(cell) or _lava_closed.has(cell)) if lava else (waters.wet(cell) or _off_lava.has(cell)): continue
		for side: Vector2i in CaveLayout.DIRS:
			var other := cell+side
			if not _floors.has(other) or int(_floors[other])-floor_of(cell)>=CaveLayout.WALL_STEPS:
				result.append(cell)
				break
	result.sort()
	return result

## `feet` furthest from the lake (water) or pool (lava) of their room first.
func _far_first(feet: Array[Vector2i], lava: bool) -> Array[Vector2i]:
	var ends := {}
	if lava:
		for pool: Dictionary in waters.pools: ends[pool.cell] = int(pool.room)
	else:
		for lake: Dictionary in waters.lakes:
			for cell: Vector2i in lake.cells: ends[cell] = int(lake.room)
	return CaveWaterRoute.far_first(feet,ends,_room_of)

## A TerrainStreams trace record (the network's _run format): the floors are
## the cells' own (a way on level floor cuts no rise).
func _record(kind: String, cells: Array[Vector2i], lava: bool, hollow: bool) -> Dictionary:
	var floors := []
	for cell: Vector2i in cells: floors.append(floor_of(cell))
	var record := {"key":KEY % [layout.id,kind,_items.size()],"cells":Array(cells),"floors":floors,"hollow":hollow,"lava":lava,
		"torrent":false,"start":0,"weight":1}
	if lava: record.lake = LAVA_LAKE
	return record

## Rebuilds the zones from the lakes and the placed traces.
func _index() -> void:
	waters.lava_zone = {}
	waters.behind = {}
	waters.ash_ring = {}
	_lava_closed = {}
	waters.water_zone = waters.lake_water.duplicate()
	_over = {}
	waters.traces = []
	for item: Dictionary in _items:
		var record: Dictionary = item.record
		waters.traces.append(record)
		_over.merge(item.over,true)
		if bool(record.lava):
			waters.lava_zone.merge(item.zone)
			waters.behind.merge(item.closed)
			waters.ash_ring.merge(_grow(item.lava,ASH_RING))
			waters.ash_ring.merge(item.closed)
			_lava_closed.merge(item.closed)
		else: waters.water_zone.merge(item.zone)
	_off_lava = _grow(waters.lava_zone,REACH+ZONE_GAP)
	_off_water = _grow(waters.water_zone,REACH+ZONE_GAP)

# --- the floor the generator makes of it -------------------------------------

## The cave's floor as the generator cuts it (TerrainStreams' beds, wide
## streams, basins and the banks they raise) still walks from the arrival to
## every dry cell but the lava's (CaveWaters.behind): else the last spring is
## dropped, then the last pool, until it does (the lakes raise no banks: the
## plan's walk holds for them as they stand).
func _settle(seed: WorldSeed) -> void:
	while not _items.is_empty() and not _floor_walks(seed):
		var last := _items.size()-1
		for index in range(_items.size()):
			if str(_items[index].kind)!=POOL: last = index
		var gone: Dictionary = _items.pop_at(last)
		if str(gone.kind)==POOL:
			var well: Vector2i = gone.record.cells[0]
			waters.pools = waters.pools.filter(func(pool: Dictionary) -> bool: return pool.cell!=well)
		_index()

func _floor_walks(seed: WorldSeed) -> bool:
	var generator := TerracedWorldGenerator.create(seed,WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	if generator==null: return false
	var held := layout.waters
	layout.waters = waters
	generator.cave = layout
	generator.cave_id = layout.id
	var field := TerracedWorldGenerator.Field.new(generator)
	var near := {}
	for item: Dictionary in _items: near.merge(_grow(_as_set(item.record.cells),GUARD+1))
	# The lakes, the lava as cut and the floor no way needs (behind).
	var closed := waters.lake_water.duplicate()
	closed.merge(waters.behind)
	var floors := {}
	for cell: Vector2i in near:
		if not _floors.has(cell): continue
		floors[cell] = field.level(cell.x,cell.y)
		if field.stream_info(cell.x,cell.y).has("lava"): closed[cell] = true
	var walks := CaveWaterRoute.all_dry(_carved,closed,_floors,CaveWaterRoute.reached(layout,closed,_floors,floors))
	layout.waters = held
	return walks

static func _as_set(cells: Array) -> Dictionary:
	var result := {}
	for cell: Vector2i in cells: result[cell] = true
	return result

## `cells` grown by `ring` cells (Chebyshev).
static func _grow(cells: Dictionary, ring: int) -> Dictionary:
	var result := {}
	for cell: Vector2i in cells:
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1): result[cell+Vector2i(dx,dy)] = true
	return result

static func _shuffle(rng: RandomNumberGenerator, items: Array) -> void:
	for index in range(items.size()-1,0,-1):
		var other := rng.randi_range(0,index)
		var kept: Variant = items[index]
		items[index] = items[other]
		items[other] = kept
