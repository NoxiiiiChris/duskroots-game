class_name TerrainWaterReach
extends RefCounted
## Which changes reach the generated streams' water (W2, user 2026-10-23;
## split out of TerrainWater): a stream is followed on the columns from the
## cell before the first one whose water a change reaches
## (TerrainWater._trace_source). A change beside the water that leaves it
## alone (a bank raised, or dug and still above the water, a piece on the
## bank, a pit whose floor stays above it) reaches nothing, and the stream
## stays as generated; before, every change within TerrainWater.NEAR of a
## cell diverted it, and the course took other ways than the generated
## stream. Static helpers on a TerrainWater (its `touched` memoises them per
## update); pure data.

const NEAR := TerrainWater.NEAR
const CELL_COLUMNS := TerrainWater.CELL_COLUMNS
const HIGH := TerrainWater.HIGH

## Whether a change reaches the generated water lying in a stream cell: a
## changed column within NEAR of the cell that holds that water (wet_level)
## and has another ground or a solid piece (a pit, a fill, a dam), or that
## lies beside such a column and opens a way for its water (opens).
static func reached(water: TerrainWater, cell: Vector2i) -> bool:
	var low := cell*CELL_COLUMNS-Vector2i(NEAR,NEAR)
	for y in range(low.y,low.y+CELL_COLUMNS+2*NEAR):
		for x in range(low.x,low.x+CELL_COLUMNS+2*NEAR):
			var column := Vector2i(x,y)
			if not water._changed(column): continue
			if TerrainWater.cell_of(column)==cell and wet_level(water,column,cell)!=HIGH and water._moved(column): return true
			for step: Vector2i in TerrainWater.DIRS4:
				var side := column+step
				if TerrainWater.cell_of(side)!=cell: continue
				var level := wet_level(water,side,cell)
				if level!=HIGH and opens(water,column,side,level): return true
	return false

## The level (steps) of the generated liquid on a column of a stream cell:
## the bed of the stream cell owning the natural ground at its middle
## (TerrainNaturalField.bed_cell: the cell's own bed, or a higher bed's lip
## bowed into it), else the lowest bed reaching onto its edge below its
## middle (TerrainNaturalField.low: a rounded corner, a lip's edge), else
## the cell's bed where the column's ground lies at or below it; HIGH where
## it is dry.
static func wet_level(water: TerrainWater, column: Vector2i, cell: Vector2i) -> int:
	var owner := water.natural.bed_cell((Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES)
	if owner!=TerrainNaturalField.NO_BED: return water.field.level(owner.x,owner.y)
	var low := water.natural.low(column)
	if low<water.natural.column(column).x: return low
	var bed := water.field.level(cell.x,cell.y)
	return bed if low<=bed else HIGH

## Whether a changed column beside one holding liquid at `level` (`side`)
## holds a place the liquid enters: its top, where its ground or a piece
## changed and its ground lies at or below the liquid now or did naturally
## (a pit, a channel, a changed way on), or a tunnel hollow joined to that
## column whose floor lies at or below it.
static func opens(water: TerrainWater, column: Vector2i, side: Vector2i, level: int) -> bool:
	for place: Vector3i in TerrainWaterPlaces.joined(water,TerrainWaterPlaces.top(side)):
		if TerrainWaterPlaces.column_of(place)!=column: continue
		if not TerrainWaterPlaces.is_top(place):
			if place.z<=level: return true
		elif water._moved(column) and (water.flow_height(column)<=level or water.natural.low(column)<=level): return true
	return false

## Whether a change reaches the water of a basin cell that holds a trace
## cell's water (TerrainStreams "centres": a pit dug at the rim of a lava
## lake, a pond or a plunge pool lets its liquid out; Codex 2026-10-17). A
## wide stream's side cells (they run "along") are not basins: a change
## beside them touches the stream as before.
static func basin_reached(water: TerrainWater, cell: Vector2i) -> bool:
	var reach := TerrainStreams.LAVA_LAKE_CELLS
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var other := cell+Vector2i(dx,dy)
			var info := water.field.stream_info(other.x,other.y)
			if is_basin(info) and (info.centres as Array).has(cell) and water.touched(other): return true
	return false

## The stream cells whose basins lie on `cells` (cell -> true).
static func centres(water: TerrainWater, cells: Dictionary) -> Dictionary:
	var result := {}
	for cell: Vector2i in cells:
		var info := water.field.stream_info(cell.x,cell.y)
		if not is_basin(info): continue
		for centre: Vector2i in info.centres: result[centre] = true
	return result

## Whether a stream cell is a basin's (no trace through it, not a wide
## stream's side cell).
static func is_basin(info: Dictionary) -> bool:
	return info.has("centres") and not info.has("along") and TerrainStreams.basin_only(info)
