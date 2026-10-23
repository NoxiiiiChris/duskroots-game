class_name WaterScenes
extends RefCounted
## The edit scenes of the water tests (A4.8; test_water_model.gd,
## test_water_fit.gd): a developer seed's generator, natural field and
## generator field, the streams and shores near its spawn, and the edits a
## player makes there as plans ({column: height}), applied to a TerrainEdits.
## Headless, no scene.

## A stream to edit: at least TRACE_CELLS long, its first TRACE_CELLS cells
## on dry ground with no other stream's cells or pools within ALONE_CELLS
## cells of them (the scenes edit one stream), within REGIONS stream regions
## of the spawn.
const TRACE_CELLS := 16
const ALONE_CELLS := 4
const REGIONS := 4
## A pit: its half size (columns) and depth (steps); a fill: steps above the
## banks.
const PIT_HALF := 2
const PIT_STEPS := 4
const FILL_STEPS := 1
## Cells of open ground a side channel needs beside its stream cell.
const OPEN_CELLS := 3
## The every-open-way scenes: the stream cell they are dug at (its index in
## trace()), the side channel's length out of the bed (columns), and how far
## from the cell's middle the pit that reaches the bed lies (columns).
const WAYS_AT := 13
const SIDE_COLUMNS := 8
const PIT_JOINED := 4
## The column at a cell's middle, from the cell's first column.
const MIDDLE := Vector2i(2,2)
## Lake cells searched round the spawn for a shore.
const SHORE_SEARCH := 200
## A lava stream to edit: at least this many cells long.
const LAVA_CELLS := 8
## A join: two streams within JOIN_CELLS cells, the first at least JOIN_DROP
## steps above the second there, both at least JOIN_MARGIN cells from their
## ends; the second is cut off JOIN_BLOCK cells further up.
const JOIN_CELLS := 5
const JOIN_DROP := 2
const JOIN_MARGIN := 3
const JOIN_BLOCK := 4
## A meeting of lava and water: a lava stream cell within MEET_CELLS cells of
## water (a stream's bed, a lake's level) at least MEET_DROP steps below its
## bed, no water within MEET_CLEAR cells of the lava cell (the trench alone
## brings them together).
const MEET_CELLS := 10
const MEET_DROP := 2
const MEET_CLEAR := 3
## Edits beside water with no way to it (W2, user 2026-10-23): a bank
## column stands at least BANK_STEPS above its cell's bed (dug a step it
## stays above the water); pond cells are searched within POND_SEARCH cells
## of the spawn.
const BANK_STEPS := 2
const POND_SEARCH := 96
## Edit revision of the scenes' columns.
const REVISION := 1

var generator: TerracedWorldGenerator
var natural: TerrainNaturalField
var field: TerracedWorldGenerator.Field

## The scenes of a seed: its generator, natural field and generator field.
static func create(seed_text: String) -> WaterScenes:
	var scenes := WaterScenes.new()
	scenes.generator = TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	scenes.natural = TerrainNaturalField.create(scenes.generator)
	scenes.field = TerracedWorldGenerator.Field.new(scenes.generator)
	return scenes

## A fresh water model over `edits`.
func water(edits: TerrainEdits) -> TerrainWater:
	return TerrainWater.create(generator,natural,edits)

## Applies a plan to `edits` (hard, dry columns); returns its columns.
static func apply(edits: TerrainEdits, plan: Dictionary, revision: int = REVISION) -> Array:
	for column: Vector2i in plan: edits.set_column(column,Vector3i(int(plan[column]),TerrainEdits.HARD,TerrainEdits.NO_WATER),revision)
	return plan.keys()

## The columns of a 2 m cell.
static func cell_columns(cell: Vector2i) -> Array:
	var result := []
	for y in range(TerrainContourMesher.CELL_COLUMNS):
		for x in range(TerrainContourMesher.CELL_COLUMNS): result.append(cell*TerrainContourMesher.CELL_COLUMNS+Vector2i(x,y))
	return result

## A pit of (2 * PIT_HALF)^2 columns round the column `offset` from a
## cell's middle, its floor level PIT_STEPS below the lowest ground there
## (a bed's round step may reach into the cell: no ledge in the pit).
func pit_plan(cell: Vector2i, offset: Vector2i = Vector2i.ZERO) -> Dictionary:
	var centre := cell*TerrainContourMesher.CELL_COLUMNS+MIDDLE+offset
	var plan := {}
	var floor_level := TerracedWorldGenerator.ANY_LEVEL
	for dy in range(-PIT_HALF,PIT_HALF):
		for dx in range(-PIT_HALF,PIT_HALF):
			var column := centre+Vector2i(dx,dy)
			var ground := natural.column(column).x
			floor_level = ground if floor_level==TerracedWorldGenerator.ANY_LEVEL else mini(floor_level,ground)
			plan[column] = 0
	for column: Vector2i in plan: plan[column] = floor_level-PIT_STEPS
	return plan

## A stream cell's columns raised FILL_STEPS above the highest ground round
## it.
func fill_plan(cell: Vector2i) -> Dictionary:
	var bank := TerracedWorldGenerator.ANY_LEVEL
	for dy in range(-1,2):
		for dx in range(-1,2): bank = maxi(bank,field.level(cell.x+dx,cell.y+dy))
	var plan := {}
	for column: Vector2i in cell_columns(cell): plan[column] = bank+FILL_STEPS
	return plan

## A trench two columns wide from a stream cell to a lower one: its floor
## falls from a step below the first bed to the second bed (or to `low`) and
## never rises (it cuts only; ground already lower stays).
func trench_plan(from: Vector2i, to: Vector2i, low: int = TerracedWorldGenerator.ANY_LEVEL) -> Dictionary:
	var a := from*TerrainContourMesher.CELL_COLUMNS+MIDDLE
	var b := to*TerrainContourMesher.CELL_COLUMNS+MIDDLE
	var high := field.level(from.x,from.y)-1
	if low==TerracedWorldGenerator.ANY_LEVEL: low = field.level(to.x,to.y)
	var count := maxi(absi(b.x-a.x),absi(b.y-a.y))
	var plan := {}
	var floor := high
	for i in range(count+1):
		var t := float(i)/float(maxi(count,1))
		var middle := Vector2i(roundi(lerpf(a.x,b.x,t)),roundi(lerpf(a.y,b.y,t)))
		floor = mini(floor,roundi(lerpf(high,low,t)))
		for column: Vector2i in [middle,middle+Vector2i(1,0),middle+Vector2i(0,1),middle+Vector2i(1,1)]:
			if natural.column(column).x>floor: plan[column] = mini(int(plan.get(column,floor)),floor)
	return plan

## A channel two columns wide out of a stream cell's bed across its bank,
## `length` columns along `dir` (a unit column step), its floor at the bed's
## level: a side channel at bed level.
func side_plan(cell: Vector2i, dir: Vector2i, length: int) -> Dictionary:
	var bed := field.level(cell.x,cell.y)
	var start := cell*TerrainContourMesher.CELL_COLUMNS+MIDDLE
	var across := Vector2i(absi(dir.y),absi(dir.x))
	var plan := {}
	for i in range(1,length+1):
		for column: Vector2i in [start+dir*i,start+dir*i-across]:
			if natural.column(column).x>bed: plan[column] = bed
	return plan

## The every-open-way scenes at a stream cell with open ground toward `dir`
## (open_side). The side channel: alone a level dead end.
func channel_plan(cell: Vector2i, dir: Vector2i) -> Dictionary:
	return side_plan(cell,dir,SIDE_COLUMNS)

## The pit at the side channel's end.
func channel_pit_plan(cell: Vector2i, dir: Vector2i) -> Dictionary:
	return pit_plan(cell,dir*(SIDE_COLUMNS+PIT_HALF))

## The side channel with the pit at its end: an arm of the stream.
func arm_plan(cell: Vector2i, dir: Vector2i) -> Dictionary:
	var plan := channel_plan(cell,dir)
	plan.merge(channel_pit_plan(cell,dir),true)
	return plan

## A pit beside the bed that reaches it.
func joined_plan(cell: Vector2i, dir: Vector2i) -> Dictionary:
	return pit_plan(cell,dir*PIT_JOINED)

## A unit column step from a stream cell toward open dry ground (no stream,
## no lake within OPEN_CELLS cells), or ZERO.
func open_side(cell: Vector2i) -> Vector2i:
	for dir: Vector2i in TerrainWater.DIRS4:
		var open := true
		for k in range(1,OPEN_CELLS+1):
			var other := cell+dir*k
			open = open and field.stream_info(other.x,other.y).is_empty() and not field.is_water(other.x,other.y)
		if open: return dir
	return Vector2i.ZERO

## The banks beside the water of `cells` (stream or pond cells): per cell
## and side the column just outside the cell in the middle of that side, on
## dry land (no stream or lake in its cell), beside a column of the cell
## its water lies on (natural ground at or below the bed) and at least
## BANK_STEPS above the bed: [{column, dir (unit step away from the cell),
## bed}], in the cells' order.
func banks(cells: Array) -> Array:
	var result := []
	for cell: Vector2i in cells:
		var bed := field.level(cell.x,cell.y)
		for dir: Vector2i in TerrainWater.DIRS4:
			var inner := cell*TerrainContourMesher.CELL_COLUMNS+MIDDLE+dir*(1 if dir.x+dir.y>0 else 2)
			var column := inner+dir
			if natural.low(inner)>bed or not _bank(column,bed): continue
			result.append({"column":column,"dir":dir,"bed":bed})
	return result

## A pit of 2 x 2 columns beside a bank (see banks) from `apart` columns
## off the cell on (1: from the bank column on; 2: the bank row left between
## it and the water), its floor at `floor`; {} where it or the bank row
## before it is not all bank.
func bank_pit(bank: Dictionary, apart: int, floor: int) -> Dictionary:
	var dir: Vector2i = bank.dir
	var across := Vector2i(absi(dir.y),absi(dir.x))
	var plan := {}
	for i in range(apart+1):
		for k in range(2):
			var column: Vector2i = (bank.column as Vector2i)+dir*i+across*k
			if not _bank(column,int(bank.bed)): return {}
			if i>=apart-1: plan[column] = floor
	return plan

## Dry land at least BANK_STEPS above `bed`.
func _bank(column: Vector2i, bed: int) -> bool:
	var home := TerrainWater.cell_of(column)
	return field.stream_info(home.x,home.y).is_empty() and not field.holds_lake(home.x,home.y) and natural.low(column)>=bed+BANK_STEPS

## Pond cells near the spawn, nearest first, at most `count`: the cells of
## a basin round a stream cell (a plunge pool, a stream's end pond) with no
## trace through them, not a wide stream's side cell, water (not lava), not
## at a lake's level.
func ponds(count: int) -> Array:
	var result := []
	var centre := Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()))
	for ring in range(POND_SEARCH):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				var info := field.stream_info(at.x,at.y)
				if not info.has("centres") or info.has("along") or info.has("lava") or not TerrainStreams.basin_only(info) or field.holds_lake(at.x,at.y): continue
				result.append(at)
				if result.size()>=count: return result
	return result

## A trench one column wide from a shore (see shore) inland, `columns` long,
## its floor `steps` below the lake's level.
static func gate_plan(shore: Dictionary, columns: int, steps: int) -> Dictionary:
	var plan := {}
	for i in range(columns): plan[(shore.column as Vector2i)+(shore.inland as Vector2i)*i] = int(shore.level)-steps
	return plan

## The lava stream cell and the water it can be led into by the shortest
## way (see MEET_CELLS), within REGIONS stream regions of the spawn: {from
## (the lava cell), to (the cell of a water stream or a lake), low (the
## trench's last floor: the stream's bed, or the lake's level, its dry shore,
## so no lake water enters the trench)}; null without one. The trench cuts
## into the ground all the way (the lava cannot leave it sideways).
func lava_meet() -> Variant:
	var home := home_region()*TerrainStreams.REGION_CELLS
	var best: Variant = null
	var nearest := INF
	var seen := {}
	for ry in range(-REGIONS,REGIONS+1):
		for rx in range(-REGIONS,REGIONS+1):
			for record: Dictionary in generator.stream_network().traces_around(generator,home+Vector2i(rx,ry)*TerrainStreams.REGION_CELLS):
				if not bool(record.lava) or seen.has(record.key): continue
				seen[record.key] = true
				var cells: Array = record.cells
				# Not its first cell (the course starts a cell above the trench).
				for k in range(1,cells.size()):
					var cell: Vector2i = cells[k]
					var bed := field.level(cell.x,cell.y)
					if not _dry_round(cell): continue
					for dy in range(-MEET_CELLS,MEET_CELLS+1):
						for dx in range(-MEET_CELLS,MEET_CELLS+1):
							var other := cell+Vector2i(dx,dy)
							var distance := Vector2(dx,dy).length()
							if distance>=nearest: continue
							var low := _water_floor(other)
							if low==TerracedWorldGenerator.ANY_LEVEL or low>bed-MEET_DROP or not _cuts(cell,other,low): continue
							nearest = distance
							best = {"from":cell,"to":other,"low":low}
	return best

## The floor a trench into the water of `cell` ends at: a lake's level, a
## water stream's bed; ANY_LEVEL without water there.
func _water_floor(cell: Vector2i) -> int:
	if field.lake_ground(cell.x,cell.y): return field.water_table(cell.x,cell.y)
	var info := field.stream_info(cell.x,cell.y)
	if info.is_empty() or info.has("lava") or TerrainStreams.basin_only(info) or int(info.get("count",0))!=1: return TerracedWorldGenerator.ANY_LEVEL
	return field.level(cell.x,cell.y)

## No water within MEET_CLEAR cells of `cell`.
func _dry_round(cell: Vector2i) -> bool:
	for dy in range(-MEET_CLEAR,MEET_CLEAR+1):
		for dx in range(-MEET_CLEAR,MEET_CLEAR+1):
			if _wet(cell+Vector2i(dx,dy)): return false
	return true

## Whether a cell holds water: a lake, a water stream, its source or basin.
func _wet(cell: Vector2i) -> bool:
	var info := field.stream_info(cell.x,cell.y)
	return field.is_water(cell.x,cell.y) or (not info.is_empty() and not info.has("lava"))

## Whether the trench from `from` to `to` (trench_plan) cuts into the ground
## on every column of its line outside the cell it ends in, and through no
## other cell that holds water.
func _cuts(from: Vector2i, to: Vector2i, low: int) -> bool:
	var plan := trench_plan(from,to,low)
	for column: Vector2i in plan:
		var cell := TerrainWater.cell_of(column)
		if cell!=to and _wet(cell): return false
	var a := from*TerrainContourMesher.CELL_COLUMNS+MIDDLE
	var b := to*TerrainContourMesher.CELL_COLUMNS+MIDDLE
	var count := maxi(absi(b.x-a.x),absi(b.y-a.y))
	for i in range(count+1):
		var t := float(i)/float(maxi(count,1))
		var middle := Vector2i(roundi(lerpf(a.x,b.x,t)),roundi(lerpf(a.y,b.y,t)))
		if TerrainWater.cell_of(middle)!=to and not plan.has(middle): return false
	return true

## The trench that leads a lava stream into water (lava_meet).
func meet_plan(meet: Dictionary) -> Dictionary:
	return trench_plan(meet.from,meet.to,int(meet.low))

## The stream region of the spawn.
func home_region() -> Vector2i:
	return Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()/TerrainStreams.REGION_CELLS),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()/TerrainStreams.REGION_CELLS))

## The nearest stream of `lava` (at least LAVA_CELLS long) or of water (at
## least TRACE_CELLS long, its first TRACE_CELLS cells on dry ground). []
## without one.
func trace(lava: bool = false) -> Array:
	var home := home_region()
	for ring in range(REGIONS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var cells := generator.stream_network().trace(generator,home+Vector2i(dx,dy),lava)
				if lava:
					if cells.size()>=LAVA_CELLS: return cells
					continue
				if cells.size()<TRACE_CELLS: continue
				var dry := true
				for k in range(TRACE_CELLS):
					if field.holds_lake(cells[k].x,cells[k].y): dry = false
				if dry and _alone(cells): return cells
	return []

## Whether no stream cell off a trace lies within ALONE_CELLS cells of its
## first TRACE_CELLS cells.
func _alone(cells: Array) -> bool:
	var own := {}
	for cell: Vector2i in cells: own[cell] = true
	for k in range(TRACE_CELLS):
		for dy in range(-ALONE_CELLS,ALONE_CELLS+1):
			for dx in range(-ALONE_CELLS,ALONE_CELLS+1):
				var other: Vector2i = cells[k]+Vector2i(dx,dy)
				if not own.has(other) and not field.stream_info(other.x,other.y).is_empty(): return false
	return true

## Pairs of water streams near the spawn that come close: [{from (trace
## record), at (its cell index), into (the other record), to (its cell
## index)}, ...], the first stream at least JOIN_DROP steps above the second
## there, in a fixed order.
func pairs() -> Array:
	var records := {}
	var home := home_region()*TerrainStreams.REGION_CELLS
	for dy in range(-REGIONS,REGIONS+1):
		for dx in range(-REGIONS,REGIONS+1):
			for record: Dictionary in generator.stream_network().traces_around(generator,home+Vector2i(dx,dy)*TerrainStreams.REGION_CELLS):
				if not bool(record.lava): records[record.key] = record
	var keys := records.keys()
	keys.sort()
	# cell -> [key, index] of the streams' middle cells on dry ground.
	var index := {}
	for key: String in keys:
		var cells: Array = records[key].cells
		for k in range(JOIN_BLOCK+JOIN_MARGIN,cells.size()-JOIN_MARGIN):
			var cell: Vector2i = cells[k]
			if int(field.stream_info(cell.x,cell.y).get("count",0))==1 and not field.holds_lake(cell.x,cell.y): index[cell] = [key,k]
	var result := []
	for key: String in keys:
		var cells: Array = records[key].cells
		for k in range(JOIN_MARGIN,cells.size()-JOIN_MARGIN):
			var cell: Vector2i = cells[k]
			if field.holds_lake(cell.x,cell.y): continue
			for dy in range(-JOIN_CELLS,JOIN_CELLS+1):
				for dx in range(-JOIN_CELLS,JOIN_CELLS+1):
					var other: Variant = index.get(cell+Vector2i(dx,dy))
					if other==null or other[0]==key or maxi(absi(dx),absi(dy))<2: continue
					if field.level(cell.x,cell.y)-field.level(cell.x+dx,cell.y+dy)<JOIN_DROP: continue
					result.append({"from":records[key],"at":k,"into":records[other[0]],"to":int(other[1])})
	return result

## The nearest natural lake column with dry, level ground inland:
## {column (the first column inland), inland (unit column step), level}, or
## null.
func shore() -> Variant:
	var centre := Vector2i(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()))
	for ring in range(1,SHORE_SEARCH):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				if not field.lake_ground(at.x,at.y): continue
				for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
					var land := at+dir
					if field.is_water(land.x,land.y) or field.is_water(land.x+dir.x*3,land.y+dir.y*3) or not field.stream_info(land.x,land.y).is_empty(): continue
					# The lake's edge column toward the land, then inland.
					var column := at*TerrainContourMesher.CELL_COLUMNS+MIDDLE
					var level := natural.column(column).y
					if level==TerrainEdits.NO_WATER: continue
					while natural.column(column).y!=TerrainEdits.NO_WATER: column += dir
					return {"column":column,"inland":dir,"level":level}
	return null
